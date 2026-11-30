local sf2 = require("sf2")

-- Eclipse's weapon lab mechanics, on in every fight with DE128 (owner, 2026-11-30): forward
-- slashes charge while held, polearms hit hardest at the tip, scythes execute, the Kusarigama's
-- forward slash pulls in, and Katars win clashes point first. Online too: both players run DE128.
sf2.game.enable { "charge_attacks", "polearm_tip", "scythe_execute", "kusarigama_pull", "katars_point_first" }
