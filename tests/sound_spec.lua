return function(ns, t)
    local Sound = ns.Sound
    local SHOUTS = { [1384088] = true, [1384089] = true, [1384090] = true }
    local FALLBACK_KIT = 8959

    -- race default rotates through the set without immediate repeats
    local played, state = {}, {}
    local function always(file, isKit) played[#played + 1] = { file, isKit } return true end
    local onlyShouts, noRepeat = true, true
    for i = 1, 20 do
        t.ok(Sound.pick({ kind = "race" }, "Orc", 2, state, always), "pick returns true")
        if not SHOUTS[played[i][1]] or played[i][2] then onlyShouts = false end
        if i > 1 and played[i][1] == played[i - 1][1] then noRepeat = false end
    end
    t.eq(#played, 20, "one file per pick")
    t.ok(onlyShouts, "only orc male shout files are played")
    t.ok(noRepeat, "never the same file twice in a row")

    -- a file that will not play is skipped for another of the same set
    local tried = {}
    local first
    local ok = Sound.pick({ kind = "race" }, "Orc", 2, {}, function(file, isKit)
        tried[#tried + 1] = file
        if not first then first = file return false end
        return true
    end)
    t.ok(ok, "second file played")
    t.eq(#tried, 2, "exactly one retry")
    t.ok(SHOUTS[tried[2]] and tried[2] ~= tried[1], "retry is a different file of the same set")

    -- nothing in the set plays: fallback kit sound
    tried = {}
    ok = Sound.pick({ kind = "race" }, "Orc", 2, {}, function(file, isKit)
        tried[#tried + 1] = { file, isKit }
        return isKit == true
    end)
    t.ok(ok, "fallback played")
    t.eq(#tried, 4, "three files then the fallback")
    t.eq(tried[4], { FALLBACK_KIT, true }, "fallback is the neutral kit sound")

    -- unknown race, unknown set
    tried = {}
    Sound.pick({ kind = "race" }, "Skyborne2", 2, {}, function(file, isKit) tried[#tried + 1] = { file, isKit } return true end)
    t.eq(tried, { { FALLBACK_KIT, true } }, "unknown race uses the fallback")
    tried = {}
    Sound.pick({ kind = "set", id = "no-such" }, "Orc", 2, {}, function(file, isKit) tried[#tried + 1] = { file, isKit } return true end)
    t.eq(tried, { { FALLBACK_KIT, true } }, "unknown set uses the fallback")

    -- explicit set and neutral choice
    tried = {}
    Sound.pick({ kind = "set", id = "orc-male-roar" }, "Human", 3, {}, function(file, isKit) tried[#tried + 1] = { file, isKit } return true end)
    t.eq(tried, { { 542504, false } }, "explicit set plays its file regardless of race")
    tried = {}
    Sound.pick({ kind = "set", id = "neutral-raidwarning" }, "Orc", 2, {}, function(file, isKit) tried[#tried + 1] = { file, isKit } return true end)
    t.eq(tried, { { FALLBACK_KIT, true } }, "neutral choice plays a kit sound")

    -- no sound
    local called = false
    t.eq(Sound.pick({ kind = "none" }, "Orc", 2, {}, function() called = true return true end), false, "none returns false")
    t.eq(called, false, "none plays nothing")

    -- nothing plays at all
    t.eq(Sound.pick({ kind = "race" }, "Orc", 2, {}, function() return false end), false, "returns false when nothing plays")

    -- choices: own race first, shout first, neutral last
    local list = Sound.choices("Orc", 2)
    t.eq(list[1].id, "orc-male-shout", "own shout set first")
    t.ok(list[2].race == "Orc" and list[2].sex == 2, "own race sets before others")
    t.ok(list[#list].soundKit ~= nil, "neutral sounds last")
end
