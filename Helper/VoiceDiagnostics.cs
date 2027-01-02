using System;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;

partial class VoicePTT {
 static uint probeCopySequence;
 // A slow game frame can deliver the original copy after the first check.
 // Only wait for that same copy. Never repeat Ctrl+C or change chat focus.
 static bool AwaitProbeCopy(uint before,uint current,long late,bool held){
  return held&&before!=0&&before==current&&late>=0&&late<240;
 }
 static bool FreshTransportCopy(uint before,uint after,string previous,string value) {
  return before!=0 && after!=0 && before!=after && !string.IsNullOrEmpty(value) && value!=previous;
 }
 static int probeStage;static long probeDeadline;
 static string probeClipboard,probeOwned,probeToken,pendingTestWords="";
 static bool probeResult,microphoneTest,reviewWaitingRelease;
 static bool probeRecover;
 static bool ParseProbeDetails(string value,out string token,out bool test,out bool recover,out string destination,out string destinationLabel){
  token=destination=destinationLabel=null;test=recover=false;
  var legacy=Regex.Match(value??"",@"\APCVQ1;([0-9.]{1,40});(NORMAL|TEST)\z");
  if(legacy.Success){token=legacy.Groups[1].Value;test=legacy.Groups[2].Value=="TEST";return true;}
  var m=Regex.Match(value??"",@"\APCVQ2;([0-9.]{1,40});(NORMAL|TEST|RECOVER);([A-Za-z0-9% ._-]{0,600});([A-Za-z0-9% ._-]{0,600})\z");
  if(!m.Success)return false;
  if(!Regex.IsMatch(m.Groups[3].Value,@"\A(?:[A-Za-z0-9 ._-]|%[0-9A-F]{2})*\z")||!Regex.IsMatch(m.Groups[4].Value,@"\A(?:[A-Za-z0-9 ._-]|%[0-9A-F]{2})*\z"))return false;
  destination=Uri.UnescapeDataString(m.Groups[3].Value);destinationLabel=Uri.UnescapeDataString(m.Groups[4].Value);
  if(destination.Length>0&&!ValidPrefix(destination)||destinationLabel.Length>200||Regex.IsMatch(destinationLabel,@"[\p{Cc}|]"))return false;
  token=m.Groups[1].Value;test=m.Groups[2].Value=="TEST";recover=m.Groups[2].Value=="RECOVER";return true;
 }
 static bool ParseVoiceProbe(string value,out string token,out bool test){bool recover;string cmd,label;return ParseProbeDetails(value,out token,out test,out recover,out cmd,out label);}
 static string VoiceStatusRecord(string token,string state,int micLevel,string words) {
  return "PCVS1;"+token+";"+state+";"+Math.Max(0,Math.Min(100,micLevel))+";"+Uri.EscapeDataString(Clean(words,300));
 }
 static void RestoreProbeClipboard() {
  if(probeOwned!=null&&Clip()==probeOwned) {
   if(string.IsNullOrEmpty(probeClipboard))Clipboard.Clear();else Clipboard.SetText(probeClipboard);
  }
  probeOwned=null;
 }
 static void BeginVoiceProbe(bool result) {
  if(VoiceConflict()){phase="idle";Status("PadChat voice shortcut conflict. Check Help > Voice diagnostics and reload.",6000);return;}
  if(!PlainClipboard()){phase="idle";Status("Clipboard has an image, file or formatted data. Copy plain text before dictating.",6000);return;}
  ReleaseOwnedVoiceTransport();
  probeResult=result;probeRecover=false;probeClipboard=Clip();probeOwned=null;probeStage=1;
  phase="probe";Bridge(0x71);probeDeadline=Now+140;
 }
 static void AdvanceVoiceProbe(bool held) {
  if(probeStage==0||Now<probeDeadline)return;
  if(!SameGame()){probeStage=0;RestoreProbeClipboard();phase="idle";hideAt=0;badge.Hide();return;}
  if(probeStage==1){if(Clip()!=probeClipboard){Cancel("Clipboard changed. Try again.");return;}probeCopySequence=GetClipboardSequenceNumber();Keys(0x11,0x43);probeStage=2;probeDeadline=Now+120;return;}
  if(probeStage==2) {
   if(AwaitProbeCopy(probeCopySequence,GetClipboardSequenceNumber(),Now-probeDeadline,held))return;
   string value=Clip();bool test,recover;string token,destination,destinationLabel;
   bool fresh=FreshTransportCopy(probeCopySequence,GetClipboardSequenceNumber(),probeClipboard,value);
   if(!fresh||!ParseProbeDetails(value,out token,out test,out recover,out destination,out destinationLabel)) {
    // No response and unrelated clipboard content both leave recording off.
    probeStage=0;phase="idle";ReleaseOwnedVoiceTransport();
    Status(probeResult?"Voice test ended. Reopen Voice diagnostics to try again.\nNothing sent.  PC-VOICE-BRIDGE":
     "Voice paused. No recording started.\nClose empty WoW chat with Circle / B or Esc.\nFor whispers, use [Reply] or Inbox.  PC-VOICE-BRIDGE",5500);return;
   }
   probeOwned=value;probeToken=token;microphoneTest=test;probeRecover=recover;
   if(recipeCapture&&(!held||!RecipeOnly(test,recover,destination,destinationLabel))){
    probeStage=0;phase="idle";RestoreProbeClipboard();ReleaseOwnedVoiceTransport();
    Status("Recipe microphone stayed off. Hold Square / X in Recipes and wait for green.",3000);return;
   }
   if(!test&&!recover&&destination==""){probeStage=0;phase="idle";RestoreProbeClipboard();ReleaseOwnedVoiceTransport();Status("Chat unavailable: "+destinationLabel+"\nTap PTT to choose another channel.",5000);return;}
   if(!probeResult){recordingHints=HintProfile(ref destinationLabel);recordingCommand=destination;recordingLabel=destinationLabel;}

   if(probeResult&&!test){RestoreProbeClipboard();probeStage=0;phase="idle";Bridge(0x7A);Status("Microphone test finished; nothing sent.",4000);return;}
   // The initial copy establishes the route. Normal dictation needs no
   // status paste. WoW may have refocused the search field since that copy.
   if(!test&&!recover) {
    if(Clip()!=value){Cancel("Clipboard changed. Try again.");return;}
    probeStage=3;probeDeadline=Now;return;
   }
   string state=probeResult?"test":!voiceEnabled?"disabled":ready?"ready":"loading";
   string record=recover?RecoveryRecord(token):VoiceStatusRecord(token,state,level,probeResult?pendingTestWords:"helper-0.2.4-beta.6");
   if(Clip()!=value){Cancel("Clipboard changed. Try again.");return;}
   Clipboard.SetText(record);probeOwned=record;Keys(0x11,0x56);
   probeStage=3;probeDeadline=Now+140;return;
  }
  if(probeStage==3) {
   probeStage=0;RestoreProbeClipboard();Bridge(0x7A);
   if(probeRecover){phase="idle";CopyFailedMessage();return;}
   if(probeResult){phase="idle";Status("Microphone test — nothing sent\nPeak/last level: "+level+"%\n"+Clean(pendingTestWords,300),6500);pendingTestWords="";return;}
   if(!voiceEnabled||!ready||!held){
    phase="idle";
    if(!held)Status("Released before the microphone was ready; nothing sent.\nHold PTT and wait for the green cue.",2500);
    else if(rescanUntil!=0)Status("Waiting for your saved microphone. Reconnect it, release PTT and try again.",3500);
    else if(!ready)Status("Companion connected; speech model is loading. Try again shortly.",3500);
    else Status("Voice typing is disabled.",2500);
    return;
   }
   BeginRecording();
  }
 }
 static bool RequiresReview(bool test,bool enabled){return !test&&enabled;}
 static void TestVoiceDiagnostics() {
  if(!AwaitProbeCopy(1,1,0,true)||!AwaitProbeCopy(1,1,239,true)||AwaitProbeCopy(1,1,240,true)
   ||AwaitProbeCopy(1,2,1,true)||AwaitProbeCopy(1,1,1,false)||AwaitProbeCopy(0,0,0,true))throw new Exception("Probe copy wait failed");
  if(!FreshTransportCopy(1,2,"original","marker")||FreshTransportCopy(1,1,"original","marker")||
     FreshTransportCopy(0,2,"original","marker")||FreshTransportCopy(1,0,"original","marker")||
     FreshTransportCopy(1,2,"marker","marker"))throw new Exception("Stale transport copy accepted");
  string token;bool test;
  if(!ParseVoiceProbe("PCVQ1;12.34;TEST",out token,out test)||!test||token!="12.34")throw new Exception("Mic test query failed");
  if(!ParseVoiceProbe("PCVQ1;12;NORMAL",out token,out test)||test)throw new Exception("Normal query failed");
  foreach(string value in new[]{"/s hello","PCVQ1;12;SEND","PCVQ1;12;TEST\n","PCVQ1;bad;TEST"})
   if(ParseVoiceProbe(value,out token,out test))throw new Exception("Unsafe status query accepted");
  if(!VoiceStatusRecord("1","test",180,"a\n|b").StartsWith("PCVS1;1;test;100;")||RequiresReview(true,true)||!RequiresReview(false,true)||RequiresReview(false,false))throw new Exception("Diagnostics/review isolation failed");
  Console.WriteLine("PASS: bounded status protocol, microphone-test delivery isolation and optional review decisions.");
 }
}
