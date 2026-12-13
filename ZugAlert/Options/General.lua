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

ns.Options.RegisterTab("general", L["General"], function(parent)
    local enabled = W.Checkbox(parent, L["Enable Zug Alert"], Get("enabled"), Set("enabled"))
    enabled:SetPoint("TOPLEFT", 0, -4)

    local combat = W.Checkbox(parent, L["Only alert in combat"], Get("combatOnly"), Set("combatOnly"))
    combat:SetPoint("TOPLEFT", 0, -36)

    local lacking = W.Checkbox(parent, L["Also warn when I lack rage, mana or energy (dimmed, silent)"],
        Get("warnNoPower"), Set("warnNoPower"))
    lacking:SetPoint("TOPLEFT", 0, -68)

    local duration = W.Slider(parent, L["How long the alert stays"], 1, 10, 0.5, Get("duration"), Set("duration"),
        function(v) return ("%.1f s"):format(v) end)
    duration:SetPoint("TOPLEFT", 0, -110)

    local copyLabel = W.Label(parent, L["Copy settings from another character"], "GameFontNormalSmall")
    copyLabel:SetPoint("TOPLEFT", 0, -172)
    local chosen
    local copy = W.Dropdown(parent, nil, 240, function()
        local items = {}
        for _, key in ipairs(ns.OtherCharacters()) do items[#items + 1] = { value = key, text = key } end
        if #items == 0 then items[1] = { value = false, text = L["No other characters yet"] } end
        return items
    end, function() return chosen end, function(v) chosen = v end)
    copy:SetPoint("TOPLEFT", 0, -190)
    local copyButton = W.Button(parent, L["Copy"], 80, function()
        if not chosen then return end
        W.Confirm((L["Replace this character's look and sound settings with those of %s?"]):format(chosen), function()
            ns.CopyFrom(chosen)
            ns.Alert.Restyle()
            ns.Options.Refresh()
        end)
    end)
    copyButton:SetPoint("LEFT", copy, "RIGHT", 8, 0)
    local copyNote = W.Label(parent, L["Skills are not copied: each class has its own."], "GameFontDisableSmall")
    copyNote:SetPoint("TOPLEFT", 0, -220)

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
    end
end)
