"""Controller first social actions in the offline game fixture."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
g={'__file__':str(src)}
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'),g)
lua=g["lua"]
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local sentBefore=#sent
GetSendMailItem=function(slot) if slot==1 or slot==3 then return 'Ore' end end
local on=P.openBindingOwner.scripts.OnEvent
on(P.openBindingOwner,'MAIL_SEND_INFO_UPDATE');assert(P.outgoingItems==2)
on(P.openBindingOwner,'MAIL_CLOSED');assert(not P.outgoingItems)
GetSendMailItem=nil
local target='Sky'
function UnitIsUnit() return false end
function UnitIsPlayer(u) return u=='target' end
function UnitFullName(u) return target,'Realm' end
function UnitGUID(u) return 'Player-'..target end
function IsInGroup()return false end
function openTarget()
 if P.open then P:Close() end
 P:RememberVoiceChannel('SAY');P:SetText('');P:Open()
 assert(P.open and P.model.rows[1][1].label=='Whisper '..target)
 assert(P.model.rows[1][2].label=='Target')
 P.model.row=1;P.model.col=2;P:Act('select');assert(P.tool and P.tool.items[1].label=='Whisper')
end
openTarget()
target='Other';P:Act('select');assert(not P.tool and P:VoiceDestination()=='/s')
openTarget();P:Act('down');P:Act('right');P:Act('select')
assert(P:VoiceDestination()=='/w Other-Realm' and P.tool.title=='Quick messages' and P:GetText()=='')
P:Act('close')
P:SetText('')
for i=1,4 do P:RememberIncomingVoiceWhisper('Other-Realm',nil,nil,'Line '..i) end
P:RememberIncomingVoiceWhisper('Other-Realm',nil,nil,'PCVS1;123;ready')
P:RememberIncomingVoiceWhisper('Third-Realm',nil,nil,'Private third')
P:Refresh()
assert(P.model.rows[1][1].label=='Messages',P.model.rows[1][1].label)
P.model.row=1;P.model.col=1;P:Act('select');assert(P.tool and #P.tool.items==4 and P.tool.items[4].label=='Full conversation')
assert(P.preview:GetText()=='Line 4',P.preview:GetText())
P:Act('down');assert(P.preview:GetText()=='Line 2')
P:Act('close');assert(P:GetText()=='' and P:VoiceDestination()=='/w Other-Realm')
local link='|Hitem:141:0:0|h[Blade]|h'
function GetInventoryItemLink(unit,i) if i==16 then return link end end
P:BagItemMenu();assert(P.tool.items[1].label=='Equipped gear')
P:Act('select');assert(P.tool.items[1].bagItem.equipped==16)
link='|Hitem:142:0:0|h[Changed]|h';P:Act('select');assert(not P.bagLinks)
P:BagItemMenu();P:Act('select');P:Act('select');assert(P.bagLinks[1].link==link)
P:Close();P:Open();assert(not P.bagLinks)
P:SetText('Hold');P.repeatAction='down';P.punctHold=true
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'GAME_PAD_DISCONNECTED')
assert(not P.repeatAction and not P.punctHold and P:GetText()=='Hold')
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'GAME_PAD_CONNECTED')
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_REGEN_DISABLED')
assert(not P.open and P.resumeAfterFight)
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_REGEN_ENABLED')
assert(not P.resumeAfterFight and P:GetText()=='Hold' and not P.open)
openTarget();P:Act('right');P:Act('select')
assert(P.inviteReady and P:GetText()=='/invite Other-Realm',P:GetText())
assert(#sent==sentBefore and #deliveries==0)
""")
print('PASS target, recipient changes, equipped gear, received messages, reconnect, combat and invite review')
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local sentBefore=#sent
P:Close();focus=nil;combat=false
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_REGEN_ENABLED')
local target='Frost'
local id='Player-One'
function UnitIsUnit() return false end
function UnitIsPlayer(u) return u=='target' and target~=nil end
function UnitFullName(u) if u=='player' then return 'Self','Realm' end; return target,'Realm' end
function UnitGUID(u) return id end
function IsInGroup()return false end
local function tap(k)
 local b=P.buttons[k]
 b.scripts.OnClick(b,'LeftButton',true);b.scripts.OnClick(b,'LeftButton',false)
