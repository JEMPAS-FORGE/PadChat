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
local function small()
 plan();rows[2].totalQuantity=3;clock=clock+2;hit('PAD4');ready()
 assert(not P.tool.need and P.tool.manualLimit==3)
 hit('PAD1');assert(P.order.state=='quantity' and not selected and quotes==0)
end
local function multi()
 stock[1]=0;market();spoke(-1,-1,'Recipes');hit('PADFORWARD')
 for i=1,5 do hit('PADDUP') end
 hit('PAD1');if P.tool.items[1].item~=2 then hit('PADDDOWN') end
 assert(P.tool.items[P.tool.index].item==2)
 hit('PAD1');herb();hit('PAD1')
 event('COMMODITY_PRICE_UPDATED',121212,484848);approve()
 event('COMMODITY_PURCHASE_SUCCEEDED')
 assert(P.tool.items[2].nextID==1 and P.db.marketTipsSeen.receipt)
end
local function click(btn)
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
end
"""
cases={
 'external warning interrupts listing':"""plan();local btn=P.toolButtons[1]
 btn.scripts.OnMouseDown(btn,'LeftButton');event('ADDON_ACTION_BLOCKED','Auctionator','SpellStopCasting()')
 btn.scripts.OnClick(btn,'LeftButton');assert(not P.order and quotes==0 and not P.tvActionFailed)
 click(btn);assert(P.order.state=='pricing' and quotes==1)""",
 'external warning interrupts listing pad':"""plan();edge('PAD1','Down')
 event('ADDON_ACTION_FORBIDDEN','Auctionator','ClearTarget()');edge('PAD1','Up')
 assert(not P.order and quotes==0);hit('PAD1');assert(quotes==1)""",
 'quantity after unrelated warning':"""small();click(P.quotePanel.steps[3]);assert(P.order.qty==1)
 local btn=P.quotePanel.steps[4];btn.scripts.OnMouseDown(btn,'LeftButton')
 event('ADDON_ACTION_BLOCKED','Auctionator','SpellStopTargeting()')
 btn.scripts.OnClick(btn,'LeftButton');assert(P.order.qty==1 and quotes==0)
 click(P.quotePanel.steps[3]);assert(P.order.qty==2 and not P.order.foreign and quotes==0)
 click(P.toolButtons[2]);assert(quotes==1 and qty==2)""",
 'quantity after unrelated warning pad':"""small();hit('PADDRIGHT');hit('PADDDOWN');edge('PAD1','Down')
 event('ADDON_ACTION_FORBIDDEN','Auctionator','ClearTarget()');edge('PAD1','Up')
 assert(P.order.qty==1 and quotes==0);hit('PADDRIGHT');assert(P.order.qty==2)
 approve();assert(quotes==1 and qty==2)""",
 'quantity after controller disconnect':"""small();event('GAME_PAD_DISCONNECTED')
 P:PollOrder();assert(P.order.state=='stop' and P.order.message:find('interrupted') and quotes==0 and cancels==0)""",
 'quantity after other purchase':"""small();P.order.foreign=true;P:PollOrder()
 assert(P.order.state=='stop' and quotes==0 and cancels==0)""",
 'external warning during quote':"""choose();event('ADDON_ACTION_FORBIDDEN','Auctionator','ClearTarget()')
 P:PollOrder();assert(P.order.state=='stop' and cancels==0);hit('PAD1');assert(quotes==1)""",
 'quantity after own warning':"""small();event('ADDON_ACTION_BLOCKED','PadChat','UNKNOWN()')
 assert(P.orderDisabled and P.tvActionFailed);P:AdjustOrderQuantity(1);assert(quotes==0)""",
 'mouse released after leaving Buy':"""quote();local btn=P.toolButtons[2]
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnLeave(btn)
 btn.scripts.OnClick(btn,'LeftButton');assert(P.order.state=='ready')""",
 'mouse Buy interrupted by resize':"""quote();local btn=P.toolButtons[2]
 btn.scripts.OnMouseDown(btn,'LeftButton');event('DISPLAY_SIZE_CHANGED')
 btn.scripts.OnClick(btn,'LeftButton');assert(P.order.state=='ready')""",
 'departure cancels held buy even on rapid return':"""choose();edge('PAD1','Down')
 local frame=AuctionHouseFrame
 Enum.PlayerInteractionType={Auctioneer=9}
 C_PlayerInteractionManager={IsInteractingWithNpcOfType=function()return false end}
 AuctionHouseFrame={IsShown=function()return false end}
 P.nextHouseCheck=nil;P:CheckAuctionExit()
 assert(P.houseGoneSince and not P:MarketSupported() and not P.tool.armBuy)
 AuctionHouseFrame=frame;P.nextHouseCheck=nil;P:CheckAuctionExit()
 assert(not P.houseGoneSince);edge('PAD1','Up');assert(buys==0)""",
 'gamepad Buy interrupted by scale':"choose();edge('PAD1','Down');event('UI_SCALE_CHANGED');edge('PAD1','Up')",
 'gamepad Buy interrupted by handoff':"choose();edge('PAD1','Down');P.controllerHandoff=true;edge('PAD1','Up')",
 'new click after cancelled Buy':"""quote();local btn=P.toolButtons[2]
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnHide(btn);btn.scripts.OnClick(btn,'LeftButton')
 assert(buys==0);btn.scripts.OnMouseDown(btn,'LeftButton');event('GAME_PAD_ACTIVE_CHANGED',false)
 btn.scripts.OnClick(btn,'LeftButton')""",
 'cancelled quantity step':"""small();local btn=P.quotePanel.steps[5]
 btn.scripts.OnMouseDown(btn,'LeftButton');P:NoteInput(true);btn.scripts.OnClick(btn,'LeftButton')
 assert(P.order.qty==0);click(btn);assert(P.order.qty==3 and quotes==0)""",
 'interrupted listing press':"""plan();edge('PAD1','Down');P:NoteInput(false);edge('PAD1','Up')
 assert(not P.order and quotes==0);hit('PAD1');assert(P.order and quotes==1)""",
 'mouse partial':"""small();click(P.quotePanel.steps[4]);assert(P.order.qty==3)
 click(P.quotePanel.steps[2]);assert(P.order.qty==2 and quotes==0)
 click(P.toolButtons[2]);assert(qty==2 and quotes==1 and not selected and buys==0)
 event('COMMODITY_PRICE_UPDATED',100,200);assert(P.order.state=='ready' and buys==0)
 click(P.toolButtons[2]);assert(buys==1);click(P.toolButtons[2]);assert(buys==1 and not selected)""",
 'changed bag before manual check':"small();hit('PADDRIGHT');stock[2]=3;approve();assert(quotes==0 and not selected and P.order.state=='stop')",
 'price changed before manual check':"small();hit('PAD4');rows[2].minPrice=987654;approve();assert(quotes==0 and not selected and P.order.state=='stop')",
 'cancel partial':"small();hit('PAD2');assert(not P.order and P.tool.book and quotes==0 and cancels==0 and not selected)",
 'hold across manual edit':"small();hit('PAD4');local btn=P.toolButtons[2];btn.scripts.OnMouseDown(btn,'LeftButton');hit('PADDLEFT');btn.scripts.OnClick(btn,'LeftButton');assert(quotes==0 and not selected)",
 'no native redirect when disabled':"plan();P.orderDisabled=true;hit('PAD1');assert(P.open and P.tool.notice and not P.order and quotes==0 and not selected)",
 'quote unavailable after query':"plan();api.StartCommoditiesPurchase=nil;hit('PAD1');assert(P.open and P.tool.notice and not P.order and quotes==0 and not selected)",
 'next recipe material on pad':"""multi();hit('PADRSHOULDER')
 assert(P.tool.book and P.tool.book.right and P.tool.items[P.tool.index].item==1)
 assert(buys==1 and quotes==1 and #queries==1 and not P.order)""",
 'next recipe material by mouse':"""multi();click(P.toolButtons[2])
 assert(P.tool.book and P.tool.book.right and P.tool.items[P.tool.index].item==1)
 assert(buys==1 and quotes==1 and #queries==1 and not P.order)""",
 'recheck next material before return':"""multi();stock[1]=99;hit('PADRSHOULDER')
 assert(P.tool.book and P.tool.book.right and P.tool.items[P.tool.index].missing==0)
 assert(buys==1 and quotes==1 and #queries==1 and not P.order)""",
 'paid receipt':"function time()return 100000 end;choose();hit('PAD1');event('COMMODITY_PURCHASE_SUCCEEDED');event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');P:AuctionReport('ahBought');assert(#P.tool.items==1 and P.tool.items[1].receipt.total==484848 and P.tool.items[1].receipt.qty==4 and buys==1)",
 'plan':"choose();hit('PAD1');assert(buys==1);approve();hit('PAD1');assert(buys==1);event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');assert(P.tool.book);hit('PAD1');assert(quotes==1 and not selected)",
 'hover':"quote();P.toolButtons[2].scripts.OnEnter(P.toolButtons[2]);assert(P.tool.index==1);hit('PAD1')",
 'synthetic navigation':"quote();P:Act('down');hit('PAD1')",
 'old down before quote':"ask();edge('PADDDOWN','Down');event('COMMODITY_PRICE_UPDATED',5,20);P:Act('down');hit('PAD1')",
 'old down plus stick':"ask();edge('PADDDOWN','Down');event('COMMODITY_PRICE_UPDATED',5,20);P:ToolStick(0,0);P:ToolStick(0,-1);hit('PAD1')",
 'mouse takes over':"choose();P:NoteInput(false);hit('PAD1')",
 'mouse during confirm':"choose();edge('PAD1','Down');P:NoteInput(false);edge('PAD1','Up')",
 'controller wakes':"choose();event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true);hit('PAD1')",
 'held across rearm':"choose();edge('PAD1','Down');hit('PADDUP');hit('PADDDOWN');edge('PAD1','Up')",
 'controller interrupts click':"quote();local btn=P.toolButtons[2];btn.scripts.OnMouseDown(btn,'LeftButton');hit('PADDDOWN');btn.scripts.OnClick(btn,'LeftButton')",
 'fresh after handoff':"choose();P:NoteInput(false);approve()",
 'fresh after quote':"ask();edge('PADDDOWN','Down');event('COMMODITY_PRICE_UPDATED',5,20);edge('PADDDOWN','Up');approve()",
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
 'warning on closing with a purchase in flight':"""choose();hit('PAD1');visit('CLOSED')
 event('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
 assert(P.db.lastBlockedMarketStage=='pending' and P.db.firstBlocks[1].marketStage=='pending')
 assert(P.db.blockedHistory[#P.db.blockedHistory].marketStage=='pending')
 assert(P.db.lastBlockedAction=='SetPreferredGamepadInteractTarget()')""",
 'payment hold survives reload without changing stock':"""local wall=1234000
 function time()return wall end
 choose();hit('PAD1');visit('CLOSED')
 local saved=P:FlipPreferences().checkoutHolds
 assert(saved[2].qty==4 and saved[2].at==wall and not saved[2].total)
 clock=0;wall=wall+8;P.db.materialPrefs={}
 assert(not P:CheckoutGuard(2))
 P.db.materialPrefs.A={checkoutHolds=saved}
 assert(P:CheckoutGuard(2):find('22s') and P:CheckoutGuard(1))
 local state=P:FlipPreferences()
 assert(P:Supply(2,2,6)==2 and not state.waitingMail and not state.receipts)
 clock=clock+3;assert(not P:CheckoutGuard(1) and P:CheckoutGuard(2))
 clock=clock+19;assert(not P:CheckoutGuard(2) and not state.checkoutHolds)
 P.db.materialPrefs.A={checkoutHolds={[2]={qty=1,at=wall-30},[3]={qty=2,at=wall+35},[4]='bad'}}
 assert(not P:CheckoutGuard(2) and not P:FlipPreferences().checkoutHolds)""",
 'definite results remove saved hold':"""function time()return 1234000 end
 choose();hit('PAD1');assert(P:FlipPreferences().checkoutHolds[2].qty==4)
 event('COMMODITY_PURCHASE_FAILED');assert(not P:FlipPreferences().checkoutHolds and not P:CheckoutGuard(2))""",
 'lost purchase result survives a new visit':"""choose();hit('PAD1')
 assert(buys==1 and P.order.state=='pending')
 visit('CLOSED');clock=clock+2;visit('SHOW');market()
 P:RequestMarket('Sungrass',2,6,true);ready();assert(P.tool.need==4 and #queries==2)
 hit('PAD1');assert(not P.order and P.tool.notice:find('Unconfirmed') and buys==1 and quotes==1)
 assert(P:CheckoutGuard(1) and P:CheckoutGuard(2))
 clock=clock+10;assert(not P:CheckoutGuard(1) and P:CheckoutGuard(2))
 event('COMMODITY_PURCHASE_SUCCEEDED')
 assert(P:CheckoutGuard(2) and not P.ordered)
 P:PollMarket(.25);assert(P.keyboardHint.text:find('18s') and quotes==1)
 clock=clock+20;assert(not P:CheckoutGuard(2))
 P:PollMarket(.25);assert(P.keyboardHint.text:find('fresh price') and not P.tool.waitForCheckout and quotes==1)
 hit('PAD1');assert(P.order.state=='pricing' and quotes==2 and buys==1)""",
 'zone':"choose();visit('CLOSED');event('COMMODITY_PRICE_UPDATED',5,20);assert(not P.open and not P.order)",
 'retry':"choose();hit('PAD1');event('COMMODITY_PURCHASE_FAILED');hit('PAD2');assert(P.tool.book);clock=clock+1;hit('PAD1');ready();hit('PAD1');assert(quotes==2 and buys==1)",
 'query without plan':"prices();hit('PAD1');assert(P.order.state=='quantity' and P.order.qty==0 and not selected and quotes==0)",
 'finished item controller and mouse':"""market();spoke(-1,-1,'Recipes')
 local book=P.tool.book
 book.items[book.row].output=2
 names[2]='Item 2'
 hit('PADDLEFT');hit('PAD1');assert(#queries==1 and queries[1]=='Item 2')
 ready();assert(#P.tool.items==1 and not P.tool.need and P.tool.manualLimit==100)
 click(P.toolButtons[1]);assert(P.open and P.order.state=='quantity' and P.order.qty==0 and not selected and quotes==0)
 hit('PADRTRIGGER');click(P.quotePanel.steps[3]);assert(P.order.qty==11 and quotes==0)
 approve();assert(quotes==1 and qty==11 and not selected and buys==0)
 event('COMMODITY_PRICE_UPDATED',50,550);assert(P.order.state=='ready' and P.tool.index==1 and buys==0)
 hit('PAD1');assert(not P.order and P.tool.auction=='ahResults' and cancels==1)
 hit('PAD2');assert(P.tool.book==book and not selected and buys==0)""",
 'direct confirmed once':"""market();P:SetText('Item 2');hit('PADFORWARD');ready()
 hit('PAD1');assert(P.order.qty==0);approve();assert(quotes==0)
 hit('PADDRIGHT');approve();assert(quotes==1 and qty==1 and buys==0)
 event('COMMODITY_PRICE_UPDATED',50,50);assert(P.order.state=='ready' and buys==0)
 approve();assert(buys==1 and not selected)
 event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');hit('PAD1')
 assert(not P.order and quotes==1 and buys==1 and not selected)""",
 'direct changed row':"""prices();hit('PAD1');hit('PADDRIGHT')
 rows[13].minPrice=45678;approve();assert(P.order.state=='stop' and not selected and quotes==0)""",
 'direct return multiple':"""prices();hit('PAD1');assert(P.order.job.id==13)
 hit('PAD2');assert(#P.tool.items>1 and not P.tool.job.id)
 hit('PADDDOWN');hit('PAD1');assert(P.order.job.id==12 and P.order.qty==0 and not selected and quotes==0)""",
 'direct lost query':"""prices();hit('PAD1');hit('PADDRIGHT');approve()
 P.searchField.job={};event('COMMODITY_PRICE_UPDATED',50,50);assert(P.order.state=='stop' and not selected)""",
 'direct lost APIs':"""prices();api.StartCommoditiesPurchase=nil;hit('PAD1')
 assert(not selected and P.open and P.tool.notice and not P.order and quotes==0)""",
 'direct non commodity':"""commodity=false;prices();hit('PAD1')
 assert(not selected and P.open and P.tool.notice:find('view only') and not P.order and quotes==0)""",
 'controller without history':"""P.nativeIsolation=false;InputUtil={IsGamepadUIEnabled=function() return true end}
 commodity=false;prices();P:NoteInput(false);click(P.toolButtons[1])
 assert(not selected and P.open and P.tool.notice and not P.order and quotes==0)""",
 'manual refresh':"plan();clock=clock+2;hit('PAD4');ready();hit('PAD1');assert(qty==4 and quotes==1)",
}
for name,case in cases.items():
 expected=1 if name in ('payment hold survives reload without changing stock','definite results remove saved hold','warning on closing with a purchase in flight','lost purchase result survives a new visit','next recipe material on pad','next recipe material by mouse','recheck next material before return','new click after cancelled Buy','plan','mouse','retry','paid receipt','mouse partial','direct confirmed once','fresh after handoff','fresh after quote') else 0
 script=g['g']['env']['prefix']+setup+case+f'\nassert(buys=={expected} and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed order",name)
  raise
print('PASS',len(cases),'order cases')
