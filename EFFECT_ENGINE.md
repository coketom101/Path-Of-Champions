# Effect engine
Ability = trigger -> conditions -> effects (each with target and own conditions) -> restriction.

## Triggers
- Units and their equipment: on_play, on_summon, on_attack, on_strike, on_nexus_strike, on_kill, on_death, on_survive_damage, on_equip, round_start, round_end.
- Landmarks: on_play, on_summon, on_countdown, on_death, round_start, round_end.
- Powers: game_start, round_start, round_end, ally_survives_damage, ally_equipped, ally_countdown_completes.

## Conditions
damage_is_noncombat, event_unit_is_champion, event_unit_has_keyword.

## Targets
chosen, self, event_unit, all_allies, all_enemies, all_equipped_allies, random_enemy, own_nexus, enemy_nexus, all_ally_landmarks, all_enemy_landmarks.

## Ops
damage, heal, drain, buff, grant_keyword, frostbite, stun, kill, draw, summon, create, rally, refill_mana, gain_gem, advance_countdown, destroy_landmark.

## Safety
Restrictions per_round / per_game are tracked per source. More than `max_effect_steps` (500) chained triggers sets `error` and stops.

## Missing
Expressions, scaling, custom counters, nested effects, multi-target selection, hand/deck/everywhere modifiers, card items.
