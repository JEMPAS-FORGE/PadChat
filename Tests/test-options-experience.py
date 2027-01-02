from pathlib import Path
import sys,json
root=Path(__file__).resolve().parent.parent

from lupa.lua51 import LuaRuntime
def load_settings(before_addon=''):
    l=LuaRuntime(unpack_returned_tuples=True)
    fixture=(root/'Tests/Fixtures/options-runtime.lua').read_text(encoding='utf-8-sig')
    fixture=fixture.replace('name=name,scripts={},attrs={}','name=name,scripts={},attrs={},shown=true')
    fixture=fixture.replace("'SetJustifyH'", "'SetJustifyH','SetJustifyV'")
    l.execute(fixture)
    if before_addon:
        l.execute(before_addon)
    l.execute('function GetBindingAction() return "" end;reloads=0;function ReloadUI() reloads=reloads+1 end')
    addon=root/'PadChat'
    for line in (addon/'PadChat.toc').read_text(encoding='utf-8-sig').splitlines():
        if line.endswith('.lua'):l.execute((addon/line).read_text(encoding='utf-8-sig'),'PadChat',l.globals().P)
    return l

l=load_settings()
l.execute('''
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN');P:Open();P:SetText('preserved draft');P:ShowOptions()
assert(P.uxPage=='Controls' and P.optionsFrame:IsShown() and not P:UXDirty())
assert(#UISpecialFrames==0 and bindings.ESCAPE.owner==P.optionOwner)
P:UXSetPage('Basics');assert(P.uxActiveVoice:GetText():find('F9'))
P.db.voiceGuideStep=2;P:UXRefresh();assert(P.quickSetup.text:GetText():find('2 / 4'))
P.quickSetup.scripts.OnClick()
assert(P.db.voiceGuideStep==2 and P.uxPage=='Help' and P.voiceInfo:GetText()==P:VoiceGuideText())
P.db.voiceGuideStep=nil;P:UXSetPage('Basics')
P:NoteInput(false);P.quickGuide.scripts.OnClick()
assert(P.uxModalText:GetText():find('Enter finishes editing') and P.uxModalText:GetText():find('F9'))
P:UXDismissModal();P:NoteInput(true);P.quickGuide.scripts.OnClick()
assert(P.uxModalText:GetText():find('right stick'))
assert(P.uxModalTitle:GetText():find('first message'))
P:OptionsAction('activate');assert(P.uxModalText:GetText():find('Shopping List'))
P.uxModal.controls[2].scripts.OnClick();assert(P.uxModalText:GetText():find('Flips'))
P:OptionsAction('activate');assert(P.uxModalText:GetText():find('deposits'))
P:OptionsAction('activate');assert(not P.uxModal and not P:UXDirty() and P.uxPage=='Basics')
P:UXSetPage('Controls')
P.optionActions.ESCAPE.scripts.OnClick()
assert(not P.optionsFrame:IsShown() and not bindings.ESCAPE)
P:ShowOptions()
local function selected() return P.uxControls[P.uxIndex] end
-- Reach and traverse all three shortcut rows using only the D-pad.
P:OptionsAction('down');assert(selected()==P.optionKey)
P:OptionsAction('down');assert(selected()==P.voiceKey)
P:OptionsAction('right');assert(selected()==P.voicePad)
P:OptionsAction('right');assert(selected()==P.voicePadMod)
P:OptionsAction('down');assert(selected()==P.channelModifier)
P:OptionsAction('left');assert(selected()==P.channelButton)
P:OptionsAction('left');assert(selected()==P.channelKey)
P:OptionsAction('down');assert(selected()==P.channelMode)
assert(P.channelMode.text:GetText():match('On$'))
P:OptionsAction('activate');assert(P.pendingOptions.separateChannel and P.channelMode.text:GetText():match('Off$'))
P:OptionsAction('activate');assert(not P.pendingOptions.separateChannel and not P:UXDirty())
assert(P.bindingLabels:IsShown())
local saved=P.db.bindings.button
P.optionButton.scripts.OnClick();assert(P.uxModal.kind=='picker' and P.uxPicker.entries[1].value=='AUTO')
P:OptionsAction('down');P:OptionsAction('activate');assert(P.pendingOptions.button=='NONE' and P.db.bindings.button==saved and P:UXDirty())
P:UXSetPage('Voice');assert(P.pendingOptions.button=='NONE')
C_VoiceChat={GetAvailableInputDevices=function() local list={} for i=1,20 do list[#list+1]={displayName=string.format('Mic %02d',i),deviceID=tostring(i)} end return list end}
P.voiceMic.scripts.OnClick();assert(#P.uxPicker.entries==22)
P:OptionsAction('right');assert(P.uxPicker.selected==7);P:OptionsAction('down');P:OptionsAction('down');P:OptionsAction('activate')
assert(P.pendingVoice.mic=='Mic 07' and P.db.voiceOptions.mic=='@windows-default')
P.voiceMic.scripts.OnClick();assert(P.uxPicker.selected==9);P:OptionsAction('down');P:OptionsAction('close')
assert(P.pendingVoice.mic=='Mic 07')
-- Press and release must identify the same action even when rows are reused.
do
 local acted=0
 local function nextDialog()
  P:UXDialog('Different choice','Second prompt',{{'Apply',function()acted=acted+1 end}})
 end
 P:UXDialog('First choice','Initial prompt',{{'Continue',nextDialog}})
 local row=P.uxModal.controls[1]
 if row.scripts.OnMouseDown then row.scripts.OnMouseDown(row,'LeftButton') end
 P:UXAction('activate')
 assert(P.uxModal.controls[1]==row)
 row.scripts.OnClick(row,'LeftButton')
 assert(acted==0 and P.uxModal,'a held mouse click ran a different confirmation')
 row.scripts.OnMouseDown(row,'LeftButton');row.scripts.OnClick(row,'LeftButton')
 assert(acted==1 and not P.uxModal)
 P.voiceMic.scripts.OnClick()
 local mic=P.pendingVoice.mic
 local first=P.uxModal.controls[1]
 first.scripts.OnMouseDown(first,'LeftButton')
 P:OptionsAction('right');assert(P.uxModal.controls[1]==first)
 first.scripts.OnClick(first,'LeftButton')
 assert(P.uxPicker and P.pendingVoice.mic==mic)
 first.scripts.OnMouseDown(first,'LeftButton');first.scripts.OnLeave(first)
 first.scripts.OnClick(first,'LeftButton')
 assert(P.uxPicker and P.pendingVoice.mic==mic)
 P:UXAction('close')
end
-- A wide font and two identical device prefixes must not hide the actual choice.
do
 local proto=getmetatable(P.openBindingOwner).__index
 local old=proto.GetUnboundedStringWidth
 function proto:GetUnboundedStringWidth()
  local w=0
  for line in self:GetText():gmatch('[^\\n]+') do w=math.max(w,#line*9) end
  return w
 end
 local key,chan=P.pendingOptions.keyboard,P.pendingOptions.channelKey
 local mic,devices=P.pendingVoice.mic,C_VoiceChat.GetAvailableInputDevices
 local stem=string.rep('ÜSB conference audio • ',8)
 local first,second=stem..'device 01',stem..'device 02'
 C_VoiceChat.GetAvailableInputDevices=function()return {{displayName=first},{displayName=second}} end
 P.pendingVoice.mic=first;P:UXRefresh()
 local line=P.voiceMic.text
 assert(line:GetText():find('…') and line:GetText():find('device 01') and line:GetUnboundedStringWidth()<=line.w)
 assert(P:ShortcutHint(P.voiceMic):find(first,1,true))
 P.voiceMic.scripts.OnClick()
 local a,b=P.uxModal.controls[3],P.uxModal.controls[4]
 assert(a.currentLabel:IsShown() and a.text.w==575 and a.text:GetUnboundedStringWidth()<=575)
 assert(a.text:GetText():find('device 01') and b.text:GetText():find('device 02'))
 assert(a.text:GetText():gsub('Ü',''):gsub('…',''):gsub('•',''):find('[\\128-\\255]')==nil)
 b.scripts.OnClick()
 assert(P.pendingVoice.mic==second and P.db.voiceOptions.mic=='@windows-default')
 assert(P.voiceMic.text:GetText():find('device 02'))
 P:UXSetPage('Controls')
 P.pendingOptions.keyboard='CTRL-SHIFT-ALT-NUMPADMULTIPLY'
 P.pendingOptions.channelKey='CTRL-SHIFT-ALT-MOUSEWHEELDOWN'
 assert(P:ValidActionKey(P.pendingOptions.keyboard) and P:ValidActionKey(P.pendingOptions.channelKey))
 P:UXRefresh()
 assert(P.optionKey.text:GetText():find('Num MULTIPLY') and P.channelKey.text:GetText():find('Wheel down'))
 assert(P.optionKey.text:GetUnboundedStringWidth()<=P.optionKey.text.w)
 assert(P:ShortcutHint(P.optionKey):find(P.pendingOptions.keyboard,1,true))
 assert(P:ShortcutHint(P.channelKey):find(P.pendingOptions.channelKey,1,true))
 proto.GetUnboundedStringWidth=old
 P.pendingOptions.keyboard,P.pendingOptions.channelKey=key,chan
 P.pendingVoice.mic,C_VoiceChat.GetAvailableInputDevices=mic,devices
 P:UXSetPage('Voice')
 assert(P.voiceMic.text:GetText():find(mic,1,true))
end
P.voiceMic.scripts.OnClick();P.uxModal.controls[3].scripts.OnEnter();assert(P.uxPicker.selected==9)
P:OptionsAction('down');assert(P.uxPicker.selected==10);P:OptionsAction('close')
P:UXSetPage('Appearance');P.appearanceSize.scripts.OnClick();P:OptionsAction('down');P:OptionsAction('activate')
assert(P.pendingAppearance.size==20)
P.appearancePosition.scripts.OnClick();P:OptionsAction('down');P:OptionsAction('activate');assert(P.pendingAppearance.position=='CENTER')
P.appearanceSound.scripts.OnClick();assert(P.pendingAppearance.sound and not P:AppearanceSettings().sound)
P:UXClose();assert(P.uxModal.kind=='dialog' and P.uxModal.index==3 and reloads==0)
P:OptionsAction('activate');assert(not P.uxModal and P.optionsFrame:IsShown()) -- Stay
-- External Escape-like hide also protects edits.
P.optionsFrame:Hide();assert(P.optionsFrame:IsShown() and P.uxModal and P:UXDirty())
P:OptionsAction('close');assert(P:UXDirty())
-- Combat hide retains pending edits without protected binding writes.
combat=true;P.optionsFrame:Hide();assert(not P.optionsFrame:IsShown() and P.pendingAppearance.size==20);combat=false
P:ShowOptions();assert(P.pendingAppearance.size==20 and P.pendingVoice.mic=='Mic 07')
P.db.voiceGuideStep=3;P:UXSaveReload()
assert(not P.reloadPrompt and P.optionsFrame:IsShown() and not P:UXDirty() and P.voiceAwaitingSync)
assert(P.voiceSave.text:GetText()=='Saved' and P.voiceInfo:GetText():find('reload or logout'))
P.voiceSave.scripts.OnClick()
assert(not P.reloadPrompt and not P.uxModal)
P:UXClose()
assert(reloads==0 and P.db.appearanceWire=='PCA1;20;CENTER;1;1' and P.db.voiceGuideStep==4)
assert(P.db.voiceOptions.mic=='Mic 07' and P.db.bindings.button=='NONE' and P:GetText()=='preserved draft' and not P.optionsFrame:IsShown())
P:ShowOptions();assert(not P:UXDirty())
-- Saving while leaving honours the original destination. Voice-only edits
-- never rewrite override bindings or force an interface reload.
local applyVoice,applyOpen=P.ApplyVoiceBindings,P.ApplyOpenBindings
function P:ApplyVoiceBindings() error('unexpected rebinding') end
function P:ApplyOpenBindings() error('unexpected rebinding') end
P.pendingVoice.mic='Mic 08';P.pendingVoice.vocabulary='Druid, Thunder Bluff'
P.pendingAppearance.meter=false;P:UXClose();P.uxModal.index=1;P:OptionsAction('activate')
assert(not P.optionsFrame:IsShown() and not P.reloadPrompt and P.db.voiceOptions.mic=='Mic 08')
P.ApplyVoiceBindings=applyVoice;P.ApplyOpenBindings=applyOpen
P:ShowOptions();assert(P.pendingVoice.vocabulary=='Druid, Thunder Bluff' and not P.pendingAppearance.meter and not P:UXDirty())
assert(P:VoiceTestInstructions():find('reload or logout'))
P.pendingAppearance.size=24;P:UXClose();P.uxModal.index=2;P:OptionsAction('activate')
assert(not P.optionsFrame:IsShown() and P.db.appearance.size==20 and reloads==0)
-- Picker/dialog controls are pooled: repeated opens do not grow native frames.
P:ShowVoiceOptions();P.voiceMic.scripts.OnClick();P:OptionsAction('close');local count=#widgets
for i=1,40 do P.voiceMic.scripts.OnClick();P:OptionsAction('right');P:OptionsAction('close') end
assert(#widgets==count and #P.uxModalPool<=7)
-- Four-way movement never changes values, sends messages, or triggers reload.
for _,page in ipairs({'Controls','Voice','Appearance','Help'}) do
 P:UXSetPage(page)
 local current=P.pendingVoice.mic;local before=reloads
 for i=1,50 do P:OptionsAction(({'up','down','left','right'})[(i-1)%4+1]) end
 assert(P.pendingVoice.mic==current and reloads==before and not P.uxModal and not P.voiceCapture)
 for _,b in ipairs(P.uxControls) do local r=b.optionRect;assert(r.x+r.w<=780 and r.y+38<=550) end
end
-- Exercise the capture frame, including modifiers, a mouse binding, collision refusal and cancel.
P:UXSetPage('Controls');P.channelKey.scripts.OnClick();clock=clock+1
function IsControlKeyDown() return true end
P.voiceCaptureFrame.scripts.OnKeyDown(nil,'J')
assert(P.pendingOptions.channelKey=='CTRL-J' and not P.voiceCapture)
P:UXSetPage('Controls');P.optionKey.scripts.OnClick();clock=clock+1
P.voiceCaptureFrame.scripts.OnKeyDown(nil,'J')
assert(P.voiceCapture and P.pendingOptions.keyboard=='F9')
P.voiceCaptureFrame.scripts.OnMouseDown(nil,'Button4')
assert(P.pendingOptions.keyboard=='CTRL-BUTTON4' and not P.voiceCapture)
P.optionKey.scripts.OnClick();clock=clock+1;P.voiceCaptureFrame.scripts.OnKeyDown(nil,'ESCAPE')
assert(P.pendingOptions.keyboard=='CTRL-BUTTON4')
function IsControlKeyDown() return false end
P.pendingOptions.separateChannel=true;P.pendingOptions.button='PAD3';P.pendingOptions.modifier='NONE'
assert(P:UXSave());P:InitOptions();P:ApplyOpenBindings()
assert(P.db.bindings.keyboard=='CTRL-BUTTON4' and bindings['CTRL-J'].name=='PADCHAT_CHANNEL')
assert(bindings.PAD3.name=='PadChatToggle')
local oldMode=P.ControllerBindingMode
for _,mode in ipairs({'xbox','sony'}) do
 P.ControllerBindingMode=function() return mode end
 P.db.voiceOptions.pad='SHARE';P.db.voiceOptions.padMod='NONE';P:ApplyOpenBindings();P:ApplyVoiceBindings()
 local back=mode=='xbox' and 'PADBACK' or 'PADSOCIAL';assert(not bindings[back])
 P.db.bindings.separateChannel=false;P:ApplyOpenBindings();assert(bindings[back].name=='PadChatShare')
 P.db.bindings.separateChannel=true
end
P.ControllerBindingMode=oldMode
P:UXSetPage('Controls');P.channelKey.scripts.OnClick();clock=clock+1;P.voiceCaptureFrame.scripts.OnKeyDown(nil,'BACKSPACE')
assert(P.pendingOptions.channelKey=='NONE' and P:UXSave() and not bindings['CTRL-J'])
-- Voice capture remains isolated and cancellable.
P:UXSetPage('Controls');P.voiceKey.scripts.OnClick();assert(P.voiceCapture)
local index=P.uxIndex;P:OptionsAction('right');assert(P.voiceCapture and P.uxIndex==index)
P:OptionsAction('close');assert(not P.voiceCapture)
-- Probe v2 supplies Trade/whisper destinations without speech or sending.
P.uxAllowHide=true;P.optionsFrame:Hide();focus=nil
function GetChannelList() return 7,'Trade - City',false end
function GetChannelName(id) return id==7 and 7 or 0 end
P:RememberVoiceChannel('CHANNEL',7);P:PrepareVoiceProbe()
assert(P.pttBox:GetText()=='PCVQ2;'..P.voiceProbeToken..';NORMAL;%2F7;Trade',P.pttBox:GetText());P:PTTReleaseFocus()
P:RememberVoiceChannel('WHISPER','Friend-Realm');P:PrepareVoiceProbe()
assert(P.pttBox:GetText():find(';%%2Fw Friend%-Realm;Whisper Friend%-Realm$'));P:PTTReleaseFocus()
P:ShowVoiceOptions();P:UXSetPage('Help')
P:ShowVoiceDiagnostics();P:ShowConnections();assert(P.uxModalTitle:GetText()=='Connections')
P:ShowBlockSteps();assert(P.uxModalTitle:GetText()=='Last block' and reloads==0)
P:UXDismissModal();P.voiceRecover.scripts.OnClick();P:PrepareVoiceProbe()
assert(P.pttBox:GetText():find(';RECOVER;'))
local token=P.voiceProbeToken
P:ReadVoiceStatus('PCVRD1;999;0;do%20not%20accept');assert(P.voiceRecoveryRequested)
P:ReadVoiceStatus('PCVRD1;'..token..';1;Recovered%20words')
assert(not P.voiceRecoveryRequested and not focus and P.uxModalTitle:GetText()=='Recovered message')
assert(P.uxModalText:GetText():find('uncertain') and #sent==0)
P.uxModal.index=1;P:OptionsAction('activate')
assert(P.uxModalTitle:GetText()=='Replace your current draft?' and P:GetText()=='preserved draft')
P.uxModal.index=2;P:OptionsAction('activate')
assert(P.open and P:GetText()=='Recovered words' and #sent==0)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not P.bnKeyboardSend)
P:Close();P:ShowOptions();P:UXSetPage('Help')
P.buttonTest.scripts.OnClick()
function IsKeyDown(key) return key=='PADLTRIGGER' or key=='PADRSTICK' end
P.uxModalFrame.scripts.OnUpdate(nil,.05)
assert(P.uxModalText:GetText():find('L2 / LT + R3',1,true))
P:PrepareVoiceProbe();assert(P.pttBox:GetText():find(';NORMAL;;Controller',1,true));P:PTTReleaseFocus()
P:OptionsAction('close');assert(not P.testingButtons and not P.uxModalFrame.scripts.OnUpdate)
P.voiceDetails.scripts.OnClick()
assert(P.uxModalText:GetText():find('Last delivery',1,true) and not P.uxModalText:GetText():find('Recovered words',1,true))
P:OptionsAction('close')
assert(#sent==0)
''')

