"""Shopping List UI and guide transitions with simulated WoW frames, controller and inventory."""
from pathlib import Path
source=Path(__file__).with_name('test-market-order.py')
env={'__file__':str(source)}
exec(source.read_text().split('\ncases={')[0],env)
setup=env['setup']+"""
local function openList()
 PadChat_Toggle();spoke(-1,-1,'Recipes');P:ShoppingList(false)
 assert(P.tool.auction=='ahList' and not P.searchField.planRecipes)
end
local function planSix()
 market();spoke(-1,-1,'Recipes');hit('PADFORWARD')
 for i=1,5 do hit('PADDUP') end
 hit('PAD1')
 assert(P.tool.book and P.tool.book.right);P:ShoppingList(false);assert(P.tool.auction=='ahList' and P.tool.planCount==1)
end
local function help()
 PadChat_Toggle();hit('PAD4')
 assert(P.tool.auction=='ahGuide' and #P.tool.items==3)
end
"""
cases={
 'mouse only plan list and sources':"""
 market();spoke(-1,-1,'Recipes');P:NoteInput(false);P:RefreshInputHints()
 local p=P.recipePanel
 local function click(b)
  assert(b:IsShown())
  if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,'LeftButton') end
  b.scripts.OnClick(b,'LeftButton')
 end
 assert(p.shopping.text.text=='Shopping List' and p.filter.point[2]+p.filter.w<p.shopping.point[2])
 assert(p.shopping.point[2]+p.shopping.w<=740 and not p.prices:IsShown())
 click(p.quantity);assert(not p.shopping:IsShown() and p.tabs[2].text.text=='Save plan')
 for i=1,5 do click(p.tabs[4]) end
 click(p.tabs[2]);assert(P.tool.book.right)
 click(p.shopping);assert(P.tool.auction=='ahList' and P.tool.planCount==1 and P.tool.items[1].missing==4)
 local h=P.toolHeader
 assert(h.actions[1].text.text=='Recipes' and h.actions[3].text.text=='Used by')
 click(h.actions[3]);assert(P.tool.auction=='ahUses')
 click(h.actions[1]);assert(P.tool.auction=='ahList')
 local row=P.toolButtons[1]
 row.scripts.OnMouseDown(row,'RightButton');row.scripts.OnClick(row,'RightButton')
 assert(P.tool.auction=='ahUses');click(h.actions[1])
 click(h.shopping[2]);assert(P.searchField.planRecipes);click(P.toolButtons[1]);assert(P.tool.book.edit==6)
 click(p.tabs[3]);assert(P.searchField.planRecipes)
 click(h.actions[1]);assert(P.tool.book and p.shopping:IsShown())
 """,
 'controller list entry':"""
 market();spoke(-1,-1,'Recipes');hit('PADDUP');hit('PADDUP');hit('PADDLEFT')
 assert(P.topKey=='shopping');hit('PAD1')
 assert(P.tool.auction=='ahList' and not P.searchField.planRecipes)
 hit('PAD1');assert(P.tool.book)
 """,
 'recipe finder':"""market();P:SetText('p');P.model.row=1;P.model.col=2;P:Refresh()
 hit('PAD1');assert(P.tool.auction=='ahFind' and P.tool.items[1].spell)
 local id=P.tool.items[1].spell;hit('PADFORWARD');assert(not P.tool.book)
 hit('PAD1');assert(P.tool.book and P.searchField.recipeID==id and not P.tool.book.edit)
 hit('PAD2');assert(P.tool.auction=='ahFind');hit('PAD2');assert(not P.tool and P:GetText()=='p')
 P:SetText('[unknown]');P:FindRecipes()
 assert(not P.tool.items[1].spell);hit('PAD1');assert(not P.tool)""",
 'filter orders':"""planSix();P.ordered={[2]={qty=4,confirmed=true}};P:ShoppingList()
 assert(P.tool.submitted==1)
 hit('PADDUP');hit('PAD1')
 assert(P.searchField.buyOnly and not P.tool.items[1].item)
 hit('PADDUP');hit('PAD1');assert(P.tool.items[1].orderRecord)
 stock[2]=7;P:RefreshMaterialCounts();assert(P.tool.stocked==2 and not P.tool.items[1].item)""",
 'empty':"""openList();assert(P.preview.text:find('No crafts planned') and P.tool.items[1].label=='Add a recipe')
 hit('PAD1');assert(P.tool.book)""",
 'shortage':"""planSix();local h=P.marketSummary
 assert(h.value.text=='4' and h.detail.text:find('2 in bags') and h.detail.text:find('6 needed'))
 assert(P.toolButtons[1].available.text=='2 / 6' and tonumber(P.toolButtons[1].price.text)==4)
 hit('PAD3');assert(P.searchField.planRecipes and P.toolButtons[1].available.text=='Alchemy')
 assert(P.toolPage.text=='Crafts' and h.value.text=='6')
 hit('PAD3');assert(not P.searchField.planRecipes and h.value.text=='4')""",
 'mouse tabs':"""planSix();local tabs=P.toolHeader.shopping
 assert(tabs[1].text.text=='Missing Materials' and tabs[2].text.text=='Planned Crafts')
 assert(tabs[1].w<tabs[2].point[2] and tabs[2].point[2]+tabs[2].w<P.toolHeader.middle.point[2])
 local function click(b) b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton') end
 click(tabs[2]);assert(P.searchField.planRecipes)
 assert(P.marketSummary.source.text:find('Save 0'))
 click(tabs[1]);assert(not P.searchField.planRecipes)
 hit('PAD2');local wheel=P.tool;tabs[2].scripts.OnClick(tabs[2]);assert(P.tool==wheel and wheel.auctionWheel and not P.searchField.planRecipes)""",
 'controller tabs':"""planSix();hit('PADDUP');hit('PADDRIGHT');assert(P.topKey=='crafts')
 hit('PADFORWARD');assert(P.topKey=='crafts' and not P.searchField.planRecipes)
 hit('PAD1');assert(P.searchField.planRecipes and not P.topKey)
 hit('PADDUP');hit('PADDLEFT');hit('PAD1');assert(not P.searchField.planRecipes and not P.topKey)
 hit('PAD1');assert(#queries==1 and queries[1]=='Sungrass')""",
 'selection':"""stock[1]=0;planSix();hit('PADDDOWN');local id=P.tool.items[2].item;hit('PAD3');hit('PAD3')
 assert(P.tool.index==2 and P.tool.items[2].item==id)
 hit('PAD3');stock[2]=20;hit('PAD3');assert(P.tool.index==1 and P.tool.items[1].item~=id)""",
 'covered':"""planSix();stock[2]=6;event('BAG_UPDATE_DELAYED')
 assert(P.preview.text:find('all the materials') and not P.marketSummary:IsShown())
 hit('PAD3');assert(P.searchField.planRecipes and P.marketSummary.value.text=='6')""",
 'guarded press':"""planSix();edge('PAD1','Down');hit('PAD3');edge('PAD1','Up')
 assert(P.tool.auction=='ahList' and P.searchField.planRecipes)""",
 'guide back':"""help();hit('PADFORWARD');assert(P.tool.auction=='ahGuide')
 hit('PAD2');assert(P.tool.auctionWheel);hit('PAD2');assert(not P.open)""",
 'guide recipes':"""help();hit('PAD1');assert(P.tool.book)""",
 'guide crafts':"""help();hit('PADDDOWN');hit('PAD1');assert(P.tool.book and P.searchField.market)""",
 'guide materials':"""help();hit('PADDDOWN');hit('PADDDOWN');hit('PAD1');assert(P.tool.book and P.searchField.market)""",
 'no spill':"""openList();local tabs=P.toolHeader.shopping;hit('PADDLEFT')
 assert(P.tool.auction=='ahResults' and not tabs[1]:IsShown() and not tabs[2]:IsShown())
 tabs[2].scripts.OnClick(tabs[2]);assert(P.tool.auction=='ahResults')""",
 'close':"""help();edge('PAD1','Down');visit('CLOSED');edge('PAD1','Up');assert(not P.open)""",
}
for name,case in cases.items():
 expected=1 if name=='controller tabs' else 0
 script=env['g']['g']['env']['prefix']+setup+case+f'\nassert(#queries=={expected} and not selected and buys==0 and quotes==0 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(source),'exec'),{'__file__':str(source)})
 except Exception:
  print('Failed Shopping List',name)
  raise
print('PASS',len(cases),'Shopping List scenarios')

