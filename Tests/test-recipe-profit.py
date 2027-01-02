"""Offline listing, recipe and order isolation tests. No real game or purchases."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['g']['g']['env']['prefix']+g['setup'].replace('outputItemID=i==11459 and 77 or nil','quantityMin=1,quantityMax=1,outputItemID=i+100000')+"""
P.db.showRecipeTopTen=true -- exercise expanded rankings unless explicitly testing the default
function GetRealZoneText()return 'Orgrimmar' end
local function moveHouse(t,zone)
 function GetRealZoneText()return zone or 'Tanaris' end
 t.book.rate,t.book.assumed=P:RecipeHouse()
 P:DrawTools()
end
local scans=0
local lots={{1,2,20},{1,12,240},{2,10,300},{111459,1,1000},{102329,1,900},{102331,1,800},{102332,1,700},{102333,1,600},{102334,1,100},{102335,1,50}}
function api.IsThrottledMessageSystemReady() return true end
function api.ReplicateItems() scans=scans+1 end
function api.GetNumReplicateItems() return #lots end
function api.GetReplicateItemInfo(i)
 local v=lots[i+1]
 return 'n',123,v[2],nil,nil,nil,nil,nil,nil,v[3],nil,nil,nil,nil,nil,0,v[1],not v[4]
end
function P.frame:GetLeft()return 300 end
function P.frame:GetRight()return 1060 end
function UIParent:GetWidth()return 1500 end
local function toolbarClick(btn,key)
 key=key or 'LeftButton';assert(btn:IsShown(),btn.action)
 btn.scripts.OnMouseDown(btn,key);btn.scripts.OnClick(btn,key)
end
local function chooseRanking()
 P:BookAction(P.tool,'rankingMenu')
 assert(P.recipePanel.ranking:IsShown() and P.tool.book.dropdown.owner=='ranking')
end
local function openRecipes()
 market();spoke(-1,-1,'Recipes');P:PollMarket(.1)
 return P.tool,P.searchField.rank
end
local function finish()
 assert(scans==0);event('REPLICATE_ITEM_LIST_UPDATE');P:PollMarket(.1)
end
local function manual(automatic,prepare)
 if not automatic then api.ReplicateItems=nil end
 function api.MakeItemKey(id)return {itemID=id} end
 function api.GetItemKeyInfo(key)return {itemName='Name '..key.itemID} end
 function api.SendSearchQuery(key) assert(key.itemID);scans=scans+1 end
 function api.HasFullCommoditySearchResults()return true end
 function api.GetNumCommoditySearchResults()return 1 end
 function api.GetCommoditySearchResultInfo(id)return {itemID=id,unitPrice=id==1 and 10 or id==2 and 30 or 1000,auctionID=id,quantity=10} end
 local t=openRecipes()
 if prepare then return t end
 hit('PAD4');assert(scans==1 and P.priceScan)
 return t
end
local function respond(expected)
 for i=1,(expected or 9)+1 do
  local s=P.priceScan
  if not s then break end
  event('COMMODITY_SEARCH_RESULTS_UPDATED',s.id)
  clock=clock+1;P:PollMarket(.2)
 end
 assert(not P.priceScan and scans==(expected or 9))
end
"""
wire=Path(__file__).with_name('test-market-spelling.py').read_text().split('local function wire(s)')[1].split('"""')[0]
setup+="local function wire(s)"+wire
receipts="""
local epoch=12000000
function time()return epoch end
local dye=249430
local recipe={id=2329,name='Magenta Dye',output=dye,yieldMin=2,yieldMax=2,parts={{item=1,qty=2},{item=2,qty=1}}}
P.db.recipeBooks={A={[171]={recipe}}}
local titles={[1]='Flower',[2]='Vial',[dye]='Magenta Dye',[5]='Red Dye'}
function C_Item.GetItemNameByID(i)return titles[i] end
local mail={}
function GetInboxNumItems()return #mail end
local function payout(i)
 local m=mail[i]
 return m.kind=='seller' and m.total-(m.cut or 0)+55 or 0
end
function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30-(epoch-mail[i].at)/86400 end
function GetInboxInvoiceInfo(i)
 local m=mail[i]
 return m.kind,titles[m.id],nil,m.total,999999,55,m.cut or 0,0,0,0,m.qty
end
function GetInboxItem(i)
 local m=mail[i]
 if m.kind=='buyer' then return titles[m.id],m.id,2,m.qty end
end
local function buy(id,n,c)
 P:SaveOrderReceipt({job={id=id},qty=n,total=c})
end
local function add(kind,id,n,c,fee,at)
 mail[#mail+1]={kind=kind,id=id,qty=n,total=c,cut=fee,at=at or epoch}
end
local function collect()
 event('MAIL_SHOW');epoch=epoch+3;event('MAIL_INBOX_UPDATE')
 mail={};event('MAIL_INBOX_UPDATE')
 return P.db.materialPrefs.A
end
local function craft(cast)
 P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'UNIT_SPELLCAST_SUCCEEDED','player',cast,2329)
end
local function inputs()
 buy(1,2,201);add('buyer',1,2,201);add('buyer',2,1,12)
 return collect()
end
local function sell(n,c,at)
 epoch=epoch+100
 add('seller',dye,n,c,10,at)
 return collect().receipts[1]
end
"""
postings=receipts+"""
 market()
 local owned={}
 local sell={Deposit={GetAmount=function()return 20 end},GetQuantity=function()return 2 end,
 GetTotalPrice=function()return 550 end,GetItem=function()return {} end,IsVisible=function()return true end}
 AuctionHouseFrame.ItemSellFrame=sell
 function AuctionHouseFrame:IsShown()return true end
 function C_Item.GetItemID()return dye end
 function api.GetOwnedAuctions()return owned end
 local function post(id)
  P:ObserveSellDeposit();assert(P.sellPreview)
  event('AUCTION_HOUSE_AUCTION_CREATED',id)
  owned={{auctionID=id,status=0,itemKey={itemID=dye},quantity=2,buyoutAmount=550,timeLeftSeconds=600}}
  event('OWNED_AUCTIONS_UPDATED')
  local offer=P.db.materialPrefs.A.postDeposits[id];assert(offer and offer.confirmed)
 end
 local function overview(lost)
  P:AuctionReport('ahSummary')
  local o=P.tool.items[1].overview
  assert(o.sales==0 and o.received==0 and o.lost==lost and o.failed==lost/20)
  if lost>0 then assert(P.tool.items[6].label=='Lost deposits' and P.tool.items[6].price==o.balance) end
 end
  local function review()
   event('OWNED_AUCTIONS_UPDATED')
   return P.db.materialPrefs.A.postDeposits
  end
"""
expired=postings+"""
 function GetInboxHeaderInfo(i)return nil,nil,'Auction House','Auction expired: Magenta Dye',0,0,30-(epoch-mail[i].at)/86400,1,false,false,false,false end
 function GetInboxItem(i)return 'Magenta Dye',dye,123,2 end
 AUCTION_HOUSE='Auction House';AUCTION_EXPIRED_MAIL_SUBJECT='Auction expired: %s'
 local function returned(at)
  add('seller',dye,2,550,27,at)
 end
"""

