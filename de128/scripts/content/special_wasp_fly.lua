local sf2 = require("sf2")

-- Flight: the Wasp Fly special, built as Seby's "Flight: Special Concept Plan" (2026-11-29)
-- writes it, its proposed rules included (owner's go-ahead). The raid charge button flies
-- Wasp's swooping attack (content.wasp_fly) on an 8-second recharge (content.boss_abilities);
-- the rest is here:
--   * dodge stacks, up to 5: an attack that comes within 50 units and misses (the engine's
--     near miss, fighter:snapshot().self.near_misses, one per attack however long it lasts)
--     gives one; so does each flight, and its invulnerable frames can earn one more dodge
--     stack per flight, so a flight gives at most two;
--   * each stack: +10% damage dealt and +5% chance to return damage;
--   * return: a 25% chance (plus the stacks') to deal 85% of a hit's damage back to the
--     attacker, never against magic or boss abilities;
--   * getting hit costs a stack, unless the hit's damage was returned. Stacks never expire.
-- The stacks show as five cells of the fight meter.
local MAX_STACKS = 5
local DAMAGE_PER_STACK = 0.10
local RETURN_CHANCE = 0.25
local RETURN_PER_STACK = 0.05
local RETURN_SHARE = 0.85
local METER_KEY = "flight"
local METER_COLOR = "#F2C94C"

local FLY_MOVES = {}
for _, range in ipairs({ "150", "200", "300", "370" }) do FLY_MOVES["de128:moves/wasp_fly_" .. range] = true end

local return_roll = sf2.random.stream("de128", "flight_return")

local function show(self, fighter)
    local s = self.state
    if s.shown == s.stacks then return end
    s.shown = s.stacks
    fighter:set_meter(METER_KEY, { value = s.stacks / MAX_STACKS, segments = MAX_STACKS, color = METER_COLOR })
end

local function gain(self)
    local s = self.state
    s.stacks = math.min(MAX_STACKS, s.stacks + 1)
end

local function flying(fighter)
    for name in pairs(FLY_MOVES) do
        if fighter:animation_is(name) then return true end
    end
    return false
end

return {
    state = { stacks = 0, seen = -1, flying = false, flight_dodged = false, shielded_hit = false, shown = -1 },

    on_round_begin = function(self, fighter)
        self.state.seen = -1
        self.state.shown = -1
    end,

    on_tick = function(self, fighter)
        local s = self.state
        local view = fighter:snapshot()
        if not view or not view.round_active then return end
        if s.flying and not flying(fighter) then s.flying = false end
        local misses = view.self.near_misses or 0
        if s.seen < 0 then s.seen = misses end
        while s.seen < misses do
            s.seen = s.seen + 1
            -- A flight's invulnerable frames earn one dodge stack, however much passes through them.
            if not s.flying then gain(self)
            elseif not s.flight_dodged then
                s.flight_dodged = true
                gain(self)
            end
        end
        show(self, fighter)
    end,

    -- A flight is a stack of its own.
    on_animation_start = function(self, fighter, event)
        if event.target ~= "self" or not FLY_MOVES[event.animation_name] then return end
        local s = self.state
        s.flying, s.flight_dodged = true, false
        gain(self)
        show(self, fighter)
    end,

    on_damage_dealing = function(self, fighter, event)
        local stacks = self.state.stacks
        if stacks > 0 and event.damage and event.damage > 0 then
            fighter:scale_outgoing_damage(1 + DAMAGE_PER_STACK * stacks)
        end
    end,

    -- What is about to hit: magic and boss abilities are never returned.
    on_hit_pre_crit = function(self, fighter, event)
        if event.target ~= "self" then return end
        self.state.shielded_hit = event.magic or fighter:animation_is("BossAbility", "opponent")
    end,

    on_damage_resolving = function(self, fighter, event)
        local s = self.state
        local excluded = s.shielded_hit
        s.shielded_hit = false
        if event.damage <= 0 then return end
        local returned = false
        if not excluded and fighter.opponent
            and return_roll:number() < RETURN_CHANCE + RETURN_PER_STACK * s.stacks then
            fighter.opponent:change_health(-RETURN_SHARE * event.damage)
            returned = true
        end
        if not returned and not event.blocked and s.stacks > 0 then
            s.stacks = s.stacks - 1
            show(self, fighter)
        end
    end,
}
