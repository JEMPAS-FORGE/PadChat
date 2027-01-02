// One quadrant per theme. Keep the letter and action
// bounds identical on every theme. Coordinates are logical UI pixels.
public static partial class PadChatAtlas {
 static int theme;
 static bool horde {get{return theme==0;}}
 static bool alliance {get{return theme==1;}}
 static bool slim {get{return theme==3;}}
 static string light {get{return alliance?"E3F6FF":horde?"FFD393":slim?"97FFF1":"FFF2B2";}}
 static string metal {get{return alliance?"819FC3":horde?"AF6933":slim?"38BFB3":"D79D49";}}
 static string stone {get{return alliance?"1986FF":horde?"FF320D":slim?"00DDD4":"14CADD";}}
 static string shade {get{return alliance?"253E69":horde?"45190F":slim?"0F384D":"553314";}}
 static string silk {get{return alliance?"1855AF":horde?"AF2014":slim?"11616C":"96221D";}}
 static void Shape(string c,int alpha,params float[] xy){
  var pts=new PointF[xy.Length/2];
  for(int i=0;i<pts.Length;i++)pts[i]=new PointF(xy[i*2],xy[i*2+1]);
  using(var br=new SolidBrush(C(c,alpha)))g.FillPolygon(br,pts);
 }
 static void Arms(float x,float y,float size){
  var state=g.Save();g.TranslateTransform(x,y);g.ScaleTransform(size,size);
  Glow(0,0,34,31,stone,126);
   if(!slim){Oval(0,0,16,"3C2414",5);Oval(0,0,16,metal,2);Facet(0,0,13,stone);}
   else{Path(metal,1,230,-17,0,0,-12,17,0,0,12,-17,0);Path(light,1.7f,255,-8,0,-5,0,-2,-5,2,5,5,0,8,0);}
  g.Restore(state);
 }
 static void Ornament(bool crest){
  g.TranslateTransform(67,24);
  for(int i=0;i<2;i++){
   var st=g.Save();if(i==1)g.ScaleTransform(-1,1);
   Path(metal,1,190,5,0,63,0);
    Path(metal,1,208,5,-5,24,-5,32,0,45,0);
    Path(light,1,160,5,4,23,4,30,0);
    if(!slim)Facet(38,0,3,stone);
   Facet(60,0,3.4f,stone);g.Restore(st);
  }
  if(crest)Arms(0,0,.92f);else Facet(0,0,8,stone);
 }
 static void ForgedKey(int w,int k){
  bool hot=k==2,action=k==1;
  int r=slim?7:5;
  string top=hot?(slim?"237D83":"CE7015"):action?silk:slim?"243C58":"38466B";
  string bottom=hot?(slim?"123D50":"772307"):action?(slim?"0C3947":"52070C"):slim?"0C192A":"0F192C";
  string edge=hot?"FFE773":action&&!slim?"FCD271":metal;
  Fill(0,1,w,49,r,"07090B","050507");
  Fill(1,1,w-2,46,r,hot?"FFF7A5":slim?"608097":light,hot?"C57A20":shade);
  Fill(2,2,w-4,44,r-1,edge,shade);
  Fill(3,3,w-6,42,r-2,"090D18",edge);
  Fill(4,4,w-8,40,r-2,top,bottom);
  Glow(w*.5f,3,w*.55f,18,hot?"FFF590":action?stone:light,hot?160:75);
  Shape("FFFFFF",slim?9:17,5,r+2,r+2,4,w-r-2,4,w-5,r+2,w-5,14,5,24);
  Path(light,.85f,155,r+1,4,w-r-1,4);
  Path(edge,1,175,5,45, w-5,45);
  if(!slim){
   if(w>80)for(int i=0;i<2;i++)Facet(i==0?7:w-7,24,3.5f,stone);
  }else if(action||hot)Path("60F7DE",1.8f,255,11,16,11,31);
  if(hot){
   Glow(w*.5f,44,w*.48f,18,slim?"5BFFF5":"FFB808",177);
   Line(1,1,w-2,46,r,slim?"A2FFFA":"FFE35B",2);
   for(int j=0;j<2;j++)Facet(j==0?4:w-4,24,4.5f,slim?"00FFFF":"FFB916");
  }
 }
 // The centre is clear. A dark keyline sits just inside the portrait mask
 // so the bevel covers the last pixel even on fractional UI scales.
 static void PortraitRim(int i){
  string top=i==2?"FFFFFF":i==1?"FFFED7":"DBC9AD";
  string baseColor=i==2?"429EEC":i==1?"E58D21":"89603B";
  Oval(56,56,49,"110E13",11);
  using(var br=new LinearGradientBrush(new Rectangle(0,2,112,108),C(top),C(baseColor),90f))
  using(var pen=new Pen(br,i==0?4:7))g.DrawEllipse(pen,7,7,98,98);
  if(i>0){
   Oval(56,56,46,top,1.5f);
   Path(top,2,230,40,10,49,8,57,7,67,8,72,10);
  }
 }
 static void Quadrant(){
  if(!slim){
   for(int i=0;i<3;i++)Field(4+116*i,4,112,112,delegate{PortraitRim(i);});
   // A feathered strip keeps hints legible over bright scenery.
   Field(4,128,640,88,delegate{
    using(var brush=new LinearGradientBrush(new Rectangle(0,0,640,88),Color.Transparent,Color.Transparent,0f)){
     brush.InterpolationColors=new ColorBlend{
      Colors=new[]{C("09101C",0),C("09101C",191),C("0A101C",224),C("09101C",191),C("09101C",0)},
      Positions=new[]{0f,.13f,.5f,.87f,1f}};
     using(var path=Plate(0,5,640,78,32))g.FillPath(brush,path);
    }
    Glow(320,6,265,1.6f,"FFD994",180);Glow(320,82,245,1.5f,"FFD994",123);
   });
   Field(4,224,208,52,delegate{
    Glow(104,26,104,26,"060911",246);Glow(104,26,101,24,"060911",200);
   });
  }
  Field(790,124,134,48,delegate{Ornament(true);});
  Field(790,180,134,48,delegate{Ornament(false);});
  for(int k=0;k<3;k++){
   int x=3;
   foreach(int w in new[]{60,100,160,242,364,736}){
    Field(w==736?3:x,(w==736?850:681)+56*k,w,50,delegate{ForgedKey(w,k);});x+=w+6;
   }
  }
  for(int j=0;j<6;j++)Field(790+38*j,475,32,32,delegate{
   string c=slim?"95FEED":"FFEAAD";
   switch(j){
    case 0: for(int n=0;n<3;n++){
     using(var pen=new Pen(C(c),1.9f))g.DrawEllipse(pen,3,10,26,12);
     g.TranslateTransform(16,16);g.RotateTransform(60);g.TranslateTransform(-16,-16);
    } break;
    case 1: Oval(12,10,5,c,2);Path(c,2,255,3,26,4,21,8,18,16,18,20,21,21,26);Path(c,2,255,21,6,25,10,22,14);Path(c,2,255,23,18,28,21,29,26);break;
    case 2: Line(4,10,24,18,3,c,2);Path(c,2,255,10,10,11,5,21,5,22,10);Path(c,2,255,4,16,16,20,28,16);break;
    case 3: Path(c,2,255,6,20,21,5,27,11,12,26,4,28,6,20,11,25);Path(c,2,255,17,9,23,15);break;
    case 4: Path(c,2,255,3,15,29,4,21,28,15,21,11,26,11,19,3,15);Path(c,2,255,11,19,23,10);break;
    case 5: Path(c,2,255,3,13,16,4,29,13,29,27,3,27,3,13,16,21,29,13);break;
   }
  });
 }
 // Faction sprites are painted at source size. Pack once, never resample
 // or load an extra sheet from Lua. The lower quadrants retain their layout.
 static void PackFaction(Graphics target,string folder){
  var previous=g;g=target;
  var state=g.Save();g.TranslateTransform(theme*1024,0);
  using(var src=Image.FromFile(System.IO.Path.Combine(folder,horde?"Horde.png":"Alliance.png")))
  using(var wheels=new Bitmap(System.IO.Path.Combine(folder,"Wheels.png"))){
   if(src.Width!=1402 || src.Height!=1122 || wheels.Width!=1774 || wheels.Height!=887)
    throw new InvalidDataException("Unexpected faction art dimensions");
   Action<Rectangle,int,int,int,int> pack=(rect,x,y,w,h)=>g.DrawImage(src,new Rectangle(x,y,w,h),rect,GraphicsUnit.Pixel);
   pack(new Rectangle(0,0,1402,horde?825:810),2,1,1020,598);
   Rectangle[] keys=horde ? new[]{
    new Rectangle(30,836,118,111),new Rectangle(174,835,126,113),
    new Rectangle(673,837,347,110),new Rectangle(323,835,329,112),new Rectangle(1038,835,341,112)
   }:new[]{
    new Rectangle(33,818,145,132),new Rectangle(190,815,153,134),
    new Rectangle(700,817,329,129),new Rectangle(354,817,326,130),new Rectangle(1045,815,332,134)
   };
   for(int k=0;k<3;k++){
    int y=606+k*60;
    pack(keys[k==2?1:0],425,y,60,50);
    pack(keys[k+2],491,y,100,50);
    pack(keys[k+2],597,y,160,50);
    pack(keys[k+2],763,y,242,50);
    // Keep the art's lit bevel, but back the entire type area with enamel.
    // Wide buttons stretch only the centre 182 pixels of the last key.
    Action<int,int> inset=(x,w)=>{
     int d=k==2?5:4;
     string face=k==2?(horde?"683112":"17385C"):k==1?(horde?"530B0B":"09204C"):"101B2D";
     Fill(x+d,y+d,w-2*d,50-2*d,4,face,"090D19",k==2?210:k==1?169:92);
     if(k==0 && alliance){
      // The silver corner filigree continues beneath short labels.
      foreach(int edge in new[]{x+d,x+w-25})Fill(edge,y+7,21,36,3,"0A1836","081222",142);
     }
     if(k==2){
      // Focus must read at a distance even after the short tabs scale down.
      Line(x+3,y+3,w-6,44,6,"FFAD27",4);
      Line(x+4,y+4,w-8,42,5,"FFF6BA",1.6f);
      for(int j=0;j<2;j++){
       int sx=j==0?x+5:x+w-5;
       Facet(sx,y+25,4.8f,"FFCD32");
      }
     }else if(k==1){
      Line(x+5,y+4,w-10,42,6,alliance?"85BFFF":"E89D50",1.5f,215);
     }
    };
    inset(425,60);inset(491,100);inset(597,160);inset(763,242);
   }
   pack(horde?new Rectangle(876,953,166,169):new Rectangle(796,970,248,125),426,790,66,66);
   pack(horde?new Rectangle(1086,970,275,145):new Rectangle(796,970,248,125),504,790,120,60);
   pack(horde?new Rectangle(876,953,166,169):new Rectangle(1079,982,306,100),horde?665:634,790,horde?58:120,60);
   pack(horde?new Rectangle(50,967,778,155):new Rectangle(13,952,752,145),425,862,390,78);
   Field(425,950,380,70,delegate{
    Fill(0,0,380,70,6,alliance?"061225":"100907",alliance?"112847":"291512");
    Glow(280,80,200,64,silk,85);Line(1,1,378,68,5,metal,1.5f);Line(3,3,374,64,4,shade);
   });
   Field(764,792,252,44,delegate{
    Fill(0,0,252,44,4,silk,shade);Line(1,1,250,42,4,metal);
    Path(light,1,145,6,2,246,2);
   });
   Field(820,845,196,14,delegate{
    Glow(98,7,56,12,stone,156);Path(metal,1,255,0,7,196,7);Path(light,.8f,155,15,6,181,6);
   });
   Field(823,865,190,154,delegate{
    Glow(95,77,92,75,alliance?"4ABEFF":"FFBA48",153);
    Glow(95,77,64,64,alliance?"CBFDFF":"FFF5C2",210);
   });
   // Radial nine-slice. Preserve the hub, give the sectors extra
   // breathing room, compress only the outer metalwork to a fine rim.
   using(var wheel=new Bitmap(840,840,PixelFormat.Format32bppArgb)){
    for(int y=0;y<840;y++)for(int x=0;x<840;x++){
     double dx=x-419.5,dy=y-419.5,r=Math.Sqrt(dx*dx+dy*dy);
     double sr=r<145?r:r<360?145+(r-145)*160/215:305+(r-360)*2.4;
     double sx=444+dx*sr/r,sy=447+dy*sr/r;
     if(dy<0) WheelCrest(dx,y,r,sr,ref sx,ref sy);
     int u=(int)Math.Round(sx),v=(int)Math.Round(sy);
     if(u<0 || u>=887 || v<0 || v>=887)continue;
      var c=wheels.GetPixel(theme*887+u,v);
      // Tint just the leather. Preserve the metal, central disc and crest.
      double end=366;
      if(dy<0)end-=78*Math.Max(0,1-Math.Abs(dx)/144);
      double glass=Math.Max(0,Math.Min(1,Math.Min((r-137)/22,(end-r)/34)));
      double tint=1-.34*glass;
      wheel.SetPixel(x,y,Color.FromArgb((int)Math.Round(c.A*(1-.43*glass)),
        (int)(c.R*tint),(int)(c.G*tint),(int)(c.B*tint)));
    }
    g.DrawImage(wheel,new Rectangle(1,602,420,420),0,0,840,840,GraphicsUnit.Pixel);
   }
  }
  g.Restore(state);g=previous;
 }
 // Shield, crown and weapons form one rigid motif. Map each source pixel
 // at the same scale in both axes, leaving space above the north icon.
 static void WheelCrest(double dx,int y,double r,double sr,ref double sx,ref double sy) {
  const double join=248;
  double x=Math.Abs(dx);
  if(r<=264 || x>=join)return;
  // Bounds include the outer tips of both axes or both sword hilts.
  double half=horde?126:81, step=horde?1.70:1.78;
  double u=x*step,v=(y-2)*step;
  if(x>half){
   // Join the two projections along a constant radius. Only the plain
   // shoulder between the weapons and the side trim absorbs the change.
   double t=(x-half)/(join-half);
   double innerY=419.5-Math.Sqrt(r*r-half*half);
   double outerY=447-Math.Sqrt(r*r-join*join)*sr/r;
   u=half*step*(1-t)+join*sr/r*t;
   v=(innerY-2)*step*(1-t)+outerY*t;
   // Follow the wood or silver arc without widening the lower rail.
   v+=t*(1-t)*(horde?Math.Max(0,360-r)*4:-40);
  }
  // Fade back to the normal mapping in the leather below the shield.
  double a=Math.Min(1,(r-264)/41);
  a=a*a*(3-2*a);
  sx+=a*(444+Math.Sign(dx)*u-sx);
  sy+=a*(v-sy);
 }
 static void VoiceSprites(Bitmap atlas,string output) {
  var code=new System.Text.StringBuilder("// Generated by Build-ModernTrim.ps1 -Keyboard from the two meter crops.\npartial class VoicePTT {\n");
  for(int i=0;i<2;i++){
   using(var strip=new Bitmap(252,48,PixelFormat.Format32bppArgb))
   using(var png=new MemoryStream()){
    using(var canvas=Graphics.FromImage(strip)){
     canvas.InterpolationMode=InterpolationMode.HighQualityBicubic;
     canvas.PixelOffsetMode=PixelOffsetMode.Half;
     canvas.DrawImage(atlas,new Rectangle(0,0,252,48),425+i*1024,862,390,78,GraphicsUnit.Pixel);
    }
    strip.Save(png,ImageFormat.Png);
    string data=Convert.ToBase64String(png.ToArray());
    code.Append(" const string "+(i==0?"Horde":"Alliance")+"Meter =\n");
    for(int j=0;j<data.Length;j+=120)
     code.Append("  \""+data.Substring(j,Math.Min(120,data.Length-j))+"\""+(j+120>=data.Length?";\n":" +\n"));
   }
  }
  File.WriteAllText(output,code.Append("}\n").ToString());
 }
 static void KeyboardAtlas(string folder){
  using(var render=new Bitmap(2048,2048,PixelFormat.Format32bppArgb)){
   var target=g;
   using(g=Graphics.FromImage(render)){
    g.SmoothingMode=SmoothingMode.AntiAlias;g.ScaleTransform(2,2);
    target.InterpolationMode=InterpolationMode.HighQualityBicubic;
    target.PixelOffsetMode=PixelOffsetMode.Half;
    for(theme=0;theme<4;theme++){
     if(theme<2){PackFaction(target,folder);continue;}
     g.Clear(Color.Transparent);Quadrant();g.Flush();
     target.DrawImage(render,new Rectangle((theme%2)*1024,(theme/2)*1024,1024,1024),0,0,2048,2048,GraphicsUnit.Pixel);
    }
   }
   g=target;
  }
 }
}
