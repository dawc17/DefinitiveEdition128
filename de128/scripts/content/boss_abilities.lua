local sf2 = require("sf2")
local words = require("content.text")

-- Boss-ability enchantments granted by DE128's Special Recipes I and II.
-- Authority: Assets/DExml/perks.xml PERK_SHADOW_CLOAK .. PERK_TITANS_SHIELD
-- (PerkType="Combo", Button="RaidCharge"), list.xml's single-item SpecialRecipe
-- sets (name = perk Alias, description = set Brief) and forge.xml's Abilities
-- recipes. The archive is research input only; this module executes no XML.
--
-- Core keeps its own PERK_* boss-AI perks: they still unlock these moves for
-- opponents and set the native *Recharge flags. The perks below are the player's
-- versions. A combo perk only takes effect while all five equipped pieces carry
-- it, so at most one of them is active at a time.
--
-- PERK_SHADOW_CLOAK's player version is registered below on its own (Lynx's PERK_INVISIBILITY
-- is a different, Super-button ability); content.shadow_cloak lets it unlock the game's move.
--
-- Readiness on the HUD: every fighter carrying one of these abilities shows its icon
-- while it can be used and the greyed icon (with the remaining-time sweep) while it
-- recharges, through sf2.perks.recharge_indicator. The player's recharge is a timed
-- flag. A boss's is its core perk's native flag, plus, for DE128's own boss tactics,
-- a pacing flag that follows the tactic's cadence (see pace_perk below).

-- Each ability enchantment has its own behavior table, registered under its perk's ID, so
-- its special rules (content.specials.*) can keep their own state beside the recharge.
local specials = require("content.specials")

-- Flag names seen by native move conditions: <qualified behavior ID>:<key>.
local function flag(key)
    return sf2.mod.id .. ":behaviors/" .. key .. ":" .. key
end

-- Owner-supplied enchantment icons (Tools/Recovery/ImportDE128AbilityIcons.py):
-- sprites/abilities/<key> while ready, <key>_cooldown (greyed) while recharging.
local function icon(key)
    return sf2.assets.sprite("core:de128/sprites/abilities/" .. key)
end

local function cooldown_icon(key)
    return sf2.assets.sprite("core:de128/sprites/abilities/" .. key .. "_cooldown")
end

