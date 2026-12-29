"""Replay interruptions and changed offers in the existing offline fixtures."""
from pathlib import Path

def replay(file, marker, extra):
    src = Path(__file__).with_name("test-"+file+".py")
    text = src.read_text(encoding="utf-8-sig")
    assert text.count(marker)==1, marker
    exec(compile(text.replace(marker,extra+"\n"+marker),str(src),"exec"),{"__file__":str(src)})

replay("gameplay","openTarget();P:Act('right');P:Act('select')", """
assert(P.pttNotice.text.text:find('Resume'))
P:Open()
P.model.row=5;P.model.col=5;P.model.pos=2;P.model.anchor=1
local model=P.model
local o=P.openBindingOwner
local function fire(e) o.scripts.OnEvent(o,e) end
combat=true;fire('PLAYER_REGEN_DISABLED')
assert(not P.open and P.interruptedChat==model)
combat=false;fire('PLAYER_REGEN_ENABLED')
assert(not P.open and P:GetText()=='Hold')
P:Open()
assert(P.model==model and model.row~=5 and not P.interruptedChat)
assert(model.pos==2 and model.anchor==1 and P:GetText()=='Hold' and not P.routeConfirm)
""")

replay("trade-whisper","GetTradeTargetItemInfo=nil;GetTradePlayerItemInfo=oldPlayer", """
local variant=4
function GetTradeTargetItemLink(i) if i==3 then return '|Hitem:23:'..variant..'|h[Bottle]|h' end end
fire('TRADE_UPDATE');fire('TRADE_TARGET_ITEM_CHANGED',3)
clock=clock+9
fire('TRADE_ACCEPT_UPDATE')
assert(not P.pttNotice.text.text:find('slot 3 changed',1,true))
variant=7;fire('TRADE_TARGET_ITEM_CHANGED',3)
assert(P.pttNotice.text.text:find('Their slot 3 changed',1,true))
function GetTradeTargetItemInfo(i) if i==1 then return 'Dye',12,2 elseif i==3 then return 'Bottle',3,8 end end
clock=clock+9;fire('TRADE_ACCEPT_UPDATE')
assert(P.pttNotice.text.text:find('Their slot 3 changed',1,true))
function GetTradeTargetItemInfo(i) if i==1 then return 'Dye',12,2 end end
clock=clock+9;fire('TRADE_TARGET_ITEM_CHANGED',3)
assert(P.pttNotice.text.text:find('Their slot 3 changed',1,true))
function GetTargetTradeMoney()return 43210 end
fire('TRADE_MONEY_CHANGED')
assert(P.pttNotice.text.text:find('4g  32s  10c',1,true))
table.remove(queue)
""")
replay("trade-bindings","ev(o,'GROUP_ROSTER_UPDATE');flush()", """
P.bindingStartupComplete=true
local manager={isUIFocused=true}
GamepadMode={FrameControlsManager=manager}
SmartNavigation={bindingActive=true}
ev(o,'GAME_PAD_CONNECTED');flush();tick()
assert(calls==0 and P.tradeBindingPending)
manager.isUIFocused=false;tick();assert(calls==0)
SmartNavigation.bindingActive=false
GamepadSharedUtility={InputBindingManager={currentCoreBindingActive=false}}
tick();assert(calls==0)
GamepadSharedUtility.InputBindingManager.currentCoreBindingActive=true
tick();flush();assert(calls>0 and not P.tradeBindingPending)
local before=calls;tick();assert(calls==before)
calls=0;GamepadMode=nil;SmartNavigation=nil;GamepadSharedUtility=nil
""")
replay("addon-navigation","CraftServicesFrame=widget", """
-- Recall only an unchanged visible control, with no click on re-entry.
start();at(rows[10]);PadChat_Toggle();assert(not root.hidden)
scroll.offset=0
start();at(a)
tap('PADDRIGHT');at(b)
local full=widget(root,'Button',40,413,450,28)
tap('PADDDOWN');at(full);tap('PADDUP');at(b)
down('PAD1');b.w=140;up('PAD1');assert(b.clicks==1)
b.w=100;b.disabled=true;tick();assert(P.addonNav.current.b~=b)
b.disabled=false;full.hidden=true
PadChat_Toggle();clock=clock+121
""")
print("PASS combat selection, secondary trade changes, delayed bindings, focus recall and reversal")

src = Path(__file__).with_name("test-auction-auto.py")
prefix = src.read_text(encoding="utf8").split("function IsKeyDown(key)")[0]
body = prefix.split('body+="""')[1]+"""
local held=false
function IsKeyDown(key) return key=='PADDDOWN' and held end
GamepadMode={FrameControlsManager={isUIFocused=true}}
local browse=a.BrowseResultsFrame
browse.searchStarted=true;browse.browseResults=rows
local header={owner=browse,sortOrder=1,IsVisible=visible,IsEnabled=visible}
SmartNavigation={currentButton=header,bindingActive=true}
b:SetText('Ore');focus=nil;P.pttNotice:Hide()
frame();assert(P.resultArrival and not P.open)
for i=1,20 do frame() end
assert(P.pttNotice.text.text:find('D-pad Down',1,true) and not P.open)
local n=P.pttNoticeToken
P.pttNotice:Hide()
for i=1,25 do frame() end
assert(P.pttNoticeToken==n)
held=true;frame();held=false
for i=1,4 do frame() end
assert(P.open and P.tool and P.tool.auction=='ahResults' and P.tool.index==1)
P:Close()
P.db.marketOnClick=nil;P.hintedResults=nil
Enum=Enum or {};Enum.AuctionHouseSortOrder={Price=7}
AuctionHouseFrameDisplayMode={Buy=1};a.displayMode=1
assert(P:MarketAvailable())
for i=1,20 do frame() end
assert(not P.open and not P.hintedResults)
PadChat_Toggle()
assert(P.open and P.tool and P.tool.auction=='ahResults' and P.tool.index==1 and P.searchField.fromHeading and P.tool.items[1].label=='Item 1','manual shortcut')
P:Close()
a.isDisplayingFavorites=true
local box,mark=P:AuctionShortcut();assert(box==b and not mark)
a.isDisplayingFavorites=false
header.IsEnabled=function() return false end
box,mark=P:AuctionShortcut();assert(box==b and not mark)
header.IsEnabled=visible;SmartNavigation.currentButton=b
box,mark=P:AuctionShortcut();assert(box==b and not mark)
assert(P:GetText()=='old draft' and attempts==0 and #sent==initial and #deliveries==0)
"""
setup=Path(__file__).with_name("test-auction-navigation.py").read_text().split("tap('PADRSHOULDER')")[0]
exec(compile(setup+body+'\n""")',str(src),"exec"),{'__file__':str(src)})
print("PASS one result hint, deliberate Down and first-row focus without sending")

replay("native-alignment","local oldWrites=writes", """
 for _,field in ipairs({'InspectFrame','GameMenuFrame','QuestFrame','GossipFrame','StaticPopup1'}) do
  _G[field]=button(1,1)
  local count=writes;nav.currentButton=a;tick();clean(a);assert(writes==count)
  _G[field]=nil
 end
 local manager=GamepadMode.FrameControlsManager
 manager.focusedFrame=button(10,10);nav.activeInfo.frame=button(12,12)
 tick();clean(a)
 manager.focusedFrame=nil;nav.activeInfo.frame=nil
 P.controllerHandoff=true;tick();clean(a);P.controllerHandoff=nil
""")
print("PASS modal isolation and mismatched native panels")

