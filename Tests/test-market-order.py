"""Offline transaction spy. No real network, game, input, or purchases."""
from pathlib import Path
src=Path(__file__).with_name('test-market.py')
g={'__file__':str(src)}
exec(src.read_text().split('cases={')[0],g)
setup=g['setup']+"""
local api=C_AuctionHouse
local quotes,buys,cancels,qty=0,0,0,0
local money,left=100000,10
function GetMoney()return money end
function P.frame:IsVisible() return self:IsShown() end
function api.GetQuoteDurationRemaining()return left end
function api.StartCommoditiesPurchase(id,q) quotes=quotes+1;qty=q end
function api.CancelCommoditiesPurchase() cancels=cancels+1 end
function api.ConfirmCommoditiesPurchase(id,q)
 assert(id==2 and q==qty and P.order.state=='pending')
 buys=buys+1
end
rows[2].totalQuantity=100
stock[1]=20;stock[2]=2
local function plan()
 market();spoke(-1,-1,'Recipes');hit('PADFORWARD')
 for i=1,5 do hit('PADDUP') end
 hit('PAD1');assert(P.tool.book and P.tool.book.right and P.tool.items[1].missing==4)
 hit('PAD1');herb();assert(P.tool.need==4 and P.searchField.job.required==6)
end
local function ask()
 plan();hit('PAD1');assert(P.order and P.order.state=='pricing' and qty==4 and quotes==1 and buys==0)
end
local function quote()
 ask();event('COMMODITY_PRICE_UPDATED',121212,484848)
end
money=999999
local function approve()
 hit('PADDDOWN');hit('PAD1')
end
local function choose()
 quote();assert(P.order.state=='ready' and P.tool.index==1 and P.tool.items[2].price==expectedMoney(48,48,48))
 hit('PADDDOWN');assert(P.tool.index==2)
end
"""
cases={
 'paid receipt':"function time()return 100000 end;choose();hit('PAD1');event('COMMODITY_PURCHASE_SUCCEEDED');event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');P:AuctionReport('ahBought');assert(#P.tool.items==1 and P.tool.items[1].receipt.total==484848 and P.tool.items[1].receipt.qty==4 and buys==1)",
 'plan':"choose();hit('PAD1');assert(buys==1);approve();hit('PAD1');assert(buys==1);event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');assert(P.tool.book);hit('PAD1');assert(quotes==1 and not selected)",
 'hover':"quote();P.toolButtons[2].scripts.OnEnter(P.toolButtons[2]);assert(P.tool.index==1);hit('PAD1')",
 'synthetic navigation':"quote();P:Act('down');hit('PAD1')",
 'owned focus':"plan();focus=b;hit('PAD1');assert(not P.order)",
 'price only':"quote();hit('PAD1');assert(not P.order and cancels==1)",
 'back':"choose();hit('PAD2');assert(not P.order and cancels==1)",
 'hold':"ask();edge('PAD1','Down');event('COMMODITY_PRICE_UPDATED',5,20);hit('PADDDOWN');edge('PAD1','Up')",
 'options':"choose();hit('PADFORWARD');P:Act('select');P:ToolAction('select')",
 'mouse':"choose();local btn=P.toolButtons[2];btn.scripts.OnClick(btn,'LeftButton');assert(buys==0);btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');assert(buys==1)",
 'other addon':"choose();api.StartCommoditiesPurchase(3,1);hit('PAD1');assert(cancels==0)",
 'timer':"choose();clock=clock+20;hit('PAD1')",
 'expiry':"choose();left=0;hit('PAD1')",
 'changed price':"choose();event('COMMODITY_PRICE_UPDATED',10,40);hit('PAD1')",
 'funds':"choose();money=1;hit('PAD1')",
 'unavailable':"ask();event('COMMODITY_PRICE_UNAVAILABLE');approve()",
 'changed bag':"choose();stock[2]=3;hit('PAD1')",
 'bag at start':"plan();stock[2]=4;hit('PAD1');assert(quotes==0 and not selected)",
 'enough':"plan();stock[2]=6;hit('PAD1');assert(quotes==0 and not selected)",
 'dialog':"choose();a.BuyDialog={IsVisible=visible};hit('PAD1')",
 'lost focus':"choose();focus=native('elsewhere');hit('PAD1')",
 'lost button':"choose();edge('PAD1','Down');event('GAME_PAD_DISCONNECTED');edge('PAD1','Up')",
 'block':"choose();event('ADDON_ACTION_BLOCKED','PadChat','UNKNOWN()');hit('PAD1')",
 'combat':"choose();combat=true;event('PLAYER_REGEN_DISABLED');hit('PAD1')",
 'zone':"choose();visit('CLOSED');event('COMMODITY_PRICE_UPDATED',5,20);assert(not P.open and not P.order)",
 'retry':"choose();hit('PAD1');event('COMMODITY_PURCHASE_FAILED');hit('PAD2');assert(P.tool.book);clock=clock+1;hit('PAD1');ready();hit('PAD1');assert(quotes==2 and buys==1)",
 'query without plan':"prices();hit('PAD1');assert(selected==13 and quotes==0)",
 'manual refresh':"plan();clock=clock+2;hit('PAD4');ready();hit('PAD1');assert(qty==4 and quotes==1)",
}
for name,case in cases.items():
 expected=1 if name in ('plan','mouse','retry','paid receipt') else 0
 script=g['g']['env']['prefix']+setup+case+f'\nassert(buys=={expected} and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed order",name)
  raise
print('PASS',len(cases),'order cases')
