"""Reopen and restart pricing tests using the actual addon and simulated AH."""
from pathlib import Path
file=Path(__file__).with_name('test-recipe-profit.py')
source=file.read_text(encoding='utf-8')
env={'__file__':str(file)}
exec(source.split('\ncases={')[0],env)
setup=env['setup']+"""
local epoch,character=1800000000,'A'
function time()return epoch+math.floor(clock) end
function UnitGUID(unit) if unit=='player' then return character end end
local function reopen(zone)
 P:Close();visit('CLOSED');P.recipeVisit=nil;P.recipeSnapshot=nil
 function GetRealZoneText()return zone or 'Orgrimmar' end
 visit('SHOW')
 local t,s=openRecipes()
 return t,s
end
"""
cases={
 'one press after automatic all':"""local t=manual(false,true)
 clock=clock+1;P:PollMarket(.1);respond()
 assert(P.recipePanel.prices.text.text=='Refresh all')
 hit('PAD4');assert(P.priceScan and #P.priceScan.ids==9);respond(18)""",
 'incomplete reply keeps last good quote':"""local t=manual();respond()
 clock=clock+1000;P:PollMarket(.1);hit('PAD4')
 function api.HasFullCommoditySearchResults(id)return id~=1 end
 respond(18);local m=P:RecipeMargin(t,t.book.items[1])
 assert(m and m.age>=1000 and m.net==900)
 assert(P.recipePanel.prices.text.text=='Resume')""",
 'cached category is quiet':"""local t=manual();respond();local u=reopen()
 P:BookAction(u,'pin');P:BookAction(u,'tab2');clock=clock+10000;P:PollMarket(.1)
 assert(scans==9 and not P.priceScan and P.searchField.rank.priced==7)""",
 'after restart and refresh':"""local t=manual();respond()
 local first=P:RecipeMargin(t,t.book.items[1]);assert(first.net==900)
 epoch=epoch+172800;clock=5
 local u,s=reopen()
 assert(s.complete and s.priced==7 and #s.best==7 and not P.rankScan)
 assert(P:RecipeMargin(u,u.book.items[1]).age>=172700)
 assert(P.recipePanel.prices.text.text=='Refresh all')
 assert(P.recipePanel.priced:GetText():find('d ago'),P.recipePanel.priced:GetText())
 clock=clock+1000;P:PollMarket(.1);assert(scans==9 and not P.priceScan)
 local prev=api.GetCommoditySearchResultInfo
 function api.GetCommoditySearchResultInfo(id)
  local v=prev(id);if id>2 then v.unitPrice=2000 end;return v
 end
 hit('PAD4');assert(P.priceScan and #P.priceScan.ids==9)
 assert(P:RecipeMargin(u,u.book.items[1]).net==900);respond(18)
 local updated=reopen();assert(P:RecipeMargin(updated,updated.book.items[1]).net==1850)""",
 'market and character isolation':"""local t=manual();respond()
 local u,s=reopen('Tanaris');assert(not s.complete and not P:RecipeMargin(u,u.book.items[1]))
 character='B';u,s=reopen();assert(not s.complete)
 character='A';u,s=reopen();assert(s.complete and s.priced==7)""",
 'partial persists without a full scan':"""local t=manual()
 for i=1,5 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 local n=scans;local u,s=reopen();assert(s.complete and s.priced==3)
 clock=clock+10;P:PollMarket(.1);assert(scans==n and not P.priceScan)
 assert(P:RecipeMargin(u,u.book.items[1]).net==900)""",
 'empty supersedes quote':"""local t=manual();respond()
 function api.GetNumCommoditySearchResults(id) return id==1 and 0 or 1 end
 hit('PAD4');respond(18);local u,s=reopen()
 local m,why=P:RecipeMargin(u,u.book.items[1]);assert(not m and why=='No listings',why)
 clock=clock+3600;P:PollMarket(.1);assert(not P.priceScan and scans==18)""",
 'corrupt and future samples':"""local t=manual();respond()
 local q=P.db.materialPrefs.A.recipeQuotes['local'].Alchemy
 q[1]={at=time()+1000,20,1};q[2]={at=time(),1,-5};q[111459]='broken'
 local u,s=reopen();assert(s.complete and not s.data[1] and not s.data[2] and not s.data[111459])""",
 'tier depth':"""local t=manual()
 function api.GetNumCommoditySearchResults(id) return id==1 and 3 or 1 end
 function api.GetCommoditySearchResultInfo(id,i)
  return {itemID=id,unitPrice=id==1 and (i==3 and 50 or 10) or id==2 and 30 or 1000,auctionID=i,quantity=id==1 and 1 or 10}
 end
 respond();local u,s=reopen();assert(#s.data[1].rows==2 and s.data[1].rows[1].q==2 and s.data[1].rows[2].price==50)
 assert(P:RecipeMargin(u,u.book.items[1]).net==900)""",
 'timeout keeps saved price':"""local t=manual();respond();epoch=epoch+3600
 local u,s=reopen();hit('PAD4')
 for i=1,8 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(not P.priceScan);local w=reopen()
 local m=P:RecipeMargin(w,w.book.items[1]);assert(m.net==900 and m.age>=3600)""",
 'shared snapshot survives':"""local t,s=openRecipes();finish();assert(s.complete and s.priced>0)
 local u,a=reopen();assert(a.complete and a.priced==s.priced and not P.rankScan)"""
}
env.update(setup=setup,cases=cases)
exec('for name,case in cases.items():'+source.split('for name,case in cases.items():')[1],env)

