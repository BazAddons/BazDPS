-- SPDX-License-Identifier: MIT
local host = BazDPS
local Theme = host.Theme
local windows = {}
host.Windows = windows
host.defaults.extraWindows = {}
local perWindow = { window=true, visibleBars=true, metric=true, session=true, compact=true, locked=true, fade=true }

-- The Forever corner atlases include long straight side rails. Crop just
-- those tails so even a one-row window has room for the tiled side edges.
-- The top bevel is a separate cap whose height is already absent from its UVs.
local function FitMeterCorners(game, compact)
    local function Fit(top, bottom)
        local _, _, _, _, y = bottom:GetPoint()
        local limit = 16 - (y or 0)
        local h = bottom:GetHeight()
        if h > limit then
            local ax,ay,bx,by,cx,cy,dx,dy = bottom:GetTexCoord()
            local t = limit / h
            bottom:SetTexCoord(bx+(ax-bx)*t, by+(ay-by)*t, bx,by,
                dx+(cx-dx)*t, dy+(cy-dy)*t, dx,dy)
            bottom:SetHeight(limit)
        end

        -- The standard layout also reserves 24 units for its tab strip.
        local _, _, _, _, offset = top:GetPoint()
        limit = (compact and 16 or 40) + (offset or 0)
        h = top:GetHeight()
        if h > limit then
            local cap = compact and top.bazBevel and top.bazBevel:GetHeight() or 0
            local t = (limit-cap) / (h-cap)
            local ax,ay,bx,by,cx,cy,dx,dy = top:GetTexCoord()
            top:SetTexCoord(ax,ay, ax+(bx-ax)*t, ay+(by-ay)*t,
                cx,cy, cx+(dx-cx)*t, cy+(dy-cy)*t)
            top:SetHeight(limit)
        end
    end
    Fit(game.TopLeftCorner, game.BottomLeftCorner)
    Fit(game.TopRightCorner, game.BottomRightCorner)
end

