using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

partial class VoicePTT {
 // One premultiplied-alpha frame replaces the whole surface atomically. No
 // colour-key background, child-window paints or changing glyph window region.
 class Badge:Form {
  public readonly Label label=new Label(); // Text/font storage; never a native child.
  Bitmap textFrame,frame;
  bool textDirty=true,dirty=true,micActive,micReady,meterEnabled,waitingForStyle;
  int rawLevel;
  double shownLevel;
  readonly SpellMeter spell=new SpellMeter();
  long sampleAt,lastStep,nextFrame;
  public int FrameCount,TextBuildCount;
  public double MeterLevel{get{return shownLevel;}}
  public bool MicrophoneActive{get{return micActive;}}
  [StructLayout(LayoutKind.Sequential)]struct SurfacePoint{public int x,y;public SurfacePoint(int x,int y){this.x=x;this.y=y;}}
  [StructLayout(LayoutKind.Sequential)]struct SurfaceSize{public int width,height;}
  [StructLayout(LayoutKind.Sequential,Pack=1)]struct SurfaceBlend{public byte operation,flags,alpha,format;}
  [DllImport("user32.dll",SetLastError=true)]static extern bool UpdateLayeredWindow(IntPtr window,IntPtr screen,ref SurfacePoint position,ref SurfaceSize size,IntPtr source,ref SurfacePoint origin,uint key,ref SurfaceBlend blend,uint flags);
  [DllImport("gdi32.dll",SetLastError=true)]static extern IntPtr CreateCompatibleDC(IntPtr dc);
  [DllImport("gdi32.dll")]static extern bool DeleteDC(IntPtr dc);
  [DllImport("gdi32.dll")]static extern IntPtr SelectObject(IntPtr dc,IntPtr obj);
  [DllImport("gdi32.dll")]static extern bool DeleteObject(IntPtr obj);
  protected override bool ShowWithoutActivation{get{return true;}}
  protected override CreateParams CreateParams{get{var p=base.CreateParams;p.ExStyle|=0x080800A0;return p;}}
  protected override void OnPaintBackground(PaintEventArgs e){} // Surface is presented as one frame.
  protected override void OnPaint(PaintEventArgs e){}
  public Badge(){
   FormBorderStyle=FormBorderStyle.None;ShowInTaskbar=false;TopMost=true;
   Size=new Size(900,160);StartPosition=FormStartPosition.Manual;
   label.ForeColor=Color.White;label.Font=new Font("Segoe UI",16);
   label.TextChanged+=(s,e)=>{textDirty=true;dirty=true;};
   label.FontChanged+=(s,e)=>{textDirty=true;dirty=true;};
   label.ForeColorChanged+=(s,e)=>{textDirty=true;dirty=true;};
   SizeChanged+=(s,e)=>{textDirty=true;dirty=true;};
   VisibleChanged+=(s,e)=>{dirty=true;nextFrame=0;lastStep=0;};
  }
  public void SetMicrophoneState(bool active,bool ready,int value,long receivedAt,long now){
   SyncStyle();
   bool waiting=phase=="probe"&&!probeResult;
   if(meterEnabled!=appearance.meter||waitingForStyle!=waiting){
    meterEnabled=appearance.meter;waitingForStyle=waiting;dirty=textDirty=true;
   }
   value=Math.Max(0,Math.Min(100,value));
   ready=active&&ready;
   if(ready&&!micReady)readyAt=now;
   if(micActive!=active||micReady!=ready)textDirty=true;
   if(micActive!=active||micReady!=ready||rawLevel!=value)dirty=true;
   if(micActive!=active||micReady!=ready){shownLevel=0;lastStep=now;spell.Reset();}
   micActive=active;micReady=active&&ready;rawLevel=value;sampleAt=receivedAt;
   if(!ready)readyGlow=0;
  }
  static void Configure(Graphics graphics){
   graphics.SmoothingMode=SmoothingMode.AntiAlias;
   graphics.PixelOffsetMode=PixelOffsetMode.HighQuality;
   graphics.CompositingQuality=CompositingQuality.HighQuality;
  }
  void BuildText(){
   if(textFrame==null||textFrame.Width!=Width||textFrame.Height!=Height){
    if(textFrame!=null)textFrame.Dispose();if(frame!=null)frame.Dispose();
    textFrame=new Bitmap(Math.Max(1,Width),Math.Max(1,Height),PixelFormat.Format32bppPArgb);
    frame=new Bitmap(textFrame.Width,textFrame.Height,PixelFormat.Format32bppPArgb);
   }
   using(var graphics=Graphics.FromImage(textFrame)){
    graphics.Clear(Color.Transparent);Configure(graphics);
    if(!String.IsNullOrEmpty(label.Text)&&Width>24&&Height>24&&!NoticeText(graphics)&&Height>56){
     using(var path=new GraphicsPath())using(var format=new StringFormat{Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Near}){
      path.AddString(label.Text,label.Font.FontFamily,(int)label.Font.Style,label.Font.SizeInPoints*graphics.DpiY/72f,new RectangleF(12,48,Width-24,Height-52),format);
      using(var shadow=new Pen(Color.FromArgb(230,0,0,0),3f))using(var ink=new SolidBrush(label.ForeColor)){
       shadow.LineJoin=LineJoin.Round;graphics.DrawPath(shadow,path);graphics.FillPath(ink,path);
      }
     }
    }
   }
   textDirty=false;TextBuildCount++;
  }
  // The audio lifecycle, not a caption string or a redraw timer, owns the notice.
  internal bool CaptureVisible {get{return micActive||transcribing;}}
  internal bool InNotice {get;private set;}
  internal void SetNotice(bool active){
   if(InNotice!=active){InNotice=active;dirty=textDirty=true;}
  }
  bool transcribing;
  internal void UpdateProcessing(bool processing){
   SyncStyle();
   if(transcribing!=processing){transcribing=processing;dirty=textDirty=true;}
  }
  // A fresh PCVQ2 probe can carry the saved in-game style before logout.
  // Never persist this capture's choice or use it to interpret the route.
  static readonly string[] themeIds={null,"Warcraft","Modern","Horde","Alliance","Dark","Contrast",
   "DeathKnight","DemonHunter","Druid","Evoker","Hunter","Mage","Monk","Paladin","Priest","Rogue","Shaman","Warlock","Warrior"};
  string style,motion;
  void SyncStyle(){
   string next=appearance.theme,fx=appearance.effects;
   string token=phase=="recording"||phase=="processing"||phase=="result"||phase=="review"||phase=="delivery"?probeToken:null;
   // Acknowledgements may still be on screen after delivery returns to idle.
   if(phase=="idle"&&InNotice&&style!=null)return;
   int k=token==null?0:token.Length-7;
   if(k>0&&String.CompareOrdinal(token,k,".77.",0,4)==0){
    int id=(token[k+4]-'0')*10+(token[k+5]-'0'),mode=token[k+6]-'0';
    if(id>0&&id<themeIds.Length&&mode>=0&&mode<=2){
     next=themeIds[id];fx=mode==0?"Off":mode==1?"Subtle":"Full";
    }
   }
   if(style!=next||motion!=fx){style=next;motion=fx;spell.Reset();dirty=textDirty=true;}
  }
  // Only the centre mic gets a ready cue. The spell requires measured audio.
  long readyAt;
  float readyGlow;
  static Color Accent(string theme){
   if(ClassDuration(theme)>0)return ClassAccent(theme);
   switch(theme){
    case "Horde":return Color.FromArgb(255,127,55);
    case "Alliance":return Color.FromArgb(106,193,255);
    case "Modern":return Color.FromArgb(76,242,219);
    case "Dark":return Color.LightSkyBlue;
    case "Contrast":return Color.Yellow;
    default:return Color.FromArgb(255,205,94);
   }
  }
  void UpdateGlow(long now){
   long age=Math.Max(0,now-readyAt);
   int duration=motion=="Full"?860:380;
   float next=micReady&&motion!="Off"&&age<duration?
    (float)(Math.Sin(Math.PI*age/duration)*(duration==860?1:.36)):0;
   if(next!=readyGlow){readyGlow=next;dirty=true;}
  }
  static Color Blend(Color a,Color b,float v){
   return Color.FromArgb((int)(a.R+(b.R-a.R)*v),(int)(a.G+(b.G-a.G)*v),(int)(a.B+(b.B-a.B)*v));
  }
  static Color Shade(string name){
   if(ClassDuration(name)>0)return ClassShade(name);
   switch(name){
    case "Horde":return Color.FromArgb(41,10,7);
    case "Alliance":return Color.FromArgb(8,23,55);
    case "Dark":case "Modern":return Color.FromArgb(7,20,31);
    case "Contrast":return Color.Black;
    default:return Color.FromArgb(24,18,23);
   }
  }
  internal static GraphicsPath Lozenge(RectangleF bounds,float radius){
   var p=new GraphicsPath();float d=2*radius;
   p.AddArc(bounds.Left,bounds.Top,d,d,180,90);p.AddArc(bounds.Right-d,bounds.Top,d,d,270,90);
   p.AddArc(bounds.Right-d,bounds.Bottom-d,d,d,0,90);p.AddArc(bounds.Left,bounds.Bottom-d,d,d,90,90);
   p.CloseFigure();return p;
  }
  internal static void Glow(Graphics g,float x,float y,float w,float h,Color color,int alpha){
   using(var p=new GraphicsPath()){
    p.AddEllipse(x-w/2,y-h/2,w,h);
    using(var gradient=new PathGradientBrush(p)){
     gradient.CenterColor=Color.FromArgb(alpha,color);
     gradient.SurroundColors=new[]{Color.FromArgb(0,color)};
     g.FillPath(gradient,p);
    }
   }
  }
  // The mic, effect and labels share one fixed-size notification. Only the
  // left side changes with amplitude. Captions never resize or move the card.
  float spellX,spellY,spellScale;
  int measuredWidth,measuredHeight,measuredRows;
  string measuredText;
  internal int StatusRows(int width,int height){
   if(measuredWidth==width&&measuredHeight==height&&measuredText==label.Text)return measuredRows;
   float unit=Math.Min(height/72f,width/432f);
   using(var pixel=new Bitmap(1,1))
   using(var g=Graphics.FromImage(pixel))
   using(var font=new Font("Segoe UI",14*unit,FontStyle.Regular,GraphicsUnit.Pixel)){
    float h=g.MeasureString(label.Text,font,Math.Max(1,width-(int)(36*unit))).Height;
    measuredRows=(int)Math.Ceiling(h/(20*unit));
    measuredWidth=width;measuredHeight=height;measuredText=label.Text;
    return measuredRows;
   }
  }
  static string CaptionTail(Graphics g,string value,Font font,StringFormat format,float width){
   if(g.MeasureString(value,font,10000,format).Width<=width)return value;
   int start=0,end=value.Length;
   while(start<end){
    int mid=(start+end)/2;
    int cut=mid>0&&Char.IsSurrogatePair(value,mid-1)?mid-1:mid;
    if(g.MeasureString("…"+value.Substring(cut),font,10000,format).Width>width)start=mid+1;
    else end=mid;
   }
   if(start>0&&Char.IsSurrogatePair(value,start-1))start--;
   return "…"+value.Substring(start);
  }
  bool NoticeText(Graphics g){
   spellScale=0;
   if(!InNotice&&!CaptureVisible)return false;
   if(Width<100||Height<32)return true;
   float unit=Math.Min(Height/72f,Width/318f);
   if(!CaptureVisible)unit=Math.Min(unit,Width/432f);
   float inset=2*unit;
   var box=new RectangleF(inset,inset,Width-2*inset,Height-2*inset);
   Color accent=Accent(style),baseColor=Shade(style);
   Color ink=ClassDuration(style)>0?ClassInk(style):Blend(accent,Color.White,.65f);
   Color silk=ClassDuration(style)>0?ClassSilk(style):Blend(baseColor,accent,.22f);
   if(style=="Contrast"){baseColor=silk=Color.Black;ink=Color.White;}
   float radius=Math.Min(style=="Modern"?12*unit:23*unit,box.Height*.42f);
   using(var shape=Lozenge(box,radius))
   using(var enamel=new LinearGradientBrush(box,Color.FromArgb(249,Blend(baseColor,silk,.58f)),Color.FromArgb(242,baseColor),90f))
   using(var border=new Pen(Color.FromArgb(style=="Contrast"?255:192,accent),Math.Max(1,1.25f*unit)))
   using(var type=new SolidBrush(ink))
   using(var copy=new SolidBrush(Color.FromArgb(250,249,251)))
   using(var detail=new Font("Segoe UI",14*unit,FontStyle.Regular,GraphicsUnit.Pixel))
   using(var format=new StringFormat{Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center}){
    g.FillPath(enamel,shape);g.DrawPath(border,shape);
    g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
    if(!CaptureVisible){
     g.DrawString(label.Text,detail,copy,new RectangleF(17*unit,3*unit,Width-34*unit,Height-6*unit),format);
     return true;
    }
    float divider=meterEnabled?Width*.4167f:0;
    if(meterEnabled){
     spellX=divider*.5f+3*unit;spellY=Height*.5f;
     spellScale=Math.Min((divider-16*unit)/496f,(Height-12*unit)/116f);
     using(var pen=new Pen(Color.FromArgb(98,accent),Math.Max(1,unit)))
      g.DrawLine(pen,divider,13*unit,divider,Height-13*unit);
    }
    DrawCaption(g,unit,divider,format,detail,type,copy,accent);
   }
   return true;
  }
  void DrawCaption(Graphics g,float unit,float divider,StringFormat format,Font detail,Brush type,Brush copy,Color accent){
   string[] lines=label.Text.Split(new[]{'\n'},3);
   string title=lines[0],hint=lines.Length>1?lines[1]:"",caption=lines.Length>2?lines[2]:"";
   bool listening=micReady&&title.StartsWith("READY - SPEAK NOW",StringComparison.Ordinal);
   string target="";
   if(listening){
    int split=title.IndexOf(" | ",StringComparison.Ordinal);
    if(split>=0)target=hint.StartsWith("To: ",StringComparison.Ordinal)?hint.Substring(4):hint;
    hint=split<0?"Test only  ·  Nothing will be sent":title.Substring(split+3);
    title=split<0?"Listening":"Listening"+(target.Length>0?"   ·   "+target:"");
    if(caption=="Your microphone is recording."||caption=="Listening..."||
       caption=="Your microphone is recording. Nothing will be sent."||caption=="Listening. Nothing will be sent.")caption="";
   }else if(micActive&&!micReady&&title=="Getting microphone ready..."){
    hint=caption;caption="";
   }else if(transcribing){
    caption=hint;title="Transcribing";hint="On this device  ·  Esc to cancel";
   }
   if(micActive&&!micReady){
    title="Starting microphone";
    if(hint=="Keep holding PTT. Wait for the green cue.")hint="Keep holding until green";
    if(hint=="You can release the buttons. Wait for the green cue.")hint="Release buttons, wait for green";
   }
   bool extra=!String.IsNullOrEmpty(caption);
   float left=divider+(meterEnabled?11:19)*unit,space=Width-left-14*unit;
   float cy=Height*.5f-(extra?18:10)*unit;
   float gap=(extra?18:21)*unit;
   format.FormatFlags|=StringFormatFlags.NoWrap;
   format.Alignment=StringAlignment.Near;
   format.Trimming=StringTrimming.EllipsisCharacter;
   using(var head=new Font("Segoe UI",16*unit,FontStyle.Bold,GraphicsUnit.Pixel)){
    float room=space-16*unit;
    if(target.Length>0&&g.MeasureString(title,head,10000,format).Width>room){
     string name=target.StartsWith("Whisper to ",StringComparison.Ordinal)?target.Substring(11):target;
     title="Listening · "+name;
     if(g.MeasureString(title,head,10000,format).Width>room)title="To: "+name;
    }
    Color status=micReady?Color.FromArgb(96,255,170):micActive?Color.FromArgb(255,198,95):accent;
    float lampX=left+5*unit;
    Glow(g,lampX,cy,20*unit,20*unit,status,130);
    using(var lamp=new SolidBrush(status))g.FillEllipse(lamp,lampX-4*unit,cy-4*unit,8*unit,8*unit);
    g.DrawString(title,head,type,new RectangleF(left+16*unit,cy-12*unit,room,24*unit),format);
    // A long shortcut must not elide whether releasing sends or reviews.
    if(g.MeasureString(hint,detail,10000,format).Width>space*1.22f){
     int action=hint.LastIndexOf(" to ",StringComparison.Ordinal);
     if(action>0&&(hint.StartsWith("Click ")||hint.StartsWith("Release ")))
      hint=(hint.StartsWith("Click ")?"Click again":"Release")+hint.Substring(action);
    }
    float hintWidth=g.MeasureString(hint,detail,10000,format).Width;
    float hintSize=14*unit*Math.Min(1,space/Math.Max(1,hintWidth));
    using(var instruction=new Font("Segoe UI",Math.Max(11*unit,hintSize),FontStyle.Regular,GraphicsUnit.Pixel)){
     g.DrawString(hint,instruction,copy,new RectangleF(left,cy+gap-11*unit,space,22*unit),format);
    }
    if(extra)g.DrawString(CaptionTail(g,caption,detail,format,space),detail,type,
     new RectangleF(left,cy+2*gap-11*unit,space,22*unit),format);
   }
  }
  void DrawMicrophone(Graphics g){
   if(!CaptureVisible||!meterEnabled||spellScale<=0)return;
   Color accent=Accent(style),ink=ClassDuration(style)>0?ClassInk(style):Blend(accent,Color.White,.72f);
   // Before the fresh game probe returns, do not show a previous theme's
   // faction flags. The same mic remains in place through transcription.
   if(!waitingForStyle)spell.Prepare(style);
   spell.Draw(g,spellX,spellY,spellScale,accent,ink,motion,frameTime,readyGlow,waitingForStyle);
  }
  long frameTime;
  internal Bitmap ComposeFrame(){
   SyncStyle();
   if(textDirty||textFrame==null)BuildText();
   using(var graphics=Graphics.FromImage(frame)){
    graphics.CompositingMode=CompositingMode.SourceCopy;graphics.DrawImageUnscaled(textFrame,0,0);
    graphics.CompositingMode=CompositingMode.SourceOver;Configure(graphics);DrawMicrophone(graphics);
   }
   return frame;
  }
  void Present(Bitmap image){
   IntPtr memory=CreateCompatibleDC(IntPtr.Zero),bitmap=IntPtr.Zero,old=IntPtr.Zero;
   if(memory==IntPtr.Zero)throw new System.ComponentModel.Win32Exception();
   try{
    bitmap=image.GetHbitmap(Color.FromArgb(0));old=SelectObject(memory,bitmap);
    var position=new SurfacePoint(Left,Top);var origin=new SurfacePoint(0,0);
    var size=new SurfaceSize{width=image.Width,height=image.Height};
    var blend=new SurfaceBlend{operation=0,flags=0,alpha=255,format=1};
    if(!UpdateLayeredWindow(Handle,IntPtr.Zero,ref position,ref size,memory,ref origin,0,ref blend,2))throw new System.ComponentModel.Win32Exception();
    FrameCount++;
   }finally{if(old!=IntPtr.Zero)SelectObject(memory,old);if(bitmap!=IntPtr.Zero)DeleteObject(bitmap);DeleteDC(memory);}
  }
  internal void StepLevel(long now){
   double target=micActive&&micReady&&sampleAt>0&&now-sampleAt<=600?rawLevel:0;
   double elapsed=lastStep==0?33:Math.Max(0,Math.Min(100,now-lastStep));lastStep=now;
   if(meterEnabled&&micReady&&spell.Advance(now,elapsed,rawLevel,sampleAt,motion))dirty=true;
   double previous=shownLevel;
   shownLevel+= (target-shownLevel)*(1-Math.Exp(-elapsed/(target>shownLevel?70:180)));
   if(Math.Abs(target-shownLevel)<.1)shownLevel=target;
   if(Math.Abs(shownLevel-previous)>.01)dirty=true;
  }
  public void RenderOverlay(long now,bool force){
   if(IsDisposed||(!Visible&&!force))return;
   StepLevel(now);
   if(!force&&now<nextFrame)return;
   frameTime=now;
   UpdateGlow(now);
   if(!force&&!dirty)return;
   Present(ComposeFrame());dirty=false;nextFrame=now+33;
  }
  protected override void Dispose(bool disposing){
   if(disposing){spell.Dispose();if(textFrame!=null)textFrame.Dispose();if(frame!=null)frame.Dispose();label.Font.Dispose();label.Dispose();}
   base.Dispose(disposing);
  }
 }
}
