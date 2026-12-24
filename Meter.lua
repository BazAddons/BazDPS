-- SPDX-License-Identifier: MIT
-- The game records, aggregates and ranks damage for the group. During combat
-- some fields are secret. Pass them straight to native display widgets.
local host = BazDPS
local Meter = {}
host.Meter = Meter

-- Each view keeps the native combat ranking and chooses which two values
-- can be displayed. Event counters have only a total.
Meter.VIEW_ORDER = { "dps", "damage", "hps", "threat", "healing", "absorbs", "taken", "avoidable", "interrupts", "dispels", "deaths" }
Meter.VIEWS = {
    threat = { label = "Threat", primary = "percent", amount = "Threat %" },
    dps        = { label = "Damage per second", api = "Dps", primary = "rate", amount = "Damage", rate = "DPS" },
    damage     = { label = "Damage done", api = "DamageDone", primary = "amount", amount = "Damage", rate = "DPS" },
    hps        = { label = "Healing per second", api = "Hps", primary = "rate", amount = "Healing", rate = "HPS" },
    healing    = { label = "Healing done", api = "HealingDone", primary = "amount", amount = "Healing", rate = "HPS" },
    absorbs    = { label = "Absorbs", api = "Absorbs", primary = "amount", amount = "Absorbed" },
    taken      = { label = "Damage taken", api = "DamageTaken", primary = "amount", amount = "Taken" },
    avoidable  = { label = "Avoidable damage taken", api = "AvoidableDamageTaken", primary = "amount", amount = "Avoidable" },
    interrupts = { label = "Interrupts", api = "Interrupts", primary = "count", amount = "Interrupts" },
    dispels    = { label = "Dispels", api = "Dispels", primary = "count", amount = "Dispels" },
    deaths     = { label = "Deaths", api = "Deaths", primary = "count", amount = "Deaths" },
}
Meter.VIEW_LABELS = {}
for key, view in pairs(Meter.VIEWS) do Meter.VIEW_LABELS[key] = view.label end

function Meter:View()
    return self.VIEWS[host:Get("metric")] or self.VIEWS.dps
end

function Meter:HasSecondary()
    return self:View().rate ~= nil
end

function Meter:ColumnLabels()
    local view = self:View()
    if view.primary == "rate" then return view.rate, view.amount end
    return view.amount, view.rate
end

-- Temporary sample data for the appearance and resize controls.
local samples = {
    { "Test Player", "MAGE", 74 }, { "Ironbeard", "WARRIOR", 68 },
    { "Willowshade", "DRUID", 46 }, { "Quickblade", "ROGUE", 81 },
    { "Stormarrow", "HUNTER", 62 }, { "Emberlight", "PALADIN", 37 },
    { "Duskwalker", "WARLOCK", 72 }, { "Moonwhisper", "PRIEST", 22 },
    { "Earthcaller", "SHAMAN", 53 }, { "Stoneguard", "WARRIOR", 43 },
    { "Frostspark", "MAGE", 67 }, { "Nightstep", "ROGUE", 64 },
    { "Oakheart", "DRUID", 31 }, { "Goldfeather", "HUNTER", 57 },
    { "Dawnshield", "PALADIN", 29 }, { "Cinderhex", "WARLOCK", 59 },
    { "Brightsong", "PRIEST", 32 }, { "Thundergrove", "SHAMAN", 49 },
    { "Ashwarden", "WARRIOR", 54 }, { "Silverleaf", "HUNTER", 47 },
}
local testStarted

function Meter:IsTesting()
    return testStarted ~= nil
end

function Meter:SetTestMode(enabled)
    testStarted = enabled and GetTime() or nil
end

local function SampleSession(mode, view)
    local seconds = math.max(1, 30 + GetTime() - testStarted)
    if mode == "overall" then seconds = seconds + 180 end
    local sources, total = {}, 0
    for index, sample in ipairs(samples) do
        local amount = math.floor(sample[3] * seconds + 45 * math.sin(seconds / 4 + index) + .5)
        if view.primary == "percent" then
            amount = index == 2 and 100 or math.floor(amount / seconds)
        elseif view.primary == "count" then
            local interval = view.api == "Deaths" and 30 or 18
            amount = math.floor(seconds * (1 + index % 6) / (interval * 3))
        elseif view.api == "HealingDone" or view.api == "Hps" or view.api == "Absorbs" then
            local healer = sample[2] == "PRIEST" or sample[2] == "DRUID"
                or sample[2] == "PALADIN" or sample[2] == "SHAMAN"
            amount = math.floor(amount * (healer and 1.4 or .15))
        elseif view.api == "DamageTaken" or view.api == "AvoidableDamageTaken" then
            amount = math.floor(amount * (sample[2] == "WARRIOR" and 1.5 or .3))
            if view.api == "AvoidableDamageTaken" then amount = math.floor(amount * .2) end
        end
        sources[index] = {
            name = sample[1], classFilename = sample[2], isLocalPlayer = index == 1,
            totalAmount = amount, amountPerSecond = amount / seconds,
        }
        total = total + amount
    end
    table.sort(sources, function(a, b) return a.totalAmount > b.totalAmount end)
    return { combatSources = sources, maxAmount = view.primary == "percent" and 100 or sources[1].totalAmount, totalAmount = total, durationSeconds = seconds }
