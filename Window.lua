-- SPDX-License-Identifier: MIT
local host = BazDPS
local Meter, Theme = host.Meter, host.Theme
local Window = {}
host.Window = Window

local DEFAULT_WIDTH, MIN_WIDTH, MAX_WIDTH = 372, 305, 660
local TAB_HEIGHT, FOOTER_HEIGHT, HEADER_HEIGHT = 24, 32, 19
local BAR_TEXTURES = {
    raid = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
    classic = "Interface\\TargetingFrame\\UI-StatusBar",
    flat = "Interface\\Buttons\\WHITE8X8",
}
local BAR_COLORS = {
    gold = {.73,.49,.20}, blue = {.25,.54,.86}, green = {.25,.72,.38},
    red = {.78,.22,.22}, purple = {.55,.32,.79}, gray = {.55,.55,.55},
}
local MIN_BARS, MAX_BARS = 1, 40
local CLUSTER_PAD = 8
-- The gold side rails extend farther inward than the horizontal trim.
-- Compensate for their differing native offsets.
local LEFT_CLUSTER_PAD = CLUSTER_PAD + 5
local RIGHT_CLUSTER_PAD = CLUSTER_PAD + 1

-- The tab strip and footer sit outside the same inset used around all
-- four sides of the bar cluster. The compact frame only needs the inset.
local dividerHeight = 2
local rows, frame, meterPanel, list, header, empty, duration, testBadge, rankHeader, playerHeader, damageHeader, dpsHeader
rows = {}
local elapsed, dirty = 0, true
local scrollOffset, sourceCount = 0, 0
local headerShown, footerShown, compactShown
local moving, resizing = false, false
local fadeLevel, idleFor = 1, 0
local FADE_IN = .15
local combatEndedAt

local function ChromeHeight()
    if host:Get("compact") then return CLUSTER_PAD * 2 end
    local footer = host:Get("locked") and 0 or FOOTER_HEIGHT + dividerHeight
    return TAB_HEIGHT + CLUSTER_PAD * 2 + footer
        + (host:Get("showHeaders") ~= false and HEADER_HEIGHT + CLUSTER_PAD or 0)
end

local function RowHeight(rowHeight)
    return rowHeight or host:Get("rowHeight")
end

local function RowGap()
    return host:Get("barGap") or 2
end

local function BarLimit(rowHeight)
    local available = UIParent:GetHeight() - ChromeHeight() + RowGap()
    return math.max(MIN_BARS, math.min(MAX_BARS, math.floor(available / (RowHeight(rowHeight) + RowGap()))))
end

function Window.HeightFor(count, rowHeight)
    return ChromeHeight() + count * (RowHeight(rowHeight) + RowGap()) - RowGap()
end

function Window.BarsFor(height, rowHeight)
    local count = math.floor((height - ChromeHeight() + RowGap()) / (RowHeight(rowHeight) + RowGap()) + .5)
    return math.max(MIN_BARS, math.min(BarLimit(rowHeight), count))
end

local function ConfiguredBars()
    return math.max(MIN_BARS, math.min(BarLimit(), math.floor(host:Get("visibleBars"))))
end

local function VisibleBars()
    return Window.BarsFor(frame:GetHeight())
end

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function Text(parent, font)
    local label = Theme.FontString(parent, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetWordWrap(false)
    return label
end

local function SavePosition(window)
    local x, y = window:GetCenter()
    if not x or not y then return end
    host:Set("window", {
        x = x - UIParent:GetWidth() / 2,
        y = y - UIParent:GetHeight() / 2,
        width = window:GetWidth(),
    })
end

local function UpdateBounds()
    frame:SetResizeBounds(MIN_WIDTH, Window.HeightFor(MIN_BARS), MAX_WIDTH, Window.HeightFor(BarLimit()))
end

local function RestorePosition()
    local saved = host:Get("window")
    UpdateBounds()
    frame:ClearAllPoints()
    frame:SetSize(math.max(MIN_WIDTH, math.min(MAX_WIDTH, tonumber(saved.width) or DEFAULT_WIDTH)),
        Window.HeightFor(ConfiguredBars()))
    if type(saved.x) == "number" and type(saved.y) == "number" then
        frame:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
    else
        frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -32, 235)
    end
