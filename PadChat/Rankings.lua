-- Demand snapshots, top sellers and the integrated recipe ranking column.
local _,P=...
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,marketOK=auctionBrowseModule.validAmount,auctionBrowseModule.marketOK
local recipeBookModule=P.toolModules.recipeBook
local read,positive,selectTab,current=recipeBookModule.read,recipeBookModule.positive,recipeBookModule.selectTab,recipeBookModule.current
local itemName=recipeBookModule.itemName
local ledgerModule=P.toolModules.ledger
local recentSale,receiptProfits=ledgerModule.recentSale,ledgerModule.receiptProfits
local toolsModule=P.toolModules.tools
local coins,toolText,fit,fitMoney=toolsModule.coins,toolsModule.toolText,toolsModule.fit,toolsModule.fitMoney
local clipped,singleLine=toolsModule.clipped,toolsModule.singleLine
local pricesModule=P.toolModules.prices
local profit,rankMode,rankings,rankRows=pricesModule.profit,pricesModule.rankMode,pricesModule.rankings,pricesModule.rankRows
local quoteAge,marginLabel=pricesModule.quoteAge,pricesModule.marginLabel

-- Use the matched market's observation time. Price checks, reloading and
-- rebuilding the ranking cache do not make the underlying report newer.
local function reportTime(feed)
 local stamp=read(date,'%d %b %H:%M',feed.at)
 if type(stamp)=='string' and stamp:match('^%d%d .+ %d%d:%d%d$') then return stamp..' local' end
 return feed.stamp
end

-- Only use a dated, matching report. The game never makes a network request.
local function demandFeed(feed,now,rate)
 if not validAmount(now) or (rate~=5 and rate~=15) then return nil,'Market not verified' end
 if type(feed)~='table' then return nil,'No current market report' end
 local region=({'US','KR','EU','TW','CN'})[read(GetCurrentRegion) or 0]
 local faction=read(UnitFactionGroup,'player')
 local rules=Enum and Enum.GameRule
 local active=C_GameRules and C_GameRules.IsGameRuleActive
 if not region or not rules or not active or not rules.PvPRuleset or not rules.RPRuleset then return end
 if rules.HardcoreRuleset and read(active,rules.HardcoreRuleset)~=false then return end
 local pvp,rp=read(active,rules.PvPRuleset),read(active,rules.RPRuleset)
 if type(pvp)~='boolean' or type(rp)~='boolean' then return end
 if rate==15 then faction='Blackwater' elseif faction~='Alliance' and faction~='Horde' then return end
 local mode=pvp and (rp and 'RP-PvP' or 'PvP') or (rp and 'RP' or 'Normal')
 local house=region..' '..mode..' '..faction
 if house~=feed.house then feed=type(feed.others)=='table' and feed.others[house] end
 if type(feed)~='table' or feed.house~=house then return nil,'No report for this market' end
 if type(feed.units)~='table' or type(feed.stamp)~='string' or feed.stamp=='' or not validAmount(feed.at)
  or now<feed.at then return nil,'No current market report',feed.at end
 if now-feed.at>=36*3600 then return nil,'Market report expired' end
 return feed
end
function P:VendorDemand(now,rate)
 local ok,feed,why,nextAt=pcall(demandFeed,self.marketReport,now,rate)
 if not ok then return end
 if feed then return feed end
 if why=='Market report expired' then return nil,'Report expired' end
 if why=='No report for this market' then return nil,'Different market' end
 if why=='No current market report' then return nil,'No current report',nextAt end
