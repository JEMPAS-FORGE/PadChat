from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],env)
l=env['lua']
l.execute("""
function recipient(text)
 local b=native(text);b.limit=77
 function b:ClearFocus() switch(nil) end
 function b:IsMultiLine() return false end
 SendMailNameEditBox=b
 SendMailFrame={NameEditBox=b,IsVisible=function() return true end}
 return b
end
function SendMail() error('must never send mail') end
local pad={buttons={true,false}}
C_GamePad={GetActiveDeviceID=function() return 5 end,GetDeviceMappedState=function() return pad end,
 ButtonBindingToIndex=function(k) return ({PADLTRIGGER=0,PADBACK=1})[k] end}
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
function GetCVar(key) return key=='GamePadEmulateShift' and 'PADLTRIGGER' or 'NONE' end
P:ApplyOpenBindings();assert(bindings['SHIFT-PADBACK'].name=='PadChatOpenTouch' and not bindings.PADBACK)
P:PollOpeningChord(.04)
local hit=widgets.PadChatOpenTouch.scripts.OnClick
hit(nil,'LeftButton',false);assert(not P.open)
hit(nil,'LeftButton',true);assert(P.open)
pad.buttons[2]=true;P:PollOpeningChord(.04);assert(P.open)
pad.buttons[2]=false;P:PollOpeningChord(.04);P:Close()
pad.buttons[1]=false;hit(nil,'LeftButton',true);assert(not P.open)
C_GamePad=nil
P:SetText('keep chat');b=recipient('');b:SetFocus();P:Open()
assert(P.searchField.kind=='recipient' and P.model.rows[5][5].label=='Set To')
P.model.row=2;P.model.col=1;P:Act('select');assert(P:GetText()=='q')
P:SetText('Écho-Realm');P:PrepareSend();assert(not P.justSent and not P:BuildMacroText())
P.model.row=5;P.model.col=5;P:Act('select')
assert(b.text=='Écho-Realm' and not P.open and P:GetText()=='keep chat')
P:Open();assert(not P.searchField and P.model.rows[5][4].action=='mailTo')
P.model.row=5;P.model.col=4;P:Act('select')
assert(P.searchField.box==b);P:SetText('Other');P:Act('close');assert(b.text=='Écho-Realm')
b=recipient('');b:SetFocus();P:Open()
C_FriendList={GetNumFriends=function() return 1 end,GetFriendInfoByIndex=function() return {name='Friend-Realm',connected=false} end}
P:Act('suggest');assert(P.tool);P:Act('select');assert(P:GetText()=='Friend-Realm' and b.text=='')
local setter=b.SetText
function b:SetText() end
assert(not P:ApplySearchField() and P.open and P:GetText()=='Friend-Realm')
b.SetText=setter;P.applySearchButton.scripts.OnClick()
assert(b.text=='Friend-Realm' and not P.open)
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={GetCurrentButton=function() return b end}
P:Open();assert(P.searchField.kind=='recipient');P:SetText('Test');b:SetText('Changed')
P:ApplySearchField();assert(b.text=='Changed' and not P.open)
P:Open();P:SetText('Test');P.openBindingOwner.scripts.OnEvent(nil,'MAIL_CLOSED')
assert(not P.open and b.text=='Changed')
SmartNavigation=nil;GamepadMode=nil
b=recipient('');b.protected=true;b:SetFocus();P:Open();assert(not P.open and not P:CanDictateToField(b))
function startMail(current)
 b=recipient(current);b:SetFocus();P:PollOpeningChord(.04);b.keys.OnKeyDown(b,'F2')
 assert(P.searchField and P.searchField.box==b and P.voiceProbeMarker:find('%%2Fsearch'))
 local token=P.voiceProbeToken;P:ReadVoiceStatus('PCVS1;'..token..';ready;0;')
end
function prepare()
 P:PreparePTT();return P.pttBox:GetText()
end
startMail('')
""")
stage=env['stage']
stage('Example.')
l.execute("""P:CommitDirectVoice();P:PTTReleaseFocus()
assert(b.text=='Example' and not P.open and P:GetText()=='keep chat')
startMail('Existing')""")
stage('Alt.')
l.execute("""P:CommitDirectVoice();P:PTTReleaseFocus()
assert(b.text=='Existing' and P.open and P:GetText()=='Alt')
assert(P:ApplySearchField() and b.text=='Alt')
startMail('')""")
stage('Mistake.')
l.execute("""b:SetText('New');P:CommitDirectVoice();P:PTTReleaseFocus();assert(b.text=='New')
P:Close();assert(P:GetText()=='keep chat' and #deliveries==0)""")
print('PASS mail To keyboard, simulated voice packets, selection, retry, focus, stale input, no chat or mail')
