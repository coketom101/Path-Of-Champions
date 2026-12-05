"""Run extras batch 1: curses (optional run mutators that pay more), champion duo bonuses, secret bosses and
hidden map paths for every base adventure.

Writes its own files and can be re-run (it replaces what it wrote before):
  content/base/curses.json              curses (kind "curses", src/adventure/run_extras.gd)
  content/base/duos.json                duo bonuses (kind "duos", src/adventure/run_extras.gd)
  content/base/powers/run_extras.json   the powers curses, duos and secret bosses use
  content/base/adventures.json and content/base/adventures/adventures_batch3.json:
      a hidden trail (secret elite) and a secret boss on every adventure that has none, and a hidden cache
      (secret treasure) after the mid-boss. Run this after tools/adventures_batch3.py and tools/wayfarers_batch1.py,
      which rewrite those files.

All names, text and numbers are our own designs.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = ROOT / "content/base"


def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a


def power(pid, name, rarity, text, abilities):
    return {"id": "base:" + pid, "name": name, "rarity": rarity, "text": text, "abilities": abilities, "weight": 0}


# ---------- curse powers (given to every enemy, or to you) ----------
POWERS = [
    power("curse_early_embers", "Curse: Early Embers", "rare", "Curse. Game Start: Gain 1 mana gem.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}])]),
    power("curse_blazing_start", "Curse: Blazing Start", "epic", "Curse. Game Start: Gain 2 mana gems.",
          [ab("game_start", [{"op": "gain_gem", "amount": 2}])]),
    power("curse_war_paint", "Curse: War Paint", "rare", "Curse. When you summon an ally, grant it +1|+0.",
          [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "permanent"}])]),
    power("curse_quick_hands", "Curse: Quick Hands", "common", "Curse. Game Start: Draw 1.",
          [ab("game_start", [{"op": "draw", "amount": 1}])]),
    power("curse_restless_dead", "Curse: Restless Dead", "rare", "Curse. Round Start from round 3: Summon a Wisp.",
          [ab("round_start", [{"op": "summon", "card": "base:wisp"}], [{"type": "round_at_least", "value": 3}])]),
    power("curse_ember_rain", "Curse: Ember Rain", "rare", "Curse. Round Start from round 5: Deal 1 to the enemy Nexus.",
          [ab("round_start", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], [{"type": "round_at_least", "value": 5}])]),
    power("curse_warded_champions", "Curse: Warded Champions", "rare", "Curse. When you summon a champion, grant it Barrier this round.",
          [ab("ally_summoned", [{"op": "grant_keyword", "target": "event_unit", "keyword": "barrier", "duration": "round"}],
              [{"type": "event_unit_is_champion"}])]),
    power("curse_iron_skin", "Curse: Iron Skin", "epic", "Curse. Round Start: Grant all allies +0|+1.",
          [ab("round_start", [{"op": "buff", "target": "all_allies", "power": 0, "health": 1, "duration": "permanent"}])]),
]

# ---------- curses ----------
# heat: how much harder the curse makes a run (each point pays more, see economy.json "curses").
# Tuned 2026-12-05 with tools/simulate_adventure.gd 8 base:adv_undercity level=15 curses=<one> (85 champions, 680 runs;
# no curse 39% wins): heat 1 costs about 3-8 points of win rate, heat 2 about 12-18, heat 3 about 24, heat 5 about 32.
# group: curses in the same group can't be taken together.
CURSES = [
    {"id": "base:curse_early_embers", "name": "Early Embers", "heat": 3, "group": "mana",
     "text": "Enemies start every battle with an extra mana gem.",
     "mutators": {"enemy_powers": ["base:curse_early_embers"]}},
    {"id": "base:curse_blazing_start", "name": "Blazing Start", "heat": 5, "group": "mana",
     "text": "Enemies start every battle with 2 extra mana gems.",
     "mutators": {"enemy_powers": ["base:curse_blazing_start"]}, "unlock": {"adventures_won": 3}},
    {"id": "base:curse_stubborn_foes", "name": "Stubborn Foes", "heat": 1, "group": "enemy_nexus",
     "text": "Enemies have 5 more Nexus health.", "mutators": {"enemy_nexus": 5}},
    {"id": "base:curse_iron_walls", "name": "Iron Walls", "heat": 2, "group": "enemy_nexus",
     "text": "Enemies have 10 more Nexus health.", "mutators": {"enemy_nexus": 10}, "unlock": {"adventures_won": 2}},
    {"id": "base:curse_war_paint", "name": "War Paint", "heat": 2,
     "text": "Every unit enemies summon gets +1|+0.", "mutators": {"enemy_powers": ["base:curse_war_paint"]}},
    {"id": "base:curse_iron_skin", "name": "Iron Skin", "heat": 2,
     "text": "Round Start: enemies grant all their units +0|+1.", "mutators": {"enemy_powers": ["base:curse_iron_skin"]},
     "unlock": {"adventures_won": 1}},
    {"id": "base:curse_cunning_foes", "name": "Cunning Foes", "heat": 3,
     "text": "Enemies play on Hard: they look ahead before every move.", "mutators": {"ai_level": "hard"}},
    {"id": "base:curse_quick_hands", "name": "Quick Hands", "heat": 1,
     "text": "Enemies draw an extra card at the start of every battle.", "mutators": {"enemy_powers": ["base:curse_quick_hands"]}},
    {"id": "base:curse_restless_dead", "name": "Restless Dead", "heat": 2,
     "text": "From round 3, enemies summon a Wisp at every Round Start.", "mutators": {"enemy_powers": ["base:curse_restless_dead"]}},
    {"id": "base:curse_ember_rain", "name": "Ember Rain", "heat": 2,
     "text": "From round 5, your Nexus takes 1 damage at every Round Start.", "mutators": {"enemy_powers": ["base:curse_ember_rain"]}},
    {"id": "base:curse_warded_champions", "name": "Warded Champions", "heat": 1,
     "text": "Enemy champions get Barrier the round they are summoned.", "mutators": {"enemy_powers": ["base:curse_warded_champions"]}},
    {"id": "base:curse_frail", "name": "Frail Nexus", "heat": 1, "group": "own_nexus",
     "text": "You start with 5 less Nexus health (and 5 less maximum).", "start": {"nexus": -5}},
    {"id": "base:curse_glass_nexus", "name": "Glass Nexus", "heat": 2, "group": "own_nexus",
     "text": "You start with 10 less Nexus health (and 10 less maximum).", "start": {"nexus": -10}, "unlock": {"adventures_won": 2}},
    {"id": "base:curse_price_gouging", "name": "Price Gouging", "heat": 1,
     "text": "Everything in shops and at traders costs 50% more.", "run": {"price_percent": 50}},
    {"id": "base:curse_cold_hearths", "name": "Cold Hearths", "heat": 1,
     "text": "Healers and healing stops heal half as much.", "run": {"heal_percent": -50}},
    {"id": "base:curse_narrow_roads", "name": "Narrow Roads", "heat": 1,
     "text": "Every reward choice offers one option fewer (never below two).", "run": {"reward_options": -1}},
    {"id": "base:curse_no_second_chances", "name": "No Second Chances", "heat": 2,
     "text": "You start with no revives and no rerolls.", "start": {"revives": -99, "rerolls": -99}},
]

# ---------- duo powers ----------
POWERS += [
    power("duo_two_banners", "Duo: Two Banners", "common", "Duo. Game Start: Heal your Nexus 2.",
          [ab("game_start", [{"op": "heal", "target": "own_nexus", "amount": 2}])]),
    power("duo_kindred_oath", "Duo: Kindred Oath", "rare", "Duo. Game Start: Grant the champions in your hand +1|+1.",
          [ab("game_start", [{"op": "buff_hand", "cards": "hand_champions", "power": 1, "health": 1}])]),
    power("duo_sword_and_shield", "Duo: Sword and Shield", "rare", "Duo. When you summon a champion, grant it Tough.",
          [ab("ally_summoned", [{"op": "grant_keyword", "target": "event_unit", "keyword": "tough", "duration": "permanent"}],
              [{"type": "event_unit_is_champion"}])]),
    power("duo_quick_and_steady", "Duo: Quick and Steady", "rare", "Duo. Round Start: Gain 1 spell mana.",
          [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}])]),
    power("duo_winters_wall", "Duo: Winter's Wall", "epic", "Duo. Round Start from round 3: Frostbite the strongest enemy.",
          [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}], [{"type": "round_at_least", "value": 3}])]),
    power("duo_twin_anvils", "Duo: Twin Anvils", "epic", "Duo. When you equip an ally, grant it +1|+1.",
          [ab("ally_equipped", [{"op": "buff", "target": "event_unit", "power": 1, "health": 1, "duration": "permanent"}])]),
    power("duo_blood_rivals", "Duo: Blood Rivals", "epic", "Duo. When an ally kills a unit, grant it +1|+0.",
          [ab("ally_kills", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "permanent"}])]),
    power("duo_lantern_and_grave", "Duo: Lantern and Grave", "epic", "Duo. The first time an ally dies each round, draw 1.",
          [ab("ally_dies", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
    power("duo_clockwork_echo", "Duo: Clockwork Echo", "epic", "Duo. The first two times you cast a spell each round, deal 1 to the enemy Nexus.",
          [ab("spell_cast", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 2})]),
    power("duo_iron_ranks", "Duo: Iron Ranks", "epic", "Duo. When an ally attacks, grant it +1|+0 this round.",
          [ab("ally_attacks", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "round"}])]),
    power("duo_moor_and_marsh", "Duo: Moor and Marsh", "rare", "Duo. When you summon an ally, grant it +0|+1.",
          [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 0, "health": 1, "duration": "permanent"}])]),
    power("duo_star_archive", "Duo: Star Archive", "epic", "Duo. Round Start from round 4: Draw 1.",
          [ab("round_start", [{"op": "draw", "amount": 1}], [{"type": "round_at_least", "value": 4}])]),
    power("duo_mountain_discipline", "Duo: Mountain Discipline", "epic", "Duo. Round End: Grant your champions +1|+0.",
          [ab("round_end", [{"op": "buff", "target": "ally_champions", "power": 1, "health": 0, "duration": "permanent"}])]),
    power("duo_hearth_and_home", "Duo: Hearth and Home", "rare", "Duo. Round End: Heal your Nexus 2.",
          [ab("round_end", [{"op": "heal", "target": "own_nexus", "amount": 2}])]),
    power("duo_tide_pilots", "Duo: Tide Pilots", "epic", "Duo. The first time an ally strikes the enemy Nexus each round, draw 1.",
          [ab("ally_strikes_nexus", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
    power("duo_red_covenant", "Duo: Red Covenant", "epic", "Duo. When an ally survives damage, grant it +1|+0.",
          [ab("ally_survives_damage", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "permanent"}])]),
    power("duo_night_terrors", "Duo: Night Terrors", "epic", "Duo. Round Start: Deal 1 to the weakest enemy.",
          [ab("round_start", [{"op": "damage", "target": "weakest_enemy", "amount": 1}])]),
    power("duo_stone_and_shell", "Duo: Stone and Shell", "epic", "Duo. Game Start: Gain 1 mana gem.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}])]),
    power("duo_lightglass", "Duo: Lightglass", "rare", "Duo. Game Start: Gain 3 spell mana.",
          [ab("game_start", [{"op": "gain_spell_mana", "amount": 3}])]),
    power("duo_scrapfire", "Duo: Scrapfire", "epic", "Duo. The first three times you discard a card each round, deal 1 to the enemy Nexus.",
          [ab("card_discarded", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 3})]),
]


def pair(did, name, a, b, pw, text, start=None):
    d = {"id": "base:" + did, "name": name, "text": text, "champions": ["base:champ_" + a, "base:champ_" + b],
         "powers": ["base:" + pw], "priority": 100}
    if start:
        d["start"] = start
    return d


# ---------- duos ----------
# A run with a partner champion gets the bonus of the best matching duo (highest priority): a named pair first,
# then the rules (same region, same playstyle, two playstyles), then the bonus every pair gets.
DUOS = [
    pair("duo_winters_wall", "Winter's Wall", "ysolde", "rhoswen", "duo_winters_wall",
         "The oracle reads the storm and the last guard holds the wall against it."),
    pair("duo_twin_anvils", "Twin Anvils", "orla", "hessa", "duo_twin_anvils",
         "Two smiths, one forge: every piece of gear comes out a little better."),
    pair("duo_blood_rivals", "Blood Rivals", "kael", "varek", "duo_blood_rivals",
         "Neither will let the other win the count of fallen foes."),
    pair("duo_lantern_and_grave", "Lantern and Grave", "corvin", "sefa", "duo_lantern_and_grave",
         "One tends the dead, the other keeps their lights burning."),
    pair("duo_clockwork_echo", "Clockwork Echo", "tamsin", "lio", "duo_clockwork_echo",
         "Every spell spoken winds another spring."),
    pair("duo_iron_ranks", "Iron Ranks", "tova", "sorvane", "duo_iron_ranks",
         "Captain and empress, and a front line that never breaks step."),
    pair("duo_moor_and_marsh", "Moor and Marsh", "gorm", "tibbet", "duo_moor_and_marsh",
         "The marsh breeds them and the moor pipes them home."),
    pair("duo_star_archive", "Star Archive", "mirela", "idris", "duo_star_archive",
         "A star-reader and an archivist: between them, nothing goes unread."),
    pair("duo_mountain_discipline", "Mountain Discipline", "kaito", "garrow", "duo_mountain_discipline",
         "They train at dawn and fight by noon, a little stronger each day."),
    pair("duo_hearth_and_home", "Hearth and Home", "brisa", "maren", "duo_hearth_and_home",
         "The guardian and the healer of the same green valley."),
    pair("duo_tide_pilots", "Tide Pilots", "nerra", "anselm", "duo_tide_pilots",
         "She finds the gap in the line; he signs every crew back in."),
    pair("duo_red_covenant", "Red Covenant", "grask", "veyra", "duo_red_covenant",
         "Pain is a promise, and both of them keep it."),
    pair("duo_night_terrors", "Night Terrors", "velzhar", "mordaunt", "duo_night_terrors",
         "Corruption by day and nightmares by night."),
    pair("duo_stone_and_shell", "Stone and Shell", "hollis", "kettu", "duo_stone_and_shell",
         "A mason who builds on the back of a hill that walks."),
    pair("duo_lightglass", "Lightglass", "caius", "hesper", "duo_lightglass",
         "Caught lightning, bent through cut glass."),
    pair("duo_scrapfire", "Scrapfire", "skarn", "vesna", "duo_scrapfire",
         "Whatever one throws away, the other sets alight."),
    {"id": "base:duo_kindred_banners", "name": "Kindred Banners", "match": {"same": "region"}, "priority": 50,
     "text": "Two champions from the same land fight as one.", "powers": ["base:duo_kindred_oath"], "start": {"nexus": 3}},
    {"id": "base:duo_sword_and_shield", "name": "Sword and Shield", "match": {"styles": ["aggro", "control"]}, "priority": 40,
     "text": "One breaks the line, the other holds it.", "powers": ["base:duo_sword_and_shield"]},
    {"id": "base:duo_quick_and_steady", "name": "Quick and Steady", "match": {"styles": ["tempo", "combo"]}, "priority": 40,
     "text": "A fast hand and a long plan.", "powers": ["base:duo_quick_and_steady"]},
    {"id": "base:duo_like_minds", "name": "Like Minds", "match": {"same": "playstyle"}, "priority": 30,
     "text": "Two champions who fight the same way.", "start": {"gold": 30, "rerolls": 1}},
    {"id": "base:duo_two_banners", "name": "Two Banners", "match": {"any": True}, "priority": 0,
     "text": "Any two champions travelling together.", "powers": ["base:duo_two_banners"], "start": {"nexus": 2}},
]

# ---------- secret bosses ----------
POWERS += [
    power("secret_hollow_crown", "Hollow Crown", "legendary",
          "Secret boss. Round Start: Grant your strongest ally +1|+1. At half Nexus health: Revive your two most recently dead allies.",
          [ab("round_start", [{"op": "buff", "target": "strongest_ally", "power": 1, "health": 1, "duration": "permanent"}]),
           ab("nexus_half", [{"op": "revive", "count": 2}])]),
    power("secret_thorn_regent", "Thorn Regent", "legendary",
          "Secret boss. When you summon an ally, grant it +1|+1. At half Nexus health: Heal your Nexus 6.",
          [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 1, "health": 1, "duration": "permanent"}]),
           ab("nexus_half", [{"op": "heal", "target": "own_nexus", "amount": 6}])]),
    power("secret_glass_choir", "Glass Choir", "legendary",
          "Secret boss. Round Start: Gain 1 spell mana and deal 1 to the enemy Nexus. At half Nexus health: Draw 2.",
          [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}, {"op": "damage", "target": "enemy_nexus", "amount": 1}]),
           ab("nexus_half", [{"op": "draw", "amount": 2}])]),
    power("secret_old_tide", "The Old Tide", "legendary",
          "Secret boss. Round Start: Frostbite the strongest enemy. At half Nexus health: Grant all allies +1|+1.",
          [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}]),
           ab("nexus_half", [{"op": "buff", "target": "all_allies", "power": 1, "health": 1, "duration": "permanent"}])]),
    power("secret_ember_court", "Ember Court", "legendary",
          "Secret boss. Game Start: Gain 1 mana gem. Round Start: Deal 1 to the weakest enemy.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}]),
           ab("round_start", [{"op": "damage", "target": "weakest_enemy", "amount": 1}])]),
    power("secret_trail_warden", "Trail Warden", "epic",
          "Hidden trail guard. Round Start: Grant all allies +0|+1.",
          [ab("round_start", [{"op": "buff", "target": "all_allies", "power": 0, "health": 1, "duration": "permanent"}])]),
]

# adventure -> (secret condition, hint words, boss name, boss deck, boss power, boss personality, cache condition, flavour)
SECRETS = {
    "base:adv_ashen_road": ({"wins": 3}, "The Cinder Pretender", "base:starter_varek", "secret_ember_court", "aggressive", {"gold": 60},
                            "Beyond the warden's gate a pretender wears a crown of cinders."),
    "base:adv_undercity": ({"flawless": 1}, "The Clockless Saint", "base:starter_lio", "secret_glass_choir", "combo", {"nexus": 16},
                           "Below the last gear, a saint who stopped every clock but her own."),
    "base:adv_rift_below": ({"heat": 3}, "The Crown Beneath", "base:starter_corvin", "secret_hollow_crown", "boss", {"gold": 80},
                            "Only those who walk the rift under a curse find the throne under the throne."),
    "base:adv_crown_of_ash": ({"elites": 1, "wins": 7}, "The Last Ember", "base:starter_sefa", "secret_ember_court", "boss", {"nexus": 18},
                              "When the keep has burned out, one ember still refuses to die."),
    "base:adv_nightmare_ashen_road": ({"flawless": 2}, "The Cinder Pretender, Crowned", "base:starter_varek", "secret_ember_court", "boss",
                                     {"gold": 90}, "The pretender has found a real crown."),
    "base:adv_nightmare_crown": ({"heat": 4}, "The Last Ember, Rekindled", "base:starter_sefa", "secret_hollow_crown", "boss", {"nexus": 18},
                                 "Only the most cursed of travellers see the ember flare again."),
    "base:adv_thornwild_ramble": ({"duo": 1}, "The Thorn Regent", "base:starter_tibbet", "secret_thorn_regent", "midrange", {"gold": 50},
                                  "The old hedge only opens for travellers who walk in pairs."),
    "base:adv_hollowfen_vigil": ({"flawless": 1}, "The Lantern Widow", "base:starter_corvin", "secret_hollow_crown", "control", {"nexus": 16},
                                 "A light on the marsh that only steady travellers follow."),
    "base:adv_starweald_observatory": ({"powers": 5}, "The Glass Choir", "base:starter_caius", "secret_glass_choir", "combo", {"gold": 70},
                                       "A choir of mirrors that sings only to the gifted."),
    "base:adv_iron_march": ({"wins": 6}, "The Unbroken Column", "base:starter_sorvane", "secret_trail_warden", "aggressive", {"nexus": 18},
                            "Six victories on the march and the old column falls in behind you, then turns."),
    "base:adv_blood_pits": ({"heat": 2}, "The Pit Mother", "base:starter_grask", "secret_thorn_regent", "aggressive", {"gold": 90},
                            "The crowd only calls her name when a cursed fighter enters the pit."),
    "base:adv_nightmare_hollowfen": ({"elites": 2}, "The Lantern Widow, Drowned", "base:starter_corvin", "secret_old_tide", "control",
                                     {"nexus": 16}, "She walks deeper in the marsh now."),
    "base:adv_nightmare_gauntlet": ({"flawless": 2}, "The Mask Beneath", "base:starter_oren", "secret_hollow_crown", "boss", {"gold": 100},
                                    "Under the herald's last mask there is another face."),
}


HIDDEN = ("hidden_trail", "hidden_boss", "hidden_cache")


BOSS_NEXUS = 2   # secret boss Nexus over the adventure's final boss (tuned with tools/simulate_adventure.gd ... secrets)


def strip_secrets(adv):
    """Takes out what an earlier run of this script added, so it can be re-run with new numbers."""
    adv["nodes"] = [n for n in adv["nodes"] if n["id"] not in HIDDEN]
    for n in adv["nodes"]:
        n["next"] = [x for x in n["next"] if x not in HIDDEN]


def add_secrets(adv):
    """Adds a hidden trail (a secret elite), a secret boss behind it and a hidden cache to one adventure."""
    spec = SECRETS.get(adv["id"])
    if spec is None:
        return False
    strip_secrets(adv)
    nodes = adv["nodes"]
    cond, boss_name, deck, boss_power, personality, cache_cond, flavour = spec
    final = [n for n in nodes if not n["next"] and n["type"] == "boss" and "secret" not in n][0]
    preds = [n for n in nodes if final["id"] in n["next"] and "secret" not in n]
    low = max(n["y"] for n in nodes) + 1
    elites = [n for n in nodes if n["type"] == "elite" and n.get("enemy")]
    guard = dict((elites[-1] if elites else final)["enemy"])
    guard = {k: v for k, v in guard.items() if k in ("deck", "cards", "nexus", "personality", "powers")}
    guard["nexus"] = int(guard.get("nexus", 10)) + 2
    guard["powers"] = list(dict.fromkeys(guard.get("powers", []) + ["base:secret_trail_warden"]))
    px = min(n["x"] for n in preds)
    trail = {"id": "hidden_trail", "type": "elite", "name": "Hidden Trail", "x": px, "y": low, "next": ["hidden_boss"],
             "secret": dict(cond), "enemy": guard, "reward": {"gold": 40, "choose": "power", "min_rarity": "epic"},
             "description": "A hidden path: it appeared because you met its condition. Its guard is tough; the boss behind it is tougher."}
    fe = final["enemy"]
    boss_enemy = {"deck": deck, "nexus": int(fe.get("nexus", 16)) + BOSS_NEXUS, "personality": personality,
                  "powers": ["base:" + boss_power]}
    gold = int(final.get("reward", {}).get("gold", 60))
    boss = {"id": "hidden_boss", "type": "boss", "name": boss_name, "x": final["x"], "y": low, "next": [],
            "secret": dict(cond, visited=["hidden_trail"]), "secret_boss": True, "enemy": boss_enemy,
            "reward": {"gold": gold + 50, "choose": "relic", "min_rarity": "epic", "then": {"choose": "power", "min_rarity": "legendary"}},
            "description": "Secret boss: " + flavour + " Beat it for an epic relic and a legendary power."}
    # The trail branches off where the road meets the final boss's approach.
    for p in [n for n in nodes if any(x in n["next"] for x in [q["id"] for q in preds])]:
        if "secret" not in p and "hidden_trail" not in p["next"]:
            p["next"].append("hidden_trail")
    nodes += [trail, boss]
    # Hidden cache: a treasure stop beside the first stop after the mid-boss.
    mids = [n for n in nodes if n["type"] == "boss" and n["next"] and "secret" not in n]
    if mids:
        mid = mids[0]
        after = [n for n in nodes if n["id"] in mid["next"] and "secret" not in n]
        if after and after[0]["next"]:
            cache = {"id": "hidden_cache", "type": "treasure", "name": "Hidden Cache", "x": after[0]["x"], "y": low,
                     "next": [x for x in after[0]["next"] if x not in ("hidden_trail", "hidden_boss")][:2], "secret": dict(cache_cond),
                     "reward": {"gold": 50, "choose": "power", "min_rarity": "rare"}, "tier": "epic",
                     "description": "A cache someone hid off the road. It appeared because you met its condition."}
            mid["next"].append("hidden_cache")
            nodes.append(cache)
    return True


def write(path, kind, entries):
    path.write_text(json.dumps({"schema_version": 1, kind: entries}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main():
    write(BASE / "powers/run_extras.json", "powers", POWERS)
    write(BASE / "curses.json", "curses", CURSES)
    write(BASE / "duos.json", "duos", DUOS)
    for f in [BASE / "adventures.json", BASE / "adventures/adventures_batch3.json"]:
        data = json.loads(f.read_text())
        changed = [a["id"] for a in data["adventures"] if add_secrets(a)]
        if changed:
            f.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f.name, "secret paths added:", len(changed))
    print("powers", len(POWERS), "curses", len(CURSES), "duos", len(DUOS))


if __name__ == "__main__":
    main()
