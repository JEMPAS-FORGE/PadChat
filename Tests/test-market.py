"""PadChat Market with simulated browse events and pinned Forever details."""
from pathlib import Path
src=Path(__file__).with_name('test-result-jump.py')
g={'__file__':str(src)}
exec(src.read_text().split('for key,body in {')[0],g)
recipes=src.with_name('test-recipe-book.py').read_text().split("local guid=")[1].split("local o=P.openBindingOwner")[0]
setup=g['init']+g['setup'].split('arrived();openResults()')[0]+"local guid="+recipes+"""
Enum=Enum or {};Enum.AuctionHouseSortOrder={Price=7}
local queries={}
local function query(q)
 assert(q.filters and q.itemClassFilters and q.sorts[1].sortOrder==7)
 table.insert(queries,q.searchString)
end
C_AuctionHouse.SendBrowseQuery=query
C_AuctionHouse.PlaceBid=forbidden;C_AuctionHouse.ConfirmCommoditiesPurchase=forbidden
local function spoke(x,y,label)
 if not P.tool then hit('PAD1') end
 assert(P.tool.auctionWheel)
 P:ToolStick(0,0);P:ToolStick(x,y)
 assert(P.tool.items[P.tool.index].label==label)
 hit('PAD1')
end
local function openResults()
 PadChat_Toggle();assert(P.tool.auctionWheel)
 hit('PADRSHOULDER')
 assert(P.browseKeys and P.tool.auction=='ahResults' and P.tool.index==1)
end
local function market()
 PadChat_Toggle();assert(P.open and P.tool.auctionWheel)
 spoke(0,1,'Market')
 assert(P.searchField.market and P.model.rows[1][1].label=='Auction wheel' and P.model.rows[5][5].label=='Search')
end
local function start()
 market();P:SetText('Item');hit('PADFORWARD')
 assert(#queries==1 and queries[1]=='Item' and P.tool.empty and P.searchField.job.waiting)
end
local function ready() arrived();P:PollMarket(.01) end
local function prices() start();ready();assert(P.tool.viewListing and P.tool.items[1].label=='Item 13') end
local function herb()
 C_AuctionHouse.GetItemKeyInfo=function(k) return {itemName='Sungrass',isCommodity=true} end
 assert(#queries==1 and queries[1]=='Sungrass');ready()
 assert(#P.tool.items==1 and P.tool.items[1].order==2 and P.tool.job.ingredient and not P.tool.viewListing)
end
"""
cases={
 'idle market skips recipe scans':"""market()
 local ranks,prices=P.PollRecipeRank,P.PollRecipePrices
 function P:PollRecipeRank()error('idle ranking poll') end
 function P:PollRecipePrices()error('idle recipe poll') end
 for i=1,600 do P:PollMarket(.016) end
 P.PollRecipeRank,P.PollRecipePrices=ranks,prices
 assert(#queries==0)""",
 'recent art':"""function C_AuctionHouse.GetItemKeyInfo(k)return {itemName='Briarthorn',iconFileID=123,quality=2} end
 market();P:SetText('Briarthorn');hit('PADFORWARD');rows={rows[1]};a.BrowseResultsFrame.browseResults=rows
 C_AuctionHouse.GetBrowseResults=function() return rows end
 ready();assert(not P.tool.empty)
 hit('PAD2');P.model.row=1;P.model.col=1;spoke(1,-1,'Recent')
 assert(P.tool.items[1].label=='Briarthorn' and P.tool.items[1].result.icon==123)
 assert(P.marketSummary.name.text=='Briarthorn' and P.marketSummary.value.text~='Search to check')
 assert(P.toolButtons[1].itemArt:IsShown() and #queries==1)""",
 'no empty wheel':"""PadChat_Toggle();assert(#P.tool.items==5);for _,row in ipairs(P.tool.items) do assert(row.label~="WoW search") end;hit('PADRSHOULDER')
 assert(P.tool.auctionWheel and not P.tool.empty)""",
 'names load late':"start();local read=C_AuctionHouse.GetItemKeyInfo;C_AuctionHouse.GetItemKeyInfo=function()end;ready();assert(P.tool.empty);C_AuctionHouse.GetItemKeyInfo=read;event('ITEM_KEY_ITEM_INFO_RECEIVED');P:PollMarket(.22);assert(P.tool.viewListing and #queries==1)",
 'failed event':"start();event('AUCTION_HOUSE_BROWSE_FAILURE');P:PollMarket(.2);assert(P.tool.empty and P.tool.items[1].label:find('failed') and #queries==1)",
 'do not pair old query':"prices();P:Close();PadChat_Toggle();assert(P.tool.auctionWheel and not P.tool.job);P:Close();a.activeSearches[1]={1,'ore'};arrived();openResults();assert(P.tool.viewListing)",
 'manual return':"market();P:SetText('Frost Oil');P:Refresh();hit('PADDRIGHT');hit('PADDRIGHT');assert(P.model.rows[1][P.model.col].label=='WoW search');hit('PAD1');assert(P:GetText()=='Frost Oil' and b.text=='ore' and not P.searchField.market and P.model.rows[5][5].label=='Apply' and #queries==0)",
 'keyboard search key':"market();P:SetText('Item 10');P.model.row=5;P.model.col=5;hit('PAD1');ready();assert(#queries==1 and #P.tool.items==1);hit('PAD1');assert(not selected and P.tool.notice and P.open)",
 'recent':"prices();hit('PAD2');clock=clock+1;P.model.row=1;P.model.col=1;spoke(1,-1,'Recent');hit('PAD1');assert(#queries==2 and queries[2]=='Item')",
 'bag':"market();hit('PADLSHOULDER');assert(P.tool.auction=='ahBags');hit('PAD1');assert(#queries==1 and queries[1]=='Copper Ore')",
 'focus':"market();focus=native('another');hit('PADFORWARD');assert(#queries==0 and not selected)",
 'confirm gesture':"prices();hit('PADFORWARD');assert(not selected and #queries==1 and P.open)",
 'no results':"start();rows={};ready();assert(P.tool.empty and P.tool.items[1].label:find('No matching'))",
 'browse and prices':"P.nativeIsolation=false;prices();hit('PAD1');assert(not selected and P.open and P.tool.notice and not P.order);P:Close();assert(P:GetText()=='old draft')",
 'item':"commodity=false;prices();hit('PADDDOWN');hit('PAD1');assert(not selected and P.tool.notice and P.open)",
 'recipe':"market();spoke(-1,-1,'Recipes');assert(P.tool.book);hit('PAD1');hit('PAD1');herb();hit('PAD2');assert(P.tool.book and P.tool.book.right)",
 'shop from recipe with unavailable quote API':"market();spoke(-1,-1,'Recipes');hit('PADFORWARD');hit('PAD1');assert(P.tool.book and P.tool.book.right);hit('PAD1');herb();hit('PAD1');assert(P.open and not selected and not P.order and P.tool.notice)",
 'wrong row':"start();C_AuctionHouse.GetItemKeyInfo=function()return {itemName='Elsewhere'} end;ready();assert(P.tool.empty);hit('PAD1');assert(not selected)",
 'no auto search':"market();P:SetText('Sungrass');P:ApplySearchField();assert(#queries==0 and P.open);hit('PAD2');assert(P.tool.auctionWheel and P:GetText()=='Sungrass');hit('PAD2');assert(P:GetText()=='old draft')",
 'left from results':"arrived();openResults();hit('PADDLEFT');assert(P.searchField.market and not P.tool and #queries==0)",
 'back before response':"start();hit('PAD2');ready();assert(P.open and not P.tool);hit('PADRSHOULDER');assert(P.tool.viewListing)",
 'stale price':"prices();rows[13].minPrice=4;hit('PAD1');assert(P.open and not selected)",
 'release after arrival':"start();edge('PAD1','Down');ready();edge('PAD1','Up');assert(not selected and P.open)",
 'close':"start();visit('CLOSED');ready();assert(not P.open and not selected)",
 'protected':"prices();a.IsProtected=function()return true end;hit('PAD1');assert(not selected)",
 'timeout':"start();clock=clock+10;P:PollMarket(.2);assert(P.tool.empty and not P.searchField.job.waiting and #queries==1);hit('PAD4');assert(#queries==2)",
 'throttled':"market();C_AuctionHouse.IsThrottledMessageSystemReady=function()return false end;hit('PADFORWARD');assert(#queries==0 and not P.tool)",
 'blank':"market();P:SetText(' ');hit('PADFORWARD');assert(#queries==0 and not P.tool)",
 'busy':"start();hit('PAD4');hit('PADFORWARD');assert(#queries==1 and not selected)",
 'changed tab':"prices();a.displayMode={};hit('PAD1');assert(not selected)",
 'query error':"market();C_AuctionHouse.SendBrowseQuery=function()error('unavailable')end;hit('PADFORWARD');assert(P.open and not P.tool and not P.searchField.job)",
 'wheel without an extra AH tab':"""local anchor={IsShown=function()return true end,GetRight=function()error('Do not measure tabs')end}
 a.Tabs={anchor}; OneForAllAHTab=anchor; WaylaidHelperAHTab=anchor
 P:PollMarket(.25);assert(not P.marketTab and not P.UpdateMarketTab and #a.Tabs==1 and not P.open)
 market();assert(P.searchField and P.searchField.market and not P.marketTab)
 hit('PAD2');assert(P.tool.auctionWheel);hit('PAD2');P:PollMarket(.25);assert(not P.open and not P.marketTab and a.Tabs[1]==anchor)
 visit('CLOSED');assert(not P.marketTab)""",
}
for name,case in cases.items():
 script=g['env']['prefix']+setup+case+'\nassert(b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed Market",name)
  raise
print('PASS',len(cases),'Market cases')
