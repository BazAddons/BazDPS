-- SPDX-License-Identifier: MIT
local _, private = ...
BazDPS = private.BazHost:Create({
    title = "BazDPS",
    db = "BazDPSDB",
    slash = { "/bazdps", "/bdps" },
    keep = { "window" },
    migrate = function(db)
        -- Older versions stored a freely resized window height in UI units.
        if type(db.window) == "table" and type(db.window.height) == "number" then
            if db.visibleBars == nil then
                db.visibleBars = BazDPS.Window.BarsFor(db.window.height, tonumber(db.rowHeight) or 22)
            end
            db.window.height = nil
        end
    end,
})
local host = BazDPS
host.ICON = "Interface\\Icons\\Ability_Warrior_OffensiveStance"
host.defaults.window = {}

function host:Toggle()
    self:Set("showWindow", not self:Get("showWindow"))
end

local Command = host.Command
function host:Command(message)
    if (message or ""):match("^%s*$") then return self:Toggle() end
    return Command(self, message)
end

host:AddCommand("show", "show the damage meter", function() host:Set("showWindow", true) end)
host:AddCommand("hide", "hide the damage meter", function() host:Set("showWindow", false) end)
host:AddCommand("lock", "lock the damage meter", function() host:Set("locked", true) end)
host:AddCommand("unlock", "unlock the damage meter", function() host:Set("locked", false) end)
host:AddCommand("compact", "toggle the compact layout", function() host:Set("compact", not host:Get("compact")) end)
host:AddCommand("reset", "confirm clearing combat sessions", function() host.Window:ConfirmReset() end)
host:AddCommand("test", "toggle a simulated damage meter", function()
    host.Window:SetTestMode(not host.Meter:IsTesting())
end)
