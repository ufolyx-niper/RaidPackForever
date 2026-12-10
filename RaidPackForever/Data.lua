local _, P = ...
local chinese = GetLocale() == "zhCN"
function P.L(zh, en) return chinese and zh or en end
local L = P.L
P.title = L("团本备货", "Raid Prep")
P.catalog, P.catalogOrder = {}, {}
local function entry(key, quantity, ids, zh, en)
    P.catalog[key] = {key=key, quantity=quantity, ids=ids, label=zh and L(zh,en)}
    table.insert(P.catalogOrder,key)
end
entry("agi",20,{250072,250069},"敏捷食物 +20","Agility food +20")
entry("str",20,{250070,250071,20452},"力量食物 +20","Strength food +20")
entry("ap",20,{13932,13934},"攻强食物 +40","Attack power food +40")
entry("sta",20,{250068,250081},"耐力食物 +20","Stamina food +20")
entry("int",20,{250066,250067,250075},"智力食物 +20","Intellect food +20")
entry("spell",20,{13933,13935},"法伤食物 +28","Spell damage food +28")
entry("heal",20,{249870},"治疗食物 +44","Healing food +44")
entry("spirit",20,{249876})
entry("mongoose",6,{13452})
entry("mageblood",6,{250341})
entry("arcane",6,{13454})
entry("defense",6,{13445})
entry("mana",10,{13444})
entry("health",5,{13446})
entry("manaoil",2,{20747})
entry("wizardoil",2,{20750})
entry("stone",5,{12404})
entry("wisdom",2,{13511})
entry("power",2,{13512})
entry("titans",2,{13510})
entry("fire",5,{13457})
entry("frost",5,{13456})
entry("nature",5,{13458})
entry("invis",3,{9172})
entry("lesserinvis",3,{3823})
P.roles={"hunter","heal","melee","caster","tank"}
P.labels={hunter=L("猎人","Hunter"),heal=L("治疗","Healer"),melee=L("近战","Melee"),caster=L("法系","Caster"),tank=L("坦克","Tank")}
local templates={
    hunter={"agi","mongoose","wisdom","mana","manaoil"},
    heal={"heal","mageblood","wisdom","mana","manaoil"},
    melee={"ap","mongoose","stone","health"},
    caster={"spell","arcane","power","mana","wizardoil"},
    tank={"sta","defense","titans","health"},
}
local rolesByClass={HUNTER={"hunter","hunter","hunter"},SHAMAN={"caster","melee","heal"},
    WARRIOR={"melee","melee","tank"},ROGUE={"melee","melee","melee"},
    DRUID={"caster",false,"heal"},PALADIN={"heal","tank","melee"},PRIEST={"heal","heal","caster"},
    WARLOCK={"caster","caster","caster"},MAGE={"caster","caster","caster"}}
function P.Copy(t)
    if type(t) ~= "table" then return t end
    local out={}
    for key,value in pairs(t) do out[key]=P.Copy(value) end
    return out
end
function P.NewRow(key)
    local def=P.catalog[key]
    local id=tonumber(tostring(key):match("^item(%d+)$"))
    if not def and not (id and id>0 and id<2147483648) then return end
    return {key=key,quantity=def and def.quantity or 1,disabled={}}
end
function P.IDs(row)
    local def=P.catalog[row.key]
    return def and def.ids or {tonumber(row.key:match("^item(%d+)$"))}
end
function P.Add(list,key)
    local new=P.NewRow(key)
    if not new then return false end
    local ids={}
    for _,row in ipairs(list.rows) do for _,id in ipairs(P.IDs(row)) do ids[id]=true end end
    for _,id in ipairs(P.IDs(new)) do if ids[id] then return false end end
    table.insert(list.rows,new)
    return true
end
function P.Recommend(role)
    local rows={}
    local _,class=UnitClass("player")
    for _,key in ipairs(templates[role] or {}) do
        -- Leave DPS shamans' weapon imbue choice to their build.
        if class~="SHAMAN" or (key~="stone" and key~="wizardoil") then table.insert(rows,P.NewRow(key)) end
    end
    return rows
end
function P.Slot()
    local s=C_SpecializationInfo
    local get=s and s.GetActiveSpecGroup or GetActiveTalentGroup
    if get then
        local ok,group=pcall(get)
        if ok and type(group)=="number" and group>=1 and group<=10 and group==math.floor(group) then return group end
    end
end
function P.Role()
    local _,class=UnitClass("player")
    local roles=rolesByClass[class]
    if not roles then return end
    if roles[1]==roles[2] and roles[2]==roles[3] then return roles[1] end
    local get=C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    local ok,index
    if get then ok,index=pcall(get) end
    if ok and roles[index] then return roles[index] end
    if GetTalentTabInfo then
        local best,points=nil,0
        for i=1,3 do
            local valid,_,_,third,_,fifth=pcall(GetTalentTabInfo,i)
            local n=valid and (type(fifth)=="number" and fifth or tonumber(third)) or 0
            if n and n>points then best,points=i,n elseif n==points then best=nil end
        end
        return roles[best]
    end
end
function P.Normalize(list)
    local used,keep={},{}
    local dirty=false
    for pass=1,2 do
        for i,row in ipairs(list.rows or {}) do
            if type(row)=="table" and type(row.key)=="string" and P.NewRow(row.key) then
                local custom=row.key:match("^item")~=nil
                if (pass==1)==custom then
                    local ids=P.IDs(row)
                    local conflict=false
                    for _,id in ipairs(ids) do if used[id] then conflict=true end end
                    if not conflict then
                        keep[i]=true
                        for _,id in ipairs(ids) do used[id]=true end
                        row.disabled=type(row.disabled)=="table" and row.disabled or {}
                        row.quantity=math.max(1,math.min(9999,math.floor(tonumber(row.quantity) or 1)))
                        local enabled=false
                        for _,id in ipairs(ids) do if not row.disabled[id] then enabled=true end end
                        if not enabled then row.disabled[ids[1]]=nil end
                    end
                end
            end
        end
    end
    local rows={}
    for i,row in ipairs(list.rows or {}) do if keep[i] then table.insert(rows,row) else dirty=true end end
    list.rows=rows
    return dirty
end
function P.Init()
    local db=RaidPackForeverDB or {}
    if type(db)~="table" or (tonumber(db.schemaVersion) or 0)>1 then P.future=true; return end
    db.schemaVersion=1
    db.slots=db.slots or {}; db.shipments=db.shipments or {}
    if db.enabled==nil then db.enabled=true end
    for _,list in pairs(db.slots) do
        if P.Normalize(list) then P.repaired=true end
        if list.enabled==nil then list.enabled=true end
    end
    RaidPackForeverDB=db; P.db=db
end
function P.Active()
    local group=P.Slot()
    if not group or not P.db then return end
    local list=P.db.slots[group]
    if not list then
        local role=P.Role()
        list={name="",role=role,enabled=true,rows=P.Recommend(role)}
        P.db.slots[group]=list
    elseif not list.role and #list.rows==0 then
        local role=P.Role()
        if role then list.role=role;list.rows=P.Recommend(role) end
    end
    return list,group
end
function P.CopyRows(draft,source)
    draft.rows=P.Copy(source.rows)
end
function P.Commit(group,draft)
    if not P.db or P.Slot()~=group then return false end
    local copy=P.Copy(draft)
    if P.Normalize(copy) then return false end
    P.db.slots[group]=copy
    return true
end

