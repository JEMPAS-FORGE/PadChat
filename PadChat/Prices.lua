-- Market quotes, recipe price scans and craft cost calculations.
local _,P=...
local recipeBookModule=P.toolModules.recipeBook
local preferences,read,positive,current=recipeBookModule.preferences,recipeBookModule.read,recipeBookModule.positive,recipeBookModule.current
local planned=recipeBookModule.planned
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,auctionText,keyStamp,marketOK=auctionBrowseModule.validAmount,auctionBrowseModule.auctionText,auctionBrowseModule.keyStamp,auctionBrowseModule.marketOK
local toolsModule=P.toolModules.tools
local coins,secretItem=toolsModule.coins,toolsModule.secretItem

-- Last observed asking prices, per character and auction market.
do
 local function prices(p,create,rate)
  local s=preferences(p)
  if type(s.askHistory)~='table' then
   if not create then return end
   s.askHistory={}
  end
  local key=(rate or p.recipeRate)==15 and 'neutral' or 'local'
  if type(s.askHistory[key])~='table' then
   if not create then return end
   s.askHistory[key]={}
  end
  return s.askHistory[key]
 end
 function P:RecordAsk(id,amount)
  local now=read(time)
  if not positive(id) or not validAmount(amount) or amount<1 or not validAmount(now)
   or not self.db or not auctionText(read(UnitGUID,'player')) then return end
  local book=prices(self,true)
  local list=book[id]
  if type(list)~='table' then
   if not self.askCounts or self.askCounts.book~=book then
    local n=0
    for _ in pairs(book) do n=n+1 end
    self.askCounts={book=book,n=n}
   end
   if self.askCounts.n>=600 then
    local oldest,stamp
    for key,v in pairs(book) do
     local t=type(v)=='table' and type(v[1])=='table' and tonumber(v[1].at) or 0
     if not stamp or stamp>t then oldest,stamp=key,t end
    end
    book[oldest]=nil
   else self.askCounts.n=self.askCounts.n+1 end
   list={};book[id]=list
  end
  local day=math.floor(now/86400)
  if type(list[1])=='table' and list[1].day==day and validAmount(list[1].at)
   and now-list[1].at>=900 then list.earlier={at=list[1].at,price=list[1].price} end
  if type(list[1])=='table' and list[1].at==now and list[1].price==amount then return end
  if type(list[1])~='table' or list[1].day~=day then table.insert(list,1,{}) end
  list[1]={day=day,at=now,price=amount}
  list[9]=nil
 end
 function P:PriceContext(id,amount,rate)
  local book=prices(self,false,rate)
  local now=read(time)
  local list=book and book[id]
  if type(list)~='table' or not validAmount(now) or not validAmount(amount) or amount<1 then return end
  local points,day={},math.floor(now/86400)
  for _,v in ipairs(list) do
   if type(v)=='table' and validAmount(v.day) and v.day<day and day-v.day<=7
    and validAmount(v.price) and v.price>0 then points[#points+1]=v.price end
  end
  local earlier=list.earlier
  local today=#points==0 and type(earlier)=='table' and validAmount(earlier.at)
   and math.floor(earlier.at/86400)==day and validAmount(earlier.price) and earlier.price>0
  if today then points[1]=earlier.price end
  if #points==0 then return end
  table.sort(points)
  local mid=math.floor((#points+1)/2)
  local base=math.floor((points[mid]+points[#points-mid+1])/2+.5)
  local change=math.floor(math.abs(amount/base-1)*100+.5)
  local note=change<1 and 'Similar price' or change..'% '..(amount>base and 'above' or 'below')
  return note..'  /  '..(today and 'Earlier today' or #points==1 and 'Previous day seen' or #points..'-day median')..'  '..coins(base,' '),base
 end
 function P:BankValue()
  local s=preferences(self)
  local now=read(time)
  local bank=s.bank
  if not validAmount(now) or not bank or bank.partial or type(bank.items)~='table' then return end
  local total,priced,kinds=0,0,0
  for id,qty in pairs(bank.items) do
   kinds=kinds+1
   local best
   for _,book in pairs(s.askHistory or {}) do
    local entry=type(book)=='table' and type(book[id])=='table' and book[id][1]
    if type(entry)=='table' and validAmount(entry.at) and entry.at<=now and now-entry.at<7*86400
     and validAmount(entry.price) and (not best or entry.at>best.at) then best=entry end
   end
   if best and positive(qty) and validAmount(total+best.price*qty) then
    priced=priced+1;total=total+best.price*qty
   end
  end
  if kinds==0 then return 'Bank empty' end
  if priced==0 then return 'Bank saved. Check prices at the Auction House.' end
  return 'Listed value  '..coins(total,' ')..'    /    '..priced..' of '..kinds..' items priced in 7 days'
 end
end

-- Price recipes from the open profession. Keep the sample separate from actual
-- commodity quotes. No events or timers here can confirm an order.
local function ingredients(r)
 local req={}
 if r.incomplete or not positive(r.output) or not positive(r.yieldMin) or r.yieldMin~=r.yieldMax then return end
 for _,v in ipairs(r.parts) do
  if v.alternative or not positive(v.item) or not positive(v.qty) then return end
  req[v.item]=(req[v.item] or 0)+v.qty
 end
 return next(req) and req
end
local function depth(id,key,commodity)
 local api=C_AuctionHouse
 local token=commodity and id or key
 local full=commodity and api.HasFullCommoditySearchResults or api.HasFullItemSearchResults
 local count=commodity and api.GetNumCommoditySearchResults or api.GetNumItemSearchResults
 local get=commodity and api.GetCommoditySearchResultInfo or api.GetItemSearchResultInfo
 if read(full,token)~=true then return nil,'Partial data' end
 local n=read(count,token)
 if not validAmount(n) or n>5000 then return nil,'No data' end
 local rows,seen={},{}
 for i=1,n do
  local v=read(get,token,i)
  if type(v)~='table' or not positive(v.quantity) or not validAmount(v.auctionID) or seen[v.auctionID]
   or secretItem(v.containsOwnerItem) or secretItem(v.containsAccountItem) then return nil,'Check price' end
  seen[v.auctionID]=true
  local q,price=v.quantity
  if commodity then
   if secretItem(v.itemID) or v.itemID~=id or not validAmount(v.unitPrice) or v.unitPrice==0 then return nil,'Check price' end
   price=v.unitPrice
   if v.containsAccountItem or v.containsOwnerItem then
    if not validAmount(v.numOwnerItems) or v.numOwnerItems>q or v.containsAccountItem and not v.containsOwnerItem then
     return nil,'Own listings'
    end
    q=q-v.numOwnerItems
   end
  else
   if secretItem(v.itemKey) or keyStamp(v.itemKey)~=keyStamp(key) or q~=1 then return nil,'Variants' end
   if secretItem(v.buyoutAmount) then return nil,'Check price' end
   if not v.containsOwnerItem and not v.containsAccountItem and validAmount(v.buyoutAmount) and v.buyoutAmount>0 then price=v.buyoutAmount end
  end
  if price and q>0 then rows[#rows+1]={q=q,price=price} end
 end
 table.sort(rows,function(a,b) return a.price<b.price end)
 if not rows[1] then return nil,'No listings' end
 return rows
end
function P:FlipPreferences() return preferences(self) end
function P:FlipDepth(id,key,commodity) return depth(id,key,commodity) end
function P:FlipKeyMatches(a,b)
 local k=keyStamp(a)
 return k and k==keyStamp(b)
end
function P:FlipMarketReady(f) return marketOK(self,f) end
local function marginLabel(percent)
 if percent~=0 and math.abs(percent)<.1 then return percent<0 and '-<0.1%' or '<0.1%' end
 return (string.format('%.1f',percent):gsub('%.0$',''))..'%'
end
-- Capture once per visit. A player's combat target can change independently
-- of the auctioneer. Prefer the interacting NPC, then localized zone names.
local neutralNPC={[9858]=true,[15681]=true,[15677]=true,[8661]=true,[9857]=true}
local factionNPC={}
for _,id in ipairs({8670,8719,15659,9859,8720,8669,8724,8673,9856,8674,8722,8672,8721,15675,15686,15676,15684,15682,15683}) do factionNPC[id]=true end
local areas={[33]='Stranglethorn Vale',[440]='Tanaris',[618]='Winterspring',
 [1519]='Stormwind City',[1537]='Ironforge',[1657]='Darnassus',[1637]='Orgrimmar',[1638]='Thunder Bluff',[1497]='Undercity'}
function P:RecipeHouse()
 local guid=read(UnitGUID,'npc')
 local id=type(guid)=='string' and tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))
 if neutralNPC[id] then return 15 end
 if factionNPC[id] then return 5 end
 local zone=read(GetRealZoneText) or read(GetZoneText)
 local town=read(GetSubZoneText)
 if town=='Booty Bay' or town=='Gadgetzan' or town=='Everlook' then return 15 end
 if type(zone)=='string' and zone~='' then
  for area,name in pairs(areas) do
   if zone==name or zone==read(C_Map and C_Map.GetAreaInfo,area) then
    return area<1000 and 15 or 5
   end
  end
 end
 return 5,true
end
-- Price each tier only up to its listed quantity. Never present a
-- partial fill as the cost of a whole batch.
local function costFor(rows,qty)
 local sum=0
 for _,level in ipairs(rows) do
  local take=math.min(qty,level.q)
  sum=sum+take*level.price;qty=qty-take
  if not validAmount(sum) then return nil,'Check values' end
  if qty==0 then return sum end
 end
 return nil,rows.more and 'Refresh for this quantity' or 'Low supply'
end
-- Persist only price levels for planning. No auction keys, owners, UI
-- references or order state. Use wall time across client restarts.
do
 local function ledger(p,profession)
  local pref=preferences(p)
  local k=p.recipeRate==15 and 'neutral' or 'local'
  if type(pref.recipeQuotes)~='table' then pref.recipeQuotes={} end
  local markets=pref.recipeQuotes
  if type(markets[k])~='table' then markets[k]={} end
  local books=markets[k]
  if type(books[profession])~='table' then books[profession]={} end
  return books[profession]
 end
 function P:SaveRecipeQuote(s,id,v)
  local wall=read(time)
  if not positive(id) or not validAmount(wall) or wall==0 or not v.at then return end
  local levels={}
  if v.rows and v.rows[1] then
   for _,row in ipairs(v.rows) do
    if not positive(row.q) or not validAmount(row.price) or row.price==0 then return end
    if levels[#levels-1]==row.price then
     levels[#levels]=levels[#levels]+row.q
    elseif #levels>=128 then
     levels.more=true;break
    else
     levels[#levels+1]=row.price;levels[#levels+1]=row.q
    end
   end
  elseif v.reason=='No listings' then levels.empty=true
  else return end
  local quotes=ledger(self,s.profession)
  levels.at=wall-math.max(0,math.floor(GetTime()-v.at))
  if not quotes[id] then
   local n,oldest,key=0,math.huge
   for item,sample in pairs(quotes) do
    local stamp=type(sample)=='table' and validAmount(sample.at) and sample.at or 0
    if stamp<oldest then oldest,key=stamp,item end
    n=n+1
   end
   if n>=1024 and key then quotes[key]=nil end
  end
  quotes[id]=levels
 end
 local function unpackQuote(q,wall,now)
  if type(q)~='table' or not validAmount(q.at) or q.at<=0 or q.at>wall then return end
  local at=now-(wall-q.at)
  if q.empty==true and #q==0 then return {at=at,reason='No listings'} end
  if #q<2 or #q>128 or #q%2~=0 then return end
  local rows,prev={},0
  for i=1,#q,2 do
   if not validAmount(q[i]) or q[i]<=prev or not validAmount(q[i+1]) or q[i+1]==0 then return end
   rows[#rows+1]={price=q[i],q=q[i+1]};prev=q[i]
  end
  rows.more=q.more==true
  return {at=at,rows=rows}
 end
 -- A shared ingredient may be cached by several professions. Use the
 -- newest snapshot for this market once, even if it has no listings.
 function P:SavedMaterialCost(state,id,qty)
  local wall,now=read(time),GetTime()
  local books=state.recipeQuotes
  books=type(books)=='table' and books[self.recipeRate==15 and 'neutral' or 'local']
  if type(books)~='table' or not validAmount(wall) then return end
  local best
  for _,book in pairs(books) do
   local q=type(book)=='table' and unpackQuote(book[id],wall,now)
   if q and (not best or q.at>best.at or q.at==best.at and not q.rows) then best=q end
  end
  if best and best.rows then
   local cost=costFor(best.rows,qty)
   if cost then return cost,math.max(0,math.floor(now-best.at)) end
  end
 end
 -- Plan prices are estimates. Read the active market and its saved depth
 -- only. A listing for the finished item is not needed to cost the inputs.
 function P:PlanCosts(t)
  local b=t.book
  local r,g=current(b)
  if b.edit==0 then return 0,0 end
  if r.incomplete or #r.parts==0 or #r.parts>48 then return 'Incomplete','Incomplete' end
  for _,part in ipairs(r.parts) do
   if part.alternative then return 'Choice required','Choice required' end
   if not positive(part.item) or not positive(part.qty) then return 'Incomplete','Incomplete' end
  end
  local wall,now=read(time),GetTime()
  local saved=b.state.recipeQuotes
  saved=type(saved)=='table' and saved[b.rate==15 and 'neutral' or 'local']
  saved=type(saved)=='table' and saved[r.profession or g.name]
  local full,spent,oldest=0,0,nil
  local function quote(id)
   local q
   local function consider(pass)
    local v=pass and pass.data and pass.data[id]
    if v and v.at and (pass.complete or pass.manual or pass.quick) and (not q or v.at>q.at) then q=v end
   end
   consider(b.prices);consider(b.quick);consider(b.marketRank)
   if not q and type(saved)=='table' and validAmount(wall) then q=unpackQuote(saved[id],wall,now) end
   if q then oldest=math.min(oldest or now,q.at) end
   return q
  end
  local function add(total,q,qty)
   if type(total)~='number' or qty==0 then return total end
   if not q or not q.rows then
    if q and q.reason=='No listings' then return 'No listings' end
    return b.prices and 'Checking...' or 'Check prices'
   end
   local cost,why=costFor(q.rows,qty)
   if not cost then return why=='Low supply' and why or 'Refresh prices' end
   return validAmount(total+cost) and total+cost or 'Check values'
  end
  -- MaterialRows already groups repeated ingredients and scales them
  -- to the edit count. Include every row, including offscreen ingredients.
  for _,row in ipairs(t.items) do
   if not positive(row.item) or not positive(row.qty) then return 'Incomplete','Incomplete' end
   local q=quote(row.item)
   full=add(full,q,row.qty)
   local need,uncertain=row.missing,row.checkBank
   if not row.recipeStock and validAmount(row.bags) then
    local have,_,_,_,_,stale=self:Supply(row.item,row.bags,row.qty,0,true)
    need=have and math.max(0,row.qty-have)
    uncertain=stale and positive(need)
   end
   if uncertain then spent='Check bank'
   elseif not validAmount(need) then spent='Check bags'
   elseif row.ordered and not row.ordered.confirmed then spent='Check order'
   else spent=add(spent,q,need) end
  end
  return full,spent,oldest and math.max(0,math.floor(now-oldest))
 end
 function P:RestoreRecipeQuotes(s)
  local wall,now=read(time),GetTime()
  if not validAmount(wall) then return end
  local quotes=ledger(self,s.profession)
  for id in pairs(s.wanted) do
   local v=unpackQuote(quotes[id],wall,now)
   if v then
    s.data[id]=v;s.at=math.min(s.at or now,v.at)
   end
  end
  if not s.at then return end
  s.complete=true;s.running=false;s.restored=true;s.house=s.field.house
  s.field=nil;s.wanted=nil
  self.recipeVisit.completed[s.profession]=s
  return true
 end
end
local function quoteAge(age)
 if age<60 then return age..'s' end
 if age<3600 then return math.floor(age/60)..'m' end
 if age<86400 then return math.floor(age/3600)..'h' end
 return math.floor(age/86400)..'d'
end
local function profit(t,r,snapshot,cash)
 local req=ingredients(r)
 if not req then
  if r.incomplete then return nil,'Recipe incomplete' end
  if not positive(r.output) or not positive(r.yieldMin) then return nil,'Output unknown' end
  if r.yieldMin~=r.yieldMax then return nil,'Variable yield' end
  for _,part in ipairs(r.parts) do if part.alternative then return nil,'Choice of materials' end end
  return nil,'Missing recipe data'
 end
 local n=planned(t.book.state,r.id) or 1
 if current(t.book)==r and t.book.edit then n=math.max(1,t.book.edit) end
 if snapshot then n=1 end
 -- Only use a single source for a recipe. Keep a previously priced
 -- recipe visible until the new pass has all its inputs.
 local book=t.book
 local function ready(pass)
  if not pass then return false end
  local function available(id)
   local v=pass.data[id]
   return v and (v.rows or v.reason=='No listings')
  end
  if not available(r.output) then return false end
  for id,num in pairs(req) do if (not cash or cash[id].covered<num*n) and not available(id) then return false end end
  return true
 end
 local scan=snapshot
 if not scan then
  local rank=book.marketRank
  if ready(book.prices) then scan=book.prices
  elseif ready(book.quick) then scan=book.quick
  elseif rank and rank.complete and ready(rank) then scan=rank
  else scan=book.prices or book.quick and book.quick.data[r.output] and book.quick or rank end
 end
 if not scan then return nil,'Waiting for prices' end
 local function prices(id)
  if not scan.complete and not (scan.manual and scan.running or scan.quick) then return nil,book.checkNote and 'No price' or scan.running and 'Checking...' or 'Check all' end
  local v=scan.data[id]
  if not v then return nil,scan.running and 'Checking...' or (scan.section or scan.restored) and 'Not checked' or 'No listings' end
  return v.rows,v.reason,v.at
 end
 local sale,msg,at=prices(r.output)
 if not sale then return nil,msg end
 local cost=0
 for id,num in pairs(req) do
  local left=num*n
  if cash then
   left=left-cash[id].covered
   cost=cost+cash[id].paid
  end
  if left>0 then
   local rows,why,stamp=prices(id)
   if not rows then return nil,why end
   at=math.min(at,stamp)
   local subtotal,reason=costFor(rows,left)
   if not subtotal then return nil,reason end
   cost=cost+subtotal
  end
 end
 local units=r.yieldMin*n
 local sales=sale[1].price*units
 if not validAmount(cost) or (cost==0 and not cash) or not validAmount(sales) or sales==0 then return nil,'Check values' end
 local rate=t.book.rate==15 and 15 or 5
 local fee=math.floor(sales/100)*rate+math.floor((sales%100)*rate/100)
 local net=sales-fee-cost
 local label=(net<0 and '-' or '+')..coins(math.abs(net),' ')
 return {net=net,margin=net/sales*100,roi=cost>0 and net/cost*100 or nil,cash=cash~=nil,units=units,each=sale[1].price,cost=cost,sales=sales,cut=fee,rate=rate,priceAt=at,age=math.floor(GetTime()-at)},label
end
function P:RecipeMargin(t,r) return profit(t,r) end
local function canPrice(p,s)
 return s and (p.tool==s.tool or not p.tool and s.field.recipeEdit and s.field.recipeEdit.tool==s.tool) and s.tool.book.prices==s and p.searchField==s.field and
  p.auctionOpen and not p.auctionPaused and not p.order and not p.tvActionFailed and not InCombatLockdown()
  and not p:TradeActive() and s.field.auctionVisit==p.auctionVisit and marketOK(p,s.field)
  and not (s.field.job and s.field.job.waiting)
end
-- Build a queue from the current view, retaining completed items when
-- the player changes category or moves from a quick check to Check all.
local function priceQueue(s,b)
 local seen,recipes={},{}
 s.ids={};s.pos=1;s.recipes={};s.pending={};s.checked=0
 s.view=b.items;s.lines=b.lines or 5;s.page=math.ceil(b.row/s.lines);s.loading=nil;s.wait=nil
 local function add(id)
  if s.data[id] then return 0 end
  if not seen[id] then s.ids[#s.ids+1]=id;seen[id]=#s.ids end
  return seen[id]
 end
 local function include(r)
  if not r or recipes[r.id] then return end
  recipes[r.id]=true
  local req=ingredients(r)
  if not req then return end
  s.recipes[#s.recipes+1]=r
  local pending={count=0}
  local function requirePrice(id)
   if add(id)==0 then return end
   pending.count=pending.count+1
   local list=s.pending[id] or {}
   list[#list+1]=pending;s.pending[id]=list
  end
  requirePrice(r.output)
  for id in pairs(req) do if id~=r.output then requirePrice(id) end end
  if pending.count==0 then s.checked=s.checked+1 end
 end
 include(current(b))
 for i=(s.page-1)*s.lines+1,s.page*s.lines do include(b.items[i]) end
 for _,r in ipairs(b.items) do include(r) end
 if not s.section then
  for _,r in ipairs(b.groups[b.group].items) do include(r) end
 end
end
local function publishPrices(p,s)
 local t=s.tool
 p.priceScan=nil;t.book.prices=nil;s.running=false
 -- If an item failed twice, keep the last valid sample and its age.
 -- An actual empty listing result always supersedes an old price.
 local previous=s.field.rank
 local missing=0
 for id,v in pairs(s.data) do
  if v.failed then
   missing=missing+1
   local old=previous and previous.complete and previous.data[id]
   if old and (old.rows or old.reason=='No listings') then
    s.data[id]=old;s.at=math.min(s.at,old.at)
   end
  end
 end
 if missing>0 then t.book.checkNote=missing==1 and '1 price unavailable' or missing..' prices unavailable' end
 if s.at and not s.section then
  if p.rankScan then p.rankScan.running=false;p.rankScan=nil end
  s.complete=true;s.finished=GetTime();s.house=s.field.house
  s.field.rank=s;p.recipeSnapshot=s
  s.field.ranks[s.profession]=s
  if missing>0 and s.field.quick then
   s.field.quick.resume=true
  else
   s.field.quick=nil;s.field.quickByProfession[s.profession]=nil;t.book.quick=nil
  end
  p.recipeVisit.completed[s.profession]=s
  if t.book.ranked then t.book.previousTop=true end
 elseif s.at and s.section then
  local f=s.field
  local old=f.rank
  local data,recipes={},{}
  local oldest=GetTime()
  -- Keep an item sample together with its original timestamp.
  for _,r in ipairs(t.book.groups[t.book.group].items) do
   if ingredients(r) then recipes[#recipes+1]=r end
  end
  if old and old.complete then
   for id,v in pairs(old.data) do
    data[id]=v;oldest=math.min(oldest,v.at)
   end
  end
  for id,v in pairs(s.data) do
   data[id]=v;oldest=math.min(oldest,v.at)
  end
  local incomplete=false
  local function checked(id)
   local v=data[id]
   return v and (v.rows or v.reason=='No listings')
  end
  for _,r in ipairs(recipes) do
   if not checked(r.output) then incomplete=true;break end
   for id in pairs(ingredients(r)) do
    if not checked(id) then incomplete=true;break end
   end
   if incomplete then break end
  end
  local rank={complete=true,section=incomplete,recipes=recipes,at=oldest,data=data,house=f.house,
   profession=s.profession,visit=s.visit}
  f.rank=rank;f.ranks[s.profession]=rank;p.recipeSnapshot=rank
  p.recipeVisit.completed[s.profession]=rank
  p.rankScan=nil
 end
 s.field=nil;s.tool=nil;s.ids=nil;s.pending=nil;s.key=nil;s.view=nil;s.retried=nil;s.borrowed=nil
 if p.tool==t then p:DrawTools() end
end
function P:PriceRecipes(t,section)
 if self.tool~=t or not t.book or t.book.edit then return end
 local b,f,api=t.book,self.searchField,C_AuctionHouse
 if not f or not f.market then return end
 if self.priceScan then
  local active=self.priceScan
  if active.tool~=t or section then return end
  if active.section then
   -- Promoting an automatic category check must refresh old quotes too.
   if active.borrowed then
    for id in pairs(active.borrowed) do active.data[id]=nil end
    active.borrowed=nil;active.at=nil
    for _,v in pairs(active.data) do active.at=math.min(active.at or v.at,v.at) end
   end
   active.section=false;active.reorder=true;b.quickDue=nil;b.checkNote=nil
  end
  self:DrawTools();return
 end
 if not api or not api.SendSearchQuery or not api.MakeItemKey or not api.IsThrottledMessageSystemReady then
  if not section then self:VoiceChannelNotice('Price checks are unavailable here.') end
  return
 end
 local now=GetTime()
 local scan={field=f,tool=t,visit=self.auctionVisit,data={},running=true,manual=true,
  profession=b.groups[b.group].name,section=section,retried={},deadline=now+120}
 -- Automatic checks fill holes in the selected category. Never use
 -- prior visits to seed an explicit full refresh.
 local rank=f.rank
 if section and rank and rank.complete then
  scan.borrowed={}
  for id,v in pairs(rank.data) do
   if v.rows or v.reason=='No listings' then
    scan.borrowed[id]=true;scan.data[id]=v
   end
  end
 end
 if f.quick and (section or f.quick.resume or b.checkNote or not rank or not rank.complete or rank.section) then
  for id,v in pairs(f.quick.data) do
   if (v.rows or v.reason=='No listings') and (section or now-v.at<900) then
    if scan.borrowed then scan.borrowed[id]=true end
    scan.data[id]=v;scan.at=math.min(scan.at or v.at,v.at)
   end
  end
 end
 priceQueue(scan,b)
 if section and not scan.ids[1] then return end
 if #scan.recipes==0 then
  if not section then self:VoiceChannelNotice('No recipes with fixed outputs and ingredients.') end
  return
 end
 b.prices=scan
 if not canPrice(self,scan) then
  b.prices=nil;b.checkNote='Auction House unavailable'
  self:DrawTools();return
 end
 if not section then b.showTop=nil end;b.pausedAt=nil;b.checkNote=nil;b.quickDue=nil
 self.priceScan=scan
 if not scan.ids[1] then publishPrices(self,scan);return end
 self:PollRecipePrices()
 if self.tool==t then self:DrawTools() end
end
function P:StopRecipePrices(reason)
 local s=self.priceScan
 if not s then return end
 s.running=false;self.priceScan=nil
 if reason and self.db then
  -- One small local diagnostic, no character names or draft contents.
  self.db.lastRecipePause={at=read(time),reason=reason,checked=s.checked,total=#s.recipes,
   category=s.section==true,item=s.id or s.ids[s.pos],misses=s.noReply or 0}
 end
 if s.tool.book.prices==s then
  local b=s.tool.book
  b.pausedAt=s.checked..' / '..#s.recipes
  b.prices=nil;b.checkNote=reason or 'Check stopped';b.quickDue=nil
  if s.field.quick and not s.section then s.field.quick.resume=true end
 end
end
local function storePrice(p,s,rows,reason)
 local now=GetTime()
 local failed=not rows and (reason=='No response' or reason=='Unavailable' or reason=='No item key' or reason=='Item loading')
 local id=s.id
 local t=s.tool
 if failed and not s.retried[id] then
  -- Give slow items a second chance at the back, never in a tight loop.
  s.retried[id]=true
  s.ids[#s.ids+1]=id
 else
  s.at=s.at or now
  -- A malformed or incomplete reply is not evidence a listing disappeared.
  local previous=s.field.rank
  local keep=not rows and reason~='No listings' and previous and previous.complete and previous.data[id]
  local entry={rows=rows,reason=not rows and reason or nil,at=now,failed=failed or not not keep}
  s.data[id]=entry
  if rows and rows[1] then pcall(p.RecordAsk,p,id,rows[1].price) end
  for _,pending in ipairs(s.pending[id] or {}) do
   pending.count=pending.count-1
   if pending.count==0 then s.checked=s.checked+1 end
  end
  s.pending[id]=nil
  if not entry.failed then
   p:SaveRecipeQuote(s,id,entry)
   local q=s.field.quick or {quick=true,data={}}
   s.field.quick=q;s.field.quickByProfession[s.profession]=q;t.book.quick=q;q.data[id]=entry
  end
 end
 s.noReply=failed and (s.noReply or 0)+1 or 0
 s.pos=s.pos+1;s.id=nil;s.key=nil;s.deadline=now+120;s.wait=nil
 if not s.received and (s.noReply>=8 or not s.ids[s.pos] and s.noReply>0 and not s.reorder and s.view==t.book.items) then
  p:StopRecipePrices(reason=='Item loading' and 'Item info unavailable' or 'No response from the Auction House')
  if p.tool==t then p:DrawTools() end
  return
 end
 if not failed then s.received=true end
 if not s.ids[s.pos] and not s.reorder and s.view==t.book.items then publishPrices(p,s);return end
 if p.tool==t then p:DrawTools() end
end
function P:RecipePriceEvent(event,arg)
 local s=self.priceScan
 if not s then return end
 if event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD'
   or event=='TRADE_SHOW' or event=='PLAYER_REGEN_DISABLED' then
  local message=({ADDON_ACTION_BLOCKED='WoW blocked PadChat',ADDON_ACTION_FORBIDDEN='WoW blocked PadChat',
   TRADE_SHOW='Trade opened',PLAYER_REGEN_DISABLED='Combat started'})[event]
  self:StopRecipePrices(message or 'Auction House closed');return
 end
 if not s.id or secretItem(arg) then return end
 local commodity=event=='COMMODITY_SEARCH_RESULTS_UPDATED'
 if not commodity and event~='ITEM_SEARCH_RESULTS_UPDATED' then return end
 if commodity and arg~=s.id or not commodity and keyStamp(arg)~=keyStamp(s.key) then return end
 if not canPrice(self,s) then self:StopRecipePrices('Auction view changed');return end
 local ok,rows,why=pcall(depth,s.id,s.key,commodity)
 if self.priceScan==s then storePrice(self,s,ok and rows or nil,ok and why or 'Unavailable') end
end
function P:PollRecipePrices()
 local s=self.priceScan
 local now=GetTime()
 if not s then
  local t=self.tool
  if not t or not t.book or InCombatLockdown() then return end
  local b=t.book
  if b.quickDue and now>=b.quickDue and not b.miss and not b.edit and not b.ranked and not self.topKey then
   b.quickDue=nil
   local snapshot=self.searchField and self.searchField.rank
   -- Reopening All with a partial snapshot must not start a whole scan.
   if not (snapshot and snapshot.complete and b.tab==1 and not b.filter) then
    self:PriceRecipes(t,true)
    return
   end
  end
  if (b.checkNote or b.quick or self.searchField and self.searchField.rank) and now>=(t.priceTick or 0) then
   t.priceTick=now+1;self:DrawTools()
  end
  return
 end
 if not canPrice(self,s) then self:StopRecipePrices('Auction view changed');return end
 if now>=s.deadline then self:StopRecipePrices('Auction House busy');self:DrawTools();return end
 local b=s.tool.book
 if s.id then
  if now>=s.timeout then storePrice(self,s,nil,'No response') end
  return
 end
 if s.reorder or b.items~=s.view or s.lines~=(b.lines or 5) or math.ceil(b.row/s.lines)~=s.page then
  if s.section and (b.edit or b.ranked or b.quickDue and now<b.quickDue) then
   if b.ranked then self:StopRecipePrices();b.checkNote=nil end
   return
  end
  b.quickDue=nil;s.reorder=nil
  priceQueue(s,b)
  if not s.ids[1] then publishPrices(self,s);return end
 end
 if now<(self.nextRecipePrice or 0) then return end
 local api=C_AuctionHouse
 local function waiting(label)
  if s.wait~=label then s.wait=label;self:DrawTools() end
 end
 if read(api.IsThrottledMessageSystemReady)~=true then waiting('Waiting for the Auction House');return end
 local id=s.ids[s.pos]
 local key=read(api.MakeItemKey,id)
 if not keyStamp(key) or key.itemID~=id then
  self.nextRecipePrice=now+.8;s.id=id;storePrice(self,s,nil,'No item key');return
 end
 -- Forever can ignore requests until it has the item's auction metadata.
 -- GetItemKeyInfo primes that cache. Give it time without spending queries.
 if api.GetItemKeyInfo and not read(api.GetItemKeyInfo,key) then
  if not s.loading then
   s.loading=now
   read(C_Item and C_Item.RequestLoadItemDataByID,id)
  end
  if now-s.loading<2 then
   self.nextRecipePrice=now+.15;waiting('Loading item information');return
  end
  s.loading=nil;s.id=id;storePrice(self,s,nil,'Item loading');return
 end
 self.nextRecipePrice=now+.8
 s.id=id;s.key=key;s.timeout=now+4;s.loading=nil
 if s.wait then s.wait=nil;self:DrawTools() end
 local ok,value=pcall(api.SendSearchQuery,key,{},true)
 if self.priceScan==s and s.id==id and (not ok or secretItem(value) or value==false) then storePrice(self,s,nil,'Unavailable') end
end
-- One shared AH snapshot per cooldown, processed in bounded slices. No
-- full-house loops of SendSearchQuery, no trade or purchase calls.
local function rankAllowed(p,s)
 return s and s.field==p.searchField and p.auctionOpen and p.auctionVisit==s.visit
  and not p.order and not p.tvActionFailed and not p.auctionPaused and not InCombatLockdown()
  and not p:TradeActive() and (p.tool and p.tool.book or s.field.recipeEdit) and marketOK(p,s.field)
  and not (s.field.job and s.field.job.waiting)
end
-- Rank one craft, independent of the quantity planned for shopping.
local rankings={
 roi={label='Best investment',next='net',hint='Profit after fees divided by the cost of ingredients.'},
 net={label='Profit per craft',next='margin',hint='Coins left after ingredients and the auction fee.'},
 margin={label='Highest margin',next='sales',hint='Profit after fees divided by the selling price.'},
 sales={label='Best sellers',next='roi',hint='24h market estimate or your 30-day sales. Refresh checks prices only.'},
 mine={label='My sales',next='roi',hint='Your recorded units sold in this profession over 30 days.'},
}
local function rankMode(b)
 local key=b.state.recipeRanking
 return rankings[key] and key or 'roi'
end
local function rankRows(t,s)
 local results={}
 if not s.complete then return results,0 end
 local mode=rankMode(t.book)
 local countOnly=mode=='sales' or mode=='mine'
 -- A completed price snapshot is replaced, never edited. Renewing the
 -- 30-second sales list or changing its sort needn't reprice every craft.
 if countOnly and s.wasComplete and s.rate==t.book.rate and s.priced and s.best then return results,s.priced end
 local priced=0
 for _,r in ipairs(s.recipes) do
  local info,label=profit(t,r,s)
  if info then
   priced=priced+1
   if not countOnly and info.net>0 then results[#results+1]={r=r,label=label,net=info.net,margin=info.margin,roi=info.roi,priceAt=info.priceAt} end
  end
 end
 if countOnly then return results,priced end
 table.sort(results,function(x,y)
  if x[mode]~=y[mode] then return x[mode]>y[mode] end
  if x.net~=y.net then return x.net>y.net end
  return x.r.id<y.r.id
 end)
 while #results>10 do table.remove(results) end
 return results,priced
end
function P:StartRecipeRank(t)
 local f=self.searchField
 local api=C_AuctionHouse
 if not f or not f.market or not api or self.tool~=t or not t.book then return end
 local profession=t.book.groups[t.book.group].name
 f.ranks=f.ranks or {}
 local old=f.ranks[profession]
 f.rank=old
 if old and (old.running or old.complete) then return end
 local cache=self.recipeVisit.completed[profession] or self.recipeSnapshot
 if cache and cache.profession==profession and cache.visit==self.auctionVisit and cache.house==f.house then
  f.rank=cache;f.ranks[profession]=cache;return
 end
 self.recipeSnapshot=nil
 local s={field=f,visit=self.auctionVisit,profession=profession,recipes={},data={},wanted={},running=true,deadline=GetTime()+90}
 if not rankAllowed(self,s) then return end
 f.rank=s;f.ranks[profession]=s
 for _,r in ipairs(t.book.groups[t.book.group].items) do
   local req=ingredients(r)
   if req then
    s.recipes[#s.recipes+1]=r;s.wanted[r.output]=true
    for item in pairs(req) do s.wanted[item]=true end
   end
 end
 if #s.recipes==0 then s.running=false;s.note='No fixed yields';return end
 if self:RestoreRecipeQuotes(s) then return end
 -- Never request a full-house scan. A snapshot delivered by another
 -- scanner can also supply listings for this profession while we wait.
 self.rankScan=s;s.note='Checking recipes'
end
function P:RankEvent(event)
 local s=self.rankScan
 if not s then return end
 if event=='REPLICATE_ITEM_LIST_UPDATE' and not s.at and C_AuctionHouse.GetReplicateItemInfo then
  local n=read(C_AuctionHouse.GetNumReplicateItems)
  if validAmount(n) and n<=2000000 then
   s.n=n;s.at=GetTime();s.cursor=0;s.deadline=s.at+55
  end
 elseif event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='TRADE_SHOW'
  or event=='PLAYER_REGEN_DISABLED' or event=='AUCTION_HOUSE_CLOSED'
  or event=='REPLICATE_ITEM_LIST_UPDATE' and s.at then
  s.note='Scan interrupted';s.running=false;self.rankScan=nil
 end
end
local function readLot(s,i)
 local _,_,q,_,_,_,_,_,_,total,_,_,_,_,_,status,id,loaded=C_AuctionHouse.GetReplicateItemInfo(i)
 if not positive(id) or not s.wanted[id] then return end
 if not secretItem(status) and (status==1 or status==0 and validAmount(total) and total==0) then return end
 local v=s.data[id]
 if not v then v={at=s.at,levels={}};s.data[id]=v end
 if secretItem(status) or status~=0 or not validAmount(total) or not positive(q) or total%q~=0 or secretItem(loaded) or loaded~=true then v.reason='Incomplete';return end
 local unit=total/q
 v.levels[unit]=(v.levels[unit] or 0)+q
end
function P:PollRecipeRank()
 local s=self.rankScan
 if not s then return end
 local api=C_AuctionHouse
 local function stop(reason)
  self.rankScan=nil;s.running=false;s.note=reason
  if reason then s.data={} end
 end
 if not rankAllowed(self,s) or GetTime()>=s.deadline then stop('Choose Check all');return end
 if not s.at then return end
 if read(api.GetNumReplicateItems)~=s.n then stop('Listings changed');return end
 for i=s.cursor,math.min(s.cursor+159,s.n-1) do
  if not pcall(readLot,s,i) then stop('Scan interrupted');return end
  s.cursor=i+1
 end
 if s.cursor<s.n then s.note='Checking '..math.floor(s.cursor*100/s.n)..'%';return end
 for id,v in pairs(s.data) do
  if not v.reason then
   v.rows={}
   for price,q in pairs(v.levels) do v.rows[#v.rows+1]={price=price,q=q} end
   table.sort(v.rows,function(a,b)return a.price<b.price end)
   if v.rows[1] then
    pcall(self.RecordAsk,self,id,v.rows[1].price)
    self:SaveRecipeQuote(s,id,v)
   end
  end
  v.levels=nil
 end
 stop();s.complete=true
 -- Reuse the finished snapshot on re-opening PadChat at this same auction
 -- house. Never retain a field, the draft, or any pending request.
 s.house=s.field.house;s.field=nil;s.wanted=nil;self.recipeSnapshot=s
 self.recipeVisit.completed[s.profession]=s
 self:DrawTools()
end

-- Preview only. Never spend a receipt or change realized sales by browsing.
-- Stock order matches Supply: bags, inbox, pending purchases, personal bank.
function P:RecipeCash(t,r)
 local book=t.book
 if book.ranked or book.edit then return end
 local state,req,now=book.state,ingredients(r),read(time)
 if not req or not validAmount(now) then return end
 local crafts=planned(state,r.id) or 1
 local cash,any={},false
 for id,num in pairs(req) do
  local need=num*crafts
  local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
  local have,_,mail,bank=self:Supply(id,bags,need,0,false)
  if not have then return end
  local receipt=type(state.waitingMail)=='table' and state.waitingMail[id]
  local pending=receipt and validAmount(receipt.at) and now>=receipt.at and now-receipt.at<86400
   and positive(receipt.qty) and receipt.qty or 0
  local inbox=mail-pending
  local row={covered=0,paid=0}
  cash[id]=row
  local function charge(v,start,n)
   if n>0 and v and validAmount(v.total) then
    local function part(k) return math.floor(v.total*k/v.qty+.5) end
    row.paid=row.paid+part(start+n)-part(start)
    row.covered=row.covered+n
   end
  end
  local fromFirst=math.min(need,bags+inbox)
  charge(receipt,0,math.min(need-fromFirst,pending))
  -- Preview the selected recipe against the current FIFO lots. Browsing
  -- other saved batches never spends the carried stock or its cost basis.
  local left=fromFirst+bank
  local mailUnknown=math.max(0,fromFirst-bags)
  if left>0 and type(state.costLots)=='table' then
   for _,v in ipairs(state.costLots) do
    if type(v)=='table' and v.id==id and positive(v.qty) and validAmount(v.used) and v.qty>v.used
     and validAmount(v.at) and v.at<=now and now-v.at<=30*86400 then
     local n=math.min(left,v.qty-v.used)
     charge(v,v.used,n)
     left=left-n;mailUnknown=math.max(0,mailUnknown-n)
     if left==0 then break end
    end
   end
  end
  row.covered=row.covered+math.max(0,left-mailUnknown)
  if row.covered>0 then any=true end
 end
 if any then return profit(t,r,nil,cash) end
end

P.toolModules.prices={
 ingredients=ingredients,profit=profit,rankMode=rankMode,rankings=rankings,
 rankRows=rankRows,quoteAge=quoteAge,marginLabel=marginLabel,
}
