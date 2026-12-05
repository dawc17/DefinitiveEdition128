local sf2 = require("sf2")
local words = require("content.text")

-- Revival Heal: the Revival Set's mythical enchantment (kind = "combo"), built as Seby's
-- "Revival Heal: Mythical Enchantment Concept Plan" (2026-11-29) writes it, its proposed
-- numbers included (owner's go-ahead). A style-like meter charged by landing melee hits:
--   * hurt: the bar drains at twice the style meter's speed and heals as it drains, 20% of
--     max health a bar; filling it resets it and heals a third of max health at once;
--   * at full health: it drains at the style meter's speed and does nothing until it fills,
--     then turns blue and is a shield, draining at half speed, that absorbs up to a third of
--     max health (hits taken empty it as they are absorbed);
--   * a lethal blow, once a round, is spent: back to full health and the bar half fuller.
-- Each landed melee or magic hit adds a tenth of the bar; ranged weapons and abilities don't
-- (Seby 2026-11-30: magic charges it too). The bar holds still for HIT_HOLD frames after a
-- charge: drained at once while hurt, a hit's tenth was gone in 0.6 s and the bar never
-- seemed to fill.
-- The game's own stub for this set is PERK_REVIVAL ("Strengthened Vitality"); DE128 shows
-- Seby's lotus (ResearchSources/seby_2026-11-24/emoji_MythicalRevivalHeal.png) instead.

-- The style meter drains 0.08 of a bar a second (internalSettings.xml StyleLevels DecreaseSpeed).
local STYLE_DRAIN = 0.08 / 60              -- bars a frame
local HURT_DRAIN = 2 * STYLE_DRAIN
local IDLE_DRAIN = STYLE_DRAIN
local SHIELD_DRAIN = 0.5 * STYLE_DRAIN
local CHARGE_PER_HIT = 0.10
local HIT_HOLD = 60                        -- frames the bar holds after a charge
local BAR_HEAL = 0.20                      -- max health healed over one drained bar
local BURST_HEAL = 1 / 3                   -- max health healed when the bar fills while hurt
local SHIELD_SIZE = 1 / 3                  -- max health a full shield absorbs
local REVIVE_BAR = 0.5
local FULL = 1e-4                          -- health this close to max counts as full
local METER_KEY = "revival_heal"
local HEAL_COLOR = "#6FD58F"
local SHIELD_COLOR = "#6FB6E8"
local HEAL_TINT = "#BFF5C8"
local REVIVE_TINT = "#F4E7A6"

local function show_meter(self, fighter)
    local s = self.state
    local shown = math.floor(s.bar * 1000) + (s.shield and 1000000 or 0)
    if shown == s.shown then return end
    s.shown = shown
    fighter:set_meter(METER_KEY, { value = s.bar, color = s.shield and SHIELD_COLOR or HEAL_COLOR })
end

-- A landed melee or magic hit: a tenth of the bar. Filled while hurt it bursts into a heal; filled at
-- full health it becomes the shield; a shield is topped up.
local function charge(self, fighter)
    local s = self.state
    local view = fighter:snapshot()
    if not view or view.self.max_health <= 0 then return end
    local max, health = view.self.max_health, view.self.health
    s.bar = s.bar + CHARGE_PER_HIT
    s.hold = HIT_HOLD
    if s.bar < 1 - 1e-6 then return end
    if s.shield then
        s.bar = 1
    elseif health < max - FULL then
        s.bar = 0
        fighter:change_health(math.min(BURST_HEAL * max, max - health))
        fighter:set_model_color(HEAL_TINT, 30)
    else
        s.bar, s.shield = 1, true
    end
end

local behavior = {
    state = { lifetime = "round", fields = {
        -- A fraction of the bar: declared as a number, since a whole-number default (0) makes an
        -- integer field and every tenth a hit added was refused, so the bar never built and the
        -- once-a-round revive never stuck (owner's playtest, 2026-11-30).
        bar = { type = "number", default = 0 }, shield = false, revived = false, shown = -1, hold = 0,
    } },
    -- The meter is drawn from on_tick: fight meters need a running round.
    on_round_begin = function(self, fighter)
        self.state.shown = -1
    end,
    on_tick = function(self, fighter, event)
        local s = self.state
        local view = fighter:snapshot()
        if not view or not view.round_active or view.self.max_health <= 0 then
            if view and view.round_active then show_meter(self, fighter) end
            return
        end
        local frames = event.delta_frames or 1
        local max, health = view.self.max_health, view.self.health
        if s.hold > 0 then
            s.hold = math.max(0, s.hold - frames)
        elseif s.shield then
            s.bar = s.bar - SHIELD_DRAIN * frames
            if s.bar <= 0 then s.bar, s.shield = 0, false end
        elseif health < max - FULL then
            local drained = math.min(s.bar, HURT_DRAIN * frames)
            if drained > 0 then
                s.bar = s.bar - drained
                fighter:change_health(math.min(drained * BAR_HEAL * max, max - health))
            end
        else
            s.bar = math.max(0, s.bar - IDLE_DRAIN * frames)
        end
        show_meter(self, fighter)
    end,
    on_post_hit = function(self, fighter, event)
        -- Landed melee and magic hits count: not ranged or ability moves.
        if event.target ~= "opponent" or event.blocked or event.ranged then return end
        if not (event.weapon or event.unarmed or event.magic) then return end
        if fighter:animation_is("BossAbility") or fighter:animation_is("Ability") then return end
        charge(self, fighter)
        show_meter(self, fighter)
    end,
    on_damage_resolving = function(self, fighter, event)
        local s = self.state
        if event.damage <= 0 then return end
        local view = fighter:snapshot()
        if not view or view.self.max_health <= 0 then return end
        local max, health = view.self.max_health, view.self.health
        local damage = event.damage
        if s.shield and s.bar > 0 then
            local absorbed = math.min(damage, s.bar * SHIELD_SIZE * max)
            damage = damage - absorbed
            s.bar = s.bar - absorbed / (SHIELD_SIZE * max)
            if s.bar <= 1e-4 then s.bar, s.shield = 0, false end
        end
        if not s.revived and damage >= health then
            -- The lethal blow is spent: full health, and the bar half fuller.
            s.revived = true
            damage = 0
            if max > health then fighter:change_health(max - health) end
            s.bar = math.min(1, s.bar + REVIVE_BAR)
            fighter:set_model_color(REVIVE_TINT, 45)
        end
        if damage < event.damage then fighter:scale_incoming_damage(math.max(0, damage / event.damage)) end
        show_meter(self, fighter)
    end,
}

return sf2.perks.register {
    id = "revival_heal",
    display_name = words.own("special.revival_heal.name", "special.revival_heal.name"),
    description = words.own("special.revival_heal.description", "special.revival_heal.description"),
    icon = sf2.assets.sprite("core:de128/sprites/enchantments/revival_heal"),
    kind = "combo",
    behavior = behavior,
}
