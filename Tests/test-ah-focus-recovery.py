"""Exercise the two saved Forever focus stacks using only fixed Lua locations."""
from pathlib import Path
src=Path(__file__).with_name("test-auction-navigation.py")
prefix=src.read_text(encoding="utf8").split("tap('PADRSHOULDER')")[0]
fixture="""
P:Close()
local o=P.openBindingOwner
local function event(...) o.scripts.OnEvent(o,...) end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
local function hit(k)
 local s=P.browseInput
 s.scripts.OnGamePadButtonDown(s,k);s.scripts.OnGamePadButtonUp(s,k)
end
local own=''
local function block(enter,label)
 function debugstack()
  return '/PadChat/Events.lua:1 /InputBindingManager.lua:42 /InputBindingManager.lua:38 /InputBindingManager.lua:'..
    (enter and '164' or '190')..' /MainActionBarFrame.lua:373 /MainActionBarFrame.lua:57 /MainActionBarFrame.lua:41 '..
    (enter and '/FrameControlsManager.lua:20 /FrameControlsManager.lua:16 /FrameControlsManager.lua:104 /SmartNavigation.lua:282'
    or '/FrameControlsManager.lua:26 /FrameControlsManager.lua:25 /FrameControlsManager.lua:696 /SmartNavigation.lua:294 /SmartNavigation.lua:339 /SmartNavigation.lua:329 /HoldBindings.lua:229')..own
 end
 event(enter and 'ADDON_ACTION_BLOCKED' or 'ADDON_ACTION_FORBIDDEN','PadChat',label or 'SetPreferredGamepadInteractTarget()')
end
P.nativeIsolation=true
P:RememberVoiceChannel('SAY')
"""
cases={
"burst":"""
local writes=0
local function count() writes=writes+1 end
SetOverrideBindingClick=count;SetOverrideBinding=count;ClearOverrideBindings=count
P.db.firstBlocks={};P.db.detailDisabled=nil
for i=1,500 do
 if i%2==1 then visit('CLOSED') else visit('SHOW') end
 event('GAME_PAD_ACTIVE_CHANGED',i%2==0)
 block(i%2==0)
 assert(P.auctionPaused and not P.tvActionFailed and not P.browseKeys and not P.open)
 assert(writes==0 and P:GetText()=='old draft')
end
assert(#P.db.firstBlocks==1 and not P.db.firstBlocks[1].auction and P.db.firstBlocks[1].build=='0.2.4-beta.4')
assert(#P.db.blockedHistory==24 and #P.db.auctionTrace==96)
assert(P.db.blockedHistory[24].scope=='auction' and P.db.blockedHistory[24].context=='auction open')
-- Recovery must not swallow an unfamiliar action. Further notifications
-- should not attempt to clear and reinstall the same bindings over and over.
block(false,'ClearTarget()')
assert(P.tvActionFailed and P.db.lastBlockedAction=='ClearTarget()')
local paused=writes
for i=1,100 do block(false) end
assert(writes==paused and P.db.lastBlockedAction=='ClearTarget()' and #P.db.firstBlocks==1)
print('PASS 500 idle blocks, one unexpected action and 100 follow-up notifications')
""",
"handoff":"""
local writes=0
local function count() writes=writes+1 end
SetOverrideBindingClick=count;SetOverrideBinding=count;ClearOverrideBindings=count
for i=1,20 do
 PadChat_Toggle();assert(P.browseKeys)
 hit('PADRSHOULDER');hit('PAD2')
 if i%2==0 then P:SetText('test');hit('PADFORWARD');assert(b.text=='test')
 else hit('PAD2') end
 assert(not P.open and not P.browseKeys)
 visit('CLOSED');visit('SHOW')
end
assert(writes==0,'auction editor changed bindings')
event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true)
block(false);assert(P.auctionPaused and not P.tvActionFailed,'idle exit')
block(true);assert(not P.tvActionFailed and writes==0,'refocus')
assert(P.db.blockedHistory[#P.db.blockedHistory].scope=='auction')
assert(P.db.blockedHistory[#P.db.blockedHistory].build=='0.2.4-beta.4')
PadChat_Toggle();assert(not P.open)
visit('CLOSED');visit('SHOW');PadChat_Toggle();assert(not P.open)
P:PrepareVoiceProbe();assert(not P.voiceProbeToken and not P:VoiceTransportDestination())
visit('CLOSED');AuctionHouseFrame=nil;clock=clock+1
P:PreparePTT();assert(not P.directVoiceToken)
P:PTTReleaseFocus();P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/s;'))
P:AbortDirectVoice();P:Open();assert(P.open and not P.searchField and P:GetText()=='old draft')
P:Close();block(false,'ClearTarget()');assert(P.tvActionFailed)
""",
"outside": "visit('CLOSED');AuctionHouseFrame=nil;clock=clock+4;block(false);assert(P.tvActionFailed)",
"unknown stack": "own=' /PadChat/Editor.lua:5';block(false);assert(P.tvActionFailed)",
"active keyboard": "PadChat_Toggle();block(false);assert(P.tvActionFailed)",
"active probe": "P.voiceProbeToken='42';block(true);assert(P.tvActionFailed)",
"combat": "combat=true;block(false);assert(P.tvActionFailed)",
"unknown action": "block(false,'ClearTarget()');assert(P.tvActionFailed)",
"first incident": "P.nativeIsolation=false;block(true);assert(P.tvActionFailed)",
"exit": "visit('CLOSED');block(false);assert(P.auctionPaused and not P.tvActionFailed)",
}
for tag,case in cases.items():
 print(tag)
 script=prefix+fixture+case+"\nassert(attempts==0 and #sent==initial and #deliveries==0)\n"+'""")'
 exec(compile(script,str(src),'exec'),{"__file__":str(src)})
print("PASS",len(cases),"auction isolation scenarios, no native clicks or deliveries")