end

local function CreateRow()
    local row = CreateFrame("StatusBar", nil, list)
    row:SetStatusBarTexture(BAR_TEXTURES.raid)
    row:SetMinMaxValues(0, 1)
    row:SetValue(0)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    row.bg = bg
    local edge = row:CreateTexture(nil, "BORDER")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    edge:SetColorTexture(.35, .27, .15, .8)
    row.edge = edge

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.rank = Text(row)
    row.rank:SetWidth(20)
    row.rank:SetJustifyH("LEFT")
    row.player = Text(row, "GameFontHighlight")
    row.player:SetJustifyH("LEFT")
    row.total = Text(row)
    row.total:SetJustifyH("RIGHT")
    row.total:SetWidth(77)
    row.dps = Text(row, "GameFontHighlight")
    row.dps:SetJustifyH("RIGHT")
    row.dps:SetWidth(66)
    row.total:SetPoint("RIGHT", row.dps, "LEFT", -8, 0)
    return row
end

local function Columns()
    local view = Meter:View()
    local secondary = host:Get("showTotal") and view.rate ~= nil
    local scale = host:Get("textScale")
    local amount = host:Get("abbreviateTotals") and 77 or 96
    local rate = 66 + (host:Get("abbreviateRate") and 0 or host:Get("dpsDecimals") * 7)
    local primaryWidth = (view.primary == "rate" and rate or view.primary == "count" and 66 or amount) * scale
    local secondaryWidth = (view.primary == "rate" and amount or rate) * scale
    -- Leave room for the player's name even in a narrow meter with large text.
    local available = math.max(80, frame:GetWidth() - LEFT_CLUSTER_PAD - RIGHT_CLUSTER_PAD - 100)
    local total = primaryWidth + (secondary and secondaryWidth + 8 or 0)
    local fit = math.min(1, available / total)
    return secondary, primaryWidth * fit, secondaryWidth * fit
end

local function StyleText(label, template)
    local font = Theme.FontObject(template)
    if not font then return end
    label:SetFontObject(font)
    local file, size, flags = font:GetFont()
    local scale, outline = host:Get("textScale"), host:Get("textOutline")
    if file then
        local style = outline == "default" and flags or (outline == "none" and "" or outline)
        label:SetFont(file, math.max(6, (size or 12) * scale), style or "")
    end
end

local function LayoutRow(row, index, height, secondary, primaryWidth, secondaryWidth)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(index - 1) * (height + RowGap()))
    row:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(index - 1) * (height + RowGap()))
    row:SetHeight(height)
    row:SetStatusBarTexture(BAR_TEXTURES[host:Get("barTexture")] or BAR_TEXTURES.raid)
    row.bg:SetColorTexture(.09, .09, .11, host:Get("rowOpacity"))
    row.edge:SetShown(host:Get("showSeparators"))
    local showRank, showIcon = host:Get("showRank"), host:Get("showClassIcons")
    row.rank:SetShown(showRank)
    row.total:SetShown(secondary)
    row.dps:SetWidth(primaryWidth)
    row.total:SetWidth(secondaryWidth)
    local offset = showRank and 26 or 6
    local iconSize = height - 6
    row.icon:SetShown(showIcon)
    row.icon:SetSize(iconSize, iconSize)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", row, "LEFT", offset, 0)
    if showIcon then offset = offset + iconSize + 4 end
    -- The font's visible glyphs sit above its anchor. Lower the text to
    -- align its optical center with the icon and the center of the bar.
    local textY = -1.5 * host:Get("textScale")
    row.rank:ClearAllPoints()
    row.rank:SetPoint("LEFT", row, "LEFT", 5, textY)
    row.dps:ClearAllPoints()
    row.dps:SetPoint("RIGHT", row, "RIGHT", -6, textY)
    row.player:ClearAllPoints()
    row.player:SetPoint("LEFT", row, "LEFT", offset, textY)
    row.player:SetPoint("RIGHT", secondary and row.total or row.dps, "LEFT", -8, 0)
    StyleText(row.rank, "GameFontHighlightSmall")
    StyleText(row.player, "GameFontHighlight")
    StyleText(row.total, "GameFontHighlightSmall")
    StyleText(row.dps, "GameFontHighlight")
    row.rank:SetJustifyH("LEFT")
    row.player:SetJustifyH("LEFT")
    row.total:SetJustifyH("RIGHT")
    row.dps:SetJustifyH("RIGHT")
