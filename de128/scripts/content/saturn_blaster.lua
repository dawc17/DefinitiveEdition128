local sf2 = require("sf2")

-- The core blaster graph already contains Saturn's pistol, both bullets, the
-- close-range strike and their cleanup. The reviewed DE caster's RaidCharge input and
-- priority 200 are in the game's moves.xml, so the move needs no patch.

-- Within CLOSE of the player she does not back off for the pistol; she backs off for at most
-- RETREAT_FRAMES of every RETREAT_CYCLE.
local CLOSE, RETREAT_FRAMES, RETREAT_CYCLE = 110, 90, 240

local function register_tactic(id, cooldown)
    return sf2.ai.register {
        id = id, template = "Aggressive",
        on_decide = function(memory, event)
            local ready = event.frame >= 300 and event.frame >= (memory.next_blaster_frame or 0)
            local retreat, attacks = nil, {}
            for _, action in ipairs(event.actions) do
                if ready and action.name == "SaturnBlasterAbilityPlayer" then
                    memory.next_blaster_frame = event.frame + cooldown
                    memory.retreat_from = nil
                    return action
                end
                if action.name == "StepBack" then retreat = action end
                if action.type == "attack" and action.name ~= "SaturnBlasterAbilityPlayer" then
                    attacks[#attacks + 1] = action
                end
            end
            if not ready then
                if #attacks > 0 then
                    memory.other_attack = (memory.other_attack or 0) % #attacks + 1
                    return attacks[memory.other_attack]
                end
                return retreat or "wait"
            end
            -- The pistol is not on offer (she is too close): she backs off for a while to make
            -- room, but within reach of the player, or once the retreat has run its course, her
            -- native tactic plays (blocks, strikes, throws). Waiting for the pistol alone, she let
            -- herself be thrown forever (Emerald, 2026-12-05).
            if not memory.retreat_from or event.frame - memory.retreat_from >= RETREAT_CYCLE then
                memory.retreat_from = event.frame
            end
            local me, them = event.self, event.opponent
            local gap = (me and them) and math.abs(them.position.x - me.position.x) or 0
            if retreat and gap >= CLOSE and event.frame - memory.retreat_from < RETREAT_FRAMES then return retreat end
            return nil
        end,
    }
end

return {
    tactic = sf2.ai.name(register_tactic("saturn_blaster", 660)),
    power_tactic = sf2.ai.name(register_tactic("saturn_blaster_power", 550)),
}
