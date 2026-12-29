using System;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;
partial class VoicePTT {
 static string voiceVocabulary="";
 static bool micRecoveryPending,controllerPreviouslySeen,micNeedsCheck;
 static string MicrophoneHealth(string state){
  return state=="ready"&&micNeedsCheck?"microphone-check-required":state;
 }
 static bool ValidVocabulary(string value) {
  if(value==null)value="";
  if(Encoding.UTF8.GetByteCount(value)>600||Regex.IsMatch(value,@"[\p{Cc}/;|""\\]"))return false;
  int count=0;
  foreach(string part in value.Split(',')) {
   string term=part.Trim();if(term.Length==0)continue;
   if(++count>32||Encoding.UTF8.GetByteCount(term)>60||!Regex.IsMatch(term,@"\A[\p{L}\p{N} .'-]+\z"))return false;
  }
  return true;
 }
 static void WriteVocabulary(string profile="Manual") {
  if(worker!=null&&!worker.HasExited){worker.StandardInput.WriteLine(json.Serialize(new{cmd="vocabulary",text=SessionTerms(profile,voiceVocabulary)}));worker.StandardInput.Flush();}
 }
 // After an interruption, refresh the device list in the existing isolated
 // enumerator. It does not open an input stream or edit the pinned setting.
 static long rescanAt,rescanUntil,scanGeneration=-1;
 static int rescanCount;
 static bool UniqueSavedInput(Dictionary<string,object> data){
  object v;
  if(data.ContainsKey("error")||!data.TryGetValue("selected",out v))return false;
  var selected=v as Dictionary<string,object>;
  object selectedName,api,devices;
  if(selected==null||!selected.TryGetValue("name",out selectedName)||String.IsNullOrEmpty(selectedName as string)||
    !selected.TryGetValue("hostapi",out api)||!data.TryGetValue("devices",out devices)||
    !(devices is System.Collections.IEnumerable))return false;
  string host=api as string;
  if(host!="WindowsDefault"&&host!="MME")return false;
  int count=0;
  foreach(var entry in (System.Collections.IEnumerable)devices){
   var option=entry as Dictionary<string,object>;
   object name,deviceApi;
   if(option==null||!option.TryGetValue("name",out name)||!option.TryGetValue("hostapi",out deviceApi))return false;
   if((name as string)==(string)selectedName&&(deviceApi as string)==host)count++;
  }
  return count==1;
 }
 static bool WaitingForInput(){
  if(rescanUntil==0)return false;
  if(!voiceEnabled||pendingGameSettings!=null||microphoneWindow!=null&&!microphoneWindow.IsDisposed||
    worker!=null||Now>=rescanUntil){rescanUntil=0;scanGeneration=-1;return false;}
  if(phase=="idle"&&microphoneDeadline==0&&Now>=rescanAt){
   rescanAt=Now+Math.Min(15000,2000*(1<<Math.Min(3,rescanCount++)));
   try{StartMicrophoneEnumeration();scanGeneration=System.Threading.Interlocked.Read(ref microphoneGeneration);}
   catch(Exception){scanGeneration=-1;}
  }
  return true;
 }
 static void ObserveSavedInput(Dictionary<string,object> data){
  if(rescanUntil==0||scanGeneration!=System.Threading.Interlocked.Read(ref microphoneGeneration))return;
  scanGeneration=-1;
  if(!UniqueSavedInput(data))return;
  rescanUntil=0;workerRetryAt=Now;
 }
 static bool neutralRequired;
 static bool FreshPad(bool changed,bool connected,uint buttons,uint mask){
  if(!connected){neutralRequired=false;return false;}
  if(changed)neutralRequired=(buttons&mask)!=0;
  if((buttons&mask)==0)neutralRequired=false;
  return !neutralRequired;
 }
 static string VoiceBadge(string state,bool enabled,bool loaded,bool audio,bool missing){
  if(!enabled)return "Off";
  if(missing)return "Mic disconnected";
  if(!loaded)return "Loading";
  switch(state){
   case "probe":return "Connecting";
   case "recording":return audio?"Listening":"Starting mic";
   case "processing":return "Processing";
   case "review":return "Review";
   case "idle":return "Ready";
   default:return "Finishing";
  }
 }
 static long badgeAt;
 static void UpdateTrayBadge(){
  if(microphoneTray==null||Now<badgeAt)return;
  badgeAt=Now+400;
  var state=VoiceBadge(phase,voiceEnabled,ready,overlayMicReady,rescanUntil!=0);
  var pad=inputSource=="ambiguous"?"Choose controller":inputSource=="none"?"No controller":"Controller connected";
  if(!voiceShortcutConfigured&&state=="Ready")state="Finish setup";
  var label="PadChat - "+state+" | "+pad;
  if(microphoneTray.Text!=label)microphoneTray.Text=label;
 }
 static void RecoverMicrophone() {
  // One fresh backend after a physical recording fails. It re-enumerates inputs
  // but never reopens a microphone or resumes speech without another PTT press.
  micNeedsCheck=true;StopWorker();ready=false;workerRetryAt=Now+1500;micRecoveryPending=true;
  rescanAt=Now+1500;rescanUntil=Now+120000;rescanCount=0;scanGeneration=-1;
  heldAt=0;latched=true;keyboardHeld=false;pressSource="";
  WriteHealth("microphone-disconnected");
  Status("Microphone interrupted; nothing sent.\nReconnecting the SAME saved input. Release PTT, reconnect the headset, then press again.\nIf it remains missing, use /padchat voice.",8000);
 }
 static bool ReconnectCancels(string previous,string current,string recordingSource,string state){return previous!=current&&recordingSource=="controller"&&state!="idle";}
 static bool ReconnectMustRelease(bool held){return held;}
 static void ControllerRecoveryNotice(string previous,string current,bool chord) {
  if(previous==current||!IsGame(GetForegroundWindow())||phase!="idle"||pressSource=="keyboard")return;
  if(current=="none"||current=="ambiguous")Status(current=="ambiguous"?"Multiple controllers detected. Choose Voice controller under Controls or connect one matching pad.":"Controller disconnected. Keyboard PTT remains available.",3500);
  else if(controllerPreviouslySeen||previous!="none")Status("Controller reconnected. "+(chord?"Release PTT first, then press again.":"Press PTT to start a new message."),3500);
  if(current!="none"&&current!="ambiguous")controllerPreviouslySeen=true;
 }
 static void TestVoiceRecovery() {
  micNeedsCheck=true;
  if(MicrophoneHealth("ready")!="microphone-check-required"||MicrophoneHealth("loading")!="loading"||
    VoiceSettingsAlreadyApplied(null))throw new Exception("Microphone recovery guard failed");
  micNeedsCheck=false;
  if(MicrophoneHealth("ready")!="ready")throw new Exception("Microphone recovery not reset");
  var mic=new Dictionary<string,object>{{"hostapi","MME"},{"name","Mock"}};
  var system=new Dictionary<string,object>{{"hostapi","WindowsDefault"},{"name","Default"}};
  var data=new Dictionary<string,object>{{"selected",mic},{"devices",new object[]{system}}};
  if(UniqueSavedInput(data))throw new Exception("Pinned mic switched to default");
  data["devices"]=new object[]{mic,mic};if(UniqueSavedInput(data))throw new Exception("Duplicate mic");
  data["devices"]=new object[]{system,mic};if(!UniqueSavedInput(data))throw new Exception("Mic not restored");
  data["selected"]=system;if(!UniqueSavedInput(data))throw new Exception("Windows default not restored");
  data["devices"]=new object[]{system,null};if(UniqueSavedInput(data))throw new Exception("Invalid input list");
  data["devices"]=new object[]{system};rescanUntil=Now+10000;scanGeneration=microphoneGeneration-1;
  ObserveSavedInput(data);if(rescanUntil==0)throw new Exception("Accepted outdated scan");
  scanGeneration=microphoneGeneration;ObserveSavedInput(data);
  if(rescanUntil!=0||scanGeneration!=-1)throw new Exception("Failed to resume after fresh scan");
  if(FreshPad(true,true,1,3)||FreshPad(false,true,3,3)||FreshPad(false,true,2,3)||!FreshPad(false,true,0,3)||!FreshPad(false,true,3,3))throw new Exception("Hotplug chord accepted");
  if(VoiceBadge("recording",true,true,true,false)!="Listening"||VoiceBadge("idle",true,false,false,true)!="Mic disconnected"||VoiceBadge("processing",true,true,false,false)!="Processing")throw new Exception("Tray status failed");
  Console.WriteLine("PASS: hotplug release guard, microphone identity, default input, duplicate refusal and voice status.");
  if(!ValidVocabulary("Thunder Bluff, Shadow Bolt, Friendly-Realm")||!ValidVocabulary("")||ValidVocabulary("/invite Friend")||ValidVocabulary("a\nname")||ValidVocabulary(new string('a',601)))throw new Exception("Vocabulary bounds failed");
  if(!ReconnectCancels("SDL:1","none","controller","processing")||ReconnectCancels("SDL:1","none","keyboard","recording")||ReconnectCancels("SDL:1","SDL:1","controller","review")||!ReconnectMustRelease(true)||ReconnectMustRelease(false))throw new Exception("Reconnect isolation failed");
  var parsed=ParseGameSettings("PCV3;keyboard;119;0;Test%20Mic;1;KEEP;SHARE;NONE;1;Thunder%20Bluff%2C%20Friend-Realm");
  if(parsed.vocabulary!="Thunder Bluff, Friend-Realm"||!parsed.review||ParseGameSettings("PCV2;keyboard;119;0;;1;KEEP;SHARE;NONE;0").vocabulary!="")throw new Exception("PCV3 migration failed");
  foreach(string hints in new[]{"bad%0Aname","%2Finvite%20Friend","bad%7Ename","%FF",Uri.EscapeDataString(new string('é',31)),Uri.EscapeDataString(string.Join(",",new string[33]).Replace(",","a,")+"a")}) {
   bool refused=false;try{ParseGameSettings("PCV3;keyboard;119;0;;1;KEEP;SHARE;NONE;0;"+hints);}catch(ArgumentException){refused=true;}if(!refused)throw new Exception("Unsafe PCV3 hints accepted: "+hints);
  }
  Console.WriteLine("PASS: vocabulary bounds, controller reconnect cancellation and fresh-press policy.");
 }
}
