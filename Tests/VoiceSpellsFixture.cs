// Exercise a compiled companion without a window, microphone or game session.
// csc /r:System.Drawing.dll /r:System.Windows.Forms.dll VoiceSpellsFixture.cs
// VoiceSpellsFixture.exe <compiled VoicePTT> <frame directory> [export]
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;
using System.Reflection;
using System.Diagnostics;

class VoiceSpellsFixture {
 const BindingFlags flags=BindingFlags.NonPublic|BindingFlags.Public|BindingFlags.Static|BindingFlags.Instance;
 static Type p,view;
 static Form b;
 static object Read(string field){return view.GetField(field,flags).GetValue(b);}
 static void Set(string field,object v){p.GetField(field,flags).SetValue(null,v);}
 static object Call(string n,params object[] args){return view.GetMethod(n,flags).Invoke(b,args);}
 static void Check(bool pass,string why){if(!pass)throw new Exception(why);}
 static Bitmap Render(long now,int level,long stamp,bool ready){
  Call("SetMicrophoneState",true,ready,level,stamp,now);
  Call("StepLevel",now);
  view.GetField("frameTime",flags).SetValue(b,now);
  Call("UpdateGlow",now);
  return (Bitmap)Call("ComposeFrame");
 }
 // Isolate the spell from the opaque notification and measure its
 // horizontal reach at the same scale regardless of desktop resolution.
 static Bitmap Effect(){
  var layer=new Bitmap(b.Width,b.Height);
  using(var g=Graphics.FromImage(layer))Call("DrawMicrophone",g);
  return layer;
 }
 static int Span(){
  using(var image=Effect()){
   float centre=(float)Read("spellX"),scale=(float)Read("spellScale");
   float max=0;
   for(int x=0;x<image.Width*.42;x++)for(int y=0;y<image.Height;y++)
    if(image.GetPixel(x,y).A>50)max=Math.Max(max,Math.Abs(x-centre));
   return (int)Math.Round(max/scale);
  }
 }
 static bool SameEffect(Bitmap a,Bitmap b){
  for(int x=0;x<a.Width*.42;x++)for(int y=0;y<a.Height;y++)
   if(a.GetPixel(x,y)!=b.GetPixel(x,y))return false;
  return true;
 }
 static double Value(string n){
  var spell=Read("spell");return (double)spell.GetType().GetProperty(n,flags).GetValue(spell,null);
 }
 static readonly int[] levels={0,0,0,0,0,0,8,12,16,21,27,26,25,17,15,13,20,32,36,36,27,20,16,8,0,0,0,0,0,0,0,0,0,0,20,24,32,43,46,40,41,43,51,58,59,51,37,32,29,43,57,62,67,64,53,46,41,62,67,75,78,72,67,64,78,82,85,81,78,68,57,48,46,48,62,71,72,81,84,73,70,56,48,42,31,28,18,12,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0};
 [STAThread] static int Main(string[] args){
  try{
   p=Assembly.LoadFile(Path.GetFullPath(args[0])).GetType("VoicePTT",true);
   view=p.GetNestedType("Badge",flags);
   string folder=args[1];Directory.CreateDirectory(folder);
   using(b=(Form)Activator.CreateInstance(view,true)){
    Set("badge",b);Set("phase","recording");Set("voiceReview",true);
    var label=(Label)Read("label");
    string[] styles="Warcraft Modern Horde Alliance Dark Contrast DeathKnight DemonHunter Druid Evoker Hunter Mage Monk Paladin Priest Rogue Shaman Warlock Warrior".Split(' ');
    int frames=0;
    var clock=Stopwatch.StartNew();
    long time=5000;
    for(int i=0;i<styles.Length;i++)for(int mode=0;mode<=2;mode++){
     string name=styles[i];Set("probeToken","77.7.77."+(i+1).ToString("00")+mode);
     b.Size=new Size(432,72);
     Set("phase","probe");
     label.Text="Getting ready...\nKeep holding PTT. Wait for the green cue.";
     Render(time,98,time,false);
     Check(Span()<39&&Value("Strength")==0,name+" previous spell during probe");
     Set("phase","recording");
     label.Text="Getting microphone ready...\nTo: Trade\nKeep holding PTT. Wait for the green cue.";
     time+=40;Render(time,99,time,false);
     bool banner=mode>0&&(name=="Horde"||name=="Alliance");
     int silent=0,quiet=0,mid=0,loud=0;
     using(var waiting=Effect()){
      Check(waiting.GetPixel(93,36).A>120,name+" missing mic");
      label.Text="READY - SPEAK NOW | Release L2 + R3 to review\nTo: Whisper to Lyra\nListening...";

      Check((string)Read("style")==name,name+" probe");
      time+=40;Render(time,0,time,true);
      using(var ready=Effect())Check(SameEffect(waiting,ready),name+" changed art on readiness");
      foreach(int level in new[]{0,18,45,80,0}){
       int extent=0;
       for(int j=0;j<22;j++){
        time+=40;var img=Render(time,level,time,true);frames++;
        if(j>=17)extent=Math.Max(extent,Span());
        Check(img.GetPixel(93,36).A>120,name+" missing notification");
       }
       if(level==0){
        silent=extent;
        Check((banner?silent>74&&silent<132:silent<39)&&Value("Growth")==0&&Value("Strength")==0,name+" false level "+silent);
       }else if(level==18)quiet=extent;else if(level==45)mid=extent;else loud=extent;
      }
      if(mode==0)Check(loud<39,name+" moving with Off");
      else Check(silent<quiet&&quiet<mid&&mid<loud&&loud<254,name+" signal response "+mode+" "+silent+" "+quiet+" "+mid+" "+loud);
      time+=40;Render(time,80,time,true);long old=time;
      for(int j=0;j<25;j++){time+=40;Render(time,80,old,true);}
      Check(Value("Strength")==0&&Value("Growth")==0,"stale "+name);
      time+=40;Render(time,85,time,true);Call("SetMicrophoneState",false,false,0,0L,time);
      Check(Value("Strength")==0&&Value("Growth")==0,"stop "+name);
      label.Text="Finishing your message locally... Escape cancels.\nMeet at the bank";
      Set("phase","processing");Call("UpdateProcessing",true);
      for(int tick=0;tick<3;tick++){
       time+=225;Call("StepLevel",time);Call("UpdateGlow",time);Call("ComposeFrame");
       using(var release=Effect())Check(SameEffect(waiting,release),name+" switched animation on release");
      }
      Call("UpdateProcessing",false);Set("phase","recording");
      label.Text="READY - SPEAK NOW | Release L2 / LT + R3 to send\nTo: Trade\nListening...";
     }
     if(mode==2){
      if(name=="DemonHunter"){
       var meter=Read("spell");
       var mark=meter.GetType().GetField("strikeAt",flags);
       for(int j=0;j<19;j++){time+=40;Render(time,0,time,true);}
       time+=40;Render(time,42,time,true);
       if((long)mark.GetValue(meter)!=time) throw new Exception("First onset missed");
       long first=time;
       for(int j=0;j<24;j++){time+=40;Render(time,42,time,true);}
       if((long)mark.GetValue(meter)!=first)throw new Exception("Repeated on held sound");
       time+=40;Render(time,68,time,true);
       if((long)mark.GetValue(meter)!=time)throw new Exception("Next accent ignored");
       time+=40;Render(time,87,time,true);
       if((long)mark.GetValue(meter)!=time-40)throw new Exception("False double strike");
       Call("SetMicrophoneState",false,false,0,0L,time);
       if((long)mark.GetValue(meter)>0)throw new Exception("Stale strike after release");
       time+=40;Render(time,0,time,true);
       Console.WriteLine("PASS first attack, sustained sound, second accent, debounce, cancel.");
      }
      if(name=="Horde" || name=="Alliance"){
       var meter=Read("spell");
       var flag=meter.GetType().GetField("flag",flags).GetValue(meter);
       var phase=flag.GetType().GetField("phase",flags);
       var flow=flag.GetType().GetField("flow",flags);
       double low=0;
       foreach(int val in new[]{15,75}){
        for(int j=0;j<20;j++){time+=40;Render(time,val,time,true);}
        double pos=(double)phase.GetValue(flag);
        time+=40;Render(time,val,time,true);
        double delta=((double)phase.GetValue(flag)-pos+2*Math.PI)%(2*Math.PI);
        if(val==15) low=delta;
        else Check(delta>low*2,name+" peak does not lift flutter speed");
        Console.WriteLine(name+" "+val+" flutter Hz "+(delta/(2*Math.PI)*25).ToString("F2"));
       }
       Call("SetMicrophoneState",false,false,0,0L,time);
       Check((double)flow.GetValue(flag)==0,name+" stale wind");
       time+=40;Render(time,0,time,true);
      }
      Console.WriteLine(name+" width "+quiet+"/"+mid+"/"+loud);
      for(int f=0;f<levels.Length;f++){
       time+=40;Bitmap img=Render(time,levels[f],time,true);
       if(args.Length>2 || f==66)img.Save(Path.Combine(folder,name+"-"+f.ToString("D3")+".png"),ImageFormat.Png);
      }
      label.Text="READY - SPEAK NOW | Release L2 + R3 to review\nTo: Whisper to Lyra\nMeet at the bank in Orgrimmar";
      foreach(var size in new[]{new Size(300,58),new Size(432,72),new Size(648,108)}){
       b.Size=size;
       for(int j=0;j<16;j++){time+=40;Render(time,84,time,true);}
       if(name=="Druid")((Bitmap)Call("ComposeFrame")).Save(Path.Combine(folder,"caption-"+size.Width+".png"),ImageFormat.Png);
      }
     }
    }
    Check(!b.Visible,"Window displayed");
    Console.WriteLine("PASS 19 themes, 3 motion settings, "+frames+" steady-state frames plus release, stale input, captions, resize. "+clock.ElapsedMilliseconds+" ms.");
   }
   return 0;
  }catch(Exception ex){Console.Error.WriteLine(ex);return 1;}
 }
}

