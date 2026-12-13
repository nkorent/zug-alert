-- /zug diag: records what the game reports so problems can be checked from
-- the saved file after /reload, without copying anything by hand.
local ADDON, ns = ...
local L = ns.L

local Diag = { active = false }
ns.Diag = Diag

local MAX_LINES = 3000
local DURATION = 300
local last = {}

local function show(v)
    if v == nil then return "nil" end
    return tostring(v)
end

local function log(line)
    local t = ZugAlertDB.diag
    if #t >= MAX_LINES then return end
    t[#t + 1] = date("%H:%M:%S") .. (InCombatLockdown() and " [C] " or " [-] ") .. line
end

function Diag.sample(item, usable, noPower, glow)
    local sig = show(usable) .. "/" .. show(noPower) .. "/" .. show(glow)
    if last[item.id] ~= sig then
        last[item.id] = sig
        log(("sample %s (%d) usable/noPower/glow = %s"):format(item.entry.name, item.id, sig))
    end
end

function Diag.events(events)
    for _, ev in ipairs(events) do
        log(("engine %s %d%s%s"):format(ev.type, ev.id, ev.sound and " +sound" or "", ev.dimmed and " dimmed" or ""))
    end
end

function Diag.cast(id, item)
    log(("cast %d%s"):format(id, item and (" -> tracked " .. item.entry.name) or ""))
end

local function VoiceCheck()
    local files = {}
    for _, set in ipairs(ns.Voices.sets) do
        if set.race == ns.race and set.sex == ns.sex then
            for _, file in ipairs(set.files) do files[#files + 1] = { set.id, file } end
        end
    end
    if #files == 0 then log("voices: no sets for race " .. ns.race .. " sex " .. ns.sex) end
    for i, entry in ipairs(files) do
        C_Timer.After((i - 1) * 0.6, function()
            local willPlay = ns.plain(PlaySoundFile(entry[2], "Master"))
            log(("voice %s file %d willPlay=%s"):format(entry[1], entry[2], show(willPlay)))
        end)
    end
    for i, n in ipairs(ns.Voices.neutral) do
        C_Timer.After((#files + i - 1) * 0.6, function()
            local willPlay = ns.plain(PlaySound(n.soundKit, "Master"))
            log(("neutral %s kit %d willPlay=%s"):format(n.id, n.soundKit, show(willPlay)))
        end)
    end
    return (#files + #ns.Voices.neutral) * 0.6
end

function Diag.run()
    ZugAlertDB.diag = {}
    last = {}
    local version, build, _, toc = GetBuildInfo()
    log(("build %s %s toc %s"):format(show(version), show(build), show(toc)))
    log(("player class=%s race=%s sex=%s level=%s locale=%s"):format(
        ns.class, ns.race, show(ns.sex), show(ns.plain(UnitLevel("player"))), GetLocale()))
    log(("settings look=%s animation=%s duration=%s combatOnly=%s warnNoPower=%s sound=%s"):format(
        ns.db.look, ns.db.animation, show(ns.db.duration), show(ns.db.combatOnly),
        show(ns.db.warnNoPower), ns.db.sound.kind .. (ns.db.sound.id and (":" .. ns.db.sound.id) or "")))

    for _, entry in ipairs(ns.db.skills) do
        local id = ns.Tracker.resolve(entry, ns.Tracker.api)
        log(("skill %s base=%s resolved=%s on=%s"):format(entry.name, show(entry.id), show(id), show(entry.on)))
    end
    for _, d in ipairs(ns.Spells.forClass(ns.class)) do
        log(("default %s base=%s baseName=%s"):format(d.name, show(d.id), show(d.id and ns.Tracker.api.nameOf(d.id))))
    end

    local wait = VoiceCheck()
    Diag.active = true
    C_Timer.After(DURATION, function()
        if Diag.active then
            Diag.active = false
            log("diag window closed")
        end
    end)
    ns.Print((L["playing every voice (%d s), then recording for 5 minutes. Fight a few mobs, then /reload."]):format(math.ceil(wait)))
end
