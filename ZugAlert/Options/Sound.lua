-- Sound tab: pick the battle cry, with a play button for every choice.
local ADDON, ns = ...
local L = ns.L
local W = ns.Options.widgets

local SoundTab = {}
ns.Options.Sound = SoundTab

local ROW = 24
local CHANNELS = {
    { value = "Master", text = L["Master (heard even with effects muted)"] },
    { value = "SFX", text = L["Sound effects"] },
    { value = "Dialog", text = L["Dialog"] },
}

local function Same(a, b)
    return a.kind == b.kind and a.id == b.id
end

-- Rows to offer: { header = text } or { choice = soundChoice, text = label }.
-- ownOnly leaves out other races (used by the tour).
function SoundTab.Rows(ownOnly)
    local rows = {}
    rows[#rows + 1] = { header = L["Your race"] }
    rows[#rows + 1] = { choice = { kind = "race" }, text = L["Your race's battle shouts (random)"] }
    local others, neutral = {}, {}
    for _, c in ipairs(ns.Sound.choices(ns.race, ns.sex)) do
        local row = { choice = { kind = "set", id = c.id }, text = c.label }
        if c.soundKit then
            neutral[#neutral + 1] = row
        elseif c.race == ns.race and c.sex == ns.sex then
            rows[#rows + 1] = row
        else
            others[#others + 1] = row
        end
    end
    if not ownOnly then
        rows[#rows + 1] = { header = L["Other races"] }
        for _, row in ipairs(others) do rows[#rows + 1] = row end
    end
    rows[#rows + 1] = { header = L["Game sounds"] }
    for _, row in ipairs(neutral) do rows[#rows + 1] = row end
    rows[#rows + 1] = { choice = { kind = "none" }, text = L["No sound"] }
    return rows
end

-- A scrolling list of sound choices with radio marks and play buttons.
-- Returns the scroll frame; scroll:Refresh() redraws it.
function SoundTab.BuildList(parent, ownOnly)
    local scroll = W.Scroll(parent)
    local rows, lines = {}, {}

    local function line(i)
        local f = lines[i]
        if f then return f end
        f = CreateFrame("Button", nil, scroll.content)
        f:SetHeight(ROW)
        f.hl = f:CreateTexture(nil, "HIGHLIGHT")
        f.hl:SetAllPoints()
        f.hl:SetColorTexture(1, 1, 1, 0.1)
        -- The game's radio button art: left quarter empty, second quarter filled.
        f.mark = f:CreateTexture(nil, "ARTWORK")
        f.mark:SetSize(16, 16)
        f.mark:SetPoint("LEFT", 6, 0)
        f.mark:SetTexture("Interface\\Buttons\\UI-RadioButton")
        f.text = W.Label(f, "")
        f.text:SetPoint("LEFT", 28, 0)
        f.play = W.Button(f, L["Play"], 50, nil)
        f.play:SetPoint("RIGHT", -6, 0)
        lines[i] = f
        return f
    end

    function scroll:Refresh()
        rows = SoundTab.Rows(ownOnly)
        for i, row in ipairs(rows) do
            local f = line(i)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
            f:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW)
            if row.header then
                f.text:SetText(row.header)
                f.text:SetTextColor(1, 0.82, 0)
                f.text:SetPoint("LEFT", 4, 0)
                f.mark:Hide()
                f.play:Hide()
                f.hl:SetAlpha(0)
                f:SetScript("OnClick", nil)
            else
                f.text:SetText(row.text)
                f.text:SetTextColor(1, 1, 1)
                f.text:SetPoint("LEFT", 28, 0)
                if Same(row.choice, ns.db.sound) then
                    f.mark:SetTexCoord(0.25, 0.5, 0, 1)
                else
                    f.mark:SetTexCoord(0, 0.25, 0, 1)
                end
                f.mark:Show()
                f.play:SetShown(row.choice.kind ~= "none")
                f.hl:SetAlpha(1)
                f.play:SetScript("OnClick", function() ns.Sound.play(row.choice) end)
                f:SetScript("OnClick", function()
                    ns.db.sound = ns.DB.copy(row.choice)
                    ns.Sound.play(row.choice)
                    ns.SettingsChanged()
                    scroll:Refresh()
                end)
            end
            f:Show()
        end
        for i = #rows + 1, #lines do lines[i]:Hide() end
        self:SetContentHeight(#rows * ROW)
    end
    return scroll
end

ns.Options.RegisterTab("sound", L["Sound"], function(parent)
    local header = W.Label(parent, L["The voice you hear when an alert fires. Click a row to choose it."], "GameFontDisableSmall")
    header:SetPoint("TOPLEFT", 0, 0)

    local list = SoundTab.BuildList(parent, false)
    list:SetPoint("TOPLEFT", 0, -18)
    list:SetPoint("BOTTOMRIGHT", 0, 50)

    local channel = W.Dropdown(parent, L["Sound channel"], 300, CHANNELS,
        function() return ns.db.channel end,
        function(v) ns.db.channel = v ns.SettingsChanged() end)
    channel:SetPoint("BOTTOMLEFT", 0, 2)

    return function()
        list:Refresh()
        channel:Refresh()
    end
end)
