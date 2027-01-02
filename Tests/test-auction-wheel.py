"""Auction wheel and channel wheel share a frame and the right stick. No real I/O."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
function mt:SetRotation(a) self.angle=a end
function mt:SetTexCoord(...) self.uv={...} end
function mt:SetAlpha(a) self.alpha=a end
 function mt:CreateMaskTexture() return self:CreateTexture() end
 function mt:AddMaskTexture(m) assert(not self.mask);self.mask=m end
 function mt:RemoveMaskTexture(m) assert(self.mask==m);self.mask=nil end
function mt:EnableGamePadStick() end
local function stick(which,x,y)
 P.frame.scripts.OnGamePadStick(P.frame,which,x,y)
end
local function wheel()
 PadChat_Toggle()
 local r=P.channelDial
 assert(r and r.session==P.tool and r.title.text=='AUCTIONS' and r.help.text:find('Right stick'))
 assert(not P.optionsButton:IsShown() and not P.sendButton:IsShown())
 assert(P.tool.auctionWheel and P.browseKeys and #queries==0)
 return r
end
"""
cases={
 'matching chat and market dials':"""for _,theme in ipairs(P.themeChoices) do
  P.db.appearance={theme=theme}
  local r=wheel()
  local faction=theme=='Alliance' or theme=='Horde' or P.classStyles[theme]~=nil
  local rim=r.pcOrbit and r.pcOrbit.pcDesign
  local sparkle=r.pcSpark and r.pcSpark.pcDesign
  local hub=r.hub.texture
  if P.classStyles[theme] then
   assert(r.pcClassCrest and r.pcClassCrest:IsShown() and not sparkle)
   assert(r.pcClassCrest.art.texture==P.classStyles[theme].file and r.pcOrbit.texture==r.pcClassCrest.art.texture)
   assert(not P.frame.pcClassCrest or not P.frame.pcClassCrest:IsShown())
  end
  assert(r.ring:IsShown()~=faction and r.hub:IsShown()~=faction and r.hot:IsShown() and r.pcAura:IsShown())
  if not faction then
   assert(r.ring.texture:find('WheelArt') and r.ring.uv[1]==4/8)
   assert(r.ring.uv[3]==(theme=='Modern' and 256/1024 or 0))
   assert(r.hot.uv[3]==512/1024 and r.hot.uv[1]==r.ring.uv[1])
  end
  for i=1,5 do
   local theta=2*math.pi*(i-1)/5
   stick('Right',math.sin(theta),math.cos(theta))
   if r.scripts.OnUpdate then r.scripts.OnUpdate(r,.2) end
   if faction then assert(r.hot.uv[3]==(i==1 and 852 or 682)/1024) end
   assert(r.pcAura.pcDesign=='aura' and r.pcAura:IsShown())
   assert(r.index==i and math.abs(r.hot.angle-(math.pi-theta))<.001)
   assert(math.abs(r.pointer.angle-r.hot.angle)<.001 and r.buttons[i].badge.w==44)
  end
  hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:Wheel()
  assert(r.title.text=='CHANNEL' and #r.session.items==8)
  assert((r.pcOrbit and r.pcOrbit.pcDesign)==rim and (r.pcSpark and r.pcSpark.pcDesign)==sparkle)
  assert(r.hub.texture==hub and not r.buttons[1].badge.mask and not r.buttons[6].badge.mask)
  assert(r.ring:IsShown()~=faction and r.hot:IsShown() and r.pcAura:IsShown())
  P:Close();AuctionHouseFrame=a;visit('SHOW')
 end""",
 'entry prompt':"""visit('CLOSED')
 function mt:SetFont(face,size)self.fontSize=size end
 function mt:SetTextColor(r,g,b) self.ink={r,g,b} end
 P.marketHint=nil
 function P:ControllerBindingMode()return 'sony' end
 P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER';P.db.bindings.keyboard='F9'
 visit('SHOW')
 local f=P.marketHint
 assert(f and f:IsShown() and not P.open and f.text.text:find('L2 + Touchpad',1,true) and f.text.text:find('F9'))
 assert(not f.scripts.OnClick and not f.scripts.OnKeyDown and not f.scripts.OnGamePadButtonDown)
 assert(f.point[1]=='TOP' and f.point[2]==UIParent and f.point[3]=='TOP' and f.point[4]==0 and f.point[5]==-24)
 assert(f.text.fontSize==24 and f.title.fontSize==16 and f.h==68 and f.w<600)
 assert(f.text.ink[2]==1 and f.text.ink[1]<.7 and not f.text.text:find('|'))
 assert(f.title.text:find('Open PadChat') and f.title.ink[1]==1 and f.noticeSkin.tone=='market')
 f.scripts.OnUpdate(f,2.375);assert(f.alpha==1)
 visit('SHOW');f.scripts.OnUpdate(f,.375);assert(f.alpha>.4 and f.alpha<.5)
 f.scripts.OnUpdate(f,.234375);assert(f:IsShown() and f.alpha>0)
 f.scripts.OnUpdate(f,.015625);assert(not f:IsShown() and not P.open)
 visit('CLOSED');visit('SHOW');assert(f:IsShown() and f.alpha==1)
 PadChat_Toggle();f.scripts.OnUpdate(f,.01);assert(P.open and P.tool.auctionWheel and not f:IsShown())""",
 'keyboard hint':"""visit('CLOSED');P.db.bindings.button='NONE';P.db.bindings.keyboard='CTRL-F9'
 visit('SHOW');local f=P.marketHint;assert(f:IsShown() and f.text.text:find('CTRL + F9',1,true) and not f.text.text:find('Touchpad'))
 visit('CLOSED');assert(not f:IsShown())
 P.db.bindings.keyboard='NONE';visit('SHOW');assert(not f:IsShown())""",
 'custom pad hint':"""visit('CLOSED');P.db.bindings.button='PADRSTICK';P.db.bindings.modifier='PADRTRIGGER'
 function P:ControllerBindingMode()return 'xbox' end
 P.db.bindings.keyboard='NONE';visit('SHOW');local f=P.marketHint
 assert(f:IsShown() and f.text.text:find('RT + right stick',1,true) and not f.text.text:find('NONE'))
 visit('CLOSED');P.tvActionFailed=true;visit('SHOW');assert(not f:IsShown())""",
 'faction skin':"""P.db.appearance={theme='Horde'}
 local r=wheel()
 assert(r.pcFaction=='Horde' and not r.ring:IsShown() and not r.hub:IsShown() and r.pcAura:IsShown())
 assert(not r.gold or not r.gold:IsShown())
 assert(r.pcHintShade:IsShown())
 for i=1,5 do
  local b=r.buttons[i]
  assert(b.badge.mask==b.badgeMask and b.badge.mask.texture:find('TempPortraitAlphaMask'))
  assert(b.pcBezel:IsShown() and b.pcCaptionShade:IsShown())
  assert(b.pcBezel.pcDesign==(i==r.index and 'sun' or 'bez'))
 end
 stick('Right',1,0);assert(r.index==2 and r.last:IsShown() and r.last.uv[3]==852/1024 and r.hot.uv[3]==682/1024)
 hit('PAD2');assert(not r.session)""",
 'poll release':"""local r=wheel()
 local axis={x=0,y=1}
 C_GamePad={GetActiveDeviceID=function() return 3 end,GetDeviceMappedState=function() return {sticks={{x=0,y=0},axis}} end}
 P.frame.scripts.OnUpdate(P.frame,.1);assert(P.tool.auctionWheel and r.index==1)
 axis.y=0;P.frame.scripts.OnUpdate(P.frame,.1);assert(not P.tool and P.searchField.market)""",
 'drift':"""local r=wheel()
 stick('Right',.32,.12);stick('Right',0,0);assert(P.tool.auctionWheel and r.index==1)
 stick('Right',0,-1);stick('Right',-1,-1);stick('Right',.08,0);assert(P.tool.book)""",
 'change input':"""wheel();stick('Right',-1,0);event('GAME_PAD_ACTIVE_CHANGED',false)
 event('GAME_PAD_ACTIVE_CHANGED',true);stick('Right',0,0);assert(P.tool.auctionWheel)""",
 'cancel while aiming':"""wheel();stick('Right',-1,0);edge('PAD2','Down');stick('Right',0,0)
 assert(P.tool.auctionWheel);edge('PAD2','Up');assert(not P.open)""",
 'dpad':"""wheel();stick('Right',-1,-1);hit('PADDRIGHT');stick('Right',0,0)
 assert(P.tool.auctionWheel and P.tool.index==5);hit('PAD1');assert(P.tool.auction=='ahBags')""",
 'lift':"""function P.frame:GetTop() return 665 end
 function UIParent:GetHeight()return 940 end
 function P.frame:GetScale()return 1 end
 local r=wheel();assert(r.carrier.point[5]==126 and r.point[5]==-216 and r.help.text:find('release'))
 hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:Wheel()
 assert(r.carrier.point[5]==64 and r.point[5]==-216)
 P:Close();AuctionHouseFrame=a;visit('SHOW');function P.frame:GetTop()return 920 end
 wheel();assert(r.carrier.point[5]==12 and r.point[5]==-216)""",
 'cancel':"""wheel();hit('PADFORWARD');assert(P.tool.auctionWheel)
 hit('PAD2');assert(not P.open and not P.browseKeys and not P.channelDial.session and P:GetText()=='old draft')""",
 'mouse':"""local r=wheel();local btn=r.buttons[4]
 btn.scripts.OnEnter(btn);assert(r.index==4);btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(not r.session and P.tool.book and P.searchField.market)""",
 'manual selection':"""P.db.appearance={releaseWheel=false}
 local r=wheel();assert(r.help.text:find('Aim and confirm'))
 stick('Right',-1,-1);stick('Right',0,0)
 assert(P.tool.auctionWheel and r.index==4)
 hit('PAD1');assert(P.tool.book and P.searchField.market)""",
 'resized before release':"""local r=wheel()
 stick('Right',-1,-1);event('DISPLAY_SIZE_CHANGED');stick('Right',0,0)
 assert(P.tool.auctionWheel and r.index==4 and not P.tool.aimed)
 stick('Right',-1,-1);stick('Right',0,0);assert(P.tool.book)""",
 'stale confirmation':"""wheel();edge('PAD1','Down');stick('Right',1,0);edge('PAD1','Up')
 assert(P.tool.auctionWheel and P.tool.index==2)""",
 'exit held':"""wheel();edge('PAD1','Down');visit('CLOSED');edge('PAD1','Up')
 assert(not P.open and not P.browseKeys and not P.channelDial.session)""",
 'focus':"""arrived();focus=b;PadChat_Toggle();assert(P.open and not P.tool and focus==b)
 hit('PAD1');assert(P.tool.auctionWheel);hit('PAD2');assert(not P.tool and focus==b)""",
 'shoulders':"""wheel();hit('PADLSHOULDER');assert(P.tool.auction=='ahBags' and P.searchField.market)
 P:Close();arrived();wheel();hit('PADRSHOULDER');assert(P.tool.viewListing and not P.searchField.market)""",
 'no inherited movement':"""C_GamePad={GetActiveDeviceID=function() return 1 end,GetDeviceMappedState=function() return {sticks={{x=0,y=0},{x=1,y=0}}} end}
 local r=wheel();stick('Right',1,0);assert(r.index==1)
 stick('Right',0,0);stick('Right',1,0);assert(r.index==2);stick('Right',0,1);assert(r.index==1);hit('PAD1')
 stick('Left',0,-1);assert(P.model.row==1 and not P.tool)
 stick('Left',0,0);stick('Left',0,-1);assert(P.model.row==2)""",
 'draft resume':"""local r=wheel();hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open()
 P:SetText('check this first');P:ChooseRoute('WHISPER','Sample-Realm');P:Wheel()
 assert(r.buttons[8].caption.text=='Reply' and r.title.text=='CHANNEL')
 assert(r.chatLists[2].text.text:find('Recent',1,true) and r.chatLists[2].count.text=='1')
 stick('Right',-1,1);assert(r.index==8 and r.target.text=='Reply')
 stick('Right',0,1);assert(r.index==1 and r.title.text=='CHANNEL')
 local function press(key)
  local btn=P.buttons[key]
  btn.scripts.OnClick(btn,'LeftButton',true)
  btn.scripts.OnClick(btn,'LeftButton',false)
 end
 press('PAD4')
 assert(not P.tool.wheel and #sent==initial)
 assert(P.tool.title=='Recent' and P.tool.items[1].resume and P.channel.text=='Chat  /  Recent')
 assert(P.hint2.text:find('resume') and not P.preview.text:find('check this first'))
 press('PAD1');assert(P:GetText()=='check this first' and P.channel.text~='Chat  /  Recent')
 P:Close();AuctionHouseFrame=a;visit('SHOW');wheel();assert(r.buttons[5].caption.text=='Bags' and not r.buttons[6]:IsShown())
 assert(not r.chatLists[1]:IsShown() and not r.chatLists[2]:IsShown())""",
 'skin reset':"""local r=wheel();hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:Wheel()
 assert(P.tool.wheel and not P.tool.auctionWheel and r.title.text=='CHANNEL')
 assert(r.buttons[1].caption.text=='Say' and r.buttons[1].badge.texture:find('ChannelDial'))
 assert(not r.buttons[1].badge.mask and not r.buttons[1].pcBezel:IsShown())
 stick('Left',1,0);assert(r.index==1);stick('Right',-1,0);assert(r.index==7)
 P:Close();P.db.appearance={theme='Alliance'}
 AuctionHouseFrame=a;visit('SHOW');wheel();assert(r.title.text=='AUCTIONS' and r.buttons[1].caption.text=='Market')
 assert(r.buttons[1].badge.mask and r.buttons[1].pcBezel.pcDesign=='ice')""",
 'modal':"""wheel();a.BuyDialog={IsVisible=visible};hit('PAD1');assert(not P.open)""",
 'query loaded':"""arrived();wheel();hit('PADRSHOULDER');assert(P.tool.viewListing and not P.searchField.market)""",
 'poll':"""local r=wheel()
 C_GamePad={GetActiveDeviceID=function() return 1 end,GetDeviceMappedState=function() return {sticks={{x=1,y=0},{x=-1,y=0}}} end}
 P.frame.scripts.OnUpdate(P.frame,.1);assert(r.index==5)
 stick('Right',1,-1);P.frame.scripts.OnUpdate(P.frame,.1);assert(r.index==3)
 clock=clock+.2;P.frame.scripts.OnUpdate(P.frame,.1);assert(r.index==5)""",
}
for i,(name,expect) in enumerate([
 ('Market','not P.tool and P.searchField.market'),('Sales',"P.tool.auction=='ahSales'"),
 ('Recent',"P.tool.auction=='ahRecent'"),
 ('Recipes','P.tool.book'),('Bags',"P.tool.auction=='ahBags'")],1):
 cases['D-pad '+name]=f"""local r=wheel();hit('PADDLEFT');assert(r.index==5)
 for k=1,{i} do hit('PADDRIGHT') end
 assert(r.index=={i} and r.buttons[r.index].caption.text=='{name}')
 hit('PAD1');assert({expect})"""
 cases[name]=f"""local r=wheel();local a=({i}-1)*2*math.pi/5
 stick('Left',1,0);stick('Movement',0,-1);assert(r.index==1)
 stick('Right',.15,0);assert(r.index==1)
 stick('Camera',math.sin(a),math.cos(a));assert(r.index=={i} and r.target.text:gsub('%s+',' ')=='{name}')
 assert(r.buttons[{i}].badge.texture:find('Icons') and r.buttons[{i}].caption.text=='{name}')
 stick('Right',.4,0);assert(P.tool.auctionWheel and r.index=={i})
 stick('Right',0,0);assert({expect})
 stick('Right',0,0);assert({expect})
 assert(not r.session and not r:IsShown() and P.closeButton:IsShown())"""
for name,case in cases.items():
 script=g['g']['g']['env']['prefix']+setup+case+'\nassert(#queries==0 and not selected and buys==0 and quotes==0 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed wheel',name)
  raise
print('PASS',len(cases),'auction wheel scenarios')

