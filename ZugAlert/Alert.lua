-- The on-screen alert: one frame, four looks, three animations, drag to move.
-- The same building code makes the real alert and the small previews in the
-- settings window, so a preview always shows what you get.
local ADDON, ns = ...
local L = ns.L

local Alert = {}
ns.Alert = Alert

-- The game's own text font for this language: it can draw localized skill
-- names. Morpheus only has Latin letters, so it is used on Latin clients only.
local function DefaultFont()
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end
local FONT_BLIZZARD = "Fonts\\MORPHEUS.TTF"
local NON_LATIN = { ruRU = true, koKR = true, zhCN = true, zhTW = true }
local FONT_FILES = {
    friz = "Fonts\\FRIZQT__.TTF",
    morpheus = "Fonts\\MORPHEUS.TTF",
    skurri = "Fonts\\SKURRI.TTF",
    arial = "Fonts\\ARIALN.TTF",
}
local OUTLINE_FLAGS = { none = "", thin = "OUTLINE", thick = "THICKOUTLINE" }
local DEFAULT_RED = { 1, 0.1, 0.1 }
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.65, 0.65, 0.65 }
local BORDERS = {
    tooltip = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16 },
    dialog = { edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32 },
    gold = { edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 32 },
}

local View = {}
View.__index = View

-- parent: frame to live in. overrides: settings forced for this view (previews).
local function NewView(parent, overrides)
    local self = setmetatable({ overrides = overrides or {} }, View)

    local outer = CreateFrame("Frame", nil, parent)
    outer:SetSize(300, 60)
    outer:Hide()
    self.frame = outer

    -- Everything visible sits in `inner`, so the pulse (on inner) and the
    -- slam-in (on outer) never animate the same object.
    local inner = CreateFrame("Frame", nil, outer)
    inner:SetAllPoints()
    self.inner = inner

    self.bg = inner:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:Hide()

    if BackdropTemplateMixin then
        self.border = CreateFrame("Frame", nil, inner, "BackdropTemplate")
        self.border:SetPoint("TOPLEFT", -6, 6)
        self.border:SetPoint("BOTTOMRIGHT", 6, -6)
        self.border:Hide()
    end

    self.icon = inner:CreateTexture(nil, "ARTWORK")
    self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    self.icon:Hide()

    self.text = inner:CreateFontString(nil, "OVERLAY")
    self.text:SetFont(DefaultFont(), 44, "THICKOUTLINE")

    local slam = outer:CreateAnimationGroup()
    local grow = slam:CreateAnimation("Scale")
    grow:SetScaleFrom(2.2, 2.2)
    grow:SetScaleTo(1, 1)
    grow:SetDuration(0.18)
    grow:SetSmoothing("OUT")
    local slamFade = slam:CreateAnimation("Alpha")
    slamFade:SetFromAlpha(0)
    slamFade:SetToAlpha(1)
    slamFade:SetDuration(0.12)
    self.slam = slam

    local fade = outer:CreateAnimationGroup()
    local fadeIn = fade:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(0.25)
    self.fade = fade

    -- Thin bar under the text that empties while the alert is up.
    self.bar = inner:CreateTexture(nil, "ARTWORK")
    self.bar:SetHeight(4)
    self.bar:SetPoint("TOPLEFT", inner, "BOTTOMLEFT", 0, -4)
    self.bar:SetPoint("TOPRIGHT", inner, "BOTTOMRIGHT", 0, -4)
    self.bar:Hide()
    local drain = self.bar:CreateAnimationGroup()
    local shrink = drain:CreateAnimation("Scale")
    shrink:SetScaleFrom(1, 1)
    shrink:SetScaleTo(0.001, 1)
    shrink:SetOrigin("LEFT", 0, 0)
    shrink:SetDuration(2.5)
    self.drain, self.shrink = drain, shrink

    -- Shake: quick left-right jolts that add up to no movement.
    local shake = inner:CreateAnimationGroup()
    shake:SetLooping("REPEAT")
    for order, x in ipairs({ 7, -14, 14, -7 }) do
        local jolt = shake:CreateAnimation("Translation")
        jolt:SetOffset(x, 0)
        jolt:SetDuration(0.04)
        jolt:SetOrder(order)
    end
    self.shake = shake

    local pulse = inner:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local dim = pulse:CreateAnimation("Alpha")
    dim:SetFromAlpha(1)
    dim:SetToAlpha(0.55)
    dim:SetDuration(0.45)
    dim:SetSmoothing("IN_OUT")
    self.pulse = pulse

    return self
end

function View:Setting(key)
    local v = self.overrides[key]
    if v ~= nil then return v end
    return ns.db[key]
end

local function SameColor(a, b)
    return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- Applies look, font, colours and layout for the current text and icon.
