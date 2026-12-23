-- SPDX-License-Identifier: MIT
local host = BazDPS
local Meter = host.Meter
local Section, Add, Button = host:NewSettingsSpec()
local function NoFade() return not host:Get("fade") end
local function NoRate() return not Meter:HasSecondary() end

Section("visibility", "Visibility", 1)
Add("visibility", "showWindow", "Show the damage meter", "toggle", true, {
    desc = "Enable the meter. The visibility settings below determine when it appears."
})
Add("visibility", "combatOnly", "Only show during combat", "toggle", false, {
    desc = "Show the meter when you enter combat."
})
Add("visibility", "combatLinger", "Keep visible after combat (seconds)", "slider", 0, {
    min = 0, max = 30, step = 1, live = true,
    disabled = function() return not host:Get("combatOnly") end,
    desc = "Leave the final results on screen for this long after combat ends. Zero hides the meter immediately."
})
Add("visibility", "groupVisibility", "Group visibility", "select", "any", {
    values = { any = "Any (including solo)", group = "Party or raid", party = "Party only", raid = "Raid only" },
    sorting = { "any", "group", "party", "raid" },
    desc = "Limit visibility to this group type. Combat and group requirements can be combined."
})
Add("visibility", "visibilityNote", nil, "note", nil, { style = "tip",
    text = "The game's native damage meter continues to record fights even while BazDPS is hidden."
})

Section("controls", "Scrolling", 2)
Add("controls", "wheelStep", "Bars per mouse-wheel step", "slider", 1, {
    min = 1, max = 5, step = 1, live = true,
    desc = "Hold Shift while scrolling to jump to either end of the list."
})
Section("reset", "Start over", 90)
Button("reset", "resetSettings", "Reset settings", function() host:ResetSettings() end, {
    confirm = true, confirmText = "Restore the BazDPS settings to their defaults? Window position and width are kept. Combat sessions are kept.",
    desc = "Restore default preferences and keep the recorded combat data."
})

Section("data", "Combat data", 1)
Add("data", "metric", "Meter statistic", "select", "dps", {
    values = Meter.VIEW_LABELS, sorting = Meter.VIEW_ORDER,
    desc = "Choose what the game ranks and displays, including damage, healing, absorbs, damage taken and combat actions."
})
Add("data", "session", "Combat session", "select", "current", {
    values = { current = "Current fight", overall = "Overall" },
    sorting = { "current", "overall" },
    desc = "Current fight follows the current combat session. Overall combines recorded fights."
})
Add("data", "updateInterval", "Update interval", "select", "0.25", {
    values = { ["0.25"] = "0.25 seconds", ["0.5"] = "0.5 seconds", ["1"] = "1 second", ["2"] = "2 seconds" },
    sorting = { "0.25", "0.5", "1", "2" },
    desc = "How frequently the displayed combat data updates while damage is changing."
})
Add("data", "pinPlayer", "Always show my row", "toggle", false, {
    desc = "In a long list, reserve the last visible bar for your own character with its actual rank. Requires at least two visible bars."
})
Add("data", "dataNote", nil, "note", nil, { style = "info",
    text = "The game's damage meter supplies combat totals, per-second values and rankings. Some values are restricted during combat, but BazDPS can display the native results."
})

Section("testing", "Testing and sessions", 2)
Add("testing", "testMode", "Test mode", "toggle", nil, {
    get = function() return Meter:IsTesting() end,
    set = function(_, value) host.Window:SetTestMode(value) end,
    desc = "Display a simulated group with changing values, regardless of combat or group visibility. Test data is temporary."
})
Button("testing", "clearSessions", "Reset combat sessions", function() host.Window:ConfirmReset() end, {
    desc = "Clears the game's recorded sessions for both BazDPS and the native meter after confirmation."
})

