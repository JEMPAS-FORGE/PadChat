from pathlib import Path
import json,urllib.parse,zlib
from lupa.lua51 import LuaRuntime
root=Path(__file__).resolve().parent.parent
l=LuaRuntime(unpack_returned_tuples=True)
fixture=(root/'Tests/Fixtures/options-runtime.lua').read_text(encoding='utf-8-sig').replace('name=name,scripts={},attrs={}','name=name,scripts={},attrs={},shown=true').replace("'SetJustifyH'","'SetJustifyH','SetJustifyV'")
l.execute(fixture)
l.execute('''
function GetBindingAction() return '' end
clock=1;function GetTime() return clock end
bnSent={};bnResult=true;bnThrow=false
accounts={
 [31]={bnetAccountID=31,accountName='Example Friend',battleTag='Example#1234',gameAccountInfo={isOnline=true}},
 [52]={bnetAccountID=52,accountName='Other Friend',battleTag='Other#5678',gameAccountInfo={isOnline=true}}
}
C_BattleNet={GetAccountInfoByID=function(id) return accounts[id] end,
 GetFriendAccountInfo=function(i) return accounts[i==1 and 31 or 52] end,
 SendWhisper=function(id,body)
  if bnThrow then error('restricted') end
  if not bnResult then return false end
  table.insert(bnSent,{id=id,body=body});return true
 end}
function BNGetNumFriends() return 2 end
ChatFrameUtil={GetLastTellTarget=function() return 'Example Friend','BN_WHISPER' end}
''')
for line in (root/'PadChat/PadChat.toc').read_text(encoding='utf-8-sig').splitlines():
 if line.endswith('.lua'):l.execute((root/'PadChat'/line).read_text(encoding='utf-8-sig'),'PadChat',l.globals().P)
l.execute('''
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
function incoming(id)
 P.pttOwner.scripts.OnEvent(P.pttOwner,'CHAT_MSG_BN_WHISPER','private incoming content','unused display',nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,id)
end
incoming(31)
assert(P.voiceRecentWhispers[1].id==31 and P.voiceRecentWhispers[1].name=='Example#1234')
assert(not P.voiceRecentWhispers[1].message)
for _,name in ipairs(P:KnownNames()) do assert(name~='Example#1234','BattleTag became a character invite target') end
for _,entry in ipairs(P:InviteRoster()) do assert(entry.address~='Example#1234','BattleTag became a character address') end
local choices=P:VoiceReplyChoices();local found=false
for _,entry in ipairs(choices) do if entry.replyType=='BN_WHISPER' and entry.target==31 then found=true end end
assert(found,'Blue whisper missing from channel choices')
P:RememberVoiceChannel('REPLY',31,'BN_WHISPER');assert(P:VoiceDestination()=='/bnw 31.1')
assert(P:IncomingLines('/bnw 31.1')[1]=='private incoming content')
assert(not P:IncomingLines('/bnw 31.2') and not P.voiceRecentWhispers[1].lines)
incoming(52);assert(P:VoiceDestination()=='/bnw 31.1','Incoming message redirected an already selected reply')
P:RememberIncomingVoiceWhisper('Example-Realm');assert(P.voiceRecentWhispers[1].kind=='WHISPER')
P:RememberVoiceChannel('WHISPER','Example-Realm');assert(P:VoiceDestination()=='/w Example-Realm')
P:RememberVoiceChannel('REPLY',31,'BN_WHISPER')
P:Open();P:SetText('Reply from the controller');P.sendButton.scripts.PreClick()
assert(P.sendButton.attrs.macrotext=='','Internal BN protocol leaked into a macro')
P.sendButton.scripts.PostClick();assert(#bnSent==1 and bnSent[1].id==31 and P:GetText()=='')
P.sendButton.scripts.PostClick();assert(#bnSent==1,'Button callback replay sent twice')
P:Open();P:SetText('Keep this draft');bnResult=false;P.sendButton.scripts.PreClick();P.sendButton.scripts.PostClick()
assert(#bnSent==1 and P:GetText()=='Keep this draft','API false cleared draft or claimed sent')
bnResult=true;P:Close();P:SetText('')
''')
def direct(body='Hello friend'):
 l.execute("P:PTTReleaseFocus();P:RememberVoiceChannel('REPLY',31,'BN_WHISPER');P:PreparePTT()")
 marker=l.eval('P.pttBox:GetText()');assert marker.startswith('CKPTT_READY3:'),marker
 token,command,_=marker.split(':',1)[1].split(';')
 wire=f'PCVD1;7;{token};{command};{urllib.parse.quote(body,safe="-._~")};{zlib.adler32((command+chr(10)+body).encode())}'
 l.execute('P.pttBox:SetText(...);P.pttBox.scripts.OnTextChanged(P.pttBox)',wire)
 assert l.eval('P.pttBox:GetText()')==f'PCVD_ACK1:{token};7;READY'
 return token
def commit():l.execute('P:PTTReleaseFocus();P.directVoiceButton.scripts.OnClick()')
before=l.eval('#bnSent');direct();l.execute('incoming(52)');commit();assert l.eval('#bnSent')==before+1
assert l.eval('bnSent[#bnSent].id')==31
commit();assert l.eval('#bnSent')==before+1
# The app may accept a whisper without an online game session.
for presence in ('nil', '{isOnline=false}'):
 l.execute('accounts[31].gameAccountInfo='+presence)
 before=l.eval('#bnSent');direct();commit()
 assert l.eval('#bnSent')==before+1 and l.eval('bnSent[#bnSent].id')==31
 l.execute("P:PTTReleaseFocus();P:Open();P:SetText('Keep this app-only draft');bnResult=false;P.sendButton.scripts.PreClick();P.sendButton.scripts.PostClick()")
 assert l.eval('P:GetText()')=='Keep this app-only draft' and l.eval('#bnSent')==before+1
 l.execute("P:Close();P:SetText('');bnResult=true")
