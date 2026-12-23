local loadWorld,rotation=...
local function world(class,spells)
    local s=loadWorld(rotation,class,spells)
    s.combat=true
    return s
end
for class,id in pairs({MAGE=133,WARRIOR=78,HUNTER=3044,PRIEST=585,
    ROGUE=1752,DRUID=5176,SHAMAN=403,PALADIN=21084,WARLOCK=686}) do
    local s=world(class,{[id]="Basic"})
    assert(s.nextSpell()==id,class)
    s.profile.rotationMode="area"
    assert(s.nextSpell()==id,class.." area fallback")
    s.blocked[id]=true
    assert(not s.nextSpell(),class.." unavailable")
end
local function expect(s,id)
    local got=s.nextSpell()
    assert(got==id,("expected %s got %s"):format(tostring(id),tostring(got)))
end
local r=world("ROGUE",{[5171]="Slice",[1752]="SS",[2098]="Eviscerate",[1766]="Kick",[5277]="Evasion"})
expect(r,1752)
r.points=1;expect(r,5171)
r.auras.Slice={};expect(r,1752)
r.points=5;expect(r,2098)
r.points="restricted";expect(r,1752)
r.casting=true;r.hp=10
assert(r.nextSpell(4)==1766 and r.nextSpell(5)==5277)
local d=world("DRUID",{[5176]="Wrath",[1082]="Claw",[6807]="Maul",[1822]="Rake",[1079]="Rip"})
expect(d,5176)
d.powerType=1;expect(d,6807)
d.powerType=3;expect(d,1822)
d.auras.Rake={};expect(d,1082)
d.points=5;expect(d,1079)
local w=world("WARRIOR",{[100]="Charge",[772]="Rend",[12294]="Mortal Strike",[78]="Heroic Strike"})
w.combat=false;expect(w,100)
w.combat=true;expect(w,772)
w.auras.Rend="restricted";expect(w,12294)
w.readyAt[12294]=6;expect(w,78)
w.time=7;expect(w,12294)
local h=world("HUNTER",{[1130]="Mark",[1978]="Sting",[3044]="Arcane",[2643]="Multi"})
h.combat=false;expect(h,1130)
h.combat=true;expect(h,1978)
h.auras.Sting={};expect(h,3044)
h.profile.rotationMode="area";expect(h,2643)
local p=world("PRIEST",{[589]="Pain",[8092]="Blast",[15407]="Flay"})
p.combat=false;expect(p,8092)
p.combat=true;expect(p,589)
p.auras.Pain={};expect(p,8092)
p.readyAt[8092]=5;expect(p,15407)
p.channel="Flay";expect(p,nil)
p.channel=nil;p.auras.Pain=nil;expect(p,589)
local a=world("PALADIN",{[20271]="Judgement",[24275]="Hammer",[21084]="Seal"})
a.blocked[24275]=true;expect(a,21084)
a.auras.Seal={};a.blocked[20271]=false;expect(a,20271)
a.blocked[24275]=false;expect(a,24275)
local s=world("SHAMAN",{[8050]="Flame",[17364]="Storm",[403]="Bolt",[8042]="Earth"})
expect(s,8050)
s.auras.Flame={};expect(s,17364)
s.readyAt[17364]=8;expect(s,8042)
s.auras["Maelstrom Weapon"]={applications=5};expect(s,403)
local l=world("WARLOCK",{[172]="Corruption",[980]="Bane",[686]="Bolt",[12345]="Wrack"})
l.combat=false;expect(l,686)
l.combat=true;expect(l,172)
l.auras.Corruption={};expect(l,980)
l.auras.Bane={};expect(l,12345)
l.profile.rotation_WARLOCK_single="686";expect(l,686)
print("Nine class spellbooks, area fallback, resources, forms, effects and reminders passed")

local m=world("MAGE",{[116]="Frostbolt",[5143]="Missiles",[1449]="Explosion",[10]="Blizzard"})
expect(m,5143)
m.profile.rotationFocus="sustained";expect(m,116)
m.profile.rotationMode="area";expect(m,10)
m.profile.rotationFocus="burst";expect(m,1449)
m.profile.rotation_MAGE_area="10";expect(m,10)
m.profile.rotationFocus="sustained";expect(m,10)
m.profile.rotationMode="single";m.blocked[116]=true;expect(m,5143)
m.profile.rotation_MAGE_single="5143";m.blocked[116]=false;expect(m,5143)
print("Burst, sustained, target modes, overrides and unavailable spells passed")
local f=world("PRIEST",{[589]="Pain",[585]="Smite"})
f.spells={[589]={cost=25},[585]={cast=1.5,cost=20}}
f.amount=65
expect(f,589)
assert(f.nextSpell(2)==585 and f.nextSpell(3)==585)
assert(f.why():find("Forecast +2",1,true))
f.amount=64
assert(f.nextSpell(2)==585 and not f.nextSpell(3))
f.amount=20
expect(f,585)
assert(f.why():find("insufficient resources"))
f.amount="restricted"
expect(f,589)
assert(not f.nextSpell(2))
f.amount=100
f.time=2;f.targetHealth=70;f.instance=true
expect(f,585)
assert(f.why():find("too little time") and f.why():find("trash"))
f.profile.rotationEncounter="boss"
expect(f,589)
f.targetHealth=30; f.time=3
expect(f,585)
f.frame.scripts.OnEvent(f.frame,"PLAYER_TARGET_CHANGED")
expect(f,589)
f.targetHealth="restricted"; f.range[589]=false
expect(f,585)
assert(f.why():find("out of range") and f.why():find("target unknown"))
f.speed=1
expect(f,nil)
assert(f.why():find("moving"))
f.speed=0;f.range[589]=true;f.auras.Pain={expirationTime=4}
expect(f,585)
assert(f.nextSpell(2)==589)
f.profile.rotation_PRIEST_single="Smite, Pain"
expect(f,585)
assert(f.why():find("custom priority") and f.why():find("lower priority"))

