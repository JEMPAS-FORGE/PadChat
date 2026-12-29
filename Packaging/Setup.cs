// PadChat per-user installation. No elevated task, driver, network or game control.

using System;

using System.IO;

using System.IO.Compression;

using System.Linq;

using System.Collections.Generic;

using System.Diagnostics;

using System.Drawing;

using System.Security.Cryptography;

using System.Threading.Tasks;

using System.Web.Script.Serialization;

using System.Windows.Forms;

using Microsoft.Win32;

using File=LongFile;

using Directory=LongDirectory;

class InstallState { public string Game,Version; public bool Voice,Startup,ExternalAddon; }

class Engine {

  public const string Version="0.2.4-beta.3";

 public readonly string Root; public readonly bool Test;

 static readonly JavaScriptSerializer Json=new JavaScriptSerializer();

 public Engine(string root,bool test){Root=Path.GetFullPath(root);Test=test;}

 public string StatePath{get{return Path.Combine(Root,"install.json");}}

 public string StateWarning;

 public InstallState ReadState(){

  if(!File.Exists(StatePath))return null;

  try{var state=Json.Deserialize<InstallState>(File.ReadAllText(StatePath));if(state==null||InstallerDiscovery.Normalize(state.Game)==null)throw new ArgumentException("Invalid install record");return state;}

  catch(ArgumentException){StateWarning="Previous install record is unreadable. Select your game folder to repair; microphone and WoW settings are kept.";return null;}

  catch(InvalidOperationException){StateWarning="Previous install record is unreadable. Select your game folder to repair; microphone and WoW settings are kept.";return null;}

 }

 public static string SafeChild(string root,string relative){

  if(string.IsNullOrEmpty(relative)||Path.IsPathRooted(relative))throw new IOException("Invalid package path");

  string basePath=Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar)+Path.DirectorySeparatorChar;

  string full=Path.GetFullPath(Path.Combine(basePath,relative));

  if(!full.StartsWith(basePath,StringComparison.OrdinalIgnoreCase))throw new IOException("Package path escapes its folder");

