local _,P=...
local L=P.L
function P.Allowed()
    return P.db and (P.db.below60 or P.reached60 or (UnitLevel("player") or 0)>=60)
end
function P.Hunter() return select(2,UnitClass("player"))=="HUNTER" end
local defaults={daily={arrow=11285,bullet=11284},raid={arrow=18042,bullet=15997}}
local function subtype(id,expected)
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not id or not get then return end
    local ok,_,_,_,_,_,class,sub=pcall(get,id)
    if ok and class==expected then return sub end
end
local function inventory(slot)
    if not GetInventoryItemID then return end
    local ok,id=pcall(GetInventoryItemID,"player",slot)
    if ok and not (issecretvalue and issecretvalue(id)) then return id,true end
end
local function weapon()
    local sub=subtype(inventory(INVSLOT_RANGED or 18),2)
    if sub==2 or sub==18 then return "arrow" end
    if sub==3 then return "bullet" end
end
function P.AmmoID(list,mode,kind)
    return list and list.ammo and list.ammo[kind] or defaults[mode][kind]
end
function P.SetAmmo(list,kind,value)
    local id=tonumber(value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$"))
    if not id or id<1 or id>=2147483648 then return false end
    local sub=subtype(id,6)
    if sub~=(kind=="arrow" and 2 or 3) then return false end
    list.ammo[kind]=id
    return true
end
function P.RememberAmmo(list,row)
    if row.ammo then
        list.ammo=list.ammo or {}
        list.ammo[row.ammo.."Prefs"]={quantity=row.quantity,limit=row.travelLimit}
    end
end
function P.SyncAmmo(list,mode)
    local kind,key
    if mode and P.Hunter() then
        list.ammo=list.ammo or {}
        if not list.ammo.off then kind=weapon() end
        if kind then key="item"..P.AmmoID(list,mode,kind) end
    end
    for i=#(list.rows or {}),1,-1 do
        local row=list.rows[i]
        if type(row)=="table" and row.ammo then
            if kind and row.ammo==kind and row.key==key then return end
            P.RememberAmmo(list,row)
            table.remove(list.rows,i)
        end
    end
    if key and P.Add(list,key) then
        local row=list.rows[#list.rows]
        local prefs=list.ammo[kind.."Prefs"] or {}
        row.ammo=kind
        row.quantity=prefs.quantity or 200
        row.travelLimit=prefs.limit
    end
end
local raids={[2981]=true,[3052]=true,[249]=true}
function P.Location()
    if not GetInstanceInfo then return end
    local _,instance,_,_,_,_,_,id=GetInstanceInfo()
    if issecretvalue and (issecretvalue(id) or issecretvalue(instance)) then return "unknown" end
    if instance=="raid" then
        if raids[id] then return "raid",id end
        return "other"
    end
    if instance then return "daily" end
end
local last
function P.CheckAmmo(manual,quiet)
    if not P.Allowed() or not P.Hunter() or not P.db.enabled or not P.bagsReady then return end
    local g=P.Slot()
    if not g or P.Muted(g) then return end
    local kind=weapon()
    if not kind then last=nil;return end
    if manual then P.CheckAmmo(nil,true) end
    local mode,map=manual,0
    if not mode then
        local where,id=P.Location()
        if where=="unknown" then return end
        if where=="other" then last=nil;return end
        mode,map=where,id or 0
    end
    mode=mode or P.db.modes[g] or "raid"
    local list=P.Store(mode)[g]
    if not manual and mode=="raid" and list and list.supplies and list.supplies.silent then return end
    if list and list.ammo and list.ammo.off then last=nil;return end
    local id=P.AmmoID(list,mode,kind)
    local current,ok=inventory(INVSLOT_AMMO or 0)
    if not ok then return end
    local have=(P.bags[id] or 0)>0
    local state=table.concat({g,map,mode,kind,id,current or 0,tostring(have)},"/")
    if not manual then
        if last==state then return end
        last=state
        if quiet or current==id then return end
    end
    local name=P.Name(id)
    local msg
    if current==id then msg=L("已装备","Equipped").." "..name
    elseif not have then msg=string.format(L("请备好%s","Stock up: %s"),name)
    else msg=string.format(L("请装备%s","Equip %s"),name) end
    return P.ProfileName(mode).." · "..msg
end
