local sf2 = require("sf2")
local abilities = require("content.boss_abilities")

-- The archived War boss replaces the older Super-button whirlwind with a
-- RaidCharge cast. Its animation is copied unchanged from packaged core data.
sf2.moves.patch { move = "MagicWarAbilityPlayer", disable = true }

local HITS = { "snd_hit1", "snd_hit2", "snd_hit3", "snd_hit4", "snd_hit5", "snd_hit6" }

local function whirl(name, sequence, looped, time_scale)
    return { effect = {
        name = name, core_sequence = sequence, scale = 1.5, time_scale = time_scale, looped = looped,
        position = { node = "stomach", of = "self", x = 3, y = 15 }, follow = true,
    } }
end

local WEAPON_BASE, TICK_SHARE = 0.10, 0.4

local function whirl_hit(from, to, amount, hit, impulse)
    return {
        from = from, to = to,
        edges = { "EHand_1", "EFingers_1", "EArm_1", "EArm_2", "EForearm_2", "EHand_2", "EFingers_2", "EChest" },
        damage = { amount = amount, weapon = 0, unarmed = -25 },
        impulse = impulse, hit = hit,
        no_critical = true, body_part = "body", defense = { "body" },
        ignores_block = true, ignores_invulnerable = { "Evade", "Recovery", "Dash" },
    }
end

-- Game frames: the move starts at sample 1 with 3 frames per sample, so sample N is frames
-- 3N .. 3N + 2 (sample 3 is frame 9, 13 is 39, 14 is 42, 60 is 180, 70 ends on frame 212,
-- 80 on frame 242).
local move = sf2.moves.register {
    id = "war_whirl_player",
    animation = "core:gamedata/animations/binary/boss_war_ability",
    inherit = { "1key", "MagicPlayer", "Controlled", "SoundStrike" },
    first_sample = 1, last_sample = 81, priority = 110,
    events = "controlled",
    face = "enemy",
    align = "left_heel",

    when = {
        keys = "raid_charge",
        not_mod = { "WarRecharge", abilities.ready("war_whirl"), abilities.paced("war_whirl"), "Concussion", "Stun", "SilenceIcon" },
        controllable = true,
    },
    only_for = { any = abilities.lock("war_whirl"), rig = "Skeleton" },
    tactic_when = { all = {
        { distance = { axis = "x", max = 600, from = { pivot = "self" }, to = { node = "pelvis", of = "enemy" } } },
        { distance = { axis = "x", min = 400, from = { node = "pelvis", of = "self" }, to = { wall = "front", of = "self" } } },
    } },

    windows = { uninterruptible = { to = 242 } },
    -- One weapon-scaled hit on first contact, then a tick each second the enemy stays inside.
    -- Native move damage is base * the attacker's weapon attribute, so a normal weapon hit's
    -- base (0.1) is "100%" and a tick is 40% of it.
    -- Every hit is the vanilla whirl's: it knocks the enemy down (Physycal) with the same push.
    -- The windows follow one another over the vanilla attack (samples 14-70, frames 42-212), one
    -- a second, so whenever the arms touch the enemy in that second the hit lands; an attack
    -- hits once per window. (The ticks used to be 3-frame NoReaction windows, which the
    -- spinning arms mostly missed.)
    attacks = {
        whirl_hit(42, 101, WEAPON_BASE, "Physycal", { x = 150, y = -600 }),
        whirl_hit(102, 161, WEAPON_BASE * TICK_SHARE, "Physycal", { x = 150, y = -600 }),
        whirl_hit(162, 212, WEAPON_BASE * TICK_SHARE, "Physycal", { x = 150, y = -600 }),
        -- The fourth tick the whirl always had, kept so its total damage is unchanged.
        whirl_hit(213, 242, WEAPON_BASE * TICK_SHARE, "Physycal", { x = 150, y = -600 }),
    },

    on = {
        [9] = { whirl("MagicWarWhirlffectStart", "mgc_war_ability_start", false, 3), { sound = { "snd_blade_fury" } } },
        [39] = whirl("MagicWarWhirlffectMiddle", "mgc_war_ability_middle", true, 1),
        [180] = { { stop_effect = "MagicWarWhirlffectMiddle" },
            whirl("MagicWarWhirlffectMiddle", "mgc_war_ability_end", false, 3) },
        -- A hit that interrupts the whirl (ranged, magic, an ability) stops its effect and sound, as
        -- in vanilla; `finish` only runs when the whirl plays out. Armored melee hits run no `hit`
        -- actions (Eclipse 1.2.0), so they leave the whirl alone. Without this, interrupted whirls
        -- left their looping effect and the sound behind and they piled up (Emerald, 2026-12).
        hit = { { stop_effect = "MagicWarWhirlffectMiddle" }, { stop_sound = "snd_blade_fury" } },
        finish = { { stop_effect = "MagicWarWhirlffectMiddle" }, { stop_sound = "snd_blade_fury" } },
        strike = { sound = HITS },
    },
}

-- Opening wait and seconds between whirls; recorded as the boss's pacing for its HUD icon.
local WHIRL_DELAY, WHIRL_EVERY = 2, 6
local tactic = sf2.ai.register {
    id = "war_whirl", template = "Aggressive",
    on_decide = function(memory, event)
        if event.seconds < WHIRL_DELAY or event.seconds < (memory.next_whirl or 0) then return nil end
        for _, action in ipairs(event.actions) do
            if action.name == "de128:moves/war_whirl_player" then
                memory.next_whirl = event.seconds + WHIRL_EVERY
                return action
            end
        end
        return nil
    end,
}

return { move = move,
    tactic = abilities.pace(sf2.ai.name(tactic), "war_whirl", WHIRL_DELAY * 60, WHIRL_EVERY * 60,
        { "de128:moves/war_whirl_player" }) }
