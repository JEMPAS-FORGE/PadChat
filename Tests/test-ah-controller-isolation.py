"""Regression tests for the installed controller warning scenarios. Lua 5.1, no game input."""
from pathlib import Path
suite=Path(__file__).with_name('test-ah-focus-recovery.py')
env={'__file__':str(suite)}
exec(compile(suite.read_text(encoding='utf8').split('cases={')[0],str(suite),'exec'),env)
setup=env['fixture']+"""
P.db.controllerBlockSeen=true;P.db.navPausedAfterBlock=true
visit('CLOSED');visit('SHOW')
assert(P.auctionManual)
local writes,clears,held=0,0,{}
local function write(owner,_,key)
 if owner==P.keyboardOwner then writes=writes+1;held[key]=true end
end
SetOverrideBindingClick=write;SetOverrideBinding=write
ClearOverrideBindings=function(owner)
 if owner==P.keyboardOwner then clears=clears+1;held={} end
end
local function clean()
 assert(writes==0 and clears==0 and not next(held))
 assert(not P.keyboardBindingsActive and not P.open and not P.searchField and not P.browseKeys)
 assert(P:GetText()=='old draft')
end
"""
cases={
'capture refused before any block':"""
P.nativeIsolation=false;P.db.controllerBlockSeen=nil;P.db.lastBlockedAction=nil
visit('CLOSED');visit('SHOW');assert(not P.auctionManual)
function mt:IsGamePadButtonEnabled() return false end
PadChat_Toggle();clean();assert(P.auctionRoute=='unavailable' and not P.browseInput.enabled)
""",
'close during capture':"""
function mt:EnableGamePadButton(v) self.enabled=v;if v then visit('CLOSED') end end
PadChat_Toggle();clean();assert(not P.browseInput.enabled)
""",
'combat while editing':"""
PadChat_Toggle();assert(P.browseInput.enabled)
combat=true;event('PLAYER_REGEN_DISABLED');clean();assert(P.releaseBrowsePending)
combat=false;event('PLAYER_REGEN_ENABLED')
assert(not P.releaseBrowsePending and not P.browseInput.enabled)
""",
'capture missing':"mt.EnableGamePadButton=nil;PadChat_Toggle();clean()",
'capture refused':"function mt:IsGamePadButtonEnabled() return false end;PadChat_Toggle();clean();assert(not P.browseInput.enabled)",
'capture error':"function mt:EnableGamePadButton() error('unavailable') end;PadChat_Toggle();clean()",
'probe error':"function mt:IsGamePadButtonEnabled() error('unavailable') end;PadChat_Toggle();clean()",
'redetect on next attempt':"""
local allowed=false
function mt:IsGamePadButtonEnabled() return allowed and self.enabled end
PadChat_Toggle();clean();assert(P.auctionRoute=='unavailable')
allowed=true;PadChat_Toggle();assert(P.browseInput.enabled and P.auctionRoute=='private')
hit('PAD2');clean();assert(not P.browseInput.enabled)
""",
'unknown panel':"a.BrowseResultsFrame=nil;PadChat_Toggle();clean()",
'ordinary chat in recovery':"P:Open();clean()",
'Chat button':"""
PadChat_Toggle();P:SetText('unapplied');P.model.row=1;P.model.col=1;hit('PAD1');P:ToolStick(1,-1)
assert(P.tool.items[P.tool.index].label=='Chat help')
hit('PAD1');assert(P.open and P.browseKeys and P:GetText()=='unapplied')
hit('PAD2');clean();assert(b.text=='')
""",
'already open draft':"""
visit('CLOSED'); AuctionHouseFrame=nil;clock=clock+1
P:Open();assert(P.open and held.PAD1 and held.PADDUP)
P.voiceDraft={};local draft=P.voiceDraft
local before=writes;AuctionHouseFrame=a;visit('SHOW')
assert(draft.cancelled and not P.open and not next(held) and clears==1 and writes==before)
assert(P.auctionRoute=='parked-chat' and P:GetText()=='old draft')
visit('CLOSED');AuctionHouseFrame=nil;clock=clock+1
PadChat_Toggle();assert(P.open and not P.searchField and held.PAD1 and P:GetText()=='old draft')
P:Close();assert(not next(held))
""",
'unchanged field':"""
b.text='ore'
function b:SetText() attempts=attempts+1 end
PadChat_Toggle();hit('PADFORWARD');clean();assert(b.text=='ore')
""",
'device transfer':"""
PadChat_Toggle();P:SetText('ignore')
local f=P.browseInput
f.scripts.OnGamePadButtonDown(f,'PADFORWARD')
event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true)
f.scripts.OnGamePadButtonUp(f,'PADFORWARD')
assert(P.open and b.text=='')
hit('PAD2');clean()
""",
'50 visits':"""
for i=1,50 do
 PadChat_Toggle();assert(P.browseKeys and P.browseInput.enabled)
 P:SetText('test'..i);hit('PADFORWARD')
 clean();assert(b.text=='test'..i and not P.browseInput.enabled)
 visit('CLOSED');visit('CLOSED');visit('SHOW')
 assert(P.previousAuctionRoute=='private' and P.previousAuctionFilled)
 if i%2==0 then event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true) end
end
""",
'preserve first incident':"""
P.db.firstBlocks={};P.db.detailDisabled=nil
PadChat_Toggle();P:SetText('private example');hit('PADFORWARD')
visit('CLOSED');visit('CLOSED');visit('SHOW');event('GAME_PAD_ACTIVE_CHANGED',true)
block(false)
for i=1,40 do block(true,'ClearTarget()') end
assert(#P.db.blockedHistory==24 and #P.db.firstBlocks==1)
local first=P.db.firstBlocks[1]
assert(first.previous=='private' and first.previousFilled and first.route=='none' and first.switched)
assert(first.action=='SetPreferredGamepadInteractTarget()' and not first.keyboard and not first.overrides)
for k,v in pairs(first) do assert(type(v)~='string' or not v:find('private example')) end
""",
'diagnostic opt out':"P.db.detailDisabled=true;P.db.firstBlocks=nil;block(false);assert(not P.db.firstBlocks)",
}
for tag,case in cases.items():
 script=env['prefix']+setup+case+'\nassert(attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(env['src']),'exec'),{'__file__':str(env['src'])})
 except Exception as exc:raise AssertionError(tag) from exc
print('PASS',len(cases),'controller isolation cases')

