-- Character purchases, sale receipts, deposits and realised profit.
local _,P=...
local recipeBookModule=P.toolModules.recipeBook
local positive,library,history,read=recipeBookModule.positive,recipeBookModule.library,recipeBookModule.history,recipeBookModule.read
local preferences,itemName,queuePickup,planned=recipeBookModule.preferences,recipeBookModule.itemName,recipeBookModule.queuePickup,recipeBookModule.planned
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,auctionText,recentSearches=auctionBrowseModule.validAmount,auctionBrowseModule.auctionText,auctionBrowseModule.recentSearches
local pricesModule=P.toolModules.prices
local ingredients=pricesModule.ingredients
local toolsModule=P.toolModules.tools
local secretItem,coins,sameSlot,bagSlot=toolsModule.secretItem,toolsModule.coins,toolsModule.sameSlot,toolsModule.bagSlot
local marketTab,toolText,marketSummary,fitMoney=toolsModule.marketTab,toolsModule.toolText,toolsModule.marketSummary,toolsModule.fitMoney
local clipped,fit=toolsModule.clipped,toolsModule.fit

-- Passive observations only. An open listing disappearing is not a sale.
local function recentSale(v,now)
 return type(v)=='table' and positive(v.id) and positive(v.qty) and validAmount(v.at)
  and v.at<=now and now-v.at<30*86400
