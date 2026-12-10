local _, P = ...
local L = P.L
local panel, title, lock, footer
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
    local head = CreateFrame("Button", nil, panel)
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
    local list,_,profile=P.Active()
    local live=s and list and s.show~=false and P.db.enabled and not P.Muted() and #list.rows>0
    local function hide()
        finishDrag()
        if panel then panel:Hide() end
    end
    if not s or combat or (not preview and not live) then hide();return end
    local entries,total={},0
    local items=preview and {P.NewRow("wisdom"),P.NewRow("mana")} or list.rows
    for i,item in ipairs(items) do
        local n=P.Numbers(item,false)
        if preview then n={bags=i-1,missing=item.quantity-i+1,purchased=0,bank=0,mail=0} end
        if n.missing>0 then
            total=total+1
            if total<=limit then
                local iconID
                for _,id in ipairs(P.IDs(item)) do if not item.disabled[id] then iconID=id;break end end
                entries[total]={item=item,id=iconID,n=n}
            end
        end
    end
    if total==0 and not P.db.green then hide();return end
    if not panel then build() end
    if not dragging then place(s) end
    panel:SetSize(width,(total>0 and 76 or 57)+#entries*24)
    panel.columns:SetShown(total>0)
    title:SetTextColor(total==0 and .55 or .66,total==0 and .90 or .93,total==0 and .57 or .87)
    title:SetText(preview and L("屏幕清单预览","Tracker preview") or
        (P.ProfileName(profile).."  ·  "..(total==0 and L("已备齐","Stocked") or string.format(L("待备 %d 项","%d to pack"),total))))
    lock:SetText(s.locked==false and L("锁定","Lock") or L("解锁","Unlock"))
    for i,row in ipairs(rows) do
        local e=entries[i]
        row:SetShown(e~=nil)
        if e then
            row.icon:SetTexture(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id) or 134400)
            row.name:SetText(P.Label(e.item))
            row.qty:SetText(e.n.bags.." / "..e.item.quantity)
            row.need:SetText(P.Restock(e.n))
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
