"""Controller-only receipt shortcut, fake orders and no actual purchases."""
from pathlib import Path
src=Path(__file__).with_name("test-market-return.py")
env={"__file__":str(src)}
exec(src.read_text().split("\ncases={")[0],env)
setup=env["setup"]+"""
local function pending()
 two();hit('PAD1');assert(P.order.state=='pricing')
 hit('PADRSHOULDER');assert(P.order.state=='pricing')
 event('COMMODITY_PRICE_UPDATED',121212,484848)
 hit('PADRSHOULDER');assert(P.order.state=='ready' and P.tool.index==1)
 approve();assert(P.order.state=='pending')
 hit('PADRSHOULDER');assert(P.order.state=='pending')
end
local function done()
 pending();event('COMMODITY_PURCHASE_SUCCEEDED')
 assert(P.order.state=='done' and P.hint.text:find('Crystal Vial'),P.hint.text)
end
"""
cases={
 'next':"""done();hit('PADRSHOULDER');assert(not P.order and P.tool.auction=='ahList' and P.tool.items[P.tool.index].item==1)""",
 'pending button':"""pending();edge('PADRSHOULDER','Down');event('COMMODITY_PURCHASE_SUCCEEDED')
 edge('PADRSHOULDER','Up');assert(P.order.state=='done')""",
 'failed':"""pending();event('COMMODITY_PURCHASE_FAILED');hit('PADRSHOULDER');assert(P.order.state=='stop')""",
 'stale':"""done();stock[1]=50;hit('PADRSHOULDER');assert(P.tool.review and not P.order)""",
 'last':"""choose();hit('PAD1');event('COMMODITY_PURCHASE_SUCCEEDED')
 assert(P.hint2.text:find('Back to ingredients'));hit('PAD2')
 assert(P.tool.book and P.tool.items[P.tool.index].ordered.confirmed)
 local row=P.recipePanel.parts[P.tool.index]
 local color
 function row.status:SetTextColor(r,g,b)color={r,g,b} end
 P:DrawTools();assert(color[2]==1 and color[1]<.6 and row.status.text=='Ordered 4 - in transit')
 local previous=P.db.appearance
 P.db.appearance={theme='Contrast'};P:DrawTools()
 assert(color[2]<.3 and color[2]>color[1] and row.status.text=='Ordered 4 - in transit')
 for _,theme in ipairs(P.themeChoices) do
  P.db.appearance={theme=theme};P:DrawTools()
  if theme=='Dark' or theme=='Contrast' then assert(color[2]<.3 and color[1]<.1,theme)
  else assert(color[2]==1 and color[1]<.6,theme) end
 end
 P.db.appearance=previous
 hit('PAD2');assert(color[2]==1 and color[1]<.6)""",
 'held select':"""done();edge('PAD1','Down');hit('PADRSHOULDER');edge('PAD1','Up');assert(P.tool.auction=='ahList')""",
 'exit':"""done();edge('PADRSHOULDER','Down');visit('CLOSED');edge('PADRSHOULDER','Up');assert(not P.open)""",
}
for name,case in cases.items():
 script=env['g']['env']['g']['g']['env']['prefix']+setup+case+'\nassert(not selected and buys==1 and quotes==1 and #queries==1 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed receipt',name)
  raise
print('PASS',len(cases),'receipt shortcuts with no extra quote, query or purchase')
