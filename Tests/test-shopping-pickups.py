"""Use the actual shopping list and bank code with the simulated WoW inventory."""
from pathlib import Path

src=Path(__file__).with_name('test-bank-market.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
local function click(b)
 assert(b:IsShown())
 if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,'LeftButton') end
 b.scripts.OnClick(b,'LeftButton')
end
local function show(bankQty,mailQty)
 bankItems[2]=bankQty
 bank();exit()
 if mailQty then
  add('buyer',2,mailQty,123)
  function GetInboxItem(i,slot) if slot==1 then return 'Sungrass',2,10,mailQty end end
  event('MAIL_SHOW');event('MAIL_INBOX_UPDATE')
 end
 six()
 assert(P.recipePanel.quantity:IsShown() and P.recipePanel.quantity.text.text=='Plan purchase' and P.recipePanel.quantity.count:IsShown() and P.recipePanel.quantity.count.text:find('6'))
 P:ShoppingList(false)
end
local function picks()
 hit('PADDUP');hit('PADDRIGHT');hit('PADDRIGHT');assert(P.topKey=='pickups')
 hit('PAD1');assert(P.tool.pickups and P.tool.auction=='ahList')
end
"""
cases={
 'progress allocates every supply once':"""show(2,1)
 local s=P.tool.supply
 assert(s.bags+s.bank+s.bought+s.buy+s.check==s.total)
 assert(s.bank==2 and s.bought==1 and s.buy==1 and s.check==0)
 assert(P.toolHeader.supplyMeter:IsShown() and P.keyboardHint.text:find('Mail 1') and P.keyboardHint.text:find('To buy 1'))
 assert(P.db.marketTipsSeen.shopping)
 P.ordered={[2]={confirmed=true,qty=1}}
 P:ShoppingList(false);s=P.tool.supply
 assert(s.bought==1 and s.buy==1)
 P.ordered[2].confirmed=false;P:ShoppingList(false);s=P.tool.supply
 assert(s.bought==1 and s.buy==0 and s.check==1)
 P.ordered=nil;epoch=epoch+86401;P:ShoppingList(false);s=P.tool.supply
 assert(s.bank==0 and s.check==4 and s.buy==0 and s.bought==0)""",
 'controller and sources':"""show(10,1)
 assert(not P.tool.items[1].item and P.preview.text:find('Pickups'))
 picks()
 local t=P.tool
 assert(#t.items==1 and t.items[1].fromBank==3 and t.items[1].fromMail==1)
 assert(P.toolButtons[1].available.text=='3' and P.toolButtons[1].price.text=='1')
 assert(P.marketSummary.value.text=='4' and P.marketSummary.source.text:find('Bank 3'))
 assert(P.toolHeader.middle.text=='Bank' and P.toolPage.text=='Mail / due')
 hit('PAD1');assert(P.tool.auction=='ahUses')
 hit('PAD2');assert(P.tool.pickups and P.tool.items[1].item==2)
 hit('PAD2');assert(P.tool.auction=='ahList' and not P.tool.pickups and not P.tool.items[1].item)""",
 'mouse and mixed supply':"""show(2,1)
 local h=P.toolHeader
 assert(P.tool.items[1].missing==1 and P.toolButtons[1].supplyFill.w==110)
 assert(P.marketSummary.source.text:find('Bank 2') and P.marketSummary.source.text:find('Mail 1'))
 local last=0
 for _,i in ipairs({1,2,4,3}) do
  local btn=h.shopping[i];assert(btn:IsShown() and btn.point[2]>=last)
  last=btn.point[2]+btn.w
 end
 assert(last<h.middle.point[2])
 click(h.shopping[4])
 assert(P.tool.pickups and not P:PadHints() and P.hint2.text:find('Click a material'))
 assert(not P.toolButtons[1].supplyFill:IsShown() and P.marketSummary.detail.text:find('Short 1'))
 click(P.toolButtons[1]);assert(P.tool.auction=='ahUses' and not P.marketSummary.source:IsShown())
 click(h.actions[1]);assert(P.tool.pickups)
 click(h.shopping[2]);assert(P.searchField.planRecipes and not P.tool.pickups and h.shopping[4]:IsShown())
 click(h.shopping[1]);assert(P.tool.items[1].missing==1 and not P.tool.pickups)""",
 'visible and outstanding deliveries are separate':"""show(1,1)
 local state=P.db.materialPrefs.A
 state.waitingMail={[2]={qty=2,at=epoch}}
 P:ShoppingList(false)
 assert(P.tool.supply.buy==0 and P.tool.supply.bought==3 and P.tool.supply.bank==1)
 picks()
 local h=P.marketSummary
 assert(h.source.text:find('Mail 1') and h.source.text:find('Due 2') and h.source.text:find('Bank 1'),h.source.text)
 assert(h.caption.text=='Ready now' and h.value.text=='2')
 assert(P.toolButtons[1].price.text=='1   Due 2')
 assert(P.tool.supply.mail==1 and P.tool.supply.due==2)
 assert(P.keyboardHint.text:find('Mail 1') and P.keyboardHint.text:find('Due 2'))
 local label,due=P:MailBreakdown(9,6,2);assert(label=='Mail 2' and due==0)
 label,due=P:MailBreakdown(9,6,5);assert(label=='Mail 3   Due 2' and due==2)""",
 'all in transit':"""bankItems[2]=nil;buy(2,4,236);six()
 local summary=P.recipePanel.batch
 assert(summary.action.text=='Waiting for delivery' and summary.detail.text=='Due 4',summary.action.text)
 P:ShoppingList(false)
 assert(P.tool.hasPickups and P.tool.due==1 and P.tool.mail==0)
 assert(P.preview.text:find('Waiting for delivery') and P.preview.text:find('Pickups'),P.preview.text)
 picks()
 assert(P.toolButtons[1].price.text=='Due 4')
 assert(P.marketSummary.caption.text=='In transit' and P.marketSummary.value.text=='4')""",
 'stale bank':"""show(10);epoch=epoch+86401;P:ShoppingList()
 assert(P.tool.items[1].checkBank==10 and not P.tool.hasPickups and not P.toolHeader.shopping[4]:IsShown())
 assert(P.marketSummary.value.text=='?' and P.marketSummary.source.text:find('Recheck bank'))""",
 'stock changes during pickup':"""show(10);picks()
 local row=P.toolButtons[1]
 row.scripts.OnMouseDown(row,'LeftButton')
 stock[2]=6;event('BAG_UPDATE_DELAYED')
 row.scripts.OnClick(row,'LeftButton')
 assert(P.tool.pickups and P.preview.text:find('No more pickups') and not P.marketSummary:IsShown())
 hit('PAD2');assert(not P.tool.pickups and not P.toolHeader.shopping[4]:IsShown())""",
 'mail capped at remaining need':"""show(5,12);picks()
 local r=P.tool.items[1]
 assert(r.fromMail==4 and r.fromBank==0 and P.toolButtons[1].available.text=='-')
 hit('PADFORWARD');assert(P.tool.auction=='ahUses')
 hit('PAD2');hit('PAD3');assert(P.searchField.planRecipes and P.tool.items[1].crafts==6)""",
 'stale tab click':"""show(2)
 local btn=P.toolHeader.shopping[4]
 btn.scripts.OnMouseDown(btn,'LeftButton')
 P:ShoppingList()
 btn.scripts.OnClick(btn,'LeftButton')
 assert(not P.tool.pickups and P.tool.items[1].missing==2)""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(not selected and buys==0 and quotes==0 and #queries==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed shopping pickups',name)
  raise
print('PASS',len(cases),'read-only pickup scenarios with no queries, quotes or purchases')
