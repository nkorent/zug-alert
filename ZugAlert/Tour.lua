-- First-run tour: shows the alert first, then walks through position, look,
-- sound and skills. Every step can be skipped; changes made so far are kept.
local ADDON, ns = ...
local L = ns.L

local Tour = {}
ns.Tour = Tour

local W
local card, steps, current
local running = false

local STEPS = {
    {
        title = L["This is Zug Alert"],
        body = L["When a skill like Execute becomes usable, you get this."],
        enter = function() ns.Alert.Test() end,
        build = function(parent)
            local again = W.Button(parent, L["Show me again"], 140, function() ns.Alert.Test() end)
            again:SetPoint("TOP", 0, -10)
        end,
    },
    {
        title = L["Put it where you want it"],
        body = L["Drag the alert to the spot that suits your UI."],
        enter = function() ns.Alert.SetMoving(true) end,
        leave = function() ns.Alert.SetMoving(false) end,
        build = function(parent)
            local reset = W.Button(parent, L["Reset position"], 140, function() ns.Alert.ResetPosition() end)
            reset:SetPoint("TOP", 0, -10)
        end,
    },
    {
        title = L["Pick a look"],
        body = L["Click the one you like. You can fine-tune it later in the settings."],
        build = function(parent)
            local cards = ns.Options.Look.BuildCards(parent, 96, 44)
            cards:SetPoint("TOP", 0, -6)
            local test = W.Button(parent, L["Test"], 100, function() ns.Alert.Test() end)
            test:SetPoint("TOP", cards, "BOTTOM", 0, -12)
            return function() cards:Refresh() end
        end,
    },
    {
        title = L["Pick your battle cry"],
        body = L["Voices of your own race. Click a row to choose it."],
        build = function(parent)
            local list = ns.Options.Sound.BuildList(parent, true)
            list:SetPoint("TOPLEFT", 0, 0)
            list:SetPoint("BOTTOMRIGHT", 0, 0)
            return function() list:Refresh() end
        end,
    },
    {
        title = L["Your skills"],
        body = L["These alert when they become usable. Untick what you do not want."],
        build = function(parent)
            local refresh
            local scroll = W.Scroll(parent)
            scroll:SetPoint("TOPLEFT", 0, 0)
            scroll:SetPoint("BOTTOMRIGHT", 0, 32)
            local empty = W.Label(parent, L["No defaults for your class yet. Add your first skill."], "GameFontNormal")
            empty:SetPoint("CENTER", scroll, "CENTER")
            local picker = ns.Options.Skills.BuildPicker(parent, function() refresh() end)
            local add = W.Button(parent, L["+ Add skill"], 120, function() picker:Open() end)
            add:SetPoint("BOTTOMLEFT", 0, 2)
            local boxes = {}
            refresh = function()
                local known = ns.Options.Skills.Known()
                for i, item in ipairs(known) do
                    local box = boxes[i]
                    if not box then
                        -- The checkbox reads its value while being built, before it has an item.
                        local ref = {}
                        box = W.Checkbox(scroll.content, " ", function() return ref.box and ref.box.item.entry.on end, function(v)
                            ref.box.item.entry.on = v
                            ns.SettingsChanged()
                        end)
                        ref.box = box
                        box.icon = box:CreateTexture(nil, "ARTWORK")
                        box.icon:SetSize(20, 20)
                        box.icon:SetPoint("LEFT", box, "RIGHT", 8, 0)
                        box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                        box.label:ClearAllPoints()
                        box.label:SetPoint("LEFT", box.icon, "RIGHT", 8, 0)
                        box:SetHitRectInsets(0, -220, 0, 0)
                        boxes[i] = box
                    end
                    box.item = item
                    box:ClearAllPoints()
                    box:SetPoint("TOPLEFT", 4, -(i - 1) * 26 - 2)
                    box.icon:SetTexture(ns.plain(C_Spell.GetSpellTexture(item.id)))
                    box.label:SetText((ns.Tracker.api.nameOf(item.id) or item.entry.name) .. "  |cff888888" .. item.entry.text .. "|r")
                    box:Refresh()
                    box:Show()
                end
                for i = #known + 1, #boxes do boxes[i]:Hide() end
                scroll:SetContentHeight(#known * 26 + 4)
                empty:SetShown(#known == 0)
            end
            return refresh
        end,
    },
    {
        title = L["Ready"],
        body = L["Type /zug any time to change this. Now go hit something."],
        build = function(parent)
            local open = W.Button(parent, L["Open settings"], 140, function()
                Tour.Finish(true)
                ns.Options.Open()
            end)
            open:SetPoint("TOP", 0, -10)
        end,
    },
}

local function Go(index)
    local previous = STEPS[current or 0]
    if previous and previous.leave then previous.leave() end
    current = index
    local step = STEPS[index]

    card.title:SetText(step.title)
    card.body:SetText(step.body)
    card.count:SetText(("%d / %d"):format(index, #STEPS))
    for i, frame in pairs(steps) do frame:SetShown(i == index) end
    if not steps[index] then
        local frame = CreateFrame("Frame", nil, card)
        frame:SetPoint("TOPLEFT", 18, -86)
        frame:SetPoint("BOTTOMRIGHT", -18, 48)
        frame.refresh = step.build and step.build(frame)
        steps[index] = frame
    end
    if steps[index].refresh then steps[index].refresh() end

    card.back:SetEnabledLook(index > 1)
    card.next:SetLabel(index == #STEPS and L["Done"] or L["Next"])
    card.skip:SetShown(index < #STEPS)
    if step.enter then step.enter() end
end

Tour.Go = Go
Tour.STEP_COUNT = #STEPS

local function Build()
    W = ns.Options.widgets
    card = CreateFrame("Frame", nil, UIParent)
    card:SetSize(460, 320)
    card:SetPoint("CENTER", 0, -110)
    card:SetFrameStrata("DIALOG")
    card:SetMovable(true)
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", card.StartMoving)
    card:SetScript("OnDragStop", card.StopMovingOrSizing)
    W.Fill(card, 0.07, 0.07, 0.08, 0.97)
    W.Outline(card, 1, 0.82, 0, 1)

    card.title = W.Label(card, "", "GameFontNormalLarge")
    card.title:SetPoint("TOPLEFT", 18, -16)
    card.count = W.Label(card, "", "GameFontDisableSmall")
    card.count:SetPoint("TOPRIGHT", -18, -20)
    card.body = W.Label(card, "", "GameFontHighlight")
    card.body:SetPoint("TOPLEFT", 18, -44)
    card.body:SetPoint("TOPRIGHT", -18, -44)
    card.body:SetWordWrap(true)

    card.skip = W.Button(card, L["Skip tour"], 100, function() Tour.Finish(false) end)
    card.skip:SetPoint("BOTTOMLEFT", 18, 14)
    card.next = W.Button(card, L["Next"], 100, function()
        if current == #STEPS then Tour.Finish(true) else Go(current + 1) end
    end)
    card.next:SetPoint("BOTTOMRIGHT", -18, 14)
    card.back = W.Button(card, L["Back"], 100, function()
        if current > 1 then Go(current - 1) end
    end)
    card.back:SetPoint("RIGHT", card.next, "LEFT", -8, 0)
    steps = {}
end

function Tour.IsRunning()
    return running
end

function Tour.Start()
    if not ns.db then return end
    if InCombatLockdown() then
        ns.Print(L["the tour starts when you leave combat."])
        Tour.pending = true
        return
    end
    if not card then Build() end
    ZugAlertDB.tourSeen = true
    running = true
    current = nil
    card:Show()
    Go(1)
end

function Tour.Finish(completed)
    local step = STEPS[current or 0]
    if step and step.leave then step.leave() end
    current = nil
    running = false
    ns.Options.widgets.ClosePopup()
    if card then card:Hide() end
    if completed then ns.db.tourDone = true end
end

-- Called once at login: runs the tour the first time this account loads the addon.
function Tour.MaybeStart()
    if ZugAlertDB.tourSeen then return end
    C_Timer.After(3, function()
        if not ZugAlertDB.tourSeen then Tour.Start() end
    end)
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function()
    if Tour.pending then
        Tour.pending = false
        Tour.Start()
    end
end)
