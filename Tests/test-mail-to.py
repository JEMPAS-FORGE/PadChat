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
hit(nil,'LeftButton',true);assert(not P.open and P.wheelHold.tapWheel)
pad.buttons[2]=true;P:PollOpeningChord(.04);assert(not P.open)
pad.buttons[2]=false;P:PollOpeningChord(.04);assert(P.tool.items.chatWheel);P:Close()
pad.buttons[1]=false;hit(nil,'LeftButton',true);assert(not P.open)
C_GamePad=nil
P:SetText('keep chat');b=recipient('');b:SetFocus();P:Open()
assert(P.searchField.kind=='recipient' and P.model.rows[5][5].label=='Set To')
assert(P.keys[5][5].text:GetText()=='Set To' and not P.keys[5][5].shortcut and P.hint2:GetText():find('  Set To|r',1,true))
P.model.row=2;P.model.col=1;P:Act('select');assert(P:GetText()=='q')
P.model.row=1;P.model.col=3;P:Act('select')
assert(P:GetText()=='q-' and b.text=='' and P.model.row==2 and P.model.col==1)
P:Act('shift');P:Act('select');assert(P:GetText()=='q-Q' and b.text=='')
P:SetText('Écho-Realm');P:PrepareSend();assert(not P.justSent and not P:BuildMacroText())
P.model.row=5;P.model.col=5;P:Act('select')
assert(b.text=='Écho-Realm' and not P.open and P:GetText()=='keep chat')
P:Open();assert(not P.searchField and P.model.rows[5][4].action=='mailTo')
P.model.row=5;P.model.col=6;P:Refresh()
assert(P.model.col==6 and P.model.rows[5][6].action=='edit')
P.model.row=5;P.model.col=4;P:Act('select')
assert(P.searchField.box==b);P:SetText('Other');P:Act('close');assert(b.text=='Écho-Realm')
for _,name in ipairs({'Islà','Árie-Anvil','Válor-Štorm','Łódź','天使'}) do
 b=recipient('');b:SetFocus();P:Open()
 assert(P:RecipientDraft(' '..name..'. ') and P:GetText()==name and b.text=='')
 assert(not P:RecipientDraft('K'..string.char(194,160)..'a') and P:GetText()==name)
 P.model.row=5;P.model.col=5;P:Act('select')
 assert(b.text==name and not P.open and P:GetText()=='keep chat')
 assert(P.recentPost[1]==name)
