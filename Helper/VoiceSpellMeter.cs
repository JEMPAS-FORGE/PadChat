using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

partial class VoicePTT {
 // The same audio envelope, onset detector and silence timeout drive every skin.
 // No timer can start a spell. A recording must supply a current level first.
 sealed class SpellMeter : IDisposable {
  // The pole does not move. Constrain the sewn edge, lag the loose end and
  // shade the cloth using the local slope of each travelling fold.
  sealed class WindFlag : IDisposable {
   const int W=248,H=116;
   readonly int[] fabric=new int[W*H], pixels=new int[W*H];
   internal readonly Bitmap frame=new Bitmap(W,H,PixelFormat.Format32bppPArgb);
   readonly double[] edge=new double[W],loose=new double[W];
   double flow,phase;
   readonly bool red;
   internal WindFlag(Bitmap atlas,bool horde){
    red=horde;
    var bits=atlas.LockBits(new Rectangle(0,0,W,H),ImageLockMode.ReadOnly,PixelFormat.Format32bppPArgb);
    try{for(int j=0;j<H;j++)System.Runtime.InteropServices.Marshal.Copy(IntPtr.Add(bits.Scan0,j*bits.Stride),fabric,j*W,W);}
    finally{atlas.UnlockBits(bits);}
   }
   public void Dispose(){frame.Dispose();}
   internal void Clear(){phase=flow=0;}
   internal bool Settling {get{return flow>.004;}}
   internal void Step(double strength,double dt,bool full){
    flow+=(strength-flow)*(1-Math.Exp(-dt/(strength>flow?88:102)));
    if(full)phase=(phase+.00628318530718*dt*(.21+1.62*flow))%(Math.PI*2);
   }
   static int Mix(int a,int b,int t){
    unchecked{
     const uint mask=0x00ff00ff;
     uint x=(uint)a,y=(uint)b,k=(uint)t;
     uint l=((x&mask)*(256-k)+(y&mask)*k)>>8;
     uint r=(((x>>8)&mask)*(256-k)+((y>>8)&mask)*k);
     return (int)((l&mask)|(r&0xff00ff00));
    }
   }
   int Texel(double x,double y) {
    int a=(int)x,b=(int)y,ix=b*W+a;
    int s=(int)((x-a)*256),t=(int)((y-b)*256);
    return Mix(Mix(fabric[ix],fabric[ix+1],s),Mix(fabric[ix+W],fabric[ix+W+1],s),t);
   }
   static int Light(int v,double shade,double warm,double cold){
    int alpha=(int)((uint)v>>24);
    if(alpha==0)return 0;
    int r=Math.Min(alpha,(int)(((v>>16)&255)*shade+alpha*(warm+.13*cold)));
    int g=Math.Min(alpha,(int)(((v>>8)&255)*shade+alpha*(.48*warm+.72*cold)));
    int b=Math.Min(alpha,(int)((v&255)*shade+alpha*(.08*warm+cold)));
    return alpha<<24 | r<<16 | g<<8 | b;
   }
   const double TwoPi=6.283185307179586;
   static double Frac(double x){return x-Math.Floor(x);}
   static double Sqr(double x){return x*x;}
   internal void Render(bool full,double amplitude){
    Array.Clear(pixels,0,pixels.Length);
    double wind=flow*(full?1:.55),q=phase,beat=Frac(q/TwoPi);
    double span=40+139*Math.Pow(wind,.63);
    double gather=Math.Pow(1-wind,3.05);
    double half=Math.Min(25,span*.285);
    double flutter=Math.Min(1,wind*3);
    double centre=(.445+.115*gather)*span;
    int length=(int)span;
    for(int i=0;i<=length;i++){
     double u=i/span,f=Math.Sin(9.9*u-q),d=Math.Sin(16.4*u-2*q+.7);
     double fold=(1-gather)*Math.Cos(9.9*u-q-.44)+gather*Math.Cos(u*17-1.2);
     // The centre keeps its aspect ratio. Gather loose fabric to either side.
     double x=i-centre;
     double tx=83+(x< -half?-25+(x+half)*58/(centre-half):x>half?25+(x-half)*83/(span-centre-half):25*x/half);
     tx+=Math.Sin(Math.PI*u)*(2.5*wind)*f;
     // In calm air the edge furthest from the pole hangs downward in folds.
     // A gust first lifts those folds, then propagates down the length.
     double topDrop=15*u+12*u*u+31*Math.Pow(u,11);
     double hemDrop=(19*Math.Sqrt(u)+4*Math.Sin(16*u)*Math.Sin(Math.PI*u));
     double sag=.5*gather*(topDrop+hemDrop);
     double wave=(13.6*wind)*Math.Pow(u,.84)*(.86*f+.26*d);
     double mid=53+sag+wave+gather*1.1*Math.Sin(24*u)*u;
     double tall=1-.03*u-.043*fold*u+gather*(hemDrop-topDrop)/66;
     edge[i]=mid-33*tall;loose[i]=mid+33*tall;
     double light=.92+(.2+.21*gather)*fold+flutter*(.075*d+.09*Math.Sin(24*u-q));
     double shine=full&&amplitude>.015?Math.Exp(-Sqr((u-beat)/.11))*(.18+.52*amplitude)*Math.Sin(beat*Math.PI):0;
     for(int j=Math.Max(0,(int)edge[i]-3);j<=Math.Min(H-1,(int)loose[i]+4);j++){
      double h=(j-mid)/tall;
      double k=Math.Max(0,Math.Min(1,(h-9)/25));
      double bottom=k*k*(3-2*k);
      double sx=tx+h*(.032+.051*fold)*u;
      // The trailing hem turns to the floor. Its ragged cuts point down.
      sx+=gather*bottom*(192-tx)*Math.Min(1,u*6.0);
      sx-=gather*18*Math.Pow(u,6)*(1-bottom);
      if(sx<0 || sx>191)continue;
      double sy=58+h-gather*6*bottom*Math.Min(1,5*u);
      int v=Texel(sx,sy);
      if(v==0)continue;
      double edgeLight=Math.Min(1,Sqr(h/31));
      double sun=shine*(.21+edgeLight*.79);
      double sheen=Math.Max(0,fold-.38)*.13+shine*.07;
      pixels[j*W+i+42]=Light(v,light+.08*fold*h/33,sheen+(red?sun:.15*sun),red?0:sun);
     }
    }
    if(full && amplitude>.02){
     // Molten embers lift above a frayed edge. Blue motes skim a gold hem.
     for(int n=0;n<14;n++){
      double a=Frac(phase/TwoPi*(n%2+1)+n*.754877);
      double h=Math.Sin(a*Math.PI),p=Frac(n*.41933+1.71);
      double f=.08+.9*a;
      int at=(int)(f*length);
      double x=42+f*span;
      double y=(n%3==0?loose[at]:edge[at])+(n%3==0?1:-1)*(2+p*7*h);
      double intensity=h*(.23+amplitude*.76);
      if(red){x+=3*a;y-=5*a*a;}
      if(n%4==0){x=42+length*(.78+.20*p)+a*17;y=54+p*39-14-a*34;}
      if(y>4 && y<H-4)Spark(x,y,(intensity+.06)*(n%4==1?1:.7),n%4==1);
     }
     int at2=Math.Min(length,(int)(length*beat));
     double gl=Math.Sin(Math.PI*beat)*(.33+amplitude*.65);
     Spark(42+at2,edge[at2],gl,true);
     Spark(42+at2,loose[at2],gl*.83,true);
     Enchant(length,amplitude,beat);if(red)Cinders(length,beat,amplitude);
    }
    var b=frame.LockBits(new Rectangle(0,0,W,H),ImageLockMode.WriteOnly,PixelFormat.Format32bppPArgb);
    try{System.Runtime.InteropServices.Marshal.Copy(pixels,0,b.Scan0,W*H);}
    finally{frame.UnlockBits(b);}
   }
   void Cinders(int length,double q,double p){
    for(int i=0;i<24;i++){
     double seed=Frac(.61803399*i+.157);
     double t=Frac(q*(1+i%2)+Math.Sin(i*73.33)*4.91);
     double dx=length*(.61+.34*seed);
     double dy=24*Math.Sin(i*8.3417)+3*Math.Cos(i*2.6);
     int f=(int)dx;
     double y0=.5*(edge[f]+loose[f])+dy;
     double x0=42+dx+(20+12*seed)*t;
     double y=y0-34*t*t+5*t*Math.Sin(15*t+i);
     if(y<6||y>109||x0>240)continue;
     double gain=(.065+1.01*p)*Math.Sin(t*Math.PI)*(.82+.27*Math.Cos(t*7+i*15));
     for(int k=0;k<5;k++)Spark(x0-k*(.8+seed),y+k*(.33+t),gain*(1-k*.21)*.6,false);
     Spark(x0,y,gain*.82,i%7==0);
    }
   }
   void Enchant(int length,double power,double phase01){
    // A wave races along the hem and then sheds embers or motes at the tip.
    double current=Frac(phase01*2);
    for(int lane=0;lane<2;lane++){
     double u=Frac(current+.435*lane);
     double intensity=(.25+.75*power)*Math.Sin(u*Math.PI);
     double peak=0,px=0,py=0;
     for(int j=0;j<=72;j++){
      double part=j/72.0;
      double advance=u*1.39-.42*(1-part);
      if(advance<.03 || advance>1.16)continue;
      double xx=43+length*advance;
      int pos=Math.Min(length,(int)(length*advance));
      double ribbon=4*Math.Sin(advance*11-phase*2)+9*Math.Sin(Math.PI*part);
      double yy=(lane==0?edge[pos]+3-ribbon:loose[pos]-4+ribbon);
      if(xx>239 || yy<4 || yy>111)continue;
      double strength=Math.Pow(part,1.8)*intensity;
      if(strength>peak){peak=strength;px=xx;py=yy;}
      if(j%6==0)Spark(xx,yy,strength*.44,false);
      int ix=(int)xx,iy=(int)yy;
      for(int b=-1;b<=1;b++){
       int k=ix+(iy+b)*W;
       int alpha=(int)(210*strength*Math.Max(0,1-Math.Abs(iy+b-yy)*.8));
       if(alpha>0){
        int v=pixels[k];
        int rr=Math.Max((v>>16)&255,red?alpha:alpha*2/3);
        int gg=Math.Max((v>>8)&255,red?alpha*2/3:alpha);
        int bb=Math.Max(v&255,red?alpha/4:alpha);
        pixels[k]=(Math.Max((int)((uint)v>>24),alpha)<<24)|(rr<<16)|(gg<<8)|bb;
       }
      }
     }
     if(peak>.05)Spark(px,py,peak*1.4,true);
    }
    // Sparks drift up on the Horde pennant, blue-gold flares scatter on Alliance.
    for(int k=0;k<11;k++){
     double v=Frac(phase01*(1+k%3)+k*.3255);
     double xx=42+length*(.83+.1*Math.Cos(k*3.8))+v*33;
     double yy=46+26*Math.Sin(k*2.3)+10*Math.Cos(5*v+k);
     yy+=red?4-34*v:Math.Sin(k*4.2)*v*15;
     if(yy<8 || yy>108 || xx>240)continue;
     double intensity=Math.Sin(v*Math.PI)*power;
     if(red){
      for(int h=0;h<4;h++)Spark(xx-h,yy+h,.58*intensity*(1-h*.22),false);
     }else Spark(xx,yy,intensity,k%3==2);
    }
   }
   void Spark(double x,double y,double power,bool large){
    if(power<.08)return;
    int radius=large?9:5;
    for(int py=Math.Max(0,(int)y-radius);py<=Math.Min(H-1,(int)y+radius);py++)
    for(int px=Math.Max(0,(int)x-radius);px<=Math.Min(W-1,(int)x+radius);px++){
     double a=px-x,b=py-y;
     double d=red?Sqr(a+.64*b)+Sqr(.71*b):a*a+b*b;
     double light=1.4/(1+d)+.33*Math.Max(0,1-d/(radius*radius));
     if(large && !red)light+=Math.Max(0,1-Math.Min(Math.Abs(a),Math.Abs(b)))*Math.Max(0,1-d/72)*.86;
     int alpha=Math.Min(255,(int)(255*light*power));
     if(alpha<2)continue;
     int k=py*W+px,old=pixels[k];
     int blend=255-alpha, op=alpha+((int)((uint)old>>24)*blend)/255;
     int r=(red||d<4||large?alpha:alpha/5)+(((old>>16)&255)*blend)/255;
     int g=(int)(alpha*(red?(d<3?.94:.48):.91))+(((old>>8)&255)*blend)/255;
     int blue=(red?(d<3?alpha*3/5:alpha/15):alpha)+((old&255)*blend)/255;
     pixels[k]=op<<24|r<<16|g<<8|blue;
    }
   }
  }
  WindFlag flag;
  readonly long[] fired={-1000,-1000};
  readonly double[] shotPower={0,0};
  int shot;
  void Launch(long now,double level){
   shot=(shot+1)%2;
   fired[shot]=now;
   shotPower[shot]=level;
  }
  void RenderSpecial(Graphics g,float level,long now,bool full){
   if(flag!=null)flag.Render(full,level);
   var previous=g.Save();
   g.InterpolationMode=InterpolationMode.HighQualityBilinear;
   for(int side=-1;side<=1;side+=2){
    var half=g.Save();
    g.ScaleTransform(side,1);
    if(flag!=null){
     {
      var rect=new Rectangle(0,-58,248,116);
      g.DrawImage(flag.frame,rect,new Rectangle(0,0,248,116),GraphicsUnit.Pixel);
      g.DrawImage(sheet,rect,new Rectangle(248,0,248,116),GraphicsUnit.Pixel);
     }
    }else{
     int index=full?Math.Min(31,(int)Math.Max(0,(now-strikeAt)/20)):10;
     float sz=(.62f+.38f*(float)Math.Sqrt(level))*Math.Min(1,level*10);
     var blade=g.Save();
     g.ScaleTransform(sz,sz);
     g.DrawImage(sheet,new Rectangle(0,-58,248,116),new Rectangle(index%8*248,index/8*116,248,116),GraphicsUnit.Pixel);
     g.Restore(blade);
     if(full)for(int j=0;j<2;j++){
      double dt=now-fired[j]-58;
      if(dt<0 || dt>430)continue;
      double t=dt/430,amp=.58+.42*Math.Sqrt(shotPower[j]);
      // Distance is locked at the instant of release so a falling level
      // cannot pull a launched arc back toward the weapon.
      float x=(float)(91*(.62+.38*Math.Sqrt(shotPower[j]))+131*amp*(1-Math.Pow(1-t,1.42)));
      float size=(float)(amp*(.73+.35*Math.Sin(Math.PI*t)));
      float opacity=(float)Math.Min(1,Math.Min((t+.06)*9,(1-t)*4.8));
      var state=g.Save();g.TranslateTransform(x,0);g.ScaleTransform(size,size);
      using(var att=new ImageAttributes()){
       var matrix=new ColorMatrix();matrix.Matrix33=opacity;att.SetColorMatrix(matrix);
       g.DrawImage(sheet,new Rectangle(-131,-58,248,116),0,464,248,116,GraphicsUnit.Pixel,att);
      }
      g.Restore(state);
     }
    }
    g.Restore(half);
   }
   g.Restore(previous);
  }


