"""Keyboard + list navigation in both auction modes. All data and controls are simulated."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
local function checkRow()
 local m=P.model
 local n=m.showMarket and 3 or 2
 assert(not m.showMarket or m.rows[1][3].action=='ahMarket' and m.rows[1][3].label==(m.market and 'WoW search' or 'Market'))
 assert(#m.rows[1]==n and m.rows[1][2].action=='findRecipes' and m.rows[1][1].action=='ahWheel' and P.keys[1][1].text.text=='Auction wheel')
 local x,w=m:KeyGeometry(1,1)
 local r=m:KeyGeometry(1,n)
 assert(w>=160 and x+w<m:KeyGeometry(1,2) and x+r==780)
 if n==3 then assert(m:KeyGeometry(1,2)+w<r) end
end
local function listAndBack()
 spoke(-1,-1,'Recipes');assert(P.tool.book)
 hit('PAD2');assert(P.model.col==1 and P.tool.auctionWheel and P.tool.index==4 and P:GetText()=='ore')
end
local function wheel()
 hit('PAD1');assert(P.tool.auctionWheel)
 hit('PADFORWARD');assert(P.tool.auctionWheel and P.open and #queries==0)
end
"""
cases={
 'switch both ways':"""market();P:SetText('Frost Oil');P:Refresh()
 for i=1,4 do
  checkRow()
  assert(P.channel.text==(P.searchField.market and 'Auction House  /  Market' or 'Auction House  /  WoW search'))
  hit('PADDRIGHT');hit('PADDRIGHT');hit('PAD1')
  assert(P.searchField.market==(i%2==0) and P:GetText()=='Frost Oil' and b.text=='ore' and #queries==0)
 end""",
 'regular':"P:Open(b,true);checkRow();listAndBack();assert(P.searchField.market)",
 'market':"market();checkRow();listAndBack();assert(P.searchField.market)",
 'completion':"""market();P:RememberAuctionSearch('Silver Ore');P:SetText('si');P:Refresh();checkRow()
 assert(P.model.rows[5][8].action=='ahComplete')
 P.model.row=5;P.model.col=8;hit('PAD1');assert(P:GetText()=='Silver Ore' and #P.model.rows[5]==7)
 checkRow()""",
 'regular results':"""arrived();openResults();hit('PADDDOWN');hit('PADDRIGHT')
 assert(P.tool.auction=='ahBags' and not P.searchField.market)
 hit('PADDLEFT');assert(P.tool.auction=='ahResults' and P.tool.index==2)""",
 'market results from WoW':"""arrived();P:Open(b,true);P:ToggleMarket();hit('PADRSHOULDER')
 assert(P.tool.returnToMarket);hit('PADDRIGHT');assert(P.searchField.market and P.tool.auction=='ahBags')
 hit('PADDLEFT');assert(P.tool.returnToMarket);hit('PAD2');assert(P.searchField.market and not P.tool)""",
 'plan round trip':"""plan();local job=P.searchField.job
 hit('PADDRIGHT');assert(P.tool.auction=='ahBags' and job.required==6)
 hit('PADDLEFT');assert(P.tool.auction=='ahResults' and P.tool.need==4 and P.searchField.job==job)""",
 'wheel bags':"market();wheel();spoke(-1,1,'Bags');assert(P.tool.auction=='ahBags')",
 'wheel recent':"market();wheel();spoke(1,-1,'Recent');assert(P.tool.auction=='ahRecent')",
 'wheel cancel':"""P:Open(b,true);P:SetText('silver');P:Refresh();wheel()
 hit('PAD2');assert(not P.tool and P:GetText()=='silver' and P.model.col==1)""",
 'mouse':"""P:Open(b,true);local btn=P.keys[1][1];btn.scripts.OnMouseDown(btn,'LeftButton')
 btn.scripts.OnClick(btn,'LeftButton');assert(P.tool.auctionWheel);spoke(-1,-1,'Recipes');assert(P.tool.book)""",
 'mouse stale draft':"""P:Open(b,true);local btn=P.keys[1][1];btn.scripts.OnMouseDown(btn,'LeftButton')
 P:SetText('iron');btn.scripts.OnClick(btn,'LeftButton');assert(not P.tool and P:GetText()=='iron')""",
 'lost selection':"PadChat_Toggle();edge('PAD1','Down');hit('PADDRIGHT');edge('PAD1','Up');assert(P.tool.auctionWheel and P.tool.index==2)",
 'no overlay':"""P:Open(b,true);function P:VoiceChannelNotice() error('unexpected overlay') end
 hit('PADFORWARD');assert(not P.open)""",
}
for name,case in cases.items():
 expected=1 if name=='plan round trip' else 0
 script=g['g']['g']['env']['prefix']+setup+case+f'\nassert(#queries=={expected} and not selected and buys==0 and quotes==0 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed navigation',name)
  raise
print('PASS',len(cases),'auction navigation cases')
