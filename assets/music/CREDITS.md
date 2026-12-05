# Music credits

Every track in this folder is **CC0 1.0** (public domain dedication), checked on each track's OpenGameArt page on 2026-12-04. CC0 needs no attribution, but the composers are credited here and on the in-game Credits screen (main menu, bottom right).

Licence: https://creativecommons.org/publicdomain/zero/1.0/

Processing: re-encoded to Ogg Vorbis quality 1 (about 80 kbps, 44.1 kHz) to keep the repository small, after loudness was matched to about -16 LUFS. The boss track joins the piece's opening and loop parts into one file (the loop restarts at 39.724 s). Nothing else was edited.

Which track plays where is set in `content/base/music.json` (see CONTENT_SCHEMA.md, "music.json").

| File | Plays | Title | Composer | Source |
|---|---|---|---|---|
| `core/menu_main.ogg` | menu | Fantasy Orchestral Theme | Joth | https://opengameart.org/content/fantasy-orchestral-theme |
| `core/adventure_map.ogg` | map | Medieval: Exploration | RandomMind | https://opengameart.org/content/medieval-exploration |
| `core/battle_normal_a.ogg` | battle | Battle Theme A | cynicmusic | https://opengameart.org/content/battle-theme-a |
| `core/battle_normal_b.ogg` | battle | Medieval: Battle | RandomMind | https://opengameart.org/content/medieval-battle |
| `core/battle_boss.ogg` | boss | Boss Battle #2 [Symphonic Metal] | nene | https://opengameart.org/content/boss-battle-2-symphonic-metal |
| `core/battle_final_boss.ogg` | final boss | The Final Mega Boss | Umplix | https://opengameart.org/content/the-final-mega-boss |
| `core/stinger_victory.ogg` | victory | Medieval: Victory Theme | RandomMind | https://opengameart.org/content/medieval-victory-theme |
| `core/stinger_defeat.ogg` | defeat | Medieval: Defeat Theme | RandomMind | https://opengameart.org/content/medieval-defeat-theme |
| `core/shop.ogg` | shop | Medieval: The Old Tower Inn (loop version) | RandomMind | https://opengameart.org/content/medieval-the-old-tower-inn |
| `core/healer.ogg` | healer | Cathedral | Umplix | https://opengameart.org/content/cathedral-0 |
| `regional/region_frost.ogg` | Frostmere, Frost | Snowfall (looped version) | Kistol | https://opengameart.org/content/snowfall |
| `regional/region_haunted.ogg` | Haunted | Dark Forest Theme | cynicmusic | https://opengameart.org/content/dark-forest-theme |
| `regional/region_depths.ogg` | The Rift, Depths | JRPG - End Dungeon | HydroGene | https://opengameart.org/content/jrpg-end-dungeon |
| `regional/region_desert.ogg` | Desert | Desert theme | yd | https://opengameart.org/content/desert-theme |
| `regional/region_coast.ogg` | Coast | A sailor's chant | Thimras | https://opengameart.org/content/a-sailors-chant |
| `regional/region_war.ogg` | Ashfall Keep, War | War Theme (ver 2) | Spring Spring | https://opengameart.org/content/war-theme |
| `alternates/menu_a_legend_will_rise.ogg` | menu | A Legend Will Rise (Orchestral) | CodeManu | https://opengameart.org/content/a-legend-will-rise-orchestral |
| `alternates/menu_ubermensch_loop.ogg` | menu | Übermensch [Main Menu] (Epic Main Menu Theme ~ Loop) | CleytonKauffman | https://opengameart.org/content/epic-main-menu-theme-loop |
| `alternates/map_once_upon_a_time.ogg` | map | Once Upon a Time (loop) | TAD | https://opengameart.org/content/once-upon-a-time-loop |
| `alternates/map_treasure_hunter.ogg` | map | Treasure Hunter | TAD | https://opengameart.org/content/treasure-hunter |
| `alternates/battle_determined_pursuit.ogg` | battle, boss | Determined Pursuit (epic orchestra loop) | Emma_MA | https://opengameart.org/content/determined-pursuit-epic-orchestra-loop |
| `alternates/battle_swordfight.ogg` | battle | Swordfight | Kistol | https://opengameart.org/content/swordfight |
| `alternates/boss_fall_of_nightmares.ogg` | boss | Fall of Nightmares [Epic, Orchestral] | nene | https://opengameart.org/content/fall-of-nightmares-epic-orchestral |
| `alternates/stinger_victory_fanfare.ogg` | victory | Victory Fanfare Short | cynicmusic | https://opengameart.org/content/victory-fanfare-short |
| `alternates/shop_market_day.ogg` | shop | Medieval: Market Day (loop version) | RandomMind | https://opengameart.org/content/medieval-market-day |
| `alternates/healer_a_fallen_dawn.ogg` | healer | A Fallen Dawn | Umplix | https://opengameart.org/content/a-fallen-dawn |
| `alternates/healer_lament.ogg` | healer | Fantasy: Lament for a Warrior's Soul (reupload) | RandomMind | https://opengameart.org/content/fantasy-lament-for-a-warriors-soul |
| `alternates/region_dark_shrine.ogg` | Haunted | Dark Shrine Loop | qubodup (remix of yd's "Shrine") | https://opengameart.org/content/dark-shrine-loop |

## Region music batch 1 (2026-12-05)

Built by `tools/music/region_music.py` (downloads each piece, matches loudness to -16 LUFS, Ogg Vorbis quality 0, 44.1 kHz stereo) into `regions/`, listed in `content/base/music/regions.json`. Every piece is **CC0 1.0** on OpenGameArt (licence checked on each page on 2026-12-05); nothing was edited apart from loudness and encoding. A region's map tracks play on its adventure maps; its battle tracks take every other normal battle there, and battles outside adventures use the enemy champion's region. Phones get mono 32 kbps copies of all music (tools/android/stage_project.py).

| File | Region, plays | Title | Composer | Source |
|---|---|---|---|---|
| `regions/crimson_reach_map.ogg` | Crimson Reach, map | Gladiator's Lament - Epic Tragic Music | Sorth | https://opengameart.org/content/gladiators-lament-epic-tragic-music |
| `regions/crimson_reach_battle.ogg` | Crimson Reach, battle | Bloody Tribute | Eldritch Grim | https://opengameart.org/content/bloody-tribute |
| `regions/iron_dominion_battle.ogg` | Iron Dominion, battle | Some Militaristic Tune | Spring Spring | https://opengameart.org/content/some-militaristic-tune |
| `regions/gearhaven_map.ogg` | Gearhaven, map | Clocktower / Clockwise / Clockwork / Time Passing / Loop | KiluaBoy | https://opengameart.org/content/clocktower-clockwise-clockwork-time-passing-loop |
| `regions/gearhaven_battle.ogg` | Gearhaven, battle | Steampunk music | bertsz | https://opengameart.org/content/steampunk-music |
| `regions/cinderholt_map.ogg` | Cinderholt, map | Ambience of a Fallen Age (Entering the Volcano) | Umplix | https://opengameart.org/content/ambience-of-a-fallen-age |
| `regions/cinderholt_battle.ogg` | Cinderholt, battle | The Fire Dragon (loop) | Umplix | https://opengameart.org/content/the-fire-dragon |
| `regions/hollowfen_map.ogg` | Hollowfen, map | Lanterns in the Hollowed Forest (loop) | Tsorthan Grove | https://opengameart.org/content/lanterns-in-the-hollowed-forest |
| `regions/saltspire_map.ogg` | Saltspire, map | Merchants and Sea Salt | NBJDLukasAbsolut | https://opengameart.org/content/merchants-and-sea-salt |
| `regions/starweald_map.ogg` | Starweald, map | Harmony in the Mists (loop) | Tsorthan Grove | https://opengameart.org/content/harmony-in-the-mists |
| `regions/starweald_battle.ogg` | Starweald, battle | Fantasy Choir 2 | cesisco | https://opengameart.org/content/fantasy-choir-3-orchestral-pieces |
| `regions/thornwild_map.ogg` | Thornwild, map | Beautiful Forest [Orchestra] | nene | https://opengameart.org/content/beautiful-forest-orchestra |
| `regions/thornwild_battle.ogg` | Thornwild, battle | Celtic Loop | stereoscopic | https://opengameart.org/content/celtic-loop |
| `regions/starfall_map.ogg` | The Starfall, map | Galactic Temple | yd | https://opengameart.org/content/galactic-temple |
| `regions/starfall_battle.ogg` | The Starfall, battle | Hunter-class Lifeform | vitalezzz | https://opengameart.org/content/hunter-class-lifeform |
| `regions/moonward_map.ogg` | The Moonward Isles, map | Orient Peace Valley | Tozan | https://opengameart.org/content/orient-peace-valley |
| `regions/moonward_battle.ogg` | The Moonward Isles, battle | Boss_Koto | G_P | https://opengameart.org/content/bosskoto |
| `regions/hikari_map.ogg` | Hikari Academy, map | School day (Sun) | KiluaBoy | https://opengameart.org/content/school-day-rain-sun-loop |
| `regions/hikari_battle.ogg` | Hikari Academy, battle | Determination - Anime Style Music | HydroGene | https://opengameart.org/content/determination-anime-style-music |
| `regions/ashfall_map.ogg` | The Ashfall Frontier, map | Wild West Music: Desert Theme | Umplix | https://opengameart.org/content/wild-west-music |
| `regions/ashfall_battle.ogg` | The Ashfall Frontier, battle | Wild West Music: The Cowboy's Theme | Umplix | https://opengameart.org/content/wild-west-music |
| `regions/gaslit_map.ogg` | The Gaslit Veil, map | Apparitions Ball | Bobjt | https://opengameart.org/content/apparitions-ball |
| `regions/gaslit_battle.ogg` | The Gaslit Veil, battle | Barely a Fleshwound (dark version) | iamoneabe | https://opengameart.org/content/barely-a-fleshwound |
| `regions/necropolis_map.ogg` | The Gilded Necropolis, map | Desert Mystic 2 | PolygonDan | https://opengameart.org/content/desertmystic-dynastic-egyptian-theme-cc0 |
| `regions/necropolis_battle.ogg` | The Gilded Necropolis, battle | Hidden Temple | Eldritch Grim | https://opengameart.org/content/hidden-temple |

Older tracks given a region as well: Dark Forest Theme and Dark Shrine Loop (Hollowfen), A sailor's chant (Saltspire), Desert theme (The Gilded Necropolis), War Theme (Iron Dominion).
