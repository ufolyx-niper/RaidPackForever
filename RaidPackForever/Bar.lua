local _,P=...
local L=P.L
local root,bar,picker,permit
local buttons={}
local function hidden(v)
    return (issecretvalue and issecretvalue(v)) or (type(v)=="table" and issecrettable and issecrettable(v))
end
local function auras()
    local found={}
    local food=C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(433)
    for i=1,255 do
        local ok,a=pcall(C_UnitAuras.GetAuraDataByIndex,"player",i,"HELPFUL")
        if not ok or hidden(a) then return end
        if not a then return found end
        if hidden(a.spellId) or not a.spellId then return end
        local exp=a.expirationTime
        found[a.spellId]={expires=not hidden(exp) and type(exp)=="number" and exp>0 and exp or nil,
            icon=not hidden(a.icon) and a.icon or nil}
        if food and not hidden(a.name) and a.name==food then found.eating=true end
    end
end
local enchants={[2625]=20747,[2627]=20750,[1643]=12404,[1703]=12643,[2506]=18262,
    [25]=3824,[26]=3829}
function P.ReadCoating(e)
    e.unknown=true
    local kinds,slots=Enum and Enum.ItemEnchantType,Enum and Enum.WeaponSlot
    if not kinds or not kinds.Temporary or not slots or not C_Item.GetWeaponEnchantInfo then return end
    local hand=slots.MainHand
    if e.slot==17 then hand=slots.OffHand end
    if hand==nil then return end
    local ok,rows=pcall(C_Item.GetWeaponEnchantInfo,hand)
    if not ok or hidden(rows) or type(rows)~="table" then return end
    local weapon=GetInventoryItemID("player",e.slot)
    if hidden(weapon) or not weapon then return end
    e.weapon=weapon
    local seen=false
    for _,v in ipairs(rows) do
        if hidden(v) or hidden(v.enchantType) or v.enchantType==nil then return end
        if v.enchantType==kinds.Temporary or v.enchantType==kinds.Imbue then
            if hidden(v.hasEnchant) or type(v.hasEnchant)~="boolean" then return end
            if v.enchantType==kinds.Temporary then seen=true end
            if v.hasEnchant then
                if hidden(v.enchantID) or not enchants[v.enchantID] or e.active then return end
                e.active=true;e.enchant=v.enchantID;e.actual=enchants[v.enchantID]
                if not hidden(v.timeLeft) and type(v.timeLeft)=="number" and v.timeLeft>0 then
                    e.expires=GetTime()+v.timeLeft/1000
                end
            end
        end
    end
    -- An omitted Temporary row is not a positive absence signal. An explicit
    -- false from the original per-hand API is sufficient on those clients.
    if not seen and not e.active and GetWeaponEnchantInfo then
        local valid,main,_,_,_,off=pcall(GetWeaponEnchantInfo)
        local has=main
        if e.slot==17 then has=off end
        if valid and not hidden(has) and has==false then seen=true end
    end
    e.unknown=not seen
end
local function allowedZone(s)
    local inside,kind=IsInInstance()
    return s.zone=="all" or (s.zone=="world" and not inside and kind=="none") or
        (inside and (kind=="raid" and IsInRaid() and s.zone~="world" or kind=="party" and s.zone=="instances"))
end
local function current()
    if not P.Allowed() or not P.bagsReady or not P.db.enabled or not P.Slot() then return end
    local s=P.BarSettings()
    if not P.previewBar and (s.hide or not allowedZone(s) or UnitIsDeadOrGhost("player")) then return end
    return P.RaidList()
end
local function armed(list,e)
    return permit and permit.list==list and permit.slot==e.slot and permit.weapon==e.weapon
        and permit.enchant==e.enchant and permit.id==e.id and permit.untilTime>GetTime()
end
local function canUse(list,e)
    return not P.previewBar and not e.unknown and not e.eating and (P.bags[e.id] or 0)>0
        and (not e.active or (e.slot and armed(list,e))) and (P.waitForUse or 0)<=GetTime()
