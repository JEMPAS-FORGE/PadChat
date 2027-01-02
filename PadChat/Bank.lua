-- Personal inventory snapshots and verified bag and bank transfers.
local _,P=...
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,auctionText,auctionVisible=auctionBrowseModule.validAmount,auctionBrowseModule.auctionText,auctionBrowseModule.auctionVisible
local recipeBookModule=P.toolModules.recipeBook
local preferences,read,positive,index=recipeBookModule.preferences,recipeBookModule.read,recipeBookModule.positive,recipeBookModule.index
local planPriority,fixedParts,itemName,pickupReady=recipeBookModule.planPriority,recipeBookModule.fixedParts,recipeBookModule.itemName,recipeBookModule.pickupReady
local toolsModule=P.toolModules.tools
local safe,secretItem,short,singleLine=toolsModule.safe,toolsModule.secretItem,toolsModule.short,toolsModule.singleLine
local toolText,fit=toolsModule.toolText,toolsModule.fit

local pickupContext

-- A successful bank API call only acknowledges a request. Hold the last
-- count as unverified until a read sees a change, even if the player walks
-- away before BAG_UPDATE_DELAYED. Missing events only cause reads.
local function noteTransfer(p,id,previous)
 if not p.bankOpen or not p.db then return end
 local bank=preferences(p).bank
 if bank and type(bank.items)=='table' then
  bank.partial=true
  local pending=p.bankUnconfirmed or {}
  pending[id]={count=previous or bank.items[id] or 0,untilTime=GetTime()+4}
  p.bankUnconfirmed=pending
 end
 p.bankCrafts=nil
 p.bankRecovery=nil
 if not p.bankDelay then p.bankDelay=.25;p.bankRetries=3 end
end

