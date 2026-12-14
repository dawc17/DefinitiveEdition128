local sf2 = require("sf2")
local words = require("content.text")

-- Four difficulties, chosen per save on the title screen. Medium is DE128 as it plays
-- without this file. The dojo's Difficulty button changes or locks it later.
local OPTION = "difficulty"

-- Their words are in Eclipse's text under de128.difficulty.<id>, as text handles so the title
-- screen shows them in the player's language.
local CHOICES = {}
for i, id in ipairs({ "easy", "medium", "hard", "very_hard" }) do
    local key = "de128.difficulty." .. id
    CHOICES[i] = { id = id, title = words.get(key .. ".title"), subtitle = words.get(key .. ".subtitle"),
        description = words.get(key .. ".description") }
end

sf2.saves.option {
    id = OPTION,
    title = words.get("de128.difficulty.title"),
    description = words.get("de128.difficulty.description"),
    default = "medium",
    lockable = true,
    choices = CHOICES,
}

sf2.game.economy { option = OPTION, choice = "easy", shop_coins = 0.85, shop_gems = 0.85,
    upgrade_coins = 0.7, upgrade_gems = 0.7 }
sf2.game.economy { option = OPTION, choice = "hard", reward_coins = { survival = 0.9 } }
sf2.game.economy { option = OPTION, choice = "very_hard", shop_coins = 1.1, shop_gems = 1.1,
    reward_coins = { survival = 0.9 } }

-- Selling pays a share of an item's worth (its price plus its upgrades). Very Hard sets
-- none, so its saves have no Sell button.
sf2.game.economy { option = OPTION, choice = "easy", sell_coins = 0.25 }
sf2.game.economy { option = OPTION, choice = "medium", sell_coins = 0.25 }
sf2.game.economy { option = OPTION, choice = "hard", sell_coins = 0.1 }

-- The Standard AI most opponents use starts every fight with no dodge, counter, block or
-- attack-sequence chance and only learns them from the player's repeated moves. The
-- multipliers make that learning faster; the additions give a chance from the first exchange.
-- Sensei, the game's hardest AI, has every chance at 1.
local HARD_AI = {
    counter_attack = 1.25, dodge = 1.25, block = 1.25, evade = 1.25, dodge_missiles = 1.25, dodge_magic = 1.25,
    table_attack = 1.3, quick_attack = 1.3, response_delay = 0.8, distance_error = 0.75, frame_error = 0.75,
    chance_cap = 0.75,
}
local HARD_AI_ADD = {
    counter_attack = 0.15, dodge = 0.15, block = 0.2, evade = 0.1, dodge_missiles = 0.15, dodge_magic = 0.1,
    table_attack = 0.2, safe_attack = 0.1, quick_attack = 0.1,
}
local VERY_HARD_AI = {
    counter_attack = 1.5, dodge = 1.5, block = 1.5, evade = 1.5, dodge_missiles = 1.5, dodge_magic = 1.5,
    table_attack = 1.6, quick_attack = 1.6, response_delay = 0.6, distance_error = 0.5, frame_error = 0.5,
    chance_cap = 0.9,
}
local VERY_HARD_AI_ADD = {
    counter_attack = 0.35, dodge = 0.35, block = 0.4, evade = 0.25, dodge_missiles = 0.35, dodge_magic = 0.3,
    table_attack = 0.45, safe_attack = 0.2, quick_attack = 0.2,
}

-- Difficulty-bar bands: Easy below 0.82, Normal from 0.82, Hard from 1.3, Insane from 2.6,
-- Impossible from 5.2. strength moves a fight about one band per x2. minimum_ratio is the
-- band gear cannot push a fight below: Normal on Hard, Hard on Very Hard.
-- arrow is the tint of the player's ground arrow: green, orange or red (Medium keeps the native one).
local TIERS = {
    easy = { round_time = 200, strength = 0.5, arrow = "#40FF40" },
    hard = { round_time = 99, strength = 2, minimum_ratio = 0.85,
        ai = HARD_AI, ai_add = HARD_AI_ADD, enchantments = "hard", arrow = "#FF9A3C" },
    very_hard = { round_time = 99, strength = 2, minimum_ratio = 1.35,
        ai = VERY_HARD_AI, ai_add = VERY_HARD_AI_ADD, enchantments = "very_hard", arrow = "#FF3030" },
}

-- Seconds per round of a score victory on every tier.
local SCORE_VICTORY_ROUND = 40
-- The game's usual round; the battle timer (content.timers) leaves shorter ones alone too.
local STANDARD_ROUND = 99

-- Fight kinds left as they are. The Underworld is excluded separately.
local UNCHANGED = { tutorial = true, raid = true, other = true }

-- May (C3_FightWithMay and its Eclipse twin, before Titan) always plays at Medium, with the
-- native arrow, whatever the save's difficulty (Seby, 2026-11-14).
local function always_medium(id)
    return tostring(id):lower():find("c3_fightwithmay", 1, true) ~= nil
end

