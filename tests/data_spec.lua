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
end
