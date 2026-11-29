local sf2 = require("sf2")
local text = require("content.text")

-- The Nettspend Pantheon: a secret story boss. Swiping left past Act 1 crosses an empty void
-- to a second page where the battle waits. It plays as every story boss does: five
-- bodyguards, one after another, then Czapla. Each fighter wears its Discord picture as its
-- portrait and has its own fight track. Every fight is tuned like the Challenger duels
-- (content.challengers): the same stat alignment to the player, damage factors, rules and
-- round length, so all six scale with the player's level and are as hard as a Challenger.
-- Before each fight the fighter speaks in the game's own story dialog; Czapla's plays a clip.

local function sprite(name)
    return sf2.assets.sprite("sprites/pantheon/" .. name)
end

local function audio(name)
    return sf2.assets.audio("audio/pantheon/" .. name)
end

local LAVA = "core:locations/shades_fiery_lava_valley" -- Fiery Lava Valley (Shades)
local WATERFALL = "core:locations/waterfall_se"        -- Waterfall (SE)

-- Loadouts in slot order: weapon, armor, helm, ranged, magic. No enchantments.
local BODYGUARDS = {
    { key = "ruckus", music = "fight8_final_boss", line = true, -- the May fight's theme
      items = { "weapon/WEAPON_BUTCHER_KNIVES", "armor/ARMOR_ALLOY", "helm/HELM_FACELESS_MASK",
                "ranged/RANGED_NEEDLE", "magic/MAGIC_C2_Z2_MONK_ROOT_STUN" } },
    { key = "mudkip", music = audio("mudkip"), line = true,
      items = { "weapon/WEAPON_C2_Z2_MONK_KATAR", "armor/ARMOR_ADAMANTINE_PLATEMAIL", "helm/HELM_SNOW",
                "ranged/RANGED_NEEDLE", "magic/MAGIC_SAWMILL" } },
    { key = "seby", music = "fight31_graveyard_ships", line = true, -- the full Monk set
      items = { "weapon/WEAPON_C2_Z2_MONK_KATAR", "armor/ARMOR_C2_Z2_MONK", "helm/HELM_C2_Z2_MONK",
                "ranged/RANGED_C2_Z2_MONK_SHURIKEN", "magic/MAGIC_C2_Z2_MONK_ROOT_STUN" } },
    { key = "ken", music = audio("ken"), line = true,
      items = { "weapon/WEAPON_SICKLES", "armor/ARMOR_PATRIARCH_MANTLE", "helm/HELM_ASCENDANCY",
                "ranged/RANGED_THROWING_AXE", "magic/MAGIC_C2_Z2_MONK_ROOT_STUN" } },
    { key = "noreal", music = audio("noreal"), line = true, -- unarmed, no ranged
      items = { "weapon/Fists", "armor/ARMOR_ADAMANTINE_PLATEMAIL", "helm/HELM_CELESTIAL",
                "ranged/NoRanged", "magic/MAGIC_SAWMILL" } },
}

-- Czapla says nothing: his dialogue plays a clip (75 frames, 8 to a row, at 25 per second).
local BOSS = { key = "czapla", music = audio("czapla"),
    picture = { sprite = sprite("czapla_dialog"), columns = 8, frames = 75, fps = 25 },
    items = { "weapon/WEAPON_ANNIVERSARY_10TH", "armor/BODY_BRICK", "helm/HELM_ASSASSIN",
              "ranged/RANGED_ASSASSINS_DAGGER", "magic/MAGIC_KARCER_HUNGER_SET" } }

-- The Challenger duels' tuning (content.challengers), for every fight here.
local ALIGNMENTS = {
    { factor = 1, shift = 0, priority = 1 },
    { factor = 0.965, shift = 7, priority = 1 },
    { factor = 0, shift = 7, priority = 1 },
}

