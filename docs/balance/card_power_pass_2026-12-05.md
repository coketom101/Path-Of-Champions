# Card power pass (2026-12-05)

Made by `tools/card_power_pass.py` with the curve in `tools/card_curve.py`. Ratio = card score / curve for its cost and type
(1.0 = the median player card). Player cards under 0.8 were lifted to about 0.88; enemy deck lists over 0.95 x the
champions' starting decks swapped their strongest cards for weaker ones.

## Player cards (134)

| Card | Name | Type | Ratio before -> after | Change |
|---|---|---|---|---|
| base:ranger | Marsh Ranger | unit | 0.74 -> 0.88 | +1 Health |
| base:ward | Glass Ward | spell | 0.63 -> 0.85 | cost -1 |
| base:siphon | Siphon | spell | 0.79 -> 1.06 | numbers +1 |
| base:smith | Hollow Smith | unit | 0.75 -> 0.98 | +1 Power, +1 Health |
| base:acolyte | Hourglass Acolyte | unit | 0.74 -> 0.88 | +1 Health |
| base:archive | Dust Archive | landmark | 0.70 -> 0.81 | countdown -1 |
| base:shrine | Mending Shrine | landmark | 0.47 -> 1.03 | numbers +1, cost -1 |
| base:demolish | Demolish | spell | 0.71 -> 0.97 | cost -1 |
| base:hush | Hush | spell | 0.71 -> 0.97 | cost -1 |
| base:homeward | Homeward | spell | 0.71 -> 0.97 | cost -1 |
| base:abyss_lurker | Abyss Lurker | unit | 0.69 -> 0.92 | +1 Power, +1 Health |
| base:temple_guard | Temple Guard | unit | 0.74 -> 0.88 | +1 Health |
| base:ram_charger | Ram Charger | unit | 0.69 -> 0.92 | +1 Health x2 |
| base:static_burst | Static Burst | spell | 0.57 -> 1.13 | numbers +1 |
| base:tinker_bench | Tinker's Bench | landmark | 0.52 -> 0.89 | countdown -1, cost -1 |
| base:broadside | Broadside | spell | 0.58 -> 0.94 | numbers +1 |
| base:mountain_herb | Mountain Herb | spell | 0.65 -> 0.82 | numbers +1 |
| base:summit_dojo | Summit Dojo | landmark | 0.45 -> 0.93 | numbers +1, countdown -1 |
| base:prideful_strike | Prideful Strike | spell | 0.55 -> 0.86 | numbers +1 |
| base:assimilate | Assimilate | spell | 0.65 -> 1.29 | numbers +1 |
| base:war_howl | War Howl | spell | 0.64 -> 0.85 | numbers +1 |
| base:trial_pit | Trial Pit | landmark | 0.66 -> 1.32 | numbers +1 |
| base:oathstone_golem | Oathstone Golem | unit | 0.56 -> 0.80 | +1 Health x3 |
| base:tidepool_mimic | Tidepool Mimic | unit | 0.75 -> 0.98 | +1 Power, +1 Health |
| base:reed_stalker | Reed Stalker | unit | 0.69 -> 0.92 | +1 Health x2 |
| base:wild_conjuring | Wild Conjuring | spell | 0.60 -> 0.81 | cost -1 |
| base:haggle | Haggle | spell | 0.71 -> 0.86 | cost -1 |
| base:quench | Quench | spell | 0.79 -> 1.18 | numbers +1 |
| base:hearthsteel_hammer | Hearthsteel Hammer | equipment | 0.78 -> 1.09 | +1 Power |
| base:glimpse | Glimpse | spell | 0.52 -> 1.04 | numbers +1 x2 |
| base:twin_bolt | Twin Bolt | spell | 0.79 -> 1.29 | numbers +1 |
| base:spirit_call | Spirit Call | spell | 0.53 -> 0.96 | numbers +1 |
| base:wild_stampede | Wild Stampede | spell | 0.70 -> 1.41 | numbers +1 |
| base:blot_out | Blot Out | spell | 0.54 -> 0.92 | cost -1 x2 |
| base:lost_chapter | Lost Chapter | spell | 0.78 -> 0.94 | cost -1 |
| base:beacon_spire | Beacon Spire | landmark | 0.41 -> 0.82 | numbers +1 |
| base:burn_the_notes | Burn the Notes | spell | 0.70 -> 0.93 | numbers +1 |
| base:glint_dart | Glint Dart | spell | 0.67 -> 1.35 | numbers +1 |
| base:shatterlight | Shatterlight | spell | 0.69 -> 1.27 | numbers +1 |
| base:facet_ward | Facet Ward | spell | 0.79 -> 0.94 | numbers +1 |
| base:swarming_bite | Swarming Bite | spell | 0.68 -> 0.86 | cost -1 |
| base:sleight_of_hand | Sleight of Hand | spell | 0.75 -> 0.95 | cost -1 |
| base:grand_heist | Grand Heist | spell | 0.70 -> 0.80 | cost -1 |
| base:stoke | Stoke | spell | 0.69 -> 1.04 | numbers +1 |
| base:let_it_roar | Let It Roar | spell | 0.50 -> 0.82 | cost -1 x2 |
| base:anvil_oath | Anvil Oath | spell | 0.73 -> 1.47 | numbers +1 |
| base:verdant_rite | Verdant Rite | spell | 0.78 -> 1.56 | numbers +1 |
| base:heir_of_the_fallen | Heir of the Fallen | unit | 0.75 -> 0.98 | +1 Power, +1 Health |
| base:starlit_witness | Starlit Witness | unit | 0.57 -> 0.92 | +1 Power, +1 Health, +1 Power |
| base:pocket_sage | Pocket Sage | unit | 0.74 -> 0.88 | +1 Power |
| base:grieving_blade | Grieving Blade | unit | 0.74 -> 0.88 | +1 Power |
| base:briar_coat | Briar Coat | spell | 0.57 -> 0.85 | numbers +1 |
| base:smoke_reader | Smoke Reader | unit | 0.76 -> 0.91 | +1 Health |
| base:runeblade_novice | Runeblade Novice | unit | 0.74 -> 0.88 | +1 Health |
| base:blood_feud | Blood Feud | spell | 0.57 -> 1.13 | numbers +1 |
| base:cinder_scholar | Cinder Scholar | unit | 0.76 -> 0.99 | +1 Power, +1 Health |
| base:hammerfall | Hammerfall | spell | 0.48 -> 0.56 | cost -1 |
| base:undying_forge | The Undying Forge | landmark | 0.75 -> 1.50 | numbers +1 |
| base:cinderfist_raider | Cinderfist Raider | unit | 0.76 -> 0.91 | +1 Health |
| base:flare_up | Flare Up | spell | 0.63 -> 1.05 | numbers +1 |
| base:cinder_spirit | Cinder Spirit | unit | 0.57 -> 0.98 | +1 Health x2 |
| base:thorned_gauntlet | Thorned Gauntlet | equipment | 0.80 -> 1.02 | +1 Power |
| base:hailstone_slinger | Hailstone Slinger | unit | 0.76 -> 0.91 | +1 Health |
| base:glacier_ox | Glacier Ox | unit | 0.74 -> 0.92 | +1 Health x2 |
| base:glacier_shield | Glacier Shield | equipment | 0.54 -> 0.89 | +1 Health x2 |
| base:brass_turret | Brass Turret | unit | 0.71 -> 0.86 | +1 Power x3 |
| base:chain_spark | Chain Spark | spell | 0.64 -> 0.93 | numbers +1 |
| base:grand_orrery | The Grand Orrery | landmark | 0.66 -> 0.80 | numbers +1, countdown -1 |
| base:pressure_cannon | Pressure Cannon | unit | 0.77 -> 0.89 | +1 Power x3 |
| base:gauntlet_thrown | Gauntlet Thrown | spell | 0.67 -> 0.81 | numbers +1 |
| base:iron_discipline | Iron Discipline | spell | 0.78 -> 1.56 | numbers +1 |
| base:bilge_rat | Bilge Rat | unit | 0.74 -> 0.95 | +1 Health |
| base:abyssal_diver | Abyssal Diver | unit | 0.63 -> 0.93 | +1 Power, +1 Health |
| base:wash_overboard | Wash Overboard | spell | 0.78 -> 0.94 | cost -1 |
| base:raid_the_hold | Raid the Hold | spell | 0.75 -> 0.95 | cost -1 |
| base:smugglers_cove | Smugglers' Cove | landmark | 0.62 -> 0.91 | cost -1 |
| base:grappling_hook | Grappling Hook | equipment | 0.80 -> 1.02 | +1 Power |
| base:mirror_pool | The Mirror Pool | landmark | 0.54 -> 1.08 | numbers +1 |
| base:bramble_shrew | Bramble Shrew | unit | 0.73 -> 0.94 | +1 Health |
| base:bramble_snare | Bramble Snare | spell | 0.76 -> 0.95 | numbers +1 |
| base:raise_the_hall | Raise the Hall | spell | 0.79 -> 1.06 | cost -1 |
| base:antler_mask | Carved Antler Mask | equipment | 0.71 -> 0.89 | +1 Power |
| base:gnarlwood_sentinel | Gnarlwood Sentinel | unit | 0.75 -> 0.94 | +1 Health x2 |
| base:minor_fall | Minor Fall | spell | 0.64 -> 0.93 | numbers +1 |
| base:summit_horn | Summit Horn | spell | 0.71 -> 0.86 | cost -1 |
| base:cairn_echo | Cairn Echo | unit | 0.41 -> 1.02 | +1 Health, +1 Power, +1 Health |
| base:stonebloom | Stonebloom | landmark | 0.69 -> 1.05 | countdown -1, cost -1 |
| base:ledger_of_years | Ledger of Years | spell | 0.68 -> 0.86 | cost -1 |
| base:interest_due | Interest Due | spell | 0.68 -> 0.86 | cost -1 |
| base:fray_the_edges | Fray the Edges | spell | 0.68 -> 0.86 | cost -1 |
| base:bathhouse_orderly | Bathhouse Orderly | unit | 0.79 -> 0.90 | +1 Power |
| astra_elight:elight_cathedral | Cathedral of Eternal Light | landmark | 0.68 -> 0.81 | cost -1 |
| astra_elight:elight_divine_blessing | Divine Blessing | spell | 0.42 -> 0.84 | numbers +1 |
| astra_elight:elight_light | Light Unending | spell | 0.62 -> 0.88 | numbers +1, cost -1 |
| astra_elight:elight_mark | Mark of Judgement | spell | 0.68 -> 0.94 | numbers +1 |
| astra_elight:elight_retribution | Holy Retribution | spell | 0.75 -> 1.06 | numbers +1 |
| astra_elight:elight_throne | Throne of Judgement | landmark | 0.68 -> 0.94 | cost -1 x2 |
| astra_torment:torment_acolyte | Torment Acolyte | unit | 0.65 -> 1.06 | +1 Health, +1 Power |
| astra_torment:torment_throne | Throne of Torment | landmark | 0.74 -> 0.81 | numbers +1 |
| beyond:starlight_relay | Starlight Relay | spell | 0.62 -> 0.95 | cost -1 x2 |
| beyond:probe_technician | Probe Technician | unit | 0.77 -> 0.89 | +1 Power |
| beyond:study_chamber | Study Chamber | landmark | 0.74 -> 1.11 | numbers +1 |
| beyond:parry_and_riposte | Parry and Riposte | spell | 0.64 -> 0.95 | numbers +1, cost -1 |
| beyond:dojo_of_still_rain | Dojo of Still Rain | landmark | 0.53 -> 0.91 | numbers +1, cost -1 |
| beyond:blossom_dancer | Blossom Dancer | unit | 0.78 -> 0.98 | +1 Health |
| beyond:garden_keeper | Garden Keeper | unit | 0.78 -> 0.90 | +1 Power |
| beyond:thousand_petal_storm | Thousand-Petal Storm | spell | 0.72 -> 0.84 | cost -1 |
| beyond:shuriken_flurry | Shuriken Flurry | spell | 0.63 -> 0.85 | cost -1 |
| beyond:moonless_hideout | Moonless Hideout | landmark | 0.58 -> 1.16 | numbers +1 |
| beyond:release_the_seal | Release the Seal | spell | 0.71 -> 0.86 | cost -1 |
| beyond:hall_of_sealed_cards | Hall of Sealed Cards | landmark | 0.37 -> 0.98 | numbers +1, cost -1 |
| beyond:all_together_now | All Together Now! | spell | 0.70 -> 0.94 | numbers +1 |
| beyond:beam_of_dawn | Beam of Dawn | spell | 0.74 -> 0.96 | numbers +1 |
| beyond:dawn_observatory | Dawn Observatory | landmark | 0.70 -> 1.03 | cost -1 |
| beyond:transformation_device | Transformation Device | spell | 0.79 -> 1.06 | cost -1 |
| beyond:thrown_gauntlet | Thrown Gauntlet | spell | 0.71 -> 0.97 | cost -1 |
| beyond:shirasagi_dojo | Shirasagi Dojo | landmark | 0.37 -> 0.98 | numbers +1, cost -1 |
| beyond:ammunition_wagon | Ammunition Wagon | landmark | 0.66 -> 0.96 | cost -1 |
| beyond:marshals_office | Marshal's Office | landmark | 0.42 -> 0.83 | numbers +1 |
| expansion1:double_or_nothing | Double or Nothing | spell | 0.77 -> 0.94 | cost -1 |
| expansion1:call_of_the_twins | Call of the Twins | spell | 0.75 -> 0.95 | cost -1 |
| expansion1:salve_seal | Salve Seal | spell | 0.42 -> 0.85 | numbers +1, cost -1 |
| expansion1:spare_cog | Spare Cog | spell | 0.52 -> 1.04 | numbers +1 |
| expansion1:clockspring | Clockspring | spell | 0.71 -> 0.86 | cost -1 |
| expansion1:bead_stringer | Bead-Stringer | unit | 0.74 -> 0.88 | +1 Health |
| expansion1:lucky_hound | Lucky Hound | unit | 0.69 -> 0.92 | +1 Health, +1 Power |
| expansion1:wisp_herder | Wisp Herder | unit | 0.77 -> 0.89 | +1 Power |
| expansion1:shatterpoint | Shatterpoint | spell | 0.68 -> 0.91 | numbers +1 |
| expansion1:hall_of_mirrors | Hall of Mirrors | landmark | 0.70 -> 1.40 | numbers +1 |
| expansion1:avalanche_horn | Avalanche Horn | spell | 0.65 -> 0.89 | cost -1 |
| expansion1:sheepshank_snare | Sheepshank Snare | spell | 0.71 -> 0.97 | cost -1 |
| expansion1:anchor_line | Anchor Line | unit | 0.72 -> 0.88 | +1 Power, +1 Health |
| expansion1:bowline_drill | Bowline Drill | spell | 0.43 -> 0.85 | numbers +1, Knotted +1|+1 |
| expansion1:deckhand_twins | Deckhand Pair | unit | 0.59 -> 0.88 | +1 Health, +1 Power |

