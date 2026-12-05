#!/usr/bin/env python3
"""Builds the art list: every card, champion form, relic, power and adventure the game draws, with the file name
the game looks for, a size to generate at, and a ready-to-paste prompt in one shared painted style.

    python3 tools/art/make_art_list.py [out_dir]      (default: art_list/ beside this script)

Writes art_list.csv (opens in Excel or Google Sheets) and art_list.md. Pack entries that already ship with an
image are skipped. Prompts describe this game's own original characters only: no game, studio, artist or
franchise names. Champion looks are written by hand below; everything else is built from the card's data.
"""
import csv
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

STYLE = ("rich painted dark fantasy illustration, digital oil painting, dramatic rim lighting, deep shadows, "
         "glowing magical accents, detailed brushwork, cinematic composition, high detail, no text")
NEGATIVE = ("text, letters, words, numbers, watermark, signature, logo, card frame, border, user interface, "
            "blurry, low resolution, jpeg artifacts, deformed hands, extra fingers, extra limbs, duplicate, cropped head")

# The anime-styled set (Hikari Academy in the Worlds Beyond pack) keeps the same lighting words with an anime finish.
ANIME_STYLE = ("anime illustration in a polished painterly style, crisp clean line art, cel shading with soft painted gradients, "
               "expressive anime faces, richly painted detailed background, dramatic rim lighting, deep shadows, "
               "glowing magical accents, cinematic composition, high detail, no text")

# Generate at a size the image models handle well; the game crops to fit, so any size works.
SIZES = {"cards": "896x1152", "relics": "1024x1024", "powers": "1024x1024", "items": "1024x1024", "adventures": "1152x896"}
SHOWN = {"cards": "card art (cropped to the card's art window, top part matters most)",
         "relics": "relic face (round window)", "powers": "power face (round window)", "items": "item icon (small square)",
         "adventures": "adventure tile and banner"}

# Hand-written looks for the base champions: who they are, what they wear, the light around them.
# Original characters; keep them clearly their own (no resemblance to any existing franchise character).
# Ascended forms whose first pictures hid the face (the OpenAI run, 2026-12-04).
FACE_CLEAR = {"base:champ_grask"}

# Branching level-up forms (level_paths): each path's form gets its own look instead of the champion's usual one.
FORM_LOOKS = {
    "base:kael_warlord": "a battle-scarred bald pit warlord with tribal paint in a heavy bronze-studded leather harness, a tattered "
                         "orange war banner on his back, one curved knife raised to command a line of fighters behind him, sand arena "
                         "under torchlight",
    "base:corvin_ferryman": "a gaunt hooded ferryman in a tattered green coat poling a long black boat across a still teal river of mist, "
                            "a lantern on the prow, small pale wisps following in the boat's wake, one single scene",
    "base:rhoswen_dawn": "a weathered woman warden in gold-trimmed plate and a hooded cloak standing alone on a rebuilt stone wall at "
                         "sunrise, holding high a lantern that blazes like a small sun, warm golden light over the battlements, one single scene",
    "base:rhoswen_saint": "a serene woman saint in pale blue robes over chainmail, a lantern floating above her open hands, translucent "
                          "shields of blue light around kneeling allies on a rainy stone wall, soft rain glowing",
}

# Final forms from the second level-ups (tools/level3_forms.py): a scene for the champion's usual look ("look"),
# or a complete look of its own for path forms and pack champions ("form_look").
FINAL_LOOKS = {}
try:
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from level3_forms import DESIGNS as _FINAL_DESIGNS
    for _d in _FINAL_DESIGNS:
        if _d.get("form_look"):
            FORM_LOOKS[_d["id"]] = _d["form_look"]
        elif _d.get("look"):
            FINAL_LOOKS[_d["id"]] = _d["look"]
except ImportError:
    pass
# Final forms made by later batches (their own scripts, not level3_forms.py).
FINAL_LOOKS.update({
    "expansion1:gilda_3": "standing before a towering armoury wall where every blade and breastplate glows legendary gold, outfitting a whole "
                          "army that marches past her stall, a grindstone throwing a fountain of golden sparks",
    "expansion1:peregrine_3": "floating calmly in the fen night inside a vast spiral of glowing charms and threads, every charm blazing gold and violet, "
                              "fate threads running from her needle to distant figures",
    "expansion1:agathe_3": "standing on a stilt walkway above a night marsh holding a huge blazing lantern aloft, a long procession of soldiers, "
                           "wisps and stray creatures crossing the water toward her light",
    "expansion1:tessaly_3": "standing on the prow of a ship in a storm as glowing ropes knot themselves around the waves, binding the sea "
                            "into a calm path ahead",
    "expansion1:sabine_3": "seated on a starlit throne in a vast masked ballroom where every dancer wears her face, one mask in her hand "
                           "glowing silver",
    "expansion1:wenna_3": "riding the neck of a vast pale ice wyrm as it rises roaring out of a glacier, gold coins and gems spilling from her "
                          "satchel, snow exploding around them",
    "expansion1:corisande_3": "standing calmly on a hilltop over a battle map made real, every enemy column moving exactly where her pointer "
                              "already rests, a ring of faint arrows showing the moves she predicted",
    "expansion1:dorrit_3": "in the centre of a vast hall of mirrors where every pane holds a different reflected warrior stepping out of the glass, "
                           "shards of light circling her like a halo",
    "expansion1:kesh_3": "standing atop a great war drum in the centre of a roaring fighting pit, both mallets raised, the whole crowd and every "
                         "fighter below moving in one rhythm, dust shaking off the stone walls",
    "expansion1:almer_3": "standing at the centre of a vast turning wheel of four seasons in a forest clearing, spring blossom, summer sun, "
                          "autumn leaves and winter snow each filling a quarter of the sky around him, his almanac open and glowing",
})

