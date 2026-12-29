"""Real addon Lua with simulated controls. No hardware, network or chat."""
from pathlib import Path
src=Path(__file__).with_name('test-word-fix.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('def speak')[0],env)
run=env['run']
run("""
local m=P.model
P:SetText('Need hea please');m.pos=8;P:Refresh()
for i,key in ipairs(m.rows[1]) do
 if key.word=='heal' then m.row=1;m.col=i;press('PAD1');break end
end
assert(m.text=='Need heal please' and m.pos==9)
local steps=#m.back
press('PAD4');assert(m.pos==10 and m.text=='Need heal please' and #m.back==steps)
m:Insert('now ');assert(m.text=='Need heal now please')
P:Edit('undo');assert(m.text=='Need heal please' and m.pos==10)
P:SetText('/s a b');m.pos=4;press('PAD4');assert(m.text=='/s a  b')
for _,unit in ipairs({'e\u0301','か\u3099','は\u309a','\u1100\u1161\u11a8','가\u11a8','語','藥','谢','한','😀'}) do
 local s='a'..unit..'z'
 P:SetText(s);m.pos=1;P:Refresh()
 P:Act('suggest');press('PADDUP');press('PAD1')
 assert(P.topKey=='cursor' and P.caret.pos==1)
 press('PADDRIGHT');assert(P.caret.pos==1+#unit)
 press('PADDLEFT');assert(P.caret.pos==1)
 press('PADDRIGHT');press('PAD1');press('PAD3')
 assert(m.text=='az' and m.pos==1,m.text)
 P:Edit('undo');assert(m.text==s and m.pos==1+#unit)
end
print('PASS smart space, literal command, movement, deletion and undo across 10 text samples')
""")
run("""
P:SetText('')
assert(P:ChooseRoute('WHISPER','Amber-Realm'))
P:SetText('private A');local a=P.model
a.row=5;a.col=5;P:Refresh()
assert(P:ChooseRoute('WHISPER','Blue-Realm'))
P:SetText('private B');local b=P.model
P:RememberVoiceChannel('WHISPER','Amber-Realm')
assert(P.draftRoute~=P.displayRoute)
-- Deliberately select the passively displayed channel. Resume its real draft.
assert(P:ChooseRoute('WHISPER','Amber-Realm'))
assert(P.model==a and P:GetText()=='private A' and P.draftRoute==P.displayRoute)
assert(a.row~=5 and #sent==0)
P:RememberVoiceChannel('YELL')
assert(P:ChooseRoute('SAY'));assert(P:GetText()=='')
assert(P:ChooseRoute('YELL'));assert(P:GetText()=='')
P:Wheel()
assert(P.tool.items[8].wheelCaption=='Recent (2)')
P:Act('left');P:Act('select')
assert(P.tool.title=='Recent' and P.tool.index==1)
assert(P.tool.items[1].label:find('Amber') and P.tool.items[2].label:find('Blue'))
assert(not P.tool.items[3].resume)
P:Act('right');press('PAD1')
assert(P.model==b and P.db.draft=='private B' and P:VoiceDestination()=='/w Blue-Realm')
assert(P:ChooseRoute('SAY'));assert(P:GetText()=='')
-- Passively enter a parked channel from an empty draft, then start typing.
P:RememberVoiceChannel('WHISPER','Blue-Realm')
P:SetText('other text')
assert(not P:ChooseRoute('WHISPER','Blue-Realm'))
assert(not P:ChooseRoute('WHISPER','Amber-Realm'))
assert(P:VoiceDestination()=='/w Blue-Realm' and P:GetText()=='other text')
P:SetText('');assert(P:ChooseRoute('WHISPER','Amber-Realm'))
assert(P.model==a and P:GetText()=='private A')
assert(P:ChooseRoute('WHISPER','Blue-Realm'))
assert(P.model==b and P:GetText()=='private B')
P:SetText('');P:ChooseRoute('SAY');P:Wheel()
assert(P.tool.items[8].wheelCaption=='Recent (1)')
P:Act('left');press('PAD1');press('PAD1')
assert(P.model==a and #sent==0)
P:SetText('');P:ChooseRoute('SAY');P:Wheel()
assert(not P.tool.items[8].wheelCaption and #sent==0)
P:CloseTools()
print('PASS draft identity, resume order, safe focus, passive changes, conflict rollback and counts')
""")
