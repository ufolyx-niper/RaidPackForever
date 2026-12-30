local _,P=...
local L=P.L
-- Encounter names and IDs from the local raid catalogue. NPC IDs cross-checked with DBM r847.
local bosses={
    [249]={
        [1084]={"奥妮克希亚","Onyxia"},
    },
    [2981]={
        [3337]={"班达拉尔","Bandalar"},
        [3338]={"老暮暗潜伏者","Old Gloomlurker"},
        [3339]={"迷时军团","Time-Lost Battalion"},
        [3340]={"希尔维斯翠丝·暮歌","Sylvestris Dusksong"},
        [3341]={"阿娜拉·寒风","Anara Chillwind"},
        [3342]={"长者敏德雷尔","Elder Minderel"},
        [3343]={"追踪者静风","Tracker Stillwind"},
        [3344]={"腐朽古树","Ancient of Decay"},
        [3345]={"深渊者加拉里斯","Gharalis the Abyssal"},
        [3346]={"鬼影缠身的卡斯里斯","Kathris the Haunted"},
        [3347]={"荆棘议会","Council of Thorns"},
        [3348]={"缚梦者尼苏斯","Nythus the Dreambound"},
        [3349]={"荒野之王","The Wild King"},
    },
    [3052]={
        [3483]={"悲伤之井","Well of Sorrow"},
        [3484]={"阿梅斯拉克斯","Amethrax"},
        [3485]={"萨亚德的折磨","Torment of the Sayaad"},
        [3486]={"长者纠爪","Elder Tangleclaw"},
        [3487]={"德利纳尔·歌木","Del'lynar Songwood"},
        [3488]={"翁布里诺斯","Umbrinoth"},
        [3489]={"恐网者卡利斯","Khalith the Dreadspinner"},
        [3490]={"索尼娅·暗影之谷","Sonya Darkhallow"},
        [3491]={"寒嚎","Chillhowl"},
    },
}
local npc={
    [10184]=1084,[249790]=3337,[250070]=3338,[250076]=3344,[250075]=3345,[250077]=3346,
    [259866]=3483,[259907]=3484,[259905]=3485,[259906]=3485,[259904]=3486,
    [259911]=3487,[259902]=3489,[259912]=3490,[259867]=3491,
}
local levels={[11285]=40,[18042]=52,[274387]=60}
local names={daily=L("日常","Daily"),trash=L("小怪","Trash"),boss=L("首领","Boss"),
    pull=L("倒计时","Pull"),retry=L("重试","Retry"),manual=L("手选","Manual")}
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end
local function allowed(id,kind)
    for _,choice in ipairs(P.ammoChoices[kind]) do if choice==id then return true end end
    return type(id)=="number" and id>0 and id<2147483648 and id==math.floor(id)
        and P.AmmoSubtype(id,6)==(kind=="arrow" and 2 or 3)
end
local function choices(list,kind)
    local a=list.ammo
    local daily=P.db.daily[P.Slot()]
    local stock=P.ammoChoices[kind]
    local function selected(role,index)
        local id=a[kind..role]
        for _,v in ipairs(stock) do if v==id then return id end end
        return stock[index]
    end
    return {daily=P.AmmoID(daily,"daily",kind),trash=selected("trash",2),boss=selected("boss",3)}
