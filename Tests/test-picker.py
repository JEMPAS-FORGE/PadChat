import runpy
from pathlib import Path
l=runpy.run_path(str(Path(__file__).parent/'test-runtime.py'))['l']
l.execute("""
combat=false;focus=nil;P:Close();P:Open();P:SetText('keep my draft')
local function rec(n,reason)
 return {name=n,key=n,label=n,aliases={n},address=n,reason=reason}
end
local accounts={rec('Away','Offline'),rec('Avery'),rec('Don','Different realm')}
for i=1,12 do accounts[#accounts+1]=rec('Test'..i) end
function P:InviteRoster() return accounts end
P.model.row=5;P.model.col=4;P:Refresh();P:Act('select')
assert(P.tool.title=='Edit draft')
P.tool.index=6;P:Act('select');assert(P.tool.items[4].label=='Invite')
P.tool.index=4;P:Act('select')
local f=P.partyPicker
assert(f and f:IsShown() and P.invitePicking and not P.sendButton:IsShown())
assert(P.inviteAvailable==13 and P.inviteTotal==15)
assert(f.rows[1].nameText:GetText()=='Avery' and f.rows[1].arrow:GetText()=='>')
assert(f.rows[6]:IsShown() and f.page:GetText()=='1 / 3')
assert(not P.keys[5][5]:IsShown() and not P.optionsButton:IsShown())
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not P.justSent)
P:Act('down');assert(P.inviteIndex==2)
P:Act('suggest');assert(P.inviteIndex==8 and f.page:GetText()=='2 / 3')
P:Act('suggest');assert(P.inviteIndex==14 and f.rows[2].state:GetText()=='Offline')
P:Act('select');assert(P.invitePicking and P:GetText()=='keep my draft')
P:Act('space');assert(P.inviteOnly and #P.inviteEntries==13)
P:PartyPickerStick(0);P:PartyPickerStick(-1);assert(P.inviteIndex==2)
P:Act('close');assert(not P.invitePicking and not f:IsShown() and P.optionsButton:IsShown() and P.sendButton:IsShown())
assert(P:GetText()=='keep my draft')
accounts={rec('Solo','Offline')};P:ChooseInvite();P:Act('space');assert(not f.rows[1]:IsShown() and f.empty:GetText():find('available'))
P:Act('select');P:Act('close')
accounts={};P:ChooseInvite();assert(f.empty:GetText():find('No players'));P:Act('close')
accounts={rec('Former')};P:ChooseInvite();accounts={rec('New')};P:Act('select');assert(P.invitePicking and P:GetText()=='keep my draft')
P:Act('select');assert(not P.invitePicking and P:GetText()=='/invite New' and not f:IsShown())
P:SetText('')
accounts={{gameID=5,accountID=7,guid='test',key='b7g5',name='Example',aliases={'Demo#1234'},label='Demo#1234 - Example'}}
P:ChooseInvite();assert(f.rows[1].nameText:GetText()=='Demo#1234' and f.rows[1].detail:GetText():find('Example'))
accounts[1]={gameID=5,accountID=7,guid='other',key='b7g5',name='Example',aliases={'Demo#1234'},label='Demo#1234 - Example'}
f.rows[1].scripts.OnClick(f.rows[1]);assert(P.invitePicking and P:GetText()=='')
P:Act('select');assert(not P.invitePicking and P:BuildMacroText()=='/ck invitekey b7g5')
local count=#widgets
for i=1,20 do P:ChooseInvite();P:Act('close') end
assert(count==#widgets)
P:ChooseInvite();P:Close();assert(not f:IsShown() and not P.invitePicking)
""")
print('PASS roster, paging, filter, empty, offline, stale players, draft, stick, mouse and frame reuse')
