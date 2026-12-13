// User-requested Create/Share hold-to-talk and release-to-send for WoW.
// Speech is processed locally. The helper only sends following a physical PTT
// release, in the same foreground WoW window, after a fresh channel handshake
// and exact clipboard readback from the native chat input.
using System;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Windows.Forms;

partial class VoicePTT {
 [StructLayout(LayoutKind.Sequential)] struct JoyState {public uint size,flags,x,y,z,r,u,v,buttons,buttonNumber,pov,reserved1,reserved2;}
 [DllImport("winmm.dll")] static extern uint joyGetNumDevs();
 [DllImport("winmm.dll")] static extern uint joyGetPosEx(uint id,ref JoyState state);
 [StructLayout(LayoutKind.Sequential)] struct XGamepad {public ushort buttons;public byte leftTrigger,rightTrigger;public short lx,ly,rx,ry;}
 [StructLayout(LayoutKind.Sequential)] struct XState {public uint packet;public XGamepad gamepad;}
 [DllImport("xinput1_4.dll")] static extern uint XInputGetState(uint index,out XState state);
 [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd,out uint pid);
 [StructLayout(LayoutKind.Sequential)] struct Keyboard {public ushort key,scan;public uint flags,time;public UIntPtr extra;}
 [StructLayout(LayoutKind.Explicit)] struct InputUnion {[FieldOffset(0)]public Keyboard keyboard;[FieldOffset(0)]public Mouse mouse;}
 [StructLayout(LayoutKind.Sequential)] struct Mouse {public int x,y;public uint data,flags,time;public UIntPtr extra;}
 [StructLayout(LayoutKind.Sequential)] struct Input {public uint type;public InputUnion data;}
 [DllImport("user32.dll",SetLastError=true)] static extern uint SendInput(uint count,Input[] inputs,int size);
 static void Keys(params ushort[] keys) {
  var inputs=new List<Input>();
  foreach(ushort key in keys)inputs.Add(new Input{type=1,data=new InputUnion{keyboard=new Keyboard{key=key}}});
  for(int i=keys.Length-1;i>=0;i--)inputs.Add(new Input{type=1,data=new InputUnion{keyboard=new Keyboard{key=keys[i],flags=2}}});
  if(SendInput((uint)inputs.Count,inputs.ToArray(),Marshal.SizeOf(typeof(Input)))!=inputs.Count)throw new Exception("Windows rejected keyboard input");
 }
 static void Bridge(ushort key){Keys(0x11,0x10,key);}
 static bool IsGame(IntPtr hwnd){uint pid;GetWindowThreadProcessId(hwnd,out pid);try{using(var p=Process.GetProcessById((int)pid))return WoWClients.IsGame(p);}catch{return false;}}
 static System.Threading.EventWaitHandle stopEvent;
 static Badge badge;static Timer timer;static Process worker;
 static readonly JavaScriptSerializer json=new JavaScriptSerializer();
 static readonly ConcurrentQueue<VoiceMessage> messages=new ConcurrentQueue<VoiceMessage>();
 static readonly Stopwatch clock=Stopwatch.StartNew();
 static long healthPublishAt;
 static bool ready,latched,released,overlayMicReady;static int sid,stage,level;static long overlayLevelAt;
 static long heldAt,deadline,hideAt,started;static string phase="idle",text,command,label,line,oldClip,marker,preview="",inviteName;static bool characterInvite;
 static IntPtr target,pressWindow;static uint joystick=uint.MaxValue;static string inputSource="none",pressSource="",recordSource="";
 static long workerRetryAt;static int workerFailures;
 static long Now{get{return clock.ElapsedMilliseconds;}}
 static void Status(string message,int ms){badge.label.ForeColor=phase=="probe"||phase=="recording"&&!overlayMicReady?Color.FromArgb(255,207,105):Color.White;badge.label.Text=message;ShowVoiceOverlay();hideAt=ms==0?0:Now+ms;}
 static string PreviewTail(){return preview.Length>220?"..."+preview.Substring(preview.Length-220):preview;}
 static void RecordingStatus(){
  badge.label.ForeColor=overlayMicReady?Color.FromArgb(103,235,188):Color.FromArgb(255,207,105);
  string heading=overlayMicReady?"READY - SPEAK NOW"+(microphoneTest?" (microphone test)":" | Release "+TalkButton()+" to "+(voiceReview?"review":DeliveryVerb())):"Getting microphone ready...";
  string detail=overlayMicReady?(preview.Length>0?PreviewTail():microphoneTest?"Your microphone is recording. Nothing will be sent.":"Your microphone is recording."):"Keep holding PTT. Wait for the green cue.";
  badge.label.Text=heading+"\n"+RecordingDestination()+"\n"+detail;
 }
 static bool ApplyCaptureProgress(string kind,Dictionary<string,object> data){
  if(kind!="listening"&&kind!="level")return false;
  if(!data.ContainsKey("id")||Convert.ToInt32(data["id"])!=sid||phase!="recording")return true;
  // Stream.start() returning is not proof that audio is arriving. A same-session
  // callback level (including silence) confirms samples are already buffered.
  if(kind=="level"){
   level=Math.Max(0,Math.Min(100,Convert.ToInt32(data["level"])));
   if(!overlayMicReady)CaptureReadySound();overlayMicReady=true;overlayLevelAt=Now;
  }
  RecordingStatus();return true;
 }
 static void WriteWorker(string cmd){if(worker!=null&&!worker.HasExited){worker.StandardInput.WriteLine(json.Serialize(new {cmd=cmd,id=sid}));worker.StandardInput.Flush();}}
 static bool SameGame(){return target==GetForegroundWindow()&&IsGame(target);}
 static string Clip(){return Clipboard.ContainsText()?Clipboard.GetText():"";}
 static bool ValidPrefix(string value){return Regex.IsMatch(value,@"\A/(?:s|y|p|ra|g|o|i|rw|e|invite|ck voiceinvite|[1-9][0-9]?|search [1-9][0-9]{0,9}|bnw [1-9][0-9]{0,9}\.[1-9][0-9]{0,9}|w [^\s/|;\p{Cc}]{1,100})\z");}
 static bool IsCharacterName(string value){return Regex.IsMatch(value??"",@"\A\p{L}[\p{L}'-]{0,59}\z");}
 static string SpokenInvite(string value){
  var match=Regex.Match(value??"",@"\Ainvite\s+(.+?)\s*[.!?]*\z",RegexOptions.IgnoreCase);
  if(!match.Success)return null;
  string name=Regex.Replace(match.Groups[1].Value,@"\s+to (?:my |the )?(?:party|group)\s*[.!?]*\z","",RegexOptions.IgnoreCase).Trim().TrimEnd('.', '!', '?');
  if(name.Length==0||name.Length>100||Regex.IsMatch(name,@"[/;|\p{Cc}]"))return "";
  return name;
 }
 static bool TryDestination(string value,out string destination,out string destinationLabel){
  destination=null;destinationLabel=null;
  bool v2=value.StartsWith("CKPTT_READY2:")||value.StartsWith("CKPTT_READY3:");
  if(!v2&&!value.StartsWith("CKPTT_READY:"))return false;
  string[] fields=value.Split(v2?';':'|');
  if(fields.Length!=3||!ValidPrefix(fields[1])||fields[2].Length==0)return false;
  if((fields[1].StartsWith("/bnw ")||fields[1].StartsWith("/search "))&&!value.StartsWith("CKPTT_READY3:"))return false;
  destination=fields[1];destinationLabel=fields[2];return true;
 }
 static string Clean(string value,int maxBytes){value=Regex.Replace(value??"",@"[\p{Cc}\s|]+"," ").Trim();
  while(Encoding.UTF8.GetByteCount(value)>maxBytes){
   int tail=value.Length-1;
   if(tail>0&&char.IsSurrogatePair(value,tail-1))tail--;
   value=value.Substring(0,tail);
  }
  return value.TrimEnd();}
 static string DeliveryVerb(){
  if(recordingCommand==null||!recordingCommand.StartsWith("/search ",StringComparison.Ordinal))return "send";
  if(recordingLabel=="Character whisper"||recordingLabel=="Battle.net whisper")return "send";
  return recordingLabel=="PadChat draft"?"add to draft":"fill field";
 }
 static bool FitsDelivery(string route,string content){
  return route!=null&&Encoding.UTF8.GetByteCount(content)+1+Encoding.UTF8.GetByteCount(route)<=245;
 }
 static bool Chord(uint buttons){return (buttons&0x100)!=0;}
 // Normalize XInput Back (the streamed Create/Share button) into the legacy
 // DS4 Share mask used by the existing hold/release state machine.
 [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)] struct JoyCaps {
  public ushort manufacturer,product;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string name;
  public uint xmin,xmax,ymin,ymax,zmin,zmax,numButtons,periodMin,periodMax,rmin,rmax,umin,umax,vmin,vmax,caps,maxAxes,numAxes,maxButtons;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string regKey;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=260)] public string oem;
 }
 [DllImport("winmm.dll",CharSet=CharSet.Unicode)] static extern uint joyGetDevCapsW(UIntPtr id,out JoyCaps caps,uint size);
 static bool SupportedNativeController(uint id){JoyCaps caps;return joyGetDevCapsW(new UIntPtr(id),out caps,(uint)Marshal.SizeOf(typeof(JoyCaps)))==0&&caps.manufacturer==0x054c;}
 static uint NormalizeXInput(ushort buttons){return ((buttons&0x1000)!=0?0x10000u:0u)|((buttons&0x4000)!=0?0x20000u:0u)
   |((uint)(buttons&15)<<18)|((buttons&0x2000)!=0?2u:0u)|((buttons&0x0020)!=0?0x100u:0u)|((buttons&0x0010)!=0?0x200u:0u)|((buttons&0x8000)!=0?0x8u:0u)|((buttons&0x0100)!=0?0x10u:0u)|((buttons&0x0200)!=0?0x20u:0u)|((buttons&0x0040)!=0?0x400u:0u)|((buttons&0x0080)!=0?0x800u:0u);}
 static void ReleaseOwnedVoiceTransport(){
  if(!SameGame())return;
  // The owned hidden EditBox handles F11 itself while focused. F5 alone is
  // swallowed there, leaving channel cycling and the next probe blocked.
  // Release ONLY PadChat's transport first; then revoke its pending packet.
  Bridge(0x7A);Bridge(0x74);
 }
 static void Cancel(string reason){
  RetainUnsent(sendAttempted);InvalidateSpeechSession();
  try{RestoreDirectVoiceClipboard();RestoreProbeClipboard();WriteWorker("cancel");}
  finally{ReleaseOwnedVoiceTransport();}
  Status(reason,4000);
 }
 static void Start(){
  target=GetForegroundWindow();if(!IsGame(target))return;recordSource=pressSource;overlayMicReady=false;overlayLevelAt=0;level=0;BeginVoiceProbe(false);Status("Getting ready...\nKeep holding PTT. Wait for the green cue.",0);
 }
 static void BeginRecording(){
  target=GetForegroundWindow();if(!IsGame(target))return;
  if(!ready){Status("The offline speech model is still loading",2500);return;}
  recordSource=pressSource;recognizedForRecovery="";sendAttempted=false;
  WriteVocabulary(recordingHints);
  sid++;phase="recording";released=false;level=0;overlayMicReady=false;overlayLevelAt=0;preview="";started=Now;WriteWorker("start");
  RecordingStatus();ShowVoiceOverlay();hideAt=0;
 }
 static void Stop(){if(phase!="recording")return;if(!overlayMicReady){Cancel("Released before the microphone was ready; nothing sent.");return;}released=true;phase="processing";speechDeadlines.Processing(Now);WriteWorker("stop");
  Status("Finishing your message locally... Escape cancels."+(preview.Length>0?"\n"+PreviewTail():""),0);}
 static void BeginDelivery(){if(!SameGame()||!released){Cancel("Message cancelled: WoW lost focus");return;}
  inviteName=recordingCommand!=null && recordingCommand.StartsWith("/search ") ? null : SpokenInvite(text);
  if(inviteName==""){Cancel("Say invite followed by a friend or character name");return;}
  characterInvite=inviteName!=null&&IsCharacterName(inviteName);
  oldClip=Clip();Bridge(inviteName==null?(ushort)0x79:characterInvite?(ushort)0x72:(ushort)0x73);stage=1;deadline=Now+160;phase="delivery";}
 static void AdvanceDelivery(){
  if(!SameGame()){Cancel("Message cancelled: WoW lost focus");return;}
  if(stage>=20){AdvanceDirectVoice();return;}
  if(stage==1){deliveryCopySequence=GetClipboardSequenceNumber();Keys(0x11,0x43);stage=2;deadline=Now+130;return;}
  if(stage==2){
   marker=Clip();
   if(marker.StartsWith("CKPTT_DENIED:")){string[] p=marker.Split('|');Cancel(p.Length>1?p[1]:"Chat destination unavailable");return;}
   if((!marker.StartsWith("CKPTT_READY:")&&!marker.StartsWith("CKPTT_READY2:")&&!marker.StartsWith("CKPTT_READY3:"))||marker==oldClip){Cancel("Not sent: close any text box or menu and try again");return;}
   if(!TryDestination(marker,out command,out label)){Cancel("Not sent: invalid chat destination");return;}
   if(inviteName==null&&recordingCommand!=null&&command!=recordingCommand){Cancel("Not sent: chat destination changed while dictating. Message is available to copy.");return;}
   if(inviteName==null?(command=="/invite"||command=="/ck voiceinvite"):
      characterInvite?command!="/invite":command!="/ck voiceinvite"){
    Cancel("Not sent: invite command did not match");return;
   }
   if(inviteName!=null)text=inviteName;
   text=Clean(text,int.MaxValue);
   if(!FitsDelivery(command,text)){
    Cancel("Message too long. Nothing sent. Use Help > Copy last failed message to recover up to 600 bytes.");return;
   }
   if(text.Length==0){Cancel("No speech recognised; nothing sent");return;}
   line=command+" "+text;if(BeginDirectVoice(marker))return;Bridge(0x7A);stage=3;deadline=Now+120;return;
  }
  if(stage==3){Bridge(0x78);stage=4;deadline=Now+180;return;}
  if(stage==4){Clipboard.SetText(line);Keys(0x11,0x56);stage=5;deadline=Now+180;return;}
  if(stage==5){Clipboard.SetText("CKPTT_VERIFY:"+sid);Keys(0x11,0x41);Keys(0x11,0x43);stage=6;deadline=Now+140;return;}
  if(stage==6){
   string echo=Clip();
   // Some WoW versions consume the channel prefix as soon as it is pasted.
   if(echo!=line&&echo!=text){Cancel("Not sent: chat input could not be verified");return;}
   sendAttempted=true;Keys(0x0D);recognizedForRecovery="";stage=7;deadline=Now+200;Status(inviteName!=null?"Looking up invite: "+inviteName:"Submitted to "+label+": "+text,4500);return;
  }
  if(stage==7){Clipboard.SetText("CKPTT_EXIT_WAIT:"+sid);Bridge(0x76);stage=8;deadline=Now+150;return;}
  if(stage==8){Keys(0x11,0x43);stage=9;deadline=Now+130;return;}
  if(stage==9){
   string exitState=Clip();Bridge(0x7A);
   if(Regex.IsMatch(exitState,@"^CKPTT_EXIT:[0-9.]+\|1$")){stage=10;deadline=Now+120;return;}
   stage=11;deadline=Now+100;return;
  }
  if(stage==10){Bridge(0x75);stage=11;deadline=Now+100;return;}
  if(stage==11){if(Clip().StartsWith("CKPTT_EXIT")){if(oldClip.Length>0)Clipboard.SetText(oldClip);else Clipboard.Clear();}stage=0;phase="idle";released=false;}
 }
 // Legacy Sony HID reports Square, Cross and Circle in bits 0, 1 and 2.
 static uint NormalizeLegacySony(JoyState s){
  uint result=(s.buttons&0xff8u)|((s.buttons&1)!=0?0x20000u:0u)|((s.buttons&2)!=0?0x10000u:0u)|((s.buttons&4)!=0?2u:0u);
  if(s.pov<36000){
   if(s.pov>=31500||s.pov<=4500)result|=0x40000;
   if(s.pov>=13500&&s.pov<=22500)result|=0x80000;
   if(s.pov>=22500&&s.pov<=31500)result|=0x100000;
   if(s.pov>=4500&&s.pov<=13500)result|=0x200000;
  }
  return result;
 }
 static uint ReadButtons(out bool connected){
  XState xs;uint xbuttons=0,xindex=0;int xcount=0;
  for(uint i=0;i<4;i++)if(XInputGetState(i,out xs)==0){xcount++;xindex=i;xbuttons=NormalizeXInput(xs.gamepad.buttons)|(xs.gamepad.leftTrigger>128?0x40u:0u)|(xs.gamepad.rightTrigger>128?0x80u:0u);}
  if(xcount==1){inputSource="XInput:"+xindex;connected=true;return xbuttons;}
  // Do not accidentally dictate using another player's controller.
  if(xcount>1){inputSource="ambiguous";connected=false;return 0;}
  uint nativeButtons;if(ReadNativeSony(out connected,out nativeButtons))return nativeButtons;
  JoyState state=new JoyState{size=(uint)Marshal.SizeOf(typeof(JoyState)),flags=0xFF};
  if(joystick!=uint.MaxValue&&SupportedNativeController(joystick)&&joyGetPosEx(joystick,ref state)==0){inputSource="WinMM:"+joystick;connected=true;return NormalizeLegacySony(state);}
  joystick=uint.MaxValue;uint candidate=0;int count=0;
  for(uint i=0;i<joyGetNumDevs();i++)if(SupportedNativeController(i)&&joyGetPosEx(i,ref state)==0){candidate=i;count++;}
  if(count==1){joystick=candidate;joyGetPosEx(joystick,ref state);inputSource="WinMM:"+joystick;connected=true;return NormalizeLegacySony(state);}
  inputSource="none";connected=false;return 0;
 }
 static void Tick(object sender,EventArgs args){
  try{
   MaintainInputListener();
   DrainVoiceInputs();
   if(ProcessStopRequested()||(stopEvent!=null&&stopEvent.WaitOne(0))){Application.Exit();return;}
   if(bindingEvent!=null&&bindingEvent.WaitOne(0))ShowVoiceBindings();
   if(microphoneEvent!=null&&microphoneEvent.WaitOne(0))ShowMicrophones();
   MaintainMicrophoneEnumeration();
   string previousSource=inputSource;
   bool connected;uint buttons=ReadButtons(out connected);bool controllerChord=connected&&ControllerVoiceChord(buttons);
   if(MaintainInputContinuity(controllerChord))return;
   EnforceSpeechDeadline();
   Dictionary<string,object> data;while(TryReadVoiceMessage(out data)){
    string kind=(string)data["type"];
    if(kind=="microphones"){ApplyGameMicrophoneList(data);UpdateMicrophones(data);continue;}
    if(kind=="ready"){ready=true;speechDeadlines.WorkerReady();workerFailures=0;WriteVocabulary();if(micRecoveryPending){micRecoveryPending=false;Status("Speech helper refreshed. Reconnect the same microphone, release PTT and press again. Nothing resumed automatically.",6000);}WriteHealth("ready");continue;}
    if(!data.ContainsKey("id")||Convert.ToInt32(data["id"])!=sid)continue;
    if(ApplyCaptureProgress(kind,data))continue;
    if(kind=="partial"){
     if(phase!="recording")continue;
     string update=Clean((string)data["text"],2000);
     if(update.Length>0){preview=update;RecordingStatus();}
    }
    else if(kind=="result"){
     if(phase!="processing")continue;speechDeadlines.CancelProcessing();text=(string)data["text"];
     if(text.Trim().Length==0){Cancel("No clear speech recognised; nothing sent");continue;}
     if(!microphoneTest)recognizedForRecovery=Clean(text,600);
     if(microphoneTest){pendingTestWords=text;BeginVoiceProbe(true);}
     else if(RequiresReview(false,voiceReview)){phase="review";reviewWaitingRelease=true;Status("Review — press PTT again to "+DeliveryVerb()+", Escape to cancel\n"+Clean(text,700),0);}
     else {phase="result";Status("Recognised: "+text+"\n"+RecordingDestination()+" - preparing to send...",0);}
    }else if(kind=="error"){
     Cancel("Voice: "+(string)data["message"]);
     if(data.ContainsKey("microphone")&&Convert.ToBoolean(data["microphone"]))RecoverMicrophone();
    }
   }
   if(hideAt!=0&&Now>=hideAt){badge.Hide();hideAt=0;}
   PollGameSettings();
   if(voiceEnabled)MaintainWorker();
   PollKeyboardToggle(connected,buttons,previousSource==inputSource);
   if(phase=="review"&&connected&&(buttons&2)!=0&&!ControllerVoiceChord(buttons)){Cancel("Review cancelled; nothing sent");return;}
   if(!voiceEnabled){heldAt=0;latched=true;return;}
   bool keyboardChord=voiceEnabled&&keyboardHeld;
   bool chord=pressSource=="keyboard"?keyboardChord:pressSource=="controller"?controllerChord:keyboardChord||controllerChord;
   if(microphoneWindow!=null&&!microphoneWindow.IsDisposed||shortcutWindow!=null&&!shortcutWindow.IsDisposed){
    if(chord&&!latched)Status("Push-to-talk is paused while a PadChat configuration window is open.\nSave/close that window, return to WoW, release PTT and press it again.",5000);
    heldAt=0;latched=chord;return;
   }
   if(previousSource!=inputSource){
    ControllerRecoveryNotice(previousSource,inputSource,controllerChord);
    if(ReconnectCancels(previousSource,inputSource,recordSource,phase))Cancel("Message cancelled: controller changed");
    if(pressSource!="keyboard"&&!keyboardChord){heldAt=0;latched=ReconnectMustRelease(controllerChord);pressSource=controllerChord?"controller":"";chord=controllerChord;}
   }
   if(phase!="idle"&&(!SameGame()||RequiresController(recordSource)&&!connected)){Cancel(!SameGame()?"Message cancelled: WoW lost focus":"Message cancelled: controller disconnected");}
   if(!chord){
    if(ShouldCycleTap(pressSource,connected,latched,heldAt,Now,phase,pressWindow==GetForegroundWindow()&&IsGame(pressWindow)))Bridge(0x77);
    heldAt=0;latched=false;pressSource="";if(phase=="recording")Stop();
   }
   else if(!latched){
    if(heldAt==0){heldAt=Now;pressWindow=GetForegroundWindow();pressSource=keyboardChord?"keyboard":"controller";}
    else if(Now-heldAt>=300){latched=true;if(phase=="idle"&&pressWindow==GetForegroundWindow())Start();}
   }
   if(phase=="recording"&&Now-started>29000)Cancel("Recording limit reached; try a shorter message");
   if(phase=="review"){if(!chord)reviewWaitingRelease=false;else if(!reviewWaitingRelease){reviewWaitingRelease=true;BeginDelivery();}}
   AdvanceVoiceProbe(chord);
   if(phase=="result"&&!chord)BeginDelivery();
   if(stage!=0&&(Now>=deadline||DeliveryAcknowledged()))AdvanceDelivery();
  }catch(Exception ex){try{Cancel("Voice error: "+ex.Message);}catch{phase="idle";stage=0;}}
  finally{MaintainVoiceOverlay();PublishInputPolicy();if(Now>=healthPublishAt){healthPublishAt=Now+2000;WriteHealth(!voiceEnabled?"disabled":ready?"ready":"loading");}}
 }
 [STAThread] static void Main(string[] args){
  if(args.Length>0&&args[0]=="--worker-shutdown-fixture"){Console.WriteLine("fixture-ready");System.Threading.Thread.Sleep(15000);return;}
  if(args.Length==2&&args[0]=="--render-bindings"){RenderVoiceBindingWindow(args[1]);return;}
  if(args.Length>0&&args[0]=="--probe-input"){
   bool connected;uint buttons=ReadButtons(out connected);
   Console.WriteLine("Controller="+inputSource+" connected="+connected+" Share="+Chord(buttons));return;
  }
  if(args.Length>0&&args[0]=="--input-thread-test"){TestInputThread();return;}
  if(args.Length>0&&args[0]=="--self-test"){
   TestContextHints();
   if(!FitsDelivery("/s",new string('a',242))||FitsDelivery("/s",new string('a',243))
    ||FitsDelivery("/s",new string('\u00e9',122))||Clean("xyz\U0001F600",6)!="xyz")
     throw new Exception("UTF-8 delivery limit failed");
   recordingCommand="/search 9";recordingLabel="PadChat draft";
   if(DeliveryVerb()!="add to draft")throw new Exception("Draft cue failed");
   recordingLabel="Battle.net whisper";if(DeliveryVerb()!="send")throw new Exception("Whisper cue failed");
   recordingLabel="Auction House";if(DeliveryVerb()!="fill field")throw new Exception("Field cue failed");
   recordingCommand=recordingLabel=null;
   Console.WriteLine("PASS: message length, UTF-8 and field-specific voice cues.");
   TestVoiceOverlay();TestInputRecovery();TestInputRouting();TestDirectVoiceWire();TestDeliveryTiming();TestSpeechWatchdog();TestWorkerShutdown();
   TestVoiceRecovery();TestVoiceDiagnostics();
   TestGameVoiceSettings();
   TestVoiceBindings();
   TestKeyboardVoice();
   TestNativeSony();
   if(Marshal.SizeOf(typeof(XState))!=16||!Chord(NormalizeXInput(0x0020))||!Chord(NormalizeXInput(0x8020)))throw new Exception("XInput Share mapping failed");
   for(int bit=0;bit<16;bit++)if(bit!=5&&Chord(NormalizeXInput((ushort)(1<<bit))))throw new Exception("Non-Share button triggered dictation");
   if(!Chord(0x100)||Chord(0x208)||Chord(0x8)||!ValidPrefix("/p")||ValidPrefix("/run")||ValidPrefix("/w Bad\nName")||Clean("hi\nthere |",100)!="hi there")throw new Exception("PTT safety test failed");
   string testDestination,testLabel;
   if(SpokenInvite("Invite Friendly Player.")!="Friendly Player"||SpokenInvite("invite Friendly Player to my group!")!="Friendly Player"
    ||SpokenInvite("Could you invite me?")!=null||SpokenInvite("invite Bad/quit")!=""
    ||!ValidPrefix("/ck voiceinvite")||!ValidPrefix("/invite")||ValidPrefix("/ck invitekey")
    ||!IsCharacterName("Radish")||!IsCharacterName("Name-Realm")||IsCharacterName("Friendly Player")
    ||IsCharacterName("Bad/quit"))throw new Exception("Voice invite parser test failed");
   if(!TryDestination("CKPTT_READY2:1;/w First-Last;Reply to First Last",out testDestination,out testLabel)||testDestination!="/w First-Last"||testLabel!="Reply to First Last"
    ||!TryDestination("CKPTT_READY:1|/p|PARTY",out testDestination,out testLabel)
    ||TryDestination("CKPTT_READY:1|/w First-Lasteply to First Last",out testDestination,out testLabel)
    ||TryDestination("CKPTT_READY2:1;/run;Reply",out testDestination,out testLabel)
    ||TryDestination("CKPTT_READY2:1;/w First-Last;Reply;extra",out testDestination,out testLabel))throw new Exception("PTT destination handshake test failed");
   if(!TryDestination("CKPTT_READY3:1;/search 4;Auction House",out testDestination,out testLabel)
    ||TryDestination("CKPTT_READY2:1;/search 4;Auction House",out testDestination,out testLabel)
    ||TryDestination("CKPTT_READY2:1;/bnw 2.1;Friend",out testDestination,out testLabel)
    ||ValidPrefix("/search 4;extra"))throw new Exception("Private destination validation failed");
   Console.WriteLine("PTT chord, channel whitelist and single-line tests passed.");return;
  }
  Directory.CreateDirectory(dataRoot);
  if(args.Length>0&&args[0]=="--stop"){
   try{using(var ev=System.Threading.EventWaitHandle.OpenExisting("PadChat.Stop.v1"))ev.Set();}catch(System.Threading.WaitHandleCannotBeOpenedException){}
   return;
  }
  bool created;using(var mutex=new System.Threading.Mutex(true,"PadChat.Voice.v1",out created)){
   if(!created){
    if(args.Length>0&&args[0]=="--bindings"){
     using(var request=System.Threading.EventWaitHandle.OpenExisting("PadChat.Bindings.v1"))request.Set();
    }
    if(args.Length>0&&args[0]=="--microphone"){
     using(var request=System.Threading.EventWaitHandle.OpenExisting("PadChat.Microphone.v1"))request.Set();
    }
    return;
   }
   Application.EnableVisualStyles();badge=new Badge();var h=badge.Handle;
   microphoneEvent=new System.Threading.EventWaitHandle(false,System.Threading.EventResetMode.AutoReset,"PadChat.Microphone.v1");
   bindingEvent=new System.Threading.EventWaitHandle(false,System.Threading.EventResetMode.AutoReset,"PadChat.Bindings.v1");
   stopEvent=new System.Threading.EventWaitHandle(false,System.Threading.EventResetMode.AutoReset,"PadChat.Stop.v1");
   SetupProcessStop();
   LoadVoiceShortcut();LoadGameVoiceSettings();LoadAppearance();SetupMicrophoneMenu();
   try{InstallKeyboardVoice();}catch(Exception ex){inputRetryAt=Now+5000;WorkerError("Input listener: "+ex.Message);WriteHealth("input-error");Status("Voice input could not start. Retrying shortly.\n"+ex.Message,8000);}
   try{if(voiceEnabled)StartWorker();}catch(Exception ex){WorkerError(ex.Message);Status("PadChat voice could not start. Run Setup again to repair.\n"+ex.Message,8000);}
   if(args.Length>0&&args[0]=="--bindings")ShowVoiceBindings();
   if(args.Length>0&&args[0]=="--microphone")ShowMicrophones();
   timer=new Timer{Interval=20};timer.Tick+=Tick;timer.Start();
   try{Application.Run();}finally{RemoveKeyboardVoice();CloseNativeSony();StopMicrophoneEnumeration(true);StopWorker();if(microphoneTray!=null)microphoneTray.Dispose();microphoneEvent.Dispose();bindingEvent.Dispose();stopEvent.Dispose();if(processStopEvent!=null)processStopEvent.Dispose();}
  }
 }
}
