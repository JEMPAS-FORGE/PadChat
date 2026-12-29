"""Observe native deactivation with and without a previously cancelled reload dialog."""
from pathlib import Path
src=Path(__file__).with_name('test-forever-navigation.py')
env={'__file__':str(src)}
exec(compile(src.read_text().split("stage('cases')")[0],str(src),'exec'),env)
env['lua'].execute("""
local deactivations,empty,core,observed,overrides=0,0,0,0,0
local saved=GamepadMode.DeactivateBindingGroup
function GamepadMode.DeactivateBindingGroup(group)
 local result=saved(group)
 if group==nav.navigationBindings then
  deactivations=deactivations+1
  if not nav.activeInfo then empty=empty+1 end
  if stack.currentCoreBindingActive then core=core+1 end
  assert(nav.bindingActive and P:AuctionBindingBusy(true))
 end
 return result
end
local watch=false
local function wrap(fn)
 return function(owner,...)
  if watch and owner~=UIParent then overrides=overrides+1 end
  return fn(owner,...)
 end
end
ClearOverrideBindings=wrap(ClearOverrideBindings)
SetOverrideBinding=wrap(SetOverrideBinding)
SetOverrideBindingClick=wrap(SetOverrideBindingClick)
local function busy(on)
 if on and watch then
  observed=observed+1
  assert(P:AuctionBindingBusy(true))
 end
end
stack:BindToCoreBindingActive(busy)
P:RememberVoiceChannel('SAY')
for i=1,60 do
 if i==31 then
  assert(P:ShowReloadPrompt())
  P.reloadPrompt.cancel.scripts.OnClick()
 end
 P.nativeIsolation=i%2==1
 AH.hidden=false
 visitAuction('SHOW');mgr:FrameShown(AH);click(Search)
 watch=true
 if i%3==0 then
  event('GAME_PAD_ACTIVE_CHANGED',false)
  event('GAME_PAD_ACTIVE_CHANGED',true)
 end
 AH.hidden=true
 -- HIDE can precede CLOSE. A new shortcut has no valid auction editor.
 PadChat_Toggle();assert(not P.open)
 P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
 assert(not P.pttBox:IsShown() and not P.directVoiceToken)
 P:AbortDirectVoice()
 visitAuction('CLOSED')
 for j=1,9 do tick() end
 combat=true;event('PLAYER_REGEN_DISABLED')
 combat=false;event('PLAYER_REGEN_ENABLED')
 mgr:FrameHidden(AH)
 watch=false
 for j=1,12 do tick() end
 assert(not P:AuctionReturning() and not P.tradeBindingPending and not P.auctionSettleUntil)
 assert(not nav.bindingActive and stack.currentCoreBindingActive and not mgr.isUIFocused)
end
assert(deactivations==60 and observed==60 and overrides==0)
assert(P:GetText()=='old draft' and Search.text=='')
verifyNoDelivery()
print('PASS native close and combat returns, deactivations, empty focus, core on removal, listener calls, overrides',deactivations,empty,core,observed,overrides)
""")
