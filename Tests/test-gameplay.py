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
 assert(P.open and P.model.rows[1][1].label=='Target',P.model.rows[1][1].label)
 P.model.row=1;P.model.col=1;P:Act('select');assert(P.tool and P.tool.items[1].label=='Whisper')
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
P.model.row=1;P.model.col=1;P:Act('select');assert(P.tool and #P.tool.items==3)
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
