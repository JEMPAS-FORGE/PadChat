"""Replay close ordering and surviving windows against the pinned Forever controllers."""
from pathlib import Path
src=Path(__file__).with_name('test-forever-navigation.py')
env={'__file__':str(src)}
exec(compile(src.read_text().split("stage('cases')")[0],str(src),'exec'),env)
env['lua'].execute("""
local active=false
local count=0
local function track(fn)
 return function(owner,...)
  if active and owner~=UIParent then count=count+1 end
  return fn(owner,...)
 end
end
SetOverrideBinding=track(SetOverrideBinding)
SetOverrideBindingClick=track(SetOverrideBindingClick)
ClearOverrideBindings=track(ClearOverrideBindings)
P:RememberVoiceChannel('SAY')
for i=1,60 do
 local other=i%3==1 and bags or i%3==2 and prof or nil
 local box=other==bags and bagBox or recipeBox
 AH.hidden=false
 visitAuction('SHOW');mgr:FrameShown(AH)
 if other then mgr:FrameShown(other) end
 click(Search)
 assert(mgr.focusedFrame==AH and not stack.currentCoreBindingActive)
 PadChat_Toggle();assert(P.open and P.browseKeys)
 P:SetText('cancelled');P:Close()
 active=true
 AH.hidden=true
 visitAuction('CLOSED')
 for j=1,11 do tick() end
 assert(mgr.focusedFrame==AH and not stack.currentCoreBindingActive)
 PadChat_Toggle()
 assert(not P.open and count==0,'shortcut captured controls before the old panel released')
 P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
 assert(not P.directVoiceToken and not P.pttBox:IsShown(),'transport took focus while navigation was closing')
 mgr:FrameHidden(AH)
 active=false
 if other then
  click(box)
  assert(mgr.focusedFrame==other and mgr.isUIFocused and not P:AuctionReturning())
  assert(not P:ShouldLeaveVoiceUIFocus())
  box:SetFocus();P:Open(box,true)
  if other==bags then
   -- The native Bag Search footer owns Back while its text box has focus.
   assert(not P.open and focus==box and not bindings.PAD1,'stole Bag Search focus')
   box:ClearFocus() -- player pressed native Back
   click(box);PadChat_Toggle()
   assert(not focus,'highlighted Bag Search took keyboard focus')
  end
  assert(P.open and P.searchField.box==box,'failed to edit remaining panel')
  P:Close();focus=nil;mgr:FrameHidden(other)
 end
 for j=1,10 do tick() end
 assert(stack.currentCoreBindingActive and not nav.bindingActive and not mgr.isUIFocused)
 assert(not P.auctionSettleUntil and not P:AuctionReturning())
 assert(not P.open and P:GetText()=='old draft' and not P.browseKeys and Search.text=='')
 verifyNoDelivery()
end
print('PASS 60 delayed native window removals with 40 surviving bag/profession searches, no early overrides or deliveries')
""")
