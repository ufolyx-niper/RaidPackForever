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
    RaidPackForeverDB=db;P.db=db;P.future=nil;P.materialsDirty=true;P.talentsDirty=true
end
local lastChecked
-- Only the client-created raid list may follow a later respec. No inference from
-- a legacy list, even when it happens to match the previous defaults exactly.
local function remember(list,tree)
    local mark={tree=tree,role=list.role,rows={}}
    for _,r in ipairs(list.rows) do
        if not r.automatic and not r.ammo then
            mark.rows[#mark.rows+1]={key=r.key,quantity=r.quantity}
        end
    end
    list.preset=mark
end
local function follow(list,tree)
    local mark=list.preset
    if not tree or tree==mark.tree then return end
    local role=P.RoleForTree(tree)
    local keep={rows={}}
    local n=0
    if list.role~=mark.role then list.preset=nil;return end
    for _,r in ipairs(list.rows) do
        if r.automatic or r.ammo then
            keep.rows[#keep.rows+1]=r
        else
            n=n+1
            local original=mark.rows[n]
            if not original or r.key~=original.key or r.quantity~=original.quantity
                or r.travelLimit~=nil or next(r.disabled) then
                list.preset=nil;return
            end
        end
    end
    if n~=#mark.rows then list.preset=nil;return end
    local rows=P.Recommend(role,"raid",tree)
    for _,r in ipairs(rows) do
        if (list.omit and list.omit[r.key]) or not P.Add(keep,r.key) then list.preset=nil;return end
    end
    -- Commit only after checking the entire replacement for overlaps.
    for _,r in ipairs(list.rows) do
        if r.automatic or r.ammo then rows[#rows+1]=r end
    end
    list.rows=rows;list.role=role;list.pending=not role or nil
    remember(list,tree)
    P.CancelSearch()
    P.materialsDirty=true
end
function P.ApplyPreset(list,role,mode,tree)
    list.preset=nil
    list.ammo=nil;list.supplies=nil
    list.role=role;list.rows=P.Recommend(role,mode,tree)
    list.pending=nil
    list.autoMaterials=true;list.omit=nil
    P.SyncSupplies(list,mode)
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
        local tree=P.Tree()
        local role=P.RoleForTree(tree)
        if mode=="raid" and not role then list.rows={};list.pending=true;list.autoMaterials=true
        else P.ApplyPreset(list,role,mode,tree or false) end
        if mode=="raid" then remember(list,tree) end
        store[g]=list
    end
    if mode=="raid" and list.preset and
        (P.talentsDirty or P.materialsDirty or lastChecked~=list or not list.preset.tree) then
        local tree=P.Tree()
        P.talentsDirty=not tree
        follow(list,tree)
    end
    if list.pending and not list.preset then
        -- Old pending lists may already contain manually added items.
        local tree=P.Tree()
        local role=P.RoleForTree(tree)
        if role then
            list.role=role;list.pending=nil
            if list.autoMaterials==nil then list.autoMaterials=true end
            for _,row in ipairs(P.Recommend(role,mode,tree or false)) do
                if not (list.omit and list.omit[row.key]) and P.Add(list,row.key) then
                    list.rows[#list.rows]=row
                end
            end
            P.materialsDirty=true
        end
    end
    if P.materialsDirty or lastChecked~=list then
        lastChecked=list
        P.materialsDirty=false
        P.SyncSupplies(list,mode)
    end
    P.SyncAmmo(list,mode,true)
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
    dest.preset=nil;dest.pending=nil
    dest.supplies=P.Copy(source.supplies)
    P.materialsDirty=true
    dest.ammo=P.Copy(source.ammo)
    if dest.ammo then dest.ammo.learned=nil end
    dest.rows=P.Copy(source.rows)
    dest.autoMaterials=source.autoMaterials
    dest.omit=P.Copy(source.omit)
end
function P.Quantity(row,value)
    local n=tonumber(value)
    if not n or n<1 or n>9999 or n~=math.floor(n) then return false end
    row.quantity=n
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