end
local face=L("Fonts\\ARHei.ttf","Fonts\\FRIZQT__.TTF")
local function typeset(f,text,size,width,numeric)
    if f.lastText==text and f.limit==width then return end
    f.lastText=text;f.limit=width
    local path=numeric and "Fonts\\ARIALN.TTF" or face
    f:SetTextScale(1);f:SetText(text)
    for n=size,9,-1 do
        local ok,applied=pcall(f.SetFont,f,path,n,"")
        if not ok or not applied then f:SetFont(STANDARD_TEXT_FONT,n,"") end
        local measured=f:GetStringWidth()
        if measured<=width or n==9 then
            f:SetTextScale(measured>width and width/measured or 1)
            break
        end
    end
end
local function ink(parent,anchor,x,y)
    local f=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f:SetPoint(anchor,x,y);f:SetWordWrap(false)
    f:SetShadowColor(0,0,0,1);f:SetShadowOffset(1,-1)
    f:SetTextColor(1,1,1)
    return f
end
local function patch(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer)
    t:SetColorTexture(r,g,b,a)
    return t
end
local function closePicker()
    if picker then picker:Hide();picker.owner=nil end
end
local function newPicker()
    local p=CreateFrame("Frame",nil,root,"BackdropTemplate")
    p:SetFrameStrata("TOOLTIP");p:SetClampedToScreen(true);p:EnableMouse(true)
    p:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1})
    p:SetBackdropColor(.042,.061,.079,.99);p:SetBackdropBorderColor(.24,.36,.39,1)
    p.title=ink(p,"TOPLEFT",10,-7);p.title:SetTextColor(.61,.91,.84)
    local rule=patch(p,"ARTWORK",.24,.36,.39,.7)
    rule:SetPoint("TOPLEFT",7,-27);rule:SetPoint("TOPRIGHT",-7,-27);rule:SetHeight(1)
    local x=CreateFrame("Button",nil,p)
    x:SetSize(24,24);x:SetPoint("TOPRIGHT",-3,-2)
    typeset(ink(x,"CENTER",0,0),"×",18,20)
    x:SetHighlightTexture("Interface/Buttons/UI-Panel-MinimizeButton-Highlight","ADD")
    x:SetScript("OnClick",function() if not InCombatLockdown() then closePicker() end end)
    p.close=x;p.rows={}
    return p
end
local function newRow()
    local w=CreateFrame("Button",nil,picker)
    w.fill=patch(w,"BACKGROUND",.09,.29,.26,1);w.fill:SetAllPoints()
    w.tick=w:CreateTexture(nil,"ARTWORK")
    w.tick:SetTexture("Interface/Buttons/UI-CheckBox-Check")
    w.tick:SetSize(18,18);w.tick:SetPoint("LEFT",1,0)
    w.pic=w:CreateTexture(nil,"ARTWORK");w.pic:SetSize(20,20);w.pic:SetPoint("LEFT",21,0)
    w.pic:SetTexCoord(.08,.92,.08,.92)
    w.nameText=ink(w,"LEFT",47,0)
    w.stock=ink(w,"RIGHT",-8,0)
    local hover=patch(w,"HIGHLIGHT",.44,.89,.83,.18);hover:SetAllPoints()
    return w
end
local function selectedItem(list,e)
    if e.slot or e.ammo then return e.id end
    local pref=list.preferred and list.preferred[e.key]
    for _,id in ipairs(e.options) do if id==pref then return id end end
    if e.key=="food" and not pref then
        for _,id in ipairs(e.options) do if (P.bags[id] or 0)>0 then return id end end
    end
    return e.options[1]
