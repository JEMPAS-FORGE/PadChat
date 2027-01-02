// Build with Node, Playwright and sharp. No browser or JS is needed at runtime.
// Each transparent tile is one half of the overlay. Only the selected theme
// is decoded by the companion. Pose 0 on the Druid path is fully retracted.
'use strict';
const path=require('path'),fs=require('fs'),sharp=require('sharp'),{chromium}=require('playwright');
const themes={
 'Druid':[72,0], 'Hunter':[24,1000], 'Paladin':[24,857], 'Death Knight':[24,794],
 'Rogue':[48,1724], 'Priest':[36,1428], 'Shaman':[24,1000], 'Mage':[24,787],
 'Demon Hunter':[33,640], 'Warlock':[36,1460], 'Warrior':[40,670],
 'Monk':[36,1460], 'Evoker':[36,1460], 'Modern':[36,1698], 'Horde':[2,1],
 'Alliance':[2,1], 'Warcraft':[32,1698], 'Dark':[32,1698], 'Contrast':[32,1698]
};
function bake([name,count,ms]){
 const pi=Math.PI,tau=pi*2,{sin,cos,abs,min,max,pow,sqrt}=Math;
 let c,t,vol=1,wolfTrail;
const paints={
Shaman:['49e9ff','147aff','c4faff','08263d'],Paladin:['ffe28b','ffad35','fff9e4','152e4c'],Warlock:['98fa32','20bb49','deffc3','122917'],Druid:['90f962','37ae53','ecffd2','112c26'],
'Death Knight':['56dcff','1871d6','d8f8ff','092040'],'Demon Hunter':['c5ff42','9864ff','eeffcd','261744'],Evoker:['62ffe8','ff7240','c4fffb','12333c'],Hunter:['abf56a','32ad75','eaffc4','162e23'],Mage:['73e8ff','915bff','ece3ff','221e4a'],Monk:['53ffcd','11b286','d9fff1','0c3936'],Priest:['fff1c6','c391ff','fff8e6','302348'],Rogue:['ffe562','ffae13','fff7cc','211f23'],Warrior:['ff6748','d81b25','ffe4cf','35151b'],
Warcraft:['ffd47b','dc8236','ffedbf','282334'],Modern:['6af9dd','1abce2','e4fffc','0a2a35'],Horde:['ff9848','fb301e','ffe0af','3f1412'],Alliance:['80c7ff','3577fc','ecf7ff','102754'],Dark:['a0d1ee','599ace','e4f6ff','102230'],Contrast:['ffef23','ffdf00','ffffff','000000']};
const clamp=v=>max(0,min(1,v)),frac=v=>v-Math.floor(v),hash=k=>frac(sin(k*42.814+22.731)*19435.23),ease=x=>x*x*(3-2*x),mix=(x,y,r)=>x+(y-x)*r;
const noise=(k,x)=>{const a=Math.floor(x);return mix(hash(k+a),hash(k+a+1),ease(frac(x)))*2-1};
function glow(x,y,w,h,col,a){
 if(a<=0||w<=0||h<=0)return;
 c.save();c.translate(x,y);c.scale(w,h);c.globalAlpha*=clamp(a);const g=c.createRadialGradient(0,0,0,0,0,1);
 g.addColorStop(0,col);g.addColorStop(.38,col+'70');g.addColorStop(1,col+'00');c.fillStyle=g;c.fillRect(-1,-1,2,2);c.restore();
}
function line(path,col,width,a=1){
 if(a<=0||width<=0)return;
 const old=c.globalAlpha;c.globalAlpha=old*clamp(a);c.strokeStyle=col;c.lineWidth=width;c.stroke(path);c.globalAlpha=old
}
function stroke(points){const p=new Path2D();p.moveTo(...points[0]);for(let k=1;k<points.length;k++)p.lineTo(...points[k]);return p}
function gradient(x,y,X,Y,...colors){let g=c.createLinearGradient(x,y,X,Y);colors.forEach((v,i)=>g.addColorStop(i/(colors.length-1),v));return g}
function flash(x,y,r,col,a=1){
 c.save();c.globalAlpha*=a;glow(x,y,r*1.7,r*1.7,col,.47);glow(x,y,r*2.6,r*.24,col,.77);
 let star=new Path2D();star.moveTo(x-r,y);star.lineTo(x-r*.15,y-r*.11);star.lineTo(x,y-1.35*r);star.lineTo(x+r*.15,y-r*.11);star.lineTo(x+r,y);star.lineTo(x+r*.13,y+r*.12);star.lineTo(x,y+1.4*r);star.lineTo(x-r*.13,y+r*.12);star.closePath();c.fillStyle='#fffef8';c.fill(star);c.restore()
}
function illuminate(p,color,w=1,a=1){
 line(p,color,w*7,.075*a);line(p,color,w*3,.18*a);line(p,color,w*1.45,.55*a);line(p,color,w,a);line(p,'#ffffff',w*.38,a*.82)
}
function other(side,L){
 const len=L-19,energy=.23+.77*vol,seed=side*7.5,speed=t*(1+.026*side),phase=t*3.7+side*.5;
 const X=u=>19+len*u;
 function dust(col,count,h,style){
  for(let i=0;i<count;i++){
   const u=frac(hash(i+seed)+speed*(.34+.37*hash(i*41+side))),x=X(u),a=sin(pi*u),y=energy*(h*(hash(i*12+side)-.5)+5*sin(6*u+i)),r=hash(i*13.1+seed);
   if(style==='spark'&&i%6===0){flash(x,y,1.6+r*2.7,col,a);continue}
   if(style==='ember')line(stroke([[x,y],[x-1-r*6,y+2*r]]),col,.45+r,a);
   else{glow(x,y,2+r*2,2+r*2,col,.53*a);glow(x,y,1+r,1+r,'#ffffff',.9*a)}
  }
 }
 function wave(col,amount,count,rise=0){
  for(let j=0;j<count;j++){
   let pts=[];
   for(let i=0;i<=56;i++){
    const u=i/56,phase=u*6-speed*4+j*tau/count;
    pts.push([X(u),energy*(amount*sin(phase)*sin(pi*u)+rise*u)])
   }
   illuminate(stroke(pts),col,j==0?1.55:.84,j==0?.94:.6);
  }
  glow(L,rise*energy,7,6,col,.85)
 }
 function smoke(col,base){
  const g=(u,i)=>energy*(sin(10*u-3.2*speed+i*.42)*7+4*cos(15*u-2*speed+i)+sin(u*2)*5-15*u);
  for(let j=0;j<21;j++){
   let u=frac(hash(seed+j)+speed*(.23+.13*hash(j*7+side))),x=X(u),y=g(u,j),r=6+energy*(8+10*u),a=sin(pi*u);
   glow(x,y,r*1.95,r*1.4,base,.28*a);
   glow(x,y-4,r*1.3,r,col,.14*a)
  }
  for(let i=0;i<13;i++){
   let p=new Path2D(),k=i*.38+seed;
   for(let j=0;j<=64;j++){
    let u=j/64,y=g(u,i*.54)+(.13*i-1)*8*energy;
    const x=X(u)+energy*(3+5*u)*sin(16*u-speed*2.6+k),a=sin(pi*u);
    if(j===0)p.moveTo(x,y);else p.lineTo(x,y+6*a*cos(k+u*11-speed*3))
   }
   line(p,gradient(19,0,L,0,col+'40',col,col+'9b',col+'00'),1.6+cos(i+speed*2),.16)
  }
  for(let j=0;j<6;j++){
   const u=frac(j/6+speed*.33),x=X(u),y=g(u,1),r=energy*(6+u*9),s=new Path2D();
   for(let k=0;k<38;k++){
    const a=k/37,q=a*tau*1.14+u*4.2+seed,p=r*(1-a);
    s.lineTo(x+cos(q)*p*1.55,y+sin(q)*p)
   }
   line(s,base,r*.44,.11*sin(pi*u));line(s,col,.85,.28*sin(pi*u))
  }
 }
 switch(name){
  case 'Modern':wave(A,13,3);break;
  case 'Dark':smoke('#95c6ee','#4573bd');wave(A,7,1);break;
  case 'Contrast':wave(A,14,2);break;
  default:wave(A,8,3);dust('#ffd852',31,42,'spark');break
 }
}
function fill(p,color,alpha=1){
 const old=c.globalAlpha;c.globalAlpha*=clamp(alpha);c.fillStyle=color;c.fill(p);c.globalAlpha=old
}
function poly(...points){const p=stroke(points);p.closePath();return p}
function oval(x,y,rx,ry,rot=0){let p=new Path2D();p.ellipse(x,y,rx,ry,rot,0,tau);return p}
function aura(path,col,w,a=1){
 line(path,col,w*7,.048*a);line(path,col,w*3,.24*a);line(path,col,w*1.5,.53*a);line(path,col,w,.96*a);line(path,'#fffeff',w*.46,.94*a)
}
function arc(x,y,rx,ry,l,r){let p=new Path2D();p.ellipse(x,y,rx,ry,0,l,r);return p}
function gem(x,y,r,body,light){
 c.save();c.translate(x,y);
 const p=poly([0,-r],[r*.72,0],[0,r],[-r*.72,0]);
 fill(p,gradient(-r,0,r*.6,0,light,body,'#171533'));line(p,light,1);
 fill(poly([0,-r],[0,.2*r],[-r*.72,0]),light,.92);c.restore()
}
function trail(fn,w,col,alpha=1){
 let hi=[],lo=[];
 for(let i=0;i<=24;i++){
  let u=i/24,[x,y]=fn(u),rad=w*pow(u,.79)*(.24+.8*sin(pi*u*.82));
  hi.push([x,y-rad]);lo.push([x,y+rad])
 }
 const p=poly(...hi,...lo.reverse()),g=gradient(hi[0][0],0,hi[24][0],0,col+'00',col+'6c',col);
 fill(p,g,.65*alpha);line(stroke(hi),g,1,alpha);line(stroke(lo),g,.65,alpha)
}

const P3=s=>new Path2D(s);
function item(x,y,size,angle,fn,alpha=1){
 if(size<=.001||alpha<=0)return;
 c.save();c.translate(x,y);c.scale(size,size);c.rotate(angle);c.globalAlpha*=clamp(alpha);fn();c.restore()
}
function stroke3(d,col,w=1,a=1){line(P3(d),col,w,a)}
function shape(d,col,edge,w=.9,a=1){const p=P3(d);fill(p,col,a);if(edge)line(p,edge,w,a)}
function curve3(fn,n=32){
 let p=new Path2D();for(let i=0;i<=n;i++)p.lineTo(...fn(i/n));return p
}
function taper(fn,width,tint,opacity=1){
 const p=[],l=[],r=[];
 for(let j=0;j<=32;j++)p.push(fn(j/32));
 for(let j=0;j<=32;j++){
  const u=p[Math.max(j-1,0)],v=p[Math.min(j+1,32)],dx=v[0]-u[0],dy=v[1]-u[1],k=width(j/32)/Math.max(.01,Math.hypot(dx,dy));
  l.push([p[j][0]-dy*k,p[j][1]+dx*k]);r.push([p[j][0]+dy*k,p[j][1]-dx*k])
 }
 fill(poly(...l,...r.reverse()),tint,opacity)
}

// The highlight is the leading edge of the swing. It changes depth as it passes.
function silk(p,w,colors,a=1){
 const [a0,b0]=p(0),[a1,b1]=p(1);
 taper(p,w,gradient(a0,b0,a1,b1,...colors),a)
}
function scatter(x,y,r,q,n,top,low){
 for(let i=0;i<n;i++){
  const z=frac(q*(i%2+1)+hash(i*7+17)),a=sin(pi*z),k=hash(i*19+23);
  const sx=x+z*r,dy=(k-.5)*y*(.45+.55*a)+5*sin(6*z+i),sz=.45+hash(i+65)*1.1;
  glow(sx,dy,sz*4,sz*2.8,low,.55*a);
  taper(u=>[sx-u*sz*4,dy-u*(k-.5)*3],u=>sz*(1-u),top,a);
 }
}
function steel(){
 const cycle=t/.67,theta=cycle*tau+.57;
 const x=127+6*sin(theta),y=0;
 const orbit=(a,r,h,z=0)=>[x+r*cos(a),y+h*sin(a)-.114*r*cos(a)+z];
 const lead=orbit(theta,94,25);
 glow(122,2,109,37,'#cf2800',.27);
 // An ember-stained wake, thinning out at the microphone.
 for(let j=0;j<3;j++){
  const sweep=u=>[18+125*u,(j-1)*8*sin(pi*u)+sin(5*u-theta)*7*u];
  silk(sweep,u=>(j==1?5:2.1)*sin(pi*u),['#fe4d0100','#ff9d35','#b0090000'],.88);
 }
 scatter(29,74,195,cycle,19,'#ffe497','#ed5907');
 function orbitTrail(a,r,h,z,span,w,white,weight){
  const edge=u=>orbit(a-(1-u)*span,r*(.69+.31*u),h,z+(1-u)*7);
  const power=u=>Math.pow(u,1.66)*Math.pow(Math.max(0,1-u),.36)*2.6;
  const wid=u=>w*power(u)*(.72+.29*sin(a-span*(1-u)));
  const rim=u=>{const [px,py]=edge(u);return [px,py-wid(u)*.57]};
  taper(edge,u=>wid(u)*1.7,'#ff4d07',.097*weight);
  taper(edge,wid,'#ff861b',.58*weight);
  taper(rim,u=>.43*wid(u),white?'#ffecad':'#ffb546',weight);
  taper(rim,u=>.17*wid(u),white?'#fffdf2':'#ffe5ae',weight);
  const [px,py]=edge(.97);glow(px,py,14,6,'#ffa323',.5*weight)
 }
 // Two phases of the rotation, one further away and slightly above.
 orbitTrail(theta+pi-.15,81,22,-9,2.43,6.4,true,.77);
 orbitTrail(theta+pi-.44,88,24,-6,1.93,2.15,true,.77);
 orbitTrail(theta-1.12,62,19,11,2.42,3.6,false,.66);
 for(let j=0;j<9;j++){
  const z=frac(cycle+hash(j+42)),a=tau*z;
  const trail=u=>orbit(a-.83*(1-u),78+13*hash(31+j),24,16*(hash(j+2)-.5));
  taper(trail,u=>1.3*sin(pi*u),j%2?'#f83b09':'#ffd777',.69*Math.pow(sin(z*pi),.75))
 }
 // A few fine highlights split away from the wake.
 for(let j=0;j<24;j++){
  const u=frac(cycle+hash(31+j)),aa=theta-2.2*u,rr=92-38*u+11*hash(77+j);
  const [px,py]=orbit(aa,rr,26,9*hash(5*j)-4);
  glow(px,py,15,6,'#ff4600',.14*sin(pi*u));
  fill(oval(px,py,1+1.7*hash(j+61),.82,cos(aa)*.35),'#ffe799',sin(pi*u)*.8)
 }
 const d=sin(theta),k=.85+.15*d;
 orbitTrail(theta-.01,94,25,0,3.08,10.4,true,.95);
 orbitTrail(theta-.13,99,24,2,2.93,2.4,true,.95);
 // Foreshortened steel cutting face follows the tangent and arcs away again.
 const h=orbit(theta-.85,23,6),u=orbit(theta,94,25);
 const ang=Math.atan2(u[1]-h[1],u[0]-h[0]);
 const length=Math.hypot(h[0]-u[0],h[1]-u[1]);
 item(h[0],h[1],1,ang,()=>{
  c.scale(length/72,k*1.22);
  const blade=gradient(0,-7,0,7,'#ffd999','#fff9c0','#fff8f1','#7d90ae','#402839','#c36932');
  shape('M2 -5 L49 -6 L73 0 L48 6 L3 5 L-3 0Z',blade,'#582315',1.4);
  shape('M0 -1 L69 0 L45 1 L3 2Z','#6d4245');
  stroke3('M5 -4 L49 -5 L71 0','#fffadd',1.7);
  stroke3('M-20 0 L-5 0','#522225',6.4);
  stroke3('M-20 -1 L-5 -1','#ffb645',1.6);
  shape('M4 -14 L0 -5 L5 0 L0 5 L4 14 L-4 10 L-7 0 L-4 -10Z',gradient(0,-13,0,13,'#ffffb3','#ff921e','#6e240b','#ffb22a'),'#692819',1.1);
  gem(-1,0,5,'#a32208','#fffab1');
 },.85+.15*d);
 glow(...lead,20,8,'#ffd045',.81);flash(...lead,3.6+3*k,'#ffb610',.88);
 for(let j=0;j<5;j++){
  const a=theta-.2-.29*j,pt=orbit(a,94,26,4*sin(j+theta));
  glow(...pt,4,2.2,'#ffe9ac',.7);fill(oval(...pt,1.4,.8),'#fff8d3',.8)
 }
}



// Textures for a lightweight cloth renderer. The pole is a separate rigid layer.
function flag(pose,crest){
 const red=name==='Horde',ink=red?'#210f16':'#051937',shine=red?'#ffa447':'#fff7ad';
 const metal=gradient(32,0,45,0,'#482518','#f8b24c','#fff3ae','#c77b23','#52291b');
 if(pose===1){
   const iron=gradient(34,0,43,0,'#1c1521','#744431','#f6c895','#9b6348','#36212b');
   c.translate(2,0);
   shape('M35 -41 L41 -41 L41 50 L38 54 L35 50Z',red?iron:metal,'#180f1c',1.8);
   for(let j of [-33,-12,13,29,45]){
    shape('M33 '+(j-2)+'h11v5H33Z',metal,ink,1.45);
    stroke3('M34 '+(j-1)+'h9','#fff0ad',1);
   }
   if(red){
    shape('M38 -55 L47 -39 L42 -40 L40 -34 L36 -34 L34 -40 L29 -39Z',iron,ink,2);
    shape('M38 -53 L38 -39 L32 -41Z','#ffecc7');
    gem(38,-41,4.4,'#eb2210','#ffce6a');
   }else{
    shape('M38 -55 L46 -43 L38 -33 L30 -43Z',metal,ink,1.8);
    gem(38,-43,7,'#0460ba','#bcfbff');
    stroke3('M28 -42 Q29 -35 38 -35 Q47 -35 48 -42',shine,1.92);
   }
   return;
 }
 const shapeD=red?'M1 -34 H122 L128 -31 L149 -34 L155 -30 L186 -32 L178 -29 L159 -26 L176 -23 L116 -21 L133 -19 L128 -18 L162 -16 L151 -13 L185 -12 L175 -9 L159 -9 L163 -7 L130 -5 L124 -3 L110 -3 L139 -1 L154 -2 L146 1 L169 2 L181 6 L142 9 L154 11 L100 12 L126 15 L118 16 L157 16 L144 18 L178 24 L163 27 L134 26 L141 28 L118 28 L129 31 L150 30 L137 34 H94 L87 31 L80 34 H1Z':'M1 -34 H183 L177 -24 L183 -14 V14 L177 24 L183 34 H1Z';
 const cloth=P3(shapeD); if(red){for(const [x,y,w] of [[131,-12,12],[115,-14,4],[147,5,11],[112,6,7],[98,-7,5],[136,22,9],[100,20,5],[116,-28,7]]){cloth.moveTo(x-w,y);cloth.lineTo(x,y+1.8);cloth.lineTo(x+w,y-.6);cloth.lineTo(x,y-1.1);cloth.closePath()}}
 const dye=red?['#620908','#c60e12','#fa281a','#d70c0c','#81080a']:['#00215a','#084bbd','#146ee1','#0647b6','#001c53'];
 fill(cloth,gradient(0,-34,0,34,...dye));
 c.save();c.clip(cloth);
 for(let m=0;m<20;m++){
  const x=m*10;
  line(stroke([[x,-35],[x+33,34]]),red?'#600000':'#001652',.82,.13)
 }
 if(red){
  for(let s of [-1,1]){
   c.save();c.scale(1,s);
   shape('M1 33 H189 L169 28 L182 24 L133 26 L139 24 L10 27 L1 21Z','#430714');
   stroke3('M1 32 L167 31','#e68139',1.3);
   shape('M5 26 L5 8 L26 24 L17 22 L28 26Z','#f7842d');
   for(let k=0;k<6;k++)shape('M'+(120+5*k)+' '+(4+3*k)+'l42 -2 l-23 3Z','#610515',null,0,.53);
   c.restore()
  }
  // PadChat's red cloth carries the dark silhouette from its banner.
  item(83,0,.95,0,()=>{
    const d='M0 -28 L15 -20 L18 -21 L18 -16 L25 -8 L22 4 L14 12 L10 7 L15 0 L12 -8 L0 -17 L-12 -8 L-15 0 L-10 7 L-14 12 L-22 4 L-25 -8 L-18 -16 L-18 -21 L-15 -20 Z';
    shape(d,'#160c0f','#ff6c32',.86);
    shape('M0 -10 L9 -2 L6 8 L3 14 L0 29 L-3 14 L-6 8 L-9 -2Z','#160c0f','#ff6c32',.7);
    shape('M0 -5 L4 0 L0 6 L-4 0Z','#e81c11');
    shape('M-13 8 L-23 7 L-18 15 L-14 13 L-8 20Z M13 8 L23 7 L18 15 L14 13 L8 20Z','#160c0f');
  });
 }else{
  stroke3('M4 -31 H179 L173 -24 L179 -14 V14 L173 24 L179 31 H4Z','#ffd450',3.4);
  stroke3('M9 -26 H162 L167 -20 L171 -11 V11 L166 21 L162 26 H9Z','#ffdf7d',1);
  for(let s of [-1,1]){
   c.save();c.scale(1,s);
   shape('M5 4 L10 17 L36 30 L5 30Z M174 6 L171 27 L139 28 L164 19Z','#f7bd4a');
   stroke3('M15 20 L23 21 L32 26 M154 24 L164 20 L166 13','#fff5ba',1.5);
   c.restore();
  }
  // Use the lion already painted on the PadChat frame.
  c.save();c.translate(82,0);c.scale(.5,.5);
  const mask=P3('M0 -52 Q-24 -54 -42 -34 L-32 -32 L-45 -12 L-39 9 L-33 6 L-30 24 L-26 19 L-21 39 L-14 31 L0 54 L14 31 L21 39 L26 19 L30 24 L33 6 L39 9 L45 -12 L32 -32 L42 -34 Q24 -54 0 -52Z');
  fill(mask,'#072250');line(mask,'#ffa724',2);
  c.clip(mask);c.drawImage(crest,655,52,92,112,-46,-56,92,112);c.restore();
  for(let i of [28,138]){gem(i,0,5.7,'#c78120','#ffef94');stroke3('M'+(i-8)+' 0 h16','#ffe79c',1)}
 }
 for(let j=0;j<2700;j++)fill(oval(hash(3+j)*191,68*hash(12+j*7)-34,.55,.31),j%2?'#fff5cd':'#0b0b1a',.105);
 for(let j of [-29,0,29]){fill(oval(6,j,2.1,2.1),ink);line(oval(6,j,2.3,2.3),shine,1)}
 c.restore();
 line(cloth,red?'#2c0a11':'#160f27',1.7);
}
function glaive(pose){
 if(pose===32){
  // The centre of the cutting edge is (131,0). The entire crescent is one projectile.
  const blade=v=>[131-39*v*v,49*v];
  const band=w=>u=>w*Math.pow(sin(pi*u),.85);
  for(let i=0;i<3;i++){
   const fn=u=>{const [x,y]=blade(u*2-1);return [x-8*i*sin(pi*u),y]};
   taper(fn,band(17-3*i),'#19e642',.15);
   taper(fn,band(8-i*2),i===0?'#aaff12':'#13c436',.8-i*.18);
  }
  taper(u=>blade(2*u-1),band(4.7),'#edff70',1);
  taper(u=>[...blade(2*u-1)].map((v,i)=>i?v:v+2),band(2),'#fffff5');
  glow(131,0,12,38,'#cdff36',.68);
  for(let j=0;j<23;j++){
   let a=hash(j*2+97)*2-1,[x,y]=blade(a),w=hash(18+j);
   x-=w*44+5;
   taper(k=>[x-k*(8+w*15),y+a*k*6],k=>(1-k)*(1.45-w*.65),j%2?'#8dff41':'#35ef9c',.8*(1-w*.63));
   if(j%3===0)glow(x,y,5,3,'#aaff07',.73)
  }
  return
 }
 const p=pose/32, swing=ease(clamp(p/.17)),recover=ease(clamp((p-.2)/.58)),s=swing-recover;
 const center=65+14*s,h=1-4*sin(pi*s),ang=.52-.78*s;
 const trail=u=>[22+(center-22)*u,5*sin(pi*u)+h*u];
 glow(center,h,39,38,'#00c645',.47);
 silk(trail,u=>8*sin(pi*u),['#1ddd6b00','#76ff27','#00631e'],.7);
 glow(center+13,h,27,36,'#b1fc09',.37+.47*s);
 item(center,h,.90,ang,()=>{
  const iron=gradient(-13,-41,2,37,'#d6e2af','#717594','#38384e','#171c28','#705d75','#eaf0d8');
  const fel=gradient(1,-43,1,43,'#edffbf','#89ff0c','#199436','#bdff16','#f5ffbd');
  const edge='M-22 -43 Q30 -23 15 16 Q9 30 -22 43 Q-5 28 -5 19 L-13 22 L-5 8 L-9 0 L-5 -8 L-13 -22 L-5 -19 Q-6 -31 -22 -43Z';
  shape(edge,iron,'#071610',2.5);
  shape('M-20 -41 Q28 -21 14 16 Q8 29 -19 41 Q4 24 7 13 Q15 -14 -20 -41Z',fel);
  stroke3('M-18 -41 Q29 -20 14 16 Q9 30 -20 42','#dfffa8',2.25);
  for(let k of [-1,1]){
   c.save();c.scale(1,k);
   shape('M0 -10 L-4 -17 L2 -15 L-7 -30 Q8 -16 7 -8Z','#202134','#809397',.94);
   shape('M3 -10 L-2 -21 L5 -17Z','#b3ff24');
   c.restore();
  }
  shape('M-15 -1 L-4 -11 L10 -1 L-4 11Z','#281e38','#b3ae8a',1.72);
  gem(-3,0,7,'#29c216','#e1ff36');
  glow(-3,0,13,9,'#6ffc08',.72);
  glow(16,-4,9,21,'#86ff00',.76);stroke3('M-18 -41 Q29 -20 14 16 Q9 30 -20 42','#f7ffd6',1.2,.88);
 });
}


function cast(side){
 const energy=sqrt(vol),W=178*pow(vol,.8)+2,X=u=>19+W*u,tip=X(1),h=.22+.78*energy,sz=min(1,W/65)*(.58+.42*energy);
 const beat=frac(t*1.55),S=side*137,phase=t*4.3;
 c.globalCompositeOperation='source-over';
 function embers(color,n,w,up=false){
  c.save();c.globalCompositeOperation='lighter';
  for(let i=1;i<=n;i++){
   const u=frac(hash(i+S)+t*(.39+hash(i*13.7)*.55)),x=X(u),y=h*(w*(hash(i*7+S)-.5)+6*sin(6*u+i)-(up?u*16:0));
   const r=.45+hash(i*4+S),a=sin(pi*u);
   glow(x,y,3*r,2.5*r,color,.7*a);line(stroke([[x,y],[x+2*r,y-(up?2:0)]]),color,r,a)
  }c.restore()
 }
 function shaman(){
  // Chain jumps through charged points. The glow travels along the same path.
  c.globalCompositeOperation='lighter';const cap=1+vol*2.32,pts=[[18,0]];
  for(let j=1;j<=5;j++){
   let u=min(j,cap)/cap,d=sin(u*pi*.82),x=X(u),y=(11*cos(3*pi*u)+10*noise(S+3*u,t*2.8))*d*h+sin(u*5+S)*7*h;
   const [x0,y0]=pts[pts.length-1],zig=[ [x0,y0] ];
   const pixels=(x-x0),z=max(1,Math.round(pixels/8));
   for(let i=1;i<z;i++){
    let v=i/z;
    zig.push([mix(x0,x,v)+2.6*noise(i*8+S,t*6),mix(y0,y,v)+h*(noise(i*23+j*31+S,t*6)*6+3.5*sin(i*4+t*7))])
   }
   zig.push([x,y]);aura(stroke(zig),'#1676ff',2.8,.8);
   aura(stroke(zig),'#5bfbff',1.15,1);
   if(pixels>13)for(let f of [.3,.65]){
    const pt=zig[Math.floor(f*z)],a=(j%2?1:-1)*(f===.3?1:-1),dx=W*.18,dy=a*(17+13*abs(noise(j*34+f+S,t*4.3)))*h;
    const branch=[[...pt],[pt[0]+.29*dx,pt[1]+.58*dy],[pt[0]+.6*dx,pt[1]+.43*dy],[pt[0]+.71*dx,pt[1]+.72*dy],[pt[0]+dx,pt[1]+dy]];
    aura(stroke(branch),'#268fff',1.44,.95);
    line(stroke([branch[1],[pt[0]+.21*dx,pt[1]+.8*dy],[pt[0]+.46*dx,pt[1]+1.07*dy]]),'#5acbff',.8,.84)
   }
   const power=pow(max(0,cos(phase*2-u*4)),4);glow(x,y,16,15,'#1071fb',.97);
   glow(x,y,8,9,'#14cdff',.83);if(pixels>4){glow(x,y,5,5,'#4ceaff',.99);flash(x,y,2.9+4.6*power,'#50faff')}
   pts.push([x,y]);if(u>=1)break
  }
  embers('#69f2ff',13,47)
 }
 function chaos(){
  // Layer dim smoke and backlit tendrils behind a moving fel core.
  const u=.83+.15*sin(phase*1.38),x=X(u),y=sin(t*6+S)*4*h;
  const flow=(v,k)=>h*(9*sin(v*8-phase+k*.63)+6*cos(v*13-phase*1.6+k)+3*sin(k+7*v)-9*sin(v*pi));
  for(let j=0;j<43;j++){
   const p=frac(t*.46+hash(j*4.87+S)),r=(15+21*hash(j+14))*h,a=sin(pi*p);
   const aX=mix(x,19,p),aY=(flow(1-p,j*.78)-8*h*p)*a;
   glow(aX,aY,r*1.42,r,j%3===0?'#6211ad':'#30d33c',.66*a);
   glow(aX,aY+6,r,r*.82,'#071923',.54*a)
  }
  for(let j=0;j<19;j++){
   let p=new Path2D();
   for(let k=0;k<50;k++){
    let v=k/49,dx=sin(v*pi)*sin(v*12+phase+j*.24)*17;
    p.lineTo(mix(19,x,v)+dx*h,flow(v,j*.41)*sin(pi*v)+y*v)
   }
   line(p,gradient(20,0,x,0,'#40ff3900','#57e649','#adff22'),1.9+sin(j)*1.27,.28)
  }
  for(let j=0;j<8;j++){
   const v=frac(hash(j+S)+t*.53),r=sin(pi*v)*h*14;
   const z=new Path2D();
   for(let k=0;k<27;k++){
    const a=k/26,d=a*8.2+phase+j,rad=r*(1-a);
    z.lineTo(mix(x,19,v)+cos(d)*rad*1.4,flow(1-v,j)+sin(d)*rad)
   }
   line(z,'#50c83e',4,.14*sin(pi*v));line(z,'#bcff63',1,.31*sin(pi*v))
  }
  glow(x,y,40*sz,37*sz,'#46ff09',.94);glow(x-17*sz,y,40*sz,25*sz,'#75ff03',.8);
  c.save();c.translate(x,y);c.scale(sz,sz);
  for(let i=0;i<12;i++){
   const a=i*tau/12,j=sin(i*27+t*8),p=new Path2D();
   const v=cos(a)*16,q=sin(a)*16;
   p.moveTo(v,q);p.quadraticCurveTo(v-18,q+j*11,-42+14*j,q+sin(t*7+i)*9);p.quadraticCurveTo(-14,q+j*4,v-3,q-5);
   fill(p,gradient(-47,0,12,0,'#56ea0000','#7bec26','#dcff98'),.73)
  }
  const skull=new Path2D('M-10 -15 C-2 -22 13 -19 17 -10 L18 -2 14 1 18 6 13 9 14 15 6 14 3 10 -6 8 -10 1 -16 -2 -16 -10Z');
  fill(skull,gradient(-13,-15,10,12,'#427605','#dcff79','#aaff18','#34cb13'));line(skull,'#e8ffae',1);
  fill(new Path2D('M 4 -4 L 15 -7 Q 8 5 4 -4 M-3 -3 L-12 -7 Q -9 3 -3 -3 M10 2 L12 6 7 6Z'),'#0b2516');
  fill(new Path2D('M-2 -12 Q-15 -11 -25 -26 Q-21 -9 -10 -8Z'),'#291340');line(new Path2D('M -25 -26 Q-15 -11 -2 -12'),'#c6ff4b',1.38);
  line(stroke([[5,10],[7,12],[9,10],[11,12],[13,10]]),'#21572b',1.4);
  glow(10,-3,4,3,'#88ff2d',.78);c.restore()
 }
 function missiles(){
  const origin=24+5*h;
  glow(origin,0,32,31*h,'#9a29ff',.75);
  for(let j=0;j<2;j++){
   const k=j*2+1;
   line(oval(origin,0,7*h,h*(24+j*5)),'#c376ff',1.4,.78);
   for(let m=0;m<6;m++){
    const a=t*3.5*k/2+tau*m/6;fill(oval(origin+cos(a)*7*h,sin(a)*h*(24+j*5),1.3,1.3),'#fbcfff')
   }
  }
  for(let i=0;i<5;i++){
   const u=frac(i*.2+t*1.27),co=['#fa68ff','#787aff','#9445ff','#42d8ff','#cc76ff'][i];
   const at=v=>[X(v),h*(23*sin(v*5+i*2.4+side*1.3)*sin(v*2.74)+v*6*sin(i))];
   let [x,y]=at(u),a=clamp(7*u)*clamp((1-u)*10);
   c.save();c.globalAlpha*=a;
   trail(v=>at(max(0,u-(1-v)*.52)),4.4*energy,co);
   const pts=Array.from({length:13},(_,j)=>at(max(0,u-.27+j*.0225)));
   aura(stroke(pts),co,1.6,.88);glow(x,y,20*h,14*h,co,.95);
   c.translate(x,y);c.rotate(Math.atan2(y-pts[10][1],x-pts[10][0]));c.scale(sz,sz);
   fill(poly([10,0],[-6,-3.8],[-15,0],[-6,3.8]),gradient(-13,0,8,0,co,'#ffffff')); 
   line(stroke([[-12,0],[7,0]]),'#ffffff',1.7);c.restore()
  }
  embers('#f7bcff',21,48)
 }
 function breath(){
  c.save();c.globalCompositeOperation='lighter';
  glow(X(.5),0,W*.64,19*h,'#cf2109',.4);
  for(let i=0;i<39;i++){
   const u=frac(t*(.74+.14*hash(i))+hash(S+i*8.5)),x=X(u),y=h*u*((hash(i*34)-.55)*65+9*sin(phase+i)),r=(8+u*14)*h;
   glow(x,y,r*1.46,r,'#ec2f06',.53*sin(pi*u))
  }
  c.restore();
  for(let j=0;j<24;j++){
   let v=.45+.56*hash(j+4),d=hash(j+51)*2-1;
   let p=new Path2D(),pts=[];
   for(let q=0;q<=23;q++){
    let u=q/23,r=u*v;
    pts.push([X(r),h*(r*(30*d-6)+sin(pi*u)*((6+8*r)*noise(j*2+64,t*7-4*r))+6*r*sin(phase*2+9*r+j))])
   }
   p=stroke(pts);for(let i=23;i>=0;i--)p.lineTo(pts[i][0],pts[i][1]+h*sin(pi*i/23)*(4+7*hash(j)));
   fill(p,gradient(20,0,X(v),0,'#ffefb6','#ff9e24','#ff4005','#a8180800'),.42+.25*sin(j+t*4))
  }
  for(let i=-1;i<=1;i++)trail(u=>[X(.72*(1-u)),h*(1-u)*(i*10+6*sin(phase*2+i+u*4))],6*h,'#fff483',.8);
  glow(27,0,24,15,'#fffaae',.9);embers('#ffbb43',37,54,true)
 }
 function chi(){
  for(let j=0;j<2;j++){
   let z=j===0?'#1cf9ae':'#34bccc';
   function point(u){return [X(u),h*19*sin(6*u-phase*.66+j*pi)*sin(pi*u)]}
   const curve=stroke(Array.from({length:41},(_,i)=>point(i/40)));
   aura(curve,z,1.2,.42);
   for(let i=0;i<2;i++){
    const u=frac(i/2+t*.73+j*.25);
    let [x,y]=point(u),r=(9+3*sin(i*3+t*4))*sz,a=sin(pi*u);
    c.save();c.globalAlpha*=sqrt(a); 
    trail(v=>point(max(0,u+v*.32-.32)),3.2*h,z);
    glow(x,y,2.55*r,2.55*r,z,.61);fill(oval(x,y,r,r),gradient(x-r,y-r,x+r,y+r,'#baffce','#17eb99','#09726b','#003834'));line(oval(x,y,r,r),'#beffe5',.9);
    c.translate(x,y);c.rotate(t*5+u*7);
    let p=new Path2D();p.arc(0,0,r*.8,-pi/2,pi/2);p.bezierCurveTo(-r,0,r,0,0,-r*.8);fill(p,'#f9ffdd',.9);
    fill(oval(0,r*.46,r*.14,r*.14),'#0f6354');fill(oval(0,-r*.45,r*.14,r*.14),'#fffbd9');c.restore()
   }
  }
  
  embers('#85fede',12,41)
 }

 switch(name){
 case 'Shaman':shaman();break;
 case 'Warlock':chaos();break;
 case 'Mage':missiles();break;
 case 'Evoker':breath();break;
 case 'Monk':chi();break;
 default:other(side,207);break;
 }
}
function paint(side,power,time){
 const W=3+177*pow(power,.77),X=u=>19+u*W,tip=X(1),h=.22+.78*sqrt(power),sz=min(W/76,1)*(.65+.35*sqrt(power)),seed=side*53,
 tt=time*tau,cycle=frac(time*1.22),crown='#ffdc76',ivory='#fff8df',ink='#08111f';
 const shine=(x,y,r,a=1)=>flash(x,y,r,A,a);
 function motes(col,m,spread,style='dot'){
  c.save();c.globalCompositeOperation='lighter';
  for(let i=0;i<m;i++){
   const u=frac(hash(i+seed)+time*(.25+.7*hash(i*23+seed))),a=sin(pi*u),x=X(u),y=(spread*(hash(i*5+seed)-.5)+6*sin(u*6+i))*h,
    r=(.4+hash(i*11))*h;
   if(style==='glint'&&i%4===0){flash(x,y,3*r,col,a*.84);continue}
   glow(x,y,3*r,2*r,col,a*.7);line(stroke([[x,y],[x+(style==='flash'?6:1)*r,y-1]]),col,r,a*.9)
  }c.restore()
 }
 function wrath(){
  // Two mirrored throws. Spin around the balance point just below the head.
  const phase=tt*7/6,rot=phase-.36-.17*sin(phase-.36),
   x=X(.91),y=-9*h*sin(pi*.91*h)+2*h*sin(tt*.5),
   size=sz*1.09,flare=pow(max(0,cos(rot+.35)),6);
  const head=[x+size*7*sin(rot),y-size*7*cos(rot)];
  glow(x,y,51*size,43*size,'#ffad26',.48);
  glow(x*.6,0,.53*W,16*h,'#ff9b08',.3);
  // A narrow stream of light unspools behind the spinning hammer.
  for(let k=-1;k<=1;k++){
   const track=u=>[mix(18,x,u),y*u+h*sin(u*pi)*(k*10-4+4*sin(5*u-tt*1.5+k))];
   let tint=gradient(18,0,x,0,'#ffbe4200','#ffb424','#fff395','#ffecaf00');
   taper(track,u=>.45+(k===0?2.2:1.05)*sin(pi*u),tint,.72);
   line(curve3(track),gradient(18,0,x,0,'#ffdd8777','#fffcd6','#fff8bd00'),.8+.35*(k===0),.88);
   const u=frac(time*1.5+k/3),[px,py]=track(u);
   flash(px,py,(3.6-abs(k))*h,'#fff2a1',sin(u*pi));
  }
  motes('#ffdf72',16,38,'flash');
  item(x,y,size,rot,()=>{
   // Curved, tapering afterimages on the hammer's leading edge and pommel.
   for(let [ex,ey,len,w] of [[22,-16,3.45,4.4],[-22,-16,2.62,2.5],[0,33,2.74,1.9]]){
    const path=u=>{
     const theta=(u-1)*len,r=1-.18*(1-u);
     return [r*(ex*cos(theta)-ey*sin(theta)),r*(ey*cos(theta)+ex*sin(theta))]
    };
    taper(path,u=>w*u*(1.2-.24*u),'#ffad12',.56);
    taper(path,u=>w*.44*u*u,'#fff9b4',.98);
    for(let j=0;j<7;j++){
     const u=frac(j/7+time*.5),[px,py]=path(u),d=1.25-.12*u;
     glow(px*d,py*d,2.5,2.5,'#ffbd28',sin(pi*u)*.6);
     fill(oval(px*d,py*d,.86,.86),ivory,sin(pi*u)*.82);
    }
   }
   const lx=sin(rot+.64),ly=cos(rot+.64);
   const steel=gradient(-18*lx,-7-15*ly,18*lx,-7+15*ly,'#8199cc','#e4f6ff','#ffffff','#9eb9ea','#4a6089');
   const metal=gradient(-23*lx,-4-20*ly,23*lx,-4+20*ly,'#fffbce','#ffc545','#994912','#ffce55','#fffcd9','#dc8412');
   const outline='#432614';
   // Bound handle, flared pommel and a clear silhouette behind the enamel.
   shape('M-4 -3 H4 L3 26 L6 28 V32 L0 37 L-6 32 V28 L-3 26Z','#573228',outline,3);
   shape('M-3.3 -4 H3.3 L2.6 29 H-2.6Z','#492345','#ffd553',1.35);
   for(let k=0;k<5;k++)stroke3('M-2.7 '+(k*4+9)+' l5.4 -2.4','#e8ae48',1.44);
   shape('M-4 25 H4 L6 29 L5 32 L0 36 L-5 32 L-6 29Z',metal,ivory,1);
   gem(0,30,3.2,'#058aed','#ccfcff');
   shape('M-6 0 H6 V6 L0 10 L-6 6Z',metal,'#fff4af',1);
   const face='M-24 -16 L-20 -20 H-15 L-13 -17 H13 L15 -20 H20 L24 -16 V1 L20 5 H15 L13 2 H-13 L-15 5 H-20 L-24 1Z';
   shape(face,steel,outline,3.4);
   stroke3(face,'#ffdb6c',1.6);
   shape('M-14 -16 L-10 -12 H10 L14 -16Z','#ffffff',ivory,.8);
   shape('M-16 -2 H16 L14 2 H-14Z','#5d76a2');
   for(let s of [1,-1]){
    c.save();c.scale(s,1);
    shape('M13 -17 L16 -20 H20 L24 -16 V1 L20 5 H16 L13 2 L15 -1 V-14Z',metal,'#fffbd3',1.2);
    shape('M18 -18 L21 -15 V0 L18 3 L17 -1 V-14Z','#8d5316');
    stroke3('M20 -14 V-2','#ffeb7b',1.4);
    stroke3('M8 -11 L12 -13 M8 -8 L12 -9 M8 -5 L12 -5','#9d5a10',1.45);
    c.restore()
   }
   shape('M0 -22 L10 -8 L0 7 L-10 -8Z',metal,'#713d11',1.26);
   stroke3('M0 -21 L9 -8 L0 6 L-9 -8Z','#fff6bd',1.1);
   gem(0,-8,8.5,'#008bff','#e7ffff');glow(0,-8,7,8,'#33edff',.54);
   shine(20,-18,2.4+4.1*flare);shine(-20,3,1.6+3.6*(1-ly)*.5)
  });
  flash(head[0],head[1],size*(2.8+flare*4),'#dffaff',.8)
 }
 function heart(){
  glow(X(.52),0,W*.64,27*h,'#970a24',.54);
  const end=X(.87),bump=frac(time*1.26),pulse=.52+.48*sin(tt*1.26);
  const beat=u=>{let d=(u-.35-.25*bump);return (d<-.14||d>.2)?0: -29*Math.exp(-420*d*d)+18*Math.exp(-600*(d-.073)*(d-.073))+8*Math.exp(-900*(d+.07)*(d+.07))};
  const fn=u=>[mix(19,end,u),h*(beat(u)+1.4*sin(u*27-tt))];
  const p=curve3(fn,70);
  line(p,'#b71444',9,.31);aura(p,'#ff123d',2);
  for(let j=0;j<9;j++){
   let a=frac(time*.73+hash(j+seed)),x=X(.9*a),y=(8+sin(3*a+j)*14)*h,r=(1.5+2*hash(j))*h;
   item(x,y,r,.26,()=>shape('M0 -2 Q2 .4 .15 1.2 Q-1.75 1 0 -2','#ce032d','#ff5a63',.32),sin(pi*a))
  }
  const x=end,z=-.42+.15*sin(tt*1.26);
  glow(x,0,42*sz,37*sz,'#f90028',.63);
  item(x,0,sz,z,()=>{
   const iron=gradient(-10,0,10,0,'#ffd9e8','#99294c','#1b0b23','#863045','#fffafd');
   shape('M0 42 L-11 14 L-7 15 L-10 -11 L10 -11 L7 15 L11 14Z',iron,'#ff3347',1);
   shape('M0 34 L-4 -9 L4 -9Z','#ff233a');
   shape('M-3 -13 L-2 -31 L2 -31 L3 -13Z','#3d1b33','#bc6071',1.6);
   gem(0,-32,6,'#ff1030','#ffcabd');
   shape('M-22 -5 L-13 -20 L-9 -17 L-2 -16 L0 -22 L2 -16 L9 -17 L13 -20 L22 -5 L11 -10 L0 -3 L-11 -10Z',iron,'#ffc4b7');
   for(let i=0;i<3;i++)stroke3('M-3 '+(2+i*7)+' l5 -3 l-2 5','#fff0db',1.22);
   gem(0,-12,9,'#e20c18','#ffe7bf');shine(0,-12,5+2*pulse);
  });
  for(let i=0;i<2;i++){
   let z=frac(bump+i*.5);
   line(arc(x-10,0,47*z*sz,40*z*sz,-1.4,1.52),'#ff4261',1.7,(1-z)*.83)
  }
 }
function roots(cxt,u){
  c=cxt;
  const time=u*3, tt=time*tau,side=1,power=.65;
  const range=(lo,hi,p=u)=>ease(clamp((p-lo)/(hi-lo)));
  const catchAt=range(.49,.64),tug=range(.65,.8),tension=range(.49,.69)*.9+.1*power;
  const close=1-.24*tension;
  const brake=range(.79,.90);
  const endX=170-18*tug+2*brake,endY=-10+22*tug-4*brake;
  const wispPoint=f=>{
   const p=clamp((f+.09)/.6);
   return [mix(42,endX,ease(p))+sin(15*p)*8*(1-p)+1.7*sin(tt*4)*(1-catchAt),
    mix(-8,endY,p)+17*sin(tau*p*1.55+.32)*sin(pi*p)+2.5*sin(tt*2)*(1-catchAt)]
  };
  const point=wispPoint(u);
  c.save();c.translate(9,4);
  function shoot(keys,progress,radius,seed,kind=0,sprouts=[],lit=true){
   const g=clamp(progress);if(g<.003)return;
   const segments=keys.length-1;
   function coord(a){
    const idx=clamp(a)*segments,i=min(segments-1,Math.floor(idx)),f=idx-i;
    const l=keys[max(0,i-1)],b=keys[i],d=keys[i+1],e=keys[min(i+2,segments)];
    return b.map((v,j)=>v+.5*f*(d[j]-l[j]+f*(2*l[j]-5*v+4*d[j]-e[j]+f*(3*(v-d[j])+e[j]-l[j]))))
   }
   const steps=segments*10,count=Math.ceil(steps*g),path=[];
   for(let j=0;j<=count;j++){
    const q=min(g,j/steps),[x,y]=coord(q),[x1,y1]=coord(q-.002),[x2,y2]=coord(q+.002);
    const len=Math.hypot(x2-x1,y2-y1)||1,nx=(y1-y2)/len,ny=(x2-x1)/len;
    const phase=q*segments,d=radius*(1-.47*q)*pow(1-q*.99,.23)*min(1,pow((g-q)*segments*.97,.74));
    const bump=1+.046*sin(10*phase+seed)+.091*sin(4.5*phase-seed)+.014*sin(23*phase);
    const w=d*bump*(.97+.055*power);
    const rough=.27*sin(phase*7+seed)+.14*sin(phase*15);
    path.push([x+nx*rough,y+ny*rough,nx,ny,w,phase]);
   }
   const at=(i,offset)=>{
    const [x,y,nx,ny,r,p]=path[i];
    if(typeof offset==='function')offset=offset(p);
    return [x+nx*r*offset,y+ny*r*offset];
   }
   function band(top,bot,color,a=1){
    const p=new Path2D();p.moveTo(...at(0,top));for(let j=1;j<=count;j++)p.lineTo(...at(j,top));
    for(let j=count;j>=0;j--)p.lineTo(...at(j,bot));p.closePath();fill(p,color,a)
   }
   const shade=kind===1?['#0b2018','#273d14','#577223','#8fb62d','#def480']:
    kind===2?['#1c190f','#3a291a','#634425','#95713c','#d2b56a']:
    ['#1c170f','#422319','#86502b','#bc8645','#f3cb7b'];
   const sh=p=>.15*sin(p*5+seed)+.18*cos(p*2.4+seed);
   band(-1.19,1.18,shade[0]);band(-1,1,shade[1]);
   band(-.96,p=>.58+sh(p),shade[2]);band(p=>-.91+sh(p)*.35,p=>-.29+sh(p),shade[3]);
   band(p=>-.88+.11*sin(p*5+seed),p=>-.71+sh(p)*.42,shade[4],.93);
   if(radius>=3.1){
    band(p=>-.59+sh(p)*.38,p=>-.54+sh(p)*.44,shade[4],.69);
    band(p=>-.18+sh(p),p=>-.07+sh(p),shade[3],.65);
    band(p=>sh(p)*.55+.04*sin(p*9),p=>sh(p)*.55+.09+.09*sin(p*9),shade[1],.92);
    band(p=>.32+sh(p),p=>.45+sh(p),shade[3],.9);
    band(p=>.88+.04*sin(p*9),.97,'#6da43c',.55);
    for(let j=2;j<count-1;j+=3){
     const [x,y,nx,ny,r,p]=path[j];
     if(r<1.7)continue;
     const s=hash(j*seed+1)*.89;
     line(stroke([at(j-1,s-.98),at(j,s-.79),at(j+1,s-.83)]),shade[4],.58,.58);
     line(stroke([at(j-1,.77-s),at(j,.71-s)]),shade[0],.72,.74)
    }
   }
   // New shoots are revealed from their actual junctions with the mature wood.
   for(const [where,angle,size] of sprouts){
    const leaf=range(where,where+.107,g);
    if(!leaf)continue;
    let [x,y]=coord(where);
    item(x,y,size*leaf,angle+.16*sin(tt+seed+where*9)+.65*(1-leaf),()=>{
     shape('M0 0 Q2 -6 7 -7 L6 -5 Q12 -9 18 -9 Q17 -3 12 0 L13 -2 Q9 4 0 0Z',gradient(6,3,4,-8,'#17431f','#529f23','#d3f65d'),'#152c14',.95);
     stroke3('M0 0 Q9 -1 17 -8 M8 -3 L9 -5','#d5ff84',.85);
     stroke3('M2 -3 Q4 -6 7 -7 M9 -6 Q12 -8 17 -9','#b4f047',.75)
    })
   }
   if(lit&&g<1){
    const [px,py]=path[count];const alpha=clamp((1-g)*9)*clamp(g*7);
    glow(px,py,13,12,'#8fe846',.72*alpha);
    const tip=new Path2D();tip.moveTo(...at(max(0,count-6),-.46));
    for(let j=max(0,count-5);j<=count;j++)tip.lineTo(...at(j,-.56));
    line(tip,'#d0ff7b',1.15,alpha);
    for(let j=0;j<4;j++){
     const f=frac(time*2+j*.25),a=j*2.4+seed,dx=cos(a)*f*12,dy=sin(a)*f*11;
     fill(oval(px+dx,py+dy,1-f,1-f),'#e4ff83',alpha*(1-f))
    }
   }
  }
  function bind(x,y,z=1){return [endX+close*x,endY+y*close*z]}
  const twig=(keys,a,b,r,id,sprouts=[])=>shoot(keys,(u-a)/(b-a),r,id,1,sprouts,false);
  const curl=side*(2+sin(tt*.5));
  // Branches race from the microphone. Their bases stay fixed through the grab.
  const reachA=clamp(u/.67),reachB=clamp((u-.082)/.59);
  glow(85*min(1,reachA*1.85),0,98*min(1,reachA*1.9),36,'#68bb16',.13+power*.18);
  shoot([[0,1],[17,4],[33,-1],[46,-10+curl],[65,-9],[79,0],[98,9],[110,5],bind(-39,6),bind(-27,-9),bind(-28,-23),bind(-17,-34),bind(6,-34),bind(17,-22),bind(14,-11)],
    reachA,7.1,17,2,[[.22,-1.12,.86],[.24,-.4,.49],[.54,-1,.93],[.82,-1.68,.88]]);
  twig([[33,-1],[46,-9],[54,-22],[63,-26],[74,-22],[76,-15],[70,-11]],.158,.34,3.2,3,[[.48,-1.04,.85],[.64,-.36,.64]]);
  twig([[95,8],[113,1],[123,-11],[130,-19],[139,-25],[148,-25]],.305,.51,3.1,7,[[.45,-1.25,.77]]);
  // This hook reaches beyond the quarry and curves back towards it.
  shoot([[0,1],[24,2],[41,11],[62,17],[78,12-curl],[93,-2],[108,-4],[125,4],
     bind(-27,20),bind(-9,31),bind(12,30),bind(33,17),bind(37,-6+curl),bind(30,-24+curl),bind(15,-29),bind(4,-21),bind(4,-13)],
    reachB,8.9,44,0,[[.21,1.52,.82],[.247,.98,.76],[.424,-1.07,.75],[.59,.99,.61],[.70,.36,.82],[.821,-.97,.76]]);
  twig([[49,13],[59,22],[73,27],[91,25],[101,16],[108,16]],.25,.414,3.8,12,[[.39,1.05,.52],[.76,.26,.73]]);
  twig([bind(32,16),bind(45,9),bind(51,-5),bind(46,-15),bind(39,-15)],.534,.682,3.6,3,[[.44,-.5,.79],[.50,.51,.71]]);
  shoot([[0,3],[16,8],[31,7],[52,-3],[69,-5],[80,6],[94,13],[109,10],[117,0],[110,-12],[96,-16],[90,-24],[96,-31],[103,-27]],
    (u-.055)/.5,4.15,22,1,[[.29,-.6,.76],[.49,.95,.87],[.69,-.58,.9],[.858,-1.87,.65]]);
  if(u>.17)twig([[21,7],[31,16],[43,16],[49,12],[52,8]],.17,.26,2.4,11,[[.31,1.52,.78]]);
  const [gx,gy]=point,hit=sin(pi*range(.58,.755));
  // A bright escaping mote gives the two separate grabs a visible centre.
  for(let i=0;i<13;i++){
   const f=i/13,z=wispPoint(u-.09*f);
   glow(z[0],z[1],7-4*f,6-4*f,'#ffe369',.46*(1-f)*(1-catchAt))
  }
  glow(gx,gy,33+hit*13,34+hit*11,'#f89107',.53+.25*power);
  glow(gx,gy,17,18,'#ffdb1c',.91);
  item(gx,gy,(.92+.08*sin(tt*3))*(1-.28*tug),0,()=>{
   for(let d of [-1,1]){
    item(0,0,1,d*(.88+.27*sin(tt*6))*(1-.46*catchAt),()=>{
     shape('M0 -3 Q-9 -15 0 -22 Q8 -15 0 -3Z',gradient(0,-21,0,-5,'#fffbdc','#ffdf6f99','#ff933e00'),'#fff7b7',.7,.8);
     stroke3('M0 -4 L0 -17','#fffba2',.91)
    })
   }
   fill(oval(0,0,6.7,8.1),'#ffb221');glow(0,0,10,12,'#fff975',1);
   fill(oval(0,0,4.45,5.8),'#fffdeb');flash(0,-2,4,'#fff9a4',.88)
  });
  // A second, nearer coil passes in front, pins the light, then drags it down.
  shoot([[94,12],[110,11],[123,2],bind(-35,-3),bind(-29,12),bind(-14,15),bind(5,10),bind(20,3),bind(22,-11),bind(14,-14),bind(11,-8)],
     (u-.395)/.29,6.5,11,0,[[.33,-1.9,.75],[.55,.95,.74],[.735,-.2,.73]]);
  shoot([bind(29,19),bind(24,10),bind(18,2),bind(3,-6.5),bind(-12,-13),bind(-23,-11),bind(-26,0),bind(-18,5),bind(-7,3)],
    (u-.521)/.195,5.3,6,1,[[.66,-1.92,.85],[.74,-2.44,.65]]);
  if(hit>0){
   glow(gx,gy,38,30,'#cef74e',hit*.57);
   for(let j=0;j<15;j++){
    const a=j*2.4,d=(12+range(.58,.755)*(16+hash(j)*14));
    line(stroke([[gx+d*cos(a),gy+d*sin(a)],[gx+(d+4)*cos(a),gy+(d+4)*sin(a)]]),'#e7ff97',1.28,hit)
   }
  }
  for(let j=0;j<10;j++){
   const d=frac(time*.5+hash(j)),x=13+135*hash(j+9),y=14-49*d;
   if(x<min(u*357,155))glow(x,y,2,2.7,'#ceff4a',sin(pi*d)*.78)
  }
  c.restore()
 }

 function cube(x,y,r,a,b,twist){
  item(x,y,r,twist,()=>{
   const basis=[[cos(a),sin(b)*sin(a),-cos(b)*sin(a)],[0,cos(b),sin(b)],[sin(a),-sin(b)*cos(a),cos(b)*cos(a)]];
   const add=(p,q,k)=>p.map((v,i)=>v+q[i]*k);
   const arr=[1,2,3];let faces=[];
   for(let i=0;i<3;i++){
    let norm=basis[i],sg=norm[2]>0?1:-1,center=norm.map(x=>x*sg);
    if(center[2]<.035)continue;
    const pos=(u,v)=>{let q=add(add(center,basis[(i+1)%3],u),basis[(i+2)%3],v);let w=16/(1-.06*q[2]);return [q[0]*w,q[1]*w]};
    let spots=sg===1?arr[i]:7-arr[i];
    const panel=poly(pos(-1,-1),pos(1,-1),pos(1,1),pos(-1,1)),light=.38+.58*center[2]-.24*center[1];
    fill(panel,gradient(0,-20,6,19,'#ffea9a','#e69827','#8c441a'));fill(panel,'#170b1a',1-light);
    line(panel,'#ffea8e',1.85);
    fill(poly(pos(-.83,-.83),pos(.83,-.83),pos(.83,.83),pos(-.83,.83)),'#16111f',.89);
    let spotsToDraw=[];if(spots%2)spotsToDraw.push([0,0]);
    if(spots>=2)spotsToDraw.push([-.47,-.47],[.47,.47]);
    if(spots>=4)spotsToDraw.push([-.47,.47],[.47,-.47]);
    if(spots===6)spotsToDraw.push([-.47,0],[.47,0]);
    for(let [u,v] of spotsToDraw){
     fill(curve3(f=>pos(u+.165*cos(f*tau),v+.165*sin(f*tau)),14),spots===1?'#fffbe5':'#ffdd57')
    }
   }
  })
 }
 function bones(){
  const q=frac(time*.92),x=X(.84),bounce=abs(sin(pi*q)),y=h*(9-18*bounce);
  const p=u=>[X(u),h*(9-16*abs(sin(pi*u*1.25+tt*.92)))];
  glow(x,y,37*sz,29*sz,'#d88509',.53);taper(p,u=>4*sin(pi*u),'#ffb600',.42);
  for(let i=0;i<3;i++){
   line(curve3(u=>[X(.83*u),y*u+(4-i*4-7*sin(time*7))*sin(u*pi)]),crown,1,.79-i*.2)
  }
  if(vol>.22)cube(X(.38),-y*.7,.62*sz,tt*.38,tt*.72,tt*.28);
  cube(x,y,1.11*sz,tt*.58,tt*.39,-.39*sin(tt*.92));motes('#ffcb22',21,55,'glint')
 }

 // One double-suspension stride. Coordinates are local to the moving ground.
 // Pelvis and rib cage rise independently. The opposite legs arrive one beat earlier.
 function wolf(px,py,k,phase,opacity,back){
  function pose(keys,at=phase){
   const u=frac(at)*keys.length,i=Math.floor(u),f=u-i;
   const a=keys[(i+keys.length-1)%keys.length],b=keys[i],d=keys[(i+1)%keys.length],e=keys[(i+2)%keys.length];
   return b.map((v,n)=>v+.5*f*(d[n]-a[n]+f*(2*a[n]-5*v+4*d[n]-e[n]+f*(3*(v-d[n])+e[n]-a[n]))))
  }
  const [hx,hy,sx,sy,arch,nod]=pose([
   [-26,-6,24,-6,-1,0],[-26,-5,24,-2,-1,.05],[-25,-6,23,3,1,.12],
   [-21,-6,21,5,4,.15],[-17,-6,18,3,7,.12],[-14,-5,17,-2,10,.06],
   [-14,0,16,-6,9,-.02],[-17,4,18,-6,6,-.04],[-21,5,20,-5,4,-.08],
   [-24,2,22,-7,2,-.11],[-25,-3,23,-9,0,-.06],[-26,-6,24,-9,-1,-.02]
  ]);
  // Elbow, wrist, toe pad and pastern angle. The flat section is the planted paw.
  const front=[
   [39,0,57,6,68,8,-.03],[37,6,55,17,65,22,.28],[32,14,47,29,54,38,.18],
   [20,19,24,34,30,40,0],[9,15,2,30,5,40,.1],
   [4,10,-5,24,-10,32,1.29],[6,7,0,21,-8,26,1.94],
   [9,8,12,24,4,28,2.02],[16,10,27,23,19,30,1.96],
   [25,9,40,18,36,28,1.6],[33,4,51,12,53,22,1.08],[38,1,56,5,64,11,.38]
  ];
  // Stifle, hock, pad and foot angle. Push from the rear, then fold under the belly.
  const rear=[
   [-38,1,-57,4,-70,10,2.65],[-36,3,-55,8,-66,17,2.35],
   [-29,7,-47,11,-55,23,2.02],[-18,9,-34,11,-38,26,1.31],
   [-7,8,-20,16,-17,31,1.38],[0,5,-10,18,0,30,.7],
   [2,8,-6,22,10,31,.12],[0,14,-8,29,6,40,0],
   [-10,19,-25,28,-18,40,0],[-25,19,-41,28,-43,39,.92],
   [-35,11,-54,19,-63,30,2.01],[-38,3,-57,8,-71,16,2.53]
  ];
  const frost='#cbffed',rim='#72ffca',night='#062232',foam='#b3ffe0',mid='#238e80';
  item(px,py,k,0,()=>{
   const light=gradient(-6,-21,0,13,'#efffe2','#75f5b7','#199681','#0d485a','#05273d');
   const land=41;
   glow(0,land,82,5,'#081426',.93);glow(0,land+1,78,3,'#58ffb3',.14+.1*cos(phase*tau*2+2.6));
   function paw(x,y,r,near,fore){
    item(x,y,1,r,()=>{
     const pad=near?gradient(0,-4,0,3,'#7fd5aa','#aef4c1','#4a917d'):'#24776f';
     shape('M-4 -3 Q-1 -4 1 -3 Q6 -3 6.5 1 Q6 2.5 3 2.5 L-2 2.5 Q-5 2 -4 -3Z',pad,near?rim:'#388578',.6);
     stroke3('M-3 2 Q2 3 6 2 M4 2 Q4 -1 3 -1 M1 2 L.5 0',night,.85,.87)
    })
   }
   function leg(fore,near){
    const at=phase+(near?0:1.12/12),[j,l,a,b,x,y,r]=pose(fore?front:rear,at);
    const bx=fore?sx:hx,by=fore?sy:hy;
    const solid=near?gradient(bx,by-6,j,l+5,'#209281','#175461','#399581'):'#144353';
    const edge=near?'#85dfb8':'#26716e';
    function section(x1,y1,x2,y2,r1,r2,col){
     const dx=x2-x1,dy=y2-y1,d=Math.hypot(dx,dy);
     item(x1,y1,1,Math.atan2(dy,dx),()=>{
      const path=new Path2D();
      path.moveTo(-1,-r1);path.quadraticCurveTo(d*.47,-r1*.65,d,-r2);
      path.quadraticCurveTo(d+r2*1.64,0,d,r2);path.quadraticCurveTo(d*.46,r1*.87,-1,r1);
      path.bezierCurveTo(-r1*1.38,r1,-r1*1.38,-r1,-1,-r1);path.closePath();
      fill(path,col);line(path,edge,.52,.9)
     })
    }
    section(a,b,x,y-1,2.68,2.34,near?'#77b99d':'#215e65');
    paw(x,y,r,near,fore);
    section(j,l,a,b,fore?4:4.6,2.68,near?'#338178':'#184f54');
    // The thigh and shoulder slide under the animal's coat.
    const rad=fore?8.3:10.4;
    const p=new Path2D();p.moveTo(bx-rad,by-2);
    p.bezierCurveTo(bx-rad-1,by+8,j-6,l-5,j-4.5,l+1);
    p.quadraticCurveTo(j,l+7,j+4.3,l+1);
    p.bezierCurveTo(j+6,l-5,bx+rad+1,by+6,bx+rad,by-2);
    p.bezierCurveTo(bx+rad,by-rad*1.39,bx-rad,by-rad*1.39,bx-rad,by-2);p.closePath();
    fill(p,solid);if(!near)line(p,edge,.5);
    if(near){
     const edgePath=new Path2D();edgePath.moveTo(bx+rad,by-2);edgePath.quadraticCurveTo(bx+rad,by+4,j+3.5,l);edgePath.lineTo(a+1.5,b-.2);
     line(edgePath,'#afffca',1,.83);const hair=curve3(u=>[mix(bx+3,j+1,u)+1.6*sin(pi*u),mix(by,l,u)]);line(hair,'#7beab6',1.4,.64);
     const shadow=new Path2D();shadow.moveTo(bx-rad+1,by);shadow.quadraticCurveTo(bx-rad+1,by+5,j-3,l);line(shadow,'#073442',1.4,.8);
    }
    if(y>36){glow(x,land,12,2.2,'#bdffb1',(y-36)/5)}
   }
   leg(false,false);leg(true,false);
   const tail=phase*tau,swish=6*sin(tail-.75)+3*sin(2*tail),wave=6*sin(tail-1.75)-2;
   item(hx-4,hy-4,1,0,()=>{
    const tx=-53+3*sin(tail),ty=swish+wave+9;
    const body='M3 -7 C-16 -12 -26 '+(swish-2)+' '+tx+' '+ty+' Q-47 '+(ty+4)+' -40 '+(ty+4)+' L-44 '+(ty+6)+' Q-28 '+(swish+17)+' -18 '+(swish+8)+' L-22 '+(swish+13)+' Q-9 9 4 4Z';
    shape(body,gradient(-15,-6,-25,16,'#69db9e','#176764','#092e40'),rim,1.1);
    shape('M-18 '+swish+' Q-35 '+(swish+7)+' '+tx+' '+ty+' Q-45 '+(ty+4)+' -40 '+(ty+4)+' L-44 '+(ty+6)+' Q-36 '+(ty+5)+' -27 '+(swish+8)+' L-34 '+(swish+9)+'Z','#aef4d1');
    stroke3('M0 -6 Q-16 -10 -28 '+(swish+4),frost,1.25);
    stroke3('M-14 -1 L-26 '+(swish+4)+' M-15 2 L-21 '+(swish+5)+' M-36 '+(swish+8)+' L-43 '+ty,foam,.8,.85);
   });
   const top=(hy+sy)*.5-14-arch,belly=(hy+sy)*.5+6-arch*.36;
   const torso=new Path2D();
   torso.moveTo(hx-12,hy+1);
   torso.bezierCurveTo(hx-16,hy-12,hx-7,hy-17,hx+2,hy-16);
   torso.bezierCurveTo(hx+11,top,sx-15,top,sx-6,sy-18);
   torso.bezierCurveTo(sx+19,sy-28,sx+22,sy+9,sx+3,sy+12);
   torso.bezierCurveTo(sx-9,sy+14,sx-13,belly,hx+14,belly);
   torso.quadraticCurveTo(hx-5,hy+12,hx-12,hy+1);torso.closePath();
   fill(torso,light);line(torso,rim,1.14);
   const saddle=new Path2D();saddle.moveTo(hx-11,hy-3);
   saddle.bezierCurveTo(hx-3,hy-20,0,top+9,sx+4,sy-19);
   saddle.lineTo(sx-9,sy-5);saddle.lineTo(sx-8,sy-9);
   saddle.quadraticCurveTo(1,top+17,hx+11,hy-7);saddle.lineTo(hx+16,hy-1);saddle.quadraticCurveTo(hx+3,hy-11,hx-11,hy-3);fill(saddle,'#104457',.92);
   const bellyPath=new Path2D();bellyPath.moveTo(hx+6,hy+3);bellyPath.bezierCurveTo(hx+19,belly-5,sx-13,belly+4,sx,sy+6);line(bellyPath,'#91d8a5',2.3,.85);
   for(let i=0;i<6;i++){
    const z=i/6,ox=mix(hx+10,sx-8,z),oy=mix(hy-7,sy-9,z)-arch*.7;
    const sliver='M'+ox+' '+oy+' l-9 '+(2+i%3)+' l5 -3 l-1 2Z';
    shape(sliver,'#69d39f',null,1,.64);
    stroke3('M'+(ox+1)+' '+(oy+6)+' l-5 3','#93deaa',.68,.65)
   }
   leg(false,true);leg(true,true);
   item(hx,hy,1,.32*cos(tail),()=>{
    shape('M-12 -5 Q-5 -17 8 -11 L4 -11 L11 -5 L5 -7 L9 -1 Q1 -8 -5 2 L-4 -4 L-11 2Z',gradient(0,-14,1,2,foam,mid,'#0c5361'));
    stroke3('M-11 -5 Q-4 -13 2 -12',frost,.92);stroke3('M-7 -7 L-3 -9 M0 -9 L6 -6 M3 -6 L6 -3',foam,.9,.7)
   });
   // The neck absorbs the shoulder movement so the hunter keeps its gaze level.
   item(sx,sy*.69-3,1,nod,()=>{
    shape('M-18 -11 L-8 -19 L-13 -18 Q-1 -26 10 -24 L20 -27 L31 -13 L18 2 L21 3 L11 11 L13 6 L3 12 L4 4 L-6 9 L-2 1 L-15 2 L-7 -5 L-20 -3 L-12 -10Z',gradient(4,-22,9,9,'#b2ffd5','#258d7b','#113452','#0a3941'),rim,.84);
    shape('M-16 -12 Q4 -24 16 -24 L4 -14 L8 -15 L-5 -6 L-2 -12 L-13 -8 L-7 -13Z','#47b69b');
    shape('M4 -15 L-4 -3 L5 -6 L1 4 L10 -1 L9 6 L21 -1 L34 -12 L21 -16Z',gradient(11,-13,15,5,'#efffd4','#94efbd','#1e777a'));
    shape('M13 -19 L9 -32 L25 -23 L30 -21 L37 -15 L48 -13 Q50 -11 47 -7 L41 -5 L34 -4 L27 0 L15 0 L19 -6 L9 -5 L14 -10 L6 -9Z','#2b9180',rim,1);
    shape('M22 -21 L19 -32 L29 -23Z','#143a49',rim,.95);
    shape('M10 -20 L7 -32 L21 -23 Q31 -24 36 -16 L48 -13 L45 -9 L35 -8 L24 -10 L17 -7 L19 -13 L7 -11 L13 -17 L6 -16Z',gradient(12,-28,17,-9,'#d9ffd8','#52c9a1','#114558','#05263c'),frost,1.05);
    shape('M10 -29 L13 -20 L18 -22Z','#113c4a');
    shape('M43 -10 Q38 -6 29 -8 Q33 -2 42 -1 L46 -5 L46 -10Z','#061528');
    shape('M14 -3 l-7 9 4 -2 -1 4 7 -5 -4 7 10 -9 4 -5Z','#70bda7');
    shape('M20 -14 L27 -15 L34 -13 L45 -12 L44 -9 L31 -9 L26 -6 L30 -6 L17 1 L20 -6 L10 -4Z','#d7ffdd');
    shape('M32 -6 Q39 -3 46 -5 L42 -1 L35 -1Z','#8ce3bd');
    shape('M41 -9 L39 -6 L38 -9Z',ivory);
    shape('M44 -14 L49 -13 Q49 -9 45 -9 L43 -11Z','#061522');
    shape('M23 -20 L32 -16 L29 -13 L24 -15 L26 -16Z','#03182e');
    stroke3('M24 -18 L30 -16','#ffdf5b',1.85);glow(28,-16,6,4,'#ffee5f',.7);
    fill(oval(28,-16.64,.94,.94),'#fffed4');
    stroke3('M17 -8 L24 -12 M21 -8 L23 -10 M-1 -9 L5 -13 M3 -5 L7 -10 M6 -3 L9 -7 M-5 -18 L-10 -16 M-5 -6 L-12 -6 M1 1 L-3 5 M29 -23 L33 -20','#efffee',.83,.8);
    stroke3('M35 -12 l-2 1 M37 -11 l-2 1 M33 -8 l-2 1 M26 -9 l-6 3 M9 -14 l-7 5','#185159',.7,.8);
    stroke3('M14 -20 L17 -19 L13 -18 L19 -18','#6bc6a1',1);
    stroke3('M21 -22 Q29 -23 33 -19 M37 -14 L42 -13',frost,1);
    stroke3('M7 -22 L-2 -18 M6 -19 L0 -13 M-10 -12 L-4 -14','#b7ffdc',1.2,.83)
   });
  },opacity)
 }
 function pack(){
  const q=time*2+.74+side*.012;
  const run={fade:1,loud:power};
  const r=sqrt(run.loud),size=(.72+.31*r),x=96+56*r;
  const y=-1;
  const ground=y+41*size;
  c.save();c.globalAlpha*=run.fade;
  const tint=gradient(18,0,x+60,0,'#19c6b700','#1affe6','#5fb39700');
  glow(x,-3,90*size,37*size,'#15e299',.22+.39*power);
  glow(x-6,ground,122*size,7*size,'#27d496',.48);
  line(stroke([[20,ground],[x+70,ground]]),tint,1.7,.62);
  for(let i=0;i<10;i++){
   const u=frac(hash(i)+time*1.5),yy=(hash(i*11)-.5)*40+4*cos(8*u+i);
   const pt=v=>[21+v*(x-21),yy*v+1.4*sin(7*v+tt)];
   line(curve3(pt),gradient(21,0,x,0,'#66facf22','#49deb89e','#5bf1bd00'),i%3===0?1.34:.78,.4+.4*power);
   const [ex,ey]=pt(u);glow(ex,ey,6,1.4,'#bfffd9',sin(pi*u)*.67)
  }
  const other=ease(clamp((r-.43)/.38));
  if(other>0){
   const pen=c;
   if(!wolfTrail){const cv=document.createElement('canvas');cv.width=360;cv.height=230;wolfTrail=cv.getContext('2d')}
   c=wolfTrail;c.setTransform(3,0,0,3,-36,156);c.clearRect(12,-52,120,77);c.lineCap='round';c.lineJoin='round';
   wolf(69,-21,size*.51,q+.36,1,true);
   c=pen;c.save();c.globalAlpha*=.61*other;c.drawImage(wolfTrail.canvas,12,-52,120,230/3);c.restore()
  }
  wolf(x,y,size,q,1,false);
  for(let beat of [.29,.71]){
   for(let j=0;j<8;j++){
    const u=frac(q-beat-hash(j+27)*.06)*2.5;if(u>1)continue;
    const z=beat>.4?-27:13;
    const px=x+size*(z-u*(88+hash(j)*24)-hash(j+4)*12),py=ground-sin(pi*u)*(3+hash(j+12)*10);
    line(stroke([[px,py],[px+3,py-1.4]]),'#bdff7c',1.75*(1-u),.89*(1-u));
    glow(px,py,6,3,'#4ffc87',.43*(1-u));
   }
  }
  c.restore()
 }
 function feather(x,y,r,z){
  item(x,y,r,z,()=>{
   const p=P3('M -37 7 Q-28 -4 -18 -7 L-19 -4 L-13 -9 Q6 -12 13 -5 Q9 4 -2 5 L3 0 L-6 5 L-10 5 L-8 2 Q-20 3 -37 7Z');
   fill(p,gradient(-31,7,12,-3,'#ffcc5511','#ffe28f','#fffdf4'));line(p,'#ffe89f',.68);
   stroke3('M-34 6 Q-10 -1 10 -5','#ffffff',.95)
  })
 }
 function penance(){
  const gold='#ffd05b';
  const halo=frac(.84*time);
  for(let j=0;j<3;j++){
   const u=frac(j/3+halo),y=h*sin(u*pi)*(10-j*13),x=X(u),a=pow(sin(pi*u),.38);
   const fn=k=>[X(k*u),h*sin(pi*k*u)*(10-j*13)+4*h*sin(pi*k)];
   taper(fn,k=>k*(4+3*sin(pi*k))*h,gradient(18,0,x,0,'#fad05f00','#fff19f38','#fff7c9'),.8*a);
   line(curve3(fn),'#ffe57a',1.15,.8*a);
   glow(x,y,25*h,16*h,gold,a);glow(x,y,12*h,11*h,'#fffbed',a);
   item(x,y,sz*a,0,()=>{
    shape('M0 -15 L2 -2 L13 0 L2 2 L0 15 L-2 2 L-10 0 L-2 -2Z','#fffef6',gold);
    stroke3('M-4 -5 L5 -5','#fffdf3',1.7);shine(0,0,3)
   })
  }
  for(let i=0;i<5;i++){
   const u=frac(i*.2+time*.37),d=i%2?-1:1,x=X(u),y=h*d*(16+7*sin(u*6+i));
   feather(x,y,sz*.73*sin(pi*u),-d*.42+cos(u*6)*.34);
  }
  aura(arc(24,0,5*sz,24*sz,-1.5,1.5),'#ffce61',1.2,.85);
  motes('#fff4ac',19,47,'glint')
 }

 switch(name){
 case 'Druid':roots(c,t);break;
 case 'Paladin':wrath();break;
 case 'Death Knight':heart();break;
 case 'Rogue':bones();break;
 case 'Priest':penance();break;
 case 'Hunter':pack();break;
 case 'Warrior':steel();break;
 default:cast(side);break;
 }
}
 const [A,B,F,D]=paints[name].map(a=>'#'+a);
 const out=document.createElement('canvas');out.width=8*248;out.height=Math.ceil(count/8)*116;
 const cell=document.createElement('canvas');cell.width=496;cell.height=232;
 const ctx=cell.getContext('2d'),dest=out.getContext('2d');dest.imageSmoothingQuality='high';
 ctx.lineCap=ctx.lineJoin='round';ctx.setTransform(2,0,0,2,0,116);
 for(let pose=ms?0:1;pose<count;pose++){
  ctx.save();ctx.clearRect(0,-58,248,116);
  t=ms?ms*.001*pose/count:pose/(count-1)*.855;
  c=ctx;
  if(name==='Alliance' || name==='Horde')flag(pose,window.art);
  else if(name==='Demon Hunter')glaive(pose);
  else paint(1,vol,t);
  ctx.restore();
  dest.drawImage(cell,(pose%8)*248,Math.floor(pose/8)*116,248,116);
 }
 return out.toDataURL('image/png').split(',')[1];
}
(async()=>{
 const chrome=process.env.CHROME_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe';
 const browser=await chromium.launch({headless:true,...(fs.existsSync(chrome)?{executablePath:chrome}:{})});
 try{
  const page=await browser.newPage();
  const crest=fs.readFileSync(path.resolve(__dirname,'FactionArt/Alliance.png'));
  await page.evaluate(async src=>{
   window.art=new Image();
   window.art.src=src;
   await window.art.decode();
  },'data:image/png;base64,'+crest.toString('base64'));
  const rows=[];
  for(const [name,[count,ms]] of Object.entries(themes)){
   const raw=Buffer.from(await page.evaluate(bake,[name,count,ms]),'base64');
   const png=await sharp(raw).png({palette:true,colours:['Demon Hunter','Alliance','Horde','Warrior'].includes(name)?224:192,dither:0,compressionLevel:9,effort:4}).toBuffer();
   const lines=png.toString('base64').match(/.{1,12000}/g).map(s=>'"'+s+'"').join(',\n    ');
   rows.push('   case "'+name.replace(/ /g,'')+'": count='+count+'; ms='+ms+'; return string.Concat(new string[]{\n    '+lines+'\n   });');
   console.log(name,png.length);
  }
  const cs='// Generated by Packaging/Build-VoiceSpells.cjs. 8 columns of 248 x 116.\npartial class VoicePTT {\n static string SpellSheet(string theme,out int count,out int ms){\n  switch(theme){\n'+rows.join('\n')+'\n   default: count=ms=0;return null;\n  }\n }\n}\n';
  fs.writeFileSync(path.resolve(__dirname,'../Helper/VoiceSpellArt.cs'),cs);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