end

local function PaintClassIcon(row, class)
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        row.icon:SetTexCoord(unpack(coords))
    else
        row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        row.icon:SetTexCoord(0, 1, 0, 1)
    end
end

local function Layout()
    if not list then return end
    local showHeaders = not host:Get("compact") and host:Get("showHeaders") ~= false
    if headerShown ~= showHeaders then
        headerShown = showHeaders
        header:SetShown(showHeaders)
        list:ClearAllPoints()
        if showHeaders then
            list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -CLUSTER_PAD)
            list:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -CLUSTER_PAD)
        else
            list:SetPoint("TOPLEFT", meterPanel, "TOPLEFT")
            list:SetPoint("TOPRIGHT", meterPanel, "TOPRIGHT")
        end
    end
    list:SetHeight(VisibleBars() * (host:Get("rowHeight") + RowGap()) - RowGap())
    local secondary, primaryWidth, secondaryWidth = Columns()
    local primaryLabel, secondaryLabel = Meter:ColumnLabels()
    local height = host:Get("rowHeight")
    dpsHeader:SetText(primaryLabel)
    damageHeader:SetText(secondaryLabel or "")
    dpsHeader:SetWidth(primaryWidth)
    damageHeader:SetWidth(secondaryWidth)
    damageHeader:SetShown(secondary)
    rankHeader:SetShown(host:Get("showRank"))
    playerHeader:ClearAllPoints()
    playerHeader:SetPoint("LEFT", host:Get("showRank") and 26 or 6, 0)
    for index, row in ipairs(rows) do LayoutRow(row, index, height, secondary, primaryWidth, secondaryWidth) end
end

local function SetDuration(value)
    local prefix = Meter:IsTesting() and "TEST " or "Time "
    if Secret(value) then
        duration:SetFormattedText(prefix .. "%.0fs", value)
    elseif type(value) == "number" then
        local seconds = math.max(0, math.floor(value))
        duration:SetText(string.format("%s%d:%02d", prefix, math.floor(seconds / 60), seconds % 60))
    else
        duration:SetText(prefix .. "0:00")
    end
end

function Window:Refresh()
    if not frame or not frame:IsShown() then return end
    dirty, elapsed = false, 0
    local session, message = Meter:Read(host:Get("session"))
    local sources = session and session.combatSources or {}
    local maximum = session and session.maxAmount
    if not Secret(maximum) and (type(maximum) ~= "number" or maximum <= 0) then maximum = 1 end
    local secondary, primaryWidth, secondaryWidth = Columns()
    local height = host:Get("rowHeight")
    local decimals = math.max(0, math.min(2, math.floor(tonumber(host:Get("dpsDecimals")) or 0)))
    local dpsFormat = ("%%.%df"):format(decimals)
    sourceCount = #sources
    local capacity = VisibleBars()
    scrollOffset = math.min(scrollOffset, math.max(0, sourceCount - capacity))
    local shown = math.min(capacity, sourceCount - scrollOffset)
    local pinned
    if host:Get("pinPlayer") and sourceCount > capacity and capacity > 1 then
        for index, source in ipairs(sources) do
            if source.isLocalPlayer then pinned = index break end
        end
    end

    -- Native combatSources are already ranked. Never compare or perform
    -- arithmetic on their restricted combat amounts or names.
    for slot = 1, shown do
        local index = scrollOffset + slot
        if pinned then
            if slot == shown then index = pinned
            elseif index >= pinned then index = index + 1 end
        end
        local source = sources[index]
        local row = rows[slot]
        if not row then
            row = CreateRow()
            rows[slot] = row
            LayoutRow(row, slot, height, secondary, primaryWidth, secondaryWidth)
        end
        row.rank:SetText(tostring(index))
        row:SetMinMaxValues(0, maximum)
        row:SetValue(source.totalAmount)
        local color = host:Get("classColors") and RAID_CLASS_COLORS and RAID_CLASS_COLORS[source.classFilename]
        local opacity = host:Get("barOpacity")
        if color then row:SetStatusBarColor(color.r, color.g, color.b, opacity)
        else
            local rgb = BAR_COLORS[host:Get("uniformColor")] or BAR_COLORS.gold
            row:SetStatusBarColor(rgb[1], rgb[2], rgb[3], opacity)
        end
        if host:Get("showClassIcons") then PaintClassIcon(row, source.classFilename) end
        row.player:SetText(source.name)
        if source.isLocalPlayer and host:Get("highlightPlayer") then row.player:SetTextColor(1, .87, .38)
        else row.player:SetTextColor(1, 1, 1) end
        Meter:PaintValues(row, source, dpsFormat)
        row:Show()
    end
    for slot = shown + 1, #rows do rows[slot]:Hide() end
    empty:SetShown(sourceCount == 0)
    empty:SetText(message or "Waiting for combat...")
    SetDuration(session and session.durationSeconds)
    frame.reset:SetEnabled(Meter:CanReset() and true or false)
    testBadge:SetShown(Meter:IsTesting() and not host:Get("compact") and (host:Get("locked") or not host:Get("showTimer")))
