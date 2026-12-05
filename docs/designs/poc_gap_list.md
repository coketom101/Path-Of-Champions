# Path of Champions systems: what we still miss for solo play

Written 2026-12-04 by the "missing features" thread. Sources: public wiki and patch-history pages for the official
mode (encounters, patch history 2024 and 2025, weekly adventures, monthly challenges, currencies), Riot's support
guides and fan guides, read for *how the systems work*. Nothing here copies names, text, numbers or art: every
system we build is our own design with our own names, and every number lives in config.

## Already in our game
Stars 1-6 with bonus stars and variants, two level-ups and level paths, relics with ranks and loadouts, card items,
192 adventure powers with prerequisites/exclusions/stacking, Weekly Cache, world adventures with checkpoints,
duplicate relics to fragments, two-version upgrade choices, 12 modes (daily, weekly, monthly trial, Nightmare of the
week, boss rush, endless, draft, double, trials), quests/legend/achievements, Nightmare scaling, enemy stop effects,
the standard opening and mid-boss, healers, shops (cards, powers, items, upgrades, removal), removal, upgrade and
treasure stops, secret stops, rerolls, revives, support champions, champion item stops.

## Gaps found, ranked by benefit to single-player play

| # | System (how the official mode does it) | Our version | Status |
|---|---|---|---|
| 1 | **Stop rarity**: non-battle stops come as common, rare or epic; rarer ones pay better. | Stop tiers (common/rare/epic) on any reward stop: more options, a higher minimum rarity, extra gold. Shown as a gem on the map. Tier table in `content/base/stops.json`. | Built |
| 2 | **Merchant stops with services**: buy reroll tokens at a doubling price, buy a revive, sell a follower for gold, sell or cut every copy of a card, copy a card, trade a power for a higher-rarity one, pay Nexus health for a power or an item. | Trader stops (node type `trader`): each trader is a content entry with a list of services, prices in gold or Nexus health, and price growth per use. 10 original traders. | Built |
| 3 | **Event stops with real choices**: optional "fight for a power" battles, gambles, options that need something (a region, gold, a relic), regional event pools. | Event options gain `requires`, weighted `outcomes` (chance), `fight` (an optional battle for a reward), and `flags` that open secret stops later on the map. A regional event library generated maps draw from. | Built |
| 4 | **Cursed wares**: cheap cards that carry a harmful item. | Burden items (drawback items such as +1 cost) sold cheap by one trader. | Built |
| 5 | **First victory rewards** per champion and adventure. | `first_win` block in each reward profile (economy.json), paid once per champion per adventure. | Built |
| 6 | **Early-loss consolation**: lose a run before your first win and the next run starts with a free power choice. | Comeback boon: config `comeback` in economy.json; next run with that champion has a rerollable common power choice to claim from the map. | Built |
| 7 | **Champion campaigns**: each champion has a short story path of adventures, later legs unlock with stars, the second leg gives an exclusive reward. | Champion Journeys: four legs per champion (story lines, star requirements, first-clear rewards), built from a default template by region and difficulty, overridable per champion. Champion page shows the journey. | Built |
| 8 | **Revive at full health** (official mode changed this in 2024). | Ours retried at the Nexus you had before the battle. Now the reward profile switch `revive_full_health` (on by default) restarts at full health. | Built |
| 9 | **Runes** (2025): perks bought with a currency and bound to a champion after its third star; a legendary tier. | Champion Marks: slot opens at 3 stars, marks bought once with stardust and gemstones and bound to any champion, great marks need 6 stars. | Built |
| 10 | **Items on every copy**: the official mode puts a bought item on all copies of the card. | Reward-profile switch `item_scope` ("card" = ours today, "all_copies"). Off by default so balance does not move. | Built |
| 11 | **Glory store** (2025): a store for high-level play currency where you choose the region of what you buy. | Our Weekly Cache and quests already cover this; not planned. | Skipped |
| 12 | **Challenge XP** for monthly challenges and weekly nightmares. | Our legend levels already count these. | Skipped |
| 13 | **Event campaigns** (limited-time story adventures). | Our modes rotate locally; journeys cover the story side. | Skipped |
| 14 | **Seventh star** (2025, runes). | Stays at six stars plus bonus stars; marks give the extra growth. | Skipped |

## Open questions for Thomas
- Items on every copy (row 10) changes balance a lot. It ships as an option, off by default. Turn it on by default?
- Journeys use existing adventures as their legs. Should each champion get hand-written story text later? (The
  first version writes short lines from the champion's region, homeland and playstyle.)
- Champion Marks (row 9): answered 2026-12-05. Every champion now has a mark of its own with its own effect
  (tools/champion_marks.py); the 12 shared marks are no longer sold.
- Mark prices: a champion's own mark costs 200 stardust + 50 gemstones (cheaper than the old 300 + 80, since each
  champion needs its own). Tell me if that feels slow.
