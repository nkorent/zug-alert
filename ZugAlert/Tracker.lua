-- Finds the tracked skills in the character's spellbook and feeds the engine.
-- resolve/build are pure (the game is reached only through `api`).
local ADDON, ns = ...

local Tracker = {}
ns.Tracker = Tracker

-- Returns the spell id the character can cast for a settings entry, or nil.
-- The base id gives the localized name; the name gives the known rank.
function Tracker.resolve(entry, api)
    local name = entry.id and api.nameOf(entry.id) or entry.name
    local known = name and api.knownIdByName(name)
    if not known and name ~= entry.name and entry.name then
        known = api.knownIdByName(entry.name)
    end
    if known then return known end
    if entry.id and api.isKnown(entry.id) then return entry.id end
    return nil
end

local function classDefault(entry, classDefaults)
    for _, d in ipairs(classDefaults) do
        if (entry.id and d.id == entry.id) or d.name == entry.name then return d end
    end
end
Tracker.classDefault = classDefault

-- Turns the settings skill list into the engine's list. Unknown skills are
-- left out, so they come back by themselves once learned.
function Tracker.build(skills, classDefaults, api)
    local out, seen = {}, {}
    for _, entry in ipairs(skills) do
        local id = Tracker.resolve(entry, api)
        if id and not seen[id] then
            seen[id] = true
            local d = classDefault(entry, classDefaults)
            out[#out + 1] = {
                id = id,
                key = entry.id or entry.name,
                on = entry.on,
                cooldown = d and d.cooldown or nil,
                target = d and d.target or false,
                entry = entry,
            }
        end
    end
    return out
end