end
local function refreshPicker()
    local b=picker.owner
    if not b or not b.entry then return end
    local e=b.entry
    if picker.selection~=table.concat(e.options,",") or picker.wasUnknown~=e.unknown then
        closePicker();return
    end
    local selected=selectedItem(b.list,e)
    local title=e.slot and P.HandName(e.slot) or L("消耗品","Consumables")
    if e.ammo then
        title=e.actual and L("已装备  ","Equipped  ")..P.Name(e.actual) or L("弹药","Ammo")
    elseif e.active and not e.unknown then title=L("生效中  ","Active  ")..P.Name(e.actual or e.id) end
    local width=L(210,252)
    for i=1,picker.used do
        local w=picker.rows[i]
        local id=w.itemID
        local text=id and P.Name(id) or w.label
        if w.replace then text=L("允许更换为 ","Allow replacement: ")..P.Name(e.id) end
        local chosen=(id and id==selected) or (w.mode and P.Coating(b.list).mode==w.mode) or false
        w.tick:SetShown(chosen);w.fill:SetShown(chosen)
        w.pic:SetShown(id~=nil)
        if id then w.pic:SetTexture(C_Item.GetItemIconByID(id) or 134400) end
        w.nameText:ClearAllPoints();w.nameText:SetPoint("LEFT",id and 47 or 21,0)
        w.nameText:SetTextColor(1,w.replace and .76 or .98,w.replace and .36 or .96)
        typeset(w.nameText,text,13,id and 224 or 298)
        local count=id and (P.bags[id] or 0)
        typeset(w.stock,id and tostring(count) or "",14,42,true)
        w.stock:SetTextColor(.75,.86,.88)
        if count==0 then w.stock:SetTextColor(1,.58,.43) end
        width=math.max(width,math.ceil(math.min(w.nameText.limit,w.nameText:GetStringWidth()))+(id and 114 or 39))
    end
    typeset(picker.title,title,12,300)
    width=math.max(width,math.ceil(math.min(300,picker.title:GetStringWidth()))+44)
    local height=36+picker.used*28
    picker:SetSize(width,height)
    for i=1,picker.used do
        local w=picker.rows[i]
        w:SetSize(width-10,27);w:ClearAllPoints();w:SetPoint("TOPLEFT",5,-31-(i-1)*28)
    end
    local ratio=b:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local above=UIParent:GetHeight()-(b:GetTop() or 0)*ratio
    local below=(b:GetBottom() or 0)*ratio
    picker:ClearAllPoints()
    if above>=height+6 then picker:SetPoint("BOTTOMLEFT",b,"TOPLEFT",0,6)
    elseif below>=height+6 then picker:SetPoint("TOPLEFT",b,"BOTTOMLEFT",0,-6)
    elseif (b:GetLeft() or 0)*ratio>=width+6 then picker:SetPoint("RIGHT",b,"LEFT",-6,0)
    else picker:SetPoint("LEFT",b,"RIGHT",6,0) end
end
local function pick(b)
    closePicker()
    local list,e=b.list,b.entry
    if not e or P.previewBar or InCombatLockdown() or current()~=list then return end
    if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    if not picker then picker=newPicker() end
    picker.owner=b;picker.selection=table.concat(e.options,",");picker.wasUnknown=e.unknown
    local n=0
    local function option(label,fn,id,mode,replace)
        n=n+1
        local w=picker.rows[n] or newRow()
        picker.rows[n]=w
        w.itemID=id;w.mode=mode;w.label=label;w.replace=replace
        w:SetScript("OnClick",function()
            if InCombatLockdown() then return end
            closePicker()
            if current()~=list or not b.entry or b.entry.key~=e.key or b.entry.id~=e.id
                or b.entry.weapon~=e.weapon or b.entry.enchant~=e.enchant or b.entry.scene~=e.scene
                or b.entry.reason~=e.reason or b.entry.actual~=e.actual then return end
            permit=nil
            if fn then fn() end
            P.Refresh()
        end)
        w:Show()
    end
    if e.slot then
        local c=P.Coating(list)
        if e.active and not e.unknown and e.actual~=e.id then
            option(nil,function()
                permit={list=list,slot=e.slot,id=e.id,weapon=e.weapon,enchant=e.enchant,untilTime=GetTime()+8}
            end,nil,nil,true)
        end
        if P.Hunter() then
            for _,mode in ipairs({"ranged","weave"}) do
                option(P.modeLabels[mode],function() c.mode=mode end,nil,mode)
            end
        end
    end
    for _,id in ipairs(e.options) do
        option(nil,function()
            if e.ammo then
                P.PickAmmo(e,id)
            elseif e.slot then
                local c=P.Coating(list)
                if c.mode~="custom" then
                    for slot=16,17 do c[slot]=P.HandChoices(list,slot) or 0 end
                end
                c.mode="custom";c[e.slot]=id
            else
                list.preferred=list.preferred or {};list.preferred[e.key]=id
            end
        end,id)
    end
    for i=n+1,#picker.rows do picker.rows[i]:Hide() end
    picker.used=n
    refreshPicker();picker:Show()