  return full;

 }

 public static void AssertNoLinks(string path){

  var d=new DirectoryInfo(LongPath.IO(path));

  while(d!=null){if(d.Exists&&(d.Attributes&FileAttributes.ReparsePoint)!=0)throw new IOException("Please choose a folder without junctions or symbolic links.");d=d.Parent;}

 }

 public void ValidateGame(string game){

  game=Path.GetFullPath(game);AssertNoLinks(game);

  string exe=WoWClients.ExecutablePath(game);

  if(exe==null)throw new IOException("Wow.exe was not found or could not be read in the selected folder: " + game + ". Select the Forever client folder, usually _forever_. Legacy Forever beta folders containing WowB.exe are also supported. The shared Data folder may be in its parent.");

  if(!Test){

   var v=FileVersionInfo.GetVersionInfo(exe);

   if(!SupportedVersion(v.FileVersion))throw new IOException("This release supports WoW Forever 1.60.x only. It does not support Retail or Classic clients.");

   if(WoWClients.AnyClientRunning())throw new IOException("Close WoW before installing or updating PadChat.");

  }

  AssertNoLinks(Path.Combine(game,"Interface","AddOns","PadChat"));

 }

 public static bool SupportedVersion(string value){return WoWClients.SupportedVersion(value);}

 static void CopyTree(string from,string to){

  Directory.CreateDirectory(to);

  foreach(string file in Directory.GetFiles(from)){File.Copy(file,Path.Combine(to,Path.GetFileName(file)),true);}

  foreach(string dir in Directory.GetDirectories(from)){if((File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0)throw new IOException("Unexpected linked folder");CopyTree(dir,Path.Combine(to,Path.GetFileName(dir)));}

 }

 static void DeleteOwnedTree(string path){

  AssertNoLinks(path);

  if(!Directory.Exists(path))return;

  // Refuse linked descendants before any recursive removal.

  foreach(string dir in Directory.GetDirectories(path,"*",SearchOption.AllDirectories))AssertNoLinks(dir);

  Directory.Delete(path,true);

 }

 static string Hash(string file){using(var h=SHA256.Create())using(var s=File.OpenRead(file)){return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}}

 public static void Extract(Stream payload,string target){

  using(var zip=new ZipArchive(payload,ZipArchiveMode.Read)){

   foreach(var entry in zip.Entries){string dest=SafeChild(target,entry.FullName);if(entry.FullName.EndsWith("/")){Directory.CreateDirectory(dest);continue;}

    Directory.CreateDirectory(Path.GetDirectoryName(dest));using(var input=entry.Open())using(var output=File.Create(dest))input.CopyTo(output);

   }

  }

  string mf=SafeChild(target,"manifest.json");

  var expected=Json.Deserialize<Dictionary<string,string>>(File.ReadAllText(mf));

  var files=Directory.GetFiles(target,"*",SearchOption.AllDirectories);

  if(files.Length!=expected.Count+1)throw new IOException("Package contains unexpected files");

  foreach(var item in expected){string file=SafeChild(target,item.Key);if(!File.Exists(file)||Hash(file)!=item.Value)throw new IOException("Package integrity failed: "+item.Key);}

 }

 public void StopHelper(){

  if(Test)return;

  // Stop automatic restarts before replacing/removing its managed App folder.
  string launcher=Path.Combine(Root,"App","PadChatLauncher.exe");
  if(File.Exists(launcher)){
   using(var p=Process.Start(new ProcessStartInfo(launcher,"--stop"){UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden})){if(!p.WaitForExit(5000))throw new IOException("PadChat startup launcher did not respond.");}
   for(int n=0;n<60;n++){
    bool running=false;foreach(var p in Process.GetProcessesByName("PadChatLauncher")){try{running|=string.Equals(p.MainModule.FileName,launcher,StringComparison.OrdinalIgnoreCase);}catch{}finally{p.Dispose();}}
    if(!running)break;if(n==59)throw new IOException("PadChat startup launcher is still closing. Try again shortly.");System.Threading.Thread.Sleep(100);
   }
  }

  string helper=Path.Combine(Root,"App","PadChatVoice.exe");

  if(File.Exists(helper)){var p=Process.Start(new ProcessStartInfo(helper,"--stop"){UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden});if(!p.WaitForExit(5000))throw new IOException("PadChat voice did not respond. Exit it from the tray before continuing.");p.Dispose();}

  // A matching installed process must finish closing before its DLLs move.

  for(int n=0;n<60;n++){

   bool running=false;

   foreach(var p in Process.GetProcessesByName("PadChatVoice")){try{running|=string.Equals(p.MainModule.FileName,helper,StringComparison.OrdinalIgnoreCase);}catch{}finally{p.Dispose();}}

   if(!running)return;System.Threading.Thread.Sleep(100);

  }

  throw new IOException("PadChat is still closing. Try again in a few seconds.");

 }

 public bool KeptAddon;
 // Unknown versions (including local development builds) are never downgraded.
 static bool KeepExisting(string folder,bool requested) {
  if(!Directory.Exists(folder)){
   if(requested)throw new IOException("Voice-only repair needs an existing PadChat addon. Clear the checkbox to install both.");
   return false;
  }
  string toc=Path.Combine(folder,"PadChat.toc");AssertNoLinks(toc);
  if(!File.Exists(toc))throw new IOException("Existing PadChat folder has no PadChat.toc. Check the game folder before repair.");
  if(requested)return true;
  string line=File.ReadAllText(toc).Split('\n').FirstOrDefault(v=>v.StartsWith("## Version:",StringComparison.OrdinalIgnoreCase));
  if(line==null)return true;
  string installed=line.Substring(11).Trim();
  if(installed==Version)return false;
  var m=System.Text.RegularExpressions.Regex.Match(installed,@"^(\d+\.\d+\.\d+)(?:-(?:preview|beta)\.\d+)?$");
  System.Version current;
  if(!m.Success||!System.Version.TryParse(m.Groups[1].Value,out current))return true;
  int order=current.CompareTo(new System.Version(Version.Split('-')[0]));
  if(order!=0)return order>0;
  // Keep stable, unknown and other channels. Only upgrade an earlier numbered beta.
  string prefix=Version.Split('-')[0]+"-beta.";
  int older,shipping;
  return !installed.StartsWith(prefix,StringComparison.Ordinal)||!Version.StartsWith(prefix,StringComparison.Ordinal)
    ||!int.TryParse(installed.Substring(prefix.Length),out older)
    ||!int.TryParse(Version.Substring(prefix.Length),out shipping)||older>=shipping;
 }
 public void Install(string game,bool voice,bool startup,string payloadPath,string uninstallerPath,bool failAfterSwap,bool helperOnly=false){
  using(var transaction=AcquireTransaction())InstallLocked(game,voice,startup,payloadPath,uninstallerPath,failAfterSwap,helperOnly);
 }
 sealed class Transaction : IDisposable {
  System.Threading.Mutex mutex;
  public Transaction(){
   mutex=new System.Threading.Mutex(false,"Local\\PadChat.Setup.Transaction.v1");
   bool acquired=false;
   try{try{acquired=mutex.WaitOne(0);}catch(System.Threading.AbandonedMutexException){acquired=true;}
    if(!acquired)throw new IOException("Another PadChat installer or uninstaller is running. Close it and try again.");
   }catch{mutex.Dispose();mutex=null;throw;}
  }
  public void Dispose(){if(mutex!=null){mutex.ReleaseMutex();mutex.Dispose();mutex=null;}}
 }
 static IDisposable AcquireTransaction(){return new Transaction();}
 void InstallLocked(string game,bool voice,bool startup,string payloadPath,string uninstallerPath,bool failAfterSwap,bool helperOnly=false){

  game=Path.GetFullPath(game);ValidateGame(game);AssertNoLinks(Root);Directory.CreateDirectory(Root);

  var previous=ReadState();

  if(previous!=null&&!string.Equals(previous.Game,game,StringComparison.OrdinalIgnoreCase))throw new IOException("PadChat is already installed for another game folder. Uninstall it first to switch folders.");

  string work=Path.Combine(Root,"stage-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(work);

  string addon=Path.Combine(game,"Interface","AddOns","PadChat"), app=Path.Combine(Root,"App");

  string addonNew=addon+".padchat-new", addonOld=addon+".padchat-backup", appNew=app+".new", appOld=app+".backup";

  bool movedAddon=false,movedApp=false,ownsAddonNew=false,ownsAppNew=false,integrationTouched=false,hadAddon=Directory.Exists(addon),hadApp=Directory.Exists(app);

  string oldState=File.Exists(StatePath)?File.ReadAllText(StatePath):null;

  try{

   foreach(var p in new[]{addonNew,addonOld,appNew,appOld}){AssertNoLinks(p);if(Directory.Exists(p)||File.Exists(p))throw new IOException("A previous installation left a staging folder: "+p+". Review it before retrying.");}

   using(var p=File.OpenRead(payloadPath))Extract(p,work);

   if(helperOnly&&!voice)throw new IOException("Check Install voice typing to repair voice only.");
   KeptAddon=KeepExisting(addon,helperOnly);
   if(KeptAddon&&!voice)throw new IOException("Existing addon is newer or unrecognised. No changes made.");
   if(!KeptAddon){Directory.CreateDirectory(Path.GetDirectoryName(addon));ownsAddonNew=true;CopyTree(Path.Combine(work,"PadChat"),addonNew);}

   if(voice){ownsAppNew=true;CopyTree(Path.Combine(work,"App"),appNew);VerifyBackend(appNew);}

   StopHelper();

   if(!KeptAddon){if(hadAddon)Directory.Move(addon,addonOld);movedAddon=true;Directory.Move(addonNew,addon);}

   if(hadApp)Directory.Move(app,appOld);movedApp=true;if(voice)Directory.Move(appNew,app);

   if(failAfterSwap)throw new IOException("Injected update failure");

   var state=new InstallState{Game=game,Voice=voice,Startup=voice&&startup,Version=Version,ExternalAddon=KeptAddon};

   File.WriteAllText(StatePath,Json.Serialize(state));

   File.Copy(uninstallerPath,Path.Combine(Root,"Uninstall.exe"),true);

   CopyTree(Path.Combine(work,"Docs"),Path.Combine(Root,"Docs"));

   integrationTouched=true;Integrate(state);

   // Cleanup after commit cannot turn a successful update into a partial rollback.

   foreach(var backup in new[]{addonOld,appOld})try{DeleteOwnedTree(backup);}catch(IOException){}catch(UnauthorizedAccessException){}

  }catch{

   if(movedAddon){DeleteOwnedTree(addon);if(hadAddon&&Directory.Exists(addonOld))Directory.Move(addonOld,addon);}

   if(movedApp){DeleteOwnedTree(app);if(hadApp&&Directory.Exists(appOld))Directory.Move(appOld,app);}

   if(movedAddon||movedApp){if(oldState==null){if(File.Exists(StatePath))File.Delete(StatePath);}else File.WriteAllText(StatePath,oldState);}

   if(integrationTouched){if(previous!=null)Integrate(previous);else RemoveIntegration();}

   throw;

  }finally{

   DeleteOwnedTree(work);
   if(ownsAddonNew)DeleteOwnedTree(addonNew);
   if(ownsAppNew)DeleteOwnedTree(appNew);

  }

 }

 public static void VerifyBackend(string app){

  string worker=Path.Combine(app,"Backend","voice-backend.exe");

  if(!File.Exists(worker))throw new IOException("The bundled speech engine is missing");

  var info=new ProcessStartInfo(worker,"--list-inputs"){WorkingDirectory=app,UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden,RedirectStandardInput=true,RedirectStandardOutput=true,RedirectStandardError=true};

  using(var p=Process.Start(info)){

   p.StandardInput.Close();

   var stdout=p.StandardOutput.ReadToEndAsync();var stderr=p.StandardError.ReadToEndAsync();

   if(!p.WaitForExit(30000)){p.Kill();throw new IOException("The speech engine did not start within 30 seconds.");}

   if(p.ExitCode!=0||!stdout.Result.Contains("\"microphones\""))throw new IOException("The speech engine could not start. "+stderr.Result);

  }

 }

 void Shortcut(string directory,string label,string target,string arguments){

  Directory.CreateDirectory(directory);

  if(Test){File.WriteAllText(Path.Combine(directory,label+".lnk"),Json.Serialize(new{TargetPath=target,Arguments=arguments}));return;}

  Type t=Type.GetTypeFromProgID("WScript.Shell");dynamic shell=Activator.CreateInstance(t);

  dynamic link=shell.CreateShortcut(Path.Combine(directory,label+".lnk"));link.TargetPath=target;link.Arguments=arguments;link.WorkingDirectory=Path.GetDirectoryName(target);link.Save();

  System.Runtime.InteropServices.Marshal.FinalReleaseComObject(link);System.Runtime.InteropServices.Marshal.FinalReleaseComObject(shell);

 }

 string StartupPath{get{return Test?Path.Combine(Root,"test-os","Startup"):Environment.GetFolderPath(Environment.SpecialFolder.Startup);}}

 string MenuPath{get{return Test?Path.Combine(Root,"test-os","StartMenu"):Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs),"PadChat");}}

 void Integrate(InstallState s){

  if(Test){Directory.CreateDirectory(StartupPath);Directory.CreateDirectory(MenuPath);File.WriteAllText(Path.Combine(MenuPath,"registration.json"),Json.Serialize(s));}

  string startup=Path.Combine(StartupPath,"PadChat.lnk");if(File.Exists(startup))File.Delete(startup);

  Directory.CreateDirectory(MenuPath);

  foreach(string label in new[]{"PadChat Voice","Choose microphone"}){string p=Path.Combine(MenuPath,label+".lnk");if(File.Exists(p))File.Delete(p);}

  // Rollback can restore a pre-launcher package. Restore its matching shortcuts
  // too; never point an older restored installation at a missing new launcher.
  string launcher=Path.Combine(Root,"App","PadChatLauncher.exe");
  bool supervised=File.Exists(launcher);
  string entry=supervised?launcher:Path.Combine(Root,"App","PadChatVoice.exe");
  if(s.Voice){Shortcut(MenuPath,"PadChat Voice",entry,supervised?"--voice":"");Shortcut(MenuPath,"Choose microphone",entry,"--microphone");if(s.Startup)Shortcut(StartupPath,"PadChat",entry,"");}

  Shortcut(MenuPath,"PadChat Help",Path.Combine(Root,"Docs","START-HERE.txt"),"");Shortcut(MenuPath,"Uninstall PadChat",Path.Combine(Root,"Uninstall.exe"),"");

  if(Test)return;

  using(var key=Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\PadChat")){

   key.SetValue("DisplayName","PadChat for WoW Forever");key.SetValue("DisplayVersion",s.Version);key.SetValue("Publisher","PadChat contributors");key.SetValue("UninstallString","\""+Path.Combine(Root,"Uninstall.exe")+"\"");key.SetValue("InstallLocation",Root);key.SetValue("NoModify",1);key.SetValue("NoRepair",1);

  }

 }

 void RemoveIntegration(){

  if(File.Exists(Path.Combine(StartupPath,"PadChat.lnk")))File.Delete(Path.Combine(StartupPath,"PadChat.lnk"));

  DeleteOwnedTree(MenuPath);

  if(!Test)Registry.CurrentUser.DeleteSubKeyTree(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\PadChat",false);

 }

 public void Uninstall(){
  using(var transaction=AcquireTransaction())UninstallLocked();
 }
 void UninstallLocked(){

  var s=ReadState();if(s==null)throw new IOException("No PadChat installation record was found.");

  // Validate recorded paths again before removing just our two managed folders.

  if(!Test&&WoWClients.AnyClientRunning())throw new IOException("Close WoW before uninstalling PadChat.");

  if(string.IsNullOrWhiteSpace(s.Game)||!Path.IsPathRooted(s.Game))throw new IOException("The saved game folder is invalid.");

  AssertNoLinks(s.Game);AssertNoLinks(Root);StopHelper();

  string addon=Path.Combine(s.Game,"Interface","AddOns","PadChat");

  if(!s.ExternalAddon&&!KeepExisting(addon,false))DeleteOwnedTree(addon);DeleteOwnedTree(Path.Combine(Root,"App"));

  RemoveIntegration();File.Delete(StatePath);

  // Keep microphone choice, learned words / WoW SavedVariables and documentation.

 }

}