local t=world("MAGE",{[116]="Frostbolt",[5143]="Missiles",[133]="Fireball",
    [11069]="Improved Fireball",[2136]="Fire Blast",[1463]="Shield",[12042]="Arcane Power"})
t.talents[11069]=2
expect(t,133)
assert(t.why():find("Improved Fireball"))
t.classification="worldboss"
expect(t,12042)
t.auras["Arcane Power"]={}
expect(t,133)
t.pvp=true;t.hp=45
expect(t,116)
assert(t.nextSpell(5)==1463)
t.targetHealth=15
expect(t,2136)
t.profile.rotationEnabled=false
t.tick()
assert(t.why():find("off"))
local q=world("ROGUE",{[1752]="Builder",[2098]="Finish"})
q.spells={[1752]={cost=45},[2098]={cost=35}}
q.points=4;q.amount=100;q.powerType=3
expect(q,1752)
assert(q.nextSpell(2)==2098 and not q.nextSpell(3))
q.points=2;q.targetHealth=19
expect(q,2098)
print("Offline forecast, diagnostics, talents, movement, encounter, execute and lifetime checks passed")

-- Mage specialization rules must work with no action buttons or external addons.
local arc=world("MAGE",{[116]="Frostbolt",[5143]="Arcane Missiles",[1239700]="Arcane Blast",
    [1326082]="Arcane Wrath",[12051]="Evocation",[2139]="Counterspell"})
arc.classification="worldboss";arc.maxMana=6000;arc.amount=6000
expect(arc,1239700)
assert(arc.why():find("plan %- arcane"))
arc.auras["Arcane Blast"]={applications=2}
expect(arc,1239700)
arc.profile.rotationFocus="sustained"
expect(arc,1326082)
arc.auras["Missile Barrage"]={}
expect(arc,5143)
arc.auras["Missile Barrage"]=nil
arc.auras["Arcane Blast"]="restricted"
expect(arc,1326082)
assert(arc.why():find("stacks unknown"))
arc.amount=500;expect(arc,12051)
arc.channel="Evocation";arc.casting=true
expect(arc,nil)
assert(arc.nextSpell(4)==2139)
arc.channel=nil;arc.profile.rotation_MAGE_single="116"
expect(arc,116)
local fire=world("MAGE",{[11366]="Pyroblast",[1237313]="Frostfire Bolt",[2136]="Fire Blast",
    [2948]="Scorch",[2120]="Flamestrike",[1449]="Explosion",[11095]="Improved Scorch"})
fire.talents[11095]=1;fire.classification="worldboss";fire.combat=false
expect(fire,11366)
fire.combat=true
expect(fire,2948)
fire.auras["Heating Up"]={applications=3}
expect(fire,11366)
fire.auras["Heating Up"]=nil
fire.auras["Fire Vulnerability"]={applications=5,expirationTime=30}
expect(fire,2136)
fire.readyAt[2136]=50;expect(fire,1237313)
fire.time=27;expect(fire,2948)
fire.profile.rotationMode="area"
expect(fire,2120)
fire.frame.scripts.OnEvent(fire.frame,"UNIT_SPELLCAST_SUCCEEDED","player","sim",2120)
expect(fire,1449)
fire.time=36
expect(fire,2120)
local frost=world("MAGE",{[116]="Frostbolt",[120]="Cone of Cold",[1240047]="Ice Lance",
    [10]="Blizzard",[11426]="Ice Barrier",[5019]="Shoot"})
frost.spells={[116]={cost=260,cast=2.5},[1240047]={cost=160},[10]={cost=1400,cast=8}}
expect(frost,116)
frost.auras["Winter's Chill"]={applications=5}
expect(frost,120)
frost.range[120]=false
frost.auras["Fingers of Frost"]={applications=1}
expect(frost,1240047)
frost.auras["Fingers of Frost"]={applications="restricted"}
expect(frost,116)
frost.speed=1;expect(frost,1240047)
frost.speed=0;frost.auras["Frigid Power"]={expirationTime=2}
expect(frost,11426)
frost.profile.rotationMode="area";frost.profile.rotationFocus="sustained"
expect(frost,10)
frost.amount=400;expect(frost,5019)
frost.profile.rotationMagePlan="leveling"
assert(frost.why():find("plan %- frost"))
frost.tick()
assert(frost.why():find("plan %- leveling"))
print("Mage specializations, proc consumption cues, AoE timing, mana, channels and overrides passed")

