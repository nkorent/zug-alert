return function(ns, t)
    local DB = ns.DB
    local function cs()
        return {
            { id = 5308, name = "Execute", text = "EXECUTE HIM!", on = true },
            { id = 7384, name = "Overpower", text = "OVERPOWER!", on = true },
        }
    end

    -- nil input gives defaults plus the class skills
    local s = DB.sanitize(nil, cs())
    local expected = DB.defaults()
    expected.skills = cs()
    t.eq(s, expected, "sanitize(nil) is defaults with class skills")
    t.eq(DB.defaults().duration, 2.5, "default duration")
    t.eq(DB.defaults().pos, { "CENTER", "CENTER", 0, 180 }, "default position")

    -- damaged fields fall back one by one
    s = DB.sanitize({ look = "neon", scale = "big", duration = 99, pos = "x", color = { 1 },
        animation = 7, border = "pink", fontSize = 2, bgAlpha = 5, channel = "Loud",
        enabled = "yes", sound = { kind = "weird" } }, cs())
    t.eq(s.look, "plain", "unknown look")
    t.eq(s.scale, 1, "non-numeric scale")
    t.eq(s.duration, 2.5, "duration out of range")
    t.eq(s.pos, { "CENTER", "CENTER", 0, 180 }, "bad pos")
    t.eq(s.color, { 1, 0.1, 0.1 }, "bad color")
    t.eq(s.animation, "slam", "bad animation")
    t.eq(s.border, "none", "bad border")
    t.eq(s.fontSize, 44, "font size out of range")
    t.eq(s.bgAlpha, 0.6, "bg alpha out of range")
    t.eq(s.channel, "Master", "bad channel")
    t.eq(s.enabled, true, "non-boolean enabled")
    t.eq(s.sound, { kind = "race" }, "bad sound choice")

    -- valid values survive, saved skills are kept
    s = DB.sanitize({ fontSize = 60, look = "banner", sound = { kind = "set", id = "orc-male-charge" },
        skills = { { id = 5, name = "X", text = "X!", on = false } } }, cs())
    t.eq(s.fontSize, 60, "valid font size kept")
    t.eq(s.look, "banner", "valid look kept")
    t.eq(s.sound, { kind = "set", id = "orc-male-charge" }, "valid sound kept")
    t.eq(s.skills, { { id = 5, name = "X", text = "X!", on = false } }, "saved skills untouched")

    -- skill entries are repaired or dropped
    s = DB.sanitize({ skills = {
        { id = 1 },
        { name = "NameOnly" },
        { id = 2, name = "Two" },
        "junk",
        { id = 3, name = "Three", text = 5, on = "x", sound = { kind = "bogus" } },
    } }, cs())
    t.eq(#s.skills, 3, "entries without a name are dropped")
    t.eq(s.skills[1], { name = "NameOnly", text = "NAMEONLY!", on = true }, "name-only entry kept")
    t.eq(s.skills[2], { id = 2, name = "Two", text = "TWO!", on = true }, "missing text/on filled")
    t.eq(s.skills[3], { id = 3, name = "Three", text = "THREE!", on = true }, "bad text/on/sound repaired")

    -- empty alert text would mean a shout with nothing on screen
    s = DB.sanitize({ skills = { { id = 4, name = "Four", text = "", on = true }, { id = 5, name = "Five", text = "   ", on = true } } }, cs())
    t.eq(s.skills[1].text, "FOUR!", "empty text falls back to the default")
    t.eq(s.skills[2].text, "FIVE!", "blank text falls back to the default")
    t.eq(DB.cleanText("", "Six"), "SIX!", "cleanText fills empty text")
    t.eq(DB.cleanText("GO!", "Six"), "GO!", "cleanText keeps real text")

    -- font, outline and screen flash
    t.eq(DB.defaults().font, "auto", "default font follows the look")
    t.eq(DB.defaults().outline, "auto", "default outline follows the look")
    t.eq(DB.defaults().flash, false, "screen flash is off by default")
    s = DB.sanitize({ font = "skurri", outline = "thin", flash = true, color = { 0.2, 0.4, 0.6 } }, cs())
    t.eq(s.font, "skurri", "valid font kept")
    t.eq(s.outline, "thin", "valid outline kept")
    t.eq(s.flash, true, "flash kept")
    t.eq(s.color, { 0.2, 0.4, 0.6 }, "free colour kept")
    s = DB.sanitize({ font = "comic", outline = 3, flash = "yes" }, cs())
    t.eq(s.font, "auto", "unknown font repaired")
    t.eq(s.outline, "auto", "bad outline repaired")
    t.eq(s.flash, false, "bad flash repaired")
    t.eq(#DB.FONTS, 5, "five font choices")

    -- "Reset look" puts appearance back, leaves everything else alone
    s = DB.sanitize({ look = "banner", fontSize = 70, font = "skurri", outline = "thin", flash = true,
        color = { 0, 1, 0 }, scale = 2, animation = "none", showIcon = true, border = "gold", bgAlpha = 0.2,
        duration = 4, sound = { kind = "none" }, pos = { "TOP", "TOP", 5, -5 }, combatOnly = false }, cs())
    s.skills[1].on = false
    DB.resetLook(s)
    local d = DB.defaults()
    for _, key in ipairs({ "look", "fontSize", "font", "outline", "flash", "color", "scale", "animation", "showIcon", "border", "bgAlpha" }) do
        t.eq(s[key], d[key], "resetLook restores " .. key)
    end
    t.eq(s.duration, 4, "resetLook keeps duration")
    t.eq(s.sound, { kind = "none" }, "resetLook keeps sound")
    t.eq(s.pos, { "TOP", "TOP", 5, -5 }, "resetLook keeps position")
    t.eq(s.combatOnly, false, "resetLook keeps general switches")
    t.eq(s.skills[1].on, false, "resetLook keeps skills")

    -- where alerts fire and when they make a sound
    local d0 = DB.defaults()
    t.eq(d0.zones, { world = true, dungeon = true, raid = true, pvp = true }, "alerts everywhere by default")
    t.eq(d0.soundIn, { solo = true, party = true, raid = true }, "sound everywhere by default")
    t.eq(d0.countdown, false, "countdown bar off by default")
    t.eq(DB.zoneKey("none"), "world", "open world")
    t.eq(DB.zoneKey(nil), "world", "unknown instance type counts as world")
    t.eq(DB.zoneKey("party"), "dungeon", "dungeon")
    t.eq(DB.zoneKey("scenario"), "dungeon", "scenario counts as dungeon")
    t.eq(DB.zoneKey("raid"), "raid", "raid")
    t.eq(DB.zoneKey("pvp"), "pvp", "battleground")
    t.eq(DB.zoneKey("arena"), "pvp", "arena")
    s = DB.sanitize({ zones = { world = true, dungeon = false, raid = "x" }, soundIn = { solo = true, party = false, raid = false },
        countdown = true, animation = "shake" }, cs())
    t.eq(s.zones, { world = true, dungeon = false, raid = true, pvp = true }, "zones repaired key by key")
    t.eq(s.animation, "shake", "shake animation accepted")
    t.eq(s.countdown, true, "countdown kept")
    t.eq(DB.alertAllowed(s, "party"), false, "no alerts in dungeons when switched off")
    t.eq(DB.alertAllowed(s, "none"), true, "alerts in the world")
    t.eq(DB.alertAllowed(s, "raid"), true, "bad value fell back to on")
    t.eq(DB.soundAllowed(s, "solo"), true, "sound solo")
    t.eq(DB.soundAllowed(s, "party"), false, "silent in a party")
    t.eq(DB.soundAllowed(s, "raid"), false, "silent in a raid")
    t.eq(DB.soundAllowed(s, "weird"), true, "unknown group kind plays")

    -- per-skill colour
    s = DB.sanitize({ skills = { { id = 1, name = "A", color = { 0, 0.5, 1 } }, { id = 2, name = "B", color = { 9, 0, 0 } }, { id = 3, name = "C", color = "red" } } }, cs())
    t.eq(s.skills[1].color, { 0, 0.5, 1 }, "valid skill colour kept")
    t.eq(s.skills[2].color, nil, "out-of-range skill colour dropped")
    t.eq(s.skills[3].color, nil, "non-table skill colour dropped")

    -- export / import
    local source2 = DB.sanitize({ look = "banner", fontSize = 70, font = "skurri", color = { 0.25, 0.5, 1 }, flash = true,
        duration = 4, sound = { kind = "set", id = "orc-male-charge" }, zones = { pvp = false },
        skills = { { id = 99, name = "Odd \"one\"", text = "A;B=C {x}", on = false, custom = true } } }, cs())
    local text = DB.export(source2)
    t.ok(type(text) == "string" and text:sub(1, 5) == "ZUG1:", "export has a version prefix")
    t.ok(not text:find("\n"), "export is one line")
    local imported, err = DB.import(text, cs())
    t.ok(imported ~= nil, "import parses its own export " .. tostring(err))
    for _, key in ipairs({ "look", "fontSize", "font", "color", "flash", "duration", "sound", "zones" }) do
        t.eq(imported[key], source2[key], "import restores " .. key)
    end
    t.eq(imported.skills, cs(), "import keeps this class's skills, not the sender's")
    t.eq(imported.tourDone, false, "import does not carry the tour flag")
    t.eq(DB.import("  " .. text .. "  \n", cs()) ~= nil, true, "import tolerates surrounding whitespace")
    for _, bad in ipairs({ "", "hello", "ZUG1:", "ZUG1:{look=", "ZUG9:{}", "ZUG1:{look=os.exit()}", "ZUG1:{a={b={c={d={e={f={g={h={}}}}}}}}}" }) do
        local r, e = DB.import(bad, cs())
        t.ok(r == nil and type(e) == "string", "import rejects " .. bad)
    end
    t.eq(DB.import("ZUG1:{look=\"neon\";fontSize=5000;}", cs()).look, "plain", "import repairs bad values")

    -- sanitize does not alias the class defaults
    local defaults = cs()
    s = DB.sanitize(nil, defaults)
    s.skills[1].on = false
    t.eq(defaults[1].on, true, "class defaults not mutated")

    -- skill list operations
    s = DB.sanitize({ skills = {} }, cs())
    t.eq(#s.skills, 0, "explicit empty list stays empty")
    t.eq(DB.addSkill(s, 100, "Heroic Strike"), true, "addSkill")
    t.eq(s.skills[1], { id = 100, name = "Heroic Strike", text = "HEROIC STRIKE!", on = true, custom = true }, "added entry")
    t.eq(DB.addSkill(s, 100, "Heroic Strike"), false, "duplicate add refused")
    t.eq(#s.skills, 1, "no duplicate")
    DB.addSkill(s, 200, "Rend")
    DB.moveSkill(s, 100, -1)
    t.eq(s.skills[1].id, 100, "moving the first item up is a no-op")
    DB.moveSkill(s, 100, 1)
    t.eq(s.skills[1].id, 200, "move down")
    DB.moveSkill(s, 100, 1)
    t.eq(s.skills[2].id, 100, "moving the last item down is a no-op")
    DB.removeSkill(s, 999)
    t.eq(#s.skills, 2, "removing an unknown skill is a no-op")
    DB.removeSkill(s, 200)
    t.eq(#s.skills, 1, "remove")
    DB.resetSkills(s, cs())
    t.eq(s.skills, cs(), "reset discards custom entries")

    -- copying another character's settings keeps the look, takes this class's skills
    local source = DB.sanitize({ look = "banner", fontSize = 70, sound = { kind = "none" }, tourDone = true,
        skills = { { id = 1495, name = "Mongoose Bite", text = "BITE!", on = true } } }, {})
    local copied = DB.copyFrom(source, cs())
    t.eq(copied.look, "banner", "copyFrom keeps look")
    t.eq(copied.fontSize, 70, "copyFrom keeps font size")
    t.eq(copied.sound, { kind = "none" }, "copyFrom keeps sound")
    t.eq(copied.skills, cs(), "copyFrom uses the current class's skills")
    copied.color[1] = 0
    t.eq(source.color[1], 1, "copyFrom does not alias the source")
    t.eq(DB.copyFrom("garbage", cs()).look, "plain", "copyFrom repairs a damaged source")
end
