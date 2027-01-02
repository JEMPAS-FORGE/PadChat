"""Offline accounting, stock, prompt and controller paths with fake inventory."""
from pathlib import Path
src=Path(__file__).with_name('test-recipe-profit.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+g['receipts']+"""
titles[2]='Sungrass'
local bankItems={[2]=2}
local locked=false
local function box()
 local b=native('')
 b.IsVisible=visible
 return b
end
function C_Item.GetItemCount(i,bank,uses,reagent,account)
 assert(not uses and not reagent and not account)
 return (stock[i] or 0)+(bank and bankItems[i] or 0)
end
C_Container=C_Container or {}
C_Container.GetContainerNumSlots=function(b) return b==-1 and 5 or 0 end
C_Container.GetContainerItemInfo=function(b,i)
 if bankItems[i] then return {itemID=i,stackCount=bankItems[i],isLocked=locked} end
end
local function bank()
 visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2
 BankFrame={IsVisible=visible,SearchBox=box()}
 event('BANKFRAME_OPENED');P:TickBank(.25)
end
local function exit()
 event('BANKFRAME_CLOSED');BankFrame=nil;AuctionHouseFrame=a;visit('SHOW')
end
local function six()
 market();spoke(-1,-1,'Recipes');hit('PADFORWARD')
 for i=1,5 do hit('PADDUP') end
 hit('PAD1');assert(P.tool.book.right)
end
"""
cases={
 'manual correction and undo keep proceeds unchanged':"""local state=P:FlipPreferences()
 local sale={kind='sold',name='Crystal Vial',qty=109,total=51230,cut=2561,cost=49050,basis='Purchase',at=epoch,paidMail=true}
 state.receipts={sale};market();P:AuctionReport('ahSales')
 hit('PAD1');assert(P.marketSummary.source.text:find('Avg each'))
 P.tool.items[1].cost.amount=47800;P.tool.index=4;P:DrawTools();hit('PAD1')
 assert(sale.cost==47800 and sale.basis=='Manual' and sale.previousCost.amount==49050)
 P:AuctionReport('ahSummary');local o=P.tool.items[1].overview;assert(o.received==48669 and o.cost==47800)
 P:AuctionReport('ahSales');hit('PAD1');P.tool.index=5;P:DrawTools()
 assert(P.marketSummary.caption.text=='Loss if undone')
 edge('PAD1','Down');event('DISPLAY_SIZE_CHANGED');edge('PAD1','Up')
 assert(sale.cost==47800 and P.tool.auction=='ahCost')
 hit('PAD1');assert(sale.cost==49050 and sale.basis=='Purchase' and not sale.previousCost)
 assert(P.tool.items[1].summary.sum==-381 and P.tool.items[1].summary.received==48669)""",
 'unknown and free costs stay distinct':"""local state=P:FlipPreferences()
 local sale={kind='sold',name='Test',qty=5,total=120,cut=10,at=epoch,paidMail=true}
 state.receipts={sale};market();P:NoteInput(false);P:AuctionReport('ahSales')
 local function click(i)
  local b=P.toolButtons[i];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
 end
 click(1);click(4);assert(sale.cost==0 and sale.basis=='Manual' and P.tool.items[1].summary.sum==110)
 click(1);click(5)
 assert(not sale.cost and not sale.basis and not sale.previousCost)
 assert(P.tool.items[1].price=='Profit unknown' and P.tool.items[1].summary.count==0)""",
 'compact undo stays in reach without scrolling a coin':"""local state=P:FlipPreferences()
 function UIParent:GetHeight()return 480 end
 local sale={kind='sold',name='Test',qty=1,total=120,cut=10,at=epoch,paidMail=true,
  cost=150,basis='Manual',previousCost={amount=90,basis='Purchase'}}
 state.receipts={sale};market();P:NoteInput(false);P:AuctionReport('ahSales')
 P:ReceiptCost(P.tool.items[1],1);assert(P.tool.pageSize==4)
 local height=P.frame.h;local last=200
 for i=1,5 do
  local b=P.toolButtons[i];local y=-b.point[5]
  assert(b:IsShown() and b.index==i and y-b.h/2>last)
  last=y+b.h/2
 end
 assert(last<390)
 local b=P.toolButtons[5];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
 assert(P.tool.auction=='ahSales' and P.frame.h==height and sale.cost==90 and sale.basis=='Purchase')""",
 'outdated sale and amount stop a cost edit':"""local state=P:FlipPreferences()
 local sale={kind='sold',name='Test',qty=1,total=120,cut=10,at=epoch,paidMail=true}
 state.receipts={sale};market();P:NoteInput(false);P:AuctionReport('ahSales')
 sale.qty=2;hit('PAD1');assert(P.tool.auction=='ahSales')
 hit('PAD1');local t=P.tool;local s=t.items[1].cost
 local b=P.toolButtons[4];b.scripts.OnMouseDown(b,'LeftButton');s.amount=111;b.scripts.OnClick(b,'LeftButton')
 assert(P.tool==t and not sale.cost)
 t.index=4;P:DrawTools();edge('PAD1','Down');sale.cost=87;sale.basis='Craft';edge('PAD1','Up')
 assert(sale.cost==87 and sale.basis=='Craft' and not sale.previousCost)""",
 'two repeated legacy timers tolerate one second rounding only as a batch':"""local state=P:FlipPreferences()
 local function sale(name,sec,left,id)return {kind='sold',name=name,id=id,at=epoch-sec,expiry=epoch-sec+left,qty=1,total=100,cut=5,deposit=2} end
 local first,second=sale('Vial',50,600),sale('Oil',50,2100)
 local one,two=sale('Vial',0,601),sale('Oil',0,2099)
 state.receipts={one,first};market();P:AuctionReport('ahSales')
 assert(#P.tool.items==2 and P.tool.items[1].summary.flags==0)
 state.receipts={one,two,first,second};P:AuctionReport('ahSales')
 assert(#P.tool.items==2 and P.tool.items[1].summary.received==190 and P.tool.items[1].summary.flags==2)
 first.id=101;P:AuctionReport('ahSales')
 assert(P.tool.items[1].summary.flags==2,'newly cached icon split a pair')
 hit('PAD3');assert(P.tool.items[1].flag.multi and P.marketSummary.source.text:find('50s apart'))
 hit('PAD1');hit('PAD3');assert(#P.tool.items==3 and #state.receipts==4)
 local a,b=sale('Same',5,900,1),sale('Same',0,900,2)
 state.receipts={a,b};P:AuctionReport('ahSales')
 assert(#P.tool.items==2 and P.tool.items[1].summary.flags==0)
 state.receipts={one,two,first,second,sale('Vial',50,602)}
 P:AuctionReport('ahSales');assert(#P.tool.items==5 and P.tool.items[1].summary.flags==0)""",
 'repeated receipt pair must still match':"""local state=P:FlipPreferences()
 local function sold(at)return {kind='sold',name='Test',qty=1,total=100,cut=5,deposit=3,at=at,expiry=at+600}end
 local first,second=sold(epoch-12),sold(epoch)
 state.receipts={second,first};market();P:AuctionReport('ahSales');hit('PAD3')
 local b=P.toolButtons[1];local function down()b.scripts.OnMouseDown(b,'LeftButton')end
 local function up()b.scripts.OnClick(b,'LeftButton')end
 down();b.scripts.OnLeave(b);up();assert(not second.countAgain)
 down();up();up();assert(second.countAgain and P.tool.items[1].price=='Included')
 down();up();assert(not second.countAgain and P.tool.items[1].price=='Excluded')
 down();state.receipts[2]=sold(epoch-12);up()
 assert(not second.countAgain and not first.countAgain)
 hit('PAD3');assert(P.tool.items[1].summary.received==95)""",
 'labelled outcomes after fees and cost':"""local state=P:FlipPreferences()
state.receipts={}
local function sale(name,qty,total,fee,cost,basis)
 local i=#state.receipts+1
 state.receipts[i]={kind='sold',name=name,qty=qty,total=total,cut=fee,cost=cost,basis=basis,at=epoch-i*60,paidMail=true}
end
sale('Crystal Vial',109,51230,2561,49050,'Purchase')
sale('Elixir of the Mongoose',50,50000,2500,21932,'Recipe')
sale('Draught of Water Walking',24,10000,500,3581,'Craft')
sale('Elixir of Defense',49,10000,500,13503,'Recipe')
sale('Free Action Potion',1,100,5,95,'Purchase')
sale('Minor Elixir',1,100,5)
PadChat_Toggle();spoke(1,0,'Sales')
local h=P.marketSummary
assert(h.caption.text=='Loss' and h.value.text:find('-'..expectedMoney(0,3,81),1,true))
assert(h.source.text:find(expectedMoney(4,86,69),1,true) and h.source.text:find(expectedMoney(4,90,50),1,true))
assert(P.tool.items[1].price:find('Loss') and P.toolButtons[1].price.text:find('Loss'))
assert(P.keyboardHint.text:find('5 of 6 sales with costs') and P.keyboardHint.text:find('Est. profit'))
for i,word in ipairs({'Est. profit','Profit','Est. loss','Break-even','Profit unknown'}) do
 hit('PADDDOWN')
 assert(P.tool.items[i+1].price:find(word,1,true),P.tool.items[i+1].price)
 if i<5 then assert(h.caption.text==word) end
 if i==4 then assert(h.value.text==expectedMoney(0,0,0)) end
end
assert(h.value.text=='Unknown' and h.source.text:find('Cost unknown'))
P:NoteInput(false);P:DrawTools();assert(P.keyboardHint.text:find('5 of 6 sales with costs'))
state.receipts={state.receipts[1]};P:AuctionReport('ahSales')
assert(P.keyboardHint.text:find('Loss') and P.keyboardHint.text:find('1 of 1 sales with costs'))
""",
 'report tabs share fixed bounds for controller and mouse':"""local function fillReports(n)
 local state=P:FlipPreferences()
 state.receipts={}
 for i=1,n do
  state.receipts[i]={kind='buy',id=1,name='Imbued Vial',qty=5,at=epoch-60*i,total=27000,cut=0,po=i}
 end
 state.receipts[n+1]={kind='sold',id=2,name='Leaded Vial',qty=5,at=epoch-20,total=270,cut=14,deposit=2,paidMail=true}
end
function UIParent:GetWidth()return 1600 end
function UIParent:GetHeight()return 900 end
function P.frame:SetScale(n)self.testScale=n end
P.db.appearance={keyboardSize=1}
P:SavePosition('market',{x=.28,y=.77})
fillReports(93)
PadChat_Toggle();spoke(1,0,'Sales')
local tabs=P.toolHeader.reportTabs
local baseline=P.frame.point
local function stable(tab)
 assert(P.tool.auction==tab)
 assert(P.frame.h==636 and P.frame.w==780 and P.frame.testScale==1 and P.tool.pageSize==7)
 assert(P.frame.point[1]=='TOPLEFT' and P.frame.point[4]==baseline[4] and P.frame.point[5]==baseline[5])
 assert(P.hint.point[3]==-552 and P.toolHeader.reportTabs==tabs)
 for i,b in ipairs(P.toolButtons) do
  if b:IsShown() then assert(i<=7 and b.index and P.tool.items[b.index])
  else assert(not b.index) end
 end
end
P:NoteInput(true)
stable('ahSales')
hit('PADDRIGHT');stable('ahBought');assert(#P.tool.items==93)
hit('PADRSHOULDER');stable('ahBought');assert(P.tool.index==8)
hit('PADDRIGHT');stable('ahSummary')
assert(#P.tool.items==5 and not P.toolButtons[6]:IsShown() and not P.toolButtons[7]:IsShown())
hit('PADRSHOULDER');stable('ahSummary');assert(P.tool.items[1].overview.period=='Last 7 days')
hit('PADDRIGHT');stable('ahActive')
hit('PADDRIGHT');stable('ahSell')
hit('PADDRIGHT');stable('ahFlips')
hit('PADDRIGHT');stable('ahSales')
hit('PAD1');stable('ahCost');hit('PAD2');stable('ahSales')
P:NoteInput(false)
for i=6,1,-1 do
 local b=tabs[i];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton');stable(b.tab)
end
fillReports(0)
P:AuctionReport('ahBought')
stable('ahBought');assert(#P.tool.items==1 and not P.toolButtons[2]:IsShown())
hit('PAD2');assert(P.tool.auctionWheel and P.frame.h==540)""",
 'tracked cost used once':"""local s=inputs();craft('craft')
 C_Container.GetContainerNumSlots=function(b) return b==0 and 1 or 0 end
 C_Container.GetContainerItemInfo=function(b,i) return {itemID=dye,isBound=false} end
 C_Container.GetContainerItemLink=function(b,i) return '|Hitem:249430|h[Magenta Dye]|h' end
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT');hit('PADDLEFT')
 local v=P.tool.items[1]
 assert(v.unitCost==107 and v.caption=='Craft cost' and s.costLots[#s.costLots].used==0)
 hit('PAD2');P:Close()
 assert(sell(1,100).cost==107)""",
 'plan costs with stock and mouse':"""bank();exit();local t=manual();respond(8)
 local p=P.recipePanel
 local function click(b)b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')end
 click(p.quantity)
 for i=1,5 do click(p.tabs[4]) end
 local f=p.planCosts
 assert(t.book.edit==6 and f:IsShown() and f.buy.text==expectedMoney(0,0,60))
 assert(f.full.text=='Low supply')
 P:FlipPreferences().bank.partial=true
 function C_Item.GetItemCount(id)return stock[id] or 0 end
 P:RefreshMaterialCounts();assert(f.buy.text=='Check bank')
 click(p.tabs[3]);assert(not f:IsShown() and not t.book.edit)""",
 'bank position':"""bank();exit()
 local text=P:SupplyDetail({item=2,bags=1,bank=2,bankAge='now'})
 assert(text:find('Main #2'),text)""",
 'sell check':"""buy(2,3,177);add('buyer',2,3,177);collect()
 C_Container.GetContainerNumSlots=function(b) return b==0 and 2 or 0 end
 C_Container.GetContainerItemInfo=function(b,i) return {itemID=2,isBound=i==2} end
 C_Container.GetContainerItemLink=function(b,i) return '|Hitem:2|h[Sungrass]|h' end
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT')
 assert(P.tool.auction=='ahFlips');hit('PADDLEFT')
 assert(P.tool.auction=='ahSell' and #P.tool.items==1)
 assert(P.tool.items[1].price:find(expectedMoney(0,0,59),1,true),P.tool.items[1].price)
 hit('PAD1');assert(#queries==1 and queries[1]=='Sungrass')
 api.GetItemKeyInfo=function() return {itemName='Sungrass',isCommodity=true} end
 ready();assert(P.tool.job.comparison and not P.tool.viewListing and P.keyboardHint.text:find('fee') and P.keyboardHint.text:find('If sold'),P.keyboardHint.text)
 hit('PAD1');assert(P.tool.auction=='ahSell' and not P.order)
 C_Container.GetContainerItemLink=function()return nil end
 hit('PAD1');assert(#queries==1 and not P.tool.items[1].query)""",
 'listing check':"""function api.GetOwnedAuctions()return {{auctionID=33,status=0,itemKey={itemID=2},quantity=4,buyoutAmount=4567}} end
 event('OWNED_AUCTIONS_UPDATED')
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT');hit('PADDLEFT');hit('PADDLEFT')
 assert(P.tool.auction=='ahActive');hit('PAD1');assert(queries[1]=='Sungrass')
 api.GetItemKeyInfo=function()return {itemName='Sungrass',isCommodity=true}end
 ready();assert(not P.tool.viewListing and P.tool.job.comparison)
 hit('PAD2');assert(P.tool.auction=='ahActive')""",
 'unrelated mail, split order and collection':"""buy(2,3,177)
 visit('CLOSED')
 function GetInboxItem(i,slot)
  local m=mail[i]
  if m and slot==1 then return titles[m.id],m.id,10,m.qty end
 end
 event('MAIL_SHOW');event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5)
 add('buyer',1,1,20);event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5)
 event('MAIL_CLOSED');visit('SHOW');six();P:ShoppingList(false)
 assert(P.tool.supply.bought==3 and P.tool.supply.buy==1)
 visit('CLOSED');event('MAIL_SHOW')
 add('buyer',2,1,60);event('MAIL_INBOX_UPDATE');event('MAIL_INBOX_UPDATE')
 local s=P.db.materialPrefs.A
 assert(P:Supply(2,2,6)==5 and s.waitingMail[2].qty==2 and not s.waitingMail[2].total)
 stock[2]=3;mail={};event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,3,6)==5)
 add('buyer',2,2,117);event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,3,6)==5 and not s.waitingMail)
 stock[2]=5;mail={};event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,5,6)==5)""",
 'fast collection of prior mail cannot settle a newer order':"""add('buyer',2,3,20)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,3 end end
 event('MAIL_SHOW');event('MAIL_CLOSED')
 buy(2,3,177);visit('CLOSED')
 stock[2]=5;mail={};event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 assert(P:Supply(2,5,9)==8)
 event('MAIL_SHOW');stock[2]=8;event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 assert(P:Supply(2,8,9)==8 and not P.db.materialPrefs.A.waitingMail)""",
 'bank stock never settles missing mail':"""bankItems[2]=3;buy(2,3,177);visit('CLOSED')
 event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 local state=P.db.materialPrefs.A
 epoch=epoch+10;bank();stock[2]=5;bankItems[2]=nil;event('BAG_UPDATE_DELAYED');P:TickBank(.25)
 epoch=epoch+10;exit();six();P:ShoppingList(false)
 assert(state.waitingMail[2].qty==3 and P.tool.supply.bought==1 and P.tool.supply.buy==0)
 visit('CLOSED');event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 assert(P:Supply(2,5,9)==8 and state.waitingMail[2].qty==3)
 event('MAIL_SHOW');stock[2]=8;event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 assert(P:Supply(2,8,9)==8 and not state.waitingMail)""",
 'unclosed mailbox is consumed before bank movement':"""buy(2,3,177);visit('CLOSED')
 event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');bank()
 assert(not P.mailVisitStock)
 stock[2]=5;event('MAIL_CLOSED');exit()
 assert(P.db.materialPrefs.A.waitingMail[2].qty==3)""",
 'an incomplete inbox cannot authorise bag reconciliation':"""buy(2,3,177);visit('CLOSED')
 event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');stock[2]=5
 function GetInboxNumItems()return 0,4 end
 event('MAIL_INBOX_UPDATE');event('MAIL_CLOSED')
 assert(P.db.materialPrefs.A.waitingMail[2].qty==3)""",
 'pending mail ignores old attachments and expires':"""add('buyer',2,2,20)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,2 end end
 event('MAIL_SHOW');event('MAIL_CLOSED')
 buy(2,3,177);event('MAIL_SHOW');event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,9)==7)
 epoch=epoch+86400;event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,9)==4 and not P.db.materialPrefs.A.waitingMail)""",
 'pending across visits':"""buy(2,3,177)
 visit('CLOSED');visit('SHOW')
 assert(P:Supply(2,2,6)==5)
 event('MAIL_SHOW');assert(P:Supply(2,2,6)==5)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,3 end end
 add('buyer',2,3,177);event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5)
 stock[2]=5;mail={};event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,5,6)==5)
 assert(#P.db.materialPrefs.A.receipts==1)""",
 'stale and inaccessible bank':"""bank();exit();assert(P:Supply(2,2,6)==4)
 C_Container.GetContainerItemInfo=function() error('restricted inventory') end
 function C_Item.GetItemCount(id,bank)if bank then error('bank unavailable') end;return stock[id] or 0 end
 bank();exit();assert(P:Supply(2,2,6)==2)
 local _,_,_,_,_,prior=P:Supply(2,2,6)
 assert(prior==2)""",
 'prior recipe reserves bank':"""bankItems[2]=6;bank();exit()
 local n,stored,incoming,take=P:Supply(2,0,2,2)
 assert(n==4 and take==2 and stored==6)
 n,stored,incoming,take=P:Supply(2,0,2,5)
 assert(n==1 and take==1)""",
 'same day trend':"""P:RecordAsk(2,1000);epoch=epoch+1000;P:RecordAsk(2,800)
 assert(P:PriceContext(2,800):find('20%% below') and P:PriceContext(2,800):find('Earlier today'))
 guid='B';assert(not P:PriceContext(2,800))""",
 'daily and weekly coverage':"""local state=inputs();craft('first');sell(2,300)
 epoch=epoch+8*86400;sell(2,333)
 PadChat_Toggle();spoke(1,0,'Sales');P:AuctionReport('ahSummary')
 local function overview() assert(P.tool.auction=='ahSummary');return P.tool.items[1].overview end
 assert(overview().known==1 and overview().sales==2 and overview().paid==290 and overview().cost==213)
 assert(P.tool.items[5].label=='Profit on 1 of 2 sales' and P.tool.items[5].price:find(expectedMoney(0,0,77),1,true))
 hit('PAD1');assert(overview().period=='Last 7 days' and overview().sales==1 and overview().known==0)
 assert(P.tool.items[5].price=='Cost unknown' and overview().spent==0)
 local btn=P.toolHeader.period;btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');assert(overview().period=='Last 24 hours' and overview().sales==1)
 hit('PADRSHOULDER');assert(overview().period=='Last 30 days')
 hit('PADDLEFT');assert(P.tool.auction=='ahBought');hit('PADDLEFT');hit('PADDLEFT')
 assert(P.tool.auction=='ahFlips');hit('PADDLEFT')
 assert(P.tool.auction=='ahSell');hit('PADDLEFT')
 assert(P.tool.auction=='ahActive' and not P.tool.items[1].receipt)""",
 'partial buyer invoice cannot settle split order twice':"""buy(2,3,177)
 visit('CLOSED')
 function GetInboxItem(i,slot)
  local m=mail[i]
  if m and slot==1 then return titles[m.id],m.id,10,m.qty end
 end
 add('buyer',2,1,60);add('buyer',1,1,50);event('MAIL_SHOW')
 local state=P.db.materialPrefs.A
 assert(P:Supply(2,2,6)==5 and state.waitingMail[2].qty==2)
 local invoice=GetInboxInvoiceInfo
 function GetInboxInvoiceInfo(i)if i~=1 then return invoice(i) end end
 event('MAIL_INBOX_UPDATE');epoch=epoch+3;event('MAIL_INBOX_UPDATE')
 GetInboxInvoiceInfo=invoice;event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5 and state.waitingMail[2].qty==2,'attachment counted twice')
 C_Item.GetItemInfoInstant=function(name)if name==titles[2] then return 2 end end
 C_Item.GetItemNameByID=function(id)return titles[id] end
 local peek=GetInboxItem
 local header=GetInboxHeaderInfo
 function GetInboxHeaderInfo(i)return nil,nil,nil,nil,0,0,30,1 end
 function GetInboxItem(i,slot)if i~=1 then return peek(i,slot) end end
 event('MAIL_INBOX_UPDATE');epoch=epoch+3;event('MAIL_INBOX_UPDATE')
 GetInboxItem=peek;event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5 and state.waitingMail[2].qty==2,'attachment reload counted twice')
 GetInboxHeaderInfo=header
 add('buyer',2,2,117);event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5 and not state.waitingMail)""",
 'partial inbox and restricted item':"""add('buyer',2,2,100)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,2 end end
 event('MAIL_SHOW');assert(P:Supply(2,2,8)==4)
 function GetInboxItem()error('no access')end
 event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,8)==2)
 function GetInboxNumItems()return 1,6 end
 event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,8)==2)""",
 'persistent status and scale':"""visit('CLOSED');AuctionHouseFrame=nil
 local x=40
 BankFrame={IsVisible=visible,SearchBox=box(),GetLeft=function()return x end,
  GetTop=function()return 730 end,GetBottom=function()return 110 end,GetRight=function()return 500 end,
  GetEffectiveScale=function()return .8 end}
 function UIParent:GetEffectiveScale()return .8 end
 function UIParent:GetWidth()return 1280 end
 function UIParent:GetHeight()return 768 end
 bankItems[3]=5;event('BANKFRAME_OPENED')
 local f=P.bankStatus;assert(f and f:IsShown() and f.state=='scanning' and not f.mouseEnabled)
 assert(f.point[4]==46 and f.point[5]==104)
 P:TickBank(.2);assert(f.state=='synced' and f.title.text:find('7 items') and f.detail.text:find('2 types'))
 x=120;clock=clock+12;P:UpdateBankStatus();assert(f:IsShown() and f.point[4]==126)
 combat=true;P:UpdateBankStatus();assert(not f:IsShown());combat=false;P:UpdateBankStatus();assert(f:IsShown())
 exit();assert(not f:IsShown())""",
 'retry clears and last sync is honest':"""local firstTime=epoch
 function date(fmt,at)return at==firstTime and '31 Dec 16:30' or '31 Dec 16:31' end
 bank();local f=P.bankStatus;local saved=P:BankSnapshot().at;assert(f.detail.text:find('16:30'))
 epoch=epoch+60;locked=true;event('PLAYERBANKSLOTS_CHANGED',2)
 assert(f.state=='scanning')
 for i=1,3 do P:TickBank(.3);assert(f.state=='retry' and f.detail.text:find('Retrying '..i..' of 3')) end
 P:TickBank(.3);assert(f.state=='waiting' and P.bankRecovery and not P.bankDelay and f.title.text:find('Item busy'))
 assert(P:BankSnapshot().at==saved and P:BankSnapshot().partial)
 locked=false;event('PLAYERBANKSLOTS_CHANGED',2);P:TickBank(.3)
 assert(f.state=='synced' and f.detail.text:find('16:31') and P:BankSnapshot().at==epoch)
 exit();six();assert(P.recipePanel.batch.bank.text=='Bank synced' and P.recipePanel.batch.sync.text:find('16:31'))
 epoch=epoch+86400;P:DrawTools();assert(P.recipePanel.batch.bank.text=='Bank out of date')""",
 'recipe coverage and stale refresh':"""bank();exit();six()
 local p=P.recipePanel;local bar=p.batch
 assert(bar and bar:IsShown() and bar.ready.text=='2 / 6' and bar.action.text=='Buy 1 ingredient')
 assert(bar.detail.text:find('Collect 2 from bank') and p.parts[1].stockFill.w==187)
 assert(bar.bar:IsShown() and bar.bar.w==62 and not bar.mouseEnabled)
 P.db.materialPrefs.A.bank.partial=true;function C_Item.GetItemCount(id)return stock[id] or 0 end
 P:RefreshMaterialCounts();P:DrawTools()
 assert(bar.bank.text=='Bank scan incomplete' and bar.action.text=='Check bank stock')
 assert(not p.parts[1].stockTrack:IsShown() and not p.parts[1].stockFill:IsShown())
 stock[2]=6;event('BAG_UPDATE_DELAYED')
 assert(bar.action.text=='Ready to craft' and bar.bar.w==186 and p.parts[1].stockFill.w==281)
 P:TypeRecipeFilter('zzzzz');assert(not bar:IsShown())""",
 'no saved scan and empty bank':"""local t=openRecipes()
 local bar=P.recipePanel.batch;assert(bar.bank.text=='Visit your bank' and bar.sync.text=='No scan saved')
 bankItems[2]=nil;bank();assert(P.bankStatus.state=='synced' and P.bankStatus.title.text:find('0 items'))
 exit();assert(not P.bankStatus:IsShown())""",
 'bank visit soak':"""for i=1,120 do
 bankItems[2]=i;bank()
 assert(P:Supply(2,2,300)==i+2)
 if i%3==0 then PadChat_Toggle();assert(P.searchField.label=='Bank search') end
 exit();assert(not P.open and not P.bankHint:IsShown() and #queries==0)
 end""",
 'bank shortcut and draft':"""P:RecordAsk(2,200);bank()
 assert(P.bankHint and P.bankHint:IsShown() and not P.open and P.bankHint.text.text:find(expectedMoney(0,4,0),1,true),P.bankHint and P.bankHint.text.text)
 assert(P:BankBox()==BankFrame.SearchBox)
 PadChat_Toggle();assert(P.open and P.searchField.label=='Bank search')
 P:SetText('Sungrass');P:ApplySearchField()
 assert(BankFrame.SearchBox:GetText()=='Sungrass' and not P.open)
 exit();assert(not P.bankHint:IsShown())""",
 'bank refresh':"""bank();assert(P:Supply(2,2,10)==4)
 bankItems[2]=4;event('PLAYERBANKSLOTS_CHANGED',2);P:TickBank(.25)
 assert(P:Supply(2,2,10)==6)
 locked=true;event('BAG_UPDATE_DELAYED');P:TickBank(.25)
 assert(P:Supply(2,2,10)==2)
 locked=false;P:TickBank(.5);assert(P:Supply(2,2,10)==6)
 exit();guid='B';assert(P:Supply(2,2,10)==2)
 guid='A';epoch=epoch+86400;assert(P:Supply(2,2,10)==2)""",
 'close during debounce':"""bank()
 bankItems[2]=42;event('PLAYERBANKSLOTS_CHANGED',2)
 exit();local n,stored=P:Supply(2,2,6);assert(n==44 and stored==42 and not P.db.materialPrefs.A.bank.partial)""",
 'immediate departure after a deposit':"""bank()
 bankItems[2]=49;event('BAG_UPDATE_DELAYED')
 BankFrame=nil;exit();assert(P:Supply(2,0,6)==49 and not P.db.materialPrefs.A.bank.partial)""",
 'late bag event after the bank hides':"""bank();BankFrame=nil;event('BAG_UPDATE_DELAYED')
 exit();assert(P:Supply(2,0,6)==2 and not P.db.materialPrefs.A.bank.partial)""",
 'incomplete saved personal bank with a usable WoW count':"""bank();exit()
 local s=P.db.materialPrefs.A
 s.bank.partial=true;s.bank.items[2]=42;bankItems[2]=49
 six();local found
 for i,v in ipairs(P.tool.items) do if v.item==2 then
  found=true;assert(v.bank==49 and v.collect==4 and v.missing==0 and not v.checkBank)
  assert(P.recipePanel.parts[i].stock.text=='51 / 6')
  assert(not P:SupplyDetail(v):find('Main #') and P:SupplyDetail(v):find('WoW count'))
 end end
 assert(found and s.bank.partial and s.bank.items[2]==42)
 assert(P:OrderQuantity({id=2,required=6},{commodity=true,quantity=100})==nil)""",
 'uncertain stock never suggests buying the same materials':"""bankItems[2]=42;bank();exit()
 local s=P.db.materialPrefs.A;s.bank.partial=true
 function C_Item.GetItemCount(id)return stock[id] or 0 end
 six();local found
 for i,v in ipairs(P.tool.items) do if v.item==2 then
  found=true;assert(v.checkBank==42 and v.bank==0 and not P:SupplyDetail(v):find('Buy'))
  assert(P.recipePanel.parts[i].stock.text=='? / 6')
  assert(P.recipePanel.parts[i].status.text:find('Last bank 42'))
 end end
 assert(found);local job={id=2,required=6}
 assert(not P:OrderQuantity(job,{commodity=true,quantity=100}) and job.checkBank==42)
 assert(quotes==0 and #queries==0)""",
 'no blank replacement while bank inventory is loading':"""bank()
 C_Container.GetContainerItemInfo=function()return nil end
 event('PLAYERBANKSLOTS_CHANGED',2);P:TickBank(.25);exit()
 assert(P.db.materialPrefs.A.bank.items[2]==2 and P.db.materialPrefs.A.bank.partial)""",
 'Greater Mana Potion interrupted refresh':"""local t,s=openRecipes()
 local book=t.book;local r=book.items[1];r.name='Greater Mana Potion';r.output=6149
 r.parts={{item=3358,qty=1},{item=3821,qty=1},{item=3372,qty=1}}
 titles[3358]="Khadgar's Whisker";titles[3821]='Goldthorn';titles[3372]='Leaded Vial'
 book.state.bank={items={[3358]=42,[3821]=49},at=epoch-2400,partial=true}
 function C_Item.GetItemCount(id,include)
  if include then return book.state.bank.items[id] or 0 end
  return 0
 end
 P:LoadBookSelection(t)
 assert(t.items[1].item==3372 and t.items[1].missing==1)
 for i=2,3 do
  local row=t.items[i];local count=book.state.bank.items[row.item]
  assert(row.bank==count and row.missing==0 and row.collect==1)
  assert(P.recipePanel.parts[i].stock.text==count..' / 1' and P.recipePanel.parts[i].status.text:find('Collect'))
 end
 function C_Item.GetItemCount(id,include)return 0 end
 P:RefreshMaterialCounts()
 for i,row in ipairs(t.items) do if row.item~=3372 then
  local line=P.recipePanel.parts[i]
  assert(line.stock.text=='? / 1' and line.status.text:find('Last bank '..book.state.bank.items[row.item]))
 end end
 assert(not P.keyboardHint.text:find('Buy 3'))""",
 'Forever slow bank and a stale total':"""Enum.BankType={Character=8,Account=9}
 local ready=false
 local slots={[6]=48,[7]=10,[8]=10,[9]=10,[10]=10}
 local calls=0
 C_Bank={FetchPurchasedBankTabData=function(k)
  assert(k==8);if ready then return {{ID=6},{ID=7},{ID=8},{ID=9},{ID=10}} end
 end,FetchPurchasedBankTabIDs=function()return {}end}
 local stack=3
 function C_Container.GetContainerNumSlots(b)return slots[b] end
 function C_Container.GetContainerItemInfo(b,i)
  calls=calls+1
  if b==6 and i==42 or b==10 and i==10 then return {itemID=2,stackCount=stack} end
 end
 function C_Container.GetContainerItemID(b,i)
  if b==6 and i==42 or b==10 and i==10 then return 2 end
 end
 local moves=0;function P:CollectBankCrafts()moves=moves+1 end
 bank();local f=P.bankStatus
 for i=1,3 do P:TickBank(.3) end
 assert(f.state=='waiting' and f.title.text=='Bank tabs loading' and not P:BankSnapshot() and calls==0)
 ready=true;P:TickBank(1);assert(calls==88 and f.title.text=='Checking stacks' and not P:BankSnapshot())
 assert(P.bankRecovery==.25)
 stack=4;P:TickBank(2);assert(calls==176 and not P:BankSnapshot())
 P:TickBank(3.1);assert(calls==264 and f.state=='synced' and f.title.text:find('8 items'))
 assert(P:BankSnapshot().locations[2].more and not P.bankRecovery and moves==0)
 exit();assert(P:Supply(2,0,8)==8)""",
 'bank unlocks on the final recovery read':"""locked=true
 function C_Container.GetContainerItemID(_,i)if bankItems[i] then return i end end
 function C_Item.GetItemCount()return 0 end
 bank();for i=1,7 do P:TickBank(8) end
 assert(P.bankRecovery==7 and not P:BankSnapshot())
 locked=false;P:TickBank(7.1)
 assert(P.bankRecovery==.25 and not P:BankSnapshot())
 P:TickBank(.26);assert(not P.bankRecovery and P.bankStatus.state=='synced' and P:BankSnapshot().items[2]==2)""",
 'empty expansion socket and missing bag':"""Enum.BankType={Character=8}
 Enum.BagIndex={Characterbanktab=88}
 C_Bank={FetchPurchasedBankTabData=function()return {{ID=6},{ID=7}}end,ShouldUsePlayerBagsInBank=function()return true end}
 ItemLocation={CreateFromBagAndSlot=function(_,bag,i)assert(bag==88 and i==2);return {bag=bag}end}
 local equipped=true
 function C_Item.DoesItemExist(loc) return equipped end
 function C_Container.GetContainerNumSlots(b)return b==6 and 8 or 0 end
 bank();assert(P.bankReason=='Tab 2 loading' and not P:BankSnapshot())
 equipped=false;P:TickBank(.3);assert(P:BankSnapshot().items[2]==2 and P.bankStatus.state=='synced')""",
 'no hidden retry after close':"""locked=true;bank()
 for i=1,3 do P:TickBank(.3) end
 assert(P.bankRecovery);exit();locked=false;P:TickBank(10)
 assert(not P.bankRecovery and not P:BankSnapshot() and not P.bankStatus:IsShown())""",
 'mismatch without corroboration':"""bank();local stamp=P:BankSnapshot().at
 epoch=epoch+30;function C_Item.GetItemCount()return 0 end
 event('PLAYERBANKSLOTS_CHANGED',2)
 for i=1,9 do P:TickBank(8) end
 assert(not P.bankRecovery and P.bankStatus.state=='partial' and P.db.lastBankScanIssue.reason=='Counts disagree')
 assert(P:BankSnapshot().partial and P:BankSnapshot().at==stamp)""",
 'bank tab only':"""Enum.BankType={Character=8,Account=9}
 C_Bank={FetchPurchasedBankTabIDs=function(t)assert(t==8);return {15,16}end}
 C_Container.GetContainerNumSlots=function(i)assert(i==15 or i==16);return i==15 and 2 or 1 end
 bank();exit();assert(P:Supply(2,2,6)==4)""",
 'mail and stock':"""bank();exit()
 add('buyer',2,1,123)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,1 end end
 event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,6)==5)
 local n,stored,incoming,take=P:Supply(2,2,6,1)
 assert(n==4 and stored==2 and incoming==1 and take==2)
 mail={};event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,6)==4)""",
 'uncertain bank stays in PadChat':"""bankItems[2]=10;bank();exit()
 local s=P.db.materialPrefs.A;s.bank.partial=true
 function C_Item.GetItemCount(id)return stock[id] or 0 end
 six();hit('PAD1');herb()
 assert(P.tool.manualLimit==4 and not P.tool.need and P.keyboardHint.text:find('10 is unverified'))
 hit('PAD1');assert(P.open and P.order.state=='quantity' and P.order.qty==0 and quotes==0)
 hit('PADDDOWN');hit('PAD1');assert(quotes==0 and P.order.state=='quantity')
 hit('PAD4');assert(P.order.qty==4)
 hit('PADDLEFT');hit('PADDLEFT');assert(P.order.qty==2)
 hit('PADDDOWN');hit('PAD1');assert(quotes==1 and qty==2 and P.order.state=='pricing')
 event('COMMODITY_PRICE_UPDATED',100,200)
 assert(P.order.state=='ready' and P.tool.index==1 and not P.tool.armBuy and not P.quotePanel.steps[1]:IsShown())
 s.bank.partial=false;hit('PADDDOWN');hit('PAD1');assert(P.order.state=='stop')""",
 'Mountain Silversage 100 needed and 10 unverified':"""bankItems[2]=10;bank();exit()
 P.db.materialPrefs.A.bank.partial=true
 function C_Item.GetItemCount(id)return stock[id] or 0 end
 stock[2]=0;names[2]='Mountain Silversage';titles[2]=names[2]
 six();local v=P.tool.items[1];assert(v.item==2);v.qty=100
 hit('PAD1');assert(queries[1]==names[2])
 C_AuctionHouse.GetItemKeyInfo=function(k) return {itemName=names[2],isCommodity=true} end
 ready();assert(P.tool.manualLimit==100 and not P.tool.need)
 hit('PAD1');assert(P.order.state=='quantity' and P.order.qty==0 and quotes==0)
 hit('PADRTRIGGER');assert(P.order.qty==10)
 hit('PAD4');hit('PADLTRIGGER');assert(P.order.qty==90 and quotes==0)
 hit('PADDDOWN');hit('PAD1');assert(quotes==1 and qty==90)
 event('COMMODITY_PRICE_UPDATED',100,9000);assert(P.order.state=='ready' and P.tool.index==1)
 hit('PAD2');assert(P.tool.book and P.open)""",
 'uncertain order cancel':"""bankItems[2]=10;bank();exit()
 P.db.materialPrefs.A.bank.partial=true
 function C_Item.GetItemCount(id)return stock[id] or 0 end
 six();hit('PAD1');herb();hit('PAD1');hit('PADDRIGHT');hit('PAD2')
 assert(P.tool.book and P.tool.book.right and not P.order and quotes==0)""",
 'order quotes actual shortage':"""bank();exit();six()
 local row=P.tool.items[1]
 assert(row.item==2 and row.bank==2 and row.missing==2 and row.collect==2)
 assert(P.recipePanel.parts[1].status.text:find('Bank 2') and P.recipePanel.parts[1].status.text:find('Buy 2'))
 hit('PAD1');herb();assert(P.tool.need==2 and P.marketSummary.detail.text:find('Bank 2'))
 hit('PAD1');assert(P.order and qty==2 and quotes==1)
 epoch=epoch+86401;event('COMMODITY_PRICE_UPDATED',100,200)
 assert(not P.order or P.order.state~='ready')
 assert(#queries==1)""",
 'bank covers all':"""bankItems[2]=10;bank();exit();six()
 for i,v in ipairs(P.tool.items) do if v.item==2 then P.tool.index=i;assert(v.collect==4 and v.missing==0) end end
 hit('PAD1');assert(#queries==0 and quotes==0 and P.tool.book and P.keyboardHint.text:find('Collect 4'))""",
 'prices':"""P:RecordAsk(2,200);P:RecordAsk(2,100)
 assert(not P:PriceContext(2,200))
 epoch=epoch+86400;P:RecordAsk(2,50);assert(P:PriceContext(2,50):find('50%% below'))
 epoch=epoch+86400;P:RecordAsk(2,150);assert(P:PriceContext(2,150):find('100%% above'))
 P.recipeRate=15;assert(not P:PriceContext(2,150));P.recipeRate=5
 epoch=epoch+86400*8;assert(not P:PriceContext(2,150))""",
 'overview covers zero and unspent stock':"""local state=collect()
 PadChat_Toggle();spoke(1,0,'Sales');P:AuctionReport('ahSummary')
 assert(P.tool.items[5].price=='No sales' and P.marketSummary.value.text==expectedMoney(0,0,0))
 state.receipts={{kind='buy',qty=17,name='Test',total=12587,cut=0,at=epoch,parts={{qty=17,total=12587}}}}
 P:AuctionReport('ahSummary')
 local o=P.tool.items[2].overview
 assert(o.spent==12587 and o.buys==1 and o.sales==0 and P.tool.items[5].price=='No sales')
 assert(P.marketSummary.value.text:find('-'..expectedMoney(1,25,87),1,true))
 local b=P.toolButtons[3];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
 assert(P.tool.auction=='ahSummary' and P.tool.index==3 and P.tool.items[3].overview.period=='Last 7 days')""",
 'overview confirmed losses and no estimated profits':"""local state=collect()
 state.receipts={
 {kind='sold',qty=10,name='A',total=120,cut=10,cost=150,basis='Manual',at=epoch},
 {kind='sold',qty=2,name='B',total=230,cut=20,cost=200,basis='Purchase',at=epoch},
 {kind='sold',qty=8,name='C',total=500,cut=25,cost=5,basis='Recipe',at=epoch},
 {kind='sold',qty=1,name='D',total=140,cut=7,estimate=8,at=epoch},
 {kind='buy',qty=2,name='B',total=200,cut=0,at=epoch-86400},
 {kind='buy',qty=3,name='C',total=1512,cut=0,at=epoch-30*86400}}
 PadChat_Toggle();spoke(1,0,'Sales');P:AuctionReport('ahSummary')
 local o=P.tool.items[1].overview
 assert(o.gross==990 and o.fees==62 and o.received==928 and o.spent==200 and o.cost==350 and o.paid==320)
 assert(P.tool.items[5].label=='Profit on 2 of 4 sales' and P.tool.items[5].price:find('-'..expectedMoney(0,0,30),1,true))
 assert(o.balance:find('+'..expectedMoney(0,7,28),1,true))
 hit('PADLSHOULDER');assert(P.tool.items[1].overview.spent==0 and P.tool.items[1].overview.cost==350)""",
 'report controls and totals':"""inputs();craft('cast');sell(1,110);epoch=epoch+2*86400;sell(1,250)
 function api.GetOwnedAuctions()return {{auctionID=33,status=0,itemKey={itemID=2},quantity=4,buyoutAmount=4567}} end
 event('OWNED_AUCTIONS_UPDATED')
 PadChat_Toggle();spoke(1,0,'Sales')
 hit('PADDRIGHT');hit('PADDRIGHT')
 assert(P.tool.auction=='ahSummary' and #P.tool.items==5)
 local function check(i,s,c) assert(P.tool.items[i].price:find(expectedMoney(0,s,c),1,true),P.tool.items[i].price) end
 check(1,3,60);check(2,0,20);check(3,3,40);check(4,2,13);check(5,1,27)
 assert(P.marketSummary.value.text:find(expectedMoney(0,1,27),1,true))
 for i=1,4 do hit('PADDDOWN') end
 assert(P.keyboardHint.text:find(expectedMoney(0,2,13),1,true) and P.tool.index==5)
 hit('PADLSHOULDER');assert(P.tool.index==5 and P.toolHeader.period.text.text:find('Last 24 hours'))
 check(1,2,50);check(2,0,10);check(3,2,40);check(4,0,0);check(5,1,34)
 assert(P.marketSummary.value.text:find(expectedMoney(0,2,40),1,true))
 hit('PADDRIGHT');assert(P.tool.auction=='ahActive' and P.tool.items[1].price:find(expectedMoney(0,45,67),1,true))
 assert(not P.toolHeader.period:IsShown())
 hit('PADDRIGHT');assert(P.tool.auction=='ahSell')
 hit('PADDRIGHT');assert(P.tool.auction=='ahFlips')
 hit('PADDRIGHT');assert(P.tool.auction=='ahSales')
 local tabs=P.toolHeader.reportTabs;tabs[3].scripts.OnMouseDown(tabs[3],'LeftButton');tabs[3].scripts.OnClick(tabs[3],'LeftButton');assert(P.tool.auction=='ahSummary')
 hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==2)""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(not selected and buys==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed bank/market',name)
  raise
print('PASS',len(cases),'bank and market cases')
