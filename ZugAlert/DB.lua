-- Settings store: defaults, repair of saved data, skill list operations.
-- Pure Lua: no game API, so it runs under the test runner.
local ADDON, ns = ...

local DB = {}
ns.DB = DB

local LOOKS = { plain = true, blizzard = true, banner = true, icon = true }
local ANIMATIONS = { slam = true, fade = true, none = true }
local BORDERS = { none = true, tooltip = true, dialog = true, gold = true }
local CHANNELS = { Master = true, SFX = true, Dialog = true }
local FONTS = { auto = true, friz = true, morpheus = true, skurri = true, arial = true }
local OUTLINES = { auto = true, none = true, thin = true, thick = true }

DB.LOOKS = { "plain", "blizzard", "banner", "icon" }
DB.ANIMATIONS = { "slam", "fade", "none" }
DB.BORDERS = { "none", "tooltip", "dialog", "gold" }
DB.CHANNELS = { "Master", "SFX", "Dialog" }
DB.FONTS = { "auto", "friz", "morpheus", "skurri", "arial" }
DB.OUTLINES = { "auto", "none", "thin", "thick" }
-- The settings that make up the alert's appearance ("Reset look" restores these).
DB.LOOK_KEYS = { "look", "animation", "fontSize", "font", "outline", "color", "showIcon", "border",
    "bgAlpha", "scale", "flash" }

function DB.defaults()
    return {
        version = 1,
        enabled = true,
        combatOnly = true,
        warnNoPower = false,
        duration = 2.5,
        channel = "Master",
        look = "plain",
        animation = "slam",
        fontSize = 44,
        font = "auto",
        outline = "auto",
        flash = false,
        color = { 1, 0.1, 0.1 },
        showIcon = false,
        border = "none",
        bgAlpha = 0.6,
        scale = 1,
        pos = { "CENTER", "CENTER", 0, 180 },
        sound = { kind = "race" },
        skills = nil,
        tourDone = false,
    }
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end
DB.copy = copy

local function inRange(v, lo, hi)
    return type(v) == "number" and v == v and v >= lo and v <= hi
end

-- A sound choice is { kind = "race" }, { kind = "none" } or { kind = "set", id = string }.
local function validSound(s)
    if type(s) ~= "table" then return false end
    if s.kind == "race" or s.kind == "none" then return true end
    return s.kind == "set" and type(s.id) == "string"
end

local function cleanSound(s)
    if s.kind == "set" then return { kind = "set", id = s.id } end
    return { kind = s.kind }
end

function DB.skillKey(entry)
    return entry.id or entry.name
end

function DB.defaultText(name)
    return name:upper() .. "!"
end

-- Alert text must never be empty: that would shout with nothing on screen.
function DB.cleanText(text, name)
    if type(text) == "string" and text:match("%S") then return text end
    return DB.defaultText(name)
end

local function cleanSkill(e)
    if type(e) ~= "table" or type(e.name) ~= "string" or e.name == "" then return nil end
    local out = { name = e.name }
    if type(e.id) == "number" then out.id = e.id end
    out.text = DB.cleanText(e.text, e.name)
    if type(e.on) == "boolean" then out.on = e.on else out.on = true end
    if validSound(e.sound) then out.sound = cleanSound(e.sound) end
    if e.custom == true then out.custom = true end
    return out
end

local function cleanSkills(list)
    local out = {}
    local seen = {}
    for _, e in ipairs(list) do
        local skill = cleanSkill(e)
        if skill and not seen[DB.skillKey(skill)] then
            seen[DB.skillKey(skill)] = true
            out[#out + 1] = skill
        end
    end
    return out
end

-- Skill entries stored in settings carry only what the user can change.
local function fromClassDefaults(classSkills)
    local out = {}
    for _, e in ipairs(classSkills or {}) do
        out[#out + 1] = { id = e.id, name = e.name, text = e.text, on = e.on }
    end
    return cleanSkills(out)
end

function DB.sanitize(saved, classSkills)
    local d = DB.defaults()
    if type(saved) ~= "table" then saved = {} end

    for _, key in ipairs({ "enabled", "combatOnly", "warnNoPower", "showIcon", "tourDone", "flash" }) do
        if type(saved[key]) == "boolean" then d[key] = saved[key] end
    end
    if inRange(saved.duration, 1, 10) then d.duration = saved.duration end
    if inRange(saved.fontSize, 16, 96) then d.fontSize = saved.fontSize end
    if inRange(saved.scale, 0.5, 3) then d.scale = saved.scale end
    if inRange(saved.bgAlpha, 0, 1) then d.bgAlpha = saved.bgAlpha end
    if LOOKS[saved.look] then d.look = saved.look end
    if ANIMATIONS[saved.animation] then d.animation = saved.animation end
    if BORDERS[saved.border] then d.border = saved.border end
    if CHANNELS[saved.channel] then d.channel = saved.channel end
    if FONTS[saved.font] then d.font = saved.font end
    if OUTLINES[saved.outline] then d.outline = saved.outline end

    local c = saved.color
    if type(c) == "table" and inRange(c[1], 0, 1) and inRange(c[2], 0, 1) and inRange(c[3], 0, 1) then
        d.color = { c[1], c[2], c[3] }
    end
    local p = saved.pos
    if type(p) == "table" and type(p[1]) == "string" and type(p[2]) == "string"
        and inRange(p[3], -10000, 10000) and inRange(p[4], -10000, 10000) then
        d.pos = { p[1], p[2], p[3], p[4] }
    end
    if validSound(saved.sound) then d.sound = cleanSound(saved.sound) end

    if type(saved.skills) == "table" then
        d.skills = cleanSkills(saved.skills)
    else
        d.skills = fromClassDefaults(classSkills)
    end
    return d
end

function DB.resetSkills(settings, classSkills)
    settings.skills = fromClassDefaults(classSkills)
end

local function indexOf(settings, key)
    for i, e in ipairs(settings.skills) do
        if DB.skillKey(e) == key then return i end
    end
end

function DB.addSkill(settings, id, name)
    if indexOf(settings, id) then return false end
    for _, e in ipairs(settings.skills) do
        if e.name == name then return false end
    end
    settings.skills[#settings.skills + 1] =
        { id = id, name = name, text = DB.defaultText(name), on = true, custom = true }
    return true
end

function DB.removeSkill(settings, key)
    local i = indexOf(settings, key)
    if i then table.remove(settings.skills, i) end
end

function DB.moveSkill(settings, key, delta)
    local i = indexOf(settings, key)
    if not i then return end
    local j = i + delta
    if j < 1 or j > #settings.skills then return end
    settings.skills[i], settings.skills[j] = settings.skills[j], settings.skills[i]
end

-- Settings of another character, with this character's class skills.
function DB.copyFrom(source, classSkills)
    local out = DB.sanitize(type(source) == "table" and copy(source) or nil, classSkills)
    DB.resetSkills(out, classSkills)
    return out
end

-- Puts the alert's appearance back to the defaults; skills, sound, position and
-- the general switches are left alone.
function DB.resetLook(settings)
    local d = DB.defaults()
    for _, key in ipairs(DB.LOOK_KEYS) do settings[key] = copy(d[key]) end
end
