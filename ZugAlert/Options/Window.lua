-- Settings window: shell, tabs, live preview and the small widget kit the tabs
-- use. Widgets are built from plain frames and textures (no Blizzard widget
-- templates), so they do not depend on which templates this client ships.
local ADDON, ns = ...
local L = ns.L

local Options = { tabs = {}, order = {} }
ns.Options = Options

local W = {}
Options.widgets = W

local WIDTH, HEIGHT = 580, 600
Options.PALETTE = {
    { 1, 0.1, 0.1 }, { 1, 0.5, 0 }, { 1, 0.82, 0 }, { 1, 1, 1 },
    { 0.3, 1, 0.3 }, { 0.25, 0.78, 0.92 }, { 0.64, 0.21, 0.93 }, { 1, 0.41, 0.71 },
}
local ACCENT = { 1, 0.82, 0 }

----------------------------------------------------------------------------
-- Widget kit
----------------------------------------------------------------------------

local function Fill(frame, r, g, b, a, layer)
    local tex = frame:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetAllPoints()
    tex:SetColorTexture(r, g, b, a)
    return tex
end

-- 1px outline around a frame.
local function Outline(frame, r, g, b, a)
    local edges = {}
    for i = 1, 4 do
        edges[i] = frame:CreateTexture(nil, "BORDER")
        edges[i]:SetColorTexture(r, g, b, a)
    end
    edges[1]:SetPoint("TOPLEFT") edges[1]:SetPoint("TOPRIGHT") edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT") edges[2]:SetPoint("BOTTOMRIGHT") edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT") edges[3]:SetPoint("BOTTOMLEFT") edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT") edges[4]:SetPoint("BOTTOMRIGHT") edges[4]:SetWidth(1)
    function frame:SetOutlineColor(r2, g2, b2, a2)
        for _, e in ipairs(edges) do e:SetColorTexture(r2, g2, b2, a2 or 1) end
    end
    return edges
end
W.Fill, W.Outline = Fill, Outline

function W.Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    return fs
end

function W.Tooltip(frame, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function W.Button(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 110, 24)
    b.bg = Fill(b, 0.22, 0.22, 0.24, 1)
    Outline(b, 0.45, 0.45, 0.48, 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        if onClick then onClick(self) end
    end)
    function b:SetLabel(text) self.label:SetText(text) end
    function b:SetActive(active)
        if active then
            self.bg:SetColorTexture(0.45, 0.33, 0.05, 1)
            self:SetOutlineColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        else
            self.bg:SetColorTexture(0.22, 0.22, 0.24, 1)
            self:SetOutlineColor(0.45, 0.45, 0.48, 1)
        end
    end
    function b:SetEnabledLook(enabled)
        self:SetEnabled(enabled)
        self:SetAlpha(enabled and 1 or 0.4)
    end
    return b
end

-- get() -> boolean, set(boolean)
function W.Checkbox(parent, label, get, set)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(20, 20)
    Fill(c, 0.08, 0.08, 0.09, 1)
    Outline(c, 0.5, 0.5, 0.52, 1)
    c.check = c:CreateTexture(nil, "ARTWORK")
    c.check:SetPoint("TOPLEFT", 3, -3)
    c.check:SetPoint("BOTTOMRIGHT", -3, 3)
    c.check:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    if label and label ~= "" then
        c.label = W.Label(c, label)
        c.label:SetPoint("LEFT", c, "RIGHT", 8, 0)
        c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 8), 0, 0)
    end
    function c:Refresh() self.check:SetShown(get() and true or false) end
    c:SetScript("OnClick", function(self)
        set(not get())
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        self:Refresh()
    end)
    c:Refresh()
    return c
end

-- get() -> number, set(number); format(value) -> text shown beside the label
function W.Slider(parent, label, min, max, step, get, set, format)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(240, 38)
    holder.label = W.Label(holder, label, "GameFontNormalSmall")
    holder.label:SetPoint("TOPLEFT")
    holder.value = W.Label(holder, "", "GameFontHighlightSmall")
    holder.value:SetPoint("TOPRIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("BOTTOMLEFT")
    s:SetPoint("BOTTOMRIGHT")
    s:SetHeight(16)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT") track:SetPoint("RIGHT") track:SetHeight(4)
    track:SetColorTexture(0.3, 0.3, 0.32, 1)
    local thumb = s:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    s:SetThumbTexture(thumb)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouse(true)
    s:EnableMouseWheel(true)

    local function show(v)
        holder.value:SetText(format and format(v) or tostring(v))
    end
    local busy = false
    s:SetScript("OnValueChanged", function(_, value)
        if busy then return end
        value = math.floor(value / step + 0.5) * step
        show(value)
        if value ~= get() then set(value) end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(min, math.min(max, self:GetValue() + delta * step)))
    end)
    function holder:Refresh()
        busy = true
        s:SetValue(get())
        busy = false
        show(get())
    end
    holder:Refresh()
    return holder
