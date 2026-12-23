# Mage reference workflow for Forever 1.60.1

## How to repeat this for another class

1. Keep the leveling path usable before signature abilities unlock. Map spell families to learned ranks. Add explicit plan selection and deterministic Auto detection. Respect per-character custom lists, custom openers, target mode and damage focus.
2. Cross-check current Forever guides. Capture competing priorities, actual tooltip IDs, costs and rank requirements. Keep English-only lookups and uncertain data visible. Never assume an unreadable effect expired.
3. Put the decision in Rotation.lua. Log reasons with /bdps why. Test it against the client fixture without a bar addon, with Blizzard buttons and with BazBars. Check range, movement, restricted values, low resources, channels, target switches, defensive and interrupt cues.
4. Supply versioned spell data and class-specific effect transitions to simulate.py. Read back the actual Lua recommendations. Never reproduce the priority list in Python. Exercise low-level, mid-level and late-game books, including both focuses against one and multiple targets.
5. Compare the same setup and time limit to a repeatable filler. Save damage, DPS, resources spent, efficiency, idle time and differences. Investigate losses before changing priorities. Review the results separately from regression stability. Document deliberate tradeoffs and update the expected CSV only after review.
6. Keep assumptions, public simulations and measured logs separate. Record the patch, ranks, gear, target count, buffs and timing for any external comparison. Test offline. No client session or publication is required.

## Mage behavior

Auto respects the existing Arcane leveling switch. Otherwise Arcane Wrath plus Arcane Blast selects Arcane, Frostfire Bolt or Combustion selects Fire, Ice Lance or Cold Snap selects Frost. Remaining books use Leveling. Hybrid builds can override Auto. English names still matter for a few effects including Fire Vulnerability and Winter's Chill.

* **Leveling** preserves the strategic Frostbolt opener, channel protection and confirmed slow refresh. The optional leveling Blast cycle still spends at two stacks. The level 10 and 20 fixtures are in the [shared matrix](rotation-baseline.csv).
* **Arcane** uses three Heating Up stacks for Pyroblast, Fire Blast for setup, Missile Barrage for Missiles, then Blast and Wrath. Wowhead and Icy Veins differ on Wrath timing. We prioritize the proc and use a four-stack Burst limit, two for Sustained. At low mana the helper stops building stacks.
* **Fire** maintains a five-stack vulnerability when Improved Scorch is detected in a long fight. Heating Up at three takes priority. Moving does not make a shortened Pyroblast instant. The plan falls back to Fireball without Frostfire Bolt and uses Scorch at low mana in Sustained.
* **Frost** looks for five Winter's Chill stacks for Cone of Cold, the last Fingers of Frost charge or a freeze for Ice Lance, and Frigid Power maintenance. Sustained boss mode conserves mana for Frostbolt. The helper recommends one cast at a time and makes no assumption that spell batching succeeded.
* **Area** uses Blizzard for sustained groups, with plan-specific Burst choices and a timer for Flamestrike. Mana-starved Sustained area mode allows a wand if learned. Evocation is an option below 25% mana on a boss with enough time. Check positioning manually.
* Forecasting stops at an uncertain transition such as spending a proc or changing Blast cost. Cooldowns and procs are always checked again on the next update.

## Reproducible comparison

Run `python -B tests/mage_lab.py` for [48 comparisons](mage-results.csv) and `python -B tests/run.py` for all regression checks. A negative delta means the fixed filler did better. In these settings 18 cases favor the filler. The largest short-fight weakness is spending much of a ten-second encounter on a boss opener. Long area fights are sensitive to mana. Time starts at the first cast, with no free pre-cast. The helper never sees the simulation end time.

All numbers are offline estimates. The level 60 fixtures use selected learned ranks, 6,000 mana, 1,500 base mana, 250 Intellect, 20 mana per second, 20% crit, 4% miss and 3% average resistance. The four-target scenario counts four hits for each area spell. The shared driver applies a fixed 1.5 second minimum global cooldown. The Frost book models 0.5 seconds of Frostbolt cast reduction. Arcane Blast costs another base cast per stack and grants spell power equal to 12% of Intellect per stack in an 18-second window. Wrath gains 5% of maximum mana as spell power. Coefficients are partial approximations, with zero bonus where omitted.

The scripted proc schedule is deliberately repeatable. Every third Blast grants a half-duration Missiles channel. Every fourth Frostbolt grants two Fingers charges. Each Frostbolt adds Chill. Fire Blast and every fourth eligible filler add Heating Up. Scorch adds 3% vulnerability per stack. These rules exercise state changes without modeling the true distribution of procs. No gear sets, racial bonuses, external buffs, consumables, wand damage, Evocation, defensive buffs or major cooldowns are in the numerical comparison. Test those decisions separately in classes.lua. WoWSims did not supply a matched comparison. No live combat logs have validated these numbers.

## Sources

| Plan | Priority | Cross-check |
| --- | --- | --- |
| arcane | [Wowhead](https://www.wowhead.com/forever/guide/classes/mage/arcane/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/arcane-mage-ranged-dps-pve-rotation-cooldowns-abilities) |
| fire | [Wowhead](https://www.wowhead.com/forever/guide/classes/mage/fire/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/fire-mage-ranged-dps-pve-rotation-cooldowns-abilities) |
| frost | [Wowhead](https://www.wowhead.com/forever/guide/classes/mage/frost/rotation-cooldowns-pve-dps) | [Icy Veins](https://www.icy-veins.com/wow-forever/frost-mage-ranged-dps-pve-rotation-cooldowns-abilities) |

The [spellbook fixtures](mage-spells.json) use tooltip midpoints from Wowhead Forever. The selected ranks are [fireball 10151](https://www.wowhead.com/forever/spell=10151/fireball), [cone of cold 10161](https://www.wowhead.com/forever/spell=10161/cone-of-cold), [frostbolt 10181](https://www.wowhead.com/forever/spell=10181/frostbolt), [blizzard 10187](https://www.wowhead.com/forever/spell=10187/blizzard), [fire blast 10199](https://www.wowhead.com/forever/spell=10199/fire-blast), [arcane explosion 10202](https://www.wowhead.com/forever/spell=10202/arcane-explosion), [scorch 10207](https://www.wowhead.com/forever/spell=10207/scorch), [arcane missiles 10212](https://www.wowhead.com/forever/spell=10212/arcane-missiles), [flamestrike 10216](https://www.wowhead.com/forever/spell=10216/flamestrike), [pyroblast 12526](https://www.wowhead.com/forever/spell=12526/pyroblast), [blast wave 13021](https://www.wowhead.com/forever/spell=13021/blast-wave), [frostfire bolt 1237313](https://www.wowhead.com/forever/spell=1237313/frostfire-bolt), [arcane blast 1239700](https://www.wowhead.com/forever/spell=1239700/arcane-blast), [ice lance 1240047](https://www.wowhead.com/forever/spell=1240047/ice-lance), [arcane wrath 1326082](https://www.wowhead.com/forever/spell=1326082/arcane-wrath). These pages do not pin a sub-build. [WoWSims Forever](https://www.wowsims.com/forever/) is eligible for independent checks with matching inputs.
