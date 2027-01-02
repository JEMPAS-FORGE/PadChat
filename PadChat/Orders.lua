-- Commodity quantity, quote ownership and explicit confirmation.
local _,P=...
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,marketOK,priceText,freshListing=auctionBrowseModule.validAmount,auctionBrowseModule.marketOK,auctionBrowseModule.priceText,auctionBrowseModule.freshListing
local matches=auctionBrowseModule.matches
local toolsModule=P.toolModules.tools
local secretItem,toolText,marketSummary,coins=toolsModule.secretItem,toolsModule.toolText,toolsModule.marketSummary,toolsModule.coins
local short,nextMaterial=toolsModule.short,toolsModule.nextMaterial

-- The commodity quote belongs to the whole client. Never reuse a quote
-- after another buyer starts one, after a UI handoff, or after a timeout.
do
 local ours,watching
 -- A visit can end between Confirm and the server result. Late events
 -- have no order ID. Never turn an unconfirmed amount into stock or a
 -- receipt. A new visit does not make it safe to spend again immediately.
 -- GetTime is monotonic for a live visit. Only use saved wall time to
 -- reconstruct the remaining interval on a reload or character change.
 local owner,unsettled
 local function guards(p)
  local state=p:FlipPreferences()
  if state~=owner then
   owner,unsettled=state,{}
   local saved=state.checkoutHolds
   state.checkoutHolds=nil
   local wall=time and time()
   if type(saved)=='table' and validAmount(wall) then
    for id,r in pairs(saved) do
     if validAmount(id) and id>0 and type(r)=='table' and validAmount(r.qty) and r.qty>0
      and validAmount(r.at) and r.at<=wall and wall-r.at<30 then
      unsettled[id]={qty=r.qty,at=GetTime()-(wall-r.at)}
      state.checkoutHolds=state.checkoutHolds or {}
      state.checkoutHolds[id]={qty=r.qty,at=r.at}
     end
    end
   end
  end
  return state
 end
 local function forget(state,id)
  unsettled[id]=nil
  if state.checkoutHolds then
   state.checkoutHolds[id]=nil
   if not next(state.checkoutHolds) then state.checkoutHolds=nil end
  end
 end
 function P:CheckoutGuard(id)
  local state=guards(self)
  local now=GetTime()
  local other
  for item,r in pairs(unsettled) do
   local elapsed=now-r.at
   if elapsed<0 or elapsed>=30 then forget(state,item)
   elseif item==id then
    return 'Unconfirmed x'..r.qty..'. Check mail and gold. Hold ends in '..math.ceil(30-elapsed)..'s.'
   elseif elapsed<10 then
    other='Previous purchase pending. Wait for the result before buying.'
   end
  end
  return other
 end
 local function needed(job)
  if not job or not validAmount(job.id) or job.id<1 or not validAmount(job.required) or job.required<1 then return end
  job.stock,job.stockKey,job.remaining,job.checkBank=nil,nil,nil,nil
  local ok,n=pcall(C_Item and C_Item.GetItemCount or GetItemCount,job.id,false,false,false,false)
  if ok and validAmount(n) then
   local available,bank,mail,_,age,prior,due=P:Supply(job.id,n,job.required,0,false)
   job.checkBank=prior and available<job.required and prior or nil
   job.remaining=math.max(0,job.required-available)
   job.stockKey=table.concat({job.id,job.required,n,bank,mail,prior or 0},':')
   job.stock=(bank>0 or mail>0 or job.checkBank) and
    ('Bags '..n..'    Bank '..(job.checkBank and '?' or bank..(age and ' ('..age..')' or ''))..(mail>0 and '    '..P:MailBreakdown(mail,due) or ''))
    or ('Required  '..job.required..'       In bags  '..n)
   if not job.checkBank then return job.remaining end
  end
 end
 function P:OrderQuantity(job,row)
  local api=C_AuctionHouse
  if not row or not row.commodity or not job or job.comparison or not api or not hooksecurefunc
   or not api.StartCommoditiesPurchase or not api.ConfirmCommoditiesPurchase or not api.CancelCommoditiesPurchase
   or not GetMoney or self.orderDisabled or self.ordered and self.ordered[job.id] then return end
  if not validAmount(row.quantity) or row.quantity<1 then return end
  if not job.required then
   local id=row.historyID
   if job.ingredient or not job.received or not validAmount(id) or id<1 or job.id and job.id~=id
    or not row.stamp or not validAmount(row.minimum) or row.minimum<1 or self.ordered and self.ordered[id] then return end
   -- A finished item or plain Market search has no missing-material count.
   -- Always start at zero. The auction quantity is only an upper bound.
   return nil,math.min(row.quantity,2147483647)
  end
  local q=needed(job)
  if q and q>0 and q<=row.quantity and q<2147483648 then return q end
  -- A ceiling is not a suggested order. Never subtract an unverified bank count.
  if (job.checkBank or q and q>row.quantity) and job.remaining and job.remaining>0 then
   return nil,math.min(job.remaining,row.quantity,2147483647)
  end
 end
 local function quantityMatches(o)
  if o.job.search then
   return o.job.search.received and o.job.id==o.job.choice.historyID and o.job.choice.stamp==o.manualKey
    and o.qty>0 and o.qty<=o.limit and o.limit<=o.job.choice.quantity
  end
  local q=needed(o.job)
  if not o.manualKey then return q==o.qty end
  return o.job.stockKey==o.manualKey and o.qty>0 and o.qty<=o.limit and o.qty<=o.job.remaining
 end
 local function available(p,f)
  return not p.controllerHandoff and not p.tvActionFailed and not p.uxModal
   and f and p.yieldAuctionField~=f and marketOK(p,f)
 end
 local function valid(p,o)
  local f=p.searchField
  return p.order==o and p.tool and p.tool.order==o and f==o.field and available(p,f)
   and (not GetCurrentKeyBoardFocus() or GetCurrentKeyBoardFocus()==f.box) and f.job==(o.job.search or o.job) and f.auctionVisit==p.auctionVisit
   and not o.foreign and not p.orderDisabled and quantityMatches(o)
 end
 local function release(o)
  if not o.owns or o.foreign then return end
  o.owns=false
  pcall(C_AuctionHouse.CancelCommoditiesPurchase)
 end
 function P:EndOrder()
  local o=self.order
  self.order=nil
  if o then release(o) end
 end
 local function display(p,o,state,message)
  if p.order~=o or not p.tool or p.tool.order~=o then return end
  o.state=state;o.message=message
  local t=p.tool
  t.index=1;t.armBuy=nil;t.items={{label=state=='pending' and 'Waiting for purchase...' or o.job.recipeName and 'Back to ingredients' or 'Back to results'}}
  if state=='done' then
   local nextRow=nextMaterial(p,t)
   if nextRow then
    t.items[2]={label='Next material    '..short(nextRow.label,42),nextID=nextRow.item}
   end
   if o.job.source and o.job.source.auction=='ahList' then t.items[1].label='Back to results' end
  elseif state=='ready' then
   t.items[2]={label='Buy '..o.qty..' x '..o.name,price=priceText(o.total)}
  end
  p.repeatAction=nil;p:DrawTools()
 end
 local function fail(p,o,message)
  release(o);display(p,o,'stop',message)
 end
 local function canPay(total)
  local ok,gold=pcall(GetMoney)
  return ok and validAmount(gold) and validAmount(total) and total>0 and gold>=total
 end
 local function timeLeft(o)
  local left=o.deadline-GetTime()
  if (o.state=='ready' or o.checking) and C_AuctionHouse.GetQuoteDurationRemaining then
   local ok,v=pcall(C_AuctionHouse.GetQuoteDurationRemaining)
   if not ok or secretItem(v) or type(v)~='number' or not (v>.25) then return 0 end
   left=math.min(left,v-.25)
  end
  return left
 end
 local function quoteClock(panel,seconds)
  local n=math.ceil(seconds)
  if panel.seconds==n then return end
  panel.seconds=n
  panel.timer:SetText('Price valid for '..n..'s')
  if n<=3 then panel.timer:SetTextColor(1,.64,.41) else panel.timer:SetTextColor(.82,.89,1) end
 end
 local function quantityRows(o)
  return {{label=o.job.recipeName and 'Back to ingredients' or 'Back to results'},
   {label=o.qty>0 and 'Check total for '..o.qty or 'Choose an amount first'}}
 end
 function P:AdjustOrderQuantity(step)
  local o,t=self.order,self.tool
  if not o or o.state~='quantity' or not t or t.order~=o or o.foreign or self.orderDisabled
   or o.field~=self.searchField or o.field.job~=(o.job.search or o.job) or not available(self,o.field) or InCombatLockdown() then return end
  o.qty=step=='max' and o.limit or math.max(0,math.min(o.limit,o.qty+step))
  -- Changing the amount invalidates a press already held over Check total.
  t.items=quantityRows(o);t.armBuy=nil;t.index=1
  self:DrawTools()
 end
 local function drawQuantity(p,panel,o,t,ps)
  panel.title:SetText('Choose how many to buy     /     Up to '..o.limit)
  panel.message:SetText('');panel.total:SetText('')
  panel.note:SetText(o.warning)
  panel.seconds=nil;panel.timer:SetTextColor(.82,.89,1)
  panel.timer:SetText('Check the total first. Only Buy spends gold.')
  if not panel.steps then
   panel.steps={}
   for i,step in ipairs({-10,-1,1,10,'max'}) do
    local b=p.NewFrame('Button',nil,panel)
    b:SetPoint('TOPLEFT',(i-1)*129,-35);b:SetSize(124,32)
    if b.SetHitRectInsets then b:SetHitRectInsets(0,0,-4,-4) end
    b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
    b.text=toolText(b,2,0,120,32,17,'CENTER');b.step=step
    b.text:SetText(step=='max' and 'Max' or step>0 and '+'..step or tostring(step))
    b:SetScript('OnMouseDown',function(btn,key)
     p:BeginListPress(btn,key)
     btn.held=key=='LeftButton' and p.order or nil
    end)
    b:SetScript('OnLeave',p.CancelListPress)
    b:SetScript('OnHide',p.CancelListPress)
    b:SetScript('OnClick',function(btn,key)
     local held=btn.held;btn.held=nil
     if p:EndListPress(btn,key) and key=='LeftButton' and held and held==p.order and btn:IsShown() then
      p:NoteInput(false);p:AdjustOrderQuantity(btn.step)
     end
    end)
    panel.steps[i]=b
   end
  end
  for _,b in ipairs(panel.steps) do b.held=nil;p:PaintKey(b,false,false);b:Show() end
  if p:PadHints() then
   p.hint:SetText(ps and 'Left / Right   ±1       L2 / R2   ±10       Triangle   Max' or 'Left / Right   ±1       LT / RT   ±10       Y   Max')
   p.hint2:SetText((t.index==2 and t.armBuy and '' or 'Down then ')..(ps and 'Cross   Check total       Circle   Back' or 'A   Check total       B   Back'))
  else
   p.hint:SetText('Use the buttons to adjust the quantity, then click Check total.')
   p.hint2:SetText('')
  end
  p.keyboardHint:SetText(o.job.checkBank and 'Recheck your bank first if unsure.' or '')
 end
 function P:OrderHints(t,ps)
  local o=self.order
  if not o then return end
  local ready=o.state=='ready'
  local pending=o.state=='pending'
  self.toolHeader:Hide()
  self.channel:SetText(ready and 'Auction House  /  Review' or 'Auction House  /  Order')
  marketSummary(self,o.art,o.name,o.stock or o.job.stock or 'Check your inventory',
   ready and 'To buy' or 'Quantity',tostring(o.qty))
  local panel=self.quotePanel
  if not panel then
   panel=self.NewFrame('Frame',nil,self.frame);self.quotePanel=panel
   panel:SetPoint('TOPLEFT',70,-170);panel:SetSize(640,133)
   panel.title=toolText(panel,0,0,640,26,17,'CENTER')
   panel.title:SetTextColor(.89,.92,1)
   panel.total=toolText(panel,0,27,640,48,32,'CENTER')
   panel.total:SetTextColor(1,.84,.41)
   panel.note=toolText(panel,0,76,640,29,17,'CENTER')
   panel.note:SetTextColor(1,.70,.45)
   panel.timer=toolText(panel,0,106,640,26,16,'CENTER')
   panel.message=toolText(panel,0,28,640,94,20,'CENTER')
   panel.message:SetTextColor(1,.89,.65)
  end
  panel:Show()
  if o.state=='quantity' then drawQuantity(self,panel,o,t,ps);return end
  if panel.steps then for _,b in ipairs(panel.steps) do b.held=nil;b:Hide() end end
  panel.title:SetText(ready and 'Order total' or pending and 'Purchase pending' or o.state=='done' and 'Order complete' or o.state=='pricing' and 'Price check' or 'Check your order')
  local done=o.state=='done'
  panel.total:SetText((ready or done) and coins(o.total,' ',22) or '')
  local extra=ready and o.total-o.minimum*o.qty
  panel.note:SetText(extra and extra>0 and (priceText(extra)..' above the lowest price × '..o.qty)
   or ready and self:PriceContext(o.job.id,math.floor(o.total/o.qty+.5)) or '')
  if done then panel.note:SetText('Bought '..o.qty..' x '..short(o.name,36)) end
  panel.message:SetText((ready or done) and '' or o.message)
  if ready then quoteClock(panel,math.max(0,timeLeft(o)))
  else panel.seconds=nil;panel.timer:SetText(done and 'Collect your purchase from the mailbox.' or '') end
  if done then panel.timer:SetTextColor(.65,1,.82) end
  local select=self:PadGlyph('PAD1',ps and 'Cross' or 'A')
  local back=self:PadGlyph('PAD2',ps and 'Circle' or 'B')
  self.hint:SetText(ready and (t.index==2 and t.armBuy and select..'   Confirm purchase' or 'D-pad Down   Select Buy') or '')
  if o.job.recipeName then
   self.channel:SetText('Market  /  '..short(o.job.recipeName,30))
  end
  if done and o.job.source and (o.job.source.auction=='ahList' or o.job.recipeName) and not o.foreign then
   local row=nextMaterial(self,t)
   self.hint:SetText((ps and 'R1' or 'RB')..(row and '   Next material    '..short(row.label,32)
    or o.job.recipeName and '   Return to recipe' or '   Shopping List'))
  end
  self.hint2:SetText(pending and 'Wait for WoW before trying again.' or back..(o.job.recipeName and '   Back to ingredients' or '   Back to results'))
  if not self:PadHints() and not pending then
   self.hint:SetText(ready and 'Click Buy to confirm the price shown.' or '')
   self.hint2:SetText(o.state=='pricing' and 'Click Cancel to stop the price check.'
    or done and t.items[2] and 'Next material highlights the next ingredient without buying it.' or 'Click Back to return.')
  end
  local tip=done and t.items[2] and t.items[2].nextID and self:MarketTip(o,'receipt')
  local plannedOrder=done and not o.foreign and (o.job.recipeName or o.job.source and o.job.source.auction=='ahList')
  self.keyboardHint:SetText(ready and 'Confirming spends gold. Collect your items from the mailbox.'
   or tip and 'Review each new price. Moving to the next ingredient spends nothing.'
   or plannedOrder and 'Purchases count towards supplies. Planned craft quantities stay the same.' or '')
 end
 function P:CheckPlanPrice(t,manual)
  local f=self.searchField
  local row=t.items[t.index]
  local job=t.job
  if manual then
   if self.order~=manual or not self.tool or self.tool.order~=manual or manual.results~=t
    or manual.state~='quantity' or manual.foreign or manual.field~=f then return true end
  elseif self.tool~=t or self.order then return true end
  local function stop(message)
   if manual then fail(self,manual,message)
   else t.notice=message;self:DrawTools() end
   return true
  end
  if not job or not available(self,f) or f.job~=job then return true end
  if not row or not row.commodity then return stop('Single listings are view only. Close PadChat and select the item in WoW.') end
  local direct=not job.required and not job.ingredient and not job.comparison
  if not direct and not job.required then return stop('Choose a specific material before checking the total.') end
  if self.ordered and self.ordered[job.id or row.historyID] then
   return stop('Already submitted this visit. Check your mail before buying more.')
  end
  local guard=self:CheckoutGuard(job.id or row.historyID)
  if guard then
   if not manual then t.waitForCheckout={item=job.id or row.historyID,notice=guard} end
   return stop(guard)
  end
  if self.orderDisabled then return stop('Purchases paused. Reload the UI outside combat.') end
  local qty,limit=self:OrderQuantity(job,row)
  if direct then
   if not limit or not job.received or f.resultJump~=job or f.auctionVisit~=self.auctionVisit then
    return stop('Cannot verify this listing. Refresh prices and try again.')
   end
   -- Pin only the chosen row. A multi-item search must remain unchanged
   -- when the player backs out, refreshes, or chooses a different result.
   if manual and (manual.job.search~=job or manual.job.choice~=row or manual.job.id~=row.historyID) then
    return stop('Selection changed. Check the item again.')
   end
   job=manual and manual.job or {search=job,choice=row,id=row.historyID,text=row.label,stockKey=row.stamp,
    stock=row.quantity..' listed     From '..priceText(row.minimum)..' each'}
  end
  if manual then
   if not limit or limit~=manual.limit or manual.manualKey~=job.stockKey or manual.qty<1 or manual.qty>limit then
    return stop('Stock changed. Check the quantity again.')
   end
   qty=manual.qty
  elseif not qty and not limit then
   if needed(job)==0 then return stop('Already covered. Check bags, bank and mail.') end
   return stop('Quantity unavailable. Refresh before choosing.')
  elseif qty~=t.need or limit~=t.manualLimit then
   return stop('Quantity changed. Check the updated amount.')
  end
  if GetCurrentKeyBoardFocus() and GetCurrentKeyBoardFocus()~=f.box then return true end
  local ok,item=pcall(freshListing,row)
  local infoOK,info=pcall(function() return C_AuctionHouse.GetItemKeyInfo(item.itemKey) end)
  if not ok or not item or not infoOK or secretItem(info) or not info or secretItem(info.isCommodity)
   or info.isCommodity~=true or item.itemKey.itemID~=job.id
   or direct and not matches(job.search,item.itemKey,row.label) then
   return stop('Price or quantity changed. Refresh before choosing.')
  end
  if not manual and limit then
   local o={state='quantity',qty=0,limit=limit,manualKey=job.stockKey,results=t,job=job,field=f,
    name=row.label,art=row.result,stock=job.stock,warning=direct and 'Choose a quantity for this item.' or job.checkBank and
     ('Last bank count '..job.checkBank..' is unverified.') or 'Fewer listed than required.'}
   self.order=o
   self:Tools('Choose quantity',quantityRows(o),false,nil,'ahOrder')
   if not self.tool or self.tool.auction~='ahOrder' or self.order~=o then self:EndOrder();return true end
   self.tool.order=o
   self:TraceAuctionField('plan-quantity')
   return true
  end
  local api=C_AuctionHouse
  if api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then
   if manual then manual.warning='Auction House busy. Try again shortly.';self:DrawTools();return true end
   return stop('Auction House busy. Try again shortly.')
  end
  if not watching then
   watching=pcall(hooksecurefunc,api,'StartCommoditiesPurchase',function()
    local active=P.order
    if active and active~=ours then active.foreign=true;active.owns=false end
   end)
   if not watching then self.orderDisabled=true;return stop('Price checks unavailable. Reload the UI outside combat.') end
  end
  local o={job=job,field=f,name=row.label,art=row.result,qty=qty,minimum=row.minimum,state='pricing',deadline=GetTime()+6,
   manualKey=manual and manual.manualKey,limit=manual and manual.limit,stock=manual and manual.stock,
   message='Checking the total for '..qty..' x '..row.label..'...'}
  self.order=o
  self:Tools(direct and 'Item price' or 'Planned materials',{{label='Cancel price check'}},false,nil,'ahOrder')
  if not self.tool or self.tool.auction~='ahOrder' or self.tool.order or self.order~=o then self:EndOrder();return true end
  self.tool.order=o
  if not valid(self,o) then self:EndOrder();self:CloseTools();return true end
  self:TraceAuctionField('plan-quote')
  ours=o;o.owns=true
  local sent,value=pcall(api.StartCommoditiesPurchase,job.id,qty)
  ours=nil
  if not sent or value==false then o.owns=false;fail(self,o,'Could not request a price. Try again later.') end
  return true
 end
 function P:OrderEvent(event,unit,total)
  local o=self.order
  if not o then return end
  if event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='GAME_PAD_DISCONNECTED'
   or event=='PLAYER_REGEN_DISABLED' or event=='TRADE_SHOW' or event=='AUCTION_HOUSE_CLOSED' then
   if (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and not secretItem(unit) then
    if unit==self.name then self.orderDisabled=true
    elseif o.state=='quantity' and type(unit)=='string' and unit~='' and unit~='UNKNOWN' and unit~='<unknown>' then
     -- No quote exists yet. Events clears the held press. A fresh input
     -- can adjust this draft, with stock and listing rechecked before price.
     -- Never clear a prior invalidation or revive an interrupted quote.
     return
    end
   end
   o.foreign=true;return
  end
  if o.checking and (event=='COMMODITY_PRICE_UPDATED' or event=='COMMODITY_PRICE_UNAVAILABLE'
   or event=='COMMODITY_PURCHASE_SUCCEEDED' or event=='COMMODITY_PURCHASE_FAILED') then
   o.foreign=true;return
  end
  if o.state=='pending' then
   if event=='COMMODITY_PURCHASE_SUCCEEDED' then
    if o.foreign then display(self,o,'stop','Purchase status unknown. Check your mail.');return end
    forget(guards(self),o.job.id)
    if self.ordered and self.ordered[o.job.id] then self.ordered[o.job.id].confirmed=true end
    pcall(self.SaveOrderReceipt,self,o)
    display(self,o,'done','Purchase reported. Check your mail.')
   elseif event=='COMMODITY_PURCHASE_FAILED' then
    if o.foreign then display(self,o,'stop','Purchase status unknown. Check your mail.');return end
    forget(guards(self),o.job.id)
    if self.ordered then self.ordered[o.job.id]=nil end
    display(self,o,'stop','Purchase failed. Refresh prices before trying again.')
   end
   return
  end
  if o.state~='pricing' and o.state~='ready' then return end
  if event=='COMMODITY_PRICE_UPDATED' then
   if not valid(self,o) or o.state~='pricing' or timeLeft(o)<=0
    or not validAmount(unit) or unit==0 or not validAmount(total) or total==0 then
    fail(self,o,'Quote changed. Check the price again.');return
   end
   if not canPay(total) then fail(self,o,'Check your gold. Total  '..priceText(total));return end
   o.total=total;o.deadline=GetTime()+12
   local higher=total>o.minimum*o.qty
   display(self,o,'ready',(higher and '|cffff9944Above listed minimum|r     ' or '')..'Total  '..priceText(total))
  elseif event=='COMMODITY_PRICE_UNAVAILABLE' then fail(self,o,'Price unavailable. Refresh listings.')
  elseif event=='COMMODITY_PURCHASE_SUCCEEDED' or event=='COMMODITY_PURCHASE_FAILED' then o.foreign=true end
 end
 function P:PollOrder()
  local o=self.order
  if o.state=='quantity' and o.foreign then
   display(self,o,'stop','Quantity entry interrupted. Go back and select the item again.')
  elseif o.state=='pending' then
   if GetTime()>=o.deadline then display(self,o,'stop','Purchase status unknown. Check your mail before retrying.') end
  elseif o.state=='pricing' or o.state=='ready' then
   if not valid(self,o) then fail(self,o,'Selection changed. Check the price again.')
   else
    local remaining=timeLeft(o)
    if remaining<=0 then fail(self,o,'Quote expired. Check the price again.')
    elseif o.state=='ready' and self.quotePanel then quoteClock(self.quotePanel,remaining) end
   end
  end
 end
 -- After a reported purchase only. Rebuild the list before highlighting
 -- another row. Never fetch prices or request a quote from this shortcut.
 function P:ReturnToMaterials()
  local o,t=self.order,self.tool
  if not o or not t or t.order~=o or o.state~='done' or o.foreign or self.orderDisabled
   or o.field~=self.searchField or o.field.job~=o.job or not marketOK(self,o.field)
   or o.field.auctionVisit~=self.auctionVisit or InCombatLockdown() or self:StudioModal()
   or not o.job.source or not (o.job.source.auction=='ahList' or o.job.recipeName and o.job.source.book) or not self.ordered
   or not self.ordered[o.job.id] or not self.ordered[o.job.id].confirmed then return end
  local nextRow=nextMaterial(self,t)
  if (nextRow and nextRow.item)~=(t.items[2] and t.items[2].nextID) then return end
  self:MarketBack(o.field,o.job,nextRow and nextRow.item)
 end
 function P:OrderBack()
  local o=self.order
  if not o or o.state=='pending' then return end
  self:EndOrder()
  if o.job.recipeName and self.searchField==o.field and marketOK(self,o.field) then self:MarketBack(o.field,o.job)
  elseif self.searchField==o.field and marketOK(self,o.field) then self:AuctionList('ahResults')
  else self:Close() end
 end
 -- Called only by a paired button press/release on the same visible row.
 function P:OrderPress(index,pressed)
  local o,t=self.order,self.tool
  if not o or not t or t.order~=o or not pressed or pressed~=t.items[index] then return end
  if index==1 then self:OrderBack();return end
  if index==2 and o.state=='done' and pressed.nextID then return self:ReturnToMaterials() end
  if o.state=='quantity' then
   if index==2 and t.index==2 and o.qty>0 and self.frame:IsVisible() then self:CheckPlanPrice(o.results,o) end
   return
  end
  if index~=2 or t.index~=2 or o.state~='ready' or not o.owns or not self.frame:IsVisible() then return end
  if not valid(self,o) or timeLeft(o)<=0 or not canPay(o.total) then
   fail(self,o,'Quote no longer valid. Check the price again.');return
  end
  self.ordered=self.ordered or {}
  if self.ordered[o.job.id] then return end
  -- A redraw can run other callbacks. Keep the original quote clock and
  -- ownership until the screen, amount and quote have all been rechecked.
  local id,qty,total,visit=o.job.id,o.qty,o.total,self.auctionVisit
  o.checking=true
  display(self,o,'pending','Submitting this purchase once...')
  if self.order~=o or self.tool~=t then return end
  if o.state~='pending' or not self.frame:IsVisible() or self.auctionVisit~=visit
   or o.job.id~=id or o.qty~=qty or o.total~=total or not valid(self,o)
   or not canPay(total) or timeLeft(o)<=0 or o.foreign or not o.owns or self.ordered[id] then
   o.checking=nil
   fail(self,o,'Quote no longer valid. Check the price again.');return
  end
  self.ordered[id]={qty=qty}
  local state=guards(self)
  unsettled[id]={qty=qty,at=GetTime()}
  local wall=time and time()
  if validAmount(wall) then
   state.checkoutHolds=state.checkoutHolds or {}
   state.checkoutHolds[id]={qty=qty,at=wall}
  end
  o.checking=nil;o.owns=false;o.deadline=GetTime()+10
  local ok,value=pcall(C_AuctionHouse.ConfirmCommoditiesPurchase,id,qty)
  self:TraceAuctionField('plan-confirm')
  if not ok or value==false then display(self,o,'stop','Purchase not confirmed. Check mail and gold before retrying.') end
 end
end
