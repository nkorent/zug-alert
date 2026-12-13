-- General tab: on/off switches, alert duration, copy and reset.
local ADDON, ns = ...
local L = ns.L
local W = ns.Options.widgets

local function Set(key)
    return function(v)
        ns.db[key] = v
        ns.SettingsChanged()
    end
end
local function Get(key)
    return function() return ns.db[key] end
end

local ZONE_LABELS = { world = L["Open world"], dungeon = L["Dungeons"], raid = L["Raids"], pvp = L["PvP"] }
local GROUP_LABELS = { solo = L["Solo"], party = L["In a party"], raid = L["In a raid"] }

-- A row of checkboxes bound to the keys of one settings table (zones, soundIn).
local function CheckRow(parent, title, y, field, keys, labels, spacing)
    local label = W.Label(parent, title, "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 0, y)
    local boxes = {}
    for i, key in ipairs(keys) do
        boxes[i] = W.Checkbox(parent, labels[key],
            function() return ns.db[field][key] end,
            function(v) ns.db[field][key] = v ns.SettingsChanged() end)
        boxes[i]:SetPoint("TOPLEFT", (i - 1) * spacing, y - 18)
    end
    return function() for _, box in ipairs(boxes) do box:Refresh() end end
end

ns.Options.RegisterTab("general", L["General"], function(parent)
    local enabled = W.Checkbox(parent, L["Enable Zug Alert"], Get("enabled"), Set("enabled"))
    enabled:SetPoint("TOPLEFT", 0, -4)

    local combat = W.Checkbox(parent, L["Only alert in combat"], Get("combatOnly"), Set("combatOnly"))
    combat:SetPoint("TOPLEFT", 0, -32)

    local lacking = W.Checkbox(parent, L["Also warn when I lack rage, mana or energy (dimmed, silent)"],
        Get("warnNoPower"), function(v)
            Set("warnNoPower")(v)
            if v then ns.Alert.Test(false, true) end
        end)
    lacking:SetPoint("TOPLEFT", 0, -60)
    local lackingPreview = W.Button(parent, L["Preview"], 70, function() ns.Alert.Test(false, true) end)
    lackingPreview:SetPoint("TOPRIGHT", 0, -58)
    W.Tooltip(lackingPreview, L["Shows what the dimmed warning looks like. The Test button always shows the normal alert."])

    local duration = W.Slider(parent, L["How long the alert stays"], 1, 10, 0.5, Get("duration"), Set("duration"),
        function(v) return ("%.1f s"):format(v) end)
    duration:SetPoint("TOPLEFT", 0, -92)

    local refreshZones = CheckRow(parent, L["Alert in"], -142, "zones", ns.DB.ZONES, ZONE_LABELS, 130)
    local refreshGroups = CheckRow(parent, L["Play the sound when I am"], -190, "soundIn", ns.DB.GROUPS, GROUP_LABELS, 130)

    local copyLabel = W.Label(parent, L["Copy settings from another character"], "GameFontNormalSmall")
    copyLabel:SetPoint("TOPLEFT", 0, -240)
    local chosen
    local copy = W.Dropdown(parent, nil, 240, function()
        local items = {}
        for _, key in ipairs(ns.OtherCharacters()) do items[#items + 1] = { value = key, text = key } end
        if #items == 0 then items[1] = { value = false, text = L["No other characters yet"] } end
        return items
    end, function() return chosen end, function(v) chosen = v end)
    copy:SetPoint("TOPLEFT", 0, -256)
    local copyButton = W.Button(parent, L["Copy"], 80, function()
        if not chosen then return end
        W.Confirm((L["Replace this character's look and sound settings with those of %s?"]):format(chosen), function()
            ns.CopyFrom(chosen)
            ns.Alert.Restyle()
            ns.Options.Refresh()
        end)
    end)
    copyButton:SetPoint("LEFT", copy, "RIGHT", 8, 0)

    -- Export / import as text
    local shareLabel = W.Label(parent, L["Share settings as text (look, sound and switches; not skills)"], "GameFontNormalSmall")
    shareLabel:SetPoint("TOPLEFT", 0, -294)
    local shared = ""
    local box = W.EditBox(parent, 340, function() return shared end, function(v) shared = v end, 4000)
    box:SetPoint("TOPLEFT", 0, -312)
    local status = W.Label(parent, "", "GameFontDisableSmall")
    status:SetPoint("TOPLEFT", 0, -338)
    local export = W.Button(parent, L["Export"], 90, function()
        shared = ns.DB.export(ns.db)
        box:SetText(shared)
        box:SetFocus()
        box:HighlightText()
        status:SetText(L["Press Ctrl+C to copy, then paste it to a friend."])
    end)
    export:SetPoint("LEFT", box, "RIGHT", 8, 0)
    local import = W.Button(parent, L["Import"], 90, function()
        local ok, reason = ns.Import(box:GetText())
        if ok then
            status:SetText(L["Imported."])
            ns.Alert.Restyle()
            ns.Options.Refresh()
        else
            status:SetText((L["Could not import: %s"]):format(reason or "?"))
        end
    end)
    import:SetPoint("LEFT", export, "RIGHT", 6, 0)

    local tour = W.Button(parent, L["Run the tour again"], 150, function()
        ns.Options.Toggle()
        if ns.Tour then ns.Tour.Start() end
    end)
    tour:SetPoint("BOTTOMLEFT", 0, 4)

    local reset = W.Button(parent, L["Reset everything"], 150, function()
        W.Confirm(L["Reset all Zug Alert settings for this character?"], function()
            ns.ResetEverything()
            ns.Alert.ResetPosition()
            ns.Options.Refresh()
        end)
    end)
    reset:SetPoint("BOTTOMRIGHT", 0, 4)

    return function()
        enabled:Refresh()
        combat:Refresh()
        lacking:Refresh()
        duration:Refresh()
        copy:Refresh()
        refreshZones()
        refreshGroups()
    end
end)
