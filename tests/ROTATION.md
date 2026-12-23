# BazDPS offline rotation lab

See the [additional class plans](CLASSES.md) for 19 builds and their separate numerical comparisons. See the [Mage reference workflow](MAGE.md) for specialization decisions, additional comparisons and class implementation steps.

From the BazDPS checkout, run Python with the same Lupa Lua 5.1 dependency as the tests.

    python -B tests/simulate.py all
    python -B tests/simulate.py mage --focus sustained
    python -B tests/simulate.py mage --seconds 60 --compare 116 --csv mage.csv
    python -B tests/simulate.py rogue --compare "Sinister Strike"
    python -B tests/benchmark.py --check
    python -B tests/run.py

Each run starts a fresh Lua client fixture with no bars. The simulator reads the center icon drawn by Rotation.lua. A dim or missing icon waits. The comparison uses the same spellbook and target with a custom single-target list. Put one or more IDs or spell names in the list, highest priority first. A custom list bypasses the class rules, so a first entry with no cooldown can crowd out later ones.

## Offline comparison matrix

Target patch **WoW Forever 1.60.1**, including all numeric sub-builds. No measured player results or matching public logs were used. [WoWSims Forever](https://www.wowsims.com/forever/) listed 1.60.1.71139 during review. That build is eligible for comparison with 1.60.1.71619. No external simulation results have been imported. Check spell ranks, gear, talents and encounter assumptions before comparing results. Forever spell pages establish starting values without certifying the exact build.

[Baseline CSV](rotation-baseline.csv) covers 20 profiles, two damage focuses and four durations (10, 30, 60 and 180 seconds). Run `python -B tests/benchmark.py` to print a fresh CSV. Review changes before replacing the baseline. The check flags lower DPS, lower damage per resource or greater idle time, even for legitimate tradeoffs. It protects reproducibility, not accuracy. Compare the same build and resource type only.

* Nine level 10 fixtures restrict the book to the first ranks in [rank-one.json](rank-one.json). These are partial spellbooks. Starting mana is 300 with 2 per second. Percentage costs assume 200 base mana. Rogue energy and Warrior rage use simplified regeneration. Weapon damage, seal bonus, pet swings and resource pools are illustrative. Heroic Strike adds damage immediately with a two-second lockout. Eviscerate uses a linear point model.
* Eight level 60 fixtures use synthetic costs, ranks, equipment and damage for stress testing. Their level labels identify scenarios. Level alone never scales a spell. The individual spellbooks and inputs define the builds. No class rankings can be inferred.
* Three level 20 Mage cases cover the reference below and two illustrative talent builds with a 0.2 second cast reduction, 15 spell power, 4 mana per second and 5% crit. Coefficients for Frostbolt, Fireball, each missile and Fire Blast are 0.706, 0.857, 0.286 and 0.429 respectively. The fire preference is a heuristic.
* The two talent examples and level 60 cases use 4% miss and 3% resistance as average reductions. Crit adds half damage on direct hits, channels and swings. Periodic damage never crits here. These multipliers affect damage only. No random proc, travel, latency, pushback, movement or aggro model is assumed. Auto and pet swings run at fixed intervals. Efficiency includes those swings. Idle measures time with no suggested attack outside casts and global cooldowns, sampled at quarter-second intervals. A channel clipped by the time limit retains completed ticks.
* The matrix uses one stationary target with constant health so the helper cannot see the benchmark timer. Separate Lua tests exercise falling health, switching targets, area mode, movement, interrupt and survival prompts. The forecast applies projected costs, combo points, periodic effects and cooldown exclusions for up to two actions. It assumes constant range, no regeneration, no new procs and no cooldown recovery during the forecast. A channel without known duration or missing cost information can shorten it.
* Automatic encounter selection checks hostile players, boss units and instance status. Override it for unusual encounters. A six-second health history resets on healing and target changes. A minimum one-second decline is required. Short fights skip periodic setup below four seconds, or seven for trash. PvP raises the defensive threshold to 50%. Spell usability and learned abilities reflect builds across classes. Direct talent rank comparisons currently cover Improved Fireball and Improved Frostbolt. Custom lists keep their order and skip automatic class rules.

Rank-one sources from Wowhead Forever include [heroic strike](https://www.wowhead.com/forever/spell=78/heroic-strike), [frostbolt](https://www.wowhead.com/forever/spell=116/frostbolt), [fireball](https://www.wowhead.com/forever/spell=133/fireball), [corruption](https://www.wowhead.com/forever/spell=172/corruption), [lightning bolt](https://www.wowhead.com/forever/spell=403/lightning-bolt), [smite](https://www.wowhead.com/forever/spell=585/smite), [shadow word pain](https://www.wowhead.com/forever/spell=589/shadow-word-pain), [shadow bolt](https://www.wowhead.com/forever/spell=686/shadow-bolt), [rend](https://www.wowhead.com/forever/spell=772/rend), [sinister strike](https://www.wowhead.com/forever/spell=1752/sinister-strike), [serpent sting](https://www.wowhead.com/forever/spell=1978/serpent-sting), [eviscerate](https://www.wowhead.com/forever/spell=2098/eviscerate), [fire blast](https://www.wowhead.com/forever/spell=2136/fire-blast), [arcane shot](https://www.wowhead.com/forever/spell=3044/arcane-shot), [arcane missiles](https://www.wowhead.com/forever/spell=5143/arcane-missiles), [wrath](https://www.wowhead.com/forever/spell=5176/wrath), [flame shock](https://www.wowhead.com/forever/spell=8050/flame-shock), [moonfire](https://www.wowhead.com/forever/spell=8921/moonfire), [judgement](https://www.wowhead.com/forever/spell=20271/judgement), [seal of righteousness](https://www.wowhead.com/forever/spell=21084/seal-of-righteousness).

## First calibration pass

The Mage example assumes level 20 and 1,081 starting mana from the player frame. Each family maps to a learned rank so both a rank-one priority ID and the actual rank ID work. Values come from the Forever tooltips and use the midpoint for direct damage ranges. These are baseline estimates before talents or gear. The higher-level non-Mage cases use synthetic values.

| Spell | Damage | Time | Mana |
| --- | --- | --- | --- |
| [Frostbolt 7322](https://www.wowhead.com/forever/spell=7322/frostbolt) | 73.2 mean, 7 s slow | 2.6 s | 65 |
| [Arcane Missiles 5144](https://www.wowhead.com/forever/spell=5144/arcane-missiles) | [39 per missile](https://www.wowhead.com/forever/spell=7269/arcane-missiles) each second | 4 s | 140 |
| [Fireball 3140](https://www.wowhead.com/forever/spell=3140/fireball) | 80.5 mean plus 3 every 2 s for 8 s | 3 s | 95 |
| [Fire Blast 2137](https://www.wowhead.com/forever/spell=2137/fire-blast) | 63 mean | Instant, 8 s cooldown | 75 |

The reference case uses one stationary target, full starting mana, no regeneration, a fixed 1.5 s global cooldown and no misses, resists, crits or travel time. The simulator counts channel ticks through the time limit and charges their full cost up front. An incomplete direct cast deals no damage. Cooldowns, combo points, periodic damage and aura expiration are approximations. Auto-attacks, pets, pushback, talent effects and equipment bonuses are absent. Idle time counts against DPS. Compare runs on the same character and conditions only.

The 30 s reference run gives 1,077.6 damage with 46 mana left for the default opener and Missiles versus 805.2 with 366 mana left for Frostbolt alone. After 60 s without regeneration the two totals are 1,155.6 and 1,171.2 respectively. These are model checks, not measured fight results.

## Fitting local samples

For optional offline fitting, use an existing [Forever combat log](https://www.archon.gg/wow-forever/articles/help/getting-started) from one character, rank set and equipment set with similar targets. The importer accepts BUILD_VERSION values of 1.60.1 with or without a numeric sub-build. It reports every distinct version and records them in log_builds when saving a fit. Files spanning different patches or missing version headers are rejected. Keep logs local. The automated suite uses synthetic fixtures and never needs a game session.

    python -B tests/calibrate.py "path/to/WoWCombatLog.txt" --player "Name-Realm" --target "Creature name" --output "$env:TEMP/mage-fit.json"
    python -B tests/simulate.py mage --input "$env:TEMP/mage-fit.json" --compare 116

The importer reads ordinary player hits against creatures, excludes critical, mitigated and killing blows, and separates direct and periodic effects. Arcane Missiles uses its triggered damage ID. See [damage event fields](https://wowcoach.gg/docs/combat-log/damage-and-healing). Unknown layouts are skipped. Only synthetic log fixtures have been tested so far. Review the event counts before using a fit.

Each component needs at least 20 clean hits. Fit on the first 80% and keep changes only if the mean absolute error improves on the remaining 20%. No file is written if nothing improves. The output contains scenario numbers only and never overwrites an existing file. Use a fresh fight for independent validation. A better individual hit estimate does not validate the entire rotation.

Copy scenarios.json to customize spellbooks. Each spell key is the actual learned ID. Use family for the rank-one ID, cost for mana, damage for direct damage, cast and cooldown in seconds, duration for effects, and tick and interval for periodic damage. Set channel to true for channeled spells, with tickId for the damage event. Builder and spender flags control combo points. Power type 3 selects cat, 1 bear and 0 caster.

## Forever guide references

These guides inform initial priorities. These starting points feed the leveling lists. The additional class plans cover selected talents and maintenance rules. Group assignments remain manual. Mage keeps the existing leveling opener and optional Arcane behavior.

| Starting point | Priority guide | Cross-check |
| --- | --- | --- |
| arms warrior | [Wowhead](https://www.wowhead.com/forever/guide/classes/warrior/arms/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/arms-warrior-melee-dps-pve-rotation-cooldowns-abilities) |
| combat rogue | [Wowhead](https://www.wowhead.com/forever/guide/classes/rogue/combat/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/combat-rogue-melee-dps-pve-rotation-cooldowns-abilities) |
| beast mastery hunter | [Wowhead](https://www.wowhead.com/forever/guide/classes/hunter/beast-mastery/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/beast-mastery-hunter-ranged-dps-pve-rotation-cooldowns-abilities) |
| retribution paladin | [Wowhead](https://www.wowhead.com/forever/guide/classes/paladin/retribution/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-rotation-cooldowns-abilities) |
| shadow priest | [Wowhead](https://www.wowhead.com/forever/guide/classes/priest/shadow/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/shadow-priest-ranged-dps-pve-rotation-cooldowns-abilities) |
| enhancement shaman | [Wowhead](https://www.wowhead.com/forever/guide/classes/shaman/enhancement/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/enhancement-shaman-melee-dps-pve-rotation-cooldowns-abilities) |
| affliction warlock | [Wowhead](https://www.wowhead.com/forever/guide/classes/warlock/affliction/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/affliction-warlock-ranged-dps-pve-rotation-cooldowns-abilities) |
| feral druid | [Wowhead](https://www.wowhead.com/forever/guide/classes/druid/feral/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/feral-druid-melee-dps-and-tank-pve-rotation-cooldowns-abilities) |
| arcane mage | [Wowhead](https://www.wowhead.com/forever/guide/classes/mage/arcane/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/arcane-mage-ranged-dps-pve-rotation-cooldowns-abilities) |

Public feature descriptions reviewed for design ideas include [MaxDPS](https://www.curseforge.com/wow/addons/maxdps-rotation-helper), [Rotation Helper Forever](https://www.curseforge.com/wow/addons/rotation-helper-forever) and [Rotation Forever](https://www.curseforge.com/wow/addons/rotation-forever). No third-party rotation code is included.
