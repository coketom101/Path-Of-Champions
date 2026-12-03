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

## In-game studio (0.8)
Main menu > Studio. Everything you make goes into your own pack at `user://packs/custom` (Windows: `%APPDATA%/Godot/app_userdata/Path of Champions - Offline Edition/packs/custom`). Ids start with `custom:`.
- Tabs: Cards, Powers, Relics, Decks, Battles, Champions. Search, cost/type/rarity chips, the dashed + tile (new), Duplicate (also copies base content into your pack), Delete.
- Rule builder: each ability is TRIGGER -> ONLY IF (conditions) -> EFFECTS -> LIMITS (per round / per battle / per adventure). Any number can be switched to an Expression such as `{"count":"allies"}` or `{"add":[1,{"round":true}]}`.
- Preview shows the drawn card, the generated rules text and any problems. Undo/Redo cover every change (100 steps).
- Save pack validates and reloads the game's content. Playtest: a card gets a test battle (6 copies in a basic deck); a battle starts as configured.
- Export writes one JSON file (`{"format":"poc-pack", "content":{...}}`); Import adds entries from such a file after validating each one. Only `custom:` ids are accepted, base content cannot be overwritten, and nothing in a pack is ever run as code.

Not yet available: several packs, enable/disable, pack versions and dependencies, constellation and adventure map editors.