class SetupForm:Form {

 readonly Engine engine; TextBox folder;CheckBox voice,startup,helperOnly;Button install,browse;Label status;

 public SetupForm(Engine e,string[] args){

  engine=e;Text="PadChat Setup - "+Engine.Version;ClientSize=new Size(740,445);Font=new Font("Segoe UI",10);StartPosition=FormStartPosition.CenterScreen;FormBorderStyle=FormBorderStyle.FixedDialog;MaximizeBox=false;

  var title=new Label{Text="Controller chat and local voice typing",Location=new Point(24,18),Size=new Size(690,35),Font=new Font("Segoe UI",17,FontStyle.Bold)};

  var expl=new Label{Text="For WoW Forever 1.60.x on Windows 10/11 (64-bit). Close WoW first.\nInstalls for your Windows account. No Python, drivers or administrator prompt needed unless the game folder is protected.",Location=new Point(24,66),Size=new Size(690,68)};

  var fLabel=new Label{Text="WoW Forever client folder (contains Wow.exe)",Location=new Point(24,142),Size=new Size(670,24)};

  folder=new TextBox{Location=new Point(24,170),Size=new Size(572,28)};browse=new Button{Text="Browse...",Location=new Point(612,167),Size=new Size(103,32)};

  var old=e.ReadState();folder.Text=InstallerDiscovery.InitialFolder(old==null?null:old.Game);

  browse.Click+=(s,a)=>{using(var dialog=new FolderBrowserDialog{Description="Select the WoW Forever _forever_ folder containing Wow.exe",SelectedPath=folder.Text})if(dialog.ShowDialog()==DialogResult.OK)folder.Text=dialog.SelectedPath;};

  voice=new CheckBox{Text="Install voice typing (English, processed locally; includes speech models)",Checked=old==null||old.Voice,Location=new Point(24,218),Size=new Size(690,28)};

  startup=new CheckBox{Text="Start with Windows; launch voice automatically when WoW Forever opens",Checked=old==null||old.Startup,Location=new Point(24,250),Size=new Size(690,28)};

  helperOnly=new CheckBox{Text="Repair voice only (keep the existing addon and its version)",Enabled=voice.Checked,Location=new Point(24,282),Size=new Size(690,28)};
  voice.CheckedChanged+=(s,a)=>{helperOnly.Enabled=voice.Checked;if(!voice.Checked)helperOnly.Checked=false;};
  voice.CheckedChanged+=(s,a)=>startup.Enabled=voice.Checked;startup.Enabled=voice.Checked;

  if(args.Length==5&&args[0]=="--elevated-install"){folder.Text=args[1];voice.Checked=args[2]=="1";startup.Checked=args[3]=="1";helperOnly.Checked=args[4]=="1";Shown+=(s,a)=>Install(null,EventArgs.Empty);}

  var conflict=new Label{Text="Newer and unrecognised addon versions are kept automatically.",Location=new Point(24,316),Size=new Size(690,32)};
  status=new Label{Text=e.StateWarning??"Choose your game folder, then install. Settings are kept on updates.",Location=new Point(24,354),Size=new Size(690,38)};

  install=new Button{Text=old==null?"Install PadChat":"Update / repair",Location=new Point(508,400),Size=new Size(206,34)};install.Click+=Install;

  Controls.AddRange(new Control[]{title,expl,fLabel,folder,browse,voice,startup,helperOnly,conflict,status,install});

 }

