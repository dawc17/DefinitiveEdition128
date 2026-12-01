local sf2 = require("sf2")
-- Sphere1 (Minor Charge of Darkness). The fight moves (Sphere1Player cast, Sphere1Start,
-- Sphere1Middle and Sphere1Wall) are in the game's moves.xml, restricted until enabled here.
-- This file keeps DE128's shop preview and try-on moves, which the game does not have.
-- Game frames: every move has 3 frames per sample. With first_sample F, the first sample
-- is frames 0-5 and sample N > F is frames (N - F + 1) * 3 .. (N - F + 1) * 3 + 2.
for _, move in ipairs({ "Sphere1Player", "Sphere1Start", "Sphere1Middle", "Sphere1Wall" }) do
    sf2.moves.patch { move = move, enable = true }
end

local family = sf2.moves.register { kind = "template", id = "sphere1" }
local moves = {}

local SPHERE_NODE = { node = "Magic-Node2_1", of = "self" }

-- Equipment the fighter (player) or the spawned sphere actor must carry.
local function only_for(player, shop)
    return {
        screen = shop and "shop_magic" or nil,
        [player and "magic" or "weapon"] = "Sphere1",
        rig = player and "Skeleton" or "SkeletonMagic",
    }
end

-- SmallSphereStart / Middle / End effects on the sphere's node.
local function sphere_effect(stage, x, y, options)
    options = options or {}
    return { effect = {
        name = "SmallSphere" .. stage, core_sequence = "mgc_magic_small_sphere_" .. string.lower(stage),
        scale = options.scale or 0.75, time_scale = options.time_scale or 1, looped = options.looped,
        position = { node = "Magic-Node2_1", of = "self", x = x, y = y }, follow = options.follow ~= false,
    } }
end

local function spawn(start_move)
    return { projectile = { name = "Sphere1", core_skeleton = "SkeletonMagic", copy_parent_type = "magic", start = start_move } }
end

local function register(id, definition)
    definition.id = id
    moves[id] = sf2.moves.register(definition)
    return moves[id]
end

-- Shop preview: the fighter casts a sphere that plays its effects and vanishes.
local preview = register("shop_magic_sphere1", {
    animation = "core:gamedata/animations/binary/fireball_start", inherit = { "MagicShop", "MagicMissileFly", "MagicMissile", family },
    first_sample = 2, priority = 1, no_wall_repulsion = true, no_interpolation_frames = true, no_magic_recharge = true,
    events = { "birth" },
    align = { axes = { "x", "z" }, pivot = { animation = true }, position = { animation = "parent" } },
    when = { parent = { animation = "ShopPeacefulStart" }, actor = "Sphere1" },
    only_for = only_for(false),
    on = {
        [6] = sphere_effect("Start", 15, 25, { time_scale = 1.45 }),
        [9] = { sound = { "snd_smallsphere_start" } },
        finish = { sphere_effect("Middle", -60, 40, { looped = true }), { sound = { "snd_smallsphere_middle" } },
            { delete_actor = "self" } },
    },
})

for _, shop in ipairs({
    { id = "shop_magic_sphere1_player", template = "ShopPeacefulStart", stage = "peaceful_start", start = preview },
    { id = "shop_magic_try_on_sphere1_player", template = "ShopTryOn", stage = "try_on" },
}) do
    register(shop.id, {
        animation = "core:gamedata/animations/binary/fireball_player", inherit = { shop.template, "StanceShop", "StageStance", "Stance" },
        first_sample = 2, priority = 1, no_interpolation_frames = true, ends_stage = true,
        events = { { round_stage = shop.stage } }, face = "enemy",
        align = { axes = { "x", "z" }, pivot = { node = "right_heel" }, position = { pivot = "self", x = -80 } },
        only_for = only_for(true, true),
        on = { [0] = spawn(shop.start) },
    })
end

register("shop_magic_try_on_sphere1_start", {
    animation = "core:gamedata/animations/binary/fireball_start", inherit = { "MagicShopTryOn", "MagicMissileFly", "MagicMissile", family },
    first_sample = 2, priority = 1, no_wall_repulsion = true, no_interpolation_frames = true, no_magic_recharge = true,
    events = { "birth" },
    align = { axes = { "x", "z" }, pivot = { animation = true }, position = { animation = "parent" } },
    when = { parent = { animation = "ShopTryOn" }, actor = "Sphere1" },
    only_for = only_for(false),
    on = {
        [0] = { sphere_effect("Start", 0, 25, { time_scale = 1.45 }), { sound = { "snd_smallsphere_start" } } },
        finish = { sphere_effect("Middle", -70, 0.5, { looped = true }), { sound = { "snd_smallsphere_middle" } } },
    },
})

register("shop_magic_try_on_sphere1_end", {
    animation = "core:gamedata/animations/binary/fireball_middle", inherit = { "MagicMissileEnd", "MagicMissileFly", "MagicMissile", family },
    first_sample = 1, priority = 500, no_magic_recharge = true, velocity = { x = 30 },
    events = { "finish" },
    align = { axes = { "x", "y", "z" }, pivot = { node = "Magic-Node2_1" }, position = SPHERE_NODE },
    when = { animation = "de128:moves/shop_magic_try_on_sphere1_start", actor = "Sphere1" },
    only_for = only_for(false),
    on = {
        [6] = { { stop_effect = "SmallSphereMiddle" }, sphere_effect("End", 100, 0.5, { scale = 1.5, follow = false }),
            { sound = { "snd_smallsphere_end" } } },
    },
})

return moves