# Cards whose name alone reads badly as a picture prompt (made-up creature names).
CARD_LOOKS = {
    "expansion1:warband_drummer": "a muscular warband drummer pounding a big hide drum at the edge of a dusty fighting pit, warriors charging past",
    "expansion1:hammer_the_skins": "two heavy mallets slamming down on a war drum, a shockwave of dust bursting outward and knocking a soldier back",
    "expansion1:change_of_tempo": "a drummer spinning a mallet between his fingers mid-beat, motion trails of light looping around the drum",
    "expansion1:pit_brawler": "a scarred bare-knuckle brawler in a red sash roaring in a sand fighting pit as the crowd cheers above",
    "expansion1:crowds_roar": "a packed stone arena crowd on its feet roaring and stamping, fighters below raising their weapons",
    "expansion1:wheel_sprout": "a small green sprout creature with a leaf hat and twig arms hopping out of fresh soil",
    "expansion1:midsummer_reveller": "a sun-tanned reveller in a flower crown swinging a scythe in a blazing golden midsummer field",
    "expansion1:hoarfrost_shepherd": "an old shepherd in a frost-covered fleece cloak leading pale sheep through a frozen meadow, breath misting",
    "expansion1:turn_of_the_year": "an old hand turning a page of a great illustrated almanac as the forest outside shifts from summer to autumn",
    "expansion1:spring_sower": "a young farmer scattering glowing seeds across a spring field, tiny sprouts popping up where they land",
    "expansion1:harvest_feast": "a long wooden harvest table piled with pumpkins, bread and apples under autumn trees, villagers gathering",
    "expansion1:netmender": "an old fisherwoman mending a big net on a dock, quick fingers tying knots, gulls overhead",
    "expansion1:sheepshank_snare": "a rope snare snapping tight around an enemy soldier's ankle on a wet beach, frost creeping up the rope",
    "expansion1:anchor_line": "a huge sailor hauling a ship's anchor on a thick knotted rope over his shoulder, waves crashing",
    "expansion1:bowline_drill": "two sailors racing to tie a bowline knot on a ship's deck while their captain times them",
    "expansion1:fishers_gamble": "a fisherman hauling up a net that glitters with fish and lost coins, a storm rolling in",
    "expansion1:deckhand_twins": "two young deckhands, a brother and sister, swinging on ropes across a ship's rigging together",
    "expansion1:courtier_of_smoke": "a slim masked courtier in grey silks dissolving at the edges into drifting smoke in a candlelit hall",
    "expansion1:veiled_duelist": "a duellist in a silver half-mask and dark coat saluting with a rapier, two identical duellists behind",
    "expansion1:gilded_mask": "an ornate gilded masquerade mask on a velvet cushion, its eyes glowing faintly with starlight",
    "expansion1:mask_maker": "a small old craftsman painting a porcelain mask at a cluttered workbench full of masks",
    "expansion1:curtain_call": "a theatre curtain falling as porcelain masks shatter mid-air over a bowing troupe",
    "expansion1:tiptoe_courier": "a small cloaked messenger tiptoeing across a snowfield past a huge sleeping ice wyrm's closed eye",
    "expansion1:snowfield_decoy": "a straw-and-fur decoy soldier standing in deep snow, a real scout slipping away behind it",
    "expansion1:avalanche_horn": "a soldier blowing a huge curled horn on a mountain ridge, a wall of snow breaking loose below",
    "expansion1:quiet_theft": "a gloved hand lifting a gold goblet off a pile of frosted treasure without a sound, an icy claw nearby",
    "expansion1:rime_prowler": "a lean white snow lynx with frost on its whiskers creeping silently along an icy ledge",
    "expansion1:wyrm_bell": "an old bronze bell hanging over a frozen chasm, frost-covered, a faint glow from the depths below",
    "expansion1:hoard_sentinel": "an armoured guard in white fur standing watch over a frozen treasure hoard in an ice cave",
    "expansion1:feint_captain": "a smirking armoured captain pretending to retreat while her soldiers wait in ambush behind a ridge",
    "expansion1:read_the_field": "a commander leaning over a war table map with carved pieces, studying the enemy's markers by lamplight",
    "expansion1:bait_banner": "a lone war banner planted in an open field as bait, hidden pikemen lying in the tall grass around it",
    "expansion1:called_shot": "an archer pointing at a distant target before loosing an arrow, the arrow already halfway there",
    "expansion1:pike_sergeant": "a stern veteran sergeant with a long pike, grey moustache and dented helmet, drilling recruits",
    "base:call_attack": "a carved war-table token shaped like a charging rider, glowing red on a dark map",
    "base:call_spell": "a carved war-table token shaped like a swirling rune, glowing violet on a dark map",
    "base:call_unit": "a carved war-table token shaped like a standing soldier, glowing amber on a dark map",
    "base:call_quiet": "a carved war-table token shaped like a closed eye, glowing pale blue on a dark map",
    "expansion1:bog_mite": "a tiny round marsh beetle with a faintly glowing back, wandering across a mossy log toward a distant lantern",
    "expansion1:fen_wisp": "a small pale-green will-o-wisp spirit with a wispy tail drifting over dark fen water at night",
    "expansion1:bog_gift": "a wicker basket of glowing marsh beetles left on the doorstep of an enemy camp at dusk",
    "expansion1:wisp_procession": "a winding line of pale will-o-wisps drifting across a misty marsh path between two camps",
    "expansion1:whispered_promise": "a hooded marsh witch whispering into the ear of an armoured enemy soldier who glances back at his own camp",
    "expansion1:glass_gaze": "a soldier staring into a tall standing mirror as his reflection steps out the other side onto a battlefield",
    "expansion1:shatterpoint": "a tall mirror on a battlefield exploding into a burst of glittering shards, a reflected warrior breaking apart",
    "expansion1:hall_of_mirrors": "a long glass gallery on a windswept salt coast lined with tall silver mirrors reflecting armed figures",
    "base:reflection": "a pale translucent glass copy of a soldier standing on a battlefield, cracks running through its mirrored surface",
    "base:call_out": "a soldier pointing his sword across a muddy field straight at an enemy knight, both glaring, everyone else stepping back",
    "base:blood_feud": "two old family banners burning side by side over a skirmish in a marsh village, red light on clashing swords",
    "base:lay_eggs": "a cluster of glistening amber eggs laid in the hollow of a warrior's shield, faint shapes moving inside",
    "base:hatching_swarm": "dozens of small green-shelled hatchlings bursting out of amber eggs in a misty fen, skittering toward the viewer",
    "base:banner_of_oaths": "an old oak-leaf banner being handed from a white-bearded knight to a kneeling young squire in a sunlit chapel",
    "base:oath_renewed": "a line of knights raising their swords together under a great oak, golden light falling through the leaves onto them",
    "base:muster_horn": "a soldier blowing a long brass horn from a keep tower at dawn, townsfolk grabbing spears and running to the gate",
    "base:call_to_colours": "a great courtyard filling with soldiers forming ranks under blue-grey banners, a marshal on the steps raising her baton",
    "base:heralds_summons": "a mounted herald raising a long brass trumpet before a castle gate at dawn, banners streaming, a hero's silhouette appearing in the light",
    "base:fading_double": "a dancer in silver mid-spin, a translucent pale copy of her peeling away from her body, moonlit courtyard",
    "base:briar_coat": "a warrior's cloak woven of living thorny briars wrapping around his shoulders, small red berries, dark forest",
    "base:bookwyrm": "full-body character illustration of a long scaled dragon coiled around towering shelves of old books in a candlelit library, spectacles on its snout",
    "base:pocket_sage": "full-body character illustration of a tiny old scholar with bulging coat pockets stuffed with scrolls and cards, perched on a stack of books",
    "base:saga_singer": "full-body character illustration of a young bard with a small harp singing beside a campfire, ghostly heroes rising in the smoke",
    "base:last_standard": "full-body character illustration of a battered knight holding a torn banner upright on a battlefield at dusk, fallen comrades around",
    "base:starlit_witness": "full-body character illustration of a robed young pilgrim gazing up at a falling star, starlight gathering in her open hands",
    "base:dawn_choir": "a choir of white-robed singers on a mountain temple terrace at sunrise, golden light pouring around them",
    "base:hope_torchbearer": "full-body character illustration of a young villager raising a burning torch high in a dark street, faces turning toward the light",
    "base:volley_blade": "a single floating sword made of pale blue light, translucent and glowing, slashing through the night air, motion trail",
    "base:broodling": "full-body character illustration of a small green-shelled hatchling creature with too many legs, just cracked out of a leathery egg in a damp burrow",
    "base:light_fingers": "close-up of a gloved hand lifting a card from the top of a stack on a candlelit tavern table, the other player looking away",
    "base:let_it_roar": "a burly smith opening a huge furnace door, a wave of fire and sparks roaring out across a dark forge",
    "base:rot_whisper": "a hooded witch's lips close to a withering armoured warrior's ear, grey-green spores drifting from her breath, his armour rusting",
    "base:spring_cleansing": "a figure kneeling in a forest spring at dawn, clear water washing grey rot from their arms, new shoots sprouting",
    "base:glinting_cut": "two pale blue blades of light slicing through the air in an arc, sparks of light where they cut, dark battlefield",
    "base:storm_of_edges": "a whirlwind of dozens of glowing spectral swords descending on a battlefield from a stormy sky",

    "base:meteor_shower": "spell illustration of a shower of glowing blue falling stars streaking across a deep twilight sky "
                          "above a quiet mountain valley, trails of starlight",
    "base:thistling": "full-body character illustration of a small round moor creature covered in thistle burrs and soft down, "
                      "bright black eyes and tiny paws, peeking out of a burrow in the heather",
    "base:burrow_scout": "full-body character illustration of a small round moor creature covered in thistle burrs, wearing a tiny "
                         "leaf cloak, standing alert on a hedge bank as a lookout",
    "base:beacon_spire": "wide environment painting of a tall dry-stone beacon tower on a moorland ridge, a signal fire blazing at its top",
    "base:burrow_warren": "wide environment painting of a grassy hillside riddled with round burrow entrances under hedgerow roots, "
                          "small glowing eyes in the dark holes",
    "base:thicket_elder": "full-body character illustration of an old hedge-warden with a beard of moss and twigs, leaning on a "
                          "blackthorn staff, small burr-covered moor creatures gathered at his feet",
    "base:cinder_hound": "full-body character illustration of a lean hound made of cooling charcoal with glowing orange cracks, "
                         "sparks trailing from its jaws",
    "base:scaffold_crew": "full-body character illustration of three sturdy masons on wooden scaffolding hauling a carved stone block with ropes",
    "base:waymarker_stone": "wide environment painting of a single carved waymarker stone on a misty moorland path, "
                            "a faint amber rune pointing the way",
    "base:cairn_echo": "full-body character illustration of a translucent pale-blue ghostly soldier in old scale armour holding a spear, "
                       "stepping out of a stone cairn in a snowy mountain pass at night",
    "base:watchfire_cairn": "wide environment painting of a tall stone cairn in a narrow mountain pass with a watchfire burning on top, snow falling",
    "base:matins_novice": "full-body character illustration of a young novice in a pale blue monastic robe holding a small hand bell, "
                          "standing on cliffside stone steps at sunrise",
    "base:bellrope_acolyte": "full-body character illustration of a strong acolyte in a blue robe hauling on a thick bell rope inside a stone belfry, "
                             "morning light through the arches",
    "base:sunrise_vigil": "full-body character illustration of an armoured monastery guardian with a tall halberd standing watch on a sea-cliff "
                          "wall as the sun rises behind, a small novice beside them",
    "base:shellback_hermit": "full-body character illustration of an old hermit with a long white beard and a walking staff, sitting cross-legged "
                             "on the mossy shell of a giant tortoise among small stone huts",
    "base:stonebloom": "wide environment painting of giant stone flowers opening on a windswept steppe, glowing blue light at their centres",
    "base:greyward_pilgrim": "full-body character illustration of a hooded grey pilgrim with ash-dusted robes carrying a dim lantern across a dark river ferry",
    "base:duskmarrow_collector": "full-body character illustration of a gaunt toll collector in a long charcoal coat holding a brass ledger and a chain of old coins, "
                                 "lit by a pale green lamp",
    "base:fog_lamb": "full-body character illustration of an eerie woolly lamb made of drifting grey fog with glowing pale eyes, standing on a misty moor",
    "base:moor_hound": "full-body character illustration of a lean black hound with mist pouring from its jaws, leaping over heather on a night moor",
    "base:shepherds_crook": "a tall crooked shepherd's staff of dark wood wrapped in fog, a small iron lantern hanging from its hook",
    "base:keepsake_peddler": "full-body character illustration of a cheerful young peddler woman with a backpack overflowing with trinkets, lockets and keys",
    "base:heap_of_heirlooms": "full-body character illustration of a lumbering golem made of piled antique chests, clocks, candlesticks and picture frames",
    "base:magpie_fence": "full-body character illustration of a sly thin man in a patched velvet coat lined with stolen silver spoons, a magpie on his shoulder",
    "base:pattern_apprentice": "full-body character illustration of a young weaver girl holding glowing silver threads that float around her like ribbons",
    "base:tapestry_golem": "full-body character illustration of a tall figure stepping out of a woven tapestry, its body made of embroidered cloth and loose threads",
    "base:spring_warden": "full-body character illustration of a stout bath-house guard in a steam-damp linen tunic holding a round copper shield, hot springs behind",
    "base:bathhouse_orderly": "full-body character illustration of a cheerful young orderly carrying towels and a steaming copper kettle through a lantern-lit bath-house",
    "base:dockside_recruiter": "full-body character illustration of a loud dockhand with a rolled list and a brass bell, waving sailors aboard on a busy pier",
    "base:tide_pilot": "full-body character illustration of a sea pilot woman in an oilskin coat holding a long harpoon, standing on a ship's prow in spray",
    "base:salt_cache": "a small wooden crate of glittering sea salt on a wet pier, a faint blue glow rising from it",
    "base:tidecell_novice": "full-body character illustration of a young barefoot monk in a soaked brown habit holding a small hand bell, ankle-deep in sea water",
    "base:drowned_choir": "full-body character illustration of three pale drowned choristers singing under green water, seaweed drifting from their robes",
    "base:barnacled_abbot": "full-body character illustration of a huge old abbot crusted with barnacles and coral, rising from the sea floor holding a crozier",
    "base:rosalind_dirge": "full-body character illustration of a wiry travelling bard woman with auburn curls and a patched green-and-black coat, playing a "
                           "battered lute slowly with eyes closed, a funeral procession behind her, cool violet light",
    "base:rosalind_dirge_2": "full-body character illustration of a bard woman with auburn curls playing a lute at a candlelit wake, violet notes of light "
                             "drifting over the mourners like falling petals",
    "base:duet_busker": "full-body character illustration of a grinning street musician with a fiddle and a hat full of coins, dancing on a cobbled square",
    "base:storm_kite": "a big diamond-shaped kite of oiled canvas with a copper wire tail, flying in a thunderstorm above sea cliffs as lightning strikes it",
    "base:copper_rod": "a long copper lightning rod with a glass bulb at its tip, crackling with blue-white sparks",
    "base:lamp_warden": "full-body character illustration of a broad lighthouse guard in a storm cape holding a blazing glass lantern shield on a rain-lashed gallery",
    "expansion1:ilka": "full-body character illustration of a lean young woman archer with long fair hair in a single braid, light leather armour and a "
                       "recurve bow, wearing one jagged half of a silver crown, riding out of a fortress gate at dawn",
    "expansion1:ilka_2": "full-body character illustration of a young woman archer on horseback wearing a blazing jagged half crown, arrows of silver "
                         "light trailing behind her as she gallops from a fortress gate",
    "expansion1:bonecaster_apprentice": "full-body character illustration of a nervous young apprentice in a coin-scarf shaking carved knucklebones in a cup",
    "expansion1:high_roller": "full-body character illustration of a big grinning gambler in a gold-trimmed coat with a heap of coins under one arm",
    "expansion1:twinholt_shieldmaiden": "full-body character illustration of a sturdy young shieldmaiden in blue-steel scale armour behind a tall kite shield",
    "expansion1:hunt_sworn_ranger": "full-body character illustration of a hooded ranger slipping through tall grass with a short bow, a silver feather token",
    "expansion1:inkblade_duelist": "full-body character illustration of a scribe-duelist in ink-stained robes holding a slender rapier dripping black ink",
    "expansion1:ink_shade": "full-body character illustration of a small wispy shadow figure made of spilled black ink, glowing faint blue eyes",
    "expansion1:doorframe_golem": "full-body character illustration of a towering stone golem shaped like an ancient carved doorframe, sigils glowing on it",
    "expansion1:tithemarket_bailiff": "full-body character illustration of a stern night-market bailiff in a crimson tabard holding a ledger and an iron-tipped staff, lanterns behind",
    "expansion1:clay_apprentice": "full-body character illustration of a small child-sized clay figure with a half-smoothed blank face, holding a tiny potter's tool",
    "expansion1:unfired_golem": "full-body character illustration of a hulking grey clay golem with fingerprints and tool marks all over it, cracks glowing faintly",
    "expansion1:budding_sapling": "full-body character illustration of a tiny walking sapling creature with leaf ears and bark skin, a green bud on its head",
    "expansion1:rootstock_guard": "full-body character illustration of a stout guard whose armour is living bark, roots twisting around a round wooden shield",
    "expansion1:orchard_hound": "full-body character illustration of a lean hound with mossy fur and apple-blossom petals caught in its coat, bounding between fruit trees",
    "expansion1:hundred_branch_tree": "full-body character illustration of a giant walking tree with many different grafted branches, each bearing a different fruit",
    "expansion1:horn_bearer": "full-body character illustration of a young steppe rider blowing a curved bone war horn, a tattered red pennant on his back",
    "expansion1:steppe_outrider": "full-body character illustration of a light cavalry scout on a shaggy pony galloping across open grassland, a short spear lowered",
    "expansion1:second_wave_lancer": "full-body character illustration of an armoured lancer on a heavy warhorse charging through dust behind a first line of riders",
    "expansion1:tracker_hound": "full-body character illustration of a lean brindled tracking hound with its nose to the cobbles of a foggy harbour street",
    "expansion1:bounty_collector": "full-body character illustration of a broad bounty hunter in a long salt-stained coat with manacles and a sheaf of wanted posters",
    "expansion1:wind_up_sparrow": "full-body character illustration of a small clockwork sparrow of brass and copper with a wind-up key in its back, mid-flight",
    "expansion1:gearwork_tinkerer": "full-body character illustration of a goggled young tinkerer with a tool belt and a satchel of spare cogs, sparks from a tiny device",
    "base:barrowback_titan": "full-body character illustration of a colossal horned beast of earth and rock with grassy burial mounds on its back, "
                             "striding across a wide steppe as the ground cracks",
}

