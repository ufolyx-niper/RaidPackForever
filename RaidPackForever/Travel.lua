local _,P=...
local L=P.L
local common={agi=true,str=true,ap=true,sta=true,int=true,spell=true,heal=true,spirit=true,
    mongoose=true,mageblood=true,arcane=true,defense=true,mana=true,health=true}
local commonIDs={[250329]=true,[250333]=true,[21546]=true,[9264]=true,[250343]=true,[6373]=true}
for key in pairs(common) do
    for _,id in ipairs(P.catalog[key].ids) do commonIDs[id]=true end
end
function P.AlertLimit(row,profile)
    local limit=row.travelLimit
    if limit==nil then
        if row.automatic or P.IsClassMaterial(row) then limit=0
        elseif commonIDs[P.IDs(row)[1]] then limit=profile=="daily" and 0 or 5
        else limit=-1 end
    end
    return math.min(limit,row.quantity-1)
end
function P.AlertLevel(row,profile,have)
    local limit=P.AlertLimit(row,profile)
    if have>limit then return 0 end
    return have==0 and 2 or 1
end
function P.BagCount(row)
    local count=0
    for _,id in ipairs(P.IDs(row)) do
        if not row.disabled[id] then count=count+(P.bags[id] or 0) end
    end
    return count
end
