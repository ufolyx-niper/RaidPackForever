local addon,P=...
local L=P.L
local frame=CreateFrame("Frame")
local queued,loading=false,false
local retries=0
local dock
function P.Say(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff87d9c4"..P.title.."|r  "..message)
end
local function summary()
    local list=P.Active()
    if not list or not P.db.enabled or P.Muted() or #list.rows==0 then return end
    local count,buy,review,selfPrep=0,0,false,0
    for _,row in ipairs(list.rows) do
        local n=P.Numbers(row,false)
        local missing=n.missing
        if missing>0 then
            count=count+1
            if n.personal then selfPrep=selfPrep+1
            elseif n.review then review=true
            elseif n.buy>0 then buy=buy+1 end
        end
    end
    return count,buy,review,selfPrep
end
function P.UpdateDock()
    local house=AuctionHouseFrame
    if not house or not house:IsShown() or InCombatLockdown() then if dock then dock:Hide() end;return end
    local count,buy,review,selfPrep=summary()
    if not count or (count==selfPrep and not P.db.green) then
        if dock then dock:Hide() end
        return
    end
    if not dock then
        dock=CreateFrame("Button",nil,house,"UIPanelButtonTemplate")
        dock:SetSize(188,26);dock:SetClampedToScreen(true);dock:SetPoint("TOPRIGHT",house,"BOTTOMRIGHT",-16,0)
        dock:SetScript("OnClick",P.Open)
    end
    local status=L("已备齐","Stocked")
    if review then status=L("请核对邮箱","Check mail")
    elseif buy and buy>0 then status=string.format(L("还需采购 %d 项","Buy %d items"),buy)
    elseif count>selfPrep then status=L("采购已齐，待取","Shopping done · collect")
    elseif selfPrep>0 then status=L("自行准备","Prepare separately").." · "..string.format(L("缺 %d 项","%d missing"),selfPrep) end
    dock:SetText(status)
    dock:Show()
end
function P.Changed()
    if queued or not P.db then return end
    queued=true
    C_Timer.After(.12,function()
        queued=false
        if loading then return end
        if not P.Allowed() then P.UpdateBar();P.UpdateDock();P.UpdateTracker();return end
        P.Scan()
        if P.bagsReady then
            local choice=P.manualAmmo
            P.manualAmmo=nil
            local shortage,shortIDs=P.CheckRaidSupplies()
            local ammo=P.CheckAmmo(choice and choice.slot==P.Slot() and choice.mode or nil)
            if shortage and ammo and P.Hunter() then
                local list=P.db.slots[P.Slot()]
                local e=list and P.SceneEntry(list)
                if e and shortIDs and shortIDs[e.id] and (P.bags[e.id] or 0)==0 then ammo=nil end
            end
            if shortage and ammo then P.Say(shortage.." / "..ammo)
            elseif shortage or ammo then P.Say(shortage or ammo) end
        end
        if P.bagsReady then retries=0
        elseif retries<3 then
            retries=retries+1
            C_Timer.After(1,P.Changed)
        end
        P.Refresh()
        P.UpdateDock()
    end)
end
function P.ProfileChanged()
    P.CancelSearch()
    P.Refresh(true)
    P.Changed()
end
local lastSlot
local function checkGroup()
    local slot=P.Slot()
    if slot~=lastSlot then lastSlot=slot;P.ResetScene();P.CancelSearch() end
end
local function entered()
    P.ResetScene()
    loading=false
    P.talentsDirty=true;P.materialsDirty=true
    P.UpdateMini()
    P.bagsReady=false
    checkGroup()
    P.Changed()
end
local function handle(_,event,arg)
    if event=="UNIT_INVENTORY_CHANGED" and arg~="player" then return end
    if event=="ADDON_LOADED" then
        if arg==addon then
            P.Init()
            SlashCmdList.RAIDPACKFOREVER=P.Open
            SLASH_RAIDPACKFOREVER1="/raidpack";SLASH_RAIDPACKFOREVER2="/rpack"
            P.RegisterSettings()
            if EventRegistry then EventRegistry:RegisterCallback("SetItemRef",function(_,link)
                if link=="addon:RaidPackForever:open" then P.Open() end
            end,P) end
        end
        return
    end
    if not P.db then return end
    if event=="PLAYER_LOGIN" then
        P.trackerReady=true
        P.MarkPending();if P.Allowed() then P.InstallAH() end
        P.RestorePurchases()
        if P.repaired and P.Allowed() then P.Say(L("已整理重复的物品条目。","Duplicate list entries were repaired.")) end
        entered()
    elseif event=="PLAYER_LEAVING_WORLD" then
        loading=true;P.ResetScene();P.bagsReady=false;P.UpdateBar()
    elseif event=="PLAYER_ENTERING_WORLD" then entered()
    elseif event=="PLAYER_LOGOUT" then P.SavePurchases()
    elseif event=="PLAYER_LEVEL_UP" then
        if (tonumber(arg) or 0)>=60 then P.reached60=true end
        P.materialsDirty=true;P.UpdateMini()
        if P.Allowed() then P.InstallAH();P.Changed() end
    elseif not P.Allowed() then return
    elseif event=="GET_ITEM_INFO_RECEIVED" and P.pendingNames and P.pendingNames[arg] then
        P.pendingNames[arg]=nil
        P.RememberName(arg,C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(arg))
        P.Changed()
    elseif event=="AUCTION_HOUSE_SHOW" then P.InstallAH();P.Scan();P.UpdateDock();P.Changed()
        P.Refresh()
    elseif event=="AUCTION_HOUSE_CLOSED" then P.ItemResults(nil);P.CancelSearch();if dock then dock:Hide() end;P.Changed()
    elseif event=="ITEM_SEARCH_RESULTS_UPDATED" then P.ItemResults(arg)
    elseif event=="AUCTION_HOUSE_PURCHASE_COMPLETED" then P.ListingResult(arg,"ok");P.Changed()
    elseif event=="COMMODITY_PURCHASE_SUCCEEDED" then P.PurchaseResult("ok");P.Changed()
    elseif event=="COMMODITY_PURCHASE_FAILED" then P.PurchaseResult("failed");P.Changed()
    elseif event=="MAIL_SHOW" then
        P.mailOpen=true;P.Changed();P.MarkPending()
        C_Timer.After(.4,function() if P.mailOpen then P.VerifyMailbox();P.Changed() end end)
    elseif event=="MAIL_INBOX_UPDATE" then
        if P.mailOpen and Syndicator and GetInboxNumItems then
            local loaded,total=GetInboxNumItems()
            if loaded and total and loaded==total then P.db.mailSeen=true end
        end
        C_Timer.After(.3,function() P.VerifyMailbox();P.Changed() end)
    elseif event=="MAIL_CLOSED" then P.mailOpen=false;P.Changed()
    elseif event=="BANKFRAME_CLOSED" then P.Changed()
    elseif event=="BANKFRAME_OPENED" then
        P.Changed()
        if Syndicator and Syndicator.API and Syndicator.API.IsReady and Syndicator.API.IsReady() then P.db.bankSeen=true end
        C_Timer.After(.4,P.Changed)
    elseif event=="PLAYER_REGEN_DISABLED" then P.UpdateTracker();P.Changed()
    elseif event=="PLAYER_REGEN_ENABLED" then
        P.Changed()
    elseif event=="ACTIVE_TALENT_GROUP_CHANGED" or event=="PLAYER_SPECIALIZATION_CHANGED" or event=="ACTIVE_COMBAT_CONFIG_CHANGED" or
        event=="SPELLS_CHANGED" or event=="TRAIT_CONFIG_UPDATED" or event=="CHARACTER_POINTS_CHANGED" or event=="PLAYER_TALENT_UPDATE" then
        P.talentsDirty=true;P.recheckSupplies=true;P.materialsDirty=true
        checkGroup();P.Changed()
    elseif event=="GROUP_ROSTER_UPDATE" then checkGroup();P.Changed()
    else P.Changed() end
end
for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","UNIT_INVENTORY_CHANGED","ZONE_CHANGED_NEW_AREA","ADDON_LOADED","PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED",
    "ACTIVE_TALENT_GROUP_CHANGED","ACTIVE_COMBAT_CONFIG_CHANGED","PLAYER_SPECIALIZATION_CHANGED","GROUP_ROSTER_UPDATE",
    "PLAYER_LEAVING_WORLD","BANKFRAME_CLOSED","CURSOR_CHANGED","ITEM_LOCK_CHANGED","GET_ITEM_INFO_RECEIVED","AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","COMMODITY_PURCHASE_SUCCEEDED","COMMODITY_PURCHASE_FAILED",
    "MAIL_SHOW","MAIL_INBOX_UPDATE","MAIL_CLOSED","BANKFRAME_OPENED","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED",
    "SPELLS_CHANGED","TRAIT_CONFIG_UPDATED","CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE","PLAYER_LEVEL_UP","ITEM_SEARCH_RESULTS_UPDATED","AUCTION_HOUSE_PURCHASE_COMPLETED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do
    pcall(frame.RegisterEvent,frame,event)
end
frame:SetScript("OnEvent",handle)

