-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazDPS

host.launcher = private.BazLauncher:Create({
    name = "BazDPS", icon = host.ICON,
    version = function() return host.version end,
    store = function() return BazDPSDB end,
    settings = function() host:ShowOptions() end,
    rightClick = { "show or hide the damage meter", function() host:Toggle() end },
})
host.launcher:AddToSettings(host.settingsSpec)

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function()
    host:RegisterOptionsTable(host.name, { name = "BazDPS", type = "group", args = {} })
    host:AddToSettings(host.name, "BazDPS")

    local pages = {
        { title = "General", sections = { visibility = true, controls = true, minimap = true, reset = true } },
        { title = "Data", sections = { data = true, testing = true } },
        { title = "Appearance", sections = { window = true, bars = true } },
        { title = "Text", sections = { columns = true, numbers = true, typography = true } },
    }
    for index, page in ipairs(pages) do
        local key = host.name .. "-" .. page.title
        host:RegisterOptionsTable(key, function()
            return host:BuildOptionsTableFromSpec(host.name, {
                name = page.title, only = page.sections, headers = true,
            })
        end)
        host:AddToSettings(key, page.title, host.name, index)
    end
    host.launcher:Initialize()
end)

host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
