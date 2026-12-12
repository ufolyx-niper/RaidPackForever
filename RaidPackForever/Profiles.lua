local _,P=...
local L=P.L
function P.ProfileName(mode)
    return mode=="daily" and L("日常","Daily") or L("团本","Raid")
end
function P.Lists(db)
    db=db or P.db
    local store,key=db.slots,nil
    return function()
        local list
        key,list=next(store,key)
        if key==nil and store==db.slots then
            store=db.daily
            key,list=next(store)
        end
        return list
    end
end
function P.Init()
    local db=RaidPackForeverDB or {}
    if type(db)~="table" or (tonumber(db.schemaVersion) or 0)>2 then P.future=true;P.db=nil;return end
    local migrating=(tonumber(db.schemaVersion) or 0)<2
    if migrating then db=P.Copy(db) end
    db.muted=db.muted or {}
    db.slots=db.slots or {}
    db.daily=db.daily or {}
    db.modes=db.modes or {}
    db.shipments=db.shipments or {}
    if db.enabled==nil then db.enabled=true end
    for list in P.Lists(db) do
        P.SyncAmmo(list)
        if P.Normalize(list) then P.repaired=true end
    end
    if migrating then
        for g,list in pairs(db.slots) do
            db.muted[g]=list.enabled==false
            list.enabled=nil
            list.pending=not list.role and #list.rows==0 or nil
        end
    end
    db.schemaVersion=2
    RaidPackForeverDB=db;P.db=db;P.future=nil;P.materialsDirty=true
end
local lastChecked
local function reconcile(list,needed)
    if not list.autoMaterials then return end
    for i=#list.rows,1,-1 do
        local row=list.rows[i]
        if row.automatic and not needed[P.IDs(row)[1]] then table.remove(list.rows,i) end
    end
    local ids={}
    for id in pairs(needed) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local key="item"..id
        if not (list.omit and list.omit[key]) and P.Add(list,key) then
            local row=list.rows[#list.rows]
            row.quantity=P.Stack(id) or 1
            row.automatic=true
        end
    end
end
function P.ApplyPreset(list,role,mode)
    list.ammo=nil
    list.role=role;list.rows=P.Recommend(role,mode)
    list.pending=nil
    list.autoMaterials=true;list.omit=nil
    local _,needed=P.Materials()
    reconcile(list,needed)
end
function P.Store(mode)
    return mode=="daily" and P.db.daily or P.db.slots
end
function P.Active()
    local g=P.Slot()
    if not g or not P.Allowed() then return end
    local mode=P.db.modes[g] or "raid"
    local store=P.Store(mode)
    local list=store[g]
    if not list then
        list={name=""}
        local role=P.Role()
        if mode=="raid" and not role then list.rows={};list.pending=true
        else P.ApplyPreset(list,role,mode) end
        store[g]=list
    end
    if list.pending and #list.rows==0 then
        local role=P.Role()
        if role then P.ApplyPreset(list,role,mode) end
    end
    if P.materialsDirty or lastChecked~=list then
        lastChecked=list
        P.materialsDirty=false
        local _,needed=P.Materials()
        reconcile(list,needed)
    end
    P.SyncAmmo(list,mode)
    return list,g,mode
end
function P.Muted(g)
    return P.db.muted[g or P.Slot()]==true
end
function P.Switch(mode)
    local list,g,old=P.Active()
    if not list or mode==old or (mode~="raid" and mode~="daily") then return end
    P.db.modes[g]=mode
    P.Active()
    P.manualAmmo={slot=g,mode=mode}
    P.ProfileChanged()
end
function P.CopyRows(dest,source)
    dest.ammo=P.Copy(source.ammo)
    dest.rows=P.Copy(source.rows)
    dest.autoMaterials=source.autoMaterials
    dest.omit=P.Copy(source.omit)
end
function P.Quantity(row,value)
    local n=tonumber(value)
    if not n or n<1 or n>9999 or n~=math.floor(n) then return false end
    row.quantity=n;row.automatic=nil
    return true
end
-- Plan quantities across separate item IDs. Fill partial stacks before opening new slots.
function P.PackSlots(row)
    local left,slots,free,best= row.quantity,0,0,0
    for _,id in ipairs(P.IDs(row)) do
        if not row.disabled[id] then
            local size=P.Stack(id)
            if not size then return end
            local count=math.min(left,P.bags[id] or 0)
            local used=math.ceil(count/size)
            slots=slots+used;free=free+used*size-count
            best=math.max(best,size);left=left-count
        end
    end
    if best>0 then return slots+math.ceil(math.max(0,left-free)/best) end
end
