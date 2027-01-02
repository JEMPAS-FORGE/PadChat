"""Exercise focused native fields with the same probe, ready, paste and receipt as the helper."""
from pathlib import Path
import runpy
import urllib.parse
import zlib

root = Path(__file__).resolve().parents[1]
lua = runpy.run_path(str(root / 'Tests/test-runtime.py'))['l']
for module in ('BNetWhispers.lua', 'VoiceField.lua', 'VoiceDirect.lua'):
    lua.execute((root / 'PadChat' / module).read_text(encoding='utf-8'), 'PadChat', lua.globals().P)

lua.execute("""
P:Close();focus=nil;combat=false;P:InitPTT()
function IsControlKeyDown() return true end
function IsShiftKeyDown() return true end
function IsAltKeyDown() return false end
function switch(nextBox)
 local old=focus;focus=nextBox
 if old and old~=nextBox and old.keys and old.keys.OnEditFocusLost then old.keys.OnEditFocusLost(old) end
 if old and old~=nextBox and old.chatFrame and old.text=='' then
  if old.classic then old.shown=false else old.kind='SAY' end
 end
end
function P.pttBox:SetFocus() switch(self) end
bnTag='Example#0000'; bnOK=true; deliveries={}
function BNGetNumFriends() return 1 end
local function friend() return {bnetAccountID=17,battleTag=bnTag,accountName='Friend',gameAccountInfo=not companionOnly and {isOnline=true} or nil} end
C_BattleNet={GetFriendAccountInfo=friend,GetAccountInfoByID=friend,SendWhisper=function(id,msg)
 if not bnOK then return false end
 table.insert(deliveries,{target=id,body=msg});return true
end}
C_ChatInfo={SendChatMessage=function(msg,kind,lang,target)
 assert(kind=='WHISPER');table.insert(deliveries,{target=target,body=msg})
end}
function native(text)
 local box=CreateFrame('EditBox');box.text=text;box.caret=#text;box.keys={};box.shown=true
 function box:HookScript(key,fn) self.keys[key]=fn end
 function box:IsObjectType(k) return k=='EditBox' end
 function box:IsVisible() return self.shown end
 function box:IsEnabled() return not self.disabled end
 function box:IsProtected() return self.protected end
 function box:IsPassword() return self.password end
 function box:IsNumeric() return self.numeric end
 function box:GetMaxLetters() return self.limit or 0 end
 function box:GetMaxBytes() return 0 end
 function box:GetCursorPosition() return self.caret end
 function box:SetCursorPosition(p) self.caret=p end
 function box:SetFocus() switch(self) end
 function box:SetText(words) self.text=words;self.caret=#words end
 function box:Insert(words)
  self.text=self.text:sub(1,self.caret)..words..self.text:sub(self.caret+1);self.caret=self.caret+#words
 end
 return box
end
function whisper(classic)
 local b=native('');b.kind='BN_WHISPER';b.target='Example#0000';b.classic=classic
 b.chatFrame={editBox=b,IsVisible=function() return true end}
 function b:GetChatType() return self.kind end
 function b:GetTellTarget() return self.target end
 function b:SetChatType(k) self.kind=k end
 function b:SetTellTarget(n) self.target=n end
 return b
end
function probe()
 b:SetFocus();P:PollOpeningChord(.04);b.keys.OnKeyDown(b,'F2')
 assert(P.voiceField and focus==P.pttBox and P.voiceProbeMarker:find('%%2Fsearch'))
 local query=P.voiceProbeToken;P:PrepareVoiceProbe();assert(query==P.voiceProbeToken)
 P:ReadVoiceStatus('PCVS1;'..query..';ready;0;')
 assert(focus==b and b:IsVisible() and P.voiceField.phase=='recording')
end
function prepare()
 b.keys.OnKeyDown(b,'F10')
 assert(focus==P.pttBox);local marker=P.pttBox:GetText()
 P:PreparePTT();assert(marker==P.pttBox:GetText())
 return marker
end
""")

def stage(words):
    marker = lua.eval('prepare()')
    token, route, _ = marker.removeprefix('CKPTT_READY3:').split(';')
    assert route.startswith('/search ')
    checksum = zlib.adler32((route+'\n'+words).encode())
    packet = f"PCVD1;1;{token};{route};{urllib.parse.quote(words,safe='-._~')};{checksum}"
    lua.execute("P:ReceiveDirectVoice(...);assert(P.directVoicePending);P:PTTReleaseFocus()",packet)