local function install(raid_charge_rule)
    assert(raid_charge_rule, "Pantheon fights need the shared RaidCharge conditional rule")
    local default = sf2.fighters.get("core:warrior-templates/default")
    local rules = {
        { kind = "perk", perk = sf2.perks.get("core:perks/PERK_ANTI_SHOCK"), target = "opponent" },
        { kind = "attributes", target = "player", values = { DamageFactor = -8500 } },
        { kind = "attributes", target = "opponent", values = { DamageFactor = 1000 } },
        raid_charge_rule,
    }

    local function opponent(spec)
        local items = {}
        for index, ref in ipairs(spec.items) do items[index] = sf2.items.get("core:items/" .. ref) end
        local fighter = sf2.fighters.register {
            id = "pantheon_" .. spec.key, fighter = default,
            first_name = text.key("de128.pantheon.name." .. spec.key),
            avatar = sprite(spec.key .. "_portrait"), voice = "Male",
            attributes = { EnchantmentResistance = 100 },
            items = items, skeleton = "Skeleton",
        }
        return {
            fighter = fighter, tactic = "Aggressive",
            attributes = { MagicInitialCharge = 5000, WarriorPower = 1880 },
            attribute_alignments = ALIGNMENTS,
        }
    end

    -- The void, then the Pantheon: both secret pages (no strip dot), placed before Act 1.
    local void = sf2.map.register {
        id = "pantheon_void", art = sprite("void_page"), before = "core:zones/zone_1", secret = true,
    }
    local page = sf2.map.register {
        id = "pantheon", art = sprite("pantheon_page"), before = void, secret = true,
    }

    -- Fights are named so they keep their saved progress if the order changes. Each is a
    -- Challenger-length duel: three rounds of 150 seconds.
    local fights = {}
    for _, spec in ipairs(BODYGUARDS) do
        fights[#fights + 1] = {
            name = spec.key, rounds = 3, round_time = 150, replays = 1,
            location = LAVA, music = spec.music, rules = rules,
            opponents = { opponent(spec) },
            rewards = { [0] = { prize_base = 1 }, [1] = { prize_base = 1, gems = 3 } },
        }
    end
    fights[#fights + 1] = {
        name = BOSS.key, rounds = 3, round_time = 150, replays = 1,
        location = WATERFALL, music = BOSS.music, rules = rules,
        opponents = { opponent(BOSS) },
        rewards = { [0] = { prize_base = 1 }, [1] = { prize_base = 1, gems = 15 } },
    }

    local battle = sf2.battles.register {
        id = "pantheon", page = page, type = "bosses", x = 0, y = -40,
        alias = text.key("de128.pantheon.alias"), title = text.key("de128.pantheon.title"),
        icons = { base = sprite("battlebtn_base"), active = sprite("battlebtn_active"),
                  pressed = sprite("battlebtn_pressed") },
        preview = sprite("preview"), location = LAVA,
        fights = fights,
    }

    -- Replayable: beating Czapla starts the run again at the first bodyguard, every fight
    -- paying its reward again. A loss keeps the bodyguards already beaten, as in the campaign.
    sf2.modes.register { id = "pantheon", fights = battle.fights, repeatable = true }

    -- Always on the map; finding it is the secret. Repeating the reveal keeps its progress.
    local function reveal()
        sf2.map.reveal { battle = battle, locked = false }
    end
    sf2.story.on("session", reveal)
    sf2.story.on("scene_enter", function(event)
        if event.scene == "map" then reveal() end
    end)
    -- Before each fight the fighter speaks in the game's own story dialog, every time the
    -- fight is entered from the map (retries inside a fight skip it). A fighter without a
    -- line would go straight in.
    local OK = text.get("dlgStoryBtnOk")
    local order = {}
    for _, spec in ipairs(BODYGUARDS) do order[#order + 1] = spec end
    order[#order + 1] = BOSS
    for index, spec in ipairs(order) do
        local page = nil
        if spec.line then page = { text = text.get("de128.pantheon.line." .. spec.key) } end
        if spec.picture then page = { picture = spec.picture } end
        if page then
            local dialog = {
                title = text.get("de128.pantheon.name." .. spec.key),
                portrait = sprite(spec.key .. "_portrait"), lines = { page }, button = OK,
            }
            sf2.story.before_fight(battle.fights[index], function(request)
                local opened = sf2.story.play_sequence {
                    steps = { { dialog = dialog } },
                    on_step = function() return sf2.story.fight_pending(request) end,
                    on_complete = function()
                        if not sf2.story.resume_fight(request) then sf2.story.cancel_fight(request) end
                    end,
                    on_cancel = function() sf2.story.cancel_fight(request) end,
                }
                -- Another dialog is showing: start the fight without this one.
                if not opened then return true end
                return nil
            end)
        end
    end
    return { battle = battle }
end

return { install = install }