function View:Layout()
    local look = self:Setting("look")
    local size = self:Setting("fontSize")
    local color = self:Setting("color")

    local base = DefaultFont()
    local font, flags = base, "THICKOUTLINE"
    if look == "blizzard" then
        flags = "OUTLINE"
        if not NON_LATIN[GetLocale()] then font = FONT_BLIZZARD end
        if SameColor(color, DEFAULT_RED) then color = GOLD end
    elseif look == "banner" then
        flags = "OUTLINE"
    end
    -- Set the always-present font first: if the special one is missing in this
    -- client, the second call fails and the default stays, at the right size.
    self.text:SetFont(base, size, flags)
    if font ~= base then self.text:SetFont(font, size, flags) end
    if look == "blizzard" then
        self.text:SetShadowColor(0, 0, 0, 1)
        self.text:SetShadowOffset(2, -2)
    else
        self.text:SetShadowOffset(0, 0)
    end
    -- The user's own font and outline win over what the look would pick.
    font = FONT_FILES[self:Setting("font")] or font
    flags = OUTLINE_FLAGS[self:Setting("outline")] or flags
    self.text:SetFont(base, size, flags)
    if font ~= base then self.text:SetFont(font, size, flags) end
    if self.colorOverride then color = self.colorOverride end
    if self.dimmed then color = GREY end
    self.bar:SetColorTexture(color[1], color[2], color[3], 0.9)
    self.text:SetTextColor(color[1], color[2], color[3])

    local showIcon = (look == "icon" or self:Setting("showIcon")) and self.iconTexture ~= nil
    local pad = look == "banner" and size * 0.5 or 0
    local iconSize = size * 1.1
    local textWidth = self.text:GetStringWidth() or 0
    local width = textWidth + pad * 2 + (showIcon and (iconSize + 10) or 0)
    local height = math.max(size, showIcon and iconSize or 0) + pad

    self.frame:SetSize(math.max(width, 40), math.max(height, 20))
    self.text:ClearAllPoints()
    self.icon:ClearAllPoints()
    if showIcon then
        self.icon:SetTexture(self.iconTexture)
        self.icon:SetSize(iconSize, iconSize)
        self.icon:SetPoint("LEFT", self.inner, "LEFT", pad, 0)
        self.text:SetPoint("LEFT", self.icon, "RIGHT", 10, 0)
        self.icon:Show()
    else
        self.text:SetPoint("CENTER")
        self.icon:Hide()
    end

    if look == "banner" then
        self.bg:SetColorTexture(0, 0, 0, self:Setting("bgAlpha"))
        self.bg:Show()
    else
        self.bg:Hide()
    end
    if self.border then
        local border = look == "banner" and BORDERS[self:Setting("border")]
        if border then
            self.border:SetBackdrop({ edgeFile = border.edgeFile, edgeSize = border.edgeSize })
            self.border:Show()
        else
            self.border:Hide()
        end
    end
end

function View:StopAnimations()
    self.slam:Stop()
    self.fade:Stop()
    self.pulse:Stop()
    self.shake:Stop()
    self.drain:Stop()
    self.inner:SetAlpha(1)
end

-- animate = false shows it still (used while moving and in look cards).
-- color: optional { r, g, b } for this alert only (a skill's own colour).
function View:Show(text, spellId, dimmed, animate, color)
    self.dimmed = dimmed and true or false
    self.colorOverride = color
    self.iconTexture = spellId and ns.plain(C_Spell.GetSpellTexture(spellId)) or nil
    self.text:SetText(text)
    self:Layout()
    self:StopAnimations()
    -- Dimming sits on `inner`; the fade-in animates `frame`. Two objects, so
    -- the fade cannot flash a dimmed alert to full brightness.
    self.frame:SetAlpha(1)
    self.inner:SetAlpha(self.dimmed and 0.45 or 1)
    self.bar:SetShown(self:Setting("countdown") and not self.dimmed)
    self.frame:Show()
    if animate == false then return end

    if self.bar:IsShown() then
        self.shrink:SetDuration(ns.db.duration)
        self.drain:Play()
    end
    local animation = self:Setting("animation")
    if self.dimmed then
        if animation ~= "none" then self.fade:Play() end
    elseif animation == "slam" then
        self.slam:Play()
        self.pulse:Play()
    elseif animation == "shake" then
        self.slam:Play()
        self.shake:Play()
    elseif animation == "fade" then
        self.fade:Play()
    end
end

function View:Hide()
    self:StopAnimations()
    self.frame:Hide()
end

function View:Restyle()
    if self.frame:IsShown() then self:Layout() end
end

----------------------------------------------------------------------------
-- The real alert
----------------------------------------------------------------------------

local main
local moving = false
local testing = false
local current   -- { text, spellId, dimmed } of the alert the tracker wants shown

-- A skill to show in tests, previews and move mode.
function Alert.Sample()
    for _, item in ipairs(ns.Tracker.list) do
        if item.on then return item.entry.text, item.id, item.entry.color end
    end
    local first = ns.Tracker.list[1]
    if first then return first.entry.text, first.id, first.entry.color end
    return L["ZUG ZUG!"], nil, nil
end

local function ApplyPosition()
    local p = ns.db.pos
    main.frame:ClearAllPoints()
    main.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    main.frame:SetScale(ns.db.scale)
end

local function OnScreen()
    local x, y = main.frame:GetCenter()
    if not x or not y then return false end
    local scale = main.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    x, y = x * scale, y * scale
    return x >= 0 and x <= UIParent:GetWidth() and y >= 0 and y <= UIParent:GetHeight()
end

function Alert.ResetPosition()
    ns.db.pos = ns.DB.defaults().pos
    ApplyPosition()
end

function Alert.Init()
    main = NewView(UIParent)
    local f = main.frame
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if moving then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint(1)
        if point then ns.db.pos = { point, relPoint, x, y } end
    end)
    f:SetScript("OnMouseUp", function(_, button)
        if moving and button == "RightButton" then Alert.SetMoving(false) end
    end)

    main.moveBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    main.moveBg:SetPoint("TOPLEFT", -12, 12)
    main.moveBg:SetPoint("BOTTOMRIGHT", 12, -12)
    main.moveBg:SetColorTexture(0, 0, 0, 0.6)
    main.moveBg:Hide()
    main.moveHint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    main.moveHint:SetPoint("TOP", f, "BOTTOM", 0, -14)
    main.moveHint:SetText(L["Drag to move. Right-click to lock."])
    main.moveHint:Hide()

    ApplyPosition()
    -- A saved spot can end up off screen after a resolution change.
    main.frame:Show()
    if not OnScreen() then Alert.ResetPosition() end
    main.frame:Hide()

    ns.On("SETTINGS_CHANGED", Alert.Restyle)