for setup, words, expected in [
    ("b=native('ABC xyz');b.caret=4", "two ", "ABC two xyz"),
    ("b=native('line one\\nline two')", "three", "line one\nline two three"),
    ("b=native('');b.numeric=true", "123", "123"),
    ("b=native('');AuctionatorShoppingFrame={SearchOptions={SearchString=b}}", "Copper ore.", "Copper ore"),
    ("b=native('');AuctionatorCancellingFrame={SearchFilter=b}", "Ore 1.5!", "Ore 1.5"),
    ("b=native('');BrowseName=b", "Ore?", "Ore"),
    ("b=native('')", "Copper ore.", "Copper ore."),
]:
    lua.execute(setup+";probe()")
    stage(words)
    lua.execute("P:CommitDirectVoice();assert(P.pttBox:GetText():find('ISSUED'));P:PTTReleaseFocus()")
    assert lua.eval("b.text")==expected
    assert lua.eval("focus==b and not P.voiceField and (not b.kind or (b.kind=='BN_WHISPER' and b.target=='Example#0000'))")

for setup,target,expected in [
    ("companionOnly=true;b=whisper(true)",17,"Hello."),
    ("companionOnly=false;b=whisper(true)",17,"Hello."),
    ("b=whisper(false);b:SetText('Hi')",17,"Hi Hello."),
    ("b=whisper(false);b.kind='WHISPER';b.target='Friend-Realm'","Friend-Realm","Hello."),
]:
    lua.execute(setup+";probe()")
    n=lua.eval('#deliveries')
    stage("Hello.")
    assert lua.eval('#deliveries')==n
    lua.execute("P:CommitDirectVoice();assert(P.pttBox:GetText():find('ISSUED'));P:CommitDirectVoice();P:PTTReleaseFocus()")
    assert lua.eval('#deliveries')==n+1 and lua.eval('deliveries[#deliveries].target')==target
    assert lua.eval('deliveries[#deliveries].body')==expected and lua.eval("focus==b and b.text==''")
# The original native whisper and the dictated body keep every UTF-8 byte.
for name in ('Islà','Válor-Ånvïl','Łódź','Árie-Vale'):
    lua.execute("b=whisper(false);b.kind='WHISPER';b.target=...;b:SetText('Hí');probe()",name)
    n=lua.eval('#deliveries')
    stage("Šyla voilà")
    lua.execute('P:CommitDirectVoice();P:PTTReleaseFocus()')
    assert lua.eval('#deliveries')==n+1 and lua.eval('deliveries[#deliveries].target')==name
    assert lua.eval('deliveries[#deliveries].body')=='Hí Šyla voilà'
# Account reuse, API refusal, and other text fields cannot send a whisper.
for change, result in [("bnOK=false","ERROR"),("bnTag='Changed#0000'","REFUSED")]:
    lua.execute("bnOK=true;bnTag='Example#0000';b=whisper(false);probe()")
    n=lua.eval('#deliveries')
    stage("Invite please.")
    lua.execute(change+";P:CommitDirectVoice()")
    assert result in lua.eval('P.pttBox:GetText()') and lua.eval('#deliveries')==n
    lua.execute("P:PTTReleaseFocus();assert(b.text=='Invite please.')")
lua.execute("bnOK=true;bnTag='Example#0000'")
count_before_refusals=lua.eval('#deliveries')
# A numeric ID or account name can resolve to a different BattleTag even
# when the native box looks unchanged. Never type into that conversation.
for target in (17,'Friend'):
    lua.execute("bnTag='Example#0000';b=whisper(false);b.target=...;b:SetText('Before');probe()",target)
    stage('private')
    lua.execute("bnTag='Reassigned#0000';P:CommitDirectVoice();P:PTTReleaseFocus()")
    assert lua.eval("b.text=='Before'") and lua.eval('#deliveries')==count_before_refusals
lua.execute("bnTag='Example#0000'")
for change in ["b.target='Someone else'","b.text='edited elsewhere'","b.caret=1","switch(native('other'))","b.shown=false","combat=true"]:
    lua.execute("b=whisper(false);b.text='hi';b.caret=2;probe();"+change)
    lua.execute("P:PreparePTT(); assert(not P.directVoiceToken); combat=false;P:AbortDirectVoice()")
for change in ["b.target='Changed'","combat=true","b.text='replaced'"]:
    lua.execute("b=whisper(false);probe()")
    stage("hello")
    lua.execute(change+";P:CommitDirectVoice();assert(not b.text:find('hello'));combat=false;P:AbortDirectVoice()")
for prop in ["password","protected","disabled"]:
    lua.execute("b=native('private');b."+prop+"=true;b:SetFocus();P:PrepareVoiceProbe();assert(not P.voiceProbeToken and focus==b)")
lua.execute("switch(nil);P:RememberVoiceChannel('SAY');P:PrepareVoiceProbe();assert(P.voiceProbeMarker:find('%%2Fs;SAY'));P:AbortDirectVoice()")
assert lua.eval('#deliveries')==count_before_refusals
print("PASS: controller commit sends each native whisper once, including a Battle.net app friend, across both chat styles, insertion at caret, multiline and numeric fields, ordinary chat, changed target/focus/drafts and restricted inputs.")

