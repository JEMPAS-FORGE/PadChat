-- Auction entry, search suggestions, results and the native handoff.
local _,P=...
local toolsModule=P.toolModules.tools
local secretItem,coins,sameSlot=toolsModule.secretItem,toolsModule.coins,toolsModule.sameSlot
local bagSlot,entry,tabs,nextMaterial=toolsModule.bagSlot,toolsModule.entry,toolsModule.tabs,toolsModule.nextMaterial

-- Auction shortcuts live on the PadChat keyboard. Read a snapshot only when
-- opening or refreshing a list. Never navigate or click Blizzard's widgets.
local function auctionVisible(frame)
 return frame and (not frame.IsForbidden or not frame:IsForbidden()) and frame.IsVisible and frame:IsVisible()
end
function P:AuctionBrowseBox()
 local a=AuctionHouseFrame
 if not self.auctionOpen or self.tvActionFailed or InCombatLockdown() or self:StudioModal()
  or not auctionVisible(a) or not auctionVisible(a.BrowseResultsFrame) then return end
 local b=a.SearchBar and a.SearchBar.SearchBox
 if b and not self:RestrictedField(b) and self:FindSearchField(b)==b then return b end
end
-- A deliberate shortcut from a visible sort heading goes straight to
-- the matching list. Leave native focus, sort order and search untouched.
local function headerResults(p,target,a,box)
 -- The fallback editor already jumps to its price-sorted results.
 if not target or not p:MarketAvailable() or p.padInactive or p.numberInputSuspended or p.auctionPaused
  or target.owner~=a.BrowseResultsFrame or target.sortOrder==nil
  or not target:IsVisible() or not target:IsEnabled() then return end
 local mark=p:RecoverBuyResults()
 if mark and p:ResultHeaderBox(mark)==box then return mark end
end
function P:AuctionShortcut()
 local a=AuctionHouseFrame
 if not self.auctionOpen or not auctionVisible(a) or self:StudioModal() or self:TradeActive() then return end
 -- A second panel can be selected while Buy is still visible. Respect a
 -- highlighted search box there, subject to the normal field checks.
 local target=self:AuctionArrow()
 if target then
  local seller=AuctionatorSellingFrame and AuctionatorSellingFrame.SaleItemFrame
  if auctionVisible(seller) then
   local n=self:NumberField(target)
   if n and n.saleID and n.owner==seller then return target end
   -- A disabled, hidden or stale price must never silently edit quantity.
   for _,key in ipairs({'Price','BidPrice'}) do
    local money=seller[key] and seller[key].MoneyInput
    if money and (target==money.GoldBox or target==money.SilverBox or target==money.CopperBox) then return end
   end
  end
  local page=ProfessionsFrame and ProfessionsFrame.CraftingPage
  local recipe=page and (target==page.MinimizedSearchBox or page.RecipeList and target==page.RecipeList.SearchBox)
  if (target==BagItemSearchBox or recipe) and not self:RestrictedField(target)
   and self:FindSearchField(target)==target then return target end
 end
 local box=self:AuctionBrowseBox()
 if box then
  local ok,mark=pcall(headerResults,self,target,a,box)
  return box,ok and mark or nil
 end
 -- Only the item's own quantity, never gold, bid or deposit fields.
 local buy=a.CommoditiesBuyFrame and a.CommoditiesBuyFrame.BuyDisplay
 local found
 local sale=AuctionatorSellingFrame and AuctionatorSellingFrame.SaleItemFrame
 if auctionVisible(sale) and sale.Quantity then
  local input=sale.Quantity.InputBox
  local n=input and self:NumberField(input)
  if n and n.saleID and n.owner==sale then found=input end
 end
 for _,owner in ipairs({buy or false,a.CommoditiesSellFrame or false,a.ItemSellFrame or false}) do
  if auctionVisible(owner) and owner.QuantityInput then
   local input=owner.QuantityInput.InputBox
   local n=input and self:NumberField(input)
   if n and n.owner==owner then
    if found then return end
    found=input
   end
  end
 end
 return found
end
-- Observe the current Buy search without touching Blizzard's cursor,
-- button groups, scripts or bindings. Expire across searches and visits.
-- Forever's Buy rows have their own lifetime. OnBrowseSearchStarted clears
-- this table, and UpdateBrowseResults fills it independently of our listener.
local function visibleRows(a)
 local browse=a and a.BrowseResultsFrame
 if not browse or not browse.searchStarted then return end
 local rows=browse.browseResults
 if not secretItem(rows) and type(rows)=='table' and not secretItem(rows[1]) and rows[1] then return rows end
end
local function auctionText(value)
 return not secretItem(value) and type(value)=='string' and #value>0 and #value<=220 and not P.InvalidDraft(value)
end
local function resultQuery(p)
 local a=AuctionHouseFrame
 local box=p:AuctionBrowseBox()
 if not box or a.isDisplayingFavorites then return end
 local text=box:GetText()
 if not auctionText(text) or not text:find('%S') or p:HasVoiceRecord(text) then return end
 local shown=visibleRows(a)
 if shown and shown==p.expiredResults then return end
 local ok,context=pcall(function() return a:GetBrowseSearchContext() end)
 if ok and not secretItem(context) and a.activeSearches then
  local query=a.activeSearches[context]
  if not secretItem(query) and type(query)=='table' and type(query[2])=='string' then
   if query==p.marketReplaced or not auctionText(query[2]) or query[2]:lower()~=text:lower() then return end
   return query,shown
  end
 end
 -- Some sessions expose the populated list but not the private query table.
 -- Use the actual row table as an identity, never the item name as an ID.
 return shown,shown
end
function P:RecoverBuyResults()
 local ok,query,shown=pcall(resultQuery,self)
 if not ok or not shown or not query then return end
 local mark=self.resultArrival
 if mark and mark.visit==self.auctionVisit and mark.query==query and mark.shown==shown then return mark end
 self.resultArrival={visit=self.auctionVisit,query=query,shown=shown}
 return self.resultArrival