# First connection when WoW still owns a menu, plus hotplug while editing.
start_settings = load_settings()
start_settings.execute("""
local vendor=1118
C_GamePad=C_GamePad or {}
function C_GamePad.GetAllDeviceIDs() return {1} end
function C_GamePad.GetDeviceRawState() return {vendorID=vendor,productID=654} end
local native=P.NativeMenuOpen
function P:NativeMenuOpen() return true end
P:InitDB()
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
assert(not P.db.controllerSetupSeen and not (P.optionsFrame and P.optionsFrame:IsShown()),'setup unavailable at login')
P.NativeMenuOpen=native
for _,field in ipairs({'bankOpen','auctionOpen','tradeOpen','professionOpen','directVoicePending','vendorOpen'}) do
 P[field]=true;P:ControllerOnboarding();P[field]=nil
 assert(not P.db.controllerSetupSeen and not (P.optionsFrame and P.optionsFrame:IsShown()),field)
end
P:ShowOptions(true);P.pendingAppearance.battery='Off'
P:QuickGuide(2)
local modal=P.uxModal
P:ControllerOnboarding()
assert(P.pendingAppearance.battery=='Off' and P.uxModal==modal and not P.db.controllerSetupSeen)
P:UXDismissModal();P.pendingAppearance=P:AppearanceSettings();P:UXClose()
P:ControllerOnboarding()
assert(P.db.controllerSetupSeen and P.uxPage=='Basics' and P.uxModal)
assert(P.uxModalTitle:GetText():find('controller') and P.uxModal.index==1)
P:OptionsAction('right');P:OptionsAction('right');P:OptionsAction('activate')
assert(P.testingButtons and not P:UXDirty())
P:OptionsAction('close');assert(not P.testingButtons and not P:UXDirty())
P:WelcomeController()
P:OptionsAction('activate')
assert(P.uxPicker and P.uxModalTitle:GetText():find('Open PadChat'))
P:OptionsAction('close')
assert(not P:UXDirty() and P.db.bindings.button=='AUTO')
P:UXClose();P:ControllerOnboarding();assert(not P.optionsFrame:IsShown())
P:Open();P:SetText('Unsent draft');P:ShowOptions(true)
P:NoteInput(true)
P:QuickGuide()
assert(P.uxModalText:GetText():find('Set buttons') and not P.uxModalText:GetText():find('F9'))
local dialog=P.uxModal
P:NoteInput(false);P:SettingsInputHints()
assert(P.uxModal==dialog and P.uxModalText:GetText():find('F9') and P.uxModalText:GetText():find('Enter finishes editing'))
P:NoteInput(true);P:SettingsInputHints()
assert(P.uxModal==dialog and P.uxModalText:GetText():find('right stick'))
P.uxModal.controls[2].scripts.OnClick()
assert(P.uxPicker and P.uxModalTitle:GetText():find('Open PadChat'))
P:OptionsAction('close')
vendor=1356
P.db.bindings.keyboard='CTRL--';P:UXRefresh();P:QuickGuide()
assert(P.uxModalText:GetText():find('Touchpad') and not P.uxModalText:GetText():find('|',1,true))
assert(not P.uxActiveVoice:GetText():find('|',1,true))
P:NoteInput(false);P:SettingsInputHints()
assert(P.uxModalText:GetText():find('CTRL + -',1,true))
P.db.bindings.keyboard='NONE';P.db.bindings.button='NONE'
P:QuickGuide()
assert(P.uxModalText:GetText():find('minimap') and not P.uxModalText:GetText():find('NONE'))
vendor=1118
P.db.bindings.button='PADLSTICK';P.db.bindings.modifier='PADLTRIGGER'
P.pendingAppearance.releaseWheel=false
P:NoteInput(true);P:QuickGuide()
assert(P.uxModalText:GetText():find('LT + left stick',1,true) and P.uxModalText:GetText():find('press A',1,true))
assert(not P.uxModalText:GetText():find('Cross') and not P.uxModalText:GetText():find('L2'))
for i=2,4 do
 P:OptionsAction('activate');assert(P.uxModalTitle:GetText():find(i..' / 4'))
end
P:OptionsAction('activate')
assert(not P.uxModal and P:GetText()=='Unsent draft' and reloads==0 and #sent==0)
""")