 static string FindGame(){return InstallerDiscovery.FindGame();}

 async void Install(object sender,EventArgs args){

  string game=folder.Text;bool withVoice=voice.Checked,auto=withVoice&&startup.Checked,keep=withVoice&&helperOnly.Checked;

  try{engine.ValidateGame(game);if(!Environment.Is64BitOperatingSystem)throw new IOException("64-bit Windows is required.");}catch(Exception ex){MessageBox.Show(this,ex.Message,"PadChat",MessageBoxButtons.OK,MessageBoxIcon.Information);return;}

  install.Enabled=browse.Enabled=voice.Enabled=startup.Enabled=helperOnly.Enabled=folder.Enabled=false;status.Text="Verifying and installing bundled files. This can take a minute...";

  string work=Path.Combine(Path.GetTempPath(),"PadChat-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(work);

  try{

   await Task.Run(()=>{

    using(var input=System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))using(var output=File.Create(Path.Combine(work,"payload.zip")))input.CopyTo(output);

    using(var input=System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("Uninstall.exe"))using(var output=File.Create(Path.Combine(work,"Uninstall.exe")))input.CopyTo(output);

    engine.Install(game,withVoice,auto,Path.Combine(work,"payload.zip"),Path.Combine(work,"Uninstall.exe"),false,keep);

   });

   status.Text="Installed. Start WoW and enable PadChat. Use touchpad click or controller setup; F9 is optional.";

   if(withVoice)Process.Start(new ProcessStartInfo(Path.Combine(engine.Root,"App","PadChatLauncher.exe"),"--voice"){UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden});

   MessageBox.Show(this,(engine.KeptAddon?"Your existing addon was kept.":"PadChat addon installed.")+(withVoice?"\n\nIn WoW, open PadChat > Help > Guided setup. Save your controls, reload, then test the microphone without sending. Voice uses local recognition, the Windows clipboard and simulated shortcuts. Choose Draft in Voice to use the on-screen Send button.":"\n\nEnable PadChat in WoW. Open the keyboard with F9 or configure your controller."),"PadChat installed");Close();
  }catch(UnauthorizedAccessException){

   status.Text="Windows permission is needed for the game folder.";

   if(MessageBox.Show(this,"The game folder is protected. Allow a Windows administrator prompt to install there? Use your SAME Windows account. The failed attempt has been rolled back.","PadChat game-folder access",MessageBoxButtons.YesNo)==DialogResult.Yes){

    try{Process.Start(new ProcessStartInfo(Application.ExecutablePath,"--elevated-install \""+game+"\" "+(withVoice?"1":"0")+" "+(auto?"1":"0")+" "+(keep?"1":"0")){UseShellExecute=true,Verb="runas",WindowStyle=ProcessWindowStyle.Normal});Close();}catch(System.ComponentModel.Win32Exception){status.Text="Windows permission was cancelled. Nothing was installed.";}

   }

  }

  catch(Exception ex){status.Text="Installation failed: "+ex.Message;MessageBox.Show(this,ex.Message,"PadChat setup failed");}

  finally{if(Directory.Exists(work))Directory.Delete(work,true);install.Enabled=browse.Enabled=voice.Enabled=folder.Enabled=true;helperOnly.Enabled=startup.Enabled=voice.Checked;}

 }

}

