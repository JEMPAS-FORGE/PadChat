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
 'tracked cost used once':"""local s=inputs();craft('craft')
 C_Container.GetContainerNumSlots=function(b) return b==0 and 1 or 0 end
 C_Container.GetContainerItemInfo=function(b,i) return {itemID=dye,isBound=false} end
 C_Container.GetContainerItemLink=function(b,i) return '|Hitem:249430|h[Magenta Dye]|h' end
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT')
 local v=P.tool.items[1]
 assert(v.unitCost==107 and v.caption=='Craft cost' and s.costLots[#s.costLots].used==0)
 hit('PAD2');P:Close()
 assert(sell(1,100).cost==107)""",
 'bank position':"""bank();exit()
 local text=P:SupplyDetail({item=2,bags=1,bank=2,bankAge='now'})
 assert(text:find('Main #2'),text)""",
 'sell check':"""buy(2,3,177);add('buyer',2,3,177);collect()
 C_Container.GetContainerNumSlots=function(b) return b==0 and 2 or 0 end
 C_Container.GetContainerItemInfo=function(b,i) return {itemID=2,isBound=i==2} end
 C_Container.GetContainerItemLink=function(b,i) return '|Hitem:2|h[Sungrass]|h' end
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT')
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
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT');hit('PADDLEFT')
 assert(P.tool.auction=='ahActive');hit('PAD1');assert(queries[1]=='Sungrass')
 api.GetItemKeyInfo=function()return {itemName='Sungrass',isCommodity=true}end
 ready();assert(not P.tool.viewListing and P.tool.job.comparison)
 hit('PAD2');assert(P.tool.auction=='ahActive')""",
 'pending across visits':"""buy(2,3,177)
 visit('CLOSED');visit('SHOW')
 assert(P:Supply(2,2,6)==5)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,3 end end
 add('buyer',2,3,177);event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,2,6)==5)
 stock[2]=5;mail={};event('MAIL_INBOX_UPDATE')
 assert(P:Supply(2,5,6)==5)
 assert(#P.db.materialPrefs.A.receipts==1)""",
 'stale and inaccessible bank':"""bank();exit();assert(P:Supply(2,2,6)==4)
 C_Container.GetContainerItemInfo=function() error('restricted inventory') end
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
 P.toolHeader.period.scripts.OnClick();assert(overview().period=='Last 24 hours' and overview().sales==1)
 hit('PADRSHOULDER');assert(overview().period=='Last 30 days')
 hit('PADDLEFT');assert(P.tool.auction=='ahBought');hit('PADDLEFT');hit('PADDLEFT')
 assert(P.tool.auction=='ahSell');hit('PADDLEFT')
 assert(P.tool.auction=='ahActive' and not P.tool.items[1].receipt)""",
 'partial inbox and restricted item':"""add('buyer',2,2,100)
 function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,2 end end
 event('MAIL_SHOW');assert(P:Supply(2,2,8)==4)
 function GetInboxItem()error('no access')end
 event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,8)==2)
 function GetInboxNumItems()return 1,6 end
 event('MAIL_INBOX_UPDATE');assert(P:Supply(2,2,8)==2)""",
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
 local b=P.toolButtons[3];b.scripts.OnClick(b,'LeftButton')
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
 hit('PADDRIGHT');assert(P.tool.auction=='ahSales')
 local tabs=P.toolHeader.reportTabs;tabs[3].scripts.OnClick(tabs[3]);assert(P.tool.auction=='ahSummary')
 hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==2)""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(not selected and buys==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed bank/market',name)
  raise
print('PASS',len(cases),'bank and market cases')
