local _,P=...
local L=P.L
function P.Allowed()
    return P.db and (P.db.below60 or P.reached60 or (UnitLevel("player") or 0)>=60)
end
function P.Hunter() return select(2,UnitClass("player"))=="HUNTER" end
local defaults={daily={arrow=11285,bullet=11284},raid={arrow=18042,bullet=15997}}
P.ammoChoices={arrow={11285,18042,274387,12654},bullet={11284,15997,274388}}
local advanced={arrow=274387,bullet=274388}
local function subtype(id,expected)
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not id or not get then return end
    local ok,_,_,_,_,_,class,sub=pcall(get,id)
    if ok and not (issecretvalue and (issecretvalue(class) or issecretvalue(sub))) and class==expected then return sub end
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
P.AmmoWeapon=weapon
P.AmmoInventory=inventory
P.AmmoSubtype=subtype
-- Read-only, also used by previews and checks of the inactive list.
function P.AmmoID(list,mode,kind)
    local a=list and list.ammo
    if a and a[kind] then return a[kind] end
    if mode=="raid" then
        local current=inventory(INVSLOT_AMMO or 0)
        if current==advanced[kind] or (a and a.learned and a.learned[kind]==advanced[kind]) then
            return advanced[kind]
        end
    end
    return defaults[mode][kind]
end
function P.ResetAmmo(list,kind)
    list.ammo[kind]=nil
    if list.ammo.learned then list.ammo.learned[kind]=nil end
end
function P.SetAmmo(list,kind,value)
    if not P.ammoChoices[kind] or not list.ammo then return false end
    local id=tonumber(value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$"))
    if not id or id<1 or id>=2147483648 then return false end
    local preset=false
    for _,v in ipairs(P.ammoChoices[kind]) do if id==v then preset=true end end
    if not preset and subtype(id,6)~=(kind=="arrow" and 2 or 3) then return false end
    P.ResetAmmo(list,kind)
    list.ammo[kind]=id
    return true
end
function P.RememberAmmo(list,row)
    if row.ammo then
        list.ammo=list.ammo or {}
        local a=list.ammo
        local prefs={quantity=row.quantity,limit=row.travelLimit}
        if row.byScene then
            a.stock=a.stock or {}
            a.stock[P.IDs(row)[1]]=prefs
        else a[row.ammo.."Prefs"]=prefs end
    end
end
function P.SyncAmmo(list,mode,active)
    local kind,ids,grouped
    local wanted={}
    if mode and P.Hunter() then
        list.ammo=list.ammo or {}
        local a=list.ammo
        if not a.off then kind=weapon() end
        if kind then
            grouped=mode=="raid" and a.scene==true
            if grouped then
                ids=P.SceneOptions(list,kind)
            else
                local id=P.AmmoID(list,mode,kind)
                if active and mode=="raid" and not a[kind] and id==advanced[kind] then
                    a.learned=a.learned or {};a.learned[kind]=id
                end
                ids={id}
            end
            for _,id in ipairs(ids) do wanted["item"..id]=true end
        end
    end
    for i=#(list.rows or {}),1,-1 do
        local row=list.rows[i]
        if type(row)=="table" and row.ammo then
            if wanted[row.key] and row.ammo==kind and (row.byScene==true)==grouped then
                wanted[row.key]=nil
            else
                if active then P.CancelSearch() end
                P.RememberAmmo(list,row)
                table.remove(list.rows,i)
            end
        end
    end
    for _,id in ipairs(ids or {}) do
        local key="item"..id
        if wanted[key] and P.Add(list,key) then
            local row=list.rows[#list.rows]
            local a=list.ammo
            local prefs=a[kind.."Prefs"]
            if grouped then
                row.byScene=true
                prefs=a.stock and a.stock[id]
                if not prefs and id==P.AmmoID(list,mode,kind) then prefs=a[kind.."Prefs"] end
            end
            row.ammo=kind
            row.quantity=prefs and prefs.quantity or 200
            row.travelLimit=prefs and prefs.limit or nil
            if grouped then P.RememberAmmo(list,row) end
        end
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
    local raid=P.db.slots[g]
    if raid and raid.ammo and raid.ammo.scene then
        last=nil
        return P.SceneReminder(raid,manual,quiet)
    end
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
