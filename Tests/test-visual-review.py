"""Verify UI copy and selection using native Lua fixtures."""
from pathlib import Path
def check(file,first,after):
 src=Path(__file__).with_name(file)
 code=src.read_text(encoding='utf-8-sig')
 assert code.count(first)==1
 exec(compile(code.replace(first,first+'\n'+after),str(src),'exec'),{'__file__':str(src)})
check('test-recipe-book.py',"assert(t.book and #t.book.groups==1 and #t.book.groups[1].items==7)","""
local panel=P.recipePanel
assert(panel.divider:IsShown() and panel.divider.point[2]==362 and panel.divider.h-panel.divider.point[3]==34+48*t.book.lines)
assert(panel.left.text:find('^Recipes') and panel.right.text:find('^Ingredients'))
assert(panel.next.text=='1 of 2 stocked' and panel.parts[1].status.text=='Missing 1')
assert(panel.parts[2].status.text=='In bags' and panel.amount.text=='Have / Need')
assert(not P.hint2.text:find('Switch to') and P.hint2.text:find('Page'))
stock[2]=2;event('BAG_UPDATE_DELAYED');assert(panel.next.text=='All materials in bags')
stock[2]=nil;event('BAG_UPDATE_DELAYED');assert(panel.next.text=='Check quantities')
stock[2]=0;event('BAG_UPDATE_DELAYED')
""")
check('test-browse-panel.py',"hit('PADRSHOULDER');assert(P.tool.auction=='ahResults')","""
assert(P.marketSummary:IsShown() and P.marketSummary.name.text=='Item 13' and P.marketSummary.caption.text=='Lowest listed price' and P.marketSummary.itemArt:IsShown())
assert(P.toolButtons[1].available.text=='13 listed' and P.toolButtons[1].price.text==expectedMoney(1,1,1))
hit('PADDRIGHT');assert(P.tool.auction=='ahBags' and not P.toolButtons[1].available:IsShown())
assert(not P.toolButtons[1].quantityRule:IsShown())
assert(not P.toolPage.text:find('Page') and not P.marketSummary:IsShown() and not P.preview.text:find('Item 13'))
hit('PADDLEFT');assert(P.toolButtons[1].available:IsShown())
""")
print('PASS missing, stocked and uncertain states, results banner, price and list cleanup')
