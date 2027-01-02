-- Recipe preview, material rows and keyboard, mouse and controller navigation.
local _,P=...
local rankingsModule=P.toolModules.rankings
local rankPick,saleQuantity,perItem,topSeller=rankingsModule.rankPick,rankingsModule.saleQuantity,rankingsModule.perItem,rankingsModule.topSeller
local rankPanel,sellerValue,nextRanking,jumpToPick=rankingsModule.rankPanel,rankingsModule.sellerValue,rankingsModule.nextRanking,rankingsModule.jumpToPick
local refreshRanking,rankedItems=rankingsModule.refreshRanking,rankingsModule.rankedItems
local recipeBookModule=P.toolModules.recipeBook
local current,read,positive,planned=recipeBookModule.current,recipeBookModule.read,recipeBookModule.positive,recipeBookModule.planned
local partCount,pickupReady,art,itemName=recipeBookModule.partCount,recipeBookModule.pickupReady,recipeBookModule.art,recipeBookModule.itemName
local loadParts,buildTabs,matchesFor,selectTab=recipeBookModule.loadParts,recipeBookModule.buildTabs,recipeBookModule.matchesFor,recipeBookModule.selectTab
local savePlan,counts,recipes=recipeBookModule.savePlan,recipeBookModule.counts,recipeBookModule.recipes
local toolsModule=P.toolModules.tools
local toolText,singleLine,clipped,fit=toolsModule.toolText,toolsModule.singleLine,toolsModule.clipped,toolsModule.fit
local columnRule,fitMoney,coins,short=toolsModule.columnRule,toolsModule.fitMoney,toolsModule.coins,toolsModule.short
local secretItem,entry=toolsModule.secretItem,toolsModule.entry
local pricesModule=P.toolModules.prices
local marginLabel,rankings,rankMode,quoteAge=pricesModule.marginLabel,pricesModule.rankings,pricesModule.rankMode,pricesModule.quoteAge
local profit=pricesModule.profit
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,marketOK,auctionText,materials=auctionBrowseModule.validAmount,auctionBrowseModule.marketOK,auctionBrowseModule.auctionText,auctionBrowseModule.materials

-- Preview only the output item. Never pass recipe spells or reagents to the tooltip.
function P:HideRecipeInfo()
 if self.recipeHoverMark then self.recipeHoverMark:Hide();self.recipeHoverMark=nil end
 self.recipeHover=nil;self.recipePreview=nil
 if self.recipeTip then self.recipeTip:Hide() end
end
local function previewTarget(p)
 local t,panel=p.tool,p.recipePanel
 local b=t and t.book
 if not b or not p.open or not panel or not panel:IsShown() or b.miss or b.edit or b.dropdown or b.bestMenu
  or p.order or p.tvActionFailed or p.auctionPaused or not p:SearchFieldReady()
  or p.searchField.recipeEdit or p:StudioModal() then return end
 if p:PadHints() then
  local c=b.rankCursor
  if p.topKey=='rankPick' and c and rankPick(p,c.btn)==c.pick then return c.pick.r end
  if not b.right and not p.topKey then return current(b) end
  return
 end
 local side=panel.rank
 if side and side.hover then
  local pick=rankPick(p,side.hover)
  if pick then return pick.r end
 end
 local row=p.recipeHover
 if row and row.pos and row:IsShown() and b.items[row.pos]==row.recipe then return row.recipe,row end
end
local function placeRecipeTip(p,tip)
 local frame,side=p.frame,p.recipePanel.drawer
 local scale=frame:GetEffectiveScale()/tip:GetEffectiveScale()
 local left,right=frame:GetLeft()*scale,frame:GetRight()*scale
 local width=UIParent:GetWidth()*UIParent:GetEffectiveScale()/tip:GetEffectiveScale()
 local w=tip:GetWidth()+12
 local roomLeft,roomRight=left,width-right
 if side and side:IsShown() and side.GetLeft and side:GetLeft() and side:GetRight() then
  local s=side:GetEffectiveScale()/tip:GetEffectiveScale()
  local a,z=side:GetLeft()*s,side:GetRight()*s
  if a<left then roomLeft=left-z end
  if z>right then roomRight=a-right end
 end
 tip:ClearAllPoints()
 if roomLeft>=w then tip:SetPoint('RIGHT',frame,'LEFT',-10,0)
 elseif roomRight>=w then tip:SetPoint('LEFT',frame,'RIGHT',10,0)
 else tip:SetPoint('LEFT',frame,'CENTER',6,0) end
end
local function drawRecipeTip(p,state,loaded)
 local tip=p.recipeTip
 if not tip then
  tip=p.NewFrame('GameTooltip','PadChatRecipeTooltip',UIParent,'GameTooltipTemplate')
  p.recipeTip=tip
  tip:SetFrameStrata('TOOLTIP');tip:SetClampedToScreen(true);tip:EnableMouse(false)
 end
 tip:SetOwner(p.recipePanel,'ANCHOR_NONE');tip:ClearLines()
 local api,id,r=C_Item or {},state.id,state.recipe
 local request=loaded==nil and read(api.IsItemDataCachedByID,id)==false and type(api.RequestLoadItemDataByID)=='function'
 if request or loaded==false then
  tip:AddLine(r.name,1,.83,.35)
  tip:AddLine(request and 'Loading finished item...' or 'Item details unavailable.',.85,.87,.96)
 else
  if tip.SetItemByID then tip:SetItemByID(id) else tip:SetHyperlink('item:'..id) end
  if tip.NumLines and tip:NumLines()==0 then tip:AddLine('Item details unavailable.',.85,.87,.96) end
 end
 if positive(r.yieldMin) and positive(r.yieldMax) and r.yieldMax>=r.yieldMin then
  local amount=r.yieldMin==r.yieldMax and r.yieldMin or (r.yieldMin..' - '..r.yieldMax)
  tip:AddLine('Makes '..amount..' per craft',1,.82,.32)
 end
 local sales=state.sales
 if sales then
  local daily=sales.demand[id]
  if daily then
   tip:AddLine('Market estimate  •  '..saleQuantity(daily)..' sold / day',.56,.9,1)
   local confirmed=sales.confirmed and sales.confirmed[id]
   if positive(confirmed) and confirmed<=daily then
    tip:AddLine('Includes '..saleQuantity(confirmed)..' classified as bought by tk.gg',.78,.86,.96)
   end
   tip:AddLine('tk.gg  •  '..sales.house..'  •  24h estimate',.75,.8,.91)
  else
   local note=sales.snapshot and 'No demand estimate for this item' or sales.reportNote
   if note then tip:AddLine(note,.78,.84,.93) end
   if note=='Market report expired' then
    tip:AddLine('Refresh checks prices only. Your own sales still count.',1,.82,.42)
   end
  end
  local side=p.recipePanel.rank
  local target=side and (p:PadHints() and p.tool.book.rankCursor and p.tool.book.rankCursor.btn or not p:PadHints() and side.hover)
  if target and target.highDemand and target.pick and target.pick.r.output==id then
   tip:AddLine('High demand  •  Positive estimated profit after fees',.55,1,.78)
  end
  if sales.totals[id] then
   tip:AddLine('You sold '..sales.totals[id]..' in 30 days  •  '..(sales.week[id] or 0)..' in 7 days',.53,1,.67)
  end
  local a=sales.averages[id]
  if a and a.avg then
   local label=a.approx and 'Est. avg profit / item  ' or 'Avg profit / item  '
   if a.avg<0 then tip:AddLine(label..perItem(a.avg),1,.58,.48)
   else tip:AddLine(label..perItem(a.avg),.53,1,.67) end
   tip:AddLine('Receipts used  •  '..a.qty..' of '..a.units..' units',.79,.85,.94)
  elseif sales.totals[id] or a then tip:AddLine('Avg profit unknown • Check sale costs',.82,.85,.92) end
 end
 tip:Show();placeRecipeTip(p,tip)
 if request then
  state.waiting=true
  if not pcall(api.RequestLoadItemDataByID,id) then state.waiting=nil;drawRecipeTip(p,state,false) end
 end
end
function P:RefreshRecipeInfo(id,success)
 local old=self.recipePreview
 if id and (not old or not old.waiting or old.id~=id) then return end
 local r,hover=previewTarget(self)
 local mark=hover and hover.hoverMark
 if self.recipeHoverMark~=mark then
  if self.recipeHoverMark then self.recipeHoverMark:Hide() end
  self.recipeHoverMark=mark
  if mark then mark:Show() end
 end
 if not r or not positive(r.output) then
  self.recipePreview=nil
  if self.recipeTip then self.recipeTip:Hide() end
  return
 end
 local sales=self.searchField and self.searchField.market and self.tool and self.tool.book and read(topSeller,self.tool.book)
 if old and old.recipe==r and old.id==r.output and old.sales==sales and not id and self.recipeTip:IsShown() then
  pcall(placeRecipeTip,self,self.recipeTip);return
 end
 if id and (r~=old.recipe or r.output~=id) then success=nil end
 local state={recipe=r,id=r.output,sales=sales}
 self.recipePreview=state
 if not pcall(drawRecipeTip,self,state,success) then self:HideRecipeInfo() end
end
-- These menus are ordinary PadChat controls. They never take keyboard
-- focus, invoke a Blizzard dropdown or run a search while browsing.
local menuRows=8
local function flatButton(p,parent,action)
 local b=p.NewFrame('Button',nil,parent)
 b.action=action
 b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
 b.mark=b:CreateTexture(nil,'ARTWORK')
 b.mark:SetPoint('BOTTOMLEFT',5,0);b.mark:SetPoint('BOTTOMRIGHT',-5,0);b.mark:SetHeight(2)
 b.text=singleLine(toolText(b,12,0,100,34,16,'LEFT'))
 b.hover=b:CreateTexture(nil,'BORDER');b.hover:SetAllPoints()
 b.hover:SetColorTexture(.8,.87,1,.115);b.hover:Hide()
 b:SetScript('OnMouseDown',function(btn,key) p:BeginListPress(btn,key) end)
 b:SetScript('OnEnter',function(btn) if not p:PadHints() then btn.hover:Show() end end)
 local function leave(btn) p.CancelListPress(btn);btn.hover:Hide() end
 b:SetScript('OnLeave',leave);b:SetScript('OnHide',leave)
 return b
end
local function chevron(b,dir)
 b.direction=dir
 if not b.CreateLine then
  b.arrow=b.arrow or toolText(b,0,0,26,34,16,'CENTER')
  b.arrow:ClearAllPoints();b.arrow:SetPoint('RIGHT',-4,0)
  b.arrow:SetText(({up='^',down='v',right='>',left='<'})[dir]);return
 end
 if not b.arms then
  b.arms={b:CreateLine(nil,'OVERLAY'),b:CreateLine(nil,'OVERLAY')}
  for _,line in ipairs(b.arms) do
   line:SetThickness(2);line:SetColorTexture(1,.8,.42,1)
  end
 end
 for i,line in ipairs(b.arms) do
  local sign=i==1 and -1 or 1
  if dir=='left' or dir=='right' then
   local k=dir=='left' and -1 or 1
   line:SetStartPoint('RIGHT',b,-17-3*k,sign*6);line:SetEndPoint('RIGHT',b,-17+3*k,0)
  else
   local k=dir=='up' and 1 or -1
   line:SetStartPoint('RIGHT',b,-17+sign*5,-2*k);line:SetEndPoint('RIGHT',b,-17,3*k)
  end
 end
end
local function flatLabel(b,text,w,h,focused,active,arrow)
 b:SetSize(w,h)
 local size=w-(arrow and 44 or 22)
 b.text:SetSize(size,h);fit(b.text,text,size)
 P:MarketFace(b,w,focused,active)
 if arrow then chevron(b,arrow) end
 b:Show()
end
-- Align the tab with Shopping List even when the book changes height.
-- The 48-wide target uses 20 of the 26 free pixels beside that button.
local function drawHandle(b,shopping,expanded,focused)
 if not b.plate then
  b:SetSize(48,88)
  b.hover:Hide()
  local function plate(tex,u,v)
   tex:ClearAllPoints();tex:SetSize(P.recipeHandle+6,68);tex:SetPoint('RIGHT',0,0)
   tex:SetTexture('Interface\\AddOns\\PadChat\\TopTenHandle')
   if tex.SetTexCoord then tex:SetTexCoord(u,u+.5,v,v+.5) end
  end
  b.plate=b.fill
  b.rim=b.mark
  b.foldArrow=b:CreateTexture(nil,'ARTWORK')
  plate(b.plate,0,0);plate(b.rim,.5,0);plate(b.foldArrow,0,.5);plate(b.hover,0,0)
  if b.hover.SetBlendMode then b.hover:SetBlendMode('ADD') end
  if b.hover.SetVertexColor then b.hover:SetVertexColor(.15,.16,.18,1) end
  b.text:ClearAllPoints();b.text:SetPoint('CENTER',b.plate,'CENTER',0,17);b.text:SetJustifyH('CENTER')
  b.text:SetSize(30,14);b.text:SetFont('Fonts\\FRIZQT__.TTF',11,'OUTLINE');b.text:SetText('TOP')
  b.count=toolText(b,0,0,30,21,17,'CENTER')
  b.count:ClearAllPoints();b.count:SetPoint('CENTER',b.plate,'CENTER',0,1);b.count:SetText('10')
 end
 if b.rail~=shopping then
  b.rail=shopping;b:ClearAllPoints();b:SetPoint('LEFT',shopping,'RIGHT',6,0)
 end
 b.direction=expanded and 'left' or 'right'
 local u=expanded and .5 or 0
 if b.foldArrow.SetTexCoord then b.foldArrow:SetTexCoord(u,u+.5,.5,1) end
 P:TrimTopTab(b,focused)
 if not P:PadHints() and b.IsMouseOver and b:IsMouseOver() then b.hover:Show() else b.hover:Hide() end
 b:Show()
end
local function createTopTen(p,panel)
 local f=p.NewFrame('Frame',nil,panel)
 if f.SetFrameLevel and panel.GetFrameLevel then f:SetFrameLevel(panel:GetFrameLevel()+2) end
 panel.drawer=f;f:SetSize(p.topTenWidth,540);f:EnableMouse(true)
 f.base=f:CreateTexture(nil,'BACKGROUND');f.base:SetPoint('TOPLEFT',2,-2);f.base:SetPoint('BOTTOMRIGHT',-2,2)
 p.PanelBorder(f,0,.68,.52,.23);p.PanelBorder(f,4,.28,.22,.14)
 f.title=toolText(f,30,9,105,36,20,'LEFT');f.title:SetText('Top 10')
 p:WindowGrip(f,'recipeTopTen',p.topTenWidth-6,47)
 local function titleButton(action,label,x,width)
  local b=flatButton(p,f,action)
  b:SetPoint('TOPRIGHT',x,-13);b:SetSize(width,28)
  b.text:ClearAllPoints();b.text:SetPoint('CENTER');b.text:SetSize(width-2,28);b.text:SetJustifyH('CENTER')
  b.text:SetText(label);b.text:SetTextColor(1,.94,.76)
  b.fill:SetColorTexture(.02,.026,.05,.56)
  p:DragButton(b,function(btn,key)
   if not p:EndListPress(btn,key) or not f:IsShown() or not p.frame.pcRankOpen then return end
   local book=p.tool and p.tool.book
   if not book or book.edit or book.miss then return end
   book.dropdown=nil;book.bestMenu=nil;p.topKey=nil
   if action=='dock' then p:DockTopTen() else p:Act('topToggle') end
  end,f.pcGrip)
  return b
 end
 f.dock=titleButton('dock','Dock',-49,60)
 f.close=titleButton('topToggle','×',-16,30)
 f:Hide()
