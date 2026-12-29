"""On-screen controller editing with real Lua, mock WoW endpoints."""
from pathlib import Path
src=Path(__file__).with_name("test-word-fix.py")
env={"__file__":str(src)}
exec(src.read_text(encoding='utf8').split('speak("need a heeler')[0],env)
run=env['run']
run("""
function place()
 P:Act('suggest');press('PADDUP');press('PAD1')
 assert(P.topKey=='cursor' and not P.sendButton:IsShown())
end
local a,b,c='café ','한글, ','Sungrass'
P:SetText(a..b..c);place()
local route=P:VoiceDestination()
for _,i in ipairs({#a+#b,#a,0,0}) do
 press('PADLSHOULDER');assert(P.caret.pos==i and P.topKey=='cursor')
end
for _,i in ipairs({#a,#a+#b,#a+#b+#c,#a+#b+#c}) do
 press('PADRSHOULDER');assert(P.caret.pos==i and not P.tool)
end
press('PAD2');assert(P:VoiceDestination()==route and P:GetText()==a..b..c)
local m=P.model
local function complete(text,caret,word,expected)
 P:SetText(text);m.pos=caret;P:Refresh()
 for col,key in ipairs(m.rows[1]) do
  if key.word==word then
   m.row=1;m.col=col;press('PAD1')
   assert(m.text==expected,m.text)
   if text~=expected then P:Edit('undo');assert(m.text==text) end
   return
  end
 end
 error('no match for '..word)
end
complete('Need hea please',8,'heal','Need heal please')
complete('Need hea, please',8,'heal','Need heal, please')
complete('Hel',3,'hello','Hello ')
local pad=string.rep('x',214)..' '
complete(pad..'hel',218,'hello',pad..'hello')
complete('Hello friend',3,'hello','Hello friend')
complete('helworld',3,'hello','hello world')
complete(a..'hea!',#a+3,'heal',a..'heal!')
P:SetText('');P:Refresh()
P.db.voiceOptions.enabled=true
""")
env["speak"]('Meet us at Whaling caverns.')
run("""
local m=P.model
assert(m.rows[1][1].action=='undoVoice' and m.rows[1][2].action=='fixName')
assert(m.text=='Meet us at Whaling caverns.' and P.keyboardHint.text:find('Wailing Caverns'))
P:Act('suggest');press('PADDRIGHT')
assert(P.preview.text:find('[Whaling caverns]',1,true) and P.hint.text:find('Wailing Caverns'))
press('PAD1')
assert(m.text=='Meet us at Wailing Caverns.' and m.rows[1][1].label=='Undo fix',m.text)
press('PAD1');assert(m.text=='Meet us at Whaling caverns.')
P:SetText('sun grass in my draft');P:DraftPhrase('please');assert(not m.voiceUndo.nameFix)
P:SetText('');P:DraftPhrase('buy sun grass please');P:AcceptNameFix()
assert(m.text=='buy Sungrass please',m.text)
P:SetText('');P:DraftPhrase('xWhaling caverns and sun grassy');assert(not m.voiceUndo.nameFix)
P:SetText('');P:DraftPhrase('sun grass');P:SetText('new draft');P:AcceptNameFix();assert(m.text=='new draft')
assert(#sent==0)
""")
print("PASS word jumps, cursor-aware suggestions, one-step voice spelling fixes and undo")