# Relics and powers whose name alone reads badly as a picture prompt (or names something else).
OBJECT_LOOKS = {
    "base:relic_duelists_tally": "a small leather-bound tally book with rows of knife-scratched marks on its cover, a red ribbon bookmark",
    "base:relic_brood_jar": "a stoppered glass jar holding amber eggs, a tiny hatchling pressing against the glass",
    "base:relic_order_charter": "a rolled parchment charter tied with an oak-leaf seal of green wax",
    "base:relic_recruiting_drum": "a small military drum with blue-grey rope tension cords and worn sticks resting on top",
    "expansion1:relic_feud_ledger": "an old ledger book with red family crests on its cover and a dagger stuck through the pages",
    "expansion1:relic_amber_clutch": "a clutch of glowing amber eggs nested in moss inside a carved wooden box",
    "expansion1:relic_oakheart_signet": "a heavy silver signet ring set with a carved oak-heart seal of dark wood",
    "expansion1:relic_marshals_baton": "a polished black marshal's baton with brass caps and a blue-grey tassel",
    "base:relic_grief_token": "a small black ribbon knotted around a dented silver coin, resting on a stone",
    "base:relic_saga_medallion": "a bronze medallion engraved with a crowned hero, glowing faintly gold at the rim, on a velvet cloth",
    "expansion1:relic_gallows_lockpick": "a set of slim silver lockpicks on a leather roll, one shaped like a tiny gallows, a gold coin beside them",
    "expansion1:relic_mirrorsteel_sheath": "an ornate sword sheath of polished mirror-bright steel, reflections of floating blades in its surface",
    "expansion1:relic_coalheart_locket": "a heavy iron locket with a glowing coal visible through its cracked lid, warm orange light",
    "expansion1:relic_first_acorn": "a large golden acorn with tiny green leaves sprouting from its cap, resting on moss",
    "base:relic_thiefs_glove": "a soft black leather glove with silver-tipped fingers, a stolen coin between two fingers",
    "base:relic_borrowed_purse": "a small velvet coin purse with a cut drawstring, coins spilling out",
    "base:relic_phantom_quiver": "an empty quiver from which pale blue spectral sword hilts rise like arrows",
    "base:relic_oathstone_ring": "a heavy silver ring set with a grey stone carved with a kneeling knight",
    "base:relic_banked_coals": "an iron brazier of banked glowing coals with a thin curl of smoke",
    "base:relic_splitting_maul": "a heavy two-handed splitting maul with a cracked stone head glowing with orange seams",
    "base:relic_gardeners_shears": "a pair of old bronze garden shears with ivy wound around the handles and a single blooming flower",
    "base:relic_rotting_censer": "a hanging brass censer leaking grey-green spores, a withered leaf on its chain",

    "base:relic_cairnstone_shard": "a flat grey shard of cairn stone carved with a watchtower rune, a faint blue ward glowing around it",
    "base:relic_bronze_matin_bell": "a small bronze hand bell with a worn wooden handle, warm sunrise light glinting on its rim",
    "base:relic_bridge_keepers_ledger": "a thick leather ledger with a tarnished brass clasp, pages of names, a single grey feather marking a page",
    "base:relic_shepherds_bell": "a small dented sheep bell on a leather strap, wisps of pale fog spilling out of it",
    "base:relic_pawnbrokers_scale": "a small brass balance scale with mismatched keepsakes on each pan, a ring and a pocket watch",
    "base:relic_silver_shuttle": "a silver weaving shuttle trailing a glowing thread that curls into the shape of a tiny bird",
    "base:relic_copper_lancet": "a small copper surgeon's lancet in an open leather case, wisps of steam curling around it",
    "base:relic_harbour_logbook": "a salt-stained harbour logbook with a brass compass pressed into its cover, a rope bookmark",
    "base:relic_cracked_abbey_bell": "a cracked bronze abbey bell lying on the sea floor, small fish swimming through the crack, green light",
    "base:relic_tuning_fork": "a silver tuning fork humming with visible rings of gold and violet light",
    "base:relic_glass_lamp_heart": "a glass heart-shaped lamp with a tiny trapped bolt of lightning flickering inside it",
    "expansion1:relic_lucky_knucklebone": "a single carved knucklebone die with gold inlay resting on green felt, a faint lucky shimmer",
    "expansion1:relic_broken_circlet": "two jagged halves of a silver circlet lying side by side, a thin thread of blue light between them",
    "expansion1:relic_gilded_stylus": "a gilded writing stylus with a drop of glowing ink at its tip, resting across an open book of sigils",
    "expansion1:power_the_table": "a round gambling table covered in carved knucklebones and coins, lit by a single lantern",
    "expansion1:power_the_door": "a tall door outline painted in glowing ink on a stone wall, seven sigils around its frame",
    "expansion1:relic_wax_sealed_contract": "a rolled parchment contract closed with a cracked red wax seal, a quill and a single gold coin beside it",
    "expansion1:relic_makers_thumbprint": "a lump of soft grey clay with a single glowing golden thumbprint pressed into it, on a potter's wheel",
    "expansion1:relic_waxed_grafting_twine": "a spool of waxed green twine wrapped around two different branches bound together, a small grafting knife beside it",
    "expansion1:debt_blood": "a cracked wax seal of deep red, a thin trickle of red light seeping from the crack",
    "expansion1:debt_hunger": "a cracked wax seal of amber, an empty bowl reflected in its surface",
    "expansion1:debt_stone": "a cracked wax seal of grey stone, small pebbles crumbling from its edge",
    "expansion1:relic_cracked_war_horn": "a curved bone war horn with a long crack mended in bronze, a faded red tassel hanging from it",
    "expansion1:relic_brass_bounty_ledger": "a slim brass-bound ledger of names with some crossed out in red ink, a few gold coins beside it",
    "expansion1:relic_pocket_mainspring": "a tightly coiled steel mainspring in a small open brass case, faint golden light glinting on the coils",
    "base:relic_moss_grown_bell": "an old iron bell overgrown with green moss and tiny ferns, hanging from a knotted rope",
    "base:relic_cornerstone_chisel": "a worn steel stonemason's chisel with an amber rune carved into its handle, resting on a block of granite",
    "base:relic_smouldering_quill": "a long feather quill whose tip glows like a live ember, wisps of smoke curling from it",
    "base:relic_faceted_lens": "a round cut-crystal lens in a brass rim, casting several small rainbows",
    "base:relic_reed_whistle": "a small carved reed whistle tied with green thread, a sprig of heather tucked into the knot",
    # signature relics of the Astralab champions (tools/balance_astralab.py)
    "astra_elight:relic_sunforged_censer": "a golden censer shaped like a small sun hanging from a chain, glowing incense smoke curling out",
    "astra_torment:relic_thorned_diadem": "a dark iron circlet wrapped in thorned crimson chains, a faint red glow between the thorns",
    "astra_rev:relic_sealbreaker_key": "an ornate silver key with a star-shaped bow, a cracked wax seal hanging from it on a ribbon",
    "base:relic_rime_pin": "a silver brooch pin crusted with frost, a tiny ice crystal at its head",
    "base:relic_glacier_shard": "a jagged pale blue shard of glacier ice bound in iron wire, cold mist rising from it",
    "base:relic_winters_hold": "a heavy iron gauntlet clenched around a ball of swirling snow and blue light",
    "base:relic_scar_salve": "a small clay jar of red-brown healing salve with a wooden spatula, bandage strips beside it",
    "base:relic_bramble_clasp": "a bronze cloak clasp wrapped in thorny bramble, a drop of blood on one thorn",
    "base:relic_martyrs_brand": "a branding iron with a glowing ember-red sigil at its tip",
    "base:relic_chalk_circle": "a stick of white chalk resting on a glowing chalk-drawn magic circle on slate",
    "base:relic_inkwell_of_sparks": "a brass inkwell with crackling blue sparks leaping out of the ink",
    "base:relic_crown_of_echoes": "a delicate circlet of pale gold with ghostly duplicate outlines echoing around it",
    "base:relic_leather_strap": "a worn leather strap with an iron buckle, coiled on a workbench",
    "base:relic_bellows": "an old leather blacksmith's bellows blowing a gust of glowing sparks",
    "base:relic_starforged_anvil": "a small anvil made of dark metal flecked with starlight, a hammer resting on it",
    "base:relic_masons_level": "a mason's wooden spirit level with a glowing bubble, set on a carved stone block",
    "base:relic_cracked_sundial": "a weathered stone sundial split by a crack, light leaking through the crack",
    "base:relic_ashen_hourglass": "an hourglass filled with falling grey ash and glowing embers",
    "base:relic_rally_whistle": "a carved bone whistle on a braided cord, little sound waves of light around it",
    "base:relic_warren_lantern": "a squat lantern with many little round windows, each glowing warm orange",
    "base:relic_drowned_bell": "a barnacle-covered bronze bell dripping seawater, a faint ghostly wisp rising from it",
    "base:relic_grave_lily": "a single white lily growing from cracked grave soil, softly glowing",
    "base:relic_mourning_veil": "a sheer black lace veil drifting in the air, silver threads shimmering",
    "base:relic_emberheart_reliquary": "an ornate golden reliquary box with a burning heart-shaped ember visible through its glass",
    "base:relic_motheaten_page": "a single old parchment page eaten through with moth holes, fading letters crumbling",
    "base:relic_silent_quill": "a black feather quill with no ink, its tip trailing grey dust instead",
    "base:relic_unbound_index": "a thick book whose spine has burst, loose pages flying out and dissolving into dust",
    "base:relic_tinkers_pouch": "a leather pouch spilling small gears, springs and copper scraps",
    "base:relic_scrap_sack": "a patched burlap sack overflowing with bent metal scraps and broken parts",
    "base:relic_tinderbox": "an open tin tinderbox with flint, steel and a curl of flame",
    "base:relic_feather_charm": "a charm of three pale grey feathers tied with blue thread, drifting as if weightless",
    "base:relic_mist_cloak_clasp": "a silver cloak clasp shaped like a crescent, with soft grey mist pouring from it",
    "base:relic_skyroad_map": "a rolled parchment map showing glowing paths through the clouds",
    "base:relic_stoneroot_heart": "a heart-shaped stone wrapped in living roots, a green-gold glow pulsing inside",
    "base:item_spark_rune": "a small flat rune stone carved with a crackling spark sign",
    "base:item_rime_rune": "a small flat rune stone coated in frost, carved with a snowflake sign",
    "base:item_tidal_rune": "a small flat rune stone of sea-green glass with a swirling wave inside",
    "base:item_riveted_plate": "a square steel plate studded with round rivets",
    "base:item_masterwork": "a finely engraved steel blade guard with gold inlay",
    "base:item_mossy_footing": "a mossy flagstone with tiny ferns growing from its cracks",
    "base:item_surveyors_stake": "a wooden surveyor's stake with a red ribbon, planted in earth",
    "base:item_hasty_boots": "a pair of light leather boots with small swept-back wing shapes on the heels",
    "base:item_blood_bandage": "a rolled linen bandage stained deep red, faintly glowing",
    "base:item_ink_stain": "a splash of black ink on parchment spreading like a living shadow",
    "base:item_scrappers_glove": "a heavy work glove patched with metal plates, holding a bent gear",
    "base:item_duelists_ribbon": "a long red ribbon tied around a sword hilt, fluttering",
    "base:item_ram_plating": "a curved iron shoulder plate shaped like a ram's horned head",
    "base:item_rallying_banner": "a small war banner on a short pole, golden cloth snapping in the wind",
    "base:item_cinder_soul": "a small orb of glowing cinders cupped in a charred stone setting",
    "base:item_gale_boots": "a pair of pale boots wrapped in swirling wind ribbons",
    "base:item_spellward_charm": "a round silver amulet with a shimmering bubble of light around it",
    "base:item_giants_pulse": "a large glowing heart-shaped garnet, pulsing with red light, set in rough stone",
    "base:relic_hearthstone_charm": "a small smooth hearth stone amulet glowing with warm embers on a leather cord",
}