end
local function createToolbar(p,panel)
 createTopTen(p,panel)
 local function control(action)
  local b=flatButton(p,panel,action)
  b:SetScript('OnClick',function(btn,key)
   if not p:EndListPress(btn,key) then return end
   local book=p.tool and p.tool.book
   if not book or book.edit or not p.searchField or not p.searchField.market then return end
   local same=book.dropdown and book.dropdown.owner==action or book.bestMenu and action=='best'
   p.topKey=nil;book.dropdown=nil;book.bestMenu=nil
   if action=='ranking' and key=='RightButton' then p:Act('topTen')
   elseif same then p:DrawTools() else p:Act(action=='ranking' and 'rankingMenu' or action) end
  end)
  return b
 end
 panel.profession=control('profession')
 panel.category=control('category')
 panel.best=control('best')
 panel.quantity=control('plan')
 panel.actions=control('actions')
 panel.topToggle=control('topToggle')
 panel.ranking=control('ranking')
 panel.bar={panel.category,panel.best,panel.quantity,panel.actions,panel.topToggle,panel.ranking}
 panel.rules={}
 for i=1,4 do
  local tex=panel:CreateTexture(nil,'ARTWORK');tex:SetSize(1,20);tex:SetColorTexture(.39,.47,.57,.58)
  panel.rules[i]=tex
 end
 local function dismissMenu()
  local book=p.tool and p.tool.book
  if not book or not (book.dropdown or book.bestMenu) then return end
  book.dropdown=nil;book.bestMenu=nil;p.topKey=nil;p.repeatAction=nil;p:DrawTools()
 end
 local function backdrop()
  local b=p.NewFrame('Button',nil,panel)
  local shade=b:CreateTexture(nil,'BACKGROUND')
  shade:SetAllPoints();shade:SetColorTexture(.01,.02,.045,.42)
  b:SetScript('OnClick',dismissMenu);b:Hide()
  return b
 end
 panel.dismiss=backdrop();panel.drawerDismiss=backdrop()
 local pop=p.NewFrame('Frame',nil,panel);panel.popup=pop
 if pop.SetFrameLevel and panel.GetFrameLevel then
  panel.ranking:SetFrameLevel(panel:GetFrameLevel()+4)
  panel.topToggle:SetFrameLevel(panel:GetFrameLevel()+4)
  panel.drawerDismiss:SetFrameLevel(panel:GetFrameLevel()+5)
  panel.dismiss:SetFrameLevel(panel:GetFrameLevel()+5);pop:SetFrameLevel(panel:GetFrameLevel()+7)
 end
 pop:EnableMouse(true)
 local rim=pop:CreateTexture(nil,'BACKGROUND');rim:SetAllPoints();rim:SetColorTexture(.68,.53,.31,1)
 local bed=pop:CreateTexture(nil,'BORDER');bed:SetPoint('TOPLEFT',1,-1);bed:SetPoint('BOTTOMRIGHT',-1,1)
 bed:SetColorTexture(.053,.081,.127,1)
 pop:Hide()
 local function option(action)
  local btn=flatButton(p,pop,action)
  btn:SetScript('OnClick',function(b,key)
   if not p:EndListPress(b,key) or not pop:IsShown() or not p.tool or not p.tool.book then return end
   if p.topKey=='bestMenu' then p:BestAction(p.tool,'select',b.choice)
   elseif p.topKey=='recipeMenu' then p:RecipeMenuAction(p.tool,key=='RightButton' and 'space' or 'select',b.choice) end
  end)
  return btn
 end
 pop.rows={};panel.bestButtons={}
 for i=1,menuRows do pop.rows[i]=option('entry') end
 for i=1,6 do panel.bestButtons[i]=option('bestMenu') end
 panel.prices=option('prices');panel.menuPin=option('pin')
 if panel.ranking.RegisterForClicks then panel.ranking:RegisterForClicks('LeftButtonUp','RightButtonUp') end
 local function step(delta)
  if p.topKey=='recipeMenu' and p.tool and p.tool.book then p:RecipeMenuAction(p.tool,delta>0 and 'up' or 'down') end
 end
 pop.prev=option('prev');pop.next=option('next')
 for _,btn in ipairs({pop.prev,pop.next}) do
  btn:SetScript('OnClick',function(b,key)
   if p:EndListPress(b,key) then step(b==pop.prev and 1 or -1) end
  end)
 end
 if pop.EnableMouseWheel then
  pop:EnableMouseWheel(true);pop:SetScript('OnMouseWheel',function(_,delta) step(delta) end)
 end
end
local function drawDropdown(p,panel,book,menu)
 local pop=panel.popup
 local owner=menu and (menu.owner or 'best')
 local list=menu and menu.entries
 local count=list and #list or 0
 local long=count>menuRows
 local first=menu and math.max(1,math.min(menu.index-3,count-menuRows+1)) or 1
 local used={}
 local side=owner=='ranking' and p.frame.pcRankOpen
 -- A floating ranking can be over the recipe rows and their dismiss layer.
 if panel.ranking.SetFrameLevel and panel.GetFrameLevel then
  panel.ranking:SetFrameLevel(panel:GetFrameLevel()+(side and 6 or 4))
 end
 if count>0 then
  local anchor=panel[owner]
  local width=side and 246 or owner=='category' and 268 or 232
  pop:ClearAllPoints()
  if side then pop:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-3)
  else pop:SetPoint('TOPLEFT',math.min(anchor.barX,734-width),owner=='profession' and 34 or -12) end
  pop:SetSize(width,8+34*math.min(count,menuRows)+(long and 56 or 0))
  panel.dismiss:ClearAllPoints();panel.dismiss:SetPoint('TOPLEFT',-6,-11)
  panel.dismiss:SetSize(750,p.panelHeight-241);panel.dismiss:Show()
  if p.frame.pcRankOpen then
   local cover=panel.drawerDismiss
   cover:ClearAllPoints();cover:SetPoint('TOPLEFT',panel.drawer,'TOPLEFT',0,side and -98 or 0)
   cover:SetPoint('BOTTOMRIGHT',panel.drawer,'BOTTOMRIGHT',0,0);cover:Show()
  else panel.drawerDismiss:Hide() end
  p:RevealMarketMenu(pop);pop:Show()
  local function row(b,i,label,top,h,on,active,dir)
   used[b]=true;b.choice=i
   b:ClearAllPoints();b:SetPoint('TOPLEFT',4,-top)
   flatLabel(b,label,width-8,h,on,active,dir)
  end
  for i=first,math.min(count,first+menuRows-1) do
   local entry=list[i]
   local btn=owner=='best' and panel.bestButtons[i] or entry.button or pop.rows[i-first+1]
   if btn==pop.rows[i-first+1] then btn.action=entry.action end
   row(btn,i,entry.button and entry.button.caption or entry.label,4+(i-first)*34+(long and 28 or 0),34,i==menu.index,entry.active)
   if entry.count then
    btn.count=btn.count or toolText(btn,0,0,50,34,15,'RIGHT')
    btn.count:ClearAllPoints();btn.count:SetPoint('RIGHT',-14,0)
    btn.count:SetTextColor(.8,.88,.96);btn.count:SetText(entry.count);btn.count:Show()
    btn.text:SetSize(width-88,34);fit(btn.text,entry.label,width-88)
   elseif btn.count then btn.count:Hide() end
  end
  if long then
   row(pop.prev,0,'Previous',4,28,false,false,'up')
   row(pop.next,0,'Next    '..first..' - '..(first+menuRows-1)..' / '..count,32+34*menuRows,28,false,false,'down')
  end
 else pop:Hide();panel.dismiss:Hide();panel.drawerDismiss:Hide() end
 for _,buttons in ipairs({pop.rows,panel.bestButtons,{panel.menuPin,panel.prices,pop.prev,pop.next}}) do
  for _,btn in ipairs(buttons) do if not used[btn] then btn:Hide() end end
 end