local warrior=world("WARRIOR",{[23881]="Bloodthirst",[78]="Heroic Strike",[5308]="Execute",[12294]="Mortal Strike"})
warrior.amount=68;warrior.powerType=1
expect(warrior,78)
warrior.targetHealth=15;expect(warrior,5308)
warrior.targetHealth=100;warrior.profile.rotationPlan_WARRIOR="Arms"
expect(warrior,12294)
warrior.profile.rotation_WARRIOR_single="23881";expect(warrior,23881)

local rogue=world("ROGUE",{[1241584]="Mutilate",[2098]="Eviscerate"})
rogue.points=4;expect(rogue,2098)
rogue.points=2;rogue.amount=100;rogue.powerType=3
rogue.spells={[1241584]={cost=60},[2098]={cost=35}}
expect(rogue,1241584)
assert(rogue.nextSpell(2)==2098)
local sub=world("ROGUE",{[1325758]="Death Mark",[16511]="Hemorrhage"})
sub.points=4;expect(sub,1325758)
sub.time=2;sub.targetHealth=50;expect(sub,16511)

local hunter=world("HUNTER",{[1293527]="Summon Hawk",[3044]="Arcane Shot",[19434]="Aimed Shot"})
hunter.amount=600;hunter.spells={[1293527]={cost=165,cooldown=6},[3044]={cost=165,cooldown=6},[19434]={cost=310,cast=2,cooldown=6}}
expect(hunter,1293527)
hunter.auras["Summon Hawk"]={applications=2}
expect(hunter,19434)
hunter.readyAt[19434]=8;expect(hunter,3044)
hunter.profile.rotationPlan_HUNTER="Marksmanship";hunter.auras["Summon Hawk"]=nil
expect(hunter,3044)

local pal=world("PALADIN",{[20375]="Seal of Command",[21084]="Righteousness",[10333]="Holy Strike"})
function UnitAttackSpeed() return 2.1 end
expect(pal,21084)
function UnitAttackSpeed() return 3.5 end
expect(pal,20375)
pal.auras.Righteousness={};expect(pal,10333)
local priest=world("PRIEST",{[1309636]="Shadow Word: Death",[15407]="Mind Flay"})
expect(priest,1309636)
priest.hp=60;expect(priest,15407)
priest.hp="restricted";expect(priest,15407)
assert(priest.why():find("backlash risk"))
local shaman=world("SHAMAN",{[17364]="Stormstrike",[421]="Chain Lightning",[403]="Lightning Bolt",[408345]="Fire Nova"})
shaman.profile.rotationMode="area"
expect(shaman,408345)
shaman.auras["Maelstrom Weapon"]={applications=5}
expect(shaman,421)
shaman.profile.rotationMode="single";shaman.speed=2;expect(shaman,403)
shaman.speed=0;shaman.auras["Maelstrom Weapon"]={applications="restricted"};expect(shaman,17364)
local warlock=world("WARLOCK",{[348]="Immolate",[17962]="Conflagrate",[412758]="Incinerate"})
expect(warlock,348)
warlock.auras.Immolate={expirationTime=15};expect(warlock,17962)
warlock.profile.rotationFocus="sustained";expect(warlock,412758)
warlock.time=13;expect(warlock,17962)
warlock.auras.Immolate="restricted";expect(warlock,412758)
local druid=world("DRUID",{[2912]="Starfire",[5176]="Wrath",[1082]="Claw",[6807]="Maul"})
expect(druid,5176)
druid.auras.Eclipse={applications=2};expect(druid,2912)
druid.auras.Eclipse={applications="restricted"};expect(druid,5176)
druid.profile.rotationPlan_DRUID="Balance"
druid.powerType=3;expect(druid,1082)
druid.powerType=1;expect(druid,6807)
print("Class overrides, executes, seals, backlash, proc, form and resource rules passed")

hunter.profile.rotationPlan_HUNTER="Marksmanship"
hunter.profile.rotation_HUNTER_single=""
hunter.readyAt[19434]=0
-- A hybrid spellbook should still respect the chosen plan.
local hybrid=world("HUNTER",{[1317257]="Strider Kick",[1310785]="Sniper Shot",[3044]="Arcane Shot"})
expect(hybrid,1317257)
hybrid.profile.rotationPlan_HUNTER="Marksmanship"
expect(hybrid,3044)
local area=world("DRUID",{[16914]="Hurricane",[5176]="Wrath",[2912]="Starfire"})
area.amount=200;area.spells={[16914]={cost=1495,cast=10},[5176]={cost=120,cast=2}}
area.profile.rotationMode="area";area.profile.rotationFocus="sustained"
expect(area,nil)
assert(area.why():find("Save mana"))
area.profile.rotationFocus="burst";expect(area,5176)
