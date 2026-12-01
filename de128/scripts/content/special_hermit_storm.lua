-- Storm: passive magic charging, as Seby's plan writes it (note 4, 2026-12-01). 100 units are
-- one full magic charge:
--   * magic charges by 5 units a second at all times;
--   * while in the storm (its cast and the float) the rate is 10 a second, so staying in the
--     float for 10 seconds from empty fills one full charge;
--   * intent: leave the float on purpose with a magic charge ready.
local BASE_PER_FRAME = 5 / 100 / 60
local STORM_PER_FRAME = 10 / 100 / 60

local STORM_MOVES = {
    ["de128:moves/hermit_storm_player"] = true,
    ["de128:moves/hermit_storm_idle"] = true,
}

return {
    state = { in_storm = false },
    on_animation_start = function(self, fighter, event)
        if event.target == "self" then self.state.in_storm = STORM_MOVES[event.animation_name] == true end
    end,
    on_tick = function(self, fighter, event)
        fighter:add_magic_charge(event.delta_frames * (self.state.in_storm and STORM_PER_FRAME or BASE_PER_FRAME))
    end,
}