-- Keep widget pools, scrolling, drag and fade state local to each frame.
local function CreateMeterWindow(id)
    local Window = {}
    windows[id] = Window

    local function Get(key)
        if Window.config and perWindow[key] then return Window.config[key] end
        return host:Get(key)
    end

    local function Set(key, value)
        if id == 1 or not perWindow[key] then return host:Set(key, value) end
        if not Window.config then return end
        Window.config[key] = value
        if key ~= "window" then Window:ApplySettings(key) end
    end

    local Meter = setmetatable({}, { __index = host.Meter })
    function Meter:View()
        return self.VIEWS[Get("metric")] or self.VIEWS.dps
    end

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
        if Get("compact") then return CLUSTER_PAD * 2 end
        local footer = Get("locked") and 0 or FOOTER_HEIGHT + dividerHeight
        return TAB_HEIGHT + CLUSTER_PAD * 2 + footer
            + (Get("showHeaders") ~= false and HEADER_HEIGHT + CLUSTER_PAD or 0)
    end

    local function RowHeight(rowHeight)
        return rowHeight or Get("rowHeight")
    end

    local function RowGap()
        return Get("barGap") or 2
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
        return math.max(MIN_BARS, math.min(BarLimit(), math.floor(Get("visibleBars"))))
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
        Set("window", {
            x = x - UIParent:GetWidth() / 2,
            y = y - UIParent:GetHeight() / 2,
            width = window:GetWidth(),
        })
    end

    local function UpdateBounds()
        frame:SetResizeBounds(MIN_WIDTH, Window.HeightFor(MIN_BARS), MAX_WIDTH, Window.HeightFor(BarLimit()))
    end

    local function RestorePosition()
        local saved = Get("window")
        UpdateBounds()
        frame:ClearAllPoints()
        frame:SetSize(math.max(MIN_WIDTH, math.min(MAX_WIDTH, tonumber(saved.width) or DEFAULT_WIDTH)),
            Window.HeightFor(ConfiguredBars()))
        if type(saved.x) == "number" and type(saved.y) == "number" then
            frame:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
        else
            local columns = math.max(1, math.floor((UIParent:GetWidth() - 32) / (DEFAULT_WIDTH + 8)))
            local column = (id - 1) % columns
            local row = math.floor((id - 1) / columns)
            frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -32 - column * (DEFAULT_WIDTH + 8),
                235 + row * (frame:GetHeight() + 8))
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
        local secondary = Get("showTotal") and view.rate ~= nil
        local scale = Get("textScale")
        local amount = Get("abbreviateTotals") and 77 or 96
        local rate = 66 + (Get("abbreviateRate") and 0 or Get("dpsDecimals") * 7)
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
        local scale, outline = Get("textScale"), Get("textOutline")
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
        row:SetStatusBarTexture(BAR_TEXTURES[Get("barTexture")] or BAR_TEXTURES.raid)
        row.bg:SetColorTexture(.09, .09, .11, Get("rowOpacity"))
        row.edge:SetShown(Get("showSeparators"))
        local showRank, showIcon = Get("showRank"), Get("showClassIcons")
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
        local textY = -1.5 * Get("textScale")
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
        local showHeaders = not Get("compact") and Get("showHeaders") ~= false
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
        list:SetHeight(VisibleBars() * (Get("rowHeight") + RowGap()) - RowGap())
        local secondary, primaryWidth, secondaryWidth = Columns()
        local primaryLabel, secondaryLabel = Meter:ColumnLabels()
        local height = Get("rowHeight")
        dpsHeader:SetText(primaryLabel)
        damageHeader:SetText(secondaryLabel or "")
        dpsHeader:SetWidth(primaryWidth)
        damageHeader:SetWidth(secondaryWidth)
        damageHeader:SetShown(secondary)
        rankHeader:SetShown(Get("showRank"))
        playerHeader:ClearAllPoints()
        playerHeader:SetPoint("LEFT", Get("showRank") and 26 or 6, 0)
        for index, row in ipairs(rows) do LayoutRow(row, index, height, secondary, primaryWidth, secondaryWidth) end
    end

    local function SetDuration(value)
        if Get("metric") == "threat" then
            duration:SetText(Meter:IsTesting() and "TEST" or "Live target")
            return
        end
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
        local session, message = Meter:Read(Get("session"))
        local sources = session and session.combatSources or {}
        local maximum = session and session.maxAmount
        if not Secret(maximum) and (type(maximum) ~= "number" or maximum <= 0) then maximum = 1 end
        local secondary, primaryWidth, secondaryWidth = Columns()
        local height = Get("rowHeight")
        local decimals = math.max(0, math.min(2, math.floor(tonumber(Get("dpsDecimals")) or 0)))
        local dpsFormat = ("%%.%df"):format(decimals)
        sourceCount = #sources
        local capacity = VisibleBars()
        scrollOffset = math.min(scrollOffset, math.max(0, sourceCount - capacity))
        local shown = math.min(capacity, sourceCount - scrollOffset)
        local pinned
        if Get("pinPlayer") and sourceCount > capacity and capacity > 1 then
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
            row.rank:SetText(session.unranked and "" or tostring(index))
            row:SetMinMaxValues(0, maximum)
            row:SetValue(source.totalAmount)
            local color = Get("classColors") and RAID_CLASS_COLORS and RAID_CLASS_COLORS[source.classFilename]
            local opacity = Get("barOpacity")
            if color then row:SetStatusBarColor(color.r, color.g, color.b, opacity)
            else
                local rgb = BAR_COLORS[Get("uniformColor")] or BAR_COLORS.gold
                row:SetStatusBarColor(rgb[1], rgb[2], rgb[3], opacity)
            end
            if Get("showClassIcons") then PaintClassIcon(row, source.classFilename) end
            row.player:SetText(source.name)
            if source.isLocalPlayer and Get("highlightPlayer") then row.player:SetTextColor(1, .87, .38)
            else row.player:SetTextColor(1, 1, 1) end
            Meter:PaintValues(row, source, dpsFormat)
            row:Show()
        end
        for slot = shown + 1, #rows do rows[slot]:Hide() end
        empty:SetShown(sourceCount == 0)
        empty:SetText(message or "Waiting for combat...")
        SetDuration(session and session.durationSeconds)
        frame.reset:SetEnabled(Get("metric") ~= "threat" and Meter:CanReset() and true or false)
        testBadge:SetShown(Meter:IsTesting() and not Get("compact") and (Get("locked") or not Get("showTimer")))
    end

    local function ScrollByWheel(delta)
        if delta == 0 then return end
        local last = math.max(0, sourceCount - VisibleBars())
        local offset = scrollOffset + (delta > 0 and -1 or 1) * Get("wheelStep")
        if IsShiftKeyDown and IsShiftKeyDown() then offset = delta > 0 and 0 or last end
        offset = math.max(0, math.min(last, offset))
        if offset == scrollOffset then return end
        scrollOffset = offset
        Window:Refresh()
    end

    function Window:Close()
        if id == 1 then return host:Set("showWindow", false) end
        frame:Hide()
        host:Get("extraWindows")[id] = nil
        self.config = nil
    end

    function Window:ShouldShow()
        if id > 1 and not self.config then return false end
        if not Get("showWindow") then return false end
        if Meter:IsTesting() then return true end
        if Get("combatOnly") and not InCombatLockdown() then
            if not combatEndedAt or GetTime() - combatEndedAt >= Get("combatLinger") then return false end
        end

        local mode = Get("groupVisibility")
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
        if enabled and not Get("showWindow") then
            Set("showWindow", true)
        else
            for _, window in pairs(windows) do window:UpdateVisibility() end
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
                return parent:CreateCheckbox(label, function() return Get(key) end, function()
                    Set(key, not Get(key))
                end)
            end
            local function Choice(parent, label, key, value)
                parent:CreateRadio(label, function() return Get(key) == value end, function()
                    Set(key, value)
                end)
            end

            menu:CreateTitle("BazDPS")
            local add = menu:CreateButton("Add window")
            for _, key in ipairs(Meter.VIEW_ORDER) do
                add:CreateButton(Meter.VIEW_LABELS[key], function() host:AddMeterWindow(key) end)
            end
            local statistic = menu:CreateButton("Statistic")
            for _, key in ipairs(Meter.VIEW_ORDER) do
                Choice(statistic, Meter.VIEW_LABELS[key], "metric", key)
            end
            local session = menu:CreateButton("Combat session")
            session:SetEnabled(Get("metric") ~= "threat")
            Choice(session, "Current fight", "session", "current")
            Choice(session, "Overall", "session", "overall")

            menu:CreateDivider()
            Toggle(menu, "Lock window", "locked")
            Toggle(menu, "Compact mode", "compact")
            Toggle(menu, "Fade when not in use", "fade")
            local display = menu:CreateButton("Display")
            Toggle(display, "Column headers", "showHeaders"):SetEnabled(not Get("compact"))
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
            menu:CreateButton(id == 1 and "Hide all meters" or "Remove window", function() Window:Close() end)
        end)
        if not opened then host:ShowOptions() end
    end

    local function AttachDragRegion(region, title)
        local dragging = false
        region:EnableMouse(true)
        region:RegisterForDrag("LeftButton")
        region:HookScript("OnDragStart", function()
            if moving or resizing then return end
            if Get("locked") and not title and not Get("compact") then return end
            frame:GetScript("OnDragStart")(frame, "LeftButton", title)
            dragging = moving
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
        local compact = Get("compact")
        local hovering = frame:IsMouseOver() or (compact and frame.grip:IsVisible() and frame.grip:IsMouseOver())
        local active = moving or resizing or hovering
        local alwaysVisible = not Get("fade") or InCombatLockdown() or Meter:IsTesting()
        local awake = alwaysVisible or active
        idleFor = awake and 0 or idleFor + delta
        local target = (awake or idleFor < Get("fadeDelay")) and 1 or 0
        local previous = fadeLevel
        if alwaysVisible then
            fadeLevel = 1
        elseif fadeLevel < target then
            fadeLevel = math.min(target, fadeLevel + delta / FADE_IN)
        elseif fadeLevel > target then
            fadeLevel = math.max(target, fadeLevel - delta / Get("fadeDuration"))
        end
        if force or previous ~= fadeLevel then frame:SetAlpha(fadeLevel) end
        local showGrip = not Get("locked") and (not compact or active)
        frame.grip:SetAlpha(showGrip and (frame.grip:IsMouseOver() and 1 or .8) or 0)
    end

    local function Build()
        frame = host:CreateWindow({
            name = id == 1 and "BazDPSWindow" or "BazDPSWindow" .. id, width = DEFAULT_WIDTH, height = Window.HeightFor(ConfiguredBars()),
            tabs = { { id = "current", name = "Current fight" }, { id = "overall", name = "Overall" } },
            selectedTab = Get("session"), footerHeight = FOOTER_HEIGHT, tabInset = 40, escape = false,
            opacity = Get("bgOpacity"), onMove = SavePosition,
            onClose = function() Window:Close() end,
            onTabChanged = function(_, id)
                if id ~= Get("session") then Set("session", id) end
            end,
        })
        dividerHeight = frame.divider:GetHeight()
        frame.threatTitle = Text(frame.tabBar, "GameFontNormal")
        frame.threatTitle:SetPoint("LEFT", 12, 0)
        frame.threatTitle:SetText("Threat")

        local startMove, stopMove = frame:GetScript("OnDragStart"), frame:GetScript("OnDragStop")
        frame:SetScript("OnDragStart", function(_, _, title)
            local bounds = not title and not Get("compact") and frame
            if moving or resizing or not host.CanMoveWindow(Get("locked"), bounds) then return end
            frame:SetMovable(true)
            moving = true
            startMove(frame)
        end)
        frame:SetScript("OnDragStop", function()
            if not moving then return end
            moving = false
            stopMove(frame)
            frame:SetMovable(not Get("locked"))
        end)
        frame:HookScript("OnHide", function() frame:GetScript("OnDragStop")(frame) end)
        frame:HookScript("OnMouseUp", function(_, button)
            if button == "RightButton" then Window:OpenMenu(frame) end
        end)
        AttachDragRegion(frame.tabBar, true)
        for _, tab in pairs(frame.tabButtons) do AttachDragRegion(tab, true) end
        frame:SetResizable(true)
        frame.grip = host:CreateWindowResizeGrip(frame, {
            canStart = function() return not Get("locked") and not moving end,
            onStart = function() resizing = true end,
            snapSize = function(_, width, height)
                return width, Window.HeightFor(Window.BarsFor(height))
            end,
            onFinish = function(window)
                resizing = false
                local bars = VisibleBars()
                if not Get("locked") and compactShown == Get("compact")
                    and Get("visibleBars") ~= bars then Set("visibleBars", bars) end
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
            if Get("combatOnly") and combatEndedAt and not Meter:IsTesting()
                and not InCombatLockdown() and not Window:ShouldShow() then
                Window:UpdateVisibility()
                return
            end
            elapsed = elapsed + delta
            local interval = tonumber(Get("updateInterval")) or .25
            if elapsed >= math.max(1, interval) or ((dirty or Meter:IsTesting()) and elapsed >= interval) then
                Window:Refresh()
            end
        end)
        Layout()
    end

    function Window:GetWidth()
        return frame and frame:GetWidth() or tonumber(Get("window").width) or DEFAULT_WIDTH
    end

    function Window:SetWidth(width)
        if not frame then return end
        frame:SetWidth(math.max(MIN_WIDTH, math.min(MAX_WIDTH, width)))
        Layout()
        SavePosition(frame)
        self:Refresh()
    end

    function Window:ResetPosition()
        Set("window", {})
        if frame then RestorePosition() end
    end

    function Window:ApplySettings(key)
        if not frame then Build() end
        local threat = Get("metric") == "threat"
        for _, tab in pairs(frame.tabButtons) do tab:SetShown(not threat) end
        frame.threatTitle:SetShown(threat)
        if frame.selectedTab ~= Get("session") then frame:SelectTab(Get("session")) end
        local page = frame.tabPages[frame.selectedTab]
        if meterPanel:GetParent() ~= page then
            meterPanel:SetParent(page)
            meterPanel:ClearAllPoints()
            meterPanel:SetAllPoints(page)
            scrollOffset = 0
        end
        if key == "metric" or key == "*" then scrollOffset = 0 end
        local compact, locked = Get("compact"), Get("locked")
        local game = host:AttachGameFrame(frame, Get("bgOpacity"), not compact)
        if compactShown ~= compact then FitMeterCorners(game, compact) end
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
        duration:SetShown(showFooter and Get("showTimer"))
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
        "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_TARGET_CHANGED",
        "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE",
    }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_, event)
        if id > 1 and not Window.config then return end
        if event == "PLAYER_TARGET_CHANGED" then
            if Get("metric") == "threat" then
                scrollOffset = 0
                Window:Refresh()
            end
            return
        end
        if event == "UNIT_THREAT_LIST_UPDATE" or event == "UNIT_THREAT_SITUATION_UPDATE" then
            if Get("metric") == "threat" then dirty = true end
            return
        end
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

    return Window
