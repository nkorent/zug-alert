return function(ns, t)
    local V = ns.Voices
    local KINDS = { shout = true, charge = true, roar = true, attack = true, taunt = true }

    local ids, have = {}, {}
    local allValid = true
    for _, set in ipairs(V.sets) do
        if ids[set.id] then allValid = false end
        ids[set.id] = true
        if type(set.label) ~= "string" or not KINDS[set.kind] then allValid = false end
        if set.sex ~= 2 and set.sex ~= 3 then allValid = false end
        if type(set.files) ~= "table" or #set.files == 0 then allValid = false end
        for _, f in ipairs(set.files or {}) do
            if type(f) ~= "number" or f <= 0 or f % 1 ~= 0 then allValid = false end
        end
        have[set.race .. set.sex .. set.kind] = set
    end
    t.ok(#V.sets > 0, "there are voice sets")
    t.ok(allValid, "every voice set is well formed with a unique id")

    for _, race in ipairs({ "Human", "Dwarf", "NightElf", "Gnome", "Orc", "Scourge", "Tauren", "Troll" }) do
        for _, sex in ipairs({ 2, 3 }) do
            t.ok(have[race .. sex .. "shout"] or have[race .. sex .. "roar"],
                race .. " sex " .. sex .. " has a shout or roar set")
        end
    end
    t.eq(have["Orc2shout"] and have["Orc2shout"].files, { 1384088, 1384089, 1384090 }, "orc male battle shouts")
    t.eq(have["Orc2shout"] and have["Orc2shout"].id, "orc-male-shout", "orc male shout id")

    local fallbackFound = false
    for _, n in ipairs(V.neutral) do
        if n.id == V.fallback then fallbackFound = true end
        t.ok(type(n.soundKit) == "number" and type(n.label) == "string", "neutral entry " .. tostring(n.id))
    end
    t.ok(fallbackFound, "fallback names a neutral sound")

    -- class default skills
    local D = ns.Spells.defaults
    local wellFormed = true
    for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
        if type(D[class]) ~= "table" then wellFormed = false end
        for _, e in ipairs(D[class] or {}) do
            if type(e.name) ~= "string" or type(e.text) ~= "string" or type(e.on) ~= "boolean"
                or type(e.target) ~= "boolean" or type(e.verified) ~= "boolean" then wellFormed = false end
            if e.id ~= nil and type(e.id) ~= "number" then wellFormed = false end
            if e.cooldown ~= nil and type(e.cooldown) ~= "number" then wellFormed = false end
        end
    end
    t.ok(wellFormed, "every class has a well-formed default list")
    t.eq(D.WARRIOR, {
        { id = 5308, name = "Execute", text = "EXECUTE HIM!", on = true, target = true, verified = true },
        { id = 7384, name = "Overpower", text = "OVERPOWER!", on = true, cooldown = 5, target = true, verified = false },
        { id = 6572, name = "Revenge", text = "REVENGE!", on = true, cooldown = 5, target = false, verified = false },
        { id = 402927, name = "Victory Rush", text = "VICTORY RUSH!", on = true, cooldown = 30, target = false, verified = false },
    }, "warrior defaults")
    t.eq(#D.MAGE + #D.SHAMAN + #D.DRUID, 0, "mage, shaman and druid start empty")
    t.eq(D.PALADIN[1].name, "Hammer of Wrath", "paladin default")
    t.eq(D.WARLOCK[1].on, false, "conflagrate is off by default")
end
