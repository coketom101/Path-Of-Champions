"""Keywords content batch 1: champions, cards and relics for the batch 1 keywords (see EFFECT_ENGINE.md
"Keywords batch 1"). Designed fresh: original names, numbers, text and looks; no card is a port of any existing game's card.
  Tansy Gallowglass (Gallowmere): the thief. Pickpocket and Filch; stolen cards come cheaper.
  Seren Vael (Veilspire): the blade-caller. Volleys of Spectral Blades and Oathbound followers.
  Brannoc Emberjaw (Cinderforge): the smith. Ember stoked every round, Sunder through the enemy line.
  Oriel Mossveil (Thornhollow): the grove witch. Bloom for allies, Wither for enemies, Cleanse.
Plus universal relics for each playstyle. The champions (cards, star powers, signature relics, decks, constellations)
go in the bundled Expansion 1 pack (content/packs/expansion1/<kind>/keywords_content1.json, ids "expansion1:");
the keyword cards and universal relics go in base (content/base/<kind>/keywords_content1.json) and every adventure's pools. Kept as a reference; the JSON wins after tuning
(delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402

B = "content/base/"
FRAGMENT = "keywords_content1.json"

CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []


def item(card, item_id):
    return {"card": card, "item": item_id}


def champion(key, name, title2, region, desc, unlock, card1, card2, starter, relic, stars, level5_card, star4_item,
             star5_card, bonus, support, level20):
    """The roster batch 7 package: starter deck, signature relic, 1/3/6 star powers, constellation, level rewards."""
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
    assert 10 <= sum(starter.values()) <= 40, (key, sum(starter.values()))
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    name_of = lambda cid_: next(c["name"] for c in CARDS if c["id"] == cid_)
    l20_card, l20_item, l20_text = level20
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "description": desc,
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": unlock, "support_cards": support,
                   "level_rewards": [
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % name_of(level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
                       {"level": 13, "reward": {"items": [item(card1["id"], "base:item_champions_crest")]},
                        "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
                       {"level": 20, "reward": {"items": [item(l20_card, l20_item)]}, "text": l20_text}]})
    s1, s3, s6 = stars
    item_id, item_text = star4_item
    nodes = [
        {"id": "s1", "name": "1 Star: " + s1["name"], "kind": "star", "star": 1, "x": 0, "y": 1, "requires": [], "cost": {"fragments": 10}, "effect": {"powers": [s1["id"]]}},
        {"id": "s2", "name": "2 Stars", "kind": "star", "star": 2, "x": 1, "y": 1, "requires": ["s1"], "cost": {"fragments": 25}, "effect": {"max_nexus": 2}},
        {"id": "s3", "name": "3 Stars: " + s3["name"], "kind": "star", "star": 3, "x": 2, "y": 1, "requires": ["s2"], "cost": {"fragments": 50, "star_crystals": 1}, "effect": {"powers": [s3["id"]]}, "replaces": "s1"},
        {"id": "s4", "name": "4 Stars: " + item_text, "kind": "star", "star": 4, "x": 3, "y": 1, "requires": ["s3"], "cost": {"fragments": 80, "star_crystals": 2}, "effect": {"items": [item(card1["id"], item_id)]}},
        {"id": "s5", "name": "5 Stars", "kind": "star", "star": 5, "x": 4, "y": 1, "requires": ["s4"], "cost": {"fragments": 120, "star_crystals": 3}, "effect": {"cards": [star5_card]}},
        {"id": "s6", "name": "6 Stars: " + s6["name"], "kind": "star", "star": 6, "x": 5, "y": 1, "requires": ["s5"], "cost": {"fragments": 200, "nova_crystals": 1}, "effect": {"powers": [s6["id"]]}},
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100}, "effect": {"powers": [bonus]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    CONSTS.append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})


def relic(id, name, rarity, archetype, text, abilities):
    r = power(id, name, text, abilities, rarity=rarity)
    r["archetype"] = archetype
    return r


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def stacks(target, kw, n):
    return {"op": "add_stacks", "target": target, "keyword": kw, "amount": n}


def filch(src="deck", n=1):
    return {"op": "steal_card", "from": src, "amount": n}


def volley(n, power_bonus=0):
    v = {"op": "volley", "count": n}
    if power_bonus:
        v["power"] = power_bonus
    return v


def draw(n=1, card=None):
    d = {"op": "draw", "amount": n}
    if card:
        d["card"] = card
    return d


def create(card):
    return {"op": "create", "card": card}


CHEAPER_STOLEN = {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}
STOLE_A_CARD = [{"type": "not", "condition": {"type": "event_unit_is_ally"}}]   # you_steal from a card, not a Seize
CHAMP_ATTACKS = [{"type": "event_unit_is_champion"}]
UNIVERSAL_RELICS = []

# ---------- Tansy Gallowglass (Gallowmere): the thief ----------
CARDS.extend([
    art(spell("light_fingers", "Light Fingers", 1, "burst", "Filch 1 from the top of the enemy deck.", [filch("deck")]), "eye", 290),
    art(unit("cutpurse", "Gallowmere Cutpurse", 1, 1, 2, "Pickpocket.", kw=["pickpocket"]), "eye", 285),
    art(unit("alley_fence", "Alley Fence", 3, 3, 3, "When you steal a card or unit, grant me +1|+1.",
             abilities=[ab("you_steal", [perm("self", 1, 1)])]), "eye", 300),
    art(spell("sleight_of_hand", "Sleight of Hand", 3, "fast", "Filch 1 from the enemy hand. Draw 1.", [filch("hand"), draw(1)]), "mirror", 290),
    art(unit("rooftop_lookout", "Rooftop Lookout", 2, 2, 1, "Elusive. Pickpocket.", kw=["elusive", "pickpocket"]), "eye", 270),
    art(spell("grand_heist", "Grand Heist", 6, "slow", "Seize an enemy with 4 or less Power.",
              [{"op": "steal_unit", "target": "chosen", "conditions": [cmp({"stat": "power", "of": "chosen"}, "<=", 4)]}],
              "enemy_unit"), "crown", 295),
])
champion("tansy", "Tansy Gallowglass", "Quickfingers", "Gallowmere",
         "Every lock in Gallowmere has met Tansy at least once. She returns about half of what she takes, "
         "always to someone poorer than the owner, and always with a thank-you note.", {"adventures_won": 1},
         art(unit("tansy", "Tansy Gallowglass", 2, 2, 2,
                  "Elusive. Pickpocket. When you steal a card, reduce its cost by 1. Level up: you've stolen 5 cards.",
                  kw=["elusive", "pickpocket"],
                  abilities=[ab("you_steal", [CHEAPER_STOLEN], conditions=STOLE_A_CARD)],
                  champion=True, level_up={"counter": "cards_stolen", "at_least": 5, "into": "base:tansy_2"}), "eye", 290),
         art(unit("tansy_2", "Tansy, Queen of Thieves", 2, 3, 3,
                  "Elusive. Pickpocket. When you steal a card, reduce its cost by 1 and grant me +1|+0. Round Start: Filch 1 from the enemy hand.",
                  kw=["elusive", "pickpocket"],
                  abilities=[ab("you_steal", [CHEAPER_STOLEN, perm("self", 1, 0)], conditions=STOLE_A_CARD),
                             ab("round_start", [filch("hand")])],
                  champion=True, token=True), "eye", 290),
         {"base:tansy": 2, "base:light_fingers": 3, "base:cutpurse": 3, "base:rooftop_lookout": 3, "base:alley_fence": 3,
          "base:sleight_of_hand": 2, "base:grand_heist": 1, "base:moth": 3, "base:skirmisher": 2, "base:bolt": 2, "base:ranger": 1},
         relic("relic_gallows_lockpick", "Gallows Lockpick", "epic", "steal",
               "Tansy only. Game Start: Filch 1 from the top of the enemy deck. When you steal a card, heal your Nexus 1.",
               [ab("game_start", [filch("deck")]), ab("you_steal", [{"op": "heal", "target": "own_nexus", "amount": 1}], conditions=STOLE_A_CARD)]),
         [power("star_tansy_1", "Sticky Fingers I", "Game Start: Filch 1 from the top of the enemy deck.", [ab("game_start", [filch("deck")])]),
          power("star_tansy_3", "Sticky Fingers III", "Game Start: Filch 2 from the top of the enemy deck.", [ab("game_start", [filch("deck", 2)])]),
          power("star_tansy_6", "Nothing Is Safe", "Round Start: Filch 1 from the enemy hand. When you steal a card, reduce its cost by 1.",
                [ab("round_start", [filch("hand")]), ab("you_steal", [CHEAPER_STOLEN], conditions=STOLE_A_CARD)])],
         "base:sleight_of_hand", ("base:item_swift_greaves", "Swift Greaves"), "base:grand_heist", "base:power_deep_roots",
         ["base:cutpurse", "base:light_fingers"],
         ("base:alley_fence", "base:item_padded_vest", "Your Alley Fences start with Padded Vest"))

# ---------- Seren Vael (Veilspire): the blade-caller ----------
CARDS.extend([
    art(spell("glinting_cut", "Glinting Cut", 2, "fast", "Volley 2. The blades have +1|+0.", [volley(2, 1)]), "blade", 200),
    art(spell("storm_of_edges", "Storm of Edges", 5, "slow", "Volley 4. The blades have +2|+0.", [volley(4, 2)]), "blade", 205),
    art(unit("blade_initiate", "Blade Initiate", 1, 1, 2, "Oathbound.", kw=["oathbound"]), "blade", 210),
    art(unit("edge_warden", "Edge Warden", 3, 3, 3, "Oathbound. Tough.", kw=["oathbound", "tough"]), "banner", 205),
    art(unit("echo_duelist", "Echo Duelist", 4, 3, 4, "When I attack, Volley 1.", abilities=[ab("on_attack", [volley(1)])]), "blade", 195),
    art(unit("veil_squire", "Veil Squire", 2, 2, 2, "When summoned: Create a Glinting Cut in hand if you have a champion.",
             abilities=[ab("on_summon", [create("base:glinting_cut")], conditions=[{"type": "champion_on_board"}])]), "banner", 215),
])
champion("seren", "Seren Vael", "Thousand Edges", "Veilspire",
         "Seren learned the sword from a teacher who had none, only reflections in a frozen lake. "
         "Now every swing she makes leaves its own light behind, still cutting.", {"adventures_won": 2},
         art(unit("seren", "Seren Vael", 3, 3, 3,
                  "When I attack, Volley 2. Level up: 6 Spectral Blades have been called.",
                  abilities=[ab("on_attack", [volley(2)])],
                  champion=True, level_up={"counter": "volley_units", "at_least": 6, "into": "base:seren_2"}), "blade", 200),
         art(unit("seren_2", "Seren, Edge of the Veil", 3, 5, 5,
                  "Quick Attack. When I attack, Volley 3. The blades have +1|+0.",
                  kw=["quick_attack"], abilities=[ab("on_attack", [volley(3, 1)])],
                  champion=True, token=True), "blade", 200),
         {"base:seren": 2, "base:glinting_cut": 3, "base:storm_of_edges": 1, "base:blade_initiate": 3, "base:edge_warden": 3,
          "base:echo_duelist": 2, "base:veil_squire": 3, "base:skirmisher": 2, "base:duelist": 2, "base:shieldbearer": 2, "base:riposte": 2},
         relic("relic_mirrorsteel_sheath", "Mirrorsteel Sheath", "epic", "volley",
               "Seren only. When your champion attacks, Volley 1.",
               [ab("ally_attacks", [volley(1)], conditions=CHAMP_ATTACKS)]),
         [power("star_seren_1", "Gleaming Draw I", "Game Start: Create a Glinting Cut in hand.", [ab("game_start", [create("base:glinting_cut")])]),
          power("star_seren_3", "Gleaming Draw III", "Game Start: Create a Glinting Cut in hand. The first time you attack each round, Volley 1.",
                [ab("game_start", [create("base:glinting_cut")]), ab("ally_attacks", [volley(1)], restriction={"per_round": 1})]),
          power("star_seren_6", "Ten Thousand Edges", "The first time you attack each round, Volley 2 with +1|+0.",
                [ab("ally_attacks", [volley(2, 1)], restriction={"per_round": 1})])],
         "base:echo_duelist", ("base:item_swift_greaves", "Swift Greaves"), "base:storm_of_edges", "base:power_deep_roots",
         ["base:blade_initiate", "base:glinting_cut"],
         ("base:edge_warden", "base:item_whetstone", "Your Edge Wardens start with Whetstone"))

# ---------- Brannoc Emberjaw (Cinderforge): Ember and Sunder ----------
CARDS.extend([
    art(spell("stoke", "Stoke", 1, "burst", "Grant an ally 2 Ember.", [stacks("chosen", "ember", 2)], "ally_unit"), "flame", 20),
    art(unit("bellows_hand", "Bellows Hand", 1, 1, 2, "Round Start: Grant your strongest ally 1 Ember.",
             abilities=[ab("round_start", [stacks("strongest_ally", "ember", 1)])]), "anvil", 25),
    art(unit("slagbreaker", "Slagbreaker", 3, 2, 4, "Sunder 1. Ember 1.", kw=["sunder", "ember"]), "anvil", 15),
    art(spell("let_it_roar", "Let It Roar", 2, "fast", "Your allies spend all their Ember. Deal that much to the enemy Nexus.",
              [{"op": "spend_stacks", "target": "all_allies", "keyword": "ember",
                "effects": [{"op": "damage", "target": "enemy_nexus", "amount": {"spent": True}}]}]), "flame", 10),
    art(spell("anvil_oath", "Anvil Oath", 2, "burst", "Grant an ally 1 Sunder and +1|+1.",
              [stacks("chosen", "sunder", 1), perm("chosen", 1, 1)], "ally_unit"), "anvil", 30),
    art(unit("cinder_ram", "Cinder Ram", 5, 4, 5, "Overwhelm. Sunder 2.", kw=["overwhelm", "sunder"], stacks={"sunder": 2}), "horns", 18),
])
champion("brannoc", "Brannoc Emberjaw", "Forge-Breaker", "Cinderforge",
         "Brannoc's jaw was broken by a falling ingot and reset by the smith who dropped it. He kept the scar, the smith, "
         "and the habit of hitting things until they agree with him.", {"adventures_won": 2},
         art(unit("brannoc", "Brannoc Emberjaw", 4, 3, 5,
                  "Ember 1. Round Start: Grant me 2 Ember. Level up: your allies have gained 8 stacks of keywords.",
                  kw=["ember"], abilities=[ab("round_start", [stacks("self", "ember", 2)])],
                  champion=True, level_up={"counter": "stacks_added", "at_least": 8, "into": "base:brannoc_2"}), "anvil", 20),
         art(unit("brannoc_2", "Brannoc, the Living Furnace", 4, 5, 6,
                  "Overwhelm. Sunder 2. Round Start: Grant me 2 Ember and your other allies 1 Ember.",
                  kw=["overwhelm", "sunder"], stacks={"sunder": 2},
                  abilities=[ab("round_start", [stacks("self", "ember", 2), stacks("other_allies", "ember", 1)])],
                  champion=True, token=True), "anvil", 20),
         {"base:brannoc": 2, "base:stoke": 3, "base:bellows_hand": 3, "base:slagbreaker": 3, "base:let_it_roar": 2,
          "base:anvil_oath": 3, "base:cinder_ram": 2, "base:brute": 3, "base:smith": 2, "base:shieldbearer": 2},
         relic("relic_coalheart_locket", "Coal-Heart Locket", "epic", "ember",
               "Brannoc only. Round Start: Grant your champions 1 Ember and 1 Sunder.",
               [ab("round_start", [stacks("ally_champions", "ember", 1), stacks("ally_champions", "sunder", 1)])]),
         [power("star_brannoc_1", "Banked Fire I", "Round Start: Grant your strongest ally 1 Ember.", [ab("round_start", [stacks("strongest_ally", "ember", 1)])]),
          power("star_brannoc_3", "Banked Fire III", "Round Start: Grant your strongest ally 2 Ember.", [ab("round_start", [stacks("strongest_ally", "ember", 2)])]),
          power("star_brannoc_6", "Heart of the Forge", "Round Start: Grant all allies 1 Ember and your strongest ally 1 Sunder.",
                [ab("round_start", [stacks("all_allies", "ember", 1), stacks("strongest_ally", "sunder", 1)])])],
         "base:let_it_roar", ("base:item_ward_charm", "Ward Charm"), "base:cinder_ram", "base:power_deep_roots",
         ["base:bellows_hand", "base:stoke"],
         ("base:slagbreaker", "base:item_whetstone", "Your Slagbreakers start with Whetstone"))

# ---------- Oriel Mossveil (Thornhollow): Bloom, Wither, Cleanse ----------
CARDS.extend([
    art(unit("seedling_sprite", "Seedling Sprite", 2, 1, 1, "Bloom 1.", kw=["bloom"]), "spiral", 100),
    art(spell("rot_whisper", "Rot Whisper", 3, "fast", "Give an enemy 2 Wither.", [stacks("chosen", "wither", 2)], "enemy_unit"), "skull", 80),
    art(spell("verdant_rite", "Verdant Rite", 4, "slow", "Grant all allies 1 Bloom.", [stacks("all_allies", "bloom", 1)]), "spiral", 110),
    art(unit("blight_tender", "Blight Tender", 3, 2, 4, "When summoned: Give the strongest enemy 1 Wither.",
             abilities=[ab("on_summon", [stacks("strongest_enemy", "wither", 1)])]), "skull", 90),
    art(spell("spring_cleansing", "Spring Cleansing", 1, "burst", "Cleanse an ally and grant it 1 Bloom.",
              [{"op": "cleanse", "target": "chosen"}, stacks("chosen", "bloom", 1)], "ally_unit"), "sun", 105),
    art(unit("heartwood_giant", "Heartwood Giant", 6, 4, 6, "Tough. Bloom 1.", kw=["tough", "bloom"]), "horns", 100),
])
champion("oriel", "Oriel Mossveil", "Grove Witch", "Thornhollow",
         "Oriel keeps a garden at the edge of the Thornhollow where things grow in both directions: "
         "what she loves comes back stronger each spring, and what she doesn't, doesn't come back.", {"adventures_won": 3},
         art(unit("oriel", "Oriel Mossveil", 3, 1, 3,
                  "When summoned: Give the strongest enemy 1 Wither. Round Start: Grant your weakest ally 1 Bloom. Level up: your allies have gained 8 stacks of keywords.",
                  abilities=[ab("on_summon", [stacks("strongest_enemy", "wither", 1)]), ab("round_start", [stacks("weakest_ally", "bloom", 1)])],
                  champion=True, level_up={"counter": "stacks_added", "at_least": 8, "into": "base:oriel_2"}), "spiral", 100),
         art(unit("oriel_2", "Oriel, the Turning Season", 3, 3, 6,
                  "Regeneration. Round Start: Grant your weakest ally 2 Bloom and give the strongest enemy 2 Wither.",
                  kw=["regeneration"],
                  abilities=[ab("round_start", [stacks("weakest_ally", "bloom", 2), stacks("strongest_enemy", "wither", 2)])],
                  champion=True, token=True), "spiral", 100),
         {"base:oriel": 2, "base:seedling_sprite": 3, "base:rot_whisper": 3, "base:verdant_rite": 2, "base:blight_tender": 3,
          "base:spring_cleansing": 2, "base:heartwood_giant": 2, "base:shieldbearer": 3, "base:troll": 3, "base:ranger": 2},
         relic("relic_first_acorn", "Acorn of the First Grove", "epic", "bloom",
               "Oriel only. Game Start: Create a Seedling Sprite in hand. Round Start: Cleanse your allies.",
               [ab("game_start", [create("base:seedling_sprite")]), ab("round_start", [{"op": "cleanse", "target": "all_allies"}])]),
         [power("star_oriel_1", "Green Thumb I", "Game Start: Create a Seedling Sprite in hand.", [ab("game_start", [create("base:seedling_sprite")])]),
          power("star_oriel_3", "Green Thumb III", "Game Start: Create a Seedling Sprite in hand. Round Start: Grant your weakest ally 1 Bloom.",
                [ab("game_start", [create("base:seedling_sprite")]), ab("round_start", [stacks("weakest_ally", "bloom", 1)])]),
          power("star_oriel_6", "Both Directions", "Round Start: Grant all allies 1 Bloom and give all enemies 1 Wither.",
                [ab("round_start", [stacks("all_allies", "bloom", 1), stacks("all_enemies", "wither", 1)])])],
         "base:blight_tender", ("base:item_padded_vest", "Padded Vest"), "base:heartwood_giant", "base:power_deep_roots",
         ["base:seedling_sprite", "base:rot_whisper"],
         ("base:seedling_sprite", "base:item_padded_vest", "Your Seedling Sprites start with Padded Vest"))

# ---------- universal relics, one or two per playstyle ----------
UNIVERSAL_RELICS.extend([
    relic("relic_thiefs_glove", "Thief's Glove", "rare", "steal", "When you steal a card, reduce its cost by 1.",
          [ab("you_steal", [CHEAPER_STOLEN], conditions=STOLE_A_CARD)]),
    relic("relic_borrowed_purse", "Borrowed Purse", "common", "steal", "Game Start: Filch 1 from the top of the enemy deck.",
          [ab("game_start", [filch("deck")])]),
    relic("relic_phantom_quiver", "Phantom Quiver", "rare", "volley", "Game Start: Create a Glinting Cut in hand.",
          [ab("game_start", [create("base:glinting_cut")])]),
    relic("relic_oathstone_ring", "Oathstone Ring", "common", "oathbound", "The first time your champion attacks each round, grant your allies +1|+0 this round.",
          [ab("ally_attacks", [temp("all_allies", 1, 0)], conditions=CHAMP_ATTACKS, restriction={"per_round": 1})]),
    relic("relic_banked_coals", "Banked Coals", "common", "ember", "Round Start: Grant your strongest ally 1 Ember.",
          [ab("round_start", [stacks("strongest_ally", "ember", 1)])]),
    relic("relic_splitting_maul", "Splitting Maul", "rare", "sunder", "The first ally you summon each battle gets 1 Sunder.",
          [ab("ally_summoned", [stacks("event_unit", "sunder", 1)], restriction={"per_game": 1})]),
    relic("relic_gardeners_shears", "Gardener's Shears", "common", "bloom", "Round Start: Grant your weakest ally 1 Bloom.",
          [ab("round_start", [stacks("weakest_ally", "bloom", 1)])]),
    relic("relic_rotting_censer", "Rotting Censer", "rare", "wither", "Round Start: Give the strongest enemy 1 Wither.",
          [ab("round_start", [stacks("strongest_enemy", "wither", 1)])]),
])
RELICS.extend(UNIVERSAL_RELICS)

# Champions go in the Expansion 1 pack (Thomas capped the base game at 40 champions, 2026-12-04); their keyword
# cards and the universal relics stay in base so every champion can use them.
PACK = "expansion1"
PACK_DIR = "content/packs/" + PACK + "/"
CHAMP_CARD_IDS = {c["id"] for c in CARDS if c.get("champion")}
MOVED = CHAMP_CARD_IDS | {r["id"] for r in RELICS if r.get("champion")} | {p["id"] for p in POWERS} | \
    {d["id"] for d in DECKS} | {c["id"] for c in CHAMPS} | {c["id"] for c in CONSTS}
BASE_CARDS = [c for c in CARDS if c["id"] not in CHAMP_CARD_IDS]
PACK_CARDS = [c for c in CARDS if c["id"] in CHAMP_CARD_IDS]
NEW_POOL_CARDS = [c["id"] for c in BASE_CARDS if not c.get("token")]
MANIFEST = {"id": PACK, "name": "Expansion 1", "version": "1", "author": "Path of Champions",
            "description": "New champions beyond the base roster of 40, built around the newer keywords and playstyles.",
            "dependencies": ["base"]}


def to_pack(entries):
    """Moves the champion package's own ids from base: to expansion1:, references included."""
    text = json.dumps(entries, ensure_ascii=False)
    for old in sorted(MOVED, key=len, reverse=True):
        text = text.replace('"%s"' % old, '"%s:%s"' % (PACK, old.split(":", 1)[1]))
    return json.loads(text)