end

host.Window = CreateMeterWindow(1)

-- WoW frames cannot be destroyed. Reuse a closed frame with fresh settings.
local function Activate(id, config)
    local window = windows[id] or CreateMeterWindow(id)
    -- Seed new and pre-upgrade windows once, preserving explicit false.
    if config.fade == nil then config.fade = host:Get("fade") end
    window.config = config
    window:ApplySettings("*")
    return window
end

function host:AddMeterWindow(metric)
    if not self.Meter.VIEWS[metric] then
        return self:Print("Use /bdps add followed by " .. table.concat(self.Meter.VIEW_ORDER, ", "))
    end
    local extras = self:Get("extraWindows")
    local id = 2
    while extras[id] do id = id + 1 end
    extras[id] = {
        window = {}, metric = metric, session = "current", visibleBars = self:Get("visibleBars"),
        locked = false, compact = false,
    }
    if not self:Get("showWindow") then self:Set("showWindow", true) end
    return Activate(id, extras[id])
end

host:AddCommand("add", "add a window, e.g. /bdps add hps or /bdps add threat", function(arg)
    return host:AddMeterWindow(arg == "" and "hps" or arg:lower())
end)

host:OnInitialize(function()
    StaticPopupDialogs.BAZDPS_RESET = {
        text = "Clear all recorded combat sessions? This also clears the game's damage meter.",
        button1 = "Reset", button2 = CANCEL,
        OnAccept = function()
            if host.Meter:CanReset() and host.Meter:Reset() then
                for _, window in pairs(windows) do window:Refresh() end
            end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    host.Window:ApplySettings()
    for id, config in pairs(host:Get("extraWindows")) do
        Activate(id, config)
    end
end)
host:OnSettingChanged(function(key)
    if key == "window" then return end
    host.Window:ApplySettings(key)
    if perWindow[key] then return end
    for id, window in pairs(windows) do
        if id > 1 and window.config then
            if host:Get("extraWindows")[id] then window:ApplySettings(key)
            else window:Close() end
        end
    end
end)
