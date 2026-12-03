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
Not yet available: separate custom packs, enable/disable, import/export, the in-game studio.