-- Private character inventory. No inspection of guild or account tabs.
do
 local function recent(snapshot,now)
  return type(snapshot)=='table' and validAmount(snapshot.at) and validAmount(now)
   and now>=snapshot.at and now-snapshot.at<86400 and type(snapshot.items)=='table'
 end
 local function age(seconds)
  if seconds<60 then return 'now' end
  if seconds<3600 then return math.floor(seconds/60)..'m ago' end
  if seconds<86400 then return math.floor(seconds/3600)..'h ago' end
  return math.floor(seconds/86400)..'d ago'
 end
 function P:Supply(id,bags,required,reserved,includeOrder)
  if not validAmount(bags) then return end
  local state=preferences(self)
  local now=read(time)
  local bank,inbox=state.bank,state.inbox
  local fresh=recent(bank,now)
  local stored=fresh and not bank.partial and bank.items[id] or 0
  -- A late update can interrupt the last scan. During an AH visit WoW may
  -- still know an item's bank total. Only accept a positive personal-bank
  -- difference. A bag-only answer cannot distinguish empty from unavailable.
  if fresh and bank.partial and self.auctionOpen and not self.bankOpen and positive(id) then
   local all=read(C_Item and C_Item.GetItemCount or GetItemCount,id,true,false,false,false)
   if positive(all) and all>bags then stored=all-bags end
  end
  local mail=recent(inbox,now) and not inbox.partial and inbox.items[id] or 0
  local order=includeOrder and self.ordered and self.ordered[id]
  local paid=type(state.waitingMail)=='table' and state.waitingMail[id]
  local pending=paid and validAmount(paid.at) and validAmount(now) and now>=paid.at and now-paid.at<86400
   and positive(paid.qty) and paid.qty or 0
  if order and order.confirmed then pending=math.max(pending,order.qty) end
  if not validAmount(stored) then stored=0 end
  if not validAmount(mail) then mail=0 end
  local available=math.max(0,bags+mail+pending+stored-(reserved or 0))
  local prior=math.max(0,(reserved or 0)-bags-mail-pending)
  local take=math.min(math.max(0,stored-prior),required,math.max(0,required+(reserved or 0)-bags-mail-pending))
  local stamp=stored>0 and (bank.partial and 'WoW count' or age(now-bank.at)) or nil
  local stale=type(bank)=='table' and type(bank.items)=='table' and positive(bank.items[id]) and stored==0 and bank.items[id] or nil
  if stale then
   stamp=bank.partial and 'incomplete' or validAmount(now) and validAmount(bank.at) and bank.at<=now and age(now-bank.at) or 'unverified'
  end
  return available,stored,mail+pending,take,stamp,stale,pending
 end
 -- Allocate items already visible in the inbox before items in transit.
 -- Keep the combined total for inventory planning and price checks.
 function P:AllocateMail(total,due,needed)
  total=total or 0
  local allocated=math.min(total,needed or total)
  local arrived=math.min(allocated,math.max(0,total-(due or 0)))
  return arrived,allocated-arrived
 end
 function P:MailBreakdown(total,due,needed)
  local arrived,waiting=self:AllocateMail(total,due,needed)
  local line=arrived>0 and 'Mail '..arrived or ''
  if waiting>0 then line=line..(arrived>0 and '   ' or '')..'Due '..waiting end
  return line,waiting
 end
 function P:SupplyDetail(row,sourcesOnly)
  if not row or not validAmount(row.bags) then return end
  local parts=sourcesOnly and {} or {'Bags '..row.bags}
  if row.bank and row.bank>0 then
   local b=preferences(self).bank
   local loc=b and not b.partial and type(b.locations)=='table' and b.locations[row.item]
   local spot=type(loc)=='table' and safe(loc.where) and positive(loc.slot) and (loc.where..' #'..loc.slot..(loc.more and '+' or ''))
   parts[#parts+1]='Bank '..row.bank..' ('..(spot and spot..' • ' or '')..(row.bankAge or 'saved')..')'
  elseif row.staleBank then parts[#parts+1]='Recheck bank ('..row.staleBank..') • '..(row.bankAge or 'unverified') end
  if row.mail and row.mail>0 then parts[#parts+1]=self:MailBreakdown(row.mail,row.due) end
  if positive(row.collect) then parts[#parts+1]='Collect '..row.collect end
  if not sourcesOnly and not row.staleBank and positive(row.missing) then parts[#parts+1]='Buy '..row.missing end
  return table.concat(parts,'   /   ')
 end
 function P:ReadInboxStock(opening)
  if not self.db or not auctionText(read(UnitGUID,'player')) then return end
  local now=read(time)
  if not validAmount(now) or not GetInboxItem or not GetInboxNumItems then return end
  local state=preferences(self)
  -- Only bag gains during this mailbox visit can stand in for a missed
  -- attachment. Never let a later bank withdrawal settle an order.
  if opening then
   self.mailVisitStock=nil
   if type(state.waitingMail)=='table' then
    local base={}
    for id,order in pairs(state.waitingMail) do
     if positive(id) and type(order)=='table' and positive(order.qty) then
      local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
      local old=recent(state.inbox,now) and state.inbox.items[id]
      if validAmount(bags) then base[order]=bags+(positive(old) and old or 0) end
     end
    end
    self.mailVisitStock={state=state,base=base}
   end
  end
  local visit=self.mailVisitStock
  if visit then visit.complete=nil end
  local n,total=GetInboxNumItems()
  -- The initial frame can be empty until the first server update arrives.
  -- Never use a placeholder frame to conclude that mail was collected.
  if opening and validAmount(n) and n==0 then return end
  if type(state.inbox)=='table' then state.inbox.partial=true end
  -- Don't replace a good baseline with a temporarily missing invoice.
  -- Its return would otherwise count the same attachment as a new fill.
  local view=self.invoiceView
  if view and view.state==state and view.incompleteBuy then return end
  if not validAmount(n) or n>100 or secretItem(total) or validAmount(total) and total>n then return end
  local items={}
  for i=1,n do
   local kind=GetInboxInvoiceInfo(i)
   if secretItem(kind) then return end
   if kind=='buyer' then
    -- A cached item ID can keep the invoice readable while its attachment
    -- loads. A missing stack isn't evidence that the player collected it.
    local _,_,_,_,_,_,_,expected=GetInboxHeaderInfo(i)
    if secretItem(expected) then return end
    local stacks=0
    for slot=1,math.min(ATTACHMENTS_MAX_RECEIVE or 16,32) do
     local name,id,_,count=GetInboxItem(i,slot)
     if secretItem(name) or secretItem(id) or secretItem(count) then return end
     if positive(id) and positive(count) then
      items[id]=(items[id] or 0)+count;stacks=stacks+1
     elseif name or id or count then return end
    end
    if (positive(expected) and stacks<expected) or (expected==true and stacks==0) then return end
   end
  end
  -- A completed scan can still precede delivery. Only newly observed
  -- auction attachments for this item can settle a pending quantity.
  -- Retain the last good count even across an interrupted scan.
  local prior=recent(state.inbox,now) and state.inbox.items or {}
  local waiting=state.waitingMail
  if type(waiting)=='table' then
   for id,order in pairs(waiting) do
    if type(order)~='table' or not positive(order.qty) or not validAmount(order.at)
     or now<order.at or now-order.at>=86400 then waiting[id]=nil
    else
     local before=validAmount(prior[id]) and prior[id] or 0
     local added=(items[id] or 0)-before
     if added>=order.qty then waiting[id]=nil
     elseif added>0 then
      -- Split fills may have different unit prices. The ledger matches
      -- exact amounts. Don't guess a cost for the undelivered part.
      order.qty=order.qty-added;order.total=nil
      if validAmount(order.bags) then order.bags=order.bags+added end
      if visit and visit.base[order] then visit.base[order]=visit.base[order]+added end
     end
    end
   end
   if not next(waiting) then state.waitingMail=nil end
  end
  state.inbox={items=items,at=now}
  if visit then visit.complete=state.inbox;visit.updated=GetTime() end
 end
 -- Fast collection can leave no attachment to inspect. Only reconcile
 -- after a complete inbox read and a matching increase in carried stock.
 function P:ReconcileMailBags(fallback)
  if not self.db or not auctionText(read(UnitGUID,'player')) then return end
  local state=preferences(self)
  local visit=self.mailVisitStock
  if not visit or visit.state~=state or not visit.complete or visit.complete~=state.inbox or state.inbox.partial then return end
  if fallback and GetTime()-visit.updated>10 then return end
  local waiting=state.waitingMail
  if type(waiting)~='table' then return end
  for id,order in pairs(waiting) do
   local base=visit.base[order]
   if base and not state.inbox.items[id] and validAmount(order.bags) and positive(order.qty) then
    local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
    if validAmount(bags) and bags>=math.max(base,order.bags)+order.qty then waiting[id]=nil end
   end
  end
  if not next(waiting) then state.waitingMail=nil end
 end
 -- In Forever the first container is the base bank. A purchased expansion
 -- can have no bag fitted. Only skip it when the bank bag socket is empty.
 local function emptySocket(index)
  local bag=Enum and Enum.BagIndex and Enum.BagIndex.Characterbanktab
  if index and index>1 and bag and read(C_Bank and C_Bank.ShouldUsePlayerBagsInBank)
   and ItemLocation and C_Item and C_Item.DoesItemExist then
   local loc=read(ItemLocation.CreateFromBagAndSlot,ItemLocation,bag,index)
   return loc and read(C_Item.DoesItemExist,loc)==false
  end
 end
 local function addContainer(scan,bag,required,section,index)
  local api=C_Container
  local slots=read(api.GetContainerNumSlots,bag)
  if not validAmount(slots) or slots>512 or required and slots==0 and not emptySocket(index) then
   return nil,section..' loading'
  end
  local occupied=0
  local grid,items,locations=scan.grid,scan.items,scan.locations
  grid[#grid+1]=bag..'/'..slots
  for i=1,slots do
   local v=api.GetContainerItemInfo(bag,i)
   if secretItem(v) then return nil,'Item data unavailable' end
   if v then
    if secretItem(v.isLocked) then return nil,'Item data unavailable' end
    if v.isLocked then return nil,'Item busy in '..section,true end
    if not positive(v.itemID) or not positive(v.stackCount) then return nil,section..' item loading' end
    occupied=occupied+1
    grid[#grid+1]=i..'/'..v.itemID..'/'..v.stackCount
    local first=locations[v.itemID]
    if first then first.more=true else locations[v.itemID]={where=section,bag=bag,slot=i,count=v.stackCount} end
    items[v.itemID]=(items[v.itemID] or 0)+v.stackCount
   end
   if api.GetContainerItemID then
    local id=api.GetContainerItemID(bag,i)
    if secretItem(id) or (v and id~=v.itemID) or (not v and positive(id)) then return nil,section..' updating' end
   end
  end
  if slots>0 then
   local free=read(api.GetContainerNumFreeSlots,bag)
   if validAmount(free) then
    if free+occupied~=slots then return nil,section..' updating' end
   else scan.freeKnown=false end
  end
  return true
 end
 local function otherBank(p)
  local personal=Enum and Enum.BankType and Enum.BankType.Character
  local active=BankFrame and read(BankFrame.GetActiveBankType,BankFrame)
  if personal and active and active~=personal then
   -- Switching tabs must not arm a delayed personal-bank pickup or
   -- invalidate the saved character inventory for an account-bank event.
   p.bankStart=nil;p.bankPickup=nil;p.bankPressed=nil;p.bankDelay=nil
   p.bankCrafts=nil;p.bankPrompt=nil;p.bankRecovery=nil;p.bankCandidate=nil;p.bankReason=nil
   return true
  end
 end
 function P:ReadPersonalBank()
  local previous=self.bankCandidate
  self.bankCandidate=nil
  local now=read(time)
  if not self.bankOpen or not auctionVisible(BankFrame) or not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player'))
   or InCombatLockdown() or self.tvActionFailed or not C_Container or not C_Container.GetContainerItemInfo then return nil,'Bank unavailable' end
  local scan={grid={},items={},locations={},freeKnown=true}
  local character=Enum and Enum.BankType and Enum.BankType.Character
  if character and BankFrame.GetActiveBankType and BankFrame:GetActiveBankType()~=character then return nil,'Open personal bank' end
  if character and C_Bank and C_Bank.CanUseBank and not C_Bank.CanUseBank(character) then return nil,'Bank not ready' end
  -- Use the same purchased container list as the Forever bank panel.
  local data=character and read(C_Bank and C_Bank.FetchPurchasedBankTabData,character)
  local ids=character and read(C_Bank and C_Bank.FetchPurchasedBankTabIDs,character)
  if type(data)~='table' or #data==0 then data=nil end
  local tabs=data or ids
  if type(tabs)=='table' and #tabs>0 then
   local purchased=read(C_Bank.FetchNumPurchasedBankTabs,character)
   if #tabs>64 or positive(purchased) and purchased>#tabs or data and type(ids)=='table' and #ids>#tabs then return nil,'Bank tabs loading' end
   local seen={}
   for index,tab in ipairs(tabs) do
    local bag=data and tab.ID or tab
    if not (positive(bag) or bag==(BANK_CONTAINER or -1)) or seen[bag] then return nil,'Bank tabs loading' end
    local ok,why,settling=addContainer(scan,bag,true,'Tab '..index,index)
    if not ok then return nil,why,settling end
    seen[bag]=true
   end
   if data and type(ids)=='table' then
    for _,id in ipairs(ids) do if not seen[id] then return nil,'Bank tabs loading' end end
   end
  elseif character and C_Bank and (C_Bank.FetchPurchasedBankTabData or C_Bank.FetchPurchasedBankTabIDs) then
   return nil,'Bank tabs loading'
  else
   local ok,why,settling=addContainer(scan,BANK_CONTAINER or -1,true,'Main')
   if not ok then return nil,why,settling end
   local first=Enum and Enum.BagIndex and Enum.BagIndex.BankBag_1 or (NUM_BAG_SLOTS or 4)+1
   for i=0,math.min(NUM_BANKBAGSLOTS or 7,14)-1 do
    ok,why,settling=addContainer(scan,first+i,false,'Bag '..(i+1))
    if not ok then return nil,why,settling end
   end
  end
  local count=C_Item and C_Item.GetItemCount or GetItemCount
  local state=preferences(self)
  local items=scan.items
  local mismatch
  for id,qty in pairs(items) do
   local bags=read(count,id,false,false,false,false)
   local all=read(count,id,true,false,false,false)
   if validAmount(bags) and validAmount(all) and all-bags~=qty then mismatch=true end
  end
  -- Never replace a known stack with a blank grid while a tab is loading.
  local old=state.bank and state.bank.items
  if type(old)=='table' then
   for id in pairs(old) do
    if not items[id] then
     local bags=read(count,id,false,false,false,false)
     local all=read(count,id,true,false,false,false)
     if validAmount(bags) and validAmount(all) and all>bags then return nil,'Bank items loading',true end
    end
   end
  end
  -- A cached GetItemCount result can lag the actual containers. Require
  -- two identical complete grids with a second source of slot evidence.
  -- Collection still checks the live total immediately before every move.
  if mismatch then
   local grid=table.concat(scan.grid,';')
   if not C_Container.GetContainerItemID and not scan.freeKnown then return nil,'Counts disagree' end
   if previous~=grid then self.bankCandidate=grid;return nil,'Checking stacks' end
  end
  if self.bankUnconfirmed then
   for id,request in pairs(self.bankUnconfirmed) do
    if (items[id] or 0)==request.count and GetTime()<request.untilTime then
     return nil,'Waiting for transfer',true
    end
   end
   self.bankUnconfirmed=nil
  end
  state.bank={at=now,items=items,locations=scan.locations}
  return true
 end
 function P:BankBox()
  if not self.bankOpen or self.auctionOpen or self:TradeActive() or InCombatLockdown() or not auctionVisible(BankFrame) then return end
  local panel=BankFrame.BankPanel
  local function check(b)
   if b and auctionVisible(b) and self:FindSearchField(b)==b then return b end
  end
  return check(BankFrame.SearchBox) or check(BankItemSearchBox) or check(panel and panel.SearchBox)
   or check(panel and panel.SearchBar and panel.SearchBar.SearchBox) or check(BankFrame.SearchBar and BankFrame.SearchBar.SearchBox)
 end
 function P:BankSnapshot()
  return preferences(self).bank
 end
 -- Only a completed scan stamps bank.at. A failed refresh keeps that time
 -- and its counts for reference. The timestamp alone never verifies stock.
 function P:BankSyncInfo(bank)
  local now=read(time)
  local at=bank and bank.at
  if not validAmount(at) or not validAmount(now) or at>now or type(bank.items)~='table' then
   return 'empty','Visit your bank','No scan saved'
  end
  local stamp=read(date,'%d %b %H:%M',at)
  local last=stamp and 'Last sync  '..stamp or 'Last sync  '..age(now-at)
  if bank.partial then return 'partial','Scan incomplete',last end
  if not recent(bank,now) then return 'expired','Bank out of date',last end
  return 'synced','Bank synced',last
 end
 function P:BankEvent(event)
  if event=='BANKFRAME_CLOSED' or event=='PLAYER_LEAVING_WORLD' or event=='BANKFRAME_OPENED' then
   self.bankVisit=(self.bankVisit or 0)+1
   self.bankRecovery=nil;self.bankCandidate=nil;self.bankReason=nil
   if self.tool and self.tool.stockSession then
    if event=='BANKFRAME_CLOSED' and self.open then self:Close() else self:CloseTools() end
   end
  end
  if event=='BANKFRAME_CLOSED' or event=='PLAYER_LEAVING_WORLD' then
   -- A pending refresh must never trigger a pickup during departure.
   if event=='BANKFRAME_CLOSED' and self.bankOpen and self.bankDelay then
    pcall(self.ReadPersonalBank,self)
   end
   self.bankWait=nil;self.bankWaitSlot=nil;self.bankUnconfirmed=nil
   self.bankPickup=nil;self.bankStart=nil
   self.bankOpen=nil;self.bankDelay=nil;self.bankCrafts=nil;self.bankGroups=nil;self.bankPrompt=nil
   self:EndBankAssist()
   if self.bankHint then self.bankHint:Hide() end
   if self.bankStatus then self.bankStatus:Hide() end
   if self.searchField and self.searchField.label=='Bank search' then self:Close() end
   return
  end
  if event=='BANKFRAME_OPENED' then
   if not self.bankOpen then self.bankStart=true end
   self:EndBankAssist();self.bankGroups=nil;self.bankOpen=true;self.bankPrompt=true;self.bankAssistFailed=nil;self.bankFaultCount=0;self.bankRetry=nil
  end
  if not self.bankOpen or not self.db or not auctionText(read(UnitGUID,'player')) then return end
  if otherBank(self) then
   if self.bankStatus then self.bankStatus:Hide() end
   return
  end
  local state=preferences(self)
  if event=='BAG_UPDATE_DELAYED' and not auctionVisible(BankFrame) then return end
  if state.bank then state.bank.partial=true end
  self.bankCrafts=nil;self.bankPressed=nil;self.bankFocus=nil
  self.bankRecovery=nil;self.bankSlow=0;self.bankReason=nil;self.bankCandidate=nil
  self.bankDelay=.12;self.bankRetries=3
  if self.UpdateBankStatus then pcall(self.UpdateBankStatus,self) end
  -- WoW has already grouped the bag changes. Save the settled inventory
  -- before a player walking away can cancel the timer. Leave queued
  -- transfers on their normal delayed, verified path.
  if event=='BAG_UPDATE_DELAYED' and not self.bankStart and not self.bankPickup then
   self:TickBank(.12)
  end
 end
 function P:TickBank(dt)
  if not (self.bankDelay or self.bankRecovery) or otherBank(self) then return end
  -- After the quick attempts, allow a slow bank to settle without a
  -- second visit. These later reads can never arm or resume a pickup.
  local recovery=self.bankRecovery
  if recovery then
   self.bankRecovery=recovery-dt
   if self.bankRecovery>0 then return end
   self.bankRecovery=nil
   if not self.bankOpen or not auctionVisible(BankFrame) then return end
  else
   self.bankDelay=self.bankDelay-dt
   if self.bankDelay>0 then return end
   self.bankDelay=nil
  end
  local confirming=self.bankCandidate~=nil
  local ok,done,why,settling=pcall(self.ReadPersonalBank,self)
  if ok and done then self.bankReason=nil
  else self.bankReason=ok and why or 'Bank read failed' end
  -- A lift already sent to WoW can take longer than the initial scan.
  -- Wait only for a busy stack or a lagging count within the same deadline.
  -- Never arm a new pickup from a slow initial scan or from recovery.
  local run=self.bankPickup
  if not recovery and run and run.expected and not read(pickupContext,self,run,preferences(self)) then
   self:StopBankPickup('Pickup stopped. Check bags, mail and bank.')
   run=nil
  end
  local waiting=ok and settling and run and run.expected and GetTime()<run.deadline
  if not (ok and done) and not recovery and (self.bankRetries>0 or waiting) then
   self.bankRetries=math.max(0,self.bankRetries-1);self.bankDelay=.25
   if self.UpdateBankStatus then pcall(self.UpdateBankStatus,self) end
   return
  end
  if ok and done then
   self.bankCrafts=read(self.BankCraftList,self)
  elseif self.bankCandidate and not confirming then
   -- The first complete grid may arrive on the very last recovery read.
   -- Confirm it once promptly. A changing grid still uses the bounded schedule.
   self.bankRecovery=.25
  else
   self.bankSlow=(self.bankSlow or 0)+1
   self.bankRecovery=({.8,1.5,3,5,7})[self.bankSlow]
   if self.db and not self.bankRecovery then
    self.db.lastBankScanIssue={reason=self.bankReason,at=read(time)}
   end
  end
  if not recovery and (self.bankStart or self.bankPickup) then
   local first=self.bankStart
   self.bankStart=nil
   if not (ok and done) or not pcall(self.CollectBankCrafts,self,first) then
    if self.bankPickup then self:StopBankPickup('Check your bags and bank.') end
   end
  end
  if self.UpdateBankStatus then pcall(self.UpdateBankStatus,self) end
  if self.bankPrompt then
   self.bankPrompt=nil
   if self.ShowBankHint then self:ShowBankHint(ok and done) end
  end
 end
end

-- At the bank, allocate shared stock once across all plans. A confirmed
-- receipt is already represented in waitingMail until the inbox is read.
function P:BankCraftList(batch)
 local state=preferences(self)
 local plan=batch or state.plan
 local list={byID={}}
 if not next(plan) then return list end
 if not self.bankGroups then self.bankGroups=index(self) end
 if batch and not self.bankGroups then return end
 local recipes=planPriority({groups=self.bankGroups,state={plan=plan,planOrder=state.planOrder}})
 for _,r in ipairs(recipes) do
  if batch then
   if not fixedParts(r) then return end
   list.matched=(list.matched or 0)+1
  end
  local used={}
  for _,part in ipairs(r.parts) do
   if not part.alternative and positive(part.item) and positive(part.qty) then
    used[part.item]=(used[part.item] or 0)+part.qty*plan[r.id]
   end
  end
  for id,qty in pairs(used) do
   local row=list.byID[id]
   if not row then
    local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
    row={id=id,name=itemName(id) or ('Item '..id),bags=bags,need=0,take=0,uses={}}
    list.byID[id]=row
   end
   local _,stored,mail,take,_,_,due=self:Supply(id,row.bags,qty,row.need,false)
   if batch and not validAmount(take) then return end
   if take and take>0 then
    if row.take==0 then list[#list+1]=row end
    row.uses[#row.uses+1]={name=r.name,qty=take}
    row.take=row.take+take
   end
   row.bank=stored;row.mail=mail;row.due=due;row.need=row.need+qty
  end
 end
 table.sort(list,function(a,b)return a.name<b.name or a.name==b.name and a.id<b.id end)
 return list
end
-- The bank grid uses recycled item buttons. Only read their live identity,
-- never modify the native buttons, their scripts or the focus manager.
do
 local function personal(p,auto)
  if not p.bankOpen or p.panelMoving or p.controllerHandoff or not p.db or p.open or (not auto and p.padInactive) or p.tvActionFailed or p.conflictingAddon
   or InCombatLockdown() or p.auctionOpen or p.order or p.addonNav or p.voiceCapture or p.voiceField
   or p:StudioModal() or p:TradeActive() or GetCurrentKeyBoardFocus() or p:HasNumberOverride()
   or auctionVisible(p.optionsFrame) or auctionVisible(p.voiceOptionsFrame) or auctionVisible(p.reloadPrompt)
   or auctionVisible(StackSplitFrame) or auctionVisible(GuildBankFrame) or auctionVisible(MerchantFrame)
   or auctionVisible(MailFrame) or auctionVisible(TradeFrame) or auctionVisible(AuctionHouseFrame)
   or not auctionVisible(BankFrame)
   or not auctionVisible(BankFrame.BankPanel) then return end
  local kind=Enum and Enum.BankType and Enum.BankType.Character
  if kind and BankFrame:GetActiveBankType()==kind and
   (not C_Bank or not C_Bank.CanUseBank or C_Bank.CanUseBank(kind)) then return kind end
 end
 local function carried(b,parent)
  if not parent or not auctionVisible(parent) or not b.GetBagID or not b.GetID then return end
  local grid=b.containerFrame or parent
  if grid~=parent and (not auctionVisible(grid) or not parent.GetParent or parent:GetParent()~=grid) then return end
  local native=grid==ContainerFrameCombinedBags
  if not native then
   local frames=ContainerFrameContainer and ContainerFrameContainer.ContainerFrames
   for n=1,(NUM_CONTAINER_FRAMES or 13) do
    if grid==_G['ContainerFrame'..n] or frames and grid==frames[n] then native=true;break end
   end
  end
  if not native then return end
  -- Require the exact visible button in the current grid. A recycled
  -- button can still point at a container after it has left the bag.
  if type(grid.Items)=='table' then
   for _,button in ipairs(grid.Items) do if button==b then return grid end end
  elseif grid==parent and b.containerFrame==grid then return grid end
 end
 local function ownedTab(panel,kind,bag)
  if secretItem(bag) or not (bag==(BANK_CONTAINER or -1) or positive(bag) and bag>(NUM_BAG_SLOTS or 4)) then return end
  local ids=read(C_Bank and C_Bank.FetchPurchasedBankTabIDs,kind)
  if type(ids)=='table' and #ids>0 then
   for _,id in ipairs(ids) do if id==bag then return true end end
   return
  end
  for _,tab in ipairs(panel.purchasedBankTabData or {}) do if tab.ID==bag then return true end end
 end
 -- Never use an item to transfer it. Choose a carried slot with room,
 -- preferring a matching stack, then a free general-purpose bag slot.
 local function destination(id,n)
  local api=C_Container
  local max=1
  local info=C_Item and C_Item.GetItemInfo or GetItemInfo
  if info then
   local _,_,_,_,_,_,_,size=info(id)
   if positive(size) then max=size end
  end
  local empty,partial
  for bag=0,math.min(NUM_BAG_SLOTS or 4,4) do
   local slots=api.GetContainerNumSlots(bag)
   if not validAmount(slots) or slots>512 then return end
   if slots>0 then
    local general=bag==0
    if not general and api.GetContainerNumFreeSlots then
     local _,family=api.GetContainerNumFreeSlots(bag)
     general=not secretItem(family) and family==0
    end
    for i=1,slots do
     local v=api.GetContainerItemInfo(bag,i)
     if secretItem(v) then return end
     if not v then
      if general and not empty then empty={bag=bag,slot=i,count=0,n=n} end
     elseif not secretItem(v.itemID) and v.itemID==id and positive(v.stackCount) and v.stackCount<max
      and not secretItem(v.isLocked) and not v.isLocked then
      local space=max-v.stackCount
      local dest={bag=bag,slot=i,count=v.stackCount,n=math.min(n,space)}
      if space>=n then return dest end
      if not partial or partial.n<space then partial=dest end
     end
    end
   end
  end
  return empty or partial
 end
 local function unchanged(bag,slot,id,count)
  local v=C_Container.GetContainerItemInfo(bag,slot)
  if secretItem(v) then return false end
  if not v then return count==0 end
  if not positive(v.itemID) or v.itemID~=id or not positive(v.stackCount) or v.stackCount~=count
   or secretItem(v.isLocked) then return false end
  return not v.isLocked,v.isLocked
 end
 local function emptyCursor()
  local kind=GetCursorInfo()
  return not secretItem(kind) and not kind and not (CursorHasItem and CursorHasItem())
   and not (SpellIsTargeting and SpellIsTargeting())
 end
 pickupContext=function(p,run,state)
  if run.state~=state or not C_Container or not C_Container.PickupContainerItem
   or not GetCursorInfo or not ClearCursor or not emptyCursor() or p.bankPressed
   or state.inbox and state.inbox.partial then return end
  return personal(p,true)
 end
 local function holding(id)
  local kind,item=GetCursorInfo()
  return not secretItem(kind) and kind=='item' and positive(item) and item==id
 end
 local function transfer(p,run,kind,src,dst,id)
  if run~=p.bankPickup or personal(p,true)~=kind or not ownedTab(BankFrame.BankPanel,kind,src.bag)
   or not unchanged(src.bag,src.slot,id,src.count) or not unchanged(dst.bag,dst.slot,id,dst.count)
   or not emptyCursor() then return end
  local api=C_Container
  run.lifting=true
  if dst.n<src.count then
   if not api.SplitContainerItem then return end
   api.SplitContainerItem(src.bag,src.slot,dst.n)
  else api.PickupContainerItem(src.bag,src.slot) end
  if not holding(id) or run~=p.bankPickup or personal(p,true)~=kind
   or not unchanged(dst.bag,dst.slot,id,dst.count) then return end
  api.PickupContainerItem(dst.bag,dst.slot)
  return emptyCursor()
 end
 -- Run once from the explicit confirm button. The private editor has to
 -- relinquish its bindings before we check the live personal-bank context.
 function P:MoveStock(request)
  local q=request
  if self.tvActionFailed or not self.open or not self.tool or self.tool.stockSession~=q or not self.bankOpen
   or self.bankVisit~=q.visit or self.bankPickup or self.bankStart or self:NativeMenuOpen()
   or not self:ControllerInputStable() or self.voiceCapture or InCombatLockdown()
   or self.searchField and (self.searchField.label~='Bank search' or not self:SearchFieldReady()) then return end
  self:Close()
  local run={deadline=GetTime()+2}
  local function perform()
   local kind=personal(self,true)
   if self.open or not kind or self.bankPickup or self.bankVisit~=q.visit or self.bankStart or self.bankDelay
    or not self:ControllerInputStable() or self:NativeMenuOpen() or not emptyCursor() or not self:ReadPersonalBank()
    or not positive(q.id) or not positive(q.n) or q.n>q.count or not unchanged(q.bag,q.slot,q.id,q.count) then return end
   local bank=self:BankSnapshot()
   if bank.items[q.id]~=q.total or bank.partial or not positive(q.total) then return end
   if q.deposit then
    if q.bag<0 or q.bag>math.min(NUM_BAG_SLOTS or 4,4) or q.n~=q.count or not C_Container.UseContainerItem then return end
    if self.bankVisit~=q.visit or personal(self,true)~=kind or not emptyCursor() then return end
    return C_Container.UseContainerItem(q.bag,q.slot,nil,kind,false)~=false
   end
   local src=bank.locations[q.id]
   if not src or src.slot~=q.slot or src.bag~=q.bag or src.count~=q.count then return end
   local dst=destination(q.id,q.n)
   if not dst or dst.n~=q.n or self.bankVisit~=q.visit then return end
   self.bankPickup=run
   return transfer(self,run,kind,src,dst,q.id)
  end
  local ok,sent=pcall(perform)
  if self.bankPickup==run then self.bankPickup=nil end
  if not ok or not sent then
   if run.lifting and read(holding,q.id) then pcall(ClearCursor) end
   self:VoiceChannelNotice('Move stopped. Check space, the selected stack and bank access.')
   return
  end
  noteTransfer(self,q.id,q.total)
  self:VoiceChannelNotice((q.deposit and 'Deposit' or 'Withdrawal')..' requested. Check your bags.')
 end
 function P:StopBankPickup(note,complete)
  local run=self.bankPickup
  self.bankPickup=nil
  self.bankPrompt=nil
  if run then run.finished=true;run.complete=complete end
  self:ShowBankHint(false,note,run)
 end
 function P:CollectBankCrafts(first)
  local state=preferences(self)
  local run=self.bankPickup
  if first and not run then
   if type(state.bankQueue)~='table' or not next(state.bankQueue) then return end
   if not personal(self,true) or self.bankPressed or self.bankWait and self.bankWait>GetTime() then return end
   local now=read(time)
   local batch,count={},0
   for id,v in pairs(state.bankQueue) do
    if positive(id) and pickupReady(v,now) then
     batch[id]=v.qty;count=count+1
    end
   end
   -- Consume the request once, even if the player closes the bank or
   -- another addon intervenes. Never replay a move on a later visit.
   state.bankQueue=nil
   if count==0 then return end
   run={state=state,batch=batch,count=count,moved=0,deadline=GetTime()+4}
   self.bankPickup=run
   self.bankPrompt=nil
   self:EndBankAssist()
  end
  if not run then return end
  if GetTime()>=run.deadline then return self:StopBankPickup('Transfer unconfirmed. Check your bags.') end
  local kind=pickupContext(self,run,state)
  if not kind or not state.bank or state.bank.partial then
   return self:StopBankPickup('Pickup stopped. Check bags, mail and bank.')
  end
  local list=self:BankCraftList(run.batch)
  if not list or list.matched~=run.count then return self:StopBankPickup('Check your recipes before collecting.') end
  -- Require both halves of the previous move to balance. A second event
  -- for the old inventory is never permission to send the move again.
  if run.expected then
   local last=run.expected
   local r=list.byID[last.id]
   -- Bank slots and carried totals can settle in separate frames. Wait
   -- only for the exact before/after pair, never issue the lift again.
   if r and (r.bags==last.bags or r.bags==last.bags+last.n)
    and (r.bank==last.bank or r.bank==last.bank-last.n)
    and (r.bags==last.bags or r.bank==last.bank) then
    if r.bank==last.bank then state.bank.partial=true end
    self.bankDelay=.25;return
   end
   local matches,locked=unchanged(last.bag,last.slot,last.id,last.count+last.n)
   if r and r.bags==last.bags+last.n and r.bank==last.bank-last.n and locked then
    -- The right item and count are in the right slot. Let WoW unlock
    -- the stack before counting it or moving another ingredient.
    self.bankDelay=.25;return
   end
   if not r or r.bags~=last.bags+last.n or r.bank~=last.bank-last.n or not matches then
    return self:StopBankPickup('Inventory changed. Check your bags.')
   end
   run.moved=run.moved+last.n
   if not run.collected[last.id] then run.names[#run.names+1]=last.id end
   run.collected[last.id]=(run.collected[last.id] or 0)+last.n
   run.expected=nil
  end
  if not run.limit then
   run.limit={};run.total=0;run.collected={};run.names={}
   -- Progress counts everything still needed in bags. Only the stock
   -- confirmed on this first read may be taken from the bank.
   for id,r in pairs(list.byID) do
    run.limit[id]=r.take;run.total=run.total+math.max(0,r.need-r.bags)
   end
  end
  local row=list[1]
  if not row then
   local missing,mail,due=0,0,0
   for _,r in pairs(list.byID) do
    local gap=math.max(0,r.need-r.bags)
    local arrived,waiting=self:AllocateMail(r.mail,r.due,gap)
    mail=mail+arrived+waiting;due=due+waiting
    missing=missing+math.max(0,gap-r.mail)
   end
   local note=run.moved>0 and ('Collected '..run.moved..' from bank') or 'No bank pickup needed'
   if missing>0 and run.moved==0 then note='None available' end
   if mail>0 then note=note..'   '..self:MailBreakdown(mail,due) end
   if missing>0 then note=note..'   Still need '..missing end
   if run.moved>0 and missing==0 and mail==0 then
    local names={}
    for i=1,math.min(2,#run.names) do
     local id=run.names[i]
     names[i]=run.collected[id]..' '..short(list.byID[id].name,#run.names==1 and 28 or 13)
    end
    note='Collected '..run.moved..'   •   '..table.concat(names,', ')
    if #run.names>2 then note=note..'   +'..(#run.names-2)..' more' end
   end
   return self:StopBankPickup(note,missing==0 and mail==0 and run.moved==run.total)
  end
  local id=row.id
  local src=state.bank.locations[id]
  local total=read(C_Item and C_Item.GetItemCount or GetItemCount,id,true,false,false,false)
  if not src or not positive(src.count) or row.take>(run.limit[id] or 0)
   or not validAmount(total) or total~=row.bank+row.bags then
   return self:StopBankPickup('Stock changed. Check your craft list.')
  end
  local dst=destination(id,math.min(src.count,row.take))
  if not dst then return self:StopBankPickup('No bag space. Free a slot and confirm Crafts again.') end
  dst.id=id;dst.bags=row.bags;dst.bank=row.bank
  run.limit[id]=run.limit[id]-dst.n
  run.expected=dst;run.deadline=GetTime()+4
  self:ShowBankHint(false,'Moving '..dst.n..' x '..short(row.name,34),run)
  run.lifting=nil
  local ok,sent=pcall(transfer,self,run,kind,src,dst,id)
  if not ok or not sent then
   if run.lifting and read(holding,id) then pcall(ClearCursor) end
   return self:StopBankPickup('Pickup stopped. Check your bags and bank.')
  end
  noteTransfer(self,id,row.bank)
 end
 local function slot(p,kind)
  if p.ControllerInputStable and not p:ControllerInputStable() then return nil,'busy' end
  kind=kind or personal(p)
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  local nav=SmartNavigation
  if not kind or not mgr or not mgr.isUIFocused or not nav or nav.bindingActive==false or nav.isCursorSuspended
   or nav.IsCursorHidden and nav:IsCursorHidden() or nav.GetAlpha and nav:GetAlpha()==0
   or not C_Container or not C_Container.UseContainerItem then return nil,'focus' end
  if CursorHasItem and CursorHasItem() or GetCursorInfo and GetCursorInfo() or SpellIsTargeting and SpellIsTargeting()
   or IsShiftKeyDown and IsShiftKeyDown() or IsControlKeyDown and IsControlKeyDown() or IsAltKeyDown and IsAltKeyDown()
   or IsKeyDown and (IsKeyDown('PADLTRIGGER') or IsKeyDown('PADRTRIGGER')) then return nil,'busy' end
  local b
  if nav.GetCurrentButton then b=nav:GetCurrentButton() else b=nav.currentButton end
  if secretItem(b) or not auctionVisible(b) or b.blockSmartNavClick or not b.GetParent
   or b.IsEnabled and not b:IsEnabled() then return nil,'button' end
  local panel,parent=BankFrame.BankPanel,b:GetParent()
  local bag,i,deposit
  if parent==panel and b.GetBankTabID and b.GetContainerSlotID and b.GetBankType then
   if not b.isInitialized or b:GetBankType()~=kind then return nil,'panel' end
   bag,i=b:GetBankTabID(),b:GetContainerSlotID()
   if not ownedTab(panel,kind,bag) then return nil,'tab' end
  else
   local grid=carried(b,parent)
   if not grid then return nil,'other' end
   parent=grid
   if not C_Bank or not C_Bank.CanUseBank then return nil,'access' end
   bag,i,deposit=b:GetBagID(),b:GetID(),true
   if not validAmount(bag) or bag>(NUM_BAG_SLOTS or 4) then return nil,'bag' end
   if b.GetSlotAndBagID then
    local index,container=b:GetSlotAndBagID()
    if index~=i or container~=bag then return nil,'updating' end
   end
  end
  local size=read(C_Container.GetContainerNumSlots,bag)
  if not positive(i) or not positive(size) or i>size then return nil,'slot' end
  local info=C_Container.GetContainerItemInfo(bag,i)
  if secretItem(info) or not info or not positive(info.itemID) or not positive(info.stackCount)
   or secretItem(info.isLocked) or info.isLocked or secretItem(info.isFiltered) or info.isFiltered then return nil,'empty-or-locked' end
  if not deposit and (secretItem(b.itemInfo) or not b.itemInfo or secretItem(b.itemInfo.itemID) or secretItem(b.itemInfo.stackCount)
   or b.itemInfo.itemID~=info.itemID or b.itemInfo.stackCount~=info.stackCount) then return nil,'updating' end
  return {button=b,panel=parent,bag=bag,slot=i,id=info.itemID,count=info.stackCount,deposit=deposit,kind=kind}
 end
 local function matches(a,b)
  return a and b and a.button==b.button and a.panel==b.panel and a.bag==b.bag and a.slot==b.slot and a.id==b.id and a.count==b.count
   and a.deposit==b.deposit and a.kind==b.kind
 end
 local function free(p)
  local v=p.db.voiceOptions
  if p:ControllerOpenBinding()=='PAD3' or v and v.enabled and p:VoicePadButton(v.pad)=='PAD3' then return false end
  local action=GetBindingAction('PAD3',true)
  -- Forever's UI fallthrough catcher can bind the face buttons to an empty click.
  if action=='CLICK :LeftButton' or action=='CLICK :' or action=='CLICK '
   or action=='CLICK InputFunctionBindingButton_PAD3:LeftButton' or action=='CLICK InputFunctionBindingButton_PAD3:'
   or action=='CLICK InputFunctionBindingButton_PAD3' then return 'native' end
  if action=='CLICK PadChatBankToBags:LeftButton' or action=='CLICK PadChatBankToBags:'
   or action=='CLICK PadChatBankToBags' or action=='PadChatBankToBags' then return 'ours' end
  if not action or action=='' or action==GetBindingAction('PAD3',false)
   and not action:match('^CLICK ') and not action:match('^PADCHAT_') then return 'base' end
 end
 function P:EndBankAssist()
  self.bankBindingPanel=nil;self.bankBindingSeen=nil
  self.bankPressed=nil;self.bankFocus=nil;self.bankNext=nil;self.bankDrawn=nil;self.bankDrawnSlot=nil
  if self.bankCard then self.bankCard:Hide() end
  if self.bankBound and not InCombatLockdown() then
   self.bankBound=nil
   if not pcall(ClearOverrideBindings,self.bankOwner) then self.bankBound=true end
  end
 end
 local function click(_,mouse,down)
  if mouse~='LeftButton' or not P.bankBound or P.bankPickup then return end
  local before=P.bankPressed
  local current=read(slot,P)
  P.bankPressed=nil
  local binding=read(free,P)
  if not current or not binding or P.bankBindingSeen=='ours' and binding~='ours' then return end
  -- The arrow can move from the bank to a bag between two display updates.
  -- Accept a fresh down on the live bag slot, then match it again on release.
  if down and current.deposit and not before and not matches(P.bankFocus,current) then
   if P.bankWait and GetTime()<P.bankWait and matches(P.bankWaitSlot,current) then return end
   if P.bankFocus and P.bankFocus.button==current.button then return end
   P.bankFocus=current;P.bankBindingPanel=current.panel
  end
  if not matches(P.bankFocus,current) then return end
  if current.deposit and not P.db.detailDisabled then P.db.bankDepositStep=down and 'pressed' or 'released' end
  if down then P.bankPressed=before or current;return end
  if not matches(before,current) then return end
  P.bankFocus=nil;P.bankWait=GetTime()+.35;P.bankWaitSlot=current
  -- One explicit click, one normal bank transfer. Never pick up, split,
  -- choose a destination or retry from a timer.
  local ok,result
  if current.deposit then
   ok,result=pcall(C_Container.UseContainerItem,current.bag,current.slot,nil,current.kind,false)
   if not P.db.detailDisabled then P.db.bankDepositStep=ok and result~=false and 'requested' or 'refused' end
  else
   ok,result=pcall(C_Container.UseContainerItem,current.bag,current.slot)
  end
  if ok and result~=false then noteTransfer(P,current.id)
  else P:VoiceChannelNotice('Could not move that stack. Check space and bank access.') end
 end
 local function bind(p,target)
  if not p.bankOwner then
   local owner=p.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
   owner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
   RegisterStateDriver(owner,'combat','[combat] active; inactive')
   p.bankOwner=owner
   local button=p.NewFrame('Button','PadChatBankToBags')
   button:RegisterForClicks('AnyDown','AnyUp')
   button:SetScript('OnClick',click)
   p.bankMoveButton=button
  end
  if p.bankBound then ClearOverrideBindings(p.bankOwner) end
  p.bankBound=true
  SetOverrideBindingClick(p.bankOwner,true,'PAD3','PadChatBankToBags','LeftButton')
  p.bankBindingPanel=target.panel
  p.bankBindingSeen=free(p)
 end
 local function drawCard(p,target)
  local plan=p.bankCrafts
  local count=plan and #plan or 0
  -- A deposit is a direct shortcut. Only retain related crafting advice.
  if target and target.deposit and p.bankBound and not (plan and plan.byID[target.id]) then target=nil end
  if not target and count==0 then
   if p.bankCard then p.bankCard:Hide() end
   return
  end
  local f=p.bankCard
  if not f then
   f=p.NewFrame('Frame',nil,UIParent);p.bankCard=f
   p:WindowGrip(f,'bank',344,29)
   f:Hide();f:EnableMouse(false);f:SetFrameStrata('DIALOG')
   f.rows={}
  end
  p:NoticeSkin(f,'bank')
  local n=0
  local function line(text,r,g,b)
   n=n+1
   if not f.rows[n] then f.rows[n]=singleLine(toolText(f,14,8+24*(n-1),322,24,16,'LEFT')) end
   local row=f.rows[n]
   row:SetTextColor(r or 1,g or .85,b or .46);fit(row,text,322);row:Show()
  end
  local selected=target and plan and plan.byID[target.id]
  if target then
   if not target.deposit or not p.bankBound then
    local label=p:PadGlyph('PAD3',p:ControllerBindingMode()=='sony' and 'Square' or 'X')
    if p.bankBound then line(label..'   Move stack to bags    x'..target.count)
    else line(label..'   Assigned elsewhere') end
   end
   line(itemName(target.id) or ('Item '..target.id),1,1,1)
   if selected and selected.mail then
    local delivery,due=p:MailBreakdown(selected.mail,selected.due,math.max(0,selected.need-selected.bags))
    line('Plan '..selected.need..'     Bags '..selected.bags..(delivery~='' and '     '..delivery or ''),.8,.87,1)
    if target.deposit and selected.need>selected.mail then
     local keep=math.min(selected.bags,selected.need-selected.mail)
     line('Keep '..keep..' in bags for crafting',.5,1,.65)
     local spare=selected.bags-keep
     if target.count>spare then
      line(spare>0 and ('Split off '..spare..' to bank only spare items') or 'Moving this stack leaves a shortage',1,.69,.32)
     else line('Spare in bags   '..spare,.65,1,.75) end
    end
    if selected.take>0 then
     local shortfall=selected.need-selected.bags-selected.mail-selected.take
     line('Take '..selected.take..' from bank'..(shortfall>0 and '    Still need '..shortfall or ''),.5,1,.65)
     if not target.deposit and p.bankBound then
      if target.count>selected.take then
       line('Whole stack adds '..(target.count-selected.take)..' extra. Split for exact.',1,.78,.36)
      elseif target.count<selected.take then
       line('After this stack, take '..(selected.take-target.count)..' more',.8,.87,1)
      end
     end
     for i,use in ipairs(selected.uses) do
      if i>3 then line('+'..(#selected.uses-3)..' more recipes');break end
      line(use.qty..'   '..use.name,1,1,1)
     end
    elseif selected.bags+selected.mail>=selected.need then line(due>0 and 'Waiting for delivery' or delivery=='' and 'Covered by bags' or 'Covered by bags and mail',.5,1,.65) end
   elseif plan and not selected then line('Not on your craft list',.8,.87,1) end
  end
  local remaining=count-(selected and selected.take>0 and 1 or 0)
  if remaining>0 then
   line('Craft list   /   Collect from bank')
   local shown=0
   for _,v in ipairs(plan) do
    if v~=selected then
     if shown>=5 then line('+'..(remaining-shown)..' more materials');break end
     local bank=preferences(p).bank
     local loc=bank and type(bank.locations)=='table' and bank.locations[v.id]
     local place=type(loc)=='table' and safe(loc.where) and positive(loc.slot) and (loc.where..' #'..loc.slot..(loc.more and '+' or ''))
     line(v.take..'   '..v.name..(place and ('   '..place) or ''),1,1,1);shown=shown+1
    end
   end
  end
  for i=n+1,#f.rows do f.rows[i]:Hide() end
  f:SetSize(350,16+n*24)
  if p:PositionWindow(f,'bank',350,16+n*24,1) then f:Show();return end
  local right=BankFrame.GetRight and BankFrame:GetRight()
  local scale=right and BankFrame:GetEffectiveScale()/UIParent:GetEffectiveScale()
  f:ClearAllPoints()
  if right and right*scale+416<=UIParent:GetWidth() then
   f:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',right*scale+56,math.min(UIParent:GetHeight()-8,BankFrame:GetTop()*scale))
  else f:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-12,-80) end
  f:Show()
 end
 function P:BankAssist()
  if self.bankPickup then return end
  local now=GetTime()
  if self.bankNext and now<self.bankNext then return end
  self.bankStep='context'
  local kind=personal(self)
  if not kind then
   self:EndBankAssist();self.bankNext=now+.1;return
  end
  self.bankStep='selection'
  local target,reason=slot(self,kind)
  local available=target and free(self)
  self.db.bankAssistStatus=reason or (not available and 'binding') or (target.deposit and 'deposit' or 'withdraw')
   if target and target.deposit and not self.db.detailDisabled then
    self.db.bankDepositBinding=available or 'conflict'
   end
  if not available then
   if self.bankBound or self.bankFocus then self:EndBankAssist() end
  else
   if not matches(self.bankFocus,target) then self.bankPressed=nil end
   self.bankFocus=target
   self.bankStep='binding'
   -- Bag focus and footer refreshes can install a new priority binding
   -- over ours. Refresh once per change, never while Square is held.
   if not self.bankBound or self.bankBindingPanel~=target.panel
    or available~='ours' and available~=self.bankBindingSeen then
    if self.bankPressed or IsKeyDown and IsKeyDown('PAD3') then return self:EndBankAssist() end
    bind(self,target)
   else
    self.bankBindingSeen=available
   end
   if not self.bankBound or self.tvActionFailed then return self:EndBankAssist() end
   -- Suppress repeated taps on the same source while the inventory updates.
   -- A new press on the opposite side is an independent transfer.
   if self.bankWait and now<self.bankWait and matches(self.bankWaitSlot,target) then self.bankFocus=nil end
  end
  self.bankNext=now+.04
  self.bankStep='prompt'
  if self.bankDrawnBound~=self.bankBound or self.bankDrawn~=self.bankCrafts or not (matches(self.bankDrawnSlot,target) or not self.bankDrawnSlot and not target) then
   if not pcall(drawCard,self,target) and self.bankCard then self.bankCard:Hide() end
   self.bankDrawn,self.bankDrawnSlot,self.bankDrawnBound=self.bankCrafts,target,self.bankBound
  end
  self.bankFaultCount=0
  if target then self.db.bankAssistLastStack=self.db.bankAssistStatus end
 end
end
