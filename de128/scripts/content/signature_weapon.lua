local sf2 = require("sf2")
local words = require("content.text")

-- The owner's signature weapon. Eclipse's SignatureGear lets only the owning account fight with
-- it online, keeps it out of everyone else's armory, and lets it keep these perks in versus
-- (other weapons lose theirs there). No shop listing, so the campaign never sells it.
-- Online only the game's own perks run: Lua combat callbacks never run in versus.
local weapon = sf2.items.register {
    category = "weapon",
    id = "signature_weapon",
    display_name = words.own("item.signature_weapon", "WEAPON_SIGNATURE"),
    icon = sf2.assets.sprite("core:UI/Items/RaidClanPack.weapon_10thAnniversary"),
    model = sf2.assets.model("core:gamedata/models/mdl_10y_anniversary_Katana"),
    subtype = "ShogunKatana",
}

local function perk(name, parameters)
    return { perk = sf2.perks.get("core:perks/" .. name), parameters = parameters }
end

sf2.items.patch {
    item = weapon,
    perks = {
        perk("PERK_TITAN"),          -- Titan's knockdown immunity
        perk("PERK_ANTI_SHOCK"),     -- hits never stun or disarm
        perk("PERK_PAIN_RAGE"),      -- taking head hits builds rage
        -- Enchantments as always-on perks, at full strength and every hit.
        perk("PERK_ITEM_SPECIAL_LIFESTEAL_WEAPON", { Aspect = 100, Chance = 1 }),
        perk("PERK_ITEM_SPECIAL_BLOODRAGE_WEAPON", { Aspect = 100, Chance = 1 }),
        perk("PERK_ITEM_SPECIAL_FRENZY_WEAPON", { Aspect = 100, Chance = 1 }),
        perk("PERK_ITEM_SPECIAL_STUN_WEAPON", { Aspect = 100 }),
        perk("PERK_ITEM_SPECIAL_TIME_BOMB_WEAPON", { Aspect = 100 }),
    },
    borrowable = false,
}

return { signature_weapon = weapon }
