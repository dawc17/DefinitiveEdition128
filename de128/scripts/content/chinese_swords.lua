local sf2 = require("sf2")

-- The Chinese swords are the Hermit's swords model (mdl_weapon_hermit_swords) under their own
-- ChineseSwords subtype; the game's Sai moves already list that subtype. Their Super Slash is
-- their own, as in DE 1.0.6: the game's ChineseSwordsSuperSlash, restricted in moves.xml until
-- enabled here. Its clip (chinese_swords_super_slash_old) was a truncated 38-sample cut that
-- ended before the move's own windows (Uninterrupt to sample 50); Eclipse now ships DE's
-- 56-sample clip (Seby 2026-11-30), so the Hermit swords' Super Slash no longer stands in for it.
-- The shop's Try plays the same fight move.
sf2.moves.patch { move = "ChineseSwordsSuperSlash", enable = true }

sf2.items.patch {
    item = sf2.items.get("core:items/weapon/WEAPON_CHNY21_JIAN"), subtype = "ChineseSwords",
}
return {}