end
local function bind(b,e)
    local id=e and e.id
    if b.bound==id and b.slot==(e and e.slot) and b.isAmmo==(e and e.ammo) then return end
    b:SetAttribute("type1",nil)
    b.bound=id;b.slot=e and e.slot
    b.isAmmo=e and e.ammo
    b:SetAttribute("macrotext1",b.isAmmo and ("/equip item:"..id) or nil)
    b:SetAttribute("item",id and not b.isAmmo and "item:"..id or nil)
    b:SetAttribute("target-slot",b.slot)
    if id then b:SetAttribute("type1",b.isAmmo and "macro" or "item") end
end
local function preClick(b,mouse)
    if mouse~="LeftButton" or InCombatLockdown() then return end
    closePicker()
    local previous=b.entry
    bind(b,nil)
    if not previous or P.previewBar then return end
    P.Scan()
    local list=current()
    if not list or list~=b.list then return end
    for _,now in ipairs(P.BarEntries(list,auras())) do
        if now.key==previous.key and now.id==previous.id and now.weapon==previous.weapon
            and now.enchant==previous.enchant and canUse(list,now)
            and (not now.ammo or (now.scene==previous.scene and now.reason==previous.reason
                and now.actual==previous.actual and P.CanEquipAmmo(now))) then
            bind(b,now)
            return
        end
    end
end
local function postClick(b,mouse,down)
    if InCombatLockdown() then return end
    if mouse=="RightButton" then if not down then pick(b) end;return end
    if b.bound and mouse=="LeftButton" then
        if b.entry.key=="food" then P.eatingUntil=GetTime()+11 end
        P.waitForUse=GetTime()+1
        permit=nil;bind(b,nil)
        P.Changed()
    end
end
local function tip(b)
    if picker and picker.owner then return end
    local e=b.entry
    if not e then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if e.ammo then
        GameTooltip:SetText(L("弹药","Ammo").." · "..e.source)
        GameTooltip:AddLine(L("已装备  ","Equipped  ")..(e.unknown and "?" or e.actual and P.Name(e.actual) or L("无","None")))
        GameTooltip:AddLine(L("建议  ","Suggested  ")..P.Name(e.id).."  ×"..(P.bags[e.id] or 0))
        GameTooltip:AddLine(L("左键装备，右键临时选择","Left click to equip, right click to choose temporarily"))
        GameTooltip:Show();return
    end
    GameTooltip:SetText((e.slot and P.HandName(e.slot).." · " or "")..P.Name(e.actual or e.id))
    if e.actual and e.actual~=e.id then GameTooltip:AddLine(L("计划使用 ","Selected: ")..P.Name(e.id)) end
    if e.unknown then GameTooltip:AddLine(L("状态未知，暂停使用","Status unknown. Use disabled.")) end
    GameTooltip:AddLine(L("左键使用，右键选择","Left click to use, right click to choose"))
    GameTooltip:Show()
