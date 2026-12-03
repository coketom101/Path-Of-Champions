# Effect engine
Ability = trigger -> conditions -> effects (each with target and own conditions) -> restriction.

Triggers: game_start, round_start, round_end, on_play, on_summon, on_attack, on_strike, on_nexus_strike, on_kill, on_death, on_survive_damage (card abilities); ally_survives_damage (powers). Powers can use game_start, round_start, round_end, ally_survives_damage.
Conditions: damage_is_noncombat, event_unit_is_champion, event_unit_has_keyword.
Targets: chosen, self, event_unit, all_allies, all_enemies, random_enemy, own_nexus, enemy_nexus.
Ops: damage, heal, drain, buff, grant_keyword, frostbite, stun, kill, draw, summon, create, rally, refill_mana, gain_gem.
Restriction: per_round, per_game (tracked per source instance).
Loop guard: more than `max_effect_steps` (500) chained triggers sets `error` and stops resolution.

Missing: expressions, scaling, custom counters, nested effects, multi-target selection, card-level (hand/deck/everywhere) modifiers, items, equipment.