class Program {

 [STAThread] static int Main(string[] args){

  AppContext.SetSwitch("Switch.System.IO.UseLegacyPathHandling",false);

  AppContext.SetSwitch("Switch.System.IO.BlockLongPaths",false);

  try{

   if(args.Length==2&&args[0]=="--validate-game"){new Engine(Path.Combine(Path.GetTempPath(),"PadChat-validation-unused"),false).ValidateGame(args[1]);Console.WriteLine("PASS: Forever client folder validated; no files or settings changed.");return 0;}
   if(args.Length==1&&args[0]=="--discovery-test"){InstallerDiscovery.SelfTest();return 0;}

   if(args.Length==4&&args[0]=="--self-test")return SelfTest(args[1],args[2],args[3]);

   Application.EnableVisualStyles();string root=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"PadChat");

   var e=new Engine(root,false);

#if UNINSTALL

   if(MessageBox.Show("Remove PadChat and its Windows startup entry? WoW must be closed. Your microphone settings and WoW learned words are kept.","Uninstall PadChat",MessageBoxButtons.YesNo)!=DialogResult.Yes)return 0;

   try{e.Uninstall();MessageBox.Show("PadChat was removed. Your settings were kept.","PadChat");}

   catch(UnauthorizedAccessException){

    if(MessageBox.Show("Windows protects the game folder. Allow an administrator prompt to remove PadChat? Use the SAME Windows account.","PadChat game-folder access",MessageBoxButtons.YesNo)==DialogResult.Yes){

     try{Process.Start(new ProcessStartInfo(Application.ExecutablePath){UseShellExecute=true,Verb="runas",WindowStyle=ProcessWindowStyle.Normal});}catch(System.ComponentModel.Win32Exception){MessageBox.Show("Removal was cancelled. Run Uninstall PadChat again when ready.","PadChat");}

    }

   }

#else

   Application.Run(new SetupForm(e,args));

#endif

   return 0;

  }catch(Exception ex){if(args.Length>0){Console.Error.WriteLine(ex);return 1;}MessageBox.Show(ex.Message,"PadChat",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}

 }

