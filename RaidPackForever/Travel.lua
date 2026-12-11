local _,P=...
local L=P.L
local common={agi=true,str=true,ap=true,sta=true,int=true,spell=true,heal=true,spirit=true,
    mongoose=true,mageblood=true,arcane=true,defense=true,mana=true,health=true}
local commonIDs={}
for key in pairs(common) do
    for _,id in ipairs(P.catalog[key].ids) do commonIDs[id]=true end
end
local supply,activeList={},nil
local stockedAtSupply=false
local wakeAt,readyRequested
function P.SupplyOpen()
    return next(supply)~=nil
end
function P.SetSupply(kind,open)
    supply[kind]=open or nil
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
function P.IsSnoozed(row,level,now)
    return row.sleepLevel==level and (row.sleepUntil or 0)>now
end
local function scheduleWake(deadline)
    if wakeAt==deadline then return end
    wakeAt=deadline
    if deadline then
        C_Timer.After(math.max(1,deadline-time()),function()
            if wakeAt==deadline then wakeAt=nil;P.Changed() end
        end)
    end
end
function P.Snooze(row)
    local list,_,profile=P.Active()
    if not list or InCombatLockdown() or not P.bagsReady or P.SupplyOpen() then return end
    for _,item in ipairs(list.rows) do
        if item==row then
            local level=P.AlertLevel(row,profile,P.BagCount(row))
            if level>0 then
                row.sleepLevel=level;row.sleepUntil=time()+600
                P.Changed()
            end
            return
        end
    end
end
function P.ReadyReminder()
    local _,kind
    if IsInInstance then _,kind=IsInInstance() end
    if kind=="raid" and not InCombatLockdown() then readyRequested=P.Active() end
end
function P.ClearTravelMemory(row)
    row.lastLevel=nil;row.sleepLevel=nil;row.sleepUntil=nil
end
function P.BagCount(row)
    local count=0
    for _,id in ipairs(P.IDs(row)) do
        if not row.disabled[id] then count=count+(P.bags[id] or 0) end
    end
    return count
end
function P.CheckTravel()
    local list,slot,profile=P.Active()
    if not list or not P.bagsReady or InCombatLockdown() or P.trackerCombat then return end
    local ready=readyRequested and readyRequested==list
    readyRequested=nil
    local now=time()
    local enabled=P.db.enabled and not P.Muted(slot) and not P.SupplyOpen()
    local sameList=activeList==list
    local first=activeList==nil
    activeList=list
    local remind=ready and now>=(list.nextReady or 0)
    local messages,nextWake={},nil
    local stocked=#list.rows>0
    for _,row in ipairs(list.rows) do
        local have=P.BagCount(row)
        if have<row.quantity then stocked=false end
        local level=P.AlertLevel(row,profile,have)
        local expired=row.sleepLevel==level and row.sleepUntil and row.sleepUntil<=now
        local changed=row.lastLevel~=nil and level>row.lastLevel
        if row.sleepLevel~=level or expired then row.sleepLevel=nil;row.sleepUntil=nil end
        local announce=(sameList and (changed or remind)) or ((first or sameList) and expired)
        if enabled and level>0 and not row.sleepUntil and announce then
            messages[#messages+1]=P.Label(row).." ×"..have
        end
        if row.sleepUntil and (not nextWake or row.sleepUntil<nextWake) then nextWake=row.sleepUntil end
        row.lastLevel=level
    end
    local showStocked=P.SupplyOpen() and stocked and P.db.enabled and not P.Muted(slot) and P.db.green
    if showStocked and not stockedAtSupply then P.Say(P.ProfileName(profile).."  ·  "..L("已备齐","Stocked")) end
    stockedAtSupply=showStocked
    scheduleWake(nextWake)
    if #messages>0 then
        if remind then list.nextReady=now+60 end
        P.Say(P.ProfileName(profile).."  ·  "..L("随身余量","Supplies remaining").."  "..table.concat(messages,", "))
        if P.db.sound and PlaySound then PlaySound(8959) end
    end
end