end
local function makeButton(i)
    local b=CreateFrame("Button",nil,bar,"SecureActionButtonTemplate")
    buttons[i]=b
    b:SetSize(42,42);b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown",false)
    b:SetScript("PreClick",preClick);b:SetScript("PostClick",postClick)
    b:SetScript("OnEnter",tip)
    local function leave(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
    b:SetScript("OnLeave",leave);b:SetScript("OnHide",leave)
    b.edge=b:CreateTexture(nil,"BACKGROUND");b.edge:SetAllPoints()
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",2,-2);b.icon:SetSize(38,38)
    b.icon:SetTexCoord(.08,.92,.08,.92)
    b.strip=patch(b,"ARTWORK",.018,.025,.038,.94)
    b.strip:SetDrawLayer("ARTWORK",2)
    b.strip:SetPoint("BOTTOM",0,2);b.strip:SetSize(38,15)
    b.badge=patch(b,"ARTWORK",.018,.025,.038,.92)
    b.badge:SetDrawLayer("ARTWORK",2);b.badge:SetHeight(14);b.badge:SetPoint("TOPRIGHT",-2,-2)
    b.handBack=patch(b,"ARTWORK",.018,.025,.038,.92)
    b.handBack:SetDrawLayer("ARTWORK",2);b.handBack:SetSize(18,14);b.handBack:SetPoint("TOPLEFT",2,-2)
    b.timer=ink(b,"BOTTOM",0,2)
    b.count=ink(b,"TOPRIGHT",-4,-2)
    b.hand=ink(b,"TOPLEFT",3,-3)
    b.hand:SetTextColor(.65,1,.91)
    local hover=patch(b,"HIGHLIGHT",1,1,1,.1);hover:SetAllPoints()
    return b
end
local function create()
    root=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
    root:SetAllPoints(UIParent)
    RegisterStateDriver(root,"visibility","[combat] hide; show")
    bar=CreateFrame("Frame",nil,root)
    bar:SetMovable(true);bar:SetClampedToScreen(true);bar:SetFrameStrata("HIGH")
    bar:EnableMouse(true)
end
local function drag(b)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function()
        if P.previewBar and not InCombatLockdown() then bar.moving=true;bar:StartMoving() end
    end)
    b:SetScript("OnDragStop",function()
        if not bar.moving or InCombatLockdown() then return end
        bar:StopMovingOrSizing();bar.moving=nil
        local s=P.BarSettings()
        local x,y=bar:GetCenter()
        local cx,cy=UIParent:GetCenter()
        s.x,s.y=x*bar:GetScale()-cx,y*bar:GetScale()-cy
    end)
end
local function paint(b,list,e,s)
    if b.entry and (b.entry.id~=e.id or b.entry.key~=e.key or b.list~=list or b.entry.weapon~=e.weapon or b.entry.enchant~=e.enchant or b.entry.scene~=e.scene
        or b.entry.reason~=e.reason or b.entry.actual~=e.actual) then
        closePicker()
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    b.entry=e;b.list=list
    local count=P.bags[e.id] or 0
    local left=e.expires and math.max(0,math.ceil(e.expires-GetTime()))
    local urgent=left and left<=(s.warn or 300)
    local empty=count==0 and (not e.active or e.ammo)
    local icon=e.icon or C_Item.GetItemIconByID(e.actual or e.id)
    b.icon:SetTexture(icon or 134400)
    b.icon:SetDesaturated(empty or e.unknown or false)
    local caption=""
    if e.unknown then caption="?"
    elseif e.ammo then
        if empty then caption=L("缺货","Out")
        elseif e.active then caption=L("已装","On")
        elseif not P.CanEquipAmmo(e) then caption="?"
        else caption=e.source end
    elseif e.eating then caption=L("进食","Eating")
    elseif armed(list,e) then caption=L("更换","Swap")
    elseif left then caption=left>=3600 and string.format("%dh%02d",math.floor(left/3600),math.floor(left/60)%60)
        or string.format("%d:%02d",math.floor(left/60),left%60)
    elseif e.active then caption=L("生效","On")
    elseif not empty then caption="+" end
    local replacing=armed(list,e)
    local stock=tostring(P.bags[replacing and e.id or e.actual or e.id] or 0)
    if e.ammo and not e.actual then stock=e.unknown and "?" or "0" end
    local hand=e.slot and (e.slot==16 and L("主","MH") or L("副","OH")) or ""
    typeset(b.timer,caption,caption=="+" and 16 or 14,36,caption:match("^[%dh:]+$")~=nil)
    b.strip:SetShown(caption~="")
    b.timer:SetTextColor(1,urgent and .78 or 1,urgent and .22 or 1)
    typeset(b.hand,hand,11,16)
    typeset(b.count,stock,12,e.slot and 16 or 34,true)
    local badgeWidth=math.ceil(math.min(b.count.limit,b.count:GetStringWidth()))+4
    b.badge:SetWidth(badgeWidth)
    b.handBack:SetShown(e.slot~=nil)
    b.count:SetTextColor(1,stock=="0" and .62 or 1,stock=="0" and .48 or 1)
    if e.ammo and not e.unknown and (empty or e.low==2) then b.edge:SetColorTexture(1,.25,.2)
    elseif e.ammo and not e.unknown and e.low==1 then b.edge:SetColorTexture(1,.72,.14)
    elseif e.unknown or empty then b.edge:SetColorTexture(.32,.34,.36)
    elseif urgent or not e.active or (e.actual and e.actual~=e.id) then b.edge:SetColorTexture(1,.72,.14)
    else b.edge:SetColorTexture(.25,.76,.62) end
    bind(b,nil) -- Arm only after a fresh, out-of-combat PreClick check.
    b:Show()
