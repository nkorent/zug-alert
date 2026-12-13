-- Alert state machine. Pure Lua: it is told what the game reports and decides
-- which alert is showing. No game API in here.
--
-- Per skill, each sample is one of:
--   on       usable, or its proc glow is lit
--   lacking  not usable only because the resource (rage/mana/energy) is missing
--   off      the condition is not met
-- A skill alerts once per "window". The window closes on a real off, on a
-- target change (target-bound skills), on leaving combat, or when its
-- cooldown ends after a cast. Running out of resource does not close it, so
-- regaining rage inside an execute phase does not shout a second time.
local ADDON, ns = ...

-- Right after a target change the game may still report the old target for a
-- poll, so target-bound skills ignore samples for this long.
local TARGET_SETTLE = 0.15

local Engine = {}
Engine.__index = Engine
ns.Engine = Engine

function Engine.new()
    local self = setmetatable({}, Engine)
    self.opts = { duration = 2.5, soundGap = 2, warnNoPower = false, combatOnly = true }
    self.skills = {}
    self.byId = {}
    self.events = {}
    self.inCombat = false
    return self
end

function Engine:configure(opts)
    for k, v in pairs(opts) do self.opts[k] = v end
end

function Engine:setSkills(list)
    self.skills = {}
    self.byId = {}
    for i, def in ipairs(list) do
        local s = { id = def.id, on = def.on, cooldown = def.cooldown, target = def.target,
            mode = "off", alerted = false }
        self.skills[i] = s
        self.byId[def.id] = s
    end
end

function Engine:push(kind, s, sound)
    local ev = { type = kind, id = s.id }
    if kind == "start" then
        ev.sound = sound
        ev.dimmed = s.dimmed
    end
    self.events[#self.events + 1] = ev
end

function Engine:stop(s)
    if s.alertUntil then
        s.alertUntil = nil
        self:push("stop", s)
    end
end

function Engine:start(s, now, dimmed)
    s.alertUntil = now + self.opts.duration
    s.startedAt = now
    s.dimmed = dimmed
    local sound = false
    if not dimmed and (not s.lastSound or now - s.lastSound >= self.opts.soundGap) then
        sound = true
        s.lastSound = now
    end
    self:push("start", s, sound)
end

function Engine:active()
    return self.inCombat or not self.opts.combatOnly
end

function Engine:sample(now, id, usable, noPower, glow)
    local s = self.byId[id]
    if not s or not s.on or not self:active() then return end
    if s.holdUntil then
        if now < s.holdUntil then return end
        s.holdUntil = nil
    end

    if s.suppressUntil then
        if now < s.suppressUntil then return end
        s.suppressUntil = nil
        s.alerted = false
        s.mode = "off"
    end

    local mode = "off"
    if usable == true or glow == true then
        mode = "on"
    elseif noPower == true then
        mode = "lacking"
    end

    if mode == "off" then
        self:stop(s)
        s.alerted = false
    elseif mode == "lacking" then
        if s.mode ~= "lacking" then
            if self.opts.warnNoPower then
                self:start(s, now, true)
            else
                self:stop(s)
            end
        end
    elseif not s.alerted then
        s.alerted = true
        self:start(s, now, false)
    elseif s.mode == "lacking" then
        -- Resource came back inside a window that already shouted: drop the dimmed reminder.
        self:stop(s)
    end
    s.mode = mode
end

function Engine:cast(now, id)
    local s = self.byId[id]
    if not s then return end
    self:stop(s)
    s.alerted = true
    if s.cooldown then s.suppressUntil = now + s.cooldown end
end

function Engine:targetChanged(now)
    for _, s in ipairs(self.skills) do
        if s.target then
            self:stop(s)
            s.alerted = false
            s.mode = "off"
            s.holdUntil = now + TARGET_SETTLE
        end
    end
end

function Engine:setCombat(now, inCombat)
    self.inCombat = inCombat
    if not self:active() then
        for _, s in ipairs(self.skills) do
            self:stop(s)
            s.alerted = false
            s.mode = "off"
        end
    end
end

-- The alert to display at `now`, or nil. Also expires alerts that ran their time.
function Engine:view(now)
    local shown
    for _, s in ipairs(self.skills) do
        if s.alertUntil and now >= s.alertUntil then self:stop(s) end
        if s.alertUntil and not shown then
            shown = { id = s.id, dimmed = s.dimmed, startedAt = s.startedAt }
        end
    end
    return shown
end

function Engine:drain()
    local events = self.events
    self.events = {}
    return events
end