end

local function ScrollByWheel(delta)
    if delta == 0 then return end
    local last = math.max(0, sourceCount - VisibleBars())
    local offset = scrollOffset + (delta > 0 and -1 or 1) * host:Get("wheelStep")
    if IsShiftKeyDown and IsShiftKeyDown() then offset = delta > 0 and 0 or last end
    offset = math.max(0, math.min(last, offset))
    if offset == scrollOffset then return end
    scrollOffset = offset
    Window:Refresh()
end

function Window:ShouldShow()
    if not host:Get("showWindow") then return false end
    if Meter:IsTesting() then return true end
    if host:Get("combatOnly") and not InCombatLockdown() then
        if not combatEndedAt or GetTime() - combatEndedAt >= host:Get("combatLinger") then return false end
    end

    local mode = host:Get("groupVisibility")
    if mode == "raid" then return IsInRaid() end
    if mode == "party" then return IsInGroup() and not IsInRaid() end
    if mode == "group" then return IsInGroup() or IsInRaid() end
    return true
end

function Window:UpdateVisibility()
    if not frame then return end
    frame:SetShown(self:ShouldShow())
    self:Refresh()
end

function Window:SetTestMode(enabled)
    Meter:SetTestMode(enabled)
    scrollOffset = 0
    if enabled and not host:Get("showWindow") then
        host:Set("showWindow", true)
    else
        self:UpdateVisibility()
    end
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end

function Window:ConfirmReset()
    if Meter:IsTesting() then
        host:Print("Exit test mode before resetting live combat sessions.")
        return
    end
    if not Meter:CanReset() then
        host:Print("Combat sessions can be reset outside combat.")
        return
    end
    StaticPopup_Show("BAZDPS_RESET")
end

