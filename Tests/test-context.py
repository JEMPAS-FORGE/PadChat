"""Generate real probe markers from the extracted package and check compiled helper compatibility."""
from pathlib import Path
import tempfile, subprocess, json
root=Path(__file__).resolve().parents[1]
fixture=root/'Tests/test-options-experience.py'
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:ShowVoiceOptions();assert(P.pendingVoice.autoHints and not P:UXDirty())
P.autoHints.scripts.OnClick();assert(P:UXDirty() and P.db.voiceOptions.autoHints)
P:UXAction('activate');assert(not P:UXDirty())
P.autoHints.scripts.OnClick();assert(P:UXSave());P:InitVoiceOptions()
assert(P.db.voiceOptions.autoHints==false and P.db.voiceOptions.vocabulary=='')
P.uxAllowHide=true;P.optionsFrame:Hide()
function IsInInstance() return true,'party' end
function panel() return {IsVisible=function() return true end} end
P:RememberVoiceChannel('SAY')
""")
cases=[]
def probe(setup,profile,cmd='/s',label='SAY'):
    marker,request,original=l.execute(setup+"""
    local before=P:VoiceDestination()
    P:PrepareVoiceProbe()
    assert(P.lastSpeechHints==... and P:VoiceDestination()==before and #sent==0,P.lastSpeechHints)
    local marker=P.pttBox:GetText()
    P:PTTReleaseFocus()
    local c,n=P:VoiceTransportDestination()
    P:AbortDirectVoice()
    return marker,c,n
    """,profile)
    assert request==cmd and original==label,(request,original)
    cases.append([marker,profile,cmd,label])
probe('', 'Manual')
probe('P.db.voiceOptions.autoHints=true','Dungeon')
probe('QuestFrame=panel()','Quest')
# The first visible frame precedes SHOW. No voice routing in that gap.
l.execute("AuctionHouseFrame=panel();P:PrepareVoiceProbe();assert(P.auctionVoiceID=='returning' and P:SpeechHintProfile('Buy')=='Trade')")
# Open AH without a selected input must never fall through to Say.
l.execute("P.auctionOpen=true;P.auctionVisit=1;P:PrepareVoiceProbe();assert(P.auctionVoiceID=='no-field' and not P.voiceProbeToken and #sent==0)")
probe("P.auctionOpen=nil;AuctionHouseFrame=nil;ProfessionsFrame=panel()","Trade")
l.execute("ProfessionsFrame=nil")
probe("AuctionHouseFrame=nil;QuestFrame=nil;function IsInInstance() return true,'raid' end","Dungeon")
probe("function IsInInstance() return false,'none' end","General")
probe("function IsInInstance() error('unavailable') end","General")
probe("IsInInstance=nil;P:RememberVoiceChannel('WHISPER','Friend-Realm');QuestLogFrame=panel()","Quest","/w Friend-Realm","Whisper Friend-Realm")
probe("""function GetChannelList() return 7,'Trade - City',false end
function GetChannelName(id) return id==7 and 7 or 0 end
P:RememberVoiceChannel('CHANNEL',7)""","Trade","/7","Trade")
probe('P.db.voiceOptions.autoHints=false','Manual','/7','Trade')
l.execute("""
P.db.voiceOptions.autoHints=true
P.searchField={number=true};assert(P:SpeechHintProfile('Buy quantity')=='Number')
P.searchField={label='Auction House'};assert(P:SpeechHintProfile('Auction House search')=='Trade')
P.searchField={label='Professions'};assert(P:SpeechHintProfile('Professions search')=='Trade')
P.searchField={label='Settings'};assert(P:SpeechHintProfile('Settings search')=='Manual')
P.searchField=nil;BrowseName={};P.voiceField={box=BrowseName};assert(P:SpeechHintProfile('Text field')=='Trade')
P.voiceField=nil;QuestLogFrame=nil;P:RememberVoiceChannel('SAY')
P:ShowVoiceOptions();P.voiceRecoveryRequested=true;P:PrepareVoiceProbe()
assert(P.pttBox:GetText():match(';RECOVER;') and not P.pttBox:GetText():find('%%5B'))
P:AbortDirectVoice()
""")
print("Context tests")
print('PASS saved toggle, profile priority, missing game API, numeric and field routing, untouched recovery')
# Use only the pure parser and hint functions of the isolated helper candidate.
with tempfile.TemporaryDirectory(dir=root) as tmp:
    t=Path(tmp)
    src=t/'Wire.cs'
    src.write_text(r'''using System;
using System.Reflection;
class Check {
 static void Main(string[] cases){
 var helper=Assembly.LoadFrom(@"'''+str(root/'Payload/App/PadChatVoice.exe')+r'''").GetType("VoicePTT");
 var flags=BindingFlags.NonPublic|BindingFlags.Static;
 for(int i=0;i<cases.Length;i+=4){
  object[] probe={cases[i],null,false,false,null,null};
  if(!(bool)helper.GetMethod("ParseProbeDetails",flags).Invoke(null,probe))throw new Exception("Bad probe");
  object[] label={probe[5]};
  string profile=(string)helper.GetMethod("HintProfile",flags).Invoke(null,label);
  if(profile!=cases[i+1]||(string)probe[4]!=cases[i+2]||(string)label[0]!=cases[i+3])throw new Exception("Changed profile or destination");
  string hints=(string)helper.GetMethod("SessionTerms",flags).Invoke(null,new object[]{profile,""});
  if(hints.Contains("Friend")||(profile=="Manual")!=(hints.Length==0))throw new Exception("Unexpected hints");
 }
}
}''',encoding='utf8')
    exe=t/'Wire.exe'
    subprocess.run(['C:/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe','/nologo','/target:exe','/platform:x64','/out:'+str(exe),str(src)],check=True)
    subprocess.run([str(exe)]+sum(cases,[]),check=True,timeout=10)
print('PASS 10 Lua probes parsed by compiled helper with exact chat command and display label retained')