-- key: frames/initial_frames from the perk's <Set>; native: the core perk's
-- <Set FlagName> (vanillaXml perks.xml); triggers: exact animation
-- names whose start begins the recharge (DE AnimationStart _AnimationName);
-- hit_moves: begin the recharge when hit during these instead (Hermit Storm's
-- PostHit Player="Me" trigger).
local abilities = {
    -- The storm also recharges when its raid charge cancel (content.hermit_storm) lands the fighter.
    hermit_storm = { core = "PERK_HERMITSTORM", native = "HermitStormRecharge", frames = 420, initial_frames = 300,
        triggers = { "de128:moves/hermit_storm_cancel" },
        hit_moves = { "de128:moves/hermit_storm_player", "de128:moves/hermit_storm_idle" } },
    earthquake = { core = "PERK_EARTHQUAKE", native = "EarthquakeRecharge", frames = 420, recharge_on_end = true,
        triggers = { "de128:moves/butcher_earthquake_player" } },
    -- Flight recharges in 8 seconds (Seby's Flight plan, 2026-11-29; content.special_wasp_fly).
    wasp_fly = { core = "PERK_WASPFLY", native = "WaspFlyRecharge", frames = 480,
        triggers = { "de128:moves/wasp_fly_150", "de128:moves/wasp_fly_200",
            "de128:moves/wasp_fly_300", "de128:moves/wasp_fly_370" } },
    teleportation = { core = "PERK_TELEPORTATION", native = "TeleportationRecharge", frames = 360,
        triggers = { "WidowTeleportationStart" } },
    -- Summoned by content.special_assistants, which starts this recharge when the assistant leaves.
    assistants = { core = "PERK_ASSISTANTS", native = "AssistantsRecharge", frames = 480, triggers = {} },
    rat_wave = { core = "PERK_RAT_WAVE", native = "RatWaveRecharge", frames = 420,
        triggers = { "RatWavePlayer" } },
    war_whirl = { core = "PERK_WAR_WHIRL", native = "WarRecharge", frames = 600,
        triggers = { "de128:moves/war_whirl_player" } },
    -- The player's cast is DE128's own (content.lightning_chain_cast); Dandy keeps LightingChainPlayer.
    lightning_chain = { core = "PERK_LIGHTING_CHAIN", native = "LightningChainCD", frames = 600, initial_frames = 300,
        triggers = { "de128:moves/lightning_chain_player" } },
    fear_ray = { core = "PERK_FEAR_RAY", native = "FearRecharge", frames = 600,
        triggers = { "PerkFearRayPlayer" } },
    power_field = { core = "PERK_POWER_FIELD", native = "GateKeeperPowerFieldCD", frames = 420,
        triggers = { "de128:moves/gatekeeper_power_field" } },
    grasp_of_darkness = { core = "PERK_GRASP_OF_DARKNESS", native = "GraspOfDarknessCD", frames = 600,
        triggers = { "de128:moves/blackness_grasp_player" } },
}

local order = { "hermit_storm", "earthquake", "wasp_fly", "teleportation", "assistants", "rat_wave",
    "war_whirl", "lightning_chain", "fear_ray", "power_field", "grasp_of_darkness" }

local function set_of(list)
    local result = {}
    for _, name in ipairs(list or {}) do result[name] = true end
    return result
end

for _, key in ipairs(order) do
    local ability = abilities[key]
    ability.trigger_set = set_of(ability.triggers)
    ability.hit_set = set_of(ability.hit_moves)
end

-- The initial recharge starts on the first combat tick: flags and button
-- cooldowns need a processing round, which round-begin callbacks precede.
-- The flag is timed, so native modifier expiry ends the recharge and the
-- recharge indicator sweeps the greyed icon over its remaining frames.
local recharge = require("content.ability_recharge")

local recharge_parameters = {
    key = { type = "string" },
    frames = { type = "integer" },
    initial_frames = { type = "integer" },
}

-- The recharge, plus whatever the ability's content.specials module adds. A special's
-- `state` fields sit beside `started`; its callbacks run after the recharge's own.
local function ability_behavior(key)
    local special = specials[key] or {}
    local fields = { started = false }
    for name, default in pairs(special.state or {}) do fields[name] = default end
    local behavior = {
        parameters = recharge_parameters,
        state = { lifetime = "round", fields = fields },
    }
    local base = {
        -- DE quests.xml ShowRaidChargeButton: an active ability shows RaidCharge
        -- outside raids too, from the round's start (its stances included). Opponents
        -- have no button; the call is then a no-op.
        on_round_begin = function(self, fighter)
            fighter:set_control_visible("raid_charge", true)
        end,
        on_tick = function(self, fighter)
            if self.state.started then return end
            self.state.started = true
            recharge(self, fighter, self.params.initial_frames)
            fighter:set_control_visible("raid_charge", true)
        end,
        on_animation_start = function(self, fighter, event)
            local ability = abilities[self.params.key]
            if event.target == "self" and ability.trigger_set[event.animation_name] then
                recharge(self, fighter, self.params.frames)
            end
        end,
        -- An interrupted move may send no end event, so this only restarts the cooldown begun above.
        on_animation_end = function(self, fighter, event)
            local ability = abilities[self.params.key]
            if event.target == "self" and ability.recharge_on_end and ability.trigger_set[event.animation_name] then
                recharge(self, fighter, self.params.frames)
            end
        end,
        on_post_hit = function(self, fighter, event)
            local hit_set = abilities[self.params.key].hit_set
            if event.target ~= "self" or next(hit_set) == nil then return end
            local snapshot = fighter:snapshot()
            local animation = snapshot and snapshot.self and snapshot.self.animation
            if animation and hit_set[animation.name] then
                recharge(self, fighter, self.params.frames)
            end
        end,
    }
    for name, callback in pairs(base) do behavior[name] = callback end
    for name, callback in pairs(special) do
        if name ~= "state" then
            local first = behavior[name]
            behavior[name] = first and function(self, fighter, event)
                first(self, fighter, event)
                callback(self, fighter, event)
            end or callback
        end
    end
    return behavior
end

local perks = {}
-- Names and descriptions are the archive's own keys in Eclipse's English text.
local ability_text = {
    shadow_cloak = { "LynxAbil_invisibility", "special.shadow_cloak.description" },
    hermit_storm = { "HermitAbil_storm", "special.hermit_storm.description" },
    earthquake = { "ButcherAbil_earthquake", "special.earthquake.description" },
    wasp_fly = { "WaspAbil_flight", "special.wasp_fly.description" },
    teleportation = { "HuntressAbil_teleportation", "special.teleportation.description" },
    assistants = { "ShogunAbil_calltoarms", "special.assistants.description" },
    rat_wave = { "RatAbil", "special.rat_wave.description" },
    war_whirl = { "WarAbil", "special.war_whirl.description" },
    lightning_chain = { "LightningAbil", "special.lightning_chain.description" },
    fear_ray = { "FearAbil", "FearRayDesc" },
    power_field = { "PowerFieldAbil", "special.power_field.description" },
    grasp_of_darkness = { "BlacknessHugAbility", "BlacknessHugDesc" },
    titans_shield = { "TitanShield", "HexShieldDesc" },
}
-- Perks must own their text, so each perk registers its copy once (pace perks share them).
local owned = {}
local function own(id, key)
    owned[id] = owned[id] or words.own(id, key)
    return owned[id]
end
local function ability_name(key) return own("ability." .. key .. ".name", ability_text[key][1]) end
local function ability_description(key) return own("ability." .. key .. ".description", ability_text[key][2]) end

local flags = {}
local core_perks = {}
for _, key in ipairs(order) do
    local ability = abilities[key]
    perks[key] = sf2.perks.register {
        id = key,
        display_name = ability_name(key),
        description = ability_description(key),
        icon = icon(key),
        kind = "combo",
        behavior = ability_behavior(key),
        parameters = { key = key, frames = ability.frames, initial_frames = ability.initial_frames or ability.frames },
    }
    flags[key] = flag(key)
    core_perks[key] = sf2.perks.get("core:perks/" .. ability.core)
end

-- PERK_TITANS_SHIELD: the first incoming hit after each 600-frame recharge is
-- negated (ModAttributes DamageFactor=-900000 on the attacker for one frame).
-- The shield is down while its timed "down" flag lasts.
local function shield_recharge(self, fighter)
    fighter:clear_flag("down")
    fighter:set_flag("down", self.params.cooldown)
end

local shield_behavior = {
    parameters = { cooldown = { type = "integer" } },
    state = { lifetime = "round", fields = {
        started = false,
    } },
    on_tick = function(self, fighter)
        if self.state.started then return end
        self.state.started = true
        shield_recharge(self, fighter)
    end,
    on_damage_resolving = function(self, fighter, event)
        if self.state.started and event.damage > 0 and not fighter:has_flag("down") then
            fighter:scale_incoming_damage(0)
            shield_recharge(self, fighter)
        end
    end,
}

perks.titans_shield = sf2.perks.register {
    id = "titans_shield",
    display_name = ability_name("titans_shield"),
    description = ability_description("titans_shield"),
    icon = icon("titans_shield"),
    kind = "combo",
    behavior = shield_behavior,
    parameters = { cooldown = 600 },
}

-- PERK_SHADOW_CLOAK (alias LynxAbil_invisibility, "Smoke Bomb"):
-- <Set Frames="600" InvisibilityFrames="650" InitialFrames="300">.
-- * RoundStageStart Fight: recharge for InitialFrames.
-- * Frame 13 of ShadowCloakPlayer, while neither cloaked nor recharging: cloak the
--   model and make the player's hits unblockable for InvisibilityFrames. The archive
--   tints the model #FFFFFF80; DE128 draws Eclipse's glass cloak instead (owner's call,
--   2026-10-13: per-part alpha on the rig showed every overlap).
--   (The archive also runs <DisableInterval Uninterrupt> there; the move's own
--   Uninterrupt interval ends at that frame.)
-- * HitPreCrit on the enemy with Block=1 while unblockable: <SetHit Block="0">.
-- * When the cloak's timeout expires: recharge for Frames.
-- The archive's HitPostCrit trigger needs the cloak present after its timeout flag has
-- gone, which the timeout's own expiry trigger prevents, so being hit does not end it.
local cloak_behavior_id = "shadow_cloak"
local function cloak_flag(key)
    return sf2.mod.id .. ":behaviors/" .. cloak_behavior_id .. ":" .. key
