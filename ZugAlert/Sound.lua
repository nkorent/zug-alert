-- Sound selection (pure) and playback (thin wrapper over the game API).
local ADDON, ns = ...

local Sound = {}
ns.Sound = Sound

local KIND_ORDER = { shout = 1, charge = 2, roar = 3, attack = 4, taunt = 5 }
local RACE_DEFAULT_KINDS = { "shout", "charge", "roar" }

local function findSet(id)
    for _, set in ipairs(ns.Voices.sets) do
        if set.id == id then return set end
    end
end

local function findNeutral(id)
    for _, n in ipairs(ns.Voices.neutral) do
        if n.id == id then return n end
    end
end

local function raceDefault(race, sex)
    for _, kind in ipairs(RACE_DEFAULT_KINDS) do
        for _, set in ipairs(ns.Voices.sets) do
            if set.race == race and set.sex == sex and set.kind == kind then return set end
        end
    end
end
Sound.raceDefault = raceDefault

-- Everything the player can choose: own race and sex first (battle shout on
-- top), then the other voices, then the neutral game sounds.
function Sound.choices(race, sex)
    local own, others = {}, {}
    for _, set in ipairs(ns.Voices.sets) do
        if set.race == race and set.sex == sex then own[#own + 1] = set else others[#others + 1] = set end
    end
    table.sort(own, function(a, b) return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end)
    local out = {}
    for _, set in ipairs(own) do out[#out + 1] = set end
    for _, set in ipairs(others) do out[#out + 1] = set end
    for _, n in ipairs(ns.Voices.neutral) do out[#out + 1] = n end
    return out
end

local function playFallback(play)
    local n = findNeutral(ns.Voices.fallback)
    return n ~= nil and play(n.soundKit, true) == true
end

-- Plays one sound for `choice`. `state` remembers the last file per set so the
-- same line is not heard twice in a row. `play(id, isKit)` returns whether the
-- game will play it; files that will not play are skipped.
function Sound.pick(choice, race, sex, state, play)
    if type(choice) ~= "table" or choice.kind == "none" then return false end

    local set
    if choice.kind == "set" then
        local neutral = findNeutral(choice.id)
        if neutral then return play(neutral.soundKit, true) == true end
        set = findSet(choice.id)
    else
        set = raceDefault(race, sex)
    end
    if not set then return playFallback(play) end

    local n = #set.files
    local start = math.random(n)
    if n > 1 and start == state[set.id] then start = start % n + 1 end
    for offset = 0, n - 1 do
        local index = (start + offset - 1) % n + 1
        if play(set.files[index], false) == true then
            state[set.id] = index
            return true
        end
    end
    return playFallback(play)
end

local rotation = {}

-- Game glue: plays `choice` (or the global setting) on the configured channel.
function Sound.play(choice)
    local channel = ns.db and ns.db.channel or "Master"
    return Sound.pick(choice or (ns.db and ns.db.sound), ns.race, ns.sex, rotation, function(id, isKit)
        local willPlay
        if isKit then
            willPlay = PlaySound(id, channel)
        else
            willPlay = PlaySoundFile(id, channel)
        end
        return ns.plain(willPlay) and true or false
    end)
end
