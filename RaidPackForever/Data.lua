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
P.flaskIDs={13510,13511,13512,13513,274273,274274,274275,274276}
P.flasks={}
for _,id in ipairs(P.flaskIDs) do P.flasks[id]=true end
function P.IDs(row)
    if type(row.mix)=="table" then
        local base=P.IDs({key=row.key})[1]
        if P.flasks[base] then
            local ids={base}
            for _,id in ipairs(P.flaskIDs) do
                if id~=base and row.mix[id] then ids[#ids+1]=id end
            end
            return ids
        end
    end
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
function P.Slot()
    local s=C_SpecializationInfo
    local get=s and s.GetActiveSpecGroup or GetActiveTalentGroup
    if get then
        local ok,group=pcall(get)
        if ok and type(group)=="number" and group>=1 and group<=10 and group==math.floor(group) then return group end
    end
end
local function validInteger(value,min,max)
    return type(value)=="number" and value>=min and value<=max and value==math.floor(value)
end
function P.Normalize(list)
    list.nextReady=nil -- Retired ready-check cooldown.
    -- Independent targets take precedence, including after a downgrade.
    local reserved={}
    for _,r in ipairs(list.rows or {}) do
        if type(r)=="table" and type(r.key)=="string" and P.NewRow(r.key) then
            reserved[P.IDs({key=r.key})[1]]=true
        end
    end
    for _,r in ipairs(list.rows or {}) do
        if type(r)=="table" and type(r.mix)=="table" then
            for _,id in ipairs(P.flaskIDs) do
                if reserved[id] then r.mix[id]=nil elseif r.mix[id] then reserved[id]=true end
            end
        end
    end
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
                        if not validInteger(row.travelLimit,-1,9999) then row.travelLimit=nil end
                        row.lastLevel,row.sleepLevel,row.sleepUntil=nil,nil,nil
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
