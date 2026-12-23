local widget = getmetatable(UIParent)
function Mixin(target, ...)
    for _, mixin in ipairs({...}) do
        for key, value in pairs(mixin) do target[key] = value end
    end
    return target
end
function widget:SetFrameStrata(s) self.strata=s end
function widget:GetFrameStrata() return self.strata or "MEDIUM" end
function widget:SetToplevel(v) self.toplevel=v end
function widget:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
function widget:SetValue(v) self.value=v end
function widget:SetStatusBarColor(r, g, b, a) self.barColor={r,g,b,a} end
function widget:SetParent(p) self.parent=p end
function widget:SetFormattedText(fmt, ...) self:SetText(fmt:format(...)) end
function widget:SetFontObject(font) self.fontObject=font end
Enum = Enum or {}
Enum.DamageMeterSessionType = { Current=1, Overall=0 }
Enum.DamageMeterType = { Dps=1, DamageDone=2, Hps=3, HealingDone=4, Absorbs=5,
    DamageTaken=6, AvoidableDamageTaken=7, Interrupts=8, Dispels=9, Deaths=10 }
CLASS_ICON_TCOORDS = { MAGE={0,.25,0,.25} }
function AbbreviateNumbers(n) return tostring(n) end
RAID_CLASS_COLORS = { MAGE={r=.25,g=.78,b=.92}, WARRIOR={r=.78,g=.61,b=.43} }
function IsInGroup() return TestGroup == true or TestRaid == true end
function IsInRaid() return TestRaid == true end
Current = { combatSources = {}, maxAmount=0, durationSeconds=0 }
Overall = { combatSources = {}, maxAmount=0, durationSeconds=0 }
C_DamageMeter = {
    IsDamageMeterAvailable = function() return true, "" end,
    GetCombatSessionFromType = function(session, metric)
        TestMetric = metric
        return session==1 and Current or Overall
    end,
    ResetAllCombatSessions = function() ResetCalled=true end,
}


local function Category(name)
    local category = { name = name, children = {} }
    function category:SetShouldSortAlphabetically() end
    function category:GetSubcategories() return self.children end
    function category:GetName() return self.name end
    function category:GetID() return self.name end
    function category:SetName(value) self.name = value end
    return category
end
function Settings.RegisterCanvasLayoutCategory(_, name) return Category(name) end
function Settings.RegisterCanvasLayoutSubcategory(parent, _, name)
    local category = Category(name)
    parent.children[#parent.children + 1] = category
    return category
end

-- Resizing emits the client's size event, and the shared grip reads bounds.
function widget:SetResizeBounds(minW,minH,maxW,maxH)
    self.resizeBounds = {minW,minH,maxW,maxH}
end
function widget:GetResizeBounds()
    return unpack(self.resizeBounds or {})
end
local setHeight = widget.SetHeight
function widget:SetHeight(h)
    local resized = self:GetHeight() ~= h
    setHeight(self, h)
    if resized and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end
end

function widget:SetMovable(value) self.movable=value end
function widget:SetResizable(value) self.resizable=value end
function widget:StartMoving() assert(self.movable); self.moving=true end
function widget:StopMovingOrSizing() self.moving=false end

local function MenuEntry(kind, label, selected, action)
    local entry = { kind=kind, label=label, selected=selected, action=action, entries={} }
    local function Add(self, child)
        self.entries[#self.entries+1]=child
        return child
    end
    function entry:CreateTitle(text) return Add(self, MenuEntry("title",text)) end
    function entry:CreateDivider() return Add(self, MenuEntry("divider")) end
    function entry:CreateButton(text, onClick) return Add(self, MenuEntry("button",text,nil,onClick)) end
    function entry:CreateCheckbox(text, isSelected, onClick) return Add(self, MenuEntry("checkbox",text,isSelected,onClick)) end
    function entry:CreateRadio(text, isSelected, onClick) return Add(self, MenuEntry("radio",text,isSelected,onClick)) end
    function entry:SetEnabled(value) self.enabled=value end
    return entry
end
MenuUtil = { CreateContextMenu = function(owner, generator)
    TestMenu = MenuEntry("root")
    generator(owner, TestMenu)
end }
function UnitClass() return "Mage","MAGE" end
function UnitCanAttack() return false end
function widget:SetRotation(angle) self.angle=angle end
