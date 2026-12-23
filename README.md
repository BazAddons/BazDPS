# BazDPS

A configurable group combat meter for WoW Forever using the game's native combat-session data.

- Current fight and overall sessions with damage, healing, absorbs, damage taken, interrupts, dispels and deaths
- Configurable bars, colors, class icons, rankings, number formatting and fonts
- Movable BazLib Game window with whole-bar resizing, compact mode, locking and fading
- Combat and group visibility rules and a simulated raid for testing
- Right-click context menu, four settings tabs and a complete in-game user manual

Type `/bazdps` to toggle the meter or right-click its bars for quick controls. `/bazdps settings` opens the full settings and `/bazdps test` previews simulated combat. Resetting sessions also clears the game's recorded combat sessions after confirmation.

BazLib is embedded. No separate library download is needed.

## Rotation

Spell suggestions are off by default. Enable **Suggest spells** under **BazDPS > Rotation**.
Select an enemy to see attack, interrupt and defensive suggestions. The icon
row works independently of the damage meter and any action bar addon. BazDPS
can also highlight matching Blizzard and BazBars buttons.

Use `/bdps why` for the latest recommendation, skipped spells and remaining
target lifetime estimate. Gold icons predict up to two follow-up spells when
the helper can read costs and cooldowns. Encounter defaults to Auto. Choose
Solo leveling, Dungeon trash, Boss or PvP to override it. Defensive reminders
start at 35% health or 50% in PvP. Suggestions never cast for you.

Open **BazDPS > Rotation** to edit priorities or switch modes. Use
`/bdps rotation` for status and add `auto`, `single` or `area` to switch modes.
**Target mode** selects Single target, Area of effect (also `aoe`), or Auto.
**Damage focus** selects Burst (default) or Sustained. Use `/bdps rotation sustained`
or `/bdps rotation burst` without changing target mode. Auto uses the single-target
list unless Forever supplies a Burst recommendation. Sustained uses class priorities
or your own list. Some classes share priorities where choices are limited.
Class defaults are starting points. **Mage priorities** offers Auto, Leveling,
Arcane, Fire and Frost. Auto checks learned signature spells. Use Leveling to
keep the Frostbolt pull and Missiles follow-up. See the [Mage guide](tests/MAGE.md)
for plan selection, offline comparisons and limitations.

Under **Rotation > Opener behavior**, Strategic favors a pull spell before
combat. Orange double chevrons mean move closer and cyan means cast now.
Immediate skips out-of-range spells. Custom accepts one spell name or ID.
In combat, BazDPS favors in-range attacks and prioritizes instant spells
while moving. BazBars spell buttons match the learned rank by name.

The eight other classes have [19 experimental plans](tests/CLASSES.md).
Choose **Class priorities** to override automatic detection. Druid forms
follow the active resource. Custom lists take precedence. Area mode falls
back to single-target attacks when no area attack is available. Automatic
priorities use readable effects and resources. For example, a Rogue can build
combo points and refresh Slice and Dice, while a Druid switches priorities
with form. Some Forever-specific spells currently require English names.
Custom lists replace the corresponding class priorities.

Developers can run the [offline rotation lab](tests/ROTATION.md) with sample
spellbooks. The level 20 Mage example uses Forever tooltip estimates. All nine classes have partial rank-one examples. The additional class lab combines selected Forever spell ranks with assumed stats and scripted effects.
