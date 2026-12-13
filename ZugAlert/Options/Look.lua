-- Look tab: the four looks side by side, animation, size, colour, border.
local ADDON, ns = ...
local L = ns.L
local W = ns.Options.widgets

local Look = {}
ns.Options.Look = Look

Look.NAMES = {
    plain = L["Plain text"],
    blizzard = L["Blizzard"],
    banner = L["Banner"],
    icon = L["Icon + text"],
}
local ANIMATIONS = {
    { value = "slam", text = L["Slam in and pulse"] },
    { value = "shake", text = L["Slam in and shake"] },
    { value = "fade", text = L["Fade in"] },
    { value = "none", text = L["None"] },
}
local BORDERS = {
    { value = "none", text = L["No border"] },
    { value = "tooltip", text = L["Thin (tooltip)"] },
    { value = "dialog", text = L["Dialog"] },
    { value = "gold", text = L["Gold"] },
}
local FONTS = {
    { value = "auto", text = L["Automatic (matches the look)"] },
    { value = "friz", text = "Friz Quadrata" },
    { value = "morpheus", text = "Morpheus" },
    { value = "skurri", text = "Skurri" },
    { value = "arial", text = "Arial Narrow" },
}
local OUTLINES = {
    { value = "auto", text = L["Automatic (matches the look)"] },
    { value = "none", text = L["No outline"] },
    { value = "thin", text = L["Thin outline"] },
    { value = "thick", text = L["Thick outline"] },
}
local PALETTE = ns.Options.PALETTE

local function Set(key)
    return function(v)
        ns.db[key] = v
        ns.SettingsChanged()
    end
end
local function Get(key)
    return function() return ns.db[key] end
end

-- Four clickable cards, each a small still preview of one look.
-- Returns the holder frame; holder:Refresh() updates the cards.
function Look.BuildCards(parent, cardWidth, cardHeight)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(cardWidth * 4 + 18, cardHeight + 16)
    holder.cards = {}
    for i, look in ipairs(ns.DB.LOOKS) do
        local card = CreateFrame("Button", nil, holder)
        card:SetSize(cardWidth, cardHeight)
        card:SetPoint("TOPLEFT", (i - 1) * (cardWidth + 6), 0)
        card:SetClipsChildren(true)
        W.Fill(card, 0.02, 0.02, 0.03, 1)
        W.Outline(card, 0.3, 0.3, 0.32, 1)
        card.preview = ns.Alert.Attach(card, { look = look, fontSize = 44, showIcon = false })
        card.preview:SetScale(0.3)
        card.caption = W.Label(holder, Look.NAMES[look], "GameFontHighlightSmall")
        card.caption:SetPoint("TOP", card, "BOTTOM", 0, -3)
        card:SetScript("OnClick", function()
            ns.db.look = look
            ns.SettingsChanged()
            holder:Refresh()
        end)
        holder.cards[look] = card
    end
    function holder:Refresh()
        for look, card in pairs(self.cards) do
            card.preview:Restyle()
            if ns.db.look == look then
                card:SetOutlineColor(1, 0.82, 0, 1)
                card.caption:SetTextColor(1, 0.82, 0)
            else
                card:SetOutlineColor(0.3, 0.3, 0.32, 1)
                card.caption:SetTextColor(1, 1, 1)
            end
        end
    end
    return holder
end

ns.Options.RegisterTab("look", L["Look"], function(parent)
    local cards = Look.BuildCards(parent, 132, 56)
    cards:SetPoint("TOPLEFT", 0, 0)

    local animation = W.Dropdown(parent, L["Animation"], 240, ANIMATIONS, Get("animation"), Set("animation"))
    animation:SetPoint("TOPLEFT", 0, -88)

    local size = W.Slider(parent, L["Text size"], 16, 96, 2, Get("fontSize"), Set("fontSize"))
    size:SetPoint("TOPLEFT", 0, -140)

    local scale = W.Slider(parent, L["Scale"], 0.5, 3, 0.1, Get("scale"), Set("scale"),
        function(v) return ("%d%%"):format(v * 100 + 0.5) end)
    scale:SetPoint("TOPLEFT", 0, -190)

    local color = W.Swatches(parent, L["Colour"], PALETTE, Get("color"), Set("color"))
    color:SetPoint("TOPLEFT", 0, -280)

    local font = W.Dropdown(parent, L["Font"], 240, FONTS, Get("font"), Set("font"))
    font:SetPoint("TOPLEFT", 290, -88)

    local outline = W.Dropdown(parent, L["Outline"], 240, OUTLINES, Get("outline"), Set("outline"))
    outline:SetPoint("TOPLEFT", 290, -134)

    local border = W.Dropdown(parent, L["Banner border"], 240, BORDERS, Get("border"), Set("border"))
    border:SetPoint("TOPLEFT", 290, -180)

    local alpha = W.Slider(parent, L["Banner background"], 0, 1, 0.05, Get("bgAlpha"), Set("bgAlpha"),
        function(v) return ("%d%%"):format(v * 100 + 0.5) end)
    alpha:SetPoint("TOPLEFT", 290, -228)

    local icon = W.Checkbox(parent, L["Show the skill icon"], Get("showIcon"), Set("showIcon"))
    icon:SetPoint("TOPLEFT", 0, -336)

    local countdown = W.Checkbox(parent, L["Countdown bar"], Get("countdown"), Set("countdown"))
    countdown:SetPoint("TOPLEFT", 180, -336)
    W.Tooltip(countdown, L["A thin bar under the text that empties while the alert is on screen."])

    local flash = W.Checkbox(parent, L["Flash the screen edges red"], Get("flash"), Set("flash"))
    flash:SetPoint("TOPLEFT", 330, -336)

    local refreshAll
    local reset = W.Button(parent, L["Reset position"], 130, function() ns.Alert.ResetPosition() end)
    reset:SetPoint("BOTTOMLEFT", 0, 4)
    local resetLook = W.Button(parent, L["Reset look to default"], 170, function()
        W.Confirm(L["Put the alert's look back to the defaults? Skills, sound and position stay as they are."], function()
            ns.DB.resetLook(ns.db)
            ns.SettingsChanged()
            refreshAll()
        end)
    end)
    resetLook:SetPoint("BOTTOMRIGHT", 0, 4)

    refreshAll = function()
        cards:Refresh()
        animation:Refresh()
        size:Refresh()
        scale:Refresh()
        color:Refresh()
        icon:Refresh()
        border:Refresh()
        alpha:Refresh()
        font:Refresh()
        outline:Refresh()
        flash:Refresh()
        countdown:Refresh()
    end
    return refreshAll
end)
