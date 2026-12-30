local _,P=...
local L=P.L
-- Per raid list, independent of the saved-variable schema. 59 means that only
-- the tree-specific part of the 0.6.0 additions is still outstanding.
local CURRENT,WAIT_TREE=60,59
local function complete(list)
    list.raidRevision=CURRENT
    list.legacyOils=nil
end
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
    -- Save provenance before schema conversion, even for inactive groups. A
    -- later edit can remove preset, but must not re-open a completed upgrade.
    for _,list in pairs(db.slots) do
        if list.preset then complete(list)
        elseif list.raidRevision==nil then
            list.raidRevision=migrating and 1 or 0
            if migrating then list.legacyOils=true end
        end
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
-- Frozen delta from 0.5.0. Intersect with the actual class kit for quantities
-- and applicability. Never treat a missing old staple as a new recommendation.
local additions={
    hunter={mageblood=true,item12460=true},
    heal={item250333=true,manaoil=true},
    caster={wizardoil=true,mageblood=true,item9264=true,item250343=true},
    melee={item13442=true,item12451=true,item12460=true,item7676=true,item250943=true,
           spell=true,power=true,arcane=true,item21546=true,item3824=true,item250937=true},
    enhance={int=true,power=true,arcane=true,mageblood=true,item12451=true},
    cat={item7676=true,item12451=true,item12460=true},
    tank={item250329=true,item13455=true,wizardoil=true},
    bear={item250329=true,item13455=true},
    shamanTank={item250329=true,item13455=true},
}
local branches={
    HUNTER={manaoil=true,item12451=true},
    MAGE={item6373=true},WARLOCK={item6373=true},
}
-- These sets prevent unsolicited *additions* only. They never change what is
-- counted, bought or usable in game. All stat foods share one slot, as do oils
-- and stones. A removed alternative reserves that slot just like a kept one.
local purpose={}
local function group(name,ids)
    for _,id in ipairs(ids) do purpose[id]=name end
end
for _,key in ipairs({"agi","str","ap","sta","int","spell","heal","spirit"}) do
    group("food",P.catalog[key].ids)
end
group("food",{13928})
group("armour",{13445,250329,250335})
group("flask",{13510,13511,13512,13513,274273,274274,274275,274276})
group("weapon",{20747,20750,3824,3829,12404,12643,18262,287980})
group("attack",{12460,12820,246948})
group("strength",{12451,9206,250351})
group("manaRegen",{250340,250341})
local function occupied(list)
    local used,ordinary={},false
    local function reserve(row)
        for _,id in ipairs(P.IDs(row)) do used[purpose[id] or id]=true end
    end
    for _,r in ipairs(list.rows) do
        reserve(r)
        if not r.automatic and not r.ammo then ordinary=true end
    end
    for key,removed in pairs(list.omit or {}) do
        local r=removed and type(key)=="string" and P.NewRow(key)
        if r then reserve(r) end
    end
    return used,ordinary,reserve
end
-- Pending lists have never had a kit. Their omit map also stores switches
-- such as "don't bring an Ankh", which by themselves must not block the kit.
local function removedOrdinary(list)
    if not next(list.omit or {}) then return false end
    local supplies={}
    for _,entry in ipairs(P.Supplies(list,"raid")) do supplies[entry.id]=true end
    for key,removed in pairs(list.omit) do
        local row=removed and type(key)=="string" and P.NewRow(key)
        if row and not supplies[P.IDs(row)[1]] then return true end
    end
    return false
end
local function supplement(list,firstKit)
    local rev=list.raidRevision
    if not firstKit and rev==CURRENT then return end
    local _,class=UnitClass("player")
    if not class then return end
    local valid=false
    for _,role in ipairs(P.Roles()) do if list.role==role then valid=true;break end end
    if not valid then complete(list);return end
    local branch=branches[class]
    local tree=branch and P.Tree()
    if not firstKit and rev==WAIT_TREE and not tree then return end
    local used,ordinary,reserve=occupied(list)
    if not ordinary and (not firstKit or removedOrdinary(list)) then complete(list);return end
    local before=#list.rows
    local function append(selector,allowed)
        for _,r in ipairs(P.Recommend(list.role,"raid",selector)) do
            local skip=allowed and not allowed[r.key]
            if not firstKit and list.legacyOils and (r.key=="manaoil" or r.key=="wizardoil") then skip=true end
            for _,id in ipairs(P.IDs(r)) do if used[purpose[id] or id] then skip=true end end
            if not skip and P.Add(list,r.key) then
                list.rows[#list.rows]=r
                reserve(r)
            end
        end
    end
    if firstKit then list.legacyOils=nil;append(false,nil)
    elseif rev~=WAIT_TREE then append(false,additions[list.role]) end
    if branch and not tree then list.raidRevision=WAIT_TREE
    else
        if branch then append(tree,branch) end
        complete(list)
    end
    if #list.rows~=before then P.CancelSearch() end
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
    if mode=="raid" then complete(list) end
    list.ammo=nil;list.supplies=nil
    list.role=role;list.rows=P.Recommend(role,mode,tree)
    list.pending=nil
    list.autoMaterials=true;list.omit=nil
    P.SyncSupplies(list,mode)
end
function P.Store(mode)
    return mode=="daily" and P.db.daily or P.db.slots
end
local function resolveList(forced)
    local g=P.Slot()
    if not g or not P.Allowed() then return end
    local mode=forced or P.db.modes[g] or "raid"
    local store=P.Store(mode)
    local list=store[g]
    if not list then
        list={name=""}
        local tree=P.Tree()
        local role=P.RoleForTree(tree)
        if mode=="raid" and not role then list.rows={};list.pending=true;list.autoMaterials=true
        else P.ApplyPreset(list,role,mode,tree or false) end
        if mode=="raid" then complete(list);remember(list,tree) end
        store[g]=list
    end
    if mode=="raid" and list.preset and list.raidRevision~=CURRENT then complete(list) end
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
            if mode=="raid" then supplement(list,true)
            else
                for _,row in ipairs(P.Recommend(role,mode,tree or false)) do
                    if not (list.omit and list.omit[row.key]) and P.Add(list,row.key) then
                        list.rows[#list.rows]=row
                    end
                end
            end
            P.materialsDirty=true
        end
    elseif mode=="raid" and not list.preset and list.raidRevision~=CURRENT then
        supplement(list,false)
    end
    if P.materialsDirty or lastChecked~=list then
        lastChecked=list
        P.materialsDirty=false
        P.SyncSupplies(list,mode)
    end
    P.SyncAmmo(list,mode,true)
    return list,g,mode
end
function P.Active() return resolveList() end
function P.RaidList()
    local g=P.Slot()
    if not g or not P.Allowed() then return end
    local l=P.db.slots[g]
    if l and l.raidRevision==CURRENT and not l.pending and not (l.preset and P.talentsDirty) then return l end
    return resolveList("raid")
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
    if dest.raidRevision~=nil then complete(dest) end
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