CHAMPION_LOOKS = {
    "expansion1:champ_dain": ("a lean scowling man in his thirties with a shaved head, a scar through one eyebrow and a long red sash over a battered leather brigandine, "
                              "a heavy curved sabre pointed at someone off to the side, standing in a muddy marsh village square at dusk",
                              "standing over a broken rival's shield with his sabre raised, a crowd behind him roaring, red banners snapping in the wind"),
    "expansion1:champ_vessa": ("a plump middle-aged woman beekeeper with frizzy copper hair, a veiled wide hat pushed back and an amber-stained apron, "
                               "beetles, moths and glowing larvae crawling happily over her arms, in a steaming fen at twilight",
                               "seated on a huge hive of amber wax and roots, a living cloud of insects and hatchlings swirling around her like a cloak"),
    "expansion1:champ_hallam": ("a very old knight with a long white beard and kind eyes, in dented antique plate armour with an oak-leaf tabard, "
                                "leaning on a two-handed sword under an ancient oak tree, young squires gathered around him",
                                "now riding a grey warhorse at the head of a column of knights with oak-leaf banners, sunlight through the oak forest, one single scene"),
    "expansion1:champ_ebba": ("a broad-shouldered woman marshal in her fifties with a grey braid and a weathered face, in a long blue-grey military greatcoat "
                              "with brass buttons, holding a baton and a brass horn on the walls of a stone keep",
                              "on a stone rampart with her baton raised, rows upon rows of soldiers marching out of the gate below, horns sounding"),
    "expansion1:champ_tansy": ("a nimble young woman thief with a short dark auburn bob, freckles and a sly grin, in a patched charcoal hooded coat with many pockets, "
                               "crouched on a slate rooftop at night above a crooked canal city, a stolen silver key twirling on one finger",
                               "standing tall on the highest spire, coat flared, dozens of stolen trinkets and glittering cards orbiting her, the city lights below"),
    "expansion1:champ_seren": ("a calm swordswoman with long silver-white braided hair and a pale grey high-collared coat, holding a slender single-edged sword, "
                               "standing on a frozen lake at dusk, faint blue light-blades hovering beside her",
                               "rising above the frozen lake with a ring of dozens of glowing spectral swords circling her, the ice cracking with blue light"),
    "expansion1:champ_brannoc": ("a huge bald blacksmith man with a scarred, crooked jaw, a thick black beard braided with iron rings and a leather apron over bare arms, "
                                 "a glowing hammer resting on his shoulder in a dark forge full of embers",
                                 "his skin cracked with glowing furnace light, fire pouring from his eyes and hammer, molten metal raining around him"),
    "expansion1:champ_oriel": ("an elderly woman witch with long grey hair woven with leaves and berries, a moss-green shawl and bare feet, half her garden blooming "
                               "with flowers and half rotting into grey mushrooms, in a misty thorn forest",
                               "seated on a living throne of roots, one hand raising blossoms and the other withering a grey thicket, seasons swirling around her"),

    "base:champ_garrow": ("a towering grey-bearded sentinel man in battered steel scale armour and a long fur-lined cloak, a tall shield planted "
                          "in the snow, standing alone in a narrow mountain pass lined with hundreds of stone cairns at dusk",
                          "every cairn behind him lit by a small watchfire, faint shapes of armoured comrades standing in the firelight, his shield glowing"),
    "base:champ_ilse": ("a slight young woman bell-ringer with short sandy hair and a pale blue monastic robe, hands on a thick bell rope, "
                        "standing in an open stone belfry on a sea cliff with the first light of sunrise behind her",
                        "a great bronze bell ringing above her, rings of golden light spreading across the clouds, larks circling the tower"),
    "base:champ_aldous": ("a tall elderly ferryman man with ash-grey skin and hair, a long dark coat with silver buttons, holding a lantern on a pole "
                          "at the bow of a narrow boat on a black river",
                          "the ferryman standing in his boat surrounded by pale drifting spirits of travellers, his lantern blazing green, the river glowing"),
    "base:champ_mordaunt": ("a lean dark-haired shepherd man in a ragged grey cloak with a long crook, a flock of fog-made sheep with glowing eyes around him "
                            "on a moonlit moor",
                            "the shepherd raising his crook as huge shapes of nightmare beasts made of fog rise behind him under a full moon"),
    "base:champ_corra": ("a sharp-eyed middle-aged woman pawnbroker with a silver-streaked bun, half-moon spectacles and a waistcoat hung with keys, "
                         "behind a counter piled with keepsakes",
                         "the pawnbroker standing among towering shelves of glowing keepsakes, golden light from every trinket swirling around her"),
    "base:champ_liesl": ("a young woman weaver with braided auburn hair and a thread-covered apron, sitting at a great loom whose cloth glows with "
                         "starlit patterns",
                         "the weaver with silver threads streaming from her hands as woven animals and people step out of a glowing tapestry"),
    "base:champ_maren": ("a lean middle-aged woman physician with steam-curled black hair tied in a linen wrap, rolled sleeves, a copper lancet and a "
                         "leather ledger on her belt, standing waist-deep in a steaming stone bath-house pool lit by lanterns",
                         "the steam rising around her in luminous spirals shaped like waves, the pool glowing teal, her ledger open and every page lit"),
    "base:champ_anselm": ("a weathered harbourmaster man in his fifties with a close-cropped grey beard, a long navy oilskin coat and a brass spyglass, "
                          "standing on a wet pier at low tide with beached boats stretching far out on the mudflats",
                          "the tide rushing back in a great silver wave behind him, ships lifting off the mud, his coat snapping in the wind"),
    "base:champ_oswin": ("an old monk with a long white beard tangled with seaweed, a barnacle-crusted brown habit, gripping a thick bell rope in a "
                         "flooded stone bell tower, green underwater light and drifting bubbles all around",
                         "a huge bronze bell swinging in the deep water above him, rings of pale green light spreading through the sea, shadowy ships overhead"),
    "base:champ_rosalind": ("a wiry travelling bard woman in her thirties with a mane of auburn curls, a patched green-and-black coat, a battered lute "
                            "slung across her back and a tin whistle in her hand, standing at a crossroads where a wedding party and a funeral procession pass",
                            "one half of the scene lit in warm gold and the other in cool violet, musical notes made of light streaming from her lute"),
    "base:champ_hesper": ("a weathered middle-aged woman lighthouse keeper in a heavy oilcloth coat and thick gloves, salt-crusted grey hair tied back, "
                          "holding a long copper rod up toward a storm cloud from the gallery of a stone lighthouse while rain lashes the sea below",
                          "the great lighthouse lamp blazing with captured white-blue lightning, a single bolt arcing from the lamp over the dark sea"),
    "expansion1:champ_wynn": ("a sharp-featured woman fortune-teller in her fifties with silver-streaked black hair in a long braid, a scarf of coins over "
                              "a dusty travelling coat, tossing carved knucklebones onto a caravan tabletop by lantern light",
                              "the knucklebones frozen mid-air and glowing gold, coins and gemstones spilling across the table, her grin wide"),
    "expansion1:champ_twins": ("a broad-shouldered young man with close-cut fair hair, heavy blue-steel armour and a tall kite shield, wearing one jagged "
                               "half of a silver crown, standing in a fortress gateway",
                               "the half crown glowing on his brow, a wall of blue light rising from his shield across the fortress gate"),
    "expansion1:champ_orrin": ("an elderly scribe man with a bald head, a long grey moustache and ink-stained fingers, layered dark blue robes covered in "
                               "written symbols, painting a tall glowing door outline onto the stone wall of a candle-lit tower room",
                               "the painted door half open and pouring white light into the room, seven great sigils glowing around its frame"),
    "expansion1:champ_severine": ("an elegant woman broker in her forties with ink-black hair in a severe bun, a high-collared crimson coat with brass "
                                  "buttons, a long scroll of contract unrolling from her gloved hand, standing at a candle-lit night market stall where "
                                  "shadowy hands reach out of the dark to sign",
                                  "every signature on the scroll burning gold, the shadowy hands bowing back into the dark, wax seals floating around her like coins"),
    "expansion1:champ_nim": ("a small faceless figure of unfired grey clay with fingerprints all over it and tool marks on its smooth blank face, standing "
                             "on a potter's wheel in a warm workshop full of kilns and half-made pots",
                             "the clay now glazed and kiln-fired in patches of many colours, each patch glowing with a different symbol, a faint face beginning to form"),
    "expansion1:champ_sola": ("a sturdy young woman orchard-knight with short chestnut hair, green-lacquered armour with bark-like plates, a pruning hook "
                              "at her belt and twine wound around her forearm, binding two different branches together on a huge tree inside a walled orchard",
                              "the tree behind her heavy with six different kinds of glowing fruit, roots and branches curling protectively around her armour"),
    "expansion1:champ_dagny": ("a weathered woman cavalry captain in her forties with wind-burned cheeks and a long copper braid, lamellar armour and a fur "
                               "mantle, raising a curved bone war horn to her lips on horseback at the head of a column of riders on an open steppe",
                               "two waves of riders thundering behind her under a stormy sky, the horn's call shown as rings of golden light across the grass"),
    "expansion1:champ_quenna": ("a lean woman bounty hunter in her thirties with cropped black hair, a scar across one eyebrow, a long salt-stained "
                                "greatcoat and a crossbow on her back, reading a wanted poster under a harbour lamp on a foggy night",
                                "a wall of wanted posters behind her, every face crossed out in red, a heavy purse of coins at her belt and the fog parting around her"),
    "expansion1:champ_juniper": ("a small young woman tinkerer with wild sandy hair, brass goggles pushed up, screws held between her teeth and a tool "
                                 "in each hand, building a clockwork contraption on a cluttered workbench full of springs and gears",
                                 "a whirl of clockwork birds and gears spinning around her as she works faster than the eye can follow, sparks like stars"),
    "expansion1:champ_gilda": ("a broad-shouldered middle-aged woman quartermaster with soot-dark curls tied back in a scarf, a leather apron full of "
                               "tools over a riveted brass breastplate, handing a sharpened blade across the counter of a cluttered army supply stall",
                               "racks of gleaming armour and weapons behind her glowing in four colours from plain iron to radiant gold, sparks from a "
                               "grindstone circling her like fireflies"),
    "expansion1:champ_peregrine": ("a wiry elderly charm-maker with a long silver plait and bright mismatched eyes, a patchwork shawl sewn with dozens of "
                                   "tiny dangling charms, beads and buttons, threading a glowing bead on a needle in a misty fenland hut",
                                   "hundreds of charms on strings swaying around her, a few of them blazing gold and violet with luck, will-o-wisps drifting "
                                   "through the fen outside"),
    "expansion1:champ_tessaly": ("a weathered middle-aged sea-witch with salt-stiff grey-black curls, a heavy oilskin coat and coils of "
                                 "knotted rope over both shoulders, tying a glowing knot on a windswept pier",
                                 "rope knots glowing pale blue all along the pier posts, a dark sea and a lighthouse beam behind her"),
    "expansion1:champ_sabine": ("an elegant tall woman of the star-court in a midnight gown embroidered with constellations, holding a "
                                "silver mask to her face, dark hair pinned with starlight",
                                "a grand masked ball behind her where two other figures wear her exact gown and mask"),
    "expansion1:champ_wenna": ("a small wiry young woman thief with short white-blonde hair, a frost-blue hooded cloak, soft fur boots and a "
                               "satchel of stolen coins, creeping barefoot-quiet across a glittering ice cavern",
                               "the closed eye of a gigantic sleeping ice wyrm filling the cave wall behind her, frost breath drifting past"),
    "expansion1:champ_corisande": ("a tall composed middle-aged woman marshal with iron-grey braided hair, a long dark coat over plate armour "
                                   "and a slim officer's pointer, standing over a war table with carved pieces",
                                   "the battlefield beyond the tent opening, faint lines of light tracing the enemy's next moves before they happen"),
    "expansion1:champ_kesh": ("a broad-shouldered young pit drummer with a shaved head, red war paint stripes and leather bracers, beating a "
                              "huge hide war drum slung at his hip with two bone mallets",
                              "a roaring crowd around a sand fighting pit behind him, dust in the torchlight"),
    "expansion1:champ_almer": ("a kindly stooped old man with a long white beard braided with leaves, a patched green-and-brown robe and a "
                               "huge leather almanac, turning a page with a wooden wheel charm on his belt",
                               "a forest hollow behind him split into four seasons, blossom, green, gold leaves and snow"),
    "expansion1:champ_agathe": ("a tall thin middle-aged marsh woman with long dark braids threaded with reeds, a moss-green hooded cloak and a "
                                "staff hung with small glass lanterns, standing on a rickety stilt walkway over a misty fen at dusk",
                                "pale will-o-wisps drifting toward her lanterns from across the water, and silhouettes of soldiers following them"),
    "expansion1:champ_dorrit": ("a short stocky young woman glassblower with cropped copper hair, leather gauntlets and a glowing blowpipe, a long "
                                "apron dusted with white sand, standing in a seaside glass workshop full of tall silver mirrors",
                                "mirrors around her each holding a different reflected warrior, one stepping out of the glass, salt wind and sea light"),
    "base:champ_kettu": ("an ancient giant tortoise the size of a hill, its mossy shell covered in small stone huts, prayer flags and tiny "
                         "hermit figures, walking slowly across a wide windswept steppe at dawn",
                         "the tortoise rearing up as the ground cracks around it, the shell village lit with lanterns, distant mountains seeming to bow"),
    "base:champ_hollis": ("a broad-shouldered middle-aged mason man with a short grey-streaked beard and dusty forearms, a canvas work coat "
                          "and a mason's mallet on his belt, laying a carved standing stone on a windswept heather moor at dusk",
                          "a ring of tall carved standing stones glowing with amber runes around him, a stone road unrolling across the moor behind him"),
    "base:champ_vesna": ("a young woman scholar with soot-dark curly hair tied back and ash-grey eyes, a scorched ochre scholar's robe, "
                         "letting loose pages fall from her hands into a low kiln fire in a deep stone workshop",
                         "the burning pages circling her in a slow spiral of orange sparks, her calm face lit from below by the fire"),
    "base:champ_caius": ("a slender older glass-cutter man with a neat white beard and round spectacles, a fitted teal coat with many small "
                         "pockets of glass tools, holding a cut crystal lens up to the light in a tower workshop full of hanging prisms",
                         "a spell of light splitting through the lens into many identical glowing copies that hover around him"),
    "base:champ_tibbet": ("a wiry teenage reed-piper girl with a messy auburn braid and freckles, a patched moss-green cloak and muddy boots, "
                          "playing a carved reed pipe on a hedge bank while small round burr-covered creatures peek out of burrows",
                          "dozens of the little burr-covered creatures pouring out of the hillside around her, her pipe glowing green"),
    "base:champ_idris": ("a tall, thin archivist woman in her sixties with silver hair pinned up with ink-stained quills, a long grey coat "
                         "with deep pockets full of loose pages, standing between endless dim bookshelves while torn pages drift around her",
                         "the drifting pages now blank and glowing pale blue, her eyes calm, the shelves behind her fading into mist"),
    "base:champ_sefa": ("a stocky young lamp-keeper man with a shaved head and a soot-smudged face, a heavy leather apron hung with "
                        "small brass lanterns, holding one lantern up in a dark stone vault lit by hundreds of small flames",
                        "every lantern blazing gold, faint figures of returning companions taking shape in the warm light behind him"),
    "base:champ_veyra": ("a fierce young knight woman with cropped dark hair and a scar across her cheek, crimson lacquered armour, "
                         "a red oath ribbon bound around her sword arm, standing in a field of red poppies under a burning sky",
                         "wreathed in crimson light, her armour now gilded and cracked with glowing red seams"),
    "base:champ_orla": ("a broad, grey-haired dwarf-sized woman smith with braided sideburns, leather apron over chainmail, "
                        "holding a war hammer beside a roaring forge and racks of new weapons",
                        "haloed by forge fire like a saint, molten runes glowing on her hammer"),
    "base:champ_kael": ("a lean pit fighter with a shaved head and tribal paint, twin curved knives, standing in a sand arena "
                        "under torchlight, crowd silhouettes behind him",
                        "a towering champion of the pit wearing a trophy cloak of beast pelts, blades dripping light"),
    "base:champ_ysolde": ("a pale oracle woman with long white hair frozen into icicles, layered blue furs, a staff of blue crystal, "
                          "ice obelisks rising from a frozen lake behind her",
                          "her mouth exhaling a blizzard, eyes glowing ice blue, the frozen lake cracking around her"),
    "base:champ_tamsin": ("a young tinkerer woman with goggles pushed up in curly hair, brass mechanical gauntlet, a satchel of "
                          "whirring clockwork contraptions, in a workshop full of gears and teal steam",
                          "standing atop a giant clockwork engine, gears orbiting her like planets"),
    "base:champ_corvin": ("a gaunt gravedigger in a tattered green coat with a lantern and a spade, crows on his shoulders, "
                          "misty swamp graveyard with leaning headstones",
                          "a lord of the fen crowned with antlers of bone, spectral dead rising from the green mist"),
    "base:champ_nerra": ("a sea captain woman with windswept teal hair and a tricorn hat, cutlass drawn, standing on the prow of a "
                         "ship slicing through a storm wave",
                         "an admiral commanding the storm itself, lightning in her cutlass, ghostly ships behind"),
    "base:champ_kaito": ("an old wandering monk with a shaved head and a long grey braided beard, dark indigo wrapped robes and "
                         "wooden prayer beads, barefoot on a cliff above a sea of clouds",
                         "the same monk lifted off the ground in meditation, translucent spirit hands around him"),
    "base:champ_varek": ("a tall proud fencer with long silver hair tied back, a long violet coat with high collar, a slim rapier, "
                         "standing in a burned-out castle hall with drifting ash",
                         "the fencer unbowed, coat torn, rapier blazing with violet fire among falling embers"),
    "base:champ_gorm": ("a hulking swamp beast like a giant mossy toad with tusks and a vast belly, small eyes, lily pads and "
                        "reeds around it in a green marsh",
                        "the beast grown enormous, its gaping maw swallowing the marsh mist"),
    "base:champ_sorvane": ("a stern middle-aged human empress with short black hair, polished steel plate armour and a heavy blue "
                           "cloak, a tall iron crown, ranks of armoured soldiers behind her",
                           "the empress on an iron throne carried by soldiers, banners of the legion around her"),
    "base:champ_specimen_v": ("a lanky bio-engineered construct of amber resin and brass tubing with a smooth mask-like face, standing "
                              "in an alchemist's laboratory among bubbling vats",
                              "the construct refined, sleek armour plates of polished amber, glowing yellow veins"),
    "base:champ_grask": ("a scarred grey-bearded steppe warrior in heavy furs and a ram-horned iron helmet, a huge two-handed axe, "
                         "wind-swept grassland under a red dusk",
                         "the warrior unchained, broken shackles on his wrists, thin red steam rising from his wounds, clear readable silhouette"),
    "base:champ_velzhar": ("a tall robed figure whose hood hides everything but one great violet eye, tendrils of shadow at the hem, "
                           "a tear in reality glowing purple behind it",
                           "the figure grown vast, many smaller eyes opening along the rift around it"),
    "base:champ_hessa": ("a cheerful young smith woman with freckles and a long copper braid, soot on her face, bellows and anvil, "
                         "orange sparks lighting a stone smithy",
                         "the smith working giant bellows that breathe fire across a row of glowing blades"),
    "base:champ_mirela": ("a serene astronomer woman in a deep magenta robe embroidered with constellations, holding a brass astrolabe, "
                          "under a night sky with nine bright stars",
                          "the astronomer floating among the stars, constellation lines connecting to her hands"),
    "base:champ_lio": ("a soft-spoken young bard with short teal hair and a long pale green scarf, singing, translucent mirror images "
                       "of the bard echoing behind, a valley of standing mirrors",
                       "the bard surrounded by dozens of glowing echo reflections, sound waves visible as light"),
    "base:champ_rhoswen": ("a weathered woman guard in grey chainmail and a hooded cloak holding a blue lantern high on a crumbling "
                           "stone wall at night, rain falling",
                           "the guard standing unbroken, the lantern blazing, ghostly fallen guards standing beside her"),
    "base:champ_tova": ("a sturdy woman captain with a weathered face and short brown hair, green tabard over plate, carrying a "
                        "tattered green war banner at the front of a shield line",
                        "the captain raising the banner high as the whole line charges behind her"),
    "base:champ_skarn": ("a wiry goblin-like scavenger with oversized ears, a coat stitched from scraps, a rusty claw gauntlet, "
                         "sitting on a heap of junk and gears",
                         "the scavenger crowned with a bent pot on a throne built from junk, sparks flying"),
    "base:champ_oren": ("a quiet wanderer with tanned skin and long dark hair, wearing a hand-carved wooden stag mask with antlers, "
                        "a carving knife and a pack of unfinished masks, a storm-torn forest",
                        "the wanderer half-transformed into the beast of the mask, antlers and fur glowing amber"),
    "base:champ_brisa": ("a broad-shouldered middle-aged village guardian woman with short red hair, a leather apron and a round "
                         "wooden shield, standing in front of a cottage door at sunrise",
                         "the guardian bathed in warm hearth light, shield glowing like the sun, villagers safe behind her"),
}