# ---------- write ----------
def write_fragment(folder, kind, entries):
    os.makedirs(folder + kind, exist_ok=True)
    path = folder + kind + "/" + FRAGMENT
    json.dump({"schema_version": 1, kind: entries}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    write_fragment(B, "cards", BASE_CARDS)
    write_fragment(B, "relics", UNIVERSAL_RELICS)
    os.makedirs(PACK_DIR, exist_ok=True)
    if not os.path.exists(PACK_DIR + "pack.json"):
        json.dump(MANIFEST, open(PACK_DIR + "pack.json", "w"), indent=2)
        open(PACK_DIR + "pack.json", "a").write("\n")
    write_fragment(PACK_DIR, "cards", to_pack(PACK_CARDS))
    write_fragment(PACK_DIR, "powers", to_pack(POWERS))
    write_fragment(PACK_DIR, "relics", to_pack([r for r in RELICS if r.get("champion")]))
    write_fragment(PACK_DIR, "decks", to_pack(DECKS))
    write_fragment(PACK_DIR, "champions", to_pack(CHAMPS))
    write_fragment(PACK_DIR, "constellations", to_pack(CONSTS))
    # Base adventures take any champion (any_champion), so only the card and relic pools change.
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
        rpool = a["pools"].setdefault("relics", [])
        for r in UNIVERSAL_RELICS:
            if r["id"] not in rpool:
                rpool.append(r["id"])
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
