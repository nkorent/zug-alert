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
