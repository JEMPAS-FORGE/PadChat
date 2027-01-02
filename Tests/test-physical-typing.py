"""Offline WoW UI events only. No device input, real chats or game process."""
from pathlib import Path
src=Path(__file__).with_name('test-review.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for source in (local,):')[0],env)
lua=env['load_addon'](env['local'])
lua.execute(r'''
local owner=P.openBindingOwner
local function event(...) owner.scripts.OnEvent(owner,...) end
local function click(b,button) b.scripts.OnClick(b,button or 'LeftButton') end
assert(not C_GamePad and not focus and bindings.F9)
click(widgets[bindings.F9.name])
assert(P.open and not focus and P.typeButton.shown and not P.typeBox.shown)
assert(P.audience:IsShown() and P.channelBar:IsShown())
local b=P.typeBox
function b:GetCursorPosition() return self.cursor end
function b:SetCursorPosition(n) self.cursor=n end
function b:IsMouseOver() return self.over end
function b:ClearFocus()
 if focus==self then focus=nil;self.scripts.OnEditFocusLost(self) end
end
function b:SetText(text) self.text=text;self.cursor=#text;self.scripts.OnTextChanged(self,false) end
local function change(text,pos)
 b.text=text;b.cursor=pos or #text;b.scripts.OnTextChanged(b,true)
end
local function start()
 click(P.typeButton)
 assert(focus==b and b.shown and not P.preview.shown and not P.audience:IsShown() and b.text==P:GetText())
end
start()
change('Hi');change('Hi café');change('Hi there café',8)
for i=1,6 do
 event('GAME_PAD_ACTIVE_CHANGED',true)
 assert(focus==b and P.physicalTyping and P.hintPad==false and b.cursor==8)
 event('GAME_PAD_ACTIVE_CHANGED',false)
end
assert(P:GetText()=='Hi there café' and P.model.pos==8 and P.db.draft==P:GetText())
assert(P.draftMeter:IsShown() and P.draftMeter.text=='14 / 220 bytes' and P.destinationButton.plate:IsShown())
P:PrepareVoiceProbe();assert(focus==b and not P.voiceProbeToken and not P:CanDictateToField(b))
b.scripts.OnEnterPressed(b)
assert(not focus and not b.shown and P.preview.shown and P.open and not P.keyboardDispatch and #sent==0)
start();assert(b.cursor==8)
change('Hi café',2);b.cursor=3
click(P.keys[2][1]);assert(not focus and P:GetText()=='Hi qcafé',P:GetText())
click(P.closeButton);assert(not P.open and not bindings.ESCAPE and not focus)
print('PASS F9, no auto-focus, UTF-8, mouse and keyboard caret handoff, Enter, Close')
P:SetText('');P:RememberVoiceChannel('WHISPER','Friend-Realm')
SlashCmdList.PADCHAT('type');assert(focus==b)
change('hello')
for _,bad in ipairs({'a|b','a\nb','a\tb','PCVD1;7;abc',string.rep('é',111)}) do
 change(bad);assert(P:GetText()=='hello' and b.text=='hello' and not P.keyboardDispatch)
end
change(string.rep('é',109)..'a')
assert(P.draftMeter.text=='1 byte left' and P.draftMeter.fill.w<128)
change(string.rep('é',110));assert(#P:GetText()==220)
assert(P.draftMeter.text=='Limit reached' and P.draftMeter.fill.w==128)
change('private');P.sendButton.scripts.PreClick()
assert(not focus and P.sendButton.attrs.macrotext=='/w Friend-Realm private')
P.sendButton.scripts.PostClick()
assert(P:GetText()=='private' and #sent==0)
start();P:RememberVoiceChannel('SAY');change('not public')
assert(P:GetText()=='private' and not focus)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not P.keyboardDispatch)
P:RememberVoiceChannel('WHISPER','Friend-Realm');P:Refresh()
start();b.scripts.OnEscapePressed(b)
assert(not P.open and not focus and P.db.draft=='private' and not bindings.ESCAPE)
print('PASS slash entry, byte limit, invalid paste, explicit whisper Send, route change, Escape')
Minimap=CreateFrame('Frame','Minimap');P:InitMinimapButton()
click(P.minimapButton,'RightButton');assert(P.open and not focus)
start();b.over=true;event('GLOBAL_MOUSE_DOWN','LeftButton');assert(focus==b)
b.over=false;event('GLOBAL_MOUSE_DOWN','LeftButton');assert(not focus and P.open)
start();click(P.destinationButton);assert(not focus and P.tool and not P.typeButton.shown)
assert(not P.draftMeter:IsShown() and not P.draftMeter.fill:IsShown() and not P.destinationButton.plate:IsShown())
P:CloseTools();start();event('GAME_PAD_ACTIVE_CHANGED',true)
assert(not focus and P.open);event('GAME_PAD_ACTIVE_CHANGED',false)
start();local foreign=CreateFrame('EditBox','Foreign')
foreign:SetFocus();b.scripts.OnEditFocusLost(b)
assert(focus==foreign and not P.physicalTyping and not b.shown)
click(P.typeButton);P:PrepareSend();assert(focus==foreign and P.sendButton.attrs.macrotext=='')
P:Close();SlashCmdList.PADCHAT('type');assert(focus==foreign and not P.open)
foreign:ClearFocus();click(P.minimapButton,'RightButton');start()
combat=true;event('PLAYER_REGEN_DISABLED')
assert(not P.open and not focus and not b.shown and P.db.draft=='private' and not P.physicalTyping)
combat=false;event('PLAYER_REGEN_ENABLED');assert(not focus and #sent==0)
if not P.open then P:Open() end
start();P.frame:Hide();assert(not focus and not P.open and not bindings.ESCAPE)
print('PASS minimap, outside click, wheel, gamepad switch, external focus, combat, frame hide')
P:SetText('');P:RememberVoiceChannel('SAY')
local native=CreateFrame('EditBox','ChatFrame1EditBox')
native.chatFrame={editBox=native,ClearGamepadFocus=function() error('No native focus transfers') end}
function native:GetChatType() return 'WHISPER' end
function native:GetTellTarget() return 'Stranger-Realm' end
function native:IsVisible() return true end
function native:IsEnabled() return true end
function native:IsObjectType(k) return k=='EditBox' end
function native:IsProtected() return false end
function native:IsPassword() return false end
function native:GetCursorPosition() return 0 end
function native:Insert() error('No writing into native chat') end
native:SetText('');native:SetFocus();nativeChat=native
click(widgets[bindings.F9.name])
assert(not P.open and focus==native and P.pendingNativeWhisper)
native:ClearFocus();nativeChat=nil
clock=clock+1
click(P.minimapButton,'RightButton')
assert(P.tool and P.tool.title=='Confirm whisper' and not P.typeButton.shown)
click(P.toolButtons[1])
assert(P:VoiceDestination()=='/w Stranger-Realm' and not P.pendingNativeWhisper)
start();change('hi there');b.scripts.OnEnterPressed(b)
assert(not focus and not P.keyboardDispatch and #sent==0)
P.sendButton.scripts.PreClick()
assert(P.sendButton.attrs.macrotext=='/w Stranger-Realm hi there')
P.sendButton.scripts.PostClick();P:Close()
print('PASS stranger whisper, original WoW focus, mouse recipient confirmation, manual Send')
for i=1,60 do
 clock=clock+1
 click(widgets[bindings.F9.name]);start();change('draft '..i)
 if i%3==0 then click(P.closeButton)
 elseif i%3==1 then b.scripts.OnEscapePressed(b)
 else click(P.minimapButton,'RightButton') end
 assert(not P.open and not focus and not b.shown and not P.physicalTyping)
 assert(P:GetText()=='draft '..i and not bindings.ESCAPE and not bindings.PAD1 and #sent==0)
end
print('PASS 60 repeated open, type and close cycles without leftover focus or bindings')
''')
