local _,P=...
local L=P.L
local win,body,scroll,rows,used
local draft,editing,selected,mode,expanded,bagsOnly,confirm
local query=""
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
local function line(label,right,fn,icon,colour,section)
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
    b.icon:SetTexture(icon);b.label:SetText(label);b.right:SetText(right or "")
    b.label:ClearAllPoints();b.label:SetPoint("TOPLEFT",icon and 34 or 12,0)
    if section then b.label:SetTextColor(.54,.84,.78) else b.label:SetTextColor(.94,.96,.96) end
    b.right:SetTextColor(unpack(colour or {0.76,0.82,0.84}))
    b:EnableMouse(fn~=nil)
    b:SetScript("OnClick",fn);b:Show()
end
local function itemIcon(id)
    return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or 134400
end
local lastPage
local function draw() P.Refresh() end
local function enterEdit(list,g)
    draft=P.Copy(list);editing=g;mode="edit";confirm=nil
end
local function endEdit()
    draft=nil;editing=nil;selected=nil;mode=nil;confirm=nil
end
local function addRow(key)
    if not P.NewRow(key) then P.Say(L("请输入有效的物品 ID。","Enter a valid item ID."));return end
    if not P.Add(draft,key) then P.Say(L("清单已有此物品。","This item is already on the list."));return end
    mode="edit";selected=key;draw()
end
local function displayName(list,g)
    local fallback=(list.role and P.labels[list.role]) or L("选择推荐","Choose recommendations")
    return (list.name~="" and list.name or fallback).."  ·  "..string.format(L("天赋 %d","Talent group %d"),g)
end
local function qtyLabel(n,total)
    return n.." / "..total
end
local function buttonSet(b,label,fn)
    if label then b:SetText(label);b:SetScript("OnClick",fn);b:Show() else b:Hide() end
end
local function setField(label,value,apply,numeric,action)
    win.fieldLabel:SetText(label);win.entry:Show();win.apply:Show()
    win.apply:SetText(action or L("应用","Apply"))
    if win.fieldKey~=label or not win.entry:HasFocus() then win.entry:SetText(tostring(value or "")) end
    win.fieldKey=label;win.entry:SetNumeric(numeric or false)
    local function saveField()
        local v=win.entry:GetText()
        win.entry:ClearFocus();apply(v)
    end
    win.entry:SetScript("OnEnterPressed",saveField);win.apply:SetScript("OnClick",saveField)
end
local function clearField()
    win.fieldLabel:SetText("");win.entry:Hide();win.apply:Hide();win.fieldKey=nil
end
local function detail(list,g,row)
    local n=P.Numbers(row,bagsOnly)
    win.sub:SetText((draft and L("编辑中  ·  ","Editing draft  ·  ") or "")..
        string.format(L("背包 %d / 目标 %d     还缺 %d","In bags %d / Target %d     Short by %d"),n.bags,row.quantity,n.missing))
    local function stored(value,known)
        if known then return tostring(value) end
        if value>0 then return string.format(L("至少 %d","At least %d"),value) end
        return L("暂无记录","No record yet")
    end
    if not draft then
        line(L("建议购买","Suggested purchase"),n.review and L("请先核对邮箱","Check your mailbox") or tostring(n.buy),nil,nil,{1,.81,.48},true)
        line(L("银行库存","In bank"),stored(n.bank,n.bankKnown))
        line(L("邮箱库存","In mailbox"),stored(n.mail,n.mailKnown))
        if n.transit>0 then line(L("已买待收","Purchased, awaiting delivery"),tostring(n.transit)) end
    end
    line(draft and L("选择可计入的物品","Choose allowed items") or L("背包中的物品","Items in bags"),"",nil,nil,nil,true)
    for _,id in ipairs(P.IDs(row)) do
        line(P.Name(id),string.format("%s   ×%d",row.disabled[id] and L("未计入","Excluded") or L("已计入","Included"),P.bags[id] or 0),
            draft and function()
                if not row.disabled[id] then
                    local other=false
                    for _,k in ipairs(P.IDs(row)) do if k~=id and not row.disabled[k] then other=true end end
                    if not other then return P.Say(L("请至少保留一种物品。","Keep at least one item.")) end
                end
                row.disabled[id]=not row.disabled[id] or nil;draw()
            end or nil,itemIcon(id))
    end
    if draft then
        setField(L("目标数量","Target quantity"),row.quantity,function(v)
            local q=tonumber(v)
            if q and q==math.floor(q) and q>=1 and q<=9999 then row.quantity=q;draw() else P.Say(L("数量范围为 1 至 9999。","Enter a quantity between 1 and 9999.")) end
        end,true)
        line(L("移除此项","Remove item"),"",function()
            for i,entry in ipairs(draft.rows) do if entry==row then table.remove(draft.rows,i);break end end
            selected=nil;draw()
        end)
    else
        clearField()
        line(L("购买时扣除银行和邮箱库存","Deduct bank and mail when shopping"),bagsOnly and L("关闭","Off") or L("开启","On"),function() bagsOnly=not bagsOnly;draw() end)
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
end
local function options(list,g)
    local function toggle(label,t,k)
        line(label,t[k] and L("开启","On") or L("关闭","Off"),function() t[k]=not t[k];draw() end)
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
    toggle(L("本天赋提醒","Talent group reminders"),list,"enabled")
    toggle(L("备齐时提示","Notify when stocked"),P.db,"green")
    toggle(L("提示音","Play sound"),P.db,"sound")
    section("入口与库存来源","Access and inventory")
    line(L("小地图入口","Minimap button"),P.db.hideMini and L("关闭","Off") or L("开启","On"),function()
        P.db.hideMini=not P.db.hideMini;P.UpdateMini();draw()
    end)
    line("Syndicator",Syndicator and L("已加载","Loaded") or L("可选 · 银行与邮箱库存","Optional · bank and mail"))
    line(L("恢复本天赋推荐","Restore recommendations"),"",function() enterEdit(list,g);mode="roles";draw() end)