Section("window", "Window", 1)
Add("window", "compact", "Compact mode", "toggle", false, {
    desc = "Show just the damage bars in the same gold frame without its title bar. Right-click the bars to open the meter menu."
})
Add("window", "locked", "Lock window", "toggle", false, {
    desc = "Prevent moving or resizing the meter and hide the bottom strip and close button."
})
Add("window", "fade", "Fade when not in use", "toggle", false, {
    desc = "Fade the entire meter outside combat when the mouse is away. It appears in combat, when hovered or while test mode is active."
})
Add("window", "fadeDelay", "Fade delay (seconds)", "slider", 1, {
    min = 0, max = 5, step = .5, live = true, disabled = NoFade,
    desc = "How long the meter remains visible after combat or mouse interaction ends."
})
Add("window", "fadeDuration", "Fade speed (seconds)", "slider", .6, {
    min = .2, max = 1.5, step = .1, live = true, disabled = NoFade,
    desc = "How long the entire meter takes to fade out."
})
Add("window", "bgOpacity", "Background opacity", "slider", .82, {
    min = .15, max = 1, step = .05, format = "percent", live = true,
})
Add("window", "showTimer", "Show combat timer", "toggle", true, {
    disabled = function() return host:Get("compact") or host:Get("locked") end,
    desc = "Display elapsed combat time in the full window's footer."
})
Add("window", "windowWidth", "Window width", "slider", nil, {
    min = 305, max = 660, step = 5, live = true,
    get = function() return host.Window:GetWidth() end,
    set = function(_, value) host.Window:SetWidth(value) end,
    desc = "Set the meter width precisely."
})
Add("window", "visibleBars", "Bars shown", "slider", 6, {
    min = 1, max = 40, step = 1, live = true,
    desc = "Choose how many complete rows fit. Drag the grip to resize in whole bars."
})
Button("window", "resetPosition", "Reset window position and width", function() host.Window:ResetPosition() end)

Section("bars", "Damage bars", 2)
Add("bars", "rowHeight", "Bar height", "slider", 22, {
    min = 18, max = 34, step = 2, live = true,
})
Add("bars", "barGap", "Spacing between bars", "slider", 2, {
    min = 0, max = 8, step = 1, live = true,
})
Add("bars", "barTexture", "Bar texture", "select", "raid", {
    values = { raid = "Raid bar", classic = "Classic status bar", flat = "Flat fill" },
    sorting = { "raid", "classic", "flat" },
})
Add("bars", "classColors", "Class-colored bars", "toggle", true)
Add("bars", "uniformColor", "Default bar color", "select", "gold", {
    values = { gold = "Gold", blue = "Blue", green = "Green", red = "Red", purple = "Purple", gray = "Gray" },
    sorting = { "gold", "blue", "green", "red", "purple", "gray" },
    desc = "Used for every bar when class colors are off, and for sources without a known class color."
})
Add("bars", "barOpacity", "Bar fill opacity", "slider", .68, {
    min = .1, max = 1, step = .01, format = "percent", live = true,
})
Add("bars", "rowOpacity", "Empty bar opacity", "slider", .85, {
    min = 0, max = 1, step = .05, format = "percent", live = true,
    desc = "Adjust the dark part of each bar beyond the filled value."
})
Add("bars", "showSeparators", "Show bar separators", "toggle", true)

Section("columns", "Columns and identity", 1)
Add("columns", "showHeaders", "Show column headers", "toggle", true, {
    disabled = function() return host:Get("compact") end,
    desc = "Display the player and statistic labels above the bars."
})
Add("columns", "showRank", "Show rank numbers", "toggle", true)
Add("columns", "showClassIcons", "Show class icons", "toggle", false)
Add("columns", "highlightPlayer", "Highlight my name", "toggle", true, {
    desc = "Show your own character's name in gold."
})
Add("columns", "showTotal", "Show secondary column", "toggle", true, {
    disabled = NoRate,
    desc = "Show both the total and per-second value for damage or healing views."
})

Section("numbers", "Number formatting", 2)
Add("numbers", "abbreviateTotals", "Abbreviate totals", "toggle", true, {
    desc = "Display large totals using the game's abbreviated number format, such as 12.4K."
})
Add("numbers", "abbreviateRate", "Abbreviate per-second values", "toggle", false, {
    disabled = NoRate,
    desc = "Use the game's abbreviated number format for DPS and HPS. Turn off to use exact decimal precision."
})
Add("numbers", "dpsDecimals", "Per-second decimal places", "slider", 0, {
    min = 0, max = 2, step = 1, live = true,
    disabled = function() return NoRate() or host:Get("abbreviateRate") end,
    desc = "Round DPS and HPS to whole numbers by default, or show one or two decimal places."
})

Section("typography", "Typography", 3)
Add("typography", "fontFace", "Font", "select", "baz", {
    values = function() return host:FontChoices() end,
    sorting = function() return host:FontOrder() end,
})
Add("typography", "textScale", "Bar text size", "slider", 1, {
    min = .8, max = 1.4, step = .05, format = "percent", live = true,
})
Add("typography", "textOutline", "Text outline", "select", "default", {
    values = { default = "Default font outline", none = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline" },
    sorting = { "default", "none", "OUTLINE", "THICKOUTLINE" },
})
