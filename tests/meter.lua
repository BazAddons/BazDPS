BazDPSDB = { window = { width = 372, height = 245 } }
TestFire("ADDON_LOADED", "BazDPS")
TestFire("PLAYER_LOGIN")
assert(BazDPSWindow and BazDPSWindow:IsShown())
assert(BazDPSWindow.selectedTab == "current")
assert(BazDPS:Get("visibleBars")==6 and BazDPSDB.window.height==nil)
assert(BazDPSWindow:GetHeight()==BazDPS.Window.HeightFor(6))
assert(BazDPSWindow.meterList:GetHeight()==6*(BazDPS:Get("rowHeight")+2)-2)
Current = { combatSources = {
    { name="Mage", classFilename="MAGE", isLocalPlayer=true, totalAmount=3000, amountPerSecond=100.56 },
    { name="Warrior", classFilename="WARRIOR", isLocalPlayer=false, totalAmount=1800, amountPerSecond=60 },
}, maxAmount=3000,durationSeconds=30 }
TestFire("DAMAGE_METER_CURRENT_SESSION_UPDATED")
TestAdvance(.3)
local rows={}
for _, f in ipairs(TestFrames) do
    if f.player and f.dps and f.total then rows[#rows+1]=f end
end
assert(#rows==2, "expected two damage rows, got "..#rows)
assert(rows[1].player.text=="Mage" and rows[1].dps.text=="101" and rows[1].value==3000)
assert(BazDPS:Get("dpsDecimals")==0)
BazDPS:Set("dpsDecimals",1)
assert(rows[1].dps.text=="100.6")
BazDPS:Set("dpsDecimals",2)
assert(rows[1].dps.text=="100.56")
BazDPS:Set("dpsDecimals",0)
assert(rows[1].dps.text=="101")
assert(rows[2].player.text=="Warrior" and rows[2].dps.text=="60" and rows[2].max==3000)

local list = BazDPSWindow.meterList
assert(not BazDPSWindow.scrollBar, "the meter has a visible scrollbar")
local originalSources = Current.combatSources
Current.combatSources = {}
for i=1,10 do
    Current.combatSources[i] = {name="Test "..i,classFilename="MAGE",totalAmount=3000-i,amountPerSecond=100-i}
end
TestFire("DAMAGE_METER_CURRENT_SESSION_UPDATED")
TestAdvance(.3)
assert(rows[1].rank.text=="1" and rows[1].player.text=="Test 1")
list.scripts.OnMouseWheel(list,-1)
assert(rows[1].rank.text=="2" and rows[1].player.text=="Test 2")
function IsShiftKeyDown() return true end
list.scripts.OnMouseWheel(list,-1)
assert(rows[1].rank.text=="5" and rows[1].player.text=="Test 5")
list.scripts.OnMouseWheel(list,1)
assert(rows[1].rank.text=="1")
function IsShiftKeyDown() return false end

-- A drag that crosses the next bar boundary snaps directly to a full row.
local frame, window = BazDPSWindow, BazDPS.Window
local grip = frame.grip
local width,height = frame:GetWidth(),frame:GetHeight()
local cursorX,cursorY=100,100
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return true end
grip.scripts.OnMouseDown(grip,"LeftButton")
grip.scripts.OnUpdate(grip,.1)
assert(frame:GetHeight()==height)
cursorY=95
grip.scripts.OnUpdate(grip,.1)
assert(frame:GetHeight()==height, "partial bar after a short drag")
cursorX,cursorY=110,76
grip.scripts.OnUpdate(grip,.1)
assert(frame:GetWidth()==width+10 and frame:GetHeight()==window.HeightFor(7))
assert(list:GetHeight()==7*(BazDPS:Get("rowHeight")+2)-2)
grip.scripts.OnMouseUp(grip,"LeftButton")
assert(BazDPS:Get("visibleBars")==7)

-- Column labels and the locked footer take their full height with them.
local shownHeight=frame:GetHeight()
local barsHeight=list:GetHeight()
BazDPS:Set("showHeaders",false)
assert(not frame.columnHeader:IsShown() and frame:GetHeight()==shownHeight-27)
assert(list:GetHeight()==barsHeight and BazDPS:Get("visibleBars")==7)
assert(select(2,list:GetPoint())==frame.columnHeader:GetParent())
assert(select(4,frame.content:GetPoint(1))==13 and select(5,frame.content:GetPoint(1))==-32)
assert(select(4,frame.content:GetPoint(2))==-9 and select(5,frame.content:GetPoint(2))==8+32+frame.divider:GetHeight())
BazDPS:Set("showHeaders",true)
assert(frame.columnHeader:IsShown() and frame:GetHeight()==shownHeight)

frame.tabBar.scripts.OnDragStart()
assert(frame.moving)
frame.tabBar.scripts.OnDragStop()
assert(not frame.moving)
frame.columnHeader.scripts.OnDragStart()
assert(frame.moving)
frame.columnHeader.scripts.OnDragStop()
assert(not frame.moving)

BazDPS:Command("lock")
assert(BazDPS:Get("locked") and not frame.movable and not frame.resizable)
assert(not frame.footer:IsShown() and not frame.divider:IsShown() and not frame.grip:IsShown())
assert(not frame.bazClose:IsShown(), "locked meter still has a close button")
assert(frame:GetHeight()==shownHeight-32-frame.divider:GetHeight())
assert(list:GetHeight()==barsHeight)
assert(select(5,frame.content:GetPoint(2))==8)
frame.tabBar.scripts.OnDragStart()
assert(not frame.moving)
local oldShift = IsShiftKeyDown
IsShiftKeyDown = function() return true end
list.scripts.OnDragStart()
assert(not frame.moving)
frame.tabBar.scripts.OnDragStart()
assert(frame.moving and not frame.resizable)
IsShiftKeyDown = oldShift
frame.tabBar.scripts.OnDragStop()
assert(not frame.moving and not frame.movable and BazDPS:Get("locked"))
frame.grip.scripts.OnMouseDown(frame.grip,"LeftButton")
assert(not frame.grip.scripts.OnUpdate)
BazDPS:Command("unlock")
assert(frame.footer:IsShown() and frame.divider:IsShown() and frame.grip:IsShown())
assert(frame.bazClose:IsShown(), "unlocked meter did not restore the close button")
assert(frame:GetHeight()==shownHeight and frame.movable and frame.resizable)

-- The parent alpha fades every part of the meter, including the bars.
local hovering=false
function frame:IsMouseOver() return hovering end
BazDPS:Set("fade",true)
TestAdvance(1.8)
assert(frame:GetAlpha()==0 and frame:IsShown())
assert(frame.bazGame:GetAlpha()==1 and rows[1]:GetAlpha()==1)
hovering=true
TestAdvance(.2)
assert(frame:GetAlpha()==1)
hovering=false
TestAdvance(1.8)
assert(frame:GetAlpha()==0)
TestCombat=true
TestFire("PLAYER_REGEN_DISABLED")
assert(frame:GetAlpha()==1, "entering combat should reveal the entire meter immediately")
TestAdvance(3)
assert(frame:GetAlpha()==1)
TestCombat=false
TestFire("PLAYER_REGEN_ENABLED")
TestAdvance(.5)
assert(frame:GetAlpha()==1)
TestAdvance(1.3)
assert(frame:GetAlpha()==0)
BazDPS:Command("test")
TestAdvance(1.8)
assert(frame:GetAlpha()==1, "test mode should keep the meter visible")
BazDPS:Command("test")
TestAdvance(1.8)
assert(frame:GetAlpha()==0)
BazDPS:Set("fade",false)
assert(frame:GetAlpha()==1 and frame.grip:IsShown())

-- Compact mode is the same live meter with a plain BazLib window and only
-- whole bars. Locking still controls the close button and resizing.
hovering=false
BazDPS:Command("compact")
assert(BazDPS:Get("compact"))
assert(frame.bazGame:IsShown() and frame.bazGame.bazTitleBar==false)
assert(frame.bazGame.layoutName=="ButtonFrameTemplateNoPortrait")
assert(frame.bazGame.TopEdge:GetAtlas()==frame.bazGame.BottomEdge:GetAtlas())
assert(frame.bazGame.TopLeftCorner:GetAtlas()==frame.bazGame.BottomLeftCorner:GetAtlas())
assert(frame.bazGame.TopRightCorner:GetAtlas()==frame.bazGame.BottomRightCorner:GetAtlas())
assert(frame.bazGame.TopEdge.coords[2]==1-3/frame.bazGame.BottomEdge:GetHeight() and frame.bazGame.TopEdge.coords[4]==0)
local function CheckRails(compact)
    for _,side in ipairs({"Left","Right"}) do
        local top = frame.bazGame["Top"..side.."Corner"]
        local bottom = frame.bazGame["Bottom"..side.."Corner"]
        local minHeight = compact and 34 or 58
        local span = minHeight + select(5,top:GetPoint()) - select(5,bottom:GetPoint())
        assert(span-top:GetHeight()-bottom:GetHeight() >= 2, "overlapping side rails")
        assert(math.abs(bottom.coords[2] - .81) < .001)
        if compact then
            assert(math.abs(top.coords[4] - .81) < .001, "bevel crop changed the rail scale")
        end
    end
end
CheckRails(true)
assert(not frame.tabBar:IsShown() and not frame.columnHeader:IsShown())
assert(not frame.footer:IsShown() and not frame.bazClose:IsShown() and not frame.divider:IsShown())
assert(frame:GetHeight()==barsHeight+16 and list:GetHeight()==barsHeight)
assert(select(4,frame.content:GetPoint(1))==13 and select(5,frame.content:GetPoint(1))==-8)
assert(select(4,frame.content:GetPoint(2))==-9 and select(5,frame.content:GetPoint(2))==8)
assert(frame.grip:GetAlpha()==0)
BazDPS:Set("fade",true)
TestAdvance(1.8)
assert(frame:GetAlpha()==0)
TestCombat=true
TestFire("PLAYER_REGEN_DISABLED")
assert(frame:GetAlpha()==1)
TestCombat=false
TestFire("PLAYER_REGEN_ENABLED")
BazDPS:Set("fade",false)
list.scripts.OnDragStart()
assert(frame.moving)
list.scripts.OnDragStop()
assert(not frame.moving)
hovering=true
TestAdvance(.2)
assert(frame.grip:GetAlpha()>0)
BazDPS:Command("lock")
assert(not frame.grip:IsShown() and not frame.bazClose:IsShown() and frame:GetHeight()==barsHeight+16)
BazDPS:Command("compact")
assert(frame.tabBar:IsShown() and frame.bazGame:IsShown() and frame.bazGame.bazTitleBar)
assert(frame.bazGame.TopEdge:GetAtlas()=="_UI-Frame-Metal-EdgeTop")
CheckRails(false)
assert(not frame.bazClose:IsShown() and not frame.footer:IsShown(), "standard layout lost the locked state")
BazDPS:Command("unlock")
assert(frame.bazClose:IsShown() and frame.footer:IsShown() and frame.columnHeader:IsShown())
assert(frame:GetHeight()==shownHeight and list:GetHeight()==barsHeight)
assert(BazDPS:Get("showHeaders"), "compact mode overwrote header preference")

BazDPS:Set("visibleBars",3)
assert(frame:GetHeight()==window.HeightFor(3))
BazDPS:Set("rowHeight",26)
assert(list:GetHeight()==3*28-2 and frame:GetHeight()==window.HeightFor(3))
local shown=0
for _,f in ipairs(TestFrames) do
    if f.player and f.dps and f.total and f:IsShown() then shown=shown+1 end
end
assert(shown==3, "a partial or extra bar was visible")
list.scripts.OnMouseWheel(list,-1)
Current.combatSources=originalSources
TestFire("DAMAGE_METER_CURRENT_SESSION_UPDATED")
TestAdvance(.3)
assert(rows[1].rank.text=="1" and rows[1].player.text=="Mage", "shorter list did not reset the offset")

-- Test mode uses simulated data, does not clear the game meter, and is
-- temporary. Returning to live mode restores the real sample rows.
BazDPS:Command("test")
assert(BazDPS.Meter:IsTesting() and frame.reset.disabled)
local sample = BazDPS.Meter:Read("current")
assert(#sample.combatSources==20)
local previous = sample.combatSources[1].totalAmount
TestAdvance(1.2)
assert(BazDPS.Meter:Read("current").combatSources[1].totalAmount>previous)
assert(rows[1].player.text~="Mage")
BazDPS:Command("test")
assert(not BazDPS.Meter:IsTesting() and rows[1].player.text=="Mage")

Overall = { combatSources={ {name="Warrior",classFilename="WARRIOR",totalAmount=8000,amountPerSecond=80} }, maxAmount=8000,durationSeconds=100 }
BazDPSWindow:SelectTab("overall")
assert(BazDPS:Get("session")=="overall")
assert(rows[1].player.text=="Warrior" and rows[1].dps.text=="80" and not rows[2]:IsShown())
BazDPS:Set("showTotal",false)
assert(not rows[1].total:IsShown())
BazDPS:Set("showRank",false)
assert(not rows[1].rank:IsShown())
BazDPS:Command("")
assert(not BazDPSWindow:IsShown())
BazDPS:Command("show")
assert(BazDPSWindow:IsShown())
-- Automatic visibility is independent of the manual on/off setting.
BazDPS:Set("combatOnly",true)
assert(not frame:IsShown())
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
assert(frame:IsShown())
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
assert(not frame:IsShown())
BazDPS:Set("combatOnly",false)
assert(frame:IsShown())

BazDPS:Set("groupVisibility","group")
assert(not frame:IsShown())
TestGroup = true
TestFire("GROUP_ROSTER_UPDATE")
assert(frame:IsShown())
BazDPS:Set("combatOnly",true)
assert(not frame:IsShown())
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
assert(frame:IsShown())
TestRaid = true
TestFire("GROUP_ROSTER_UPDATE")
assert(frame:IsShown())
BazDPS:Set("groupVisibility","party")
assert(not frame:IsShown())
BazDPS:Set("groupVisibility","raid")
assert(frame:IsShown())
TestRaid = false
TestFire("GROUP_ROSTER_UPDATE")
assert(not frame:IsShown())
BazDPS:Set("groupVisibility","party")
assert(frame:IsShown())

-- Leaving combat or the group hides the meter, but never changes the saved
-- switch or clears combat history. Test mode can still be used while solo.
TestCombat, TestGroup = false, false
TestFire("PLAYER_REGEN_ENABLED")
TestFire("GROUP_ROSTER_UPDATE")
assert(not frame:IsShown() and BazDPS:Get("showWindow"))
BazDPS:Command("test")
assert(frame:IsShown())
BazDPS:Command("test")
assert(not frame:IsShown())
BazDPS:Command("hide")
TestCombat, TestGroup = true, true
TestFire("GROUP_ROSTER_UPDATE")
TestFire("PLAYER_REGEN_DISABLED")
assert(not frame:IsShown())
BazDPS:Command("show")
assert(frame:IsShown())
TestCombat, TestGroup = false, false
BazDPS:Set("combatOnly",false)
BazDPS:Set("groupVisibility","any")
assert(frame:IsShown())

BazDPS:Command("reset")
assert(TestPopup.which=="BAZDPS_RESET")
StaticPopupDialogs.BAZDPS_RESET.OnAccept()
assert(ResetCalled)

-- The shared popup is also available while compact and locked.
BazDPS:Set("compact",true)
BazDPS:Set("locked",true)
list.scripts.OnMouseUp(list,"RightButton")
local function Find(menu, label)
    for _, entry in ipairs(menu.entries) do
        if entry.label == label then return entry end
    end
end
assert(TestMenu.entries[1].label=="BazDPS")
local dividers=0
for _, entry in ipairs(TestMenu.entries) do
    if entry.kind=="divider" then dividers=dividers+1 end
end
assert(dividers==3)
assert(Find(TestMenu,"Lock window").selected())
Find(TestMenu,"Lock window").action()
assert(not BazDPS:Get("locked"))
Find(TestMenu,"Compact mode").action()
assert(not BazDPS:Get("compact"))
local stat=Find(TestMenu,"Statistic")
assert(#stat.entries==11)
Find(stat,"Healing done").action()
assert(TestMetric==Enum.DamageMeterType.HealingDone and rows[1].dps.text=="8000")
BazDPS:Set("showTotal",true)
assert(rows[1].total:IsShown() and rows[1].total.text=="80")
Find(stat,"Interrupts").action()
assert(TestMetric==Enum.DamageMeterType.Interrupts and not rows[1].total:IsShown())
Find(stat,"Damage per second").action()
assert(TestMetric==Enum.DamageMeterType.Dps and rows[1].dps.text=="80")
Find(Find(TestMenu,"Combat session"),"Current fight").action()
assert(BazDPS:Get("session")=="current")

BazDPS:Set("showClassIcons",true)
assert(rows[1].icon:IsShown())
assert(select(5,rows[1].icon:GetPoint())==0)
assert(select(5,rows[1].player:GetPoint())==-1.5)
assert(select(5,rows[1].rank:GetPoint())==-1.5 and select(5,rows[1].dps:GetPoint())==-1.5)
BazDPS:Set("textScale",1.2)
assert(select(5,rows[1].icon:GetPoint())==0)
assert(math.abs(select(5,rows[1].player:GetPoint())+1.8)<.001)
BazDPS:Set("textScale",1)
BazDPS:Set("showClassIcons",false)
assert(not rows[1].icon:IsShown())
BazDPS:Set("showSeparators",false)
assert(not rows[1].edge:IsShown())
BazDPS:Set("barGap",5)
assert(list:GetHeight()==3*(BazDPS:Get("rowHeight")+5)-5)
BazDPS:Set("classColors",false)
BazDPS:Set("uniformColor","red")
BazDPS:Set("barOpacity",.5)
assert(rows[1].barColor[1]==.78 and rows[1].barColor[4]==.5)

Current.combatSources={}
for i=1,10 do
    Current.combatSources[i]={name="Rank "..i, classFilename="MAGE", isLocalPlayer=i==9,
        totalAmount=3000-i, amountPerSecond=100-i}
end
BazDPS:Set("pinPlayer",true)
rows={}
for _, f in ipairs(TestFrames) do
    if f.player and f.dps and f.total then rows[#rows+1]=f end
end
assert(rows[3].rank.text=="9" and rows[3].player.text=="Rank 9")
BazDPS:Set("wheelStep",2)
list.scripts.OnMouseWheel(list,-1)
assert(rows[1].rank.text=="3" and rows[3].rank.text=="9")
BazDPS:Set("pinPlayer",false)
Current.combatSources=originalSources

BazDPS:Set("combatOnly",true)
BazDPS:Set("combatLinger",2)
TestCombat=true
TestFire("PLAYER_REGEN_DISABLED")
TestCombat=false
TestFire("PLAYER_REGEN_ENABLED")
assert(frame:IsShown())
TestAdvance(1)
assert(frame:IsShown())
TestAdvance(1.1)
assert(not frame:IsShown())
BazDPS:Set("combatOnly",false)
assert(frame:IsShown())

-- Reset preserves saved window placement and clears appearance preferences.
local widthBeforeReset=frame:GetWidth()
BazDPS:ResetSettings()
assert(frame:GetWidth()==widthBeforeReset and BazDPS:Get("window").width==widthBeforeReset)
assert(BazDPS:Get("barGap")==2 and BazDPS:Get("classColors") and BazDPS:Get("dpsDecimals")==0)
assert(#BazDPS:UserGuideProblems(BazDPS.name)==0)
BazDPS:Set("session","overall")

-- Mock restricted values which must flow directly through the native
-- formatting and status bar widgets.
local secret = setmetatable({}, {
    __lt=function() error("secret comparison") end,
    __le=function() error("secret comparison") end,
    __tostring=function() error("secret tostring") end,
})
function issecretvalue(v) return v==secret end
function AbbreviateNumbers(v) if v==secret then return secret end return tostring(v) end
local nativeFormat = rows[1].dps.SetFormattedText
rows[1].dps.SetFormattedText = function(self, fmt, value)
    if value == secret then
        self.receivedFormat = fmt
        self:SetText(secret)
    else
        nativeFormat(self, fmt, value)
    end
end
Overall = {
    combatSources={{name=secret,classFilename="MAGE",isLocalPlayer=true,totalAmount=secret,amountPerSecond=secret}},
    maxAmount=secret, durationSeconds=30,
}
BazDPS.Window:Refresh()
assert(rows[1].player.text==secret and rows[1].dps.text==secret and rows[1].value==secret and rows[1].max==secret)
assert(rows[1].dps.receivedFormat=="%.0f")
BazDPS:Set("dpsDecimals",2)
assert(rows[1].dps.receivedFormat=="%.2f" and rows[1].dps.text==secret)
print("BazDPS smoke passed: window, combat rows, secret values, session tabs, settings, reset")

-- One real menu path, one slash command and three independent windows.
assert(not BazDPS.commands.rotation)
BazDPS.Window:OpenMenu()
Find(Find(TestMenu,"Add window"),"Healing per second").action()
local healing = BazDPS.Windows[2]
assert(BazDPSWindow2:IsShown() and TestMetric==Enum.DamageMeterType.Hps)
assert(healing.config.metric=="hps" and BazDPS:Get("metric")=="dps")
assert(healing.config.session=="current" and BazDPS:Get("session")=="overall")
healing:SetWidth(410)
assert(healing.config.window.width==410 and BazDPS:Get("window").width==widthBeforeReset)
hovering=false
healing:OpenMenu()
local fade = Find(TestMenu,"Fade when not in use")
fade.action()
TestAdvance(2)
assert(fade.selected() and BazDPSWindow2:GetAlpha()==0 and frame:GetAlpha()==1)
fade.action()
BazDPS:Set("fade",true)
TestAdvance(2)
assert(not fade.selected() and BazDPSWindow2:GetAlpha()==1 and frame:GetAlpha()==0)
BazDPS:Set("fade",false)
Find(TestMenu,"Compact mode").action()
assert(healing.config.compact and not BazDPS:Get("compact"))

local enemy = true
function UnitExists() return enemy end
function UnitCanAttack() return true end
function GetNumSubgroupMembers() return 2 end
function UnitIsUnit(unit) return unit=="raid2" end
function UnitName(unit) return unit end
local percents = { player=52, party1=100 }
function UnitDetailedThreatSituation(unit,target)
    assert(target=="target")
    return false,0,percents[unit],123,456
end
local start = #TestFrames
BazDPS:Command("add threat")
local threat = BazDPS.Windows[3]
local first
for i=start+1,#TestFrames do
    local f = TestFrames[i]
    if f.player and f.dps and f.total then first=f break end
end
assert(first.player.text=="party1" and first.dps.text=="100%" and first.max==100)
assert(not BazDPSWindow3.tabButtons.current:IsShown() and BazDPSWindow3.threatTitle:IsShown())
enemy=false
TestFire("PLAYER_TARGET_CHANGED")
assert(not first:IsShown())
enemy=true
percents.party1=nil
TestFire("PLAYER_TARGET_CHANGED")
assert(first:IsShown() and first.player.text=="player" and first.dps.text=="52%")
TestRaid=true
function GetNumGroupMembers() return 2 end
percents={raid1=10,raid2=80}
TestFire("GROUP_ROSTER_UPDATE")
assert(first.player.text=="raid2" and first.dps.text=="80%")
first.dps.SetFormattedText=rows[1].dps.SetFormattedText
percents.raid1=secret
threat:Refresh()
assert(first.value==secret and first.rank.text=="" and first.dps.text==secret)
TestRaid=false
BazDPS:Command("hide")
assert(not BazDPSWindow2:IsShown() and not BazDPSWindow3:IsShown())
BazDPS:Command("show")
BazDPS:Command("test")
assert(first:IsShown() and first.dps.text=="100%")
BazDPS:Command("test")
BazDPSWindow2.bazClose.scripts.OnClick()
BazDPS:Set("showHeaders",false)
assert(not BazDPSWindow2:IsShown() and not BazDPSDB.extraWindows[2] and BazDPSWindow3:IsShown())
BazDPS:Command("add damage")
assert(BazDPS.Windows[2]==healing and healing.config.metric=="damage" and not healing.config.compact)
BazDPS:ResetSettings()
assert(not BazDPSWindow2:IsShown() and not BazDPSWindow3:IsShown())
print("Independent windows, HPS, threat, targeting, restricted values and reuse passed")
