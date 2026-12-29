"""Exercise the staged TOC with fake hardware, time, roster and auction state."""
from pathlib import Path
src=Path(__file__).with_name('test-word-fix.py')
env={'__file__':str(src)}
exec(src.read_text(encoding="utf8").split("def speak")[0],env)
run=env['run']
run("""
local m=P.model
local function key(row,col)
 m.row=row;m.col=col;P:Refresh()
 press('PAD1')
end
P:SetText('')
key(3,2);key(2,3);assert(m.text=='Se',m.text)
press('PAD4');press('PAD4');assert(m.text=='Se ')
press('PADRTRIGGER');key(3,3);assert(m.text=='Se.',m.text)
press('PADRTRIGGER');press('PAD4');key(4,2);assert(m.text=='Se. X',m.text)
P:Act('suggest');P:Act('up');press('PAD1');press('PADDLEFT');press('PAD1')
assert(m.row==4 and m.col==2 and m.pos==4)
P:SetText('');P:Act('shift');key(2,1);assert(m.text=='q')
P:SetText('/s ');press('PAD4');key(2,1);assert(m.text=='/s  q')
P:SetText('hello planet');P:Act('suggest');P:Act('up');press('PAD1')
press('PAD4');assert(m.fix and P:SelectedWord()=='planet' and not P.topKey)
press('PAD2');assert(P:GetText()=='hello planet')
P:SetText('hello')
P.model.row=2;P.model.col=5;P:Refresh()
local b=P.buttons.PADDRIGHT
local oldTime=GetTime
local t=10;GetTime=function() return t end
b.scripts.OnClick(b,'LeftButton',true)
local function tick(delta)
 t=t+delta;P.frame.scripts.OnUpdate(P.frame,delta);return P.repeatAt-t
end
local first=tick(.46);local nextDelay=tick(1.8)
assert(first>.17 and nextDelay<.1 and nextDelay>.08)
b.scripts.OnClick(b,'LeftButton',false);assert(not P.repeatAction)
GetTime=oldTime
-- Normal refreshes must not rewrite Cross. Bind Send once on arrival.
local binds,original=0,SetOverrideBindingClick
SetOverrideBindingClick=function(owner,priority,key,...)
 if owner==P.keyboardOwner and key=='PAD1' then binds=binds+1 end
 return original(owner,priority,key,...)
end
for i=1,120 do P:Refresh() end
assert(binds==0,binds)
m.row=5;m.col=5;P:Refresh();P:Refresh();assert(binds==1,binds)
m.col=4;P:Refresh();assert(binds==2)
P.nativeIsolation=true;P.auctionOpen=true;m.col=5;P:Refresh();assert(binds==2)
P.auctionOpen=nil;P.nativeIsolation=nil;m.row=2;P:Refresh();SetOverrideBindingClick=original
print('PASS chat typing, cursor, acceleration, 120 redraws without a binding write, secure target transitions')
""")
run("""
P:SetText('say something')
IsInGuild=function() return true end
IsInGroup=function() return true end
assert(P:ChooseRoute('GUILD'));assert(P:GetText()=='')
P:SetText('guild only');P:ChooseRoute('PARTY');assert(P:GetText()=='')
P:SetText('party only');P:ChooseRoute('WHISPER','Friend-Realm')
assert(P:GetText()=='');P:SetText('hello');P.model:Insert('!')
P:ChooseRoute('WHISPER','Other-Realm');assert(P:GetText()=='')
P:SetText('other');P:Recipients('Recent')
assert(P.tool.items[1].label:find('Draft') and P.tool.items[1].label:find('Friend'))
P:Act('select');assert(P:GetText()=='hello!' and P:VoiceDestination()=='/w Friend-Realm')
P.model:Travel(false);assert(P:GetText()=='hello')
P:ChooseRoute('GUILD');assert(P:GetText()=='guild only')
P:ChooseRoute('PARTY');assert(P:GetText()=='party only')
P:ChooseRoute('SAY');assert(P:GetText()=='say something')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s say something')
P:SetText('');P:ChooseRoute('WHISPER','Other-Realm');assert(P:GetText()=='other')
P:SetText('');P:ChooseRoute('SAY');assert(P:GetText()=='' and P.db.draft=='')
assert(#sent==0)
P:ChooseRoute('WHISPER','Third-Realm');P:SetText('saved whisper')
P:ChooseRoute('SAY');P:Close();P:RememberVoiceChannel('WHISPER','Third-Realm')
P:Open();assert(P:GetText()=='saved whisper' and P.db.draft=='saved whisper')
P:SetText('');P:ChooseRoute('SAY')
print('PASS conversation isolation, whisper restoration, undo, empty and no implicit sends')
""")
run("""
C_FriendList={GetNumFriends=function() return 1 end,GetFriendInfoByIndex=function() return {name='Myraela-Realm'} end}
GetNumGuildMembers=function() return 1 end
GetGuildRosterInfo=function() return 'Jomira-Realm' end
C_Container={GetContainerNumSlots=function() return 1 end,GetContainerItemInfo=function() return {hyperlink='|Hitem:123|h[Blackmouth]|h'} end}
UnitGUID=function() return 'fake' end
P.db.recipeBooks={fake={{ {name='Swiftness Potion',parts={{item=1}}} }}}
C_Item={GetItemNameByID=function() return 'Briarthorn' end}
P:SetText('Meet us at Whaling caverns.');P:FixWords(nil,13)
assert(P.model.fix.choices[1].replacement=='Wailing')
P:Act('select');assert(P:GetText()=='Meet us at Wailing caverns.')
local options=P.db.voiceOptions.vocabulary
for _,pair in ipairs({{'Myraelo','Myraela'},{'Jomiro','Jomira'},{'Blackmoth','Blackmouth'},{'Swiftmess','Swiftness'},{'Briarthom','Briarthorn'}}) do
 P:SetText(pair[1]);P:FixWords(nil,0)
 assert(P.model.fix.choices[1].replacement==pair[2],pair[1])
 P:Act('close')
end
assert(options==P.db.voiceOptions.vocabulary and not (P.db.chatWordPairs or ''):find('Myraela'))
for n=1,2 do
 P:SetText('bring Briarthom');P:FixWords(nil,8);P:Act('select')
 assert(P:GetText()=='bring Briarthorn')
 assert((P.model.rememberPair~=nil)==(n==2))
 assert(not P:Studio().dictionary.briarthom)
end
assert(P.model.rows[1][1].label=='Undo fix')
P.model.col=3;P:Act('select');assert(P.tool.index==1)
P:Act('right');P:Act('select');assert(P:Studio().dictionary.briarthom=='Briarthorn')
P:SetText('');P:DraftPhrase('bring briarthom');assert(P:GetText()=='bring Briarthorn' and #sent==0)
for i=1,2 do
 P:SetText('hallo');P:FixWords(nil,0)
 for letter in ('hello'):gmatch('.') do P.model:Insert(letter) end
 P.model:Insert(' ');P:Refresh()
 assert(P:GetText()=='hello ' and (P.model.rememberPair~=nil)==(i==2))
end
P:SetText('hello ');assert(P:DraftPhrase(', world') and P:GetText()=='hello, world')
print('PASS local vocabulary and opt-in correction')
""")

import re,runpy
base=src.parents[1]/'Helper'
prompt=runpy.run_path(str(base/'speech_vocabulary.py'))['recognition_prompt']
categories=re.findall(r'const string (\w+Terms)="([^"]+)";',(base/'VoiceContextHints.cs').read_text(encoding='utf8'))
assert len(categories)==4
for name,value in categories:
    assert value in prompt(value) and len(prompt(value).encode())<=125,name
    assert prompt('Auberdine, '+value).startswith('World of Warcraft. Auberdine, ')
print('PASS actual helper prompt limits and custom priority')
