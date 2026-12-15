-- Settings page: tabs, live preview and the small widget kit the tabs use.
-- The page lives inside the game's own settings (Options > AddOns > Zug Alert).
-- Widgets use the game's standard templates so they look like the default
-- interface; each one falls back to a plain hand-built version when this
-- client does not ship the template.
local ADDON, ns = ...
local L = ns.L

local Options = { tabs = {}, order = {} }
ns.Options = Options

local W = {}
Options.widgets = W

local WIDTH, HEIGHT = 620, 630
Options.PALETTE = {
    { 1, 0.1, 0.1 }, { 1, 0.5, 0 }, { 1, 0.82, 0 }, { 1, 1, 1 },
    { 0.3, 1, 0.3 }, { 0.25, 0.78, 0.92 }, { 0.64, 0.21, 0.93 }, { 1, 0.41, 0.71 },
}
local ACCENT = { 1, 0.82, 0 }

----------------------------------------------------------------------------
-- Widget kit
----------------------------------------------------------------------------

-- First of the named templates this client can build, or nil.
local function Templated(kind, parent, ...)
    for i = 1, select("#", ...) do
        local ok, frame = pcall(CreateFrame, kind, nil, parent, (select(i, ...)))
        if ok and frame then return frame end
    end
end

local function Click()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
end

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
    local b = Templated("Button", parent, "UIPanelButtonTemplate")
    local native = b ~= nil
    if native then
        b:SetSize(width or 110, 22)
        b:SetText(label)
        b.label = b:GetFontString() or b.Text
        if not b.label then
            b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            b:SetFontString(b.label)
            b:SetText(label)
        end
    else
        b = CreateFrame("Button", nil, parent)
        b:SetSize(width or 110, 24)
        b.bg = Fill(b, 0.22, 0.22, 0.24, 1)
        Outline(b, 0.45, 0.45, 0.48, 1)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.12)
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.label:SetPoint("CENTER")
        b.label:SetText(label)
    end
    b:SetScript("OnClick", function(self)
        Click()
        if onClick then onClick(self) end
    end)
    function b:SetLabel(text)
        if native then self:SetText(text) else self.label:SetText(text) end
    end
    function b:SetActive(active)
        if native then
            if active then self:LockHighlight() else self:UnlockHighlight() end
        elseif active then
            self.bg:SetColorTexture(0.45, 0.33, 0.05, 1)
            self:SetOutlineColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        else
            self.bg:SetColorTexture(0.22, 0.22, 0.24, 1)
            self:SetOutlineColor(0.45, 0.45, 0.48, 1)
        end
    end
    function b:SetEnabledLook(enabled)
        self:SetEnabled(enabled)
        if not native then self:SetAlpha(enabled and 1 or 0.4) end
    end
    return b
end

-- Small picture buttons from the game's own art: "up", "down", "remove".
local GLYPHS = {
    up = { "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Down",
        "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Disabled" },
    down = { "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down",
        "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Disabled" },
    remove = { "Interface\\Buttons\\UI-GroupLoot-Pass-Up", "Interface\\Buttons\\UI-GroupLoot-Pass-Down" },
}
function W.Glyph(parent, kind, onClick)
    local art = GLYPHS[kind]
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    b:SetNormalTexture(art[1])
    b:SetPushedTexture(art[2])
    if art[3] then b:SetDisabledTexture(art[3]) end
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function(self)
        Click()
        if onClick then onClick(self) end
    end)
    function b:SetEnabledLook(enabled)
        self:SetEnabled(enabled)
        if not art[3] then self:SetAlpha(enabled and 1 or 0.4) end
    end
    return b
end