# Themed sets (Worlds Beyond): every card and relic has a hand-written subject in tools/art/themed_looks/<set>.json,
# with the set's theme words and style ("paint" or "anime"). Ids there are written without the "beyond:" prefix.
THEMED = {}        # card or relic id -> (prompt, what)
THEMED_SETS = {}   # card or relic id -> region name
THEMED_STYLES = {}  # champion key ("ixa") -> (object theme words, style words) of its set, for star power icons


def _load_themed():
    folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "themed_looks")
    if not os.path.isdir(folder):
        return
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".json"):
            continue
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            d = json.load(f)
        prefix = d.get("prefix", "beyond:")
        style = ANIME_STYLE if d.get("style") == "anime" else STYLE
        # Objects (relic and power faces) drop the words about faces and backgrounds so no characters wander in.
        object_style = style.replace("expressive anime faces, richly painted detailed background, ", "")
        theme = d.get("theme", "")
        for key, ch in d.get("champions", {}).items():
            THEMED_STYLES[key] = (d.get("object_theme", ""), style)
            for n, (cid, scene) in enumerate(ch["forms"].items()):
                lead = ["", "ascended form: ", "final form, one single scene (not a before and after): "][min(n, 2)]
                if ch.get("own_looks"):
                    lead = ""
                THEMED[prefix + cid] = (join("heroic character portrait of " + ch["look"], lead + scene, theme, style), "champion")
                THEMED_SETS[prefix + cid] = d["region"]
        for cid, subject in d.get("cards", {}).items():
            THEMED[prefix + cid] = (join(subject, theme, style), "")
            THEMED_SETS[prefix + cid] = d["region"]
        for rid, subject in d.get("relics", {}).items():
            THEMED[prefix + rid] = (join("fantasy object illustration of a relic: %s, centered on a dark background, intense glow, "
                                         "object only, no people" % subject, d.get("object_theme", ""), object_style), "relic")
            THEMED_SETS[prefix + rid] = d["region"]
        for pid, subject in d.get("powers", {}).items():
            THEMED[prefix + pid] = (join("fantasy object illustration of an emblem of a mystical power: %s, centered on a dark background, "
                                         "object only, no people" % subject, d.get("object_theme", ""), object_style), "power")
            THEMED_SETS[prefix + pid] = d["region"]


