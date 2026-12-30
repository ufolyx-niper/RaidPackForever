local _,P=...
local L=P.L
local personal={[6265]=true,[8928]=true,[20844]=true,[8927]=true,[8985]=true}
for id in pairs(P.exchange) do personal[id]=true end
personal[12662]=true
personal[12654]=true -- Doomshot is bind-on-pickup.
-- Conjured healthstones, including improved ranks, are never shopping targets.
for _,id in ipairs({5512,5511,5509,5510,9421,19004,19005,19006,19007,19008,19009,19010,19011,19012,19013}) do
    personal[id]=true
end
function P.Personal(id) return personal[id] end
function P.SelfPrep(row) return personal[P.IDs(row)[1]] end
function P.PrepareText(id,n)
    return string.format(id==6265 and L("收集 %d 个","Collect %d") or L("自行准备 %d 个","Prepare %d yourself"),n)
end
function P.SupplySettings(list)
    if not list.supplies then list.supplies={selected={},saved={}} end
    return list.supplies
end
local function key(id) return "item"..id end
function P.SupplyRow(list,id)
    for _,row in ipairs(list.rows) do
        for _,item in ipairs(P.IDs(row)) do
            if item==id then return row end
        end
    end
end
function P.RememberSupply(list,row)
    if not row.automatic then return end
    local s=P.SupplySettings(list)
    s.saved[P.IDs(row)[1]]={quantity=row.quantity,limit=row.travelLimit}
end
local function omitted(list,id)
    for k in pairs(list.omit or {}) do
        if k==key(id) or (P.catalog[k] and P.catalog[k].ids[1]==id) then return true end
    end
end
function P.ToggleSupply(list,id,on,optional)
    local s=P.SupplySettings(list)
    if optional then s.selected[id]=on or nil end
    list.omit=list.omit or {}
    for k in pairs(list.omit) do
        if P.catalog[k] and P.catalog[k].ids[1]==id then list.omit[k]=nil end
    end
    list.omit[key(id)]=not on or nil
    P.materialsDirty=true
end
function P.SetPetFood(list,value)
    local id=tonumber(value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$"))
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not get or not id or id<1 or id>=2147483648 then return false end
    local ok,_,_,_,_,_,class,sub=pcall(get,id)
    if not ok or class~=0 or sub~=5 then return false end
    for _,row in ipairs(list.rows) do
        local ids=P.IDs(row)
        if #ids>1 then
            for _,candidate in ipairs(ids) do if candidate==id then return false end end
        end
    end
    local s=P.SupplySettings(list)
    s.food=id
    P.ToggleSupply(list,id,true,true)
    return true
end
-- Return one descriptor per item, even if several learned spells use it.
function P.Supplies(list,mode)
    local _,class=UnitClass("player")
    local available,needed,learned=P.Materials()
    local s=P.SupplySettings(list)
    local optional={}
    if class=="HUNTER" then optional[s.food or 8952]=20
    elseif class=="ROGUE" then optional[8928]=20;optional[20844]=20
    elseif class=="WARRIOR" then optional[12404]=8;optional[12643]=8 end
    for id in pairs(optional) do available[id]=true end
    local ids,entries={},{}
    for id in pairs(available) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local opt=optional[id]
        local status
        if not opt and not learned[id] then status=L("未学会","Not learned")
        elseif not opt and not needed[id] then status=L("免材料","No reagent needed") end
        local qty=opt or (id==6265 and (mode=="daily" and 5 or 10)) or P.Stack(id) or 1
        local enabled=not status and not omitted(list,id) and
            ((opt and s.selected[id]) or (not opt and list.autoMaterials))
        entries[#entries+1]={id=id,optional=opt~=nil,status=status,enabled=enabled,quantity=qty}
    end
    return entries
end
function P.SyncSupplies(list,mode)
    local entries=P.Supplies(list,mode)
    local active={}
    for _,e in ipairs(entries) do if e.enabled then active[e.id]=true end end
    for i=#list.rows,1,-1 do
        local row=list.rows[i]
        if row.automatic and not active[P.IDs(row)[1]] then
            P.RememberSupply(list,row)
            table.remove(list.rows,i)
        end
    end
    for _,e in ipairs(entries) do
        if e.enabled and P.Add(list,key(e.id)) then
            local row=list.rows[#list.rows]
            local prefs=list.supplies.saved[e.id] or {}
            row.automatic=true
            row.quantity=prefs.quantity or e.quantity
            row.travelLimit=prefs.limit
        end
    end
    return entries
end
function P.ResetSupplies(list,mode)
    for i=#list.rows,1,-1 do
        if list.rows[i].automatic then table.remove(list.rows,i) end
    end
    list.autoMaterials=true
    list.supplies=nil
    for _,e in ipairs(P.Supplies(list,mode)) do
        if list.omit then list.omit[key(e.id)]=nil end
    end
    P.SyncSupplies(list,mode)
end

-- Read the raid list on a copy. A missing list uses the same class defaults.
local visit,checked
function P.CheckRaidSupplies()
    if not P.Allowed() then return end
    local where,map=P.Location()
    if where=="unknown" then return end
    if map~=visit then visit=map;checked={} end
    if not map or not P.bagsReady or not P.db.enabled then return end
    local g=P.Slot()
    if not g or P.Muted(g) then return end
    local source=P.Store("raid")[g]
    if source and source.supplies and source.supplies.silent then return end
    if checked[g] and not P.recheckSupplies then return end
    P.recheckSupplies=nil
    checked[g]=checked[g] or {}
    local seen=checked[g]
    local list=source and P.Copy(source) or {rows={},autoMaterials=true}
    local missing,shortIDs={},{}
    local entries=P.SyncSupplies(list,"raid")
    P.SyncAmmo(list,"raid")
    local kind=P.Hunter() and P.AmmoWeapon()
    if kind and list.ammo and list.ammo.scene and not list.ammo.off then
        for _,id in ipairs(P.SceneOptions(list,kind)) do entries[#entries+1]={id=id} end
    else
        for _,row in ipairs(list.rows) do
            if row.ammo and P.BagCount(row)>0 then entries[#entries+1]={id=P.IDs(row)[1]} end
        end
    end
    for _,e in ipairs(entries) do
        local row=P.SupplyRow(list,e.id)
        if row and not seen[e.id] then
            seen[e.id]=true
            local n=row.quantity-P.BagCount(row)
            if n>0 then
                local hint=P.Personal(e.id) and P.PrepareText(e.id,n) or string.format(L("缺 %d","Need %d"),n)
                shortIDs[e.id]=true
                missing[#missing+1]=P.Name(e.id).." "..hint
            end
        end
    end
    if #missing>0 then return L("团本职业物资不足","Raid class supplies low").." · "..table.concat(missing," / "),shortIDs end
end
