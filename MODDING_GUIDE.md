# Modding
Today: edit JSON in content/base, then run `python tools/validate_content.py`. See CONTENT_SCHEMA.md.
Example card:
```json
{"id":"base:pikeman","name":"Pikeman","type":"unit","cost":2,"power":2,"health":3,
 "abilities":[{"trigger":"on_play","effects":[{"op":"damage","target":"random_enemy","amount":1}]}]}
```
Equipment and landmark examples:
```json
{"id":"base:spear","name":"Spear","type":"equipment","cost":1,"power":1,"health":0,"keywords":["overwhelm"]}
{"id":"base:well","name":"Old Well","type":"landmark","cost":2,"countdown":2,
 "abilities":[{"trigger":"on_countdown","effects":[{"op":"draw","amount":2}]}]}
```
Adventures: add a node to content/base/adventures.json, e.g. an extra battle:
```json
{"id":"g1","type":"encounter","name":"Bog Lurkers","x":3,"y":3,"next":["e2"],
 "enemy":{"deck":"base:deck_hollow","nexus":10,"personality":"aggressive"},
 "reward":{"gold":10,"choose":"card"}}
```
Then link to it from another node's `next` and run the validator. See CONTENT_SCHEMA.md for all node types.

Champion with its own resource and several forms (0.12): raise a custom counter with add_counter and name it in level_up; a levelled form can level up again.
```json
{"id":"base:brawler","name":"Brawler","type":"unit","cost":3,"power":3,"health":3,"champion":true,
 "art":{"motif":"horns","hue":10},
 "abilities":[{"trigger":"on_survive_damage","effects":[{"op":"add_counter","counter":"grit","amount":1}]}],
 "level_up":{"counter":"grit","at_least":3,"into":"base:brawler_2"}}
```
Champion with branching level-ups: replace level_up with level_paths. The first path to finish wins; paths that finish together (or share a counter) let the player pick. `requires_power` ties a path to a star power, so a constellation can unlock it. In the Studio, choose "Branching paths" under LEVEL UP.
```json
"level_paths":[
 {"id":"brawler","name":"Brawler","counter":"grit","at_least":3,"into":"base:brawler_2"},
 {"id":"ringmaster","name":"Ringmaster","counter":"grit","at_least":3,"into":"base:brawler_3b","requires_power":"base:star_brawler_3"}]
```
React to the choice elsewhere with the condition `{"type":"took_path","path":"ringmaster"}`.
Subtypes tag cards for conditions: `"subtypes":["soldier"]` plus a condition `{"type":"event_card_subtype","subtype":"soldier"}` on an ally_dies ability.

Choices, hand changes and the 0.15 keywords:
```json
{"id":"base:seers_glance","name":"Seer's Glance","type":"spell","cost":1,"speed":"burst","text":"Foresee 3, then draw 1.",
 "effects":[{"op":"foresee","amount":3},{"op":"draw","amount":1}]}
{"id":"base:haggle","name":"Haggle","type":"spell","cost":1,"speed":"burst","text":"Reduce the cost of the costliest card in your hand by 2.",
 "effects":[{"op":"reduce_cost","cards":"costliest_hand_card","amount":2}]}
{"id":"base:echo_scribe","name":"Echo Scribe","type":"unit","cost":5,"power":3,"health":4,"text":"When you cast a spell: Cast a copy of it (once per round).",
 "abilities":[{"trigger":"spell_cast","restriction":{"per_round":1},"effects":[{"op":"copy_spell"}]}]}
```
A Support unit: `"keywords":["support"]` plus an `on_support` ability whose `event_unit` is the ally attacking to its right.

Boss phase and adventure settings (0.17): a boss power with
`{"trigger":"nexus_half","effects":[{"op":"summon","card":"base:reedback_colossus"}]}` acts once when the boss Nexus first drops to half. An adventure can add
`"unlock":{"adventures_won":3,"completed":["base:ashen_road"]}`, `"nightmare":true` and
`"mutators":{"enemy_nexus":4,"enemy_powers":["base:nightmare_vigor"],"enemy_items":[{"card":"base:recruit","item":"base:item_whetstone"}]}`.
An enemy can start with `"gems":4,"spell_mana":1,"hand":[...],"board":[...]`.

Generated maps (0.20) take their enemies and events from every loaded adventure, so a pack that adds adventures also adds variety to the random modes.

A quest (0.19), in quests.json (packs can add their own; the studio has a Quests tab):
```json
{"id":"custom:q_three_bosses","name":"Crown Collector","text":"Defeat 3 bosses with Veyra.","period":"weekly","stat":"bosses_won","target":3,
 "champion":"base:champ_veyra","reward":{"legend_xp":200,"fragments":20}}
```

