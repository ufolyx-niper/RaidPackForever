local _,P=...
local L=P.L
local win,body,scroll,rows,used
local owner,selected,mode,bagsOnly,confirm,undo
local fieldVisible
local query,page,expanded="",1,{}
local function text(parent,x,y,w,h,value,size)
    local f=parent:CreateFontString(nil,"OVERLAY",size or "GameFontHighlight")
    f:SetPoint("TOPLEFT",x,-y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetText(value);return f
end
local function button(parent,x,y,w,h,value,fn,primary)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetPoint("TOPLEFT",x,-y);b:SetSize(w,h)
    b:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1})
    if primary then b:SetBackdropColor(.10,.34,.32,1);b:SetBackdropBorderColor(.28,.64,.56,1)
    else b:SetBackdropColor(.09,.12,.15,1);b:SetBackdropBorderColor(.21,.27,.30,1) end
    b:SetNormalFontObject("GameFontHighlight")
    b:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight","ADD")
    b:SetText(value);b:SetScript("OnClick",fn);return b
end
local function box(parent,x,y,w)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,-y);e:SetSize(w,26);e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end);return e
end
local function bg(parent,r,g,b,a)
    local t=parent:CreateTexture(nil,"BACKGROUND");t:SetAllPoints();t:SetColorTexture(r,g,b,a);return t
end
local function guarded(fn)
    if not fn then return end
    local list=owner
    return function(...)
        if P.Active()==list then return fn(...) end
        P.Refresh()
    end
