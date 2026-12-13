-- Settings store: defaults, repair of saved data, skill list operations.
-- Pure Lua: no game API, so it runs under the test runner.
local ADDON, ns = ...

local DB = {}
ns.DB = DB

local LOOKS = { plain = true, blizzard = true, banner = true, icon = true }
local ANIMATIONS = { slam = true, shake = true, fade = true, none = true }
local BORDERS = { none = true, tooltip = true, dialog = true, gold = true }
local CHANNELS = { Master = true, SFX = true, Dialog = true }
local FONTS = { auto = true, friz = true, morpheus = true, skurri = true, arial = true }
local OUTLINES = { auto = true, none = true, thin = true, thick = true }

DB.LOOKS = { "plain", "blizzard", "banner", "icon" }
DB.ANIMATIONS = { "slam", "shake", "fade", "none" }
DB.ZONES = { "world", "dungeon", "raid", "pvp" }
DB.GROUPS = { "solo", "party", "raid" }
DB.BORDERS = { "none", "tooltip", "dialog", "gold" }
DB.CHANNELS = { "Master", "SFX", "Dialog" }
DB.FONTS = { "auto", "friz", "morpheus", "skurri", "arial" }
DB.OUTLINES = { "auto", "none", "thin", "thick" }
-- The settings that make up the alert's appearance ("Reset look" restores these).
DB.LOOK_KEYS = { "look", "animation", "fontSize", "font", "outline", "color", "showIcon", "border",
    "bgAlpha", "scale", "flash", "countdown" }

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
        countdown = false,
        zones = { world = true, dungeon = true, raid = true, pvp = true },
        soundIn = { solo = true, party = true, raid = true },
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
    local c = e.color
    if type(c) == "table" and inRange(c[1], 0, 1) and inRange(c[2], 0, 1) and inRange(c[3], 0, 1) then
        out.color = { c[1], c[2], c[3] }
    end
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

    for _, key in ipairs({ "enabled", "combatOnly", "warnNoPower", "showIcon", "tourDone", "flash", "countdown" }) do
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
    for _, key in ipairs(DB.ZONES) do
        if type(saved.zones) == "table" and type(saved.zones[key]) == "boolean" then d.zones[key] = saved.zones[key] end
    end
    for _, key in ipairs(DB.GROUPS) do
        if type(saved.soundIn) == "table" and type(saved.soundIn[key]) == "boolean" then d.soundIn[key] = saved.soundIn[key] end
    end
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

-- Which of the "alert in" switches an instance type falls under.
-- instanceType is the second return of IsInInstance().
function DB.zoneKey(instanceType)
    if instanceType == "party" or instanceType == "scenario" then return "dungeon" end
    if instanceType == "raid" then return "raid" end
    if instanceType == "pvp" or instanceType == "arena" then return "pvp" end
    return "world"
end

function DB.alertAllowed(settings, instanceType)
    return settings.zones[DB.zoneKey(instanceType)] ~= false
end

-- group: "solo", "party" or "raid".
function DB.soundAllowed(settings, group)
    return settings.soundIn[group] ~= false
end

----------------------------------------------------------------------------
-- Export / import: settings as one line of text, to share with others.
-- The text is parsed by hand (never executed), so a pasted string cannot run code.
----------------------------------------------------------------------------

local EXPORT_PREFIX = "ZUG1:"
local MAX_DEPTH = 4

local function serialize(v, out)
    local kind = type(v)
    if kind == "table" then
        out[#out + 1] = "{"
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            if type(k) == "number" then
                out[#out + 1] = "[" .. k .. "]="
            else
                out[#out + 1] = k .. "="
            end
            serialize(v[k], out)
            out[#out + 1] = ";"
        end
        out[#out + 1] = "}"
    elseif kind == "string" then
        out[#out + 1] = ("%q"):format(v):gsub("\\\n", "\\n")
    else
        out[#out + 1] = tostring(v)
    end
end

function DB.export(settings)
    local data = copy(settings)
    data.skills = nil
    data.tourDone = nil
    local out = {}
    serialize(data, out)
    return EXPORT_PREFIX .. table.concat(out)
end

-- Recursive-descent parser for what serialize writes.
local function parseValue(text, pos, depth)
    local c = text:sub(pos, pos)
    if c == "{" then
        if depth >= MAX_DEPTH then return nil, "too deeply nested" end
        local tbl = {}
        pos = pos + 1
        while true do
            c = text:sub(pos, pos)
            if c == "}" then return tbl, pos + 1 end
            local key
            local index, after = text:match("^%[(%d+)%]=()", pos)
            if index then
                key, pos = tonumber(index), after
            else
                local name, after2 = text:match("^([%a_][%w_]*)=()", pos)
                if not name then return nil, "bad key" end
                key, pos = name, after2
            end
            local value, nextPos = parseValue(text, pos, depth + 1)
            if value == nil then return nil, nextPos end
            tbl[key] = value
            if text:sub(nextPos, nextPos) ~= ";" then return nil, "missing separator" end
            pos = nextPos + 1
        end
    elseif c == '"' then
        local out, i = {}, pos + 1
        while true do
            local ch = text:sub(i, i)
            if ch == "" then return nil, "unfinished text" end
            if ch == '"' then return table.concat(out), i + 1 end
            if ch == "\\" then
                local nxt = text:sub(i + 1, i + 1)
                if nxt == "n" then out[#out + 1] = "\n" else out[#out + 1] = nxt end
                i = i + 2
            else
                out[#out + 1] = ch
                i = i + 1
            end
        end
    end
    local word, after = text:match("^([%w%.%-]+)()", pos)
    if word == "true" then return true, after end
    if word == "false" then return false, after end
    local number = word and tonumber(word)
    if number then return number, after end
    return nil, "bad value"
end

-- Returns settings (look, sound and switches from the text; this class's own
-- skills), or nil and a reason.
function DB.import(text, classSkills)
    if type(text) ~= "string" then return nil, "not text" end
    text = text:match("^%s*(.-)%s*$")
    if text:sub(1, #EXPORT_PREFIX) ~= EXPORT_PREFIX then return nil, "not a Zug Alert export" end
    local body = text:sub(#EXPORT_PREFIX + 1)
    if body:sub(1, 1) ~= "{" then return nil, "not a Zug Alert export" end
    local data, pos = parseValue(body, 1, 0)
    if type(data) ~= "table" then return nil, pos or "could not read it" end
    if pos <= #body then return nil, "unexpected text at the end" end
    data.skills = nil
    data.tourDone = nil
    return DB.sanitize(data, classSkills)
end