end

-- A short red pulse around the screen edges (the game's low-health vignette).
local flash
local function Flash()
    if not ns.db.flash then return end
    if not flash then
        flash = CreateFrame("Frame", nil, UIParent)
        flash:SetAllPoints()
        flash:SetFrameStrata("BACKGROUND")
        local tex = flash:CreateTexture(nil, "BACKGROUND")
        tex:SetAllPoints()
        tex:SetTexture("Interface\\FullScreenTextures\\LowHealth")
        tex:SetBlendMode("ADD")
        flash.fade = flash:CreateAnimationGroup()
        local out = flash.fade:CreateAnimation("Alpha")
        out:SetFromAlpha(1)
        out:SetToAlpha(0)
        out:SetDuration(0.6)
        out:SetSmoothing("OUT")
        flash.fade:SetScript("OnFinished", function() flash:Hide() end)
    end
    flash:Show()
    flash.fade:Stop()
    flash.fade:Play()
end

function Alert.Start(entry, spellId, dimmed)
    current = { entry.text, spellId, dimmed, entry.color }
    if moving or testing then return end
    main:Show(entry.text, spellId, dimmed, nil, entry.color)
    if not dimmed then Flash() end
end

-- For diagnostics: is the alert frame really on screen, and how opaque.
function Alert.State()
    return main.frame:IsVisible(), main.frame:GetEffectiveAlpha()
end

function Alert.Stop()
    current = nil
    if moving or testing then return end
    main:Hide()
end

-- Puts back whatever the tracker wants after a test or move ends.
local function Resume()
    if current then
        main:Show(current[1], current[2], current[3], false, current[4])
    else
        main:Hide()
    end
end

local testToken = 0
-- dimmed = true previews the "you lack rage" variant: greyed, silent, no flash.
function Alert.Test(withSound, dimmed)
    if moving then return end
    local text, spellId, color = Alert.Sample()
    testing = true
    testToken = testToken + 1
    local token = testToken
    main:Show(text, spellId, dimmed, nil, color)
    if not dimmed then
        Flash()
        if withSound ~= false then ns.Sound.play() end
    end
    C_Timer.After(ns.db.duration, function()
        if token ~= testToken then return end
        testing = false
        if not moving then Resume() end
    end)
end

function Alert.IsMoving()
    return moving
end

function Alert.SetMoving(on)
    on = on and true or false
    if on == moving then return end
    moving = on
    testing = false
    testToken = testToken + 1
    main.frame:EnableMouse(on)
    main.moveBg:SetShown(on)
    main.moveHint:SetShown(on)
    if on then
        local text, spellId, color = Alert.Sample()
        main:Show(text, spellId, false, false, color)
    else
        Resume()
    end
    ns.Fire("MOVE_MODE", on)
end

function Alert.Restyle()
    if not main then return end
    main.frame:SetScale(ns.db.scale)
    if moving then
        local text, spellId, color = Alert.Sample()
        main:Show(text, spellId, false, false, color)
    else
        main:Restyle()
    end
end

-- A still copy of the alert inside `parent`, for settings and tour previews.
-- `overrides` forces settings for this copy, e.g. { look = "banner" }.
function Alert.Attach(parent, overrides)
    local view = NewView(parent, overrides)
    view.frame:SetPoint("CENTER")
    local preview = {}
    function preview:Show(animate)
        local text, spellId, color = Alert.Sample()
        view:Show(text, spellId, false, animate == true, color)
    end
    function preview:Restyle()
        self:Show(false)
    end
    function preview:SetScale(scale)
        view.frame:SetScale(scale)
    end
    return preview
end
