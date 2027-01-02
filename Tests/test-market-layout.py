"""Controller and layout checks on real addon widgets, with a fake auction API."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
cases={
'home':"""
market()
P:SetText('');P:Refresh()
assert(P.preview.text:find('Auction wheel'))
hit('PAD1');P:ToolStick(1,0);assert(P.tool.items[P.tool.index].label=='Sales');hit('PAD2')
P:SetText('Peacebloom');hit('PADDRIGHT')
assert(P.preview.text=='Peacebloom' and #queries==0)
""",
 'recipe edges and availability':"""
market();spoke(-1,-1,'Recipes')
local t=P.tool
local p=P.recipePanel
local function split()
 assert(p.left.text:find('^Recipes') and p.right.text:find('^Ingredients'))
 assert(p.divider:IsShown() and p.divider.w==1 and p.divider.point[2]==386)
 assert(p.rows[1].point[2]+p.rows[1].w<p.divider.point[2] and p.parts[1].point[2]>p.divider.point[2])
 assert(p.divider.h-p.divider.point[3]==P.recipeStripHeight+34+48*t.book.lines)
end
split()
local r=t.book.items[t.book.row]
local old,min,incomplete=r.yieldMax,r.yieldMin,r.incomplete
r.incomplete=false;r.yieldMin=1;r.yieldMax=3
P:DrawTools()
assert(P.keyboardHint.text:find('number of items'),P.keyboardHint.text)
r.yieldMax,r.yieldMin,r.incomplete=old,min,incomplete
hit('PADDRIGHT');split();assert(t.book.right and P.hint.text:find('In bags'),P.hint.text)
local i=t.index
hit('PADDRIGHT');assert(P.tool==t and t.book.right and t.index==i and not P.topKey)
local row=t.items[i]
-- Pending order hints apply when that ingredient is still needed.
stock[row.item]=row.qty-1
P.ordered={[row.item]={qty=1}}
P:RefreshMaterialCounts();P:DrawTools()
assert(P.hint.text:find('Check order status') and not P.hint.text:find('View prices'),P.hint.text)
P.ordered[row.item].confirmed=true
P:RefreshMaterialCounts();P:DrawTools()
assert(P.hint.text:find('check mail'),P.hint.text)
stock[row.item]=row.qty
event('BAG_UPDATE_DELAYED')
assert(P.hint.text:find('In bags') and P.ordered[row.item].confirmed,P.hint.text)
hit('PAD2');assert(P.tool==t and not t.book.right and #queries==0 and buys==0)
""",
'craft controls': """
market();spoke(-1,-1,'Recipes')
local p=P.recipePanel
local function controls(set)
 local edge=0
 for _,button in ipairs(set) do
  assert(button:IsShown() and button.point[2]>=edge and button.point[3]==48 and button.h==28)
  edge=button.point[2]+button.w
 end
 assert(edge<=740)
end
hit('PADFORWARD')
controls({p.prev,p.tabs[1],p.tabs[4],p.forward,p.tabs[3],p.tabs[2]})
assert(p.left.text:find('^Recipes') and p.right.text:find('^Ingredients') and p.divider:IsShown())
assert(p.editCount.text=='1 craft' and p.editRecipe:IsShown())
hit('PADDRIGHT');assert(p.editCount.text=='2 crafts' and p.next.text=='All materials in bags')
hit('PADDLEFT');hit('PADDLEFT');assert(p.next.text=='Clear saved count?')
hit('PAD2');assert(not p.editCount:IsShown() and p.quantity:IsShown())
assert(not p.tabs[1]:IsShown() and p.category:IsShown() and p.category.action=='category')
""",
'list':"""
market();spoke(-1,-1,'Recipes');hit('PADFORWARD')
for i=1,5 do hit('PADDUP') end
hit('PAD1');P:ShoppingList(false)
local h=P.marketSummary
assert(h.name.text=='Sungrass' and h.value.text=='4' and h.caption.text=='Still needed')
assert(P.toolHeader.shopping[1].h==28 and P.toolHeader.quantityRule:IsShown() and P.toolHeader.priceRule:IsShown())
assert(P.toolHeader.middle.text=='Have / Need' and P.toolButtons[1].available.text=='2 / 6')
hit('PAD3');assert(P.toolHeader.middle.text=='Profession' and h.caption.text=='Planned crafts')
hit('PAD2');assert(P.tool.auctionWheel and not h:IsShown() and not P.toolHeader.shopping[1]:IsShown() and not P.toolHeader.quantityRule:IsShown())
""",
 'backpack coins':"""
prices()
local item=P.tool.items[1]
for _,sample in ipairs({{208,0,2,8},{89,0,0,89},{10005,1,0,5},{300,0,3,0},{10100,1,1,0},{587901,58,79,1},{0,0,0,0},{10000,1,0,0},{101,0,1,1},{50109,5,1,9}}) do
 item.minimum=sample[1];P:DrawTools()
 local expected=expectedMoney(sample[2],sample[3],sample[4])
 assert(P.toolButtons[1].price.text==expected and P.marketSummary.value.text==expected)
 assert(item.minimum==sample[1] and P.toolButtons[1].available.text==tostring(item.quantity))
end
local function plain(n)
 return (P.Coins(n):gsub('|T.-UI%-(%a+)Icon:.-|t','%1'))
end
assert(plain(208)=='2Silver 8Copper' and plain(89)=='89Copper' and plain(0)=='0Copper')
assert(plain(10005)=='1Gold 5Copper' and plain(300)=='3Silver' and plain(10000)=='1Gold')
assert(plain(10100)=='1Gold 1Silver' and plain(10203)=='1Gold 2Silver 3Copper')
item.minimum=nil;P:DrawTools()
assert(P.toolButtons[1].price.text=='Unavailable' and P.marketSummary.value.text=='Unavailable')
""",
'large listing and reused row':"""
prices()
local line=P.toolButtons[1].price
function line:SetFont(face,size)self.size=size end
function line:GetStringWidth()
 local icons=0
 local text=self.text:gsub('|T.-:(%d+):0:0|t',function(w)icons=icons+tonumber(w);return '' end)
 return #text*(self.size or 16)*.58+icons
end
local item=P.tool.items[1]
item.minimum=999999999999999;P:DrawTools()
assert(line.text==expectedMoney(99999999999,99,99,12) and line:GetStringWidth()<=line.w,line.text)
item.minimum=208;P:DrawTools()
assert(line.size==16 and line.text==expectedMoney(0,2,8))
""",
'result columns':"""
prices();local h=P.marketSummary
assert(h.name.text=='Item 13' and h.caption.text=='Lowest price')
local row=P.toolButtons[1]
assert(row.quantityRule.point[2]==P.toolHeader.quantityRule.point[2] and row.priceRule.point[2]==P.toolHeader.priceRule.point[2])
assert(row.quantityRule.point[2]<row.available.point[2] and row.priceRule.point[2]>row.available.point[2]+row.available.w)
assert(P.toolHeader.middle.text=='Listed' and P.toolPage.text:find('From'))
assert(h.name.point[2]+h.name.w<h.separator.point[2] and h.value.point[2]+h.value.w<=h.w)
assert(h.itemArt.w==62 and h.itemArt.icon.w==58)
hit('PADDDOWN');assert(h.name.text==P.tool.items[2].label)
hit('PAD2');assert(not h:IsShown())
""",
'long names':"""
prices()
local f=getmetatable(P.frame)
function f:GetStringWidth()return #(self.text or '')*12 end
local row=P.tool.items[1]
row.label=string.rep('W',100)
P:DrawTools()
for _,line in ipairs({P.marketSummary.name,P.toolButtons[1].text}) do
 assert(line.text:sub(-3)=='...' and line:GetStringWidth()<=line.w)
end
assert(#row.label==100)
""",
'quote':"""
quote()
local q=P.quotePanel
assert(q:IsShown() and not P.toolHeader:IsShown() and q.seconds==10 and q.total.text==expectedMoney(48,48,48,22))
assert(P.marketSummary.value.text=='4' and P.marketSummary.caption.text=='To buy')
local back,buy=P.toolButtons[1],P.toolButtons[2]
assert(-q.point[3]+q.h < -back.point[5]-back.h/2)
assert(-back.point[5]+back.h/2 < -buy.point[5]-buy.h/2 and -buy.point[5]+buy.h/2<450)
assert(P.tool.index==1 and buy.text.text=='Buy 4 for '..expectedMoney(48,48,48))
hit('PADDDOWN');left=2;P:PollOrder()
assert(P.tool.index==2 and q.seconds==2 and P.hint.text:find('Confirm purchase'))
left=0;P:PollOrder()
assert(q.total.text=='' and q.timer.text=='' and q.message.text:find('expired') and not buy:IsShown())
hit('PAD2');assert(not q:IsShown() and P.tool.book.right and P.recipePanel:IsShown())
P:Close();assert(not P.marketSummary:IsShown())
""",
'price unavailable':"""
ask()
assert(P.quotePanel.title.text=='Price check' and not P.toolButtons[2]:IsShown())
event('COMMODITY_PRICE_UNAVAILABLE')
assert(P.quotePanel.message.text:find('unavailable') and not P.toolButtons[2]:IsShown())
""",
}
for name,case in cases.items():
 script=g['g']['g']['env']['prefix']+g['setup']+case+'\nassert(buys==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed layout',name)
  raise
print('PASS',len(cases),'Market layout checks')
