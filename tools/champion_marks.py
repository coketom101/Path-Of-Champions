"""Champion Marks, one of its own for every champion (Thomas, 2026-12-05: "make each mark unique to all champions to
give different play styles").

Each champion gets a Mark that leans into its own game plan. A mark is bought once (stardust and gemstones), opens at
3 stars and can only be bound to its own champion (src/progression/marks.gd). Its power joins every adventure the
champion starts (Progression.start_bonuses). The twelve old shared marks stay in content/base/marks.json for saves that
bought them, but are no longer sold.

This script writes, for every pack that has champions:
  content/<pack>/marks/champion_marks.json   the marks ({"champion": id})
  content/<pack>/powers/champion_marks.json  their powers (archetype "mark", never offered in adventures)
Change a mark here and re-run it: `python tools/champion_marks.py`. `python tools/champion_marks.py --check` only
reports problems (tests/test_champion_marks.py runs the same audit in CI): every champion has exactly one mark, no two
marks share a name, rules text or the same abilities, and every power exists.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
COST = {"stardust": 200, "gemstones": 50}
STARS = 3


# ---------- tiny effect helpers ----------
def ab(trigger, *effects, cond=None, per_round=None, per_game=None):
    a = {"trigger": trigger, "effects": list(effects)}
    if cond:
        a["conditions"] = cond if isinstance(cond, list) else [cond]
    if per_round or per_game:
        a["restriction"] = {"per_round": per_round} if per_round else {"per_game": per_game}
    return a


def buff(t, p, h, dur="permanent", **kw):
    return dict({"op": "buff", "target": t, "power": p, "health": h, "duration": dur}, **kw)


def kw(t, k, dur="permanent", **extra):
    return dict({"op": "grant_keyword", "target": t, "keyword": k, "duration": dur}, **extra)


def stacks(t, k, n):
    return {"op": "add_stacks", "target": t, "keyword": k, "amount": n}


def dmg(t, n):
    return {"op": "damage", "target": t, "amount": n}


def heal(t, n):
    return {"op": "heal", "target": t, "amount": n}


def draw(n=1):
    return {"op": "draw", "amount": n}


def create(card, n=1):
    return {"op": "create", "card": card, "count": n}


def summon(card, n=1, side=None):
    e = {"op": "summon", "card": card, "count": n}
    if side:
        e["side"] = side
    return e


def op(name, **params):
    return dict({"op": name}, **params)


def cmp(left, o, right):
    return {"type": "compare", "left": left, "op": o, "right": right}


def has(k):
    return {"type": "event_unit_has_keyword", "keyword": k}


def card_is(card):
    return {"type": "event_card_is", "card": card}


ROUND = lambda n: {"type": "round_at_least", "value": n}
COUNT = lambda what: {"count": what}
PLAYED_ROUND = {"counter": "cards_played_round"}


def mark(champ, name, flavour, text, *abilities):
    return {"champion": champ, "name": name, "flavour": flavour, "text": text, "abilities": list(abilities)}


# ---------- the marks ----------
MARKS = [
    # ===== base: the forty =====
    mark("base:champ_veyra", "Mark of the Red Vow", "Every cut is a promise kept.",
         "When an ally survives damage, grant it +1|+0 and heal your Nexus 1.",
         ab("ally_survives_damage", buff("event_unit", 1, 0), heal("own_nexus", 1))),
    mark("base:champ_orla", "Mark of the Forge Warden", "A blade fits best in the hand that waited for it.",
         "When you equip an ally, grant it +1|+1 and Overwhelm.",
         ab("ally_equipped", buff("event_unit", 1, 1), kw("event_unit", "overwhelm"))),
    mark("base:champ_kael", "Mark of the Pit", "The crowd only remembers the last one standing.",
         "When an ally kills a unit, grant it +2|+1.",
         ab("ally_kills", buff("event_unit", 2, 1))),
    mark("base:champ_ysolde", "Mark of the Rime", "The cold never stops at the skin.",
         "When you Frostbite an enemy, deal 1 to it. Once per round, also advance your landmarks 1.",
         ab("enemy_frostbitten", dmg("event_unit", 1)),
         ab("enemy_frostbitten", op("advance_countdown", target="all_ally_landmarks", amount=1), per_round=1)),
    mark("base:champ_tamsin", "Mark of the Mainspring", "Wind it tight and let it go.",
         "When you cast a spell, deal 1 to the weakest enemy. Twice per round.",
         ab("spell_cast", dmg("weakest_enemy", 1), per_round=2)),
    mark("base:champ_corvin", "Mark of the Fen Lantern", "The fen keeps every name it is given.",
         "When an ally dies, grant your champions +1|+1. Twice per round.",
         ab("ally_dies", buff("ally_champions", 1, 1), per_round=2)),
    mark("base:champ_nerra", "Mark of the Riptide", "Each wave pulls the next one in.",
         "When an ally strikes the enemy Nexus, grant it +1|+0. Once per round, also draw 1.",
         ab("ally_strikes_nexus", buff("event_unit", 1, 0)),
         ab("ally_strikes_nexus", draw(1), per_round=1)),
    mark("base:champ_kaito", "Mark of the Long Road", "Every step is training.",
         "Round Start: Heal your champions 2 and grant them +1|+0.",
         ab("round_start", heal("ally_champions", 2), buff("ally_champions", 1, 0))),
    mark("base:champ_varek", "Mark of the Ashen Duel", "Choose your opponent, then choose your moment.",
         "When an ally with Challenger attacks, grant it +2|+0 this round.",
         ab("ally_attacks", buff("event_unit", 2, 0, "round"), cond=has("challenger"))),
    mark("base:champ_gorm", "Mark of the Gullet", "There is always room for one more.",
         "Game Start: Summon a Morsel. When a Morsel dies, heal your Nexus 1 and grant your champions +0|+1.",
         ab("game_start", summon("base:morsel")),
         ab("ally_dies", heal("own_nexus", 1), buff("ally_champions", 0, 1), cond=card_is("base:morsel"))),
    mark("base:champ_sorvane", "Mark of the Endless Legion", "For every soldier that falls, two step forward.",
         "When an ally dies, summon a Legion Soldier. Twice per round.",
         ab("ally_dies", summon("base:legion_soldier"), per_round=2)),
    mark("base:champ_specimen_v", "Mark of the Vat", "Nothing grown in the vat is ever wasted.",
         "When an allied Construct dies, grant your strongest ally +2|+0 and draw 1. Once per round.",
         ab("ally_dies", buff("strongest_ally", 2, 0), draw(1), cond={"type": "event_card_subtype", "subtype": "construct"}, per_round=1)),
    mark("base:champ_grask", "Mark of the Red Mist", "He stops counting the wounds after the first one.",
         "When your Nexus takes damage, grant your champions +1|+0. Twice per round.",
         ab("nexus_damaged", buff("ally_champions", 1, 0), per_round=2)),
    mark("base:champ_velzhar", "Mark of the Rift", "The rift is patient. It only needs a crack.",
         "Round Start: Corrupt the weakest enemy. When a Corrupted enemy dies, draw 1 (once per round).",
         ab("round_start", kw("weakest_enemy", "corrupted")),
         ab("enemy_dies", draw(1), cond=has("corrupted"), per_round=1)),
    mark("base:champ_hessa", "Mark of the Temper", "Heat, hammer, water, again.",
         "When you Forge, also grant that ally +0|+2.",
         ab("ally_forged", buff("event_unit", 0, 2))),
    mark("base:champ_mirela", "Mark of the Ninth Star", "The star that answers is the one you were not watching.",
         "When you Foresee, deal 1 to the strongest enemy. Twice per round.",
         ab("foreseen", dmg("strongest_enemy", 1), per_round=2)),
    mark("base:champ_lio", "Mark of the Second Voice", "Say it once to be heard, twice to be believed.",
         "From round 3, the first spell you cast each round is cast again.",
         ab("spell_cast", op("copy_spell"), cond=ROUND(3), per_round=1)),
    mark("base:champ_rhoswen", "Mark of the Last Watch", "The wall stands while one guard does.",
         "When an ally blocks, grant it Tough this round and heal your Nexus 1.",
         ab("ally_blocks", kw("event_unit", "tough", "round"), heal("own_nexus", 1))),
    mark("base:champ_tova", "Mark of the Front Rank", "Shoulder to shoulder, nobody falls alone.",
         "When you summon an ally while you have 3 or more allies, grant it +1|+1.",
         ab("ally_summoned", buff("event_unit", 1, 1), cond=cmp(COUNT("allies"), ">=", 3))),
    mark("base:champ_skarn", "Mark of the Scrap Heap", "One person's junk is a better weapon.",
         "When you discard a card, grant your strongest ally +1|+1. Twice per round.",
         ab("card_discarded", buff("strongest_ally", 1, 1), per_round=2)),
    mark("base:champ_oren", "Mark of the Carved Wood", "The mask chooses the beast; the beast chooses the fight.",
         "Round Start: Your champions take a random beast's gift this round: Overwhelm, Lifesteal or Tough.",
         ab("round_start", op("choose_random", options=[[kw("ally_champions", "overwhelm", "round")],
                                                         [kw("ally_champions", "lifesteal", "round")],
                                                         [kw("ally_champions", "tough", "round")]]))),
    mark("base:champ_brisa", "Mark of the Hearth", "Someone has to keep the fire lit.",
         "Round Start: Grant your weakest ally Barrier this round and heal your Nexus 1.",
         ab("round_start", kw("weakest_ally", "barrier", "round"), heal("own_nexus", 1))),
    mark("base:champ_idris", "Mark of the Torn Page", "Some chapters were never worth reading.",
         "Round End: Discard the top 2 cards of the enemy deck.",
         ab("round_end", op("mill", amount=2, side="enemy"))),
    mark("base:champ_sefa", "Mark of the Undying Lantern", "One more lantern than company, just in case.",
         "When your Nexus first falls to half health, revive your 2 most recently dead allies.",
         ab("nexus_half", op("revive", count=2))),
    mark("base:champ_hollis", "Mark of the Cairn", "The moor remembers every road.",
         "When you play a landmark, grant all allies +0|+1 and advance your landmarks 1. Once per round.",
         ab("card_played", buff("all_allies", 0, 1), op("advance_countdown", target="all_ally_landmarks", amount=1),
            cond={"type": "event_card_type", "card_type": "landmark"}, per_round=1)),
    mark("base:champ_vesna", "Mark of the Kiln", "What burns, teaches.",
         "When you discard a card, deal 1 to the enemy Nexus. Three times per round.",
         ab("card_discarded", dmg("enemy_nexus", 1), per_round=3)),
    mark("base:champ_caius", "Mark of the Perfect Lens", "A spell seen through clear glass never quite ends.",
         "When you create a card, reduce the cost of the newest card in your hand by 1. Once per round.",
         ab("card_created", op("reduce_cost", cards="newest_hand_card", amount=1), per_round=1)),
    mark("base:champ_tibbet", "Mark of the Hedge-Burrow", "Small, quick and never alone.",
         "When you summon an ally that costs 1 or less, grant it +1|+1.",
         ab("ally_summoned", buff("event_unit", 1, 1), cond=cmp({"stat": "cost", "of": "event_unit"}, "<=", 1))),
    mark("base:champ_rosalind", "Mark of the Two Keys", "A major key for the living, a minor one for the dead.",
         "When you summon an ally, heal your Nexus 1. When an ally dies, grant a random ally +2|+0 this round.",
         ab("ally_summoned", heal("own_nexus", 1)),
         ab("ally_dies", buff("random_ally", 2, 0, "round"))),
    mark("base:champ_hesper", "Mark of the Lightning Rod", "The lamp is full. Somebody should duck.",
         "Round End: Deal damage to the strongest enemy equal to your spell mana.",
         ab("round_end", dmg("strongest_enemy", COUNT("spell_mana")), cond=cmp(COUNT("spell_mana"), ">=", 1))),
    mark("base:champ_garrow", "Mark of the Lone Cairn", "Three hundred names, one voice to answer them.",
         "Round Start: If you have exactly 1 ally, grant it +1|+2 and Challenger this round.",
         ab("round_start", buff("strongest_ally", 1, 2), kw("strongest_ally", "challenger", "round"),
            cond=cmp(COUNT("allies"), "==", 1))),
    mark("base:champ_ilse", "Mark of the Morning Bell", "The first note decides the day.",
         "When you play your first card each round, refill 1 mana.",
         ab("card_played", op("refill_mana", amount=1), cond=cmp(PLAYED_ROUND, "==", 1))),
    mark("base:champ_kettu", "Mark of the Walking Hill", "When the hill walks, the maps follow.",
         "Round Start: If you have 7 or more mana gems, grant all allies +1|+1.",
         ab("round_start", buff("all_allies", 1, 1), cond=cmp(COUNT("gems"), ">=", 7))),
    mark("base:champ_aldous", "Mark of the Ferryman's Coin", "Every toll paid buys a little more road.",
         "When your Nexus takes damage, draw 1. Once per round.",
         ab("nexus_damaged", draw(1), per_round=1)),
    mark("base:champ_mordaunt", "Mark of the Night Herd", "The nightmares follow the one who walks them home.",
         "When an ally with Fearsome strikes the enemy Nexus, Stun the strongest enemy. Once per round.",
         ab("ally_strikes_nexus", op("stun", target="strongest_enemy"), cond=has("fearsome"), per_round=1)),
    mark("base:champ_corra", "Mark of the Pawnshop", "Every keepsake is a favour owed.",
         "Round Start: If you have 5 or more cards in hand, grant your champions +1|+1.",
         ab("round_start", buff("ally_champions", 1, 1), cond=cmp(COUNT("hand"), ">=", 5))),
    mark("base:champ_liesl", "Mark of the Loom", "By morning the tapestry has walked off the frame.",
         "When you create a card, grant a random ally +1|+0. Three times per round.",
         ab("card_created", buff("random_ally", 1, 0), per_round=3)),
    mark("base:champ_maren", "Mark of the Scalding Spring", "The water closes wounds and opens others.",
         "When you heal a unit or your Nexus, deal 1 to the weakest enemy. Twice per round.",
         ab("you_heal", dmg("weakest_enemy", 1), per_round=2)),
    mark("base:champ_anselm", "Mark of the Flood Tide", "Out on the ebb, home on the flood.",
         "When you play a Turning Tide, draw 1 and refill 1 mana. Once per round.",
         ab("card_played", draw(1), op("refill_mana", amount=1), cond=card_is("base:turning_tide"), per_round=1)),
    mark("base:champ_oswin", "Mark of the Drowned Bell", "Down where the bell still rings, the tide is strongest.",
         "Round Start: If your deck has 15 or fewer cards, grant all allies +1|+0.",
         ab("round_start", buff("all_allies", 1, 0), cond=cmp(COUNT("deck"), "<=", 15))),

    # ===== Astralab: Eternal Light =====
    mark("astra_elight:champ_elight_aurelian", "Mark of the Verdict", "Every page turned is a sentence passed.",
         "When you draw a card, drain 1 from the enemy Nexus. Twice per round.",
         ab("card_drawn", op("drain", target="enemy_nexus", amount=1), per_round=2)),
    mark("astra_elight:champ_celestine", "Mark of the Chrism", "She has never once hurried a blessing.",
         "Round Start: Grant the costliest unit in your hand +1|+1.",
         ab("round_start", op("buff_hand", cards="costliest_hand_unit", power=1, health=1))),
    mark("astra_elight:champ_aldwin", "Mark of the Unbroken Shield", "It breaks all the time. Ask whoever broke it.",
         "Round Start: Grant your champions Barrier this round. When an ally's Barrier breaks, deal 1 to the enemy Nexus.",
         ab("round_start", kw("ally_champions", "barrier", "round")),
         ab("ally_barrier_breaks", dmg("enemy_nexus", 1))),
    mark("astra_elight:champ_mirabel", "Mark of the Empty Road", "Nothing left to carry, nothing to slow her down.",
         "Round Start: If you have 2 or fewer cards in hand, grant all allies +1|+1 this round.",
         ab("round_start", buff("all_allies", 1, 1, "round"), cond=cmp(COUNT("hand"), "<=", 2))),
    mark("astra_elight:champ_seraphine", "Mark of the Brimming Cup", "Mercy that spills over burns like dawn.",
         "Round Start: Heal your Nexus 1. When you heal your Nexus past full, deal 1 to all enemies (once per round).",
         ab("round_start", heal("own_nexus", 1)),
         ab("nexus_overheals", dmg("all_enemies", 1), per_round=1)),
    mark("astra_elight:champ_halvard", "Mark of the Held Wall", "He held the banner until morning.",
         "When your Nexus first falls to half health, heal it 5 and grant all allies +2|+2.",
         ab("nexus_half", heal("own_nexus", 5), buff("all_allies", 2, 2))),

    # ===== Astralab: Revelation =====
    mark("astra_rev:champ_rev_eternus", "Mark of the Long Awakening", "Every round it opens its eyes a little wider.",
         "Round Start: Your Eternus cards cost 3 less, in hand and deck.",
         ab("round_start", op("reduce_cost", cards="hand", amount=3, card="astra_rev:rev_eternus", deck=True))),
    mark("astra_rev:champ_ilyth", "Mark of the Patient Star", "Everything she waits for grows.",
         "Round Start: Grant the units in your hand +1|+0.",
         ab("round_start", op("buff_hand", cards="hand_units", power=1, health=0))),
    mark("astra_rev:champ_azrakel", "Mark of the Grey Verdict", "The verdict is read; the wind does the rest.",
         "When an enemy dies, deal 1 to the enemy Nexus. Twice per round.",
         ab("enemy_dies", dmg("enemy_nexus", 1), per_round=2)),
    mark("astra_rev:champ_vaeth", "Mark of the Last Hour", "The last hour belongs to her.",
         "Round Start: From round 5, grant all allies +1|+1.",
         ab("round_start", buff("all_allies", 1, 1), cond=ROUND(5))),
    mark("astra_rev:champ_thessilune", "Mark of the Upturned Sky", "Where she shines, the meek wake up with hammers.",
         "When you Invert an ally, grant it +1|+1.",
         ab("you_invert", buff("event_unit", 1, 1), cond={"type": "event_unit_is_ally"})),
    mark("astra_rev:champ_morvath", "Mark of the After", "Only what endures is still there when she has passed.",
         "Round End: From round 3, deal 1 to all enemies.",
         ab("round_end", dmg("all_enemies", 1), cond=ROUND(3))),

    # ===== Astralab: Torment =====
    mark("astra_torment:champ_torment_king", "Mark of the Rack", "Every move they make tightens the ropes.",
         "When your opponent plays a card, deal 1 to the enemy Nexus. Twice per round.",
         ab("enemy_plays", dmg("enemy_nexus", 1), per_round=2)),
    mark("astra_torment:champ_sorrowyn", "Mark of the Glass Vials", "She keeps whatever they let go of.",
         "Game Start: Your opponent discards a random card. When your opponent discards a card, draw 1 (once per round).",
         ab("game_start", op("discard", amount=1, pick="random", side="enemy")),
         ab("enemy_discards", draw(1), per_round=1)),
    mark("astra_torment:champ_casimir", "Mark of the Marionette", "The cast is always new. Borrowed, of course.",
         "Round Start: From round 4, take the weakest enemy follower until Round End.",
         ab("round_start", op("steal_unit", target="weakest_enemy_follower", until="round_end"), cond=ROUND(4))),
    mark("astra_torment:champ_ysgarde", "Mark of the Ledger", "Strike first, and now she may answer.",
         "When your Nexus takes damage, deal 1 to the strongest enemy. Twice per round.",
         ab("nexus_damaged", dmg("strongest_enemy", 1), per_round=2)),
    mark("astra_torment:champ_grizelda", "Mark of the Bog Hex", "Her curses wait in the cards you have not drawn.",
         "When a Hex you planted goes off, grant a random ally +1|+1.",
         ab("hex_bursts", buff("random_ally", 1, 1))),
    mark("astra_torment:champ_brask", "Mark of the Headsman", "He tires them out first. Then he does his work.",
         "Round Start: Deal 1 to the weakest enemy.",
         ab("round_start", dmg("weakest_enemy", 1))),

    # ===== Worlds Beyond: The Starfall =====
    mark("beyond:champ_ixa", "Mark of the Crater Glass", "The hum turned into an answer.",
         "When an allied countdown ends, grant all allies +1|+0. Once per round.",
         ab("ally_countdown_completes", buff("all_allies", 1, 0), per_round=1)),
    mark("beyond:champ_quorra", "Mark of the Specimen Jar", "Labelled neatly. Released eventually.",
         "When you capture a unit, draw 1.",
         ab("you_capture", draw(1))),
    mark("beyond:champ_nnel", "Mark of the New Shell", "A new claw every morning.",
         "When you summon your first ally each round, it mutates: Quick Attack, Tough, Overwhelm or Lifesteal.",
         ab("ally_summoned", op("choose_random", options=[[kw("event_unit", "quick_attack")], [kw("event_unit", "tough")],
                                                          [kw("event_unit", "overwhelm")], [kw("event_unit", "lifesteal")]]),
            per_round=1)),
    mark("beyond:champ_velorrun", "Mark of the Folded Space", "Stand near it long enough and you grow very small.",
         "Round End: The weakest enemy gets -1|-1 for good.",
         ab("round_end", buff("weakest_enemy", -1, -1))),
    mark("beyond:champ_oxx", "Mark of the Swallowed Sun", "Whatever strength goes unused, it swallows.",
         "Round End: If you have 2 or more unspent mana, grant your champions +1|+1.",
         ab("round_end", buff("ally_champions", 1, 1), cond=cmp(COUNT("mana"), ">=", 2))),
    mark("beyond:champ_kessa", "Mark of the Vat Line", "More of her, then more of everyone.",
         "The first Ephemeral ally you summon each round loses Ephemeral.",
         ab("ally_summoned", op("remove_keyword", target="event_unit", keyword="ephemeral"), cond=has("ephemeral"), per_round=1)),
    mark("beyond:champ_ulshen", "Mark of the Thorough Visit", "It looks until it understands, then makes another.",
         "Round Start: From round 3, create a copy of the weakest enemy in your hand.",
         ab("round_start", op("create_copy", target="weakest_enemy"), cond=[ROUND(3), cmp(COUNT("enemies"), ">=", 1)])),
    mark("beyond:champ_vrell", "Mark of the One Thought", "Nothing a drone learned is ever lost.",
         "When an ally dies, your strongest ally inherits its keywords. Twice per round.",
         ab("ally_dies", op("inherit", target="strongest_ally"), per_round=2)),
    mark("beyond:champ_aunee", "Mark of the Starlight Step", "One step at a time, up into the light.",
         "Round Start: Grant your strongest ally +1|+1.",
         ab("round_start", buff("strongest_ally", 1, 1))),
    mark("beyond:champ_seskra", "Mark of the Warm Soil", "Warm soil, preferably. Soil that argues is fine too.",
         "Round Start: From round 2, Infest the weakest enemy.",
         ab("round_start", kw("weakest_enemy", "beyond:infest"), cond=ROUND(2))),

    # ===== Worlds Beyond: The Moonward Isles =====
    mark("beyond:champ_hayato", "Mark of the Rain Pass", "Nobody sees the blade leave the scabbard.",
         "When an ally blocks, grant it Quick Attack this round.",
         ab("ally_blocks", kw("event_unit", "quick_attack", "round"))),
    mark("beyond:champ_chiyo", "Mark of the Falling Petals", "Every petal dies laughing.",
         "When an ally dies, deal 1 to the weakest enemy. Three times per round.",
         ab("ally_dies", dmg("weakest_enemy", 1), per_round=3)),
    mark("beyond:champ_kuroha", "Mark of the Moonless Night", "You only see who is suddenly missing.",
         "When you summon an ally with Lurk or Elusive, deal 2 to the weakest enemy. Once per round.",
         ab("ally_summoned", dmg("weakest_enemy", 2), cond={"type": "any", "conditions": [has("lurk"), has("elusive")]}, per_round=1)),
    mark("beyond:champ_tomoe", "Mark of the White Crane", "Before the armies meet, two people meet.",
         "When an ally wins a duel, draw 1. Once per round.",
         ab("ally_wins_duel", draw(1), per_round=1)),
    mark("beyond:champ_sumi", "Mark of the Wet Ink", "Every new stroke makes the old ones bolder.",
         "When you cast a spell, grant your Inked allies +0|+1.",
         ab("spell_cast", buff("all_allies", 0, 1, with_keyword="beyond:inked"))),
    mark("beyond:champ_daigo", "Mark of the Thunder Drum", "The storm keeps time with him.",
         "Round Start: Beat 2 on your champions.",
         ab("round_start", stacks("ally_champions", "beyond:drumbeat", 2))),
    mark("beyond:champ_hisoka", "Mark of the Sea Wind", "One tug of the line and they are somewhere else.",
         "Round Start: From round 3, blow the weakest enemy follower back to its owner's hand. Twice per battle.",
         ab("round_start", op("recall", target="weakest_enemy_follower"), cond=ROUND(3), per_game=2)),
    mark("beyond:champ_tsubaki", "Mark of the Fox Wedding", "Follow the lanterns home and your sleeves start to smoulder.",
         "When an enemy dies, light 1 Foxfire on the strongest enemy.",
         ab("enemy_dies", stacks("strongest_enemy", "beyond:foxfire", 1), cond=cmp(COUNT("enemies"), ">=", 1))),
    mark("beyond:champ_hanae", "Mark of the Tea House", "Calmer, steadier and much harder to kill.",
         "Round End: If you didn't attack this round, heal your Nexus 2 and grant all allies +0|+1.",
         ab("round_end", heal("own_nexus", 2), buff("all_allies", 0, 1),
            cond={"type": "not", "condition": {"type": "counter_at_least", "counter": "attacks_round", "value": 1}})),
    mark("beyond:champ_kenzo", "Mark of the Wire and Shears", "Every cut makes the tree stronger.",
         "Round End: Deal 1 to your strongest ally, then grant it +2|+1.",
         ab("round_end", dmg("strongest_ally", 1), buff("strongest_ally", 2, 1), cond=cmp(COUNT("allies"), ">=", 1))),

    # ===== Worlds Beyond: Hikari Academy =====
    mark("beyond:champ_hoshi", "Mark of the Paper Ward", "Every runaway spirit goes back into paper.",
         "Round Start: Grant your strongest ally Challenger and Seal this round.",
         ab("round_start", kw("strongest_ally", "challenger", "round"), kw("strongest_ally", "beyond:seal", "round"))),
    mark("beyond:champ_haru", "Mark of the Shout", "When he calls, every friend comes running.",
         "When you summon another ally while you have a champion on board, grant it +1|+0 and your champions +0|+1.",
         ab("ally_summoned", buff("event_unit", 1, 0), buff("ally_champions", 0, 1),
            cond=[{"type": "champion_on_board"}, {"type": "not", "condition": {"type": "event_unit_is_champion"}}])),
    mark("beyond:champ_kaiden", "Mark of the Dawn Giant", "Late to class again.",
         "When you cast a spell, grant your champions +1|+1. Once per round.",
         ab("spell_cast", buff("ally_champions", 1, 1), per_round=1)),
    mark("beyond:champ_koharu", "Mark of the Long Pass", "Pass, pass, then run.",
         "When you summon an ally after playing another card this round, grant it +1|+1.",
         ab("ally_summoned", buff("event_unit", 1, 1), cond=cmp(PLAYED_ROUND, ">=", 2))),
    mark("beyond:champ_takumi", "Mark of the Hangar", "The school has never been safer.",
         "When you equip an ally, refill 1 mana. Once per round.",
         ab("ally_equipped", op("refill_mana", amount=1), per_round=1)),
    mark("beyond:champ_tokiko", "Mark of the Eleventh Tuesday", "She keeps going back until it goes right.",
         "When an ally dies, create a copy of it in your hand that costs 1 less. Once per round.",
         ab("ally_dies", op("copy_to_hand", count=1, amount=1), per_round=1)),
    mark("beyond:champ_ayame", "Mark of the Black Book", "Tomorrow, a quiet room.",
         "Round End: Give the strongest enemy Detention. Three times per battle.",
         ab("round_end", kw("strongest_enemy", "beyond:detention"), cond=cmp(COUNT("enemies"), ">=", 1), per_game=3)),
    mark("beyond:champ_kyo", "Mark of the Back Row", "He hears the punch before it is thrown.",
         "When your opponent plays a card, the strongest enemy gets -1|-0 this round. Twice per round.",
         ab("enemy_plays", buff("strongest_enemy", -1, 0, "round"), per_round=2)),
    mark("beyond:champ_reiko", "Mark of the Appointment", "Every member she appoints gets more dangerous.",
         "When you summon an ally, grant it Council. Twice per round.",
         ab("ally_summoned", kw("event_unit", "beyond:council"), per_round=2)),
    mark("beyond:champ_rin", "Mark of the Pawn's March", "Three moves ahead, and fond of her pawns.",
         "Round Start: Grant your weakest ally Elusive and Promote this round.",
         ab("round_start", kw("weakest_ally", "elusive", "round"), kw("weakest_ally", "beyond:promote", "round"))),

    # ===== Worlds Beyond: The Ashfall Frontier =====
    mark("beyond:champ_ezra", "Mark of the Iron Key", "One cell, one key, no patience.",
         "When one of your units captures, grant it +0|+2 and Tough.",
         ab("you_capture", buff("event_unit", 0, 2), kw("event_unit", "tough"))),
    mark("beyond:champ_grady", "Mark of the Powder Keg", "He doesn't miss the eyebrows.",
         "When an ally dies, deal 1 to the strongest enemy and the enemy Nexus. Once per round.",
         ab("ally_dies", dmg("strongest_enemy", 1), dmg("enemy_nexus", 1), per_round=1)),
    mark("beyond:champ_jed", "Mark of the Eleventh Strike", "He's still deciding about this one.",
         "When you play a Gold Nugget, gain 2 adventure gold and draw 1. Once per round.",
         ab("card_played", op("gain_gold", amount=2), draw(1), cond=card_is("beyond:gold_nugget"), per_round=1)),
    mark("beyond:champ_mae", "Mark of the Fast Hand", "The shot, the smoke, then the holster.",
         "Round Start: Grant your strongest ally Quick Attack this round. When an ally with Quick Attack attacks, deal 1 to the strongest enemy.",
         ab("round_start", kw("strongest_ally", "quick_attack", "round")),
         ab("ally_attacks", dmg("strongest_enemy", 1), cond=has("quick_attack"))),
    mark("beyond:champ_wren", "Mark of the Open Plain", "Nothing on four legs wants to be left behind.",
         "When you attack with 2 or more allies, grant your attacking allies +1|+1 this round. Once per round.",
         ab("ally_attacks", buff("attacking_allies", 1, 1, "round"), cond=cmp(COUNT("attackers"), ">=", 2), per_round=1)),
    mark("beyond:champ_odessa", "Mark of the Snake Charmer", "The snakes like her a great deal more than strangers.",
         "Round Start: Give the strongest enemy 1 Venom.",
         ab("round_start", stacks("strongest_enemy", "beyond:venom", 1), cond=cmp(COUNT("enemies"), ">=", 1))),
    mark("beyond:champ_hosea", "Mark of the Golden Spike", "Everything gets cheaper where the rails go.",
         "When you play a card that costs 4 or more, heal your Nexus 2 and grant all allies +1|+0 this round.",
         ab("card_played", heal("own_nexus", 2), buff("all_allies", 1, 0, "round"), cond=cmp({"event_cost": True}, ">=", 4))),
    mark("beyond:champ_silas", "Mark of the Bandolier", "He counts them out loud. It's a promise.",
         "When an ally attacks, Load 1 on it. Twice per round.",
         ab("ally_attacks", stacks("event_unit", "beyond:rounds", 1), per_round=2)),
    mark("beyond:champ_ada", "Mark of the Wanted Board", "She has never had to write a name twice.",
         "When a Bounty enemy dies, grant all allies +1|+0.",
         ab("enemy_dies", buff("all_allies", 1, 0), cond=has("beyond:bounty"))),
    mark("beyond:champ_hettie", "Mark of the Fortieth Bottle", "Some cure what ails you. Some taste of smoke.",
         "When you play a Tonic, grant your weakest ally +1|+1. Twice per round.",
         ab("card_played", buff("weakest_ally", 1, 1), cond={"type": "event_card_subtype", "subtype": "tonic"}, per_round=2)),

    # ===== Worlds Beyond: The Gaslit Veil =====
    mark("beyond:champ_morwen", "Mark of the Midnight Ball", "The guest list never gets shorter.",
         "Round Start: Grant your strongest ally Embrace.",
         ab("round_start", kw("strongest_ally", "beyond:embrace"))),
    mark("beyond:champ_ottilie", "Mark of the Shilling", "The dead are always happy to come back.",
         "When you summon an Ephemeral ally, grant it +2|+0.",
         ab("ally_summoned", buff("event_unit", 2, 0), cond=has("ephemeral"))),
    mark("beyond:champ_pike", "Mark of the Stitching Table", "Every creation a little bigger than the last.",
         "Game Start: Create a Patchwork Horror in hand. When you summon a Patchwork Horror, grant it Overwhelm.",
         ab("game_start", create("beyond:patchwork_horror")),
         ab("ally_summoned", kw("event_unit", "overwhelm"), cond=card_is("beyond:patchwork_horror"))),
    mark("beyond:champ_linnet", "Mark of the Doll Shelf", "Each morning a little closer to the bed.",
         "Round Start: Summon a Cursed Doll on the enemy's side. Three times per battle.",
         ab("round_start", summon("beyond:cursed_doll", side="enemy"), per_game=3)),
    mark("beyond:champ_thale", "Mark of the Magnifier", "Case closed.",
         "When an ally kills a unit, draw 1. Once per round.",
         ab("ally_kills", draw(1), per_round=1)),
    mark("beyond:champ_edmund", "Mark of the Full Moon", "Something far larger than a hound answers.",
         "Round Start: From round 3, grant all allies Feral.",
         ab("round_start", kw("all_allies", "beyond:feral"), cond=ROUND(3))),
    mark("beyond:champ_aisling", "Mark of the Keening", "The living lock their doors when she sings.",
         "Round Start: Grant your weakest ally Wail.",
         ab("round_start", kw("weakest_ally", "beyond:wail"))),
    mark("beyond:champ_lucan", "Mark of the Bell and Book", "He has only needed the book twice.",
         "Round Start: From round 3, Silence the strongest enemy follower. Twice per battle.",
         ab("round_start", op("silence", target="strongest_enemy_follower"), cond=ROUND(3), per_game=2)),
    mark("beyond:champ_nell", "Mark of the Crow's Feast", "They always know where something is about to die.",
         "When an enemy dies, grant your Elusive allies +1|+0. Twice per round.",
         ab("enemy_dies", buff("all_allies", 1, 0, with_keyword="elusive"), per_round=2)),
    mark("beyond:champ_grimwald", "Mark of the Gargoyle", "Six hundred years, never once off his post.",
         "When an ally blocks, grant it +1|+1.",
         ab("ally_blocks", buff("event_unit", 1, 1))),

    # ===== Worlds Beyond: The Gilded Necropolis =====
    mark("beyond:champ_teremun", "Mark of the Vizier's Ledger", "He raises the price until they cannot pay.",
         "Game Start: Shatter 1 enemy mana gem, and the cards in the enemy's hand cost 1 more.",
         ab("game_start", op("shatter_gem", amount=1), op("tax", cards="hand", amount=1))),
    mark("beyond:champ_nefrekka", "Mark of the Linen Wrap", "None of them has to die more than once.",
         "When an ally refuses to die, grant it +2|+2.",
         ab("ally_refuses_death", buff("event_unit", 2, 2))),
    mark("beyond:champ_takharu", "Mark of the Long Way Home", "Dig down, come up, keep walking.",
         "When a Sacred Scarab dies, drain 1 from the enemy Nexus. Twice per round.",
         ab("ally_dies", op("drain", target="enemy_nexus", amount=1), cond=card_is("beyond:sacred_scarab"), per_round=2)),
    mark("beyond:champ_mereku", "Mark of the Ten Thousand Jars", "What the old kings left still has strength to give.",
         "Game Start: Create 2 Canopic Jars in hand. When you play a Canopic Jar, heal your Nexus 1.",
         ab("game_start", create("beyond:canopic_jar", 2)),
         ab("card_played", heal("own_nexus", 1), cond=card_is("beyond:canopic_jar"))),
    mark("beyond:champ_ashenti", "Mark of the Sand Breath", "Whatever she breathes on grows old before it can raise a hand.",
         "Round Start: All enemies get -1|-0 this round.",
         ab("round_start", buff("all_enemies", -1, 0, "round"))),
    mark("beyond:champ_nebkhet", "Mark of the Statue Garden", "Every stone makes the next soldier harder to break.",
         "When you summon an ally, grant it +0|+2. Twice per round.",
         ab("ally_summoned", buff("event_unit", 0, 2), per_round=2)),
    mark("beyond:champ_saphiri", "Mark of the Dawn Steps", "She is not shy about where she throws it.",
         "Round Start: Gain 1 spell mana. When you cast a spell, deal 1 to the enemy Nexus (once per round).",
         ab("round_start", op("gain_spell_mana", amount=1)),
         ab("spell_cast", dmg("enemy_nexus", 1), per_round=1)),
    mark("beyond:champ_hekau", "Mark of the Gate Riddle", "Those who answer may pass.",
         "When you Foresee, grant your weakest ally +0|+2. Once per round.",
         ab("foreseen", buff("weakest_ally", 0, 2), per_round=1)),
    mark("beyond:champ_ourin", "Mark of the Hourglass", "When he lets them go, they fall all at once.",
         "Round Start: Give your strongest ally 1 Sandglass.",
         ab("round_start", stacks("strongest_ally", "beyond:sandglass", 1))),
    mark("beyond:champ_abaket", "Mark of the Temple Cats", "More eyes in the dark than it seems.",
         "When an ally attacks, deal 1 to the weakest enemy. Twice per round.",
         ab("ally_attacks", dmg("weakest_enemy", 1), per_round=2)),

    # ===== Expansion 1 =====
    mark("expansion1:champ_wynn", "Mark of the Knucklebone", "She is never wrong about the odds.",
         "When you play a card, 25% chance to draw 1. Once per round.",
         ab("card_played", draw(1), cond={"type": "chance", "percent": 25}, per_round=1)),
    mark("expansion1:champ_twins", "Mark of the Broken Crown", "One half guards the gate, one half rides out.",
         "When an ally blocks, grant all allies +1|+0 this round. Once per round.",
         ab("ally_blocks", buff("all_allies", 1, 0, "round"), per_round=1)),
    mark("expansion1:champ_orrin", "Mark of the Half-Drawn Door", "Nobody knows what is on the other side. That is the point.",
         "Round Start: Once, from round 5, the door opens: grant all allies +2|+2 and draw 2.",
         ab("round_start", buff("all_allies", 2, 2), draw(2), cond=ROUND(5), per_game=1)),
    mark("expansion1:champ_severine", "Mark of the Small Print", "She always reads it aloud. Nobody listens.",
         "Game Start: Deal 3 to your Nexus and draw 2.",
         ab("game_start", dmg("own_nexus", 3), draw(2))),
    mark("expansion1:champ_nim", "Mark of the Borrowed Face", "It has no face of its own, so it borrows.",
         "When an enemy dies, your weakest ally takes its keywords. Once per round.",
         ab("enemy_dies", op("inherit", target="weakest_ally"), per_round=1)),
    mark("expansion1:champ_sola", "Mark of the Sixfold Tree", "Cut clean, bind tight, and wait.",
         "When you Graft, draw 1. Once per round.",
         ab("ally_grafted", draw(1), per_round=1)),
    mark("expansion1:champ_dagny", "Mark of the Second Charge", "The second charge is for the songs.",
         "When an ally strikes the enemy Nexus, grant all allies +1|+0 this round (once per round). From round 3, the first time each battle, also Rally.",
         ab("ally_strikes_nexus", buff("all_allies", 1, 0, "round"), per_round=1),
         ab("ally_strikes_nexus", op("rally"), cond=ROUND(3), per_game=1)),
    mark("expansion1:champ_quenna", "Mark of the Wanted Poster", "Never the wrong name.",
         "When a Vulnerable enemy dies, gain 1 adventure gold and grant your champions +1|+0. Once per round.",
         ab("enemy_dies", op("gain_gold", amount=1), buff("ally_champions", 1, 0), cond=has("vulnerable"), per_round=1)),
    mark("expansion1:champ_juniper", "Mark of the Mouthful of Screws", "Both hands, no time at all.",
         "When you play your 3rd card in a round, grant all allies +1|+0 this round.",
         ab("card_played", buff("all_allies", 1, 0, "round"), cond=cmp(PLAYED_ROUND, "==", 3))),
    mark("expansion1:champ_gilda", "Mark of the Stall", "Half the army wears her work.",
         "Round Start: Outfit your weakest ally with a random common item.",
         ab("round_start", op("outfit", target="weakest_ally", rarity="common"), cond=cmp(COUNT("allies"), ">=", 1))),
    mark("expansion1:champ_peregrine", "Mark of the Lucky Hem", "Nobody knows what a charm will do until it is found.",
         "When a Talisman lands on an ally, grant it +1|+1.",
         ab("talisman_rolled", buff("event_unit", 1, 1))),
    mark("expansion1:champ_agathe", "Mark of the Marsh Lantern", "They just change sides.",
         "When a unit crosses over to your side, draw 1. Once per round.",
         ab("ally_joins", draw(1), per_round=1)),
    mark("expansion1:champ_dorrit", "Mark of the Mirror Pane", "Breaking them is the whole point.",
         "When one of your Reflections shatters, deal 1 to the enemy Nexus and grant its original +1|+0.",
         ab("reflection_shatters", dmg("enemy_nexus", 1), buff("event_unit", 1, 0))),
    mark("expansion1:champ_wenna", "Mark of the Quiet Step", "The loudest sound is always someone else's.",
         "Round Start: Grant your Hushed allies Elusive this round.",
         ab("round_start", kw("all_allies", "elusive", "round", with_keyword="hushed"))),
    mark("expansion1:champ_corisande", "Mark of the Called Shot", "Right far more often than is comfortable.",
         "When one of your Gambits comes true, grant all allies +1|+0.",
         ab("gambit_pays", buff("all_allies", 1, 0))),
    mark("expansion1:champ_tessaly", "Mark of the Sailor's Hitch", "Two things that should never have met.",
         "When you play a Knot, draw 1. Once per round.",
         ab("knot_played", draw(1), per_round=1)),
    mark("expansion1:champ_sabine", "Mark of the Third Face", "Nobody was sure which Sabine they were talking to.",
         "When one of your Masks shatters, deal 1 to the strongest enemy. Twice per round.",
         ab("mask_shatters", dmg("strongest_enemy", 1), per_round=2)),
    mark("expansion1:champ_kesh", "Mark of the Pit Drum", "Hit it three times running and nothing stops them.",
         "When you play a card On the Beat, grant a random ally +1|+1. Twice per round.",
         ab("on_beat", buff("random_ally", 1, 1), per_round=2)),
    mark("expansion1:champ_almer", "Mark of the Early Winter", "Winter arrives a little early for his enemies.",
         "When the Wheel turns to Winter, Frostbite all enemies. When it turns to Autumn, grant all allies +1|+0.",
         ab("season_turns", op("frostbite", target="all_enemies"), cond={"type": "season_is", "season": "winter"}),
         ab("season_turns", buff("all_allies", 1, 0), cond={"type": "season_is", "season": "autumn"})),
    mark("expansion1:champ_tansy", "Mark of the Thank-You Note", "Always to someone poorer than the owner.",
         "When you steal a card or unit, heal your Nexus 1 and grant a random ally +1|+0.",
         ab("you_steal", heal("own_nexus", 1), buff("random_ally", 1, 0))),
    mark("expansion1:champ_seren", "Mark of the Frozen Lake", "Every swing leaves its own light behind.",
         "When an ally attacks, Volley 1. Once per round.",
         ab("ally_attacks", op("volley", count=1), per_round=1)),
    mark("expansion1:champ_brannoc", "Mark of the Reset Jaw", "Hit it until it agrees.",
         "When an ally gains stacks of a keyword, grant it +0|+1. Twice per round.",
         ab("ally_gains_stacks", buff("event_unit", 0, 1), per_round=2)),
    mark("expansion1:champ_oriel", "Mark of the Two-Way Garden", "What she loves comes back stronger.",
         "When an enemy dies, give your weakest ally 1 Bloom. Once per round.",
         ab("enemy_dies", stacks("weakest_ally", "bloom", 1), cond=cmp(COUNT("allies"), ">=", 1), per_round=1)),
    mark("expansion1:champ_dain", "Mark of the Nine Generations", "He hates everyone on the Ashbys' behalf too.",
         "Round Start: Grant your strongest ally Rivalry.",
         ab("round_start", kw("strongest_ally", "rivalry"), cond=cmp(COUNT("allies"), ">=", 1))),
    mark("expansion1:champ_vessa", "Mark of the Hive Box", "The family stayed.",
         "When a Broodling dies, give your weakest ally Brood 1. Twice per round.",
         ab("ally_dies", stacks("weakest_ally", "brood", 1), cond=[card_is("base:broodling"), cmp(COUNT("allies"), ">=", 1)], per_round=2)),
    mark("expansion1:champ_hallam", "Mark of the Disbanded Order", "Nobody told him, so he kept recruiting.",
         "When you summon an ally, grant it Oathbound. Twice per round.",
         ab("ally_summoned", kw("event_unit", "oathbound"), per_round=2)),
    mark("expansion1:champ_ebba", "Mark of the Market Bell", "A company from a market crowd, in one bell.",
         "Game Start: Recruit 1 unit that costs 2 or less.",
         ab("game_start", op("recruit", count=1, max_cost=2))),
]


# ---------- build and audit ----------
def load_entries(pack_dir, kind):
    out = []
    files = ([pack_dir / f"{kind}.json"] if (pack_dir / f"{kind}.json").exists() else []) + sorted((pack_dir / kind).glob("*.json"))
    for f in files:
        out += json.loads(f.read_text(encoding="utf-8")).get(kind, [])
    return out


def pack_dirs():
    return [ROOT / "content/base"] + sorted(p for p in (ROOT / "content/packs").iterdir() if p.is_dir())


def all_champions():
    out = {}
    for d in pack_dirs():
        for c in load_entries(d, "champions"):
            out[c["id"]] = (d, c)
    return out


def key_of(champ_id):
    return champ_id.split(":", 1)[1].replace("champ_", "", 1)


def build():
    champs = all_champions()
    by_pack = {}
    for m in MARKS:
        d, c = champs[m["champion"]]
        prefix = m["champion"].split(":")[0]
        key = key_of(m["champion"])
        power = {"id": f"{prefix}:power_mark_{key}", "name": m["name"], "rarity": "epic", "archetype": "mark",
                 "kind": "mark", "text": m["text"], "abilities": m["abilities"]}
        entry = {"id": f"{prefix}:mark_{key}", "name": m["name"], "champion": m["champion"], "power": power["id"],
                 "stars": STARS, "cost": dict(COST), "text": m["flavour"]}
        by_pack.setdefault(d, ([], []))
        by_pack[d][0].append(entry)
        by_pack[d][1].append(power)
    return by_pack


def audit():
    """Problems as a list of strings (empty = fine)."""
    errs = []
    champs = all_champions()
    seen = {}
    for m in MARKS:
        if m["champion"] not in champs:
            errs.append(f"{m['name']}: unknown champion {m['champion']}")
        seen.setdefault(m["champion"], []).append(m["name"])
    for cid in champs:
        if len(seen.get(cid, [])) != 1:
            errs.append(f"{cid}: needs exactly one mark, has {seen.get(cid, [])}")
    for field in ("name", "text", "flavour"):
        vals = {}
        for m in MARKS:
            vals.setdefault(m[field].lower(), []).append(m["champion"])
        errs += [f"same {field} on {v}: {k}" for k, v in vals.items() if len(v) > 1]
    abil = {}
    for m in MARKS:
        abil.setdefault(json.dumps(m["abilities"], sort_keys=True), []).append(m["champion"])
    errs += [f"same abilities on {v}" for v in abil.values() if len(v) > 1]
    return errs


def drift(by_pack):
    """Generated files that differ from what this script would write."""
    out = []
    for d, (marks, powers) in by_pack.items():
        for kind, rows in (("marks", marks), ("powers", powers)):
            path = d / kind / "champion_marks.json"
            if not path.exists() or json.loads(path.read_text(encoding="utf-8")).get(kind) != rows:
                out.append(f"{path.relative_to(ROOT)} is out of date: run python tools/champion_marks.py")
    return out


def all_mark_entries():
    """Every mark in every pack (shared ones too), for the global uniqueness checks."""
    out = []
    for d in pack_dirs():
        out += load_entries(d, "marks")
    return out


def global_audit():
    errs = []
    entries = all_mark_entries()
    for field in ("id", "name", "power"):
        seen = {}
        for m in entries:
            seen.setdefault(str(m.get(field, "")).lower(), []).append(m.get("id"))
        errs += [f"marks share {field} {k}: {v}" for k, v in seen.items() if len(v) > 1]
    owners = {}
    for m in entries:
        if m.get("champion"):
            owners.setdefault(m["champion"], []).append(m["id"])
    errs += [f"{c} has more than one mark: {v}" for c, v in owners.items() if len(v) > 1]
    errs += [f"{c} has no mark of its own" for c in all_champions() if c not in owners]
    return errs


def write(by_pack):
    for d, (marks, powers) in by_pack.items():
        for kind, rows in (("marks", marks), ("powers", powers)):
            path = d / kind / "champion_marks.json"
            path.parent.mkdir(exist_ok=True)
            path.write_text(json.dumps({"schema_version": 1, kind: rows}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
            print(f"wrote {path.relative_to(ROOT)} ({len(rows)})")


if __name__ == "__main__":
    problems = audit()
    if "--check" in sys.argv and not problems:
        problems = drift(build()) + global_audit()
    for p in problems:
        print("PROBLEM:", p)
    if "--check" in sys.argv or problems:
        if not problems:
            print(f"{len(MARKS)} champion marks, all unique")
        sys.exit(1 if problems else 0)
    write(build())
