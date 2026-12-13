return function(ns, t)
    local Tracker = ns.Tracker
    local execute = { id = 5308, name = "Execute" }

    local function api(names, known, knownIds)
        return {
            nameOf = function(id) return names[id] end,
            knownIdByName = function(name) return known[name] end,
            isKnown = function(id) return knownIds and knownIds[id] or false end,
        }
    end

    -- English client: highest known rank through the name
    t.eq(Tracker.resolve(execute, api({ [5308] = "Execute" }, { Execute = 20662 })), 20662, "english client")
    -- Review Focus 5: localized client resolves through the base id
    t.eq(Tracker.resolve(execute, api({ [5308] = "Hinrichten" }, { Hinrichten = 20662 })), 20662, "localized client")
    -- name lookup fails but the base id itself is known
    t.eq(Tracker.resolve(execute, api({ [5308] = "Execute" }, {}, { [5308] = true })), 5308, "falls back to the base id when known")
    -- Review Focus 2: not known at all
    t.eq(Tracker.resolve(execute, api({ [5308] = "Execute" }, {})), nil, "unknown spell resolves to nil")
    -- base id does not exist in this client: fall back to the stored name
    t.eq(Tracker.resolve(execute, api({}, { Execute = 20662 })), 20662, "missing base id uses the stored name")
    -- name-only entry
    t.eq(Tracker.resolve({ name = "Divine Grace" }, api({}, { ["Divine Grace"] = 777 })), 777, "name-only entry")

    -- build: order kept, unresolved skipped, class data merged
    local classDefaults = {
        { id = 5308, name = "Execute", text = "EXECUTE HIM!", on = true, target = true, verified = true },
        { id = 7384, name = "Overpower", text = "OVERPOWER!", on = true, cooldown = 5, target = true, verified = false },
        { name = "Divine Grace", text = "DIVINE GRACE!", on = false, cooldown = 600, target = false, verified = false },
    }
    local skills = {
        { id = 7384, name = "Overpower", text = "OP!", on = true },
        { id = 6572, name = "Revenge", text = "REVENGE!", on = true },          -- not known
        { id = 99, name = "Heroic Strike", text = "HS!", on = false, custom = true },
        { name = "Divine Grace", text = "DG!", on = true },
        { id = 5308, name = "Execute", text = "EXECUTE HIM!", on = true },
    }
    local built = Tracker.build(skills, classDefaults, api(
        { [5308] = "Execute", [7384] = "Overpower", [6572] = "Revenge", [99] = "Heroic Strike" },
        { Execute = 20662, Overpower = 11584, ["Heroic Strike"] = 11567, ["Divine Grace"] = 777 }))
    t.eq(#built, 4, "unresolved entry skipped")
    t.eq(built[1], { id = 11584, key = 7384, on = true, cooldown = 5, target = true, entry = skills[1] }, "default with cooldown and target")
    t.eq(built[2], { id = 11567, key = 99, on = false, target = true, entry = skills[3] }, "custom skill has no cooldown and re-arms on target change")
    t.eq(built[3], { id = 777, key = "Divine Grace", on = true, cooldown = 600, target = false, entry = skills[4] }, "name-only default matched by name")
    t.eq(built[4].id, 20662, "order kept")

    -- two entries resolving to the same spell: only the first is kept
    built = Tracker.build({ { id = 1, name = "A", on = true }, { id = 2, name = "B", on = true } }, {},
        api({ [1] = "A", [2] = "B" }, { A = 50, B = 50 }))
    t.eq(#built, 1, "duplicate resolved id dropped")
end
