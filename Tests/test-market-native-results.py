"""Native results reached via Market. No live auction, game or user input."""
from pathlib import Path
src=Path(__file__).with_name('test-market.py')
g={'__file__':str(src)}
exec(src.read_text().split('cases={')[0],g)
setup=g['setup']+"""
local function reopen()
 arrived();P:Open(b,true);P:ToggleMarket()
 assert(P.open and P.searchField.market and not P.tool and P:GetText()=='ore')
end
local function results()
 hit('PADRSHOULDER')
 assert(P.tool and P.tool.auction=='ahResults' and not P.tool.empty and P.tool.viewListing,'expected native results in Market')
 assert(not P.tool.job and not P.order and #queries==0 and not selected)
end
local function back()
 hit('PAD2');assert(P.open and not P.tool and P.searchField.market and P:GetText()=='ore')
end
"""
cases={
 'Market results shortcut':"reopen();P.model.row=1;P.model.col=1;hit('PAD1');hit('PADRSHOULDER');assert(P.tool and P.tool.viewListing and not P.tool.empty);back()",
 'shoulder':"reopen();results();hit('PADDDOWN');assert(P.tool.index==2);hit('PAD1');assert(not selected and P.open and P.searchField.market and P.searchField.job.id==12 and #queries==1 and not P.order)",
 'from results':"arrived();openResults();hit('PADDLEFT');results();back()",
 'refresh':"reopen();results();hit('PAD4');back()",
 'sort':"reopen();results();hit('PAD3');back()",
 'visible without event':"a.BrowseResultsFrame.searchStarted=true;a.BrowseResultsFrame.browseResults=rows;P:Open(b,true);P:ToggleMarket();results();back()",
 'draft changed':"reopen();P:SetText('new');hit('PADRSHOULDER');assert(P.tool.empty and not P.tool.viewListing)",
 'stale visit':"arrived();visit('CLOSED');visit('SHOW');market();hit('PADRSHOULDER');assert(P.tool.empty)",
 'query changed':"reopen();results();a.activeSearches[1]={1,'elsewhere'};hit('PAD1');assert(not selected)",
 'favorites':"reopen();a.isDisplayingFavorites=true;hit('PADRSHOULDER');assert(P.tool.empty)",
 'stale price':"reopen();results();rows[13].minPrice=7;hit('PAD1');assert(not selected)",
 'close mid press':"reopen();results();edge('PAD1','Down');visit('CLOSED');edge('PAD1','Up');assert(not selected and not P.open)",
}
for name,case in cases.items():
 script=g['g']['env']['prefix']+setup+case+f'\nassert(#queries=={1 if name=="shoulder" else 0} and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed",name)
  raise
print('PASS',len(cases),'Market native result cases')