end
local function topSeller(b)
 local now=read(time)
 if not validAmount(now) then return end
 local g,rate=b.groups[b.group],b.rate
 local cache=b.seller
 if cache and cache.group==g and cache.rate==rate and cache.assumed==b.assumed and cache.source==P.marketReport and now>=cache.at and now<cache.untilTime then return cache end
 local ok,feed,why,nextAt=pcall(demandFeed,P.marketReport,now,rate)
 if not ok or b.assumed then feed=nil;why=nil end
 local sold,totals,week=b.state.observedSales,{},{}
 -- Keep the cache TTL separate from the time when the visible data changes.
 local expiry=feed and feed.at+36*3600 or now+30*86400
 -- Let an open panel catch up if the client's clock was behind the report.
 if not feed and validAmount(nextAt) and nextAt>now then expiry=math.min(expiry,nextAt) end
 if feed and now<feed.at+86400 then expiry=math.min(expiry,feed.at+86400) end
 if type(sold)=='table' then
  for _,v in pairs(sold) do
   if recentSale(v,now) then
    totals[v.id]=(totals[v.id] or 0)+v.qty
    expiry=math.min(expiry,v.at+30*86400)
    if now-v.at<7*86400 then
     week[v.id]=(week[v.id] or 0)+v.qty
     expiry=math.min(expiry,v.at+7*86400)
    end
   end
  end
 end
 local averages
 averages,expiry=receiptProfits(b,g,now,expiry)
 -- WoW's Sold status and paid mail can cover the same auction. Without
 -- a shared ID use the larger confirmed count for each item, never the sum.
 for id,a in pairs(averages) do
  if a.paidUnits then totals[id]=math.max(totals[id] or 0,a.paidUnits) end
  if a.weekPaid then week[id]=math.max(week[id] or 0,a.weekPaid) end
 end
 -- Count each output once, even when more than one recipe produces it.
 -- Daily estimates and observed 30-day totals must never share a ranking.
 local personal,market,seen,demand={},{},{},{}
 for _,r in ipairs(g.items) do
  local id=r.output
  if positive(id) and not seen[id] then
   seen[id]=true
   local daily=feed and feed.units[id]
   if validAmount(daily) and daily<1e9 then
    demand[id]=daily
    if daily>0 then market[#market+1]={r=r,qty=daily} end
   end
   if totals[id] then personal[#personal+1]={r=r,qty=totals[id]} end
  end
 end
 local function topRows(rows)
  table.sort(rows,function(a,b)
   if a.qty~=b.qty then return a.qty>b.qty end
   if a.r.name~=b.r.name then return a.r.name<b.r.name end
   return a.r.output<b.r.output
  end)
  -- Compute the upper quarter across the profession, before the display
  -- limit. Include ties, and require at least one estimated sale a day.
  local cutoff=rows[math.ceil(#rows/4)]
  while #rows>10 do table.remove(rows) end
  return cutoff and math.max(1,cutoff.qty)
 end
 topRows(personal)
 local high=topRows(market)
 local rows=#market>0 and market or personal
 local first=rows[1]
 local best={high=high,group=g,rate=rate,assumed=b.assumed,source=P.marketReport,at=now,untilTime=math.min(now+30,expiry),boundary=expiry,week=week,estimated=#market>0,rows=rows,
  id=first and first.r.output,name=first and first.r.name,qty=first and first.qty or 0,
  mine={rows=personal},totals=totals,demand=demand,confirmed=feed and type(feed.confirmed)=='table' and feed.confirmed,
  observedAt=feed and feed.at,snapshot=feed and reportTime(feed),house=feed and feed.house,averages=averages,
  reportNote=feed and (next(demand) and 'No positive estimates' or 'No matching estimates') or why or 'Market not verified'}
 b.seller=best
 return best
end
local function saleQuantity(n)
 return n==0 and '0' or n<.1 and '<0.1' or n<10 and string.format('%.1f',n):gsub('%.0$','') or tostring(math.floor(n+.5))
end
local function perItem(n)
 return (n<0 and '-' or n>0 and '+' or '')..coins(math.abs(n),' ')
end
local function sellerValue(best,v,market,t,s)
 if market then
  -- A market volume estimate contains no other player's costs or proceeds.
  local info=profit(t,v.r,s)
  if info and positive(info.units) then
   local net=(info.net<0 and -1 or 1)*math.floor(math.abs(info.net)/info.units+.5)
   return 'Est. / item',perItem(net),net,info.priceAt
  end
  return 'Profit / item','Unpriced'
 end
 local a=best.averages[v.r.output]
 if not a or not a.avg then return 'Avg profit','Unknown' end
 local label=a.approx and 'Est. avg / item' or 'Avg / item'
 if a.qty~=v.qty or a.qty~=a.units then label=(a.approx and 'Est. avg' or 'Avg profit')..' ('..a.qty..')' end
 return label,perItem(a.avg),a.avg
end
local function nextRanking(book)
 local mode=rankMode(book)
 if mode=='sales' and book.seller and book.seller.estimated then return 'mine' end
 return rankings[mode].next
end
local function refreshRanking(t,s)
 local b=t.book
 local mode=rankMode(b)
 local ok,best=pcall(topSeller,b)
 if not ok then best=nil end
 local sales=mode=='sales' and best or mode=='mine' and best and best.mine or nil
 if not s.best or s.mode~=mode or s.rate~=b.rate or s.sales~=sales or s.wasComplete~=s.complete then
  s.best,s.priced=rankRows(t,s)
  s.mode,s.rate,s.sales,s.wasComplete=mode,b.rate,sales,s.complete
  if sales then
   for i,v in ipairs(sales.rows) do
    local caption,label,net,priceAt=sellerValue(best,v,sales.estimated,t,s)
    s.best[i]={r=v.r,qty=v.qty,label=label,net=net,caption=caption,priceAt=priceAt}
   end
  end
 end
 return best
end
-- Rankings can be redrawn while the mouse is down. Follow a recipe, never
-- a screen position or a translated name. Restored price rows can belong
-- to a previous copy of the book, so resolve the ID in the current one.
local function rankPick(p,btn)
 local t,f=p.tool,p.searchField
 local b,s=t and t.book,f and f.rank
 if not b or b.edit or b.miss or not s or not (s.complete or (s.sales or btn.summary) and s.field==f) or not s.best
  or not btn.pick or not btn:IsShown()
  or not p.recipePanel:IsShown() or not p.recipePanel.rank:IsShown()
  or s.visit~=p.auctionVisit or (s.house or s.field and s.field.house)~=f.house or s.profession~=b.groups[b.group].name
  or s.mode~=rankMode(b) or s.rate~=b.rate or p.tvActionFailed or p.auctionPaused
  or p.order or f.recipeEdit or f.job and f.job.waiting or not marketOK(p,f) then return end
 -- A press and release can straddle the report cutoff before the next redraw.
 if btn.summary or s.sales then
  local cache,now=b.seller,read(time)
  if not cache or not validAmount(now) or now<cache.at or now>=cache.boundary or cache.source~=p.marketReport then return end
 end
 if btn.summary then
  if not b.seller or btn.source~=b.seller or btn.ownerRows[btn.slot]~=btn.pick then return end
 elseif s.best[btn.slot]~=btn.pick then return end
 return btn.pick
end
local function jumpToPick(p,btn,press)
 if not press or press.tool~=p.tool or press.field~=p.searchField or rankPick(p,btn)~=press.pick then return end
 local box=p.recipePanel.recipeInput
 if GetCurrentKeyBoardFocus()==box then
  box:ClearFocus()
  if GetCurrentKeyBoardFocus() or p.tool~=press.tool or p.searchField~=press.field or rankPick(p,btn)~=press.pick then return end
 end
 local b=press.tool.book
 local function find(items)
  for i,r in ipairs(items) do
   if r.id==press.id and r.output==press.output then return i end
  end
 end
 local all=find(b.groups[b.group].items)
 if not all then return end
 local pos=not b.previousTop and find(b.items)
 if not pos then
  if b.filter then b.filter=nil;table.remove(b.tabs,1) end
  selectTab(b,1,press.id)
  pos=all
 end
 p.topKey=nil;p.repeatAction=nil;p.model.stickBlocked=true
 b.rankCursor=nil;b.showTop=nil;b.slot=nil;b.row=pos;b.right=true
 p:LoadBookSelection(press.tool)
end
local function rankButton(p,side,i)
 local btn=p.NewFrame('Button',nil,side)
 btn.slot=i;btn:SetPoint('TOPLEFT',4,-62-(i-1)*44);btn:SetSize(238,44)
 -- One hit target per item. Keep the rule inside it so the pointer never
 -- falls through a gap while moving down the list.
 btn.divider=btn:CreateTexture(nil,'BORDER')
 btn.divider:SetPoint('BOTTOMLEFT',6,0);btn.divider:SetSize(226,1)
 btn.divider:SetColorTexture(.71,.79,.91,.18)
 btn.icon=btn:CreateTexture(nil,'ARTWORK')
 btn.icon:SetPoint('LEFT',6,0)
 if btn.icon.SetTexCoord then btn.icon:SetTexCoord(.07,.93,.07,.93) end
 local hover=btn:CreateTexture(nil,'HIGHLIGHT')
 hover:SetAllPoints();hover:SetColorTexture(.42,.8,1,.16)
 btn.focus=btn:CreateTexture(nil,'BACKGROUND',nil,2)
 btn.focus:SetAllPoints();btn.focus:SetColorTexture(.61,.25,.045,.78);btn.focus:Hide()
 btn.mark=btn:CreateTexture(nil,'OVERLAY')
 btn.mark:SetPoint('LEFT');btn.mark:SetSize(3,40);btn.mark:SetColorTexture(1,.8,.3,1)
 btn:SetScript('OnEnter',function(b,motion)
  if motion==true then p:NoteInput(false) end
  side.hover=b
  if not p:PadHints() and not side.marketStamp then side.note:SetText(b.detail or 'Click to view ingredients') end
  if not p:PadHints() then p:RefreshRecipeInfo() end
 end)
 local function leave(b)
  if side.hover==b then
   side.hover=nil;side.note:SetText(side.info or '')
   if not p:PadHints() then p:RefreshRecipeInfo() end
  end
  b.press=nil
 end
 btn:SetScript('OnLeave',leave);btn:SetScript('OnHide',leave)
 btn:SetScript('OnMouseDown',function(b,key)
  p:NoteInput(false)
  local v=key=='LeftButton' and rankPick(p,b)
  b.press=v and {pick=v,tool=p.tool,field=p.searchField,id=v.r.id,output=v.r.output} or nil
 end)
 btn:SetScript('OnClick',function(b,key)
  local press=b.press;b.press=nil
  if key=='LeftButton' then jumpToPick(p,b,press) end
 end)
 return btn
end
local function rowArt(btn,v,height)
 local size=math.min(24,height-6)
 btn.icon:SetSize(size,size)
 btn.icon:SetTexture(v and (recipeBookModule.art(v.r) or 134400) or nil)
 return size+13
end
local function rankedItems(book,s)
 local items={}
 book.rankedSales=s.sales and {} or nil
 for i,v in ipairs(s.best) do
  items[i]=v.r
  if book.rankedSales then book.rankedSales[v.r.output]={qty=v.qty,estimated=s.sales.estimated} end
 end
 return items
end
-- Only animate an explicit reveal. Price replies repaint the same column.
local function finishReveal(side)
 side:SetScript('OnUpdate',nil);side:SetAlpha(1)
 side:ClearAllPoints();side:SetPoint('TOPLEFT',side.window,'TOPLEFT',16,-56)
end
local function reveal(side,elapsed)
 side.elapsed=side.elapsed+elapsed
 local x=math.min(1,side.elapsed/.16)
 if x>=1 then finishReveal(side);return end
 local remaining=(1-x)^3
 side:SetAlpha(1-.78*remaining)
 side:ClearAllPoints();side:SetPoint('TOPLEFT',side.window,'TOPLEFT',16,-56-side.travel*remaining)
end
local function rankPanel(p,t,panel)
 panel.signalUntil=nil
 local s=p.searchField.rank
 if not p.searchField.market or not s then if panel.rank then panel.rank:Hide() end;return end
 local mode=rankMode(t.book)
 local best=refreshRanking(t,s)
 panel.visibleSales=best
 local sales=mode=='sales' or mode=='mine'
 local estimates=sales and s.sales and s.sales.estimated
 local results=s.best or {}
 local age=s.at and math.floor(GetTime()-s.at) or 0
 local info=s.note or ((s.priced or 0)..' / '..#s.recipes..' priced   '..quoteAge(age)..' ago')
 if t.book.prices then
  local scan=t.book.prices
  info=(scan.section and 'Category  ' or 'Profession  ')..scan.checked..' / '..#scan.recipes
 elseif t.book.checkNote then info=t.book.quick and 'Partial check  /  Resume' or 'Partial check  /  Check again' end
 if t.book.showTop then
  if s.best and #results>0 and not t.book.prices and not p.topKey and not t.book.edit and not (p.browseKeys and p.browseKeys.PAD1) then
   local top=rankedItems(t.book,s)
   t.book.best=nil;t.book.bestMenu=nil
   t.book.showTop=nil;t.book.previousTop=nil;t.book.ranked=true;t.book.items=top;t.book.row=1;t.book.right=false
   p:LoadBookSelection(t);return true
  end
  if not t.book.prices then
   p.keyboardHint:SetText(sales and 'No sales recorded. Open My Auctions to check sold items.' or s.note or 'No positive margins in the priced recipes.')
   if sales then t.book.showTop=nil end
  end
 end
 -- Keep the personal trio under the other rankings. In the personal
 -- ranking those same three are already at the top of the list.
 local trio=best and (not sales or estimates) and best.mine.rows or {}
 local fallback=not sales and #trio==0 and best and best.estimated
 if fallback then trio=best.rows end
 local sellers=math.min(3,#trio)
 local room=(p.panelHeight or 596)-76
 local height=room
 local rows=math.max(1,#results)
 if sellers>0 and room<120+44*sellers+23*rows then sellers=0 end
 local compact=sellers==0 and room<144+44*math.max(6,rows)
 local bottom=sellers>0 and 54+44*sellers or compact and 26 or 78
 local step=math.min(54,math.floor((height-bottom-66)/rows))
 if step<23 or not p.frame.pcRankOpen then
  if panel.rank then panel.rank:Hide() end
  if t.book.showTop and s.note and not t.book.prices then p.keyboardHint:SetText(info) end
  return
 end
 local side=panel.rank
 if not side then
  side=p.NewFrame('Frame',nil,panel.drawer);side:SetSize(246,height);panel.rank=side
  side.window=panel.drawer;side:SetPoint('TOPLEFT',side.window,'TOPLEFT',16,-56)
  side.bed=side:CreateTexture(nil,'BACKGROUND');side.bed:SetPoint('TOPLEFT',0,-5);side.bed:SetPoint('BOTTOMRIGHT',0,0);side.bed:SetColorTexture(.033,.047,.078,.84)
  side.header=side:CreateTexture(nil,'BORDER');side.header:SetPoint('TOPLEFT',0,-5);side.header:SetSize(246,34)
  side.rule=side:CreateTexture(nil,'ARTWORK');side.rule:SetPoint('TOPLEFT',5,-39);side.rule:SetSize(236,1)
  side.sellerBand=side:CreateTexture(nil,'BORDER')
  side.sellerBand:SetSize(238,23)
  side.title=toolText(side,14,8,218,24,17,'CENTER');side.title:SetTextColor(1,.91,.58)
  side.sub=toolText(side,8,41,230,22,14,'CENTER');side.sub:SetTextColor(.8,.87,.965)
  side.measure=toolText(side,41,41,72,22,13,'LEFT')
  side.afterFee=toolText(side,114,41,121,22,13,'RIGHT')
  side.measure:SetTextColor(.8,.87,.965);side.afterFee:SetTextColor(.8,.87,.965)
  side.note=singleLine(toolText(side,8,328,230,22,14,'CENTER'))
  side.seller=toolText(side,8,355,230,22,14,'CENTER')
  side.seller:SetTextColor(1,.83,.41)
  side.product=toolText(side,10,381,226,23,15,'CENTER')
  side.sellers={}
  for i=1,3 do
   local btn=rankButton(p,side,i)
   btn.summary=true
   local row={button=btn,name=toolText(btn,37,0,136,22,15,'LEFT'),units=toolText(btn,176,0,55,22,14,'RIGHT'),
    label=toolText(btn,37,21,95,21,13,'LEFT'),amount=toolText(btn,134,21,97,21,15,'RIGHT')}
   row.units:SetTextColor(1,.83,.41);row.label:SetTextColor(.76,.84,.96)
   side.sellers[i]=row
  end
  side.lines={}
  for i=1,10 do
   local btn=rankButton(p,side,i)
   btn.signal=btn:CreateTexture(nil,'BACKGROUND')
   btn.signal:SetPoint('TOPLEFT',0,-1);btn.signal:SetPoint('BOTTOMRIGHT',0,2)
   btn.signal:SetColorTexture(.025,.42,.31,.12);btn.signal:Hide()
   btn.signalLine=btn:CreateTexture(nil,'ARTWORK')
   btn.signalLine:SetPoint('TOPRIGHT',-1,-4);btn.signalLine:SetPoint('BOTTOMRIGHT',-1,4)
   btn.signalLine:SetWidth(2);btn.signalLine:SetColorTexture(.35,1,.77,.79);btn.signalLine:Hide()
   local name=toolText(side,10,0,225,22,15,'LEFT')
   local value=toolText(btn,0,0,120,22,15,'RIGHT')
   local caption=toolText(btn,0,0,100,18,13,'LEFT')
   local metric=toolText(btn,0,0,65,18,13,'LEFT')
   metric:SetTextColor(.81,.86,.94);caption:SetTextColor(.76,.84,.96)
   side.lines[i]={singleLine(name),singleLine(value),singleLine(caption),singleLine(metric),button=btn}
  end
 end
 if p.TrimRanking then p:TrimRanking(side) end
 local two=step>=32
 local first=two and math.ceil(step/2) or step
 if side.layoutHeight~=height or side.sellerCount~=sellers or side.step~=step or side.compact~=compact then
  side.compact=compact
  side.layoutHeight=height;side.sellerCount=sellers;side.step=step;side:SetSize(246,height)
  local function place(line,x,y)
   line:ClearAllPoints();line:SetPoint('TOPLEFT',x,-y)
  end
  local note=height-bottom
  place(side.note,8,note);place(side.seller,8,note+25);place(side.product,10,note+53)
  place(side.sellerBand,4,note+24)
  for i,row in ipairs(side.sellers) do place(row.button,4,note+48+(i-1)*44) end
  for i,line in ipairs(side.lines) do
   local y=64+(i-1)*step
   place(line.button,4,y);line.button:SetSize(238,step);line.button.mark:SetSize(3,step-4)
  end
 end
 -- The live dropdown owns the header, except when the plan editor is open.
 if panel.ranking:IsShown() then side.title:Hide()
 else fit(side.title,rankings[mode].label,218);side.title:Show() end
 -- Give each column a single label. Avoid a second copy of the filter
 -- and inconsistent suffixes that disappear on expensive crafts.
 if sales and two then
  side.measure:Hide();side.afterFee:Hide()
  fit(side.sub,estimates and 'Est. units/day  •  Profit/item' or '30 days  •  Avg profit/item',230)
  side.sub:Show()
 else
  side.sub:Hide()
  side.measure:SetText(not two and 'Item' or mode=='roi' and 'Return' or 'Margin')
  local fee=t.book.assumed and ('Est. '..t.book.rate..'% fee') or ('After '..t.book.rate..'% fee')
  fit(side.afterFee,sales and (estimates and 'Est. profit/item' or 'Avg profit/item') or fee,121)
  side.measure:Show();side.afterFee:Show()
 end
 -- Keep the market time visible while moving across rows. The item tooltip
 -- already shows the units and high-demand flag for the highlighted item.
 side.marketStamp=estimates and best.snapshot or nil
 local aging=estimates and best.at-best.observedAt>=86400
 local expired=mode=='sales' and best and best.reportNote=='Market report expired'
 if side.marketStamp then
  info=(aging and '24h+ old • ' or 'Updated ')..side.marketStamp
  side.note:SetText(info)
  if clipped(side.note,230) then info=side.marketStamp end
 elseif expired then info='Report expired • Your sales'
 elseif sales then info=mode=='sales' and best and best.reportNote or 'Source • Your sold auctions' end
 local warning=expired or aging
 side.note:SetTextColor(1,warning and .72 or .91,warning and .34 or .76)
 side.info=info
 local title=sellers>0 and (fallback and 'Top sellers  /  Est. per day' or 'Your top 3  /  30 days')
  or sales and (estimates and 'Estimated activity' or 'Recorded sales only') or 'Your top sellers  /  30 days'
 side.seller:SetText(title)
 local product=sales and (estimates and best.house..'  /  Snapshot' or 'Check My Auctions for sales') or 'No sales seen yet'
 fit(side.product,product,226)
 if compact then side.seller:Hide();side.sellerBand:Hide() else side.seller:Show();side.sellerBand:Show() end
 if compact or sellers>0 then side.product:Hide() else side.product:Show() end
 side.navigation={}
 local function activate(btn,v)
  if btn.pick~=v then btn.press=nil end
  btn.pick=v;btn.navIndex=nil
  local cursor=t.book.rankCursor
  if p.topKey=='rankPick' and cursor and cursor.btn==btn and v and cursor.pick==v then btn.focus:Show() else btn.focus:Hide() end
  if not v then btn.press=nil;btn:Hide();return end
  local enabled=not t.book.edit and not t.book.miss
  btn:EnableMouse(enabled)
  if enabled then
   btn.navIndex=#side.navigation+1;side.navigation[btn.navIndex]=btn
  else btn.press=nil end
  if enabled and v.r.id==current(t.book).id then btn.mark:Show() else btn.mark:Hide() end
  btn:Show()
 end
 -- Give names the whole first line and align coins with the ranking
 -- metric. In compact rows keep the coins and move the metric to the hint.
 for i,line in ipairs(side.lines) do
  local v=results[i]
  local btn=line.button
  activate(btn,v)
  local x=rowArt(btn,v,step)
  local name,value,caption,metric=line[1],line[2],line[3],line[4]
  local y=64+(i-1)*step
  local daily=v and best and best.high and best.demand[v.r.output]
  -- Old prices remain available for comparison, but should not recommend a flip.
  local deadline=daily and v.priceAt and v.priceAt+86400
  if deadline and GetTime()<deadline and daily>=best.high and v.net and v.net>0 and (not sales or estimates) then
   panel.signalUntil=math.min(panel.signalUntil or deadline,deadline)
   btn.highDemand=daily;btn.signal:Show();btn.signalLine:Show()
   name:SetTextColor(.67,1,.86)
  else
   btn.highDemand=nil;btn.signal:Hide();btn.signalLine:Hide()
   name:SetTextColor(.96,.97,1)
  end
  name:ClearAllPoints()
  if not v then
   name:SetPoint('TOPLEFT',10,-y);name:SetSize(225,step)
   fit(name,i==1 and (sales and 'No recorded sales yet' or s.note or 'No profitable recipes') or '',225)
   value:SetText('');metric:SetText('');caption:SetText('');btn.detail=nil
  else
   local amount=v.label or ''
   if v.net and v.net<0 then value:SetTextColor(1,.55,.4)
   elseif not v.net then value:SetTextColor(.8,.84,.92)
   else value:SetTextColor(.53,1,.67) end
   local metricText=sales and saleQuantity(v.qty) or marginLabel(mode=='roi' and v.roi or v.margin)
   if mode=='roi' and v.roi>=100000 then metricText='>99k%' end
   local context=sales and (estimates and '/day' or 'sold') or mode=='roi' and 'return' or 'margin'
   if sales and not estimates and v.caption then
    if v.caption:find('Est.') then context='sold  •  Est.' end
    local sample=v.caption:match('%(%d+%)')
    if sample then context=context..' '..sample end
   end
   local maxMoney=two and 133 or 142
   value:Show();value:SetSize(maxMoney,step)
   fitMoney(value,amount,maxMoney,15)
   local amountWidth=math.min(maxMoney,math.ceil(value.GetStringWidth and value:GetStringWidth() or 92)+3)
   local available=231-x-amountWidth-5
   local nameWidth=two and 231-x or available
   name:SetPoint('TOPLEFT',4+x,-y);name:SetSize(nameWidth,first);fit(name,v.r.name,nameWidth)
   value:ClearAllPoints();value:SetPoint('TOPLEFT',231-amountWidth,two and -first or 0)
   value:SetSize(amountWidth,two and step-first or step)
   metric:SetSize(available,18);metric:SetText(metricText)
   local mw=math.min(available,math.ceil(metric.GetStringWidth and metric:GetStringWidth() or 48)+3)
   metric:ClearAllPoints();metric:SetPoint('TOPLEFT',x,-first);metric:SetSize(mw,math.max(1,step-first))
   caption:ClearAllPoints();caption:SetPoint('TOPLEFT',x+mw,-first)
   caption:SetSize(math.max(1,available-mw),math.max(1,step-first));caption:SetText(context)
   local full=two and not clipped(metric,mw) and (not sales or not clipped(caption,available-mw))
   if two and not clipped(metric,mw) then metric:Show() else metric:Hide() end
   if full and sales then caption:Show() else caption:Hide() end
   btn.detail=not full and (metricText..' '..context) or nil
   if btn.highDemand and full then btn.detail='High demand  •  ~'..saleQuantity(daily)..'/day' end
  end
 end
 for i,row in ipairs(side.sellers) do
  local v=i<=sellers and trio[i] or nil
  row.button.source=best;row.button.ownerRows=trio
  activate(row.button,v)
  rowArt(row.button,v,44)
  row.units:SetText(v and saleQuantity(v.qty) or '')
  if v then
   local unitsWidth=math.max(28,math.min(55,math.ceil(row.units.GetStringWidth and row.units:GetStringWidth() or 49)+6))
   row.units:ClearAllPoints();row.units:SetPoint('TOPLEFT',231-unitsWidth,0);row.units:SetSize(unitsWidth,22)
   row.name:SetSize(189-unitsWidth,22)
   fit(row.name,itemName(v.r.output) or v.r.name,189-unitsWidth)
   local caption,amount,net=sellerValue(best,v,fallback,t,s)
   fitMoney(row.amount,amount,97,15)
   local wide=clipped(row.amount,97)
   local amountWidth=wide and 136 or 97
   row.amount:ClearAllPoints();row.amount:SetPoint('TOPLEFT',231-amountWidth,-21)
   row.amount:SetSize(amountWidth,21)
   if wide then fitMoney(row.amount,amount,amountWidth,15) end
   local width=186-amountWidth
   row.label:SetSize(width,21);fit(row.label,caption,width)
   if not net then row.amount:SetTextColor(.8,.84,.92)
   elseif net<0 then row.amount:SetTextColor(1,.55,.4)
   else row.amount:SetTextColor(.53,1,.67) end
  end
 end
 local cursor=t.book.rankCursor
 local target=p:PadHints() and p.topKey=='rankPick' and cursor and cursor.btn or not p:PadHints() and side.hover
 side.note:SetText(not side.marketStamp and target and (target.detail or (p:PadHints() and info or 'Click to view ingredients')) or info)
 side:Show()
 if t.book.revealTop then
  t.book.revealTop=nil
  local motion=p:Motion()
  if motion~='Off' and side.SetAlpha then
   side.travel=motion=='Full' and 10 or 0;side.elapsed=0
   side:SetAlpha(.22);side:SetScript('OnUpdate',reveal);side:SetScript('OnHide',finishReveal)
  end
 end
end

P.toolModules.rankings={
 rankPick=rankPick,saleQuantity=saleQuantity,perItem=perItem,topSeller=topSeller,
 rankPanel=rankPanel,sellerValue=sellerValue,nextRanking=nextRanking,jumpToPick=jumpToPick,
 refreshRanking=refreshRanking,rankedItems=rankedItems,
}