function Window:OpenMenu(owner)
    local opened = host:OpenContextMenu(owner or frame, function(_, menu)
        local function Toggle(parent, label, key)
            return parent:CreateCheckbox(label, function() return host:Get(key) end, function()
                host:Set(key, not host:Get(key))
            end)
        end
        local function Choice(parent, label, key, value)
            parent:CreateRadio(label, function() return host:Get(key) == value end, function()
                host:Set(key, value)
            end)
        end

        menu:CreateTitle("BazDPS")
        local statistic = menu:CreateButton("Statistic")
        for _, key in ipairs(Meter.VIEW_ORDER) do
            Choice(statistic, Meter.VIEW_LABELS[key], "metric", key)
        end
        local session = menu:CreateButton("Combat session")
        Choice(session, "Current fight", "session", "current")
        Choice(session, "Overall", "session", "overall")

        menu:CreateDivider()
        Toggle(menu, "Lock window", "locked")
        Toggle(menu, "Compact mode", "compact")
        Toggle(menu, "Fade when not in use", "fade")
        local display = menu:CreateButton("Display")
        Toggle(display, "Column headers", "showHeaders"):SetEnabled(not host:Get("compact"))
        Toggle(display, "Rank numbers", "showRank")
        Toggle(display, "Class icons", "showClassIcons")
        Toggle(display, "Secondary column", "showTotal"):SetEnabled(Meter:HasSecondary())
        Toggle(display, "Class-colored bars", "classColors")
        Toggle(display, "Always show my row", "pinPlayer")

        menu:CreateDivider()
        local visibility = menu:CreateButton("Visibility")
        Toggle(visibility, "Only during combat", "combatOnly")
        visibility:CreateDivider()
        Choice(visibility, "Any (including solo)", "groupVisibility", "any")
        Choice(visibility, "Party or raid", "groupVisibility", "group")
        Choice(visibility, "Party only", "groupVisibility", "party")
        Choice(visibility, "Raid only", "groupVisibility", "raid")
        menu:CreateCheckbox("Test mode", function() return Meter:IsTesting() end, function()
            Window:SetTestMode(not Meter:IsTesting())
        end)
        local reset = menu:CreateButton("Reset combat sessions", function() Window:ConfirmReset() end)
        reset:SetEnabled(Meter:CanReset() and true or false)

        menu:CreateDivider()
        menu:CreateButton("Settings", function() host:ShowOptions() end)
        menu:CreateButton("Hide meter", function() host:Set("showWindow", false) end)
    end)
    if not opened then host:ShowOptions() end
end

local function AttachDragRegion(region)
    local dragging = false
    region:EnableMouse(true)
    region:RegisterForDrag("LeftButton")
    region:HookScript("OnDragStart", function()
        if host:Get("locked") or moving or resizing then return end
        dragging = true
        frame:GetScript("OnDragStart")(frame)
    end)
    local function Finish()
        if not dragging then return end
        dragging = false
        frame:GetScript("OnDragStop")(frame)
    end
    region:HookScript("OnDragStop", Finish)
    region:HookScript("OnHide", Finish)
    region:HookScript("OnMouseUp", function(_, button)
        if button == "RightButton" then Window:OpenMenu(region) end
    end)
end

local function UpdateFade(delta, force)
    local compact = host:Get("compact")
    local hovering = frame:IsMouseOver() or (compact and frame.grip:IsVisible() and frame.grip:IsMouseOver())
    local active = moving or resizing or hovering
    local alwaysVisible = not host:Get("fade") or InCombatLockdown() or Meter:IsTesting()
    local awake = alwaysVisible or active
    idleFor = awake and 0 or idleFor + delta
    local target = (awake or idleFor < host:Get("fadeDelay")) and 1 or 0
    local previous = fadeLevel
    if alwaysVisible then
        fadeLevel = 1
    elseif fadeLevel < target then
        fadeLevel = math.min(target, fadeLevel + delta / FADE_IN)
    elseif fadeLevel > target then
        fadeLevel = math.max(target, fadeLevel - delta / host:Get("fadeDuration"))
    end
    if force or previous ~= fadeLevel then frame:SetAlpha(fadeLevel) end
    local showGrip = not host:Get("locked") and (not compact or active)
    frame.grip:SetAlpha(showGrip and (frame.grip:IsMouseOver() and 1 or .8) or 0)
end

