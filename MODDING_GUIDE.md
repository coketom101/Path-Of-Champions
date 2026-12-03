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

Not yet available: separate custom packs, enable/disable, import/export, the in-game studio.