end
function P:ResultHeaderBox(mark)
 if mark~=self.resultArrival or mark.visit~=self.auctionVisit or resultQuery(self)~=mark.query then return end
 local a=AuctionHouseFrame
 local b=self:AuctionBrowseBox()
 local focus=GetCurrentKeyBoardFocus()
 if not b or focus and focus~=b or not self:AuctionPanelMatches(b) then return end
 local shown=a.BrowseResultsFrame.browseResults
 if secretItem(shown) or type(shown)~='table' or not shown[1] then return end
 return b
end
function P:NoteAuctionResults()
 local query=resultQuery(self)
 if query then self.resultArrival={visit=self.auctionVisit,query=query} end
end
function P:HasAuctionResults()
 local f=self.searchField
 if not f or not f.auction or f.house~=AuctionHouseFrame or self:GetText()~=f.original or not self:SearchFieldReady() then return false end
 local mark=self:RecoverBuyResults() or self.resultArrival
 if not mark or mark.visit~=self.auctionVisit then return false end
 if mark.shown and visibleRows(f.house)~=mark.shown then return false end
 local ok,query=pcall(resultQuery,self)
 return ok and query~=nil and query==mark.query
end
local recentSearches={}
local materials={}
-- Combine personal names with the local, profession-independent item index.
-- Never query the auction service, inspect bags or change a field while typing.
local function itemKey(text)
 -- Fold ASCII only. Locale-sensitive punctuation can split UTF-8.
 return (text:gsub('[A-Z]',string.lower):gsub('[%z\1-\47\58-\64\91-\96\123-\127]',''))
end
local function nearby(a,b)
 -- Conservative Latin spelling hints. Never split a UTF-8 character.
 if #a<5 or #b<5 or math.abs(#a-#b)>1 or a:byte(1)~=b:byte(1)
  or a:find('[^a-z]') or b:find('[^a-z]') then return false end
 if #a>#b then a,b=b,a end
 local i=1
 while i<=#a and a:byte(i)==b:byte(i) do i=i+1 end
 if #a<#b then return a:sub(i)==b:sub(i+1) end
 return a:sub(i+1)==b:sub(i+1) or
  (a:byte(i)==b:byte(i+1) and b:byte(i)==a:byte(i+1) and a:sub(i+2)==b:sub(i+2))