KEYWORD_CUES = {
    "overwhelm": "massive and towering", "elusive": "shadowy and half-visible", "tough": "heavily armoured",
    "challenger": "in a dueling stance, pointing a weapon", "quick_attack": "lunging with swift motion",
    "regeneration": "covered in living healing vines", "last_breath": "with a ghostly afterglow",
    "lifesteal": "crimson blood magic swirling", "fearsome": "terrifying and menacing", "deathless": "wreathed in pale immortal light",
    "barrier": "behind a shimmering shield of light", "spellshield": "warded by floating runes", "frostbite": "rimed with frost",
    "ephemeral": "translucent and spectral", "fury": "roaring with rage", "support": "standing protectively beside an ally",
    "gloom": "draped in dark mist", "scout": "a swift scout", "titanic": "colossal", "spirit": "a glowing spirit",
}
# Looks for adventure powers written by their batch scripts (tools/powers_batch1.py writes power_looks.json).
_LOOKS_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "power_looks.json")
if os.path.exists(_LOOKS_FILE):
    with open(_LOOKS_FILE, encoding="utf-8") as _f:
        for _k, _v in json.load(_f).items():
            OBJECT_LOOKS.setdefault(_k, _v)

MOTIF_CUES = {
    "horns": "horned beast mask motif", "sun": "radiant sunlight", "blade": "gleaming blades", "banner": "war banners",
    "eye": "a great watching eye", "helix": "alchemical vats and glass tubes", "flame": "embers and fire", "snowflake": "ice and snow",
    "gear": "brass clockwork", "skull": "bones and grave mist", "wave": "crashing sea waves", "maw": "a gaping fanged maw",
    "crown": "imperial regalia", "anvil": "a forge and anvil", "moon": "a crescent moon and stars", "mirror": "shimmering mirrors",
    "lantern": "a glowing lantern", "claw": "rusted scrap and claws",
}
OP_CUES = {
    "damage": "a searing bolt of magic striking a foe", "heal": "warm healing light washing over a wounded warrior",
    "buff": "a warrior surging with empowering light", "draw": "glowing scrolls and pages swirling out of an open tome",
    "summon": "allies stepping out of a glowing summoning circle", "grant_keyword": "a warrior blessed by a floating magical sigil",
    "transform": "a creature changing shape in swirling magic", "foresee": "an oracle gazing into a starlit scrying pool",
    "forge": "a hammer striking a glowing blade on an anvil, sparks flying", "create": "new magic conjured from glowing motes",
    "frostbite": "a foe encased in creeping frost", "advance_countdown": "an ornate clockwork dial spinning faster",
    "kill": "a fatal strike in shadowy light", "revive": "a fallen warrior rising from the grave in pale light",
    "conjure": "a sorcerer pulling a glowing token out of thin air", "discard": "torn pages scattering into flames",
    "drain": "crimson life energy pulled out of a foe", "rally": "a war horn sounding as troops charge",
    "copy_spell": "a spell mirrored in a shimmering reflection", "reduce_cost": "golden coins dissolving into light",
    "mill": "a burning library", "silence": "a sigil of silence binding a creature", "recall": "a warrior pulled back through a portal",
    "toss": "loose pages blown away by the wind", "win_game": "a world-ending cataclysm", "stun": "a foe dazed by a thunderclap",
    "destroy_landmark": "a tower crumbling", "buff_hand": "glowing hands gathering power", "gain_mana": "a fountain of blue mana",
    "gain_spell_mana": "a fountain of blue mana", "refill_mana": "a fountain of blue mana",
}


