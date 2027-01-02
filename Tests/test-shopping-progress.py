"""Offline shopping progress, controller return paths and order safety."""
from pathlib import Path
src=Path(__file__).with_name('test-shopping-list.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
local function plan()
 planSix();hit('PAD1');herb()
end
local function hold() edge('PAD2','Down');clock=clock+.65;edge('PAD2','Up') end
"""
cases={
 'wallet':"""plan();hit('PAD2');assert(P.tool.budget:find('left') and #queries==1)""",
 'over budget':"""plan();money=100;hit('PAD2');assert(P.tool.budget:find('Short by') and #queries==1)""",
 'price movement':"""plan();clock=clock+2;hit('PAD4');rows[2].minPrice=151212;ready()
 assert(P.tool.items[1].change and P.tool.items[1].change:find('Up') and #queries==2)""",
 'position':"""plan();stock[1]=0;hit('PAD2');assert(P.tool.items[P.tool.index].item==2 and P.tool.index==2)
 assert(P.keyboardHint.text:find('Partial estimate',1,true) and P.keyboardHint.text:find('1/2 priced',1,true));clock=clock+61;P:PollMarket(.25);assert(not P.keyboardHint.text:find('1/2 priced',1,true))""",
 'removal':"""plan();stock[1]=0;stock[2]=6;hit('PAD2');assert(P.tool.review)
 hit('PAD1');assert(#queries==1 and P.tool.auction=='ahList')""",
 'estimate':"""plan();hit('PAD2');assert(P.keyboardHint.text:find('Estimate from '..expectedMoney(48,48,48),1,true) and #queries==1)""",
 'stock short':"""rows[2].totalQuantity=1;planSix();hit('PAD1');herb();hit('PAD2');assert(not P.keyboardHint.text:find('priced'))""",
 'breakdown':"""planSix();hit('PADFORWARD');assert(P.tool.auction=='ahUses' and P.tool.items[1].price=='6')
 hit('PADFORWARD');hit('PAD2');assert(P.tool.auction=='ahList' and #queries==0)""",
 'shared':"""planSix();hit('PAD2');spoke(-1,-1,'Recipes');hit('PADDDOWN');hit('PADFORWARD');hit('PAD1')
 P:ShoppingList(false);hit('PADFORWARD');assert(P.tool.auction=='ahUses' and #P.tool.items==2);hit('PAD1');assert(P.tool.items[1].missing==5 and #queries==0)""",
 'reported':"""choose();hit('PAD1');event('COMMODITY_PURCHASE_SUCCEEDED');hit('PAD2');P:ShoppingList(false)
 assert(P.tool.items[1].orderRecord.confirmed and P.keyboardHint.text:find('submitted'))
 local state=P.tool.prefs;local id,n=next(state.plan)
 assert(n==6 and P.tool.supply.due==4 and P.tool.supply.buy==0)
 hit('PAD1');assert(quotes==1 and #queries==1)
 stock[2]=6;P.ordered=nil;P:ShoppingList(false)
 assert(state.plan[id]==6 and P.tool.supply.buy==0 and P.tool.supply.due==0)
 assert(P.tool.items[1].label=='Add a recipe')
 P:ShoppingList(true);assert(P.tool.items[1].crafts==6)
 stock[2]=5;P:ShoppingList(false)
 assert(P.tool.supply.buy==1 and state.plan[id]==6)""",
 'pending':"""choose();hit('PAD1');hit('PAD2');assert(P.order.state=='pending');clock=P.order.deadline+1;P:PollOrder();hit('PAD2');P:ShoppingList(false)
 assert(P.tool.items[1].orderRecord and not P.tool.items[1].orderRecord.confirmed)
 hit('PAD1');assert(quotes==1 and #queries==1)""",
 'failed':"""choose();hit('PAD1');event('COMMODITY_PURCHASE_FAILED');hit('PAD2');hit('PAD2')
 assert(not P.tool.items[1].orderRecord)""",
 'quote warning':"""ask();event('COMMODITY_PRICE_UPDATED',121237,484948)
 assert(P.quotePanel.note.text:find(expectedMoney(0,1,0)..' above',1,true) and P.tool.index==1)""",
 'ambiguous':"""choose();hit('PAD1');api.StartCommoditiesPurchase(3,1);event('COMMODITY_PURCHASE_FAILED')
 assert(P.order.message:find('unknown') and P.ordered[2] and not P.ordered[2].confirmed)""",
 'pin limit':"""P:RememberAuctionSearch('Copper Ore');market();spoke(1,-1,'Recent')
 local pins=P:SearchPins();for i=1,24 do pins[i]='Test '..i end
 hit('PAD3');assert(#pins==24 and P.tool.notice:find('Unpin') and #queries==0)""",
 'pin':"""P:RememberAuctionSearch('Copper Ore');market();spoke(1,-1,'Recent');hit('PAD3')
 assert(P.tool.items[1].pinned and #P:SearchPins()==1);hit('PAD3');assert(#P:SearchPins()==0 and #queries==0)""",
 'per character':"""P:RememberAuctionSearch('Copper Ore');market();spoke(1,-1,'Recent');hit('PAD3')
 P:Close();guid='B';assert(#P:SearchPins()==0)""",
 'back':"""openList();hit('PAD2');assert(P.tool.auctionWheel);hit('PAD2');assert(not P.open)""",
 'hold':"""planSix();hit('PADFORWARD');hold();assert(P.tool.auctionWheel and #queries==0)""",
 'hold keyboard':"""market();hold();assert(P.tool.auctionWheel)""",
 'hold quote':"""choose();hold();assert(not P.order and not P.tool.auctionWheel and cancels==1)""",
 'hold edit':"""market();spoke(-1,-1,'Recipes');hit('PADFORWARD');hold();assert(P.tool.book and not P.tool.book.edit)""",
}
for name,case in cases.items():
 expected=int(name in ('reported','pending','failed','ambiguous'))
 script=g['env']['g']['g']['env']['prefix']+setup+case+f'\nassert(buys=={expected} and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed progress",name)
  raise
print('PASS',len(cases),'shopping progress scenarios')
