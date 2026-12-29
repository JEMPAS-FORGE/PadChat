using System;
using System.Drawing;
using System.Runtime.InteropServices;

partial class VoicePTT {
 // Only check the small, visible voice indicator in the foreground client.
 // A match requests a normal probe. The fresh recipe destination is mandatory.
 [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
 // WoW's UI units, screen pixels and DPI units need not agree.
 // Classify one scanline once and check all seven centres at the same
 // scale. A colour match alone never authorizes microphone access.
 static int RecipeColour(Color c){
  if(c.R>155&&c.G>95&&c.G>c.B+38&&c.R>c.B+88)return 1;
  if(c.B>138&&c.G>120&&c.B>c.R+70&&c.G>c.R+56)return 2;
  return 0;
 }
 static readonly int[] recipePattern={1,2,2,1,1,2,1};
 static bool RecipeBars(Bitmap line){
  int mid=line.Width/2;
  if(RecipeColour(line.GetPixel(mid,0))!=1)return false;
  int[] codes=new int[line.Width];
  for(int i=0;i<codes.Length;i++)codes[i]=RecipeColour(line.GetPixel(i,0));
  for(int pitch=4;pitch<=Math.Min(30,mid/3);pitch++){
   for(int offset=-1;offset<=1;offset++){
    bool ok=true;
    for(int i=0;i<7;i++){
     int x=mid+offset+(i-3)*pitch;
     if(x<0||x>=codes.Length||codes[x]!=recipePattern[i]){ok=false;break;}
     if(pitch>=8&&codes.Length>61&&(x<1||x+1>=codes.Length||
       codes[x-1]!=recipePattern[i]&&codes[x+1]!=recipePattern[i])){ok=false;break;}
    }
    if(ok)return true;
   }
  }
  return false;
 }
 static int recipeChecks,recipeMatches;
 static bool RecipeCue(IntPtr window){
  recipeChecks++;
  IntPtr previous=IntPtr.Zero;
  try{
   if(window!=GetForegroundWindow()||!IsGame(window)||IsIconic(window))return false;
   previous=SetThreadDpiAwarenessContext(new IntPtr(-4));
   OverlayRect r;OverlayPoint p=new OverlayPoint();
   if(!GetClientRect(window,out r)||r.right<194||r.bottom<60||!ClientToScreen(window,ref p))return false;
   using(var line=new Bitmap(193,1)){
    using(var g=Graphics.FromImage(line)){
     g.CopyFromScreen(p.x+r.right/2-line.Width/2,p.y+r.bottom/2,0,0,line.Size);
    }
    return RecipeBars(line)&&window==GetForegroundWindow();
   }
  }catch(Exception){return false;}
  finally{if(previous!=IntPtr.Zero)SetThreadDpiAwarenessContext(previous);}
 }
 static bool RecipeOnly(bool test,bool recover,string cmd,string label){
  return !test&&!recover&&label=="Recipe filter (Square)"&&
   System.Text.RegularExpressions.Regex.IsMatch(cmd??"",@"\A/search [1-9][0-9]*\z");
 }
 sealed class RecipeGesture {
  bool down;long next,until;IntPtr game;
  public bool Poll(bool held,bool eligible,long now,IntPtr current,Func<IntPtr,bool> cue){
   if(!held){down=false;game=IntPtr.Zero;return false;}
   if(!down){down=true;game=eligible?current:IntPtr.Zero;next=now+500;until=now+1550;}
   if(!eligible||game!=current||now>until)game=IntPtr.Zero;
   if(game==IntPtr.Zero||now<next)return false;
   next=now+160;
   if(!cue(game))return false;
   game=IntPtr.Zero;return true;
  }
 }
 static readonly RecipeGesture recipeGesture=new RecipeGesture();
 static bool recipeCapture;
 static bool RecipeButton(uint buttons,string source){
  return (buttons&0x20000u)!=0;
 }
 static bool RecipeChord(bool chord,bool keyboardChord,bool controllerChord,bool connected,uint buttons,bool changed){
  bool down=connected&&RecipeButton(buttons,inputSource);
  bool possible=down&&!changed&&!neutralRequired&&voiceEnabled&&voicePad!="NONE"&&voicePad!="WEST"
   &&!keyboardChord&&!controllerChord&&phase=="idle"&&!latched&&heldAt==0;
  if(recipeGesture.Poll(down,possible,Now,down?GetForegroundWindow():IntPtr.Zero,RecipeCue)){
   recipeMatches++;latched=true;pressWindow=GetForegroundWindow();pressSource="controller";Start(true);
  }
  if(recipeCapture&&(phase=="recording"||phase=="probe"))return down&&!changed;
  return chord;
 }
 static void TestRecipeGesture(){
  if(!RecipeButton(0x20000u,"WinMM:0")||RecipeButton(1,"WinMM:0"))throw new Exception("Normalized WinMM button");
  var g=new RecipeGesture();IntPtr h=new IntPtr(5);int checks=0;
  Func<IntPtr,bool> yes=delegate(IntPtr ignored){checks++;return true;};
  if(g.Poll(true,true,0,h,yes)||g.Poll(false,true,300,h,yes)||checks!=0)throw new Exception("Recipe tap");
  if(g.Poll(true,true,400,h,yes)||g.Poll(true,true,1000,new IntPtr(8),yes)||g.Poll(true,true,1100,h,yes)||checks!=0)throw new Exception("Context change");
  g.Poll(false,true,1300,h,yes);
  if(g.Poll(true,true,1400,h,yes)||g.Poll(true,true,1850,h,yes)||!g.Poll(true,true,2000,h,yes)||g.Poll(true,true,2350,h,yes)||checks!=1)throw new Exception("Recipe hold");
  g.Poll(false,true,2500,h,yes);
  if(g.Poll(true,true,2600,h,yes)||g.Poll(true,true,3200,h,delegate(IntPtr w){return false;})||g.Poll(true,true,4200,h,yes)||checks!=1)throw new Exception("Missing recipe cue");
  if(!RecipeButton(NormalizeXInput(0x4000),"XInput:0")||RecipeButton(NormalizeXInput(0x1000),"XInput:0")||!RecipeButton(0x20000,"SDL:1"))throw new Exception("West button");
  string label="Recipe filter (Square)";
  if(!RecipeOnly(false,false,"/search 45",label)||RecipeOnly(true,false,"/search 45",label)||RecipeOnly(false,true,"/search 45",label)
   ||RecipeOnly(false,false,"/s",label)||RecipeOnly(false,false,"/search 45","Recipe filter")||RecipeOnly(false,false,"/search 45","Market search"))throw new Exception("Recipe destination");
  foreach(double scale in new[]{.5,.65,.75,1,1.25,1.44,1.5,1.875,2,2.5,3}){
   using(var row=new Bitmap(193,1)){
    for(int i=0;i<7;i++){
     int x=96+(int)Math.Round((i-3)*10*scale),radius=(int)Math.Floor(3.8*scale);
     for(int j=Math.Max(0,x-radius);j<=Math.Min(192,x+radius);j++)
      row.SetPixel(j,0,recipePattern[i]==1?Color.FromArgb(239,178,42):Color.FromArgb(24,198,235));
    }
    if(!RecipeBars(row))throw new Exception("Scaled recipe cue "+scale);
    for(int x=0;x<96;x++)row.SetPixel(x,0,Color.Black);
    if(RecipeBars(row))throw new Exception("Partial recipe cue");
   }
  }
  using(var line=new Bitmap(61,1)){
   foreach(int i in new[]{0,3,4,6})line.SetPixel(i*10,0,Color.FromArgb(255,181,20));
   foreach(int i in new[]{1,2,5})line.SetPixel(i*10,0,Color.FromArgb(10,217,240));
   if(!RecipeBars(line))throw new Exception("Recipe indicator");
   line.SetPixel(40,0,Color.Black);if(RecipeBars(line))throw new Exception("Occluded recipe indicator");
  }
 }
}