end
local function update()
    if not RegisterStateDriver or InCombatLockdown() then return end
    local list=current()
    if not list then
        if bar then bar:Hide();closePicker() end
        permit=nil;return
    end
    if not bar then create();drag(bar) end
    if permit and (permit.untilTime<=GetTime() or permit.list~=list) then permit=nil end
    if P.previewBar then closePicker() end
    if bar.moving then return end
    local s=P.BarSettings()
    local entries=P.BarEntries(list,auras())
    if P.previewBar and #entries==0 then entries={{id=13511,key="preview"}} end
    if permit then
        local stillValid=false
        for _,e in ipairs(entries) do
            if not e.unknown and armed(list,e) then stillValid=true end
        end
        if not stillValid then permit=nil end
    end
    local n=0
    for _,e in ipairs(entries) do
        if P.previewBar or not s.missing or not e.active or (e.actual and e.actual~=e.id) or (e.ammo and (P.bags[e.id] or 0)==0) then
            n=n+1
            local b=buttons[n]
            if not b then b=makeButton(n);drag(b) end
            b:ClearAllPoints()
            local d=(n-1)%10*46
            local wrap=math.floor((n-1)/10)*46
            b:SetPoint("TOPLEFT",s.vertical and wrap or d,s.vertical and -d or -wrap)
            paint(b,list,e,s)
        end
    end
    for i=n+1,#buttons do
        if buttons[i]:IsShown() then closePicker() end
        buttons[i]:Hide();buttons[i].entry=nil;bind(buttons[i],nil)
    end
    if n==0 then bar:Hide();closePicker();return end
    local w,h=math.min(n,10)*46-4,math.ceil(n/10)*46-4
    bar:SetSize(s.vertical and h or w,s.vertical and w or h)
    local scale=s.scale or 1
    bar:SetScale(scale);bar:ClearAllPoints()
    if s.x==nil and s.y==nil then
        -- Keep the lower left edge stable as the visible item count changes.
        bar:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",UIParent:GetWidth()*.045/scale,UIParent:GetHeight()*.25/scale)
    else
        bar:SetPoint("CENTER",UIParent,"CENTER",(s.x or 0)/scale,(s.y or -240)/scale)
    end
    bar:SetFrameStrata(P.previewBar and "FULLSCREEN_DIALOG" or "HIGH")
    bar:Show()
    if picker and picker.owner then refreshPicker() end
end
function P.UpdateBar() update() end
local watcher=CreateFrame("Frame")
local elapsed=0
watcher:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=.5 then
        elapsed=0
        if bar and bar:IsShown() and not InCombatLockdown() then update() end
    end
end)
watcher:RegisterEvent("UNIT_AURA")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("PLAYER_ALIVE")
watcher:RegisterEvent("PLAYER_UNGHOST")
watcher:RegisterEvent("PLAYER_DEAD")
watcher:SetScript("OnEvent",function(_,event,unit)
    if event=="PLAYER_REGEN_DISABLED" then permit=nil;P.previewBar=nil;return end
    if event=="PLAYER_REGEN_ENABLED" then
        if bar and bar.moving then bar:StopMovingOrSizing();bar.moving=nil end
        closePicker()
    end
    if event=="UNIT_AURA" then
        if unit=="player" then elapsed=.5; if not bar or not bar:IsShown() then update() end end
    else update() end
end)
