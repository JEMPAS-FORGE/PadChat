"""Exercise real keyboard and voice requests after the auction disappears but before the controller returns."""
from pathlib import Path
src=Path(__file__).with_name('test-merged-stability.py')
prefix=src.read_text().split("P:Open();assert(not P.open and writes==0,'opening during panel handoff")[0]
script="""
fire('AUCTION_HOUSE_SHOW')
local m={currentCoreBindingActive=false,bindingSetStack={{treatBindsAsCore=false}}}
GamepadSharedUtility={InputBindingManager=m}
local mgr={isUIFocused=false}
GamepadMode={FrameControlsManager=mgr}
local function tick(dt)
 clock=clock+dt
 local o=P.openBindingOwner
 o.scripts.OnUpdate(o,dt)
end
fire('AUCTION_HOUSE_CLOSED')
AuctionHouseFrame.IsVisible=function()return false end
P:RememberVoiceChannel('SAY')
P.db.voiceOptions.draftFirst=false
local function check(tag)
 tick(.35)
 local prior=writes
 PadChat_Toggle()
 assert(not P.open and writes==prior,tag..' keyboard acquired '..(writes-prior)..' bindings')
 P:PrepareVoiceProbe(); P:PTTReleaseFocus(); P:PreparePTT()
 assert(not P.directVoiceToken and not P.pttBox:IsShown(),tag..' grabbed the voice transport')
 P:PTTReleaseFocus()
 assert(not P:ShouldLeaveVoiceUIFocus(),tag..' requested a native focus toggle')
 assert(P:GetText()=='keep')
end
check('non-core binding group')
m.currentCoreBindingActive=true
check('cache ahead of stack')
m.bindingSetStack={}
m.currentCoreBindingActive=false
check('empty stack ahead of cache')
m.currentCoreBindingActive=true;mgr.isUIFocused=true
check('focus still held by closing panel')
mgr.isUIFocused=false
tick(.1)
PadChat_Toggle()
assert(P.open and P:GetText()=='keep','normal keyboard failed to recover')
P:Close()
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken,'normal voice failed to recover')
P:AbortDirectVoice()
-- A focus switch directly to a different visible window must stay usable.
fire('AUCTION_HOUSE_SHOW');fire('AUCTION_HOUSE_CLOSED')
mgr.isUIFocused=true
mgr.focusedFrame={IsVisible=function() return true end}
m.currentCoreBindingActive=false;m.bindingSetStack={{treatBindsAsCore=false}}
tick(.4)
assert(not P:AuctionReturning() and not P:ShouldLeaveVoiceUIFocus(),'toggle requested over another visible panel')
local saved=SmartNavigation
SmartNavigation={bindingActive=true,activeInfo={frame=AuctionHouseFrame}}
assert(P:AuctionReturning(),'panel flag disagreed with the controller arrow')
SmartNavigation=saved
mgr.focusedFrame=AuctionHouseFrame
assert(P:AuctionReturning(),'auction panel remained focused')
mgr.focusedFrame=nil;mgr.isUIFocused=false
m.currentCoreBindingActive=true;m.bindingSetStack={}
tick(.4)
-- A new player with no recorded failure can also see the panel before SHOW.
P.nativeIsolation=false;P.db.lastBlockedAction=nil;P.db.controllerBlockSeen=nil
AuctionHouseFrame.IsVisible=function() return true end
local old=writes
PadChat_Toggle();assert(not P.open and writes==old,'fresh profile keyboard bound over emerging auction')
P:PrepareVoiceProbe();assert(not P.voiceProbeToken and not P.pttBox:IsShown(),'transport took focus during auction startup')
fire('AUCTION_HOUSE_SHOW')
fire('AUCTION_HOUSE_CLOSED')
AuctionHouseFrame.IsVisible=function() return false end
-- A manager stub without any live groups must not lock the keyboard forever.
GamepadSharedUtility.InputBindingManager={bindingSetStack={}}
tick(.4)
assert(not P:AuctionReturning(),'uninitialized controller manager blocked recovery')
PadChat_Toggle();assert(P.open and P:GetText()=='keep');P:Close()
"""
exec(compile(prefix+script+'""")',str(src),'exec'),{'__file__':str(src)})
print('PASS delayed native controller release, keyboard, PTT and exit request match, draft retained')