end
local cloak_move = "ShadowCloakPlayer"
local cloak_buff = sf2.assets.sprite("core:ui/skills/IconInvisibility_Blue")
local cloak_crit_roll = sf2.random.stream("de128", "shadow_cloak_crit")

local function cloak_recharge(fighter, frames)
    fighter:clear_flag("recharge")
    fighter:set_flag("recharge", frames)
    fighter:set_button_cooldown("raid_charge", frames)
end

local cloak_behavior = {
    parameters = {
        frames = { type = "integer" },
        invisibility_frames = { type = "integer" },
        initial_frames = { type = "integer" },
        safe_frames = { type = "integer" },
    },
    state = { lifetime = "round", fields = {
        started = false,
        cloaked = false,
    } },
    -- The RaidCharge button shows from the round's start, as the other abilities' does.
    on_round_begin = function(self, fighter)
        fighter:set_control_visible("raid_charge", true)
    end,
    on_tick = function(self, fighter)
        if not self.state.started then
            self.state.started = true
            cloak_recharge(fighter, self.params.initial_frames)
            fighter:set_control_visible("raid_charge", true)
            return
        end
        if self.state.cloaked then
            -- InvisibilityTimeout_flag expired.
            if not fighter:has_flag("active") then
                self.state.cloaked = false
                cloak_recharge(fighter, self.params.frames)
            end
            return
        end
        if fighter:has_flag("recharge") then return end
        local snapshot = fighter:snapshot()
        local animation = snapshot and snapshot.self and snapshot.self.animation
        if animation and animation.name == cloak_move and animation.frame == 13 then
            local frames = self.params.invisibility_frames
            fighter:set_cloak(frames)
            fighter:show_status_icon("cloak", cloak_buff, frames)
            fighter:set_flag("active", frames)
            fighter:set_flag("safe", self.params.safe_frames)
            self.state.cloaked = true
        end
    end,
    on_hit_pre_crit = function(self, fighter, event)
        if event.target == "opponent" and event.blocked and fighter:has_flag("active") then
            fighter:set_hit_blocked(false)
        end
    end,
    on_hit_post_crit = function(self, fighter, event)
        if event.target == "opponent" and event.ranged and not event.blocked and not event.critical
            and fighter:has_flag("active") and cloak_crit_roll:number() < 0.5 then
            fighter:set_hit_critical(true)
        end
    end,
    -- Revised plan: unblockable hits, a 50% crit chance on ranged hits, +3 base damage on
    -- normal attacks, the ranged passive rising from 50% to 75%; hits landed on the cloaked
    -- player after its first 8 seconds reveal it, blocked hits do not.
    on_post_hit = function(self, fighter, event)
        local active = fighter:has_flag("active")
        if event.target == "opponent" then
            if event.ranged then
                fighter:scale_outgoing_damage(active and 1.75 or 1.5)
            elseif active and not event.magic then
                fighter:add_outgoing_damage(0.03)
            end
        elseif active and not event.blocked and not fighter:has_flag("safe") then
            fighter:clear_flag("active")
            fighter:clear_cloak()
            fighter:clear_status_icon("cloak")
        end
    end,
}