-- DE64 banned these perks against May because their drains and returned damage ignore armour.
-- Here they are allowed, but against her that damage goes through her body armour like a
-- weapon hit (Seby, 2026-11-14). Enchantment variants (the Damage Return helm and armour
-- perks) count through their template.
local MAY_ARMORED_AGAINST = {}
for i, name in ipairs({ "PERK_CORDYCEPS_FUNGUS_SET", "PERK_ITEM_SPECIAL_DAMAGE_RETURN", "PERK_ROCK",
    "PERK_TIME_SHIFT_SET_TIME_SHIFTER", "PERK_WARLOCK_SET_CURSE", "PERK_SENTINEL_SET_SUPER_RETURN",
    "PERK_SKANDA_SET_KARMA" }) do
    MAY_ARMORED_AGAINST[i] = sf2.perks.get("core:perks/" .. name)
end
local MAY_PLAN = { armored_against = MAY_ARMORED_AGAINST }

-- Enchantments each slot can hold, by type. One enemy never gets the same type twice.
-- Damage Return is left out on purpose (Seby, 2026-11-10).
local POOLS = {
    weapon = { "bleeding", "bloodrage", "enfeeble", "frenzy", "intoxication", "lifesteal",
        "magic_damage_recharge", "overheat", "precision", "stun", "time_bomb", "weakness" },
    ranged = { "bleeding", "bloodrage", "enfeeble", "frenzy", "intoxication", "lifesteal",
        "overheat", "precision", "stun", "time_bomb", "weakness" },
    magic = { "bleeding", "bloodrage", "enfeeble", "frenzy", "intoxication", "lifesteal",
        "overheat", "stun", "time_bomb", "weakness" },
    armor = { "damage_absorption_body", "frenzy_defense", "magic_pain_recharge",
        "overheat_defense", "regeneration", "rejuvenation", "shielding" },
    helm = { "critical_protection", "damage_absorption_head", "frenzy_defense",
        "magic_pain_recharge", "overheat_defense", "regeneration", "rejuvenation", "shielding" },
}
local SLOT_ORDER = { "weapon", "ranged", "magic", "armor", "helm" }
-- Magic charge enchantments do nothing for an enemy without magic (Seby, 2026-12-03).
local NEEDS_MAGIC = { magic_damage_recharge = true, magic_pain_recharge = true }
-- Act 1 enemies only get the forge's Simple recipe types, never Medium ones (Seby, 2026-12-04).
local SIMPLE = { precision = true, overheat = true, intoxication = true, weakness = true,
    magic_damage_recharge = true, bloodrage = true, overheat_defense = true, rejuvenation = true,
    damage_absorption_body = true, damage_absorption_head = true, magic_pain_recharge = true }
local function act_one(fight_id) return tostring(fight_id):find(":fights/zone_1/", 1, true) ~= nil end
local ENCHANTMENT_PREFIX = "core:perks/perk_item_special_"

local PERKS = {}
for slot, types in pairs(POOLS) do
    PERKS[slot] = {}
    for _, kind in ipairs(types) do
        PERKS[slot][kind] = sf2.perks.get(ENCHANTMENT_PREFIX .. kind .. "_" .. slot)
    end
end