 static void Check(bool condition,string message){if(!condition)throw new Exception("TEST: "+message);}

 static int SelfTest(string testRoot,string payload,string uninstaller){

  // Only isolated new directories. Never tests against an existing install/game.

  string root=Path.GetFullPath(testRoot);if(Directory.Exists(root))throw new IOException("Self-test requires a new empty test path.");Directory.CreateDirectory(root);

  if(payload=="embedded"){

   payload=Path.Combine(root,"shipping-payload.zip");uninstaller=Path.Combine(root,"shipping-uninstall.exe");

   using(var input=System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))using(var output=File.Create(payload))input.CopyTo(output);

   using(var input=System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("Uninstall.exe"))using(var output=File.Create(uninstaller))input.CopyTo(output);

  }

  string game=Path.Combine(root,"Games - fresh user","WoW Forever"),data=Path.Combine(root,"User Profile","PadChat");

  Directory.CreateDirectory(Path.Combine(game,"Data"));File.WriteAllText(Path.Combine(game,"WowB.exe"),"TEST-FIXTURE");

  var e=new Engine(data,true);bool rejected=false;try{e.ValidateGame(root);}catch(IOException){rejected=true;}Check(rejected,"Wrong game folder accepted");

  Check(Engine.SupportedVersion("1.60.1.70205")&&!Engine.SupportedVersion("11.2.0")&&!Engine.SupportedVersion("1.61.0")&&!Engine.SupportedVersion(null),"Client compatibility check");