end
local receiptProfits,deposits
-- All history belongs to the current character. Never infer a paid price
-- from a listing, an expired auction or a quote without a success event.
do
 -- A PO belongs to one character. It is local to PadChat and never sent.
 local function numberOrder(state,r)
  if not positive(r.po) then
   state.nextPO=(positive(state.nextPO) and state.nextPO or 0)+1
   r.po=state.nextPO
  end
 end
 local function orderName(n) return string.format('PO-%04d',n) end
 local function references(ids)
  local labels={}
  for i,n in ipairs(ids or {}) do
   if i>3 then labels[i]='+'..(#ids-3)..' more';break end
   labels[i]=orderName(n)
  end
  return table.concat(labels,'  ')
 end
 -- Keep unspent lots separate from the receipts. Split costs by cumulative
 -- copper, so portions always add back to the original amount paid.
 local function stockFor(state,now)
  local lots=type(state.costLots)=='table' and state.costLots or {}
  for i=#lots,1,-1 do
   local v=lots[i]
   if type(v)~='table' or not positive(v.id) or not positive(v.qty)
    or not validAmount(v.used) or v.used>=v.qty or not validAmount(v.at)
    or v.at>now or now-v.at>30*86400 or type(v.orders)~='table'
    or v.total~=nil and not validAmount(v.total) then table.remove(lots,i) end
  end
  state.costLots=lots
  return lots
 end
 local function addLot(lots,id,name,qty,total,at,ids,craft)
  lots[#lots+1]={id=id,name=name,qty=qty,total=total,used=0,at=at,orders=ids,craft=craft}
  if #lots>1000 then table.remove(lots,1) end
 end
 local function allocate(lots,needs,untilTime,requireFull)
  local sum,complete,seen,ids,changes=0,true,{},{},{}
  local crafted=false
  for id,qty in pairs(needs) do
   for _,v in ipairs(lots) do
    if v.id==id and v.at<=untilTime and v.used<v.qty then
     local take=math.min(qty,v.qty-v.used)
     local function share(n) return math.floor(v.total*n/v.qty+.5) end
     if v.total then sum=sum+share(v.used+take)-share(v.used) else complete=false end
     if v.craft=='recipe' then crafted='recipe' elseif v.craft and not crafted then crafted=true end
     for _,po in ipairs(v.orders) do
      if positive(po) and not seen[po] then seen[po]=true;ids[#ids+1]=po end
     end
     changes[v]=take
     qty=qty-take
     if qty==0 then break end
    end
   end
   if qty>0 then complete=false end
  end
  if requireFull and not complete then return end
  for v,take in pairs(changes) do v.used=v.used+take end
  table.sort(ids)
  return complete and sum or nil,ids,crafted
 end
 local function knownRecipe(p,spell,id,name)
  local found
  for _,book in pairs(library(p)) do
   if type(book)=='table' then for _,r in ipairs(book) do
    if type(r)=='table' and (spell and r.id==spell or not spell and
      (id and r.output==id or not id and r.name==name)) then
     if found or type(r.parts)~='table' or not ingredients(r) then return end
     found=r
    end
   end end
  end
  if not found and spell then
   for _,r in ipairs(history(p)) do
    if type(r)=='table' and r.id==spell and type(r.parts)=='table' and ingredients(r) then return r end
   end
  end
  return found
 end
 -- Only a successful player cast with a learned, fixed recipe can make
 -- a batch. Recipes with unknown input prices keep an unpriced lot.
 function P:RecordCraft(unit,cast,spell)
  if not self.db or secretItem(unit) or unit~='player' or not positive(spell)
   or not auctionText(cast) or not auctionText(read(UnitGUID,'player')) or InCombatLockdown() then return end
  -- Skip unrelated casts without scanning large profession books.
  local cache=self.craftSpells
  local books=library(self)
  if not cache or cache.books~=books then
   cache={books=books};self.craftSpells=cache
   for _,book in pairs(books) do
    if type(book)=='table' then for _,known in ipairs(book) do
     if type(known)=='table' and positive(known.id) then cache[known.id]=true end
    end end
   end
  end
  if not cache[spell] and self.viewedRecipe~=spell then return end
  local r=knownRecipe(self,spell)
  if not r then return end
  local state,now=preferences(self),read(time)
  if not validAmount(now) or state.lastCraftCast==cast then return end
  local lots=stockFor(state,now)
  local total,ids=allocate(lots,ingredients(r),now)
  state.lastCraftCast=cast
  local batch=type(state.bankQueue)=='table' and state.bankQueue[spell]
  if type(batch)=='table' and positive(batch.qty) then
   batch.qty=batch.qty-1
   if batch.qty==0 then state.bankQueue[spell]=nil end
  end
  addLot(lots,r.output,itemName(r.output) or r.name,r.yieldMin,total,now,ids,true)
 end
 local function costSale(p,lots,sale)
  -- The expiry date excludes older mail discovered after new purchases.
  local cutoff=math.min(sale.at,sale.expiry-30*86400+90)
  local id=sale.id
  local available=false
  for _,v in ipairs(lots) do
   if v.used<v.qty and v.at<=cutoff and (sale.id and sale.id==v.id or not sale.id and v.name==sale.name) then
    if id and id~=v.id then return end
    id=v.id;available=true
   end
  end
  if available then
   local sum,ids,crafted=allocate(lots,{[id]=sale.qty},cutoff)
   sale.id=id;sale.cost=sum;sale.orders=ids
   if sum then sale.basis=crafted=='recipe' and 'Recipe' or crafted and 'Craft' or 'Purchase' end
   return
  end
  -- A missed craft may be inferred only from a unique recipe and fully
  -- covered paid inputs. Keep this distinct from observed batches.
  local r=knownRecipe(p,nil,id,sale.name)
  if not r then return end
  local n=math.ceil(sale.qty/r.yieldMin)
  local needs=ingredients(r)
  for item,num in pairs(needs) do needs[item]=num*n end
  local cost,ids=allocate(lots,needs,cutoff,true)
  if not cost then return end
  local qty=n*r.yieldMin
  sale.cost=math.floor(cost*sale.qty/qty+.5);sale.orders=ids;sale.basis='Recipe'
  if qty>sale.qty then addLot(lots,r.output,sale.name,qty-sale.qty,cost-sale.cost,cutoff,ids,'recipe') end
 end
 local function ledger(p,now)
  local state=preferences(p)
  local rows=type(state.receipts)=='table' and state.receipts or {}
  for i=#rows,1,-1 do
   local r=rows[i]
   if type(r)~='table' or not validAmount(r.at) or r.at>now or now-r.at>30*86400
     or not positive(r.qty) or not validAmount(r.total) or not validAmount(r.cut)
     or r.cut>r.total or not auctionText(r.name) or not (r.kind=='sold' or r.kind=='buy') then table.remove(rows,i)
   elseif not validAmount(r.cost) then r.cost=nil end
  end
  while #rows>500 do table.remove(rows) end
  for i=#rows,1,-1 do
   if rows[i].kind=='buy' then numberOrder(state,rows[i]) end
  end
  state.receipts=rows
  return rows
 end
 local function namedItem(name)
  local api=C_Item or {}
  local id=read(api.GetItemInfoInstant or GetItemInfoInstant,name)
  if positive(id) and (itemName(id) or ''):lower()==name:lower() then return id end
 end
 local function image(id,fallback)
  local icon=positive(id) and read(C_Item and C_Item.GetItemIconByID,id)
  return {browse=true,icon=positive(icon) and icon~=134400 and icon or fallback or 134939}
 end
 -- Seller mail may have only a name. Resolve artwork from finished items
 -- in this character's books without assigning inferred IDs to receipts.
 local function productIcon(id)
  local api=C_Item or {}
  local icon=read(api.GetItemIconByID,id)
  if positive(icon) and icon~=134400 then return icon end
  local instant=api.GetItemInfoInstant or GetItemInfoInstant
  if instant then
   local ok,item,_,_,_,texture=pcall(instant,id)
   if ok and positive(item) and item==id and positive(texture) and texture~=134400 then return texture end
  end
 end
 local function reportImages(p)
  local names,icons={},{}
  for _,book in pairs(library(p)) do
   if type(book)=='table' then for _,recipe in ipairs(book) do
    if type(recipe)=='table' and positive(recipe.output) and auctionText(recipe.name) then
     local key,id=recipe.name:lower(),recipe.output
     if names[key]==nil then names[key]=id elseif names[key]~=id then names[key]=false end
     if positive(recipe.icon) and recipe.icon~=134400 then icons[id]=recipe.icon end
    end
   end end
  end
  return function(id,name)
   if not positive(id) and auctionText(name) then id=names[name:lower()] end
   if not positive(id) then return image(nil) end
   local icon=productIcon(id) or icons[id]
   return {browse=true,icon=icon or 134939,reportID=id,missingIcon=not icon}
  end
 end
 function P:DecorateSearch(row)
  local name=row.label
  local seen=self.itemHistory and self.itemHistory[name:lower()]
  local id=seen and seen.id or namedItem(name)
  local art=seen and seen.art or image(id)
  if not id and row.material then id=row.material;art=image(id) end
  local n=id and read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
  row.result=art
  row.detail=(row.pinned and 'Pinned' or 'Recent')..(validAmount(n) and '    In bags  '..n or '')
  if seen and seen.at and seen.minimum then
   local mins=math.floor(math.max(0,GetTime()-seen.at)/60)
   row.detail=row.detail..'    '..(mins==0 and 'Just seen' or mins..'m ago')
   row.seen=coins(seen.minimum,' ')
   if seen.qty then row.detail=row.detail..'    '..seen.qty..' listed' end
  elseif not id then row.detail=row.detail..'    Search term' end
 end
 function P:NoteMarketItems(rows)
  self.itemHistory=self.itemHistory or {}
  local stored=self.itemHistory
  local keep={}
  for _,name in ipairs(recentSearches) do keep[name:lower()]=true end
  for _,name in ipairs(self:SearchPins()) do if auctionText(name) then keep[name:lower()]=true end end
  for name in pairs(stored) do if not keep[name] then stored[name]=nil end end
  local seen={}
  for _,r in ipairs(rows) do
   if r.commodity and r.historyID and r.minimum then self:RecordAsk(r.historyID,r.minimum) end
   local name=r.label:lower()
   if keep[name] and r.result and r.result.browse then
    if seen[name] then stored[name]=nil
    else
     local art=r.result
     if not art.icon or art.icon==134400 then art=image(r.historyID) end
     stored[name]={id=r.historyID,art=art,minimum=r.minimum,qty=r.quantity,at=GetTime()}
     seen[name]=true
    end
   end
  end
 end
 -- A verified vendor purchase is already in the bags. No pending mail.
 function P:RecordVendorPurchase(v,n,paid,vendor,at)
  if not self.db or not auctionText(read(UnitGUID,'player')) or not positive(v.id)
   or not positive(n) or not validAmount(paid) or paid==0 or not validAmount(at)
   or not auctionText(v.name) or not auctionText(vendor) then return end
  local state,rows=preferences(self),ledger(self,at)
  local r={kind='buy',id=v.id,name=v.name,qty=n,total=paid,cut=0,at=at,vendor=vendor}
  numberOrder(state,r)
  table.insert(rows,1,r);rows[501]=nil
  addLot(stockFor(state,at),v.id,v.name,n,paid,at,{r.po})
 end
 function P:SaveOrderReceipt(o)
  local now=read(time)
  if o.receipted or not validAmount(now) or not auctionText(read(UnitGUID,'player')) or not positive(o.job.id)
   or not positive(o.qty) or not validAmount(o.total) or o.total==0 then return end
  local rows=ledger(self,now)
  o.receipted=true
  table.insert(rows,1,{kind='buy',id=o.job.id,name=itemName(o.job.id) or o.name or o.job.text,
   qty=o.qty,total=o.total,cut=0,at=now})
  local state=preferences(self)
  numberOrder(state,rows[1])
  -- Keep pending units across visits until the matching items arrive.
  if type(state.waitingMail)~='table' then state.waitingMail={} end
  local previous=state.waitingMail[o.job.id]
  local before=type(previous)=='table' and positive(previous.qty) and validAmount(previous.at) and now>=previous.at and now-previous.at<86400 and previous.qty or 0
  local total
  if before==0 then total=o.total
  elseif validAmount(previous.total) then total=previous.total+o.total end
  local carried=read(C_Item and C_Item.GetItemCount or GetItemCount,o.job.id,false,false,false,false)
  local bags=validAmount(carried) and carried or nil
  -- Collecting an older attachment of the same item does not prove
  -- that this order arrived. Include it in the starting stock.
  local inbox=state.inbox
  if before>0 then bags=previous.bags
  elseif bags and type(inbox)=='table' and type(inbox.items)=='table'
   and validAmount(inbox.at) and now>=inbox.at and now-inbox.at<86400 and positive(inbox.items[o.job.id]) then
   bags=bags+inbox.items[o.job.id]
  end
  state.waitingMail[o.job.id]={qty=before+o.qty,at=now,total=total,bags=bags}
  local recipe=o.job.bankRecipe
  if positive(recipe) then queuePickup(state,recipe,planned(state,recipe) or 1) end
  rows[501]=nil
 end
 -- The owned list alone does not tell us the paid deposit. Read the
 -- displayed amount only. Require both a creation ID and a matching
 -- owned listing before that amount can become a loss.
 function P:ObserveSellDeposit()
  local a=AuctionHouseFrame
  if not self.auctionOpen or not a or InCombatLockdown() or self.tvActionFailed or not a:IsShown() then self.sellPreview=nil;return end
  for _,f in ipairs({a.ItemSellFrame or false,a.CommoditiesSellFrame or false}) do
   if f and f.Deposit and (not f.IsForbidden or not f:IsForbidden()) and f:IsVisible() then
    local item=read(f.GetItem,f)
    local id=not secretItem(item) and item and read(C_Item and C_Item.GetItemID,item)
    local qty=read(f.GetQuantity,f)
    local amount=read(f.Deposit.GetAmount,f.Deposit)
    local price=read(f.GetTotalPrice,f)
    -- A price or duration edit can withdraw the quote while leaving the
    -- same item in place. Only retain the last quote if posting cleared
    -- the item before WoW delivered the new auction ID.
    if positive(id) then
     self.sellPreview=nil
     if positive(qty) and validAmount(amount) and amount>0 and validAmount(price) and price>0 then
      self.sellPreview={id=id,qty=qty,amount=amount,price=price,at=GetTime(),visit=self.auctionVisit}
     end
    end
    return
   end
  end
 end
 deposits=function(state,now)
  if type(state.postDeposits)~='table' then state.postDeposits={} end
  local posts=state.postDeposits
  for id,v in pairs(posts) do
   if not validAmount(id) or type(v)~='table' or not validAmount(v.at) or not positive(v.id) or not positive(v.qty)
    or not validAmount(v.amount) or not validAmount(v.lostAt or v.at)
    or now-(v.lostAt or v.at)>30*86400 then posts[id]=nil end
  end
  return posts
 end
 function P:DepositEvent(event,id)
  local now=read(time)
  if not self.db or not validAmount(id) or id==0 or not validAmount(now) or not auctionText(read(UnitGUID,'player')) then return end
  local state=preferences(self)
  local posts=deposits(state,now)
  local v=posts[id]
  if event=='AUCTION_HOUSE_AUCTION_CREATED' then
   local offer=self.sellPreview;self.sellPreview=nil
   if not v and self.auctionOpen and not self.tvActionFailed and not InCombatLockdown() and offer and offer.visit==self.auctionVisit and GetTime()>=offer.at and GetTime()-offer.at<=2 then
    posts[id]={id=offer.id,qty=offer.qty,amount=offer.amount,price=offer.price,at=now}
   end
  elseif event=='AUCTION_CANCELED' and v and v.confirmed and not v.lostAt then
   v.lostAt=now;v.reason='Cancelled'
  end
 end
 local function expiredReturn(i,now)
  if not GetInboxItem then return end
  local _,_,sender,subject,money,cod,days,n,_,_,_,reply=GetInboxHeaderInfo(i)
  if not auctionText(subject) or not auctionText(sender) or sender~=(AUCTION_HOUSE or 'Auction House')
   or secretItem(reply) or reply or secretItem(n) or n~=1 or not validAmount(money) or money~=0
   or secretItem(cod) or cod and cod~=0 or secretItem(days) or type(days)~='number' or not (days>=0 and days<=30) then return end
  local name,item,_,qty=GetInboxItem(i,1)
  if not auctionText(name) or not positive(item) or not positive(qty) then return end
  local expected=read(string.format,AUCTION_EXPIRED_MAIL_SUBJECT or 'Auction expired: %s',name)
  if not expected or subject:lower()~=expected:lower() then return end
  local age=math.floor((30-days)*86400+.5)
  return {key=item..':'..qty,sent=now-age,age=age}
 end
 -- Compare the elapsed time as well as the inferred delivery time. WoW
 -- can replay the same countdown across many updates of an open mailbox.
 local function anchorReturns(rows,prior)
  if not prior then return end
  -- Work oldest first. Two stale timers can line up exactly with the
  -- next listing in a run of identical posts. Reuse each letter once.
  if #rows>1 then table.sort(rows,function(a,b) return a.age>b.age end) end
  local taken={}
  for _,v in ipairs(rows) do
   local match
   for _,old in ipairs(prior) do
    if not taken[old] then
     if old.age==v.age then match=old;break end
     if old.sent==v.sent then match=old end
    end
   end
   if match then v.sent=match.sent;taken[match]=true end
  end
 end
 local function matchReturns(posts,returns,previous)
  if not next(returns) then return end
  local deadlines={}
  for _,post in pairs(posts) do
   if post.confirmed and validAmount(post.ends) then
    local key=post.id..':'..post.qty
    if returns[key] then
     local times=deadlines[key] or {}
     local group=times[post.ends] or {count=0,exact=true}
     if post.lostAt and post.reason~='Expired' then group.conflict=true end
     group[#group+1]=post
     times[post.ends]=group;deadlines[key]=times
    end
   end
  end
  for key,times in pairs(deadlines) do
   local rows=returns[key]
   anchorReturns(rows,previous and previous[key])
   for _,v in ipairs(rows) do
    local first
    for ending,group in pairs(times) do
     if math.abs(ending-v.sent)<=120 then
      if first then first.close=true;group.close=true else first=group end
     end
    end
    local hit=times[v.sent] or first
    if hit then
     hit.count=hit.count+1
     if not times[v.sent] then hit.exact=false end
    end
   end
   -- A single deadline allows timer rounding. For nearby deadlines,
   -- require a full set of exact, distinct matches in the same scan.
   local complete=true
   for _,group in pairs(times) do
    if group.close and (group.conflict or not group.exact or group.count~=#group) then complete=false end
   end
   for _,group in pairs(times) do
    if not group.conflict and group.count==#group and (not group.close or complete) then
     for _,post in ipairs(group) do
      if not post.lostAt then post.lostAt=post.ends;post.reason='Expired' end
     end
    end
   end
  end
 end
 -- Use the buyer's amount paid, never the asking price. Match distinct
 -- identical messages by multiplicity, including after an inbox refresh.
 local function readInvoice(i,now)
  local kind,name,_,bid,_,deposit,cut,_,_,_,qty=GetInboxInvoiceInfo(i)
  if secretItem(kind) or kind~='buyer' and kind~='seller' or not auctionText(name)
   or not validAmount(bid) or bid==0 or secretItem(qty) or qty~=nil and not positive(qty) then return end
  local _,_,_,_,money,cod,days,attached,_,returned=GetInboxHeaderInfo(i)
  if secretItem(days) or type(days)~='number' or not (days>=0 and days<=31) then return end
  local expiry=now+math.floor(days*86400+.5)
  if kind=='buyer' then
   local id
   if GetInboxItem then
    local item,attached,_,count=GetInboxItem(i,1)
    if positive(attached) and auctionText(item) and item==name then
     id=attached
     if qty==nil and positive(count) then qty=count end
    end
   end
   id=id or namedItem(name)
   if not id or not positive(qty) then return end
   return {kind='buy',name=name,id=id,qty=qty,total=bid,at=now,expiry=expiry,cut=0}
  end
  -- A paid seller invoice has proceeds, no COD and no returned item.
  -- A refund of the deposit is never part of the sale price.
  if not validAmount(cut) or cut>=bid or not validAmount(deposit) or not validAmount(money) or money==0
   or secretItem(cod) or cod and cod~=0 or secretItem(attached) or attached and attached~=0
   or secretItem(returned) or returned or (money~=bid-cut+deposit and money~=bid-cut) then return end
  return {kind='sold',name=name,id=namedItem(name),at=now,expiry=expiry,qty=qty or 1,total=bid,cut=cut,deposit=deposit,paidMail=true}
 end
 local function sameMail(r,v,previous,now)
  if r.kind~=v.kind or r.qty~=v.qty or r.total~=v.total or r.cut~=v.cut or not validAmount(r.expiry)
   or (v.kind=='buy' and r.id~=v.id) or (v.kind=='sold' and (r.name~=v.name or r.deposit~=v.deposit)) then return false end
  if math.abs(r.expiry-v.expiry)<=10 then return true end
  -- WoW can repeat a cached days-left value while the mailbox stays open.
  -- Match each visible copy once, allowing for a short reload gap.
  local last=previous and previous.seen[r]
  return last and (last.at==previous.at or now-last.at<=30) and
   (math.abs(last.expiry-v.expiry)<=10 or math.abs((last.expiry-last.at)-(v.expiry-now))<=1)
 end
 -- Resolve the whole inbox before recording anything. Two identical
 -- invoices can both match the first timer within its rounding tolerance
 -- while only one fits the next. Allow the first match to move over.
 local function matchInvoices(rows,inbox,previous,now)
  local byItem,choices,owner,matched={},{},{},{}
  local function index(r)
   if type(r)~='table' or not validAmount(r.expiry) then return end
   local key=r.kind=='sold' and r.name or r.id
   if not key then return end
   local group=byItem[key] or {}
   group[#group+1]=r;byItem[key]=group
  end
  for _,r in ipairs(rows) do
   index(r)
   if type(r.parts)=='table' then for _,v in ipairs(r.parts) do index(v) end end
  end
  -- Prefer the nearest unused receipt. Only reconsider an earlier match
  -- if there is no free alternative. At most 100 visible invoices recurse.
  local function assign(v,tried)
   local free,nearest
   for _,r in ipairs(choices[v]) do
    if not owner[r] then
     local gap=math.abs(r.expiry-v.expiry)
     if not nearest or gap<nearest then free,nearest=r,gap end
     if gap==0 then break end
    end
   end
   if free then owner[free]=v;matched[v]=free;return true end
   for _,r in ipairs(choices[v]) do
    if not tried[r] then
     tried[r]=true
     if assign(owner[r],tried) then owner[r]=v;matched[v]=r;return true end
    end
   end
  end
  for _,v in ipairs(inbox) do
   local group=byItem[v.kind=='sold' and v.name or v.id]
   if group then
    local options={}
    for _,r in ipairs(group) do
     if sameMail(r,v,previous,now) then options[#options+1]=r end
    end
    choices[v]=options
    assign(v,{})
   end
  end
  return matched
 end
 local function orderWindow(r,v)
  return r.kind=='buy' and not r.vendor and not r.expiry and not r.parts and r.id==v.id
   and math.abs(v.expiry-30*86400-r.at)<=120
 end
 local function receiveOrder(state,rows,lots,v)
  for i=#rows,1,-1 do
   local r=rows[i]
   if orderWindow(r,v) and r.qty==v.qty and r.total==v.total then
    r.expiry=v.expiry
    addLot(lots,r.id,v.name,v.qty,v.total,v.at,{r.po})
    return r
   end
  end
  numberOrder(state,v)
  v.mailOnly=true
  table.insert(rows,1,v)
  addLot(lots,v.id,v.name,v.qty,v.total,v.at,{v.po})
  return v
 end
 -- A short delivery alone proves nothing. Reconcile only if all unspent
 -- pieces add back to BOTH the quantity and amount of one confirmed order.
 local function joinDeliveries(rows,lots)
  local fresh={}
  for _,v in ipairs(lots) do
   if not v.craft and v.used==0 and #v.orders==1 then fresh[v.orders[1]]=v end
  end
  local joined={}
  for i=#rows,1,-1 do
   local r=rows[i]
   if r.kind=='buy' and not r.vendor and not r.expiry and not r.parts then
    local pieces,qty,paid={},0,0
    for j=#rows,1,-1 do
     local v=rows[j]
     if v.mailOnly and not joined[v] and fresh[v.po] and orderWindow(r,v)
      and v.qty<r.qty and v.total<r.total then
      pieces[#pieces+1]=v;qty=qty+v.qty;paid=paid+v.total
      if qty>=r.qty or paid>=r.total then break end
     end
    end
    if qty==r.qty and paid==r.total then
     r.parts=pieces
     for _,v in ipairs(pieces) do
      fresh[v.po].orders={r.po};joined[v]=true;v.po=nil;v.mailOnly=nil
     end
    end
   end
  end
  if next(joined) then
   for i=#rows,1,-1 do if joined[rows[i]] then table.remove(rows,i) end end
  end
 end
 -- No mail is opened, changed or collected. No sender or subject is saved.
 function P:ReadSaleMail()
  local now=read(time)
  local n=read(GetInboxNumItems)
  local previous=self.invoiceView
  -- Some inbox updates have no readable count yet. Retain the last
  -- matching window briefly, never across an empty inbox or MAIL_CLOSED.
  if not validAmount(n) and previous and validAmount(now) and now>=previous.at and now-previous.at<=30 then return end
  self.invoiceView=nil
  if not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player')) or not positive(n)
   or not GetInboxInvoiceInfo or not GetInboxHeaderInfo then return end
  local rows,state=ledger(self,now),preferences(self)
  local lots=stockFor(state,now)
  if previous and (previous.state~=state or previous.at>now) then previous=nil end
  local used,inbox,newBuy,slots,visible={},{},false,{},{}
  local posts,returns=deposits(state,now),{}
  for i=1,math.min(100,n) do
   local v=read(readInvoice,i,now)
   if v then inbox[#inbox+1]=v;slots[v]=i;visible[i]=true
   elseif next(posts) then
    local returned=read(expiredReturn,i,now)
    if returned then
     local group=returns[returned.key] or {}
     group[#group+1]=returned;returns[returned.key]=group
    end
   end
  end
  matchReturns(posts,returns,previous and previous.returns)
  table.sort(inbox,function(a,b) return a.expiry<b.expiry end)
  local matched=matchInvoices(rows,inbox,previous,now)
  for _,v in ipairs(inbox) do
   local found=matched[v]
   if not found then
    if v.kind=='buy' then found=receiveOrder(state,rows,lots,v);newBuy=true
    else
     costSale(self,lots,v)
     table.insert(rows,1,v)
    end
   end
   used[found or v]={expiry=v.expiry,at=now,slot=slots[v]}
  end
  if newBuy then joinDeliveries(rows,lots) end
  -- A single invoice can reload while its neighbours remain readable.
  -- Bridge only a gap in the same slot with no drop in mailbox count.
  -- Keep the original timestamp so repeated misses cannot extend the gap.
  local incompleteBuy=false
  if previous and n>=previous.count then
   for receipt,last in pairs(previous.seen) do
    if not used[receipt] and not visible[last.slot] and now-last.at<=30 then
     used[receipt]=last
     if receipt.kind=='buy' then incompleteBuy=true end
    end
   end
  end
  self.invoiceView={state=state,at=now,seen=used,returns=returns,count=n,incompleteBuy=incompleteBuy}
  while #rows>500 do table.remove(rows) end
 end
 -- Auctionator's optional account history is for context only. It has
 -- no receipt or character identity and never contributes to profit.
 local function askingPrices(id)
  if not positive(id) or type(AUCTIONATOR_POSTING_HISTORY)~='table' then return end
  local rows=AUCTIONATOR_POSTING_HISTORY[tostring(id)]
  if type(rows)~='table' or secretItem(rows) then return end
  local last
  for i=#rows,math.max(1,#rows-30),-1 do
   local v=rows[i]
   if not secretItem(v) and type(v)=='table' and validAmount(v.price) and v.price>0 then
    if last and last~=v.price then return 'Auctionator asking prices    '..coins(v.price,' ')..'  >  '..coins(last,' ') end
    last=v.price
   end
  end
  if last then return 'Auctionator asking price    '..coins(last,' ') end
 end
 local function signed(n)
  return (n<0 and '|cffff8c79-' or '|cff7fffa0+')..coins(math.abs(n),' ')..'|r'
 end
 local function outcome(n,approx)
  local label=n<0 and 'Loss' or n>0 and 'Profit' or 'Break-even'
  if approx then label='Est. '..label:lower() end
  return label,n==0 and coins(0,' ') or signed(n)
 end
 local function canView(p)
  return p.open and p.searchField and p.searchField.auction and p:SearchFieldReady() and not p:StudioModal()
   and not p.order and not p.voiceCapture and not p.tvActionFailed
 end
 -- Never book an estimate as a payment. Use a unique, fixed recipe
 -- and keep the first complete comparison separate from the ledger cost.
 local function comparison(p,rows,sale)
  if sale.cost then return end
  if validAmount(sale.estimate) and (sale.estimateSource=='Paid average' or sale.estimateSource=='AH prices') then
   return sale.estimate
  end
  local r=knownRecipe(p,nil,sale.id or namedItem(sale.name),sale.name)
  if not r then return end
  local history=preferences(p).askHistory
  local market=sale.cut==math.floor(sale.total*15/100) and sale.cut~=math.floor(sale.total*5/100) and 'neutral' or 'local'
  local book=type(history)=='table' and history[market]
  local sum,source=0,'Paid average'
  for item,num in pairs(ingredients(r)) do
   local qty,paid=0,0
   for _,v in ipairs(rows) do
    if v.kind=='buy' and v.id==item and v.at<=sale.at then qty=qty+v.qty;paid=paid+v.total end
   end
   local need=num*sale.qty/r.yieldMin
   if qty>=need then
    sum=sum+paid/qty*need
   else
    local points=book and book[item]
    if type(points)~='table' then return end
    local price,distance=nil,86401
    for _,pt in pairs(points) do
     if type(pt)=='table' and validAmount(pt.at) and validAmount(pt.price) and pt.price>0 then
      local diff=math.abs(pt.at-sale.at)
      if diff<distance then price,distance=pt.price,diff end
     end
    end
    if not price then return end
    sum=sum+price*need;source='AH prices'
   end
  end
  sum=math.floor(sum+.5)
  if not validAmount(sum) then return end
  sale.estimate=sum;sale.estimateSource=source
  return sum
 end
 -- Old builds stamped repeated mailbox reads as new receipts. Group by
 -- the complete frozen invoice, never by the item or sale price alone.
 -- Keep the maximum simultaneous copy count. A lone match is provisional
 -- and can be restored from the Sales screen. Never rewrite the raw list.
 local function reportRows(rows)
  -- The report may learn an ID for its visible copy after artwork loads.
  -- A missing ID is compatible only when the name has one known ID.
  local scans,times,ids={},{},{}
  for _,r in ipairs(rows) do
   if type(r)=='table' and r.kind=='sold' and not r.paidMail and positive(r.id) and auctionText(r.name) then
    if ids[r.name]==nil then ids[r.name]=r.id
    elseif ids[r.name]~=r.id then ids[r.name]=false end
   end
  end
  for _,r in ipairs(rows) do
   if type(r)=='table' and r.kind=='sold' and not r.paidMail and auctionText(r.name)
    and validAmount(r.at) and validAmount(r.expiry) and validAmount(r.qty) and validAmount(r.total)
    and validAmount(r.cut) and validAmount(r.deposit) then
    local scan=scans[r.at]
    if not scan then scan={};scans[r.at]=scan;times[#times+1]=r.at end
    local identity=table.concat({r.name,positive(r.id) and r.id or ids[r.name] or '',r.qty,r.total,r.cut,r.deposit,''},'|')
    local remaining=r.expiry-r.at
    local key=identity..remaining
    scan[key]=scan[key] or {identity=identity,remaining=remaining}
    table.insert(scan[key],r)
   end
  end
  if #times<2 then return rows,{} end
  table.sort(times)
  local flagged,prior,review={},{},{}
  for _,at in ipairs(times) do
   local scan=scans[at]
   -- A frozen countdown can round one second either way. Never use
   -- that tolerance for a single item, an ambiguous pair or a paid
   -- invoice. Reserve exact matches before considering nearby timers.
   local groups,candidates,claims={},{},{}
   for key,set in pairs(scan) do
    local old=prior[key]
    if not old or at-old.at>60 then
     old=nil
     for offset=-1,1,2 do
      local near=set.identity..(set.remaining+offset)
      local v=prior[near]
      if v and not scan[near] and at-v.at<=60 and math.abs(v.original-set.remaining)<=1 then
       if old then old=nil;break end
       old=v
      end
     end
    end
    if old then
     candidates[key]=old
     claims[old]=(claims[old] or 0)+1
    end
   end
   for key,old in pairs(candidates) do
    if claims[old]==1 then
     local name=scan[key][1].name
     local group=groups[old.at]
     if not group then groups[old.at]={name=name}
     elseif group.name~=name then group.multi=true end
    end
   end
   for key,set in pairs(scan) do
    local old=candidates[key]
    local group=old and claims[old]==1 and groups[old.at]
    local pair=group and (group.multi or old.key==key and at-old.at<=35)
    local copies=pair and old.copies or {}
    for i,r in ipairs(set) do
     local keep=copies[i]
     if not keep then copies[i]=r
     else
      if not r.countAgain and not keep.countAgain and ((r.basis=='Manual' and keep.basis~='Manual') or (r.cost and not keep.cost and keep.basis~='Manual')) then
       copies[i]=r;r,keep=keep,r
      end
      flagged[r]={r=r,other=keep,seconds=at-old.at,multi=group.multi}
     end
    end
    if pair and old.key~=key then prior[old.key]=nil end
    prior[key]={copies=copies,at=at,key=key,original=pair and old.original or set.remaining}
   end
  end
  local out={}
  for _,r in ipairs(rows) do
   if flagged[r] then review[#review+1]=flagged[r] end
   if not flagged[r] or r.countAgain==true then out[#out+1]=r end
  end
  return out,review
 end
 -- Mail and sold-auction observations have no shared transaction key.
 -- Compute an independent, quantity-weighted average from receipts only.
 receiptProfits=function(b,group,now,expiry)
  local rows,byName,products,averages={},{},{},{}
  local function remember(name,id)
   if not auctionText(name) or name=='' then return end
   local key=name:lower()
   if byName[key]==nil then byName[key]=id elseif byName[key]~=id then byName[key]=false end
  end
  for _,r in ipairs(group.items) do
   if positive(r.output) then
    products[r.output]=true
    remember(r.name,r.output)
   end
  end
  local source=b.state.receipts
  if type(source)~='table' then return averages,expiry end
  source=reportRows(source)
  for i=1,math.min(#source,500) do
   local v=source[i]
   if type(v)=='table' and validAmount(v.at) and v.at<=now and now-v.at<30*86400
    and positive(v.qty) and validAmount(v.total) and validAmount(v.cut) and v.cut<=v.total
    and (v.kind=='sold' or v.kind=='buy') then
    rows[#rows+1]=v
    expiry=math.min(expiry,v.at+30*86400)
   end
  end
  for _,v in ipairs(rows) do
   if v.kind=='sold' then
    local id=v.id
    if id==nil and auctionText(v.name) then id=byName[v.name:lower()] end
    if positive(id) and products[id] then
     local a=averages[id] or {confirmed={net=0,qty=0},estimated={net=0,qty=0},units=0}
     averages[id]=a;a.units=a.units+v.qty
     if v.paidMail then
      a.paidUnits=(a.paidUnits or 0)+v.qty
      if now-v.at<7*86400 then
       a.weekPaid=(a.weekPaid or 0)+v.qty
       expiry=math.min(expiry,v.at+7*86400)
      end
     end
     local cost=validAmount(v.cost) and v.cost or nil
     local confirmed=cost and (v.basis=='Craft' or v.basis=='Purchase' or v.basis=='Manual')
     if not cost then
      -- comparison may cache a result. Give it a copy to keep browsing read-only.
      cost=read(comparison,P,rows,{id=id,name=v.name,qty=v.qty,total=v.total,cut=v.cut,
       at=v.at,estimate=v.estimate,estimateSource=v.estimateSource})
     end
     if validAmount(cost) then
      local part=confirmed and a.confirmed or a.estimated
      part.net=part.net+v.total-v.cut-cost
      part.qty=part.qty+v.qty
     end
    end
   end
  end
  for _,a in pairs(averages) do
   local chosen=a.confirmed.qty>0 and a.confirmed or a.estimated
   a.qty=chosen.qty
   if a.qty>0 then
    a.approx=chosen==a.estimated
    a.avg=(chosen.net<0 and -1 or 1)*math.floor(math.abs(chosen.net)/a.qty+.5)
   end
  end
  return averages,expiry
 end
 -- A correction affects this character's report. Check the values shown
 -- when the report opened, including both sides of a potential duplicate.
 local function receiptCheck(list,r)
  local kind,name,id,qty,total,cut=r.kind,r.name,r.id,r.qty,r.total,r.cut
  local at,expiry,deposit,paid=r.at,r.expiry,r.deposit,r.paidMail
  local estimate,origin=r.estimate,r.estimateSource
  local basis,cost,included=r.basis,r.cost,r.countAgain
  local previous=r.previousCost
  local amount,source
  if type(previous)=='table' then amount,source=previous.amount,previous.basis end
  return function(p)
   local now=read(time)
   if not validAmount(now) or at>now or now-at>30*86400 or list~=preferences(p).receipts
    or r.kind~=kind or r.name~=name or r.id~=id or r.qty~=qty or r.total~=total or r.cut~=cut
    or r.deposit~=deposit or r.paidMail~=paid or r.expiry~=expiry or r.at~=at or r.cost~=cost
    or r.basis~=basis or r.countAgain~=included or r.previousCost~=previous
    or r.estimate~=estimate or r.estimateSource~=origin
    or type(previous)=='table' and (amount~=previous.amount or source~=previous.basis) then return false end
   for _,v in ipairs(list) do if v==r then return true end end
   return false
  end
 end
 local amounts={10000,100,1}
 function P:ReceiptCost(row,position)
  if not canView(self) or not row.receipt then return end
  local r=row.receipt
  local unchanged=row.unchanged
  if not unchanged or not unchanged(self) then
   self:VoiceChannelNotice('Sale changed. Check the cost again.')
   return self:AuctionReport('ahSales',position)
  end
  local s={amount=r.cost or row.suggested or 0,receipt=r,art=row.result,position=position,suggested=not r.cost and row.suggested,source=r.estimateSource}
  local buttons={}
  local function back() self:AuctionReport('ahSales',position) end
  local labels={'Gold','Silver','Copper','Save total cost'}
  local previous=r.previousCost
  if r.basis=='Manual' and type(previous)=='table' and
   (previous.amount==nil and previous.basis==nil or validAmount(previous.amount) and
    (previous.basis==nil or previous.basis=='Manual' or previous.basis=='Craft' or previous.basis=='Recipe' or previous.basis=='Purchase')) then
   labels[5]='Undo last cost edit';s.undo=previous
  end
  for i,name in ipairs(labels) do
   local j=i
   buttons[i]={label=name,price='',run=function()
    if not canView(self) or not self.tool or self.tool.items~=buttons or self.controllerHandoff or InCombatLockdown() then return end
    if j<4 then return self:AuctionMove(self.tool,'right') end
    if not unchanged(self) then
     self:VoiceChannelNotice('Sale changed. No cost saved.')
    elseif j==5 then
     r.cost,r.basis,r.previousCost=previous.amount,previous.basis,nil
    elseif r.cost~=s.amount or r.basis~='Manual' then
     -- Keep one previous value. Undo never adjusts a purchase or uses
     -- another lot, and it can restore a previously unknown cost.
     r.previousCost={amount=r.cost,basis=r.basis}
     r.cost=s.amount;r.basis='Manual'
    end
    back()
   end}
  end
  for _,v in ipairs(buttons) do v.cost=s end
  self:Tools('Total cost for this sale',buttons,false,back,'ahCost')
 end
 local reportNames={ahSales='Sales',ahBought='Purchases',ahSummary='Overview',ahActive='Listed',ahSell='Sell check',ahFlips='Flips'}
 local reportOrder={'ahSales','ahBought','ahSummary','ahActive','ahSell','ahFlips'}
 function P.IsReportView(tab)
  return reportNames[tab]~=nil or tab=='ahCost'
 end
 -- Cash flow books purchases once, when their invoice is seen. Profit
 -- matches costs only to sold units, even when bought in another period.
 local function overview(p,rows,now)
  local field=p.searchField
  local span=field.reportDays or 30
  local o={sales=0,buys=0,gross=0,fees=0,spent=0,known=0,paid=0,cost=0}
  for _,r in ipairs(rows) do
   if now-r.at<span*86400 then
    if r.kind=='buy' then
     o.buys=o.buys+1;o.spent=o.spent+r.total
    else
     o.sales=o.sales+1;o.gross=o.gross+r.total;o.fees=o.fees+r.cut
     if r.cost and (r.basis=='Craft' or r.basis=='Purchase' or r.basis=='Manual') then
      o.known=o.known+1;o.paid=o.paid+r.total-r.cut;o.cost=o.cost+r.cost
     end
    end
   end
  end
  o.lost=0;o.failed=0;o.losses={}
  local expired=0
  for _,v in pairs(deposits(preferences(p),now)) do
   if v.confirmed and v.lostAt and v.lostAt<=now and now-v.lostAt<span*86400 then
    o.lost=o.lost+v.amount;o.failed=o.failed+1
    o.losses[#o.losses+1]=v
    if v.reason=='Expired' then expired=expired+1 end
   end
  end
  o.received=o.gross-o.fees
  local function change(n) return n==0 and coins(0,' ') or signed(n) end
  o.balance=change(o.received-o.spent-o.lost)
  o.period=span==1 and 'Last 24 hours' or 'Last '..span..' days'
  o.detail=o.sales..(o.sales==1 and ' sale' or ' sales')..'    /    '..o.buys..(o.buys==1 and ' purchase' or ' purchases')
  local list={}
  local function period(back)
   if canView(p) and p.searchField==field and p.tool and p.tool.items==list and not InCombatLockdown() then
    field.reportDays=(back and {[30]=1,[1]=7,[7]=30} or {[30]=7,[7]=1,[1]=30})[span]
    p:AuctionReport('ahSummary',p.tool.index)
   end
  end
  local function nextPeriod() period(false) end
  local function line(label,price,note)
   list[#list+1]={label=label,price=price,note=note,overview=o,run=nextPeriod}
  end
  o.periodStep=period
  line('Gross sales',coins(o.gross,' '),'Sales before fees. Dates use the first time PadChat saw each receipt.')
  line('Auction fees',change(-o.fees),'Fees from sale receipts. Returned deposits are excluded.')
  line('Received after fees',coins(o.received,' '),'Gross sales minus auction fees, before subtracting purchases.')
  line('Spent on purchases',change(-o.spent),'All recorded purchases, including items you still own.')
  local label=o.sales==o.known and 'Profit on sold items' or 'Profit on '..o.known..' of '..o.sales..' sales'
  line(label,o.known>0 and change(o.paid-o.cost) or o.sales>0 and 'Cost unknown' or 'No sales',
   o.known>0 and ('After fees  '..coins(o.paid,' ')..'     Minus known costs  '..coins(o.cost,' '))
    or o.sales>0 and 'No confirmed costs. Select a sale in Sales to enter its cost.' or 'Open your mailbox to record new auction receipts.')
  if o.failed>0 then
   local split=expired..' expired   /   '..(o.failed-expired)..' cancelled'
   line('Lost deposits',change(-o.lost),split..(o.failed>10 and '    /    Total includes all '..o.failed..'. Latest 10 below.' or '    /    Included in net gold change.'))
   table.sort(o.losses,function(a,b)return a.lostAt>b.lostAt end)
   for i=1,math.min(10,#o.losses) do
    local v=o.losses[i]
    line((v.reason=='Expired' and 'Expired' or 'Cancelled')..'   '..(itemName(v.id) or 'Item '..v.id)..' x'..v.qty,
     change(-v.amount),'Deposit only   /   '..(read(date,'%d %b %H:%M',v.lostAt) or 'Confirmed')..'   /   Already included in lost deposits.')
   end
  end
  return list
 end
 -- Comparisons only. Never select a buy row or populate a post from here.
 local function compare(p,row)
  local t=p.tool
  if not canView(p) or not t or t.items[t.index]~=row or not p.searchField.market then return end
  if row.slot and not sameSlot(row.slot) then
   p:AuctionReport('ahSell',t.index)
   p:VoiceChannelNotice('Bag changed. Check your selection again.');return
  end
  p:RequestMarket(row.query,row.compareID)
 end
 local function sellReport(p,rows,now)
  local list,seen,paid={},{},{}
  -- Preview one unit from the oldest unspent lot. Never consume a lot
  -- until a craft or sale is recorded. Item ID alone cannot price gear.
  local nextLot={}
  if validAmount(now) then
   for _,lot in ipairs(stockFor(preferences(p),now)) do
    if not nextLot[lot.id] then nextLot[lot.id]=lot end
   end
  end
  for _,r in ipairs(rows) do
   if r.kind=='buy' and positive(r.id) and positive(r.qty) and positive(r.total) then
    local old=paid[r.id]
    if not old or old.at<r.at then paid[r.id]=r end
   end
  end
  local api=C_Container or {}
  for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
   local n=read(api.GetContainerNumSlots,bag)
   for i=1,validAmount(n) and math.min(n,512) or 0 do
    local v=read(bagSlot,bag,i)
    local info=v and read(api.GetContainerItemInfo,bag,i)
    if type(info)=='table' and not secretItem(info) and not secretItem(info.isBound) and not info.isBound
     and not secretItem(info.isLocked) and not info.isLocked and not seen[v.link] then
     local id=tonumber(v.link:match('item:(%d+)'))
     local name=v.label:sub(2,-2)
     if positive(id) and auctionText(name) then
      seen[v.link]=true
      local last=paid[id]
      local row={label=name,query=name,compareID=id,result=image(id),slot=v,caption='Last paid per unit',
       detail='Check listings before posting in WoW.',note='WoW checks if this item can be sold.',
       price=last and coins(math.floor(last.total/last.qty+.5),' ') or 'Unknown'}
      if last then row.detail='Last purchase by item ID   /   '..math.floor(math.max(0,now-last.at)/86400)..'d ago' end
      local lot=nextLot[id]
      if lot and lot.total then
       row.unitCost=math.floor(lot.total*(lot.used+1)/lot.qty+.5)-math.floor(lot.total*lot.used/lot.qty+.5)
       row.caption=lot.craft=='recipe' and 'Inferred cost' or lot.craft and 'Craft cost' or 'Paid per unit'
       row.price=coins(row.unitCost,' ')
       row.detail='Next tracked unit by item ID   /   Compare to check profit'
      end
      row.run=function() compare(p,row) end
      list[#list+1]=row
     end
    end
   end
  end
  table.sort(list,function(a,b)return a.label<b.label end)
  if #list==0 then list[1]={label='No bag items to compare',caption='Bags',price='—',detail='Check your bags and reopen this tab.',note='Bound items are excluded when known.',run=function()end} end
  return list
 end
 local function activeReport(p,picture)
  local list={}
  for _,row in ipairs(p.activeListings or {}) do
   local label=itemName(row.id) or row.name or 'Item '..row.id
   list[#list+1]={label=label..'   x'..row.qty,price=row.price and coins(row.price,' ') or 'Bid only',result=picture(row.id,row.name),
    detail='Active at last check this visit',caption='Buyout',note='Listed prices do not count as sales.',run=function()end}
  end
  for i,row in ipairs(list) do
   local own=p.activeListings[i]
   row.query=itemName(own.id) or own.name
   if row.query then
    row.compareID=own.id
    row.run=function() compare(p,row) end
   end
  end
  table.sort(list,function(a,b)return a.label<b.label end)
  if #list==0 then
   list[1]={label=p.activeListings and 'No active auctions seen' or 'Open Auctions in WoW to load listings',price='—',
    detail='No sale is inferred from a missing listing.',caption='Listed',note='Only mailbox receipts count towards income.',run=function()end}
  end
  return list
 end
 local function vendorReport(p,position,prior)
  local list=p:VendorReportRows()
  for i,v in ipairs(list) do
   if prior and v.compareID and v.compareID==prior.compareID then position=i end
   if v.flip then
    v.result=image(v.compareID)
    v.price='+'..coins(math.floor(v.flip.each),' ')
    if v.flip.each<1 then v.price='+ <'..coins(1,' ') end
   else v.price='—' end
   v.run=function()
    if p.flipScan or not list.freshness or not p.tool or p.tool.items~=list or p:VendorReportExpired(list) then return end
    if v.flip then compare(p,v) else p:RefreshVendorFlips() end
   end
  end
  return list,math.min(position or 1,#list)
 end
 -- Only replace the rows. Reopening the tab would interrupt controller
 -- navigation, reset focus and discard the result of the last scan.
 function P:UpdateVendorReport(t)
  local f=self.searchField
  if self.tool~=t or not canView(self) or self.controllerHandoff or self.auctionPaused or self.uxModal
   or self.yieldAuctionField==f or self:NativeMenuOpen() or f.job and f.job.waiting then return end
  local prior=t.items.freshness
  local list,index=vendorReport(self,t.index,t.items[t.index])
  local stamp=list.freshness
  if stamp and prior and stamp.at<prior.at then stamp.due=math.min(stamp.due,prior.at) end
  t.listPress=nil
  t.items,t.index=list,index
  self:DrawTools()
 end
 function P:AuctionReport(tab,position,prior)
  if not canView(self) then return end
  local f=self.searchField
  f.positions=f.positions or {}
  local now=read(time) or 0
  if tab=='ahFlips' then
   local list,index=vendorReport(self,position,prior)
   self:Tools('Vendor flips',list,false,nil,tab,nil,nil,index)
   return
  end
  local raw=ledger(self,now)
  local rows,flags=reportRows(raw)
  local list={}
  if tab=='ahSales' and f.reviewReceipts and #flags>0 then
   local function back() f.reviewReceipts=nil;self:AuctionReport('ahSales') end
   for _,flag in ipairs(flags) do
    local r=flag.r
    local unchanged,other=receiptCheck(raw,r),receiptCheck(raw,flag.other)
    local row={label=r.name..'   x'..r.qty,flag=flag,result=image(r.id),price=r.countAgain and 'Included' or 'Excluded'}
    row.run=function()
     if not canView(self) or not self.tool or self.tool.items~=list or self.controllerHandoff or InCombatLockdown() then return end
     local current=false
     if unchanged(self) and other(self) then
      local _,fresh=reportRows(raw)
      for _,match in ipairs(fresh) do
       if match.r==r and match.other==flag.other then current=true;break end
      end
     end
     if current then r.countAgain=not r.countAgain or nil
     else self:VoiceChannelNotice('Receipts changed. Review the pair again.') end
     self:AuctionReport('ahSales',self.tool.index)
    end
    list[#list+1]=row
   end
   self:Tools('Repeat receipts',list,false,back,tab,nil,nil,math.min(position or 1,#list))
   return
  end
  f.reviewReceipts=nil
  local picture=tab~='ahSell' and tab~='ahSummary' and reportImages(self)
  if tab=='ahSummary' or tab=='ahActive' or tab=='ahSell' then
   list=tab=='ahSummary' and overview(self,rows,now) or tab=='ahSell' and sellReport(self,rows,now) or activeReport(self,picture)
   if prior then
    for i,v in ipairs(list) do
     if v.compareID==prior.compareID and v.query==prior.query and
      (not prior.slot or v.slot and prior.slot.link==v.slot.link) then position=i;break end
    end
   end
   self:Tools(reportNames[tab],list,false,nil,tab,nil,nil,math.min(position or 1,#list))
   return
  end
  local sum,count,inferred,inferredNet=0,0,0,0
  local gross,fees,estimates,extra=0,0,0,0
  for _,r in ipairs(rows) do
   if tab=='ahSales' and r.kind=='sold' or tab=='ahBought' and r.kind=='buy' then
    local paid=r.total-r.cut
    if not r.id then r.id=namedItem(r.name) end
    local v={label=(r.po and orderName(r.po)..'   ' or '')..r.name..'   x'..r.qty,receipt=r,result=picture(r.id,r.name),price=coins(paid,' ')}
    if r.kind=='sold' then
     gross=gross+r.total;fees=fees+r.cut
     if r.cost then
      if r.basis=='Recipe' then inferred=inferred+1;inferredNet=inferredNet+paid-r.cost end
      count=count+1;sum=sum+paid-r.cost
     else
      v.suggested=read(comparison,self,rows,r)
      if v.suggested then
       extra=extra+paid-v.suggested;estimates=estimates+1
      end
     end
     local cost=r.cost or v.suggested
     if cost then
      v.outcome,v.amount=outcome(paid-cost,not r.cost or r.basis=='Recipe')
      v.price=v.outcome..'   '..v.amount
     else v.price='Profit unknown' end
     v.unchanged=receiptCheck(raw,r)
    else sum=sum+paid end
    v.run=function()
     if self.tool and self.tool.items==list and r.kind=='sold' then
      self:ReceiptCost(v,self.tool.index)
     end
    end
    list[#list+1]=v
   end
  end
  local receipts=#list
  if tab=='ahSales' then
   -- Historical quantities have no invoice ID. Never sum them with receipts.
   local counts,covered,older={},{},{}
   for _,v in ipairs(list) do
    local r=v.receipt
    covered[r.name]=true
    if v.result.reportID then covered[v.result.reportID]=true end
   end
   for _,v in pairs(preferences(self).observedSales or {}) do
    if recentSale(v,now) then counts[v.id]=(counts[v.id] or 0)+v.qty end
   end
   for id,qty in pairs(counts) do
    local name=itemName(id)
    if not name then
     for _,book in pairs(library(self)) do
      for _,recipe in ipairs(book) do if recipe.output==id then name=recipe.name;break end end
     end
    end
    if not covered[id] and not covered[name] then
     older[#older+1]={historyID=id,missingName=not name,historyQty=qty,
      label=(name or 'Item '..id)..'   x'..qty,result=picture(id,name),price='No receipt',run=function() end}
    end
   end
   table.sort(older,function(a,b) return a.label<b.label end)
   for _,v in ipairs(older) do list[#list+1]=v end
  end
  local total=#list
  if total==0 then list[1]={label=tab=='ahSales' and 'Visit the mailbox to record completed sales.' or 'Visit your mailbox to record auction purchases.',run=function() end} end
  local summary={sum=sum,count=count,total=total,receipts=receipts,inferred=inferred,flags=#flags,
   gross=gross,fees=fees,received=gross-fees,estimates=estimates,projected=sum+extra,
   knownNet=sum-inferredNet,estimatedNet=inferredNet+extra}
  for _,v in ipairs(list) do v.summary=summary end
  self:Tools(tab=='ahSales' and 'Sales' or 'Purchases',list,false,nil,tab,nil,nil,math.min(position or 1,#list))
 end
 function P:ReportMove(t,action)
  if t.auction=='ahSales' and action=='delete' then
   local row=t.items[1]
   if row and (row.flag or row.summary and row.summary.flags>0) then
    self.searchField.reviewReceipts=not row.flag or nil
    self:AuctionReport('ahSales')
   end
   return
  end
  if t.auction=='ahFlips' and action=='space' then return self:RefreshVendorFlips() end
  if t.auction=='ahFlips' and action=='delete' then return self:FlipAlerts() end
  if t.auction=='ahSummary' and (action=='channel' or action=='suggest') then
   return t.items[1].overview.periodStep(action=='channel')
  elseif t.auction=='ahCost' then
   local s=t.items[1].cost
   local unit=amounts[t.index]
   if unit and (action=='left' or action=='right' or action=='channel' or action=='suggest' or action=='delete') then
    local delta=({left=-1,right=1,channel=-10,suggest=10})[action]
    s.amount=math.max(0,math.min(99999999999,delta and s.amount+delta*unit or 0))
    s.suggested=nil;self:DrawTools()
   end
  elseif action=='left' or action=='right' then
   for i,tab in ipairs(reportOrder) do
    if tab==t.auction then
     return self:AuctionReport(reportOrder[(i-1+(action=='left' and -1 or 1))%#reportOrder+1])
    end
   end
  end
 end
 local function reportClick(p,b,action)
  b:SetScript('OnMouseDown',function(btn,key) p:BeginListPress(btn,key) end)
  b:SetScript('OnHide',p.CancelListPress)
  b:SetScript('OnLeave',p.CancelListPress)
  b:SetScript('OnClick',function(btn,key)
   if p.tool and P.IsReportView(p.tool.auction) and p:EndListPress(btn,key) then action(btn) end
  end)
 end
 local function reportTabs(p,t)
  local h=p.toolHeader
  if not h.reportTabs then
   h.reportTabs={}
   for i,tab in ipairs(reportOrder) do
    local title=reportNames[tab]
    local b=p.NewFrame('Button',nil,h)
    marketTab(b,(i-1)*90,86)
    b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
    b.text=toolText(b,2,0,82,28,14,'CENTER');b.text:SetText(title)
    b.tab=tab
    reportClick(p,b,function(btn)
     if canView(p) and p.tool and reportNames[p.tool.auction] and p.tool.auction~=btn.tab then
      p:AuctionReport(btn.tab)
     end
    end)
    h.reportTabs[i]=b
   end
  end
  p.toolHeading:Hide()
  for _,b in ipairs(h.reportTabs) do p:MarketFace(b,b.pcMarketWidth,false,t.auction==b.tab);b:Show() end
  local first=t.items[1]
  if t.auction=='ahSales' and (first.flag or first.summary and first.summary.flags>0) then
   p.toolPage:SetText('')
   if not h.duplicates then
    local b=p.NewFrame('Button',nil,h);h.duplicates=b
    marketTab(b,545,195)
    b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
    b.text=toolText(b,3,0,189,28,14,'CENTER')
    reportClick(p,b,function()
     if canView(p) and p.tool and p.tool.auction=='ahSales' and not InCombatLockdown() then p:ReportMove(p.tool,'delete') end
    end)
   end
   local key=p:PadHints() and (p:ControllerBindingMode()=='sony' and 'Square   ' or 'X   ') or ''
   local n=first.summary and first.summary.flags
   local label=first.flag and 'Back to sales' or 'Review '..n..(n==1 and ' repeat' or ' repeats')
   h.duplicates.text:SetText(key..label)
   if clipped(h.duplicates.text,189) then h.duplicates.text:SetText(key..(first.flag and 'Sales' or 'Review '..n)) end
   p:PaintKey(h.duplicates,false,not not first.flag);h.duplicates:Show()
   return
  end
  if t.auction=='ahFlips' then
   p.toolPage:SetText('')
   if not h.flipControls then
    h.flipControls={}
    for i,action in ipairs({'space','delete'}) do
     local b=p.NewFrame('Button',nil,h)
     marketTab(b,544+(i-1)*100,96)
     b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
     b.text=toolText(b,2,0,92,28,14,'CENTER')
     reportClick(p,b,function()
      if canView(p) and p.tool and p.tool.auction=='ahFlips' then p:ReportMove(p.tool,action) end
     end)
     h.flipControls[i]=b
    end
   end
   h.flipControls[1].text:SetText(p.flipScan and 'Stop' or 'Refresh')
   h.flipControls[2].text:SetText(p.db.hideVendorAlerts and 'Alerts off' or 'Alerts on')
   for _,b in ipairs(h.flipControls) do p:PaintKey(b,false,false);b:Show() end
   return
  end
  if t.auction=='ahSummary' then
   p.toolPage:SetText('')
   if not h.period then
    local b=p.NewFrame('Button',nil,h)
    marketTab(b,545,195)
    b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
    b.text=toolText(b,3,0,189,28,15,'CENTER')
    reportClick(p,b,function()
     if p.tool and p.tool.auction=='ahSummary' then p.tool.items[1].run() end
    end)
    h.period=b
   end
   h.period.text:SetText(t.items[1].overview.period..'   >')
   p:PaintKey(h.period,false,false);h.period:Show()
   return
  elseif t.auction=='ahActive' or t.auction=='ahSell' then
   p.toolPage:SetText(t.index..' / '..#t.items);return
  end
  p.toolPage:SetText('30 days     '..(t.items[1].summary.total>0 and t.index..' / '..#t.items or ''))
 end
 -- Load only visible missing data. Keep the selection and receipt intact.
 local function requestArt(p,t)
  for _,button in ipairs(p.toolButtons) do
   local row=button:IsShown() and t.items[button.index]
   local art=row and row.result
   local id=art and art.reportID
   if id and (art.missingIcon or row.missingName) then
    t.reportLoads=t.reportLoads or {}
    if t.reportLoads[id]==nil then
     t.reportLoads[id]=true
     read(C_Item and C_Item.RequestLoadItemDataByID,id)
    end
   end
  end
 end
 function P:ReportItemLoaded(id,success)
  local t=self.tool
  if not positive(id) or not t or not t.reportLoads or not t.reportLoads[id] then return end
  t.reportLoads[id]=false
  if secretItem(success) or not success or not canView(self) then return end
  local icon,name=productIcon(id),itemName(id)
  local changed=false
  for _,row in ipairs(t.items) do
   local art=row.result
   if art and art.reportID==id then
    if icon and art.missingIcon then art.icon=icon;art.missingIcon=nil;changed=true end
    if name and row.missingName then
     row.label=name..'   x'..row.historyQty;row.missingName=nil;changed=true
    end
   end
  end
  if changed and self.tool==t and not InCombatLockdown() then self:DrawTools() end
 end
 function P:ReportHints(t,row,ps)
  requestArt(self,t)
  local pick=self:PadGlyph('PAD1',ps and 'Cross' or 'A')
  local back=self:PadGlyph('PAD2',ps and 'Circle' or 'B')
  local s=row.cost
  if s then
   local r=s.receipt
   self.channel:SetText('Sales  /  Cost')
   self.toolHeading:SetText('Total cost for '..r.qty..' sold');self.toolPage:SetText('')
   local undo=t.index==5 and s.undo
   local cost=s.amount
   local approximate=false
   if undo then
    cost=undo.amount
    if not cost and validAmount(r.estimate) then cost=r.estimate;approximate=true end
    if undo.basis=='Recipe' then approximate=true end
   end
   local label,amount='Profit','Unknown'
   if cost then label,amount=outcome(r.total-r.cut-cost,approximate) end
   local basis=cost and coins(cost,' ') or 'Unknown'
   local source=(r.basis=='Recipe' and 'Est. cost   ' or 'Saved cost   ')..(r.cost and coins(r.cost,' ') or 'Unknown')
   if cost and r.qty>1 then source=source..'    /    Avg each   '..coins(math.floor(cost/r.qty+.5),' ') end
   marketSummary(self,s.art,r.name,'After fee   '..coins(r.total-r.cut,' ')..'    /    Cost   '..basis,
    label..(undo and ' if undone' or ' if saved'),amount,source)
   local nums={math.floor(s.amount/10000),math.floor(s.amount/100)%100,s.amount%100}
   for i=1,4 do
    local line=self.toolButtons[i] and self.toolButtons[i].price
    if line then
     local text=i==4 and coins(s.amount,' ') or '<    '..nums[i]..P.CoinIcon(t.items[i].label)..'    >'
     fitMoney(line,text,278,16)
    end
   end
   if s.undo then
    local price=self.toolButtons[5] and self.toolButtons[5].price
    if price then fitMoney(price,s.undo.amount and coins(s.undo.amount,' ') or 'No recorded cost',278,16) end
   end
   self.hint:SetText('Up / Down  Choose     '..pick..(undo and ' Undo last edit' or t.index==4 and ' Save total cost' or ' +1')..'     '..back..' Cancel')
   self.hint2:SetText(t.index<=3 and ('Left / Right  Adjust     '..(ps and 'L1 / R1' or 'LB / RB')..'  By 10     '..(ps and 'Square' or 'X')..'  Zero')
    or 'Choose a coin row to adjust the total cost.')
   self.keyboardHint:SetText(undo and 'Undo restores the previous cost for this sale only.'
    or s.amount==0 and 'Save zero only if the items were free. Cancel to leave the saved cost unchanged.'
    or s.suggested and (s.source=='AH prices' and 'Includes saved AH prices near the receipt date. Save only if you know the cost.' or 'Estimated from average purchase prices. Verify before saving.') or s.receipt.orders and #s.receipt.orders>0 and ('Orders    '..references(s.receipt.orders)) or 'Enter the cost of the units sold. Known lost deposits are separate in Overview.')
   return
  end
  if t.auction=='ahSummary' then
   local o=row.overview
   self.channel:SetText('Auction House  /  Overview')
   reportTabs(self,t)
   marketSummary(self,image(nil,133784),'Sales and purchases',o.detail,'Net gold change',o.balance)
   self.hint:SetText((ps and 'L1 / R1' or 'LB / RB')..' or '..pick..'  Period      Left / Right  Tabs      '..back..'  Back')
   self.hint2:SetText(t.index==5 and 'Profit uses only matched or manually entered costs. Estimates are excluded.'
    or 'Net gold change = received after fees minus purchases and known lost deposits.')
   fitMoney(self.keyboardHint,row.note,728,16)
   return
  end
  if t.auction=='ahActive' or t.auction=='ahSell' then
   self.channel:SetText('Auction House  /  '..reportNames[t.auction])
   reportTabs(self,t)
   marketSummary(self,row.result,row.label,row.detail,row.caption,row.price)
   self.hint:SetText((row.query and self.searchField.market and pick..'  Compare     ' or '')..'Left / Right  Tabs      '..back..'  Back')
   self.hint2:SetText(self:PadHints() and #t.items>(t.pageSize or 5) and (ps and 'L1 / R1  Page     ' or 'LB / RB  Page     ')..row.note or row.note)
   self.keyboardHint:SetText(row.query and not self.searchField.market and 'Open Market from the Buy tab to compare prices.'
    or t.auction=='ahSell' and 'Use Sell in WoW to post. Item variants may differ.'
    or 'Open Auctions in WoW to refresh. Expired and cancelled items can disappear.')
   return
  end
  if t.auction=='ahFlips' then
   local scan=self.flipScan
   local refresh=scan and 'Stop' or 'Refresh'
   self.channel:SetText('Top 10  /  Vendor flips')
   reportTabs(self,t)
   marketSummary(self,row.result,row.label,row.detail,row.caption,row.price,row.flip and row.flip.demand)
   self.hint:SetText((row.flip and not scan and pick..' Compare    ' or '')..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..' '..refresh..'    '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..' Alerts    Left / Right Tabs    '..back..' Back')
   local guide=#t.items>(t.pageSize or 5) and (self:PadHints() and (ps and '   L1/R1 Page' or '   LB/RB Page') or '   Scroll for more') or ''
   if row.flip and row.flip.v.limited then guide='   •   Limited stock'..guide end
   if self.hint2.coinFont then fitMoney(self.hint2,'',728,15) end
   -- Keep the stock warning and page controls visible on long vendor names.
   local where=row.location and '   •   '..row.location or ''
   fit(self.hint2,row.note,728,where..guide)
   if clipped(self.hint2,728) then fit(self.hint2,row.note..where,728,guide) end
   local note=scan and ('Checking '..scan.pos..' / '..scan.limit..'    •    Leave this tab to stop') or
    t.scanNote and (t.scanNote..'    •    '..row.hint) or row.hint
   fitMoney(self.keyboardHint,note,728,15)
   if clipped(self.keyboardHint,728) and row.flip then
    local a=row.flip
    fitMoney(self.keyboardHint,(a.risk and a.risk..'   •   ' or '')..'AH '..a.age..'   •   +'..coins(a.profit,'')..' per pack after fee',728,15)
   end
   return
  end
  if row.flag then
   self.channel:SetText('Sales  /  Review repeats')
   reportTabs(self,t)
   local r=row.flag.r
   local stamp='%d %b %H:%M:%S'
   local when=read(date,stamp,r.at) or 'Older receipt'
   local other=read(date,stamp,row.flag.other.at) or 'Older receipt'
   marketSummary(self,row.result,row.label,'This entry   '..when,'After fee',coins(r.total-r.cut,' '),
    'Match   '..other..'    /    '..math.abs(r.at-row.flag.other.at)..'s apart')
   self.hint:SetText(pick..(r.countAgain and ' Exclude repeat' or ' Count as separate sale')..'    '..back..' Back')
   self.hint2:SetText(row.flag.multi and 'Several items repeated together. Check against your mail.' or 'Possible repeat. Include only if you received a second payment.')
   self.keyboardHint:SetText((r.countAgain and 'Included in totals' or 'Excluded from totals')..'   •   Both entries kept.   '..t.index..' / '..#t.items)
   return
  end
  local sales=t.auction=='ahSales'
  local totals=row.summary
  local r=row.receipt
  if sales and totals.receipts>0 then
   fitMoney(self.channel,'30d received   '..coins(totals.received,' '),342)
   if clipped(self.channel,342) then self.channel:SetText('30d  '..coins(totals.received,'')) end
  else self.channel:SetText('Auction House  /  '..(sales and 'Sales' or 'Purchases')) end
  reportTabs(self,t)
  self.hint:SetText((r and sales and pick..(r.cost and '  Review cost      ' or '  Set cost      ') or '')..'Left / Right  Tabs      '..back..'  Back')
  self.hint2:SetText(sales and 'Open your mailbox before collecting auction gold.' or 'Vendor purchases, PadChat orders and auction mail.')
  self.keyboardHint:SetText(self:PadHints() and ('Up / Down  Move     '..(ps and 'L1 / R1' or 'LB / RB')..'  Page') or 'Scroll to change pages.')
  if sales and totals.receipts>0 then
   local covered=totals.count+totals.estimates
   local label,amount=outcome(totals.projected,totals.inferred+totals.estimates>0)
   local profit=covered==0 and 'Profit unknown  •  No costs matched' or
    label..'  '..amount..'    •    '..covered..' of '..totals.receipts..' sales with costs'
   local known,estimated=totals.count-totals.inferred,totals.inferred+totals.estimates
   if known>0 and estimated>0 then
    local actual,net=outcome(totals.knownNet,false)
    local forecast,expected=outcome(totals.estimatedNet,true)
    profit=actual..' ('..known..') '..net..'    /    '..forecast..' ('..estimated..') '..expected
    if covered<totals.receipts then profit=profit..'    /    '..covered..' of '..totals.receipts..' sales with costs' end
   end
   fitMoney(self.keyboardHint,'30d sold  '..coins(totals.gross,' ')..'    Fees  '..coins(totals.fees,' ')..'    '..profit,732)
   if clipped(self.keyboardHint,732) then fitMoney(self.keyboardHint,'30 days    '..profit,732) end
  end
  if not r then
   if row.result then
    marketSummary(self,row.result,row.label,'Sold count only. Sale price unknown.','Profit','Unknown')
    local context=read(askingPrices,row.historyID)
    if context then (totals.receipts>0 and self.hint2 or self.keyboardHint):SetText(context) end
   else self.preview:SetText(row.label) end
   return
  end
  local age=math.floor(((read(time) or r.at)-r.at)/86400)
  local when=age==0 and 'Seen today' or 'Seen '..age..'d ago'
  local net=r.total-r.cut
  if sales then
   local cost=r.cost or row.suggested
   local approx=not r.cost or r.basis=='Recipe'
   local basisLine=cost and ((approx and 'Est. cost  ' or 'Cost  ')..coins(cost,' ')) or 'Cost unknown'
   marketSummary(self,row.result,row.label,'Sold  '..coins(r.total,' ')..'     Fee  '..coins(r.cut,' '),
    row.outcome or 'Profit',row.amount or 'Unknown','After fee  '..coins(net,' ')..'     '..basisLine)
   if cost then
    local basis=({Craft='Crafted',Recipe='Inferred',Purchase='Resale',Manual='Manual'})[r.basis] or r.estimateSource or 'Recorded'
    local refs=references(r.orders)
    fit(self.hint2,when..'    Cost source  '..basis..(refs~='' and '    '..refs or ''),732)
   else
    self.hint2:SetText(when..'    No matching costs. Proceeds counted, profit excluded.')
   end
  else
   marketSummary(self,row.result,row.label,when..'    /    Average each  '..coins(math.floor(r.total/r.qty+.5),' '),'Paid',coins(r.total,' '))
   self.hint2:SetText((r.vendor and ('Vendor   '..r.vendor..'    /    ') or '')..'Total paid     '..coins(totals.sum,' '))
  end
 end
end
function P:ObserveRecipeSales()
 local now=read(time)
 if not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player')) then return end
 local api=C_AuctionHouse
 local rows=read(api and api.GetOwnedAuctions)
 if type(rows)~='table' or secretItem(rows) then return end
 local state=preferences(self)
 local sold=type(state.observedSales)=='table' and state.observedSales or {}
 local status=Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
 local active=Enum and Enum.AuctionStatus and Enum.AuctionStatus.Active or 0
 local listed={}
 local posts=deposits(state,now)
 for _,v in ipairs(rows) do
  if not secretItem(v) and type(v)=='table' and not secretItem(v.status) then
   local offer=validAmount(v.auctionID) and posts[v.auctionID]
   if v.status==status then
    if offer then posts[v.auctionID]=nil end
   elseif v.status==active then
    local key=v.itemKey
    local item=not secretItem(key) and type(key)=='table' and positive(key.itemID) and key.itemID or nil
    local qty=validAmount(v.quantity) and v.quantity or nil
    local price=validAmount(v.buyoutAmount) and v.buyoutAmount or nil
    if offer and not offer.lostAt then
     -- Missing fields on a refresh neither prove nor disprove a match.
     -- Any definite contradiction rules out using the full deposit.
     if item and item~=offer.id or qty and qty~=offer.qty or price and price~=offer.price then
      posts[v.auctionID]=nil
     elseif item and qty and price and price>0 then
      offer.confirmed=true
      -- A cached countdown can repeat for minutes. Anchor it once.
      if not validAmount(offer.ends) and positive(v.timeLeftSeconds) and v.timeLeftSeconds<=7*86400 then
       offer.ends=now+v.timeLeftSeconds
      end
     end
    end
    if item and positive(qty) then
     listed[#listed+1]={id=item,qty=qty,price=price and price>0 and price or nil}
    end
   end
  end
 end
 if self.auctionOpen then self.activeListings=listed end
 for _,row in ipairs(rows) do
  if not secretItem(row) and type(row)=='table' and not secretItem(row.status) and row.status==status
    and validAmount(row.auctionID) and row.auctionID>0 and positive(row.quantity)
    and not secretItem(row.itemKey) and type(row.itemKey)=='table' and positive(row.itemKey.itemID)
    and not sold[row.auctionID] then
   sold[row.auctionID]={id=row.itemKey.itemID,qty=row.quantity,at=now}
  end
 end
 local ids={}
 for id,v in pairs(sold) do
  if validAmount(id) and recentSale(v,now) then ids[#ids+1]=id else sold[id]=nil end
 end
 if #ids>1000 then
  table.sort(ids,function(a,b) return sold[a].at>sold[b].at or sold[a].at==sold[b].at and a>b end)
  for i=1001,#ids do sold[ids[i]]=nil end
 end
 state.observedSales=sold
 if self.tool and self.tool.book then self.tool.book.seller=nil end
end

P.toolModules.ledger={
 recentSale=recentSale,receiptProfits=receiptProfits,
}