end
local function openMenu(p,t,owner)
 local b,panel=t.book,p.recipePanel
 local entries,index={},1
 if owner=='actions' then
  entries={{button=panel.prices,action='prices',hint='Update prices for this profession.'},
   {button=panel.menuPin,action='pin',hint='Keep favourite recipes together under Pinned.'},
   {label=p.db.recipeDetails and 'Hide breakdown' or 'Show breakdown',action='details',
    hint='Show or hide the sell price, auction fee and margin below Ingredients.'},
   {label='Replay tips',action='tips',hint='Show the short tips for Recipes, Top 10, Shopping List and orders again.'}}
 elseif owner=='ranking' then
  local selected=rankMode(b)
  for _,key in ipairs({'roi','net','margin','sales','mine'}) do
   -- Best sellers already falls back to personal sales without a matching report.
   if key~='mine' or selected=='mine' or b.seller and b.seller.estimated then
    local mode=rankings[key]
    entries[#entries+1]={action='rank'..key,mode=key,label=mode.label,hint=mode.hint,active=key==selected}
    if key==selected then index=#entries end
   end
  end
 else
  local category=owner=='category'
  local list=category and b.tabs or b.groups
  index=category and b.tab or b.group
  for i,item in ipairs(list) do
   entries[i]={label=category and item.label or item.name,count=category and #item.items,
    action=(category and 'tab' or 'group')..i,active=i==index,source=item}
  end
 end
 b.dropdown={owner=owner,entries=entries,index=index,items=b.items,field=p.searchField}
 p.topKey='recipeMenu';p.repeatAction=nil;p:HideRecipeInfo();p:DrawTools()
end
function P:RecipeMenuAction(t,action,i)
 local b=t.book
 local m=b.dropdown
 if not m or self.topKey~='recipeMenu' or self.tool~=t or not self.open or b.edit or b.miss and m.owner~='profession'
  or self.tvActionFailed or self.auctionPaused or self.voiceCapture or self.order or InCombatLockdown()
  or not self:SearchFieldReady() or self:StudioModal() or m.field~=self.searchField then return end
 local choice=m.entries[i or m.index]
 if not choice or b.items~=m.items or choice.source and choice.source~=(m.owner=='category' and b.tabs or b.groups)[i or m.index] then
  self.topKey=nil;b.dropdown=nil;self:DrawTools();return
 end
 if action=='up' or action=='down' or action=='left' or action=='right' then
  m.index=(m.index-1+((action=='up' or action=='left') and -1 or 1))%#m.entries+1
  self:DrawTools();return
 end
 if action=='close' then
  self.topKey=m.owner;if b.miss then self.topKey=nil end
  b.dropdown=nil;self.repeatAction=nil;self:DrawTools();return
 end
 local shortcut=action=='space' and m.owner=='ranking'
 if action~='select' and not shortcut then return end
 b.dropdown=nil;self.topKey=nil;self.repeatAction=nil
 if choice.mode then
  if shortcut then self:BookAction(t,'topTen')
  elseif not choice.active then self:BookAction(t,'ranking',choice.mode) end
  if not shortcut and self.tool==t and self:PadHints() then self.topKey='ranking' end
 elseif not choice.active or b.ranked and m.owner=='category' then
  self:BookAction(t,choice.action)
 end
 if self.tool==t and self.open then self:DrawTools() end
end

local function createPanel(p)
 local panel=p.NewFrame('Frame',nil,p.frame)
 panel:SetScript('OnHide',function() panel.visibleSales=nil;p:HideRecipeInfo() end)
 -- Redraw an idle, visible book only when a time window actually rolls over.
 -- Reuse the current selection and prices. Never trigger a scan from this timer.
 panel:SetScript('OnUpdate',function(frame,dt)
  local old=frame.visibleSales
  if not old or not dt then return end
  frame.ageElapsed=(frame.ageElapsed or 0)+dt
  if frame.ageElapsed<.5 then return end
  frame.ageElapsed=0
  local t,f=p.tool,p.searchField
  local b=t and t.book
  if not p.open or not b or not f or not f.market or not f.rank or p.order or b.showTop
   or b.edit or b.miss or b.activeProfession~=old.group.name or b.groups[b.group]~=old.group
   or p.auctionPaused or InCombatLockdown() then return end
  local now=read(time)
  local expired=frame.signalUntil and GetTime()>=frame.signalUntil
  if not validAmount(now) or (not expired and now>=old.at and now<old.boundary and b.seller and old.source==p.marketReport) then return end
  frame.visibleSales=nil
  b.seller=nil
  p:DrawBook(t)
 end)
 panel:SetPoint('TOPLEFT',20,-163);panel:SetSize(740,278)
 local function button(x,y,w,action)
  local b=p.NewFrame('Button',nil,panel)
  b.action=action
  -- Tabs become quantity and confirmation controls in the editor.
  -- A redraw may replace an action between mouse down and release.
  b:SetScript('OnMouseDown',function(btn,key) p:BeginListPress(btn,key) end)
  b:SetScript('OnLeave',p.CancelListPress)
  b:SetScript('OnHide',p.CancelListPress)
  b:SetPoint('TOPLEFT',x,y);b:SetSize(w,40)
  b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
  b.text=toolText(b,4,0,w-8,40,16,'CENTER')
  if b.text.SetWordWrap then b.text:SetWordWrap(false) end
  if p.MenuRow then p:MenuRow(b) end
  b:SetScript('OnClick',function(btn,mouse)
   if not p:EndListPress(btn,mouse) then return end
   if p.tool and p.tool.book and btn:IsShown() and not InCombatLockdown() and not p.order and not p.voiceCapture then
    p:NoteInput(false)
    if p.topKey then p.topKey=nil;p:DrawTools() end
    p:Act(btn.action=='ranking' and mouse=='RightButton' and 'topTen' or btn.action)
   end
  end)
  return b
 end
 panel.prof=button(6,102,240,'delete')
 panel.next=toolText(panel,253,-102,309,40,16,'CENTER')
 panel.next:SetTextColor(.9,.86,.74)
 panel.editRecipe=singleLine(toolText(panel,12,-102,345,40,19,'LEFT'))
 panel.editRecipe:SetTextColor(1,.89,.62)
 panel.editCount=toolText(panel,365,-102,150,40,21,'CENTER')
 panel.editCount:SetTextColor(1,.84,.4)
 panel.plan=button(462,102,96,'plan')
 panel.plan.saved=panel.plan:CreateTexture(nil,'OVERLAY')
 panel.plan.saved:SetPoint('BOTTOM',0,2);panel.plan.saved:SetSize(78,3)
 panel.plan.saved:SetColorTexture(.36,.94,.84,1)
 panel.shopping=button(253,102,202,'shopping')
 createToolbar(p,panel)
 panel.filter=button(278,105,456,'recipeSearch')
 panel.clearFilter=button(644,105,90,'clearFilter')
 -- This is PadChat's own input. No hooks or writes to Blizzard's search.
 local box=p.NewFrame('EditBox',nil,panel.filter)
 panel.recipeInput=box
 box:SetAutoFocus(false);box:SetMaxLetters(80);box:EnableMouse(true)
 box:SetFont('Fonts\\FRIZQT__.TTF',17,'OUTLINE')
 box:SetPoint('TOPLEFT',38,-2);box:SetSize(406,30)
 local inset=panel.filter:CreateTexture(nil,'OVERLAY')
 inset:SetPoint('TOPLEFT',5,-5);inset:SetPoint('BOTTOMRIGHT',-5,5);inset:SetColorTexture(.035,.055,.09,.97)
 local lens=box:CreateTexture(nil,'ARTWORK')
 lens:SetPoint('LEFT',-26,0);lens:SetSize(20,20)
 if lens.SetAtlas then lens:SetAtlas('common-search-magnifyingglass') end
 panel.prompt=toolText(box,0,0,130,30,16,'LEFT')
 panel.hold=singleLine(toolText(box,0,0,294,30,15,'RIGHT'))
 panel.hold:ClearAllPoints();panel.hold:SetPoint('RIGHT',-4,0)
 panel.hold:SetTextColor(.82,.87,.95)
 panel.prompt:SetText('Filter recipes...');panel.prompt:SetTextColor(.8,.85,.94)
 box:SetTextColor(1,.97,.87)
 box:SetScript('OnTextChanged',function(input,user)
  if user and GetCurrentKeyBoardFocus()==input and p:RecipeInputActive() then
   p:TypeRecipeFilter(input:GetText())
  end
 end)
 box:SetScript('OnEditFocusGained',function(input)
  if not p:RecipeInputActive() or not p:SearchFieldReady() or p:StudioModal() then input:ClearFocus();return end
  p:NoteInput(false)
  p.topKey=nil;p.repeatAction=nil;p:DrawTools()
 end)
 box:SetScript('OnEditFocusLost',function()
  if p:RecipeInputActive() and not InCombatLockdown() then p:DrawTools() end
 end)
 box:SetScript('OnEnterPressed',function(input) input:ClearFocus() end)
 box:SetScript('OnEscapePressed',function(input)
  if p:RecipeInputActive() then p:TypeRecipeFilter('') end
  input:ClearFocus()
 end)
 panel.noMatch=toolText(panel,5,68+p.recipeStripHeight,730,42,18,'CENTER')
 panel.noMatch:SetText('No matching recipes. Try a shorter name or choose Clear.')
 panel.noMatch:SetTextColor(1,.85,.52)
 panel.pin=button(565,102,169,'pin')
 -- One action beside the selected recipe. Leave the other rows full width.
 local productWidth=70
 panel.product=button(0,-38,productWidth,'product')
 panel.product:SetSize(productWidth,44);panel.product.text:SetSize(productWidth-8,44)
 panel.product.text:SetFont('Fonts\\FRIZQT__.TTF',15,'OUTLINE')
 panel.product.inset=productWidth+6
 panel.product:SetScript('OnClick',function(btn,key)
  if not p:EndListPress(btn,key) then return end
  local t=p.tool
  if not t or not t.book or t.book.edit or not btn:IsShown() or InCombatLockdown()
   or not p.searchField or not p.searchField.market or not p:SearchFieldReady() or p:StudioModal() then return end
  local row=current(t.book)
  if not row or not positive(row.output) or row~=btn.recipe or row.output~=btn.output then return end
  p.topKey=nil;t.book.right=false
  p:Act('product')
  if p.tool==t then p:DrawTools() end
 end)
 panel.prev=button(6,55,63,'shift');panel.forward=button(671,55,63,'symbols')
 panel.tabs={}
 for i=1,4 do panel.tabs[i]=button(75+149*(i-1),55,143) end
 panel.left=singleLine(toolText(panel,5,0,349,35,17,'LEFT'))
 panel.columnHeadings={}
 for i=1,2 do
  local band=panel:CreateTexture(nil,'BACKGROUND')
  local bar=panel:CreateTexture(nil,'ARTWORK')
  panel.columnHeadings[i]={band=band,bar=bar}
 end
 panel.left:SetTextColor(1,.82,.32)
 panel.right=singleLine(toolText(panel,372,0,222,35,17,'LEFT'))
 panel.amount=toolText(panel,596,0,134,35,15,'RIGHT')
 panel.amount:SetTextColor(.89,.85,.74)
 panel.amount:SetText('Have / Need')
 panel.right:SetTextColor(1,.82,.32)
 panel.priced=singleLine(toolText(panel,165,13+p.recipeStripHeight,210,24,15,'RIGHT'))
 panel.priced:SetTextColor(.8,.85,.93)
 local totals=p.NewFrame('Frame',nil,panel)
 panel.totals=totals
 local toggle=flatButton(p,totals,'details');totals.toggle=toggle
 toggle:SetPoint('TOPLEFT',109,-4);toggle:SetSize(76,23)
 toggle.text:ClearAllPoints();toggle.text:SetPoint('CENTER');toggle.text:SetSize(74,23);toggle.text:SetJustifyH('CENTER')
 toggle:SetScript('OnClick',function(btn,key)
  if p:EndListPress(btn,key) and totals:IsShown() and p.tool and p.tool.book then
   p:BookAction(p.tool,'details')
  end
 end)
 totals:SetSize(344,112)
 local ledger=totals:CreateTexture(nil,'BACKGROUND')
 ledger:SetAllPoints();ledger:SetColorTexture(.035,.05,.08,.96)
 totals.outcome=totals:CreateTexture(nil,'ARTWORK')
 totals.outcome:SetPoint('BOTTOMLEFT',0,0);totals.outcome:SetSize(4,25)
 totals.profitBand=totals:CreateTexture(nil,'BORDER')
 totals.profitBand:SetPoint('BOTTOMLEFT',0,0);totals.profitBand:SetSize(344,25)
 local rule=totals:CreateTexture(nil,'ARTWORK')
 rule:SetPoint('TOPLEFT',6,0);rule:SetSize(332,1);rule:SetColorTexture(.67,.48,.24,.8)
 totals.lines={}
 for i=1,4 do
  local label=singleLine(toolText(totals,10,0,158,21,16,'LEFT'))
  local value=singleLine(toolText(totals,171,0,163,21,16,'RIGHT'))
  label:SetTextColor(.8,.85,.93);value:SetTextColor(1,.96,.86)
  totals.lines[i]={label,value}
 end
 totals.margin=singleLine(toolText(totals,110,0,108,21,15,'CENTER'))
 panel.track=panel:CreateTexture(nil,'ARTWORK')
 panel.thumb=panel:CreateTexture(nil,'OVERLAY')
 panel.track:SetColorTexture(.06,.08,.12,1);panel.thumb:SetColorTexture(.95,.72,.3,1)
 panel.rows={};panel.parts={};panel.cells={}
 for i=1,18 do
  local right=i>10
  local column=right and panel.parts or panel.rows
  local b=p.NewFrame('Button',nil,panel)
  b.slot=#column;b.part=right;column[#column+1]=b
  -- Quiet backgrounds on reading rows keep the gold focus ring distinct.
  b.surface=b:CreateTexture(nil,'ARTWORK',nil,5)
  b.surface:SetPoint('TOPLEFT',2,-2);b.surface:SetPoint('BOTTOMRIGHT',-2,2)
  b.surface:Hide()
  if right then
   b.stockTrack=b:CreateTexture(nil,'OVERLAY')
   b.stockTrack:SetPoint('TOPLEFT',51,-40);b.stockTrack:SetSize(281,3)
   b.stockTrack:SetColorTexture(.23,.29,.36,1)
   b.stockFill=b:CreateTexture(nil,'OVERLAY',nil,1)
   b.stockFill:SetPoint('TOPLEFT',51,-40)
   b.stockTrack:Hide();b.stockFill:Hide()
  end
  b:SetPoint('TOPLEFT',right and 368 or 0,-38-48*b.slot)
  b:SetSize(right and 372 or 356,44)
  b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
  b.text=toolText(b,51,right and 1 or 0,right and 214 or 297,right and 23 or 44,17,'LEFT')
  if not right then
   b.margin=singleLine(toolText(b,51,22,297,20,15,'LEFT'))
   b.percent=singleLine(toolText(b,51,22,297,20,15,'RIGHT'))
   singleLine(b.text)
  end
  if right then
   if b.text.SetWordWrap then b.text:SetWordWrap(false) end
   b.status=singleLine(toolText(b,51,22,214,20,15,'LEFT'))
   b.stock=singleLine(toolText(b,268,22,94,20,15,'RIGHT'))
  end
  if p.MenuRow then p:MenuRow(b) end
  if not right then
   -- The row owns the entire hover area, including the artwork. A
   -- stationary pointer under a redrawn row must not steal pad focus.
   b.hoverMark=b:CreateTexture(nil,'OVERLAY')
   b.hoverMark:SetPoint('TOPLEFT',3,-5);b.hoverMark:SetPoint('BOTTOMLEFT',3,5)
   b.hoverMark:SetWidth(4);b.hoverMark:SetColorTexture(.36,.94,.84,1);b.hoverMark:Hide()
   b:SetScript('OnEnter',function(row,motion)
    if motion==true then p:NoteInput(false) end
    p.recipeHover=row
    if not p:PadHints() then p:RefreshRecipeInfo() end
   end)
   local function leave(row)
    p.CancelListPress(row)
    if p.recipeHover~=row then return end
    p.recipeHover=nil
    if not p:PadHints() then p:RefreshRecipeInfo() end
   end
   b:SetScript('OnLeave',leave);b:SetScript('OnHide',leave)
  else
   b:SetScript('OnLeave',p.CancelListPress);b:SetScript('OnHide',p.CancelListPress)
  end
  b:SetScript('OnMouseDown',function(btn,key) p:BeginListPress(btn,key) end)
  b:SetScript('OnClick',function(btn,key)
   if not p:EndListPress(btn,key) then return end
   local t=p.tool
   if not t or not t.book or t.book.edit or not btn.pos or not p:SearchFieldReady() or p:StudioModal() then return end
   p:NoteInput(false)
   p.topKey=nil
   if right then
    t.book.right=true;t.index=btn.pos;p:Act('select')
   else
    t.book.row=btn.pos;t.book.right=true;p:LoadBookSelection(t)
   end
  end)
  if b.EnableMouseWheel then
   local function scroll(_,delta)
    local t=p.tool
    if not t or not t.book or t.book.edit then return end
    p:NoteInput(false)
    t.book.right=right;p.topKey=nil
    p:Act(delta>0 and 'channel' or 'suggest')
   end
   b:EnableMouseWheel(true);b:SetScript('OnMouseWheel',scroll)
   if i==1 then panel.product:EnableMouseWheel(true);panel.product:SetScript('OnMouseWheel',scroll) end
  end
  panel.cells[i]=b
 end
 return panel
end
-- The first column counts complete crafts in carried bags. The other
-- columns describe this batch and the last complete personal bank scan.
local function batchSummary(p,panel,book,qty,ready,missing,bank,mail,unknown,recheck,pending,due)
 local s=panel.batch
 if not s then
  s=p.NewFrame('Frame',nil,panel);panel.batch=s
  s:EnableMouse(false);s:SetPoint('TOPLEFT',2,-17);s:SetSize(732,50)
  local function block(x,y,w,h,r,g,b)
   local t=s:CreateTexture(nil,'BACKGROUND')
   t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h);t:SetColorTexture(r,g,b,1)
   return t
  end
  block(0,0,732,50,.036,.056,.086)
  block(0,0,732,1,.64,.48,.25)
  block(0,49,732,1,.42,.34,.22)
  block(215,6,1,38,.3,.35,.42);block(469,6,1,38,.3,.35,.42)
  s.rim=block(477,8,4,34,.8,.68,.33)
  s.rail=block(14,36,186,6,.16,.22,.30)
  s.bar=s:CreateTexture(nil,'ARTWORK')
  s.bar:SetPoint('TOPLEFT',14,-36);s.bar:SetColorTexture(.26,.91,.73,1);s.bar:Hide()
  local function line(x,y,w,h,size,side)
   return singleLine(toolText(s,x,y,w,h,size,side or 'LEFT'))
  end
  s.bags=line(13,6,95,25,15);s.bags:SetText('Can craft');s.bags:SetTextColor(.84,.9,.99)
  s.ready=line(105,5,96,26,19,'RIGHT');s.ready:SetTextColor(.51,1,.8)
  s.action=line(232,3,225,23,17)
  s.detail=line(232,25,225,21,14);s.detail:SetTextColor(.86,.9,.97)
  s.bank=line(493,3,230,23,17)
  s.sync=line(493,25,230,21,14);s.sync:SetTextColor(.86,.9,.97)
 end
 if book.miss then s:Hide();return end
 local clear=book.edit==0
 local known=not unknown and ready and not clear
 s.ready:SetText(clear and '0' or (known and ready or '?')..' / '..qty)
 if clipped(s.ready,96) then s.ready:SetText((known and ready or '?')..'/'..qty) end
 if known and ready>0 and qty>0 then
  s.bar:SetSize(math.max(1,math.floor(186*ready/qty)),6);s.bar:Show()
 else s.bar:Hide() end
 local action,note
 if clear then action='Remove plan';note='Quantity set to zero'
 elseif pending then action='Check your order';note='Confirm delivery before buying'
 elseif unknown then action='Check ingredients';note='Quantities unavailable'
 elseif recheck then action='Check bank stock';note='Choose the quantity yourself'
 elseif missing>0 then
  action='Buy '..missing..(missing==1 and ' ingredient' or ' ingredients')
 elseif bank>0 or mail>due then action='Collect materials'
 elseif due>0 then action='Waiting for delivery'
 else action='Ready to craft';note='All ingredients in bags' end
 if not note then
  if due>0 then note=(bank>0 and 'Bank '..bank..'   ' or '')..p:MailBreakdown(mail,due)
  elseif bank>0 and mail>0 then note='Bank  '..bank..'    /    Mail  '..mail
  elseif bank>0 then note='Collect '..bank..' from bank'
  elseif mail>0 then note='Check mail for '..mail
  else note='Select a material for prices' end
 end
 fit(s.action,action,225);fit(s.detail,note,225)
 if action=='Ready to craft' then s.action:SetTextColor(.51,1,.74)
 elseif recheck or unknown or clear then s.action:SetTextColor(1,.66,.45)
 else s.action:SetTextColor(1,.84,.48) end
 local state,title,stamp=p:BankSyncInfo(book.state.bank)
 local c=state=='synced' and {.50,1,.71} or state=='partial' and {1,.61,.45} or {1,.82,.43}
 s.rim:SetColorTexture(c[1],c[2],c[3],1);s.bank:SetTextColor(c[1],c[2],c[3])
 s.bank:SetText(state=='partial' and 'Bank scan incomplete' or title)
 fit(s.sync,stamp,230);s:Show()