Card item (0.13), in items.json:
```json
{"id":"base:item_spark_gem","name":"Spark Gem","rarity":"rare","text":"When summoned, deal 1 to the enemy Nexus.",
 "applies_to":["unit"],"abilities":[{"trigger":"on_summon","effects":[{"op":"damage","target":"enemy_nexus","amount":1}]}]}
```
Give it at a champion level: `{"level":13,"reward":{"items":[{"card":"base:veyra","item":"base:item_spark_gem"}]}}`.

## In-game studio (0.8)
Main menu > Studio. Everything you make goes into your own pack at `user://packs/custom` (Windows: `%APPDATA%/Godot/app_userdata/Path of Champions - Offline Edition/packs/custom`). Ids start with `custom:`.
- Tabs: Cards, Items, Powers, Relics, Decks, Battles, Champions, Stars, Maps, Rewards, Quests, Keywords. Search, cost/type/rarity chips, the dashed + tile (new), Duplicate (also copies base content into your pack), Delete.
- Every list of cards, items, powers, relics, decks or champions shows names ("Patchwork Buckler  (custom:patchwork_buckler)"), with your own entries first. Things you made show up in these lists before you save.
- A new entry's id follows its name while it is still the automatic one ("New Unit" is `custom:new_unit`; rename it "Supply Runner" and it becomes `custom:supply_runner`, references follow). Renaming a champion renames its card, forms, spell, deck, relic, star powers and constellation where they still carry the old name, and moves their automatic ids, as one undo step.
- Rule builder: each ability is TRIGGER -> ONLY IF (conditions) -> EFFECTS -> LIMITS (per round / per battle / per adventure). "NOT" and "any of" conditions edit the conditions inside them. Every number can be a plain Number, a "Count of..." (your allies, cards in hand, equipped allies...), or a "Counter..." (your own counter, this battle or the whole adventure), times a multiplier plus a bonus; "Advanced" keeps any other expression, such as `{"max":[1,{"count":"allies"}]}`, as typed JSON.
- Cards: any card of your pack can take a picture from the game's art ("Choose from game art") or a file on your computer; the picture is copied into your pack, shrunk to card size. Card text boxes take several lines.
- Relics, powers and card items take a picture the same way ("Game art" or a file), and your keywords take an icon ("Keyword icons" or a file). In a pack file the entry names it with `"image": "images/<name>.png"`.
- Changing an ability's trigger fixes what no longer fits: conditions about "that unit" or "that card" the new trigger can't meet are removed, effects aimed at "that unit" are re-aimed, and the card text follows. A "Trigger changed" box lists each change and offers "Aim at that unit" where an effect still aims at a group of allies.
- Any drop-down with more than 20 choices has a Find button: type part of a name or id and press Enter.
- Keywords tab: your own keywords, with a name, rules text, the abilities every unit with the keyword has ("me" is that unit), stacking (with Power/Health per stack), harmful (Cleanse removes it), how much the AI likes it, and a board look. Give one to a card with its chip on the Cards tab.
- Preview shows the drawn card, the generated rules text and any problems. Undo/Redo cover every change (100 steps).
- Save pack validates and reloads the game's content. Playtest: a card gets a test battle (6 copies in a basic deck); a battle starts as configured.
- Export writes one JSON file (`{"format":"poc-pack", "content":{...}}`); Import adds entries from such a file after validating each one. Only `custom:` ids are accepted, base content cannot be overwritten, and nothing in a pack is ever run as code.
- Export as pack (beside PACK NAME) writes everything you made as a content pack of its own: the pack id comes from the name ("Studio Champions" -> `studio_champions`), every `custom:` id becomes `studio_champions:`, and the cards' pictures travel inside the file. Install it on the Packs screen like any pack. While your studio copy is also loaded the game lists both, so disable one of them when you play.
- Champion page: the champion spell takes up to three targets and opens in the full card editor; card item level rewards can go on any card of the starting deck; each form has a button that writes its card text from its rules.

Stars tab (constellations) and Maps tab (adventures) use a drag-and-drop canvas: drag to move, double-click an empty spot to add, right-click a node (or switch Linking on) to link it to the selected node, Delete node removes it and its links. Constellation links are prerequisites; map links are routes. The editors check for prerequisite loops, routes that loop, stops that cannot be reached, unknown content and bad costs. "Playtest from here" saves and starts the adventure at the selected stop in the sandbox profile.

Reward tables (Rewards tab) and card items (Items tab) have their own editors.