end
b=recipient('');b:SetFocus();P:Open()
C_FriendList={GetNumFriends=function() return 1 end,GetFriendInfoByIndex=function() return {name='Friend-Realm',connected=false} end}
-- The existing Names key still stages a name for further editing.
P.model.row=1;P.model.col=2;assert(P.model.rows[1][2].action=='mailNames')
P:Act('select');assert(P.tool);P:Act('select');assert(P:GetText()=='Friend-Realm' and b.text=='')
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
-- A whole letter, without reopening from WoW between fields.
b=recipient('')
local subject,body=native(''),native('old body')
SendMailSubjectEditBox=subject;SendMailBodyEditBox=body
local function advance(title)
 P:Refresh()
 local row=P.model.rows[1]
 assert(row[#row].label=='Next: '..title)
 P.model.row=1;P.model.col=#row
 P:Act('select')
end
local savedChat=P:GetText()
P:Open();P:SetText('Taylor-Realm');advance('Subject')
assert(P.open and P.searchField.box==subject and b.text=='Taylor-Realm')
P:SetText('Order');advance('Body')
assert(P.open and P.searchField.box==body and P:GetText()=='old body' and subject.text=='Order')
P:SetText('Thanks');assert(P:ApplySearchField() and body.text=='Thanks' and P:GetText()==savedChat)
SmartNavigation.GetCurrentButton=function() return subject end
P:Open();assert(P.searchField.box==subject)
P:SetText('private');b:SetText('New-Realm');P:NextMailField()
assert(subject.text=='Order' and body.text=='Thanks')
P:Close();SmartNavigation.GetCurrentButton=function() return body end
P:Open();P:SetText('wrong visit');P.openBindingOwner.scripts.OnEvent(nil,'MAIL_CLOSED')
assert(not P.open and body.text=='Thanks')
SmartNavigation.currentButton=subject;SmartNavigation.GetCurrentButton=function() return nil end
assert(not P:HighlightedField())
SendMailSubjectEditBox=nil;SendMailBodyEditBox=nil
SmartNavigation=nil;GamepadMode=nil
local gold=native('2');gold.numeric=true
local cod=false
local function yes() return true end
SendMailMoney={IsVisible=yes,gold=gold}
SendMailSendMoneyButton={IsVisible=yes,GetChecked=function() return not cod end}
SendMailCODButton={IsVisible=yes,GetChecked=function() return cod end}
MAX_COD_AMOUNT=10000
P:Open(gold);assert(P.searchField.number.label=='Send money  /  Gold')
P:SetText('6');cod=true;P:ApplySearchField();assert(not P.open and gold.text=='2')
P:Open(gold);assert(P.searchField.number.max==10000 and P.keyboardHint.text:find('recipient pays'))
P:SetText('4');P.openBindingOwner.scripts.OnEvent(nil,'MAIL_SEND_SUCCESS')
assert(not P.open and gold.text=='2')
SendMailMoney=nil;SendMailSendMoneyButton=nil;SendMailCODButton=nil
b=recipient('');b.protected=true;b:SetFocus();P:Open();assert(not P.open and not P:CanDictateToField(b))
-- The mailbox Friends shortcut writes only the native To field.
local roster={{name='Zed',connected=false},{name='Aria-Realm',connected=true},{name='Zed'},{name='Invalid#123'}}
C_FriendList={GetNumFriends=function() return #roster end,GetFriendInfoByIndex=function(i) return roster[i] end}
function GetRealmID() return 17 end
WOW_PROJECT_ID=31
local game={isOnline=true,clientProgram='WoW',isInCurrentRegion=true,wowProjectID=31,characterName='Écho',realmID=17}
local alt={isOnline=true,clientProgram='WoW',isInCurrentRegion=true,wowProjectID=31,characterName='Friend',realmID=23,realmName='Test Realm'}
local games={game,alt,{isOnline=false,characterName='Offline'},{isOnline=true,clientProgram='WoW',wowProjectID=20,isInCurrentRegion=true,realmID=17,characterName='WrongClient'}}
BNGetNumFriends=function() return 1 end
C_BattleNet.GetFriendAccountInfo=function(i) return {battleTag='Alias#123',gameAccountInfo=game} end
C_BattleNet.GetFriendNumGameAccounts=function() return #games end
C_BattleNet.GetFriendGameAccountInfo=function(i,j) return games[j] end
P.voiceRecentWhispers={{name='NotAFriend',kind='WHISPER'}}
local function press(key)
 local button=P.buttons[key]
 button.scripts.OnClick(button,'LeftButton',true)
 button.scripts.OnClick(button,'LeftButton',false)
end
local function friends(existing)
 b=recipient(existing);b:SetFocus();P:Open()
 assert(P.model.rows[1][1].label=='Friends' and P.hint2.text:match('Friends'))
 press('PADRSHOULDER');assert(P.tool and P.tool.title=='Mail to a friend')
end
local function choose(name)
 for i,v in ipairs(P.tool.items) do if v.name==name then P.tool.index=i;press('PAD1');return end end
 error('Missing mail character '..name)
end
SendMailSubjectEditBox=native('Existing subject')
SendMailBodyEditBox=native('Existing body')
friends('');choose('Friend-TestRealm')
assert(P.searchField and P.searchField.box==SendMailSubjectEditBox and b.text=='Friend-TestRealm')
assert(P:GetText()=='Existing subject' and P.keyboardHint.text:find('Friend%-TestRealm'))
P:SetText('New subject');P:Refresh()
P.model.row=1;P.model.col=#P.model.rows[1];press('PAD1')
assert(P:GetText()=='Existing body' and P.keyboardHint.text:find('Friend%-TestRealm'))
P:SetText('unsaved');press('PAD2')
assert(not P.open and SendMailSubjectEditBox.text=='New subject' and SendMailBodyEditBox.text=='Existing body')
friends('Existing');choose('Zed')
assert(P.searchField.kind=='recipient' and b.text=='Existing' and P:GetText()=='Zed')
press('PAD2')
SendMailSubjectEditBox=nil;SendMailBodyEditBox=nil
friends('');assert(#P.tool.items==4 and P.tool.items[1].name=='Aria-Realm')
choose('Zed');assert(not P.open and b.text=='Zed' and P:GetText()=='keep chat')
friends('');choose('Friend-TestRealm');assert(b.text=='Friend-TestRealm' and not P.open)
friends('');choose('Écho');assert(b.text=='Écho' and not P.open)
friends('Existing');choose('Zed');assert(P.open and b.text=='Existing' and P:GetText()=='Zed')
press('PAD2');assert(not P.open and b.text=='Existing')
friends('Existing');choose('Zed');P.applySearchButton.scripts.OnClick();assert(b.text=='Zed' and not P.open)
friends('');alt.characterName='New';choose('Friend-TestRealm');assert(P.tool and b.text=='')
press('PAD2');assert(not P.tool and P.open)
P.model.row=1;P.model.col=1;press('PAD1');assert(P.tool)
b:SetText('Changed');choose('Zed');assert(not P.open and b.text=='Changed')
friends('');P.openBindingOwner.scripts.OnEvent(nil,'MAIL_CLOSED');assert(not P.open and b.text=='')
b=recipient('');b:SetFocus();P:Open();C_FriendList.GetNumFriends=function() error('unavailable') end
BNGetNumFriends=function() return 0 end
press('PADRSHOULDER');assert(P.tool.items[1].label=='Refresh friends' and b.text=='')
BNGetNumFriends=function() return 1 end
games={};game={gameAccountID=42,isOnline=true,clientProgram='WoW',wowProjectID=31,isInCurrentRegion=true}
C_BattleNet.GetGameAccountInfoByID=function(id)
 assert(id==42)
 return {gameAccountID=id,isOnline=true,clientProgram='WoW',characterName='Echo',realmDisplayName='Home Realm',wowProjectID=31,isInCurrentRegion=true}
end
press('PAD1');choose('Echo-HomeRealm');assert(not P.open and b.text=='Echo-HomeRealm')
C_BattleNet.GetGameAccountInfoByID=nil
game.characterName='Check';game.realmID=nil;game.isInCurrentRegion=nil
friends('');choose('Check');assert(P.open and not P.tool and P:GetText()=='Check' and b.text=='')
press('PAD2');assert(not P.open and b.text=='')
game.isInCurrentRegion=false;friends('');assert(P.tool.items[1].unavailable and not P.tool.items[1].name)
press('PAD1');assert(b.text=='');P:Close()
game.isInCurrentRegion=true;game.wowProjectID=42;friends('')
assert(P.tool.items[1].label:find('Different WoW version'));P:Close()
game.wowProjectID=31;game.isOnline=false;friends('');assert(P.tool.items[1].unavailable);P:Close()
assert(#deliveries==0 and P:GetText()=='keep chat')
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
l.execute("""
focus=nil;b=recipient('Taylor-Realm')
SendMailSubjectEditBox=native('')
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={currentButton=SendMailSubjectEditBox}
P:PrepareVoiceProbe()
assert(P.searchField and P.searchField.box==SendMailSubjectEditBox)
P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;')
""")
stage('Order.')
l.execute("""
P:CommitDirectVoice();P:PTTReleaseFocus()
assert(P.open and P:GetText()=='Order.' and SendMailSubjectEditBox.text=='')
assert(P:ApplySearchField() and SendMailSubjectEditBox.text=='Order.' and #deliveries==0)
""")
print('PASS mail To keyboard, simulated voice packets, selection, retry, focus, stale input, no chat or mail')
