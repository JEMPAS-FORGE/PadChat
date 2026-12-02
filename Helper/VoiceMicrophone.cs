using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Text;
using System.Windows.Forms;

partial class VoicePTT {
 static System.Threading.EventWaitHandle microphoneEvent;
 static Form microphoneWindow;
 static ComboBox microphoneChoices;
 static Label microphoneInfo;
 static Button microphoneSave;
 static NotifyIcon microphoneTray;
 static Process microphoneEnumeration;
 static long microphoneGeneration,microphoneDeadline;
 static void StopMicrophoneEnumeration(bool discardSettings){
  System.Threading.Interlocked.Increment(ref microphoneGeneration);microphoneDeadline=0;
  if(discardSettings)pendingGameSettings=null;
  var stopping=microphoneEnumeration;microphoneEnumeration=null;if(stopping==null)return;
  try{if(!stopping.HasExited){stopping.Kill();stopping.WaitForExit(1000);}}
  catch(InvalidOperationException){}
  finally{stopping.Dispose();}
 }
 static void StartMicrophoneEnumeration(){
  StopMicrophoneEnumeration(false);
  long generation=System.Threading.Interlocked.Read(ref microphoneGeneration);
  microphoneDeadline=Now+30000;
  var process=new Process{StartInfo=PythonInfo("--list-inputs")};microphoneEnumeration=process;
  process.OutputDataReceived+=(s,e)=>QueueMicrophoneOutput(e.Data,generation);
  process.ErrorDataReceived+=(s,e)=>{};
  try{process.Start();process.BeginOutputReadLine();process.BeginErrorReadLine();}
  catch{StopMicrophoneEnumeration(true);throw;}
 }
 static void MaintainMicrophoneEnumeration(){
  if(microphoneDeadline==0||Now<microphoneDeadline)return;
  StopMicrophoneEnumeration(true);
  gameSettingsStatus="Microphone list timed out; saved settings were kept. Refresh the list or save again.";
  if(microphoneInfo!=null&&!microphoneInfo.IsDisposed)microphoneInfo.Text=gameSettingsStatus;
  Status(gameSettingsStatus,8000);WriteHealth("settings-error");
 }
 static readonly string voiceRoot=AppDomain.CurrentDomain.BaseDirectory;
 const string WindowsDefaultToken="@windows-default";
 static MicrophoneChoice WindowsDefaultMicrophone(){
  return new MicrophoneChoice{name="Windows default microphone",hostapi="WindowsDefault"};
 }
 class MicrophoneChoice {
  public string name,hostapi;
  public override string ToString(){return name;}
 }
 static readonly string dataRoot=Environment.GetEnvironmentVariable("PADCHAT_DATA_DIR") ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"PadChat");
 static ProcessStartInfo PythonInfo(string arguments){
  var info=new ProcessStartInfo(Path.Combine(voiceRoot,@"Backend\voice-backend.exe"),arguments){
   WorkingDirectory=voiceRoot,UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden,
   RedirectStandardInput=true,RedirectStandardOutput=true,RedirectStandardError=true};
  info.EnvironmentVariables["PADCHAT_DATA_DIR"]=dataRoot;
  info.EnvironmentVariables["HF_HUB_OFFLINE"]="1";
  return info;
 }
 static void WorkerError(string value){
  if(string.IsNullOrWhiteSpace(value))return;
  // Dependency failures only. Do not persist speech or microphone data.
  try{File.WriteAllText(Path.Combine(dataRoot,"backend-error.txt"),value,new UTF8Encoding(false));}catch{}
 }
 static void StopWorker(){
  System.Threading.Interlocked.Increment(ref workerGeneration);ready=false;speechDeadlines.WorkerStopped();
  if(worker==null)return;
  var stopping=worker;worker=null;
  try{
   if(!stopping.HasExited){
    try{stopping.StandardInput.WriteLine(json.Serialize(new{cmd="quit",id=sid}));stopping.StandardInput.Flush();}
    catch(IOException){}catch(InvalidOperationException){}
    // A failed quit write must not skip termination of this owned process.
    if(!stopping.WaitForExit(2000)){stopping.Kill();stopping.WaitForExit(1000);}
   }
  }catch(InvalidOperationException){}
  finally{stopping.Dispose();}
 }
 static void StartWorker(){
  StopWorker();ready=false;sid++;
  long generation=CurrentWorkerGeneration();speechDeadlines.WorkerStarting(Now);
  worker=new Process{StartInfo=PythonInfo("")};
  worker.OutputDataReceived+=(s,e)=>QueueWorkerOutput(e.Data,generation);
  worker.ErrorDataReceived+=(s,e)=>{if(generation==CurrentWorkerGeneration())WorkerError(e.Data);};
  try{worker.Start();worker.BeginOutputReadLine();worker.BeginErrorReadLine();}
  catch{StopWorker();throw;}
 }
 static void SetupMicrophoneMenu(){
  var menu=new ContextMenuStrip();shortcutHelp=(ToolStripMenuItem)menu.Items.Add("",null,(s,e)=>Status(voiceShortcutConfigured?"In WoW: tap "+ShortcutName(voiceShortcut)+" or Share to change chat channel\nHold to speak; release to send":"Finish /padchat voice setup in WoW, then Save & reload UI to activate keyboard/mouse PTT.",4500));
  menu.Items.Add("Bind push-to-talk...",null,(s,e)=>ShowVoiceBindings());
  menu.Items.Add("Restart voice (discard unfinished dictation)",null,(s,e)=>RestartVoiceNow());
  menu.Items.Add("Choose microphone...",null,(s,e)=>ShowMicrophones());
  recoveryCopy=(ToolStripMenuItem)menu.Items.Add("Copy last failed message (no resend)",null,(s,e)=>CopyFailedMessage());
  menu.Opening+=(s,e)=>{recoveryCopy.Enabled=recoveryText.Length>0;};
  menu.Items.Add("Help / supported connections",null,(s,e)=>Process.Start(Path.Combine(voiceRoot,"START-HERE.txt")));
  menu.Items.Add("Exit PadChat voice",null,(s,e)=>ExitVoiceAndLauncher());
  microphoneTray=new NotifyIcon{Icon=SystemIcons.Application,Text="PadChat voice",ContextMenuStrip=menu,Visible=true};
  microphoneTray.DoubleClick+=(s,e)=>ShowMicrophones();
  UpdateShortcutLabels();
 }
 static void ShowMicrophones(){
  if(microphoneWindow!=null&&!microphoneWindow.IsDisposed){microphoneWindow.Show();microphoneWindow.Activate();return;}
  if(phase!="idle")Cancel("Dictation cancelled while choosing a microphone");
  badge.Hide();hideAt=0;heldAt=0;latched=true;
  microphoneWindow=new Form{Text="PadChat Microphone",ClientSize=new Size(700,330),StartPosition=FormStartPosition.CenterScreen,
   FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false,TopMost=true,Font=new Font("Segoe UI",11)};
  var heading=new Label{Text="Microphone for keyboard and controller voice typing",Location=new Point(22,18),Size=new Size(655,38),Font=new Font("Segoe UI",14,FontStyle.Bold)};
  microphoneChoices=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Location=new Point(24,73),Size=new Size(650,34)};
  microphoneChoices.SelectedIndexChanged+=(s,e)=>{microphoneSave.Enabled=microphoneChoices.SelectedItem is MicrophoneChoice;};
  var explanation=new Label{Text="Choose a microphone connected to the Windows PC, such as a built-in microphone or USB headset. PadChat does not configure game audio playback.\n\nSaving does not record. Hold your saved voice shortcut or Share afterwards to speak.",Location=new Point(24,123),Size=new Size(650,100)};
  microphoneInfo=new Label{Text="Looking for microphones...",Location=new Point(24,224),Size=new Size(650,36)};
  microphoneSave=new Button{Text="Use this microphone",Location=new Point(445,276),Size=new Size(228,38),Enabled=false};
  microphoneSave.Click+=(s,e)=>SaveMicrophone();
  var refresh=new Button{Text="Refresh list",Location=new Point(24,276),Size=new Size(160,38)};
  refresh.Click+=(s,e)=>EnumerateMicrophones();
  var close=new Button{Text="Cancel",Location=new Point(267,276),Size=new Size(150,38)};
  close.Click+=(s,e)=>microphoneWindow.Close();
  microphoneWindow.CancelButton=close;
  microphoneWindow.Controls.AddRange(new Control[]{heading,microphoneChoices,explanation,microphoneInfo,microphoneSave,refresh,close});
  microphoneWindow.Show();EnumerateMicrophones();
 }
 static void EnumerateMicrophones(){
  microphoneChoices.Items.Clear();microphoneSave.Enabled=false;microphoneInfo.Text="Looking for microphones...";
  try{StartMicrophoneEnumeration();}
  catch(Exception ex){microphoneInfo.Text="Could not start microphone settings: "+ex.Message;}
 }
 static void UpdateMicrophones(Dictionary<string,object> data){
  if(microphoneWindow==null||microphoneWindow.IsDisposed)return;
  microphoneChoices.Items.Clear();
  var selected=data.ContainsKey("selected")?data["selected"] as Dictionary<string,object>:null;
  var systemInput=WindowsDefaultMicrophone();
  microphoneChoices.Items.Add(systemInput);
  if(selected!=null && selected.ContainsKey("hostapi") && (string)selected["hostapi"]==systemInput.hostapi)microphoneChoices.SelectedIndex=0;
  foreach(var value in (IEnumerable)data["devices"]){
   var d=(Dictionary<string,object>)value;
   if((string)d["hostapi"]==systemInput.hostapi)continue;
   var choice=new MicrophoneChoice{name=(string)d["name"],hostapi=(string)d["hostapi"]};
   int index=microphoneChoices.Items.Add(choice);
   if(selected!=null&&(string)selected["name"]==choice.name&&(string)selected["hostapi"]==choice.hostapi)microphoneChoices.SelectedIndex=index;
  }
  microphoneInfo.Text=data.ContainsKey("error")?"Could not list inputs: "+(string)data["error"]:
   microphoneChoices.Items.Count==0?"No microphones found. Connect one, then refresh.":"Select an input above. Windows default follows your recording device. A named input stays pinned.";
 }
 static void SaveMicrophone(){
  var chosen=microphoneChoices.SelectedItem as MicrophoneChoice;if(chosen==null)return;
  try{
   StopMicrophoneEnumeration(true);
   string path=Path.Combine(dataRoot,"voice-microphone.json"),temp=path+".tmp";
   File.WriteAllText(temp,json.Serialize(new {name=chosen.name,hostapi=chosen.hostapi}),new UTF8Encoding(false));
   if(File.Exists(path))File.Replace(temp,path,null);else File.Move(temp,path);
   if(voiceEnabled)StartWorker();else StopWorker(); // Keep the saved Voice Off choice.
   microphoneWindow.Close();Status("Microphone saved: "+chosen.name+"\n"+(voiceEnabled?"Hold "+ShortcutName(voiceShortcut)+" or Share to speak once the speech model is ready.":"Voice remains disabled. Enable it in WoW Voice settings when wanted."),4500);
  }catch(Exception ex){microphoneInfo.Text="Could not save microphone: "+ex.Message;}
 }
}