-- get() -> boolean, set(boolean)
function W.Checkbox(parent, label, get, set)
    local c = Templated("CheckButton", parent, "UICheckButtonTemplate")
    local native = c ~= nil
    if native then
        c:SetSize(26, 26)
    else
        c = CreateFrame("Button", nil, parent)
        c:SetSize(20, 20)
        Fill(c, 0.08, 0.08, 0.09, 1)
        Outline(c, 0.5, 0.5, 0.52, 1)
        c.check = c:CreateTexture(nil, "ARTWORK")
        c.check:SetPoint("TOPLEFT", 3, -3)
        c.check:SetPoint("BOTTOMRIGHT", -3, 3)
        c.check:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    end
    if label and label ~= "" then
        c.label = W.Label(c, label)
        c.label:SetPoint("LEFT", c, "RIGHT", native and 4 or 8, 0)
        c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 8), 0, 0)
    end
    function c:Refresh()
        local on = get() and true or false
        if native then self:SetChecked(on) else self.check:SetShown(on) end
    end
    c:SetScript("OnClick", function(self)
        set(not get())
        Click()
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

    local s = Templated("Slider", holder, "MinimalSliderTemplate", "UISliderTemplate")
    if not s then
        s = CreateFrame("Slider", nil, holder)
        local track = s:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT") track:SetPoint("RIGHT") track:SetHeight(4)
        track:SetColorTexture(0.3, 0.3, 0.32, 1)
        local thumb = s:CreateTexture(nil, "ARTWORK")
        thumb:SetSize(10, 16)
        thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        s:SetThumbTexture(thumb)
    end
    s:SetOrientation("HORIZONTAL")
    s:ClearAllPoints()
    s:SetPoint("BOTTOMLEFT")
    s:SetPoint("BOTTOMRIGHT")
    s:SetHeight(16)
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
    local function list()
        return type(items) == "function" and items() or items
    end
    local function same(a, b2)
        if type(a) == "table" and type(b2) == "table" then return a.kind == b2.kind and a.id == b2.id end
        return a == b2
    end

    -- The game's own dropdown, when this client has it.
    local native = Templated("DropdownButton", holder, "WowStyle1DropdownTemplate")
    if native and native.SetupMenu then
        native:SetWidth(width)
        native:SetPoint("BOTTOMLEFT")
        if native.SetDefaultText then native:SetDefaultText("") end
        local ok = pcall(native.SetupMenu, native, function(_, root)
            local entries = list()
            if #entries > 14 and root.SetScrollMode then root:SetScrollMode(14 * 20) end
            for _, item in ipairs(entries) do
                root:CreateRadio(item.text, function(value) return same(value, get()) end, function(value)
                    set(value)
                    return MenuResponse and MenuResponse.Close or nil
                end, item.value)
            end
        end)
        if ok then
            function holder:Refresh()
                if native.GenerateMenu then native:GenerateMenu() end
            end
            holder:Refresh()
            return holder
        end
    end
    if native then native:Hide() end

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
    local e = Templated("EditBox", parent, "InputBoxTemplate")
    if not e then
        e = CreateFrame("EditBox", nil, parent)
        e:SetTextInsets(6, 6, 0, 0)
        Fill(e, 0.06, 0.06, 0.07, 1)
        Outline(e, 0.4, 0.4, 0.42, 1)
    end
    e:SetSize(width, 22)
    e:SetAutoFocus(false)
    e:EnableMouse(true)
    e:SetFontObject("GameFontHighlightSmall")
    e:SetMaxLetters(maxLetters or 40)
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

-- A scrolled area, with the game's scroll bar when this client has it.
-- Returns a holder to anchor; put content in .content and call
-- :SetContentHeight(h) after laying it out.
function W.Scroll(parent)
    local holder = CreateFrame("Frame", nil, parent)
    local scroll = Templated("ScrollFrame", holder, "UIPanelScrollFrameTemplate")
    local native = scroll ~= nil
    local content
    if native then
        scroll.scrollBarHideable = true
    else
        scroll = CreateFrame("ScrollFrame", nil, holder)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = math.max(0, content:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
        end)
    end
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", native and -26 or 0, 0)   -- room for the scroll bar
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    holder.content = content
    scroll:HookScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)
    function holder:SetContentHeight(height)
        content:SetWidth(scroll:GetWidth())
        content:SetHeight(math.max(height, 1))
        local range = math.max(0, height - scroll:GetHeight())
        if scroll:GetVerticalScroll() > range then scroll:SetVerticalScroll(range) end
    end
    function holder:SetVerticalScroll(offset)
        scroll:SetVerticalScroll(offset)
    end
    return holder
end

