from pathlib import Path
import runpy
l=runpy.run_path(str(Path(__file__).with_name('test-runtime.py')))['l']
l.execute(r"""
P:Close();focus=nil;combat=false;P.tvActionFailed=nil;P.conflictingAddon=nil;P.voiceLastChannel={chatType='SAY'}
P.voiceRecentWhispers={};P.bnRecipients=nil
local roster={{name='Beta-Realm',connected=true},{name='Gone',connected=false},{name='Beta-Realm',connected=true}}
C_FriendList={GetNumFriends=function() return #roster end,GetFriendInfoByIndex=function(i) return roster[i] end}
local bn={{bnetAccountID=8,battleTag='Away#3'}, {bnetAccountID=12,battleTag='Alpha#5',gameAccountInfo={isOnline=true,clientProgram='WoW',characterName='Other'}}}
local sent=0
function BNGetNumFriends() return #bn end
C_BattleNet={GetFriendAccountInfo=function(i) return bn[i] end,
GetAccountInfoByID=function(id) for _,f in ipairs(bn) do if f.bnetAccountID==id then return f end end end,
SendWhisper=function(id,body) assert(id==12 and body=='Battle.net draft');sent=sent+1;return true end}
C_Container={GetContainerItemLink=function() end}
P.db.appearance=P.db.appearance or {};P.db.appearance.keyboardSize=1.15;P:RefitPanels()
P:SetText('');P:Open()
local function open()
 P:Act('suggest');local r=P.model.rows[1]
 assert(#r<=5 and r[#r].action=='items' and r[#r-1].action=='friends')
 for i=2,#r-1 do P:Act('right') end
 P:Act('select');assert(P.tool and P.tool.title=='Whisper a friend' and not P.sendButton:IsShown())
end
open();assert(#P.tool.items==3 and P.tool.items[1].label:match('Alpha#5') and P.tool.items[3].label:match('Away'))
P:Act('right');roster[1],roster[2]=roster[2],roster[1];P:Act('select')
assert(P:VoiceDestination()=='/w Beta-Realm' and not P.tool and sent==0)
P:RememberIncomingVoiceWhisper('Unexpected');assert(P:VoiceDestination()=='/w Beta-Realm')
P:SetText('Testing');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/w Beta-Realm Testing')
open();P:PrepareSend();assert(P.sendButton.attrs.macrotext=='');P:Act('close')
assert(P:GetText()=='Testing' and P:VoiceDestination()=='/w Beta-Realm')
open();P:Act('select');assert(not P.tool and P:VoiceDestination():match('^/bnw 12%.') and P:GetText()=='' and sent==0)
assert(P.conversations[1].model.text=='Testing' and P.conversations[1].key=='/w Beta-Realm|')
P:SetText('Battle.net draft');P.draftRoute='restored'
P:PrepareSend();assert(not P.bnKeyboardSend and sent==0)
P:PrepareSend();assert(P.bnKeyboardSend and sent==0);P:CommitBNetKeyboardSend();assert(sent==1)
P:SetText('');P:RememberVoiceChannel('SAY')
open();bn[2].battleTag='New#4';P:Act('select');assert(P.tool and P:VoiceDestination()=='/s' and sent==1)
P:Act('select');roster={};assert(P.tool==nil)
P:RememberVoiceChannel('SAY')
for i=1,12 do roster[i]={name='A'..string.char(64+i),connected=true} end
open();P:Act('suggest');assert(P.tool.index==11);roster[11].connected=false;P:Act('select')
assert(P.tool and P:VoiceDestination()=='/s');P:Act('close')
bn={};roster={};open();assert(P.tool.items[1].label:match('Refresh'))
roster={{name='Solo',connected=true}};P:Act('select');assert(P.tool.items[1].label:match('Solo'));P:Act('close')
P:Close();P:StudioAction('Friends');assert(P.open and P.tool);P:Act('select')
assert(P:VoiceDestination()=='/w Solo' and sent==1)
P:Close()
""")
print('PASS friend whispers, fresh conversation, destination protection, paging, roster changes, slot, draft and explicit send')