end
function P.Refresh(resetScroll)
    if mode~="settings" and P.IsTrackerPreview() then P.TrackerPreview(false) else P.UpdateTracker() end
    if not win or not win:IsShown() then return end
    local list,g=P.Active()
    if editing and editing~=g then endEdit() end
    used=0
    for _,b in ipairs(rows) do b:Hide() end
    local page=table.concat({mode or "list",selected or "",tostring(g)},"/")
    if resetScroll or page~=lastPage then scroll:SetVerticalScroll(0) end
    lastPage=page
    local function top(i,label,fn) buttonSet(win.actions[i],label,fn) end
    for i=1,4 do top(i) end
    win.entry:SetNumeric(false)
    if not list then
        clearField()
        win.heading:SetText(P.future and L("存档版本较新","Newer saved data") or L("等待读取当前天赋","Waiting for active talent group"))
        win.sub:SetText("");body:SetHeight(1);return
    end
    local view=draft or list
    win.heading:SetText(displayName(view,g))
    win.sub:SetText(draft and L("编辑草稿","Editing draft") or list.enabled and P.db.enabled and L("提醒已开启","Reminders on") or L("提醒已暂停","Reminders paused"))
    local row
    for _,r in ipairs(view.rows) do if r.key==selected then row=r end end
    if draft then
        top(1,L("保存","Save"),function()
            if win.entry:HasFocus() then win.entry:GetScript("OnEnterPressed")() end
            if P.Commit(editing,draft) then endEdit();draw() end
        end)
        top(2,L("取消","Cancel"),function() endEdit();draw() end)
    else
        top(1,L("编辑清单","Edit list"),function() enterEdit(list,g);draw() end)
        top(2,list.enabled and L("暂停本天赋","Mute spec") or L("启用本天赋","Unmute spec"),function() list.enabled=not list.enabled;draw() end)
    end
    if row then
        if not draft then
            top(2,L("编辑物品","Edit item"),function() enterEdit(list,g);draw() end)
            if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
                top(1,L("在拍卖行搜索","Search Auction House"),function()
                    local policy=bagsOnly;win:Hide();P.Search(row,policy)
                end)
            else
                top(1,L("编辑物品","Edit item"),function() enterEdit(list,g);draw() end);top(2)
            end
        end
        top(3,L("返回清单","Back to list"),function() selected=nil;confirm=nil;draw() end)
        win.heading:SetText(P.Label(row));detail(list,g,row)
    elseif mode=="settings" then
        clearField();options(list,g);win.heading:SetText(L("团本备货设置","Raid supplies settings"));win.sub:SetText(displayName(view,g))
        top(1,L("返回清单","Back to list"),function() mode=nil;P.TrackerPreview(false);draw() end);top(2)
    elseif mode=="roles" then
        clearField()
        top(3,L("返回清单","Back to list"),function() mode="edit";confirm=nil;draw() end)
        for _,role in ipairs(P.roles) do
            line(P.labels[role],confirm==role and L("确认替换草稿","Confirm replacement") or L("推荐清单","Recommended"),function()
                if confirm==role then draft.role=role;draft.rows=P.Recommend(role);confirm=nil;mode="edit" else confirm=role end
                draw()
            end)
        end
    elseif mode=="catalog" then
        win.heading:SetText(L("添加消耗品","Add supplies"));win.sub:SetText(displayName(view,g))
        setField(L("搜索 / ID / 链接","Search / ID / link"),query,function(v)
            local id=tonumber(v:match("item:(%d+)") or v:match("^%s*(%d+)%s*$"))
            if id then addRow("item"..id) else query=v:lower();draw() end
        end,false,L("搜索或添加","Search or add"))
        for _,key in ipairs(P.catalogOrder) do
            local candidate=P.NewRow(key)
            local words={P.Label(candidate)}
            for _,id in ipairs(P.IDs(candidate)) do table.insert(words,P.Name(id)) end
            if table.concat(words," "):lower():find(query,1,true) then
                line(P.Label(candidate),L("添加","Add"),function() addRow(key) end,itemIcon(P.IDs(candidate)[1]))
            end
        end
        top(3,L("返回清单","Back to list"),function() mode="edit";draw() end)
    elseif mode=="copy" then
        clearField()
        local found=false
        for slot=1,10 do
            local source=P.db.slots[slot]
            if slot~=g and source then
                found=true
                line(displayName(source,slot),L("复制到草稿","Copy to draft"),function() P.CopyRows(draft,source);mode="edit";draw() end)
            end
        end
        if not found then line(L("请先激活另一套天赋建立清单。","Activate another talent group to create its list first.")) end
        top(3,L("返回清单","Back to list"),function() mode="edit";draw() end)
    else
        if draft then
            setField(L("清单名称","List name"),draft.name,function(v) draft.name=v;draw() end)
            top(3,L("添加物品","Add item"),function() query="";mode="catalog";draw() end)
            top(4,L("复制其他清单","Copy from spec"),function() mode="copy";draw() end)
            line(L("按职责选择推荐","Choose recommendations"),"",function() mode="roles";draw() end)
        else
            clearField()
            top(3,L("设置","Settings"),function() mode="settings";draw() end)
            local count=0
            for _,r in ipairs(view.rows) do if P.Numbers(r,false).missing>0 then count=count+1 end end
            win.heading:SetText(count>0 and string.format(L("还缺 %d 项消耗品","%d supplies missing"),count) or #view.rows>0 and L("团本消耗品已备齐","Ready for raid") or L("团本备货清单","Raid supplies"))
            win.sub:SetText(displayName(view,g).."    ·    "..(list.enabled and P.db.enabled and L("提醒开启","Reminders on") or L("提醒暂停","Reminders paused")))
        end
        local ready={}
        line(L("物品","Item"),L("背包 / 目标       缺口","In bags / Target       Shortfall"),nil,nil,nil,true)
        local function show(r,n)
            local state=n.missing==0 and L("已齐","Stocked") or string.format(L("缺 %d","Need %d"),n.missing)
            line(P.Label(r),qtyLabel(n.bags,r.quantity).."     "..state,function() selected=r.key;draw() end,
                itemIcon(P.IDs(r)[1]),n.missing==0 and {.49,.86,.63} or {1,.80,.44})
        end
        for _,r in ipairs(view.rows) do
            local n=P.Numbers(r,bagsOnly)
            if n.missing==0 and not draft then table.insert(ready,r) else show(r,n) end
        end
        if #ready>0 then
            line(L("已备齐","Stocked").." ("..#ready..")",expanded and "−" or "+",function() expanded=not expanded;draw() end)
            if expanded then for _,r in ipairs(ready) do show(r,P.Numbers(r,bagsOnly)) end end
        end
        if #view.rows==0 and not draft then
            line(L("选择起始推荐","Choose a starting list"),"",function() enterEdit(list,g);mode="roles";draw() end)
        end
    end
    body:SetHeight(math.max(1,used*31))
    local catalog=mode=="catalog" and not row
    scroll:ClearAllPoints();scroll:SetPoint("TOPLEFT",21,catalog and -151 or -115)
    local height=math.max(100,math.min(used*31,catalog and 215 or 252))
    scroll:SetHeight(height)
    local y=catalog and 113 or 128+height
    win:SetHeight((catalog and 151 or 115)+height+(win.entry:IsShown() and not catalog and 58 or 20))
    for _,entry in ipairs({{win.fieldLabel,22},{win.entry,170},{win.apply,500}}) do
        entry[1]:ClearAllPoints();entry[1]:SetPoint("TOPLEFT",entry[2],-y)
    end
end
function P.Open()
    if not win then
        win=CreateFrame("Frame","RaidPackForeverWindow",UIParent,"BackdropTemplate")
        win:SetSize(672,430);win:SetPoint("CENTER");win:SetFrameStrata("DIALOG");win:SetClampedToScreen(true)
        win:SetMovable(true);win:EnableMouse(true);win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart",win.StartMoving);win:SetScript("OnDragStop",win.StopMovingOrSizing)
        win:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1})
        win:SetBackdropColor(.045,.066,.083,.98);win:SetBackdropBorderColor(.24,.36,.39)
        win.heading=text(win,22,12,450,32,"","GameFontNormalLarge")
        win.sub=text(win,22,45,450,18,"");win.sub:SetTextColor(.55,.79,.78)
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
        win:SetScript("OnHide",function() endEdit();bagsOnly=false;P.CancelSearch();P.TrackerPreview(false) end)
        table.insert(UISpecialFrames,"RaidPackForeverWindow")
    end
    win:Show();draw()
end
function P.OpenChecklist()
    if not draft then mode=nil;selected=nil;confirm=nil;P.TrackerPreview(false) end
    P.Open()
end
function P.RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel=CreateFrame("Frame",nil,UIParent)
    text(panel,18,18,430,32,P.title,"GameFontNormalLarge")
    button(panel,18,64,190,30,L("打开备货清单","Open raid checklist"),function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        P.Open()
    end)
    local category=Settings.RegisterCanvasLayoutCategory(panel,P.title)
    Settings.RegisterAddOnCategory(category)
end
local mini
function P.UpdateMini()
    if not P.db or not Minimap then return end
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

