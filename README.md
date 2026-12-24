# BazDPS

A configurable group combat meter for WoW Forever using the game's native combat-session data.

- Current fight and overall sessions with damage, healing, absorbs, damage taken, interrupts, dispels and deaths
- Configurable bars, colors, class icons, rankings, number formatting and fonts
- Movable BazLib Game window with whole-bar resizing, compact mode, locking and fading
- Combat and group visibility rules and a simulated raid for testing
- Right-click context menu, four settings tabs and a complete in-game user manual

Type `/bazdps` to toggle the meter or right-click its bars for quick controls. `/bazdps settings` opens the full settings and `/bazdps test` previews simulated combat. Resetting sessions also clears the game's recorded combat sessions after confirmation.

Right-click any meter and choose **Add window** or use `/bdps add hps` and `/bdps add threat`. Each window saves its statistic, session, layout and placement. Close an extra window to remove it. The main window toggles all meters together. Threat shows live aggro percentages for group members against your current enemy.

BazLib is embedded. No separate library download is needed.