end
local function rememberNames(f,rows,source)
 local names={}
 if source=='Shopping List' then f.materialIDs={} end
 for _,row in ipairs(rows) do
  if #names>=64 then break end
  if (source~='Shopping List' or row.item and not row.orderRecord)
   and auctionText(row.label) and row.label~='Loading item...' then
   names[#names+1]=row.label
   if source=='Shopping List' then
    -- Ambiguous names can still be edited. Do not infer an item ID.
    if f.materialIDs[row.label]~=nil then f.materialIDs[row.label]=false
    else f.materialIDs[row.label]=row.item end
   end
  end
 end
 f.knownNames=f.knownNames or {}
 f.knownNames[source]=names
 f.matchCache=nil
end
function P:AuctionMatches(text)
 local f=self.searchField
 if not f or not f.auction or f.recipeEdit or not auctionText(text) or text:match('^%s*/') or self:HasVoiceRecord(text) then return {} end
 local q=itemKey(text)
 if #q<2 then return {} end
 local cache=f.matchCache
 if cache and cache.text==text then return cache.rows end
 local rows,seen={},{}
 local known=f.knownNames or {}
 -- Preserve personal sources on ties, including the Shopping List action.
 -- A word start can also match inside a name, e.g. "strength" or "arc cry".
 local rawQuery=text:lower()
 local terms={}
 if not q:find('[^a-z0-9]') then
  for term in rawQuery:gsub("'",""):gmatch('[a-z0-9]+') do terms[#terms+1]=term end
 end
 local function rank(raw)
  local k=itemKey(raw)
  if k==q then return 1 end
  if k:sub(1,#q)==q then return 2 end
  if terms[1] and not raw:find('[^%z\1-\127]') then
   local nextTerm,offset,first=1,1,nil
   for word in raw:gsub("'",""):gmatch('[a-z0-9]+') do
    -- Match joined words from any boundary, including short words
    -- around punctuation, without accepting arbitrary mid-word text.
    if offset>1 and k:sub(offset,offset+#q-1)==q then return 3 end
    local part=terms[nextTerm]
    if word:sub(1,#part)==part then
     first=first or offset
     if nextTerm==#terms then return first==1 and 2 or 3 end
     nextTerm=nextTerm+1
    end
    offset=offset+#word
   end
  end
  if nearby(q,k) then return 4 end
 end
 local counts={}
 local function candidate(name,source)
  local raw=name:lower()
  if raw==rawQuery or seen[raw] then return end
  local score=rank(raw)
  if not score or (counts[score] or 0)>=5 or not self.model:Accepts(name) then return end
  counts[score]=(counts[score] or 0)+1
  seen[raw]=true
  rows[#rows+1]={label=name,source=source,rank=score,index=#rows+1}
 end
 local function collect(names,source)
  for i,name in ipairs(names or {}) do
   if i>64 then break end
   if auctionText(name) and not name:match('^%s*/') and not self:HasVoiceRecord(name) then candidate(name,source) end
  end
 end
 collect(known['Shopping List'],'Shopping List')
 collect(self:SearchPins(),'Pinned')
 collect(materials,'Recipes')
 collect(known.Bags,'Bags')
 collect(known.Results,'Results')
 collect(recentSearches,'Recent')
 -- Names stay useful when a price snapshot expires. They carry no order,
 -- inventory or availability data. Never offer English names on other clients.
 local bucket=self.auctionNames and self.auctionNames[q:sub(1,2)]
 local locale=bucket and GetLocale and GetLocale()
 if bucket and (not locale or locale=='enUS' or locale=='enGB') then
  for name in bucket:gmatch('[^|\r\n]+') do
   candidate(name,'Item index')
   if counts[2]==5 and #q==2 then break end
  end
 end
 table.sort(rows,function(a,b) return a.rank<b.rank or a.rank==b.rank and a.index<b.index end)
 for i=#rows,6,-1 do rows[i]=nil end
 f.matchCache={text=text,rows=rows}
 return rows
end
function P:AuctionPrediction(text)
 local f=self.searchField
 if f and f.completedName then
  if f.completedName==text then return nil,0 end
  f.completedName=nil
 end
 local rows=self:AuctionMatches(text)
 return rows[1] and rows[1].label,#rows
end
function P:ChooseAuctionName(field,original,name)
 if not self.open or not field or self.searchField~=field or not field.auction or self.voiceCapture or self.order
  or self.tvActionFailed or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady()
  or self:GetText()~=original then return end
 for _,v in ipairs(self:AuctionMatches(original)) do
  if v.label==name then
   local m=self.model
   if not m:Replace(name,0,#original) then return end
   m.pair=nil;m.stickBlocked=true;m.navX=nil
   field.completedName=name
   -- Finish may disappear. Keep focus away from the adjacent Chat action.
   m.row=1;m.col=1
   if self.tool then self:CloseTools() else self:Refresh() end
   return true
  end
 end
end
function P:ShowAuctionMatches()
 local f,original=self.searchField,self:GetText()
 if not f or not f.auction or not self.open or self.tool or self.voiceCapture or self.order
  or self.tvActionFailed or InCombatLockdown() or not self:SearchFieldReady() or self:StudioModal() then return end
 local entries={}
 for _,v in ipairs(self:AuctionMatches(original)) do
  local name=v.label
  local material=v.source=='Shopping List' and f.materialIDs and f.materialIDs[name]
  entries[#entries+1]={label=name,price=v.source,material=material,run=function()
   if self.tool and self.tool.items==entries then self:ChooseAuctionName(f,original,name) end
  end}
  self:DecorateSearch(entries[#entries])
 end
 if not entries[1] then return end
 f.positions=f.positions or {}
 self:Tools('Item matches',entries,false,nil,'ahMatches')
end
function P:RememberAuctionSearch(text)
 if self.searchField then self.searchField.matchCache=nil end
 if not auctionText(text) or not text:find('%S') then return end
 for i,v in ipairs(recentSearches) do if v==text then table.remove(recentSearches,i);break end end
 table.insert(recentSearches,1,text);recentSearches[13]=nil
end
local function validAmount(v)
 return not secretItem(v) and type(v)=='number' and v>=0 and v<1e15 and v%1==0
end
local function priceText(n)
 return coins(n,' ')
end
-- Only on an explicit result selection, resolve a fresh copy of the exact
-- browse row. Never simulate a widget click or enter a quantity or price.
local function keyStamp(key)
 if type(key)~='table' or not validAmount(key.itemID) or key.itemID==0 then return end
 local parts={}
 for _,k in ipairs({'itemID','itemLevel','itemSuffix','battlePetSpeciesID'}) do
  local v=key[k]
  if secretItem(v) or v~=nil and not validAmount(v) then return end
  parts[#parts+1]=tostring(v or 0)
 end
 return table.concat(parts,':')
end
local function freshListing(choice)
 local rows=C_AuctionHouse.GetBrowseResults()
 if secretItem(rows) or type(rows)~='table' then return end
 local current=rows[choice.order]
 if secretItem(current) or type(current)~='table' or secretItem(current.itemKey)
  or keyStamp(current.itemKey)~=choice.stamp or not validAmount(current.minPrice)
  or current.minPrice~=choice.minimum or not validAmount(current.totalQuantity)
  or current.totalQuantity<1 or current.totalQuantity~=choice.quantity then return end
 local info=C_AuctionHouse.GetItemKeyInfo(current.itemKey)
 if not secretItem(info) and info and auctionText(info.itemName) and info.itemName==choice.label then return current end
end
-- Own the tab, keyboard and result selection. Never append to Blizzard's
-- Tabs array, redirect a native handler or submit the game's SearchBox.
function P:MarketSupported()
 return self.auctionOpen and not self.houseGoneSince and not self.auctionPaused and not self.tvActionFailed
  and C_AuctionHouse and type(C_AuctionHouse.SendBrowseQuery)=='function'
  and type(C_AuctionHouse.GetBrowseResults)=='function' and type(C_AuctionHouse.GetItemKeyInfo)=='function'
  and Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price~=nil
  and AuctionHouseFrameDisplayMode and AuctionHouseFrame
  and AuctionHouseFrameDisplayMode.Buy~=nil
end
function P:MarketAvailable()
 return self:MarketSupported() and AuctionHouseFrame.displayMode==AuctionHouseFrameDisplayMode.Buy
end
function P:OpenMarketSearch(box)
 if not box or self.open or not self:MarketAvailable() or self:AuctionBrowseBox()~=box
  or self:AuctionReturning() or not self:AuctionPanelMatches(box) then return end
 self:Open(box,true)
 if self.open and self.searchField and self.searchField.box==box and self.searchField.auction
  and not self.searchField.market then self:ToggleMarket() end
end
function P:ToggleMarket()
 local f=self.searchField
 if not self.open or not f or not f.auction or not self.browseKeys or not self:SearchFieldReady()
  or not self:MarketAvailable() or self.voiceCapture or self:StudioModal() then return end
 f.market=not f.market
 f.fromHeading=nil;f.job=nil;f.resultJump=nil;f.resultRows=nil
 self.model.row=1;self.model.col=1;self.model.navX=nil
 self:CloseTools()
end
local function marketOK(p,f)
 return f and f.market and f.auction and p.open and p.browseKeys and p:MarketAvailable()
  and p:SearchFieldReady() and not p:StudioModal() and not p.voiceCapture
  and f.house==AuctionHouseFrame and f.pageMode==AuctionHouseFrameDisplayMode.Buy
end
-- Queries share one result stream with other addons. Only show a row that
-- matches the requested item ID or text. Revalidate again on selection.
local function matches(job,key,name)
 if not job or not job.received or not auctionText(name) or not key or secretItem(key) then return false end
 if job.id then return not secretItem(key.itemID) and key.itemID==job.id end
 return name:lower():find(job.text:lower(),1,true)~=nil
end
function P:RequestMarket(text,id,required,ingredient)
 local f=self.searchField
 if f and f.recipeEdit then return end
 if not marketOK(self,f) then return end
 if not auctionText(text) or not text:find('%S') or self:HasVoiceRecord(text) or not self.model:Accepts(text)
  or id and (not validAmount(id) or id==0) then
  self:VoiceChannelNotice('Choose an ingredient or enter an item name.');return
 end
 local now=GetTime()
 local api=C_AuctionHouse
 local ok,ready=true,true
 if api.IsThrottledMessageSystemReady then ok,ready=pcall(api.IsThrottledMessageSystemReady) end
 if not ok or not ready or now<(self.marketCooldown or 0) or f.job and f.job.waiting and now<f.job.deadline then
  self:VoiceChannelNotice('Auction House busy. Wait a moment and try again.');return
 end
 text=text:match('^%s*(.-)%s*$')
 local source=self.tool
 local restore
 if source and source.auction=='ahResults' then
  if not source.empty and source.job==f.job and f.job and f.job.text==text and f.job.id==id then
   restore=source.items[source.index].stamp
  end
  source=f.job and f.job.source
 end
 local job={text=text,id=id,required=required,ingredient=ingredient or required~=nil,waiting=true,deadline=now+8,source=source,restoreStamp=restore}
 if source and (source.auction=='ahSell' or source.auction=='ahActive' or source.auction=='ahFlips') then
  job.comparison=source.items[source.index]
 end
 if source and source.book and required and id then
  local row=source.items[source.index]
  if not row or row.item~=id or row.qty~=required or not validAmount(row.bags) then return end
  local recipe=source.book.items[source.book.row]
  job.recipeName=recipe.name
  if self:CanQueueRecipe(recipe) then job.bankRecipe=recipe.id end
 end
 if id and f.estimates then f.estimates[id]=nil end
 self.marketCooldown=now+.7
 f.job=job;f.positions=f.positions or {};f.positions.ahResults=1
 self:CloseTools();self:SetText(text)
 if self.searchField~=f or not marketOK(self,f) or f.job~=job then return end
 -- One query per confirmation. Never retry on a timer or a throttle event.
 local issued,value=pcall(api.SendBrowseQuery,{searchString=text,filters={},itemClassFilters={},
  sorts={{sortOrder=Enum.AuctionHouseSortOrder.Price,reverseSort=false}}})
 if self.searchField~=f or not marketOK(self,f) or f.job~=job then return end
 if not issued or value==false then
  f.job=nil;self:VoiceChannelNotice('Search unavailable. Try again or choose WoW.');return
 end
 -- The shared result stream may replace rows without replacing WoW's
 -- previous search descriptor. Do not pair those rows with its old text.
 self.resultArrival=nil
 self.marketSearchActive=true
 local a=f.house
 local had,old=pcall(function() return a.activeSearches[a:GetBrowseSearchContext()] end)
 if had and not secretItem(old) then self.marketReplaced=old end
 self:RememberAuctionSearch(text)
 self:AuctionList('ahResults')
 return true
end
function P:ShoppingProgress(t)
 local f=self.searchField
 local priced,total,missing,ordered=0,0,0,0
 local now=GetTime()
 t.nextExpiry=nil;t.budget=nil
 for _,row in ipairs(t.items) do
  if row.orderRecord then ordered=ordered+1
  elseif row.item then
   missing=missing+1
   local p=f.estimates and f.estimates[row.item]
   if not row.checkBank and p and p.expires>now and row.missing and row.missing<=p.available and validAmount(total+row.missing*p.unit) then
    priced=priced+1;total=total+row.missing*p.unit
    t.nextExpiry=math.min(t.nextExpiry or p.expires,p.expires)
   end
  end
 end
 local progress=(t.stocked or 0)..' / '..(t.kinds or 0)..' materials stocked'
 if ordered>0 then
  progress=progress..'     '..ordered..' submitted'
  if missing==0 then return progress..'     Check mail and order status.' end
 end
 if priced>0 then
  local ok,money=pcall(GetMoney)
  if ok and validAmount(money) then
   local balance=money-total
   if balance<0 then t.budget='Short by at least '..priceText(-balance)
   elseif priced==missing and not t.notice and not t.incomplete then
    t.budget='Up to '..priceText(balance)..' left'
   else t.budget='Wallet '..priceText(money) end
  end
  local label=priced<missing and 'Partial estimate from ' or 'Estimate from '
  return progress..'     '..label..priceText(total)..'  ('..priced..'/'..missing..' priced)'
 end
 return progress..(f.market and missing>0 and '     Search prices to build an estimate.' or '')
end
function P:HighlightMissing(f,id)
 local list=self.tool
 if self.searchField~=f or not list or list.auction~='ahList' then return end
 for i,row in ipairs(list.items) do
  if row.item==id and row.missing and row.missing>0 and not row.orderRecord then
   list.index=i;list.review=nil;f.positions.ahList=i;self:DrawTools();return
  end
 end
 list.notice='Your list changed. Check what you still need.'
 list.review=true
 self:DrawTools()
end
function P:MarketBack(f,job,nextID)
 self:CloseTools()
 if self.searchField~=f or not marketOK(self,f) or not job or not job.source then return end
 local t=job.source
 if t.auction=='ahActive' or t.auction=='ahSell' or t.auction=='ahFlips' then
  self:AuctionReport(t.auction,t.index,job.comparison)
 elseif t.book then
  self.tool=t;self:LoadBookSelection(t,true)
  if nextID and self.tool==t and t.book then
   for i,row in ipairs(t.items) do
    if row.item==nextID and row.missing and row.missing>0 and not row.checkBank and not row.ordered and not row.alternative then
     t.index=i;t.book.right=true;t.book.firstPart=nil;t.book.partSlot=nil;self:DrawTools();return
    end
   end
   self.keyboardHint:SetText('Your supplies changed. Review the remaining ingredients.')
  end
 elseif t.auction=='ahList' then
  self:ShoppingList(nil,t)
  if nextID then self:HighlightMissing(f,nextID) end
 elseif t.auction then
  self:AuctionList(t.auction,t)
 end
end
function P:PollMarket(dt)
 if self.houseGoneSince then return end
 local book=self.tool and self.tool.book
 local m=book and self.topKey=='bestMenu' and book.bestMenu
 if m and m.waiting and (not next(m.waiting) or GetTime()>=m.deadline) then
  m.waiting=nil
  if m.field==self.searchField and book.items==m.list and not self.voiceCapture and not self.tvActionFailed
   and self.open and not InCombatLockdown() and self:SearchFieldReady() and not self:StudioModal() then
   self:BestAction(self.tool,'select',m.index,true)
  end
 end
 if self.flipScan and not pcall(self.PollVendorPrices,self) then self.flipScan=nil end
 if self.rankScan then self:PollRecipeRank() end
 if self.priceScan or book then self:PollRecipePrices() end
 if self.order then self:PollOrder() end
 local f=self.searchField
 local job=f and f.market and f.job
 if job and job.waiting and (job.updated or job.failed or GetTime()>=job.deadline) then
  job.waiting=false;job.received=job.updated and not job.failed
  if self.tool and self.tool.auction=='ahResults' and marketOK(self,f) then self:AuctionList('ahResults') end
 end
 self.marketElapsed=(self.marketElapsed or 0)+dt
 if self.marketElapsed<.2 then return end
 self.marketElapsed=0
 if self.auctionOpen and self.ObserveSellDeposit then pcall(self.ObserveSellDeposit,self) end
 if self.open and f and f.auction and self.RefreshMarketDock then self:RefreshMarketDock() end
 local t=self.tool
 if t and t.auction=='ahResults' and t.waitForCheckout and marketOK(self,f) then
  local wait=t.waitForCheckout
  if t.notice~=wait.notice or not t.items[t.index] or t.items[t.index].historyID~=wait.item then
   t.waitForCheckout=nil
  else
   local guard=self:CheckoutGuard(wait.item)
   if guard~=wait.notice then
    t.notice=guard or 'Check mail and gold. Select again for a fresh price.'
    wait.notice=t.notice
    if not guard then t.waitForCheckout=nil end
    self.keyboardHint:SetText(t.notice)
   end
  end
 end
 if t and t.auction=='ahFlips' and not self.flipScan and self:VendorReportExpired(t.items) then
  self:UpdateVendorReport(t)
 end
 if t and t.auction=='ahList' and t.nextExpiry and GetTime()>=t.nextExpiry then
  t.nextExpiry=nil
  if f and self:SearchFieldReady() and not InCombatLockdown() then self:DrawTools() end
 end
 if job and job.names then
  job.names=nil
  -- Never reorder populated rows under a held button.
  if self.tool and self.tool.auction=='ahResults' and self.tool.empty and marketOK(self,f) then self:AuctionList('ahResults') end
 end
end
-- Only a completed Buy search offers the item detail view.
-- Never move the native cursor, invoke button scripts or accept a transaction.
local function listingPanel(p,f)
 local a=f.house
 if not a or a~=AuctionHouseFrame or not f.resultJump or not p.auctionOpen or p.auctionPaused
  or f.auctionVisit~=p.auctionVisit or p:TradeActive() or p.tvActionFailed or InCombatLockdown()
  or f.market and (f.job~=f.resultJump or not f.job.received)
  or not f.market and (not p.resultArrival or p.resultArrival.query~=f.resultJump or resultQuery(p)~=f.resultJump)
  or f.resultRows and (p.resultArrival.shown~=f.resultRows or visibleRows(a)~=f.resultRows)
  or not p:AuctionPanelMatches(f.box,f.panel) or not AuctionHouseFrameDisplayMode
  or a.displayMode~=AuctionHouseFrameDisplayMode.Buy or a.displayMode~=f.pageMode
  or a.IsProtected and a:IsProtected() or not AuctionHouseFrameMixin
  or type(a.SelectBrowseResult)~='function' or a.SelectBrowseResult~=AuctionHouseFrameMixin.SelectBrowseResult
  or not issecurevariable or not issecurevariable(AuctionHouseFrameMixin,'SelectBrowseResult') then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and focus~=f.box then return end
 return a
end
local function viewRow(p,f,choice)
 local a=listingPanel(p,f)
 if not a or not choice.stamp then return end
 local row=freshListing(choice)
 if not row or f.market and not matches(f.job,row.itemKey,choice.label) then return end
 local info=C_AuctionHouse.GetItemKeyInfo(row.itemKey)
 if secretItem(info) or not info or secretItem(info.isCommodity) or type(info.isCommodity)~='boolean' then return end
 return a,row
end
-- PadChat owns quantity and review for Market commodities. Never drive
-- Blizzard's Buy UI in gamepad mode, even if the last input was a mouse.
function P:LocalListing(t,choice)
 local job=t.job
 return self:KeepAuctionLocal() or job and (job.source and job.source.book or choice and choice.commodity)
end
function P:ViewAuctionListing(t)
 local f=self.searchField
 if t.job and t.job.ingredient then return end
 if self.tool~=t or not self.browseKeys or not f then return end
 if not (f.market and marketOK(self,f) and t.job==f.job or not f.market and self:HasAuctionResults()) then
  self:CloseTools();self:VoiceChannelNotice('Search changed. Reopen Results before choosing.');return
 end
 local choice=t.items[t.index]
 local ok,a,row=pcall(viewRow,self,f,choice)
 if not ok or not row then
  t.notice='Listing changed or unavailable. Refresh before choosing.';self:DrawTools();return
 end
 if self:LocalListing(t,choice) then
  if not f.market and choice.commodity and choice.historyID and self:MarketAvailable() then
   self:ToggleMarket()
   if self.searchField==f and f.market then self:RequestMarket(choice.label,choice.historyID) end
  else
   t.notice='View only. Close PadChat to select this listing in WoW.';self:DrawTools()
  end
  return
 end
 self:Close()
 -- Hide callbacks can swap the item, close the auction or start a new visit.
 if self.open or self.browseKeys or self.searchField then return end
 local valid,panel,current=pcall(viewRow,self,f,choice)
 if not valid or panel~=a or not current or self.open or self.browseKeys or self.searchField then return end
 if self:KeepAuctionLocal() then return end
 self:TraceAuctionField('view-native')
 local shown=pcall(panel.SelectBrowseResult,panel,current)
 if not shown then self:VoiceChannelNotice('Item view unavailable. Refresh Results and try again.') end
end

local function readResult(row)
 if secretItem(row) or type(row)~='table' or secretItem(row.itemKey) or not row.itemKey then return end
 local info=C_AuctionHouse.GetItemKeyInfo(row.itemKey)
 if secretItem(info) or type(info)~='table' or not auctionText(info.itemName) then return end
 local n=validAmount(row.minPrice) and row.minPrice>0 and row.minPrice or nil
 local count=validAmount(row.totalQuantity) and tostring(row.totalQuantity) or '?'
 return {label=info.itemName,historyID=validAmount(row.itemKey.itemID) and row.itemKey.itemID or nil,commodity=not secretItem(info.isCommodity) and info.isCommodity==true,stamp=keyStamp(row.itemKey),quantity=validAmount(row.totalQuantity) and row.totalQuantity or nil,minimum=n,price=count..' listed     '..priceText(n),
  result={browse=true,icon=validAmount(info.iconFileID) and info.iconFileID or nil,quality=validAmount(info.quality) and info.quality or nil}}
end


local titles={ahMaterials='Materials',ahResults='Results   /   Lowest listed price',ahBags='Bags   /   Item names',ahRecent='Recent   /   This session'}
local blank={ahMaterials='Select a recipe in Professions first, then return here.',ahResults='Use Search in WoW first, then refresh here.',ahBags='No bag items available.',ahRecent='Applied searches will appear here.'}
-- Only open on the player's own shortcut or a PadChat control. No Blizzard
-- frame hooks, focus changes, query, quote or purchase on choosing a spoke.
function P:ShoppingUses(t)
 local f=self.searchField
 if not t or self.tool~=t or t.auction~='ahList' or t.review or not f or not self:SearchFieldReady() or self:StudioModal() then return end
 local source=t.items[t.index]
 if not source or not source.uses then return end
 local function back()
  if self.searchField==f then self:ShoppingList(nil,t) end
 end
 local items={}
 for _,v in ipairs(source.uses) do
  items[#items+1]={label=v.name,each=v.each,crafts=v.crafts,material=source,
   price=tostring(v.each*v.crafts),result={browse=true,icon=v.icon},run=back}
 end
 self:Tools('Recipes',items,false,back,'ahUses')
end
function P:ShoppingGuide(landing)
 local f=self.searchField
 f.positions=f.positions or {}
 local function step(label,hint,fn)
  return {label=label,hint=hint,run=function()
   if self.searchField==f and self:SearchFieldReady() and not self:StudioModal() then fn() end
  end}
 end
 local plan=self:ControllerBindingMode()=='sony' and 'Options' or 'Start'
 local items={
  step('1. Plan purchase',self:PadHints() and 'Press '..plan..', set the craft count and save. Nothing is bought here.' or 'Click Plan purchase, set the craft count and save. Nothing is bought here.',function() self:AuctionList('ahMaterials') end),
  step('2. Check profit','Actions > Show breakdown reveals the sell price, fee and margin.',function() self:AuctionList('ahMaterials') end),
  step('3. Choose an ingredient','Check the total before buying. Use Next material after payment. Collect your mail.',function() self:AuctionList('ahMaterials') end)
 }
 self:Tools('Recipes',items,false,function()
  self:CloseTools()
  if self.searchField==f then self:AuctionWheel(landing) end
 end,'ahGuide')
end
function P:AuctionWheel(landing,returnAction)
 if self.searchField and self.searchField.recipeEdit then return end
 local f=self.searchField
 if not self.open or not f or not f.auction or not self.browseKeys or self.tool
  or self.voiceCapture or self.order or self:StudioModal() or not self:SearchFieldReady() then return end
 local supported=self:MarketAvailable()
 local entries,index={},1
 local function choice(label,icon,hint,action)
  if returnAction==action then index=#entries+1 end
  local row={label=label,icon=icon,hint=hint}
  row.run=function()
   if self.searchField~=f or not self.browseKeys or not self.tool or self.tool.items~=entries
    or self.order or self.voiceCapture or self:StudioModal() or not self:SearchFieldReady() then return end
   local market=action=='market' or supported and (action=='ahMaterials' or action=='report') or action~='native' and action~='chat' and (f.market or landing and supported)
   if market and not self:MarketAvailable() then return end
   if (not not market)~=(not not f.market) then self:ToggleMarket() else self:CloseTools() end
   if not self.open or self.searchField~=f or self.tool or not self:SearchFieldReady() then return end
   if action=='market' or action=='native' then f.wheelHome=true end
   if action=='report' then self:AuctionReport('ahSales')
   elseif action=='chat' then self:AuctionChat()
   elseif action~='market' and action~='native' then self:AuctionList(action) end
   if self.searchField==f and self.tool and self.tool.auction then
    self.tool.returnWheel=true;self:DrawTools()
   end
  end
  entries[#entries+1]=row
 end
 if supported then choice('Market','INV_Misc_Coin_01','Search prices in PadChat','market')
 else choice('Search','INV_Misc_Spyglass_03','Type a WoW search','native') end
 choice('Sales','INV_Misc_Coin_02','Sell check, sales and purchases','report')
 if not supported then choice(self:ManualAuctionInput() and 'Chat help' or 'Chat','INV_Letter_15','Return to chat','chat') end
 choice('Recent','INV_Misc_PocketWatch_01','Pinned and recent searches','ahRecent')
 choice('Recipes','Trade_Alchemy','Browse your professions','ahMaterials')
 choice('Bags','INV_Misc_Bag_08','Find a bag item','ahBags')
 self:Tools('Auction House',entries,true,landing and function() self:Close() end or nil,nil,nil,true,index)
end
-- Restore the item, never the previous price, quantity or callback.
-- A new search or deliberate change of sort order still starts at the top.
local function restoreAuctionRow(t,previous)
 local row=previous and not previous.empty and previous.items[previous.index]
 local key=t.auction=='ahResults' and 'stamp' or 'label'
 local wanted=row and row[key] or t.job and t.job.restoreStamp
 if t.empty or not wanted then return end
 if t.job then t.job.restoreStamp=nil end
 local found
 for i,candidate in ipairs(t.items) do
  if candidate[key]==wanted then
   if found then t.review=true;return end
   found=i
  end
 end
 if found then t.index=found else t.review=true end
end
function P:AuctionList(tab,previous)
 if not titles[tab] or not self.open or not self.searchField or not self.searchField.auction or not self:SearchFieldReady() then return end
 local field=self.searchField
 field.positions=field.positions or {}
 local list,seen={},{}
 local title=titles[tab]
 local recipe,loading
 if tab~='ahMaterials' then field.chooseRecipe=nil end
 local function add(row)
  if not auctionText(row.label) or not self.model:Accepts(row.label) then return end
  if tab=='ahRecent' then
   self:DecorateSearch(row)
   if row.seen then row.price=(row.pinned and 'Pinned   ' or '')..row.seen end
  end
  row.run=function()
   if self.searchField~=field or not self:SearchFieldReady() then self:Close();return end
   -- Copying a name also requires a fresh result after a list resort.
   if tab=='ahResults' and row.stamp then
    local ok,current=pcall(freshListing,row)
    if not ok or not current then
     self.tool.notice='Listings changed. Refresh and choose again.';self:DrawTools();return
    end
   end
   if row.bagItem and not sameSlot(row.bagItem) then
    self:AuctionList(tab,self.tool);self.tool.notice='Bag contents changed. Choose again.';self:DrawTools();return
   end
   self.model.stickBlocked=true
   if field.market and tab~='ahResults' then return self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil) end
   self:CloseTools();self:SetText(row.label)
  end
  list[#list+1]=row
 end
 local returnToMarket
 if tab=='ahResults' then
  -- With no Market request, reuse the native viewer for an unchanged
  -- search from this visit. Never infer a recipe quantity from native rows.
  if field.market and not field.job and marketOK(self,field) and self:HasAuctionResults() then
   self:ToggleMarket()
   if field.market or self.searchField~=field or not self.open then return end
   returnToMarket=true
  elseif not field.market and self.tool and self.tool.auction==tab then
   returnToMarket=self.tool.returnToMarket
  end
  -- R1 also works if the user reopened the editor before results arrived.
  if field.market then
   field.resultJump=field.job and field.job.received and field.job or nil
   field.resultRows=nil
  else
   field.resultJump=self.browseKeys and self:HasAuctionResults() and self.resultArrival.query or nil
   field.resultRows=field.resultJump and self.resultArrival.shown or nil
  end
  local ok,results=pcall(function()
   if field.market and not field.resultJump then return end
   return field.resultRows or C_AuctionHouse.GetBrowseResults()
  end)
  if ok and not secretItem(results) and type(results)=='table' then
   for i,v in ipairs(results) do
    local loaded,row=pcall(readResult,v)
    if loaded and row and (not field.market or matches(field.job,v.itemKey,row.label) and row.stamp and row.quantity and row.quantity>0 and row.minimum) then
     row.order=i;add(row)
    end
   end
  end
  -- Estimates are informational only. Cache a single unambiguous matching
  -- commodity from the player's own completed search, never a quote.
  local job=field.market and field.job
  if job and job.received and job.comparison and job.comparison.flip then pcall(self.RecheckVendorDeal,self,job,list) end
  if job and job.received and not job.seenPrices and #list>0 then
   field.prices=field.prices or {}
   job.seenPrices={}
   for _,row in ipairs(list) do
    if row.stamp and validAmount(row.minimum) and row.minimum>0 then
     local last=field.prices[row.stamp]
     if last then job.seenPrices[row.stamp]=row.minimum-last end
     field.prices[row.stamp]=row.minimum
    end
   end
  end
  for _,row in ipairs(list) do
   local delta=job and job.seenPrices and job.seenPrices[row.stamp]
   if delta and delta~=0 then row.change=(delta>0 and 'Up ' or 'Down ')..priceText(math.abs(delta)) end
  end
  if job and job.id and job.required and job.received and not job.estimatedAt then
   if #list==1 and list[1].commodity then
    job.estimatedAt=GetTime()
    field.estimates=field.estimates or {}
    field.estimates[job.id]={unit=list[1].minimum,available=list[1].quantity,expires=job.estimatedAt+60}
   end
  end
  if field.sortByName then title='Results   /   Name' end
  table.sort(list,function(a,b)
   if field.fromHeading and not field.sortByName then return a.order<b.order end
   if not field.sortByName and a.minimum~=b.minimum then return (a.minimum or math.huge)<(b.minimum or math.huge) end
   if a.label~=b.label then return a.label<b.label end
   return a.order<b.order
  end)
 elseif tab=='ahMaterials' then
  if self:OpenRecipeBook() then return end
  recipe,loading=self:MaterialRows(field,list,add)
 elseif tab=='ahBags' then
  for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
   local ok,n=pcall(function() return C_Container.GetContainerNumSlots(bag) end)
   if ok and validAmount(n) then
    for slot=1,n do
     local loaded,v=pcall(bagSlot,bag,slot)
     if loaded and v and not seen[v.label] then
      seen[v.label]=true;add({label=v.label:sub(2,-2),bagItem=v})
     end
    end
   end
  end
  table.sort(list,function(a,b) return a.label<b.label end)
 else
  for _,text in ipairs(self:SearchPins()) do
   if auctionText(text) and not self:HasVoiceRecord(text) and not seen[text] then
    add({label=text,pinned=true,price='Pinned'});seen[text]=true
   end
  end
  for _,text in ipairs(recentSearches) do if not seen[text] then add({label=text}) end end
 end
 if #list>0 and (tab=='ahBags' or tab=='ahResults') then
  if tab=='ahResults' then pcall(self.NoteMarketItems,self,list) end
  rememberNames(field,list,tab=='ahBags' and 'Bags' or 'Results')
 end
 local empty=#list==0
 if tab=='ahResults' and field.market and field.job then field.job.hasListings=not empty end
 if empty then
  local label=blank[tab]
  if field.market and tab=='ahResults' then
   local job=field.job
   label=not job and 'Type an item and choose Search, or open Recipes.' or job.waiting and 'Checking prices...'
    or job.failed and 'Search failed. Try again.' or not job.received and 'Search timed out. Try again.' or 'No matching listings. Try another search.'
  end
  list[1]=entry(label,function() self:AuctionList(tab) end)
 end
 self:HideBagDetail()
 self:Tools(title,list,false,nil,tab)
 if self.tool and self.tool.auction==tab then
  self.tool.empty=empty
  if field.market and tab=='ahResults' then
   local job=field.job
   self.tool.job=job
   local viewer=self.tool
   self.tool.back=function()
    if viewer.returnWheel and not job then self:BackToAuctionWheel(true) else self:MarketBack(field,job) end
   end
  end
  if tab=='ahResults' and not empty and field.resultJump and self.browseKeys then
   local job=self.tool.job
   if not job or not (job.ingredient or job.comparison) then
    local ok,house=pcall(listingPanel,self,field)
    self.tool.viewListing=ok and house~=nil
   end
  end
  if tab=='ahResults' and self.TraceAuctionField then
   self:TraceAuctionField(empty and 'results-empty' or self.tool.viewListing and 'results-view' or 'results-edit')
  end
  self.tool.recipe=recipe;self.tool.loadingItems=loading
  if returnToMarket then
   self.tool.returnToMarket=true
   self.tool.back=function()
    self:CloseTools()
    if self.searchField==field and not field.market then self:ToggleMarket() end
   end
  end
  if field.fromHeading and tab=='ahResults' then self.tool.back=function() self:Close() end end
  if field.chooseRecipe then self.tool.back=function() self:ToggleRecipes() end end
  self.tool.index=math.min(#list,field.positions[tab] or 1)
  if previous then self.tool.returnWheel=previous.returnWheel end
  restoreAuctionRow(self.tool,previous)
  if not empty then field.positions[tab]=self.tool.index end
  self:DrawTools()
 end
end
function P:AuctionScroll(delta)
 if type(delta)~='number' or delta==0 or not self.tool or not self.tool.auction then return end
 if self.tool.book or #self.tool.items>(self.tool.pageSize or 5) then self:Act(delta>0 and 'channel' or 'suggest') end
end
function P:AuctionMove(t,action)
 local field=self.searchField
 local tab=t.auction
 if P.IsReportView(tab) and action~='up' and action~='down' then
  if tab=='ahCost' or tab=='ahSummary' or action~='channel' and action~='suggest' then return self:ReportMove(t,action) end
 end
 if tab=='ahResults' then
  if action=='suggest' and not t.review and t.job and t.job==field.job and marketOK(self,field) then
   local row=nextMaterial(self,t)
   if row then return self:MarketBack(field,t.job,row.item) end
  end
  if not field.market and action=='left' and self:MarketAvailable() then return self:ToggleMarket() end
  if field.market and action=='space' and field.job then return self:RequestMarket(field.job.text,field.job.id,field.job.required,field.job.ingredient) end
 end
 if tab=='ahFind' and (action=='space' or action=='delete') then return end
 if tab=='ahMatches' and action=='delete' then
  local id=t.items[t.index].material
  if id and not self.order and not self.voiceCapture and self:SearchFieldReady() then
   self:ShoppingList(false)
   self:HighlightMissing(field,id)
  end
  return
 end
 if tab=='ahRecent' and action=='delete' then return self:ToggleSearchPin(t) end
 if tab=='ahList' then
  if action=='left' then return self:AuctionList('ahResults') end
  if action=='right' then return self:AuctionList('ahBags') end
  if action=='delete' then return self:ShoppingList(not field.planRecipes) end
  if action=='space' then field.groups=nil;field.requestedItems=nil;return self:ShoppingList() end
 end
 if tab=='ahMaterials' then
  if action=='delete' and not t.empty then return self:ToggleRecipes() end
  if action=='space' then field.requestedItems=nil end
 end
 if (tab=='ahGuide' or tab=='ahUses' or tab=='ahMatches') and action=='space' then return end
 if action=='space' or action=='delete' and tab=='ahResults' then
  if action=='delete' then field.sortByName=not field.sortByName;field.positions[tab]=1 end
  local retain=action=='space' and (tab=='ahResults' or tab=='ahBags' or tab=='ahRecent')
  self:AuctionList(tab,retain and t or nil)
 elseif action=='left' or action=='right' then
  for i,key in ipairs(tabs) do
   if key==tab then
    local other=tabs[i+(action=='right' and 1 or -1)]
    if other=='ahBags' then
     -- Results can borrow the native list. Leave it before planning so
     -- ingredients still search prices in the mode the player chose.
     if t.returnToMarket then
      self:ToggleMarket()
      if self.searchField~=field or not field.market then return end
     end
     self:AuctionList('ahBags')
    elseif other then self:AuctionList(other) end
    return
   end
  end
 else
  local size=t.pageSize or 5
  local step=({up=-1,down=1,channel=-size,suggest=size,shift=1-t.index,symbols=#t.items-t.index})[action]
  if not step then return end
  local oldIndex=t.index
  if action=='channel' or action=='suggest' then
   -- A partial last page must not change the row on the return trip.
   local row=t.pageRow or (t.index-1)%size
   local page=math.floor((t.index-1)/size)+step/size
   if page<0 or page>=math.ceil(#t.items/(t.pageSize or 5)) then return end
   t.pageRow=row;t.index=math.min(#t.items,page*size+row+1)
  else
   t.pageRow=nil;t.index=math.min(#t.items,math.max(1,t.index+step))
  end
  if t.index~=oldIndex then t.review=nil end
  field.positions[tab]=t.index
  if tab~='ahList' then t.notice=nil end
  self:DrawTools()
 end
end

P.toolModules.auctionBrowse={
 validAmount=validAmount,marketOK=marketOK,priceText=priceText,freshListing=freshListing,
 matches=matches,auctionText=auctionText,auctionVisible=auctionVisible,rememberNames=rememberNames,
 keyStamp=keyStamp,recentSearches=recentSearches,materials=materials,
}
