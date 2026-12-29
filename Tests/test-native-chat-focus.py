"""Replay a native chat focus handoff. No real input, chat, account or device."""
from pathlib import Path
src = Path(__file__).with_name("test-focused-field.py")
g = {"__file__":str(src)}
exec(compile(src.read_text(encoding="utf8").split("for setup, words, expected in")[0],str(src),"exec"),g)
lua = g["lua"]
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={bindingActive=true}
local prior=switch
local transfers=0
function switch(nextBox)
 if focus and focus~=nextBox and focus.chatFrame then transfers=transfers+1 end
 prior(nextBox)
end
local function editor(kind,text)
 local b=whisper(false)
 b.kind=kind;b.target=kind=='BN_WHISPER' and 'Example#0000' or 'Other-Realm'
 b:SetText(text)
 function b:GetName() return 'ChatFrame1EditBox' end
 function b:ClearFocus() switch(nil) end
 function b.chatFrame:ClearGamepadFocus() error('addon must not call native focus APIs') end
 nativeChat=b;b:SetFocus()
 return b
end
for _,kind in ipairs({'WHISPER','BN_WHISPER','SAY'}) do
 for _,text in ipairs({'','unsent draft'}) do
  local b=editor(kind,text)
  if kind=='WHISPER' then ChatFrameUtil.SendTell(b.target) end
  local target=b.target
  local function verify(where)
   assert(transfers==0 and focus==b,where..' moved native focus')
   assert(not P.open and not P.voiceField and not P.voiceProbeToken and not P.directVoiceToken,where)
   assert(b.text==text and b.target==target and b.kind==kind and #deliveries==0,where)
  end
  P:PollOpeningChord(.05);verify('poll')
  PadChat_Toggle();verify('toggle')
  P:PrepareVoiceProbe();verify('probe')
  P:PreparePTT();verify('delivery')
  P:ReturnPTTToGame();verify('return')
  assert(not P:BeginVoiceField(b));verify('field')
  prior(nil);nativeChat=nil
 end
end
P:RememberVoiceChannel('SAY');P.conversations=nil;P:SetText('')
local b=editor('WHISPER','')
ChatFrameUtil.SendTell(b.target);PadChat_Toggle()
assert(P:VoiceDestination()=='/s' and focus==b and not P.open)
prior(nil);nativeChat=nil;GamepadMode.FrameControlsManager.isUIFocused=false;SmartNavigation.bindingActive=false
assert(not P:VoiceTransportDestination(),'dropped whisper routed to previous public channel')
P:PreparePTT();assert(not P.directVoiceToken);P:PTTReleaseFocus()
PadChat_Toggle();assert(P.open and P.tool and P.tool.title=='Confirm whisper')
P:ChooseRoute('BN_WHISPER',99999)
assert(P.pendingNativeWhisper and not P:VoiceTransportDestination())
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:Act('select');assert(P:VoiceDestination()=='/w Other-Realm' and #deliveries==0)
P:Close()
assert(P:VoiceTransportDestination()=='/w Other-Realm')
print('PASS native focus retained, six editor cases, explicit recipient confirmation and no automatic send')
-- Simulate the recorded downstream refusal independently of its unknown trigger.
-- Don't silence it, force focus, or send on a blocked path.
local owner=P.openBindingOwner
P.nativeIsolation=true
function debugstack()
 return '/PadChat/Events.lua:1 /InputBindingManager.lua:42 /InputBindingManager.lua:38 /InputBindingManager.lua:190 '..
 '/MainActionBarFrame.lua:373 /MainActionBarFrame.lua:57 /MainActionBarFrame.lua:41 '..
 '/FrameControlsManager.lua:122 /FrameControlsManager.lua:114 /FrameControlsManager.lua:549 '..
 '/InputFunctionBinding.lua:31 /InputFunctionBinding.lua:28'
end
for i=1,25 do
 owner.scripts.OnEvent(owner,'ADDON_ACTION_FORBIDDEN','PadChat','SetPreferredGamepadInteractTarget()')
end
assert(P.tvActionFailed and not P.keyboardBindingsActive and not P.open and #deliveries==0)
assert(P.db.lastBlockedSource:find('InputFunctionBinding:31 InputFunctionBinding:28',1,true))
print('PASS repeated protected actions still fail closed')
""")
