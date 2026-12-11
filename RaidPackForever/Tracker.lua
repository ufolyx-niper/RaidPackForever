local _, P = ...
local L = P.L
local panel, head, title, switch, lock, footer
local rows = {}
local limit = 5
local width = 418
local dragging, preview

function P.TrackerSettings()
    if not P.db then return end
    if type(P.db.tracker) ~= "table" then P.db.tracker = {} end
    return P.db.tracker
end

local function scaleOf(s)
    return math.max(0.75, math.min(1.5, tonumber(s.scale) or 1))
end
local function place(s)
    local scale = scaleOf(s)
    panel:SetScale(scale)
    local x = tonumber(s.x) or 24
    local y = tonumber(s.y) or 210
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / scale, -y / scale)
end
local function finishDrag()
    if not dragging then return end
    dragging = false
    panel:StopMovingOrSizing()
    local s = P.TrackerSettings()
    local left, top = panel:GetLeft(), panel:GetTop()
    if left and top and s then
        s.x = left * scaleOf(s) - UIParent:GetLeft()
        s.y = UIParent:GetTop() - top * scaleOf(s)
        place(s)
    end
end

local function label(parent, x, y, w, h, font, align)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint("TOPLEFT", x, -y)
    t:SetSize(w, h)
    t:SetJustifyH(align or "LEFT")
    t:SetWordWrap(false)
    return t
end
local function build()
    panel = CreateFrame("Frame", "RaidPackForeverTracker", UIParent, "BackdropTemplate")
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:SetFrameStrata("LOW")
    panel:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8", edgeFile="Interface/Buttons/WHITE8X8", edgeSize=1})
    panel:SetBackdropColor(.035,.055,.068,.94)
    panel:SetBackdropBorderColor(.21,.39,.41,.95)
    head = CreateFrame("Button", nil, panel)
    head:SetPoint("TOPLEFT", 0, 0)
    head:SetSize(width - 64,32)
    title = label(head,10,0,width-78,32,"GameFontNormal")
    title:SetTextColor(.66,.93,.87)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function()
        if not InCombatLockdown() and P.db.tracker.locked == false then dragging=true;panel:StartMoving() end
    end)
    head:SetScript("OnDragStop", finishDrag)
    head:SetScript("OnClick", function() if P.db.tracker.locked ~= false then P.OpenChecklist() end end)
    switch=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    switch:SetPoint("TOPRIGHT",-69,-3)
    switch:SetSize(112,26)
    switch:SetScript("OnClick",function()
        local list,profile
    if not preview then local current,_,mode=P.Active();list,profile=current,mode end
        if list and not preview and not InCombatLockdown() then
            P.Switch(profile=="raid" and "daily" or "raid")
        end
    end)
    lock = CreateFrame("Button", nil, panel)
    lock:SetPoint("TOPRIGHT",-5,-2)
    lock:SetSize(62,28)
    lock:SetNormalFontObject("GameFontHighlightSmall")
    lock:SetScript("OnClick", function()
        finishDrag()
        local s=P.TrackerSettings()
        s.locked = s.locked == false
        P.Refresh()
    end)
    local columns=label(panel,137,32,width-149,17,"GameFontHighlightSmall","RIGHT")
    columns:SetText(L("背包 / 目标       补货","In bags / Target       Restock"))
    columns:SetTextColor(.63,.72,.73)
    panel.columns=columns
    for i=1,limit do
        local row=CreateFrame("Frame", nil, panel)
        row:SetPoint("TOPLEFT",8,-(52+(i-1)*24))
        row:SetSize(width-16,23)
        local icon=row:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("LEFT",1,0);icon:SetSize(18,18)
        row.icon=icon
        row.name=label(row,25,0,187,23,"GameFontHighlight")
        row.qty=label(row,216,0,61,23,"GameFontHighlight","RIGHT")
        row.need=label(row,278,0,width-297,23,"GameFontHighlight","RIGHT")
        row.need:SetTextColor(1,.77,.41)
        row.snooze=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
        row.snooze:SetPoint("TOPRIGHT",-1,0)
        row.snooze:SetSize(115,23)
        row.snooze:SetText(L("稍后提醒","Snooze 10 min"))
        row.snooze:SetScript("OnClick",function()
            if row.item and not preview then P.Snooze(row.item) end
        end)
        row:EnableMouse(false)
        rows[i]=row
    end
    footer=CreateFrame("Button",nil,panel)
    footer:SetPoint("BOTTOMLEFT",6,2)
    footer:SetSize(width-12,20)
    footer:SetNormalFontObject("GameFontHighlightSmall")
    footer:SetScript("OnClick",function() P.OpenChecklist() end)