end

-- Threat belongs to a particular enemy, independent of combat sessions.
local function TargetThreat()
    if not UnitDetailedThreatSituation then return nil, "Threat unavailable on this client." end
    if not UnitExists("target") or not UnitCanAttack("player", "target") then
        return nil, "Target an enemy to see threat."
    end
    local sources, unranked = {}, false
    local raid = IsInRaid()
    local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i = raid and 1 or 0, count do
        local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
        local ok, _, _, percent = pcall(UnitDetailedThreatSituation, unit, "target")
        if not ok then return nil, "Threat temporarily unavailable." end
        local restricted = issecretvalue and issecretvalue(percent)
        if restricted or type(percent) == "number" then
            if restricted then unranked = true end
            local _, class = UnitClass(unit)
            if issecretvalue and issecretvalue(class) then class = nil end
            sources[#sources + 1] = {
                name = UnitName(unit), classFilename = class, totalAmount = percent,
                isLocalPlayer = unit == "player" or UnitIsUnit(unit, "player"), order = i,
            }
        end
    end
    if #sources == 0 then return nil, "Waiting for threat..." end
    if not unranked then
        table.sort(sources, function(a, b)
            if a.totalAmount == b.totalAmount then return a.order < b.order end
            return a.totalAmount > b.totalAmount
        end)
    end
    return { combatSources = sources, maxAmount = 100, unranked = unranked }
end

function Meter:Read(mode)
    local view = self:View()
    if self:IsTesting() then return SampleSession(mode, view) end
    if view == self.VIEWS.threat then return TargetThreat() end
    local api = C_DamageMeter
    local sessions = Enum and Enum.DamageMeterSessionType
    local metrics = Enum and Enum.DamageMeterType
    if not (api and api.GetCombatSessionFromType and sessions and metrics) then
        return nil, "Damage meter data is unavailable on this client."
    end

    if api.IsDamageMeterAvailable then
        local ok, available, reason = pcall(api.IsDamageMeterAvailable)
        if ok and not available then
            return nil, reason and reason ~= "" and reason or "The game has disabled damage meter data."
        end
    end

    local sessionType = mode == "overall" and sessions.Overall or sessions.Current
    local metric = metrics[view.api]
    if metric == nil then return nil, "This combat statistic is unavailable on this client." end
    local ok, session = pcall(api.GetCombatSessionFromType, sessionType, metric)
    if not ok then return nil, "Damage data is temporarily unavailable." end
    if not session then return nil, "Waiting for combat..." end
    return session
end

function Meter:Reset()
    if not (C_DamageMeter and C_DamageMeter.ResetAllCombatSessions) then return false end
    local ok = pcall(C_DamageMeter.ResetAllCombatSessions)
    return ok
end

function Meter:CanReset()
    return not self:IsTesting() and C_DamageMeter and C_DamageMeter.ResetAllCombatSessions ~= nil and not InCombatLockdown()
end

-- Native formatters and FontString:SetFormattedText accept secret numbers.
-- Do not compare or perform arithmetic on those numbers in addon Lua.
local function DrawNumber(label, value, kind, format)
    if not (issecretvalue and issecretvalue(value)) and type(value) ~= "number" then
        label:SetText("-")
    elseif kind == "rate" then
        if host:Get("abbreviateRate") and AbbreviateNumbers then
            label:SetText(AbbreviateNumbers(value))
        else
            label:SetFormattedText(format, value)
        end
    elseif kind == "percent" then
        label:SetFormattedText("%.0f%%", value)
    elseif kind == "count" then
        label:SetFormattedText("%.0f", value)
    elseif host:Get("abbreviateTotals") and AbbreviateNumbers then
        label:SetText(AbbreviateNumbers(value))
    elseif BreakUpLargeNumbers then
        label:SetText(BreakUpLargeNumbers(value))
    else
        label:SetFormattedText("%.0f", value)
    end
end

function Meter:PaintValues(row, source, format)
    local view = self:View()
    if view.primary == "rate" then
        DrawNumber(row.dps, source.amountPerSecond, "rate", format)
        DrawNumber(row.total, source.totalAmount, "amount", format)
    else
        DrawNumber(row.dps, source.totalAmount, view.primary, format)
        if view.rate then DrawNumber(row.total, source.amountPerSecond, "rate", format)
        else row.total:SetText("") end
    end
end