l.execute('accounts[31].gameAccountInfo={isOnline=true}')
for reason in ['changed-channel','recycled-id','expired','api-false','api-error']:
 direct();before=l.eval('#bnSent')
 if reason=='changed-channel':l.execute("P:RememberVoiceChannel('REPLY',52,'BN_WHISPER')")
 elif reason=='recycled-id':l.execute("accounts[31].battleTag='Reassigned#9999';incoming(31)")
 elif reason=='expired':l.execute('clock=clock+5')
 elif reason=='api-false':l.execute('bnResult=false')
 else:l.execute('bnThrow=true')
 commit();assert l.eval('#bnSent')==before,reason
 assert not l.eval('P.pttBox:GetText()').endswith('ISSUED;0'),reason
 l.execute("accounts[31].gameAccountInfo.isOnline=true;accounts[31].battleTag='Example#1234';bnResult=true;bnThrow=false;P:RememberBNetRecipient(31)")
# A receipt can arrive long after the user has started another whisper.
l.execute("""
P:PTTReleaseFocus();P:Close();P:SetText('')
P:RememberVoiceChannel('BN_WHISPER',31);P:Open();P:SetText('Hello there')
local count=#bnSent
P.pttOwner.scripts.OnEvent(P.pttOwner,'CHAT_MSG_BN_WHISPER_INFORM','earlier','unused',nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,52)
assert(P:VoiceDestination():match('^/bnw 31%.') and P:GetText()=='Hello there')
assert(P.inbox[1].id==52 and P.inbox[1].lines[1].mine)
P.sendButton.scripts.PreClick();P:SetText('Hello|there');P.sendButton.scripts.PostClick()
assert(#bnSent==count and P:GetText()=='Hello|there')
P:SetText('Hello there');P.sendButton.scripts.PreClick();clock=clock+1;P.sendButton.scripts.PostClick()
assert(#bnSent==count and P:GetText()=='Hello there' and P.pttNotice.text:GetText():find('recipient'))
bnResult=false;P.sendButton.scripts.PreClick();P.sendButton.scripts.PostClick();bnResult=true
assert(#bnSent==count and P:GetText()=='Hello there' and P.pttNotice.text:GetText():find('Check Battle.net'))
P.sendButton.scripts.PreClick();P.sendButton.scripts.PostClick();P.sendButton.scripts.PostClick()
assert(#bnSent==count+1 and bnSent[#bnSent].id==31)
P:Close();P:SetText('');P:RememberVoiceChannel('SAY')
local friend=C_BattleNet.GetFriendAccountInfo
local byID=C_BattleNet.GetAccountInfoByID
C_BattleNet.GetFriendAccountInfo=function(i) if i==1 then return accounts[31] end end
assert(not P:FindBNetRecipient('Example Friend'))
C_BattleNet.GetFriendAccountInfo=function(i) if i==2 then error('unavailable') end return accounts[31] end
assert(not P:FindBNetRecipient('Example Friend'))
C_BattleNet.GetFriendAccountInfo=friend
C_BattleNet.GetAccountInfoByID=function(id) return {bnetAccountID=id,battleTag='Other#1234',accountName='Example Friend'} end
assert(not P:FindBNetRecipient('Example Friend'))
C_BattleNet.GetAccountInfoByID=byID
assert(P:FindBNetRecipient('Example Friend').id==31)
incoming(31);P:Open();P:SetText('Draft')
local thread=P:WheelSender()
local reads=0
C_BattleNet.GetAccountInfoByID=function(id)
 reads=reads+1
 if id==31 and reads>1 then return {bnetAccountID=31,battleTag='Replacement#8888'} end
 return byID(id)
end
P:ReplyToThread(thread)
assert(P:VoiceDestination()=='/s' and P:GetText()=='Draft' and #bnSent==count+1)
C_BattleNet.GetAccountInfoByID=byID
P:Close();P:SetText('')
""")
for event in ['GAME_PAD_DISCONNECTED','PLAYER_LEAVING_WORLD','PLAYER_REGEN_DISABLED']:
 before=l.eval('#bnSent')
 direct()
 l.execute("P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,...)",event)
 commit()
 assert l.eval('#bnSent')==before,event
l.execute('P:PTTReleaseFocus()')

l.execute('''
accounts[52].accountName='Example Friend'
assert(not P:FindBNetRecipient('Example Friend'),'Ambiguous display name picked a friend')
assert(P:FindBNetRecipient('Example#1234').id==31)
for _,wire in ipairs({'/bnw 31','/bnw 31.0','/bnw 0.1','/bnw 31.1;run','/bnw -31.1','/bnw 2147483648.1'}) do assert(not P:ParseBNetVoiceRoute(wire)) end
''')
result={'passed':True,'incomingBlueWhisper':True,'pinnedAccountNotCharacter':True,'keyboardAndVoice':True,'recipientChangeAndIdReuseRefused':True,'explicitApiRefusalKeepsDraft':True,'liveGameplayVerified':False}
(root/'BNET-TEST.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS: actual addon blue-whisper events, reply choices, keyboard/voice account routing, duplicate-name refusal, recipient pinning, API refusal and one-send-only cleanup.')