## Enemy deck lists (332 swaps in 52 lists)

| List | Swaps |
|---|---|
| adventures.json/base:adv_rift_below/b2 | 3 |
| adventures.json/base:adv_rift_below/d1 | 6 |
| adventures.json/base:adv_undercity/a2 | 2 |
| adventures.json/base:adv_undercity/f2 | 1 |
| adventures/adventures_batch3.json/base:adv_blood_pits/a1 | 7 |
| adventures/adventures_batch3.json/base:adv_blood_pits/b1 | 10 |
| adventures/adventures_batch3.json/base:adv_blood_pits/d2 | 11 |
| adventures/adventures_batch3.json/base:adv_blood_pits/e2 | 6 |
| adventures/adventures_batch3.json/base:adv_blood_pits/h1 | 11 |
| adventures/adventures_batch3.json/base:adv_deep_forge/a1 | 4 |
| adventures/adventures_batch3.json/base:adv_deep_forge/b2 | 6 |
| adventures/adventures_batch3.json/base:adv_deep_forge/c2 | 10 |
| adventures/adventures_batch3.json/base:adv_deep_forge/e2 | 3 |
| adventures/adventures_batch3.json/base:adv_hollowfen_vigil/a1 | 1 |
| adventures/adventures_batch3.json/base:adv_hollowfen_vigil/b1 | 7 |
| adventures/adventures_batch3.json/base:adv_hollowfen_vigil/c2 | 1 |
| adventures/adventures_batch3.json/base:adv_hollowfen_vigil/e2 | 4 |
| adventures/adventures_batch3.json/base:adv_hollowfen_vigil/f2 | 1 |
| adventures/adventures_batch3.json/base:adv_iron_march/a1 | 11 |
| adventures/adventures_batch3.json/base:adv_iron_march/b1 | 7 |
| adventures/adventures_batch3.json/base:adv_iron_march/e1 | 9 |
| adventures/adventures_batch3.json/base:adv_iron_march/e2 | 8 |
| adventures/adventures_batch3.json/base:adv_iron_march/h2 | 11 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/a1 | 12 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/a2 | 5 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/b1 | 8 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/d1 | 7 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/d2 | 1 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/g1 | 9 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/g2 | 3 |
| adventures/adventures_batch3.json/base:adv_nightmare_gauntlet/i1 | 11 |
| adventures/adventures_batch3.json/base:adv_nightmare_hollowfen/a1 | 1 |
| adventures/adventures_batch3.json/base:adv_nightmare_hollowfen/b1 | 7 |
| adventures/adventures_batch3.json/base:adv_nightmare_hollowfen/c2 | 1 |
| adventures/adventures_batch3.json/base:adv_nightmare_hollowfen/e2 | 4 |
| adventures/adventures_batch3.json/base:adv_nightmare_hollowfen/f2 | 1 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/a1 | 7 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/a2 | 2 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/c1 | 3 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/c2 | 11 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/e2 | 5 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/f1 | 5 |
| adventures/adventures_batch3.json/base:adv_saltspire_shallows/f2 | 2 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/a1 | 12 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/a2 | 6 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/c1 | 10 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/d2 | 10 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/e2 | 12 |
| adventures/adventures_batch3.json/base:adv_starweald_observatory/f1 | 10 |
| adventures/adventures_batch3.json/base:adv_thornwild_ramble/a1 | 8 |
| adventures/adventures_batch3.json/base:adv_thornwild_ramble/c2 | 7 |
| adventures/adventures_batch3.json/base:adv_thornwild_ramble/d2 | 12 |