def hue_words(hue):
    if hue is None:
        return ""
    h = int(hue) % 360
    names = [(15, "crimson red"), (40, "ember orange"), (65, "golden amber"), (100, "olive gold"), (150, "emerald green"),
             (185, "teal"), (215, "icy blue"), (250, "deep blue"), (290, "violet"), (330, "magenta"), (360, "crimson red")]
    for top, name in names:
        if h < top:
            return name + " colour palette"
    return ""


def ops_of(x, out):
    if isinstance(x, dict):
        if "op" in x:
            out.append(x["op"])
        for v in x.values():
            ops_of(v, out)
    elif isinstance(x, list):
        for v in x:
            ops_of(v, out)
    return out


def effect_cue(entry):
    for op in ops_of(entry.get("abilities", []), []) + ops_of(entry.get("effects", []), []):
        if op in OP_CUES:
            return OP_CUES[op]
    return ""


def file_for(kind, eid):
    return "%s/%s.png" % (kind, eid.replace(":", "--"))


def join(*parts):
    return ", ".join(p for p in parts if p)


_load_themed()

# Star power icons of the themed sets: the champion's emblem motif (themed_star_motifs.json), the power's name,
# a cue from what it does and a rim that grows richer with the star number, so six icons of one champion differ.
_MOTIF_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "themed_star_motifs.json")
STAR_MOTIFS = json.load(open(_MOTIF_FILE, encoding="utf-8")) if os.path.exists(_MOTIF_FILE) else {}
STAR_RIMS = {1: "a plain bronze rim, soft glow", 2: "a silver rim", 3: "a silver rim set with one gem, brighter glow",
             4: "a gold rim", 5: "an ornate gold rim, radiant", 6: "a blazing legendary gold rim with rays"}
STAR_CUES = {
    "create": "new magic conjured from glowing motes", "summon": "a summoning circle opening beneath it",
    "draw": "glowing pages swirling out", "heal": "bathed in warm healing light", "buff": "surging with empowering light",
    "damage": "a searing bolt of magic striking outward", "grant_keyword": "a floating magical sigil above it",
    "gain_mana": "a blue mana gem", "gain_spell_mana": "a blue mana gem", "refill_mana": "a fountain of blue mana",
    "reduce_cost": "coins dissolving into light", "advance_countdown": "a clockwork dial spinning", "stun": "a thunderclap ring",
    "capture": "a cage of light closing", "revive": "pale light rising from below", "rally": "a war horn sounding",
    "drain": "crimson life energy flowing in", "frostbite": "creeping frost", "foresee": "a starlit scrying pool",
    "kill": "a fatal strike of shadow", "add_counter": "tally marks of light", "add_stacks": "rising sparks of power",
}


