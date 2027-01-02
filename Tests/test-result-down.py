"""Replay the stuck Name header from the two-row controller clip."""
from pathlib import Path
import hashlib,json
src=Path(__file__).with_name('test-result-jump.py')
env={'__file__':str(src)}
exec(src.read_text().split('for key,body in {')[0],env)
header=(src.parents[1]/'API/Forever-Blizzard_AuctionHouseTableBuilder.lua').read_text(encoding='utf-8')
start='function AuctionHouseTableHeaderStringMixin:Init('
method=start+header.split(start,1)[1].split('\nend',1)[0]+'\nend\n'
before=env['init']+env['setup'].split('arrived();openResults()')[0]+"""
P.db.marketOnClick=true
local browse=a.BrowseResultsFrame
function browse:RegisterHeader(h) self.header=h end
local h={IsVisible=visible,IsEnabled=visible,GetParent=function() return a end,
 SetText=function() end,SetEnabled=function() end,UpdateArrow=function() end}
AuctionHouseTableHeaderStringMixin={}
"""+method+"""
AuctionHouseTableHeaderStringMixin.Init(h,browse,'Name',1)
function b:GetParent() return a end
GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=a}}
SmartNavigation={currentButton=h,bindingActive=true,activeInfo={frame=a}}
local device=1
local pad={buttons={false,false,false}}
C_GamePad={GetActiveDeviceID=function() return device end,GetDeviceMappedState=function() return pad end,
 ButtonBindingToIndex=function(k) return ({PADDDOWN=0,PADLTRIGGER=1,PAD1=2})[k] end}
for i=#rows,3,-1 do rows[i]=nil end
local labels={'Oily Blackmouth','Blackmouth Oil'}
C_AuctionHouse.GetItemKeyInfo=function(key) return {itemName=labels[key.itemID],isCommodity=commodity} end
b.text='Blackmouth Oil';a.activeSearches[1][2]=b.text
browse.browseResults=rows
local function tick(d)
 clock=clock+.05;pad.buttons[1]=d;o.scripts.OnUpdate(o,.05)
end
local function release()
 tick(false);tick(false)
end
arrived()
assert(P.resultArrival and not P.open)
local function begin()
 tick(false);tick(true);assert(not P.open)
end
local function enter()
 begin();release()
 assert(P.open and P.browseKeys and P.tool and P.tool.auction=='ahResults' and P.tool.viewListing,'missing result panel')
 assert(P.tool.index==1 and P.tool.items[1].label==labels[1] and #P.tool.items==2,'wrong order')
 assert(SmartNavigation.currentButton==h and not selected)
end
"""
cases={
'video':"enter();hit('PADDDOWN');assert(P.tool.index==2);hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==2)",
'first':"enter();hit('PAD1');assert(not selected and P.open and P.tool.notice and P.tool.items[P.tool.index].historyID==1)",
'back':"enter();hit('PAD2');assert(not P.open and not selected)",
'up':"enter();hit('PADDUP');assert(not P.open and not selected)",
'sort':"enter();hit('PAD3');assert(P.tool.items[1].label==labels[2]);hit('PAD3');assert(P.tool.items[1].label==labels[1])",
'changed':"enter();rows[1].minPrice=4;hit('PAD1');assert(P.tool.notice and not selected)",
'keyboard path':"enter();hit('PAD2');PadChat_Toggle();assert(P.tool.index==1 and P.tool.items[1].label==labels[2])",
}
for key,change in {
'row reached':'SmartNavigation.currentButton={}', 'heading changed':'SmartNavigation.currentButton=b',
'modifier':'pad.buttons[2]=true','cross':'pad.buttons[3]=true','focus':'focus=native("")','dialog':'a.BuyDialog={IsVisible=visible}',
'other search':"a.activeSearches[1]={1,b.text}",'new results':"arrived()",'blank':"browse.browseResults={}",
'device':'device=2','menu':'P.voiceCapture=true','combat':'combat=true','paused':'P.auctionPaused=true',
'departure':"visit('CLOSED');visit('SHOW')",'mouse':"event('GAME_PAD_ACTIVE_CHANGED',false)",
'disabled':'P.db.autoSearchOff=true','inactive':'SmartNavigation.bindingActive=false',
'other panel':'GamepadMode.FrameControlsManager.focusedFrame={}','hidden':'h.IsVisible=function() return false end',
'old tap':'clock=clock+3','muted':'P.tvActionFailed=true'
}.items():cases[key]='begin();'+change+';release();assert(not P.open and not selected)'
cases['held entering heading']="tick(true);release();assert(not P.open);enter()"
cases['native move on release']="begin();tick(false);SmartNavigation.currentButton=b;tick(false);assert(not P.open)"
for name,case in cases.items():
 script=env['env']['prefix']+before+case+'\nassert(attempts==0 and #sent==initial and #deliveries==0 and b.text=="Blackmouth Oil")\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('FAILED',name)
  raise
print("PASS",len(cases),"Down from Buy headers, two rows, mixed input, native motion and cancellation")
