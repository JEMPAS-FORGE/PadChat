"""Real Forever Buy population without delivering a browse event to PadChat."""
from pathlib import Path
source=Path(__file__).with_name('test-result-down.py')
g={'__file__':str(source)}
exec(source.read_text().split('\ncases={')[0],g)
native=(source.parents[1]/'API/Forever-Blizzard_AuctionHouseBrowseResultsFrame.lua').read_text()
fragment=native[native.index('function AuctionHouseBrowseResultsFrameMixin:OnBrowseSearchStarted()'):native.index('function AuctionHouseBrowseResultsFrameMixin:GetNumBrowseResults()')]
setup=g['before'].replace('arrived()\nassert(P.resultArrival and not P.open)',"""
AuctionHouseBrowseResultsFrameMixin={}
""" + fragment + """
browse.ItemList={DirtyScrollFrame=function()end,Reset=function()end,SetRefreshCallback=function()end}
C_AuctionHouse.HasFullBrowseResults=function()return true end
local function pending() AuctionHouseBrowseResultsFrameMixin.OnBrowseSearchStarted(browse) end
local function populate() AuctionHouseBrowseResultsFrameMixin.UpdateBrowseResults(browse) end
pending();populate()
assert(not P.resultArrival and not P.open)
local function check()
 assert(P.open and P.tool and P.tool.auction=='ahResults' and P.tool.viewListing,'expected prices')
end
local function chord()
 P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
 C_GamePad.ButtonBindingToIndex=function(k) return ({PADDDOWN=0,PADLTRIGGER=1,PAD1=2,PADBACK=3})[k] end
 pad.buttons={false,false,false,false};P:PollOpeningChord(.05)
 pad.buttons[2]=true;P:PollOpeningChord(.05)
 pad.buttons[4]=true;P:PollOpeningChord(.05)
 pad.buttons={false,false,false,false};P:PollOpeningChord(.05)
end
""")
cases={
 'L2 + touchpad':"chord();check();hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==2)",
 'D-pad Down':"enter();hit('PADDDOWN');hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==2)",
 'missed query context':"a.activeSearches=nil;chord();check();hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==2)",
 'missing method':"a.GetBrowseSearchContext=nil;enter();hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==1)",
 'late result':"pending();chord();assert(P.open and not P.tool);populate();assert(not P.tool);hit('PADRSHOULDER');check()",
 'focused':"b:SetFocus();chord();check()",
 'case normalized':"a.activeSearches[1][2]='blackmouth oil';chord();check()",
 'manual editor':"P:Open(b,true);assert(P.open and not P.tool);hit('PADRSHOULDER');check()",
 'typed since':"a.activeSearches[1][2]='silver';chord();assert(P.open and not P.tool)",
 'early notification':"pending();a.activeSearches=nil;arrived();populate();chord();check()",
 'unsubmitted fill':"a.activeSearches=nil;P:TraceAuctionField('fill');chord();assert(not P.tool)",
 'search restarting':"chord();check();pending();hit('PAD1');assert(not selected)",
 'replaced list':"chord();check();browse.browseResults={rows[2],rows[1]};hit('PAD1');assert(not selected)",
 'dialog':"a.BuyDialog={IsVisible=visible};chord();assert(not P.open)",
 'visit boundary':"chord();check();visit('CLOSED');visit('SHOW');hit('PAD1');assert(not selected)",
 'price change':"chord();check();rows[2].minPrice=10;hit('PAD1');assert(P.open and not selected)",
}
for name,case in cases.items():
 script=g['env']['env']['prefix']+setup+case+'\nassert(attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(source),'exec'),{'__file__':str(source)})
 except Exception:
  print('FAILED',name)
  raise
print('PASS',len(cases),'visible results cases including mapped L2 + touchpad without an arrival event')
