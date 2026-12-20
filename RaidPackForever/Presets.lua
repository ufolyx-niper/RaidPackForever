local _, P = ...
local L = P.L

local names = {
    hunter=L("猎人","Hunter"), melee=L("近战输出","Melee DPS"), tank=L("坦克","Tank"),
    caster=L("法系输出","Caster DPS"), heal=L("治疗","Healer"),
    cat=L("野性猫","Feral cat"), bear=L("野性熊","Feral bear"),
    enhance=L("增强输出","Enhancement DPS"), shamanTank=L("增强坦克","Enhancement tank"),
}
P.labels=names
local specs={
    HUNTER={"hunter","hunter","hunter"}, ROGUE={"melee","melee","melee"},
    WARRIOR={"melee","melee","tank"}, PALADIN={"heal","tank","melee"},
    MAGE={"caster","caster","caster"}, WARLOCK={"caster","caster","caster"},
    PRIEST={"heal","heal","caster"}, SHAMAN={"caster",false,"heal"}, DRUID={"caster",false,"heal"},
}
local choices={
    HUNTER={"hunter"}, ROGUE={"melee"}, WARRIOR={"melee","tank"}, PALADIN={"heal","tank","melee"},
    MAGE={"caster"}, WARLOCK={"caster"}, PRIEST={"heal","caster"},
    SHAMAN={"heal","enhance","shamanTank","caster"}, DRUID={"cat","bear","heal","caster"},
}
function P.Roles()
    local _,class=UnitClass("player")
    return choices[class] or {}
end
-- Specialization, unlike the talent group, is a tree index (1..3).
local function treeIndex(fn)
    if not fn then return end
    local ok,n=pcall(fn)
    if ok and not (issecretvalue and issecretvalue(n)) and (n==1 or n==2 or n==3) then return n end
