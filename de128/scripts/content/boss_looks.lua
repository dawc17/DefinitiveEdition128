local sf2 = require("sf2")

-- Boss forms as looks (Eclipse's Armory Looks mode): beating a boss unlocks the body and head it
-- fought in, to wear over any gear. A look changes only what is drawn, never stats or hitboxes.
-- DE64 gave these forms as armor of their own, so wearing one meant giving up real armor.
-- Each form is listed under the Looks mode's FORMS, its tile showing the boss's portrait, and a
-- locked one says which boss to beat.

-- The base game's story bosses, by warrior template (stages.xml): their portrait, name key and forms.
local STORY_BOSSES = {
    { template = "lynx_claws", avatar = "boss_lynx", name = "NAME_LYNX",
      looks = { "core:items/armor/body_lynx", "core:items/helm/head_lynx" } },
    { template = "hermit_swords", avatar = "boss_hermit", name = "NAME_HERMIT",
      looks = { "core:items/helm/head_hermit" } },
    { template = "butcher_backswords", avatar = "boss_butcher", name = "NAME_BUTCHER",
      looks = { "core:items/armor/body_butcher", "core:items/helm/head_butcher" } },
    { template = "wasp_naginata", avatar = "boss_wasp", name = "NAME_WASP",
      looks = { "core:items/helm/head_wasp" } },
    -- Widow names her mask before the Underworld's young Widow, who wears it too (Seby, 2026-12-04).
    { template = "huntress_fan", avatar = "boss_huntress", name = "NAME_WIDOW",
      looks = { "core:items/helm/head_huntress" } },
    { template = "man_z7_titan", avatar = "boss_titan", name = "BOSS_TITAN",
      looks = { "core:items/armor/body_titan", "core:items/helm/head_titan" } },
    { template = "man_z7_hero_mephisto", avatar = "man_hero_composite_sword", name = "NAME_MEPHISTO",
      looks = { "core:items/helm/head_mephisto" } },
    { template = "man_z7_hero_abyss", avatar = "man_hero_composite_spear", name = "NAME_ABYSS",
      looks = { "core:items/helm/head_zone7_hero2" } },
    { template = "man_batons", avatar = "man_batons", name = "NAME_BRICK",
      looks = { "core:items/armor/body_brick", "core:items/helm/head_brick" } },
    { template = "man_z7_hero_golem", avatar = "man_hero_power_fists", name = "NAME_GOLEM",
      looks = { "core:items/armor/body_brick" } },
    { template = "woman_z7_hero_harpy", avatar = "girl_hero_shocker_claws", name = "NAME_HARPY",
      looks = { "core:items/helm/head_zone7_hero1" } },
    { template = "man_z7_scavenger1", avatar = "scavenger_1", name = "NAME_SCAVENGER",
      looks = { "core:items/armor/body_scavenger_1", "core:items/helm/head_scavenger_1" } },
    { template = "man_z7_scavenger2", avatar = "scavenger_2", name = "NAME_SCAVENGER",
      looks = { "core:items/armor/body_scavenger_2", "core:items/helm/head_scavenger_2" } },
    { template = "man_z7_scavenger4", avatar = "scavenger_4", name = "NAME_SCAVENGER",
      looks = { "core:items/armor/body_scavenger_4", "core:items/helm/head_scavenger_4" } },
    { template = "man_z7_tournament4", avatar = "man_z7_tournament_knobsticks", name = "NAME_SMOTHER",
      looks = { "core:items/armor/body_smother", "core:items/helm/head_smother" } },
    { template = "man_z7_corsair", avatar = "character_corsair", name = "characterCorsair",
      looks = { "core:items/helm/head_corsair" } },
}

-- Titan's form is drawn far bulkier than the fighter it sits on (its chest about twice as wide),
-- so it would mislead an opponent: campaign only.
local CAMPAIGN_ONLY = { ["core:items/armor/body_titan"] = true }

-- Gatekeeper's body is the Underworld raid boss's, not a form to collect (Seby, 2026-12-01).
local NOT_A_LOOK = { ["core:items/armor/body_gatekeeper"] = true }

-- A boss form: a core BODY_ armor or HEAD_ helm (core IDs are lower case).
local function form(id)
    if type(id) ~= "string" then return nil end
    local lower = id:lower()
    if NOT_A_LOOK[lower] then return nil end
    if lower:find("^core:items/armor/body_") or lower:find("^core:items/helm/head_") then return lower end
    return nil
end

local watched = {}
-- Each form's look options; the first boss that wears a form names it.
local marks, order = {}, {}

local function watch(fighter, items, avatar, name)
    local looks = {}
    for _, item in ipairs(items or {}) do
        local look = form(item)
        if look then
            looks[#looks + 1] = look
            if not marks[look] then
                marks[look] = { portrait = avatar, boss = name }
                order[#order + 1] = look
            end
        end
    end
    if fighter and #looks > 0 then watched[#watched + 1] = { fighter = fighter, looks = looks } end
end

local function unlock_beaten()
    for _, entry in ipairs(watched) do
        if sf2.profile.has_defeated(entry.fighter) then
            -- Every form here is a core armor or helm a boss fights in (mod Lua has no pcall).
            for _, look in ipairs(entry.looks) do sf2.profile.unlock_look(look) end
        end
    end
end

local function install(underworld)
    for _, boss in ipairs(STORY_BOSSES) do
        watch("core:warrior-templates/" .. boss.template, boss.looks, boss.avatar, boss.name)
    end
    -- Underworld bosses (a fighter with health bars, or a young story boss): their template's forms.
    for _, spec in ipairs(require("content.underworld_data").templates) do
        if spec.health_bars or spec.name:find("^Boss_") then
            watch(underworld.templates[spec.name], spec.items,
                spec.avatar and underworld.avatar(spec.avatar) or nil, spec.first_name)
        end
    end
    for _, look in ipairs(order) do
        local mark = marks[look]
        sf2.looks.patch {
            item = sf2.items.get(look), form = true, portrait = mark.portrait, boss = mark.boss,
            versus = not CAMPAIGN_ONLY[look],
        }
    end
    -- The Eclipse Titan reward's copies of his body and helm are gear, not looks: the core forms above
    -- are the ones listed, with his portrait.
    local reward = require("content.titan_reward_equipment")
    sf2.looks.patch { item = reward.form, hidden = true }
    sf2.looks.patch { item = reward.helm, hidden = true }
    -- Saves from before looks get the forms of the bosses already beaten.
    sf2.story.on("session", unlock_beaten)
    sf2.story.on("fight_end", function(event) if event.result == "win" then unlock_beaten() end end)
    sf2.story.on("raid_fight_end", function(event) if event.result == "win" then unlock_beaten() end end)
end

return { install = install }