end
-- Keep both estimates beside the quantity controls on every plan page.
local function drawPlanCosts(p,t,panel,market,leftWidth)
 local f=panel.planCosts
 if not f then
  f=p.NewFrame('Frame',nil,panel);panel.planCosts=f;f:EnableMouse(false)
  local bg=f:CreateTexture(nil,'BACKGROUND')
  bg:SetAllPoints();bg:SetColorTexture(.035,.062,.096,.99)
  f.fullLabel=singleLine(toolText(f,10,0,158,24,16,'LEFT'))
  f.fullLabel:SetText('Ingredient total');f.fullLabel:SetTextColor(1,.85,.5)
  f.full=singleLine(toolText(f,170,0,172,24,16,'RIGHT'))
  f.buyLabel=singleLine(toolText(f,390,0,132,24,16,'LEFT'))
  f.buyLabel:SetText('Still to buy');f.buyLabel:SetTextColor(.53,1,.74)
  f.buy=singleLine(toolText(f,530,0,194,24,16,'RIGHT'))
 end
 f:ClearAllPoints();f:SetPoint('TOPLEFT',0,market and 16 or 20)
 local height=market and 30 or 24
 f:SetSize(734,height)
 columnRule(f,'divider',leftWidth+6,3,height-6)
 local function place(line,x,width)
  line:ClearAllPoints();line:SetPoint('TOPLEFT',x,0);line:SetSize(width,height)
 end
 place(f.fullLabel,10,158);place(f.full,170,leftWidth-180)
 place(f.buyLabel,leftWidth+20,127);place(f.buy,leftWidth+148,576-leftWidth)
 local full,buy,age=p:PlanCosts(t)
 local function show(line,value,width)
  if type(value)=='number' then
   line:SetTextColor(1,.98,.88);fitMoney(line,coins(value,' '),width,16)
  else
   line:SetTextColor(1,.75,.42);fit(line,value,width)
  end
 end
 show(f.full,full,leftWidth-180);show(f.buy,buy,576-leftWidth)
 f:Show()
 return age
end
-- Anchor both states at the bottom so the ingredients never move on toggle.
local function drawTotals(panel,book,info)
 local totals=panel.totals
 local full=P.db.recipeDetails==true
 local step,h=21,full and 92 or 52
 local toggle=totals.toggle
 toggle.text:SetText(full and 'Less -' or 'Details +')
 P:MarketFace(toggle,76,false,full)
 toggle:Show()
 totals:ClearAllPoints();totals:SetPoint('TOPLEFT',394,h-34-48*(book.lines or 5)-P.recipeStripHeight);totals:SetSize(344,h)
 local negative=info.net<0
 if negative then
  totals.profitBand:SetColorTexture(.31,.07,.055,.97);totals.outcome:SetColorTexture(1,.49,.38,1)
 else
  totals.profitBand:SetColorTexture(.025,.20,.15,.98);totals.outcome:SetColorTexture(.36,.97,.68,1)
 end
 local quantity=book.ranked and 1 or planned(book.state,current(book).id) or 1
 local netLabel=negative and 'Net loss' or 'Net profit'
 if quantity>1 then netLabel=(negative and 'Loss for ' or 'Profit for ')..quantity end
 if info.cash then netLabel=negative and 'Cash loss' or 'Cash profit' end
 local labels={info.cash and 'Cash cost' or 'Material cost',info.units==1 and 'AH sell price' or 'Sell '..info.units,book.assumed and 'Fee (5% assumed)' or 'Auction fee ('..info.rate..'%)',
   netLabel}
 totals.margin:Hide()
 local values={info.cost,info.sales,info.cut,math.abs(info.net)}
 for i,pair in ipairs(totals.lines) do
  local label,value=pair[1],pair[2]
  local visible=full or i==1 or i==4
  if visible then label:Show();value:Show() else label:Hide();value:Hide() end
  local y=-6-(not full and i==4 and 1 or i-1)*step
  label:ClearAllPoints();label:SetPoint('TOPLEFT',10,y)
  value:ClearAllPoints();value:SetPoint('TOPLEFT',171,y)
  label:SetText(labels[i])
  local sign=i==4 and (negative and '-' or '+') or ''
  fitMoney(value,sign..coins(values[i],' '),162,16)
  if i==1 then
   if clipped(label,96) then label:SetText(info.cash and 'Cash cost' or 'Cost') end
   if clipped(value,144) then toggle:Hide() end
  end
  if clipped(label,157) then
   label:SetText(({ 'Cost','Sell '..info.units,book.assumed and 'Fee (est. 5%)' or 'Fee '..info.rate..'%',negative and 'Loss' or 'Profit' })[i])
  end
  if visible and (clipped(value,162) or clipped(label,157)) then return false end
  if i==4 then
   local margin=totals.margin
   margin:ClearAllPoints();margin:SetPoint('TOPLEFT',100,y)
   margin:SetText(marginLabel(info.margin)..' margin')
   if clipped(margin,108) then margin:SetText(marginLabel(info.margin)) end
   if full and not clipped(margin,108) and not clipped(value,123) and not clipped(label,88) then margin:Show() end
   for _,line in ipairs({label,value,margin}) do
    if negative then line:SetTextColor(1,.58,.48) else line:SetTextColor(.55,.98,.68) end
   end
  end
 end
 totals:Show()
 return true