end
function P.Tree()
    local n=treeIndex(C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or treeIndex(GetSpecialization)
    if n then return n end
    if not GetTalentTabInfo then return end
    local best,points=nil,0
    for i=1,3 do
        local ok,first,_,third,_,fifth=pcall(GetTalentTabInfo,i)
        if not ok or (issecretvalue and issecretvalue(first)) then return end
        local value=third
        if type(first)=="number" then value=fifth end
        if (issecretvalue and issecretvalue(value)) or type(value)~="number" then return end
        if value>points then best,points=i,value elseif value==points then best=nil end
    end
    return best
end
function P.RoleForTree(tree)
    local _,class=UnitClass("player")
    local roles=specs[class]
    if not roles then return end
    if roles[1]==roles[2] and roles[2]==roles[3] then return roles[1] end
    return roles[tree] or nil
end
function P.Role() return P.RoleForTree(P.Tree()) end

-- Editable targets for a raid night. No group keys are added to the saved schema.
-- Each consumable is listed once, even when it provides more than one stat.
local kits={
    hunter={"agi",30,"mongoose",20,"wisdom",2,"mana",20,"mageblood",20,12460,20},
    heal={"heal",30,"mageblood",20,"wisdom",2,"mana",30,250333,20,"manaoil",2},
    caster={"spell",30,"arcane",20,"power",2,"mana",20,"wizardoil",2,"mageblood",20},
    warlock={"spell",30,"arcane",20,"power",2,"mana",10,"health",5,"wizardoil",2,9264,20},
    warrior={"str",30,"mongoose",20,"health",10,13442,10,12451,10,12460,20},
    rogue={"agi",30,"mongoose",20,"health",10,7676,10,12460,20,12451,10,250943,10},
    ret={"spell",30,"mongoose",20,"mana",15,"health",5,"power",2,"arcane",20,21546,20,3824,8,250937,10},
    enhance={"int",30,"mongoose",20,"mana",15,"health",5,"power",2,"arcane",20,"mageblood",20,12451,10},
    cat={"str",30,"mongoose",20,"mana",10,"health",5,7676,10,12451,10,12460,20},
    tank={"sta",30,250329,20,"titans",2,"health",15,13455,5},
    manaTank={"sta",30,250329,20,"titans",2,"health",10,"mana",10,13455,5},
}
local melee={WARRIOR="warrior",ROGUE="rogue",PALADIN="ret"}
function P.Recommend(role,mode,tree)
    local _,class=UnitClass("player")
    local rows={}
    local function add(key,n)
        local row=P.NewRow(type(key)=="number" and "item"..key or key)
        row.quantity=n
        rows[#rows+1]=row
    end
    if mode=="daily" then
        add("health",5)
        if class~="ROGUE" and class~="WARRIOR" then add("mana",5) end
        return rows
    end
    local key=role
    if role=="caster" and class=="WARLOCK" then key="warlock"
    elseif role=="melee" then key=melee[class]
    elseif role=="tank" and class=="PALADIN" or role=="shamanTank" then key="manaTank"
    elseif role=="bear" then key="tank" end
    local kit=kits[key]
    if not kit then return rows end
    for i=1,#kit,2 do add(kit[i],kit[i+1]) end
    if tree==nil then tree=P.Tree() end
    if key=="hunter" then
        if tree==2 then add("manaoil",2)
        elseif tree==3 then add(12451,10) end
    elseif key=="caster" then
        if class=="SHAMAN" then add(250343,20)
        elseif class=="PRIEST" then add(9264,20)
        elseif class=="MAGE" and tree==2 then add(6373,20) end
    elseif key=="warlock" and tree==3 then add(6373,20)
    elseif key=="manaTank" and class=="PALADIN" then add("wizardoil",2) end
    return rows
end

-- Ordered high rank first. A single learned spell can have several reagent ranks.
local materials={
    SHAMAN={{{20608,17030}}},
    PALADIN={{{25916,21177},{25918,21177},{25898,21177},{25894,21177},{25782,21177},{25899,21177},{25895,21177}},{{19752,17033}}},
    PRIEST={{{21564,17029},{21562,17028}},{{27683,17029}},{{27681,17029}}},
    DRUID={{{20748,17038},{20747,17037},{20742,17036},{20739,17035},{20484,17034}},
           {{21850,17026},{21849,17021}}},
    MAGE={{{23028,17020}},{{3561,17031},{3562,17031},{3563,17031},{3565,17031},{3566,17031},{3567,17031}},
          {{10059,17032},{11416,17032},{11417,17032},{11418,17032},{11419,17032},{11420,17032}}},
    ROGUE={{{1857,5140},{1856,5140}}},
}
local reagentIDs={}
for _,groups in pairs(materials) do
    for _,ranks in ipairs(groups) do
        for _,pair in ipairs(ranks) do reagentIDs[pair[2]]=true end
    end
end
function P.IsClassMaterial(row)
    return reagentIDs[P.IDs(row)[1]]==true
end
local stacks={[17030]=5,[17033]=5,[21177]=100,[17029]=20,[17028]=20,[17020]=20,
    [17031]=10,[17032]=10,[17026]=20,[17021]=20,[5140]=20}
for id=17034,17038 do stacks[id]=20 end
-- Verified Forever stack sizes provide cold-cache defaults for the built-in kits.
for _,key in ipairs({"agi","str","ap","sta","int","spell","heal","spirit","mongoose","mageblood","arcane","defense","stone","wisdom","titans","power"}) do
    for _,id in ipairs(P.catalog[key].ids) do stacks[id]=20 end
end
stacks[13444],stacks[13446]=5,5
stacks[20747],stacks[20750]=1,1
for _,id in ipairs({12460,12451,250333,250329,21546,9264,250343,6373,250943,250937}) do stacks[id]=20 end
stacks[13442],stacks[13455],stacks[7676],stacks[3824]=5,5,10,5
for _,id in ipairs({11285,11284,18042,15997,274387,274388,12654}) do stacks[id]=200 end
function P.Stack(id)
    local info=C_Item and C_Item.GetItemInfo or GetItemInfo
    if info then
        local _,_,_,_,_,_,_,size=info(id)
        if size and size>0 then return size end
    end
    if stacks[id] then return stacks[id] end
    P.Name(id)
end
local function known(id)
    local fn=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    return fn and fn(id)
end
local function reagentEconomy()
    local trees=Constants and Constants.LegacyConsts
    if trees and C_Traits and C_Traits.GetConfigIDByTreeID and C_Traits.GetNodeInfo then
        local config=C_Traits.GetConfigIDByTreeID(trees.LEGACY_TREE_PROGRESSION_ID)
        if config then
            local node=C_Traits.GetNodeInfo(config,110309)
            if node and node.activeRank~=nil then return node.activeRank>0 end
        end
    end
    return known(1225503)
end
function P.Materials()
    local _,class=UnitClass("player")
    local available,needed,learned={},{},{}
    local exempt=reagentEconomy()
    for _,ranks in ipairs(materials[class] or {}) do
        for _,pair in ipairs(ranks) do
            local id=pair[2]
            available[id]=true
            if known(pair[1]) then
                learned[id]=true
                if not exempt then needed[id]=true end
                break
            end
        end
    end
    -- Shards are collected with Drain Soul, independent of Legacy reagents.
    if class=="WARLOCK" then
        available[6265]=true
        if known(11675) or known(8289) or known(8288) or known(1120) then
            learned[6265]=true;needed[6265]=true
        end
    end
    return available,needed,learned
end

local extras={
    HUNTER={11285,11284,18042,12654,15997,274387,274388,8952,20747}, ROGUE={20844,8928,8927,8985},
    WARLOCK={6265,20750,9421}, WARRIOR={12643,12404}, PALADIN={20747},
    MAGE={20750}, PRIEST={20747,20750}, DRUID={20747,20750}, SHAMAN={20747},
}
function P.ClassCatalog()
    local _,class=UnitClass("player")
    local available=P.Materials()
    for _,id in ipairs(extras[class] or {}) do available[id]=true end
    local found={}
    for id in pairs(available) do
        local key="item"..id
        for _,k in ipairs(P.catalogOrder) do
            if P.catalog[k].ids[1]==id then key=k;break end
        end
        found[#found+1]=key
    end
    table.sort(found)
    return found
end