return function(ns, t)
    local Engine = ns.Engine

    local function make(opts)
        local e = Engine.new()
        e:configure({ duration = 2.5, soundGap = 2, warnNoPower = false, combatOnly = false })
        if opts then e:configure(opts) end
        e:setSkills({
            { id = 1, on = true, cooldown = 5, target = true },
            { id = 2, on = true, target = false },
            { id = 3, on = false, target = false },
        })
        return e
    end
    local function types(events)
        local out = {}
        for i, ev in ipairs(events) do out[i] = ev.type .. ":" .. ev.id end
        return table.concat(out, " ")
    end

    -- Rule 1: off -> on starts an alert with sound
    local e = make()
    t.eq(e:view(0), nil, "nothing at start")
    e:sample(0, 1, true, false, false)
    t.eq(e:view(0), { id = 1, dimmed = false, startedAt = 0 }, "rule 1: alert shown")
    t.eq(e:drain(), { { type = "start", id = 1, sound = true, dimmed = false } }, "rule 1: start event")
    t.eq(e:drain(), {}, "drain empties the queue")

    -- Rule 2: ends after duration, does not restart while it stays on
    e:sample(1, 1, true, false, false)
    t.eq(e:view(2.4).id, 1, "rule 2: still shown before duration")
    t.eq(e:view(2.5), nil, "rule 2: gone at duration")
    t.eq(types(e:drain()), "stop:1", "rule 2: stop event")
    e:sample(3, 1, true, false, false)
    t.eq(e:view(3), nil, "rule 2: no restart while still on")

    -- Rule 3: on -> off ends at once; next on starts again
    e = make()
    e:sample(0, 1, true, false, false)
    e:sample(1, 1, false, false, false)
    t.eq(e:view(1), nil, "rule 3: off ends alert")
    e:sample(4, 1, true, false, false)
    t.eq(e:view(4).id, 1, "rule 3: new alert after off")
    t.eq(types(e:drain()), "start:1 stop:1 start:1", "rule 3: events")

    -- Rule 3b: running out of power is not "off": no second shout when power returns
    e = make()
    e:sample(0, 1, true, false, false)
    e:sample(1, 1, false, true, false)
    t.eq(e:view(1), nil, "rule 3b: alert hidden while lacking power")
    e:sample(4, 1, true, false, false)
    t.eq(e:view(4), nil, "rule 3b: no new alert when power returns in the same window")
    e:sample(5, 1, false, false, false)
    e:sample(6, 1, true, false, false)
    t.eq(e:view(6).id, 1, "rule 3b: new alert after a real off")

    -- Rule 3c: window that opens without power alerts once power arrives
    e = make()
    e:sample(0, 1, false, true, false)
    t.eq(e:view(0), nil, "rule 3c: lacking alone shows nothing")
    e:sample(1, 1, true, false, false)
    t.eq(e:view(1).id, 1, "rule 3c: alert when power arrives")

    -- Rule 4: cast with a known cooldown suppresses for that long
    e = make()
    e:sample(0, 1, true, false, false)
    e:cast(1, 1)
    t.eq(e:view(1), nil, "rule 4: cast ends alert")
    e:sample(2, 1, true, false, false)
    e:sample(5.9, 1, true, false, false)
    t.eq(e:view(5.9), nil, "rule 4: suppressed during cooldown")
    e:sample(6, 1, true, false, false)
    t.eq(e:view(6).id, 1, "rule 4: first on-sample after cooldown alerts")

    -- Rule 4: cast without a known cooldown waits for a real off
    e = make()
    e:sample(0, 2, true, false, false)
    e:cast(1, 2)
    e:sample(2, 2, true, false, false)
    t.eq(e:view(2), nil, "rule 4: no cooldown, still on -> nothing")
    e:sample(3, 2, false, false, false)
    e:sample(4, 2, true, false, false)
    t.eq(e:view(4).id, 2, "rule 4: alerts after being off once")

    -- Rule 5: target change hides and re-arms target-bound skills
    e = make()
    e:sample(0, 1, true, false, false)
    e:drain()
    e:targetChanged(1)
    t.eq(e:view(1), nil, "rule 5: hidden on target change")
    e:sample(1.1, 1, true, false, false)
    t.eq(e:view(1.1), nil, "rule 5: the first poll after a target change may still describe the old target")
    e:sample(1.3, 1, true, false, false)
    t.eq(e:view(1.3).id, 1, "rule 5: fresh alert on new target")
    local ev = e:drain()
    t.eq(types(ev), "stop:1 start:1", "rule 5: events")
    t.eq(ev[2].sound, false, "rule 6: start inside the sound gap is silent")
    e:targetChanged(3)
    e:sample(3.4, 1, true, false, false)
    ev = e:drain()
    t.eq(ev[#ev].sound, true, "rule 6: sound again after the gap")
    -- target change re-arms after a cast that had no off sample (cooldown-less skill)
    e = make()
    e:setSkills({ { id = 9, on = true, target = true } })
    e:sample(0, 9, true, false, false)
    e:cast(1, 9)
    e:targetChanged(2)
    e:sample(2.3, 9, true, false, false)
    t.eq(e:view(2.3).id, 9, "rule 5: re-armed by target change after cast")
    -- a stale "usable" for the old target must not shout at a healthy new one
    e = make()
    e:sample(0, 1, true, false, false)
    e:drain()
    e:targetChanged(5)
    e:sample(5.1, 1, true, false, false)
    e:sample(5.3, 1, false, false, false)
    t.eq(types(e:drain()), "stop:1", "rule 5: no false start from a stale sample")
    -- skills without target = true are untouched
    e = make()
    e:sample(0, 2, true, false, false)
    e:targetChanged(1)
    t.eq(e:view(1).id, 2, "rule 5: non-target skill keeps its alert")

    -- Rule 7: warnNoPower shows a dimmed, silent alert
    e = make({ warnNoPower = true })
    e:sample(0, 1, false, true, false)
    t.eq(e:view(0), { id = 1, dimmed = true, startedAt = 0 }, "rule 7: dimmed alert")
    t.eq(e:drain(), { { type = "start", id = 1, sound = false, dimmed = true } }, "rule 7: silent start")
    e:sample(1, 1, true, false, false)
    t.eq(e:view(1), { id = 1, dimmed = false, startedAt = 1 }, "rule 7: becomes a normal alert")
    ev = e:drain()
    t.eq(ev[#ev], { type = "start", id = 1, sound = true, dimmed = false }, "rule 7: normal start with sound")

    -- Rule 8: combat only
    e = make({ combatOnly = true })
    e:sample(0, 1, true, false, false)
    t.eq(e:view(0), nil, "rule 8: nothing out of combat")
    e:setCombat(1, true)
    e:sample(1.1, 1, true, false, false)
    t.eq(e:view(1.1).id, 1, "rule 8: starts on entering combat when already on")
    e:setCombat(2, false)
    t.eq(e:view(2), nil, "rule 8: ends on leaving combat")

    -- Rule 9: priority by list order; disabled skills never alert
    e = make()
    e:sample(0, 2, true, false, false)
    e:sample(0, 1, true, false, false)
    e:sample(0, 3, true, false, false)
    t.eq(e:view(0).id, 1, "rule 9: first in list wins")
    e:cast(0.5, 1)
    t.eq(e:view(0.5).id, 2, "rule 9: next one shows after cast")
    e:cast(0.6, 2)
    t.eq(e:view(0.6), nil, "rule 9: disabled skill never shows")

    -- Rule 10 and Review Focus 1: unknown ids and unknown (nil) samples are harmless
    e = make()
    e:sample(0, 77, true, false, false)
    e:cast(0, 77)
    t.eq(e:view(0), nil, "rule 10: unknown id ignored")
    e:sample(0, 1, nil, nil, nil)
    t.eq(e:view(0), nil, "nil sample counts as off")
    e:sample(1, 1, true, nil, nil)
    e:sample(2, 1, nil, nil, nil)
    t.eq(e:view(2), nil, "nil after on ends the alert")

    -- glow alone counts as on
    e = make()
    e:sample(0, 2, false, false, true)
    t.eq(e:view(0).id, 2, "glow counts as on")

    -- replacing the skill list clears state
    e = make()
    e:sample(0, 1, true, false, false)
    e:setSkills({ { id = 1, on = true, target = true } })
    t.eq(e:view(0), nil, "setSkills clears alerts")
end
