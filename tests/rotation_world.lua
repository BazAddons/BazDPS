-- Offline client fixture. Capture the actual suggestions shown by Rotation.lua.
local loadRotation, class, spells, families = ...
local state={time=0,commands={},messages={},talents={},spells={},range={},combat=false,powerType=0,points=0,hp=100,auras={},blocked={},readyAt={},icons={}}
BazDPSDB={rotationEnabled=true,rotationMode="single"}
BazDPS={OnInitialize=function(_,f) f() end,RegisterOptionsTable=function() end,
    Print=function(_,line) table.insert(state.messages,line) end,
    AddCommand=function(_,key,_,fn) state.commands[key]=fn end,AddToSettings=function() end}
local make=CreateFrame
function CreateFrame(...)
    local frame=make(...)
    state.frame=frame
    local texture=frame.CreateTexture
    function frame:CreateTexture(key,layer,...)
        local t=texture(self,key,layer,...)
        if layer=="ARTWORK" then table.insert(state.icons,t) end
        return t
    end
    return frame
end
function C_Timer.NewTicker(_,fn) state.tick=fn end
function UnitClass() return class,class end
function GetTime() return state.time end
function UnitPowerType() return state.powerType end
function GetComboPoints() return state.points end
function UnitHealth(unit) if unit=="target" then return state.targetHealth or 100 end return state.hp end
function UnitPowerMax() return state.maxMana end
function UnitPower(_,kind) if kind==4 then return state.points end return state.amount end
function UnitIsPlayer() return state.pvp end
function UnitClassification() return state.classification end
function IsInInstance() return state.instance end
function GetUnitSpeed() return state.speed or 0 end
function GetSpellBaseCooldown(id)
    local spell=state.spells[id]
    if spell then return (spell.cooldown or 0)*1000 end
end
C_ClassTalents={GetActiveConfigID=function() return 1 end}
C_Traits={
    GetConfigInfo=function() return {treeIDs={1}} end,
    GetTreeNodes=function() local ids={} for id in pairs(state.talents) do table.insert(ids,id) end return ids end,
    GetNodeInfo=function(_,id) return {activeRank=state.talents[id],activeEntry={entryID=id}} end,
    GetEntryInfo=function(_,id) return {definitionID=id} end,
    GetDefinitionInfo=function(id) return {spellID=id} end,
}
function state.plan()
    return state.why():match("Class plan %- ([^|]+) |")
end
function state.why()
    state.messages={}
    state.commands.why()
    return table.concat(state.messages," | ")
end
function UnitHealthMax() return 100 end
function UnitCanAttack() return true end
function UnitIsDeadOrGhost() return false end
function UnitAffectingCombat() return state.combat end
function UnitChannelInfo(unit) if unit=="player" then return state.channel end end
function UnitCastingInfo(unit)
    if unit=="target" and state.casting then return "Cast",nil,nil,nil,nil,nil,nil,false end
end
function issecretvalue(v) return v=="restricted" end
Enum={SpellBookSpellBank={Player=1},SpellBookItemType={FutureSpell=9}}
local learned,labels={},{}
for id,label in pairs(spells) do
    labels[id]=label
    learned[#learned+1]={name=label,spellID=id,itemType=1}
end
C_SpellBook={
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {numSpellBookItems=#learned} end,
    GetSpellBookItemInfo=function(i) return learned[i] end,
}
C_UnitAuras={GetAuraDataBySpellName=function(unit,label) return state.auras[label] end}
C_Spell={
    IsSpellInRange=function(id) return state.range[id] end,
    GetSpellInfo=function(id)
        local data=state.spells[id]
        if data then return {castTime=(data.cast or 0)*1000,minRange=0} end
    end,
    GetSpellPowerCost=function(id)
        local data=state.spells[id]
        if data and data.cost then return {{type=state.powerType,cost=data.cost}} end
    end,
    GetSpellName=function(id) return labels[id] or (families and families[id]) end,
    GetSpellTexture=function(id) return id end,
    IsSpellUsable=function(id) return labels[id] and not state.blocked[id] end,
    GetSpellCooldown=function(id)
        return {isActive=(state.readyAt[id] or 0)>state.time,isEnabled=true}
    end,
}
loadRotation()
state.profile=BazDPSDB
function state.nextSpell(slot)
    state.tick()
    local icon=state.icons[slot or 1]
    if state.frame:IsShown() and icon:IsShown() and (slot or 1)~=1 then return icon.texture end
    if state.frame:IsShown() and icon:IsShown() and icon:GetAlpha()==1 then return icon.texture end
end
return state
