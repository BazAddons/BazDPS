local loadRotation = ...
local options, tick, strip, message
local p = {}
BazDPSDB=p
local bars = {config={commands={}},
    Print=function(_,text) message=(message or "")..text end}
BazDPS = {Print=bars.Print, OnInitialize=function(_,f) f() end,
    RegisterOptionsTable=function(_,_,f) options=f().args end,
    AddCommand=function(_,_,_,fn) bars.config.commands.rotation={handler=fn} end,
    AddToSettings=function() end, RefreshOptions=function() end}
local function noop() end
local function widget()
    return {RegisterEvent=noop,SetScript=function(self,_,fn) self.event=fn end,SetRotation=function(self,v) self.angle=v end,SetHeight=noop,SetWidth=noop,SetColorTexture=function(self,r,g,b) self.tint=g end,SetSize=noop, SetPoint=function(self,_,_,anchor,x,y) self.anchor,self.x,self.y=anchor,x,y end, SetAlpha=function(self,v) self.alpha=v end, SetTexCoord=noop, SetBlendMode=noop,
        SetTexture=function(self,t) self.texture=t end,
        SetVertexColor=function(self,r,g,b) self.green=g end,
        Hide=function(self) self.visible=false end, Show=function(self) self.visible=true end,
        SetShown=function(self,v) self.visible=v end, IsVisible=function(self) return not self.hidden end,
        CreateTexture=function(self,_,layer) self.tex=widget(); self.parts=self.parts or {}; table.insert(self.parts,self.tex); if layer=="OVERLAY" and not self.cue then self.cue=self.tex end; if layer=="ARTWORK" and not self.first then self.first=self.tex end; return self.tex end}
end
function CreateFrame() strip=widget(); return strip end
function wipe(t) for k in pairs(t) do t[k]=nil end end
function UnitClass() return "Mage","MAGE" end
local hostile,hp,flag,secret=true,100,nil,{}
function issecretvalue(v) return v==secret end
function UnitCanAttack() return hostile end
function UnitHealth() return hp end
function UnitHealthMax() return 100 end
function UnitIsDeadOrGhost() return false end
function UnitCastingInfo() return "Fire",nil,nil,nil,nil,nil,nil,flag end
local now=10
function GetTime() return now end
local cooldown,blocked={},{}
local names={[116]="Frostbolt",[205]="Frostbolt",[133]="Fireball",[1449]="Arcane Explosion",[2139]="Counterspell",[1463]="Mana Shield"}
C_Spell = {GetSpellName=function(id) return names[id] end,GetSpellTexture=function(id) return id end,
    IsSpellUsable=function(id) return not blocked[id] end,
    GetSpellCooldown=function(id) return cooldown[id] or {startTime=0,duration=0} end}
C_Timer={NewTicker=function(_,f) tick=f end}
local row={}

for _,id in ipairs({205,133,1449,2139,1463}) do
    row[id]=widget()
    row[id].action={type="spell",data={id=id}}
end
local function lit(id) return row[id].tex and row[id].tex.visible end
-- Default action buttons, no BazBars global.
ActionButton1=row[205]
ActionButton1.action=1
function GetActionInfo(slot) return "spell",205 end
BazBarsStandaloneDB={activeProfile="test",profiles={test={Bars={rotationMode="single",columns=5}}}}
loadRotation()
assert(p.rotationMode=="single" and not p.columns)
p.rotationMode="auto"
tick()
assert(options.rotationEnabled.get()==false and not lit(205) and not strip.visible)
options.rotationEnabled.set(nil,true)
tick()
assert(lit(205) and strip.visible and row[205].cue.visible and strip.cue.visible)
ActionButton1=nil
row[205].action={type="spell",data={id=205}}
BazBars={ForEachRotationButton=function(_,visit)
    for _,btn in pairs(row) do
        if btn.action then visit(btn,"spell",btn.action.data.id) end
    end
end}
tick()
assert(lit(205) and not lit(133))
local cmd=bars.config.commands.rotation.handler
cmd("")
assert(message:find("API missing"))
C_AssistedCombat={IsAvailable=function() return true end,GetNextCastSpell=function() return 133 end}
tick()
assert(lit(133) and not lit(205) and not row[205].cue.visible and row[133].cue.visible)
assert(options.focus.get()=="burst" and options.mode.get()=="auto")
cmd("sustained")
tick()
assert(lit(205) and options.mode.get()=="auto" and options.focus.get()=="sustained")
cmd("aoe")
tick()
assert(lit(1449) and options.mode.get()=="area" and options.focus.get()=="sustained")
cmd("burst")
assert(options.mode.get()=="area" and options.focus.get()=="burst")
cmd("area")
tick()
assert(lit(1449) and not lit(133))
cmd("auto")
C_AssistedCombat.GetNextCastSpell=function() return secret end
tick()
assert(lit(205))
C_AssistedCombat.GetNextCastSpell=function() error("restricted") end
options.rotation_MAGE_single.set(nil,"Fireball, 116")
options.rotationStrip.set(nil,true)
hp,flag=25,false
tick()
assert(strip.visible and lit(133) and lit(2139) and lit(1463))
assert(not row[2139].cue.visible and not row[1463].cue.visible)
assert(row[2139].tex.green==.24 and row[1463].tex.green==1)
hp,flag=secret,secret
cooldown[133]={startTime=secret,duration=secret}
tick()
assert(not lit(2139) and not lit(1463) and not lit(133) and lit(205))
-- A mage can step closer before the pull, but never chase mid-fight.
local combat, moving, minRange=false,false,0
function UnitAffectingCombat() return combat end
function GetUnitSpeed() return moving and 7 or 0 end
local range={[205]=false,[133]=true}
function C_Spell.IsSpellInRange(id) return range[id] end
function C_Spell.GetSpellInfo(id) return {minRange=minRange,castTime=id==2136 and 0 or 2000} end
local function countOrange(widget)
    local n=0
    for _,part in ipairs(widget.parts) do
        if part.visible and part.angle then
            if part.anchor=="TOP" then assert(part.y>=10)
            else
                assert(math.abs(part.x)==3 and math.abs(part.y)==3)
                assert(part.angle*part.x*part.y<0)
            end
        end
        if part.visible and part.tint==.48 then n=n+1 end
    end
    return n