wizard = load_settings()
wizard.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('guide draft');P:ShowOptions(true)
P:QuickGuide()
for _,b in ipairs(P.uxModal.controls) do if b.text:GetText()=='Voice help' then b.scripts.OnClick();break end end
assert(P.uxModalTitle:GetText():find('voice typing') and P.uxModalText:GetText():find('Clipboard'))
P:OptionsAction('right');P:OptionsAction('activate')
assert(P.uxPage=='Voice' and P.uxControls[P.uxIndex]==P.quickTest and not P.voiceCheckDeadline)
P:UXSetPage('Basics');P.quickSetup.scripts.OnClick()
assert(P.db.voiceGuideStep==1 and P.quickSetup.text:GetText():find('1 / 4'))
P:OptionsAction('activate')
assert(P.db.voiceGuideStep==2)
P.pendingOptions.keyboard=P:VoiceBindingKey(P.pendingVoice)
P:NextVoiceGuide()
assert(P.db.voiceGuideStep==2 and P.voiceInfo:GetText():find('different shortcuts'))
P.pendingOptions.keyboard=P.db.bindings.keyboard
P:NextVoiceGuide()
assert(P.db.voiceGuideStep==3 and P.voiceSave.text:GetText()=='Save')
assert(P.voiceInfo:GetText():find('Save') and P.quickSetup.text:GetText():find('3 / 4'))
assert(P.uxControls[P.uxIndex]==P.voiceSave and not P.voiceCheckDeadline)
P:PreviousVoiceGuide()
assert(P.db.voiceGuideStep==2 and P.voiceSave.text:GetText()=='Saved')
P:WriteVoiceWire(P.db.voiceOptions)
P:NextVoiceGuide()
assert(P.db.voiceGuideStep==3 and P.voiceSave.text:GetText()=='Save')
P:PreviousVoiceGuide()
P.voiceAwaitingSync=nil -- simulate reopening WoW with identical saved values
P.pendingVoice.enabled=false
P:NextVoiceGuide()
assert(P.db.voiceGuideStep==2 and P.voiceInfo:GetText():find('Turn on Voice'))
P.pendingVoice.enabled=true
P:NextVoiceGuide()
assert(P.db.voiceGuideStep==4 and P.voiceSave.text:GetText()=='Saved')
assert(P.voiceInfo:GetText():find('Setup 4/4'))
P:UXSetPage('Basics');P.quickSetup.scripts.OnClick()
assert(P.uxControls[P.uxIndex]==P.voiceTest and not P.voiceCheckDeadline)
P:VoiceGuideChecked('test','hello')
assert(not P.db.voiceGuideStep and P.quickSetup.text:GetText()=='Guided voice setup')
assert(P:GetText()=='guide draft' and #sent==0 and reloads==0)
for _,v in ipairs({'bad',0,2.1,5,true,{}}) do
 P.db.voiceGuideStep=v;P:InitVoiceOptions();P:UXRefresh()
 assert(not P.db.voiceGuideStep)
end
""")
report={'passed':True,'actualTocLoaded':True,'checks':['five settings pages and a unified shortcut grid with preserved pending edits','controller setup deferred around occupied interfaces and hotplug','input-specific guide and saved voice setup with no forced reload','finite lists, current selection, paging and cancellation','Save/Discard/Stay including external hide and combat suspension','appearance wire and saved voice migration','bounded modal frame pool','200 navigation actions without setting changes','PTT capture isolation','bounded v2 Trade/whisper probe','explicit recovery, wrong-token rejection, uncertainty and editable draft without sending'],
        'liveVerified':False,'gameInput':False,'audioCaptured':False}
(root/'ADDON-REPORT.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print(json.dumps(report,indent=2))