end
function P.SceneOptions(list,kind)
    local c=choices(list,kind)
    local used,ids={},{}
    for _,id in ipairs({c.daily,c.trash,c.boss}) do
        if not used[id] then ids[#ids+1]=id;used[id]=true end
    end
    return ids
end
local state={}
function P.ResetScene() state={} end
local function context()
    local g=P.Slot()
    local list=g and P.db and P.db.slots[g]
    local a=list and list.ammo
    if not a or not a.scene or a.off or not P.Hunter() then P.ResetScene();return end
    local where,map=P.Location()
    if where~="raid" and where~="daily" then P.ResetScene();return end
    local daily=P.db.daily[g]
    if where=="daily" and daily and daily.ammo and daily.ammo.off then P.ResetScene();return end
    local weapon=P.AmmoInventory(INVSLOT_RANGED or 18)
    local kind=P.AmmoWeapon()
    if not weapon or not kind then P.ResetScene();return end
    if state.list~=list or state.a~=a or state.map~=map or state.g~=g then
        state={list=list,a=a,map=map,g=g}
    end
    if state.weapon~=weapon then state.weapon=weapon;state.pick=nil end
    state.kind=kind
    return state
end
local function bossTarget(map)
    if not map or read(UnitCanAttack,"player","target")~=true
        or read(UnitIsDeadOrGhost,"target")~=false or read(UnitIsPlayer,"target")~=false then return end
    local guid=read(UnitGUID,"target")
    local id=type(guid)=="string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if id and npc[id] and bosses[map][npc[id]] then return npc[id] end
    local name=read(UnitName,"target")
    if type(name)=="string" then
        for encounter,pair in pairs(bosses[map]) do
            if name==pair[1] or name==pair[2] then return encounter end
        end
    end
end
local function expire(s,now)
    local changed=false
    for _,k in ipairs({"pull","retry","pickUntil","killed"}) do
        if s[k] and s[k]<=now then s[k]=nil;changed=true end
    end
    if not s.pickUntil then s.pick=nil end
    return changed
end
local function resolve(s)
    local now=GetTime()
    expire(s,now)
    local c=choices(s.list,s.kind)
    local reason="daily"
    if s.map then
        local target=bossTarget(s.map)
        if s.fight or (target and (not s.killed or s.deadID~=target)) then reason="boss"
        elseif s.pull then reason="pull"
        elseif s.retry then reason="retry"
        else reason="trash" end
    end
    local id=c[reason] or c.boss
    if s.reason~=reason or s.recommended~=id then s.pick=nil end
    s.reason=reason;s.recommended=id
    local current,known=P.AmmoInventory(INVSLOT_AMMO or 0)
    if not known then current=nil end
    if current==s.pick then s.pick=nil end
    local ids=P.SceneOptions(s.list,s.kind)
    local found=false
    for _,v in ipairs(ids) do if v==s.pick then found=true end end
    if not found then s.pick=nil end
    if s.pick then reason="manual";id=s.pick end
    local activeRow=current and P.SupplyRow(s.list,current)
    -- The raid list can be inactive (or still show bullets just after a weapon swap).
    local saved=current and s.a.stock and s.a.stock[current]
    if not activeRow and saved then
        activeRow={key="item"..current,quantity=saved.quantity,travelLimit=saved.limit}
    end
    local low=activeRow and P.AlertLevel(activeRow,"raid",P.bags[current] or 0)
    return {low=low,key="ammo",ammo=true,scene=s,reason=reason,source=names[reason],weapon=s.weapon,
        actual=current,id=id,options=ids,unknown=not known,active=current==id,kind=s.kind}
end
function P.SceneEntry(list)
    if not list.ammo or not list.ammo.scene then return end
    local s=context()
    if s and s.list==list and not InCombatLockdown() then return resolve(s) end
end
function P.PickAmmo(e,id)
    local s=context()
    if not s or e.scene~=s or InCombatLockdown() then return end
    local live=resolve(s)
    if live.weapon~=e.weapon or live.reason~=e.reason or live.id~=e.id or live.actual~=e.actual then return end
    for _,candidate in ipairs(live.options) do
        if id==candidate then s.pick=id;s.pickUntil=GetTime()+20;return end
    end
end
function P.CanEquipAmmo(e)
    if not e or not e.ammo or e.unknown or e.active or e.scene~=state or state.fight or
        not P.bagsReady or (P.bags[e.id] or 0)<=0 or not allowed(e.id,e.kind) then return false end
    local level=read(UnitLevel,"player")
    local minimum=levels[e.id]
    if not minimum and C_Item and C_Item.GetItemInfo then
        local ok,_,_,_,_,req=pcall(C_Item.GetItemInfo,e.id)
        if ok and not (issecretvalue and issecretvalue(req)) then minimum=req end
    end
    return type(minimum)=="number" and type(level)=="number" and level>=minimum
end
function P.SceneReminder(list,manual,quiet)
    if InCombatLockdown() or quiet or (list.supplies and list.supplies.silent) then return end
    local e=P.SceneEntry(list)
    if not e or e.unknown then return end
    local s=e.scene
    local have=(P.bags[e.id] or 0)>0
    local key=table.concat({e.reason,e.id,e.actual or 0,tostring(have)},"/")
    if s.last==key and not manual then return end
    s.last=key
    if (e.active and have) or e.reason=="manual" or s.fight then return end
    local msg=have and L("建议装备","Equip") or L("缺少","Missing")
    return e.source.." · "..msg.." "..P.Name(e.id)
end
local signals={"READY_CHECK","START_PLAYER_COUNTDOWN","CANCEL_PLAYER_COUNTDOWN","ENCOUNTER_START","ENCOUNTER_END","PLAYER_TARGET_CHANGED"}
local registered={}
function P.SceneSettings(list,line,refresh,icon)
    local a=list.ammo
    line(L("日常沿用日常清单，数量在团本清单分别修改。","Daily ammo follows Daily. Set each quantity on the raid list."),"",nil,nil,nil,true).label:SetWidth(578)
    for _,kind in ipairs({"arrow","bullet"}) do
        local c=choices(list,kind)
        local prefix=kind=="arrow" and L("箭","Arrows") or L("子弹","Bullets")
        for _,role in ipairs({"daily","trash","boss"}) do
            local id=c[role]
            local fn
            if role~="daily" then fn=function()
                local pool=P.ammoChoices[kind]
                for i,v in ipairs(pool) do
                    if id==v then a[kind..role]=pool[i%#pool+1];break end
                end
                P.ResetScene();P.recheckSupplies=true;refresh()
            end end
            line(prefix.." · "..names[role],P.Name(id)..(fn and "  ›" or ""),fn,icon(id))
        end
    end
    local e=P.SceneEntry(list)
    line(L("当前弹药提示","Current suggestion"),e and e.source.." · "..P.Name(e.id) or L("暂停","Inactive"))
    local labels={L("就位","Ready"),L("倒计时","Pull"),L("取消","Cancel"),L("开战","Start"),L("结束","End"),L("目标","Target")}
    local absent={}
    for i,event in ipairs(signals) do if not registered[event] then absent[#absent+1]=labels[i] end end
    line(L("未注册的信号","Unavailable signals"),#absent>0 and table.concat(absent," / ") or L("无","None"))
end
local watch=CreateFrame("Frame")
for _,event in ipairs(signals) do
    local ok,result=pcall(watch.RegisterEvent,watch,event)
    registered[event]=ok and result~=false
end
local function public(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end
local function eventHandler(_,event,a,b,c,d,success)
    if not P.Allowed() or not P.Hunter() then return end
    local s=context()
    if not s or not s.map then return end
    local now=GetTime()
    if event=="READY_CHECK" then
        if not InCombatLockdown() and P.db.enabled and not P.Muted(s.g) and P.bagsReady
            and not (s.list.supplies and s.list.supplies.silent) and (not s.ready or now-s.ready>5) then
            s.ready=now
            local current,known=P.AmmoInventory(INVSLOT_AMMO or 0)
            if known then
                local equipped=current and P.Name(current) or L("未装备","None equipped")
                P.Say(L("就位检查 · 当前弹药 ","Ready check · Equipped ")..equipped.." · "..L("首领用 ","Boss ")..P.Name(choices(s.list,s.kind).boss))
            end
        end
        return
    elseif event=="START_PLAYER_COUNTDOWN" then
        local seconds=public(b)
        if InCombatLockdown() or s.fight or type(seconds)~="number" or seconds<=0 or seconds>60 then return end
        s.pull=now+seconds;s.sender=public(a)
    elseif event=="CANCEL_PLAYER_COUNTDOWN" then
        local sender=public(a)
        if sender and s.sender and sender~=s.sender then return end
        s.pull=nil
    elseif event=="ENCOUNTER_START" then
        local id=public(a)
        if not id or not bosses[s.map][id] or s.fight==id then return end
        s.fight=id;s.endBy=nil;s.pull=nil;s.retry=nil;s.pick=nil;s.killed=nil
    elseif event=="ENCOUNTER_END" then
        local id=public(a)
        if not id or id~=s.fight then return end
        s.fight=nil;s.endBy=nil;s.pull=nil;s.pick=nil;s.last=nil
        if public(success)==1 then s.killed=now+15;s.deadID=id
        elseif public(success)==0 then s.retry=now+45 end
    elseif event=="PLAYER_TARGET_CHANGED" then
        if InCombatLockdown() then return end
        -- PreClick or the HUD timer may already have resolved the new target.
        -- Always repaint. Chat deduplication uses the last emitted reminder.
        P.UpdateBar()
        local message=P.CheckAmmo()
        if message then P.Say(message) end
        return
    end
    if not InCombatLockdown() then P.Changed() end
end
watch:SetScript("OnEvent",eventHandler)
local elapsed=0
watch:SetScript("OnUpdate",function(_,delta)
    elapsed=elapsed+delta
    if elapsed<.5 then return end
    elapsed=0
    if not state.list or InCombatLockdown() then return end
    local now=GetTime()
    local changed=expire(state,now)
    if state.fight then
        local active=read(IsEncounterInProgress)
        if active==false or (active==nil and not read(UnitAffectingCombat,"player")) then
            state.endBy=state.endBy or now+3
            if now>=state.endBy then state.fight=nil;state.endBy=nil;changed=true end
        else state.endBy=nil end
    end
    if changed then P.Changed() end
end)
