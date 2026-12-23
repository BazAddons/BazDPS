# Class rotations for Forever 1.60.1

In BazDPS settings, enable **Rotation → Suggest spells** and choose **Class priorities**. Auto checks signature abilities and readable talents. Choose Leveling for the starter list or pick a specific build when a hybrid book matches several. The player's current Druid form takes precedence over caster preferences. Custom lists replace automatic choices for their respective categories. Use `/bdps why` to see the detected plan, resolved ranks, context and reasons. These are experimental damage suggestions. You control every cast.

| Class | Plans | What changes |
| --- | --- | --- |
| Warrior | Arms, Fury | Rend and Mortal Strike versus Bloodthirst and excess-rage Heroic Strike. Execute moves up on low targets. |
| Rogue | Combat, Assassination, Subtlety | Maintain Slice and Dice, spend before wasting Mutilate points or use the Hemorrhage and Rupture path. Death Mark needs time to detonate. |
| Hunter | Beast Mastery, Marksmanship, Survival | Summon Hawk, Sniper Shot and Strider Kick distinguish the plans. The forecast respects shared shot cooldowns. |
| Paladin | Retribution | Prefer Righteousness with a fast swing, Command with a slow one. Preserve an existing seal. Swing speed can change with haste. |
| Priest | Shadow, Holy damage | Track Shadow effects and channels. Skip Death at or below 60% player health or when health is unreadable. Holy favors Smite for Burst. |
| Shaman | Enhancement, Elemental | Spend five Maelstrom stacks on a bolt or chain. Elemental can cast without stacks. Check your Fire totem before Fire Nova. |
| Warlock | Affliction, Destruction, Demonology | Respond to Shadow Trance, avoid consuming Immolate early in Sustained, or track Demonic Brand and Decimation. |
| Druid | Balance, Cat, Bear | Spend Eclipse charges, manage bleed finishers, or spend excess rage. Cat and Bear follow energy and rage automatically. |

These plans do not manage healing, threat, stances, positioning, pet commands, consumables, totems or group assignments. Some procs need English aura names. The client can withhold resource, cooldown and aura data. Auto uses the Leveling fallback without a recognized signature. Unknown data can shorten the forecast.

## Reproducing the offline run

Use `python -B tests/class_lab.py` for the [results CSV](class-results.csv) and `python -B tests/run.py` for all checks. Each case runs the production recommendation logic with a simulated spellbook. The class effects fixture updates the world after decisions. The driver checks the detected plan on every run. See [Mage workflow](MAGE.md) and the [shared simulator](ROTATION.md) for the earlier level 10, 20 and synthetic cases.

The new matrix contains 19 selected level 60 spellbooks, two target modes, two damage focuses and durations of 10, 30, 60 and 180 seconds. A four-target area case assumes enemies stay together. Both variants get the same auto attacks, pet and initial resources. The comparison is a single repeated ability, including its downtime. It can be a weak baseline for cooldowns. Of 272 direct comparisons, 192 favor the plan, 41 tie and 39 favor the filler. There is no repeatable area filler in the three Rogue and Cat books. Those 32 rows test behavior only. A passing regression means repeatable results. It does not establish optimal play.

## Assumptions

* [Spellbooks](class_lab.py) are partial and can include lower ranks. They combine Forever tooltip numbers with illustrative inputs. Weapon strikes assume 160 damage, 100 main hand and 50 off hand for Rogue, 100 in Cat. Bloodthirst uses 800 attack power. The hawk example assumes 800 ranged attack power and counts only the initial hit. Pet swings are 50 damage every two seconds. Rage and energy start at 100 and regenerate at 7 and 10 per second. Mana starts at 6,000 and regenerates at 20 per second. Percent costs assume 1,500 base mana.
* Shared assumptions include a 1.5 second global cooldown, 10% crit chance and 4% miss chance. Expected damage scales with misses. Effects and points assume successful casts. Armor, resistances, facing, projectile travel, gear bonuses, pushback and interruptions are omitted. The simulator uses a stationary boss at constant health. Separate Lua tests exercise target health, movement, overrides and restricted information.
* [Class transitions](class_effects.py) simplify weapon queues, channel timing, seal procs, haste, damage over time and spell charges. Slice and Dice models 12 seconds at 30% additional swing damage. Command adds 25%. Blade Flurry adds 20% swing damage and duplicates attacks in groups. Maelstrom adds one stack per swing. Each Wrath grants two two-second Starfires. Shadow Trance triggers every second Wrack. Death reduces player health by 30 percentage points. Totem uptime, trap placement, hybrid shot ranges and rear attacks are assumed where applicable. The four-target fixture caps Swipe and Multi-Shot at three and weights Chain Lightning at 2.19 targets.
* These are BazDPS estimates. No player combat logs or independent WoWSims results were fitted. The spell pages establish patch context without proving exact sub-build behavior. Do not rank classes using these numbers.

