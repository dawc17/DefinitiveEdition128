local sf2 = require("sf2")

assert(type(sf2.game) == "table" and type(sf2.game.disable) == "function",
    "DE128 requires the public sf2.game.disable API.")
assert(type(sf2.game.timers) == "function",
    "DE128 requires the public sf2.game.timers API.")

-- Module order is explicit. Eclipse commits these declarations together.
require("content.map_buttons")
require("content.menu_art")
require("content.services")
require("content.timers")
require("content.forge")
require("content.shocking_strike")
require("content.hex_shield")
require("content.equipment")
require("content.combat_equipment")
-- Rifle and Musket Super Slash recharge for 3 seconds; the Musket ball flies faster.
require("content.rifle_musket")
require("content.chinese_swords")
require("content.weapon_lab")
require("content.restored_weapons")
require("content.sphere1")
require("content.sphere2")
require("content.sphere3")
require("content.combo_sphere3")
require("content.mind_throw")
require("content.restored_equipment")
require("content.shared_moves")
require("content.unarmed_moves")
require("content.shadow_cloak")
require("content.wasp_fly")
require("content.butcher_earthquake")
require("content.hermit_storm")
require("content.war_whirl")
require("content.gatekeeper_power_field")
require("content.cronos_power_field")
require("content.blackness_grasp")
require("content.ability_magics")
require("content.saturn_blaster")
require("content.dandy_lightning_chain")
-- The player's Lightning Chain special: its raid charge cast (bolts and numbers in content.lightning_chain).
require("content.lightning_chain_cast")
require("content.shop")
require("content.underworld_equipment")
require("content.titan_reward_equipment")
-- Ranged throws recharge for 4 s and a ranged hit silences the opponent's magic for 5 s.
require("content.ranged_recharge")
require("content.rewards")
require("content.progression")
require("content.campaign_music")
require("content.map_positions")
-- Owner stages.xml (2026-11) deltas for core battles.
require("content.stages_2026_11")
require("content.dojo_changer")
-- After the story Titan: a dojo button to change the player's portrait.
require("content.avatar_changer")
-- Options > Mod settings: bladed weapons can use the old knife swing sounds.
require("content.old_knife_sounds")
-- Options > Mod settings: story fights can use the Special Edition locations.
require("content.se_locations")
-- Options > Mod settings: eight tracks can play their Special Edition versions (off by default).
require("content.se_music")
-- Owner battle previews (2026-11) for single fights that share a stage picture.
require("content.battle_previews")
-- Per-save difficulty: Easy, Medium (DE128 as designed), Hard and Very Hard.
require("content.difficulty")

-- The mythical set enchantments' charge in the fight meter.
require("content.mythical_meters")
-- Time Shift's slow also stops the slowed fighter's ranged throws, magic and boss abilities.
require("content.time_shift")
-- Sensei story: guard templates and RaidCharge availability are synthesized from
-- archive evidence (see sensei_guard_templates.lua, sensei_raid_charge_state.lua).
require("content.sensei_story").install_default()
-- Underworld: all eight archived tiers, sharing the story's RaidCharge rule, plus
-- the archived intro (after Lynx 2), toggle gating and the 32 bosses' dialogues.
local raid_charge = require("content.sensei_raid_charge").register(require("content.sensei_raid_charge_state").create())
local underworld = require("content.underworld").install(raid_charge)
-- Sealed Underworld bosses (every boss's normal fight): seals, Prepare, elixirs and Momentum;
-- saves each boss's seal after its fights. The pre-fight menu opens from the boss's entry in
-- underworld_story, or straight away for the six bosses without a story. The old Volcano
-- prototype (content.underworld_phased) is no longer installed: Volcano's own fight is sealed.
require("content.underworld_seals").install(underworld)
require("content.underworld_story").install(underworld)
-- Boss forms as looks: beating a boss unlocks the body and head it wore, to wear over any gear
-- (Eclipse's Armory Looks mode). Titan's form is campaign only.
require("content.boss_looks").install(underworld)
-- Challengers: seven post-Titan duels whose first win grants the opponent's weapon.
require("content.challengers").install(raid_charge)
-- Deterministic forge: choose-mode recipes; reads the bosses registered above.
require("content.forge_choice").install(underworld)
-- Ascension (Act 2's Challenge 2): the Puppeteer's ticketed five-fight Monk set event, restored
-- from Marmalade SF2 1.9.38. Needs Eclipse's lottery, resistance and entry_per = "run" API.
require("content.ascension")
-- The Nettspend Pantheon: a secret story boss (five bodyguards, then Czapla) on a page
-- reached by swiping left past Act 1 through an empty void, every fight tuned like a
-- Challenger duel (sharing the story's RaidCharge rule). Needs Eclipse's secret map pages.
require("content.pantheon").install(raid_charge)

sf2.log.info("DE128 " .. sf2.mod.version .. " registered.")