end
cooldown[133]=nil
options.rotation_MAGE_single.set(nil,"")
assert(options.openerBehavior.get()=="strategic")
tick()
assert(lit(205) and not lit(133) and row[205].tex.green==.48)
assert(countOrange(row[205])==12 and countOrange(strip)==12)
range[205]=true
tick()
assert(lit(205) and row[205].tex.green==.95 and countOrange(strip)==0)
range[205]=false
options.openerBehavior.set(nil,"immediate")
tick()
assert(lit(133) and not lit(205))
options.openerBehavior.set(nil,"custom")
options.openerSpell.set(nil," Frostbolt ")
tick()
assert(lit(205) and row[205].tex.green==.48)
options.openerSpell.set(nil,"133")
tick()
assert(lit(133) and not lit(205))
options.openerSpell.set(nil,"Unknown")
tick()
assert(lit(133))
options.openerBehavior.set(nil,"strategic")
minRange=8
tick()
assert(lit(133) and not lit(205))
minRange=0
blocked[205]=true
tick()
assert(lit(133) and not lit(205))
blocked[205]=false
combat=true
tick()
assert(lit(133) and not lit(205) and countOrange(strip)==0)
names[2136]="Fire Blast"
row[2136]=widget()
row[2136].action={type="spell",data={id=2136}}
moving=true
tick()
assert(lit(2136) and not lit(205) and not lit(133))
moving=false
row[2136].action=nil
range[205]=true
options.rotation_MAGE_single.set(nil,"Fireball, 116")
-- Transition into combat while cooldown timings become secret.
function UnitAffectingCombat() return true end
cooldown[133]={isActive=false,isEnabled=true,startTime=secret,duration=secret}
tick()
assert(lit(133) and strip.visible)
cooldown[133]={isActive=true,isOnGCD=true,startTime=secret,duration=secret}
cooldown[61304]={isActive=true}
strip.event(strip,"SPELL_UPDATE_COOLDOWN",133)
tick()
assert(lit(133))
cooldown[133].isOnGCD=false
strip.event(strip,"SPELL_UPDATE_COOLDOWN")
blocked[205]=true
tick()
assert(strip.visible and not strip.cue.visible and strip.first.alpha<1 and not lit(133) and not lit(205))
cooldown[133].isActive=false
tick()
assert(strip.visible and strip.first.alpha==1 and lit(133))
local dead=secret
function UnitIsDeadOrGhost(unit) if unit=="target" then return dead end return false end
tick()
assert(strip.visible and lit(133))
dead=true
tick()
assert(not strip.visible and not lit(133))
dead=false
cooldown[133].isEnabled=false
function UnitAffectingCombat() return false end
row[205].action=nil
tick()
assert(not lit(205) and not strip.visible)
cooldown[133]=nil
blocked[205]=nil
tick()
assert(lit(133))
hostile=false
tick()
assert(not lit(133) and not strip.visible)
hostile=true
options.rotationEnabled.set(nil,false)
tick()
assert(not lit(133))
function UnitAffectingCombat() return true end
-- No bar addon, no visible action buttons, only the character spellbook.
BazBars=nil
options.rotationEnabled.set(nil,true)
options.rotation_MAGE_single.set(nil,"")
options.rotationArcane.set(nil,true)
names[30451]="Arcane Blast"
names[5143]="Arcane Missiles"
Enum={SpellBookSpellBank={Player=1},SpellBookItemType={FutureSpell=9}}
local learned={30451,5143,205}
C_SpellBook={
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {numSpellBookItems=#learned} end,
    GetSpellBookItemInfo=function(slot)
        local id=learned[slot]
        return {name=names[id], spellID=id, itemType=1}
    end
}
local stacks,proc=1,false
C_UnitAuras={GetAuraDataBySpellName=function(_,label)
    if label=="Arcane Blast" then return {applications=stacks} end
    if proc then return {} end
end}
strip.event()
tick()
assert(strip.visible and strip.first.texture==30451)
stacks=2
tick()
assert(strip.first.texture==5143)
stacks,proc=1,true
tick()
assert(strip.first.texture==5143)
stacks,proc=secret,false
tick()
assert(strip.first.texture==5143)
-- The second button stores Frostbolt rank 1 but casts by name.
local frost,macro=widget(),widget()
BazBars={ForEachRotationButton=function(_,visit)
    visit(frost,"spell",116)
    visit(macro,"macro","Rank one")
end}
function GetMacroSpell() return 116 end
function UnitAffectingCombat() return false end
range[205]=false
tick()
assert(strip.first.texture==205 and countOrange(frost)==12 and not macro.tex)
range[205]=true
tick()
assert(frost.tex.visible and frost.tex.green==.95 and countOrange(frost)==0)
options.rotationArcane.set(nil,false)
local slow,channeling
function C_UnitAuras.GetAuraDataBySpellName(unit,label,filter)
    assert(unit=="target" and label=="Frostbolt" and filter=="HARMFUL|PLAYER")
    return slow
end
function UnitChannelInfo(unit)
    if unit=="player" and channeling then return "Arcane Missiles" end
end
strip.event(strip,"UNIT_SPELLCAST_SUCCEEDED","player","cast",205)
tick()
assert(strip.first.texture==5143 and not frost.tex.visible)
function UnitAffectingCombat() return true end
slow={}
tick()
assert(strip.first.texture==5143)
slow=nil
tick()
now=now+.4
channeling=true
tick()
assert(strip.first.texture==5143 and strip.first.alpha<1 and not frost.tex.visible)
channeling=false
tick()
assert(frost.tex.visible and strip.first.texture==205)
strip.event(strip,"UNIT_SPELLCAST_SUCCEEDED","player","cast",205)
tick()
assert(not frost.tex.visible and strip.first.texture==5143)
slow={}
tick()
slow=secret
tick()
slow=nil
now=now+3
tick()
assert(strip.first.texture==5143)
slow={}
tick()
strip.event(strip,"PLAYER_TARGET_CHANGED")
slow=nil
tick()
now=now+1
tick()
assert(strip.first.texture==5143)
-- A full fight with intermittent loss of combat, target and spell data.
strip.event(strip,"PLAYER_REGEN_DISABLED")
function UnitAffectingCombat() return false end
function UnitExists() return true end
function UnitIsFriend() return false end
local texture=C_Spell.GetSpellTexture
C_Spell.GetSpellTexture=function() return secret end
local lines=C_SpellBook.GetNumSpellBookSkillLines
C_SpellBook.GetNumSpellBookSkillLines=function() return 0 end
strip.event(strip,"SPELLS_CHANGED")
for i=1,20 do
    now=now+.15
    hostile=i%2==0 and secret or true
    tick()
    assert(strip.visible and strip.first.visible and strip.first.texture==5143)
    if hostile==secret then assert(strip.first.alpha<1 and not strip.cue.visible) end
end
C_Spell.GetSpellTexture=texture
C_SpellBook.GetNumSpellBookSkillLines=lines
hostile=true
now=now+1
tick()
assert(strip.first.alpha==1 and strip.first.texture==5143)
options.rotation_MAGE_single.set(nil,"Unresolved")
tick()
assert(strip.visible and strip.first.alpha<1 and not strip.cue.visible)
strip.event(strip,"PLAYER_TARGET_CHANGED")
tick()
assert(not strip.visible)
options.rotation_MAGE_single.set(nil,"")
strip.event(strip,"PLAYER_REGEN_ENABLED")
hostile=false
tick()
assert(not frost.tex.visible and not strip.visible)
print("Rotation checks passed")