end
local function findPlayer()
 P:Recipients('Whisper')
 for i,k in ipairs(P.tool.items) do if k.label=='Find player' then P.tool.index=i;P:Act('select');return true end end
end
local function speak(name)P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'CHAT_MSG_SAY','private sentinel',name) end
P:Open()
assert(P.model.rows[1][1].label=='Whisper Frost')
tap('PADRSHOULDER');assert(P.model.row==1 and P.model.col==1)
id='Player-Two';tap('PAD1');assert(P:VoiceDestination()=='/s')
target='Thorn';tap('PAD1');assert(P:VoiceDestination()=='/s' and P.model.rows[1][1].label=='Whisper Thorn')
tap('PAD1');assert(P:VoiceDestination()=='/w Thorn-Realm' and not P.tool)
P:Close();target='Sky';P:Open()
local mouse=P.keys[1][1];assert(P.model.rows[1][1].label=='Whisper Sky')
mouse.scripts.OnClick(mouse,'LeftButton')
assert(P:VoiceDestination()=='/w Sky-Realm')
P:SetText('Keep this private')
speak('Self-Realm');speak('/bad');speak('Bad|c');speak('Owner#9');speak('Bad;entry')
assert(not P.speakers)
speak('Polly-Anvil');speak('Polly-Anvil');speak('Paul-Realm')
assert(#P.speakers==2 and not P.db.speakers and not P.speakers[1].message)
assert(findPlayer() and P.searchField.nameSearch and P:GetText()=='' and P.db.draft=='Keep this private')
do
 local f={nameSearch={'Pauline-Horde','Polly-Anvil','Paul-Anvil','Paulette-Realm','Paul','First Last'}}
 local a=P:WhisperMatches(f,'pAuL')
 assert(#a==3 and a[1].name=='Paul' and a[2].name=='Paul-Anvil' and a[3].name=='Pauline-Horde')
 local b=P:WhisperMatches(f,'Ploly')
 assert(b[1].name=='Polly-Anvil' and b[1].similar and P:WhisperMatches(f,'Ploly')==b)
 assert(P:WhisperMatches(f,'anv')[1].name=='Polly-Anvil' and P:WhisperMatches(f,'last')[1].name=='First Last')
 assert(#P:WhisperMatches(f,'/w')==0 and #P:WhisperMatches(f,'ply')==0)
end
do
 local before=P:GetText()
 local f={nameSearch={'Élóise-Anvil','Eloise-Vale','Eloise','Sÿlvanás-Ånvïl','Bad|c','/bad'}}
 local a=P:WhisperMatches(f,'eloise')
 assert(#a==3 and a[1].name=='Eloise' and a[2].name=='Eloise-Vale' and a[3].name=='Élóise-Anvil' and a[3].similar)
 assert(P:WhisperMatches(f,'Élóise')[1].name=='Élóise-Anvil')
 assert(P:WhisperMatches(f,'syl')[1].name=='Sÿlvanás-Ånvïl')
 assert(P:WhisperMatches(f,'anv')[2].name=='Sÿlvanás-Ånvïl')
 assert(#P:WhisperMatches(f,'bad')==0)
 local longs=P:WhisperMatches({nameSearch={'Malfurion-EvergreenMountains','Malfurion-EvergreenMountain'}},'malfurion')
 assert(#longs==2 and longs[1].label~=longs[2].label and longs[1].name=='Malfurion-EvergreenMountains')
 local prior=P.speakers
 P.speakers={{name='Élóise-Anvil',untilTime=GetTime()+300}}
 assert(P:SpokenPlayerName('elo ise')=='Élóise' and P:SpokenPlayerName('eloise')=='Élóise')
 P.speakers[2]={name='Eloise-Vale',untilTime=GetTime()+300}
 assert(not P:SpokenPlayerName('elo ise') and not P:SpokenPlayerName('eloise'))
 P.speakers[2]={name='Élóise-Vale',untilTime=GetTime()+300}
 assert(not P:SpokenPlayerName('elo ise'))
 P.speakers[2].untilTime=GetTime()
 assert(P:SpokenPlayerName('elo ise')=='Élóise')
 P.speakers=prior
 assert(P:GetText()==before and P.db.draft=='Keep this private' and not P.tool and P.searchField)
end
do
 local prior=P.speakers
 P.speakers=nil
 speak('VÁlora-Aerie');speak('Islà');speak('Šyla-Anvil')
 assert(#P.speakers==3 and P.speakers[2].name=='Islà')
 for _,name in ipairs({'X'..string.char(128),'Odd'..string.char(195),'A'..string.char(194,133)..'B',
   'A'..string.char(194,160)..'B','A'..string.char(226,128,139)..'B','A'..string.char(0)..'B'}) do
  speak(name);assert(not P.PlayerText(name,100))
 end
 assert(#P.speakers==3)
 P.speakers={{name='VÁlora-Aerie',untilTime=GetTime()+300}}
 assert(P:SpokenPlayerName('va lora')=='VÁlora')
 P.speakers[2]={name='Valora-Vale',untilTime=GetTime()+300}
 assert(not P:SpokenPlayerName('va lora'))
 P.speakers=prior
end
do
 local m=P.model
 local field=P.searchField
 local roster=field.nameSearch
 field.nameSearch={'Malfurion-EvergreenMountains','Malfurion-EvergreenMountain','Malfurion-EvergreenMountainside'}
 local first=P.keys[1][1].text
 local second=P.keys[1][2].text
 local function measure(self) return #self:GetText()*10 end
 first.GetUnboundedStringWidth=measure;second.GetUnboundedStringWidth=measure
 m.row=1;m.col=1;P:SetText('malfurion')
 assert(first:GetText():find('Malfurion\\n',1,true) and first:GetText()~=second:GetText())
 assert(first:GetText():sub(-1)=='s' and second:GetText():sub(-1)=='n')
 assert(m.rows[1][1].name==field.nameSearch[1] and P.keyboardHint:GetText():find(field.nameSearch[1],1,true))
 first.GetUnboundedStringWidth=nil;second.GetUnboundedStringWidth=nil
 field.nameSearch=roster
 P:SetText('Newfriend');m.row=1;m.col=1;P:Refresh()
 assert(m.rows[1][1].action=='apply' and P.keyboardHint:GetText():find('full name'))
 P:Act('right')
 assert(m.rows[1][m.col].char=='-' and P.keyboardHint:GetText():find('hyphen'))
 tap('PAD1')
 assert(P:GetText()=='Newfriend-' and m.row>=2 and m.row<=4 and P.keyboardHint:GetText():find('realm'))
 P:SetText('Newfriend-Realm');tap('PADRSHOULDER');tap('PAD1')
 assert(P.tool and P.tool.title=='Check player' and P.tool.items[1].label=='Whisper Newfriend-Realm')
 P:Act('close')
 assert(not P.tool and P.model==m and P:GetText()=='Newfriend-Realm')
 assert(P:VoiceDestination()=='/w Sky-Realm' and P.db.draft=='Keep this private')
 m.row=2;m.col=1
end
P:SetText('po');assert(P.model.rows[1][1].name=='Polly-Anvil')
mouse.scripts.OnMouseDown(mouse,'LeftButton')
P:SetText('pa');assert(P.model.rows[1][1].name=='Paul-Realm')
mouse.scripts.OnClick(mouse,'LeftButton')
assert(not P.tool and P.searchField and P:GetText()=='pa','stale release reviewed a different recipient')
P:SetText('po')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not P:VoiceTransportDestination())
tap('PADRSHOULDER');tap('PAD1')
assert(P.tool and P.tool.title=='Check player' and P.tool.items[1].label=='Whisper Polly-Anvil')
speak('Polly-Other');P:RememberIncomingVoiceWhisper('Intervening-Player')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:Act('select')
assert(P:VoiceDestination()=='/w Polly-Anvil' and P:GetText()=='' and not P.tool and not P.searchField)
P:ChooseRoute('WHISPER','Sky-Realm');assert(P:GetText()=='Keep this private')
assert(findPlayer());P:BeginPhysicalTyping()
local input=P.typeBox
assert(focus==input)
input.text='paul';input.scripts.OnTextChanged(input,true)
input.scripts.OnTabPressed(input)
assert(not focus and P.tool.items[1].label=='Whisper Paul-Realm')
local review=P.toolButtons[1]
review.scripts.OnMouseDown(review,'LeftButton')
P:Act('close');assert(P:GetText()=='paul')
P:ReviewWhisperName('Polly-Anvil')
review.scripts.OnClick(review,'LeftButton')
assert(P.tool and P.tool.title=='Check player' and P.searchField,'held press accepted a replacement player')
P:Act('close')
P:Act('close');assert(P:GetText()=='Keep this private' and P.tool.title=='Whisper')
P:CloseTools();assert(findPlayer())
function RegionalUniqueNamesEnabled() return true end
for _,text in ipairs({'','/g test','one two three','Name-','Alpha#1234','A;B','Name|B'}) do
 P:SetText(text);P:ApplySearchField();assert(not P.tool and not P:BuildMacroText())
end
P:SetText('');P:BeginPhysicalTyping();assert(focus==input)
input.text='First Last';input.scripts.OnTextChanged(input,true)
input.scripts.OnEnterPressed(input)
assert(not focus and P.tool.title=='Check player')
P:Act('select');assert(P:VoiceDestination()=='/w First-Last' and P:GetText()=='')
P:SetText('Hello');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/w First-Last Hello')
P:RememberIncomingVoiceWhisper('VÁlora-Aerie','WHISPER',nil,'Hí Šyla')
P:RememberIncomingVoiceWhisper('Valora-Aerie','WHISPER',nil,'Other player')
P:ChooseRoute('WHISPER','VÁlora-Aerie')
assert(P:IncomingLines(P:VoiceDestination())[1]=='Hí Šyla')
P:SetText('');assert(P:DraftPhrase('voilà') and P:GetText()=='voilà')
assert(P:DraftPhrase('Prêt') and P:GetText()=='voilà Prêt')
P:PrepareSend()
assert(P.sendButton.attrs.macrotext=='/w VÁlora-Aerie voilà Prêt')
assert(not P:MatchesKeyboardSend('voilà Prêt','WHISPER','Valora-Aerie'))
assert(P:MatchesKeyboardSend('voilà Prêt','WHISPER','VÁlora-Aerie'))
P:Learn('Café VÁlora')
assert(P.db.words['café'] and P.db.words['vÁlora'])
P:SetText('');P:ChooseRoute('WHISPER','First Last')
assert(P:GetText()=='Hello')
P:Close();clock=clock+301;P.openBindingOwner.scripts.OnUpdate(P.openBindingOwner,.1);assert(#P.speakers==0)
P:Open();assert(findPlayer());P:SetText('Partial')
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_REGEN_DISABLED')
assert(not P.open and not P.searchField and P:GetText()=='Hello' and not focus)
print('PASS targeted whisper, controller and mouse, chat names, name review, draft isolation, expiry and combat')
assert(#sent==sentBefore and #deliveries==0)
""")