perks.shadow_cloak = sf2.perks.register {
    id = "shadow_cloak",
    display_name = ability_name("shadow_cloak"),
    description = ability_description("shadow_cloak"),
    icon = icon("shadow_cloak"),
    kind = "combo",
    behavior = cloak_behavior,
    parameters = { frames = 480, invisibility_frames = 960, initial_frames = 300, safe_frames = 480 },
}
flags.shadow_cloak = cloak_flag("recharge")

-- DE128's boss tactics pace their casts themselves (memory.next_* in each tactic).
-- A pacing perk on such a boss mirrors that cadence in a timed flag no move checks,
-- so the boss's icon is greyed exactly while its tactic waits. Its first-round
-- delay is the tactic's opening wait; later rounds start with the core perk's own
-- native recharge. Created on demand while warriors register; one per cadence.
local pace_flag_behavior = "boss_ability_pace"
local pace_moves = {}
local pace_behavior = {
    parameters = {
        id = { type = "string" },
        key = { type = "string" },
        frames = { type = "integer" },
        initial_frames = { type = "integer" },
    },
    state = { lifetime = "fight", fields = {
        started = false,
    } },
    on_tick = function(self, fighter)
        if self.state.started then return end
        self.state.started = true
        if self.params.initial_frames > 0 then fighter:set_flag(self.params.key, self.params.initial_frames) end
    end,
    on_animation_start = function(self, fighter, event)
        if event.target == "self" and pace_moves[self.params.id][event.animation_name] then
            fighter:clear_flag(self.params.key)
            fighter:set_flag(self.params.key, self.params.frames)
        end
    end,
    -- A hit during the ability (Hermit's storm) restarts the wait, as the core perk's PostHit
    -- trigger did: the storm only ends on a hit, often after the wait from its cast had run out.
    on_post_hit = function(self, fighter, event)
        local hit_set = abilities[self.params.key].hit_set
        if event.target ~= "self" or next(hit_set) == nil then return end
        local snapshot = fighter:snapshot()
        local animation = snapshot and snapshot.self and snapshot.self.animation
        if animation and hit_set[animation.name] then
            fighter:clear_flag(self.params.key)
            fighter:set_flag(self.params.key, self.params.frames)
        end
    end,
}

local pace_perks = {}
-- A behavior is registered under the ID of the first perk that uses it, and pacing perks are
-- created on demand. This anchor perk is the first user, so the pacing flags are always named
-- "<mod>:behaviors/boss_ability_pace:<key>" whichever cadence is created first. Nothing equips it.
sf2.perks.register {
    id = pace_flag_behavior,
    display_name = ability_name("hermit_storm"),
    description = ability_description("hermit_storm"),
    behavior = pace_behavior,
    parameters = { id = pace_flag_behavior, key = "hermit_storm", frames = 0, initial_frames = 0 },
}
-- key: ability; initial/frames: the tactic's opening wait and cadence in native
-- frames; moves: the cast moves whose start the tactic paces.
local function pace_perk(key, initial, frames, moves)
    local id = "boss_pace_" .. key .. "_" .. initial .. "_" .. frames
    if not pace_perks[id] then
        pace_moves[id] = set_of(moves)
        pace_perks[id] = sf2.perks.register {
            id = id,
            display_name = ability_name(key),
            description = ability_description(key),
            behavior = pace_behavior,
            parameters = { id = id, key = key, frames = frames, initial_frames = initial },
        }
    end
    return pace_perks[id]
end

-- Tactic name -> its pacing spec, recorded by the module that registers the tactic.
local tactic_paces = {}
local function pace(tactic, key, initial, frames, moves)
    assert(abilities[key], "Unknown boss ability " .. tostring(key))
    tactic_paces[tactic] = { key = key, initial = initial, frames = frames, moves = moves }
    return tactic
end

-- The pacing perk for a warrior using this tactic, or nil for unpaced tactics.
local function pace_perk_for(tactic)
    local spec = tactic_paces[tactic]
    return spec and pace_perk(spec.key, spec.initial, spec.frames, spec.moves) or nil
end

-- Bosses on a core tactic (the story's Hermit, Butcher...) cast DE128's own moves, which their
-- core perk's native recharge triggers never see (those name the disabled native casts), so after
-- the round's opening wait they could cast again at once (Seby 2026-11-30: Hermit's storm). Each
-- fight gives such a boss a pacing perk at the core perk's own recharge length, unless a DE128
-- tactic already paces it (content.difficulty's on_prepare adds them: one handler per mod).
-- Registered now: perks cannot be registered while a fight prepares.
local core_boss_casts = {
    hermit_storm = { "de128:moves/hermit_storm_player" },
    earthquake = { "de128:moves/butcher_earthquake_player" },
    war_whirl = { "de128:moves/war_whirl_player" },
    power_field = { "de128:moves/gatekeeper_power_field" },
    grasp_of_darkness = { "de128:moves/blackness_grasp_player" },
}
local core_boss_paces = {}
for _, key in ipairs(order) do
    if core_boss_casts[key] then
        core_boss_paces[#core_boss_paces + 1] = { core = ("core:perks/" .. abilities[key].core):lower(),
            perk = pace_perk(key, 0, abilities[key].frames, core_boss_casts[key]) }
    end
end

-- on_prepare's enemies table for these bosses, or nil.
local function core_boss_pace_enemies(fight)
    if fight.preview or fight.mode == "dojo" then return nil end
    local enemies
    for _, enemy in ipairs(fight.enemies) do
        local owned, paced_already = {}, false
        for _, perk in ipairs(enemy.perks) do
            owned[perk:lower()] = true
            if perk:find(":perks/boss_pace_", 1, true) then paced_already = true end
        end
        if not paced_already then
            local add = {}
            for _, row in ipairs(core_boss_paces) do
                if owned[row.core] then add[#add + 1] = row.perk end
            end
            if #add > 0 then
                enemies = enemies or {}
                enemies[enemy.index] = { perks = add }
            end
        end
    end
    return enemies
end

-- Bosses show the same icons as the player's enchantments: Seby's ability icons
-- (sprites/abilities/<key>, greyed <key>_cooldown while recharging). They replaced DE's
-- perks.xml skill icons (IconAscetism, IconCruelty, ...) on bosses at Seby's request,
-- 2026-11-24. Bosses use the same ability moves as the sets but none of their passives,
-- which live on the player's enchantments only.
--
-- One indicator per perk: the player's enchantment watches its timed recharge; a
-- boss's core perk watches the native flag and the DE128 pacing flag.
for _, key in ipairs(order) do
    sf2.perks.patch { perk = perks[key], recharge_indicator = { flags = { flags[key] },
        ready = icon(key), cooldown = cooldown_icon(key) } }
    sf2.perks.patch { perk = core_perks[key], recharge_indicator = {
        flags = { abilities[key].native, sf2.mod.id .. ":behaviors/" .. pace_flag_behavior .. ":" .. key },
        ready = icon(key), cooldown = cooldown_icon(key) } }
end
sf2.perks.patch { perk = perks.titans_shield, recharge_indicator = { flags = { sf2.mod.id .. ":behaviors/titans_shield:down" },
    ready = icon("titans_shield"), cooldown = cooldown_icon("titans_shield") } }
-- Greyed while cloaked too: the move cannot be cast again until the recharge ends.
sf2.perks.patch { perk = perks.shadow_cloak, recharge_indicator = { flags = { cloak_flag("recharge"), cloak_flag("active") },
    ready = icon("shadow_cloak"), cooldown = cooldown_icon("shadow_cloak") } }
-- Bosses carrying other core perks get the same icons.
-- Smoke-bomb invisibility (Lynx, Puppeteer): the core perk's recharge flag, and greyed while
-- invisible, as above. Shown on the player's side only: on an opponent the icons would give
-- away when it is cloaked or can cloak again.
sf2.perks.patch { perk = sf2.perks.get("core:perks/PERK_INVISIBILITY"),
    recharge_indicator = { flags = { "InvisibilityRecharge", "Invisibility" },
        ready = icon("shadow_cloak"), cooldown = cooldown_icon("shadow_cloak") },
    opponent_icons = false }
-- Titan's shield: down while the core perk's timed CooldownIcon lasts (after each blocked hit
-- and at the start of the round).
sf2.perks.patch { perk = sf2.perks.get("core:perks/PERK_TITANS_SHIELD"),
    recharge_indicator = { flags = { "CooldownIcon" },
        ready = icon("titans_shield"), cooldown = cooldown_icon("titans_shield") } }
-- The Stalker's Fly (Man_Stalker's wall jump, core PERK_HUNTERFLY) is the Wasp's wall jump:
-- the wasp_fly icon instead of the core perk's IconAccuracy. HunterFlyRecharge is the core
-- perk's own flag, renewed on the start of every HunterFly_* move (template HunterFly) for the
-- perk's Frames.
sf2.perks.patch { perk = sf2.perks.get("core:perks/PERK_HUNTERFLY"),
    recharge_indicator = { flags = { "HunterFlyRecharge" },
        ready = icon("wasp_fly"), cooldown = cooldown_icon("wasp_fly") } }

-- Requirement for de128-registered ability moves: the core boss perk (opponents) or
-- the player's enchantment. A list for `any`, so a move writes
-- only_for = { any = abilities.lock("x"), rig = "Skeleton" }.
local function lock(key)
    return { { perk = core_perks[key] }, { perk = perks[key] } }
end

-- Flag name for a move's `not_mod` list: the player's recharge for this ability has finished.
local function ready(key)
    return flags[key]
end

-- Flag name for a move's `not_mod` list: a boss's DE128 pacing flag for this ability. The core
-- perks re-arm their native flags only on their native moves' start, and DE128's casts replace
-- those moves, so without this a cast is gated only at round start and whichever AI picks it
-- (the Lua tactic or the native fallback while it waits) can repeat it at once.
local function paced(key)
    assert(abilities[key], "Unknown boss ability " .. tostring(key))
    return sf2.mod.id .. ":behaviors/" .. pace_flag_behavior .. ":" .. key
end

-- Flag name for a move's `not_mod` list: the Shadow Cloak is not active (the archive's UnblockableActive).
local function uncloaked()
    return cloak_flag("active")
end

-- Native moves keep their core perk lock and gain the enchantment as an alternative.
local function extend_lock(key, move)
    sf2.moves.patch { move = move, perk_locks = { add = { { source_perk = core_perks[key], perk = perks[key] } } } }
end

return {
    perks = perks,
    flags = flags,
    core_perks = core_perks,
    lock = lock,
    ready = ready,
    paced = paced,
    uncloaked = uncloaked,
    extend_lock = extend_lock,
    pace = pace,
    pace_perk_for = pace_perk_for,
    core_boss_pace_enemies = core_boss_pace_enemies,
}