## Priority sources

| Build | Guide | Cross-check |
| --- | --- | --- |
| warrior arms | [Wowhead](https://www.wowhead.com/forever/guide/classes/warrior/arms/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/arms-warrior-melee-dps-pve-rotation-cooldowns-abilities) |
| warrior fury | [Wowhead](https://www.wowhead.com/forever/guide/classes/warrior/fury/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/fury-warrior-melee-dps-pve-rotation-cooldowns-abilities) |
| rogue combat | [Wowhead](https://www.wowhead.com/forever/guide/classes/rogue/combat/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/combat-rogue-melee-dps-pve-rotation-cooldowns-abilities) |
| rogue assassination | [Wowhead](https://www.wowhead.com/forever/guide/classes/rogue/assassination/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/assassination-rogue-melee-dps-pve-rotation-cooldowns-abilities) |
| hunter beast-mastery | [Wowhead](https://www.wowhead.com/forever/guide/classes/hunter/beast-mastery/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/beast-mastery-hunter-ranged-dps-pve-rotation-cooldowns-abilities) |
| hunter marksmanship | [Wowhead](https://www.wowhead.com/forever/guide/classes/hunter/marksmanship/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/marksmanship-hunter-ranged-dps-pve-rotation-cooldowns-abilities) |
| paladin retribution | [Wowhead](https://www.wowhead.com/forever/guide/classes/paladin/retribution/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-rotation-cooldowns-abilities) |
| priest shadow | [Wowhead](https://www.wowhead.com/forever/guide/classes/priest/shadow/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/shadow-priest-ranged-dps-pve-rotation-cooldowns-abilities) |
| shaman enhancement | [Wowhead](https://www.wowhead.com/forever/guide/classes/shaman/enhancement/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/enhancement-shaman-melee-dps-pve-rotation-cooldowns-abilities) |
| shaman elemental | [Wowhead](https://www.wowhead.com/forever/guide/classes/shaman/elemental/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/elemental-shaman-ranged-dps-pve-rotation-cooldowns-abilities) |
| warlock affliction | [Wowhead](https://www.wowhead.com/forever/guide/classes/warlock/affliction/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/affliction-warlock-ranged-dps-pve-rotation-cooldowns-abilities) |
| warlock destruction | [Wowhead](https://www.wowhead.com/forever/guide/classes/warlock/destruction/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/destruction-warlock-ranged-dps-pve-rotation-cooldowns-abilities) |
| druid feral | [Wowhead](https://www.wowhead.com/forever/guide/classes/druid/feral/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/feral-druid-melee-dps-and-tank-pve-rotation-cooldowns-abilities) |
| druid balance | [Wowhead](https://www.wowhead.com/forever/guide/classes/druid/balance/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/balance-druid-ranged-dps-pve-rotation-cooldowns-abilities) |
| hunter survival | [Wowhead](https://www.wowhead.com/forever/guide/classes/hunter/survival/rotation-cooldowns-pve-dps) | See spell data below |
| rogue subtlety | [Wowhead](https://www.wowhead.com/forever/guide/classes/rogue/subtlety/rotation-cooldowns-pve-dps) | See spell data below |
| warlock demonology | [Wowhead](https://www.wowhead.com/forever/guide/classes/warlock/demonology/rotation-cooldowns-pve-dps) | See spell data below |

Holy is a direct damage fallback based on Smite and Holy Fire. The two Feral forms share the Feral reference.

## Forever spell data

[whirlwind 1680](https://www.wowhead.com/forever/spell=1680/whirlwind) [moonfire 9835](https://www.wowhead.com/forever/spell=9835/moonfire) [claw 9849](https://www.wowhead.com/forever/spell=9849/claw) [starfire 9876](https://www.wowhead.com/forever/spell=9876/starfire)

[maul 9881](https://www.wowhead.com/forever/spell=9881/maul) [rip 9896](https://www.wowhead.com/forever/spell=9896/rip) [rake 9904](https://www.wowhead.com/forever/spell=9904/rake) [swipe 9908](https://www.wowhead.com/forever/spell=9908/swipe)

[wrath 9912](https://www.wowhead.com/forever/spell=9912/wrath) [holy strike 10333](https://www.wowhead.com/forever/spell=10333/holy-strike) [earth shock 10414](https://www.wowhead.com/forever/spell=10414/earth-shock) [flame shock 10448](https://www.wowhead.com/forever/spell=10448/flame-shock)

[chain lightning 10605](https://www.wowhead.com/forever/spell=10605/chain-lightning) [shadow word pain 10894](https://www.wowhead.com/forever/spell=10894/shadow-word-pain) [smite 10934](https://www.wowhead.com/forever/spell=10934/smite) [mind blast 10947](https://www.wowhead.com/forever/spell=10947/mind-blast)

[rupture 11275](https://www.wowhead.com/forever/spell=11275/rupture) [sinister strike 11294](https://www.wowhead.com/forever/spell=11294/sinister-strike) [eviscerate 11300](https://www.wowhead.com/forever/spell=11300/eviscerate) [rend 11574](https://www.wowhead.com/forever/spell=11574/rend)

[thunder clap 11581](https://www.wowhead.com/forever/spell=11581/thunder-clap) [shadow bolt 11661](https://www.wowhead.com/forever/spell=11661/shadow-bolt) [immolate 11668](https://www.wowhead.com/forever/spell=11668/immolate) [corruption 11672](https://www.wowhead.com/forever/spell=11672/corruption)

[rain of fire 11678](https://www.wowhead.com/forever/spell=11678/rain-of-fire) [bane of agony 11713](https://www.wowhead.com/forever/spell=11713/bane-of-agony) [serpent sting 13555](https://www.wowhead.com/forever/spell=13555/serpent-sting) [blade flurry 13877](https://www.wowhead.com/forever/spell=13877/blade-flurry)

[raptor strike 14263](https://www.wowhead.com/forever/spell=14263/raptor-strike) [arcane shot 14287](https://www.wowhead.com/forever/spell=14287/arcane-shot) [multi shot 14289](https://www.wowhead.com/forever/spell=14289/multi-shot) [immolation trap 14305](https://www.wowhead.com/forever/spell=14305/immolation-trap)

[lightning bolt 15208](https://www.wowhead.com/forever/spell=15208/lightning-bolt) [holy fire 15266](https://www.wowhead.com/forever/spell=15266/holy-fire) [hemorrhage 16511](https://www.wowhead.com/forever/spell=16511/hemorrhage) [stormstrike 17364](https://www.wowhead.com/forever/spell=17364/stormstrike)

[hurricane 17402](https://www.wowhead.com/forever/spell=17402/hurricane) [searing pain 17922](https://www.wowhead.com/forever/spell=17922/searing-pain) [mind flay 18807](https://www.wowhead.com/forever/spell=18807/mind-flay) [conflagrate 18932](https://www.wowhead.com/forever/spell=18932/conflagrate)

[devouring plague 19280](https://www.wowhead.com/forever/spell=19280/devouring-plague) [judgement 20271](https://www.wowhead.com/forever/spell=20271/judgement) [seal of command 20375](https://www.wowhead.com/forever/spell=20375/seal-of-command) [aimed shot 20904](https://www.wowhead.com/forever/spell=20904/aimed-shot)

[consecration 20924](https://www.wowhead.com/forever/spell=20924/consecration) [mortal strike 21553](https://www.wowhead.com/forever/spell=21553/mortal-strike) [ferocious bite 22829](https://www.wowhead.com/forever/spell=22829/ferocious-bite) [bloodthirst 23894](https://www.wowhead.com/forever/spell=23894/bloodthirst)

[insect swarm 24977](https://www.wowhead.com/forever/spell=24977/insect-swarm) [holy nova 27801](https://www.wowhead.com/forever/spell=27801/holy-nova) [fire nova 408345](https://www.wowhead.com/forever/spell=408345/fire-nova) [incinerate 412758](https://www.wowhead.com/forever/spell=412758/incinerate)

[lacerate 1235827](https://www.wowhead.com/forever/spell=1235827/lacerate) [primal bite 1238070](https://www.wowhead.com/forever/spell=1238070/primal-bite) [mutilate 1241584](https://www.wowhead.com/forever/spell=1241584/mutilate) [summon hawk 1293527](https://www.wowhead.com/forever/spell=1293527/summon-hawk)

[demonic brand 1293697](https://www.wowhead.com/forever/spell=1293697/demonic-brand) [shadow word death 1309636](https://www.wowhead.com/forever/spell=1309636/shadow-word-death) [sniper shot 1310785](https://www.wowhead.com/forever/spell=1310785/sniper-shot) [wrack 1316697](https://www.wowhead.com/forever/spell=1316697/wrack)

[strider kick 1317257](https://www.wowhead.com/forever/spell=1317257/strider-kick) [shank 1329549](https://www.wowhead.com/forever/spell=1329549/shank)
