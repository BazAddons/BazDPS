-- SPDX-License-Identifier: MIT
-- Read-only spell suggestions. Never alter actions, bindings or proc glows.
local host = BazDPS
local page = "BazDPS-Rotation"
local _, class = UnitClass("player")
local function profile() return BazDPSDB end
local function read(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end
local function call(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok then return read(value) end
end

-- Starter priorities by class. Spell IDs resolve to the learned localized rank.
-- Some Forever-only families use English names until their IDs are confirmed.
-- Entries are single target, area, defensive and interrupt, respectively.
local lists = {
    MAGE    = { {116,133,5143,2136}, {1449,10,2120}, {45438,11426,1463}, {2139} },
    WARRIOR = { {100,772,"Spearing Strike",7384,12294,23881,23922,5308,1464,78},
                {1680,845,6343}, {871,12975}, {6552,72} },
    ROGUE   = { {703,5171,2098,"Shank",1752,53}, {13877}, {5277}, {1766} },
    HUNTER  = { {1130,1978,"Summon Hawk",19434,3044,2973,75}, {2643,1510}, {19263}, {} },
    PALADIN = { {24275,21084,20271,"Holy Strike",35395,20473,6603}, {26573}, {642,498}, {} },
    PRIEST  = { {589,2944,8092,15407,585}, {15237}, {17,19236}, {15487} },
    SHAMAN  = { {8050,17364,403,8042}, {421,1535}, {30823,"Astral Shift"}, {8042} },
    WARLOCK = { {172,980,18265,"Wrack",686,5676}, {5740}, {6789,6229}, {} },
    DRUID   = { {8921,2912,5176}, {16914}, {22812}, {16979} },
}
local defaults = lists[class] or {}
local cat = {1822,1079,22568,1082,5221}
local bear = {"Primal Bite","Lacerate",6807,779}
local bearArea = {779}
-- Long fights favor repeatable attacks and maintenance. Reuse the normal
-- list for roles with only one option. These are starter preferences.
local sustained = ({
    MAGE={{116,5143,133,2136},{10,2120,1449}},
    WARRIOR={{100,772,7384,"Spearing Strike",12294,23881,23922,5308,1464,78},{6343,1680,845}},
    ROGUE={{703,5171,2098,1752,"Shank",53}},
    HUNTER={{1130,1978,"Summon Hawk",75,19434,3044,2973},{1510,2643}},
    PALADIN={{24275,21084,"Holy Strike",35395,20271,6603,20473}},
    PRIEST={{589,2944,15407,8092,585}},
    SHAMAN={{8050,17364,403,8042},{1535,421}},
    WARLOCK={{172,980,18265,"Wrack",689,686,5676}},
    DRUID={{8921,5176,2912}},
})[class] or {}
local function longFight()
    return profile().rotationFocus=="sustained"
end
local seals = {21084,20375,21082,20164,20165,20166}
local keys = {"single","area","defense","interrupt"}
local function custom(i) return profile()["rotation_"..class.."_"..keys[i]] or "" end
local names = {}
local function name(id)
    if not names[id] then names[id] = call(C_Spell.GetSpellName,id) end
    return names[id]
end
local function priorities(i)
    local text = custom(i)
    if not text:find("%S") then return defaults[i] or {} end
    local ids = {}
    for token in text:gmatch("[^,]+") do
        token = token:match("^%s*(.-)%s*$")
        if token ~= "" then ids[#ids+1] = tonumber(token) or token end
    end
    return ids
end

local function available()
    local api = C_AssistedCombat
    if not api or not api.GetNextCastSpell then return false, "API missing" end
    if not api.IsAvailable then return true end
    local ok, yes, reason = pcall(api.IsAvailable)
    if ok and read(yes) then return true end
    return false, (ok and read(reason)) or "unavailable"
end
local function native()
    if available() then
        local id = call(C_AssistedCombat.GetNextCastSpell, false)
        if type(id) == "number" and id > 0 then return id end
    end
end

-- A solid outline and a dark-backed chevron stay visible on bright spells
-- and remain distinct from Blizzard's gold proc effect.
local function attackCue(parent, anchor)
    local parts, tint, arrows = {}, {}, {}
    local function part(layer, dark)
        local t = parent:CreateTexture(nil,"OVERLAY",nil,layer)
        if dark then t:SetColorTexture(.01,.04,.06,1)
        else tint[#tint+1]=t end
        parts[#parts+1] = t
        return t
    end
    -- Center both strokes on the button trim. The short diagonal pieces
    -- overlap each straight edge by the 22.5-degree miter allowance.
    local inset, cut = 1.5, 3
    for pass=1,2 do
        local dark = pass==1
        local width = dark and 3 or 2
        local pad = width/2-inset
        local join = width/2*(math.sqrt(2)-1)
        local span = inset+cut-join
        for _,sign in ipairs({-1,1}) do
            local side = sign==-1 and "LEFT" or "RIGHT"
            local edge = sign==-1 and "BOTTOM" or "TOP"
            local h = part(pass+3,dark)
            h:SetPoint(edge.."LEFT",anchor,edge.."LEFT",span,sign*pad)
            h:SetPoint(edge.."RIGHT",anchor,edge.."RIGHT",-span,sign*pad)
            h:SetHeight(width)
            local v = part(pass+3,dark)
            v:SetPoint("TOP"..side,anchor,"TOP"..side,sign*pad,-span)
            v:SetPoint("BOTTOM"..side,anchor,"BOTTOM"..side,sign*pad,span)
            v:SetWidth(width)
            for _,x in ipairs({-1,1}) do
                local corner = edge..(x==-1 and "LEFT" or "RIGHT")
                local diagonal = part(pass+3,dark)
                diagonal:SetSize(cut*math.sqrt(2)+2*join,width)
                diagonal:SetPoint("CENTER",anchor,corner,-x*(inset+cut/2),-sign*(inset+cut/2))
                diagonal:SetRotation(-x*sign*math.pi/4)
            end
            for n=0,2 do
                local arm = part(pass+5,dark)
                arm:SetSize(dark and 13 or 11,dark and 6 or 3)
                arm:SetPoint("CENTER",anchor,"TOP",sign*3.5,n==1 and 18 or 10)
                arm:SetRotation((n==0 and sign or -sign)*math.pi/4)
                arrows[arm] = n>0
            end
        end
    end
    function parts:SetShown(show, advance)
        advance = advance == true
        if self.show==show and self.advance==advance then return end
        self.show,self.advance=show,advance
        for _,t in ipairs(tint) do
            if advance then t:SetColorTexture(1,.48,.04,1) else t:SetColorTexture(0,.95,1,1) end
        end
        for _,t in ipairs(self) do
            t:SetShown(show and (arrows[t]==nil or arrows[t]==advance))
        end
    end
    parts:SetShown(false)
    return parts
end
local colors = { {0,.95,1}, {.1,1,.45}, {1,.24,.08}, {1,.48,.04} }
local marked, buttons, spells, active = {}, {}, {}, {}
local cues = {}
local function clearMark(btn)
    marked[btn]:Hide()
    cues[btn]:SetShown(false)
    active[btn] = nil
end
local function mark(btn, kind)
    local glow = marked[btn]
    if not glow then
        cues[btn] = attackCue(btn,btn)
        glow = btn:CreateTexture(nil,"OVERLAY",nil,3)
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        glow:SetBlendMode("ADD")
        glow:SetPoint("TOPLEFT",btn,"TOPLEFT",-10,10)
        glow:SetPoint("BOTTOMRIGHT",btn,"BOTTOMRIGHT",10,-10)
        marked[btn] = glow
    end
    if active[btn] ~= kind then
        cues[btn]:SetShown(kind==1 or kind==4,kind==4)
        glow:SetVertexColor(unpack(colors[kind]))
        glow:Show()
        active[btn] = kind
    end
end
-- The spellbook drives the independent display. Buttons are optional.
local book, dirty, retryAt = {}, true, 0
local function readBook()
    local fresh = {}
    local api = C_SpellBook
    if not (api and api.GetNumSpellBookSkillLines) then dirty=false; return end
    local bank = Enum.SpellBookSpellBank.Player
    for i=1,call(api.GetNumSpellBookSkillLines) or 0 do
        local line = call(api.GetSpellBookSkillLineInfo,i)
        if line and not line.shouldHide then
            for n=1,line.numSpellBookItems or 0 do
                local slot = (line.itemIndexOffset or 0)+n
                local item = call(api.GetSpellBookItemInfo,slot,bank)
                if item and item.name and item.spellID and not item.isPassive
                    and item.itemType ~= Enum.SpellBookItemType.FutureSpell
                    and not call(api.IsSpellBookItemLowRank,slot,bank) then
                    fresh[item.name:lower()] = item.spellID
                end
            end
        end
    end
    -- SPELLS_CHANGED can precede the repopulation of the spellbook.
    if next(fresh) then
        book,dirty=fresh,false
    else
        retryAt=GetTime()+.5
    end
end

local function register(btn,kind,value)
    local id
    if kind == "spell" then id = read(value)
    elseif kind == "macro" then id = call(GetMacroSpell,read(value)) end
    if type(id) ~= "number" or not btn:IsVisible() then return end
    local label = name(id)
    if label then
        buttons[btn] = id
        spells[id], spells[label:lower()] = id, id
    end
end

-- BazBars stores the dragged rank but casts /cast <name>. Match its
-- effective spellbook rank without changing explicitly ranked macros.
local function registerBazButton(btn,kind,value)
    if kind=="spell" and type(value)=="number" then
        local label=name(value)
        if label then value=book[label:lower()] or value end
    end
    register(btn,kind,value)
end

local prefixes = {"ActionButton","MultiBarBottomLeftButton","MultiBarBottomRightButton",
    "MultiBarLeftButton","MultiBarRightButton","MultiBar5Button","MultiBar6Button","MultiBar7Button"}
local function scan()
    if dirty and GetTime()>=retryAt then readBook() end
    wipe(buttons)
    wipe(spells)
    if BazBars and BazBars.ForEachRotationButton then BazBars:ForEachRotationButton(registerBazButton) end
    if not GetActionInfo then return end
    for _,prefix in ipairs(prefixes) do
        for i=1,12 do
            local btn = _G[prefix..i]
            local slot = btn and read(btn.action)
            if slot and btn:IsVisible() then
                local ok,kind,id = pcall(GetActionInfo,slot)
                if ok then register(btn,read(kind),read(id)) end
            end
        end
    end
end
-- Resolve the localized family name first. The spellbook supplies the player's rank.
local mageNames={
    ["Arcane Blast"]=1239696,["Arcane Wrath"]=1326079,["Frostfire Bolt"]=1237312,
    ["Ice Lance"]=1240047,["Cold Snap"]=11958,["Combustion"]=11129,
    ["Frigid Power"]=1326891,["Heating Up"]=400625,["Fingers of Frost"]=400669,
    ["Missile Barrage"]=1326083,["Frost Nova"]=122,["Improved Scorch"]=11095,
}
local classNames={
    ["Mutilate"]=1241584,["Shank"]=1329549,["Summon Hawk"]=1293527,["Sniper Shot"]=1310785,
    ["Holy Strike"]=10333,["Shadow Word: Death"]=1309636,["Incinerate"]=412758,
    ["Wrack"]=1316697,["Lacerate"]=1235827,["Primal Bite"]=1238070,["Fire Nova"]=408345,
    ["Strider Kick"]=1317257,["Death Mark"]=1325758,["Demonic Brand"]=1293697,
}
local function familyName(key)
    if type(key)~="string" then return name(key) end
    local id=class=="MAGE" and mageNames[key] or classNames[key]
    return id and name(id) or key
end
local function resolve(key)
    if not key then return end
    local label = familyName(key)
    local family = label and label:lower()
    return book[family] or spells[key] or spells[family]
end
-- Forever exposes cooldown activity even when timing values are restricted.
-- isOnGCD is reliable only inside SPELL_UPDATE_COOLDOWN.
local tracked, globalOnly = {}, {}
local function cooldownChanged(id)
    local function refresh(spell)
        local cd = call(C_Spell.GetSpellCooldown,spell)
        globalOnly[spell] = cd and read(cd.isOnGCD)==true and GetTime() or nil
    end
    if id then
        if tracked[id] then refresh(id) end
    else
        for spell in pairs(tracked) do refresh(spell) end
    end
end
local function ready(id)
    tracked[id] = true
    local known = C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook or IsSpellKnown
    if known and not call(known,id) then return false, "not known" end
    if not call(C_Spell.IsSpellUsable,id) then return false, "unusable or missing resources" end
    local cd = call(C_Spell.GetSpellCooldown,id)
    if not cd or read(cd.isEnabled)==false then return false, "disabled or cooldown unavailable" end
    if read(cd.isActive)==false then
        globalOnly[id] = nil
        return true
    end
    if globalOnly[id] and GetTime()-globalOnly[id] < 2 then
        local gcd = call(C_Spell.GetSpellCooldown,61304)
        if gcd and read(gcd.isActive)==true then return true end
    end
    local start,duration = read(cd.startTime),read(cd.duration)
    if not start or not duration then return false, "cooldown active or restricted" end
    if start > 0 and start + duration > GetTime() then
        local gcd = call(C_Spell.GetSpellCooldown,61304)
        if not gcd or read(gcd.startTime) ~= start or read(gcd.duration) ~= duration then return false, "cooldown active" end
    end
    return true
end
-- Distinguish an absent effect from data we cannot read. Never infer that
-- a restricted effect expired. Use the current rank to look up the aura.
local function effect(key,player,anyCaster,filter)
    local query=C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    local label=familyName(key)
    if not query or not label then return end
    local ok,aura=pcall(query,player and "player" or "target",label,
        filter or (player and "HELPFUL" or anyCaster and "HARMFUL" or "HARMFUL|PLAYER"))
    if ok and not (issecretvalue and issecretvalue(aura)) then return aura or false end
end
local dots={[1943]=true,[348]=true,[5570]=true,[14914]=true,[772]=true,[1978]=true,[589]=true,[2944]=true,[8050]=true,
    [172]=true,[980]=true,[18265]=true,[8921]=true,[1822]=true}
local function combo()
    return call(GetComboPoints,"player","target") or call(UnitPower,"player",4) or 0
end
-- One snapshot per update. Unknown values stay unknown, including between targets.
local ctx, samples, talents = {}, {}
local function encounter()
    local mode=profile().rotationEncounter
    if mode and mode~="auto" then return mode end
    if call(UnitIsPlayer,"target") then return "pvp" end
    if call(UnitClassification,"target")=="worldboss" or call(UnitLevel,"target")==-1 then return "boss" end
    for i=1,5 do
        if call(UnitIsUnit,"target","boss"..i) then return "boss" end
    end
    if call(IsInInstance) then return "trash" end
    return "solo"
end
local function readTalents()
    local ranks={}
    local api=C_SpecializationInfo
    local group=call(api and api.GetActiveSpecGroup)
    local config=group and call(api.GetCombatConfigIDForSpecGroup,group)
        or call(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    local t=C_Traits
    local info=config and call(t and t.GetConfigInfo,config)
    if not info then return ranks end
    for _,tree in ipairs(read(info.treeIDs) or {}) do
        for _,node in ipairs(call(t.GetTreeNodes,tree) or {}) do
            local n=call(t.GetNodeInfo,config,node)
            local rank=n and read(n.activeRank)
            if rank and rank>0 then
                local active=read(n.activeEntry)
                local ids=read(n.entryIDs)
                local entry=active and read(active.entryID) or (ids and #ids==1 and read(ids[1]))
                local e=entry and call(t.GetEntryInfo,config,entry)
                local def=e and read(e.definitionID)
                local d=def and call(t.GetDefinitionInfo,def)
                local id=d and read(d.spellID)
                if id then ranks[name(id) or id]=rank end
            end
        end
    end
    return ranks
end
local function snapshot(combat)
    local now=GetTime()
    local hp,max=call(UnitHealth,"target"),call(UnitHealthMax,"target")
    local power=call(UnitPowerType,"player")
    ctx={log={},mode=encounter(),power=power,amount=power and call(UnitPower,"player",power),
        moving=(call(GetUnitSpeed,"player") or 0)>0,now=now}
    if not talents then talents=call(readTalents) or {} end
    if not hp or not max or max<=0 or hp<=0 then wipe(samples); return end
    ctx.hp=hp/max
    local last=samples[#samples]
    if not combat or (last and (last.hp<hp or last.max~=max or now-last.time>3)) then wipe(samples) end
    if not combat then return end
    while samples[1] and now-samples[1].time>6 do table.remove(samples,1) end
    if not samples[1] or now-last.time>=.2 then samples[#samples+1]={hp=hp,time=now,max=max} end
    local first=samples[1]
    if now-first.time>=1 and first.hp>hp then ctx.ttk=hp*(now-first.time)/(first.hp-hp) end
end
local function cost(id)
    local costs=call(C_Spell.GetSpellPowerCost,id)
    if type(costs)~="table" or not ctx.amount then return end
    if #costs==0 then return 0 end
    if #costs==1 and read(costs[1].type)==ctx.power then return read(costs[1].cost) end
end
-- Profiles only order learned abilities. Never change form, stance or equipment.
local plans=({
    WARRIOR={"Arms","Fury"}, ROGUE={"Combat","Assassination","Subtlety"},
    HUNTER={"Beast Mastery","Marksmanship","Survival"}, PALADIN={"Retribution"},
    PRIEST={"Shadow","Holy"}, SHAMAN={"Enhancement","Elemental"},
    WARLOCK={"Affliction","Destruction","Demonology"}, DRUID={"Balance","Cat","Bear"},
})[class]
local planKey="rotationPlan_"..class
local function detectPlan()
    if not plans then return end
    local choice=profile()[planKey]
    if class=="DRUID" then
        -- Resource type is the authoritative form, even under a saved override.
        if ctx.power==3 then return "Cat" end
        if ctx.power==1 then return "Bear" end

    end
    if choice=="leveling" then return choice end
    for _,value in ipairs(plans) do if choice==value then return value end end
    if class=="WARRIOR" then
        if resolve(23881) then return "Fury" end
        if resolve(12294) then return "Arms" end
    elseif class=="ROGUE" then
        if resolve("Death Mark") or resolve(16511) then return "Subtlety" end
        if resolve("Mutilate") then return "Assassination" end
        if resolve(13877) or resolve(13750) then return "Combat" end
    elseif class=="HUNTER" then
        if resolve("Strider Kick") then return "Survival" end
        if resolve("Sniper Shot") then return "Marksmanship" end
        if resolve("Summon Hawk") then return "Beast Mastery" end
    elseif class=="PALADIN" and (resolve("Holy Strike") or resolve(20375)) then return "Retribution"
    elseif class=="PRIEST" then
        if resolve(15407) or resolve("Shadow Word: Death") then return "Shadow" end
        if resolve(14914) then return "Holy" end
    elseif class=="SHAMAN" then
        if resolve(17364) then return "Enhancement" end
        if resolve(421) or resolve("Lightning Mastery") then return "Elemental" end
    elseif class=="WARLOCK" then
        if talents[familyName("Demonic Brand")] or talents["Decimation"] then return "Demonology" end
        if resolve("Incinerate") or resolve(17962) then return "Destruction" end
        if resolve("Wrack") or resolve(18265) then return "Affliction" end
    elseif class=="DRUID" and (resolve(2912) or resolve(5570)) then return "Balance" end
    return "leveling"
end

local function buildList(index)
    local plan=ctx.plan
    if not plan or plan=="leveling" then return end
    if index==2 then
        if class=="WARRIOR" then return plan=="Arms" and {12328,1680,6343,845} or {1680,845,6343} end
        if class=="HUNTER" then return longFight() and {1510,2643} or {2643,1510} end
        if class=="SHAMAN" then return plan=="Enhancement" and {"Fire Nova",421} or {421,"Fire Nova"} end
        if plan=="Bear" then return bearArea end
        if plan=="Cat" then return {} end
        return defaults[2]
    end
    if plan=="Arms" then
        return {100,772,"Spearing Strike",12294,7384,1464,78}
    elseif plan=="Fury" then return {100,23881,7384,"Spearing Strike",1464,78}
    elseif plan=="Subtlety" then return {703,"Death Mark","Shank",1943,2098,16511,1752}
    elseif class=="ROGUE" then
        return {703,5171,2098,"Shank",plan=="Assassination" and "Mutilate" or 1752,1752,53}
    elseif plan=="Survival" then return {1130,2973,1495,13795,"Strider Kick",1978,"Summon Hawk",3044,75}
    elseif class=="HUNTER" then
        if plan=="Beast Mastery" then return {1130,1978,"Summon Hawk",19434,3044,75,2973} end
        if resolve("Sniper Shot") and not longFight() then return {1130,1978,3044,19434,"Sniper Shot",75,2973} end
        return {1130,1978,19434,"Sniper Shot",3044,75,2973}
    elseif plan=="Retribution" then return {20375,21084,"Holy Strike",20271,35395,20473,6603}
    elseif plan=="Shadow" then
        if longFight() then return {589,2944,"Shadow Word: Death",15407,8092,585} end
        return {589,2944,"Shadow Word: Death",8092,15407,585}
    elseif plan=="Holy" then return {14914,585,8092}
    elseif plan=="Enhancement" then return {8050,17364,403,8042}
    elseif plan=="Elemental" then return {8050,403,8042}
    elseif plan=="Demonology" then return {5676,980,348,6353,172,686}
    elseif plan=="Destruction" then return {980,348,172,17962,"Incinerate",686,5676}
    elseif plan=="Affliction" then
        if ctx.mode=="boss" then return {980,172,18265,"Wrack",686,689} end
        return {172,980,18265,"Wrack",686,689}
    elseif plan=="Cat" then return {1822,1079,22568,1082,5221}
    elseif plan=="Bear" then return {"Primal Bite","Lacerate",6807,779}
    elseif plan=="Balance" then return {5570,8921,5176,2912} end
end

local function buildPriority(index,consider,future)
    local plan=ctx.plan
    if not plan or plan=="leveling" then return end
    local function try(key,reason,instant)
        consider(key,false,reason,true,instant,true)
    end
    local points=future and future.points or combo()
    local amount=future and future.amount or ctx.amount
    if class=="SHAMAN" and plan=="Enhancement" then
        local buff=effect("Maelstrom Weapon",true)
        if buff and (read(buff.applications) or 0)>=5 then
            try(index==2 and 421 or 403,"five Maelstrom Weapon stacks",true)
        end
    end
    if index~=1 then return end
    if plan=="Holy" and not longFight() then
        try(585,"direct Holy damage")
    elseif plan=="Balance" then
        local eclipse=effect("Eclipse",true)
        if eclipse and (read(eclipse.applications) or 0)>0 then
            try(5570,"maintain Insect Swarm")
            try(8921,"maintain Moonfire")
            try(2912,"spend Eclipse charge")
        end
    elseif plan=="Cat" then
        if points>=4 and ctx.ttk and ctx.ttk<=3 then try(22568,"finish before the bleed can tick") end
        if effect("Clearcasting",true) then try(5221,"Clearcasting Shred") end
    elseif plan=="Bear" and amount and amount>=65 then try(6807,"excess rage")
    elseif plan=="Assassination" and points>=4 then
        try(5171,"maintain Slice and Dice")
        try(2098,"avoid wasting a Mutilate point")
    elseif plan=="Fury" and amount and amount>=65 then try(78,"excess rage")
    elseif plan=="Retribution" then
        local speed=call(UnitAttackSpeed,"player")
        if speed and speed<2.8 then try(21084,"fast weapon seal") end
    end
    if ctx.mode=="boss" and not longFight() and (not ctx.ttk or ctx.ttk>6) then
        if class=="ROGUE" and amount and amount<45 then try(13750,"boss energy recovery")
        elseif class=="HUNTER" then
            if plan=="Beast Mastery" and call(UnitExists,"pet") and call(UnitIsDeadOrGhost,"pet")==false then
                try(19574,"pet burst")
            end
            try(3045,"ranged burst")
        elseif plan=="Elemental" then try("Lightning Mastery","boss burst") end
    end
end

local function qualifies(key,id,combat,future)
    local points=future and future.points or combo()
    local short=ctx.ttk and ctx.ttk-(future and future.elapsed or 0)<(ctx.mode=="trash" and 7 or 4)
    if key=="Death Mark" then
        if points<4 or (ctx.ttk and ctx.ttk<=6) then return "need points and six seconds to detonate" end
    elseif key==1943 and points<5 then return "saving points for Rupture"
    elseif key==6353 and not effect("Decimation",true) then return "waiting for Decimation"
    elseif key==5676 and ctx.plan=="Demonology" and effect("Demonic Brand")~=false then return "brand applied or unknown"
    elseif key=="Shadow Word: Death" then
        local hp,max=call(UnitHealth,"player"),call(UnitHealthMax,"player")
        if not hp or not max or max<=0 or hp/max<=.6 then return "backlash risk or health unknown" end
    elseif key==17962 then
        local aura=effect(348)
        if not aura then return "requires your Immolate" end
        local expires=read(aura.expirationTime)
        if longFight() and (not expires or expires-ctx.now>3) then return "preserve Immolate ticks" end
    elseif key=="Summon Hawk" then
        local hawk=effect(id)
        if hawk and (read(hawk.applications) or 0)>=2 then return "two hawks active" end
    elseif key=="Lacerate" then
        local bleed=effect(id)
        if bleed then
            local n,expiry=read(bleed.applications),read(bleed.expirationTime)
            if (not n or n>=5) and (not expiry or expiry-ctx.now>3) then return "bleed already stacked" end
        elseif bleed==nil then return "bleed unknown" end
    elseif key==1130 and ctx.plan~="leveling" then
        if effect(id,false,true)~=false then return "mark active or unknown" end
        if short then return "target dying" end
        return
    elseif key==421 and ctx.plan=="Enhancement" then
        local aura=effect("Maelstrom Weapon",true)
        if not aura or (read(aura.applications) or 0)<5 then return "waiting for Maelstrom" end
    elseif key=="Shank" and (future and future.amount or ctx.amount or 0)>80 then return "avoid wasting energy"
    elseif key==2912 and ctx.plan=="Balance" and resolve(5176) then
        local aura=effect("Eclipse",true)
        if not aura or (read(aura.applications) or 0)<1 then return "no confirmed Eclipse charges" end
    end
    if dots[key] or key==1079 then
        if short then return "too little time for periodic damage" end
        local aura=effect(id)
        if aura==nil then return "debuff unknown" end
        if aura then
            local expiry=read(aura.expirationTime)
            if not expiry or expiry<=0 or expiry>ctx.now+(future and future.elapsed or 0)+.25 then return "already applied" end
        end
    end
    if key==100 and combat~=false then return "pull only" end
    if key==703 and (combat~=false or not call(IsStealthed)) then return "requires stealth opener" end
    if key==1130 and (combat or effect(id,false,true)~=false) then return "mark unavailable or already fighting" end
    if key==5171 and (short or points<1 or effect(id,true)~=false) then return "skip setup or need points" end
    if key==2098 or key==1079 or key==22568 then
        local minPoints=key==2098 and ctx.plan=="Assassination" and 4 or 5
        if points<minPoints and not (key~=1079 and points>0 and (short or (ctx.hp and ctx.hp<=.2))) then return "saving combo points" end
    end
    if key==2973 or key==78 or key==6807 or key==845 or key==75 or key==6603 then
        if call(C_Spell.IsCurrentSpell,id) or call(IsAutoRepeatSpell,id) then return "already queued" end
    end
    if key==21084 or key==20375 then
        for _,seal in ipairs(seals) do
            if resolve(seal) and effect(seal,true)~=false then return "seal active or unknown" end
        end
    end
    if key==403 and combat and resolve(17364) and ctx.plan~="Elemental" then
        local buff=effect("Maelstrom Weapon",true)
        if not buff or (read(buff.applications) or 0)<5 then return "waiting for Maelstrom" end
    end
end
local function classList(index)
    if class=="DRUID" then
        local power=call(UnitPowerType,"player")
        if power==3 then return index==1 and cat or {} end
        if power==1 then return index==1 and bear or bearArea end
    end
    return longFight() and sustained[index] or defaults[index] or {}
end
local openers={MAGE=116,PRIEST=8092,WARLOCK=686,SHAMAN=403,DRUID=5176}
local channels={MAGE={5143,10,12051},PRIEST={15407},HUNTER={1510},WARLOCK={5740,689,"Wrack"},DRUID={16914}}
local function isChannel(id)
    for _,key in ipairs(channels[class] or {}) do
        if id==resolve(key) then return true end
    end
end
local function channelSpell()
    local label=call(UnitChannelInfo,"player")
    if not label then return end
    for _,key in ipairs(channels[class] or {}) do
        local id=resolve(key)
        if id and name(id)==label then return id end
    end
end
-- Only a slow observed on this target can expire. A failed or restricted
-- query cannot establish that the target needs a fresh Frostbolt.
local slowSeen, missingSince, launchedUntil = false, nil, 0
local function resetPull()
    slowSeen,missingSince,launchedUntil=false,nil,0
end
local function refreshSlow()
    local query = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    local label = name(116)
    if not query or not label then return false end
    local ok, aura = pcall(query,"target",label,"HARMFUL|PLAYER")
    if not ok or (issecretvalue and issecretvalue(aura)) then
        slowSeen,missingSince=false,nil
    elseif aura then
        slowSeen,missingSince=true,nil
    elseif slowSeen then
        missingSince=missingSince or GetTime()
        return GetTime()-missingSince>=.25
    end
    return false
end
-- The leveling plan stays available even after learning capstone spells.
local function magePlan()
    local plan=profile().rotationMagePlan
    if plan and plan~="auto" then return plan end
    if profile().rotationArcane then return "leveling" end
    if resolve("Arcane Wrath") and resolve("Arcane Blast") then return "arcane" end
    if resolve("Frostfire Bolt") or resolve("Combustion") then return "fire" end
    if resolve("Ice Lance") or resolve("Cold Snap") then return "frost" end
    return "leveling"
end
local flameUntil=0
local function stacks(aura)
    if aura==false then return 0 end
    if aura then return read(aura.applications) end
end
local function expiring(aura,seconds)
    local expiry=aura and read(aura.expirationTime)
    return expiry and expiry>0 and expiry<=ctx.now+seconds
end
local function magePriority(index,combat,future,consider)
    local plan=ctx.plan
    local boss=ctx.mode=="boss"
    local mana=future and future.amount or ctx.amount
    local low=mana and ctx.maxMana and ctx.maxMana>0 and mana/ctx.maxMana<.25
    local function try(key,why,stop)
        consider(key,false,why,true,false,stop)
    end
    local function skip(label,why)
        if not future then ctx.log[#ctx.log+1]=label.." - "..why end
    end
    if combat and low and boss and not ctx.moving and (not ctx.ttk or ctx.ttk>10) then
        try(12051,"recover mana in a long fight",true)
    end
    if index==2 then
        if longFight() and plan~="leveling" and not ctx.moving then
            try(10,"sustained area damage per mana")
        end
        if plan=="frost" then
            try(120,"Frost area burst")
            try(10,"Frost area channel")
        elseif plan=="fire" or plan=="arcane" then
            if combat==false and not ctx.moving then try(2120,"start ground damage",true) end
            if plan=="fire" then
                try(11113,"Blast Wave area burst")
                try(120,"Cone of Cold area burst")
                if ctx.now>=flameUntil then try(2120,"renew ground damage",true)
                else skip("Flamestrike","ground effect still active") end
            end
            if longFight() then try(10,"sustained area channel") end
            try(1449,"instant area damage")
        end
        return
    end
    if not combat then return end
    if ctx.ttk and ctx.ttk<2 then try(2136,"instant finisher") end
    if ctx.mode=="pvp" and effect(116)==false then try(116,"PvP slow") end
    if not future and profile().rotationRefreshSlow~=false and
        (plan=="leveling" or ctx.mode=="solo" or ctx.mode=="pvp") then
        if refreshSlow() then try(116,"refresh expired slow")
        elseif resolve(5143) and not longFight() then skip("Frostbolt refresh","no confirmed slow expiration") end
    end
    if plan=="leveling" then
        if boss and effect(12042,true)==false and not longFight() then try(12042,"boss burst cooldown",true) end
        if not profile().rotationArcane and (talents[name(11069) or "Improved Fireball"] or 0)>
            (talents[name(11070) or "Improved Frostbolt"] or 0) then
            try(133,"more points in Improved Fireball")
        end
        return
    end
    local barrage=effect("Missile Barrage",true)
    if plan=="frost" then
        local chill=stacks(effect("Winter's Chill",false,true))
        local fingers=stacks(effect("Fingers of Frost",true))
        if chill and chill>=5 and not (longFight() and boss) then try(120,"five Winter's Chill stacks",true)
        elseif chill and chill>=5 then skip("Cone of Cold","save mana for sustained boss damage")
        else skip("Cone of Cold","five Winter's Chill stacks not confirmed") end
        if fingers==1 or effect("Frost Nova",false,true) or effect("Frostbite",false,true) then
            try("Ice Lance","frozen target or last Fingers of Frost charge",true)
        else skip("Ice Lance","no confirmed freeze or last charge") end
        local buff=effect("Frigid Power",true)
        if expiring(buff,3) or (buff==false and effect(11426,true)==false and boss) then
            try(11426,"maintain Frigid Power",true)
        end
        if barrage and longFight() then try(5143,"Missile Barrage",true) end
        try(116,"Frost filler")
        try(2136,"instant fallback")
        if ctx.moving then try("Ice Lance","mobile fallback") end
        return
    end
    local heat=stacks(effect("Heating Up",true))
    if heat and heat>=3 then try(11366,"three Heating Up stacks",true)
    else skip("Pyroblast","three Heating Up stacks not confirmed") end
    if plan=="fire" and (boss or (ctx.ttk and ctx.ttk>=15)) then
        local debuff=effect("Fire Vulnerability",false,true)
        local count=stacks(debuff)
        if count and (count<5 or expiring(debuff,4)) and
            (talents[familyName("Improved Scorch")] or debuff) then try(2948,"build or refresh Fire Vulnerability",true) end
        if boss and heat and heat>=2 and not longFight() and effect("Combustion",true)==false then
            try("Combustion","boss burst with Heating Up",true)
        end
    end
    if not (low and longFight()) and (heat or ctx.moving) then try(2136,"build Heating Up",true) end
    if barrage then try(5143,"Missile Barrage",true)
    else skip("Arcane Missiles proc","Missile Barrage not confirmed") end
    if plan=="fire" then
        if longFight() and low then try(2948,"conserve mana with Scorch") end
        try("Frostfire Bolt","Frostfire filler")
        try(133,"Fire filler")
        try(2948,"short Fire cast")
    else
        local blast=effect("Arcane Blast",true)
        if blast==false then blast=effect("Arcane Blast",true,false,"HARMFUL") end
        local count=stacks(blast)
        local limit=longFight() and 2 or 4
        if boss and count and count>=2 and not longFight() and effect(12042,true)==false then
            try(12042,"boss burst with Arcane stacks",true)
        end
        if count and count<limit and not low then
            try("Arcane Blast","build Arcane stacks to "..limit,true)
        else skip("Arcane Blast",low and "conserve mana" or count and "stack limit reached" or "stacks unknown") end
        try("Arcane Wrath","Arcane damage window")
        try(116,"conserve mana between Arcane casts")
        try(133,"fallback filler")
    end
end

-- Opt in per Mage. If the client restricts auras, avoid assuming zero stacks.
local function attackList(index, combat)
    if index ~= 1 or class ~= "MAGE" or custom(1):find("%S") then return priorities(index) end
    if ctx.plan=="arcane" then return {5143,2136,133,116} end
    if ctx.plan=="fire" then return {2136,116,5143} end
    if ctx.plan=="frost" then return {133,5143} end
    if longFight() then return sustained[1] end
    local fallback = combat and resolve(5143) and {5143,2136,133} or priorities(index)
    if not profile().rotationArcane then return fallback end
    local blast = resolve("Arcane Blast")
    if not blast then return fallback end
    local query = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not query then return fallback end
    local barrage = call(query,"player",familyName("Missile Barrage"),"HELPFUL")
    if barrage then return {5143,2136,133} end
    local ok, aura = pcall(query,"player",name(blast),"HARMFUL")
    if not ok or (issecretvalue and issecretvalue(aura)) then return fallback end
    if not aura then
        ok, aura = pcall(query,"player",name(blast),"HELPFUL")
        if not ok or (issecretvalue and issecretvalue(aura)) then return fallback end
    end
    if aura then
        local stacks = read(aura.applications)
        if not stacks then return fallback end
        if stacks >= 2 then return {5143,2136,133} end
    end
    return {blast,5143,2136,133}
end
local openerKey = "rotationOpener_"..class
local builders={[16511]=true,["Mutilate"]=true,[1752]=true,[53]=true,[703]=true,[1822]=true,[1082]=true,[5221]=true}
local spenders={["Death Mark"]=true,[1943]=true,[2098]=true,[5171]=true,[1079]=true,[22568]=true}
local executes={WARRIOR=5308,PALADIN=24275,ROGUE=2098,DRUID=22568,MAGE=2136}
local function pick(index, selected, combat, nativeID, future)
    local attack=index<=2
    local p=profile()
    local standard=attack and not custom(index):find("%S")
    local list=standard and (class~="MAGE" or index==2) and classList(index) or attackList(index,combat)
    if standard and class~="MAGE" then list=buildList(index) or list end
    local opening=attack and combat==false and p.openerBehavior~="immediate"
    local seen={}
    local function consider(key,preferred,reason,builtin,instant,stopForecast)
        local id=resolve(key)
        if seen[id or key] then return end
        seen[id or key]=true
        local function record(why)
            if future then return end
            local label=id and name(id) or (type(key)=="number" and name(key)) or tostring(key)
            ctx.log[#ctx.log+1]=label..(id and (" ["..id.."]") or "").." - "..why
        end
        if not id then return record("not learned or unresolved") end
        if builtin and class=="MAGE" and key==2120 and ctx.now<flameUntil then
            return record("ground effect still active")
        end
        if selected[1] then return record("lower priority") end
        if future and future.used[id] then return end
        local skip=builtin and qualifies(key,id,combat,future)
        if skip then return record(skip) end
        local price=cost(id)
        if future and not price then return end
        if price and price>(future and future.amount or ctx.amount) then
            selected.shortMana=true
            selected.first=selected.first or id
            return record("insufficient resources")
        end
        local ok,why=ready(id)
        if not ok then
            selected.first=selected.first or id
            return record(why)
        end
        local info=call(C_Spell.GetSpellInfo,id)
        if attack and ctx.moving and not instant and (not info or read(info.castTime)~=0 or isChannel(id)) then
            selected.first=selected.first or id
            return record("moving")
        end
        if index~=3 and call(C_Spell.IsSpellInRange,id,"target")==false then
            if not preferred or not info or read(info.minRange)~=0 then return record("out of range") end
            selected.advance=true
            reason="move closer for "..reason
        end
        selected[1],selected.key,selected.price,selected.info=id,key,price,info
        selected.once=instant or stopForecast or not builtin or key==17962 or key=="Shadow Word: Death"
            or key==6353 or key==2973 or key=="Death Mark" or key=="Shank" or key==1130 or key==20375 or key=="Summon Hawk" or (ctx.plan=="Balance" and key==5176) or key=="Lacerate"
        selected.reason=reason
        record(reason)
    end
    if nativeID and standard and (not ctx.plan or ctx.plan=="leveling") and p.openerBehavior~="custom" then consider(nativeID,false,"Forever Assisted Combat") end
    if opening and p.openerBehavior=="custom" then
        local key=(p[openerKey] or ""):match("^%s*(.-)%s*$")
        if key~="" then consider(tonumber(key) or key,true,"custom opener") end
    elseif opening and index==1 and standard and openers[class] and list~=cat and list~=bear and ctx.plan~="Cat" and ctx.plan~="Bear" then
        if ctx.mode=="boss" and (ctx.plan=="fire" or ctx.plan=="arcane") then
            consider(11366,true,"boss opener",true)
        end
        local opener=ctx.plan=="Holy" and (longFight() and 14914 or 585) or ctx.plan=="Destruction" and 348 or openers[class]
        consider(opener,true,"class opener",true)
    end
    if index==1 and standard and combat then
        if ctx.hp and ctx.hp<=.2 and executes[class] and (class~="DRUID" or list==cat or ctx.plan=="Cat") then
            consider(executes[class],false,"finish low health target",true)
        end
        if class=="MAGE" then
            magePriority(index,combat,future,consider)
        elseif class=="WARLOCK" and effect("Shadow Trance",true) then
            consider(686,false,"Shadow Trance proc",true,true)
        end
    end
    if standard and combat and class~="MAGE" then buildPriority(index,consider,future) end
    if standard and index==2 and class=="MAGE" then magePriority(index,combat,future,consider) end
    local reason=index==3 and "low player health" or index==4 and "interruptible enemy cast"
        or not standard and "custom priority" or (longFight() and "sustained" or "burst").." "..keys[index].." priority"
    for _,key in ipairs(list) do
        consider(key,opening and p.openerBehavior~="custom",reason,standard)
    end
    if standard and index==2 and not selected[1] then
        -- Save mana for repeated area channels. Keep the single-target
        -- fallback before the first area spell is learned or while moving.
        local channelPlan=class=="MAGE" or (class=="WARLOCK" and resolve(5740))
            or (ctx.plan=="Balance" and resolve(16914))
        if channelPlan and longFight() and combat and not ctx.moving and selected.shortMana
            and (not ctx.ttk or ctx.ttk>8) then
            if not future then ctx.log[#ctx.log+1]="Save mana for the next area spell" end
            if resolve(5019) and not call(IsAutoRepeatSpell,resolve(5019)) then
                consider(5019,false,"wand while recovering mana",true,false,true)
            end
            return
        end
        return pick(1,selected,combat,nil,future)
    end
    if standard and class=="MAGE" and index==1 then consider(116,false,"fallback attack",true) end
    if standard and index==1 and not selected[1] and combat and selected.shortMana then
        local wand=resolve(5019)
        if wand and not call(IsAutoRepeatSpell,wand) then
            consider(5019,false,"wand while recovering mana",true,false,true)
        end
    end
end

-- Re-run the same priority rules, spending known resources without assuming
-- future regeneration, cooldown resets, procs or changes in range.
local function forecast(index,main)
    if ctx.plan=="leveling" and profile().rotationArcane and not longFight() then return end
    if not main[1] or main.advance or not ctx.amount or ctx.moving then return end
    local future={amount=ctx.amount,elapsed=0,points=combo(),used={}}
    local prev=main
    for slot=2,3 do
        local id,key=prev[1],prev.key
        local cast=prev.info and read(prev.info.castTime)
        local cd=call(GetSpellBaseCooldown or C_Spell.GetSpellBaseCooldown,id)
        if not prev.price or not cast or not cd or prev.once or (isChannel(id) and cast==0)
            or key==75 or key==6603 or key==78 or key==6807 or key==845 then break end
        future.elapsed=future.elapsed+math.max(1.5,cast/1000)
        if ctx.ttk and ctx.ttk<=future.elapsed then break end
        future.amount=future.amount-prev.price
        if builders[key] then future.points=math.min(5,future.points+((key=="Mutilate") and 2 or 1))
        elseif spenders[key] then future.points=0 end
        if class=="HUNTER" then
            local linked=(key==3044 or key=="Summon Hawk") and {3044,"Summon Hawk"}
                or (key==19434 or key==2643 or key=="Strider Kick") and {19434,2643,"Strider Kick"}
            for _,family in ipairs(linked or {}) do
                local sibling=resolve(family)
                if sibling then future.used[sibling]=true end
            end
        end
        if cd>0 or dots[key] or key==1079 or key==5171 or key==21084 then future.used[id]=true end
        if key==8050 or key==8042 then future.used[resolve(8050) or 8050]=true; future.used[resolve(8042) or 8042]=true end
        prev={}
        pick(index,prev,true,nil,future)
        if not prev[1] then break end
        main[slot]=prev[1]
        ctx.log[#ctx.log+1]="Forecast +"..(slot-1).." - "..(name(prev[1]) or prev[1]).." - "..prev.reason
    end
end
local function interruptible(fn, index)
    if not fn then return false end
    local ok, _, _, _, _, _, _, channelFlag, castFlag = pcall(fn,"target")
    if not ok then return false end
    if index == 7 then return read(channelFlag) == false end
    return read(castFlag) == false
end
local function lowHealth()
    local hp,max = call(UnitHealth,"player"),call(UnitHealthMax,"player")
    return hp and max and max > 0 and hp/max <= (ctx.mode=="pvp" and .5 or .35)
end

local strip = CreateFrame("Frame",nil,UIParent)
strip:SetSize(112,40)
strip:SetPoint("CENTER",UIParent,"CENTER",0,-110)
strip:Hide()
local icons, edges = {}, {}
local offsets = {0,36,72,-72,-36}
for i=1,5 do
    local size = i==1 and 40 or 30
    local icon = strip:CreateTexture(nil,"ARTWORK")
    icon:SetSize(size,size)
    icon:SetPoint("CENTER",strip,"CENTER",offsets[i]+(i>1 and (i>=4 and -4 or 4) or 0),0)
    local edge = strip:CreateTexture(nil,"BACKGROUND")
    edge:SetPoint("TOPLEFT",icon,"TOPLEFT",-1,1)
    edge:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",1,-1)
    if i==4 then edge:SetColorTexture(1,.24,.08,1)
    elseif i==5 then edge:SetColorTexture(.1,1,.45,1)
    else edge:SetColorTexture(1,.76,.08,i==1 and 1 or .4) end
    edges[i] = edge
    icon:SetTexCoord(.07,.93,.07,.93)
    icon:SetAlpha(i==1 and 1 or .7)
    icons[i] = icon
end
local mainCue = attackCue(strip,icons[1])
local combatEvent, lastAttack, lastGap
local textures = {}
local function textureFor(id)
    if not id then return end
    if not textures[id] then textures[id]=call(C_Spell.GetSpellTexture,id) end
    return textures[id]
end

local function display(ids,stop,guard,waiting,combat)
    local center = waiting or ids[1]
    if combat and lastAttack and not textureFor(center) then
        lastGap = center and "Spell icon unavailable" or "No spell resolved"
        center,waiting = lastAttack,lastAttack
    end
    if textureFor(center) then lastAttack=center end
    icons[1]:SetAlpha(waiting and .7 or 1)
    ids[1],ids[4],ids[5] = center,stop,guard
    local visible = false
    for i, icon in ipairs(icons) do
        local texture = textureFor(ids[i])
        if texture then
            icon:SetTexture(texture)
            visible = true
        end
        icon:SetShown(texture ~= nil)
        if i==1 then edges[i]:SetColorTexture(.65,.65,.65,1) end
        edges[i]:SetShown(texture ~= nil and (i~=1 or waiting~=nil))
        if i==1 then mainCue:SetShown(texture ~= nil and not waiting,ids.advance) end
    end
    strip:SetShown(visible)
end
local status = "Waiting for a target"
local function update()
    local p = profile()
    if not p.rotationEnabled then
        if ctx.log then ctx={}; wipe(samples); resetPull() end
        for btn in pairs(active) do clearMark(btn) end
        lastAttack=nil
        strip:Hide()
        return
    end
    local combat = combatEvent or call(UnitAffectingCombat,"player")
    if combat==nil then combat=call(InCombatLockdown) end
    local canAttack = call(UnitCanAttack,"player","target")
    local dead = call(UnitIsDeadOrGhost,"target") == true or call(UnitIsDeadOrGhost,"player") == true
    if dead or not canAttack then
        ctx={}
        wipe(samples)
        for btn in pairs(active) do clearMark(btn) end
        if not dead and p.rotationStrip~=false and combat and lastAttack
            and call(UnitExists,"target")~=false and not call(UnitIsFriend,"player","target") then
            status = "Waiting for target information"
            lastGap=status
            display({},nil,nil,lastAttack,true)
        else
            lastAttack=nil
            strip:Hide()
            status = "No living hostile target"
        end
        return
    end
    scan()
    local mode = p.rotationMode or "auto"
    local id = mode == "auto" and not longFight() and native()
    local main, guard, stop = {}, {}, {}
    local channel=channelSpell()
    if class=="MAGE" and GetTime()<launchedUntil then combat=true end
    snapshot(combat)
    if class=="MAGE" then
        ctx.plan=magePlan()
        ctx.maxMana=call(UnitPowerMax,"player",0)
        ctx.log[1]="Mage plan - "..ctx.plan
    elseif plans then
        ctx.plan=detectPlan()
        ctx.log[1]="Class plan - "..ctx.plan
    end
    local index=mode=="area" and 2 or 1
    if not channel then
        pick(index,main,combat,id)
        if p.rotationStrip~=false then forecast(index,main) end
    else
        if class=="MAGE" and p.rotationRefreshSlow~=false then refreshSlow() end
        ctx.log[#ctx.log+1]="Finish the current channel before attacking again"
    end
    if p.rotationInterrupt ~= false and (interruptible(UnitCastingInfo,8) or interruptible(UnitChannelInfo,7)) then
        pick(4,stop,combat)
    end
    if p.rotationDefense ~= false and lowHealth() then pick(3,guard,combat) end
    for btn in pairs(active) do
        if not buttons[btn] then clearMark(btn) end
    end
    for btn, spell in pairs(buttons) do
        local kind = spell==stop[1] and 3 or spell==guard[1] and 2 or spell==main[1] and (main.advance and 4 or 1)
        if kind then mark(btn,kind)
        elseif active[btn] then clearMark(btn) end
    end
    -- A dim spell is a waiting indicator only. Never light a button for it.
    local waiting = channel or (not main[1] and combat and main.first) or nil
    if channel then status = "Channeling "..name(channel)
    elseif main.advance then status = "Move closer for "..(name(main[1]) or "your opener")
    elseif main[1] then status = name(main[1]) or "Suggested spell"
    elseif waiting then status = "Waiting for a usable spell"
    else status = "No usable spell in this priority list" end
    if p.rotationStrip ~= false then display(main,stop[1],guard[1],waiting,combat) else lastAttack=nil; strip:Hide() end
end

local function report()
    local p = profile()
    if lastGap then host:Print("Last interruption: "..lastGap..".") end
    local yes, reason = available()
    local list = call(C_AssistedCombat and C_AssistedCombat.GetRotationSpells)
    local id = native()
    scan()
    host:Print(("Assisted Combat %s. Rotation spells %s. Next spell %s."):format(
        yes and "available" or ("unavailable ("..tostring(reason)..")"),
        type(list)=="table" and #list or "unknown",id and (name(id) or tostring(id)) or "none"))
    local mode = p.rotationMode or "auto"
    local source = mode == "auto" and not longFight() and id and not custom(1):find("%S") and (class~="MAGE" or magePlan()=="leveling") and "Forever" or mode == "area" and "area priorities" or "single-target priorities"
    if source=="single-target priorities" and class=="MAGE" and magePlan()=="leveling" and not longFight() and p.rotationArcane
        and not custom(1):find("%S") and resolve("Arcane Blast") then source="Arcane leveling with single-target fallback" end
    if plans and p.rotationEnabled then host:Print("Class plan - "..detectPlan()) end
    if class=="MAGE" and p.rotationEnabled then host:Print("Mage plan - "..magePlan()) end
    host:Print(not p.rotationEnabled and "Suggestions are off." or ("Using "..source.." ("..(p.rotationFocus or "burst").."). "..status.."."))

end
host:AddCommand("why","explain the latest spell suggestions",function()
    if not profile().rotationEnabled then host:Print("Suggestions are off."); return end
    host:Print(status)
    if not ctx.log then return end
    host:Print(("%s / %s / %s | target %s | estimated life %s | resource %s | %s"):format(
        ctx.mode, profile().rotationMode or "auto", profile().rotationFocus or "burst",
        ctx.hp and ("%.0f%%"):format(ctx.hp*100) or "unknown",
        ctx.ttk and ("%.1fs"):format(ctx.ttk) or "unknown", ctx.amount or "unknown",
        ctx.moving and "moving" or "stationary"))
    for _,line in ipairs(ctx.log) do host:Print(line) end
end)
host:AddCommand("rotation","check spell suggestions or switch modes",function(args)
    local mode = (args or ""):lower()
    if mode=="aoe" then mode="area" end
    if mode=="burst" or mode=="sustained" then
        profile().rotationFocus=mode
        host:Print("Damage focus changed to "..mode..".")
        host:RefreshOptions(page)
    elseif mode=="auto" or mode=="area" or mode=="single" then
        profile().rotationMode = mode
        host:Print("Rotation mode changed to "..mode..".")
        host:RefreshOptions(page)
    else report() end
end)

local function options()
    local p = profile()
    local args = {
        intro={order=1,type="description",name="Cyan means cast now. Orange double chevrons mean move closer for your opener. A dim center icon means no attack is ready or confirmed. Red suggests an interrupt and green suggests a defensive at 35% health (50% in PvP). You cast every spell yourself."},
        focus={order=2.5,type="select",name="Damage focus",
            values={burst="Burst",sustained="Sustained"},sorting={"burst","sustained"},
            desc="Burst favors quick damage. Sustained favors longer fights. Custom lists keep their order.",
            get=function() return p.rotationFocus or "burst" end,
            set=function(_,v) p.rotationFocus=v; host:RefreshOptions(page) end},
        mode={order=3,type="select",name="Target mode",
            values={auto="Auto",single="Single target",area="Area of effect (AoE)"},
            desc="Auto uses single target unless Forever provides a Burst suggestion. Choose AoE for groups.",
            sorting={"auto","single","area"},get=function() return p.rotationMode or "auto" end,
            set=function(_,v) p.rotationMode=v end},
        encounter={order=3.05,type="select",name="Encounter",
            values={auto="Auto",solo="Solo leveling",trash="Dungeon trash",boss="Boss",pvp="PvP"},
            sorting={"auto","solo","trash","boss","pvp"},
            get=function() return p.rotationEncounter or "auto" end,
            set=function(_,v) p.rotationEncounter=v end},
        openerBehavior={order=3.1,type="select",name="Opener behavior",
            values={strategic="Strategic",immediate="Immediate",custom="Custom"},
            sorting={"strategic","immediate","custom"},
            desc="Before combat, Strategic favors your preferred pull. Immediate skips out-of-range spells. Custom tries your chosen spell first.",
            get=function() return p.openerBehavior or "strategic" end,
            set=function(_,v) p.openerBehavior=v; host:RefreshOptions(page) end},
        openerSpell={order=3.2,type="input",name="Custom opener",
            desc="Enter one learned attack by name or spell ID. Unavailable spells fall back to your normal list.",
            disabled=function() return p.openerBehavior~="custom" end,
            get=function() return p[openerKey] or "" end,
            set=function(_,v) p[openerKey]=v end},
        check={order=7,type="execute",name="Check Forever support",func=report},
        header={order=8,type="header",name="Spell priorities"},
        help={order=9,type="description",name="Enter spell names or IDs separated by commas, highest priority first. Leave blank for class defaults. Lists use your spellbook even with no action bars visible. Gold icons predict up to two follow-up casts. Use /bdps why for details. Forever can supply one suggestion."},
    }
    local function toggle(key,order,label,default)
        args[key]={type="toggle",order=order,name=label,get=function()
            if p[key]==nil then return default end
            return p[key]
        end,set=function(_,v) p[key]=v end}
    end
    toggle("rotationEnabled",2,"Suggest spells",false)
    args.rotationEnabled.desc="The rotation helper is experimental and unfinished. Suggestions may be inaccurate."
    toggle("rotationInterrupt",4,"Interrupt reminders",true)
    toggle("rotationDefense",5,"Defensive reminders",true)
    if class=="MAGE" then
        args.magePlan={order=6.3,type="select",name="Mage priorities",
            values={auto="Auto",leveling="Leveling",arcane="Arcane",fire="Fire",frost="Frost"},
            sorting={"auto","leveling","arcane","fire","frost"},
            desc="Auto uses learned signature spells. Leveling keeps your Frostbolt pull and Missiles follow-up. Custom lists take priority.",
            get=function() return p.rotationMagePlan or "auto" end,
            set=function(_,v) p.rotationMagePlan=v; host:RefreshOptions(page) end}
        toggle("rotationRefreshSlow",6.4,"Refresh Frostbolt slow",true)
        args.rotationRefreshSlow.desc="With default single-target priorities, suggest Frostbolt again after your own slow disappears. Requires readable debuffs."
        toggle("rotationArcane",6.5,"Arcane leveling",false)
        args.rotationArcane.disabled=function() return longFight() or (p.rotationMagePlan and p.rotationMagePlan~="auto" and p.rotationMagePlan~="leveling") end
        args.rotationArcane.desc="In Burst, use Arcane Missiles at two Arcane Blast stacks or during Missile Barrage. Requires English spell names and readable auras. A custom single-target list overrides this."
    end
    if plans then
        local values={auto="Auto",leveling="Leveling"}
        local sorting={"auto","leveling"}
        for _,plan in ipairs(plans) do
            values[plan]=plan
            sorting[#sorting+1]=plan
        end
        if class=="DRUID" then
            values.Cat,values.Bear=nil,nil
            sorting={"auto","leveling","Balance"}
        end
        args.classPlan={order=6.3,type="select",name="Class priorities",values=values,sorting=sorting,
            desc="Auto checks learned abilities. Druid forms always follow your active resource. Custom lists take priority.",
            get=function() return p[planKey] or "auto" end,
            set=function(_,v) p[planKey]=v; host:RefreshOptions(page) end}
    end
    toggle("rotationStrip",6,"Show icons below screen center",true)
    for i,label in ipairs({"Single target","Area of effect","Defensive","Interrupt"}) do
        local key = "rotation_"..class.."_"..keys[i]
        args[key]={type="input",order=10+i,name=label,get=function() return p[key] or "" end,
            set=function(_,v) p[key]=v end}
    end
    return {type="group",name="Rotation",args=args}
end
-- Migrate only explicitly saved prototype preferences. Never require BazBars.
local function migrate()
    local db = BazBarsStandaloneDB
    local source = db and db.profiles and db.profiles[db.activeProfile]
    source = source and source.Bars
    if not source or BazDPSDB.rotationImported then return end
    for k,v in pairs(source) do
        if type(k)=="string" and (k:match("^rotation_%u+_%l+$") or k=="rotationEnabled"
            or k=="rotationMode" or k=="rotationDefense" or k=="rotationInterrupt" or k=="rotationStrip")
            and BazDPSDB[k]==nil then BazDPSDB[k]=v end
    end
    BazDPSDB.rotationImported=true
end
host:OnInitialize(function()
    migrate()
    host:RegisterOptionsTable(page,options)
    host:AddToSettings(page,"Rotation",host.name,5)
    strip:RegisterEvent("SPELLS_CHANGED")
    pcall(strip.RegisterEvent,strip,"TRAIT_CONFIG_UPDATED")
    pcall(strip.RegisterEvent,strip,"PLAYER_TALENT_UPDATE")
    strip:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    strip:RegisterEvent("PLAYER_TARGET_CHANGED")
    strip:RegisterEvent("PLAYER_REGEN_ENABLED")
    strip:RegisterEvent("PLAYER_REGEN_DISABLED")
    if class=="MAGE" then
        strip:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    end
    strip:SetScript("OnEvent",function(_,event,id,base,spell)
        if event=="PLAYER_REGEN_DISABLED" then
            combatEvent,lastGap = true,nil
        elseif event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" then
            if event=="PLAYER_REGEN_ENABLED" then combatEvent=nil end
            lastAttack=nil
            wipe(samples)
            resetPull()
        elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
            if read(id)=="player" and read(spell) and name(spell) then
                if name(spell)==name(2120) then flameUntil=GetTime()+8 end
                if name(spell)~=name(116) then return end
                resetPull()
                -- The cast succeeds before the projectile puts us in combat.
                launchedUntil=GetTime()+2
            end
        elseif event=="SPELL_UPDATE_COOLDOWN" then
            id,base=read(id),read(base)
            cooldownChanged(id)
            if id and base and base~=id then cooldownChanged(base) end
        else
            dirty,retryAt=true,0
            talents=nil
            wipe(names)
            wipe(tracked)
            wipe(globalOnly)
        end
    end)
    C_Timer.NewTicker(.15,update)
end)