def star_prompt(power, object_theme, style):
    """The prompt for a themed champion's star power icon, or "" when the power is not one."""
    pid = power["id"]
    if power.get("kind") != "star_power" or ":star_" not in pid:
        return ""
    key, _, num = pid.split(":star_")[1].rpartition("_")
    if key not in STAR_MOTIFS or not num.isdigit():
        return ""
    name = power["name"].rsplit(" ", 1)[0] if power["name"].split(" ")[-1] in ("I", "II", "III") else power["name"]
    cue = ""
    for op in ops_of(power.get("abilities", []), []):
        if op in STAR_CUES:
            cue = STAR_CUES[op]
            break
    object_style = style.replace("expressive anime faces, richly painted detailed background, ", "")
    subject = "fantasy object illustration of an emblem of a mystical power called %s: %s" % (name.lower(), STAR_MOTIFS[key])
    return join(subject, cue, STAR_RIMS.get(int(num), ""), "centered on a dark background, object only, no people", object_theme, object_style)



def load(dir_path, kind):
    """<kind>.json, then every <kind>/*.json fragment in name order (the same files the game loads)."""
    paths = [os.path.join(dir_path, kind + ".json")]
    sub = os.path.join(dir_path, kind)
    if os.path.isdir(sub):
        paths += [os.path.join(sub, n) for n in sorted(os.listdir(sub)) if n.endswith(".json")]
    out = []
    for path in paths:
        if os.path.exists(path):
            data = json.load(open(path, encoding="utf-8"))
            out += data.get(kind, []) if isinstance(data, dict) else []
    return out


def champion_forms(cards, champions):
    """card id -> (champion id, form number) for every champion card and the forms it levels into."""
    forms = {}
    for ch in champions:
        todo = [(ch.get("card", ""), 0)]
        while todo:
            cid, n = todo.pop(0)
            if not cid or cid not in cards or cid in forms or n >= 10:
                continue
            forms[cid] = (ch["id"], n)
            # level_up and every branching level path (level_paths) lead to further forms
            nxt = [cards[cid].get("level_up", {}).get("into", "")] + [p.get("into", "") for p in cards[cid].get("level_paths", [])]
            todo.extend((x, n + 1) for x in nxt if x)
    return forms


def card_prompt(card, forms):
    look = card.get("art", {}) if isinstance(card.get("art"), dict) else {}
    palette = hue_words(look.get("hue"))
    motif = MOTIF_CUES.get(look.get("motif", ""), "")
    cues = ", ".join(KEYWORD_CUES[k] for k in card.get("keywords", []) if k in KEYWORD_CUES)
    t = card.get("type", "unit")
    if card["id"] in THEMED:
        prompt, what = THEMED[card["id"]]
        return prompt, what or ("token" if card.get("token") else t)
    if card["id"] in forms:
        champ, n = forms[card["id"]]
        if card["id"] in FORM_LOOKS and champ not in CHAMPION_LOOKS:
            return join("heroic character portrait of " + FORM_LOOKS[card["id"]], cues, motif, palette, STYLE), "champion"
        if champ in CHAMPION_LOOKS:
            base, up = CHAMPION_LOOKS[champ]
            lead = "heroic character portrait of " if not (n > 0 and champ in FACE_CLEAR) else "heroic character portrait, face clearly visible and well lit, of "
            subject = lead + base + ("" if n == 0 else ", ascended form: " + up + (", even mightier" if n > 1 else ""))
            if card["id"] in FINAL_LOOKS:
                # A final form: the same person, in the scene of their last level-up.
                subject = lead + base + ", final form, one single scene (not a before and after): " + FINAL_LOOKS[card["id"]]
            if card["id"] in FORM_LOOKS:
                # A branch form is its own complete look (one scene, no before/after of the base form).
                subject = lead + FORM_LOOKS[card["id"]]
            return join(subject, cues, motif, palette, STYLE), "champion"
        subject = "heroic character portrait of a fantasy champion called the %s" % card["name"].split(",")[-1].strip()
        return join(subject, cues, motif, palette, STYLE), "champion"
    name = card["name"]
    if card["id"] in CARD_LOOKS:
        return join(CARD_LOOKS[card["id"]], cues, motif, palette, STYLE), ("token" if card.get("token") else t)
    if t == "spell":
        subject = join("spell illustration evoking '%s'" % name, effect_cue(card) or "an arcane spell being cast")
    elif t == "landmark":
        subject = "wide environment painting of a fantasy place: %s, standing in a dramatic landscape" % name.lower()
    elif t == "equipment":
        subject = "fantasy item study of %s, a weapon or piece of gear resting on dark stone, dramatic spotlight" % name.lower()
    else:
        subtypes = " ".join(s for s in card.get("subtypes", []) if s.lower() not in name.lower())
        subject = join("full-body character illustration of a %s" % name.lower(), subtypes and ("a " + subtypes))
    return join(subject, cues, motif, palette, STYLE), ("token" if card.get("token") else t)


def rows_for(pack_dir, prefix_note):
    cards = {c["id"]: c for c in load(pack_dir, "cards")}
    champions = load(pack_dir, "champions")
    forms = champion_forms(cards, champions)
    rows = []
    for cid in sorted(cards, key=lambda i: (0 if i in forms else 1, cards[i].get("type", ""), cards[i]["name"].lower())):
        c = cards[cid]
        if "@" in cid or "~" in cid:
            continue
        if isinstance(c.get("art"), dict) and c["art"].get("image"):
            continue
        prompt, what = card_prompt(c, forms)
        rows.append({"category": "cards", "what": what, "id": cid, "name": c["name"], "file": file_for("cards", cid),
                     "size": SIZES["cards"], "shown_as": SHOWN["cards"], "prompt": prompt, "negative": NEGATIVE, "pack": prefix_note})
    for kind, label in (("relics", "a magical relic"), ("powers", "an emblem of a mystical power"), ("items", "an enchanted trinket")):
        for r in sorted(load(pack_dir, kind), key=lambda x: x["name"].lower()):
            if isinstance(r.get("art"), dict) and r["art"].get("image"):
                continue
            star = ""
            if kind == "powers" and ":star_" in r["id"]:
                skey = r["id"].split(":star_")[1].rpartition("_")[0]
                if skey in THEMED_STYLES:
                    star = star_prompt(r, *THEMED_STYLES[skey])
            if star:
                rows.append({"category": kind, "what": "star power", "id": r["id"], "name": r["name"], "file": file_for(kind, r["id"]),
                             "size": SIZES[kind], "shown_as": SHOWN[kind], "prompt": star, "negative": NEGATIVE, "pack": prefix_note})
                continue
            if r["id"] in THEMED:
                rows.append({"category": kind, "what": kind[:-1], "id": r["id"], "name": r["name"], "file": file_for(kind, r["id"]),
                             "size": SIZES[kind], "shown_as": SHOWN[kind], "prompt": THEMED[r["id"]][0], "negative": NEGATIVE, "pack": prefix_note})
                continue
            what = ("%s: %s" % (label, OBJECT_LOOKS[r["id"]])) if r["id"] in OBJECT_LOOKS else ("%s called %s" % (label, r["name"].lower()))
            subject = join("fantasy object illustration of %s, centered on a dark background" % what,
                           {"common": "", "rare": "faint blue glow", "epic": "intense purple glow",
                                           "legendary": "blazing golden glow"}.get(r.get("rarity", ""), ""))
            rows.append({"category": kind, "what": kind[:-1], "id": r["id"], "name": r["name"], "file": file_for(kind, r["id"]),
                         "size": SIZES[kind], "shown_as": SHOWN[kind], "prompt": join(subject, STYLE), "negative": NEGATIVE, "pack": prefix_note})
    for a in sorted(load(pack_dir, "adventures"), key=lambda x: x["name"].lower()):
        look = a.get("art", {}) if isinstance(a.get("art"), dict) else {}
        subject = join("epic wide fantasy landscape, %s, a winding road through it toward a distant stronghold" % a["name"].lower(),
                       MOTIF_CUES.get(look.get("motif", ""), ""), hue_words(look.get("hue")),
                       "nightmarish, ominous" if a.get("nightmare") else "")
        rows.append({"category": "adventures", "what": "adventure", "id": a["id"], "name": a["name"], "file": file_for("adventures", a["id"]),
                     "size": SIZES["adventures"], "shown_as": SHOWN["adventures"], "prompt": join(subject, STYLE), "negative": NEGATIVE, "pack": prefix_note})
    return rows


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "art_list")
    os.makedirs(out_dir, exist_ok=True)
    rows = rows_for(os.path.join(ROOT, "content", "base"), "base")
    packs_root = os.path.join(ROOT, "content", "packs")
    if os.path.isdir(packs_root):
        for p in sorted(os.listdir(packs_root)):
            rows += rows_for(os.path.join(packs_root, p), p)
    fields = ["category", "what", "id", "name", "file", "size", "shown_as", "prompt", "negative", "pack"]
    with open(os.path.join(out_dir, "art_list.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)
    counts = {}
    for r in rows:
        counts[r["category"]] = counts.get(r["category"], 0) + 1
    with open(os.path.join(out_dir, "art_list.md"), "w", encoding="utf-8") as f:
        f.write("# Art list\n\n%d pictures: %s. Shared negative prompt: `%s`\n\n" % (
            len(rows), ", ".join("%d %s" % (counts[k], k) for k in counts), NEGATIVE))
        current = None
        for r in rows:
            if r["category"] != current:
                current = r["category"]
                f.write("\n## %s (generate at %s)\n\n" % (current.capitalize(), SIZES[current]))
            f.write("- **%s** (%s) - `art/%s`\n  %s\n" % (r["name"], r["what"], r["file"], r["prompt"]))
    print("%d rows -> %s" % (len(rows), out_dir))


if __name__ == "__main__":
    main()
