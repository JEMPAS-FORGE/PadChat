"""Auction wheel and channel wheel share a frame and the right stick. No real I/O."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
function mt:SetRotation(a) self.angle=a end
function mt:SetTexCoord(...) self.uv={...} end
function mt:SetAlpha(a) self.alpha=a end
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
 assert(f.point[1]=='CENTER' and f.point[2]==UIParent and f.point[3]=='CENTER' and f.point[4]==0 and f.point[5]==0)
 assert(f.text.fontSize==32 and f.title.fontSize==24 and f.h==104)
 for _,line in ipairs({f.text,f.title}) do
  assert(line.ink[2]==1 and line.ink[1]<.6 and line.ink[3]<.7 and not line.text:find('|'))
 end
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
 local r=wheel();assert(r.point[5]==-90 and r.help.text:find('release'))
 hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:Wheel()
 assert(r.point[5]==-248)
 P:Close();AuctionHouseFrame=a;visit('SHOW');function P.frame:GetTop()return 920 end
 wheel();assert(r.point[5]==-188)""",
 'cancel':"""wheel();hit('PADFORWARD');assert(P.tool.auctionWheel)
 hit('PAD2');assert(not P.open and not P.browseKeys and not P.channelDial.session and P:GetText()=='old draft')""",
 'mouse':"""local r=wheel();local btn=r.buttons[4]
 btn.scripts.OnEnter(btn);assert(r.index==4);btn.scripts.OnClick(btn)
 assert(not r.session and P.tool.book and P.searchField.market)""",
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
 assert(r.buttons[8].caption.text=='Recent (1)' and r.title.text=='CHANNEL')
 stick('Right',-1,1);assert(r.index==8 and r.title.text=='1 DRAFT')
 stick('Right',0,1);assert(r.index==1 and r.title.text=='CHANNEL')
 local function cross()
  local btn=P.buttons.PAD1
  btn.scripts.OnClick(btn,'LeftButton',true)
  btn.scripts.OnClick(btn,'LeftButton',false)
 end
 stick('Right',-1,1);stick('Right',0,0);cross()
 assert(P.tool.title=='Recent' and P.tool.items[1].resume and P.channel.text=='Chat  /  Recent')
 assert(P.hint2.text:find('resume') and not P.preview.text:find('check this first'))
 cross();assert(P:GetText()=='check this first' and P.channel.text~='Chat  /  Recent')
 P:Close();AuctionHouseFrame=a;visit('SHOW');wheel();assert(r.buttons[5].caption.text=='Bags' and not r.buttons[6]:IsShown())""",
 'skin reset':"""local r=wheel();hit('PAD2');visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:Wheel()
 assert(P.tool.wheel and not P.tool.auctionWheel and r.title.text=='CHANNEL')
 assert(r.buttons[1].caption.text=='Say' and r.buttons[1].badge.texture:find('ChannelDial'))
 stick('Left',1,0);assert(r.index==1);stick('Right',-1,0);assert(r.index==7)
 P:Close();AuctionHouseFrame=a;visit('SHOW');wheel();assert(r.title.text=='AUCTIONS' and r.buttons[1].caption.text=='Market')""",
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