  foreach(string bad in new[]{"../escape","/escape",@"C:\escape"}){rejected=false;try{Engine.SafeChild(root,bad);}catch(IOException){rejected=true;}Check(rejected,"Unsafe path accepted");}

  // Clean install from the identical payload and engine used by the GUI.

  e.Install(game,true,true,payload,uninstaller,false);Check(e.ReadState().Voice,"Voice install state");

  string addon=Path.Combine(game,"Interface","AddOns","PadChat");Check(File.Exists(Path.Combine(addon,"PadChat.toc")),"Addon installed");Check(File.Exists(Path.Combine(data,"test-os","Startup","PadChat.lnk")),"Startup registered");

  string toc=Path.Combine(addon,"PadChat.toc"),initialToc=File.ReadAllText(toc);
  File.WriteAllText(toc,"## Version: 0.2.4-beta.2\n");
  e.Install(game,true,true,payload,uninstaller,false);
  Check(!e.ReadState().ExternalAddon&&File.ReadAllText(toc)==initialToc,"Earlier beta did not upgrade");
  foreach(string keep in new[]{"0.2.4-beta.10","0.2.4-beta.1-local.custom"}){
   File.WriteAllText(toc,"## Version: "+keep+"\n");
   e.Install(game,true,true,payload,uninstaller,false);
   Check(e.ReadState().ExternalAddon&&File.ReadAllText(toc)=="## Version: "+keep+"\n","Later or custom addon overwritten");
  }
  File.WriteAllText(toc,"## Version: 0.2.4\n");
  e.Install(game,true,true,payload,uninstaller,false);
  Check(e.ReadState().ExternalAddon&&File.ReadAllText(toc)=="## Version: 0.2.4\n","Newer addon overwritten");
  File.WriteAllText(toc,"## Version: 0.2.2-preview.18\n");
  e.Install(game,true,true,payload,uninstaller,false,true);
  Check(e.ReadState().ExternalAddon&&File.ReadAllText(toc).Contains("preview.18"),"Voice-only repair replaced addon");
  e.Uninstall();Check(File.Exists(toc),"Voice-only uninstall deleted existing addon");
  File.WriteAllText(toc,initialToc);
  e.Install(game,true,true,payload,uninstaller,false);
  string startupLink=Path.Combine(data,"test-os","Startup","PadChat.lnk"),menu=Path.Combine(data,"test-os","StartMenu");
  Check(File.ReadAllText(startupLink).Contains("PadChatLauncher.exe"),"Startup bypasses launcher");
  Check(File.ReadAllText(Path.Combine(menu,"PadChat Voice.lnk")).Contains("--voice")&&File.ReadAllText(Path.Combine(menu,"Choose microphone.lnk")).Contains("--microphone"),"Menu launch modes lost");
  // Simulate a legacy installation's direct-to-helper entry points.
  foreach(string link in new[]{startupLink,Path.Combine(menu,"PadChat Voice.lnk"),Path.Combine(menu,"Choose microphone.lnk")})File.WriteAllText(link,"old PadChatVoice.exe");
  e.Install(game,true,true,payload,uninstaller,false);
  foreach(string link in new[]{startupLink,Path.Combine(menu,"PadChat Voice.lnk"),Path.Combine(menu,"Choose microphone.lnk")})Check(File.ReadAllText(link).Contains("PadChatLauncher.exe")&&!File.ReadAllText(link).Contains("PadChatVoice.exe"),"Legacy shortcut was not replaced");

