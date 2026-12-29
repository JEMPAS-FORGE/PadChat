"""Simulated auction return paths and input handoff. No real searches or purchases."""
from pathlib import Path
src=Path(__file__).with_name("test-shopping-list.py")
g={"__file__":str(src)}
exec(src.read_text().split("\ncases={")[0],g)
setup=g['setup']+"""
P.db.appearance=P.db.appearance or {};P.db.appearance.keyboardSize=1.15;P:RefitPanels()
local function two()
 stock[1]=0;planSix();hit('PADDDOWN');hit('PAD1');herb()
 assert(P.hint2.text:find('Next material') and P.hint2.text:find('Crystal Vial'))
end
local function refresh()
 clock=clock+1;hit('PAD4');ready()
end
local function anotherPlan()
 planSix();hit('PAD2');spoke(-1,-1,'Recipes');hit('PADDDOWN');hit('PADFORWARD');hit('PAD1')
 P:ShoppingList(false);hit('PAD3');hit('PADDDOWN');assert(P.tool.items[P.tool.index].recipeID)
end
"""
cases={
 'total estimate':"plan();assert(P.toolPage.text=='From each' and P.keyboardHint.text:find(expectedMoney(48,48,48)..' for 4',1,true))",
 'stock exceeds listing':"rows[2].totalQuantity=4;plan();stock[2]=0;hit('PAD1');assert(P.open and P.tool.notice and not selected)",
 'quote service lost':"plan();api.StartCommoditiesPurchase=nil;hit('PAD1');assert(P.open and not selected and P.tool.notice)",
 'step':"""two();hit('PADRSHOULDER');assert(P.tool.auction=='ahList' and P.tool.items[P.tool.index].item==1 and #queries==1)""",
 'already in bags':"""two();stock[1]=50;hit('PADRSHOULDER');assert(P.tool.auction=='ahList' and P.tool.notice and P.tool.items[P.tool.index].item==2)""",
 'held select':"""two();edge('PAD1','Down');hit('PADRSHOULDER');edge('PAD1','Up')
 assert(P.tool.auction=='ahList' and #queries==1)""",
 'back distinct':"""two();hit('PAD2');assert(P.tool.index==2 and P.tool.items[2].item==2)""",
 'only one material':"""plan();hit('PADRSHOULDER');assert(P.tool.auction=='ahResults' and not P.hint2.text:find('Next material'))""",
 'page normally':"""prices();hit('PADRSHOULDER');assert(P.tool.index==6)""",
 'order guard':"""two();hit('PAD1');assert(P.order);hit('PADRSHOULDER');assert(P.order and quotes==1)""",
 'wheel return':"""openList();hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==4);hit('PAD1');assert(P.tool.book)""",
 'recipe wheel':"""PadChat_Toggle();spoke(-1,-1,'Recipes');hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==4)""",
 'cancel edit':"""anotherPlan();local id=P.tool.items[2].recipeID;hit('PAD1');hit('PAD2')
 assert(P.tool.index==2 and P.tool.items[2].recipeID==id and P.searchField.planRecipes)""",
 'save edit':"""anotherPlan();local id=P.tool.items[2].recipeID;hit('PAD1');hit('PADDUP');hit('PAD1');hit('PAD3')
 assert(P.tool.index==2 and P.tool.items[2].recipeID==id and P.tool.items[2].crafts==2)""",
 'recent reordered':"""P:RememberAuctionSearch('Sungrass');P:RememberAuctionSearch('Copper Ore')
 market();spoke(1,-1,'Recent');hit('PADDDOWN');hit('PAD1');ready();hit('PAD2')
 assert(P.tool.auction=='ahRecent' and P.tool.index==1 and P.tool.items[1].label=='Sungrass')""",
 'bag reordered':"""local bags={link,'|Hitem:998|h[Zinc]|h'}
 C_Container.GetContainerItemLink=function(_,slot)return bags[slot] end
 market();spoke(-1,1,'Bags');hit('PADDDOWN');hit('PAD1');ready();bags[1]=nil;hit('PAD2')
 assert(P.tool.auction=='ahBags' and P.tool.index==1 and P.tool.items[1].label=='Zinc')""",
 'market refresh':"""prices();hit('PADDDOWN');rows[12].minPrice=1;refresh()
 assert(P.tool.index==1 and P.tool.items[1].minimum==1 and P.tool.items[1].label=='Item 12' and #queries==2)""",
 'native refresh':"""arrived();openResults();hit('PADDDOWN');rows[12].minPrice=1;hit('PAD4')
 assert(P.tool.index==1 and P.tool.items[1].label=='Item 12' and #queries==0)""",
 'vanished':"""prices();rows[13].totalQuantity=0;refresh();assert(P.tool.review);hit('PAD1');assert(not P.tool.review and P.open)""",
 'same name variant':"""arrived();openResults();rows[13].itemKey.itemSuffix=7;hit('PAD4');assert(P.tool.review)
 hit('PADFORWARD');assert(P.open and P.tool.review and b.text=='ore');hit('PAD1');assert(P.open and not P.tool.review)""",
 'mouse release':"""prices();local btn=P.toolButtons[1];btn.scripts.OnMouseDown(btn,'LeftButton')
 rows[13].minPrice=500000;refresh();btn.scripts.OnClick(btn,'LeftButton');assert(P.open and P.tool.auction=='ahResults')""",
 'hold and leave':"""two();edge('PADRSHOULDER','Down');visit('CLOSED');edge('PADRSHOULDER','Up');assert(not P.open and #queries==1)""",
}
for name,case in cases.items():
 script=g['env']['g']['g']['env']['prefix']+setup+case+f'\nassert(not selected and buys==0 and quotes=={int(name=="order guard")} and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed return',name)
  raise
print('PASS',len(cases),'auction return paths')
