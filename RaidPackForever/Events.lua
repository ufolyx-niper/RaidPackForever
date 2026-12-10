local addon,P=...
local L=P.L
local frame=CreateFrame("Frame")
local seen,queued={},false
local dock
function P.Say(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff87d9c4"..P.title.."|r  "..message)
end
local function summary()
    local list,slot,profile=P.Active()
    if not list or not P.db.enabled or P.Muted() or #list.rows==0 then return end
    local count,buy,review,signature=0,0,false,{tostring(slot),profile}
    for _,row in ipairs(list.rows) do
        local n=P.Numbers(row,false)
        local missing=n.missing
        if missing>0 then
            if n.review then review=true elseif n.buy>0 then buy=buy+1 end
        end
        if missing>0 then count=count+1;table.insert(signature,row.key..":"..missing) end
    end
    return count,table.concat(signature,"/"),buy,review
end
local function notify(cause)
    if InCombatLockdown() then P.deferred=cause;return end
    local count,signature=summary()
    if not count or (count==0 and not P.db.green) or seen[cause]==signature then return end
    seen[cause]=signature
    local msg=count==0 and L("已备齐","Stocked") or string.format(L("随身缺 %d 项","Missing %d supplies"),count)
    local _,_,mode=P.Active()
    P.Say(P.ProfileName(mode).."  ·  "..msg.."   |Haddon:RaidPackForever:open|h|cff86dfc2["..L("查看清单","Open list").."]|r|h")
    if P.db.sound and PlaySound then PlaySound(8959) end
end
function P.UpdateDock()
    local house=AuctionHouseFrame
    if not house or not house:IsShown() or InCombatLockdown() then if dock then dock:Hide() end;return end
    local count,_,buy,review=summary()
    if not count or (count==0 and not P.db.green) then if dock then dock:Hide() end;return end
    if not dock then
        dock=CreateFrame("Button",nil,house,"UIPanelButtonTemplate")
        dock:SetSize(188,26);dock:SetClampedToScreen(true);dock:SetPoint("TOPRIGHT",house,"BOTTOMRIGHT",-16,0)
        dock:SetScript("OnClick",P.Open)
    end
    local status=L("已备齐","Stocked")
    if review then status=L("请核对邮箱","Check mail")
    elseif buy and buy>0 then status=string.format(L("还需采购 %d 项","Buy %d items"),buy)
    elseif count>0 then status=L("采购已齐，待取","Shopping done · collect") end
    dock:SetText(status)
    dock:Show()
end
function P.Changed()
    if queued or not P.db then return end
    queued=true
    C_Timer.After(.12,function()
        queued=false;P.Scan();P.Refresh();P.UpdateDock()
    end)
end
function P.ProfileChanged()
    seen={}
    P.CancelSearch()
    P.Refresh(true)
    P.Changed()
end
local wasRaid,lastSlot
local function checkGroup()
    local slot=P.Slot()
    if slot~=lastSlot then
        lastSlot=slot;seen={};P.CancelSearch()
        if IsInRaid() then notify("raid") end
    end
    if IsInRaid() and not wasRaid then notify("raid") elseif not IsInRaid() then seen.raid=nil end
    wasRaid=IsInRaid()
end
local function entered()
    P.Scan();checkGroup();P.Changed()
end
local function location(bank)
    if InCombatLockdown() then return end
    local list=P.Active()
    if not list or not P.db.enabled or P.Muted() then return end
    local entries={}
    for _,row in ipairs(list.rows) do
        local n=P.Numbers(row,false)
        local got=math.min(n.missing,bank and n.bank or n.mail)
        if got>0 then table.insert(entries,P.Label(row).." ×"..got) end
    end
    if #entries>0 then P.Say((bank and L("银行可取","Withdraw") or L("邮箱可领","Collect")).."  "..table.concat(entries,", ")) end
end
local function handle(_,event,arg)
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
        P.MarkPending();P.InstallAH();P.UpdateMini()
        P.RestorePurchases()
        if P.repaired then P.Say(L("已整理重复的物品条目。","Duplicate list entries were repaired.")) end
        entered()
    elseif event=="PLAYER_LOGOUT" then P.SavePurchases()
    elseif event=="AUCTION_HOUSE_SHOW" then P.InstallAH();P.Scan();P.UpdateDock()
        P.Refresh()
    elseif event=="AUCTION_HOUSE_CLOSED" then P.ItemResults(nil);P.CancelSearch();if dock then dock:Hide() end;P.Changed()
    elseif event=="ITEM_SEARCH_RESULTS_UPDATED" then P.ItemResults(arg)
    elseif event=="AUCTION_HOUSE_PURCHASE_COMPLETED" then P.ListingResult(arg,"ok");P.Changed()
    elseif event=="COMMODITY_PURCHASE_SUCCEEDED" then P.PurchaseResult("ok");P.Changed()
    elseif event=="COMMODITY_PURCHASE_FAILED" then P.PurchaseResult("failed");P.Changed()
    elseif event=="MAIL_SHOW" then
        P.mailOpen=true;P.MarkPending()
        C_Timer.After(.4,function() if P.mailOpen then P.VerifyMailbox();location(false);P.Changed() end end)
    elseif event=="MAIL_INBOX_UPDATE" then
        if P.mailOpen and Syndicator and GetInboxNumItems then
            local loaded,total=GetInboxNumItems()
            if loaded and total and loaded==total then P.db.mailSeen=true end
        end
        C_Timer.After(.3,function() P.VerifyMailbox();P.Changed() end)
    elseif event=="MAIL_CLOSED" then P.mailOpen=false;P.Changed()
    elseif event=="BANKFRAME_OPENED" then
        if Syndicator and Syndicator.API and Syndicator.API.IsReady and Syndicator.API.IsReady() then P.db.bankSeen=true end
        C_Timer.After(.4,function() location(true);P.Changed() end)
    elseif event=="PLAYER_REGEN_DISABLED" then P.trackerCombat=true;P.UpdateTracker();P.Changed()
    elseif event=="PLAYER_REGEN_ENABLED" then
        P.trackerCombat=false
        if P.deferred and IsInRaid() then notify(P.deferred) end
        P.deferred=nil;P.Changed()
    elseif event=="ACTIVE_TALENT_GROUP_CHANGED" or event=="PLAYER_SPECIALIZATION_CHANGED" or event=="ACTIVE_COMBAT_CONFIG_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="GROUP_ROSTER_UPDATE" then
        checkGroup();P.Changed()
    elseif event=="SPELLS_CHANGED" or event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_LEVEL_UP" then
        P.materialsDirty=true;P.Changed()
    else P.Changed() end
end
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED",
    "ACTIVE_TALENT_GROUP_CHANGED","ACTIVE_COMBAT_CONFIG_CHANGED","PLAYER_SPECIALIZATION_CHANGED","GROUP_ROSTER_UPDATE",
    "GET_ITEM_INFO_RECEIVED","AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","COMMODITY_PURCHASE_SUCCEEDED","COMMODITY_PURCHASE_FAILED",
    "MAIL_SHOW","MAIL_INBOX_UPDATE","MAIL_CLOSED","BANKFRAME_OPENED","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED",
    "SPELLS_CHANGED","TRAIT_CONFIG_UPDATED","PLAYER_LEVEL_UP","ITEM_SEARCH_RESULTS_UPDATED","AUCTION_HOUSE_PURCHASE_COMPLETED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do
    pcall(frame.RegisterEvent,frame,event)
end
frame:SetScript("OnEvent",handle)

