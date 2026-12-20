local _,P=...
local L=P.L
local intent,issuing
function P.CancelSearch() intent=nil end
-- Materials are searched separately. Never prefill the finished item's quantity.
function P.SearchMaterial(product,id)
    P.CancelSearch()
    local valid=false
    for _,mat in ipairs(P.exchange[product] or {}) do if mat==id then valid=true end end
    local ah=C_AuctionHouse
    if not valid or not (AuctionHouseFrame and AuctionHouseFrame:IsShown() and ah and ah.MakeItemKey and ah.SearchForItemKeys) then return end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        return P.Say(L("拍卖行繁忙，请稍后搜索。","Auction house busy. Try again shortly."))
    end
    if not pcall(ah.SearchForItemKeys,{ah.MakeItemKey(id)},{}) then
        P.Say(L("搜索未完成，请手动搜索。","Search unavailable. Use the auction house search."))
    end
end
function P.Search(row,bagsOnly)
    if P.SelfPrep(row) then P.CancelSearch();return end
    local ah=C_AuctionHouse
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown() and ah and ah.SearchForItemKeys and ah.MakeItemKey) then
        return P.Say(L("请在拍卖行手动搜索。","Search for this item at the auction house."))
    end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        return P.Say(L("拍卖行繁忙，请稍后搜索。","Auction house busy. Try again shortly."))
    end
    local keys,allowed={},{}
    for _,id in ipairs(P.IDs(row)) do
        if not row.disabled[id] then table.insert(keys,ah.MakeItemKey(id));allowed[id]=true end
    end
    intent={key=row.key,profile=P.Active(),allowed=allowed,bagsOnly=bagsOnly}
    issuing=true
    local ok=pcall(ah.SearchForItemKeys,keys,{})
    issuing=false
    if not ok then intent=nil;P.Say(L("搜索未完成，请手动搜索。","Search unavailable. Use the auction house search.")) end
end
function P.Fill()
    if not intent then return end
    local list=P.Active() -- changing talent tree or ammo can cancel the search
    if not intent or not list or intent.profile~=list then intent=nil;return end
    local house=AuctionHouseFrame
    local frame=house and house.CommoditiesBuyFrame
    if not (frame and frame:IsShown()) then return end
    local display=frame.BuyDisplay or frame
    local id=(display.GetItemID and display:GetItemID()) or display.itemID
    if not (id and intent.allowed[id] and display.GetQuantitySelected) then return end
    if intent.filled==id or P.waiting or (frame.ItemList and not frame.ItemList:IsShown()) then return end
    if display:GetQuantitySelected()~=1 then intent=nil;return end
    local event=AuctionHouseFrameMixin and AuctionHouseFrameMixin.Event and AuctionHouseFrameMixin.Event.CommoditiesQuantitySelectionChanged
    for _,row in ipairs(list.rows) do
        if row.key==intent.key and not row.disabled[id] then
            local n=P.Numbers(row,intent.bagsOnly)
            intent.filled=id
            if not n.review and n.buy>0 and event and house.TriggerEvent then house:TriggerEvent(event,n.buy) end
            return
        end
    end
    intent=nil
end
local function relevant(id)
    if P.Personal(id) or not P.Allowed() then return false end
    for list in P.Lists() do
        for _,row in ipairs(list.rows) do
            for _,candidate in ipairs(P.IDs(row)) do if candidate==id and not row.disabled[id] then return true end end
        end
    end
end
local listings={}
local resultKeys={}
local function purchaseRecord(id,qty)
    if type(qty)~="number" or qty<=0 or not relevant(id) then return end
    local _,mail=P.Stored(id)
    return {id=id,qty=qty,at=time(),mail=mail or 0,known=mail~=nil,bags=P.bags[id] or 0}
end
local function settle(w,status)
    if not w or (status=="failed" and not w.review) then return end
    local prior=P.db.shipments[w.id]
    if prior then
        prior.review=prior.review or w.review or status~="ok" or prior.bags~=w.bags or prior.known~=w.known
        prior.qty=prior.qty+w.qty
        prior.at=time()
    else
        w.review=w.review or status~="ok"
        P.db.shipments[w.id]=w
    end
    if status=="ok" then
        local list,g=P.Active()
        if list and P.db.enabled and not P.Muted(g) then
            for _,row in ipairs(list.rows) do
                for _,id in ipairs(P.IDs(row)) do
                    if id==w.id and not row.disabled[id] then
                        P.Say(string.format(L("%s 已购 %d，%s","%s: bought %d · %s"),P.Name(id),w.qty,P.Restock(P.Numbers(row,false))))
                    end
                end
            end
        end
    end
    if P.Refresh then P.Refresh() end
    P.UpdateDock()