end
function P:DrawBook(t)
 local book=t.book
 local r,g=current(book)
 local market=self.searchField.market
 if market then
  local field=self.searchField
  if book.activeProfession~=g.name then
   if self.priceScan and self.priceScan.profession~=g.name then self:StopRecipePrices() end
   if self.rankScan and self.rankScan.profession~=g.name then
    self.rankScan.running=false;self.rankScan=nil
   end
   book.activeProfession=g.name;book.checkNote=nil
   -- Pending work belongs to this visit. Saved prices are restored separately.
   if not self.recipeVisit or self.recipeVisit.visit~=self.auctionVisit or self.recipeVisit.house~=field.house then
    self.recipeVisit={visit=self.auctionVisit,house=field.house,quick={},completed={}}
   end
   field.quickByProfession=self.recipeVisit.quick
   field.quick=field.quickByProfession[g.name]
   if not field.rank or field.rank.profession~=g.name then self:StartRecipeRank(t) end
  end
  book.quick=field.quick
  if book.sectionItems~=book.items then
   book.sectionItems=book.items
   book.quickDue=not book.ranked and GetTime()+.35 or nil
  end
 end
 if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
 for _,b in ipairs(self.toolButtons or {}) do b:Hide() end
 self.recipePanel=self.recipePanel or createPanel(self)
 local panel=self.recipePanel
 local lines=book.lines or 5
 local parts=partCount(book,market)
 local offset=market and self.recipeStripHeight or 0
 panel:ClearAllPoints();panel:SetPoint('TOPLEFT',20,-163+(market and self.recipeHeaderSaving or 0))
 panel:SetSize(740,38+48*lines+offset)
 panel.track:Hide();panel.thumb:Hide()
 panel:Show()
 local mode=self:ControllerBindingMode()
 local ps=mode=='sony'
 local pad=self:PadHints()
 local function paint(btn,text,on,accent)
  self:PaintKey(btn,on or (self.topKey and self.topKey==btn.action),accent);btn.text:SetText(text);btn:Show()
 end
 self.channel:SetText(book.edit and 'Plan recipe' or self.searchField.market and 'Auction House  /  Recipes' or 'Auction House  /  Materials')
 self.preview:SetText('')
 book.marketRank=self.searchField.rank
 local many=#book.groups>1
 local function glyph(key,sony,xbox) return self:PadGlyph(key,ps and sony or xbox) end
 if not market then paint(panel.prof,short(g.name,20)..(many and '   >' or ''),false,true) end
 local other=book.groups[book.group%#book.groups+1]
 local missing,unknown,bank,mail,ready,recheck,pending,due=0,false,0,0,nil,false,false,0
 for _,item in ipairs(t.items) do
  if item.ordered and not item.ordered.confirmed then pending=true end
  if positive(item.collect) then bank=bank+item.collect end
  if positive(item.mail) and positive(item.qty) and validAmount(item.bags) then
   local arrived,waiting=self:AllocateMail(item.mail,item.due,math.max(0,item.qty-item.bags))
   mail=mail+arrived+waiting;due=due+waiting
  end
  if validAmount(item.bags) and positive(item.qty) then
   local n=math.max(1,book.edit or planned(book.state,r.id) or 1)
   ready=math.min(ready or n,math.floor(item.bags*n/item.qty))
  end
  if item.alternative or not item.missing or r.incomplete then unknown=true
  elseif item.checkBank then recheck=true
  elseif item.missing>0 then missing=missing+1 end
 end
 local summary=unknown and 'Check quantities' or recheck and 'Check bank' or missing>0 and
  ((#t.items-missing)..' of '..#t.items..' stocked') or bank>0 and 'Collect from bank' or mail>due and 'Check mailbox' or due>0 and 'In transit' or 'All materials in bags'
 panel.next:ClearAllPoints();panel.next:SetPoint('TOPLEFT',book.edit and 525 or 253,102)
 panel.next:SetSize(204,40)
 panel.editRecipe:Hide();panel.editCount:Hide()
 local savedCrafts=planned(book.state,r.id)
 local batch=type(book.state.bankQueue)=='table' and book.state.bankQueue[r.id]
 local eligible=recipeBookModule.fixedParts(r)
 local queued=eligible and pickupReady(batch,read(time)) and batch.qty
 if market then batchSummary(self,panel,book,book.edit or savedCrafts or 1,ready,missing,bank,mail,unknown,recheck,pending,due)
 elseif panel.batch then panel.batch:Hide() end
 if savedCrafts then panel.plan.saved:Show() else panel.plan.saved:Hide() end
 if market or book.edit then panel.plan:Hide() else paint(panel.plan,savedCrafts and 'Edit plan' or 'Plan',false,true) end
 panel.next:SetText(summary)
 if missing>0 then panel.next:SetTextColor(1,.77,.42)
 elseif unknown then panel.next:SetTextColor(.87,.85,.76)
 else panel.next:SetTextColor(.65,1,.69) end
 local pinned=book.state.pins[r.id]
 if not market then paint(panel.pin,(pad and glyph('PAD4','Triangle','Y')..'  ' or '')..(pinned and 'Unpin' or 'Pin'),false,pinned) end
 local header=market and not book.edit
 local sideOpen=market and self.frame.pcRankOpen
 local drawer=panel.drawer
 local floating=sideOpen and self:WindowPosition('recipeTopTen')
 if sideOpen then
  drawer:SetSize(self.topTenWidth,self.panelHeight)
  self:PositionTopTen(drawer);self:TrimTopTen(drawer)
  if floating and header and not book.miss then drawer.dock:Show() else drawer.dock:Hide() end
  if header and not book.miss then
   local close=drawer.close
   local focus=self.topKey=='topToggle'
   local width=floating and 30 or 78
   close:SetSize(width,28)
   close.text:ClearAllPoints()
   close.text:SetPoint('CENTER',floating and 0 or -10,0);close.text:SetSize(floating and 28 or 50,28)
   close.text:SetText(floating and '×' or 'Hide')
   self:MarketFace(close,width,focus,false)
   if not floating then chevron(close,(self.frame.pcBookLeft or 0)>0 and 'right' or 'left') end
   if close.arms then for _,line in ipairs(close.arms) do if floating then line:Hide() else line:Show() end end end
   if close.arrow then if floating then close.arrow:Hide() else close.arrow:Show() end end
   close:Show()
  else drawer.close:Hide() end
  drawer:Show()
 else drawer:Hide() end
 self:ArrangeNotices()
 panel.hasRanking=header and not book.miss and (sideOpen or book.ranked or not self.frame.pcRankFits)
 if not panel.hasRanking and (self.topKey=='ranking' or self.topKey=='recipeMenu' and book.dropdown and book.dropdown.owner=='ranking') then self.topKey=nil end
 local hasBest=header and not book.miss and not book.ranked and (g.items[1].skill==171 or g.name=='Alchemy'
  or g.items[1].skill==185 or g.name=='Cooking')
 if not hasBest and (self.topKey=='best' or self.topKey=='bestMenu') then self.topKey=nil end
 if not header or book.miss and not (book.dropdown and book.dropdown.owner=='profession') then
  if self.topKey=='recipeMenu' then self.topKey=nil end
 elseif self.topKey=='recipeMenu' and (not book.dropdown or book.dropdown.items~=book.items or book.dropdown.field~=self.searchField) then
  self.topKey=nil
 end
 if self.topKey~='recipeMenu' then book.dropdown=nil end
 if self.topKey~='bestMenu' then book.bestMenu=nil end
 local menu=book.bestMenu
 local dropdown=book.dropdown
 local function topSlot(btn,x,w,y,h)
  y=y or 99;h=h or 34
  btn:ClearAllPoints();btn:SetPoint('TOPLEFT',x,y)
  btn:SetSize(w,h);btn.text:SetSize(w-8,h)
  if btn.SetHitRectInsets then
   local extra=market and 2 or h==28 and 6 or 3
   btn:SetHitRectInsets(0,0,-extra,-extra)
  end
 end
 local checkLabel=book.quick and (book.quick.resume or book.checkNote) and 'Resume' or book.checkNote and 'Check again' or book.marketRank and book.marketRank.complete and not book.marketRank.section and 'Refresh all' or 'Check all'
 panel.noMatch:Hide();panel.totals:Hide();panel.priced:Hide()
 if panel.planCosts then panel.planCosts:Hide() end
 if not header then
  panel.profession:Hide();panel.filter:Hide();panel.clearFilter:Hide()
 end
 if not header or book.miss then
  for _,btn in ipairs(panel.bar) do btn:Hide() end
  for _,line in ipairs(panel.rules) do line:Hide() end
 end
 if header then
  panel.next:SetText('');panel.prof:Hide();panel.plan:Hide();panel.pin:Hide()
  local function slot(btn,x,w,y,label,active,arrow)
   local open=dropdown and dropdown.owner==btn.action or menu and btn==panel.best
   btn:ClearAllPoints();btn:SetPoint('TOPLEFT',x,y);btn.barX=x;btn.barY=y
   flatLabel(btn,label,w,34,self.topKey==btn.action or open,active,open and 'up' or arrow)
  end
  local square=glyph('PAD3','Square','X')
  local prefix=many and pad and (square..'  ') or ''
  slot(panel.profession,2,195,70,prefix..g.name,true,'down')
  topSlot(panel.shopping,592,142,70,34)
  local keyboard=glyph('PAD1','Cross','A')..'  Type'
  local v=self.db.voiceOptions
  local speak=v and v.enabled and v.pad~='NONE'
  panel.hold:SetText(keyboard..(speak and '   Hold  '..square..'  Dictate' or ''))
  if not pad then panel.hold:SetText('Click to type') end
  local query=book.miss or book.filter and book.filter.query or ''
  local box=panel.recipeInput
  local typing=GetCurrentKeyBoardFocus()==box
  local edge=book.miss and 734 or 584
  local w=edge-205-(query~='' and 82 or 0)
  topSlot(panel.filter,205,w,70,34)
  topSlot(panel.clearFilter,edge-74,74,70,34)
  panel.hold:SetSize(w-182,30)
  if pad and speak and clipped(panel.hold,w-182) then panel.hold:SetText('Hold  '..square..'  Dictate') end
  if clipped(panel.hold,w-182) then panel.hold:SetText(pad and keyboard or '') end
  box:SetSize(w-50,30)
  paint(panel.filter,'',typing,false)
  if box:GetText()~=query then box:SetText(query) end
  if query=='' and not typing then panel.prompt:Show();panel.hold:Show()
  else panel.prompt:Hide();panel.hold:Hide() end
  if query~='' then paint(panel.clearFilter,'Clear',false,false) else panel.clearFilter:Hide() end
  if not book.miss then
   local tab=book.tabs[book.tab]
   local name=book.ranked and 'Top 10' or tab.label..'   '..#tab.items
   local scan=book.prices
   local checking=scan and not scan.section
   panel.prices.caption=checking and ('All  '..scan.checked..' / '..#scan.recipes) or checkLabel
   panel.prices.text:SetText(panel.prices.caption)
   panel.menuPin.caption=pinned and 'Unpin recipe' or 'Pin recipe'
   local inline=panel.hasRanking and not sideOpen
   local bestX=inline and 143 or 199
   local qtyX=inline and (hasBest and 281 or 214) or (hasBest and 373 or 295)
   local actionsX=inline and 468 or 586
   local edgeX=inline and 572 or 735
   slot(panel.category,2,(hasBest and bestX or qtyX)-3,28,name,true,'down')
   if hasBest then slot(panel.best,bestX,qtyX-bestX-1,28,book.best and book.best.label or 'Best for me',book.best,'down')
   else panel.best:Hide() end
   local qty=panel.quantity
   local qtyWidth=actionsX-qtyX-1
   slot(qty,qtyX,qtyWidth,28,'Plan purchase',savedCrafts)
   if not qty.count then
    qty.count=toolText(qty,0,0,58,28,14,'RIGHT')
    qty.count:ClearAllPoints();qty.count:SetPoint('RIGHT',-10,0)
   end
   if savedCrafts then
    qty.count:SetText('× '..savedCrafts);qty.count:SetTextColor(1,.98,.9);qty.count:Show()
    local space=qtyWidth-(savedCrafts>=100 and 73 or 62)
    qty.text:SetSize(space,34);fit(qty.text,'Plan purchase',space)
   else qty.count:Hide() end
   slot(panel.actions,actionsX,edgeX-actionsX-1,28,checking and scan.checked..' / '..#scan.recipes or 'Actions',checking,'down')
   if sideOpen then panel.topToggle:Hide()
   else drawHandle(panel.topToggle,panel.shopping,book.ranked and not self.frame.pcRankFits,self.topKey=='topToggle') end
   local label=rankings[rankMode(book)].label
   if sideOpen then
    local btn=panel.ranking
    local open=dropdown and dropdown.owner=='ranking'
    btn:ClearAllPoints();btn:SetPoint('TOPLEFT',drawer,'TOPLEFT',16,-61)
    flatLabel(btn,label,246,34,self.topKey=='ranking' or open,false,open and 'up' or 'down')
   elseif inline then slot(panel.ranking,edgeX,734-edgeX,28,label,true,'down')
   else panel.ranking:Hide() end
   for i,x in ipairs({hasBest and bestX-1 or 0,qtyX-1,actionsX-1,inline and edgeX-1 or 0}) do
    local rule=panel.rules[i]
    if x>0 then rule:ClearAllPoints();rule:SetPoint('TOPLEFT',x,21);rule:Show() else rule:Hide() end
   end
  end
 else
  topSlot(panel.prof,6,195);topSlot(panel.plan,398,105);topSlot(panel.pin,511,85)
  topSlot(panel.shopping,604,130)
  if not book.edit then
   panel.next:ClearAllPoints();panel.next:SetPoint('TOPLEFT',210,102);panel.next:SetSize(180,40)
   fit(panel.next,summary,180);fit(panel.prof.text,panel.prof.text:GetText(),187)
   fit(panel.pin.text,pinned and 'Unpin' or 'Pin',77)
  end
 end
 if book.edit or book.miss then panel.shopping:Hide()
 else paint(panel.shopping,'Shopping List',false,next(book.state.plan)~=nil) end
 drawDropdown(self,panel,book,menu or dropdown)
 local n=#book.tabs
 local visibleTab=tonumber((self.topKey or ''):match('^tab(%d+)$')) or book.tab
 local start=math.max(1,math.min(visibleTab-1,n-3))
 -- In edit mode keep all four quantity controls together, with a
 -- visible break before Cancel and Save. Restore the tabs on return.
 local function place(btn,x,width)
  topSlot(btn,x,width,market and 48 or book.edit and 55 or 49,28)
 end
 place(panel.prev,6,book.edit and 86 or 63)
 place(panel.forward,book.edit and 288 or 671,book.edit and 86 or 63)
 local offsets={100,574,408,194}
 for i,btn in ipairs(panel.tabs) do
  place(btn,book.edit and offsets[i] or 75+149*(i-1),book.edit and ((i==2 or i==3) and 160 or 86) or 143)
 end
 if header then
  panel.prev:Hide();panel.forward:Hide()
  for _,btn in ipairs(panel.tabs) do btn:Hide() end
 elseif not book.edit then
  for j,btn in ipairs(panel.tabs) do
   local i=start+j-1
   local tab=book.tabs[i]
   if tab then
    btn.action='tab'..i
    paint(btn,tab.label,false,i==book.tab)
    fit(btn.text,tab.label,135,'  '..#tab.items)
   else btn:Hide() end
  end
  if n>1 then
   paint(panel.prev,not pad and '<' or ps and '< L2' or '< LT',false,not header)
   paint(panel.forward,not pad and '>' or ps and 'R2 >' or 'RT >',false,not header)
  else panel.prev:Hide();panel.forward:Hide() end
 else
  panel.pin:Hide();panel.prof:Hide()
  local y=market and 79 or 102
  panel.editRecipe:SetSize(345,market and 28 or 40);panel.editCount:SetSize(150,market and 28 or 40)
  panel.next:SetSize(204,market and 28 or 40)
  panel.editRecipe:ClearAllPoints();panel.editRecipe:SetPoint('TOPLEFT',12,y)
  panel.editCount:ClearAllPoints();panel.editCount:SetPoint('TOPLEFT',365,y)
  panel.next:ClearAllPoints();panel.next:SetPoint('TOPLEFT',525,y)
  fit(panel.editRecipe,r.name,345);panel.editRecipe:Show()
  panel.editCount:SetText(book.edit..(book.edit==1 and ' craft' or ' crafts'));panel.editCount:Show()
  if book.edit==0 then panel.next:SetText(market and 'Clear saved count?' or 'Remove from list?');panel.next:SetTextColor(1,.7,.42)
  elseif not eligible then
   panel.next:SetText('Manual pickup');panel.next:SetTextColor(1,.78,.45)
  elseif savedCrafts or queued then
   fit(panel.next,'Saved '..(savedCrafts or 0)..'   Queued '..(queued or 0),204)
   panel.next:SetTextColor(.64,.96,1)
  end
  paint(panel.prev,'-10',false,true);paint(panel.forward,'+10',false,true)
  for i,btn in ipairs(panel.tabs) do
   btn.action=({'left','select','close','right'})[i]
   paint(btn,({'-1',book.edit==0 and 'Remove' or 'Save plan','Cancel','+1'})[i],i==2,false)
  end
 end
 panel.amount:SetText('Have / Need')
 local leftWidth=market and 380 or 356
 -- Keep both column names fixed across filters, plans, ranked lists
 -- and category pages. Only the active underline changes sides.
 local headingWidth=(market or book.edit) and 155 or leftWidth-10
 local headTop=offset+(market and 13 or 4)
 local headHeight=market and 24 or 30
 columnRule(panel,'divider',leftWidth+6,headTop,offset+34+48*lines-headTop)
 for i,region in ipairs(panel.columnHeadings) do
  local active=i==(book.right and 2 or 1)
  local x=i==1 and 0 or leftWidth+12
  local width=i==1 and leftWidth or 722-leftWidth
  local band,bar=region.band,region.bar
  band:ClearAllPoints();band:SetPoint('TOPLEFT',x,-headTop);band:SetSize(width,headHeight)
  band:SetColorTexture(.15,.19,.25,active and .68 or .42)
  bar:ClearAllPoints();bar:SetPoint('TOPLEFT',x,-headTop-headHeight+1);bar:SetSize(width,1)
  bar:SetColorTexture(.96,.74,.34,active and 1 or .38)
  if book.miss then band:Hide();bar:Hide() else band:Show();bar:Show() end
 end
 local searching=market and not book.edit and not book.miss and positive(r.output)
 local find=panel.product
 if searching then
  find.recipe=r;find.output=r.output
  local slot=(book.row-1)%lines
  if find.slot~=slot or find.rowOffset~=offset then
   find.rowOffset=offset
   find.slot=slot;find:ClearAllPoints();find:SetPoint('TOPLEFT',0,-38-offset-48*slot)
  end
  paint(find,'Search\nAH',false,false)
 else
  find:Hide();find.recipe=nil;find.output=nil
  if self.topKey=='product' then self.topKey=nil end
 end
 local function heading(label,x,w)
  label:ClearAllPoints();label:SetPoint('TOPLEFT',x,-headTop)
  label:SetSize(w,headHeight)
 end
 heading(panel.left,5,headingWidth);heading(panel.right,leftWidth+16,578-leftWidth);heading(panel.amount,596,134)
 heading(panel.priced,165,leftWidth-170)
 if book.edit then
  local age=drawPlanCosts(self,t,panel,market,leftWidth)
  if book.edit>0 then
   fit(panel.priced,age and 'AH estimate   '..quoteAge(age)..' ago' or 'AH estimate',leftWidth-170)
   panel.priced:Show()
  end
 end
 local position=book.row..' / '..#book.items
 panel.left:SetText('Recipes   '..position)
 if clipped(panel.left,headingWidth) then panel.left:SetText('Recipes') end
 panel.left:SetTextColor(1,book.right and .86 or .83,book.right and .74 or .32)
 panel.right:SetTextColor(1,book.right and .83 or .86,book.right and .32 or .74)
 local overflow=#t.items>parts
 panel.right:SetText('Ingredients'..(overflow and '   '..t.index..' / '..#t.items or ''))
 if overflow and clipped(panel.right,578-leftWidth) then panel.right:SetText('Ingredients') end
 -- Keep neighbouring ingredients visible even on the last partial page.
 local first=math.max(1,math.min(book.firstPart or 1,#t.items-parts+1))
 first=math.max(t.index-parts+1,math.min(t.index,first))
 book.firstPart=first
 if overflow and not book.miss then
  local height=48*parts-4
  local thumb=math.max(12,math.floor(height*parts/#t.items))
  local offset=math.floor((height-thumb)*(first-1)/(#t.items-parts))
  for _,line in ipairs({panel.track,panel.thumb}) do
   line:ClearAllPoints();line:SetPoint('TOPLEFT',736,-38-(market and self.recipeStripHeight or 0)-(line==panel.track and 0 or offset))
   line:SetSize(4,line==panel.track and height or thumb);line:Show()
  end
 end
 if book.miss then
  self:HideRecipeInfo()
  for _,btn in ipairs(panel.cells) do btn.pos=nil;btn:Hide() end
  panel.plan:Hide();panel.pin:Hide();panel.prices:Hide();panel.ranking:Hide()
  panel.prev:Hide();panel.forward:Hide()
  for _,btn in ipairs(panel.tabs) do btn:Hide() end
  panel.divider:Hide()
  panel.left:SetText('');panel.right:SetText('');panel.amount:SetText('')
  rankPanel(self,t,panel)
  panel.noMatch:Show()
  self.hint:SetText(glyph('PAD1','Cross','A')..'  Edit filter      '..glyph('PAD2','Circle','B')..'  Clear')
  if not pad then self.hint:SetText('Click the filter to change it, or click Clear to show recipes.') end
  self.hint2:SetText('');self.keyboardHint:SetText('Filtering '..g.name)
  if dropdown then self.hint:SetText('Choose a profession or go back to the filter.') end
  return
 end
 local expandedName,selectedInfo,selectedReason,cash
 local function selectedInk(line,button)
  if button.text.GetTextColor then line:SetTextColor(button.text:GetTextColor())
  else line:SetTextColor(1,1,1) end
 end
 for _,b in ipairs(panel.cells) do
  local right=b.part
  local at=right and t.index or book.row
  local n=(right and first or at-(at-1)%lines)+b.slot
  local v=b.slot<(right and parts or lines) and (right and t.items or book.items)[n] or nil
  b.pos=v and n
  if not right then
   b.recipe=v
   local inset=v and searching and n==at and find.inset or 0
   if b.inset~=inset or b.leftWidth~=leftWidth then
    b.inset=inset;b.leftWidth=leftWidth
    b:ClearAllPoints();b:SetPoint('TOPLEFT',inset,-38-offset-48*b.slot)
    b:SetSize(leftWidth-inset,44)
    b.margin:SetSize(leftWidth-59-inset,20);b.percent:SetSize(leftWidth-59-inset,20)
   end
  elseif b.leftWidth~=leftWidth then
   b.leftWidth=leftWidth
   b:ClearAllPoints();b:SetPoint('TOPLEFT',leftWidth+12,-38-offset-48*b.slot)
   b:SetSize(722-leftWidth,44)
   -- Give the item its own line. The second line pairs the pickup action
   -- with its counts, using the same right edge as the totals below.
   b.text:SetSize(661-leftWidth,23);b.status:SetSize(560-leftWidth,18);b.stock:SetSize(94,18)
   b.stock:ClearAllPoints();b.stock:SetPoint('TOPLEFT',618-leftWidth,-22)
  end
  if not v then b:Hide() else
   local active=not self.topKey and not book.edit and right==(book.right==true) and n==at
   self:PaintKey(b,active,not right and n==at)
   if market and not active and (right or n~=at) and self:WarcraftTheme() then
    if right and v.checkBank then b.surface:SetColorTexture(.23,.105,.073,.97)
    elseif right and v.missing==0 then b.surface:SetColorTexture(.04,.16,.15,.96)
    elseif b.slot%2==0 then b.surface:SetColorTexture(.06,.093,.146,.96)
    else b.surface:SetColorTexture(.092,.137,.196,.96) end
    b.surface:Show()
   else b.surface:Hide() end
   if right then
    if fit(b.text,v.label,661-leftWidth) and active then expandedName=v.label end
   else
    local width=leftWidth-59-b.inset
    b.text:SetSize(width,market and 23 or 44)
    if market then
     if fit(b.text,v.name,width-4) and n==at then expandedName=v.name end
     local info,label=profit(t,v,book.ranked and book.marketRank or nil)
     local amount=book.ranked and 1 or book.edit and v==r and math.max(1,book.edit) or planned(book.state,v.id) or 1
     if n==at then selectedInfo,selectedReason=info,label end
     local prefix=amount>1 and 'x'..amount..'   ' or ''
     b.percent:SetText('')
     if info then
      local roi=book.ranked and rankMode(book)=='roi'
      local rate=marginLabel(roi and info.roi or info.margin)
      b.margin:SetText(prefix..label)
      b.percent:SetText(rate..(roi and ' return' or ' margin'))
      -- Keep both columns aligned and only abbreviate when the pair collides.
      local function crowded()
       local left=b.margin.GetStringWidth and b.margin:GetStringWidth() or #(b.margin:GetText():gsub('|T.-|t',''))*8+42
       local right=b.percent.GetStringWidth and b.percent:GetStringWidth() or #b.percent:GetText()*8
       return left+right+10>width or clipped(b.margin,width) or clipped(b.percent,width)
      end
      if crowded() then
       local compact=(info.net<0 and '-' or '+')..coins(math.abs(info.net),'')
       b.margin:SetText(prefix..compact)
       if crowded() then b.percent:SetText(rate..(roi and ' ROI' or '')) end
       if crowded() then b.percent:SetText('') end
       if clipped(b.margin,width-3) then b.margin:SetText(compact) end
       if clipped(b.margin,width-3) then b.margin:SetText('See details') end
      end
      else fit(b.margin,prefix..label,width-3) end
      if book.ranked and (rankMode(book)=='sales' or rankMode(book)=='mine') and book.rankedSales then
       local pick=book.rankedSales[v.output]
       if pick then
        local live=read(topSeller,book)
        local qty=live and (pick.estimated and live.demand or live.totals)[v.output]
        b.percent:SetText('')
        local text='Refresh ranking'
        info=nil
        if qty then
         local caption,value,net=sellerValue(live,{r=v,qty=qty},pick.estimated,t,book.marketRank)
         local units=saleQuantity(qty)..(pick.estimated and ' / day' or ' sold')
         text=units..'   '..caption..'  '..value
         b.margin:SetText(text)
         if clipped(b.margin,width-3) then
          local brief=not net and 'Profit ?' or pick.estimated and 'Est.' or live.averages[v.output].approx and 'Est.' or 'Avg'
          text=units..'  '..brief..(net and ' '..value or '')
         end
         if net then info={net=net} end
        end
        fit(b.margin,text,width-3)
       end
      end
     for _,line in ipairs({b.margin,b.percent}) do
      if active then selectedInk(line,b)
      elseif not info then line:SetTextColor(.78,.85,.92)
      elseif info.net<0 then line:SetTextColor(1,.55,.4)
      else line:SetTextColor(.56,1,.68) end
      line:Show()
     end
    else b.text:SetText(short(v.name,54));b.margin:Hide();b.percent:Hide() end
   end
   if right then
    b.stockTrack:Hide();b.stockFill:Hide()
    if market and not v.checkBank and not v.alternative and validAmount(v.missing) and positive(v.qty) then
     b.stockTrack:Show()
     local width=math.floor(281*(1-math.min(1,v.missing/v.qty))+.5)
     if width>0 then
      if v.missing>0 then b.stockFill:SetColorTexture(1,.76,.28,1)
      elseif positive(v.collect) or positive(v.mail) then b.stockFill:SetColorTexture(.41,.8,1,1)
      else b.stockFill:SetColorTexture(.36,.97,.68,1) end
      b.stockFill:SetSize(width,3);b.stockFill:Show()
     end
    end
    b.stock:SetText(v.price:match('     (.+)$') or '')
    if clipped(b.stock,94) then b.stock:SetText((b.stock:GetText():gsub(' / ','/'))) end
    b.status:SetText(v.alternative and 'Alternative' or not v.missing and 'Count unavailable'
     or v.ordered and (v.ordered.confirmed and ('Ordered '..v.ordered.qty..' - in transit') or 'Check order status')
     or v.checkBank and ('Last bank '..v.checkBank..'   Recheck')
     or positive(v.collect) and ('Bank '..v.collect..(v.missing>0 and '   Buy '..v.missing
      or queued and (queued==(book.edit or savedCrafts or 1) and '   Queued' or '   Check qty') or '   Collect'))
     or positive(v.mail) and (self:MailBreakdown(v.mail,v.due)..(v.missing>0 and '   Buy '..v.missing or ''))
     or v.missing==0 and 'In bags'
     or market and positive(v.bags) and ('Bags '..v.bags..'   Buy '..v.missing)
     or (market and 'Buy ' or 'Missing ')..v.missing)
    if clipped(b.status,556-leftWidth) then
     local compact=b.status:GetText():gsub(' +',' '):gsub('Ordered (%d+) %- in transit','Due %1')
     fit(b.status,compact,556-leftWidth)
    end
    for _,line in ipairs({b.status,b.stock}) do
     if v.ordered and v.ordered.confirmed and (line==b.status or v.missing==0) then
      local theme=self.db.appearance and self.db.appearance.theme
      if active and (theme=='Contrast' or theme=='Dark') then line:SetTextColor(.01,.23,.06)
      else line:SetTextColor(.53,1,.65) end
     elseif active then selectedInk(line,b)
     elseif v.checkBank then line:SetTextColor(1,.64,.46)
     elseif v.alternative or not v.missing then line:SetTextColor(.8,.87,.96)
     elseif v.missing==0 and (positive(v.collect) or positive(v.mail)) then line:SetTextColor(.54,.86,1)
     elseif v.missing==0 then line:SetTextColor(.63,1,.67)
     else line:SetTextColor(1,.77,.42) end
    end
    self:DrawBagIcon(b,v.result)
   else
    local icon=art(v)
    if icon then v.icon=icon end
    self:DrawBagIcon(b,{browse=true,icon=icon or 134712})
   end
   b:Show()
  end
 end
 self.hint:SetTextColor(1,.93,.75)
 local pages=(book.right and #t.items or #book.items)>(book.right and parts or lines)
 self.hint:SetText(glyph('PAD1','Cross','A')..(book.right and (self.searchField.market and '  Search prices' or '  Fill Search') or '  Choose ingredient')..
  '        '..glyph('PAD2','Circle','B')..(book.right and '  Recipes' or '  Keyboard'))
 local pageKeys=pages and (ps and '    L1/R1  Page' or '    LB/RB  Page') or ''
 local categoryKeys=n>1 and (ps and '    L2/R2  Category' or '    LT/RT  Category') or ''
 local switchKey=many and '    '..glyph('PAD3','Square','X')..'  Switch to '..short(other.name,13) or ''
 local move=(book.right and t.index or book.row)==1 and 'Up  Categories' or 'D-pad  Move'
 self.hint2:SetText(move..pageKeys..categoryKeys..switchKey)
 local focus=t.items[t.index]
 local detail=book.right and (short(focus.label,38)..'    /    '..short(r.name,36)) or
  (pinned and 'Pinned    ' or '')..short(r.name,48)..'    /    '..(planned(book.state,r.id) and ('Planned x '..planned(book.state,r.id)) or 'One craft')
 if book.edit then
  self.hint:SetText(glyph('PAD1','Cross','A')..(book.edit==0 and '  Remove' or '  Save plan')..'        '..glyph('PAD2','Circle','B')..'  Cancel')
  self.hint2:SetText('Left / Right   -1 / +1       '..(ps and 'L2 / R2' or 'LT / RT')..'   -10 / +10       Set to 0 to remove')
  detail=book.edit==0 and (market and 'Clear the saved count. You can still browse this recipe.' or 'Remove takes this recipe off your list.') or 'Ingredient counts update as you adjust the number of crafts.'
  if positive(r.yieldMin) and positive(r.yieldMax) and r.yieldMax>1 and book.edit>0 then
   detail='Expected yield     '..(book.edit*r.yieldMin)..(r.yieldMax~=r.yieldMin and (' - '..book.edit*r.yieldMax) or '')..' items'
  end
 elseif not book.right then
  self.hint:SetText(self.hint:GetText()..(ps and '        Options  Plan' or '        Start  Plan'))
 end
 if self.topKey then
  self.hint:SetText('Left / Right    Move       '..glyph('PAD1','Cross','A')..'    Choose       '..glyph('PAD2','Circle','B')..'    Back')
  self.hint2:SetText('Up / Down    Change row       '..(ps and 'Options' or 'Start')..(market and '    Plan purchase' or '    Plan recipe'))
 elseif not book.edit and (book.right and t.index or book.row)==1 then
  self.hint:SetText(self.hint:GetText()..'       Up  Categories')
 end
 if market and not book.edit then
  local info,why=selectedInfo,selectedReason
  cash=self:RecipeCash(t,r)
  if cash then info=cash end
  if info then
   local age=quoteAge(info.age)
   detail='Cost '..coins(info.cost,' ')..'  /  Sell '..info.units..' for '..coins(info.sales,' ')..'  /  '..(book.assumed and 'Assume 5% ' or 'Fee ')..coins(info.cut,' ')..'  /  '..age..' ago'
   self.keyboardHint:SetText(detail)
   if clipped(self.keyboardHint,735) then
    detail='Cost '..coins(info.cost,'')..'   Sell '..info.units..' for '..coins(info.sales,'')..(book.assumed and '   Assume 5% ' or '   Fee ')..coins(info.cut,'')..'   '..age..' ago'
   end
   if drawTotals(panel,book,info) then
    detail=''
    panel.priced:SetText('Saved '..age..' ago');panel.priced:Show()
   end
  elseif book.prices then detail='Checking prices. Keep Recipes open.'
  elseif why=='Variable yield' then detail='Profit varies because the number of items made can change.'
  elseif why=='Choice of materials' then detail='Profit depends on which ingredients you use.'
  elseif why=='Output unknown' then detail='Profit needs a known finished item and quantity.'
  elseif why=='Recipe incomplete' or why=='Missing recipe data' then detail='Missing recipe details. Open '..short(g.name,24)..' once to refresh.'
  elseif why=='Not checked' then detail='Choose '..checkLabel..' to check this recipe.'
  elseif why=='Low supply' then detail='Not enough listed for this many crafts. Try a smaller count.'
  elseif why=='No listings' then detail='A price is missing for the finished item or an ingredient.'
  else detail=why..'    /    Profit includes ingredients already in your bags.' end
  if not self.topKey then
   local primary=glyph('PAD1','Cross','A')..(book.right and '  View prices' or '  Ingredients')
   if book.right and focus.item and not focus.alternative then
    if focus.ordered then primary=focus.ordered.confirmed and 'Ordered - check mail' or 'Check order status'
    elseif not focus.missing then primary='Check bags'
    elseif focus.missing==0 then primary=positive(focus.collect) and 'Collect from bank' or positive(focus.mail) and 'Check mailbox' or 'In bags' end
   end
   self.hint:SetText(primary..'        '..
    ((not book.prices or book.prices.section) and glyph('PAD4','Triangle','Y')..'  '..checkLabel..'        ' or '')..
    glyph('PAD2','Circle','B')..(book.right and '  Recipes' or book.best and '  All versions' or book.filter and '  Clear' or '  Back'))
   local left=not book.right and positive(r.output) and 'Left  Search AH' or (book.right and 'Left  Recipes' or 'Left  Bags')
   self.hint2:SetText(left..pageKeys..'      '..(ps and 'Options' or 'Start')..'  Plan purchase')
  elseif self.topKey=='recipeSearch' then
   local v=self.db.voiceOptions
   detail=glyph('PAD1','Cross','A')..'  Open keyboard'..(v and v.enabled and v.pad~='NONE' and '       Hold  '..glyph('PAD3','Square','X')..'  Dictate a recipe' or '')
  elseif self.topKey=='best' then detail='Compare usable versions in this list by level or specialisation.'
  elseif self.topKey=='plan' then detail='Set the number of crafts for your Shopping List. Nothing is bought here.'
  elseif self.topKey=='shopping' then
   detail='What to buy or collect for all saved crafts.    Right  Top 10'
  elseif self.topKey=='topToggle' then
   detail=sideOpen and 'Hide Top 10. Press Right to change the ranking.' or self.frame.pcRankFits and 'Show the Top 10 beside your recipes.' or book.ranked and 'Return to your recipes.' or 'Open the Top 10 in the recipe list.'
  elseif self.topKey=='ranking' then detail='Choose how to rank recipes.   '..glyph('PAD4','Triangle','Y')..'  View ranked list'
  elseif self.topKey=='clearFilter' then detail='Return to your previous category.'
  elseif self.topKey=='category' then detail='Choose a category or use '..(ps and 'L2 / R2' or 'LT / RT')..' to switch directly.'
  elseif self.topKey=='actions' then detail=(pinned and 'Unpin' or 'Pin')..' this recipe, check prices or toggle the cost breakdown.'
  elseif self.topKey=='delete' or self.topKey=='profession' then detail=many and 'Switch crafting profession.' or 'Open another profession in WoW once to add its recipes.'
  elseif self.topKey=='prices' then detail=checkLabel=='Resume' and 'Continue this profession using recent prices from this visit.' or 'Get fresh prices for this profession. Saved prices stay visible.' end
  if self.topKey and self.topKey:match('^tab%d+$') then
   local tab=book.tabs[visibleTab]
   if tab then detail=tab.label..'    /    '..#tab.items..(#tab.items==1 and ' recipe' or ' recipes') end
  elseif self.topKey=='product' then
   detail='View Auction House prices for the finished item.'
   local searchLabel=glyph('PAD1','Cross','A')..'  Search AH'
   local backLabel='       '..glyph('PAD2','Circle','B')..'  Back'
   self.hint:SetText(searchLabel..' for '..short(itemName(r.output) or r.name,40)..backLabel)
   if clipped(self.hint,735) then
    self.hint:SetText(searchLabel..' for finished item'..backLabel)
    detail=itemName(r.output) or r.name
   end
   self.hint2:SetText('Up / Down  Move       Right  Recipes       Left  Bags')
  elseif book.prices and not self.topKey then
   local scan=book.prices
   local label=scan.section and short(book.tabs[book.tab].label,16) or short(g.name,16)
   local status=scan.wait or (scan.id and scan.retried[scan.id] and 'Retrying' or 'Checking')
   local id=scan.id or scan.ids[scan.pos]
   local name=id and itemName(id)
   detail=label..'   '..scan.checked..' / '..#scan.recipes..'     '..status..(name and '  '..short(name,24) or '')
  end
 end
 if market and not book.edit and not self.topKey and not book.prices and not expandedName
  and (detail=='' or selectedReason=='Check all' or selectedReason=='Waiting for prices' or selectedReason=='No listings') then
  if book.right and focus.item and not focus.alternative and (positive(focus.bags) or positive(focus.bank) or positive(focus.mail) or focus.staleBank) then
   detail=self:SupplyDetail(focus) or detail
  elseif not book.right and ready and not unknown and (sideOpen or queued or recheck or mail>0) then
   local todo={}
   if recheck then todo[#todo+1]='Recheck bank' end
   if bank>0 then todo[#todo+1]=queued and ('Pickup for '..queued..(queued==1 and ' craft' or ' crafts')) or 'Collect from bank' end
   if mail>0 then todo[#todo+1]=due>0 and self:MailBreakdown(mail,due) or 'Check mail' end
   if missing>0 then todo[#todo+1]='Buy '..missing..(missing==1 and ' ingredient' or ' ingredients') end
   if #todo==0 then todo[1]='Ready to craft in '..short(g.name,22) end
   if not book.checkNote and not book.notice then
    detail='Bags cover  '..ready..' / '..(planned(book.state,r.id) or 1)..'     '..table.concat(todo,'   ·   ')
   end
  end
 end
 if book.edit and book.edit>0 then
  local message='Save to queue ingredients for your next personal bank visit.'
  if not eligible then message='Save the plan and collect these ingredients manually.'
  elseif queued and queued~=book.edit then
   message='Saving changes bank pickup from '..queued..' to '..book.edit..(book.edit==1 and ' craft.' or ' crafts.')
  end
  detail=(detail:find('Expected yield',1,true) and detail..'    ' or '')..message
 end
 fit(self.keyboardHint,detail,732)
 -- Use the full-width strip only when focus actually shortened the name.
 -- Preserve the action row, price breakdown, scan progress and alert text.
 if expandedName and not book.edit and not self.topKey then
  if market and detail=='' then fit(self.keyboardHint,expandedName,732)
  else
   self.hint2:SetText(expandedName..pageKeys..categoryKeys)
   if clipped(self.hint2,732) then fit(self.hint2,expandedName,732) end
  end
 end
 if rankPanel(self,t,panel) then return end
 if market and not book.edit and not book.prices and not self.topKey then
  local s=book.marketRank
  if book.checkNote then
   local progress=book.pausedAt and book.pausedAt..'   ' or ''
   self.keyboardHint:SetText(progress..book.checkNote..'. '..(book.quick and 'Prices kept. ' or '')..'Choose '..checkLabel..'.')
  elseif s and s.complete and s.priced then
   if not book.filter and not book.ranked then
    local count=s.priced..' / '..#s.recipes..' priced'
    local age=panel.priced:IsShown() and panel.priced:GetText()
    panel.priced:SetText(count..(age and '   '..age or ''))
    if clipped(panel.priced,208) then panel.priced:SetText(age or count) end
    panel.priced:Show()
   end
  end
 end
 if book.ranked then
  if not book.edit then panel.priced:Hide() end
  if r.profession and not book.edit then self.channel:SetText('Top 10  /  '..short(r.profession,19)) end
  if not book.edit then
   fit(panel.priced,book.previousTop and 'Previous picks' or 'Top 10 / '..rankings[rankMode(book)].label,208)
   panel.priced:Show()
  end
 end
 local top=panel.rank and panel.rank:IsShown() and panel.rank.navigation and panel.rank.navigation[1]
 if pad and self.topKey=='rankPick' then
  local cursor=book.rankCursor
  local valid=top and cursor and rankPick(self,cursor.btn)==cursor.pick
  self.hint:SetText(valid and (cursor.btn.summary and 'Top sellers' or 'Top 10')..'     Up / Down  Choose     '..glyph('PAD1','Cross','A')..'  Ingredients' or 'Top 10 changed. Go back and choose again.')
  self.hint2:SetText((valid and cursor.btn.navIndex==1 and 'Up  Ranking filter     ' or '')..glyph('PAD2','Circle','B')..'  Back')
  local hot=valid and cursor.btn.highDemand
  self.keyboardHint:SetText(valid and (short(cursor.pick.r.name,hot and 35 or 60)..(hot and '    High demand  •  ~'..saleQuantity(hot)..'/day' or '')) or '')
 elseif pad and market and book.right and not self.topKey and not book.edit and not book.miss and not book.prices
  and (top or book.ranked or book.marketRank and book.marketRank.best and book.marketRank.best[1]) then
  local destination=not top and book.ranked and 'Ranking filter' or 'Top 10'
  self.hint2:SetText('Left  Recipes     Right  '..destination..'     '..(ps and 'Options' or 'Start')..'  Plan purchase')
 elseif not pad then
  if book.edit then
   self.hint:SetText('Click the quantity buttons to adjust crafts. Set 0 to remove the plan.')
   self.hint2:SetText(book.edit==0 and 'Remove cancels this plan. Cancel keeps the previous quantity.' or 'Save plan updates your Shopping List. Nothing is bought here.')
  else
   local planHint=savedCrafts and 'Plan purchase   •   Edit '..savedCrafts..(savedCrafts==1 and ' craft' or ' crafts') or 'Plan purchase   •   Add ingredients to your Shopping List'
   self.hint:SetText(market and ((top and 'Click a Top 10 pick   •   ' or '')..planHint) or savedCrafts and 'Choose Edit plan to change the quantity.' or 'Choose Plan to add a recipe to your Shopping List.')
   if not market then self.hint2:SetText('Hover over a recipe for item info. Click an ingredient to fill Search.') end
   if pages then self.hint:SetText(self.hint:GetText()..'   •   Scroll for more') end
   if market and clipped(self.hint,730) then self.hint:SetText((top and 'Click a Top 10 pick     ' or '')..planHint) end
   if market then
    self.hint2:SetText(sideOpen and (floating and 'Hover for info     Drag Top 10 back beside Recipes or click Dock.' or 'Hover for info     Drag Top 10 to move it     Actions for pins and prices') or 'Hover for info     Click for prices     Actions for pins and prices')
   end
   if self.topKey=='recipeSearch' then self.keyboardHint:SetText('Click the filter and type a recipe name.') end
  end
 end
 if book.best and not book.edit and not book.miss then
  self.channel:SetText('Recipes   /   Level '..book.best.level..'   /   '..short(book.best.profile,18))
  local bonus=book.best.bonuses and book.best.bonuses[r]
  if bonus and not book.prices then
   fit(panel.priced,bonus,leftWidth-170);panel.priced:Show()
  end
 end
 if dropdown then
  local entry=dropdown.entries[dropdown.index]
  self.hint:SetText(pad and 'Up / Down    Move       '..glyph('PAD1','Cross','A')..'  Choose       '..glyph('PAD2','Circle','B')..'  Back' or 'Choose an option or click outside to close.')
  self.hint2:SetText(entry.mode and (pad and glyph('PAD4','Triangle','Y')..'  View current list' or 'Right-click the ranking header to open the ranked list.') or '')
  fit(self.keyboardHint,entry.hint or entry.label,732)
 elseif menu then
  self.hint:SetText(pad and 'Up / Down    Move       '..glyph('PAD1','Cross','A')..'  Choose       '..glyph('PAD2','Circle','B')..'  Back' or 'Click a filter to apply it to this list.')
  fit(self.hint2,menu.manual and 'Choose a role for this list. Your character settings stay the same.' or 'My spec    '..menu.detected..'       Top 10 uses its own ranking.',732)
  fit(self.keyboardHint,menu.notice or menu.entries[menu.index].hint,732)
 end
 -- Use the existing hint area only. Never replace a warning or an order prompt.
 if market and not self.topKey and not dropdown and not menu and not book.best and not book.edit
  and not book.miss and not book.right and not book.prices and not book.checkNote and not book.notice
  and not expandedName and not book.ranked then
  local original=self.hint2:GetText()
  local tip
  if sideOpen and not floating and self:MarketTip(book,'ranks') then
   tip=pad and 'Mint = high demand + profit' or 'Hover for info     Actions for prices     Mint stripe = high demand + profit'
  elseif not sideOpen and not self.db.recipeDetails and self:MarketTip(book,'recipes') then
   tip=pad and 'Actions > Show breakdown' or 'Hover for info     Click for prices     Details shows fees and margin.'
  end
  if tip then
   self.hint2:SetText(pad and original..'     '..tip or tip)
   if clipped(self.hint2,732) then self.hint2:SetText(original) end
  end
 end
 if book.edit or menu or dropdown then self:HideRecipeInfo() else self:RefreshRecipeInfo() end
end
-- The highlighted category and the category currently being browsed
-- are independent until the player confirms. Never click a native frame.
function P:BookTopAction(t,action)
 local b,k=t.book,self.topKey
 if k=='bestMenu' then self:BestAction(t,action);return true end
 if k=='recipeMenu' then self:RecipeMenuAction(t,action);return true end
 local fromFilter=k=='ranking' and action=='down' and self.frame.pcRankOpen
 local enter=(fromFilter or not k and b.right and action=='right') and not b.prices and not b.edit and not b.miss and self.searchField.market
 if k=='rankPick' or enter then
  -- Right from any ingredient opens the same panel as the tab. Enter
  -- the first result without buying, selecting a recipe or starting a scan.
  if enter and not self.frame.pcRankOpen then
   local rank=self.searchField.rank
   if b.ranked and not self.frame.pcRankFits then
    self.topKey='ranking';self:DrawTools();return true
   end
   if not (rank and rank.best and rank.best[1]) then return true end
   self:BookAction(t,'topToggle')
   if self.tool~=t or not self.frame.pcRankOpen then return true end
  end
  local side=self.recipePanel and self.recipePanel.rank
  if enter and not (side and side:IsShown() and side.navigation and side.navigation[1]) then
   -- No results yet. Preserve focus and any order or stock warning.
   return true
  end
  local c=not enter and b.rankCursor
  if c and (action=='close' or action=='left') then
   self.topKey=nil;b.rankCursor=nil;self.repeatAction=nil;self:DrawTools();return true
  end
  if not enter and (not c or rankPick(self,c.btn)~=c.pick) then
   self.topKey=nil;b.rankCursor=nil;self:DrawTools();return true
  end
  if c and action=='select' then jumpToPick(self,c.btn,c);return true end
  if not enter and action~='up' and action~='down' then return true end
  local index=enter and 1 or c.btn.navIndex+(action=='up' and -1 or 1)
  if index==0 then
   b.rankCursor=nil;self.topKey='ranking';self.repeatAction=nil;self:DrawTools();return true
  end
  local btn=side and side.navigation and side.navigation[index]
  local v=btn and rankPick(self,btn)
  if v then
   b.rankCursor={pick=v,btn=btn,tool=t,field=self.searchField,id=v.r.id,output=v.r.output}
   self.topKey='rankPick';self.repeatAction=nil;self.model.stickBlocked=true
   self:DrawTools()
  end
  return true
 end
 if b.miss then
  if action=='select' then self:BookAction(t,'recipeSearch')
  elseif action=='close' then self:BookAction(t,'clearFilter')
  else return end
  return true
 end
 local market=self.searchField.market
 if k=='product' then
  if action=='up' and b.row==1 then
   self.topKey=market and 'category' or 'tab'..b.tab;self.repeatAction=nil;self:DrawTools()
  elseif action=='up' or action=='down' or action=='channel' or action=='suggest' then
   self:BookAction(t,action)
  else
   self.topKey=nil
   if action=='select' then self:BookAction(t,'product')
   elseif action=='left' then self:BookAction(t,'left')
   else self:DrawTools();return true end
   if self.tool==t then self:DrawTools() end
  end
  return true
 end
 if not k and action=='left' and self.searchField.market and not b.right and positive(current(b).output) then
  self.topKey='product';self.repeatAction=nil;self:DrawTools();return true
 end
 if market then
  local upper=k=='profession' or k=='recipeSearch' or k=='clearFilter' or k=='shopping'
  if not k then
   if action~='up' or (b.right and t.index or b.row)~=1 then return end
   self.topKey='category'
  elseif k=='ranking' and action=='space' then self.topKey=nil;self:BookAction(t,'topTen');return true
  elseif action=='select' then
   self.topKey=nil
   self:BookAction(t,k=='ranking' and 'rankingMenu' or k)
   if self.tool==t and k=='topToggle' and self.frame.pcRankFits then
    self.topKey='topToggle';self:DrawTools()
   end
   return true
  elseif action=='close' then self.topKey=nil
  elseif k=='shopping' and action=='right' then self.topKey='topToggle'
  elseif k=='topToggle' and action=='left' then self.topKey='shopping'
  elseif action=='up' then
   if upper then b.lastTop=k;self.topKey='options'
   elseif k=='category' then self.topKey='profession'
   elseif k=='topToggle' then self.topKey='shopping'
   else self.topKey='recipeSearch' end
  elseif action=='down' then
   if not upper then self.topKey=nil
   elseif k=='profession' then self.topKey='category'
   elseif k=='shopping' then self.topKey='topToggle'
   else self.topKey='plan' end
  elseif action=='left' or action=='right' then
   local keys={}
   if upper then
    keys={'profession','recipeSearch'}
    if b.filter then keys[#keys+1]='clearFilter' end
    keys[#keys+1]='shopping'
   else
    -- Left from the first category always reaches the handle. Right
    -- from the handle reaches the dropdown when it is available.
    for _,btn in ipairs(self.recipePanel.bar) do
     local shown=btn.action=='topToggle' and self.frame.pcRankOpen and self.recipePanel.drawer.close or btn
     if shown:IsShown() and (btn.action~='ranking' or k=='ranking' or action=='right') then keys[#keys+1]=btn.action end
    end
   end
   for i,key in ipairs(keys) do
    if key==k then self.topKey=keys[(i-1+(action=='left' and -1 or 1))%#keys+1];break end
   end
  else self.topKey=nil;return end
  self.repeatAction=nil;self:DrawTools();return true
 end
 local upper=k=='delete' or k=='plan' or k=='shopping' or k=='pin'
 if not k then
  if action~='up' or (b.right and t.index or b.row)~=1 then return end
  self.topKey='tab'..b.tab
 elseif action=='select' then
  self.topKey=nil
  if k=='delete' and not b.ranked and #b.groups<2 then
   self:DrawTools()
   self.keyboardHint:SetText('Open another crafting profession once to add its learned recipes.')
   return true
  end
  self:BookAction(t,k)
  if self.tool==t then
   self:DrawTools()
  end
  return true
 elseif action=='close' then self.topKey=nil
 elseif action=='up' then
  if upper then b.lastTop=k;self.topKey='options'
  else b.lastTab=k;self.topKey='plan' end
 elseif action=='down' then
  self.topKey=upper and (b.lastTab or 'tab'..b.tab) or nil
 elseif action=='left' or action=='right' then
  local keys
  if upper then
   keys={'delete','plan','pin','shopping'}
  else
   local n=#b.tabs
   keys=n>1 and {'shift'} or {}
   for i=1,n do keys[#keys+1]='tab'..i end
   if n>1 then keys[#keys+1]='symbols' end
  end
  for i,key in ipairs(keys) do
   if key==k then self.topKey=keys[(i-1+(action=='left' and -1 or 1))%#keys+1];break end
  end
 else self.topKey=nil;return end
 self.repeatAction=nil
 self:DrawTools()
 return true
end
function P:LoadBookSelection(t,refresh)
 local target=refresh and t.items[t.index] and t.items[t.index].item
 local items,loading=loadParts(self,t.book,self.searchField)
 if not items[1] then self:CloseTools();return end
 local pos=1
 if target then
  for j,row in ipairs(items) do if row.item==target then pos=j;break end end
  if items[pos].item~=target then t.book.right=false end
 end
 if not refresh then t.book.firstPart=nil;t.book.partSlot=nil end
 t.items=items;t.index=pos;t.loadingItems=loading
 self:DrawTools()
end
-- Park the Market editor and preserve its text, undo stack and price scan.
-- Invalidate any voice reply whenever the active destination changes.
function P:RecipeInputActive()
 return self.open and self.tool and self.tool.book and not self.tool.book.edit
  and self.searchField and self.searchField.market and self.recipePanel
  and self.recipePanel:IsShown() and self.recipePanel.filter:IsShown()
end
local function applyMatches(b,query,matches)
 b.miss=nil;b.right=false;b.showTop=nil;b.fromSearch=nil
 if query:match('%S') then
  b.filter={key='filter',label='Matches',items=matches,query=query}
  buildTabs(b,matches[1].id)
 else
  b.filter=nil;buildTabs(b)
 end
end
function P:TypeRecipeFilter(text)
 if not self:RecipeInputActive() or not self:SearchFieldReady() or self:StudioModal() or secretItem(text)
  or type(text)~='string' or self:HasVoiceRecord(text) then return end
 local t=self.tool
 local b=t.book
 self.topKey=nil;b.right=false;b.showTop=nil
 local matches=matchesFor({group=b.groups[b.group]},text)
 if not matches[1] then b.miss=text;self:DrawTools();return end
 applyMatches(b,text,matches)
 self:LoadBookSelection(t)
end
function P:EditRecipeFilter(t)
 local f,b=self.searchField,t.book
 local function ready()
  return self.tool==t and self.searchField==f and self:RecipeInputActive() and not f.recipeEdit
   and not self.tvActionFailed and not self.voiceCapture and not self.order and self:SearchFieldReady() and not self:StudioModal()
 end
 if not ready() then return end
 local box=self.recipePanel.recipeInput
 if GetCurrentKeyBoardFocus()==box then
  box:ClearFocus()
  if not ready() or GetCurrentKeyBoardFocus()==box then return end
 end
 f.recipeEdit={tool=t,model=self.model,group=b.groups[b.group]}
 self.model=self:NewModel(b.miss or b.filter and b.filter.query or '')
 self.model.search=true;self.model.stickBlocked=true
 self.tool=nil;self.topKey=nil;self.repeatAction=nil;f.voiceID=nil
 self.recipePanel:Hide();self:HideBagDetail();self:PlaceKeyboard();self:Refresh()
end
function P:FinishRecipeFilter(apply)
 local f=self.searchField
 local e=f and f.recipeEdit
 if not e or self.voiceCapture or self.tool or not self:SearchFieldReady() or self:StudioModal() then return end
 local b=e.tool.book
 local query=self:GetText():match('^%s*(.-)%s*$')
 if apply and query~='' then
  local matches=self:RecipeMatches()
  if not matches[1] then self:VoiceChannelNotice('No recipe matches. Try a shorter name.');return end
  applyMatches(b,query,matches)
 elseif apply then
  applyMatches(b,'')
 end
 f.voiceID=nil;f.recipeEdit=nil;self.tool=e.tool;self.model=e.model
 self.model.stickBlocked=true;self.topKey=nil;self.caret=nil;self.repeatAction=nil
 if apply then self:LoadBookSelection(e.tool) end
 self:Refresh()
end
function P:BookAction(t,action,selectedMode)
 local b=t.book
 local f=self.searchField
 if not f or not self:SearchFieldReady() or self:StudioModal() then return end
 b.showTop=nil
 local id=current(b).id
 if f.market and not b.edit and (action=='profession' or not b.miss and (action=='category' or action=='actions')) then
  return openMenu(self,t,action)
 end
 if action=='rankingMenu' and self.recipePanel.hasRanking and f.market and not b.edit and not b.miss then
  return openMenu(self,t,'ranking')
 end
 if action=='tips' then
  self.db.marketTipsSeen=nil;b.pcTip=nil
  self:DrawTools();return
 end
 if action=='details' then
  if not f.market or b.edit or b.miss or b.dropdown or b.bestMenu or self.tool~=t or self.order
   or self.voiceCapture or InCombatLockdown() then return end
  self.db.recipeDetails=not self.db.recipeDetails
  self:DrawTools();return
 end
 if action=='topToggle' then
  if not f.market or b.edit or b.miss or b.bestMenu or self.order or self.voiceCapture or InCombatLockdown() then return end
  if not self.frame.pcRankFits then
   if b.ranked then b.right=false;return self:BookAction(t,'close') end
   if f.rank and f.rank.best and f.rank.best[1] then b.showTop=true;self:DrawTools();return end
   self.keyboardHint:SetText('No rankings yet. Check prices or choose another ranking.')
   return
  end
  self:HideRecipeInfo()
  self.db.showRecipeTopTen=not self.db.showRecipeTopTen
  b.revealTop=self.db.showRecipeTopTen or nil
  b.lastControl=nil;b.rankCursor=nil;self.repeatAction=nil
  self:PlaceKeyboard();self:DrawTools();return
 end
 if action=='shopping' and not b.edit and not b.miss and not self.order and not self.voiceCapture
  and not InCombatLockdown() and not self.tvActionFailed and not b.bestMenu then
  self:StopRecipePrices()
  f.buyOnly=nil
  return self:ShoppingList(false)
 end
 if action=='best' and f.market and not b.edit and not b.miss and not b.ranked and self.recipePanel.best:IsShown() then
  return self:BestChoices(b)
 end
 if action=='close' and b.best and not b.edit and not b.right and not b.miss then
  local old=b.best;b.best=nil;b.items=old.source;b.row=1;b.slot=nil
  for i,r in ipairs(b.items) do if r==old.previous then b.row=i;break end end
  return self:LoadBookSelection(t)
 end
 if not b.edit and f.market and action=='topTen' then
  if (rankMode(b)=='sales' or rankMode(b)=='mine') and f.rank then b.showTop=true;self:DrawTools();return end
  if not b.prices and (not f.rank or not f.rank.complete) and C_AuctionHouse.MakeItemKey then self:PriceRecipes(t) end
  if self.tool==t and f.rank and (f.rank.running or f.rank.complete or b.prices) then b.showTop=true;self:DrawTools()
  else self.keyboardHint:SetText('Choose Check all to compare this profession.') end
  return
 end
 if not b.edit and f.market and action=='recipeSearch' then return self:EditRecipeFilter(t) end
 if b.miss then
  if (action=='delete' or action:match('^group%d+$')) and #b.groups>1 then b.miss=nil
  elseif action=='clearFilter' or action=='close' then b.miss=nil;b.filter=nil;b.right=false;buildTabs(b);return self:LoadBookSelection(t)
  else return end
 end
 if not b.edit and b.filter and (action=='clearFilter' or action=='close' and not b.right) then
  b.filter=nil;b.right=false;buildTabs(b);return self:LoadBookSelection(t)
 end
 if b.ranked and not b.edit and action=='close' and not b.right then
  b.right=false;selectTab(b,1);return self:LoadBookSelection(t)
 end
 if b.edit then
  local delta=({up=1,down=-1,right=1,left=-1,shift=-10,symbols=10,channel=-10,suggest=10})[action]
  if delta then b.edit=math.max(0,math.min(999,b.edit+delta))
  elseif action=='select' or action=='plan' then
   savePlan(b,id,b.edit)
   if not f.market or b.fromList then return self:ShoppingList(false) end
   b.right=b.edit>0;b.edit=nil
   return self:LoadBookSelection(t)
  elseif action=='close' then
   if b.fromList then return self:ShoppingList(true) end
   b.edit=nil
  else return end
  return self:LoadBookSelection(t)
 elseif action=='plan' then
  b.edit=planned(b.state,id) or 1;b.right=false
  return self:LoadBookSelection(t)
 elseif action=='product' and f.market then
  local output=current(b).output
  if not positive(output) or not marketOK(self,f) then return end
  local name=itemName(output)
  if not name then
   local api=C_AuctionHouse
   local key=read(api.MakeItemKey,output)
   local info=key and read(api.GetItemKeyInfo,key)
   if type(info)=='table' and auctionText(info.itemName) then name=info.itemName end
  end
  if not name then
   read(C_Item and C_Item.RequestLoadItemDataByID,output)
   self:VoiceChannelNotice('Loading the finished item. Try Search AH again.');return
  end
  -- Search by output ID. Do not carry the plan quantity into a purchase.
  self:RequestMarket(name,output)
  return
 elseif action=='ranking' and f.market then
  local mode=selectedMode or nextRanking(b)
  if not rankings[mode] then return end
  b.state.recipeRanking=mode
  local s=b.marketRank
  if b.ranked and s then
   refreshRanking(t,s)
   if #s.best>0 then
    b.items=rankedItems(b,s);b.row=1;b.right=false;b.previousTop=nil
   else selectTab(b,1);b.right=false end
   return self:LoadBookSelection(t)
  end
  self:DrawTools();return
 elseif action=='prices' or action=='space' and f.market then
  return self:PriceRecipes(t)
 elseif action=='select' and b.right then
  local row=t.items[t.index]
  if f.market and row.item and not row.alternative then
   counts(row,self)
   if row.ordered or not row.missing or row.missing==0 then
    self:DrawTools()
    self.keyboardHint:SetText(row.ordered and (row.ordered.confirmed and 'Order already submitted this visit. Check mail before buying more.' or 'Order unconfirmed. Check its status before buying more.') or (positive(row.collect) or positive(row.mail)) and self:SupplyDetail(row) or row.missing and 'Already stocked. Choose a missing ingredient.' or 'Bag count unavailable. Check bags first.')
    return
   end
  end
  if not row.item or itemName(row.item)~=row.label or not self.model:Accepts(row.label) then
   f.requestedItems=nil;self:AuctionList('ahMaterials');return
  end
  self.model.stickBlocked=true
  local applied
  if f.market then applied=self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil,true)
  else
   self:CloseTools();self:SetText(row.label)
   applied=self.searchField==f and self:GetText()==row.label and self:ApplySearchField()
  end
  if applied then
   local id=current(b).id
   local recent=b.state.recent
   for i=#recent,1,-1 do if recent[i]==id then table.remove(recent,i) end end
   table.insert(recent,1,id);recent[31]=nil
  end
  return
 elseif action=='right' and b.right then
  -- The Market wheel already has Recent. Keep the ingredient and any active scan.
  if not f.market then self:AuctionList('ahRecent') end
  return
 elseif action=='select' or action=='right' then b.right=true
 elseif action=='close' or action=='left' then
  if b.right then b.right=false
  elseif action=='close' then
   self.model.stickBlocked=true
   if b.fromSearch then self:FindRecipes(b.fromSearch)
   else self:BackToAuctionWheel(true) end
   return
  else self:AuctionList('ahBags');return end
 elseif action=='delete' or action:match('^group%d+$') then
  if #b.groups<2 then
   self.keyboardHint:SetText('Open another crafting profession once to add its learned recipes.');return
  end
  local group=tonumber(action:match('^group(%d+)$')) or b.group%#b.groups+1
  if not b.groups[group] then return end
  b.filter=nil;b.fromSearch=nil;b.group=group;b.right=false
  buildTabs(b);self:LoadBookSelection(t);return
 elseif action=='space' or action=='pin' then
  if action=='space' and b.right and not itemName(t.items[t.index].item) then
   f.groups=nil;f.requestedItems=nil;self:AuctionList('ahMaterials');return
  end
  local id=current(b).id
  local pins=b.state.pins
  pins[id]=not pins[id] or nil
  local removing=b.tabs[b.tab].key=='pins'
  local row=b.row
  buildTabs(b,id)
  if removing then
   b.right=false
   if b.tabs[b.tab].key=='pins' then b.row=math.min(row,#b.items) end
  end
  if current(b).id~=id or removing then self:LoadBookSelection(t);return end
 elseif action=='shift' or action=='symbols' or action:match('^tab%d+$') then
  local i=tonumber(action:match('^tab(%d+)$')) or (b.tab-1+(action=='shift' and -1 or 1))%#b.tabs+1
  if not b.tabs[i] or i==b.tab and not b.ranked then return end
  if b.filter then
   b.filter=nil;table.remove(b.tabs,1);i=i-1
  end
  selectTab(b,i);b.right=false;self:LoadBookSelection(t);return
 else
  local pos=b.right and t.index or b.row
  local total=b.right and #t.items or #b.items
  local nextPos
  if action=='channel' or action=='suggest' then
   local key=b.right and 'partSlot' or 'slot'
   local size=b.right and partCount(b,f.market) or (b.lines or 5)
   if total<=size then return end
   b[key]=b[key] or (pos-1)%size
   local nextPage=(math.floor((pos-1)/size)+(action=='channel' and -1 or 1))%math.ceil(total/size)
   nextPos=math.min(total,nextPage*size+b[key]+1)
   if b.right then b.firstPart=nextPage*size+1 end
  elseif action=='up' or action=='down' then
   b.slot=nil;b.partSlot=nil
   nextPos=(pos-1+(action=='up' and -1 or 1))%total+1
  else return end
  if b.right then t.index=nextPos
  elseif nextPos~=pos then b.row=nextPos;self:LoadBookSelection(t);return end
 end
 self:DrawTools()
end
function P:MaterialRows(field,list,add,selected,multiplier)
 local choices=selected and {selected} or recipes(self)
 if #choices==0 then return end
 local r=choices[1]
 for _,v in ipairs(choices) do if v.id==field.recipeID then r=v;break end end
 field.recipeID=r.id
 if not selected and field.chooseRecipe then
  for _,v in ipairs(choices) do
   local choice=v
   list[#list+1]={label=choice.name,result={browse=true,icon=choice.icon},price=choice==r and 'Selected' or 'View materials',
    run=function()
     field.chooseRecipe=nil;field.recipeID=choice.id;field.positions.ahMaterials=1
     self:AuctionList('ahMaterials')
    end}
  end
  return
 end
 local rows,byID,loading={},{},{}
 for i,part in ipairs(r.parts) do
  if i>48 then break end
  if type(part)=='table' and positive(part.item) and positive(part.qty) then
   local id=part.item
   local row=byID[id]
   if not row then
    row={item=id,qty=part.qty,alternative=part.alternative,order=i,result={browse=true,icon=read(C_Item and C_Item.GetItemIconByID,id)}}
    rows[#rows+1]=row;byID[id]=row
   elseif not row.alternative and not part.alternative then row.qty=row.qty+part.qty end
  end
 end
 for _,row in ipairs(rows) do row.qty=row.qty*(multiplier or 1);counts(row) end
 table.sort(rows,function(a,b)
  local x,y=(a.missing or 0)>0,(b.missing or 0)>0
  if x~=y then return x end
  return a.order<b.order
 end)
 for _,row in ipairs(rows) do
  row.label=itemName(row.item)
  if row.label then
   for i,name in ipairs(materials) do if name==row.label then table.remove(materials,i);break end end
   table.insert(materials,1,row.label);materials[49]=nil;field.matchCache=nil
   add(row)
  else
   loading[row.item]=true
   if not field.requestedItems then field.requestedItems={} end
   if not field.requestedItems[row.item] then
    field.requestedItems[row.item]=true
    read(C_Item and C_Item.RequestLoadItemDataByID,row.item)
   end
   row.label='Loading item...';row.run=function() self:AuctionList('ahMaterials') end
   list[#list+1]=row
  end
 end
 if #choices>1 then
  list[#list+1]=entry('Choose another recipe',function() self:ToggleRecipes() end)
 end
 return r.name,loading
end
function P:ToggleRecipes()
 local f=self.searchField
 if not f or not self:SearchFieldReady() then return end
 f.chooseRecipe=not f.chooseRecipe;f.positions.ahMaterials=1
 self:AuctionList('ahMaterials')
end