cases={
 'world planner shares stock, quantities and quotes with a later AH visit':"""
visit('CLOSED'); AuctionHouseFrame=nil; clock=clock+3
local function choose(label)
 local t=P.tool
 for i,v in ipairs(t.items) do
  if v.label:sub(1,#label)==label then t.index=i;P:DrawTools();P:Act('select');return end
 end
 error(label..' not found in '..t.title)
end
P:StudioAction('Shopping List')
assert(P.open and P.tool and P.tool.items.planTitle and not P.searchField,P.tool and P.tool.title or tostring(P.open))
local state=P.db.materialPrefs.A
assert(P:GetText()=='old draft')
local oldTime=time
function time()return 100000 end
state.recipeQuotes={['local']={Alchemy={[1]={10,4,12,3,at=99000},[2]={30,11,at=99001}},Cooking={[2]={1,100,at=98000}}}}
tap('PAD1');assert(P.tool.title=='Alchemy')
tap('PAD1');assert(P.tool.title:find('Craft quantity'))
choose('+ 1 craft');choose('Save plan')
assert(state.plan[11459]==2 and not state.bankQueue[11459])
choose('Add a recipe');choose('Potion 2329');choose('+ 10 crafts');choose('Save + queue')
assert(state.plan[2329]==11 and state.bankQueue[2329].qty==11)
assert(P.preview.text:find('Buy 17') and P.preview.text:find('Saved 16m') and P.preview.text:find(P.Coins(394,' '),1,true),P.preview.text)
assert(not P:SavedMaterialCost(state,1,8))
P.recipeRate=15;assert(not P:SavedMaterialCost(state,1,2));P.recipeRate=5
choose('Ingredients')
assert(#P.tool.items==2)
assert(P.tool.items[1].label=='Buy 6   Crystal Vial',P.tool.items[1].label)
assert(P.tool.items[2].label=='Buy 11   Sungrass')
P:Act('close');P:Act('close')
assert(P.tool.items.chatWheel and P:GetText()=='old draft')
tap('PADRSHOULDER')
assert(P.tool.title=='Recipe Plans   /   2 saved' and P.preview.text:find('Buy 17'))
assert(P.preview.text:find(P.Coins(394,' '),1,true) and not P.searchField)
choose('Ingredients');assert(P.tool.items[1].label=='Buy 6   Crystal Vial')
P:Act('close');P:Act('close')
assert(P.tool.items.chatWheel and P:GetText()=='old draft')
tap('PADLSHOULDER');assert(P.open and not P.tool and P:GetText()=='old draft')
P:EditMenu();choose('Shopping List');assert(P.channel.text=='Shopping List')
local function mouse(i)
 local b=P.toolButtons[i];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
end
mouse(3);mouse(4);local stale=P.tool.items[1].run
P:Act('close');stale();assert(state.plan[11459]==2)
mouse(3);choose('Remove plan');choose('Keep plan');assert(state.plan[11459]==2)
P:Act('close');P:Act('close');assert(P.tool.title=='Edit draft')
time=oldTime
P:Close();AuctionHouseFrame=a;visit('SHOW');market();P:ShoppingList(false)
assert(P.tool.planCount==2 and P.tool.supply.buy==17)
""",
 'first tips keep page controls on short screens':"""P.db.showRecipeTopTen=nil
 local t=manual();respond()
 function UIParent:GetHeight()return 560 end
 for _,theme in ipairs(P.themeChoices) do
  P.db.appearance={theme=theme,keyboardSize=1.3}
  P:PlaceKeyboard();P:DrawTools()
  assert(#t.book.items>t.book.lines and P.hint2.text:find('L1/R1  Page'))
  hit('PADDDOWN');assert(P.hint2.text:find('L1/R1  Page'));hit('PADDUP')
 end""",
 'first use and details from Actions or the mouse':"""P.db.showRecipeTopTen=nil
 local t=manual();respond()
 local p=P.recipePanel;local d=p.totals
 assert(d:IsShown() and d.h==52 and d.toggle:IsShown() and d.lines[1][1]:IsShown() and d.lines[4][1]:IsShown())
 assert(not d.lines[2][1]:IsShown() and not d.lines[3][2]:IsShown() and not d.margin:IsShown())
 local base=d.point[3]-d.h
 assert(P.db.marketTipsSeen.recipes and not P:MarketTip({},'recipes'))
 toolbarClick(d.toggle);assert(P.db.recipeDetails and d.h==92 and d.point[3]-d.h==base)
 assert(d.lines[2][1]:IsShown() and d.lines[3][2]:IsShown())
 P.topKey='actions';hit('PAD1');hit('PADDDOWN');hit('PADDDOWN');hit('PAD1')
 assert(not P.db.recipeDetails and d.h==52 and not d.lines[2][1]:IsShown() and not t.book.dropdown)
 toolbarClick(p.topToggle);assert(P.db.marketTipsSeen.ranks)
 toolbarClick(p.drawer.close);toolbarClick(p.actions);toolbarClick(p.popup.rows[4])
 assert(P.db.marketTipsSeen.recipes and not P.db.marketTipsSeen.ranks and not t.book.dropdown)""",
 'high demand excludes personal sales low volume and expired estimates':"""local now=10000000
 function time()return now end
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum=Enum or {};Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local t=manual();respond()
 local side=P.recipePanel.rank
 t.book.state.recipeRanking='sales'
 t.book.state.observedSales={[44]={id=102329,qty=11,at=now}}
 P.marketReport={at=now-36*3600+1,house='US PvP Horde',stamp='Snapshot',units={[111459]=34,[102329]=20,[102331]=10,[102332]=9}}
 P:DrawTools()
 local a,b=side.lines[1].button,side.lines[2].button
 assert(a.highDemand==34 and a.signal:IsShown() and not b.highDemand and not b.signal:IsShown())
 t.book.state.recipeRanking='mine';P:DrawTools()
 assert(not a.highDemand and not a.signal:IsShown())
 t.book.state.recipeRanking='sales';P:DrawTools()
 assert(a.highDemand);local before=clock
 clock=clock+86400;P.recipePanel.scripts.OnUpdate(P.recipePanel,1)
 assert(not a.highDemand and not a.signalLine:IsShown())
 clock=before;P:DrawTools();assert(a.highDemand)
 now=now+1;P:DrawTools()
 assert(not a.highDemand and not a.signalLine:IsShown())""",
 'detached Top 10 remembers its position and docks by drag or button':"""local F=getmetatable(P.frame).__index
 local x,y=1090,680
 function GetCursorPosition()return x,y end
 function IsMouseButtonDown()return true end
 function UIParent:GetEffectiveScale()return 1 end
 function UIParent:GetHeight()return 900 end
 function F:GetEffectiveScale()return 1 end
 function F:GetSize()return self.w,self.h end
 function F:GetLeft()return 1072 end
 function F:GetTop()return 700 end
 function F:RegisterForDrag()end
 function F:SetTexCoord(...)self.uv={...}end
 local t=openRecipes();finish();local p=P.recipePanel
 local f=p.drawer;local g=f.pcGrip
 assert(g and f:IsShown() and not f.dock:IsShown() and f.point[2]==P.frame and f.point[4]==12)
 local function detach()
  x,y=1090,680;g.scripts.OnDragStart(g);x,y=80,600;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
  local pos=P:WindowPosition('recipeTopTen')
  assert(pos and pos.x<.1 and f.point[2]==UIParent and f.dock:IsShown())
  assert(P.frame.w==780 and P.frame.pcBookSpan==780 and not p.topToggle:IsShown() and f.close.text.text=='×')
  return pos
 end
 local saved=detach()
 toolbarClick(p.ranking)
 assert(p.popup:IsShown() and p.popup.point[2]==p.ranking and p.ranking.point[2]==f)
 g.scripts.OnDragStart(g);assert(not P.windowDrag)
 toolbarClick(p.ranking);toolbarClick(f.close);assert(not f:IsShown())
 toolbarClick(p.topToggle);assert(f:IsShown() and P:WindowPosition('recipeTopTen').x==saved.x)
 P:Close();t=openRecipes()
 assert(f.point[2]==UIParent and f.dock:IsShown() and P:WindowPosition('recipeTopTen').y==saved.y)
 toolbarClick(f.dock);assert(not P:WindowPosition('recipeTopTen') and f.point[2]==P.frame and not f.dock:IsShown())
 detach()
 x,y=1090,680;g.scripts.OnDragStart(g);x,y=80,600;g.scripts.OnUpdate(g);assert(not P.windowDrag.snap)
 x,y=1080,690;g.scripts.OnUpdate(g);assert(P.windowDrag.snap);g.scripts.OnDragStop(g)
 assert(not P:WindowPosition('recipeTopTen') and f.point[2]==P.frame and P.frame.pcBookSpan==1070)
 assert(scans==0 and buys==0 and attempts==0)""",
 'dropdown browsing stays local until confirmation':"""local t,s=openRecipes();finish()
 local p,b=P.recipePanel,t.book
 local shownRecipe=b.items[b.row]
 assert(p.category.direction=='down' and p.drawer.close.direction=='left' and not p.popup:IsShown())
 assert(not p.prev:IsShown() and not p.tabs[1]:IsShown() and not p.prices:IsShown())
 hit('PADDUP');hit('PAD1')
 assert(P.topKey=='recipeMenu' and p.popup:IsShown() and p.category.direction=='up')
 hit('PADDDOWN');assert(b.items[b.row]==shownRecipe and scans==0)
 hit('PAD2');assert(not b.dropdown and not p.popup:IsShown() and P.topKey=='category')
 hit('PAD2');assert(not P.topKey and b.items[b.row]==shownRecipe)
 toolbarClick(p.actions);assert(p.menuPin:IsShown() and p.prices:IsShown())
 local stale=p.menuPin;stale.scripts.OnMouseDown(stale,'LeftButton')
 p.dismiss.scripts.OnClick();toolbarClick(p.actions);stale.scripts.OnClick(stale,'LeftButton')
 assert(not b.state.pins[shownRecipe.id] and b.dropdown)
 toolbarClick(p.menuPin);assert(b.state.pins[shownRecipe.id] and not b.dropdown)
 toolbarClick(p.category);assert(p.popup.rows[2].text.text:find('Pinned') and tonumber(p.popup.rows[2].count.text)==1)
 toolbarClick(p.popup.rows[2]);assert(b.tabs[b.tab].key=='pins' and b.items[1]==shownRecipe)
 assert(not p.popup:IsShown() and not p.dismiss:IsShown() and scans==0)""",
 'long dropdown, stale press and visible choice':"""local t=openRecipes();local p,b=P.recipePanel,t.book
 for i=#b.tabs+1,17 do b.tabs[i]={label='Category '..i,items={b.items[1]},key='example'..i} end
 toolbarClick(p.category);assert(p.popup.next:IsShown() and p.popup.prev:IsShown())
 local first=b.tab
 local old=p.popup.rows[1];old.scripts.OnMouseDown(old,'LeftButton')
 for i=1,12 do hit('PADDDOWN') end
 old.scripts.OnClick(old,'LeftButton')
 assert(b.tab==first and b.dropdown.index==13 and p.popup.rows[4].choice==13)
 toolbarClick(p.popup.prev);assert(b.dropdown.index==12)
 toolbarClick(p.popup.next);assert(b.dropdown.index==13)
 edge('PAD1','Down');P:RecipeMenuAction(t,'down');edge('PAD1','Up')
 assert(b.tab==first and b.dropdown.index==14 and not b.edit)
 hit('PADFORWARD');assert(not b.edit and b.dropdown)
 hit('PAD1');assert(b.tab==14 and not b.dropdown and p.category.text.text:find('Category 14'))""",
 'Top 10 theme trim switches without stretching the corners':"""local F=getmetatable(P.frame).__index
 function F:SetTexCoord(...)self.uv={...}end
 local t=openRecipes();local p=P.recipePanel;local f=p.drawer
 for _,theme in ipairs({'Warcraft','Modern','Horde','Alliance','Dark','Contrast','Warcraft'}) do
  P.db.appearance={theme=theme};P:PlaceKeyboard();P:DrawTools()
  assert(f.h==P.frame.h and f.w==278 and f.point[2]==P.frame and f.point[3]=='TOPRIGHT')
  assert(p.ranking.point[2]==f and p.ranking.point[5]==-61 and f.title.text=='Top 10')
  local faction=theme=='Horde' or theme=='Alliance'
  assert(f.point[4]==(faction and 33 or 12))
  if theme=='Dark' or theme=='Contrast' then
   assert(f.pcEdgesShown and not f.pcTrim:IsShown())
  else
   local edge=f.pcBorder1;local scale=theme=='Modern' and 2 or 1
   assert(not f.pcEdgesShown and #f.pcBorderTiles==8 and f.pcTrim.pcDesign=='bookInset')
   assert((edge.uv[2]-edge.uv[1])*1024*scale==48 and (edge.uv[4]-edge.uv[3])*1024*scale==56)
   assert(edge.point[3]=='TOPLEFT' and edge.point[4]==48 and edge.point[5]==-56)
   assert(f.pcBorder8.point[3]=='BOTTOMRIGHT')
   if faction then assert(f.pcArms:IsShown() and #P.frame.pcBorderTiles==16)
   else assert(#P.frame.pcBorderTiles==8 and P.frame.pcTrim.pcDesign=='bookInset') end
  end
 end
 P:CloseTools();assert(not p:IsShown() and P.frame.pcTrim.pcDesign=='frame')""",
 'top arrow animation and filters across themes':"""P.db.showRecipeTopTen=nil
 local t=openRecipes();local p=P.recipePanel
 function p.topToggle.foldArrow:SetTexCoord(...)self.uv={...}end
 function p.topToggle.plate:SetVertexColor(...)self.tint={...}end
 function p.topToggle.rim:SetVertexColor(...)self.tint={...}end
 assert(#P.themeChoices==19)
 for _,theme in ipairs(P.themeChoices) do
  for _,motion in ipairs({'Full','Subtle','Off'}) do
   P.db.appearance={theme=theme,effects=motion};P:PlaceKeyboard();P:DrawTools()
   assert(p.topToggle.direction=='right' and P.frame.pcBookWidth==780)
   local anchor=p.topToggle.point
   assert(anchor[1]=='LEFT' and anchor[2]==p.shopping and anchor[3]=='RIGHT' and anchor[4]==6 and anchor[5]==0)
   assert(p.point[2]+p.shopping.point[2]+p.shopping.w+anchor[4]+p.topToggle.w==780+P.recipeHandle)
   for _,part in ipairs({p.topToggle.plate,p.topToggle.rim,p.topToggle.hover,p.topToggle.foldArrow}) do
    assert(part.w==34 and part.h==68 and part.point[1]=='RIGHT' and part.point[2]==0)
   end
   local arrow=p.topToggle.foldArrow;assert(arrow.uv[1]==0 and arrow.uv[2]==.5 and arrow.uv[3]==.5)
   local class=P.classStyles[theme]
   if class then assert(p.topToggle.plate.tint[2]==class.palette[2][2] and p.topToggle.rim.tint[1]==class.ink[1] and P:TopTenGap()==0) end
   toolbarClick(p.topToggle);local side=p.rank
   assert(side:IsShown() and not p.topToggle:IsShown() and p.drawer.close:IsShown() and p.drawer.close.text.text=='Hide')
   assert(p.drawer.close.direction=='left' and P.frame.pcBookWidth==780 and P.frame.pcBookSpan==780+P:TopTenGap()+P.topTenWidth and p.drawer:IsShown())
   assert(p.drawer.h==P.frame.h and p.drawer.point[4]==P:TopTenGap())
   if side.SetAlpha then
    if motion=='Off' then assert(not side.scripts.OnUpdate)
    else
     side.scripts.OnUpdate(side,.04)
     assert((side.point[5]<-56)==(motion=='Full'))
     side.scripts.OnUpdate(side,.15);assert(side.point[5]==-56 and not side.scripts.OnUpdate)
    end
   end
   toolbarClick(p.drawer.close);assert(not side:IsShown() and p.topToggle:IsShown() and p.topToggle.direction=='right' and P.frame.pcBookWidth==780)
  end
 end""",
 'quiet default and optional rankings':"""P.db.showRecipeTopTen=nil
 local t,s=openRecipes();finish()
 local p,b=P.recipePanel,t.book
 assert(not p.rank and not p.ranking:IsShown() and P.frame.pcBookWidth==780)
 assert(p.topToggle:IsShown() and p.topToggle.plate and p.topToggle.w==48 and p.topToggle.h==88)
 local handle=p.topToggle
 assert(handle.point[1]=='LEFT' and handle.point[2]==p.shopping and handle.point[3]=='RIGHT' and handle.point[4]==6 and handle.point[5]==0)
 assert(handle.w-P.recipeHandle==20 and handle.text.text=='TOP' and handle.count.text=='10')
 assert(handle.text.point[2]==handle.plate and handle.count.point[2]==handle.plate)
 assert(p.quantity.text.text=='Plan purchase' and not p.quantity.count:IsShown())
 hit('PADDDOWN');local keptRecipe=b.items[b.row]
 local function click()
  p.topToggle.scripts.OnMouseDown(p.topToggle,'LeftButton');p.topToggle.scripts.OnClick(p.topToggle,'LeftButton')
 end
 click();assert(p.rank:IsShown() and P.db.showRecipeTopTen and P.frame.pcBookWidth==780 and P.frame.pcBookSpan==780+P:TopTenGap()+P.topTenWidth and p.drawer:IsShown())
 assert(b.items[b.row]==keptRecipe and P.searchField.rank==s and scans==0)
 P:Close();t,s=openRecipes();assert(p.rank:IsShown() and P.frame.pcBookWidth==780 and P.frame.pcBookSpan==780+P:TopTenGap()+P.topTenWidth and p.drawer:IsShown())
 for i=1,3 do if P.topKey~='category' then hit('PADDUP') end end;assert(P.topKey=='category')
 hit('PADDLEFT');assert(P.topKey=='topToggle');hit('PAD1')
 assert(not p.rank:IsShown() and not P.db.showRecipeTopTen and P.frame.pcBookWidth==780)
 hit('PADDDOWN');assert(not P.topKey)
 P:Close();t,s=openRecipes();assert(not p.rank:IsShown() and scans==0)""",
 'showing rankings during price check keeps progress and filter':"""local t=manual()
 local p=P.recipePanel;local scan=P.priceScan
 P:TypeRecipeFilter(t.book.items[1].name);local filter=t.book.filter;local row=t.book.row
 assert(scan and filter and p.clearFilter:IsShown() and p.drawer.close:IsShown() and not p.topToggle:IsShown())
 assert(p.filter.point[2]+p.filter.w<p.clearFilter.point[2] and p.clearFilter.point[2]+p.clearFilter.w<=734)
 for _,width in ipairs({780,1070})do
  P:BookAction(t,'topToggle')
  assert(t.book.filter==filter and t.book.row==row and P.priceScan==scan and scans==1 and P.frame.pcBookSpan==width)
 end
 respond()""",
 'small frame ranking button uses main list':"""function UIParent:GetWidth()return 810 end
 P.db.showRecipeTopTen=nil
 local t,s=openRecipes();finish()
 local p=P.recipePanel
 assert(p.ranking:IsShown() and p.ranking.point[2]+p.ranking.w<=734 and p.actions.point[2]+p.actions.w<p.ranking.point[2])
 P:BookAction(t,'topToggle');assert(t.book.ranked and not P.db.showRecipeTopTen)
 assert(p.topToggle:IsShown() and p.topToggle.direction=='left')
 hit('PADDRIGHT');hit('PADDRIGHT');assert(P.topKey=='ranking' and t.book.ranked and not P.frame.pcRankOpen)
 hit('PAD2');hit('PAD2');assert(t.book.ranked and not t.book.right)
 toolbarClick(p.ranking);assert(p.popup.point[2]+p.popup.w==734)
 toolbarClick(p.popup.rows[2]);assert(t.book.ranked and s.mode=='net' and t.book.items[1]==s.best[1].r)
 P:BookAction(t,'topToggle');assert(not t.book.ranked and scans==0)""",
 'plan ingredient totals across depth':"""local t,s=openRecipes();finish()
 hit('PADFORWARD');local p=P.recipePanel;local f=p.planCosts
 local function cost(a,b)
  assert(f:IsShown() and f.full.text==expectedMoney(0,math.floor(a/100),a%100) and f.buy.text==expectedMoney(0,math.floor(b/100),b%100))
  assert(f.point[3]-f.h>p.batch.point[3] and f.point[3]<p.prev.point[3]-p.prev.h)
 end
 cost(50,0);hit('PADDRIGHT');cost(120,0);hit('PADDRIGHT');cost(190,30)
 assert(p.priced.text:find('AH estimate'))
 hit('PADRTRIGGER');assert(f.full.text=='Low supply' and f.buy.text=='Low supply')
 hit('PADLTRIGGER');cost(190,30)
 hit('PAD2');assert(not f:IsShown() and not t.book.edit and scans==0)""",
 'plan prices without finished sale or enough listings':"""local t,s=openRecipes();finish()
 local r=t.book.items[1];s.data[r.output]={reason='No listings',at=clock}
 hit('PADFORWARD');local f=P.recipePanel.planCosts
 assert(f.full.text==expectedMoney(0,0,50))
 s.data[1]={reason='No listings',at=clock};P:DrawTools()
 assert(f.full.text=='No listings' and f.buy.text==expectedMoney(0,0,0))
 P:BookAction(t,'left');assert(t.book.edit==0)
 assert(f.full.text==expectedMoney(0,0,0) and f.buy.text==f.full.text)""",
 'open from second recipe without visiting header':"""P.db.showRecipeTopTen=nil
 local t,s=openRecipes();finish()
 hit('PADDDOWN');local before=t.book.items[t.book.row]
 hit('PADDRIGHT');assert(t.book.right and P.hint2.text:find('Right  Top 10'))
 hit('PADDRIGHT');assert(P.frame.pcRankOpen and P.topKey=='rankPick' and t.book.rankCursor.btn.slot==1)
 hit('PAD2');assert(t.book.right and t.book.items[t.book.row]==before and not P.topKey and scans==0)""",
 'shopping and top tab are neighbours':"""P.db.showRecipeTopTen=nil
 local t=openRecipes();finish()
 hit('PADDUP');hit('PADDUP');hit('PADDLEFT')
 assert(P.topKey=='shopping' and P.keyboardHint.text:find('all saved crafts'))
 hit('PADDRIGHT');assert(P.topKey=='topToggle')
 hit('PADDLEFT');assert(P.topKey=='shopping')
 hit('PADDRIGHT');hit('PAD1');assert(P.frame.pcRankOpen and P.topKey=='topToggle')
 hit('PADDRIGHT');assert(P.topKey=='ranking')
 hit('PADDDOWN');assert(P.topKey=='rankPick' and scans==0)""",
 'controller compact ranking':"""function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 810 end
 local t,s=openRecipes();finish()
 hit('PADDRIGHT');assert(t.book.right)
 hit('PADDRIGHT');assert(t.book.ranked and #t.book.items==6)
 assert(P.recipePanel.left.text:find('^Recipes') and P.recipePanel.right.text:find('^Ingredients') and P.recipePanel.divider:IsShown())
 hit('PADDDOWN');hit('PAD1')
 assert(t.book.right and t.book.items[t.book.row].id==s.best[2].r.id and scans==0 and not P.order)""",
 'controller jumps to ranked recipes':"""local t,s=openRecipes()
 t.book.items[1].parts[2].qty=3;finish()
 local b,p=t.book,P.recipePanel
 hit('PADDRIGHT');assert(b.right and not P.topKey)
 hit('PADDRIGHT');assert(P.topKey=='rankPick' and b.rankCursor.btn.slot==1)
 local before=b.row
 hit('PADDDOWN');hit('PAD2');assert(not P.topKey and b.row==before and b.right)
 for i=1,5 do
  hit('PADDRIGHT')
  for j=2,i do hit('PADDDOWN') end
  local r=s.best[i].r
  assert(b.rankCursor.btn.slot==i and p.rank.lines[i].button.focus:IsShown())
  hit('PAD1');assert(not P.topKey and b.items[b.row].id==r.id and b.right and t.index==1)
 end
 hit('PADDRIGHT');assert(P.topKey=='rankPick')
 local input=P.browseInput
 input.scripts.OnGamePadButtonDown(input,'PAD1')
 hit('PADDDOWN');input.scripts.OnGamePadButtonUp(input,'PAD1')
 assert(P.topKey=='rankPick' and b.rankCursor.btn.slot==2)
 hit('PADDLEFT');assert(not P.topKey and b.right)
 assert(scans==0 and not P.order)""",
 'mouse jumps across all rankings':"""local t,s=openRecipes()
 t.book.items[1].parts[2].qty=3;finish()
 local b,p=t.book,P.recipePanel
 event('GAME_PAD_ACTIVE_CHANGED',false);P:RefreshInputHints()
 assert(p.hold.text=='Click to type' and P.hint.text:find('Top 10') and P.hint2.text:find('Actions'))
 for mode=1,3 do
  for i=1,5 do
   local btn=p.rank.lines[i].button
   local r=s.best[i].r
   assert(btn:IsShown() and btn.w>=230 and btn.h>=44)
   btn.scripts.OnEnter(btn);assert(p.rank.note.text:find('view ingredients'))
   btn.scripts.OnMouseDown(btn,'LeftButton')
   P:DrawTools()
   btn.scripts.OnClick(btn,'LeftButton')
   assert(b.items[b.row].id==r.id and P.searchField.recipeID==r.id and p.product.output==r.output)
   assert(b.right and t.index==1 and btn.mark:IsShown() and #t.items==#r.parts)
   btn.scripts.OnLeave(btn);assert(p.rank.note.text==p.rank.info)
  end
  toolbarClick(p.ranking);toolbarClick(p.popup.rows[mode%3+1]);assert(not p.popup:IsShown() and s.mode==({'net','margin','roi'})[mode])
 end
 event('GAME_PAD_ACTIVE_CHANGED',true);P:RefreshInputHints()
 assert(not P.hint.text:find('Click') and p.hold.text:find('Type') and not p.hold.text:find('Click'))
 assert(scans==0 and not P.order)""",
 'mouse outside filter':"""local t,s=openRecipes();finish()
 local b,p=t.book,P.recipePanel
 P:TypeRecipeFilter('Potion')
 assert(b.filter and b.items[b.row].id~=11459)
 local box=p.recipeInput;box:SetFocus()
 local btn=p.rank.lines[1].button
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(not b.filter and not focus and b.tabs[b.tab].key=='all' and b.right and b.items[b.row].id==11459)
 P:BookAction(t,'pin');P:BookAction(t,'tab2')
 assert(b.tabs[b.tab].key=='pins')
 local pick=p.rank.lines[4].button
 pick.scripts.OnMouseDown(pick,'LeftButton');pick.scripts.OnClick(pick,'LeftButton')
 assert(b.tab==1 and b.items[b.row].id==s.best[4].r.id and b.state.pins[11459] and scans==0)""",
 'stale and blocked mouse picks':"""local t,s=openRecipes();finish()
 local b,p=t.book,P.recipePanel
 local first=b.items[b.row].id
 local btn=p.rank.lines[4].button
 function btn:EnableMouse(on) self.mouseEnabled=on end
 local function down()btn.scripts.OnMouseDown(btn,'LeftButton')end
 local function up()
  btn.scripts.OnClick(btn,'LeftButton')
  assert(not b.right and b.items[b.row].id==first and scans==0)
 end
 down();P:BookAction(t,'ranking');up()
 down();btn.scripts.OnLeave(btn);up()
 down();combat=true;up();combat=false
 down();P.auctionVisit=P.auctionVisit+1;up();P.auctionVisit=P.auctionVisit-1
 down();P:BookAction(t,'plan')
 assert(btn:IsShown() and btn.mouseEnabled==false and not btn.press and not btn.navIndex)
 up();down();assert(not btn.press);up()
 P:BookAction(t,'close');assert(btn.mouseEnabled and btn.navIndex)
 btn.scripts.OnMouseDown(btn,'RightButton');up()
 down();P:Close();up()""",
 'mouse empty rankings':"""lots={};local t,s=openRecipes();finish()
 assert(#s.best==0)
 for i=1,5 do local b=P.recipePanel.rank.lines[i].button;assert(not b:IsShown() and not b.pick) end""",
 'automatic sale':receipts+"""local s=inputs()
 assert(#s.receipts==2 and s.nextPO==2 and #s.costLots==2)
 craft('cast-1');craft('cast-1')
 assert(#s.costLots==3 and s.costLots[3].total==213)
 local row=sell(1,100)
 assert(row.cost==107 and row.basis=='Craft' and #row.orders==2)
 local row2=sell(1,200);assert(row2.cost==106 and row2.basis=='Craft')
 PadChat_Toggle();spoke(1,0,'Sales')
 assert(P.tool.items[1].summary.sum==67 and P.hint2.text:find('Cost') and P.hint2.text:find('PO%-0001') and P.keyboardHint.text:find('Profit') and P.keyboardHint.text:find('2 of 2 sales with costs'))
 hit('PADDRIGHT');assert(P.tool.items[1].summary.sum==213 and P.tool.items[1].label:find('PO%-0002'))
 hit('PADDLEFT');hit('PAD1');hit('PAD2');assert(row2.cost==106)
 local r=sell(1,200);assert(not r.cost)""",
 'close identical sales and a drifting countdown':receipts+"""
  add('seller',dye,9,1737,86,epoch-20);add('seller',dye,9,1737,86,epoch-11)
  event('MAIL_SHOW')
  local s=P.db.materialPrefs.A
  assert(#s.receipts==2)
  local first,second=s.receipts[2],s.receipts[1]
  first.basis='Manual';first.cost=1234
  mail[2].at=mail[2].at+2
  epoch=epoch+20;event('MAIL_INBOX_UPDATE')
  assert(#s.receipts==2 and first.cost==1234 and s.receipts[1]==second,'same paid pair was counted twice')
  add('seller',dye,9,1737,86)
  event('MAIL_INBOX_UPDATE')
  assert(#s.receipts==3 and s.receipts[3]==first,'a genuinely new copy must count')
  """,
 'overlapping countdowns preserve independent deliveries':receipts+"""
  add('buyer',1,2,100,nil,epoch-30);add('buyer',1,2,100,nil,epoch-17)
  event('MAIL_SHOW');local s=P.db.materialPrefs.A
  assert(#s.receipts==2 and #s.costLots==2)
  mail[1].at=epoch-21;mail[2].at=epoch-10
  epoch=epoch+20;event('MAIL_INBOX_UPDATE')
  assert(#s.receipts==2 and #s.costLots==2,'an ambiguous match must leave the second receipt available')
  epoch=epoch+20;event('MAIL_INBOX_UPDATE')
  assert(#s.receipts==2 and #s.costLots==2)
  """,
 'two deliveries with the same price split across orders':receipts+"""
  buy(1,5,500);buy(1,5,500)
  add('buyer',1,2,200);add('buyer',1,3,300)
  add('buyer',1,2,200,nil,epoch-9);add('buyer',1,3,300,nil,epoch-9)
  event('MAIL_SHOW');local s=P.db.materialPrefs.A
  assert(#s.receipts==2 and #s.costLots==4)
  mail[1].at=epoch+2;mail[2].at=epoch+2
  epoch=epoch+20;event('MAIL_INBOX_UPDATE')
  assert(#s.receipts==2 and #s.costLots==4 and #s.receipts[1].parts==2 and #s.receipts[2].parts==2)
  """,
 'partial invoice gap':receipts+"""
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30 end
 local invoice=GetInboxInvoiceInfo
 add('seller',dye,9,1737,86);add('buyer',2,2,23)
 event('MAIL_SHOW');local s=P.db.materialPrefs.A;assert(#s.receipts==2)
 epoch=epoch+12;function GetInboxInvoiceInfo(i) if i==1 then return nil end;return invoice(i) end
 event('MAIL_INBOX_UPDATE');epoch=epoch+2;event('MAIL_INBOX_UPDATE')
 GetInboxInvoiceInfo=invoice;epoch=epoch+10;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==2,'duplicated a partially hidden receipt')
 add('seller',dye,9,1737,86);event('MAIL_INBOX_UPDATE');assert(#s.receipts==3)
 table.remove(mail,3);event('MAIL_INBOX_UPDATE')
 epoch=epoch+12;add('seller',dye,9,1737,86);event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==4,'a genuine repeat sale disappeared')
 """,
 'invoice stream interrupted':receipts+"""
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30 end
 add('seller',dye,9,1737,86);event('MAIL_SHOW');local s=P.db.materialPrefs.A
 local count,invoice=GetInboxNumItems,GetInboxInvoiceInfo
 epoch=epoch+12;function GetInboxNumItems()return nil end;event('MAIL_INBOX_UPDATE')
 GetInboxNumItems=count;function GetInboxInvoiceInfo()return nil end;event('MAIL_INBOX_UPDATE')
 GetInboxInvoiceInfo=invoice;epoch=epoch+12;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==1)
 add('seller',dye,9,1737,86);event('MAIL_INBOX_UPDATE');assert(#s.receipts==2)
 """,
 'stale days on repeated mailbox scans':receipts+"""
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30 end
 add('seller',dye,9,1737,86);add('buyer',1,2,201)
 event('MAIL_SHOW');local s=P.db.materialPrefs.A
 epoch=epoch+12;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==2 and #s.costLots==1,'recounted unchanged invoices')
 add('seller',dye,9,1737,86)
 epoch=epoch+35;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==3 and #s.costLots==1,'distinct identical sale')
 mail={};event('MAIL_INBOX_UPDATE')
 epoch=epoch+22;add('seller',dye,9,1737,86);event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==4,'new mail after empty inbox')
 event('MAIL_CLOSED');epoch=epoch+25;event('MAIL_SHOW')
 assert(#s.receipts==5,'new visit')
 """,
 'stale split delivery then countdown resumes':receipts+"""
 local normal=GetInboxHeaderInfo
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30 end
 buy(1,5,510);add('buyer',1,2,200);add('buyer',1,3,310);event('MAIL_SHOW')
 local s=P.db.materialPrefs.A
 epoch=epoch+18;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==1 and #s.receipts[1].parts==2 and #s.costLots==2)
 GetInboxHeaderInfo=normal
 epoch=epoch+33;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==1 and #s.costLots==2)
 event('PLAYER_LEAVING_WORLD');assert(not P.invoiceView)
 """,
 'stale seller invoice spends costs just once':receipts+"""
 local s=inputs();craft('first')
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,payout(i),0,30 end
 add('seller',dye,1,174,9);event('MAIL_SHOW')
 local first=s.receipts[1].cost;assert(first)
 epoch=epoch+13;event('MAIL_INBOX_UPDATE')
 add('seller',dye,1,183,9);epoch=epoch+17;event('MAIL_INBOX_UPDATE')
 assert(#s.receipts==4 and s.receipts[1].cost+first==213)
 """,
 'paid invoices only':receipts+"""
 add('seller',dye,1,100,5);add('seller',dye,1,200,10)
 add('seller',dye,1,300,15);add('seller',dye,1,400,20)
 add('seller',dye,1,500,25);add('seller_temp_invoice',dye,1,600,30)
 add('seller',dye,1,700,35);add('seller',dye,1,800,40)
 function GetInboxHeaderInfo(i)
  local amount=({150,0,340,435,530,625,999})[i]
  return nil,nil,nil,nil,amount,i==4 and 1 or 0,29,i==3 and 1 or nil,nil,i==5
 end
 event('MAIL_SHOW');epoch=epoch+15;event('MAIL_INBOX_UPDATE')
 local rows=P.db.materialPrefs.A.receipts
 assert(#rows==1 and rows[1].total==100 and rows[1].paidMail)
 """,
 'historical paired refresh bursts':receipts+"""
 market();P:AuctionReport('ahSales')
 local st=P.db.materialPrefs.A
 local rows=st.receipts
 local function put(name,at,life,paid)
  table.insert(rows,1,{kind='sold',name=name,total=100,qty=1,cut=5,deposit=3,at=at,expiry=at+life,paidMail=paid})
 end
 for i=0,8 do
  local at=epoch-120+12*i
  put('Plans: Blue Glittering Axe',at,2558741)
  put('Scroll: UPDOG',at,2563975)
  if i==0 or i==1 then put('Scroll: UPDOG',at,2563975) end
 end
 put('Plans: Blue Glittering Axe',epoch,2558741,true);put('Scroll: UPDOG',epoch,2563975,true)
 P:AuctionReport('ahSales')
 assert(#P.tool.items==5 and P.tool.items[1].summary.received==475 and #st.receipts==22)
 P:AuctionReport('ahSummary');assert(P.tool.items[1].overview.sales==5)
 """,
 'confirmed losses only':expired+"""
 P:ObserveSellDeposit();assert(P.sellPreview)
 sell.GetQuantity=function()return 4 end;sell.Deposit.GetAmount=function()return 0 end
 P:ObserveSellDeposit();assert(not P.sellPreview)
 sell.GetQuantity=function()return 2 end;sell.Deposit.GetAmount=function()return 20 end
 post(23);owned={};event('OWNED_AUCTIONS_UPDATED');overview(0)
 event('AUCTION_CANCELED',23);event('AUCTION_CANCELED',23);event('AUCTION_CANCELED',999);overview(20)
 epoch=epoch+400;post(24);epoch=epoch+600
 add('seller',dye,2,550,27)

 event('MAIL_SHOW');epoch=epoch+12;event('MAIL_INBOX_UPDATE');overview(40)
 assert(#P.tool.items==8 and P.tool.items[7].label:find('Expired') and P.tool.items[8].label:find('Cancelled'))
 event('MAIL_INBOX_UPDATE');event('AUCTION_CANCELED',24);overview(40)
 P:AuctionReport('ahSales');assert(P.tool.items[1].summary.total==0 and #P.db.materialPrefs.A.receipts==0)
 epoch=epoch+200;post(25);post(26);epoch=epoch+600;returned()
 event('MAIL_INBOX_UPDATE');overview(40)
 add('seller',dye,2,550,27)
 event('MAIL_INBOX_UPDATE');overview(80)
 event('MAIL_INBOX_UPDATE');overview(80)
 assert(#P.db.materialPrefs.A.receipts==0)
 epoch=epoch+300;post(27);epoch=epoch+30;post(28);epoch=epoch+600;returned();returned()
 event('MAIL_INBOX_UPDATE');overview(80)
 """,
 'confirmed offer survives a partial refresh':postings+"""
  post(23)
  local row=owned[1]
  row.buyoutAmount=nil;review()
  row.buyoutAmount=550;review()
  event('AUCTION_CANCELED',23);event('AUCTION_CANCELED',23);overview(20)
  assert(#P.db.materialPrefs.A.receipts==0)
 """,
 'wait for a complete listing':postings+"""
  local function create(id)
   P:ObserveSellDeposit();event('AUCTION_HOUSE_AUCTION_CREATED',id)
   owned={{auctionID=id,status=0,itemKey={itemID=dye},quantity=2,timeLeftSeconds=600}}
   local offer=review()[id];assert(offer and not offer.confirmed)
  end
  create(23);event('AUCTION_CANCELED',23);overview(0)
  create(24);owned[1].buyoutAmount=550;assert(review()[24].confirmed)
  event('AUCTION_CANCELED',24);overview(20)
 """,
 'contradiction invalidates even a partial row':postings+"""
  post(23);owned[1].buyoutAmount=520;owned[1].quantity=nil;assert(not review()[23])
  post(24);owned[1].itemKey=nil;owned[1].quantity=1;assert(not review()[24])
  post(25);owned[1].buyoutAmount=nil;owned[1].itemKey.itemID=5;assert(not review()[25])
  post(26);owned[1].buyoutAmount=0;assert(not review()[26])
  for id=23,26 do event('AUCTION_CANCELED',id) end
  overview(0)
 """,
 'sold status overrides an earlier cancellation':postings+"""
  post(23);event('AUCTION_CANCELED',23);overview(20)
  owned[1].status=1;owned[1].quantity=nil;review()
  event('AUCTION_CANCELED',23);overview(0)
  assert(#P.db.materialPrefs.A.receipts==0)
 """,
 'cached countdown preserves the verified deadline':expired+"""
  post(23);local deadline=epoch+600
  epoch=epoch+300;assert(review()[23].ends==deadline)
  owned[1].timeLeftSeconds=0;assert(review()[23].ends==deadline)
  epoch=deadline;returned();event('MAIL_SHOW');overview(20)
  epoch=epoch+300;event('MAIL_INBOX_UPDATE');overview(20)
 """,
 'all close expiries need distinct proof':expired+"""
  post(23);epoch=epoch+30;post(24);epoch=epoch+600
  returned();event('MAIL_SHOW');overview(0)
  returned();event('MAIL_INBOX_UPDATE');overview(0)
  mail[2].at=epoch-30;event('MAIL_INBOX_UPDATE');overview(40)
  epoch=epoch+20;mail[2]=nil;event('MAIL_INBOX_UPDATE');overview(40)
  assert(#P.db.materialPrefs.A.receipts==0)
 """,
 'cached return cannot pay for another expiry':expired+"""
  post(23);epoch=epoch+300;post(24);epoch=epoch+300
  local header=GetInboxHeaderInfo
  function GetInboxHeaderInfo(i)return nil,nil,'Auction House','Auction expired: Magenta Dye',0,0,30,1,false,false,false,false end
  returned();event('MAIL_SHOW');overview(20)
  for i=1,6 do epoch=epoch+50;event('MAIL_INBOX_UPDATE');overview(20) end
  GetInboxHeaderInfo=header;returned()
  event('MAIL_INBOX_UPDATE');overview(40)
 """,
 'conflicting or unrelated return evidence':expired+"""
  post(23);event('AUCTION_CANCELED',23);epoch=epoch+60;post(24);epoch=epoch+600
  returned(epoch-60);returned();event('MAIL_SHOW');overview(20)
  function GetInboxItem()return 'Magenta Dye',dye,123,1 end
  event('MAIL_INBOX_UPDATE');overview(20)
  assert(#P.db.materialPrefs.A.receipts==0)
 """,
 'stale timers cannot cascade between identical listings':expired+"""
  post(23);epoch=epoch+300;post(24);epoch=epoch+300;post(25);epoch=epoch+300
  local header=GetInboxHeaderInfo
  local cached=epoch
  function GetInboxHeaderInfo(i)
   return nil,nil,'Auction House','Auction expired: Magenta Dye',0,0,30-(cached-mail[i].at)/86400,1,false,false,false,false
  end
  returned(epoch-300);returned();event('MAIL_SHOW');overview(40)
  epoch=epoch+300;mail[1],mail[2]=mail[2],mail[1];event('MAIL_INBOX_UPDATE');overview(40)
  GetInboxHeaderInfo=header;returned();event('MAIL_INBOX_UPDATE');overview(60)
 """,
 'withdrawn sell preview cannot supply a deposit':postings+"""
  for id=23,25 do
   sell.Deposit.GetAmount=function()return 20 end
   P:ObserveSellDeposit();assert(P.sellPreview)
   sell.Deposit.GetAmount=function()if id==23 then return 0 elseif id==24 then return nil else error('unavailable') end end
   P:ObserveSellDeposit();assert(not P.sellPreview)
   event('AUCTION_HOUSE_AUCTION_CREATED',id)
   owned={{auctionID=id,status=0,itemKey={itemID=dye},quantity=2,buyoutAmount=550,timeLeftSeconds=600}}
   assert(not review()[id]);event('AUCTION_CANCELED',id)
  end
  overview(0)
 """,
 'cleared sell form still matches the just posted item':postings+"""
  P:ObserveSellDeposit();assert(P.sellPreview)
  sell.GetItem=function()return nil end;sell.Deposit.GetAmount=function()return 0 end
  P:ObserveSellDeposit();assert(P.sellPreview)
  event('AUCTION_HOUSE_AUCTION_CREATED',23)
  owned={{auctionID=23,status=0,itemKey={itemID=dye},quantity=2,buyoutAmount=550,timeLeftSeconds=600}}
  assert(review()[23].confirmed);event('AUCTION_CANCELED',23);overview(20)
 """,
 'deposit detail includes the full total':expired+"""
  for i=1,12 do post(i) end
  for i=1,11 do event('AUCTION_CANCELED',i) end
  overview(220);assert(P.tool.items[6].note:find('11 cancelled') and P.tool.items[6].note:find('10'))
  assert(#P.tool.items==16)
 """,
 'mail repeats and duplicates':receipts+"""buy(1,2,200);buy(1,2,200)
 add('buyer',1,2,200);add('buyer',1,2,200);add('buyer',2,2,200)
 local s=collect();assert(#s.receipts==3 and #s.costLots==3 and s.nextPO==3)
 assert(s.receipts[2].po~=s.receipts[3].po)
 epoch=epoch+200;add('buyer',1,2,200);collect();assert(#s.receipts==4 and #s.costLots==4)""",
 'split delivery':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);event('MAIL_SHOW')
 add('buyer',1,3,310);local s=collect()
 assert(#s.receipts==1 and s.receipts[1].total==510 and s.receipts[1].qty==5 and #s.receipts[1].parts==2)
 assert(#s.costLots==2 and s.costLots[1].orders[1]==s.costLots[2].orders[1])""",
 'fifo direct and inferred':receipts+"""local s=inputs()
 epoch=epoch+12;add('buyer',1,2,500);add('buyer',2,1,18);collect()
 local row=sell(2,270);assert(row.cost==213 and row.basis=='Recipe')
 craft('cast-x');local nextRow=sell(2,200);assert(nextRow.cost==518 and nextRow.basis=='Craft')
 assert(not sell(2,210).cost)""",
 'wrong split price':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);add('buyer',1,3,309)
 local s=collect();assert(#s.receipts==3 and #s.costLots==2 and not s.receipts[3].parts)
 assert(s.costLots[1].orders[1]~=s.costLots[2].orders[1])""",
 'wrong split quantity':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);add('buyer',1,2,310)
 local s=collect();assert(#s.receipts==3 and #s.costLots==2 and not s.receipts[3].parts)""",
 'mixed lot and later prices':receipts+"""add('buyer',1,1,100);add('buyer',1,1,350);add('buyer',2,1,15)
 collect();craft('cast-z')
 add('buyer',1,5,5000);collect()
 local r=sell(2,180);assert(r.cost==465 and #r.orders==3)""",
 'manual overrides persist':receipts+"""inputs();craft('cast')
 local r=sell(2,500);assert(r.cost==213)
 PadChat_Toggle();spoke(1,0,'Sales');hit('PAD1');hit('PADDDOWN');hit('PADDDOWN');hit('PADDRIGHT');hit('PADDDOWN');hit('PAD1')
 assert(r.cost==214 and r.basis=='Manual')
 add('seller',dye,2,500,10,r.at);collect();assert(r.cost==214)""",
 'mail older than stock':receipts+"""inputs();craft('first')
 assert(not sell(2,120,epoch-86400).cost)
 assert(sell(2,120).cost==213)""",
 'untracked ingredient':receipts+"""add('buyer',1,2,500);collect()
 craft('first');add('buyer',2,1,15);collect()
 assert(not sell(2,125).cost and not sell(2,150).cost)""",
 'ignored events':receipts+"""local s=inputs()
 P:RecordCraft('target','cast',2329);P:RecordCraft('player','unrelated',1)
 recipe.yieldMax=5;craft('variable')
 assert(#s.costLots==2 and not sell(1,130).cost)""",
 'character separation':receipts+"""local s=inputs();craft('cast')
 guid='B';add('seller',dye,2,230,10);collect()
 assert(not P.db.materialPrefs.B.receipts[1].cost)
 guid='A';assert(sell(2,230).cost==213)""",
 'house detection':"""local id=9857
 function UnitGUID(unit) if unit=='npc' then return 'Creature-0-1-2-3-'..id..'-12345' end end
 visit('CLOSED');visit('SHOW')
 local t=manual();respond()
 assert(t.book.rate==15 and not t.book.assumed and P.recipeRate==15)
 id=8670;assert(P:RecipeHouse()==5)
 id=0;function GetRealZoneText()return 'Unknown area' end
 local rate,assumed=P:RecipeHouse();assert(rate==5 and assumed)
 C_Map={GetAreaInfo=function(i) if i==440 then return 'Unknown area' end end}
 assert(P:RecipeHouse()==15)
 visit('CLOSED');assert(not P.recipeRate)""",
 'filter':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();respond()
 local b=t.book;local marketModel=P.model
 b.items[1].name='Elixir of Greater Strength';b.items[2].name='Elixir of Strength'
 b.groups[2].items[1].name='Elixir'
 hit('PADDUP');hit('PADDUP');assert(P.topKey=='profession')
 hit('PADDRIGHT');assert(P.topKey=='recipeSearch')
 hit('PAD1');assert(not P.tool and P.searchField.recipeEdit and P.model.recipeFilter)
 P:SetText('elixer strenght');assert(#P:RecipeMatches()==2 and P:RecipeMatches()[1]==b.items[2])
 P:SetText('no match');hit('PADFORWARD');assert(not P.tool and P.searchField.recipeEdit)
 P:SetText('elixir');hit('PADFORWARD')
 assert(P.model==marketModel and P.tool==t and #b.items==2 and b.items[1].name=='Elixir of Strength')
 assert(b.filter and P.recipePanel.clearFilter:IsShown())
 hit('PADDDOWN');hit('PAD1');assert(b.right);hit('PAD2');hit('PAD2');assert(not b.filter and #b.items==7)
 local p=P.recipePanel
 p.filter.scripts.OnMouseDown(p.filter,'LeftButton');p.filter.scripts.OnClick(p.filter,'LeftButton');P:SetText('elixir');hit('PAD2');assert(P.tool==t and not b.filter)
 toolbarClick(p.profession);toolbarClick(p.popup.rows[2]);assert(b.group==2 and not b.filter)
 hit('PAD3');assert(b.group==1)""",
 'inline recipe field':"""local t=manual();respond()
 local p=P.recipePanel;local box=p.recipeInput
 assert(p.prompt.text=='Filter recipes...' and p.product.text.text==('Search'..string.char(10)..'AH') and P.hint2.text:find('Left  Search AH'))
 local old=P:GetText()
 local function typeName(s)
  box:SetText(s);box.scripts.OnTextChanged(box,true)
  assert(P.tool==t and P:GetText()==old and box:GetText()==s and GetCurrentKeyBoardFocus()==box)
 end
 t.book.items[1].name='Elixir of Greater Strength'
 t.book.items[2].name='Strength'
 box:SetFocus();box.scripts.OnEditFocusGained(box)
 typeName('str');assert(#t.book.items==2 and t.book.items[1].name=='Strength')
 typeName('STRength');assert(#t.book.items==2)
 assert(p.left.text:find('^Recipes') and p.right.text:find('^Ingredients') and p.divider:IsShown())
 typeName('nonsense');assert(p.noMatch:IsShown() and not p.product:IsShown() and not p.rows[1]:IsShown())
 assert(not p.divider:IsShown() and not p.columnHeadings[1].bar:IsShown() and not p.columnHeadings[2].band:IsShown())
 hit('PADFORWARD');assert(not t.book.edit)
 box:SetFocus();typeName('elixir');assert(#t.book.items==1 and not p.noMatch:IsShown())
 box.scripts.OnEnterPressed(box);assert(not GetCurrentKeyBoardFocus() and t.book.filter)
 box:SetFocus();box.scripts.OnEscapePressed(box);assert(not GetCurrentKeyBoardFocus() and not t.book.filter and #t.book.items==7)
 box:SetFocus();typeName('elixir');wire('strength.');P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(not P.tool and P:GetText()=='strength')
 hit('PADFORWARD');assert(P.tool==t and #t.book.items==2 and box:GetText()=='strength')
 box:SetFocus();typeName('nope');hit('PAD2');assert(not t.book.filter and not t.book.miss and not p.noMatch:IsShown())
 box:SetFocus();typeName('Elixir');hit('PAD3');assert(not GetCurrentKeyBoardFocus())
 box:SetFocus();visit('CLOSED');assert(not P.open and not GetCurrentKeyBoardFocus() and P:GetText()=='old draft')""",
 'voice filter':"""local t=manual()
 local p=P.recipePanel;local prev=P:GetText()
 t.book.items[1].name='Elixir of Strength'
 p.filter.scripts.OnMouseDown(p.filter,'LeftButton');p.filter.scripts.OnClick(p.filter,'LeftButton')
 respond();assert(P.searchField.recipeEdit and not P.tool)
 wire('strength.');P:CommitDirectVoice()
 assert(P:GetText()=='strength' and P.keyboardHint.text:find('Elixir of Strength') and not P.tool)
 P:PTTReleaseFocus();hit('PADFORWARD')
 assert(P.tool==t and #t.book.items==1 and t.book.filter and P:GetText()==prev)
 p.clearFilter.scripts.OnMouseDown(p.clearFilter,'LeftButton');p.clearFilter.scripts.OnClick(p.clearFilter,'LeftButton');assert(#t.book.items==7 and not t.book.filter)""",
 'late voice':"""local t=manual();respond();local prev=P:GetText()
 P:BookAction(t,'recipeSearch');wire('strength.')
 hit('PAD2');P:CommitDirectVoice()
 assert(P.tool==t and P:GetText()==prev and not t.book.filter)""",
 'hold during refresh':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();local b=t.book
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'}
 b.items[1].name='Elixir of Strength'
 hit('PAD1');assert(b.right);local old=t.items
 edge('PAD3','Down');clock=clock+.3;P:LoadBookSelection(t,true);assert(old~=t.items)
 P.frame.scripts.OnUpdate(P.frame,.01);assert(P.tool==t and not P:RecipeSquareHeld())
 clock=clock+.22;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld() and P.tool==t and b.group==1)
 local probe=P.PrepareVoiceProbe
 function P:PrepareVoiceProbe()
  probe(self);assert(self.voiceProbeMarker:find('Recipe filter %%28Square%%29'),self.voiceProbeMarker)
 end
 wire('strength.')
 assert(not P:RecipeSquareHeld());edge('PAD3','Up')
 P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(P:GetText()=='strength' and b.group==1 and P.searchField.recipeEdit)
 hit('PADFORWARD');assert(P.tool==t and b.filter and #b.items==1)""",
 'cross from header':"""local t=manual();respond();P.topKey='recipeSearch';P:DrawTools()
 edge('PAD1','Down');P:LoadBookSelection(t,true);edge('PAD1','Up')
 assert(P.searchField.recipeEdit and not P.tool)
 P:SetText('oil');hit('PAD3');assert(P:GetText()=='oi')
 hit('PAD2');assert(P.tool==t)""",
 'hold from header':"""local t=manual();respond();P.topKey='recipeSearch';P:DrawTools()
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'}
 edge('PAD3','Down');clock=clock+.51;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld() and P.tool==t)
 clock=clock+2;P.frame.scripts.OnUpdate(P.frame,.01);assert(not P:RecipeSquareHeld())
 edge('PAD3','Up');assert(P.tool==t and not P.searchField.recipeEdit)
 edge('PAD3','Down');clock=clock+.51;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld());edge('PAD3','Up');assert(not P:RecipeSquareHeld())
 P:PrepareVoiceProbe();assert(not P.voiceProbeMarker:find('Square'))""",
 'disabled square':"""local t=manual();respond();P.db.voiceOptions={enabled=false,pad='RSTICK'}
 edge('PAD3','Down');clock=clock+.6;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(not P:RecipeSquareHeld());edge('PAD3','Up');assert(P.tool==t)""",
 'direct recipe talk':"""function P:ControllerBindingMode() return 'sony' end
 P.db.voiceOptions=P.db.voiceOptions or {};local v=P.db.voiceOptions
 v.enabled=true;v.pad='RSTICK';v.padMod='LTRIGGER';P.padInactive=nil
 local t=manual();respond();local prev=P:GetText()
 t.book.items[1].name='Elixir of Strength'
 assert(P.recipePanel.hold.text:find('Cross  Type') and P.recipePanel.hold.text:find('Hold  Square  Dictate'),P.recipePanel.hold.text)
 assert(not GetCurrentKeyBoardFocus())
 edge('PADLTRIGGER','Down');wire('strength.');edge('PADLTRIGGER','Up')
 P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(P.searchField.recipeEdit and P:GetText()=='strength')
 hit('PADFORWARD');assert(P.tool==t and #t.book.items==1 and t.book.filter and P:GetText()==prev)
 function P:ControllerBindingMode() return 'xbox' end
 hit('PAD2');P:DrawTools();assert(P.recipePanel.hold.text:find('A  Type') and P.recipePanel.hold.text:find('Hold  X  Dictate'))
 v.enabled=false;P:DrawTools();assert(not P.recipePanel.hold.text:find('Dictate'))""",
 'no recipe talk during edits':"""local t=manual();respond()
 hit('PADFORWARD');assert(t.book.edit);P:PrepareVoiceProbe()
 assert(P.tool==t and t.book.edit and not P.searchField.recipeEdit)
 hit('PAD2');P.tvActionFailed=true;P:PrepareVoiceProbe()
 assert(P.tool==t and not P.searchField.recipeEdit)""",
 'filter hold':"""active=true;P:ReadRecipeBook();active=false
 function P:ControllerBindingMode() return 'sony' end
 local t=manual();respond();local b=t.book
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'};P:DrawTools()
 local function hold(sec)
  edge('PAD3','Down');clock=clock+sec;P.frame.scripts.OnUpdate(P.frame,.01)
  if P:RecipeSquareHeld() then P:PrepareVoiceProbe();P:PTTReleaseFocus() end
  edge('PAD3','Up')
 end
 assert(P.recipePanel.hold.text:find('Hold  Square') and P.recipePanel.profession.text.text:find('Square'))
 hold(.6);assert(P.searchField.recipeEdit and not P.tool and b.group==1 and P.frame.h==540)
 hit('PAD2');assert(P.tool==t and P.frame.h==660)
 hold(.2);assert(b.group==2 and not P.searchField.recipeEdit)
 hit('PAD3');assert(b.group==1)
 hit('PAD1');assert(b.right);hold(.7);assert(P.searchField.recipeEdit)
 hit('PAD2');assert(P.tool==t and b.right)
 hit('PAD2');edge('PAD3','Down');hit('PADDDOWN');clock=clock+.6;edge('PAD3','Up')
 assert(P.tool==t and not P.searchField.recipeEdit and b.group==1)
 hit('PADFORWARD');hold(.7);assert(b.edit and not P.searchField.recipeEdit)
 hit('PAD2');function P:ControllerBindingMode()return 'xbox' end
 P:DrawTools();assert(P.recipePanel.hold.text:find('Hold  X'))
 edge('PAD3','Down');visit('CLOSED');clock=clock+.6;edge('PAD3','Up');assert(not P.open)""",
 'cost layout':"""local t=manual();respond();local p=P.recipePanel
 assert(p.totals:IsShown() and p.totals.lines[4][1].text=='Net profit')
 assert(p.totals.profitBand and p.parts[1].text.w==p.parts[1].w-61)
 assert(p.parts[1].stock.point[3]==-22 and p.parts[1].status.point[3]==-22)
 assert(p.parts[1].status.point[2]+p.parts[1].status.w<p.parts[1].stock.point[2])
 assert(p.parts[1].stock.point[2]+p.parts[1].stock.w==p.parts[1].w-10)
 assert(p.totals.lines[4][2].text=='+'..expectedMoney(0,9,0) and p.totals.margin.text=='90% margin')
 assert(p.rows[1].point[2]+p.rows[1].w+12==p.parts[1].point[2])
 for count=3,12 do t.items[count]=t.items[1] end
 for _,v in ipairs({{1,7},{.8,10},{.9,8},{1.15,5},{1.3,4}}) do
  P.db.appearance={keyboardSize=v[1]};P:PlaceKeyboard();P:DrawTools()
  local rows,visible=v[2],v[2]-2
  assert(t.book.lines==rows and P.frame.h==324+rows*48)
  assert(p.batch:IsShown() and not p.batch.mouseEnabled and -p.batch.point[3]+p.batch.h < -p.right.point[3])
  assert(-p.right.point[3]+p.right.h<=-p.parts[1].point[3])
  assert(p.parts[visible]:IsShown() and not (p.parts[visible+1] and p.parts[visible+1]:IsShown()))
  local y=p.totals.point[3]
  assert(p.totals:IsShown() and y<p.parts[visible].point[3]-44 and p.thumb:IsShown())
  hit('PAD1')
  for i=2,12 do
   hit('PADDDOWN');assert(t.index==i and p.totals:IsShown() and p.totals.point[3]==y)
   assert(p.parts[math.min(i,visible)].pos==i)
  end
  hit('PADDDOWN');assert(t.index==1 and p.parts[1].pos==1)
  hit('PADRSHOULDER');assert(t.index==visible+1)
  hit('PADLSHOULDER');assert(t.index==1);hit('PAD2')
 end
 hit('PADDDOWN');assert(p.totals:IsShown() and not p.thumb:IsShown())
 hit('PADFORWARD');assert(not p.totals:IsShown())
 hit('PAD2');assert(p.totals:IsShown())
 P:TypeRecipeFilter('zzzzz');assert(not p.totals:IsShown() and not p.priced:IsShown())""",
 'automatic density':"""local ids={}
 for i=1,26 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');local p=P.recipePanel
 local function check(n)
  local last=math.min(n,#t.book.items-math.floor((t.book.row-1)/n)*n)
  assert(t.book.lines==n and p.rows[last]:IsShown() and (not p.rows[last+1] or not p.rows[last+1]:IsShown()))
  local button=p.rows[1+(t.book.row-1)%n]
  assert(button.pos==t.book.row and button.point[3]==p.product.point[3])
  assert(P.frame.h==324+48*n and -P.hint.point[3]>131-p.rows[n].point[3]+44)
 end
 check(7);hit('PADRSHOULDER');assert(t.book.row==8);check(7)
 P.db.appearance={keyboardSize=.8};P:RefitPanels();check(10)
 hit('PADRSHOULDER');assert(t.book.row==18);check(10)
 hit('PADRSHOULDER');assert(t.book.row==26);check(10)
 hit('PADLSHOULDER');assert(t.book.row==18);check(10)
 P.db.appearance={keyboardSize=1};function UIParent:GetHeight()return 566 end
 P:RefitPanels();check(5)
 hit('PAD4');assert(P.priceScan.lines==5 and P.priceScan.page==4)
 respond(28);assert(P.searchField.rank.checked==26)
 check(5)
 function UIParent:GetWidth()return 810 end
 function P.frame:GetLeft()return 160 end
 function P.frame:GetRight()return 940 end
 P:RefitPanels();assert(not p.rank:IsShown())
 function UIParent:GetWidth()return 1500 end
 P:RefitPanels();assert(p.rank:IsShown())
 P:CloseTools();assert(P.frame.h==540)""",
 'readability':"""local t=manual();respond()
 local panel=P.recipePanel
 local row=panel.rows[1]
 local ingredient=panel.parts[1]
 local name='Elixir of Greater Arcane Protection'
 t.book.items[1].name=name
 local mat='Large Brilliant Shimmering Fragment'
 t.items[1].label=mat
 local function sample(line,limit)
  function line:IsTruncated()return #(self.text:gsub('|T.-|t','oo'))>limit end
 end
 sample(row.text,20);sample(row.margin,18);sample(ingredient.text,21);sample(P.hint2,75)
 for _,theme in ipairs(P.themeChoices) do
  P.db.appearance={theme=theme}
  for _,line in ipairs({row.text,row.margin,ingredient.text,ingredient.status,ingredient.stock}) do
   function line:SetTextColor(r,g,b)self.ink={r,g,b} end
   function line:GetTextColor()return unpack(self.ink) end
  end
  t.book.right=false;P:DrawTools()
  assert(row.text.text:sub(-3)=='...' and P.keyboardHint.text:find(name,1,true) and not P.hint2.text:find('Page'))
  assert(panel.totals:IsShown() and panel.totals.lines[1][2].text==expectedMoney(0,0,50) and P.recipePanel.totals.lines[3][2].text==expectedMoney(0,0,50))
  assert(row.margin.text:find('+'..expectedMoney(0,9,0),1,true) and not row.margin.text:find('...',1,true))
  assert(row.margin.ink[1]==row.text.ink[1])
  t.book.right=true;P:DrawTools()
  assert(P.keyboardHint.text:find(mat,1,true) and P.hint2.text:find('Left  Recipes'))
  assert(ingredient.status.ink[1]==ingredient.text.ink[1] and ingredient.stock.ink[1]==ingredient.text.ink[1])
  if theme=='Contrast' then assert(ingredient.status.ink[1]<.1 and row.text.ink[1]>.5) end
 end
 assert(t.book.items[1].name==name and t.items[1].label==mat)
 t.book.right=false;t.book.items[1].name='Oil';P:DrawTools()
 assert(P.hint2.text:find('Left  Search AH') and not P.keyboardHint.text:find('Elixir'))""",
 'tap':"""market();P:InitPTT()
 local cycle=widgets.PadChatPTTCycle.scripts.OnClick
 P.db.bindings.separateChannel=true;cycle();assert(not P.tool)
 P.db.bindings.separateChannel=false;cycle();assert(P.tool.auctionWheel)
 cycle();assert(P.tool.auctionWheel);hit('PAD2')
 P:Close();visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:SetText('still here')
 cycle();assert(P.tool.wheel and P:GetText()=='still here')""",
 'cache':"""local t,s=openRecipes();finish();assert(s.field==nil)
 P:Close();local t2,s2=openRecipes();assert(t2~=t and scans==0 and s==s2 and s2.complete)
 P:Close();visit('CLOSED');visit('SHOW');local t3,s3=openRecipes();assert(s3~=s and not s3.complete and scans==0)""",
 'bag first with older vial plans':"""local t=openRecipes();local b=t.book
 local r=b.items[b.row]
 local s=b.state
 s.plan[2329]=35;s.plan[r.id]=10;s.planOrder={[2329]=1,[r.id]=2}
 for _,recipe in ipairs({r,b.items[2]}) do recipe.parts={{item=3372,qty=1}} end
 assert(b.items[2].id==2329)
 function C_Item.GetItemNameByID(i) if i==3372 then return 'Leaded Vial' end end
 stock[3372]=10;P:LoadBookSelection(t)
 local view=P.recipePanel.parts[1]
 assert(view.stock.text=='10 / 10' and view.status.text=='In bags')
 assert(t.items[1].bags==10 and t.items[1].missing==0 and t.items[1].collect==0)
 hit('PADDRIGHT');hit('PAD1');assert(#queries==0 and not P.order)
 stock[3372]=6;event('BAG_UPDATE_DELAYED')
 assert(view.stock.text=='6 / 10' and view.status.text=='Bags 6   Buy 4')
 assert(t.items[1].missing==4 and s.plan[2329]==35)
 expectedLookup=true;hit('PAD1');assert(#queries==1 and queries[1]=='Leaded Vial')
 local job=P.searchField.job;local listing={commodity=true,quantity=500}
 assert(P:OrderQuantity(job,listing)==4)
 stock[3372]=10;assert(not P:OrderQuantity(job,listing))""",
 'bag changes override mail and prevent stale purchase':"""local t=openRecipes()
 t.book.state.plan[t.book.items[t.book.row].id]=10
 P.ordered={[2]={confirmed=true,qty=8}}
 P:LoadBookSelection(t)
 local j=t.items[1].item==2 and 1 or 2
 local view=P.recipePanel.parts[j]
 assert(t.items[j].missing==0 and view.status.text=='Ordered 8 - in transit')
 stock[2]=10;event('BAG_UPDATE_DELAYED')
 assert(view.status.text=='In bags' and view.stock.text=='10 / 10' and P.ordered[2].confirmed)
 stock[2]=nil;event('BAG_UPDATE_DELAYED')
 assert(view.status.text=='Count unavailable' and not t.items[j].missing)
 t.index=j;t.book.right=true;hit('PAD1');assert(#queries==0 and not P.order)""",
 'shared':"""local t,s=openRecipes();finish()
 hit('PADFORWARD');hit('PADDUP');hit('PAD1');hit('PAD2');hit('PADDDOWN')
 local function herbRow()
  for _,v in ipairs(t.items) do if v.item==2 then return v end end
 end
 assert(herbRow().bags==2 and herbRow().missing==0 and herbRow().qty==1)
 hit('PADFORWARD');hit('PADDUP');hit('PAD1');assert(herbRow().missing==0 and herbRow().qty==2)
 hit('PAD2');hit('PADDUP');assert(herbRow().missing==0)
 P:ShoppingList()
 assert(P.tool.auction=='ahList' and P.tool.items[1].item==2 and P.tool.items[1].missing==2)""",
 'professions':"""active=true;P:ReadRecipeBook();active=false
 lots[#lots+1]={199001,1,5000}
 local t,s=openRecipes();assert(#t.book.groups==2 and #s.recipes==7);finish()
 assert(t.book.group==1 and s.priced==7 and s.best[1].r.profession=='Alchemy')
 hit('PAD3');s=P.searchField.rank;finish();assert(#s.recipes==1 and s.best[1].r.profession=='Cooking')
 assert(P.recipePanel.rank.lines[1].button.pick.r.profession=='Cooking' and P.recipePanel.profession.text.text:find('Cooking'))
 hit('PAD2');if not P.tool then hit('PAD1') end
 spoke(-1,-1,'Recipes');chooseRanking();hit('PAD4');assert(P.tool.book.ranked and P.channel.text:find('Cooking'))
 local top=P.tool;moveHouse(top);assert(top.book.ranked and top.book.items[1].id==99001)
 hit('PAD1');assert(top.book.right and #top.items==2)""",
 'additional profession':"""local get=GetProfessionInfo
 function GetProfessions()return 1,2,3 end
 function GetProfessionInfo(i)if i==2 then return 'First Aid',1,10,100,1,0,129 end return get(i) end
 known[90011]=true
 function C_TradeSkillUI.GetProfessionSpells(id) if id==129 then return {90011,90011} end end
 lots[#lots+1]={190011,1,5000}
 local t,s=openRecipes();hit('PAD3');s=P.searchField.rank;finish();assert(s.priced==1 and s.best[1].r.profession=='First Aid')""",
 'docked window ignores legacy ranking position':"""local t,s=openRecipes();finish()
 local side=P.recipePanel.rank
 assert(P.frame.w==780 and P.frame.pcBookSpan==1070 and not side.pcGrip and side.w==246)
 for _,x in ipairs({.1,.9}) do
  P:SavePosition('ranking',{x=x,y=1})
  P:DrawTools()
  assert(side.point[1]=='TOPLEFT' and side.point[2]==P.recipePanel.drawer and side.point[4]==16 and side.point[5]==-56)
  assert(side.point[4]+side.w==P.recipePanel.drawer.w-16 and side.h-side.point[5]==P.frame.h-20)
  assert(P:WindowPosition('ranking').x==x)
 end
 P:CloseTools();assert(P.frame.w==780 and not P.recipePanel:IsShown())""",
 'side':"""local t,s=openRecipes();hit('PADDDOWN');finish()
 assert(t.book.row==2 and s.complete and #s.best==6 and s.priced==7 and s.best[6].net==45)
 assert(s.best[1].net==900 and s.best[5].net==520)
 local panel=P.recipePanel.rank
 assert(panel:IsShown() and panel.lines[1][1].text:find('A Stone'))
 moveHouse(t);assert(s.best[1].net==800)
 clock=clock+61;P:PollMarket(.1);assert(P:RecipeMargin(t,s.best[1].r).age>=61 and s.complete)
 clock=clock+900;P:PollMarket(.1);assert(s.complete and #s.best==6 and scans==0)""",
 'depth':"""local t,s=openRecipes();finish()
 hit('PADFORWARD');hit('PADDUP');hit('PADDUP');hit('PAD1')
 local v=P:RecipeMargin(t,t.book.items[1])
 assert(v.cost==190 and v.sales==3000 and v.cut==150 and v.net==2660)
 assert(P.recipePanel.rows[1].percent.text:find('88%.7%% margin'))
 local totals=P.recipePanel.totals
 assert(totals:IsShown() and totals.lines[4][1].text=='Profit for 3' and totals.lines[4][2].text=='+'..expectedMoney(0,26,60))
 assert(totals.lines[1][2].text==expectedMoney(0,1,90) and totals.lines[2][1].text=='Sell 3')
 assert(t.book.right and t.items[1].missing==1)
 hit('PADFORWARD');hit('PADLTRIGGER');hit('PAD1')
 assert(not t.book.state.plan[11459])""",
 'small':"""function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 810 end
 market();spoke(-1,-1,'Recipes');chooseRanking();hit('PAD4');P:PollMarket(.1);finish()
 assert(P.tool.book.ranked and #P.tool.book.items==6 and not P.recipePanel.rank)
 hit('PAD1');assert(P.tool.book.right)
 hit('PAD2');hit('PAD2');assert(not P.tool.book.ranked)""",
 'insufficient':"""lots[1][2]=1;lots[2][1]=999;local t,s=openRecipes();finish()
 assert(#s.best==0 and s.priced==0 and not P:RecipeMargin(t,t.book.items[1]))""",
 'incomplete':"""lots[4][4]=true;local t,s=openRecipes();finish()
 assert(s.priced==6 and s.best[1].net==805 and not P:RecipeMargin(t,t.book.items[1]))""",
 'defer':"""function api.IsThrottledMessageSystemReady()return false end
 local t,s=openRecipes();assert(s.running and scans==0)
 visit('CLOSED');P:PollMarket(.1);assert(not P.rankScan and scans==0)""",
 'sliced':"""for i=1,320 do lots[#lots+1]={999,1,2} end
 local t,s=openRecipes();finish();assert(s.cursor==160 and not s.complete)
 P:PollMarket(.1);P:PollMarket(.1);assert(s.complete and scans==0)""",
 'cancel':"""local t,s=openRecipes();a.BuyDialog={IsVisible=visible};finish()
 assert(not s.complete and not P.rankScan)""",
 'all pages':"""local t=manual();local first=P.priceScan.id
 event('COMMODITY_SEARCH_RESULTS_UPDATED',999);assert(P.priceScan.id==first)
 respond();assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 assert(P:RecipeMargin(t,t.book.items[7]).net==900 and t.book.row==1)
 assert(P.searchField.rank.checked==7 and P.searchField.rank.priced==7)
 clock=clock+61;assert(P:RecipeMargin(t,t.book.items[1]).age>=61)
 clock=clock+900;assert(P:RecipeMargin(t,t.book.items[1]).age>=961)""",
 'one profession big queue':"""local ids={}
 for i=1,110 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');hit('PAD4');assert(#t.book.groups==2 and #P.priceScan.recipes==110)
 assert(#P.priceScan.ids==112 and P.recipePanel.prices.text.text:find('All'))
 local found={}
 function api.GetCommoditySearchResultInfo(id)
  assert(not found[id]);found[id]=true
  return {itemID=id,unitPrice=id==190110 and 5000 or id<100 and 10 or 1000,auctionID=id,quantity=10}
 end
 hit('PADRSHOULDER');local old=t.book.row
 respond(112);local s=P.searchField.rank
 assert(s.complete and s.priced==110 and s.checked==110 and #s.best==10)
 assert(s.best[1].r.profession=='Cooking' and s.best[1].net==4720)
 assert(t.book.row==old and t.book.group==2)
 local side=P.recipePanel.rank
 assert(side.h==P.panelHeight-76 and side.lines[10].button:IsShown() and P.recipePanel.drawer.title.text=='Top 10')
 assert(side.point[2]==P.recipePanel.drawer and side.point[4]==16 and side.point[5]==-56)
 assert(side.lines[10].button.slot==10 and side.lines[10].button.icon and not side.lines[10][1].text:find('10%. '))
 assert(P.recipePanel.profession.h==34 and P.recipePanel.filter.h==34 and P.recipePanel.recipeInput.h==30)
 assert(P.recipePanel.shopping.h==34 and P.recipePanel.category.h==34)
 local oldHeight=UIParent.GetHeight
 function UIParent:GetHeight()return 560 end
 P:RefitPanels()
 local tenth=side.lines[10].button
 assert(side:IsShown() and side.h==P.panelHeight-76 and side.note.point[3]<=tenth.point[3]-tenth.h)
 assert(side.note.h-side.note.point[3]<=side.h)
 UIParent.GetHeight=oldHeight;P:RefitPanels()
 assert(side.h==P.panelHeight-76 and side.seller:IsShown())
 local now=10000000;function time()return now end
 local b=t.book;b.state.observedSales={}
 for i=1,3 do b.state.observedSales[i]={id=s.best[i].r.output,qty=7+i,at=now} end
 b.seller=nil;P:DrawTools()
 assert(side.h<=P.panelHeight and side.sellerCount==3 and side.lines[10].button:IsShown())
 assert(side.point[1]=='TOPLEFT' or side.point[1]=='TOPRIGHT')
 assert(side.note.point[3]<=tenth.point[3]-tenth.h)
 assert(side.sellers[3].button.h-side.sellers[3].button.point[3]<=side.h)
 function UIParent:GetHeight()return 600 end
 P:RefitPanels()
 assert(side.step<32 and tenth.icon.w==side.step-6 and tenth.detail)
 assert(side.lines[10][2]:IsShown() and side.lines[10][2].text==s.best[10].label)
 assert(side.lines[10][1].point[2]+side.lines[10][1].w<4+side.lines[10][2].point[2])
 UIParent.GetHeight=oldHeight;P:RefitPanels()
 b.state.observedSales={};b.seller=nil;P:DrawTools()
 hit('PADDRIGHT');hit('PADDRIGHT')
 for i=2,10 do hit('PADDDOWN') end
 assert(t.book.rankCursor.btn.slot==10 and P.topKey=='rankPick')
 hit('PAD1');assert(t.book.items[t.book.row].id==s.best[10].r.id and t.book.right)
 local btn=side.lines[9].button
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(t.book.items[t.book.row].id==s.best[9].r.id)
 hit('PADDLEFT')
 assert(P:RecipeMargin(t,t.book.groups[2].items[1]).age>100)
 assert(P.recipePanel.priced.text:find('110 / 110 priced'))
 assert(found[1] and found[2] and not found[111459] and found[190110])
 hit('PAD2');if not P.tool then hit('PAD1') end
 spoke(-1,-1,'Recipes');chooseRanking();hit('PAD4');assert(P.tool.book.ranked and P.tool.book.items[1].id==90110)""",
 'disconnect while pricing':"""local t=manual();local scan=P.priceScan
 event('GAME_PAD_DISCONNECTED');assert(P.priceScan==scan and scan.running)
 respond();assert(scan.complete and not P.priceScan)""",
 'repeat':"""local t=manual();local original=P.priceScan;hit('PAD4');assert(P.priceScan==original and t.book.prices==original)
 respond();assert(P.searchField.rank.priced==7)""",
 'throttle':"""local t=manual();local id=P.priceScan.id;event('COMMODITY_SEARCH_RESULTS_UPDATED',id)
 function api.IsThrottledMessageSystemReady()return false end
 clock=clock+10;P:PollMarket(.1);assert(scans==1 and P.priceScan)
 clock=clock+50;P:PollMarket(.1);assert(scans==1 and P.priceScan and P.keyboardHint.text:find('Waiting'))
 clock=clock+65;P:PollMarket(.1);assert(scans==1 and not P.priceScan)""",
 'leave':"""local t=manual();hit('PAD2');clock=clock+1;P:PollMarket(.1)
 assert(not P.priceScan and scans==1)""",
 'close':"""manual();visit('CLOSED');assert(not P.priceScan);clock=clock+1;P:PollMarket(.1);assert(scans==1)""",
 'late snapshot':"""local t=manual(true);respond(9)
 local full=P.searchField.rank;assert(full.manual and full.priced==7 and not P.rankScan)
 event('REPLICATE_ITEM_LIST_UPDATE');P:PollMarket(.1);assert(P.searchField.rank==full)
 hit('PAD4');hit('PAD4');assert(P.priceScan and P:RecipeMargin(t,t.book.items[7]).net==900)""",
 'item and commodity':"""local t=manual()
 function api.HasFullItemSearchResults(key)return true end
 function api.GetNumItemSearchResults(key)return 2 end
 function api.GetItemSearchResultInfo(key,i)return {itemKey=key,quantity=1,auctionID=i,containsOwnerItem=i==1,buyoutAmount=i==1 and 1 or 2000} end
 event('ITEM_SEARCH_RESULTS_UPDATED',{itemID=111459,itemLevel=99});assert(P.priceScan.id==111459)
 event('ITEM_SEARCH_RESULTS_UPDATED',P.priceScan.key);clock=clock+1;P:PollMarket(.1)
 respond();assert(P:RecipeMargin(t,t.book.items[1]).net==1850 and P.searchField.rank.priced==7)""",
 'keep last on failure':"""local t=manual();respond()
 local old=P.searchField.rank;hit('PAD4')
 for i=1,8 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(not P.priceScan and P.searchField.rank==old and P:RecipeMargin(t,t.book.items[1]).net==900)
 assert(P.keyboardHint.text:find('No response'))""",
 'button':"""local t=manual(false,true)
 toolbarClick(P.recipePanel.actions);toolbarClick(P.recipePanel.prices)
 assert(P.priceScan and #P.priceScan.recipes==7 and scans==1)
 respond();assert(P.searchField.rank.priced==7)""",
 'margin':"""local t,s=openRecipes();finish()
 local row=P.recipePanel.rows[1]
 local side=P.recipePanel.rank
 assert(s.best[1].margin==90 and row.percent.text:find('90%% margin'))
 assert(side.lines[1][4].text=='1800%' and P.recipePanel.totals.lines[3][2].text==expectedMoney(0,0,50))
 moveHouse(t);assert(row.percent.text:find('80%% margin') and side.lines[1][4].text=='1600%')
 assert(P.recipePanel.totals.lines[3][2].text==expectedMoney(0,1,50))
 assert(math.abs(P:RecipeMargin(t,t.book.items[7]).margin+14)<0.0001)
 assert(P.recipePanel.rows[7].percent.text:find('%-14%% margin'))""",
 'large values stay whole':"""lots[4][3]=123456790
 local t,s=openRecipes();finish()
 local row=P.recipePanel.rows[1]
 function row.margin:GetStringWidth()return #(self.text:gsub('|T.-|t','oo'))*11 end
 P:DrawTools()
 local v=P:RecipeMargin(t,t.book.items[1])
 local copper=math.abs(v.net)
 local expected=expectedMoney(math.floor(copper/10000),math.floor(copper/100)%100,copper%100,12)
 assert(row.margin.text:find(expected,1,true) and not row.margin.text:find('...',1,true),row.margin.text)
 assert(row.margin:GetStringWidth()<=212)""",
 'break even':"""lots[4][3]=52;local t,s=openRecipes();finish()
 local v=P:RecipeMargin(t,t.book.items[1]);assert(v.net==0 and v.margin==0 and v.cut==2)
 assert(P.recipePanel.rows[1].percent.text:find('0%% margin'))""",
 'percentage basis':"""lots[1]={1,2,500000};lots[2]={1,4,1200000};lots[3]={2,1,250000};lots[4]={111459,1,1000000}
 local t,s=openRecipes();finish()
 local v=P:RecipeMargin(t,t.book.items[1])
 assert(v.net==200000 and v.margin==20 and v.cut==50000 and s.best[1].margin==20)
 assert(P.recipePanel.totals.lines[3][2].text==expectedMoney(5,0,0))""",
 'halfway':"""local t=manual()
 for i=1,4 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 for i=1,5 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(P.priceScan and P:RecipeMargin(t,t.book.items[1]).net==900)
 respond(14);assert(P.searchField.rank.priced==7 and P.searchField.rank.checked==7)""",
 'cold key':"""local t=manual(false,true);local orig=api.GetItemKeyInfo
 api.GetItemKeyInfo=function()return nil end
 hit('PAD4');assert(scans==0 and P.priceScan.wait)
 api.GetItemKeyInfo=orig;clock=clock+.2;P:PollMarket(.1);respond()""",
 'quick category and promote':"""local t=manual(false,true)
 P:BookAction(t,'pin');P:BookAction(t,'tab2')
 assert(#t.book.items==1);clock=clock+.4;P:PollMarket(.2)
 local s=P.priceScan;assert(s and s.section and #s.recipes==1 and #s.ids==3)
 hit('PAD4');assert(P.priceScan==s and not s.section);respond();assert(P.searchField.rank.priced==7)""",
 'category on its own':"""local t=manual(false,true)
 P:BookAction(t,'pin');P:BookAction(t,'tab2');clock=clock+.4;P:PollMarket(.2)
 respond(3);assert(P.searchField.rank.priced==1)
 hit('PAD4');respond(9);assert(P.searchField.rank.priced==7)""",
 'switch during scan':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();local id=P.priceScan.id
 hit('PAD3');assert(not P.priceScan)
 clock=clock+1;P:PollMarket(.1)
 assert(P.priceScan.profession=='Cooking' and P.priceScan.id==199001)
 event('COMMODITY_SEARCH_RESULTS_UPDATED',id);assert(P.priceScan.id==199001)
 respond(4);assert(P.searchField.rank.priced==1)""",
 'three quarters':"""local ids={}
 for i=1,108 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');local b=t.book
 local g=b.groups[b.group]
 for i,r in ipairs(g.items) do g.categories[r.id]=i<=40 and 'Potions' or i<=80 and 'Reagents' or i==108 and 'Camping' or 'Draughts' end
 P:BookAction(t,'pin');P:BookAction(t,'tab3')
 toolbarClick(P.recipePanel.actions);toolbarClick(P.recipePanel.prices)
 local function go(label)
  for i,tab in ipairs(b.tabs) do if tab.label==label then P:BookAction(t,'tab'..i);return end end
  error(label)
 end
 for i=1,83 do
  if i==58 then go('Reagents') elseif i==69 then go('Draughts') elseif i==83 then go('Camping') end
  event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1)
 end
 assert(P.priceScan.checked==81 and #b.items==1 and P.priceScan.id==g.items[108].output)
 for i=1,6 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(P.priceScan);respond(116);assert(P.searchField.rank.priced==108 and P:RecipeMargin(t,b.items[1]).net==900)""",
 'lost connection resume':"""local t=manual()
 for i=1,7 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 function api.IsThrottledMessageSystemReady()return false end
 clock=clock+5;P:PollMarket(.1);clock=clock+121;P:PollMarket(.2)
 assert(not P.priceScan and P.recipePanel.prices.text.text=='Resume')
 assert(P.hint.text:find('Resume') and P.keyboardHint.text:find('Prices kept'),P.keyboardHint.text)
 assert(P.keyboardHint.text:find('5 / 7'),P.keyboardHint.text)
 for i=1,5 do assert(P:RecipeMargin(t,t.book.items[i]).net==900) end
 P:Close();t=openRecipes();assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 function api.IsThrottledMessageSystemReady()return true end
 hit('PAD4');assert(P.priceScan.checked==5);respond(10)
 assert(P.searchField.rank.priced==7)
 P:Close();visit('CLOSED');visit('SHOW');t=openRecipes();assert(not P:RecipeMargin(t,t.book.items[1]))""",
 'sales icons from local recipe books':receipts+"""
 local state=collect()
 local data={
  {'Minor Arcane Elixir',247754,134728,60},
  {'Elixir of Lesser Agility',3390,134872,10},
  {'Elixir of Agility',8949,134873,1},
  {'Magenta Dye',249430,237071,3}}
 local book,rows={},{}
 for i,v in ipairs(data) do
  book[i]={name=v[1],output=v[2],icon=v[3],id=1000+i}
  rows[i]={kind='sold',name=v[1],id=i==1 and v[2] or nil,qty=v[4],at=epoch,total=1000,cut=50}
 end
 P.db.recipeBooks.A={[171]=book,[2937]={book[3]}}
 P.db.recipeBooks.B={[171]={{name='Magenta Dye',output=10,icon=27}}}
 state.receipts=rows
 state.observedSales={{id=8949,qty=1,at=epoch}}
 function C_Item.GetItemInfoInstant()end
 function C_Item.GetItemIconByID(id)if id==247754 then return 134728 else return 134400 end end
 PadChat_Toggle();spoke(1,0,'Sales');assert(#P.tool.items==4)
 for i,v in ipairs(data) do
  if i>1 then hit('PADDDOWN') end
  assert(P.tool.items[i].result.icon==v[3])
  assert(P.toolButtons[i].itemArt.icon.texture==v[3] and P.marketSummary.itemArt.icon.texture==v[3])
  assert(P.tool.items[i].summary.received==3800 and (i==1 or not rows[i].id))
 end
 hit('PAD1');assert(P.tool.auction=='ahCost' and P.marketSummary.itemArt.icon.texture==237071)
 hit('PAD2');assert(P.tool.index==4)
 function C_Item.GetItemIconByID(id)if id==249430 then return 771 end end
 P:AuctionReport('ahSales',4);assert(P.marketSummary.itemArt.icon.texture==771)
 book[5]={name='Magenta Dye',output=88,icon=99}
 P:AuctionReport('ahSales',4);assert(not P.tool.items[4].result.reportID and P.marketSummary.itemArt.icon.texture==134939)
 rows[4].id=249430;P:AuctionReport('ahSales',4);assert(P.marketSummary.itemArt.icon.texture==771)""",
 'deferred report art':receipts+"""local state=collect()
 state.observedSales={{id=4338,qty=14,at=epoch}}
 local requests,loaded=0,false
 function C_Item.GetItemInfoInstant(id)if loaded and id==4338 then return id,nil,nil,nil,555 end end
 function C_Item.GetItemIconByID()end
 function C_Item.GetItemNameByID(id)if loaded and id==4338 then return 'Cloth' end end
 function C_Item.RequestLoadItemDataByID(id)assert(id==4338);requests=requests+1 end
 PadChat_Toggle();spoke(1,0,'Sales');P:DrawTools()
 local t=P.tool
 assert(t.items[1].label=='Item 4338   x14' and requests==1)
 loaded=true
 P.openBindingOwner.scripts.OnEvent(nil,'ITEM_DATA_LOAD_RESULT',4338,true)
 assert(P.tool==t and t.items[1].label=='Cloth   x14' and t.index==1)
 assert(P.marketSummary.itemArt.icon.texture==555 and P.toolButtons[1].itemArt.icon.texture==555)
 hit('PADDRIGHT');P.openBindingOwner.scripts.OnEvent(nil,'ITEM_DATA_LOAD_RESULT',4338,true)
 assert(P.tool.auction=='ahBought' and requests==1)""",
 'sale cost mouse controls':receipts+"""
 local sale=sell(2,600);market();P:NoteInput(false);P:AuctionReport('ahSales')
 local function click(b,which)
  which=which or 'LeftButton'
  b.scripts.OnMouseDown(b,which);b.scripts.OnClick(b,which)
 end
 click(P.toolButtons[1]);assert(P.tool.auction=='ahCost' and P.hint2.text:find('right%-click'))
 click(P.toolButtons[1]);click(P.toolButtons[1],'RightButton')
 local s=P.tool.items[1].cost
 assert(s.amount==0)
 P.toolButtons[2].scripts.OnMouseWheel(P.toolButtons[2],1);assert(s.amount==1000)
 click(P.toolHeader.actions[2]);assert(s.amount==0)
 click(P.toolHeader.actions[1]);assert(P.tool.auction=='ahSales' and not sale.cost)
 click(P.toolButtons[1]);click(P.toolButtons[3]);click(P.toolButtons[4])
 assert(P.tool.auction=='ahSales' and sale.cost==1)
 """,
 'sale report':"""local epoch=11000000
 function time()return epoch end
 function GetInboxNumItems()return 4 end
 function GetInboxHeaderInfo()return nil,nil,nil,nil,2818,0,29 end
 function GetInboxInvoiceInfo(i)
  if i==3 then return 'buyer','Other',nil,100,100,10,5,0,0,0,1 end
  if i==4 then return 'seller_temp_invoice','Other',nil,100,100,10,5,0,0,0,1 end
  return 'seller','Magenta Dye','buyer',2440,2440,500,122,0,0,0,1
 end
 event('MAIL_INBOX_UPDATE');epoch=epoch+5;event('MAIL_INBOX_UPDATE')
 market();spoke(1,0,'Sales');assert(P.tool.auction=='ahSales' and #P.tool.items==2)
 assert(P.marketSummary.value.text=='Unknown' and P.marketSummary.source.text:find(expectedMoney(0,23,18),1,true) and P.tool.items[1].price=='Profit unknown' and P.channel.text:find(expectedMoney(0,46,36),1,true))
 local row=P.tool.items[1].receipt;assert(not row.buyer)
 hit('PAD1');assert(P.tool.auction=='ahCost')
 hit('PADDDOWN');hit('PADRSHOULDER');hit('PADRSHOULDER');hit('PADRSHOULDER')
 hit('PADDDOWN');hit('PADDDOWN');hit('PAD1')
 assert(row.cost==3000 and P.tool.auction=='ahSales' and P.tool.items[1].price:find(expectedMoney(0,6,82),1,true) and P.tool.items[1].summary.sum==-682)
 hit('PAD1');hit('PAD3');hit('PAD2');assert(row.cost==3000)
 hit('PADFORWARD');assert(P.tool.auction=='ahSales')
 hit('PADDRIGHT');assert(P.tool.auction=='ahBought')
 hit('PADDLEFT');assert(P.tool.auction=='ahSales')
 local tabs=P.toolHeader.reportTabs
 tabs[2].scripts.OnMouseDown(tabs[2],'LeftButton');tabs[2].scripts.OnClick(tabs[2],'LeftButton');assert(P.tool.auction=='ahBought')
 tabs[1].scripts.OnMouseDown(tabs[1],'LeftButton');tabs[1].scripts.OnClick(tabs[1],'LeftButton');assert(P.tool.auction=='ahSales')
 epoch=epoch+31*86400;P:AuctionReport('ahSales');assert(not P.tool.items[1].receipt)""",
 'recipe purchases':"""function time()return 12000000 end
 P.db.recipeBooks={A={[171]={{name='Magenta Dye',output=249430,yieldMin=1,yieldMax=1,parts={{item=1,qty=2},{item=2,qty=1}}}}}}
 local v={job={id=1},qty=10,total=5000,name='Flower'}
 P:SaveOrderReceipt(v);P:SaveOrderReceipt(v)
 P:SaveOrderReceipt({job={id=2},qty=2,total=24,name='Vial'})
 function GetInboxNumItems()return 1 end
 function GetInboxHeaderInfo()return nil,nil,nil,nil,4760,0,29 end
 function GetInboxInvoiceInfo(i)return 'seller','Magenta Dye',nil,5000,5000,10,250,0,0,0,2 end
 P:ReadSaleMail()
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDRIGHT')
 assert(#P.tool.items==2 and P.tool.items[1].summary.sum==5024)
 hit('PADDLEFT');hit('PAD1')
 local s=P.tool.items[1].cost;assert(s.suggested==2024 and not s.receipt.cost)
 hit('PAD2');assert(P.tool.items[1].price:find('Est.') and P.tool.items[1].summary.projected==2726 and P.tool.items[1].summary.sum==0)
 hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==2)""",
 'estimated materials and confirmed proceeds':receipts+"""local r=sell(2,600)
 epoch=epoch+90;P:RecordAsk(1,35);P:RecordAsk(2,21)
 PadChat_Toggle();spoke(1,0,'Sales')
 local v=P.tool.items[1];local s=v.summary
 assert(v.suggested==91 and not r.cost and r.estimateSource=='AH prices')
 assert(s.projected==499 and s.count==0 and s.estimates==1 and s.sum==0)
 assert(s.received==590 and s.gross==600 and s.fees==10)
 assert(P.keyboardHint.text:find('Est. profit') and P.keyboardHint.text:find('1 of 1 sales with costs') and P.hint2.text:find('AH prices'))
 epoch=epoch+15;P:RecordAsk(1,300)
 P:AuctionReport('ahSales');assert(P.tool.items[1].suggested==91 and not r.cost)
 hit('PAD1');hit('PAD2');assert(not r.cost)
 hit('PAD1');hit('PADDDOWN');hit('PADDDOWN');hit('PADDRIGHT');hit('PADDDOWN');hit('PAD1')
 assert(r.cost==92 and P.tool.items[1].summary.sum==498 and P.tool.items[1].summary.estimates==0)""",
 'partial and stale quotes':receipts+"""local r=sell(2,600)
 P:RecordAsk(1,30);epoch=epoch+86401;P:RecordAsk(2,12)
 PadChat_Toggle();spoke(1,0,'Sales')
 local v=P.tool.items[1]
 assert(not v.suggested and not r.cost and v.price=='Profit unknown' and v.summary.received==590)
 assert(P.keyboardHint.text:find('No costs matched'))
 P:AuctionReport('ahSummary');assert(P.tool.items[3].price:find(expectedMoney(0,5,90),1,true))""",
 'split estimated and paid outcomes':receipts+"""local s=inputs();craft('one')
 local first=sell(2,300);assert(first.cost==213)
 add('seller',5,1,300,12);collect()
 local other=s.receipts[1];other.cost=300;other.basis='Recipe'
 PadChat_Toggle();spoke(1,0,'Sales')
 local t=P.tool.items[1].summary
 assert(t.knownNet==77 and t.estimatedNet==-12 and t.inferred==1)
 assert(P.keyboardHint.text:find('Profit') and P.keyboardHint.text:find('Est. loss'),P.keyboardHint.text)""",
 'mixed receipt coverage':receipts+"""local s=inputs();craft('one')
 local first=sell(2,300);assert(first.cost==213)
 add('seller',5,1,300,12);collect()
 PadChat_Toggle();spoke(1,0,'Sales')
 local t=P.tool.items[1].summary
 assert(t.gross==600 and t.fees==22 and t.received==578 and t.sum==77 and t.count==1 and t.receipts==2)
 assert(P.keyboardHint.text:find('Profit') and P.keyboardHint.text:find('1 of 2 sales with costs'))
 hit('PADDDOWN');assert(P.channel.text:find(expectedMoney(0,5,78),1,true) and P.keyboardHint.text:find('Profit') and P.keyboardHint.text:find('1 of 2 sales with costs'))""",
 'sale count only':"""function time()return 10000000 end
 function api.GetOwnedAuctions()return {{auctionID=44,status=1,itemKey={itemID=45},quantity=8,buyoutAmount=99999}} end
 AUCTIONATOR_POSTING_HISTORY={['45']={{price=12499},{price=2440}}}
 event('OWNED_AUCTIONS_UPDATED');PadChat_Toggle();spoke(1,0,'Sales')
 assert(P.keyboardHint.text:find(expectedMoney(1,24,99),1,true) and P.keyboardHint.text:find(expectedMoney(0,24,40),1,true))
 assert(P.tool.items[1].price=='No receipt' and P.marketSummary.value.text=='Unknown')
 hit('PAD1');assert(P.tool.auction=='ahSales')""",
 'paid units without double counting owned sales':"""local now=20000000
 function time()return now end
 local t,s=openRecipes();finish()
 local b=t.book;local a=b.items[1];local st=b.state
 st.receipts={{kind='sold',id=a.output,qty=7,at=now,total=500,cut=25,paidMail=true}}
 st.observedSales={};b.seller=nil;st.recipeRanking='sales';P:DrawTools()
 assert(#s.best==1 and s.best[1].qty==7)
 st.observedSales={[1]={id=a.output,qty=10,at=now}};b.seller=nil;P:DrawTools()
 assert(#s.best==1 and s.best[1].qty==10)""",
 'personal trio weighted profit and controller':"""local now=10000000
 function time()return now end
 local t,s=openRecipes();finish()
 local book=t.book;local st=book.state
 local a,b,c,d=book.items[1],book.items[2],book.items[3],book.items[4]
 st.observedSales={[1]={id=a.output,qty=27,at=now},[2]={id=b.output,qty=11,at=now},[3]={id=c.output,qty=10,at=now},[4]={id=d.output,qty=9,at=now}}
 st.receipts={{kind='sold',id=a.output,qty=9,at=now,total=1737,cut=86,estimate=154,estimateSource='AH prices'},
  {kind='sold',id=a.output,qty=9,at=now,total=1737,cut=86,estimate=154,estimateSource='AH prices'},
  {kind='sold',id=b.output,qty=1,at=now,total=1000,cut=50,cost=450,basis='Manual'},
  {kind='sold',name=b.name,qty=10,at=now,total=2000,cut=100,cost=2050,basis='Craft'},
  {kind='buy',id=b.output,qty=400,at=now,total=99999,cut=0},
  {kind='sold',id=c.output,qty=10,at=now,total=1000,cut=50,cost=1550,basis='Purchase'},
  {kind='sold',id=c.output,qty=9,at=now,total=6000,cut=300,cost=50,basis='Recipe'},
  {kind='sold',id=a.output,qty=1,at=now-30*86400,total=4000,cut=200,cost=1,basis='Manual'}}
 book.seller=nil;P:DrawTools()
 local panel=P.recipePanel.rank;local trio=panel.sellers
 assert(#trio==3 and panel.sellerCount==3 and #panel.navigation==#s.best+3)
 assert(trio[1].units.text=='27' and trio[1].amount.text=='+'..expectedMoney(0,1,66) and trio[1].label.text:find('18'))
 assert(trio[2].units.text=='11' and trio[2].amount.text=='+'..expectedMoney(0,0,32),trio[2].amount.text)
 assert(trio[3].amount.text=='-'..expectedMoney(0,0,60) and not trio[3].label.text:find('Est'))
 assert(not st.receipts[1].cost and not st.receipts[4].id and not st.receipts[7].estimate)
 assert(-trio[3].button.point[3]+trio[3].button.h<=panel.h)
 hit('PADDRIGHT');hit('PADDRIGHT')
 for i=1,#s.best+2 do hit('PADDDOWN') end
 assert(book.rankCursor.btn==trio[3].button)
 hit('PAD1');assert(t.book.right and t.book.items[t.book.row]==c)
 local btn=trio[2].button
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(t.book.right and t.book.items[t.book.row]==b)
 assert(#queries==0 and not P.order)""",
 'trio before pricing and stale clicks':"""local now=10000000;function time()return now end
 local t,s=openRecipes();local b=t.book;local r=b.items[2];local st=b.state
 st.observedSales={[1]={id=r.output,qty=5,at=now}}
 b.seller=nil;P:DrawTools();local side=P.recipePanel.rank
 local a=side.sellers[1];assert(a.amount.text=='Unknown' and not side.sellers[2].button:IsShown())
 a.button.scripts.OnMouseDown(a.button,'LeftButton')
 st.observedSales[1].id=b.items[3].output;b.seller=nil;P:DrawTools()
 a.button.scripts.OnClick(a.button,'LeftButton');assert(b.row==1 and not b.right)
 now=now+30*86400;P:DrawTools();assert(not a.button:IsShown() and #side.navigation==0)""",
 'compact trio and receipt coverage':"""local now=10000000;function time()return now end
 local t,s=openRecipes();finish()
 local b=t.book;local st=b.state
 local a,c,d=b.items[1],b.items[2],b.items[3]
 st.observedSales={[1]={id=a.output,qty=5,at=now},[2]={id=c.output,qty=3,at=now},[3]={id=d.output,qty=1,at=now}}
 st.receipts={{kind='sold',name=a.name,qty=2,at=now,total=1852,cut=92,estimate=991,estimateSource='Paid average'},
 {kind='sold',id=c.output,qty=3,at=now,total=900,cut=45,cost=855,basis='Manual'}}
 b.seller=nil;function UIParent:GetHeight()return 500 end;P:RefitPanels()
 local side=P.recipePanel.rank
 assert(side.h==P.panelHeight-76 and side.step<=54 and side.sellerCount==3)
 assert(side.step<32 and side.measure.text=='Item' and not side.lines[1][4]:IsShown())
 local last=side.sellers[3].button
 assert(last.h-last.point[3]<=side.h and side.note.point[3]<=side.lines[6].button.point[3]-side.step)
 assert(side.sellers[1].amount.text=='+'..expectedMoney(0,3,85) and side.sellers[2].amount.text==expectedMoney(0,0,0))
 assert(side.sellers[3].amount.text=='Unknown')
 b.state.recipeRanking='sales';P:DrawTools()
 assert(side.lines[1][2].text=='+'..expectedMoney(0,3,85) and side.lines[1][3].text:find('Est.'))
 assert(side.lines[2][2].text==expectedMoney(0,0,0) and side.lines[3][2].text=='Unknown')""",
 'confirmed seller':"""function time()return 10000000 end
 local t=manual(false,true)
 local r=t.book.items[1]
 function api.GetOwnedAuctions()return {{auctionID=20,status=1,itemKey={itemID=r.output},quantity=7},
 {auctionID=21,status=0,itemKey={itemID=r.output},quantity=90},
 {auctionID=22,status=1,itemKey={itemID=199001},quantity=100},
 {auctionID=23,status=1,itemKey={itemID=r.output},quantity=5}} end
 event('OWNED_AUCTIONS_UPDATED');event('OWNED_AUCTIONS_UPDATED');P:DrawTools()
 local side=P.recipePanel.rank
 assert(side.sellers[1].units.text=='12' and side.seller.text:find('Your top'))
 function time()return 13000000 end
 P:DrawTools();assert(side.sellers[1].units.text=='')""",
 'sales before pricing, receipt overlap and expiry':"""local now=10000000
 function time()return now end
 local t,s=openRecipes()
 local a,b=t.book.items[1],t.book.items[2]
 t.book.state.receipts={{kind='sold',id=a.output,qty=9,name=a.name,at=now}}
 function api.GetOwnedAuctions()return {
 {auctionID=81,status=1,itemKey={itemID=a.output},quantity=9},
 {auctionID=82,status=1,itemKey={itemID=b.output},quantity=11},
 {auctionID=83,status=0,itemKey={itemID=b.output},quantity=500},
 {auctionID=84,status=1,itemKey={itemID=a.output},quantity=1}} end
 event('OWNED_AUCTIONS_UPDATED');event('OWNED_AUCTIONS_UPDATED')
 chooseRanking();hit('PADDUP');hit('PAD1');hit('PAD2')
 local side=P.recipePanel.rank
 assert(s.mode=='sales' and not s.complete and #s.best==2 and s.best[1].r.id==b.id)
 assert(side.lines[1][4].text=='11' and side.lines[2][4].text=='10')
 assert(side.sub.text:find('30 days') and not side.lines[3].button:IsShown() and scans==0)
 hit('PADDRIGHT');hit('PADDRIGHT');hit('PAD1');assert(t.book.right and t.book.items[t.book.row].id==b.id)
 local pick=side.lines[2].button;pick.scripts.OnMouseDown(pick,'LeftButton')
 now=now+30*86400;P:DrawTools();pick.scripts.OnClick(pick,'LeftButton')
 assert(t.book.items[t.book.row].id==b.id and #s.best==0 and side.lines[1][1].text:find('No recorded'))
 assert(scans==0 and not P.order)""",
 'compact best sellers with no prices':"""function time()return 10000000 end
 function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 810 end
 local t,s=openRecipes();local a=t.book.items[2]
 t.book.state.observedSales={[1]={id=a.output,qty=7,at=time()}}
 t.book.seller=nil;t.book.state.recipeRanking='sales';P:DrawTools()
 hit('PADDRIGHT');hit('PADDRIGHT')
 assert(t.book.ranked and #t.book.items==1 and P.recipePanel.rows[1].margin.text:find('7 sold'))
 assert(scans==0 and not P.order)""",
 'market coverage selects only exact rule faction region and expiry':"""local region,pvp,rp,faction=3,false,false,'Alliance'
 function GetCurrentRegion()return region end
 function UnitFactionGroup()return faction end
 Enum=Enum or {};Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return (id==1 and pvp) or (id==2 and rp) end}
 local now=10000000
 P.marketReport={house='US PvP Horde',at=now-150000,units={},stamp='Old',others={}}
 for _,reg in ipairs({'EU','US'}) do
  region=reg=='EU' and 3 or 1
  for _,mode in ipairs({'PvP','Normal'}) do
   pvp=mode=='PvP'
   for _,side in ipairs({'Alliance','Horde','Blackwater'}) do
    faction=side=='Blackwater' and 'Horde' or side
    local label=reg..' '..mode..' '..side
    local fee=side=='Blackwater' and 15 or 5
    assert(not P:VendorDemand(now,fee))
    local v={house=label,at=now,stamp='Current',units={[3]=77}}
    if label=='US PvP Horde' then v.others=P.marketReport.others;P.marketReport=v
    else P.marketReport.others[label]=v end
    assert(P:VendorDemand(now,fee)==v and not P:VendorDemand(now+36*3600,fee))
   end
  end
 end
 rp=true;assert(not P:VendorDemand(now,5))""",
 'expired estimates become personal sales':"""local now=10000000
 function time()return now end
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum=Enum or {};Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local t=manual();respond()
 local s=P.searchField.rank;local side=P.recipePanel.rank
 t.book.state.recipeRanking='sales'
 t.book.state.observedSales={[44]={id=102329,qty=11,at=now}}
 P.marketReport={at=now-36*3600+1,house='US PvP Horde',stamp='Snapshot',units={[111459]=34}}
 P:DrawTools()
 assert(s.best[1].qty==34 and #s.best==1 and s.priced==7 and side.info:find('Snapshot'))
 now=now+1;P:DrawTools()
 assert(s.best[1].qty==11 and #s.best==1 and s.priced==7 and side.info:find('expired') and side.sub.text:find('30 days') and side.sub.text:find('Avg profit'))
 assert(not P:VendorDemand(now,5))
 P.marketReport={at=now,house='EU PvP Horde',stamp='Different',units={[111459]=34}}
 P:DrawTools()
 assert(side.info:find('No report for this market') and s.best[1].qty==11)
 t.book.state.recipeRanking='mine';P:DrawTools()
 assert(side.info:find('Your sold auctions') and not side.info:find('expired'))
 t.book.state.recipeRanking='roi';P:DrawTools()
 assert(s.priced==7 and #s.best>1 and scans==9)""",
 'matching estimates':"""function time()return 10000000 end
 local t=manual(false,true)
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum=Enum or {};Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 P.marketReport={at=time(),house='US PvP Horde',stamp='Test',units={[111459]=34,[199001]=999}}
 P:DrawTools();local side=P.recipePanel.rank
 assert(side.sellers[1].units.text=='34' and side.seller.text:find('Est.'))
 t.book.state.observedSales={[41]={id=102329,qty=900,at=time()}}
 t.book.state.recipeRanking='sales';P:DrawTools()
 local s=P.searchField.rank
 assert(#s.best==1 and s.best[1].qty==34 and side.sub.text:find('Est. units/day'))
 t.book.state.observedSales={};t.book.state.recipeRanking='roi'
 moveHouse(t);assert(side.sellers[1].units.text=='')
 moveHouse(t,'Orgrimmar');P.marketReport={at=time()-200000,house='US PvP Horde',stamp='Test',units=P.marketReport.units}
 P:DrawTools();assert(side.sellers[1].units.text=='')""",
 'unrelated addon warning':"""local t=manual()
 local s=P.priceScan
 event('ADDON_ACTION_BLOCKED','TestAddon','OtherAction()')
 assert(P.priceScan==s);respond();assert(P.searchField.rank.priced==7)""",
 'own warning pause':"""local t=manual()
 for i=1,4 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 event('ADDON_ACTION_BLOCKED','PadChat','OtherAction()')
 assert(not P.priceScan and P.db.lastRecipePause.checked==2 and P.db.lastRecipePause.total==7)
 assert(P:RecipeMargin(t,t.book.items[1]).net==900)""",
 'partial retry preserves shared ingredient':"""local t=manual();respond()
 hit('PAD4');local id
 for i=1,10 do
  id=P.priceScan.id
  if id==1 then clock=clock+5 else event('COMMODITY_SEARCH_RESULTS_UPDATED',id) end
  clock=clock+1;P:PollMarket(.1);P:PollMarket(.1)
 end
 assert(not P.priceScan and scans==19 and P.recipePanel.prices.text.text=='Resume')
 assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 hit('PAD4');assert(P.priceScan.id==1);respond(20)
 assert(P.searchField.rank.priced==7 and not t.book.checkNote)""",
 'ranking selector':"""local t,s=openRecipes()
 t.book.items[1].parts[2].qty=3;finish()
 local p=P.recipePanel
 assert(s.mode=='roi' and s.best[1].net==805 and math.abs(s.best[1].roi-1610)<.0001 and p.rank.lines[1][4].text=='1610%',tostring(s.mode)..' '..s.best[1].net..' '..s.best[1].roi..' '..p.rank.lines[1][4].text)
 local edge=0
 assert(not p.fee and p.profession.point[3]==70 and p.filter.point[3]==70 and p.profession.point[2]+p.profession.w<p.filter.point[2])
 for _,btn in ipairs({p.category,p.best,p.quantity,p.actions}) do
  assert(btn:IsShown() and btn.point[2]>=edge and btn.point[3]==28)
  edge=btn.point[2]+btn.w
 end
 assert(edge<=740 and p.ranking.text.text:find('Best investment'))
 hit('PADDUP');hit('PADDLEFT');assert(P.topKey=='topToggle');hit('PADDRIGHT');assert(P.topKey=='ranking')
 hit('PAD1');assert(P.topKey=='recipeMenu' and p.ranking:IsShown() and p.ranking.direction=='up')
 assert(p.popup.point[2]==p.ranking and p.popup.point[3]=='BOTTOMLEFT' and p.popup.point[5]==-3 and t.book.dropdown.owner=='ranking')
 hit('PADDDOWN');assert(s.mode=='roi');hit('PAD1')
 assert(s.mode=='net' and s.best[1].net==840 and p.rank.lines[1][4].text=='84%' and P.topKey=='ranking')
 assert(not p.rank.sub:IsShown() and p.rank.measure.text=='Margin' and p.rank.afterFee.text:find('5%% fee'))
 assert(not p.rank.lines[1][3]:IsShown() and p.rank.lines[1][4]:IsShown())
 hit('PAD1');hit('PADDDOWN');hit('PAD1');assert(s.mode=='margin' and s.best[1].net==805 and p.rank.lines[1][4].text=='89.4%')
 hit('PAD1');hit('PADDUP');hit('PAD2');assert(P.topKey=='ranking' and s.mode=='margin');hit('PAD2');assert(not P.topKey)
 P:Close();t,s=openRecipes();assert(s.mode=='margin' and p.ranking.text.text:find('Highest margin'))
 toolbarClick(p.ranking);toolbarClick(p.popup.rows[4]);assert(s.mode=='sales' and scans==0)
 toolbarClick(p.ranking);toolbarClick(p.popup.rows[1]);assert(s.mode=='roi' and scans==0)""",
 'top ten item art, rules and price layout':"""local t,s=openRecipes();finish()
 local p=P.recipePanel;local r=p.rank.lines[1]
 local item=s.best[1].r.output
 C_Item=C_Item or {}
 function C_Item.GetItemIconByID(id) if id==item then return 553322 end end
 function r.button.icon:SetTexture(id) self.seen=id end
 r[1].GetStringWidth=function(self) return #(self.text or '')*10 end
 r[2].GetStringWidth=function(self) return 95 end
 s.best[1].r.name='Potion of extremely long names for testing'
 P:DrawTools()
 assert(r.button.icon.seen==553322 and r.button.icon.w<=26 and r.button.divider.h==1)
 assert(r[1].point[2]+r[1].w<=235 and r[2].point[2]+r[2].w==231 and r[2].point[3]<0)
 assert(r[2].text==s.best[1].label and r[2]:IsShown() and r[1].text:sub(-3)=='...')
 hit('PADFORWARD');assert(t.book.edit and not p.topToggle:IsShown() and not p.ranking:IsShown())
 assert(r.button:IsShown() and r[2]:IsShown() and not r.button.navIndex and not next(p.rank.navigation))
 hit('PAD2');assert(not t.book.edit and p.ranking:IsShown() and r.button.navIndex==1)
 toolbarClick(p.ranking);toolbarClick(p.popup.rows[4]);assert(r.button.icon.seen==nil and not r.button:IsShown())
 assert(r[2].text=='' and r[1].text:find('No recorded') and not p.popup:IsShown())""",
 'ranking focus, dismiss and stale mouse release':"""local t,s=openRecipes();finish()
 local p=P.recipePanel
 hit('PADDRIGHT');hit('PADDRIGHT');assert(P.topKey=='rankPick')
 hit('PADDUP');assert(P.topKey=='ranking');hit('PADDDOWN');assert(P.topKey=='rankPick' and t.book.rankCursor.btn.slot==1)
 hit('PADDUP');hit('PAD1');local row=p.popup.rows[2]
 row.scripts.OnMouseDown(row,'LeftButton');p.dismiss.scripts.OnClick();toolbarClick(p.ranking)
 row.scripts.OnClick(row,'LeftButton');assert(s.mode=='roi' and t.book.dropdown)
 toolbarClick(p.ranking);assert(not p.popup:IsShown())
 toolbarClick(p.ranking,'RightButton');assert(t.book.ranked and scans==0)""",
  'ranked view changes':"""market();spoke(-1,-1,'Recipes');chooseRanking();hit('PAD4');P:PollMarket(.1)
 local t=P.tool;t.book.items[1].parts[2].qty=3;finish()
 assert(t.book.ranked and t.book.items[1].output==102329)
 assert(P.recipePanel.rows[1].percent.text:find('return'))
 P:BookAction(t,'ranking');assert(t.book.ranked and t.book.items[1].output==111459)
 assert(P.recipePanel.rows[1].percent.text:find('margin'))
 P:BookAction(t,'ranking');assert(t.book.ranked and t.book.items[1].output==102329)""",
 'finished product':"""local t=openRecipes()
 names[111459]='Finished Elixir'
 hit('PADDLEFT');assert(P.topKey=='product' and P.hint.text:find('Search AH') and P.keyboardHint.text:find('finished item'))
 hit('PAD2');assert(not P.topKey and not t.book.right and #queries==0)
 hit('PADDLEFT');hit('PAD1')
 assert(#queries==1 and queries[1]=='Finished Elixir' and P.tool.auction=='ahResults')
 assert(P.searchField.job.id==111459 and not P.searchField.job.required)
 expectedLookup=true;ready();assert(P.tool.empty)
 hit('PAD2');assert(P.tool==t and t.book.row==1 and not t.book.right)""",
 'one moving price button':"""local t=openRecipes()
 local panel=P.recipePanel
 local find=panel.product
 P.db.appearance={keyboardSize=1.15};P:PlaceKeyboard();P:DrawTools()
 local function aligned(slot)
  assert(find==panel.product and find:IsShown() and find.text.text==('Search'..string.char(10)..'AH') and find.text.w>=62 and find.w==70 and find.output==t.book.items[t.book.row].output)
  for i=1,5 do
   local row=panel.rows[i]
   assert(not row.find and row.point[2]+row.w==380)
   if i==slot then assert(find.point[3]==row.point[3] and find.point[2]+find.w<row.point[2])
   else assert(row.w==380 and row.point[2]==0) end
  end
 end
 aligned(1)
 hit('PADDLEFT');hit('PADDDOWN');assert(P.topKey=='product' and t.book.row==2);aligned(2)
 hit('PADDRIGHT');assert(not P.topKey and t.book.row==2 and not t.book.right)
 hit('PAD1');assert(t.book.right);aligned(2);hit('PADDLEFT');assert(not t.book.right)
 hit('PADDLEFT');hit('PADDUP');aligned(1);hit('PADDUP');assert(P.topKey=='category')
 hit('PAD2');hit('PADFORWARD');assert(not find:IsShown() and panel.rows[1].w==380)
 hit('PAD2');aligned(1)
 hit('PADDLEFT');hit('PADRSHOULDER');assert(t.book.row==6 and P.topKey=='product');aligned(1)
 hit('PADDDOWN');assert(t.book.row==7 and P.topKey=='product');aligned(2)
 local id=t.book.items[7].output;names[id]='Frost Oil';P:DrawTools();assert(P.hint.text:find('Frost Oil'))
 hit('PAD1');assert(#queries==1 and queries[1]=='Frost Oil' and P.searchField.job.id==id)
 expectedLookup=true;ready();hit('PAD2');assert(P.tool==t and t.book.row==7 and not t.book.right);aligned(2)""",
 'search click':"""local t=openRecipes()
 local p=P.recipePanel;local chosen=t.book.row;local id=t.book.items[chosen].id
 local rank=t.book.state.recipeRanking
 for _,b in ipairs({p.rows[4],p.product,p.parts[1],p.menuPin,p.ranking})do
  if b==p.menuPin then toolbarClick(p.actions) end
  assert(b:IsShown())
  local key=b==p.ranking and 'RightButton' or 'LeftButton'
  b.scripts.OnMouseDown(b,key);b.scripts.OnLeave(b);b.scripts.OnClick(b,key)
  assert(t==P.tool and t.book.row==chosen and #queries==0 and not t.book.state.pins[id])
  assert(t.book.state.recipeRanking==rank and not t.book.ranked)
 end
 p.dismiss.scripts.OnClick();assert(not p.popup:IsShown())
 local ingredient=p.parts[1];local row=t.items[ingredient.pos];local previous=row.qty
 ingredient.scripts.OnMouseDown(ingredient,'LeftButton');row.qty=previous+1
 ingredient.scripts.OnClick(ingredient,'LeftButton');row.qty=previous
 assert(not t.book.right and #queries==0)
 local id=t.book.items[4].output;names[id]='Fourth item'
 local btn=P.recipePanel.product
 local row=P.recipePanel.rows[4];row.scripts.OnMouseDown(row,'LeftButton');row.scripts.OnClick(row,'LeftButton')
 assert(#queries==0 and btn.point[3]==row.point[3] and btn.output==id)
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(#queries==1 and queries[1]=='Fourth item' and P.searchField.job.id==id)
 expectedLookup=true;ready();hit('PAD2');assert(P.tool==t and t.book.row==4 and not t.book.right)""",
 'missing output':"""local t=openRecipes()
 local btn=P.recipePanel.product
 t.book.items[2].output=nil;P:DrawTools()
 hit('PADDLEFT');hit('PADDDOWN');assert(t.book.row==2 and not P.topKey and not btn:IsShown())
 btn.scripts.OnClick(btn);assert(#queries==0)
 hit('PAD1');assert(t.book.right)""",
 'uncached output':"""local t=openRecipes()
 hit('PADDLEFT');hit('PAD1');assert(P.tool==t and #queries==0)
 hit('PADDLEFT');hit('PADDLEFT');assert(P.tool.auction=='ahBags')""",
 'partial':"""local t=manual();function api.HasFullCommoditySearchResults(id)return id~=1 end
 respond();assert(not P:RecipeMargin(t,t.book.items[1]))""",
 'unreliable':"""local t=manual();respond()
 local r=t.book.items[1];r.yieldMax=2;assert(not P:RecipeMargin(t,r))
 r.yieldMin=2;assert(P:RecipeMargin(t,r).net==1850)
 r.parts[1].alternative=true;assert(not P:RecipeMargin(t,r))""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(#queries==(expectedLookup and 1 or 0) and not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed pricing',name)
  raise
print('PASS',len(cases),'profit scenarios')
