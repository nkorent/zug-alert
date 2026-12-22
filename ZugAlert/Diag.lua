-- /zug diag: records what the game reports so problems can be checked from
-- the saved file after /reload, without copying anything by hand.
local ADDON, ns = ...
local L = ns.L

local Diag = { active = false }
ns.Diag = Diag

local MAX_LINES = 6000
local DEFAULT_MINUTES = 5
local MAX_MINUTES = 30
local last = {}

local function show(v)
    if v == nil then return "nil" end
    return tostring(v)
end

local function log(line)
    local t = ZugAlertDB.diag
    if #t >= MAX_LINES then return end
    t[#t + 1] = date("%H:%M:%S") .. (InCombatLockdown() and " [C] " or " [-] ") .. line
end

-- A value the game hid reads as nil to the addon; the log says which it was.
local function seen(v, secret)
    if secret then return "HIDDEN" end
    return show(v)
end

function Diag.note(text)
    log(text)
end

-- What the alert frame looks like right after the tracker asked for it.
function Diag.shown(item, on)
    if not on then
        log("alert hide")
        return
    end
    local visible, alpha = ns.Alert.State()
    log(("alert show %s visible=%s alpha=%s"):format(item.entry.name, show(visible), show(alpha)))
    -- The slam and fade start from alpha 0, so look again once they have run.
    C_Timer.After(0.5, function()
        if not Diag.active then return end
        local v, a = ns.Alert.State()
        log(("alert after 0.5 s visible=%s alpha=%s"):format(show(v), show(a)))
    end)
end

function Diag.sample(item, usable, noPower, glow, secretUsable, secretNoPower, secretGlow)
    local sig = seen(usable, secretUsable) .. "/" .. seen(noPower, secretNoPower) .. "/" .. seen(glow, secretGlow)
    if last[item.id] ~= sig then
        last[item.id] = sig
        log(("sample %s (%d) usable/noPower/glow = %s"):format(item.entry.name, item.id, sig))
    end
end

function Diag.events(events)
    for _, ev in ipairs(events) do
        log(("engine %s %d%s%s"):format(ev.type, ev.id, ev.sound and " +sound" or "", ev.dimmed and " dimmed" or ""))
    end
end

function Diag.cast(id, item)
    log(("cast %d%s"):format(id, item and (" -> tracked " .. item.entry.name) or ""))
end

local function VoiceCheck()
    local files = {}
    for _, set in ipairs(ns.Voices.sets) do
        if set.race == ns.race and set.sex == ns.sex then
            for _, file in ipairs(set.files) do files[#files + 1] = { set.id, file } end
        end
    end
    if #files == 0 then log("voices: no sets for race " .. ns.race .. " sex " .. ns.sex) end
    for i, entry in ipairs(files) do
        C_Timer.After((i - 1) * 0.6, function()
            local willPlay = ns.plain(PlaySoundFile(entry[2], "Master"))
            log(("voice %s file %d willPlay=%s"):format(entry[1], entry[2], show(willPlay)))
        end)
    end
    for i, n in ipairs(ns.Voices.neutral) do
        C_Timer.After((#files + i - 1) * 0.6, function()
            local willPlay = ns.plain(PlaySound(n.soundKit, "Master"))
            log(("neutral %s kit %d willPlay=%s"):format(n.id, n.soundKit, show(willPlay)))
        end)
    end
    return (#files + #ns.Voices.neutral) * 0.6
end

-- Keys and surroundings, to see what the player did around a missed alert.
local watcher
local function Watch()
    if watcher then return end
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("MODIFIER_STATE_CHANGED")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    watcher:SetScript("OnEvent", function(_, event, key, down)
        if not Diag.active then return end
        if event == "MODIFIER_STATE_CHANGED" then
            log(("key %s %s"):format(show(ns.plain(key)), ns.plain(down) == 1 and "down" or "up"))
        else
            local _, instanceType = IsInInstance()
            log(("zone type=%s"):format(show(ns.plain(instanceType))))
        end
    end)
end

local runToken = 0
function Diag.run(minutes)
    minutes = math.max(1, math.min(MAX_MINUTES, minutes or DEFAULT_MINUTES))
    local DURATION = minutes * 60
    runToken = runToken + 1
    local token = runToken
    ZugAlertDB.diag = {}
    last = {}
    Watch()
    local version, build, _, toc = GetBuildInfo()
    log(("build %s %s toc %s"):format(show(version), show(build), show(toc)))
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata
    log("addon version " .. show(meta and ns.plain(meta(ADDON, "Version"))))
    log(("player class=%s race=%s sex=%s level=%s locale=%s"):format(
        ns.class, ns.race, show(ns.sex), show(ns.plain(UnitLevel("player"))), GetLocale()))
    log(("settings look=%s animation=%s duration=%s combatOnly=%s warnNoPower=%s sound=%s"):format(
        ns.db.look, ns.db.animation, show(ns.db.duration), show(ns.db.combatOnly),
        show(ns.db.warnNoPower), ns.db.sound.kind .. (ns.db.sound.id and (":" .. ns.db.sound.id) or "")))

    do
        local _, instanceType = IsInInstance()
        log(("zone type=%s zones: world=%s dungeon=%s raid=%s pvp=%s"):format(show(ns.plain(instanceType)),
            show(ns.db.zones.world), show(ns.db.zones.dungeon), show(ns.db.zones.raid), show(ns.db.zones.pvp)))
    end
    for _, entry in ipairs(ns.db.skills) do
        local id = ns.Tracker.resolve(entry, ns.Tracker.api)
        log(("skill %s base=%s resolved=%s on=%s"):format(entry.name, show(entry.id), show(id), show(entry.on)))
    end
    for _, d in ipairs(ns.Spells.forClass(ns.class)) do
        log(("default %s base=%s baseName=%s"):format(d.name, show(d.id), show(d.id and ns.Tracker.api.nameOf(d.id))))
    end

    local wait = VoiceCheck()
    Diag.active = true
    C_Timer.After(DURATION, function()
        if Diag.active and token == runToken then
            Diag.active = false
            log("diag window closed")
        end
    end)
    ns.Print((L["playing every voice (%d s), then recording for %d minutes. Fight, then /reload."]):format(math.ceil(wait), minutes))
end
