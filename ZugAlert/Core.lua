-- Start-up, shared helpers, saved settings and slash commands.
local ADDON, ns = ...

-- Values the game marks as secret must never be compared, added or turned into
-- text: doing so shows "Interface action failed because of an addon" to the
-- player. Everything read from the game goes through here first.
local issecret = issecretvalue
function ns.plain(v)
    if issecret and issecret(v) then return nil end
    return v
end

-- Whether a value is one the game hides (for diagnostics only).
function ns.secret(v)
    return issecret ~= nil and issecret(v) and true or false
end

-- Localization: English text is the key.
ns.L = setmetatable({}, { __index = function(_, key) return key end })
local L = ns.L

-- Tiny message bus between the modules.
local listeners = {}
function ns.On(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end
function ns.Fire(message, ...)
    for _, fn in ipairs(listeners[message] or {}) do fn(...) end
end

function ns.Print(text)
    print("|cffff4040Zug Alert:|r " .. text)
end

-- Call after changing anything in ns.db.
function ns.SettingsChanged()
    ns.engine:configure({
        duration = ns.db.duration,
        soundGap = 2,
        warnNoPower = ns.db.warnNoPower,
        combatOnly = ns.db.combatOnly,
    })
    ns.Fire("SETTINGS_CHANGED")
end

local function CharKey()
    local name, realm = UnitFullName("player")
    name, realm = ns.plain(name), ns.plain(realm)
    if not name then return nil end
    return name .. "-" .. (realm or GetRealmName() or "")
end

-- Other characters' settings, for "copy from".
function ns.OtherCharacters()
    local out = {}
    local me = CharKey()
    for key in pairs(ZugAlertDB.chars or {}) do
        if key ~= me then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end

function ns.CopyFrom(charKey)
    local source = ZugAlertDB.chars and ZugAlertDB.chars[charKey]
    if not source then return end
    local fresh = ns.DB.copyFrom(source, ns.Spells.forClass(ns.class))
    fresh.tourDone = ns.db.tourDone
    wipe(ns.db)
    for k, v in pairs(fresh) do ns.db[k] = v end
    ns.SettingsChanged()
end

-- Replaces look, sound and switches with a pasted export. Returns true, or
-- false and a reason. Skills and position on screen are kept.
function ns.Import(text)
    local fresh, reason = ns.DB.import(text, ns.Spells.forClass(ns.class))
    if not fresh then return false, reason end
    fresh.skills = ns.db.skills
    fresh.pos = ns.db.pos
    fresh.tourDone = ns.db.tourDone
    wipe(ns.db)
    for k, v in pairs(fresh) do ns.db[k] = v end
    ns.SettingsChanged()
    return true
end

function ns.ResetEverything()
    local fresh = ns.DB.sanitize(nil, ns.Spells.forClass(ns.class))
    fresh.tourDone = ns.db.tourDone
    wipe(ns.db)
    for k, v in pairs(fresh) do ns.db[k] = v end
    ns.SettingsChanged()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        if type(ZugAlertDB) ~= "table" then ZugAlertDB = {} end
        if type(ZugAlertDB.chars) ~= "table" then ZugAlertDB.chars = {} end
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        local _, race = UnitRace("player")
        ns.class = ns.plain(class) or "WARRIOR"
        ns.race = ns.plain(race) or "Human"
        ns.sex = ns.plain(UnitSex("player")) or 2

        ns.db = ns.DB.sanitize(ZugAlertCharDB, ns.Spells.forClass(ns.class))
        ZugAlertCharDB = ns.db

        ns.engine = ns.Engine.new()
        ns.Alert.Init()
        ns.SettingsChanged()
        ns.Tracker.start()
        if ns.Tour then ns.Tour.MaybeStart() end
    elseif event == "PLAYER_LOGOUT" then
        local key = ns.db and CharKey()
        if key then ZugAlertDB.chars[key] = ns.DB.copy(ns.db) end
    end
end)

local function Help()
    ns.Print(L["commands:"])
    print("  /zug - " .. L["open settings"])
    print("  /zug test - " .. L["show a test alert"])
    print("  /zug move - " .. L["move the alert"])
    print("  /zug tour - " .. L["run the setup tour"])
    print("  /zug diag - " .. L["record diagnostics (then /reload)"])
    print("  /zug reset - " .. L["reset all settings"])
end

SLASH_ZUGALERT1 = "/zug"
SLASH_ZUGALERT2 = "/zugalert"
SlashCmdList.ZUGALERT = function(msg)
    if not ns.db then return end
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "" then
        if ns.Options then ns.Options.Toggle() else Help() end
    elseif msg == "test" then
        ns.Alert.Test()
    elseif msg == "move" then
        ns.Alert.SetMoving(not ns.Alert.IsMoving())
        if ns.Alert.IsMoving() then
            ns.Print(L["drag the alert, then type /zug move again to lock it."])
        end
    elseif msg == "tour" then
        if ns.Tour then ns.Tour.Start() end
    elseif msg == "diag" or msg:match("^diag%s") then
        ns.Diag.run(tonumber(msg:match("^diag%s+(%d+)")))
    elseif msg == "reset" then
        ns.ResetEverything()
        ns.Alert.ResetPosition()
        ns.Print(L["settings reset."])
    else
        Help()
    end
end

-- Entry in the addon compartment (minimap dropdown), named in the TOC.
function ZugAlert_OnCompartmentClick()
    if ns.Options then ns.Options.Toggle() end
end
