-- Skills tab: which skills alert, in what order, with what text and sound.
-- Only skills this character knows are listed.
local ADDON, ns = ...
local L = ns.L
local W = ns.Options.widgets

local Skills = {}
ns.Options.Skills = Skills

local ROW = 30

-- Sound choices for one skill: "default" means "use the global sound".
local function SoundItems()
    local items = { { value = "default", text = L["Default"] } }
    for _, choice in ipairs(ns.Sound.choices(ns.race, ns.sex)) do
        items[#items + 1] = { value = { kind = "set", id = choice.id }, text = choice.label }
    end
    items[#items + 1] = { value = { kind = "none" }, text = L["No sound"] }
    return items
end

-- Skills of this character that can be shown: { entry = settings entry, id = spell id }.
function Skills.Known()
    local out = {}
    for _, entry in ipairs(ns.db.skills) do
        local id = ns.Tracker.resolve(entry, ns.Tracker.api)
        if id then out[#out + 1] = { entry = entry, id = id } end
    end
    return out
end

-- Active spells from the spellbook that are not tracked yet: { id, name, icon }.
function Skills.Spellbook()
    local out, seen = {}, {}
    local book = C_SpellBook
    if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo) then
        return out, false
    end
    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local spellType = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
    local tracked = {}
    for _, item in ipairs(Skills.Known()) do
        tracked[item.id] = true
        local name = ns.Tracker.api.nameOf(item.id)
        if name then tracked[name] = true end
    end

    local lines = ns.plain(book.GetNumSpellBookSkillLines()) or 0
    for line = 1, lines do
        local info = ns.plain(book.GetSpellBookSkillLineInfo(line))
        local offset = info and ns.plain(info.itemIndexOffset)
        local count = info and ns.plain(info.numSpellBookItems)
        if offset and count then
            for slot = offset + 1, offset + count do
                local item = ns.plain(book.GetSpellBookItemInfo(slot, bank))
                local id = item and ns.plain(item.spellID)
                local name = item and ns.plain(item.name)
                if id and name and ns.plain(item.itemType) == spellType and not ns.plain(item.isPassive)
                    and not ns.plain(item.isOffSpec) and not seen[name] and not tracked[id] and not tracked[name] then
                    seen[name] = true
                    out[#out + 1] = { id = id, name = name, icon = ns.plain(item.iconID) }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out, true
end

-- Adds a spell, warning first when it is usable right now with nothing going on.
function Skills.Add(spell, done)
    local function add()
        ns.DB.addSkill(ns.db, spell.id, spell.name)
        ns.SettingsChanged()
        if done then done() end
    end
    local usableNow = not InCombatLockdown() and ns.plain(C_Spell.IsSpellUsable(spell.id)) == true
    if usableNow then
        W.Confirm((L["%s is usable most of the time, so the alert will fire constantly. Add anyway?"]):format(spell.name), add)
    else
        add()
    end
end

-- Moves a skill one place among the skills shown. Skills this character does
-- not know sit hidden in the same list, so one visible step can be several real ones.
function Skills.Move(key, direction)
    local known = Skills.Known()
    local neighbour
    for i, item in ipairs(known) do
        if ns.DB.skillKey(item.entry) == key then neighbour = known[i + direction] end
    end
    if not neighbour then return end
    local function index(k)
        for i, e in ipairs(ns.db.skills) do
            if ns.DB.skillKey(e) == k then return i end
        end
    end
    local neighbourKey = ns.DB.skillKey(neighbour.entry)
    for _ = 1, #ns.db.skills do
        local mine, theirs = index(key), index(neighbourKey)
        if (direction < 0 and mine < theirs) or (direction > 0 and mine > theirs) then break end
        ns.DB.moveSkill(ns.db, key, direction)
    end
end

local function BuildRow(parent, refresh)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW)
    -- Widgets read their value once while being built, before the row has an item.
    local NONE = {}
    local function entry() return row.item and row.item.entry or NONE end
    local function key() return ns.DB.skillKey(entry()) end

    row.check = W.Checkbox(row, nil, function() return entry().on end, function(v)
        entry().on = v
        ns.SettingsChanged()
    end)
    row.check:SetPoint("LEFT", 2, 0)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 30, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    row.name = W.Label(row, "")
    row.name:SetPoint("LEFT", 58, 0)
    row.name:SetWidth(118)
    row.name:SetWordWrap(false)

    row.hint = CreateFrame("Frame", nil, row)
    row.hint:SetSize(14, 14)
    row.hint:SetPoint("LEFT", 176, 0)
    row.hint.text = W.Label(row.hint, "?", "GameFontNormalSmall")
    row.hint.text:SetPoint("CENTER")
    row.hint:EnableMouse(true)
    W.Tooltip(row.hint, L["This default has not been confirmed in the game yet. If the alert does not fire for it, run /zug diag and report it."])

    -- Skill's own colour: click to choose, right-click to go back to the global colour.
    row.color = CreateFrame("Button", nil, row)
    row.color:SetSize(20, 20)
    row.color:SetPoint("LEFT", 322, 0)
    row.color.fill = W.Fill(row.color, 1, 1, 1, 1)
    W.Outline(row.color, 0, 0, 0, 1)
    row.color:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.Tooltip(row.color, L["This skill's own colour. Click to choose, right-click to use the global colour."])
    local PALETTE = ns.Options.PALETTE
    function row.color:Refresh()
        local c = entry().color or ns.db.color
        self.fill:SetColorTexture(c[1], c[2], c[3], 1)
        self:SetOutlineColor(entry().color and 1 or 0, entry().color and 1 or 0, entry().color and 1 or 0, 1)
    end
    row.color:SetScript("OnClick", function(self, button)
        local function apply(c)
            entry().color = c
            self:Refresh()
            ns.SettingsChanged()
        end
        if button == "RightButton" then apply(nil) return end
        if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
            local c = entry().color or ns.db.color
            local before = entry().color
            ColorPickerFrame:SetupColorPickerAndShow({
                r = c[1], g = c[2], b = c[3], hasOpacity = false,
                swatchFunc = function()
                    local r, g, b = ColorPickerFrame:GetColorRGB()
                    apply({ r, g, b })
                end,
                cancelFunc = function() apply(before) end,
            })
        else
            -- No colour picker in this client: step through the palette.
            row.colorIndex = (row.colorIndex or 0) % #PALETTE + 1
            local p = PALETTE[row.colorIndex]
            apply({ p[1], p[2], p[3] })
        end
    end)

    row.text = W.EditBox(row, 122, function() return entry().text end, function(v)
        entry().text = ns.DB.cleanText(v, entry().name)
        row.text:Refresh()
        ns.SettingsChanged()
    end)
    row.text:SetPoint("LEFT", 194, 0)

    row.sound = W.Dropdown(row, nil, 112, SoundItems, function() return entry().sound or "default" end, function(v)
        if v == "default" then entry().sound = nil else entry().sound = v end
        if v ~= "default" then ns.Sound.play(v) end
        ns.SettingsChanged()
    end)
    row.sound:SetPoint("LEFT", 346, 0)

    row.up = W.Glyph(row, "up", function()
        Skills.Move(key(), -1)
        ns.SettingsChanged()
        refresh()
    end)
    row.up:SetPoint("LEFT", 462, 0)
    W.Tooltip(row.up, L["Higher in the list wins when several skills are usable at once."])
    row.down = W.Glyph(row, "down", function()
        Skills.Move(key(), 1)
        ns.SettingsChanged()
        refresh()
    end)
    row.down:SetPoint("LEFT", 486, 0)
    row.remove = W.Glyph(row, "remove", function()
        ns.DB.removeSkill(ns.db, key())
        ns.SettingsChanged()
        refresh()
    end)
    row.remove:SetPoint("LEFT", 510, 0)
    W.Tooltip(row.remove, L["Remove this skill"])

    function row:Set(item)
        self.item = item
        self.icon:SetTexture(ns.plain(C_Spell.GetSpellTexture(item.id)))
        self.name:SetText(ns.Tracker.api.nameOf(item.id) or item.entry.name)
        local d = ns.Tracker.classDefault(item.entry, ns.Spells.forClass(ns.class))
        self.hint:SetShown(d ~= nil and not d.verified and not item.entry.custom)
        self.remove:SetShown(item.entry.custom == true)
        self.check:Refresh()
        self.text:Refresh()
        self.sound:Refresh()
        self.color:Refresh()
    end
    return row
end

-- The list of spells to add. Takes the tab's place while picking: everything
-- else in `parent` is hidden until the picker closes.
local function BuildPicker(parent, onDone)
    local picker = CreateFrame("Frame", nil, parent)
    picker:SetAllPoints()
    picker:EnableMouse(true)
    picker:Hide()

    local covered = {}
    local function cover()
        for _, group in ipairs({ { parent:GetChildren() }, { parent:GetRegions() } }) do
            for _, piece in ipairs(group) do
                if type(piece) == "table" and piece ~= picker and piece:IsShown() then
                    piece:Hide()
                    covered[#covered + 1] = piece
                end
            end
        end
    end
    local function close()
        picker:Hide()
        for _, piece in ipairs(covered) do piece:Show() end
        covered = {}
        onDone()
    end

    local title = W.Label(picker, L["Add a skill"], "GameFontNormal")
    title:SetPoint("TOPLEFT", 0, -2)
    local back = W.Button(picker, L["Back"], 70, close)
    back:SetPoint("TOPRIGHT", 0, 0)

    local filter = ""
    local draw
    local search = W.EditBox(picker, 200, function() return filter end, function() end)
    search:SetPoint("TOPLEFT", 0, -28)
    search:SetScript("OnTextChanged", function(self)
        filter = self:GetText():lower()
        if draw then draw() end
    end)
    local hint = W.Label(picker, L["Type to search your spellbook"], "GameFontDisableSmall")
    hint:SetPoint("LEFT", search, "RIGHT", 10, 0)

    local scroll = W.Scroll(picker)
    scroll:SetPoint("TOPLEFT", 0, -58)
    scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    local empty = W.Label(picker, "", "GameFontDisable")
    empty:SetPoint("TOP", scroll, "TOP", 0, -30)

    local rows, spells, readable = {}, {}, true
    draw = function()
        local shown = 0
        for _, spell in ipairs(spells) do
            if filter == "" or spell.name:lower():find(filter, 1, true) then
                shown = shown + 1
                local row = rows[shown]
                if not row then
                    row = CreateFrame("Button", nil, scroll.content)
                    row:SetHeight(26)
                    local hl = row:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetAllPoints()
                    hl:SetColorTexture(1, 1, 1, 0.12)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(20, 20)
                    row.icon:SetPoint("LEFT", 4, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = W.Label(row, "")
                    row.name:SetPoint("LEFT", 32, 0)
                    rows[shown] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(shown - 1) * 26)
                row:SetPoint("TOPRIGHT", 0, -(shown - 1) * 26)
                row.icon:SetTexture(spell.icon)
                row.name:SetText(spell.name)
                row:SetScript("OnClick", function()
                    ns.Options.Skills.Add(spell, close)
                end)
                row:Show()
            end
        end
        for i = shown + 1, #rows do rows[i]:Hide() end
        scroll:SetContentHeight(shown * 26)
        if not readable then
            empty:SetText(L["Could not read the spellbook in this client."])
        elseif shown == 0 then
            empty:SetText(L["No spells found."])
        else
            empty:SetText("")
        end
    end

    function picker:Open()
        spells, readable = ns.Options.Skills.Spellbook()
        filter = ""
        search:SetText("")
        scroll:SetVerticalScroll(0)
        if not self:IsShown() then cover() end
        self:Show()
        draw()
    end
    return picker
end
Skills.BuildPicker = BuildPicker

ns.Options.RegisterTab("skills", L["Skills"], function(parent)
    local refresh
    local header = W.Label(parent, L["Alert when these skills become usable. Top of the list wins."], "GameFontDisableSmall")
    header:SetPoint("TOPLEFT", 0, 0)

    local scroll = W.Scroll(parent)
    scroll:SetPoint("TOPLEFT", 0, -18)
    scroll:SetPoint("BOTTOMRIGHT", 0, 36)

    local empty = W.Label(parent, L["No skills tracked yet. Add your first one."], "GameFontNormal")
    empty:SetPoint("CENTER", scroll, "CENTER", 0, 10)

    local picker = BuildPicker(parent, function() refresh() end)

    local add = W.Button(parent, L["+ Add skill"], 120, function() picker:Open() end)
    add:SetPoint("BOTTOMLEFT", 0, 4)
    local reset = W.Button(parent, L["Reset to defaults"], 140, function()
        W.Confirm(L["Reset the skill list to the defaults for your class? Skills you added will be removed."], function()
            ns.DB.resetSkills(ns.db, ns.Spells.forClass(ns.class))
            ns.SettingsChanged()
            refresh()
        end)
    end)
    reset:SetPoint("BOTTOMRIGHT", 0, 4)

    local rows = {}
    refresh = function()
        W.ClosePopup()
        local known = Skills.Known()
        for i, item in ipairs(known) do
            local row = rows[i]
            if not row then
                row = BuildRow(scroll.content, function() refresh() end)
                rows[i] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
            row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW)
            row:Set(item)
            row.up:SetEnabledLook(i > 1)
            row.down:SetEnabledLook(i < #known)
            row:Show()
        end
        for i = #known + 1, #rows do rows[i]:Hide() end
        scroll:SetContentHeight(#known * ROW)
        empty:SetShown(#known == 0)
    end
    return refresh
end)
