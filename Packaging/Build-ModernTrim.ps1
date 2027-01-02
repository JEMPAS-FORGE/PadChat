# Rebuild with Windows PowerShell 5.1.
# Build PadChat's original 2x interface atlas, without any external assets.
param([string]$Output = (Join-Path $PSScriptRoot '..\PadChat\ModernTrim.tga'),[string]$Preview,[switch]$Keyboard,[switch]$Wheels)
if ($Wheels -and $Keyboard) { throw "Select one atlas" }
if ($Wheels -and !$PSBoundParameters.ContainsKey("Output")) { $Output=Join-Path $PSScriptRoot '..\PadChat\WheelArt.tga' }
if ($Keyboard -and !$PSBoundParameters.ContainsKey("Output")) { $Output=Join-Path $PSScriptRoot '..\PadChat\KeyboardArt.tga' }
$keyboardSource=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'KeyboardArt.cs')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;

public static partial class PadChatAtlas {
 static Graphics g;
 static Color C(string c,int a=255){return Color.FromArgb(a,ColorTranslator.FromHtml("#"+c));}
 static void Path(string color,float width,int alpha,params float[] coords){
  using(var pen=new Pen(C(color,alpha),width)){
   pen.LineJoin=LineJoin.Round;pen.StartCap=pen.EndCap=LineCap.Round;
   var pts=new PointF[coords.Length/2];
   for(int i=0;i<pts.Length;i++) pts[i]=new PointF(coords[i*2],coords[i*2+1]);
   g.DrawLines(pen,pts);
  }
 }
 static void Oval(float x,float y,float radius,string col,float width=1.7f){
  using(var pen=new Pen(C(col),width))g.DrawEllipse(pen,x-radius,y-radius,2*radius,2*radius);
 }
 static void Glow(float x,float y,float w,float h,string c,int a){
  using(var p=new GraphicsPath()){
   p.AddEllipse(x-w,y-h,2*w,2*h);
   using(var br=new PathGradientBrush(p)){
    br.CenterColor=C(c,a);br.SurroundColors=new[]{C(c,0)};g.FillPath(br,p);
   }
  }
 }
 static GraphicsPath Plate(float x,float y,float w,float h,float r){
  var p=new GraphicsPath();
  p.AddPolygon(new[]{new PointF(x+r,y),new PointF(x+w-r,y),new PointF(x+w,y+r),new PointF(x+w,y+h-r),new PointF(x+w-r,y+h),new PointF(x+r,y+h),new PointF(x,y+h-r),new PointF(x,y+r)});
  return p;
 }
 static void Fill(float x,float y,float w,float h,float r,string one,string two,int a=255){
  using(var p=Plate(x,y,w,h,r))
  using(var br=new LinearGradientBrush(new RectangleF(x,y-.1f,w,h+.2f),C(one,a),C(two,a),90f))g.FillPath(br,p);
 }
 static void Line(float x,float y,float w,float h,float r,string col,float size=1,int a=255){
  using(var p=Plate(x,y,w,h,r))using(var pen=new Pen(C(col,a),size))g.DrawPath(pen,p);
 }
 static void Facet(float x,float y,float r,string stone){
  Fill(x-r,y-r,r*2,r*2,r,"FFE6A3","945628");
  Fill(x-r+.9f,y-r+.9f,2*r-1.8f,2*r-1.8f,r-.9f,"0D1827","473020");
  if(r>2.2f)Fill(x-r+1.8f,y-r+1.8f,2*r-3.6f,2*r-3.6f,r-1.8f,"FFFFDC",stone);
 }
 static void Field(int x,int y,int w,int h,Action action) {
  var s=g.Save();g.TranslateTransform(x,y);g.SetClip(new Rectangle(0,0,w,h));action();g.Restore(s);
 }
 // Modern uses a single bright edge. Keep the solid panel on a separate
 // sprite so the user's background opacity does not dim the gold rim.
 static GraphicsPath SoftBox(float x,float y,float w,float h,float radius){
  float d=radius*2;
  var p=new GraphicsPath();
  p.AddArc(x,y,d,d,180,90);p.AddArc(x+w-d,y,d,d,270,90);
  p.AddArc(x+w-d,y+h-d,d,d,0,90);p.AddArc(x,y+h-d,d,d,90,90);
  p.CloseFigure();return p;
 }
 static void Surface(float w,float h,float radius,string top,string bottom,string edge,float line=1){
  using(var p=SoftBox(1,1,w-2,h-2,radius))
  using(var fill=new LinearGradientBrush(new RectangleF(0,0,w,h),C(top),C(bottom),90f))
  using(var pen=new Pen(C(edge),line)){
   g.FillPath(fill,p);g.DrawPath(pen,p);
  }
 }
 static void Key(int w,int k){
  bool hot=k==2,blue=k==1;
  Surface(w,50,9,hot?"954B13":blue?"1C5867":"293B55",
   hot?"602D0C":blue?"113746":"1B2A40",hot?"FFDF93":blue?"62C6D1":"53637D",hot?1.5f:1);
  Path(hot?"FFF6BF":"B2CCF0",.8f,hot?88:29,10,2.1f,w-10,2.1f);
 }
 static void Frame(){
  using(var p=SoftBox(.65f,.65f,388.7f,268.7f,11)){
   using(var edge=new LinearGradientBrush(new Rectangle(0,0,390,270),C("FFE2A2"),C("966D35"),54f))
   using(var pen=new Pen(edge,.78f)) g.DrawPath(pen,p);
  }
 }
 static void Base(){
  using(var p=SoftBox(.65f,.65f,388.7f,268.7f,11))
  using(var br=new LinearGradientBrush(new Rectangle(0,0,390,270),C("1E2F47"),C("101A2C"),66f))g.FillPath(br,p);
 }
 static void Banner(){
  Path("7899B7",.65f,85,2,47,228,47);
 }
 static void Rule(){Path("849AB6",1,91,0,7,740,7);}
 // A separate unsegmented disc is used by variable-length wheels.
 static void MidnightDisc(int count){
  using(var p=new GraphicsPath()){
   p.AddEllipse(4,4,372,372);
   using(var br=new PathGradientBrush(p)){
    var colors=new ColorBlend();
    colors.Colors=new[]{C("0D1524",246),C("1B2B43",247),C("152138",248),C("0C1423",250)};
    colors.Positions=new[]{0f,.27f,.58f,1f};
    br.InterpolationColors=colors;g.FillPath(br,p);
   }
   if(count>1){
    var s=g.Save();g.TranslateTransform(190,190);g.RotateTransform(180+180f/count);
    for(int i=0;i<count;i++){Path("DFB772",1,148,0,59,0,186);g.RotateTransform(360f/count);}
    g.Restore(s);
   }
   using(var gold=new LinearGradientBrush(new Rectangle(4,4,372,372),C("FFDE98"),C("A67D43"),73f))
   using(var pen=new Pen(gold,1.8f))g.DrawPath(pen,p);
  }
 }
 static void MidnightSlice(){
  // Its centre is 121 units below the pivot. The wheel rotates this
  // sprite as a whole so its edges meet the eight engraved spokes.
  using(var p=new GraphicsPath()){
   p.AddArc(78-185,-45-185,370,370,67.5f,45);
   p.AddArc(78-60,-45-60,120,120,112.5f,-45);
   p.CloseFigure();
   using(var fill=new LinearGradientBrush(new Rectangle(0,8,156,134),C("5D3014"),C("AD5E1E"),90f))
   using(var edge=new Pen(C("FFD88C"),1.3f)){
    g.FillPath(fill,p);g.DrawPath(edge,p);
   }
   using(var rim=new Pen(C("FFDB89"),3))g.DrawArc(rim,78-185,-45-185,370,370,67.5f,45);
  }
 }
 static void MidnightHub(){
  using(var br=new LinearGradientBrush(new Rectangle(0,0,140,140),C("192438"),C("0D1424"),75f))
   g.FillEllipse(br,1,1,138,138);
  Oval(70,70,69,"D9B46A",1.4f);
  using(var d=new SolidBrush(C("E4BD78")))for(int i=-1;i<=1;i++)g.FillEllipse(d,68+i*8,102,3.4f,3.4f);
 }
 static void Glimmer(){
  Glow(32,32,32,23,"FFB44C",106);
  Glow(32,32,31,3,"FFD485",189);Glow(32,32,3,21,"FFD782",188);
  Shape("FFFBDE",255,32,17,35,29,47,32,35,35,32,47,29,35,17,32,29,29);
 }
 static void Icon(int i){
  string c="F0E7CA",a="7CE8DB";
  switch(i){
   case 0: // home
    Path(c,2,255,3,15,16,4,29,15);Path(c,2,255,7,13,7,26,25,26,25,13);
    Path(a,2,255,13,26,13,18,19,18,19,26);break;
   case 1: // pad
    Path(c,2,255,4,25,2,23,5,11,9,8,23,8,27,11,30,23,28,25,25,24,21,20,11,20,7,24,4,25);
    Path(a,2,255,8,14,14,14);Path(a,2,255,11,11,11,17);Oval(21,16,.75f,c);Oval(24,13,.75f,a);break;
   case 2:
    Line(12,4,8,15,3,c,2);Path(a,2,255,8,14,8,17,10,21,13,23,19,23,22,21,24,17,24,14);
    Path(c,2,255,16,24,16,28);Path(c,2,255,12,28,20,28);break;
   case 3:
    Path(c,2,255,3,16,10,9,16,7,22,9,29,16,22,23,16,25,10,23,3,16);Oval(16,16,5,a,2);Oval(16,16,1,c);break;
   case 4:
    Oval(16,16,12,c,2);Path(a,2.3f,255,12,12,13,10,16,9,19,10,20,12,20,14,16,17,16,19);Oval(16,23,.6f,c);break;
   case 5:
    Line(4,5,24,17,2,c,2);Path(a,2,255,16,23,16,27);Path(a,2,255,10,27,22,27);
    Path(a,1.8f,255,9,16,14,11,18,15,23,10);break;
   case 6:
    Path(c,2,255,4,6,28,6,28,22,17,22,9,28,9,22,4,22,4,6);
    for(int j=0;j<3;j++)Oval(10+j*6,14,1,a);break;
   case 7:
    Oval(16,16,10,c);Oval(16,16,5,a);
    for(int j=0;j<4;j++){Path(c,2,255,16,2,16,7);g.TranslateTransform(16,16);g.RotateTransform(90);g.TranslateTransform(-16,-16);}break;
   case 8:
    Path(a,2.1f,255,2,16,8,16,12,8,17,24,21,13,24,16,30,16);break;
   case 9:
    Path(c,2,255,3,7,10,7,16,10,22,7,29,7,29,24,22,24,16,27,10,24,3,24,3,7);Path(a,2,255,16,11,16,26);break;
   case 10:
    Path(c,2,255,3,16,29,4,21,28,15,21,11,26,11,19,3,16);Path(a,2,255,11,19,23,10);break;
   case 11:
    Path(c,2,255,4,16,12,7,12,12,18,12,24,14,27,19,28,26,23,21,19,20,12,20,12,25,4,16);break;
  }
 }
 // Each column uses the same number of stops as the controller.
 // Row 0 is the engraved dial, row 1 the midnight dial, row 2 a single
 // selection rotated around its centre. Rows 3 and 4 fit the faction art.
 static void Engraved(int count){
  using(var p=new GraphicsPath()){
   p.AddEllipse(3,3,374,374);
   using(var brush=new PathGradientBrush(p)){
    var colors=new ColorBlend();
    colors.Colors=new[]{C("0B090A",252),C("28292E",249),C("15151A",251),C("08070A",255)};
    colors.Positions=new[]{0f,.22f,.58f,1f};
    brush.InterpolationColors=colors;g.FillPath(brush,p);
   }
  }
  Oval(190,190,186,"D7AE6A",2);Oval(190,190,183,"80532F",1);
  Oval(190,190,176,"936D43",1);Oval(190,190,174,"050407",2);
  Oval(190,190,70,"070606",3);Oval(190,190,72,"302621",1);
  var state=g.Save();g.TranslateTransform(190,190);
  for(int i=0;i<90;i++){
   Path("D2AA70",1,144,0,178,0,181);
   g.RotateTransform(4);
  }
  g.RotateTransform(180+180f/count);
  if(count>1)for(int i=0;i<count;i++){
   Path("070608",4,252,0,64,0,174);Path("D8B06E",1,215,0,64,0,174);
   Glow(0,175,4,4,"F8D589",255);Oval(0,175,3,"DAAE68",1.2f);
   g.RotateTransform(360f/count);
  }
  g.Restore(state);
 }
 static void WheelSelection(int count,bool faction){
  float angle=360f/count, start=90-angle/2;
  float outer=faction?170:185, inner=faction?78:60;
  float a=190-outer,b=190-inner;
  using(var p=new GraphicsPath()){
   if(count==1){p.AddEllipse(a,a,2*outer,2*outer);p.AddEllipse(b,b,2*inner,2*inner);}
   else{
    p.AddArc(a,a,2*outer,2*outer,start,angle);
    p.AddArc(b,b,2*inner,2*inner,start+angle,-angle);
    p.CloseFigure();
   }
   using(var fill=new LinearGradientBrush(new Rectangle(0,0,380,380),C("51230C",240),C("BA5B13",244),90f))
   using(var edge=new Pen(C("FFD689"),1.6f)){
    g.FillPath(fill,p);g.DrawPath(edge,p);
   }
   using(var light=new Pen(C("FFCD68"),3))g.DrawArc(light,a,a,2*outer,2*outer,start,angle);
  }
 }
 public static void Wheels(string output,string preview){
  using(var bm=new Bitmap(2048,1024,PixelFormat.Format32bppArgb)){
   // Supersample the gold hairlines before packing. WoW only reads the
   // small finished atlas, and no render work is repeated in game.
   using(var dest=Graphics.FromImage(bm)){
    dest.InterpolationMode=InterpolationMode.HighQualityBicubic;
    dest.PixelOffsetMode=PixelOffsetMode.Half;
    for(int n=1;n<=8;n++)for(int row=0;row<5;row++){
     int h=row<2?256:170, y=row<2?row*256:512+(row-2)*170;
     using(var tile=new Bitmap(760,760,PixelFormat.Format32bppArgb)){
      using(g=Graphics.FromImage(tile)){
       g.SmoothingMode=SmoothingMode.AntiAlias;
       g.ScaleTransform(2,2);
       if(row==0)Engraved(n);else if(row==1)MidnightDisc(n);else WheelSelection(n,row>=3);
      }
      dest.DrawImage(tile,new Rectangle((n-1)*256,y,256,h),0,0,760,760,GraphicsUnit.Pixel);
     }
    }
   }
   // Fade only the north-facing slice under the faction crest. This mirrors
   // the clear area in KeyboardArt.cs. Sprites point down before rotation.
   for(int y=85;y<170;y++)for(int x=0;x<bm.Width;x++){
    double dx=Math.Abs((x%256-127.5)*380/256),dy=(y-84.5)*380/170;
    double limit=177-42*Math.Max(0,1-dx/74);
    double opacity=Math.Max(0,Math.Min(1,(limit-Math.Sqrt(dx*dx+dy*dy))/10));
    Color c=bm.GetPixel(x,852+y);
    bm.SetPixel(x,852+y,Color.FromArgb((int)Math.Round(c.A*opacity),c));
   }
   Save(bm,output,preview);
  }
 }
 public static void Build(string output,string preview,bool keyboard,string artFolder){
  using(var bm=new Bitmap(2048,2048,PixelFormat.Format32bppArgb)){
   using(g=Graphics.FromImage(bm)){
    g.SmoothingMode=SmoothingMode.AntiAlias;
    if(keyboard) KeyboardAtlas(artFolder); else ModernAtlas();
   }
   Save(bm,output,preview);
   if(keyboard) VoiceSprites(bm,System.IO.Path.Combine(artFolder,"..","..","Helper","VoiceFactionArt.cs"));
  }
 }
 static void ModernAtlas(){
    g.ScaleTransform(2,2);
    Field(3,3,390,270,Frame);
    Field(3,276,390,270,Base);
    Field(400,3,380,380,delegate{MidnightDisc(8);});
    Field(400,388,156,152,MidnightSlice);
    Field(563,393,140,140,MidnightHub);
    Field(710,396,64,64,Glimmer);
    Field(710,470,64,64,delegate{Surface(64,64,12,"253247","192539","7C7562");});
    Field(788,3,230,48,Banner);
    Field(3,548,744,106,delegate{Surface(744,106,11,"0C1527","091121","495974");});
    Field(3,660,740,14,Rule);
    int[] widths={60,100,160,242,364,736};
    for(int k=0;k<3;k++){
     int x=3;
     foreach(int w in widths){
      Field(w==736?3:x,(w==736?850:681)+56*k,w,50,delegate{Key(w,k);});x+=w+6;
     }
    }
    for(int j=0;j<12;j++)Field(790+(j%6)*38,61+(j/6)*38,32,32,delegate{Icon(j);});
    Field(790,142,224,48,delegate{
     using(var p=SoftBox(1,1,222,46,9))
     using(var pen=new Pen(C("FFDD99"),1.7f))g.DrawPath(pen,p);
     Glow(112,1,103,7,"FFDD99",132);
    });
    Field(790,198,180,24,delegate{
     Glow(90,12,90,11,"FFA439",112);Glow(90,12,78,3,"FFD67E",238);
     Glow(90,12,26,1.7f,"FFFFF7",255);Glow(90,12,1.3f,11,"FFFDD9",244);Glow(90,12,6,5,"FFF5CA",220);
    });
    Field(790,228,224,36,delegate{Surface(224,36,8,"192940","172539","334962");});
    Field(790,274,224,224,delegate{
     Glow(112,112,111,111,"FFD98C",108);
     for(int j=0;j<2;j++) Oval(112,112,103+j*3,"B6985D",.68f);
     for(int i=0;i<80;i++){
      Path("ECD59A",1,184,112,6,112,i%5==0?13:9);
      if(i%10==0)Facet(112,7,4,"3DE9D7");
      g.TranslateTransform(112,112);g.RotateTransform(4.5f);g.TranslateTransform(-112,-112);
     }
    });
    // Ruby settings around the Warcraft wheel, lit by the active sector.
    Field(792,510,160,160,delegate{
     Glow(80,80,80,80,"F5A333",123);
     Oval(80,80,75.2f,"522814",2.9f);
     Oval(80,80,76.1f,"F1C16B",.68f);
     Oval(80,80,74.3f,"C2914C",.56f);
     for(int i=0;i<8;i++){
      for(int j=0;j<2;j++){
       var wing=g.Save();
       if(j==1){g.TranslateTransform(160,0);g.ScaleTransform(-1,1);}
       Path("FFE093",.7f,241,80,3,87,3.4f,89,5,97,6);
       Path("9E5F21",.9f,220,80,7,87,5.1f,89,6,95,6.5f);
       g.Restore(wing);
      }
      Glow(80,5,9,5,"FC6921",206);
      Facet(80,5,4.6f,"D73616");
      Fill(78.1f,3.2f,3.8f,3.8f,1.9f,"FF9971","C10603");
      Path("FFCF96",.65f,255,79,4.8f,80,3.8f,81,4.8f);
      g.TranslateTransform(80,80);g.RotateTransform(45);g.TranslateTransform(-80,-80);
     }
    });
    // Chat wheel medallions. All layers are passive and share the same hit target.
    for(int i=0;i<2;i++) Field(958,510+i*64,62,62,delegate{
     Glow(31,31,31,31,"000000",245);
     using(var bg=new LinearGradientBrush(new Rectangle(0,0,62,62),C(i==0?"592331":"183549"),C("0D0E18"),90f))
      g.FillEllipse(bg,3,3,56,56);
     Oval(31,31,28,"1D1007",3.8f);
     Oval(31,31,27.8f,"B97F3C",2.7f);
     Oval(31,31,28.8f,"FFDB8B",1);
     Oval(31,31,25.3f,"392416",1.6f);
     Oval(31,31,24.3f,"F0CD87",.8f);
     Glow(31,14,20,9,i==0?"FF8F54":"52FFE2",96);
     for(int side=-1;side<=1;side+=2)Facet(31+side*27,31,3.1f,"FFB22C");
     if(i==0){
      Fill(14,21,34,23,2,"FFF1B1","D89659");
      Line(14,21,34,23,2,"6E390F",1.2f);
      Path("99531F",1.4f,255,15,43,27,32,35,32,47,43);
      Path("7D4319",2,255,14,23,31,35,48,23);
      Path("FFFADE",1,255,15,22,31,33,47,22);
      using(var red=new SolidBrush(C("A20C0A")))g.FillEllipse(red,25.8f,28.5f,10,10);
      Oval(31,33.5f,4.5f,"D84224",1.5f);
      Facet(31,33,3,"D72314");
     }else{
      Glow(31,31,22,22,"21EED5",100);
      Oval(31,31,16,"7EF3E1",2.2f);
      for(int j=0;j<12;j++){
       Path("99FAEF",1.2f,231,31,17,31,j%3==0?20:18.3f);
       g.TranslateTransform(31,31);g.RotateTransform(30);g.TranslateTransform(-31,-31);
      }
      Path("FEF3D3",2.6f,255,31,22,31,31,39,36);
      Facet(31,31,3.6f,"79EBEF");
     }
    });
    for(int i=0;i<2;i++) Field(958+i*32,640,30,30,delegate{
     using(var bg=new LinearGradientBrush(new Rectangle(0,0,30,30),C(i==0?"CF3029":"335F71"),C(i==0?"65091A":"0D2736"),90f))
      g.FillEllipse(bg,2,2,26,26);
     Oval(15,15,13.4f,"110D0C",2.8f);
     Oval(15,15,12.8f,i==0?"FFD88B":"7AE9DC",1.6f);
    });
    Field(960,680,60,60,delegate{
     Glow(30,30,29,29,"FF6011",161);
     Glow(30,30,19,19,"FBA817",170);
     Glow(30,30,4,27,"FFE185",226);
     Glow(30,30,27,4,"FFE185",226);
     Glow(30,30,6,6,"FFFFFF",255);
    });
    Field(960,748,60,48,delegate{
     Fill(1,1,58,46,3,"FFF1BE","FFA42F",48);
     Line(1.7f,1.7f,56.6f,44.6f,3,"FFCF72",1.6f,250);
     Glow(30,0,30,13,"FFE588",152);
    });
    Field(750,858,132,132,delegate{g.ScaleTransform(132f/380,132f/380);MidnightDisc(0);});
    Field(888,858,128,64,delegate{Surface(128,64,30,"233451","111A2B","D2AB65",1.1f);});
    Field(888,930,128,76,delegate{Surface(128,76,5,"1E2F47","101A2C","D2AB65",.72f);});
 }
 static void Save(Bitmap bm,string output,string preview){
   if(!String.IsNullOrEmpty(preview))bm.Save(preview,ImageFormat.Png);
   var data=bm.LockBits(new Rectangle(0,0,bm.Width,bm.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
   try{
    using(var writer=new BinaryWriter(File.Create(output))){
     writer.Write(new byte[]{0,0,2,0,0,0,0,0,0,0,0,0});
     writer.Write((short)bm.Width);writer.Write((short)bm.Height);
     writer.Write((byte)32);writer.Write((byte)8);
     var line=new byte[bm.Width*4];
     for(int row=bm.Height-1;row>=0;row--){
      Marshal.Copy(IntPtr.Add(data.Scan0,data.Stride*row),line,0,line.Length);
      writer.Write(line);
     }
    }
   }finally{bm.UnlockBits(data);}
 }
}
$keyboardSource
"@
if ($Wheels) { [PadChatAtlas]::Wheels([IO.Path]::GetFullPath($Output),$Preview);return }
[PadChatAtlas]::Build([IO.Path]::GetFullPath($Output),$Preview,$Keyboard.IsPresent,(Join-Path $PSScriptRoot 'FactionArt'))