end
local function hideItemTip(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
local function showItemTip(self)
    local id=self.tipID
    if not id or not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetHyperlink("item:"..id) end
    local note=P.CatalogNote(id)
    if note then GameTooltip:AddLine(note,1,.82,.35,true) end
    GameTooltip:Show()
end
local function line(label,right,fn,icon,colour,section,editable,tipID)
    used=used+1
    local b=rows[used]
    if not b then
        b=CreateFrame("Button",nil,body);b:SetSize(608,29)
        b:SetPoint("TOPLEFT",0,-(used-1)*31)
        bg(b,.10,.14,.17,used%2==0 and .92 or .72)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("LEFT",5,0);b.icon:SetSize(22,22)
        b.label=text(b,34,0,315,29,"")
        b.right=text(b,352,0,240,29,"");b.right:SetJustifyH("RIGHT")
        b:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight","ADD")
        rows[used]=b
    end
    if b.controls and not editable then
        for _,w in pairs(b.controls) do w:Hide() end
        b.bound=nil
    end
    if b.columns then for _,w in ipairs(b.columns) do w:Hide() end end
    b.label:SetWidth(315)
    b.icon:SetTexture(icon);b.label:SetText(label);b.right:SetText(right or "")
    b.label:ClearAllPoints();b.label:SetPoint("TOPLEFT",icon and 34 or 12,0)
    if section then b.label:SetTextColor(.54,.84,.78) else b.label:SetTextColor(.94,.96,.96) end
    b.right:SetTextColor(unpack(colour or {0.76,0.82,0.84}))
    if b.tipID and b.tipID~=tipID then hideItemTip(b) end
    b.tipID=tipID
    b:SetScript("OnEnter",tipID and showItemTip or nil)
    b:SetScript("OnLeave",tipID and hideItemTip or nil)
    b:SetScript("OnHide",tipID and hideItemTip or nil)
    b:EnableMouse(fn~=nil or tipID~=nil)
    b:SetScript("OnClick",guarded(fn));b:Show()
    return b
end
local function itemIcon(id)
    local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not icon and instant then icon=select(5,instant(id)) end
    return icon or (GetItemIcon and GetItemIcon(id)) or 134400
end
local lastPage
local function draw() P.Refresh() end
local function endEdit()
    owner=nil;selected=nil;mode=nil;confirm=nil;undo=nil
end
local function displayName(list,g)
    local fallback=(list.role and P.labels[list.role]) or L("备货","Supplies")
    return (list.name~="" and list.name or fallback).."  ·  "..string.format(L("天赋 %d","Talent group %d"),g)
end
local function buttonSet(b,label,fn)
    if label then b:SetText(label);b:SetScript("OnClick",fn);b:Show() else b:Hide() end
end
local function setField(label,value,apply,numeric,action)
    fieldVisible=true
    win.fieldLabel:SetText(label);win.entry:Show();win.apply:Show()
    win.apply:SetText(action or L("应用","Apply"))
    if win.fieldKey~=label or not win.entry:HasFocus() then win.entry:SetNumeric(numeric or false);win.entry:SetText(tostring(value or "")) end
    win.fieldKey=label;win.entry:SetNumeric(numeric or false)
    local function saveField()
        local v=win.entry:GetText()
        win.entry:ClearFocus();apply(v)
    end
    local submit=guarded(saveField)
    win.entry:SetScript("OnEnterPressed",submit);win.apply:SetScript("OnClick",submit)
end
local function clearField()
    win.fieldLabel:SetText("");win.entry:Hide();win.apply:Hide();win.fieldKey=nil
end
local function detail(list,g,row)
    local n=P.Numbers(row,bagsOnly)
    win.sub:SetText(
        string.format(L("背包 %d / 目标 %d     还缺 %d","In bags %d / Target %d     Short by %d"),n.bags,row.quantity,n.missing))
    local function stored(value,known)
        if known then return tostring(value) end
        if value>0 then return string.format(L("至少 %d","At least %d"),value) end
        return L("暂无记录","No record yet")
    end
    if n.personal then line(P.Label(row),P.Restock(n),nil,nil,nil,true)
    else line(L("建议购买","Suggested purchase"),n.review and L("请先核对邮箱","Check your mailbox") or tostring(n.buy),nil,nil,{1,.81,.48},true) end
    local id=P.IDs(row)[1]
    if P.CatalogNote(id) then line(P.CatalogNote(id),"",nil,nil,nil,true).label:SetWidth(574) end
    if P.exchange[id] then
        line(L("兑换材料","Turn-in materials"),L("背包","Bags"),nil,nil,nil,true)
        for _,mat in ipairs(P.exchange[id]) do
            local atAH=AuctionHouseFrame and AuctionHouseFrame:IsShown()
            line(P.Name(mat),tostring(P.bags[mat] or 0)..(atAH and L("   搜索材料","   Search material") or ""),
                atAH and function() win:Hide();P.SearchMaterial(id,mat) end or nil,itemIcon(mat))
        end
    end
    line(L("银行库存","In bank"),stored(n.bank,n.bankKnown))
    line(L("邮箱库存","In mailbox"),stored(n.mail,n.mailKnown))
    if n.transit>0 then line(L("已买待收","Purchased, awaiting delivery"),tostring(n.transit)) end
    if P.flasks[id] and select(3,P.Active())=="raid" then
        line(L("合计备货","Shared target"),P.Name(id),nil,nil,nil,true)
        for _,other in ipairs(P.flaskIDs) do
            if id~=other then
                local taken=P.Occupied(list,other,row)
                local included=row.mix and row.mix[other]
                local action
                if not taken then action=function()
                    if P.ToggleFlask(list,row,other) then undo=nil;draw();P.Changed() end
                end end
                line(P.Name(other),taken and L("单独备货","Separate target") or
                    ((included and L("已计入","Included") or L("未计入","Excluded")).."   ×"..(P.bags[other] or 0)),action,itemIcon(other))
            end
        end
    elseif #P.IDs(row)>1 then
        line(L("可用替代品","Allowed alternatives"),"",nil,nil,nil,true)
        for _,id in ipairs(P.IDs(row)) do
            line(P.Name(id),string.format(L("%s   背包 %d","%s   In bags: %d"),row.disabled[id] and L("未计入","Excluded") or L("已计入","Included"),P.bags[id] or 0),
                function()
                    if not row.disabled[id] then
                        local other=false
                        for _,k in ipairs(P.IDs(row)) do if k~=id and not row.disabled[k] then other=true end end
                        if not other then return P.Say(L("请至少保留一种物品。","Keep at least one item.")) end
                    end
                    list.preset=nil;row.disabled[id]=not row.disabled[id] or nil;draw();P.Changed()
                end,itemIcon(id))
        end
    end
    local _,_,profile=P.Active()
    local limit=P.AlertLimit(row,profile)
    local function policy(value)
        if not row.automatic and not row.ammo then list.preset=nil end
        row.travelLimit=value
        if row.byScene then P.RememberAmmo(list,row) end
        draw();P.Changed()
    end
    local name=limit<0 and L("关闭","Off") or limit==0 and L("用完时标红","At zero") or L("余量低时高亮","Low stock")
    line(L("余量高亮","Low-stock highlight"),name.."  ›",function()
        if limit<0 then policy(0)
        elseif limit==0 and row.quantity>1 then policy(math.min(5,row.quantity-1))
        else policy(-1) end
    end)
    if limit>0 then
        setField(L("高亮数量","Low-stock threshold"),limit,function(value)
            local n=tonumber(value)
            if n and n==math.floor(n) and n>=1 and n<row.quantity then policy(n)
            else win.sub:SetText(string.format(L("请输入 1 至 %d 的整数","Enter a whole number from 1 to %d"),row.quantity-1)) end
        end,true,L("保存","Save"))
    end
    if not n.personal then line(L("购买时扣除银行和邮箱库存","Deduct bank and mail when shopping"),bagsOnly and L("关闭","Off") or L("开启","On"),function() bagsOnly=not bagsOnly;draw() end) end
    if n.review then
        line(L("已核对邮箱和背包","Checked mail and bags"),confirm=="ledger" and L("确认清除","Confirm clear") or L("清除在途记录","Clear purchase record"),function()
            if confirm~="ledger" then confirm="ledger" else
                for _,id in ipairs(P.IDs(row)) do if not row.disabled[id] then P.db.shipments[id]=nil end end
                confirm=nil
            end
            draw()
        end)
    end
end
local function options(list,g,profile)
    local function toggle(label,t,k)
        line(label,t[k] and L("开启","On") or L("关闭","Off"),function() t[k]=not t[k];draw() end)
    end
    line(L("职业物资","Class supplies"),P.ProfileName(profile).."  ›",function()
        mode="supplies";confirm=nil;draw()
    end)
    if profile=="raid" then
        line(L("消耗品栏","Consumable bar"),"›",function() mode="bar";draw() end)
    end
    local s=P.TrackerSettings()
    local function section(zh,en) line(L(zh,en),"",nil,nil,nil,true) end
    section("屏幕缺货清单","On-screen tracker")
    line(L("显示屏幕清单","Show tracker"),s.show~=false and L("开启","On") or L("关闭","Off"),function() s.show=s.show==false;draw() end)
    line(L("锁定位置","Lock position"),s.locked~=false and L("已锁定","Locked") or L("可拖动标题","Drag title to move"),function() s.locked=s.locked==false;draw() end)
    line(L("清单大小","Tracker size"),string.format("%d%%   ›",math.floor((s.scale or 1)*100+.5)),function()
        local scale=s.scale or 1;s.scale=scale>=1.5 and .75 or scale+.25;draw()
    end)
    line(L("预览清单","Preview tracker"),P.IsTrackerPreview() and L("结束预览","End preview") or InCombatLockdown() and L("请在脱战后预览","Out of combat only") or L("显示示例","Show sample"),function()
        P.TrackerPreview(not P.IsTrackerPreview());draw()
    end)
    line(L("恢复清单位置和大小","Reset tracker layout"),"",function() P.ResetTracker();draw() end)
    section("提醒","Reminders")
    toggle(L("角色提醒","Character reminders"),P.db,"enabled")
    line(L("本天赋提醒","Talent group reminders"),P.Muted(g) and L("关闭","Off") or L("开启","On"),function() P.db.muted[g]=not P.Muted(g);draw();P.Changed() end)
    toggle(L("备齐时显示拍卖行入口","Show auction shortcut when stocked"),P.db,"green")
    section("入口与库存来源","Access and inventory")
    line(L("小地图入口","Minimap button"),P.db.hideMini and L("关闭","Off") or L("开启","On"),function()
        P.db.hideMini=not P.db.hideMini;P.UpdateMini();draw()
    end)
    line("Syndicator",Syndicator and L("已加载","Loaded") or L("可选 · 银行与邮箱库存","Optional · bank and mail"))
    line(L("恢复当前清单推荐","Restore recommendations"),"",function() mode="roles";confirm=nil;draw() end)
end
local function changed()
    P.CancelSearch()
    P.Changed()
    draw()
end
local function homeRow(list,row)
    local n=P.Numbers(row,bagsOnly)
    local function current()
        if P.Active()~=list then return false end
        for _,r in ipairs(list.rows) do if r==row then return true end end
        return false
    end
    local id=P.IDs(row)[1]
    local b=line(P.Label(row),"",function() selected=row.key;draw() end,itemIcon(id),nil,nil,true,id)
    if not b.controls then
        local c={}
        b.controls=c
        c.bags=text(b,180,0,38,29,"")
        c.minus=button(b,225,2,25,25,"−")
        c.entry=box(b,258,2,46);c.entry:SetNumeric(true);c.entry:SetMaxLetters(5)
        c.plus=button(b,308,2,25,25,"+")
        c.apply=button(b,337,2,32,25,"✓")
        c.slots=text(b,377,0,37,29,"")
        c.need=text(b,414,0,130,29,"")
        c.remove=button(b,545,2,59,25,L("移除","Remove"))
    end
    local c=b.controls
    c.remove:SetText(row.byScene and L("停整组","All off") or L("移除","Remove"))
    b.label:SetWidth(140)
    for _,w in pairs(c) do w:Show() end
    if b.bound~=row then c.entry:ClearFocus() end
    b.bound=row
    if not c.entry:HasFocus() then c.entry:SetText(tostring(row.quantity)) end
    c.bags:SetText(tostring(n.bags));c.slots:SetText(tostring(P.PackSlots(row) or "?"))
    c.need:SetText(P.Restock(n))
    local function save(value)
        if not current() then return end
        if not P.Quantity(row,value) then
            c.entry:SetFocus();win.sub:SetText(L("请输入 1 至 9999 的整数。","Enter a whole number from 1 to 9999."));return
        end
        if not row.automatic and not row.ammo then list.preset=nil end
        if row.byScene then P.RememberAmmo(list,row) end
        c.entry:ClearFocus();c.entry:SetText(tostring(row.quantity));undo=nil;changed()
    end
    c.minus:SetScript("OnClick",function() save(math.max(1,row.quantity-1)) end)
    c.plus:SetScript("OnClick",function() save(math.min(9999,row.quantity+1)) end)
    c.entry:SetScript("OnEnterPressed",function() save(c.entry:GetText()) end)
    c.entry:SetScript("OnEscapePressed",function() c.entry:SetText(tostring(row.quantity));c.entry:ClearFocus() end)
    c.apply:SetScript("OnClick",function() save(c.entry:GetText()) end)
    c.remove:SetScript("OnClick",function()
        if not current() then return end
        for i,r in ipairs(list.rows) do
            if r==row then
                if not row.automatic and not row.ammo then list.preset=nil end
                P.RememberSupply(list,row)
                table.remove(list.rows,i)
                if row.ammo then
                    P.RememberAmmo(list,row);list.ammo.off=true;P.ResetScene()
                else
                    list.omit=list.omit or {};list.omit[row.key]=true
                end
                undo={list=list,row=row,index=i}
                break
            end
        end
        changed()
    end)
end

local function navigate(nextMode) mode=nextMode;selected=nil;confirm=nil;draw() end
local function home() navigate(nil) end
local function supplyPage(list,profile,top)
    local s=P.SupplySettings(list)
    win.heading:SetText(P.ProfileName(profile).." · "..L("职业物资","Class supplies"))
    win.sub:SetText(L("在清单中修改数量，点击物品名称可设置余量高亮。","Set quantity and low-stock highlight on the list"))
    top(3,L("返回清单","Back to list"),home)
    top(4,L("设置","Settings"),function() navigate("settings") end)
    local function refresh()
        undo=nil;confirm=nil;P.materialsDirty=true;changed()
    end
    if profile=="raid" then
        line(L("入本提醒","Raid entry reminder"),s.silent and L("关闭","Off") or L("开启","On"),function()
            s.silent=not s.silent;refresh()
        end)
    end
    if list.ammo then
        local a=list.ammo
        line(L("猎人弹药","Hunter ammo"),P.ProfileName(profile),nil,nil,nil,true)
        line(L("弹药提醒","Ammo reminders"),a.off and L("关闭","Off") or L("开启","On"),function()
            a.off=not a.off;P.ResetScene();undo=nil;P.CancelSearch();draw();P.Changed()
        end)
        if profile=="raid" then
            line(L("按场景换弹提醒","Ammo by activity"),a.scene and L("开启","On") or L("关闭","Off"),function()
                a.scene=not a.scene
                if a.scene then a.off=false end
                P.ResetScene();P.recheckSupplies=true;refresh()
            end)
            if a.scene then P.SceneSettings(list,line,refresh,itemIcon) end
        end
        for _,kind in ipairs(profile=="raid" and a.scene and {} or {"arrow","bullet"}) do
            local id=P.AmmoID(list,profile,kind)
            line(kind=="arrow" and L("箭","Arrows") or L("子弹","Bullets"),P.Name(id).."  ›",function()
                mode=kind;draw()
            end,itemIcon(id))
        end
    end
    local entries=P.Supplies(list,profile)
    local automatic=false
    for _,entry in ipairs(entries) do if not entry.optional then automatic=true end end
    if automatic then
        line(L("使用职业推荐","Use class recommendations"),list.autoMaterials and L("开启","On") or L("关闭","Off"),function()
            list.autoMaterials=not list.autoMaterials;refresh()
        end)
    end
    for _,entry in ipairs(entries) do
        local id=entry.id
        local row=P.SupplyRow(list,id)
        local label=P.Name(id)
        if P.Hunter() then label=L("宠物食物","Pet food").." · "..label end
        local manual=row and not row.automatic
        local status=manual and L("手动添加","Added manually") or entry.status or
            (row and L("开启","On").." · "..row.quantity or L("关闭","Off"))
        local click
        if not manual and not entry.status and (entry.optional or list.autoMaterials) then
            click=function()
                P.ToggleSupply(list,id,not row,entry.optional);refresh()
            end
        end
        line(label,status,click,itemIcon(id))
    end
    if P.Hunter() then
        setField(L("食物 ID 或链接","Food item ID or link"),s.food or 8952,function(v)
            if P.SetPetFood(list,v) then refresh()
            else P.Say(L("请输入食物或饮料类物品。","Not a food item")) end
        end,false,L("保存","Save"))
    end
    line(L("恢复职业推荐","Restore class recommendations"),confirm=="supplies" and L("确认恢复","Confirm replacement") or "›",function()
        if confirm~="supplies" then confirm="supplies";draw();return end
        P.ResetSupplies(list,profile);refresh()
    end)
    if confirm=="supplies" then
        win.sub:SetText(L("再次点击恢复职业推荐，保留手动物品和弹药设置。","Restore class supplies? Other items stay."))
    end
end
local function templatePage(list,g,profile,top)
    top(3,L("返回清单","Back to list"),home)
    local function choice(key,label,role,source)
        local preview=source and P.Copy(source) or {}
        if source and preview.ammo then preview.ammo.learned=nil end
        if not source then P.ApplyPreset(preview,role,profile) end
        P.SyncSupplies(preview,profile)
        P.SyncAmmo(preview,profile)
        local count=#preview.rows
        line(label,confirm==key and L("确认替换","Confirm replacement") or string.format(L("%d 项","%d items"),count),function()
            if confirm~=key then confirm=key;draw();return end
            if source then P.CopyRows(list,source) else P.ApplyPreset(list,role,profile) end
            list.pending=nil;undo=nil;P.CancelSearch();home();P.Changed()
        end)
        if confirm==key then
            for _,r in ipairs(preview.rows) do line("    "..P.Label(r),tostring(r.quantity)) end
        end
    end
    if mode=="roles" and profile=="daily" then
        choice("daily",L("日常推荐","Daily supplies"),list.role)
    elseif mode=="roles" then
        for _,role in ipairs(P.Roles()) do choice(role,P.labels[role],role) end
    else
        for slot=1,10 do
            local source=P.Store(profile)[slot]
            if slot~=g and source then choice(slot,displayName(source,slot),nil,source) end
        end
        if used==0 then line(L("尚无其他天赋清单","No other talent group lists yet")) end
    end
end
local function catalogPage(list,g,profile,top)
    win.heading:SetText(profile=="daily" and L("添加到日常","Add to Daily") or L("添加到团本","Add to Raid"))
    top(3,L("返回清单","Back to list"),home)
    local function search(v)
        query=v:match("^%s*(.-)%s*$")
        page=1
        P.Refresh(true)
    end
    top(4,L("清空搜索","Clear search"),function() win.entry:ClearFocus();search("") end)
    setField(L("名称、ID 或链接","Name, ID or link"),query,search,false,L("搜索","Search"))
    local occupied={}
    for _,r in ipairs(list.rows) do for _,id in ipairs(P.IDs(r)) do occupied[id]=true end end
    local sections=P.CatalogResults(list,profile,query)
    local entries=sections.results or {}
    if query=="" then
        for _,group in ipairs(P.sections) do
            local key,label=unpack(group)
            if sections[key] then
                entries[#entries+1]={header=label,key=key}
                if expanded[key] then
                    for _,entry in ipairs(sections[key]) do entries[#entries+1]=entry end
                end
            end
        end
    end
    local pages=math.max(1,math.ceil(#entries/24))
    page=math.min(page,pages)
    if page>1 then line(L("上一页","Previous page"),page.." / "..pages,function() page=page-1;P.Refresh(true) end) end
    for i=(page-1)*24+1,math.min(#entries,page*24) do
        local entry=entries[i]
        if entry.header then
            local key=entry.key
            line(entry.header,expanded[key] and "−" or "+",function()
                expanded[key]=not expanded[key];draw()
            end,nil,nil,true)
        else
            local candidate,id=entry.row,entry.id
            local exists=false
            for _,member in ipairs(P.IDs(candidate)) do if occupied[member] then exists=true end end
            local label=P.Label(candidate)
            if #P.IDs(candidate)>1 and query~="" then label=P.Name(id).." · "..label end
            local function add()
                if not P.Add(list,candidate.key) then draw();return end
                list.preset=nil
                list.rows[#list.rows].quantity=candidate.quantity
                local name=C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
                if name then P.RememberName(id,name)
                else P.pendingNames=P.pendingNames or {};P.pendingNames[id]=true end
                undo=nil
                changed()
            end
            line(label,exists and L("已在清单","Already on this list") or L("添加","Add"),
                not exists and add or nil,itemIcon(id),nil,nil,nil,id)
        end
    end
    if page<pages then line(L("下一页","Next page"),page.." / "..pages,function() page=page+1;P.Refresh(true) end) end
    if used==0 then line(L("没有匹配项，可输入物品链接或 ID","No match. Enter an item link or ID.")) end
end

local function checklistPage(list,g,profile,top)
    top(3,profile=="daily" and L("添加到日常","Add to Daily") or L("添加到团本","Add to Raid"),function() query,page,expanded="",1,{basic=true,extra=true};navigate("catalog") end)
    top(4,L("设置","Settings"),function() navigate("settings") end)
    local total=0
    for _,r in ipairs(list.rows) do
        local slots=P.PackSlots(r)
        if not slots then total=nil;break end
        total=total+slots
    end
    win.sub:SetText(displayName(list,g).."    "..(total and string.format(L("预计占 %d 格","Uses %d bag slots"),total) or L("占格待确认","Bag slots: unknown")))
    if not list.role and profile=="raid" then
        line(L("选择团本职责","Choose your role"),"›",function() navigate("roles") end)
    end
    local header=line(L("物品","Item"),"")
    if not header.columns then
        header.columns={}
        for _,col in ipairs({{180,45,L("背包","Bags")},{230,138,L("准备带","Target quantity")},{374,40,L("格数","Slots")},{416,115,L("补货","Restock")}}) do
            header.columns[#header.columns+1]=text(header,col[1],0,col[2],29,col[3])
        end
    end
    for _,w in ipairs(header.columns) do w:Show() end
    for _,r in ipairs(list.rows) do homeRow(list,r) end
    if undo and undo.list==list then
        line(P.Label(undo.row),L("撤销移除","Undo removal"),function()
            local free=true
            for _,id in ipairs(P.IDs(undo.row)) do if P.Occupied(list,id) then free=false end end
            if free and P.Add(list,undo.row.key) then
                table.remove(list.rows)
                table.insert(list.rows,math.min(undo.index,#list.rows+1),undo.row)
                if undo.row.ammo then list.ammo.off=false else list.omit[undo.row.key]=nil end
            end
            P.materialsDirty=true;undo=nil;changed()
        end)
    end
end

function P.Refresh(resetScroll)
    if mode~="bar" then P.previewBar=nil end
    P.UpdateBar()
    if mode~="settings" and P.IsTrackerPreview() then P.TrackerPreview(false) else P.UpdateTracker() end
    if not win or not win:IsShown() then return end
    local list,g,profile=P.Active()
    if owner~=list then endEdit();owner=list end
    used=0
    local viewKey=table.concat({mode or "list",selected or "",tostring(g),profile or ""},"/")
    if viewKey~=lastPage or resetScroll then scroll:SetVerticalScroll(0);win.entry:ClearFocus();win.fieldKey=nil end
    lastPage=viewKey
    fieldVisible=false
    local function top(i,label,fn)
        buttonSet(win.actions[i],label,fn and function() if P.Active()==list then fn() else draw() end end)
    end
    for i=1,4 do top(i) end
    if not list then
        win.heading:SetText(P.future and L("存档版本较新","Newer saved data") or L("等待读取当前天赋","Waiting for active talent group"))
        win.sub:SetText("")
    else
        local title=P.ProfileName(profile)
        win.heading:SetText(title..L("清单"," checklist"))
        win.sub:SetText(displayName(list,g))
        local row
        for _,r in ipairs(list.rows) do if r.key==selected then row=r end end
        top(1,L("日常","Daily"),function() P.Switch("daily");home() end)
        top(2,L("团本","Raid"),function() P.Switch("raid");home() end)
        for i,key in ipairs({"daily","raid"}) do
            if profile==key then win.actions[i]:SetBackdropColor(.10,.34,.32,1)
            else win.actions[i]:SetBackdropColor(.09,.12,.15,1) end
        end
        if row then
            win.heading:SetText(P.Label(row))
            top(3,L("返回清单","Back to list"),home)
            if not P.SelfPrep(row) and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
                top(4,L("在拍卖行搜索","Search Auction House"),function() local policy=bagsOnly;win:Hide();P.Search(row,policy) end)
            end
            if row.ammo then
                line(L("猎人弹药","Hunter ammo"),P.Name(P.IDs(row)[1]).."  ›",function() navigate(row.byScene and "supplies" or row.ammo) end)
            end
            detail(list,g,row)
        elseif mode=="supplies" then
            supplyPage(list,profile,top)
        elseif mode=="arrow" or mode=="bullet" then
            local kind=mode
            local id=P.AmmoID(list,profile,kind)
            top(3,L("职业物资","Class supplies"),function() navigate("supplies") end)
            win.heading:SetText(title.." · "..(kind=="arrow" and L("箭","Arrows") or L("子弹","Bullets")))
            local fixed=list.ammo[kind]
            local known=false
            for _,choice in ipairs(P.ammoChoices[kind]) do if choice==id then known=true end end
            win.sub:SetText((not fixed and L("自动","Auto") or known and L("已选","Selected") or L("自定义","Custom")).." · "..P.Name(id))
            local function saved()
                P.ResetScene();undo=nil;P.CancelSearch();navigate("supplies");P.Changed()
            end
            for _,choice in ipairs(P.ammoChoices[kind]) do
                local state=fixed==choice and L("已选","Selected") or
                    (not fixed and id==choice and L("自动","Auto") or tostring(choice))
                line(P.Name(choice),state,function()
                    if P.SetAmmo(list,kind,tostring(choice)) then saved() end
                end,itemIcon(choice))
            end
            line(L("恢复默认","Reset to default"),L("自动","Auto").." · "..P.Name(P.AmmoID(nil,profile,kind)),function()
                P.ResetAmmo(list,kind);saved()
            end)
            setField(L("物品 ID 或链接","Item ID or link"),id,function(v)
                if P.SetAmmo(list,kind,v) then saved()
                else P.Say(L("弹药类型不符或数据尚未加载","Wrong ammo for your weapon / Ammo info not loaded yet")) end
            end,false,L("保存","Save"))
        elseif mode=="bar" and profile=="raid" then
            top(3,L("返回设置","Back to settings"),function() navigate("settings") end)
            win.heading:SetText(L("团本消耗品栏","Consumable bar"))
            P.BarOptions(list,line,draw)
        elseif mode=="settings" then
            top(3,L("返回清单","Back to list"),home)
            win.heading:SetText(title..L("清单设置"," checklist settings"))
            options(list,g,profile)
            line(L("复制其他天赋清单","Copy from another talent group"),"",function() navigate("copy") end)
            setField(L("清单名称","List name"),list.name,function(v) list.name=v;draw() end,false,L("保存名称","Save name"))
        elseif mode=="roles" or mode=="copy" then
            templatePage(list,g,profile,top)
        elseif mode=="catalog" then
            catalogPage(list,g,profile,top)
        else
            checklistPage(list,g,profile,top)
        end
    end
    for i=used+1,#rows do rows[i]:Hide();rows[i].bound=nil end
    body:SetHeight(math.max(1,used*31))
    if not fieldVisible then clearField() end
    local field=fieldVisible
    scroll:ClearAllPoints();scroll:SetPoint("TOPLEFT",21,field and -151 or -115)
    local height=math.max(100,math.min(used*31,252))
    scroll:SetHeight(height);win:SetHeight((field and 151 or 115)+height+20)
    for _,entry in ipairs({{win.fieldLabel,22},{win.entry,170},{win.apply,500}}) do
        entry[1]:ClearAllPoints();entry[1]:SetPoint("TOPLEFT",entry[2],-113)
    end
end
function P.ChecklistView()
    return win~=nil and win:IsShown(),bagsOnly
end
function P.Open()
    if P.db and not P.Allowed() then
        P.Say(L("设置 → 插件 → 团本备货 → 允许未满 60 级的角色使用","Settings → AddOns → Raid Prep → Enable below level 60"))
        return
    end
    if not win then
        win=CreateFrame("Frame","RaidPackForeverWindow",UIParent,"BackdropTemplate")
        win:SetSize(672,430);win:SetPoint("CENTER");win:SetFrameStrata("DIALOG");win:SetClampedToScreen(true)
        win:SetMovable(true);win:EnableMouse(true);win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart",win.StartMoving);win:SetScript("OnDragStop",win.StopMovingOrSizing)
        win:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1})
        win:SetBackdropColor(.045,.066,.083,.98);win:SetBackdropBorderColor(.24,.36,.39)
        win.heading=text(win,22,12,450,32,"","GameFontNormalLarge")
        win.sub=text(win,22,45,620,18,"");win.sub:SetTextColor(.55,.79,.78)
        local close=CreateFrame("Button",nil,win,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-5,-5)
        close:SetScript("OnClick",function() win:Hide() end)
        win.actions={}
        for i=1,4 do win.actions[i]=button(win,20+(i-1)*156,75,150,28,"",nil,i==1) end
        scroll=CreateFrame("ScrollFrame",nil,win,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",21,-115);scroll:SetSize(608,252)
        body=CreateFrame("Frame",nil,scroll);body:SetSize(608,1);scroll:SetScrollChild(body)
        rows={};win.fieldLabel=text(win,22,382,140,26,"")
        win.entry=box(win,170,382,310);win.entry:SetMaxLetters(220)
        win.apply=button(win,500,382,115,26,L("应用","Apply"))
        win:SetScript("OnHide",function() P.previewBar=nil;P.UpdateBar();endEdit();bagsOnly=false;P.CancelSearch();P.TrackerPreview(false) end)
        table.insert(UISpecialFrames,"RaidPackForeverWindow")
    end
    win:Show();draw()
end
function P.OpenChecklist()
    mode=nil;selected=nil;confirm=nil;P.TrackerPreview(false)
    P.Open()
end
function P.RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel=CreateFrame("Frame",nil,UIParent)
    text(panel,18,18,430,32,P.title,"GameFontNormalLarge")
    local open=button(panel,18,64,190,30,L("打开备货清单","Open raid checklist"),function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        P.Open()
    end)
    local access=button(panel,18,108,360,30,"")
    local function update()
        access:SetText(L("允许未满 60 级的角色使用","Enable below level 60").." · "..(P.db and P.db.below60 and L("开启","On") or L("关闭","Off")))
        open:SetShown(P.Allowed() or P.future or false)
        access:SetShown(P.db~=nil)
    end
    access:SetScript("OnClick",function()
        P.db.below60=not P.db.below60
        if not P.Allowed() then
            if win then win:Hide() end
            P.CancelSearch();P.manualAmmo=nil
        else P.InstallAH() end
        P.UpdateMini();P.UpdateDock();P.Changed();update()
    end)
    panel:SetScript("OnShow",update)
    P.UpdateAccess=update
    update()
    local category=Settings.RegisterCanvasLayoutCategory(panel,P.title)
    Settings.RegisterAddOnCategory(category)
end
local mini
function P.UpdateMini()
    if P.UpdateAccess then P.UpdateAccess() end
    if not P.db or not Minimap then return end
    if not P.Allowed() then if mini then mini:Hide() end;return end
    if not mini then
        mini=CreateFrame("Button","RaidPackForeverMinimap",Minimap)
        mini:SetSize(28,28);mini:SetPoint("CENTER",Minimap,"CENTER",-57,-49)
        mini:SetFrameLevel(Minimap:GetFrameLevel()+5)
        mini:SetNormalTexture("Interface/Icons/INV_Box_02")
        mini:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square","ADD")
        mini:SetScript("OnClick",P.Open)
        mini:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT");GameTooltip:SetText(P.title);GameTooltip:Show()
        end)
        mini:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    mini:SetShown(not P.db.hideMini)
end

