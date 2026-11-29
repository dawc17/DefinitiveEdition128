local sf2 = require("sf2")

-- Shop search on every tab; sort and a type filter on the weapon, ranged and magic tabs.
sf2.game.enable { "shop_search", "shop_sort" }

-- Perk Reset is free and says FREE instead of its 1 gem (Seby, 2026-11-29).
sf2.items.patch { item = sf2.items.get("core:items/consumable/perk_reset"), price = { gems = 0 } }

-- Priced core equipment that the DE archive makes available in the normal shop.
-- The generated table contains static data; no XML is read by the mod in game.
-- Core identity stays base-owned. Prices, art, starting profiles, legacy paid
-- markers and changed enchantments are reversible catalog patches.
local set_chests = require("content.set_chests")
local shop_groups = require("content.shop_groups")
set_chests.register()

for _, row in ipairs(require("content.shop_data")) do
    local item = sf2.items.get("core:items/" .. row[1] .. "/" .. row[2])
    -- A piece sold only in a set chest is listed once owned; its chest has the level gate, which can
    -- be lower than the piece's own level (the Director set's chest opens at 25, its pieces are 50).
    local in_chest = set_chests.hidden[row[2]]
    local patch = {
        item = item,
        visibility = in_chest and "force_hidden" or "force_visible",
        minimum_level = (not in_chest) and row[3] or nil,
        required_group = shop_groups.game(row[4]),
        initial_profile = {
            level = row[3], upgrade_level = row[5],
            upgrade_template = row[6], initial_stats = row[7],
            legacy_paid_item = row[9],
            clear_local_upgrades = row[11],
        },
    }
    if row[10] then
        patch.price = { gems = row[10] }
        patch.secondary_price = row[12] > 0 and { coins = row[12] } or nil
    end
    if row[13] then patch.icon = sf2.assets.sprite("core:UI/Items/" .. row[13]) end
    if row[14] then patch.model = sf2.assets.model("core:gamedata/models/" .. row[14]) end
    if row[8] then
        local entries = {}
        for _, enchantment in ipairs(row[8]) do
            entries[#entries + 1] = {
                perk = sf2.perks.get("core:perks/" .. enchantment[1]),
                aspect = enchantment[2],
            }
        end
        patch.enchantments = entries
    end
    sf2.items.patch(patch)
end
