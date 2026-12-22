-- Smoke test: loads the whole addon against a fake game API and walks through
-- login, a fight, the settings window and the tour. It cannot prove the real
-- game behaves the same, but it catches plain Lua mistakes (nil calls, wrong
-- load order, typos) in the code the unit tests do not reach.
-- plain = true runs it on a client without the standard widget templates and
-- without the game's settings panel, so the hand-built fallbacks are walked too.
return function(t, plain)
    _G.ZugAlertDB, _G.ZugAlertCharDB = nil, nil
    local settingsPage
    local frames, timers, played, printed = {}, {}, {}, {}
    local lastFont
    local now, inCombat = 100, false
    local instanceType, inRaid, inGroup = "none", false, false
    local altDown = false
    local usable = {}          -- spell id -> boolean
    local KNOWN = { Execute = 20662, Overpower = 11584, Revenge = 11601, ["Victory Rush"] = 402927 }
    local NAMES = { [5308] = "Execute", [7384] = "Overpower", [6572] = "Revenge", [402927] = "Victory Rush",
        [20662] = "Execute", [11584] = "Overpower", [11601] = "Revenge", [78] = "Heroic Strike" }

    local function widget(kind)
        local o = { scripts = {}, shown = true, kind = kind, value = 0, text = "" }
        local methods = {
            SetPoint = function(self, point) self.points = self.points or {} self.points[point] = true end,
            ClearAllPoints = function(self) self.points = {} end,
            SetAllPoints = function(self) self.points = { ALL = true } end,
            SetFont = function(self, font) self.font = font lastFont = font return true end,
            SetScript = function(self, name, fn) self.scripts[name] = fn end,
            HookScript = function(self, name, fn) self.scripts[name] = self.scripts[name] or fn end,
            GetScript = function(self, name) return self.scripts[name] end,
            Show = function(self) self.shown = true end,
            Hide = function(self) self.shown = false end,
            SetShown = function(self, v) self.shown = v and true or false end,
            IsShown = function(self) return self.shown end,
            IsVisible = function(self) return self.shown end,
            GetFontString = function(self)
                self.fontString = self.fontString or widget("FontString")
                return self.fontString
            end,
            SetText = function(self, v) self.text = v end,
            GetText = function(self) return self.text or "" end,
            SetValue = function(self, v)
                self.value = v
                if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
            end,
            GetValue = function(self) return self.value end,
            GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
            GetCenter = function() return 100, 100 end,
            GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
            GetEffectiveScale = function() return 1 end,
            Click = function(self) if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end,
        }
        return setmetatable(o, { __index = function(_, k)
            if methods[k] then return methods[k] end
            -- Only PascalCase names are game methods; our own lowercase fields stay nil.
            if type(k) ~= "string" or not k:match("^%u") then return nil end
            if type(k) == "string" and k:match("^Create") then
                return function(_, ...) local w = widget(k) frames[#frames + 1] = w return w end
            end
            if type(k) == "string" and k:match("^Get") then return function() return 100 end end
            if type(k) == "string" and k:match("^Is") then return function() return false end end
            if k == "StartMoving" or k == "StopMovingOrSizing" then return function() end end
            return function() end
        end })
    end

    local env = {
        CreateFrame = function(kind, _, _, template)
            if plain and template and template ~= "BackdropTemplate" then error("no such template: " .. template) end
            local w = widget(kind)
            w.template = template
            frames[#frames + 1] = w
            return w
        end,
        UIParent = widget("UIParent"), GameTooltip = widget("GameTooltip"),
        UISpecialFrames = {}, SlashCmdList = {}, BackdropTemplateMixin = {},
        tinsert = table.insert, wipe = function(tbl) for k in pairs(tbl) do tbl[k] = nil end return tbl end,
        date = os.date, print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end,
        issecretvalue = function(v) return v == "SECRET" end,
        GetTime = function() return now end,
        InCombatLockdown = function() return inCombat end,
        UnitAffectingCombat = function() return inCombat end,
        UnitClass = function() return "Warrior", "WARRIOR", 1 end,
        UnitRace = function() return "Orc", "Orc", 2 end,
        UnitSex = function() return 2 end,
        UnitLevel = function() return 58 end,
        UnitFullName = function() return "Tester", "Realm" end,
        GetRealmName = function() return "Realm" end,
        GetBuildInfo = function() return "1.60.1", "71346", "Dec 7 2026", 16001 end,
        GetLocale = function() return "enUS" end,
        IsInInstance = function() return instanceType ~= "none", instanceType end,
        IsAltKeyDown = function() return altDown end,
        IsModifiedClick = function(action) return action == "SELFCAST" and altDown end,
        IsInRaid = function() return inRaid end,
        IsInGroup = function() return inGroup or inRaid end,
        PlaySound = function(id) played[#played + 1] = id return true end,
        PlaySoundFile = function(id) played[#played + 1] = id return true, 1 end,
        STANDARD_TEXT_FONT = "Fonts\\LOCALE.TTF",
        C_Timer = { After = function(delay, fn) timers[#timers + 1] = fn end },
        C_Spell = {
            GetSpellName = function(id) return NAMES[id] end,
            GetSpellInfo = function(name) local id = KNOWN[name] return id and { spellID = id, name = name } or nil end,
            GetSpellTexture = function(id) return 12345 end,
            IsSpellUsable = function(id)
                if usable[id] == "SECRET" then return "SECRET", "SECRET" end
                return usable[id] or false, false
            end,
        },
        C_SpellBook = {
            IsSpellKnown = function(id) return NAMES[id] ~= nil end,
            GetNumSpellBookSkillLines = function() return 1 end,
            GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 3 } end,
            GetSpellBookItemInfo = function(slot)
                local items = {
                    { itemType = 1, spellID = 78, name = "Heroic Strike", isPassive = false, iconID = 1 },
                    { itemType = 1, spellID = 20662, name = "Execute", isPassive = false, iconID = 2 },
                    { itemType = 1, spellID = 999, name = "Parry", isPassive = true, iconID = 3 },
                }
                return items[slot]
            end,
        },
        C_SpellActivationOverlay = { IsSpellOverlayed = function() return false end },
        Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } },
    }
    for k, v in pairs(env) do _G[k] = v end
    -- The game's settings panel: registering a page, and opening it shows the page.
    _G.Settings = not plain and {
        RegisterCanvasLayoutCategory = function(page)
            settingsPage = page
            return { GetID = function() return 7 end }
        end,
        RegisterAddOnCategory = function() end,
        OpenToCategory = function(id)
            assert(id == 7, "opened with the registered category id")
            settingsPage.shown = true
            if settingsPage.scripts.OnShow then settingsPage.scripts.OnShow(settingsPage) end
        end,
    } or nil
    _G.SettingsPanel = not plain and widget("SettingsPanel") or nil
    _G.HideUIPanel = function() if settingsPage then settingsPage.shown = false end end

    local function fire(event, ...)
        for i = 1, #frames do
            local f = frames[i]
            if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
        end
    end
    local function tick(seconds)
        now = now + seconds
        for i = 1, #frames do
            local f = frames[i]
            if f.scripts.OnUpdate then f.scripts.OnUpdate(f, seconds) end
        end
    end
    local function runTimers()
        local pending = timers
        timers = {}
        for _, fn in ipairs(pending) do fn() end
    end
    local function step(label, fn)
        local ok, err = xpcall(fn, debug.traceback)
        t.ok(ok, label .. (ok and "" or ("\n   " .. tostring(err))))
        return ok
    end

    -- Load every file the TOC lists, in order.
    local ns = {}
    step("all addon files load", function()
        for line in io.lines("ZugAlert/ZugAlert.toc") do
            if line:match("%.lua$") then
                local chunk = assert(loadfile("ZugAlert/" .. line:gsub("\\", "/")))
                chunk("ZugAlert", ns)
            end
        end
    end)

    if not step("login", function()
        fire("ADDON_LOADED", "ZugAlert")
        fire("PLAYER_LOGIN")
    end) then return end
    t.eq(#ns.Tracker.list, 4, "four warrior skills resolved")
    t.eq(ns.Tracker.list[1].id, 20662, "execute resolved to the known rank")

    step("a fight: execute becomes usable, alerts once with sound", function()
        ZugAlertDB.tourSeen = true
        runTimers()
        played = {}
        inCombat = true
        fire("PLAYER_REGEN_DISABLED")
        tick(0.2)
        t.eq(#played, 0, "nothing while execute is not usable")
        usable[20662] = true
        tick(0.2)
        t.eq(#played, 1, "one sound when execute becomes usable")
        tick(0.2) tick(0.2)
        t.eq(#played, 1, "no repeat while it stays usable")
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-guid", 20662)
        tick(0.2)
        usable[20662] = false
        tick(0.2)
        fire("PLAYER_TARGET_CHANGED")
        usable[20662] = true
        tick(3)
        t.eq(#played, 2, "shouts again on a new target")
        usable[20662] = "SECRET"
        tick(0.2)
        usable[20662] = false
        inCombat = false
        fire("PLAYER_REGEN_ENABLED")
        tick(0.2)
    end)

    step("holding the self-cast key does not fire alerts", function()
        -- With ALT held the game judges Execute against the player, not the target.
        inCombat = true
        fire("PLAYER_REGEN_DISABLED")
        tick(3)
        played = {}
        for _ = 1, 3 do
            altDown = true
            usable[20662] = true
            tick(0.3)
            altDown = false
            usable[20662] = false
            tick(0.3)
        end
        t.eq(#played, 0, "no shout from what the game reports while ALT is held")
        usable[20662] = true
        tick(0.3)
        t.eq(#played, 1, "still shouts when it is really usable")
        usable[20662] = false
        inCombat = false
        fire("PLAYER_REGEN_ENABLED")
        tick(3)
    end)

    step("zones and group sound rules", function()
        local function fight()
            tick(3)   -- past the per-skill sound gap of the previous fight
            played = {}
            usable[20662] = false
            inCombat = true
            fire("PLAYER_REGEN_DISABLED")
            tick(0.2)
            usable[20662] = true
            tick(0.2)
            local count = #played
            usable[20662] = false
            inCombat = false
            fire("PLAYER_REGEN_ENABLED")
            tick(0.2)
            return count
        end
        t.eq(fight(), 1, "baseline: one shout in the world")
        ns.db.zones.dungeon = false
        ns.SettingsChanged()
        instanceType = "party"
        fire("PLAYER_ENTERING_WORLD")
        t.eq(fight(), 0, "no alert in a dungeon when dungeons are switched off")
        instanceType = "none"
        fire("PLAYER_ENTERING_WORLD")
        t.eq(fight(), 1, "alerts again back in the world")
        ns.db.zones.dungeon = true
        ns.db.soundIn.raid = false
        ns.SettingsChanged()
        inRaid = true
        fire("GROUP_ROSTER_UPDATE")
        t.eq(fight(), 0, "silent in a raid when raid sound is off")
        inRaid = false
        fire("GROUP_ROSTER_UPDATE")
        t.eq(fight(), 1, "sound again solo")
        ns.db.soundIn.raid = true
        ns.SettingsChanged()
    end)

    step("dimmed preview is silent", function()
        played = {}
        ns.Alert.Test(true, true)
        t.eq(#played, 0, "no sound for the lacking-resource preview")
        runTimers()
    end)

    step("export and import through the settings", function()
        ns.db.look, ns.db.fontSize = "banner", 60
        local text = ns.DB.export(ns.db)
        ns.db.look, ns.db.fontSize = "plain", 44
        local ok = ns.Import(text)
        t.eq(ok, true, "import accepted")
        t.eq(ns.db.look, "banner", "look imported")
        t.eq(ns.db.fontSize, 60, "font size imported")
        t.eq(#ns.db.skills, 4, "own skills kept")
        t.eq(ns.Import("nonsense"), false, "bad text refused")
        t.eq(ns.db.look, "banner", "settings untouched after a refused import")
        ns.ResetEverything()
    end)

    step("slash commands", function()
        for _, cmd in ipairs({ "test", "move", "move", "diag", "bogus", "reset" }) do SlashCmdList.ZUGALERT(cmd) end
        runTimers()
        tick(0.2)
    end)

    step("diag names hidden values and records the alert", function()
        SlashCmdList.ZUGALERT("diag 20")
        fire("PLAYER_REGEN_DISABLED")
        usable[20662] = "SECRET"
        tick(0.3)
        usable[20662] = true
        tick(0.3)
        local text = table.concat(ZugAlertDB.diag, "\n")
        t.ok(text:find("recording", 1, true) == nil, "log holds data lines only")
        t.ok(text:find("HIDDEN/HIDDEN", 1, true) ~= nil, "a hidden value is logged as HIDDEN")
        t.ok(text:find("alert show", 1, true) ~= nil, "showing the alert is logged")
        t.ok(text:find("zone type=", 1, true) ~= nil, "zone type is logged")
        usable[20662] = false
        fire("PLAYER_REGEN_ENABLED")
        tick(3)
    end)

    step("settings page: every tab opens and refreshes", function()
        SlashCmdList.ZUGALERT("")
        for _, name in ipairs(ns.Options.order) do ns.Options.Open(name) end
        ns.Options.Refresh()
        ns.SettingsChanged()
    end)
    t.eq(ns.Options.IsShown(), true, "settings are open")
    if plain then
        t.eq(settingsPage, nil, "no settings panel: our own window is used")
    else
        t.eq(settingsPage ~= nil and settingsPage.shown, true, "shown inside the game's settings page")
        local native = 0
        for _, f in ipairs(frames) do
            if f.template == "UIPanelButtonTemplate" or f.template == "UICheckButtonTemplate" then native = native + 1 end
        end
        t.ok(native > 10, "buttons and checkboxes use the game's templates")

        step("move closes the settings, right-click on the alert locks and reopens them", function()
            local moveButton, alertFrame
            for _, f in ipairs(frames) do
                if f.template == "UIPanelButtonTemplate" and f.text == "Move" then moveButton = f end
                if f.scripts.OnMouseUp and f.scripts.OnDragStart then alertFrame = f end
            end
            moveButton:Click()
            t.eq(ns.Alert.IsMoving(), true, "move mode on")
            t.eq(settingsPage.shown, false, "settings closed while moving")
            alertFrame.scripts.OnMouseUp(alertFrame, "LeftButton")
            t.eq(ns.Alert.IsMoving(), true, "left click does not lock")
            alertFrame.scripts.OnMouseUp(alertFrame, "RightButton")
            t.eq(ns.Alert.IsMoving(), false, "right-click locks the alert")
            t.eq(settingsPage.shown, true, "settings come back after locking")
        end)
    end

    step("skills: spellbook, add, move, remove, reset", function()
        local spells, readable = ns.Options.Skills.Spellbook()
        t.eq(readable, true, "spellbook readable")
        t.eq(#spells, 1, "only untracked active spells are offered")
        t.eq(spells[1].name, "Heroic Strike", "heroic strike offered")
        KNOWN["Heroic Strike"] = 78
        ns.Options.Skills.Add(spells[1])
        t.eq(#ns.Options.Skills.Known(), 5, "added skill is listed")
        ns.Options.Skills.Move(78, -1)
        t.eq(ns.Options.Skills.Known()[4].entry.name, "Heroic Strike", "moved up one place")
        ns.Options.Open("skills")
        ns.DB.removeSkill(ns.db, 78)
        ns.SettingsChanged()
        ns.Options.Open("skills")
        t.eq(#ns.Options.Skills.Known(), 4, "removed")
    end)

    step("every look and animation renders", function()
        for _, look in ipairs(ns.DB.LOOKS) do
            for _, animation in ipairs(ns.DB.ANIMATIONS) do
                ns.db.look, ns.db.animation, ns.db.showIcon, ns.db.border = look, animation, true, "gold"
                ns.SettingsChanged()
                ns.Alert.Test()
                runTimers()
            end
        end
        for _, font in ipairs(ns.DB.FONTS) do
            for _, outline in ipairs(ns.DB.OUTLINES) do
                ns.db.font, ns.db.outline, ns.db.flash, ns.db.countdown = font, outline, true, true
                ns.db.skills[1].color = { 0, 1, 0 }
                ns.SettingsChanged()
                ns.Alert.Test()
                runTimers()
            end
        end
        ns.db.font, ns.db.look = "skurri", "plain"
        ns.SettingsChanged()
        ns.Alert.Test()
        t.eq(lastFont, "Fonts\\SKURRI.TTF", "chosen font is used")
        ns.db.font, ns.db.outline, ns.db.flash, ns.db.countdown = "auto", "auto", false, false
        ns.SettingsChanged()
        ns.Options.Open("look")
        ns.Options.Open("sound")
    end)

    step("tour: every step forwards, back and skip", function()
        ns.Options.Toggle()
        ns.Tour.Start()
        t.eq(ns.Tour.IsRunning(), true, "tour running")
        t.eq(ns.Alert.IsMoving(), false, "not moving on step 1")
        for i = 2, ns.Tour.STEP_COUNT do
            ns.Tour.Go(i)
            t.eq(ns.Alert.IsMoving(), i == 2, "move mode only on step 2 (step " .. i .. ")")
        end
        for i = ns.Tour.STEP_COUNT - 1, 1, -1 do ns.Tour.Go(i) end
        ns.Tour.Go(2)
        ns.Tour.Finish(false)
        t.eq(ns.Alert.IsMoving(), false, "skipping on the move step locks the alert")
        t.eq(ns.db.tourDone, false, "skip does not mark the tour done")
        ns.Tour.Start()
        ns.Tour.Finish(true)
        t.eq(ns.db.tourDone, true, "finishing marks it done")
        t.eq(ns.Tour.IsRunning(), false, "tour closed")
    end)

    step("copy from another character and logout", function()
        fire("PLAYER_LOGOUT")
        t.ok(ZugAlertDB.chars["Tester-Realm"] ~= nil, "settings mirrored on logout")
        ZugAlertDB.chars["Other-Realm"] = { look = "banner", fontSize = 70 }
        t.eq(ns.OtherCharacters(), { "Other-Realm" }, "other characters listed")
        ns.CopyFrom("Other-Realm")
        t.eq(ns.db.look, "banner", "look copied")
        t.eq(#ns.db.skills, 4, "skills are this class's defaults")
        ns.Options.Open("general")
    end)

    -- A frame anchored by a corner plus a bare side gets its height from the
    -- anchors (SetHeight is ignored), which collapses list rows in the real client.
    local broken = 0
    for _, f in ipairs(frames) do
        local p = f.points
        if p and (p.TOPLEFT or p.TOPRIGHT or p.TOP) and (p.RIGHT or p.LEFT) then broken = broken + 1 end
    end
    t.eq(broken, 0, "no frame mixes a top anchor with a bare LEFT/RIGHT anchor")

    step("non-Latin client uses the locale's own font", function()
        _G.GetLocale = function() return "ruRU" end
        ns.db.look = "blizzard"
        ns.SettingsChanged()
        ns.Alert.Test()
        t.eq(lastFont, "Fonts\\LOCALE.TTF", "locale font, not Morpheus, on a non-Latin client")
        _G.GetLocale = function() return "enUS" end
        ns.Alert.Test()
        t.eq(lastFont, "Fonts\\MORPHEUS.TTF", "Morpheus on a Latin client")
        ns.db.look = "plain"
        ns.Alert.Test()
        t.eq(lastFont, "Fonts\\LOCALE.TTF", "plain look uses the locale font")
        runTimers()
    end)

    t.eq(printed[0], nil, "smoke run finished")
end