  File.WriteAllText(Path.Combine(data,"voice-microphone.json"),"{\"name\":\"Test microphone\",\"hostapi\":\"MME\"}");

  Directory.CreateDirectory(Path.Combine(game,"Interface","AddOns","OtherAddon"));File.WriteAllText(Path.Combine(game,"Interface","AddOns","OtherAddon","keep.txt"),"untouched");

  string original=File.ReadAllText(Path.Combine(addon,"PadChat.toc"));

  string corrupt=Path.Combine(root,"corrupt.zip");File.Copy(payload,corrupt);

  using(var stream=File.Open(corrupt,FileMode.Open))using(var zip=new ZipArchive(stream,ZipArchiveMode.Update)){

   var entry=zip.GetEntry("PadChat/PadChat.toc");entry.Delete();using(var output=new StreamWriter(zip.CreateEntry("PadChat/PadChat.toc").Open()))output.Write("corrupt");

  }

  rejected=false;try{e.Install(game,false,false,corrupt,uninstaller,false);}catch(IOException){rejected=true;}Check(rejected&&File.ReadAllText(Path.Combine(addon,"PadChat.toc"))==original,"Corrupted payload changed installed addon");File.Delete(corrupt);

  rejected=false;try{e.Install(game,true,true,payload,uninstaller,true);}catch(IOException){rejected=true;}Check(rejected&&File.ReadAllText(Path.Combine(addon,"PadChat.toc"))==original,"Failed update did not roll back");

  e.Install(game,true,false,payload,uninstaller,false);Check(!File.Exists(Path.Combine(data,"test-os","Startup","PadChat.lnk")),"Startup opt-out ignored");Check(File.Exists(Path.Combine(data,"voice-microphone.json")),"Mic preference lost on update");

  e.Install(game,false,false,payload,uninstaller,false);Check(!Directory.Exists(Path.Combine(data,"App")),"Keyboard-only upgrade kept helper");

  e.Uninstall();Check(!Directory.Exists(addon)&&!File.Exists(e.StatePath),"Uninstall left managed addon/state");Check(File.Exists(Path.Combine(data,"voice-microphone.json")),"Uninstall lost settings");Check(File.Exists(Path.Combine(game,"Interface","AddOns","OtherAddon","keep.txt")),"Other addon was changed");

  e.Install(game,true,true,payload,uninstaller,false);Check(e.ReadState().Voice,"Reinstall failed");e.Uninstall();

  Console.WriteLine("PASS: fresh install, paths with spaces/Unicode, wrong-client rejection, path traversal, integrity, update rollback, startup opt-out, keyboard-only, uninstall, preferences, other add-ons, reinstall.");return 0;

 }

}

