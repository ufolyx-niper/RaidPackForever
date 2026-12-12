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
function P.Role()
    local _,class=UnitClass("player")
    local roles=specs[class]
    if not roles then return end
    if roles[1]==roles[2] and roles[2]==roles[3] then return roles[1] end
    local get=C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    if get then
        local ok,index=pcall(get)
        if ok and roles[index]~=nil then return roles[index] or nil end
    end
    if GetTalentTabInfo then
        local best,points=nil,0
        for i=1,3 do
            local valid,_,_,third,_,fifth=pcall(GetTalentTabInfo,i)
            local n=valid and (type(fifth)=="number" and fifth or tonumber(third))
            if n and n>points then best,points=i,n elseif n==points then best=nil end
        end
        return roles[best] or nil
    end
end

-- Counts are per item and per night. Each pair is a catalog key and a target.
local kits={
    hunter={"agi",30,"mongoose",30,"wisdom",2,"mana",20},
    heal={"heal",30,"mageblood",30,"wisdom",2,"mana",30},
    caster={"spell",30,"arcane",30,"power",2,"mana",20},
    warlock={"spell",30,"arcane",30,"power",2,"mana",10,"health",5},
    warrior={"str",30,"mongoose",30,"health",10},
    rogue={"agi",30,"mongoose",30,"health",10},
    melee={"str",30,"mongoose",30,"mana",15,"health",5},
    cat={"str",30,"mongoose",30,"mana",10,"health",5},
    tank={"sta",30,"defense",30,"titans",2,"health",15},
    manaTank={"sta",30,"defense",30,"titans",2,"health",10,"mana",10},
}
function P.Recommend(role,mode)
    local _,class=UnitClass("player")
    local kit
    if mode=="daily" then
        kit=(class=="ROGUE" or class=="WARRIOR") and {"health",5} or {"health",5,"mana",5}
    elseif role then
        local key=role
        if role=="caster" and class=="WARLOCK" then key="warlock"
        elseif role=="melee" and class=="WARRIOR" then key="warrior"
        elseif role=="melee" and class=="ROGUE" then key="rogue"
        elseif role=="tank" and class=="PALADIN" or role=="shamanTank" then key="manaTank"
        elseif role=="bear" then key="tank"
        elseif role=="enhance" then key="melee" end
        kit=kits[key]
    end
    local rows={}
    for i=1,#(kit or {}),2 do
        local row=P.NewRow(kit[i])
        row.quantity=kit[i+1]
        rows[#rows+1]=row
    end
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
    HUNTER={11285,11284,18042,12654,15997,8952,20747}, ROGUE={20844,8928,8927,8985},
    WARLOCK={6265,20750}, WARRIOR={12643,12404}, PALADIN={20747},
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