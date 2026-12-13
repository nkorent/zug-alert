-- Default tracked skills per class.
--   id        base (rank 1) spell id; used to find the localized name. May be nil,
--             then the English name is used as is.
--   cooldown  seconds the alert stays quiet after you cast the skill
--   target    true when the condition depends on the current target
--   verified  true once seen working in the WoW: Forever client
-- Checked in game on 2026-12-13: Execute and Revenge (Revenge stays "usable" for its
-- whole 5 s cooldown, which the cooldown value here suppresses). Overpower and
-- Victory Rush have not been seen firing yet. The rest comes from the published
-- Forever ability data and is marked unverified.
local ADDON, ns = ...

local Spells = {}
ns.Spells = Spells

Spells.defaults = {
    WARRIOR = {
        { id = 5308, name = "Execute", text = "EXECUTE HIM!", on = true, target = true, verified = true },
        { id = 7384, name = "Overpower", text = "OVERPOWER!", on = true, cooldown = 5, target = true, verified = false },
        { id = 6572, name = "Revenge", text = "REVENGE!", on = true, cooldown = 5, target = false, verified = true },
        { id = 402927, name = "Victory Rush", text = "VICTORY RUSH!", on = true, cooldown = 30, target = false, verified = false },
    },
    PALADIN = {
        { id = 24275, name = "Hammer of Wrath", text = "HAMMER OF WRATH!", on = true, cooldown = 6, target = true, verified = false },
    },
    HUNTER = {
        { id = 1495, name = "Mongoose Bite", text = "MONGOOSE BITE!", on = true, cooldown = 5, target = false, verified = false },
        { id = 19306, name = "Counterattack", text = "COUNTERATTACK!", on = true, cooldown = 5, target = false, verified = false },
    },
    ROGUE = {
        { id = 14251, name = "Riposte", text = "RIPOSTE!", on = true, cooldown = 6, target = false, verified = false },
    },
    WARLOCK = {
        { id = 17962, name = "Conflagrate", text = "CONFLAGRATE!", on = false, cooldown = 10, target = true, verified = false },
    },
    PRIEST = {
        { name = "Divine Grace", text = "DIVINE GRACE!", on = false, cooldown = 600, target = false, verified = false },
    },
    SHAMAN = {},
    MAGE = {},
    DRUID = {},
}

function Spells.forClass(class)
    return Spells.defaults[class] or {}
end
