-- Finds the tracked skills in the character's spellbook and feeds the engine.
-- resolve/build are pure (the game is reached only through `api`).
local ADDON, ns = ...

local Tracker = {}
ns.Tracker = Tracker

-- Returns the spell id the character can cast for a settings entry, or nil.
-- The base id gives the localized name; the name gives the known rank.
function Tracker.resolve(entry, api)
    local name = entry.id and api.nameOf(entry.id) or entry.name
    local known = name and api.knownIdByName(name)
    if not known and name ~= entry.name and entry.name then
        known = api.knownIdByName(entry.name)
    end
    if known then return known end
    if entry.id and api.isKnown(entry.id) then return entry.id end
    return nil
end

local function classDefault(entry, classDefaults)
    for _, d in ipairs(classDefaults) do
        if (entry.id and d.id == entry.id) or d.name == entry.name then return d end
    end
end
Tracker.classDefault = classDefault

-- Turns the settings skill list into the engine's list. Unknown skills are
-- left out, so they come back by themselves once learned.
function Tracker.build(skills, classDefaults, api)
    local out, seen = {}, {}
    for _, entry in ipairs(skills) do
        local id = Tracker.resolve(entry, api)
        if id and not seen[id] then
            seen[id] = true
            local d = classDefault(entry, classDefaults)
            out[#out + 1] = {
                id = id,
                key = entry.id or entry.name,
                on = entry.on,
                cooldown = d and d.cooldown or nil,
                -- A skill the user added may depend on the target (any execute-style
                -- spell), so it re-arms on a target change like Execute does.
                target = d == nil or d.target,
                entry = entry,
            }
        end
    end
    return out
end

----------------------------------------------------------------------------
-- Game glue below: nothing here runs under the test runner.
----------------------------------------------------------------------------

local POLL = 0.1

Tracker.list = {}
local byId, byName = {}, {}
local signature
local shownId, shownStart

-- Whether the character has the spell. Which of these functions exist depends
-- on the client version, so each is used only if present.
local function IsKnown(id)
    if C_SpellBook then
        if C_SpellBook.IsSpellKnown and ns.plain(C_SpellBook.IsSpellKnown(id)) then return true end
        if C_SpellBook.IsSpellInSpellBook and ns.plain(C_SpellBook.IsSpellInSpellBook(id)) then return true end
    end
    if IsPlayerSpell and ns.plain(IsPlayerSpell(id)) then return true end
    if IsSpellKnown and ns.plain(IsSpellKnown(id)) then return true end
    return false
end

local api = {
    nameOf = function(id)
        return ns.plain(C_Spell.GetSpellName(id))
    end,
    knownIdByName = function(name)
        local info = ns.plain(C_Spell.GetSpellInfo(name))
        local id = info and ns.plain(info.spellID)
        if not id then return nil end
        if IsKnown(id) then return id end
        return nil
    end,
    isKnown = function(id)
        return IsKnown(id)
    end,
}
Tracker.api = api

-- Rebuilds the engine's skill list, but only when it actually changed, because
-- replacing the list clears the engine's state.
function Tracker.rebuild()
    local list = Tracker.build(ns.db.skills, ns.Spells.forClass(ns.class), api)
    local parts = {}
    for i, item in ipairs(list) do
        parts[i] = item.id .. (item.on and "+" or "-")
    end
    local sig = table.concat(parts, ",")
    Tracker.list = list
    byId, byName = {}, {}
    for _, item in ipairs(list) do
        byId[item.id] = item
        local name = api.nameOf(item.id)
        if name then byName[name] = item end
    end
    if sig ~= signature then
        if ns.Diag and ns.Diag.active then ns.Diag.note("skill list changed: " .. sig) end
        signature = sig
        ns.engine:setSkills(list)
        ns.engine:setCombat(GetTime(), ns.plain(UnitAffectingCombat("player")) and true or false)
    end
end

-- The settings entry behind a resolved spell id (for the alert text and icon).
function Tracker.item(id)
    return byId[id]
end

-- Zone and group are read on change, not every poll.
local zoneAllowed, group = true, "solo"
local function ReadSurroundings()
    local _, instanceType = IsInInstance()
    zoneAllowed = ns.DB.alertAllowed(ns.db, ns.plain(instanceType))
    if ns.plain(IsInRaid()) then
        group = "raid"
    elseif ns.plain(IsInGroup()) then
        group = "party"
    else
        group = "solo"
    end
