"""Offline trade interruptions, including a delayed return to gameplay."""
from pathlib import Path
def fixture(name, stop):
 src=Path(__file__).with_name('test-'+name+'.py')
 return src,src.read_text(encoding='utf-8').split(stop)[0]
def run(source,script):
 g={'__file__':str(source)}
 exec(compile(script,str(source),'exec'),g)
 return g

cases={
 'voice probe':"""
local b=whisper(false);b:SetFocus()
P:PrepareVoiceProbe();assert(focus==P.pttBox and P.voiceField)
event('TRADE_SHOW')
assert(focus==nil and not P.pttBox:IsShown() and not P.voiceField and not P.voiceProbeToken)
P:PTTReleaseFocus();assert(focus==nil)
""",
 'late helper shortcut':"""
event('TRADE_SHOW')
P:ReturnPTTToGame()
assert(not focus and not P.pttBox:IsShown())
""",
 'protected money':"""
event('TRADE_SHOW')
local reads=0
focus={IsForbidden=function() return true end, GetName=function() reads=reads+1 end}
P:ReturnPTTToGame()
assert(reads==0)
""",
 'channel':"""
P:RememberVoiceChannel('WHISPER','Example-Realm')
event('TRADE_SHOW');P:CycleVoiceChannel()
assert(P:VoiceDestination()=='/w Example-Realm')
""",
 'secure transfer':"""
SecureTransferDialog={IsVisible=function() return true end}
P:Open();assert(not P.open)
P:PrepareVoiceProbe();P:ReturnPTTToGame()
assert(not focus and not P.pttBox:IsShown())
SecureTransferDialog={IsForbidden=function()return true end,IsVisible=function() error('forbidden') end}
assert(not P:StudioModal())
""",
 'search':"""
local box=native('ore')
TradeSkillFrameSearchBox=box
P:Open(box,true);assert(P.open and P.searchField)
P:SetText('herb');event('TRADE_SHOW')
assert(not P.open and not P.keyboardBindingsActive and not P.searchField and box.text=='ore')
""",
 'voice transfer during blur':"""
local b=whisper(false);b:SetFocus()
local old=P.pttBox.SetFocus
function P.pttBox:SetFocus()
 self.SetFocus=old;old(self)
 event('TRADE_SHOW');event('TRADE_CLOSED')
end
P:PrepareVoiceProbe()
assert(not P.voiceField and not P.voiceProbeToken and not P.pttBox:IsShown() and not focus)
assert(not P:VoiceTransportDestination())
""",
 'trade during cleanup':"""
local clear=P.pttBox.ClearFocus
function P.pttBox:ClearFocus()
 self.ClearFocus=clear;clear(self)
 event('TRADE_SHOW');event('TRADE_CLOSED')
end
P:PrepareVoiceProbe()
assert(not P.voiceProbeToken and not P.pttBox:IsShown() and not focus and not P:VoiceTransportDestination())
""",
 'held L2 and touchpad':"""
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
local state={buttons={false,false}}
C_GamePad.GetActiveDeviceID=function()return 4 end
C_GamePad.GetDeviceMappedState=function()return state end
C_GamePad.ButtonBindingToIndex=function(key)return ({PADBACK=0,PADLTRIGGER=1})[key]end
P.padInactive=nil;P:PollOpeningChord(.05)
event('TRADE_SHOW');state.buttons={true,true};event('TRADE_CLOSED')
P:PollOpeningChord(.05);assert(not P.open)
state.buttons={false,false};P:PollOpeningChord(.05)
state.buttons={true,true};P:PollOpeningChord(.05);assert(not P.open and P.wheelHold.tapWheel)
state.buttons={false,false};P:PollOpeningChord(.05);assert(P.open and P.tool.items.chatWheel)
""",
 'button held':"""
P:SlotEdge(1,'down');assert(P.slotPress)
event('TRADE_SHOW');event('TRADE_CLOSED')
assert(not P.slotPress)
P:SlotEdge(1,'up');assert(not P.open)
""",
}
failures=[]
src,base=fixture('focused-field','for setup, words, expected in')
for name,body in cases.items():
 try:
  lua=run(src,base)['lua']
  lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P:RememberVoiceChannel('SAY');P:SetText('')
local o=P.openBindingOwner
local function event(s) o.scripts.OnEvent(o,s) end
local before=#sent
"""+body+"""
assert(#sent==before and #deliveries==0)
""")
 except Exception as e: failures.append((name,str(e)[:175]))
try:
 src,base=fixture('merged-stability','local mt=getmetatable(P.frame)')
 run(src,base+'''
P:ShowOptions()
P:StageControllerPair('voice','LTRIGGER','RSTICK')
assert(P.optionBindingsActive and P:UXDirty())
fire('TRADE_SHOW')
assert(not P.optionsFrame:IsShown() and not P.optionBindingsActive and P:UXDirty())
P:ShowOptions();assert(not P.optionsFrame:IsShown() and not P:ReloadReady())
fire('TRADE_CLOSED');P:ShowOptions()
assert(P.optionsFrame:IsShown() and P:UXDirty())
""")
''')
except Exception as e: failures.append(('options',str(e)[:200]))
try:
 src,base=fixture('auction-handoff',"event('AUCTION_HOUSE_SHOW')\nAuctionHouseFrame=")
 run(src,base+"""
local m={currentCoreBindingActive=false,bindingSetStack={{treatBindsAsCore=false}}}
GamepadSharedUtility={InputBindingManager=m}
event('TRADE_SHOW');event('GAME_PAD_CONNECTED');flush()
event('TRADE_CLOSED');frame(.5)
assert(calls==0,'UI retained focus')
GamepadMode.FrameControlsManager.isUIFocused=false
frame(.5);assert(calls==0,'binding stack still active')
m.currentCoreBindingActive=true
frame(.5);assert(calls==0,'core reported first')
m.bindingSetStack={}
frame(.1);assert(calls>0 and not P.tradeBindingPending)
local after=calls
frame(.3);assert(calls==after and writes==0 and map.PADRSTICK==ping)
"""+'"""\nexec(compile(base+case+\'""")\',str(src),\'exec\'),env)\n')
except Exception as e: failures.append(('return',str(e)[:180]))
for name,err in failures: print('FAILED',name,err.replace('\n',' '))
assert not failures, len(failures)
print('PASS',len(cases)+2,'trade and secure transfer interruption cases')