  Bitmap sheet;
  string theme;
  int count, period;
  double strength, growth, peak;
  long strikeAt=-1000, lastPulse=-1000, activeTime, holdUntil;
  readonly long[] pulses={-1000,-1000,-1000};
  int slot;
  internal double Strength { get {return strength;} }
  internal double Growth { get {return growth;} }
  internal void Reset(){
   if(flag!=null)flag.Clear();
   fired[0]=fired[1]=-1000;
   strength=growth=peak=0;activeTime=holdUntil=0;lastPulse=strikeAt=-1000;
   for(int i=0;i<pulses.Length;i++)pulses[i]=-1000;
  }
  internal bool Advance(long now,double elapsed,int raw,long sampled,string mode){
   bool fresh=sampled>0 && now>=sampled && now-sampled<=240;
   // The worker reports -65..-10 dBFS as 0..100. Leave room for device noise.
   double input=fresh?Math.Max(0,Math.Min(1,(raw-6)/73.0)):0;
   bool wasActive=strength>0 || growth>0;
   if(input==0&&!wasActive && (flag==null || !flag.Settling))return false;
   double dt=Math.Min(100,Math.Max(0,elapsed));
   double last=strength;
   strength+=(input-strength)*(1-Math.Exp(-dt/(input>strength?42:104)));
   if(Math.Abs(strength-input)<.005)strength=input;
   if(input>0){
    // A second accent lights a new ripple. A held vowel alone doesn't retrigger.
    if(mode=="Full" && now-lastPulse>=92 && (peak<.012 || input-peak>.075)){
     if(theme=="DemonHunter" && now-strikeAt>=225){strikeAt=now;Launch(now,input);}
     pulses[slot]=now;slot=(slot+1)%pulses.Length;lastPulse=now;
    }
    if(theme=="DemonHunter" && now-fired[shot]<95)shotPower[shot]=Math.Max(input,shotPower[shot]);
    if(input>peak+.015)holdUntil=now+120;
    activeTime+=(long)(dt*(theme=="Warrior" ? .60+.64*strength : 1));
   }
   if(flag!=null)flag.Step(strength,dt,mode=="Full");
   peak=input;
   if(input==0&&strength<.024)strength=0;
   // Short pauses preserve the coil. Silence unwinds the same path in reverse.
   double goal=input==0?0:Math.Min(1,.06+1.18*Math.Max(input,strength));
   if(goal>growth)growth=Math.Min(goal,growth+dt*(.0012+.0011*input));
   else if(input==0||now>=holdUntil)growth=Math.Max(goal,growth-dt*(input==0?.0036:.00165));
   if(strength==0&&growth==0){if(flag!=null&&flag.Settling)return true;Reset();return wasActive||flag!=null;}
   return mode!="Off" || Math.Abs(strength-last)>.0001;
  }
  internal void Prepare(string next){
   if(theme==next)return;
   Dispose();theme=next;
   string data=SpellSheet(next,out count,out period);
   if(data==null)return;
   using(var stream=new MemoryStream(Convert.FromBase64String(data)))
   using(var image=Image.FromStream(stream)){
    if(image.Width!=8*248 || image.Height!=(count+7)/8*116)throw new InvalidDataException("Invalid voice spell dimensions");
    sheet=new Bitmap(image.Width,image.Height,PixelFormat.Format32bppPArgb);
    // DrawImageUnscaled uses the PNG's physical DPI on high-DPI desktops.
    // The cell grid is in pixels, regardless of the monitor scale.
    using(var g=Graphics.FromImage(sheet)){
     g.CompositingMode=CompositingMode.SourceCopy;
     var bounds=new Rectangle(0,0,image.Width,image.Height);
     g.DrawImage(image,bounds,bounds,GraphicsUnit.Pixel);
    }
    if(theme=="Horde" || theme=="Alliance")flag=new WindFlag(sheet,theme=="Horde");
   }
  }
  public void Dispose(){if(flag!=null)flag.Dispose();flag=null;if(sheet!=null)sheet.Dispose();sheet=null;theme=null;}
  internal void Draw(Graphics g,float cx,float cy,float scale,Color accent,Color ink,string mode,long now,float readyGlow,bool waitingForStyle){
   var save=g.Save();
   g.TranslateTransform(cx,cy);
   g.ScaleTransform(scale,scale);
   // Keep the cached atlas across presses, but never show its artwork
   // until the new game probe identifies the current theme.
   string current=waitingForStyle?null:theme;
   switch(current){
    case "DeathKnight":accent=Color.FromArgb(255,82,112);ink=Color.FromArgb(255,224,223);break;
    case "Hunter":accent=Color.FromArgb(102,255,192);break;
    case "Horde":accent=Color.FromArgb(255,69,31);break;
    case "DemonHunter":accent=Color.FromArgb(115,255,88);break;
    case "Evoker":accent=Color.FromArgb(255,150,66);break;
   }
   bool roots=current=="Druid",full=mode=="Full";
   bool effects=current!=null&&sheet!=null&&mode!="Off";
   float level=waitingForStyle?0:(float)strength;
   if(effects&&(flag!=null || (level>0&&current=="DemonHunter"))){
    RenderSpecial(g,level,now,full);
   }else if(effects&&(roots?growth>0:level>0)){
    int index=roots?(int)Math.Round((count-1)*growth):full?(int)((activeTime%period)*count/period):0;
    // Scale the whole silhouette equally in both axes. No stretched wolves or hammers.
    float reach=roots?(float)(.71+.29*Math.Sqrt(strength)):(float)(.25+.75*Math.Sqrt(level));
    float extent=roots?(float)Math.Min(1,growth*7):Math.Min(1,level*10);
    float sideScale=reach*(full?1:.77f)*extent;
    if(sideScale>.025f && index>=0 && index<count){
     var source=new Rectangle(index%8*248,index/8*116,248,116);
     g.InterpolationMode=InterpolationMode.HighQualityBilinear;
     for(int side=-1;side<=1;side+=2){
      var half=g.Save();
      g.ScaleTransform(side*sideScale,sideScale);
      g.DrawImage(sheet,new Rectangle(0,-58,248,116),source,GraphicsUnit.Pixel);
      if(full && level>0)DrawPulse(g,now,roots,accent,level);
      g.Restore(half);
     }
    }
   }
   g.ScaleTransform(1.27f,1.27f);
   if(readyGlow>0)Badge.Glow(g,0,0,54,59,accent,(int)(135*readyGlow));
   DrawMic(g,accent,ink,level,mode=="Off");
   g.Restore(save);
  }
  void DrawPulse(Graphics g,long now,bool roots,Color accent,float level){
   for(int i=0;i<pulses.Length;i++){
    float t=(now-pulses[i])/285f;if(t<0||t>=1)continue;
    float span=roots?(float)Math.Min(150,395*growth):165;
    if(span<15)continue;
    float x=15+span*t;
    float y=roots?10-8*(float)Math.Sin((x-10)*.081):0;
    float a=(float)Math.Sin(t*Math.PI)*(.42f+.58f*level);
    var light=roots?Color.FromArgb(163,255,47):accent;
    Badge.Glow(g,x,y,52,29,light,(int)(190*a));
    Badge.Glow(g,x,y,26,7,Color.White,(int)(194*a));
   }
  }
  static void DrawMic(Graphics g,Color accent,Color ink,float v,bool still){
   Color navy=Color.FromArgb(7,20,36);
   Badge.Glow(g,0,0,66,72,accent,still?42:36+(int)(121*v));
   using(var outer=new Pen(navy,6.6f))
   using(var wire=new Pen(ink,3.5f))
   using(var holder=new GraphicsPath())
   using(var mic=Badge.Lozenge(new RectangleF(-9,-22,18,30),8.9f))
   using(var body=new LinearGradientBrush(new RectangleF(-10,-22,20,30),ink,Color.White,20))
   using(var marks=new Pen(navy,1.5f)){
    wire.StartCap=wire.EndCap=outer.StartCap=outer.EndCap=LineCap.Round;
    holder.AddLine(-14,-4,-14,0);holder.AddBezier(-14,0,-14,18,14,18,14,0);
    holder.AddLine(14,0,14,-4);holder.StartFigure();holder.AddLine(0,14,0,22);
    holder.StartFigure();holder.AddLine(-7,22,7,22);
    g.DrawPath(outer,holder);g.DrawPath(wire,holder);g.DrawPath(outer,mic);g.FillPath(body,mic);
    if(still){
     var clip=g.Save();g.SetClip(mic,CombineMode.Intersect);
     using(var track=new SolidBrush(navy))g.FillPath(track,mic);
     if(v>0)using(var fill=new SolidBrush(accent))g.FillRectangle(fill,-10,8-30*v,20,31*v);
     g.Restore(clip);
     g.DrawPath(wire,mic);
    }
    for(int y=-12;y<=-4;y+=4){g.DrawLine(marks,-9,y,-5,y);g.DrawLine(marks,5,y,9,y);}
   }
  }
 }
}