end
function P.ObserveConfirm(id,qty)
    if not P.db then return end
    local overlap=P.waiting~=nil
    if overlap then P.PurchaseResult("unknown") end
    local record=purchaseRecord(id,qty)
    if not record then return end
    record.review=overlap
    P.waiting=record
    C_Timer.After(30,function() if P.waiting==record then P.PurchaseResult("unknown") end end)
end
function P.PurchaseResult(status)
    local record=P.waiting
    P.waiting=nil
    settle(record,status)
end
function P.ItemResults(key)
    if not key then resultKeys={};return end
    local ah=C_AuctionHouse
    if not (P.db and key.itemID and relevant(key.itemID) and ah and ah.GetNumItemSearchResults and ah.GetItemSearchResultInfo) then return end
    for i=1,ah.GetNumItemSearchResults(key) do
        local result=ah.GetItemSearchResultInfo(key,i)
        if result and result.auctionID then resultKeys[result.auctionID]=key end
    end
end
function P.ObserveBid(auctionID,amount)
    local ah=C_AuctionHouse
    local resultKey=resultKeys[auctionID]
    if not (P.db and resultKey and ah.GetNumItemSearchResults and ah.GetItemSearchResultInfo) then return end
    for i=1,ah.GetNumItemSearchResults(resultKey) do
        local info=ah.GetItemSearchResultInfo(resultKey,i)
        if info and info.auctionID==auctionID and amount==info.buyoutAmount and amount>0 then
            local record=purchaseRecord((info.itemKey or resultKey).itemID,info.quantity or 1)
            if record and not listings[auctionID] then
                listings[auctionID]=record
                C_Timer.After(30,function()
                    if listings[auctionID]==record then P.ListingResult(auctionID,"unknown") end
                end)
            end
            return
        end
    end
end
function P.ListingResult(auctionID,status)
    local record=listings[auctionID]
    if record then listings[auctionID]=nil;settle(record,status) end
end
function P.SavePurchases()
    P.db.awaiting=P.waiting
    P.db.awaitingListings=next(listings) and listings or nil
end
function P.RestorePurchases()
    settle(P.db.awaiting,"unknown")
    for _,record in pairs(P.db.awaitingListings or {}) do settle(record,"unknown") end
    P.db.awaiting=nil;P.db.awaitingListings=nil
end
function P.InstallAH()
    if not hooksecurefunc or not C_AuctionHouse then return end
    if not P.ahHooks then
        for _,name in ipairs({"SendBrowseQuery","SearchForFavorites","SearchForItemKeys"}) do
            if C_AuctionHouse[name] then hooksecurefunc(C_AuctionHouse,name,function() if not issuing then intent=nil end end) end
        end
        if C_AuctionHouse.ConfirmCommoditiesPurchase then hooksecurefunc(C_AuctionHouse,"ConfirmCommoditiesPurchase",P.ObserveConfirm) end
        if C_AuctionHouse.PlaceBid then hooksecurefunc(C_AuctionHouse,"PlaceBid",P.ObserveBid) end
        P.ahHooks=true
    end
    local frame=AuctionHouseFrame and AuctionHouseFrame.CommoditiesBuyFrame
    if not frame or P.hookedFrame==frame then return end
    P.hookedFrame=frame
    local function schedule() C_Timer.After(0,function() P.Fill() end) end
    frame:HookScript("OnShow",schedule)
    frame:HookScript("OnHide",function() if intent then intent.filled=nil end end)
    if frame.ItemList then frame.ItemList:HookScript("OnShow",schedule) end
    if frame.SetItemIDAndPrice then hooksecurefunc(frame,"SetItemIDAndPrice",schedule) end
    local display=frame.BuyDisplay
    local input=display and display.QuantityInput
    local box=input and input.InputBox
    if box then box:HookScript("OnTextChanged",function(_,typed) if typed then intent=nil end end) end
end

