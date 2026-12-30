local _,P=...
local L=P.L
P.bags={}
function P.Scan()
    P.bagsReady=false
    if CursorHasItem and CursorHasItem() then return end
    if (C_Container.GetContainerNumSlots(0) or 0)==0 then return end
    local counts={}
    for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local size=C_Container.GetContainerNumSlots(bag)
        if not size then return end
        if size==0 and bag>0 and GetInventoryItemID and C_Container.ContainerIDToInventoryID then
            local inv=C_Container.ContainerIDToInventoryID(bag)
            if inv and GetInventoryItemID("player",inv) then return end
        end
        for slot=1,size do
            local v=C_Container.GetContainerItemInfo(bag,slot)
            if v then
                if v.isLocked or not v.itemID or not v.stackCount then return end
                counts[v.itemID]=(counts[v.itemID] or 0)+v.stackCount
            elseif C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag,slot) then
                return
            end
        end
    end
    P.bags=counts
    P.bagsReady=true
    P.hasBagSnapshot=true
end
function P.Name(id)
    local name=C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then
        P.requested=P.requested or {}
        if not P.requested[id] then P.requested[id]=true; C_Item.RequestLoadItemDataByID(id) end
    end
    if name and name~="" then
        P.loadedNames=P.loadedNames or {}
        P.loadedNames[id]=name
        return name
    end
    local fallback=P.StaticName(id)
    if fallback then return fallback end
    if id==13511 then return L("精炼智慧合剂","Flask of Distilled Wisdom") end
    return string.format(L("物品名称加载中（%d）","Loading item (%d)"),id)
end
function P.Label(row)
    if row.mix and #P.IDs(row)>1 then return L("合剂","Flasks").." · "..P.Name(P.IDs(row)[1]) end
    local def=P.catalog[row.key]
    return def and def.label or P.Name(P.IDs(row)[1])
end
function P.Stored(id)
    local api=Syndicator and Syndicator.API
    if not (api and api.IsReady and api.IsReady() and api.GetInventoryInfoByItemID and api.GetCurrentCharacter) then return end
    local owner=api.GetCurrentCharacter()
    if not owner then return end
    local ok,info=pcall(api.GetInventoryInfoByItemID,id,true,true)
    if not ok or not info or not info.characters then return end
    for _,c in ipairs(info.characters) do
        if c.character.."-"..c.realmNormalized==owner then
            local bank=c.bank and (c.bank>0 or P.db.bankSeen) and c.bank or nil
            local mail=c.mail and (c.mail>0 or P.db.mailSeen) and c.mail or nil
            return bank,mail
        end
    end
    -- A missing summary alone does not establish that the container was scanned.
    local details=api.GetCharacter and api.GetCharacter(owner)
    if details and details.details and details.details.show and details.details.show.inventory then
        return P.db.bankSeen and 0 or nil,P.db.mailSeen and 0 or nil
    end
end
function P.Numbers(row,bagsOnly)
    local bags,bank,mail,transit,purchased=0,0,0,0,0
    local bankKnown,mailKnown,review=true,true,false
    for _,id in ipairs(P.IDs(row)) do
        if not row.disabled[id] then
            local b=P.bags[id] or 0
            local k,m=P.Stored(id)
            local p=P.db.shipments[id]
            bags=bags+b;bank=bank+(k or 0);mail=mail+(m or 0)
            bankKnown=bankKnown and k~=nil;mailKnown=mailKnown and m~=nil
            if p then
                if time()-p.at>1800 or b~=p.bags or (m~=nil)~=p.known or
                    (m and (m<p.mail or m>p.mail+p.qty)) then p.review=true end
                if p.review then review=true
                else
                    purchased=purchased+p.qty
                    transit=transit+math.max(0,p.mail+p.qty-(m or 0))
                end
            end
        end
    end
    local missing=math.max(0,row.quantity-bags)
    local buy=math.max(0,missing-transit-(bagsOnly and 0 or bank+mail))
    -- A just-purchased unit already indexed by Syndicator still counts once in bags-only shopping.
    if bagsOnly then buy=math.max(0,missing-purchased) end
    if P.SelfPrep(row) then buy=0;transit=0;purchased=0 end
    return {personal=P.SelfPrep(row) and P.IDs(row)[1],bags=bags,bank=bank,mail=mail,bankKnown=bankKnown,mailKnown=mailKnown,
        purchased=purchased,transit=transit,missing=missing,buy=buy,review=review}
end
function P.Restock(n)
    if n.missing==0 then return L("已齐","Stocked") end
    if n.personal then return P.PrepareText(n.personal,n.missing) end
    if n.review then return L("核对邮箱","Check mail") end
    if n.purchased>0 then
        if n.buy>0 then return string.format(L("已买 %d，再买 %d","Bought %d, buy %d"),n.purchased,n.buy) end
        return string.format(L("买够了，待收 %d","Bought · collect %d"),math.min(n.missing,n.purchased))
    end
    if n.bank>0 then return string.format(L("银行可取 %d","Bank: %d"),math.min(n.bank,n.missing)) end
    if n.mail>0 then return string.format(L("邮箱可领 %d","Mail: %d"),math.min(n.mail,n.missing)) end
    return string.format(L("还缺 %d","Need %d"),n.missing)
end
function P.MarkPending()
    if P.db then for _,p in pairs(P.db.shipments) do p.review=true end end
end

-- Retire a purchase automatically only when the open mailbox and Syndicator
-- agree on the whole attachment count, with enough AH-won attachments.
function P.VerifyMailbox()
    if not P.mailOpen or not next(P.db.shipments) or not AUCTION_WON_MAIL_SUBJECT then return end
    local count,total=GetInboxNumItems()
    if not count or (total and total>count) then return end
    local format=AUCTION_WON_MAIL_SUBJECT
    local before,after=format:match("^(.-)%%s(.-)$")
    if not before then return end
    local all,won={},{}
    for i=1,count do
        local _,_,_,subject=GetInboxHeaderInfo(i)
        if not subject then return end
        local auction=subject:sub(1,#before)==before and (#after==0 or subject:sub(-#after)==after)
        for j=1,(ATTACHMENTS_MAX_RECEIVE or ATTACHMENTS_MAX or 16) do
            local _,id,_,qty=GetInboxItem(i,j)
            if id and qty then
                all[id]=(all[id] or 0)+qty
                if auction then won[id]=(won[id] or 0)+qty end
            end
        end
    end
    for id,p in pairs(P.db.shipments) do
        local _,cached=P.Stored(id)
        if p.known and cached and cached==all[id] and cached==p.mail+p.qty and (won[id] or 0)>=p.qty then
            P.db.shipments[id]=nil
        end
    end
end