local function enchanted(enemy)
    for _, perk in ipairs(enemy.perks) do
        if perk:sub(1, #ENCHANTMENT_PREFIX) == ENCHANTMENT_PREFIX then return true end
    end
    return false
end

-- Very Hard keeps 2-3 picks and Hard 1-2, both from the front of one ordered roll, so a
-- difficulty change only adds or removes enchantments.
-- The same save, fight and opponent always roll the same enchantments.
local function roll(seed, fight_id, enemy, tier)
    local stream = sf2.random.stream(seed, fight_id, enemy.index)
    local function next_value(count) return stream:integer(1, count) end
    -- Both counts are drawn every time so both difficulties read the same sequence.
    local hard_count, very_hard_count = next_value(2), 1 + next_value(2)
    local count = tier == "very_hard" and very_hard_count or hard_count
    local slots, has_magic = {}, false
    for _, slot in ipairs(SLOT_ORDER) do
        for _, owned in ipairs(enemy.slots) do
            if owned == slot then slots[#slots + 1] = slot end
        end
    end
    for _, owned in ipairs(enemy.slots) do
        if owned == "magic" then has_magic = true end
    end
    for i = #slots, 2, -1 do
        local j = next_value(i)
        slots[i], slots[j] = slots[j], slots[i]
    end
    local used, perks = {}, {}
    for _, slot in ipairs(slots) do
        if #perks >= count then break end
        -- Earlier picks never depend on count, so Hard's picks are the front of Very Hard's.
        local options = {}
        for _, kind in ipairs(POOLS[slot]) do
            if not used[kind] and (has_magic or not NEEDS_MAGIC[kind]) and (SIMPLE[kind] or not act_one(fight_id)) then
                options[#options + 1] = kind
            end
        end
        if #options > 0 then
            local kind = options[next_value(#options)]
            used[kind] = true
            perks[#perks + 1] = PERKS[slot][kind]
        end
    end
    return perks
end

-- Old Wounds: Sensei opponents lose their shift (content.sensei_balance); the save's difficulty still applies on top.
local sensei_strength = require("content.sensei_balance").strength

-- Fight strength stays within what on_prepare accepts (0.25..8).
local function clamp_strength(value)
    return math.max(0.25, math.min(8, value))
end

local function difficulty_plan(fight)
    if always_medium(fight.id) then return MAY_PLAN end
    local even = sensei_strength(fight.id)
    local tier = TIERS[sf2.saves.get(OPTION)]
    if tier == nil then return even ~= 1 and { strength = clamp_strength(even) } or nil end
    -- The arrow shows the save's difficulty in every fight, the dojo's sparring included;
    -- the fights the difficulty leaves alone get only the arrow.
    if fight.mode == "dojo" or fight.underworld or UNCHANGED[fight.mode] then
        return { arrow_color = tier.arrow, strength = even ~= 1 and clamp_strength(even) or nil }
    end
    local strength = clamp_strength((tier.strength or 1) * even)
    if fight.preview then return { strength = strength, minimum_ratio = tier.minimum_ratio } end
    -- A score victory is won on hits within its clock: the tiers' long rounds (Easy's 200 s)
    -- made it drag, so every tier plays it at SCORE_VICTORY_ROUND (owner, 2026-11-26).
    local round_time = fight.score_victory and SCORE_VICTORY_ROUND or tier.round_time
    -- A round shorter than the usual 99 s is the fight's own rule (a challenge's short clock):
    -- the difficulty keeps it (Seby, 2026-12-03).
    if not fight.endless and fight.round_time > 0 and fight.round_time < STANDARD_ROUND then round_time = nil end
    local plan = { round_time = round_time, strength = strength, minimum_ratio = tier.minimum_ratio,
        ai = tier.ai, ai_add = tier.ai_add, arrow_color = tier.arrow }
    -- An Ascension enemy already carries the trial's own enchantment (content.ascension_rules).
    if tier.enchantments and not fight.id:find(":fights/ascension_", 1, true) then
        local seed, enemies = sf2.saves.seed(), {}
        for _, enemy in ipairs(fight.enemies) do
            if not enchanted(enemy) then
                local perks = roll(seed, fight.id, enemy, tier.enchantments)
                if #perks > 0 then enemies[enemy.index] = { perks = perks } end
            end
        end
        plan.enemies = enemies
    end
    return plan
end

-- One on_prepare per mod: the difficulty's plan, plus the pacing perks core-perk bosses need
-- for DE128's own ability casts (content.boss_abilities).
local core_boss_pace_enemies = require("content.boss_abilities").core_boss_pace_enemies
-- Advertise the bridge to its dependent mod without changing either save.
sf2.text.register { id = "shades_compat_bridge", language = "eng", value = "shades_de128_bridge_v1" }
local SHADES_STRENGTH = { easy = 0.85, medium = 1.00, hard = 1.15, very_hard = 1.35 }

sf2.battles.on_prepare(function(fight)
    local id = fight.id or ""
    if id:find("^shades_roguelike:fights/") or id:find("|shades_roguelike:fights/", 1, true) then
        if fight.id:find("shades_sanctuary", 1, true) then return nil end
        local choice = sf2.saves.get(OPTION)
        local strength = SHADES_STRENGTH[choice] or SHADES_STRENGTH.medium
        if not fight.preview then
            sf2.log.info(string.format("Shades compatibility: DE128 difficulty=%s strength=%.2f",
                choice or "medium", strength))
        end
        return { strength = strength }
    end
    local plan = difficulty_plan(fight)
    local paces = core_boss_pace_enemies(fight)
    if paces == nil then return plan end
    local merged = {}
    for key, value in pairs(plan or {}) do merged[key] = value end -- MAY_PLAN is shared: copy
    local enemies = {}
    for index, entry in pairs(merged.enemies or {}) do enemies[index] = entry end
    for index, entry in pairs(paces) do
        local perks = {}
        for _, perk in ipairs(enemies[index] and enemies[index].perks or {}) do perks[#perks + 1] = perk end
        for _, perk in ipairs(entry.perks) do perks[#perks + 1] = perk end
        enemies[index] = { perks = perks }
    end
    merged.enemies = enemies
    return merged
end)

-- The dojo's Difficulty button opens Eclipse's difficulty screen (the same one a new save
-- shows) to change the difficulty or lock it for this save.
local BUTTON = sf2.ui.dojo_button { id = "difficulty",
    image = sf2.assets.sprite("core:de128/sprites/difficulty/button"),
    pressed_image = sf2.assets.sprite("core:de128/sprites/difficulty/button_pressed") }

sf2.story.on("dojo_button", function(event)
    if event.button == BUTTON then sf2.saves.show(OPTION) end
end)

-- A save the title screen could not ask (it opened before the mod's options were known)
-- is asked once on the map.
sf2.story.on("scene_enter", function(event)
    if event.scene == "map" and not sf2.saves.is_chosen(OPTION) then sf2.saves.show(OPTION) end
end)