local function Build()
    frame = host:CreateWindow({
        name = "BazDPSWindow", width = DEFAULT_WIDTH, height = Window.HeightFor(ConfiguredBars()),
        tabs = { { id = "current", name = "Current fight" }, { id = "overall", name = "Overall" } },
        selectedTab = host:Get("session"), footerHeight = FOOTER_HEIGHT, tabInset = 40, escape = false,
        opacity = host:Get("bgOpacity"), onMove = SavePosition,
        onClose = function() host:Set("showWindow", false) end,
        onTabChanged = function(_, id)
            if id ~= host:Get("session") then host:Set("session", id) end
        end,
    })
    dividerHeight = frame.divider:GetHeight()

    local startMove, stopMove = frame:GetScript("OnDragStart"), frame:GetScript("OnDragStop")
    frame:SetScript("OnDragStart", function()
        if host:Get("locked") or moving or resizing then return end
        moving = true
        startMove(frame)
    end)
    frame:SetScript("OnDragStop", function()
        if not moving then return end
        moving = false
        stopMove(frame)
    end)
    frame:HookScript("OnHide", function() frame:GetScript("OnDragStop")(frame) end)
    frame:HookScript("OnMouseUp", function(_, button)
        if button == "RightButton" then Window:OpenMenu(frame) end
    end)
    AttachDragRegion(frame.tabBar)
    for _, tab in pairs(frame.tabButtons) do AttachDragRegion(tab) end
    frame:SetResizable(true)
    frame.grip = host:CreateWindowResizeGrip(frame, {
        canStart = function() return not host:Get("locked") and not moving end,
        onStart = function() resizing = true end,
        snapSize = function(_, width, height)
            return width, Window.HeightFor(Window.BarsFor(height))
        end,
        onFinish = function(window)
            resizing = false
            local bars = VisibleBars()
            if not host:Get("locked") and compactShown == host:Get("compact")
                and host:Get("visibleBars") ~= bars then host:Set("visibleBars", bars) end
            SavePosition(window)
        end,
    })
    RestorePosition()

    meterPanel = CreateFrame("Frame", nil, frame.tabPages[frame.selectedTab])
    meterPanel:SetAllPoints()
    header = CreateFrame("Frame", nil, meterPanel)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_HEIGHT)
    frame.columnHeader = header
    AttachDragRegion(header)
    rankHeader = Text(header, "GameFontNormalSmall")
    rankHeader:SetPoint("LEFT", 5, 0)
    rankHeader:SetText("#")
    playerHeader = Text(header, "GameFontNormalSmall")
    playerHeader:SetPoint("LEFT", 26, 0)
    playerHeader:SetText("Player")
    dpsHeader = Text(header, "GameFontNormalSmall")
    dpsHeader:SetPoint("RIGHT", -6, 0)
    dpsHeader:SetWidth(66)
    dpsHeader:SetJustifyH("RIGHT")
    dpsHeader:SetText("DPS")
    damageHeader = Text(header, "GameFontNormalSmall")
    damageHeader:SetPoint("RIGHT", dpsHeader, "LEFT", -8, 0)
    damageHeader:SetWidth(77)
    damageHeader:SetJustifyH("RIGHT")
    damageHeader:SetText("Damage")

    list = CreateFrame("Frame", nil, meterPanel)
    list:SetClipsChildren(true)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) ScrollByWheel(delta) end)
    AttachDragRegion(list)
    frame.meterList = list

    empty = Text(list, "GameFontHighlight")
    empty:SetPoint("LEFT", 5, 0)
    empty:SetPoint("RIGHT", -5, 0)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)

    duration = Text(frame, "GameFontNormalSmall")
    duration:SetPoint("LEFT", frame.footer, "LEFT", 4, 0)
    duration:SetText("Time 0:00")
    testBadge = Text(frame, "GameFontNormalSmall")
    testBadge:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -35, -8)
    testBadge:SetText("TEST")
    testBadge:Hide()
    frame.reset = Theme.CreateButton(frame.footer, {
        text = "Reset", width = 64, height = 22, onClick = function() Window:ConfirmReset() end,
    })
    frame.reset:SetPoint("RIGHT", frame.footer, "RIGHT", -35, 0)
    local settings = Theme.CreateButton(frame.footer, {
        text = "Settings", width = 75, height = 22, onClick = function() host:ShowOptions() end,
    })
    settings:SetPoint("RIGHT", frame.reset, "LEFT", -4, 0)

    frame:HookScript("OnSizeChanged", function()
        Layout()
        Window:Refresh()
    end)
    frame:HookScript("OnShow", function()
        fadeLevel, idleFor = 1, 0
        UpdateFade(0, true)
        Window:Refresh()
    end)
    frame:SetScript("OnUpdate", function(_, delta)
        UpdateFade(delta)
        if host:Get("combatOnly") and combatEndedAt and not Meter:IsTesting()
            and not InCombatLockdown() and not Window:ShouldShow() then
            Window:UpdateVisibility()
            return
        end
        elapsed = elapsed + delta
        local interval = tonumber(host:Get("updateInterval")) or .25
        if elapsed >= math.max(1, interval) or ((dirty or Meter:IsTesting()) and elapsed >= interval) then
            Window:Refresh()
        end
    end)
    Layout()