end

function P.UpdateTracker()
    if not P.trackerReady then return end
    local s=P.TrackerSettings()
    local combat=P.trackerCombat or InCombatLockdown()
    if combat then preview=false end
    local list,profile
    if not preview then local current,_,mode=P.Active();list,profile=current,mode end
    local live=s and list and s.show~=false and P.db.enabled and not P.Muted()
    local function hide()
        finishDrag()
        if panel then panel:Hide() end
    end
    if not s or combat or (not preview and not live) then hide();return end
    local entries,total={},0
    local checklistOpen,bagsOnly=P.ChecklistView()
    local packing=checklistOpen or P.SupplyOpen() or preview
    local showCounts=P.bagsReady or (packing and P.hasBagSnapshot)
    local complete=true
    local now=time()
    local items=preview and {P.NewRow("wisdom"),P.NewRow("mana")} or list.rows
    for i,item in ipairs(items) do
        local n
        if preview then n={bags=i-1,missing=item.quantity-i+1,purchased=0,bank=0,mail=0}
        elseif packing then n=P.Numbers(item,checklistOpen and bagsOnly)
        else
            local count=P.BagCount(item)
            n={bags=count,missing=math.max(0,item.quantity-count)}
        end
        if n.missing>0 then complete=false end
        local level=P.AlertLevel(item,profile,n.bags)
        local low=level>0 and not P.IsSnoozed(item,level,now)
        if (preview or showCounts) and ((packing and n.missing>0) or (not packing and low)) then
            total=total+1
            if total<=limit then
                local iconID
                for _,id in ipairs(P.IDs(item)) do if not item.disabled[id] then iconID=id;break end end
                entries[total]={item=item,id=iconID,n=n}
            end
        end
    end
    if not panel then build() end
    local w=total>0 and width or 328
    panel:SetSize(w,total>0 and 76+#entries*24 or 32)
    if not dragging then place(s) end
    head:SetSize(w-186,32)
    title:SetSize(w-198,32)
    panel.columns:SetShown(total>0)
    panel.columns:SetText(packing and L("背包 / 目标       补货","In bags / Target       Restock") or L("随身余量       提醒","Remaining       Reminder"))
    footer:SetShown(total>0)
    switch:SetShown(not preview and list~=nil)
    switch:SetText(profile=="raid" and L("切到日常","Switch to Daily") or L("切到团本","Switch to Raid"))
    local status
    if preview then status=L("屏幕清单预览","Tracker preview")
    elseif not P.bagsReady then status=L("读取背包中","Checking bags")
    elseif #items==0 then status=L("清单为空","Empty")
    elseif complete then status=L("已备齐","Stocked")
    elseif total>0 then status=string.format(packing and L("待备 %d 项","%d to pack") or L("%d 项余量低","%d low"),total)
    end
    title:SetTextColor(.66,(complete and P.db.green) and .98 or .90,.87)
    title:SetText(preview and status or P.ProfileName(profile)..(status and ("  ·  "..status) or ""))
    lock:SetText(s.locked==false and L("锁定","Lock") or L("解锁","Unlock"))
    for i,row in ipairs(rows) do
        local e=entries[i]
        row:SetShown(e~=nil)
        if e then
            row.icon:SetTexture(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id) or 134400)
            row.name:SetText(P.Label(e.item))
            row.item=e.item
            row.qty:SetText(packing and (e.n.bags.." / "..e.item.quantity) or tostring(e.n.bags))
            row.need:SetShown(packing)
            row.snooze:SetShown(not packing)
            if packing then row.need:SetText(P.Restock(e.n)) end
        end
    end
    local more=total-limit
    footer:SetText(more>0 and string.format(L("另有 %d 项  ·  查看完整清单","+%d more  ·  Open list"),more)
        or s.locked==false and L("拖动标题可移动清单","Drag the title to move") or L("查看完整清单","Open checklist"))
    panel:Show()
end
function P.TrackerPreview(on)
    preview=on and not InCombatLockdown()
    P.UpdateTracker()
end
function P.IsTrackerPreview() return preview end
function P.ResetTracker()
    finishDrag()
    local s=P.TrackerSettings()
    s.scale,s.x,s.y=nil,nil,nil
    P.UpdateTracker()
end