## Content packs (0.9)
Main menu > Packs. Each pack is a folder `user://packs/<pack id>/`:
- `pack.json`: `{"schema_version":1, "id":"frost_tales", "name":"Frost Tales", "version":"1.2.0", "description":"...", "dependencies":["base","other_pack"]}`. The id is lowercase letters, digits and `_`, and cannot be `base`.
- `cards.json`, `powers.json`, `relics.json`, `decks.json`, `encounters.json`, `champions.json`, `constellations.json`, `adventures.json`: `{"schema_version":1, "<kind>":[...]}`. Every entry id must start with `<pack id>:` (for example `frost_tales:wolf`), so packs never clash by accident.
- `overrides.json` (optional, balance changes to content the pack does not own): `{"cards":[{"id":"base:recruit","power":3}], "relics":[...]}`. Each patch replaces the listed fields; the patched entry is validated and rejected if invalid.

Rules:
- Load order: base content, then enabled packs in the order shown (Up/Down), with dependencies always loaded before the packs that need them. A pack whose dependency is missing, disabled or circular is left out and reported.
- Conflicts: when two packs change the same field of the same entry, the pack later in the load order wins and the conflict is listed on the Packs screen.
- Pack files: Export writes one JSON bundle `{"format":"poc-pack","schema_version":1,"id":...,"manifest":{...},"content":{"cards":[...],...},"overrides":{...},"images":{"images/x.jpg":"<base64>"}}`. Install adds it as a new pack; Update replaces an installed pack with the same id after backing it up. Pictures in `images` (only `images/<name>.png|jpg|jpeg|webp`, at most 8 MB, only real pictures) are written into the pack folder.
- Versions: every Update, Restore and Delete first copies the pack to `user://packs/_backups/<id>/<date>_v<version>` (the newest 10 are kept). Restore puts a backup back (the current files are backed up first). Saving in the studio backs up the `custom` pack too.
- Saves: disabling a pack never edits saves. Relics from a disabled pack show as empty slots and come back when it is enabled; an adventure that needs a disabled pack is kept and can be continued once the pack is enabled again.
- Nothing in a pack is ever run as code.

## Pack keywords, images and Astralab packs (0.23)
- `keywords.json` (optional): `{"keywords":[{"id":"my_pack:torment","name":"Torment","text":"...","abilities":[...]}]}`. Every unit with the keyword has its abilities (same format as card abilities); Silence removes them with the keyword.
- Card images: put PNG, JPEG or WebP files in the pack's `images/` folder and set `"art": {"image": "images/my_card.webp"}` (lowercase letters, digits, `_` and `-`). The picture fills the card's art area.
- Bundled packs: packs in `content/packs/` ship with the game. They load like installed packs, can be turned off, and cannot be deleted. An installed pack with the same id replaces one.
- Astralab packs: Packs screen > Browse > pick a `.astrapack` > Import Astralab pack. The importer reads `pack.json`, `content.json` and `images/`, and nothing in the file is run. It converts cards, pack keywords (with their abilities), emblems (they become temporary powers), card art, and a deck list `.txt` from the same folder (lines like `3x Name [card_id]`). Every champion card becomes a playable champion with a plain six-star path. Anything with no match in this engine is left out or approximated and listed in `import_report.txt` in the pack folder. Examples: Fleeting, passive abilities, castSpell, per-unit counters, and filtered journal counts. Undying becomes Deathless, and stats over 99 are lowered to 99.
- Command line: `godot --headless --path . -s tools/import_astralab.gd -- <pack.astrapack> <packs folder> [deck.txt]`.

## Drop-in art (0.26.1)
Any card, relic, power or adventure can get a picture without editing content: save it as `art/<kind>/<id with ":" as "--">.png` (or .jpg, .jpeg, .webp), where kind is cards, relics, powers or adventures. For example, `art/cards/base--veyra.png` or `art/relics/custom--my_relic.jpg`. The game looks in an `art` folder next to the exported .exe, then the project's `art/`, then `user://art`. A drop-in picture wins over a pack's `art.image`. Settings > Art > Reload art picks up new files. `tools/art/make_art_list.py` lists every name with a prompt for each, `tools/art/generate_art.py` makes them with ComfyUI on your own PC, and `tools/art/HOW_TO.md` explains the steps.

## Music in packs (2026-12-04)
Put .ogg files in your pack folder (for example `music/swamp_theme.ogg`) and list them in the pack's `music.json` with their composer and licence (see CONTENT_SCHEMA.md). Give a track `slots` to add it to a pool ("battle", "boss"...), or `regions` to make it the map music of adventures in that region. Your adventures can name tracks for any slot with `"music": {"map": "mypack:swamp_theme", "boss": "mypack:swamp_boss"}`, and a single battle can set `"music"` on its map node or encounter. Every loaded track appears on the Credits screen. Only use music you are allowed to share.
