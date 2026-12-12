local _, P = ...
local L = P.L
local panel, head, title, switch, lock, footer, fold, previous, following
local lastList,lastTotal
local page=1
local rows = {}
local limit = 5
local width = 530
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
    head:SetSize(width - 64,32)
    title = label(head,10,0,width-78,32,"GameFontNormal")
    title:SetTextColor(.66,.93,.87)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function()
        if not InCombatLockdown() and P.db.tracker.locked == false then dragging=true;panel:StartMoving() end
    end)
    head:SetScript("OnDragStop", finishDrag)
    local function toggle()
        if preview then return end
        local settings=P.TrackerSettings()
        settings.expanded=not settings.expanded
        P.UpdateTracker()
    end
    head:SetPoint("TOPLEFT",26,0)
    head:SetScript("OnClick",function() if P.db.tracker.locked~=false then toggle() end end)
    fold=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    fold:SetPoint("TOPLEFT",2,-3);fold:SetSize(25,26)
    fold:SetScript("OnClick",toggle)
    switch=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    switch:SetPoint("TOPRIGHT",-69,-3)
    switch:SetSize(112,26)
    switch:SetScript("OnClick",function()
        if preview then return end
        local list,_,profile=P.Active()
        if list then P.Switch(profile=="raid" and "daily" or "raid") end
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
    local columns=CreateFrame("Frame",nil,panel)
    columns:SetPoint("TOPLEFT",8,-32)
    columns:SetSize(width-16,17)
    local function column(x,w,name)
        local t=label(columns,x,0,w,17,"GameFontHighlightSmall","RIGHT")
        t:SetText(name);t:SetTextColor(.63,.72,.73)
    end
    column(170,107,L("背包 / 目标","In bags / Target"))
    column(282,59,L("缺口","Shortfall"))
    column(346,width-368,L("补货","Restock"))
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
        row.need=label(row,282,0,59,23,"GameFontHighlight","RIGHT")
        row.source=label(row,346,0,width-368,23,"GameFontHighlightSmall","RIGHT")
        row:EnableMouse(false)
        rows[i]=row
    end
    footer=CreateFrame("Button",nil,panel)
    footer:SetPoint("BOTTOMLEFT",50,2)
    footer:SetSize(220,20)
    footer:SetNormalFontObject("GameFontHighlightSmall")
    footer:SetScript("OnClick",function() P.OpenChecklist() end)
    previous=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    previous:SetPoint("BOTTOMLEFT",6,2);previous:SetSize(40,20);previous:SetText("<")
    previous:SetScript("OnClick",function() page=math.max(1,page-1);P.UpdateTracker() end)
    following=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    following:SetPoint("BOTTOMRIGHT",-6,2);following:SetSize(40,20);following:SetText(">")
    following:SetScript("OnClick",function() page=page+1;P.UpdateTracker() end)

end

local function colour(label,level)
    if level==2 then label:SetTextColor(1,.37,.32)
    elseif level==1 then label:SetTextColor(1,.76,.28)
    else label:SetTextColor(.84,.9,.9) end
end

function P.UpdateTracker()
    if not P.trackerReady then return end
    local s=P.TrackerSettings()
    if preview and (not P.Allowed() or InCombatLockdown()) then preview=false end
    local list,slot,profile
    if not preview then list,slot,profile=P.Active() end
    if not s or (not preview and (not list or s.show==false or not P.db.enabled or P.Muted(slot))) then
        finishDrag()
        if panel then panel:Hide() end
        return
    end
    if not panel then build() end
    if list~=lastList then page=1;lastTotal=nil;lastList=list end
    local entries,worst={},nil
    local items=preview and {P.NewRow("wisdom"),P.NewRow("mana")} or list.rows
    local known=preview or P.bagsReady or P.hasBagSnapshot
    if known then
        for i,item in ipairs(items) do
            local have=preview and i-1 or P.BagCount(item)
            if have<item.quantity then
                local e={item=item,have=have,missing=item.quantity-have,level=P.AlertLevel(item,profile,have)}
                entries[#entries+1]=e
                if e.level>0 and (not worst or e.level>worst.level or
                    (e.level==worst.level and e.have<worst.have)) then worst=e end
            end
        end
    end
    local total=#entries
    if not preview and known then
        if lastTotal and lastTotal>0 and total==0 then s.expanded=false end
        lastTotal=total
    end
    local expanded=preview or s.expanded==true
    local pages=math.max(1,math.ceil(total/limit))
    if not expanded then page=1 end
    page=math.min(page,pages)
    local offset=(page-1)*limit
    local shown=expanded and math.min(limit,total-offset) or 0
    local w=(expanded or worst) and width or 362
    panel:SetSize(w,expanded and (shown>0 and 76+shown*24 or 58) or 32)
    if not dragging then place(s) end
    head:SetSize(w-210,32)
    title:SetSize(w-218,32)
    local status
    if not known then status=L("读取背包中","Checking bags")
    elseif #items==0 then status=L("清单为空","Empty")
    elseif total==0 then status=L("已备齐","Stocked")
    else status=string.format(L("缺 %d 项","%d missing"),total) end
    local caption=preview and L("屏幕清单预览","Tracker preview") or P.ProfileName(profile).." · "..status
    if worst then
        caption=caption.."   "..(worst.have==0 and L("已用完","Out") or string.format(L("余 %d","%d left"),worst.have)).." · "..P.Label(worst.item)
    end
    if known and not preview and not P.bagsReady then caption=caption..L("（上次）"," (last scan)") end
    title:SetText(caption)
    colour(title,worst and worst.level or 0)
    fold:SetText(expanded and "−" or "+")
    panel.columns:SetShown(shown>0)
    footer:SetShown(expanded)
    previous:SetShown(expanded and page>1)
    following:SetShown(expanded and page<pages)
    footer:SetText(pages>1 and (page.." / "..pages.."    "..L("查看完整清单","Open checklist")) or L("查看完整清单","Open checklist"))
    switch:SetShown(not preview)
    switch:SetText(profile=="raid" and L("切到日常","Switch to Daily") or L("切到团本","Switch to Raid"))
    lock:SetText(s.locked==false and L("锁定","Lock") or L("解锁","Unlock"))
    local open,bagsOnly=P.ChecklistView()
    for i,row in ipairs(rows) do
        local e=expanded and entries[offset+i]
        row:SetShown(e and true or false)
        if e then
            local item=e.item
            local iconID
            for _,id in ipairs(P.IDs(item)) do if not item.disabled[id] then iconID=id;break end end
            row.item=item
            row.icon:SetTexture(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(iconID) or 134400)
            row.name:SetText(P.Label(item))
            row.qty:SetText(e.have.." / "..item.quantity)
            row.need:SetText(string.format(L("缺 %d","Need %d"),e.missing))
            local source=""
            if not preview then
                local n=P.Numbers(item,open and bagsOnly)
                if n.personal or n.review or n.purchased>0 or n.bank>0 or n.mail>0 then source=P.Restock(n) end
            end
            row.source:SetText(source)
            colour(row.name,e.level);colour(row.qty,e.level)
        end
    end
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