-- Yes/No question: the game's own popup, or our small dialog without it.
local confirm
function W.Confirm(text, onYes)
    if StaticPopupDialogs and StaticPopup_Show then
        local dialog = StaticPopupDialogs.ZUGALERT_CONFIRM or {
            text = "%s", button1 = YES or L["Yes"], button2 = NO or L["No"],
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        dialog.OnAccept = function() onYes() end
        StaticPopupDialogs.ZUGALERT_CONFIRM = dialog
        StaticPopup_Show("ZUGALERT_CONFIRM", text)
        return
    end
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
-- Page
----------------------------------------------------------------------------

-- root holds everything and is shown inside `panel`, the page the game's
-- settings give us. `window` is a spare frame of our own, used only when the
-- game's settings cannot be opened.
local root, preview, activeTab
local panel, category, window
local reopenAfterMove = false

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
                tab.frame = CreateFrame("Frame", nil, root.body)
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

function Options.IsShown()
    return root ~= nil and root:IsVisible() and true or false
end

function Options.Refresh()
    if not Options.IsShown() then return end
    preview:Restyle()
    local tab = Options.tabs[activeTab]
    if tab and tab.refresh then tab.refresh() end
end

function Options.Close()
    W.ClosePopup()
    if window and window:IsShown() then window:Hide() end
    if panel and panel:IsVisible() and SettingsPanel then
        if HideUIPanel then HideUIPanel(SettingsPanel) else SettingsPanel:Hide() end
    end
end

local function BuildRoot()
    root = CreateFrame("Frame")

    local title = W.Label(root, "Zug Alert", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)

    local tour = W.Button(root, L["Tour"], 80, function()
        Options.Close()
        if ns.Tour then ns.Tour.Start() end
    end)
    tour:SetPoint("TOPRIGHT", -16, -8)

    -- Tabs
    local previous
    for _, name in ipairs(Options.order) do
        local tab = Options.tabs[name]
        tab.button = W.Button(root, tab.title, 100, function() SelectTab(name) end)
        if previous then
            tab.button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        else
            tab.button:SetPoint("TOPLEFT", 16, -38)
        end
        previous = tab.button
    end

    -- Live preview
    local strip = CreateFrame("Frame", nil, root)
    strip:SetPoint("TOPLEFT", 16, -68)
    strip:SetPoint("TOPRIGHT", -16, -68)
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
    -- The settings cover the middle of the screen, so moving closes them and
    -- locking the alert (right-click on it) brings them back.
    local move = W.Button(strip, L["Move"], 84, function()
        local on = not ns.Alert.IsMoving()
        reopenAfterMove = on
        ns.Alert.SetMoving(on)
        if on then Options.Close() end
    end)
    move:SetPoint("TOP", test, "BOTTOM", 0, -8)
    W.Tooltip(move, L["Closes the settings and shows the alert so you can drag it. Right-click the alert to lock it."])
    ns.On("MOVE_MODE", function(on)
        move:SetLabel(on and L["Lock"] or L["Move"])
        move:SetActive(on)
        if not on and reopenAfterMove then
            reopenAfterMove = false
            if not (ns.Tour and ns.Tour.IsRunning()) then Options.Open() end
        end
    end)

    root.body = CreateFrame("Frame", nil, root)
    root.body:SetPoint("TOPLEFT", 16, -162)
    root.body:SetPoint("BOTTOMRIGHT", -16, 10)

    ns.On("SETTINGS_CHANGED", function()
        if Options.IsShown() then preview:Restyle() end
    end)
end

-- Puts the page into `host` and brings it up to date.
local function Present(host, top)
    if not root then BuildRoot() end
    if window and host ~= window then window:Hide() end
    root:SetParent(host)
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -(top or 0))
    root:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
    root:Show()
    SelectTab(activeTab or Options.order[1])
    preview:Restyle()
end

local function BuildWindow()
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
    window:SetScript("OnHide", W.ClosePopup)
    Fill(window, 0.07, 0.07, 0.08, 0.96)
    Outline(window, 0.5, 0.5, 0.52, 1)
    tinsert(UISpecialFrames, "ZugAlertOptionsFrame")
    local close = W.Button(window, "X", 24, function() window:Hide() end)
    close:SetPoint("TOPRIGHT", -6, -4)
end

-- Opens the page in the game's settings. Our own window is used only when the
-- game's settings are missing or refuse to open (as they can in combat).
function Options.Open(tabName)
    if tabName then activeTab = tabName end
    if category and not (window and window:IsShown()) then
        pcall(Settings.OpenToCategory, category.GetID and category:GetID() or category.ID)
        if panel:IsVisible() then
            Present(panel)
            return
        end
    end
    if not window then BuildWindow() end
    window:Show()
    Present(window, 28)
end

function Options.Toggle()
    if Options.IsShown() then Options.Close() else Options.Open() end
end

-- Our page in the game's own AddOns settings list.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory
        and Settings.OpenToCategory) then return end
    local page = CreateFrame("Frame")
    page:Hide()
    local function nothing() end
    page.OnCommit, page.OnDefault, page.OnRefresh = nothing, nothing, nothing
    local ok, registered = pcall(Settings.RegisterCanvasLayoutCategory, page, "Zug Alert")
    if not (ok and registered) then return end
    pcall(Settings.RegisterAddOnCategory, registered)
    panel, category = page, registered
    page:SetScript("OnShow", function() Present(page) end)
    page:SetScript("OnHide", W.ClosePopup)
end)
