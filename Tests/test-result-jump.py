"""A results notification arms only the current query. No real game I/O."""
from pathlib import Path
src=Path(__file__).with_name('test-ah-boundaries.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('cases={')[0],env)
init=env['init']+"""
P:Close()
b.text='ore'
a.activeSearches={[1]={1,'ore'}}
function a:GetBrowseSearchContext() return 1 end
local function arrived() event('AUCTION_HOUSE_BROWSE_RESULTS_UPDATED') end
local function openResults()
 PadChat_Toggle()
 assert(P.browseKeys and P.tool and P.tool.auction=='ahResults' and P.tool.index==1)
end
"""
cases={
    "jump":"""
PadChat_Toggle();assert(not P.tool);P:Close()
arrived();assert(not P.open)
openResults();hit('PADDDOWN');assert(P.tool.index==2)
hit('PAD2');assert(P.open and not P.tool and P:GetText()=='ore')
hit('PAD2');assert(not P.open and P:GetText()=='old draft')
""",
    "stay in editor":"""
arrived();P:Open(b,true);assert(P.open and not P.tool);P:SetText('metal')
arrived();assert(not P.tool and P:GetText()=='metal')
P:ApplySearchField();assert(b.text=='metal')
arrived();PadChat_Toggle();assert(not P.tool)
""",
    "new query same name":"""
arrived();a.activeSearches[1]={1,'ore'};PadChat_Toggle();assert(not P.tool)
P:Close();event('AUCTION_HOUSE_BROWSE_RESULTS_ADDED');openResults()
""",
    "visits":"""
arrived();visit('CLOSED');visit('SHOW');PadChat_Toggle();assert(not P.tool)
P:Close();a.isDisplayingFavorites=true;arrived();PadChat_Toggle();assert(not P.tool)
""",
    "lost focus":"""
arrived();openResults();focus=native('');hit('PAD1');assert(not P.open and b.text=='ore')
""",
    "modal":"""
arrived();openResults();a.BuyDialog={IsVisible=visible};hit('PAD1');assert(not P.open and b.text=='ore')
""",
    "blank":"""
b.text='';a.activeSearches[1]={1,''};arrived();PadChat_Toggle();assert(not P.tool)
""",
}
# Run the same SelectBrowseResult implementation used on Forever 71619.
import hashlib,json
cache=src.parents[1]/'API'
pin=next(p for p in json.loads((cache/'nav-pins.json').read_text())['files'] if p['path'].endswith('/Blizzard_AuctionHouseFrame.lua'))
raw=(cache/pin['file']).read_bytes()
assert hashlib.sha256(raw).hexdigest()==pin['digest']
method='function AuctionHouseFrameMixin:SelectBrowseResult'
native=method+raw.decode('utf8').split(method,1)[1].split('\nend',1)[0]+'\nend\n'
setup="""
AuctionHouseFrameMixin={}
AuctionHouseFrameDisplayMode={Buy={},CommoditiesBuy={},ItemBuy={}}
AuctionHouseSearchContext={BuyCommodities=1,BuyItems=2}
a.displayMode=AuctionHouseFrameDisplayMode.Buy
local commodity=true
local selected,mode
function issecurevariable() return true end
local original=C_AuctionHouse.GetItemKeyInfo
C_AuctionHouse.GetItemKeyInfo=function(key) local i=original(key);i.isCommodity=commodity;return i end
a.CommoditiesBuyFrame={
 SetItemIDAndPrice=function(_,id,price) assert(not P.open and not P.browseKeys and price==rows[id].minPrice);selected=id end,
 BuyDisplay={ItemDisplay={FavoriteButton={SetItemKey=function(_,k) assert(k.itemID==selected) end}}}}
a.ItemBuyFrame={SetItemKey=function(_,key) assert(not P.open);selected=key.itemID end}
function a:SetDisplayMode(m) assert(not mode);mode=m end
""" +native+ """
a.SelectBrowseResult=AuctionHouseFrameMixin.SelectBrowseResult
arrived();openResults();assert(P.tool.viewListing)
"""
for key,body in {
 'isolated results':"""hit('PAD1');assert(not selected and P.open and P.tool.notice)""",
 'commodity':"""P.nativeIsolation=false;edge('PAD1','Down');assert(not selected);edge('PAD1','Up')
 assert(selected==13 and mode==AuctionHouseFrameDisplayMode.CommoditiesBuy and P:GetText()=='old draft' and b.text=='ore')""",
 'gear':"""P.nativeIsolation=false;commodity=false;hit('PADDDOWN');hit('PAD1')
 assert(selected==12 and mode==AuctionHouseFrameDisplayMode.ItemBuy)""",
 'stale price':"""rows[13].minPrice=5;hit('PAD1');assert(not selected and P.open and P.tool.notice)""",
 'stale quantity':"""rows[13].totalQuantity=0;hit('PAD1');assert(not selected and P.open)""",
 'swapped item':"""rows[13]=rows[2];hit('PAD1');assert(not selected and P.open)""",
 'stale query':"""a.activeSearches[1]={1,'ore'};arrived();hit('PAD1');assert(not selected)""",
 'mouse swap':"""edge('PAD1','Down');event('GAME_PAD_ACTIVE_CHANGED',false);edge('PAD1','Up');assert(not selected)""",
 'button moved':"""edge('PAD1','Down');hit('PADDDOWN');edge('PAD1','Up');assert(not selected)""",
 'hidden':"""P.nativeIsolation=false;local close=P.Close;function P:Close() close(self);rows[13].minPrice=3 end;hit('PAD1');assert(not selected)""",
 'visit changed':"""P.nativeIsolation=false;local close=P.Close;function P:Close() close(self);visit('CLOSED');visit('SHOW') end;hit('PAD1');assert(not selected)""",
 'protected':"""a.IsProtected=function() return true end;hit('PAD1');assert(not selected)""",
 'popup':"""a.BuyDialog={IsVisible=visible};hit('PAD1');assert(not selected)""",
 'options fill':"""hit('PADFORWARD');assert(not selected and b.text=='Item 13' and P:GetText()=='old draft')""",
 'sort':"""P.nativeIsolation=false;hit('PAD3');assert(not selected and P.tool.viewListing);hit('PAD1');assert(selected==1)""",
}.items(): cases[key]=setup+body
cases['early open then R1']=setup.split('arrived();openResults();assert(P.tool.viewListing)')[0]+"""
PadChat_Toggle();assert(not P.tool);arrived();assert(not P.tool)
hit('PADRSHOULDER');assert(P.tool.viewListing)
P.nativeIsolation=false;hit('PAD1');assert(selected==13)
"""
cases['draft stays editable']=setup.split('arrived();openResults();assert(P.tool.viewListing)')[0]+"""
PadChat_Toggle();P:SetText('new query');arrived();hit('PADRSHOULDER')
assert(not P.tool.viewListing);hit('PAD1');assert(not selected and P:GetText()=='Item 13')
"""
for name,case in cases.items():
 script=env['prefix']+init+case+'\nassert(attempts==0 and #sent==initial and #deliveries==0)\n"""' + ')'
 exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 print('PASS',name)
