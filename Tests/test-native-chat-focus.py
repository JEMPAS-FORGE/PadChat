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
""")
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local sentBefore=#sent
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={bindingActive=true}
P:NoteInput(true)
local function boxWith(kind,target,text)
 local b=whisper(false);b.kind=kind;b.target=target;b:SetText(text)
 function b:GetName() return 'ChatFrame1EditBox' end
 function b:ClearFocus() error('do not touch focus') end
 function b.chatFrame:ClearGamepadFocus() error('no gamepad focus change') end
 nativeChat=b;b:SetFocus()
 return b
end
local function leave()
 switch(nil);nativeChat=nil
 GamepadMode.FrameControlsManager.isUIFocused=false; SmartNavigation.bindingActive=false
end
local function step(n) clock=clock+(n or .21);P.openBindingOwner.scripts.OnUpdate(P.openBindingOwner,n or .21) end
SLASH_WHISPER1='/w'
function RegionalUniqueNamesEnabled() return true end
local menu=false
local original=P.NativeMenuOpen
function P:NativeMenuOpen() return menu or original(self) end
for _,mode in ipairs({'request','prefix','menu','late typing','changed','other box','combat','blocked','timeout','pause','cancel','late target','last key'}) do
 P:RememberVoiceChannel('SAY');P.conversations=nil;P:SetText('');P:NoteInput(true)
 local name='First Last'
 local prefix=mode=='prefix'
 local b=boxWith(prefix and 'SAY' or 'WHISPER',prefix and '' or name,prefix and '/w First Last ' or '')
 menu=mode=='menu'
 if mode=='request' then PadChat_Toggle() else ChatFrameUtil.SendTell(name) end
 if menu then assert(P.menuTell and not P.open);step();menu=false;step();step() end
 assert(not P.open and P.tellHandoff and focus==b,mode)
 step();assert(focus==b and not P.open and P:VoiceDestination()=='/s')
 if mode=='late typing' then b:SetText('private');step()
 elseif mode=='changed' then b.target='Other Player';step()
 elseif mode=='other box' then switch({});step()
 elseif mode=='combat' then combat=true;step();combat=false
 elseif mode=='blocked' then P.tvActionFailed=true;step();P.tvActionFailed=nil
 elseif mode=='timeout' then clock=clock+13;step() end
 leave()
 if mode=='late target' then b.target='Different Name';b.kind='WHISPER'
 elseif mode=='last key' then b:SetText('unsent') end
 if mode=='pause' then
  GamepadSharedUtility={InputBindingManager={currentCoreBindingActive=false,bindingSetStack={}}}
  step();step();step();assert(not P.open);GamepadSharedUtility=nil
 end
 step();assert(not P.open)
 step();step()
 if mode=='request' or mode=='prefix' or mode=='menu' or mode=='pause' or mode=='cancel' then
  assert(P.open and P.tool and P.tool.title=='Confirm whisper' and P.tool.items[1].label=='Whisper First Last',mode)
  P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
  if mode=='cancel' then
   P:Act('close');assert(not P.open and P:VoiceDestination()=='/s')
   P:Open();P:SetText('avoid public');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
  else
   P:Act('select');assert(P:VoiceDestination()=='/w First-Last' and not P.tool)
  end
  P:Close()
 else assert(not P.open and not P.tellHandoff and P:VoiceDestination()=='/s',mode) end
end
print('PASS 13 native whisper handoff cases without a native focus write')

-- A mouse click, a controller and a native editor opened without SendTell
-- must all reach an addressed draft. The protected editor itself never moves.
for _,mode in ipairs({'mouse','pad','probe','ReplyTell','ReplyTell2','cancel','expired','switched'}) do
 P:RememberVoiceChannel('YELL');P.conversations=nil;P:SetText('');P:NoteInput(mode=='pad')
 local b=boxWith('WHISPER','Original Onme','')
 if mode=='probe' then P:PrepareVoiceProbe()
 elseif mode:match('^ReplyTell') then ChatFrameUtil[mode]()
 else ChatFrameUtil.SendTell(b.target) end
 assert(P.tellHandoff and focus==b and not P.voiceProbeToken and not P.open,mode)
 step();leave();step();step();step()
 assert(P.open and P.tool and P.tool.title=='Confirm whisper' and P.pendingNativeWhisper,mode)
 P:RememberIncomingVoiceWhisper('Second Onme','WHISPER',nil,'hello')
 if mode=='cancel' then P.tool.index=2
 elseif mode=='expired' then clock=clock+61
 elseif mode=='switched' then P.recentTell={name='Second Onme',at=clock} end
 P:PrepareVoiceProbe()
 local marker=P.pttBox:GetText()
 assert(marker:match('^PCVQ2;') and focus==P.pttBox and #sent==sentBefore and #deliveries==0,mode)
 if mode=='cancel' or mode=='expired' or mode=='switched' then
  assert(marker:match(';NORMAL;;') and not P.voiceDraft and P.tool and P.pendingNativeWhisper,mode)
  P:PTTReleaseFocus()
 else
  assert(marker:find('%%2Fsearch ') and P.voiceDraft and P.voiceDraft.command=='/w Original-Onme',marker)
  assert(not P.tool and not P.pendingNativeWhisper and P:VoiceDestination()=='/w Original-Onme')
  P:PTTReleaseFocus();P:PreparePTT()
  assert(P.pttBox:GetText():find('/search ',1,true) and #deliveries==0)
  P:AbortDirectVoice()
 end
 P:Close()
end
print('PASS mouse, controller and native probe handoffs, Cancel, expired and changed recipients')

assert(#sent==sentBefore and #deliveries==0)
P:RememberVoiceChannel('SAY');P:SetText('');P:Open();P:Recipients('Whisper')
assert(P.tool.title=='Whisper')
P.db.detailDisabled=nil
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
assert(P.db.firstBlocks[1].whisperStage=='picker' and P.db.lastBlockedWhisperStage=='picker')
assert(P.db.firstBlocks[1].build=='0.2.4-beta.6')
assert(P.db.lastBlockedSource:find('InputFunctionBinding:31 InputFunctionBinding:28',1,true))
print('PASS repeated protected actions still fail closed')
""")