end

function Window:GetWidth()
    return frame and frame:GetWidth() or tonumber(host:Get("window").width) or DEFAULT_WIDTH
end

function Window:SetWidth(width)
    if not frame then return end
    frame:SetWidth(math.max(MIN_WIDTH, math.min(MAX_WIDTH, width)))
    Layout()
    SavePosition(frame)
    self:Refresh()
end

function Window:ResetPosition()
    host:Set("window", {})
    if frame then RestorePosition() end
end

function Window:ApplySettings(key)
    if not frame then Build() end
    if frame.selectedTab ~= host:Get("session") then frame:SelectTab(host:Get("session")) end
    local page = frame.tabPages[frame.selectedTab]
    if meterPanel:GetParent() ~= page then
        meterPanel:SetParent(page)
        meterPanel:ClearAllPoints()
        meterPanel:SetAllPoints(page)
        scrollOffset = 0
    end
    if key == "metric" then scrollOffset = 0 end
    local compact, locked = host:Get("compact"), host:Get("locked")
    host:AttachGameFrame(frame, host:Get("bgOpacity"), not compact)
    if locked or (compactShown ~= nil and compactShown ~= compact) then
        frame.grip:FinishSizing()
        frame:GetScript("OnDragStop")(frame)
    end
    frame:SetMovable(not locked)
    frame:SetResizable(not locked)
    frame.grip:SetShown(not locked)
    frame.grip:EnableMouse(not locked)
    frame:SetCloseShown(not locked and not compact)
    testBadge:ClearAllPoints()
    testBadge:SetPoint("TOPRIGHT", frame, "TOPRIGHT", locked and -10 or -35, -8)
    local showFooter = not locked and not compact
    if footerShown ~= showFooter or compactShown ~= compact then
        compactShown, footerShown = compact, showFooter
        frame.tabBar:SetShown(not compact)
        frame.footer:SetShown(showFooter)
        frame.divider:SetShown(showFooter)
        frame.content:ClearAllPoints()
        local top = CLUSTER_PAD + (compact and 0 or TAB_HEIGHT)
        local bottom = CLUSTER_PAD + (showFooter and FOOTER_HEIGHT + dividerHeight or 0)
        frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT_CLUSTER_PAD, -top)
        frame.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -RIGHT_CLUSTER_PAD, bottom)
        frame.grip:ClearAllPoints()
        frame.grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", compact and 16 or -5, compact and -16 or 5)
    end
    duration:SetShown(showFooter and host:Get("showTimer"))
    if key == "fade" then fadeLevel, idleFor = 1, 0 end
    UpdateFade(0, true)
    if key == "*" then
        RestorePosition()
    elseif key == "visibleBars" or key == "rowHeight" or key == "showHeaders" or key == "locked" or key == "compact" or key == "barGap" then
        UpdateBounds()
        local height = Window.HeightFor(ConfiguredBars())
        if frame:GetHeight() ~= height then
            local cx, cy = frame:GetCenter()
            if cx and cy then
                local left, top = cx - frame:GetWidth() / 2, cy + frame:GetHeight() / 2
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            end
            frame:SetHeight(height)
        end
        SavePosition(frame)
    end
    Layout()
    self:UpdateVisibility()
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_RESET",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED",
}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    dirty = true
    if event == "PLAYER_REGEN_ENABLED" then combatEndedAt = GetTime()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_ENTERING_WORLD" then combatEndedAt = nil end
    if not frame then return end
    if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        frame.grip:FinishSizing()
        Window:ApplySettings("visibleBars")
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED"
        or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        Window:UpdateVisibility()
        UpdateFade(0, true)
    end
end)

host:OnInitialize(function()
    StaticPopupDialogs.BAZDPS_RESET = {
        text = "Clear all recorded combat sessions? This also clears the game's damage meter.",
        button1 = "Reset", button2 = CANCEL,
        OnAccept = function()
            if Meter:CanReset() and Meter:Reset() then Window:Refresh() end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    Window:ApplySettings()
end)
host:OnSettingChanged(function(key)
    if key ~= "window" then Window:ApplySettings(key) end
end)
