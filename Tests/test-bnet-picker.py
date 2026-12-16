from pathlib import Path
import runpy
l=runpy.run_path(str(Path(__file__).with_name('test-runtime.py')))['l']
l.execute(r"""
P:Close();focus=nil;combat=false;P.tvActionFailed=nil;P.conflictingAddon=nil
P.voiceLastChannel={chatType='SAY'};P.voiceRecentWhispers={};P.bnRecipients=nil
C_FriendList={GetNumFriends=function() error('No character queries in account mode') end}
C_Container={GetContainerItemLink=function() end}
local a={bnetAccountID=8,battleTag='Nova#100',gameAccountInfo={isOnline=true,clientProgram='Other',characterName='Hidden'}}
local b={bnetAccountID=12,battleTag='Nova#101'}
local c={bnetAccountID=14,battleTag='Away#2',appearOffline=true,gameAccountInfo={isOnline=true,clientProgram='WoW',characterName='Hidden'}}
local friends={c,b,a,a}
local sent={}
function BNGetNumFriends() return #friends end
C_BattleNet={GetFriendAccountInfo=function(i) return friends[i] end,
GetAccountInfoByID=function(id) for _,f in ipairs(friends) do if f.bnetAccountID==id then return f end end end,
SendWhisper=function(id,body) sent[#sent+1]={id=id,body=body};return true end}
P:SetText('');P:Open()
local function picker()
 P:Act('suggest')
 local r=P.model.rows[1]
 assert(#r<=5 and r[#r-2].label=='Battle.net')
 for i=2,#r-2 do P:Act('right') end
 P:Act('select');assert(P.tool and P.tool.title=='Battle.net whispers' and not P.sendButton:IsShown())
end
picker()
assert(#P.tool.items==3 and P.tool.items[1].label=='Nova#100' and P.tool.items[2].label=='Nova#101')
assert(P.tool.items[3].label:match('offline') and not P.tool.items[3].label:match('Hidden'))
P:Act('right');friends={a,c,b};P:Act('select')
assert(not P.tool and P:VoiceDestination():match('^/bnw 12%.') and #sent==0)
P:RememberIncomingVoiceWhisper('Nova#100','BN_WHISPER',8)
P:SetText('Hi there');P:PrepareSend()
assert(P.sendButton.attrs.macrotext=='' and #sent==0)
P:CommitBNetKeyboardSend();P:CommitBNetKeyboardSend()
assert(#sent==1 and sent[1].id==12 and sent[1].body=='Hi there')
P:SetText('');P:RememberVoiceChannel('SAY');picker()
a.battleTag='Reused#2';P:Act('select');assert(P.tool and P:VoiceDestination()=='/s')
P:Act('close');P:Recipients('Battle.net');assert(P.tool.title=='Battle.net whispers')
P:Act('close');assert(P.tool.wheel);P:Act('close')
friends={};picker();assert(P.tool.items[1].label:match('Refresh'))
friends={b};P:Act('select');assert(P.tool.items[1].label=='Nova#101')
P.bagLinks={{label='Ore'}};P:Act('select');assert(P.tool and P:VoiceDestination()=='/s')
P.bagLinks=nil;P:Close();P:StudioAction('Battle.net')
assert(P.tool.title=='Battle.net whispers');P:Act('select')
assert(P:VoiceDestination():match('^/bnw 12%.') and #sent==1)
P:Close()
""")
print('PASS Battle.net button, app only, other games, duplicate tags, privacy, stale account, draft, wheel, shortcut and explicit send')