end

-- One shared popup list for all dropdowns.
local popup
local function Popup()
    if popup then return popup end
    popup = CreateFrame("Frame", nil, UIParent)
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:EnableMouse(true)
    Fill(popup, 0.1, 0.1, 0.11, 0.98)
    Outline(popup, 0.5, 0.5, 0.52, 1)
    popup.rows = {}
    popup:Hide()
    return popup
end

function W.ClosePopup()
    if popup then popup:Hide() popup.owner = nil end
end

-- items: array of { value = any, text = string } or a function returning one.
-- get() -> value, set(value)
function W.Dropdown(parent, label, width, items, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, label and 40 or 24)
    if label then
        holder.label = W.Label(holder, label, "GameFontNormalSmall")
        holder.label:SetPoint("TOPLEFT")
    end
    local b = W.Button(holder, "", width)
    b:SetPoint("BOTTOMLEFT")
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 8, 0)
    b.label:SetPoint("RIGHT", -18, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    local arrow = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetText("v")

    local function list()
        return type(items) == "function" and items() or items
    end
    local function same(a, b2)
        if type(a) == "table" and type(b2) == "table" then return a.kind == b2.kind and a.id == b2.id end
        return a == b2
    end
    function holder:Refresh()
        local current = get()
        local text = ""
        for _, item in ipairs(list()) do
            if same(item.value, current) then text = item.text break end
        end
        b.label:SetText(text)
    end
    b:SetScript("OnClick", function(self)
        local p = Popup()
        if p:IsShown() and p.owner == holder then W.ClosePopup() return end
        local entries = list()
        local rowHeight, maxRows = 20, 14
        local shown = math.min(#entries, maxRows)
        p.owner = holder
        p.offset = 0
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        p:SetSize(math.max(width, 200), shown * rowHeight + 6)

        local function draw()
            for i = 1, maxRows do
                local row = p.rows[i]
                if not row then
                    row = CreateFrame("Button", nil, p)
                    row:SetHeight(rowHeight)
                    local hl = row:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetAllPoints()
                    hl:SetColorTexture(1, 1, 1, 0.15)
                    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.text:SetPoint("LEFT", 8, 0)
                    row.text:SetPoint("RIGHT", -8, 0)
                    row.text:SetJustifyH("LEFT")
                    row.text:SetWordWrap(false)
                    p.rows[i] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 3, -3 - (i - 1) * rowHeight)
                row:SetPoint("TOPRIGHT", -3, -3 - (i - 1) * rowHeight)
                local entry = entries[i + p.offset]
                if i <= shown and entry then
                    row.text:SetText(entry.text)
                    if same(entry.value, get()) then
                        row.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
                    else
                        row.text:SetTextColor(1, 1, 1)
                    end
                    row:SetScript("OnClick", function()
                        set(entry.value)
                        holder:Refresh()
                        W.ClosePopup()
                    end)
                    row:Show()
                else
                    row:Hide()
                end
            end
        end
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel", function(_, delta)
            p.offset = math.max(0, math.min(#entries - shown, p.offset - delta * 3))
            draw()
        end)
        draw()
        p:Show()
    end)
    holder:Refresh()
    return holder
end

-- get() -> text, set(text)
function W.EditBox(parent, width, get, set, maxLetters)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(width, 22)
    e:SetAutoFocus(false)
    e:EnableMouse(true)
    e:SetFontObject("GameFontHighlightSmall")
    e:SetTextInsets(6, 6, 0, 0)
    e:SetMaxLetters(maxLetters or 40)
    Fill(e, 0.06, 0.06, 0.07, 1)
    Outline(e, 0.4, 0.4, 0.42, 1)
    local function commit(self)
        local text = self:GetText()
        if text ~= get() then set(text) end
    end
    e:SetScript("OnEnterPressed", function(self) commit(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", commit)
    e:SetScript("OnEscapePressed", function(self) self:SetText(get() or "") self:ClearFocus() end)
    function e:Refresh() self:SetText(get() or "") self:SetCursorPosition(0) end
    e:Refresh()
    return e
end

-- palette: array of { r, g, b }; get() -> { r, g, b }, set({ r, g, b })
function W.Swatches(parent, label, palette, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(#palette * 26, 42)
    holder.label = W.Label(holder, label, "GameFontNormalSmall")
    holder.label:SetPoint("TOPLEFT")
    holder.buttons = {}
    for i, color in ipairs(palette) do
        local b = CreateFrame("Button", nil, holder)
        b:SetSize(22, 22)
        b:SetPoint("BOTTOMLEFT", (i - 1) * 26, 0)
        Fill(b, color[1], color[2], color[3], 1)
        Outline(b, 0, 0, 0, 1)
        b:SetScript("OnClick", function()
            set({ color[1], color[2], color[3] })
            holder:Refresh()
        end)
        holder.buttons[i] = b
    end
    -- "Custom" opens the game's colour picker, when this client has one.
    if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
        local custom = W.Button(holder, L["Custom..."], 80, function()
            local c = get()
            local before = { c[1], c[2], c[3] }
            ColorPickerFrame:SetupColorPickerAndShow({
                r = c[1], g = c[2], b = c[3], hasOpacity = false,
                swatchFunc = function()
                    local r, g, b = ColorPickerFrame:GetColorRGB()
                    set({ r, g, b })
                    holder:Refresh()
                end,
                cancelFunc = function()
                    set(before)
                    holder:Refresh()
                end,
            })
        end)
        custom:SetPoint("BOTTOMLEFT", #palette * 26 + 6, 0)
        holder:SetWidth(#palette * 26 + 90)
        holder.sample = CreateFrame("Frame", nil, holder)
        holder.sample:SetSize(22, 22)
        holder.sample:SetPoint("LEFT", custom, "RIGHT", 6, 0)
        holder.sample.fill = Fill(holder.sample, 1, 1, 1, 1)
        Outline(holder.sample, 0, 0, 0, 1)
    end
    function holder:Refresh()
        local current = get()
        if self.sample then self.sample.fill:SetColorTexture(current[1], current[2], current[3], 1) end
        for i, color in ipairs(palette) do
            local on = math.abs(color[1] - current[1]) < 0.01 and math.abs(color[2] - current[2]) < 0.01
                and math.abs(color[3] - current[3]) < 0.01
            if on then self.buttons[i]:SetOutlineColor(1, 1, 1, 1) else self.buttons[i]:SetOutlineColor(0, 0, 0, 1) end
        end
    end
    holder:Refresh()
    return holder
end

-- A mouse-wheel scrolled area. Returns the scroll frame; put content in .content
-- and call :SetContentHeight(h) after laying it out.
function W.Scroll(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    scroll.content = content
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
    end)
    scroll:SetScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)
    function scroll:SetContentHeight(height)
        content:SetWidth(self:GetWidth())
        content:SetHeight(math.max(height, 1))
        local range = math.max(0, height - self:GetHeight())
        if self:GetVerticalScroll() > range then self:SetVerticalScroll(range) end
    end
    return scroll
end

-- Yes/No question inside our own small dialog.
local confirm
function W.Confirm(text, onYes)
    if not confirm then
        confirm = CreateFrame("Frame", nil, UIParent)
        confirm:SetFrameStrata("FULLSCREEN_DIALOG")
        confirm:SetSize(360, 130)
        confirm:SetPoint("CENTER", 0, 120)
        confirm:EnableMouse(true)
        Fill(confirm, 0.08, 0.08, 0.09, 0.98)
        Outline(confirm, ACCENT[1], ACCENT[2], ACCENT[3], 1)
        confirm.text = W.Label(confirm, "")
        confirm.text:SetPoint("TOPLEFT", 16, -16)
        confirm.text:SetPoint("TOPRIGHT", -16, -16)
        confirm.text:SetJustifyH("CENTER")
        confirm.yes = W.Button(confirm, L["Yes"], 100)
        confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -6, 14)
        confirm.no = W.Button(confirm, L["No"], 100, function() confirm:Hide() end)
        confirm.no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 6, 14)
    end
    confirm.text:SetText(text)
    confirm.yes:SetScript("OnClick", function()
        confirm:Hide()
        onYes()
    end)
    confirm:Show()
end

----------------------------------------------------------------------------
-- Window
----------------------------------------------------------------------------

local window, preview, activeTab

-- buildFn(parent) creates the tab's content once and returns refresh().
function Options.RegisterTab(name, title, buildFn)
    Options.tabs[name] = { name = name, title = title, build = buildFn }
    Options.order[#Options.order + 1] = name
end

local function SelectTab(name)
    W.ClosePopup()
    activeTab = name
    for _, tabName in ipairs(Options.order) do
        local tab = Options.tabs[tabName]
        tab.button:SetActive(tabName == name)
        if tabName == name then
            if not tab.frame then
                tab.frame = CreateFrame("Frame", nil, window.body)
                tab.frame:SetAllPoints()
                tab.refresh = tab.build(tab.frame)
            end
            tab.frame:Show()
            if tab.refresh then tab.refresh() end
        elseif tab.frame then
            tab.frame:Hide()
        end
    end
end

function Options.Refresh()
    if not window or not window:IsShown() then return end
    preview:Restyle()
    local tab = Options.tabs[activeTab]
    if tab and tab.refresh then tab.refresh() end
end

local function Build()
    window = CreateFrame("Frame", "ZugAlertOptionsFrame", UIParent)
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetScript("OnHide", function()
        W.ClosePopup()
        if ns.Alert.IsMoving() and not (ns.Tour and ns.Tour.IsRunning()) then ns.Alert.SetMoving(false) end
    end)
    Fill(window, 0.07, 0.07, 0.08, 0.96)
    Outline(window, 0.5, 0.5, 0.52, 1)
    tinsert(UISpecialFrames, "ZugAlertOptionsFrame")

    local title = W.Label(window, "Zug Alert", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)

    local close = W.Button(window, "X", 24, function() window:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)
    local tour = W.Button(window, L["Tour"], 70, function()
        window:Hide()
        if ns.Tour then ns.Tour.Start() end
    end)
    tour:SetPoint("RIGHT", close, "LEFT", -6, 0)

    -- Tabs
    local previous
    for _, name in ipairs(Options.order) do
        local tab = Options.tabs[name]
        tab.button = W.Button(window, tab.title, 100, function() SelectTab(name) end)
        if previous then
            tab.button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        else
            tab.button:SetPoint("TOPLEFT", 16, -44)
        end
        previous = tab.button
    end

    -- Live preview
    local strip = CreateFrame("Frame", nil, window)
    strip:SetPoint("TOPLEFT", 16, -78)
    strip:SetPoint("TOPRIGHT", -16, -78)
    strip:SetHeight(84)
    strip:SetClipsChildren(true)
    Fill(strip, 0.02, 0.02, 0.03, 1)
    Outline(strip, 0.3, 0.3, 0.32, 1)
    local stage = CreateFrame("Frame", nil, strip)
    stage:SetPoint("TOPLEFT")
    stage:SetPoint("BOTTOMRIGHT", -100, 0)
    preview = ns.Alert.Attach(stage)
    preview:SetScale(0.6)

    local test = W.Button(strip, L["Test"], 84, function()
        preview:Show(true)
        ns.Alert.Test()
    end)
    test:SetPoint("TOPRIGHT", -8, -12)
    W.Tooltip(test, L["Plays the alert with sound, exactly as it will appear in combat."])
    local move = W.Button(strip, L["Move"], 84, function()
        ns.Alert.SetMoving(not ns.Alert.IsMoving())
    end)
    move:SetPoint("TOP", test, "BOTTOM", 0, -8)
    W.Tooltip(move, L["Shows the alert on screen so you can drag it. Click again to lock it."])
    ns.On("MOVE_MODE", function(on)
        move:SetLabel(on and L["Lock"] or L["Move"])
        move:SetActive(on)
    end)

    window.body = CreateFrame("Frame", nil, window)
    window.body:SetPoint("TOPLEFT", 16, -174)
    window.body:SetPoint("BOTTOMRIGHT", -16, 14)

    ns.On("SETTINGS_CHANGED", function()
        if window:IsShown() then preview:Restyle() end
    end)
    window:Hide()
end

function Options.Open(tabName)
    if not window then Build() end
    window:Show()
    SelectTab(tabName or activeTab or Options.order[1])
    preview:Restyle()
end

function Options.Toggle()
    if window and window:IsShown() then window:Hide() else Options.Open() end
end

function Options.IsShown()
    return window ~= nil and window:IsShown()
end

-- Entry in the game's own AddOns settings list.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local text = W.Label(panel, L["Zug Alert has its own settings window."], "GameFontHighlight")
    text:SetPoint("TOPLEFT", 16, -16)
    local open = W.Button(panel, L["Open Zug Alert"], 160, function() Options.Open() end)
    open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
    local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Zug Alert")
    if ok and category then pcall(Settings.RegisterAddOnCategory, category) end
end)