end

-- While the self-cast or focus-cast key is held (ALT by default) the game
-- answers "is it usable" for that other unit instead of the target: Execute
-- reads as usable when the player is the one at low health. Seen in a recorded
-- battleground fight, where every ALT press fired an alert. Nothing is sampled
-- while such a key is down.
local function CastModifierDown()
    if IsModifiedClick then
        if ns.plain(IsModifiedClick("SELFCAST")) or ns.plain(IsModifiedClick("FOCUSCAST")) then return true end
    end
    if IsAltKeyDown and ns.plain(IsAltKeyDown()) then return true end
    return false
end

local function Sample(now)
    local overlay = C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
    local diag = ns.Diag and ns.Diag.active
    for _, item in ipairs(Tracker.list) do
        local rawUsable, rawNoPower = C_Spell.IsSpellUsable(item.id)
        local usable, noPower = ns.plain(rawUsable), ns.plain(rawNoPower)
        local rawGlow
        if overlay then rawGlow = overlay(item.id) end
        local glow = ns.plain(rawGlow) or nil
        ns.engine:sample(now, item.id, usable, noPower, glow)
        if diag then
            ns.Diag.sample(item, usable, noPower, glow,
                ns.secret(rawUsable), ns.secret(rawNoPower), ns.secret(rawGlow))
        end
    end
end

local function Display(now)
    local view = ns.engine:view(now)
    local events = ns.engine:drain()
    if ns.Diag and ns.Diag.active then ns.Diag.events(events) end

    if view then
        if view.id ~= shownId or view.startedAt ~= shownStart then
            shownId, shownStart = view.id, view.startedAt
            local item = byId[view.id]
            ns.Alert.Start(item.entry, view.id, view.dimmed)
            if ns.Diag and ns.Diag.active then ns.Diag.shown(item, true) end
            for _, ev in ipairs(events) do
                if ev.type == "start" and ev.id == view.id and ev.sound then
                    if ns.DB.soundAllowed(ns.db, group) then ns.Sound.play(item.entry.sound) end
                    break
                end
            end
        end
    elseif shownId then
        shownId, shownStart = nil, nil
        ns.Alert.Stop()
        if ns.Diag and ns.Diag.active then ns.Diag.shown(nil, false) end
    end
end

function Tracker.start()
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    frame:SetScript("OnEvent", function(_, event, _, _, spellId)
        local now = GetTime()
        if ns.Diag and ns.Diag.active and event ~= "UNIT_SPELLCAST_SUCCEEDED" then ns.Diag.note("event " .. event) end
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "GROUP_ROSTER_UPDATE" then
            ReadSurroundings()
        elseif event == "SPELLS_CHANGED" then
            Tracker.rebuild()
        elseif event == "PLAYER_TARGET_CHANGED" then
            ns.engine:targetChanged(now)
        elseif event == "PLAYER_REGEN_DISABLED" then
            ns.engine:setCombat(now, true)
        elseif event == "PLAYER_REGEN_ENABLED" then
            ns.engine:setCombat(now, false)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local id = ns.plain(spellId)
            if not id then return end
            local item = byId[id]
            if not item then
                -- Another rank of a tracked spell: match by name.
                local name = api.nameOf(id)
                item = name and byName[name]
            end
            if ns.Diag and ns.Diag.active then ns.Diag.cast(id, item) end
            if item then ns.engine:cast(now, item.id) end
        end
    end)

    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < POLL then return end
        if elapsed > 1 and ns.Diag and ns.Diag.active then
            ns.Diag.note(("poll gap %.1f s"):format(elapsed))
        end
        elapsed = 0
        local now = GetTime()
        if ns.db.enabled and zoneAllowed and not CastModifierDown() then Sample(now) end
        Display(now)
    end)

    ns.On("SETTINGS_CHANGED", function()
        Tracker.rebuild()
        ReadSurroundings()
        if not (ns.db.enabled and zoneAllowed) then ns.engine:setSkills(Tracker.list) end
    end)
    Tracker.rebuild()
    ReadSurroundings()
end
