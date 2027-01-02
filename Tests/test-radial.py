"""Exercise both branches of the new dial using the extracted release addon."""
from pathlib import Path
from PIL import Image
test=Path(__file__).with_name('test-options-experience.py')
base=test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
with Image.open(test.parents[1]/'PadChat'/'ChannelDial.tga') as im:
 assert im.size==(1024,512) and im.mode=='RGBA'
 im.verify()
# Each variable dial has a matching wedge facing down before rotation.
with Image.open(test.parents[1]/'PadChat'/'WheelArt.tga') as sheet:
 import math
 assert sheet.size==(2048,1024) and sheet.mode=='RGBA'
 for n in range(1,9):
  x=(n-1)*256+128
  for row in (0,1,2,3,4):
   top=row*256 if row<2 else 512+170*(row-2)
   h=256 if row<2 else 170
   y=top+h//2
   assert sheet.getpixel((x-127,top+1))[3]==0
   assert sheet.getpixel((x,y+int(116*h/380)))[3]>=230
   if row>=2:
    assert sheet.getpixel((x,y))[3]==0
    if row==4: assert sheet.getpixel((x,y+69))[3]==0 # crest
    elif row==3: assert sheet.getpixel((x,y+69))[3]>220
    for step in range(360):
     a=math.radians(step)
     if abs(min(a,2*math.pi-a)-math.pi/n)<.06: continue
     alpha=sheet.getpixel((round(x+78*math.sin(a)),round(y+52*math.cos(a))))[3]
     assert (alpha>120)==(min(a,2*math.pi-a)<math.pi/n)
for mode in ('bundled','atlas','fallback','missing','reduced'):
 env={'__file__':str(test)}
 exec(base,env)
 l=env['l']
 l.globals().mode=mode
 l.execute(r"""
 local F=getmetatable(CreateFrame('Frame')).__index
 function F:SetTexCoord(u,v,t,b) assert(u>=0 and v<=1 and t>=0 and b<=1 and u<v and t<b) end
 function F:SetRotation(a) self.angle=a end
 function F:SetAlpha(a) self.alpha=a end
 function F:SetAtlas(n) self.atlas=n end
 local setTexture=F.SetTexture
 function F:SetTexture(name,...)
  if mode=='atlas' and type(name)=='string' and name:find('ChannelDial') then return false end
  return setTexture(self,name,...)
 end
 if mode~='fallback' then
  C_Texture={GetAtlasInfo=function(n)
   if n=='gamepad-radial-menu-wheelbg' then return {width=450,height=450} end
   if mode~='missing' and n=='gamepad-radial-menu-selected' then return {width=180,height=130} end
  end}
 end
 function GetCVarBool(n) return mode~='reduced' end
 P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
 P:NoteInput(true);P:Open();P:SetText('saved draft')
 function P.frame:GetRegions()
  return P.studioBackground,P.studioRail,P.studioPaper,P.title,P.channel,P.hint,P.hint2,P.keyboardHint,P.preview,self.pcPaper,self.pcTrim,self.pcRule
 end
 -- Keep explicit-confirm coverage for the bundled artwork and client fallback.
 P.db.appearance={releaseWheel=false,effects=mode=='reduced' and 'Off' or nil,theme=mode=='fallback' and 'Modern' or 'Warcraft'}
 P:Wheel()
 assert(not P.tool.releaseWheel and P.channelDial.help:GetText():find('Aim and confirm',1,true))
 assert(not P.studioBackground:IsShown() and not P.optionsButton:IsShown() and not P.closeButton:IsShown())
 assert(not P.title:IsShown() and not P.frame.pcTrim:IsShown() and not P.keyboardHint:IsShown())
 assert(P.channelDial.help:GetText():find('Right stick',1,true))
 local r=P.channelDial
 local function tick(n) if r.scripts.OnUpdate then r.scripts.OnUpdate(r,n) end end
 assert(r and r:IsShown() and r.index==1 and not P.preview:IsShown() and not P.sendButton:IsShown())
 assert((r.native or false)==(mode=='atlas'))
 if r.native then assert(r.ring.atlas=='gamepad-radial-menu-wheelbg' and r.hot.atlas=='gamepad-radial-menu-selected')
 elseif mode=='fallback' then
  assert(r.pcModern and r.ring.texture=='Interface\\AddOns\\PadChat\\ModernTrim')
  assert(r.hub.texture==r.ring.texture and r.hot.texture==r.ring.texture and r.last.texture==r.ring.texture)
  assert(r.w==380 and r.sw==156 and r.sh==152 and r.distance==121)
 else assert(r.ring.texture=='Interface\\AddOns\\PadChat\\ChannelDial') end
 if mode=='reduced' then assert(not r.scripts.OnUpdate and r.scale==1)
 else
  assert(r.scale<1 and r.scripts.OnUpdate)
  tick(.05);assert(r.scale>.92 and r.scale<1 and r.buttons[1].badge.w>44)
 end
 if mode=='fallback' then
  assert(not r.pcOrbit and r.pcSpark.pcDesign=='glimmer' and r.pcSpark.w>32)
  assert(not P.frame.pcShimmer or not P.frame.pcShimmer:IsShown())
 else
  assert(r.pcOrbit.pcDesign=='rubyRim' and r.pcSpark.pcDesign=='star')
  if mode=='reduced' then assert(r.pcSpark.w==28) else assert(r.pcSpark.w>28) end
 end
 local onStick=P.frame.scripts.OnGamePadStick
 onStick(nil,'Left',1,0);onStick(nil,'Movement',0,-1);assert(r.index==1)
 onStick(nil,'Camera',-1,0);assert(r.index==7)
 onStick(nil,'Right',1,0);assert(r.index==3)
 onStick(nil,'Right',.2,0);assert(r.index==3)
 C_GamePad={GetActiveDeviceID=function() return 11 end,GetDeviceMappedState=function(id)
   assert(id==11);return {sticks={{x=1,y=0},{x=0,y=-1}}} end}
 local update=P.frame.scripts.OnUpdate
 update(nil,.04);assert(r.index==3)
 clock=clock+.25;update(nil,.04);assert(r.index==5)
 C_GamePad.GetDeviceMappedState=function() error('disconnected') end
 update(nil,.04);assert(r.index==5)
 C_GamePad=nil
 onStick(nil,'Camera',0,1);assert(r.index==1)
 local hit=r.buttons[1].point
 P:ToolStick(1,1);assert(r.index==2 and r.target:GetText()=='Party')
 P:ToolStick(0,0);assert(r.index==2 and P.tool.wheel and P:GetText()=='saved draft')
 P:ToolStick(1,0);assert(r.index==3 and r.buttons[2].badge.w==37)
 tick(.5);assert(r.scale==1 and not r.last:IsShown() and not r.scripts.OnUpdate and hit==r.buttons[1].point)
 local names={'Say','Party','Guild','Raid','Trade','Whisper','Battle.net','Reply'}
 for i=1,8 do
  local z=(i-1)*math.pi/4
  P:ToolStick(math.sin(z),math.cos(z))
  assert(r.index==i and r.target:GetText()==names[i] and r.buttons[i].caption:GetText()==names[i])
  assert(math.abs(r.hot.angle-(math.pi-z))<.0001)
  assert(math.abs(r.hot.point[2]-r.distance*math.sin(z))<.01 and math.abs(r.hot.point[3]-r.distance*math.cos(z))<.01)
  tick(.2);assert(not r.scripts.OnUpdate)
  P:DrawTools();assert(not r.scripts.OnUpdate)
 end
 P:Act('right');assert(r.index==1);P:Act('left');assert(r.index==8)
 r.buttons[7].scripts.OnEnter(r.buttons[7]);assert(r.index==7)
 P:Act('close');assert(not r:IsShown() and not r.scripts.OnUpdate and P.preview:IsShown() and P.frame.pcPaper:IsShown())
 assert(P.optionsButton:IsShown() and P.closeButton:IsShown() and P.studioBackground:IsShown() and P.frame.pcTrim:IsShown())
 local row,col=P.model.row,P.model.col
 onStick(nil,'Right',1,0);assert(row==P.model.row and col==P.model.col)
 P:QuickMenu();P:Wheel();assert(not P.toolHeader:IsShown() and not P.toolButtons[1]:IsShown())
 P:QuickMenu();assert(not r:IsShown() and P.preview:IsShown() and P.toolButtons[1]:IsShown())
 P:CloseTools();P:Wheel()
 local b=r.buttons[1]
 b.scripts.OnClick(b,'LeftButton');assert(P.tool and r:IsShown())
 b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton');assert(not P.tool and not r:IsShown() and P:GetText()=='saved draft')
 local n=#widgets
 for i=1,15 do P:Wheel();P:Act('right');P:Act('close') end
 assert(n==#widgets and not r.scripts.OnUpdate)
 for _,theme in ipairs({'Alliance','Horde','Modern','Horde','Warcraft'}) do
  P.db.appearance.theme=theme
  P:PlaceKeyboard();P:Wheel()
  local themed=theme=='Horde' or theme=='Alliance'
  for _,tile in ipairs(P.frame.pcBorderTiles) do assert(not tile:IsShown()) end
  assert(r.pcHintLeft.w==22 and r.pcHintRight.h==53 and r.pcHintShade.w==448)
  if theme=='Modern' then
   assert(not r.pcOrbit:IsShown() and not r.pcOrbit.pcDesign and not r.native and r.pcModern)
   assert(r.ring.texture=='Interface\\AddOns\\PadChat\\ModernTrim' and r.pcSpark.pcDesign=='glimmer')
   assert(r.hub.w==120 and r.hot.texture==r.ring.texture and r.hub.texture==r.ring.texture)
  else
   assert(not r.pcModern and r.pcOrbit.pcDesign==(themed and 'orbit' or 'rubyRim'))
   assert((r.native or false)==(mode=='atlas') and r.hub.w==116)
  end
  assert(r.hub:IsShown()~=themed and r.ring:IsShown()~=themed and r.hot:IsShown())
  assert(r.chatLists[1].pcListTrim:IsShown()==themed and r.chatLists[2].pcListTrim:IsShown()==themed)
  for i=3,4 do
   local b=r.chatLists[i]
   assert(b:IsShown() and b.pcListTrim:IsShown()==themed)
   assert(b.w==130 and b.h==68 and b.pcSeal.w==b.pcSeal.h)
   assert(b.pcSeal.texture:find('NoticeArt'))
  end
  for i=1,8 do
   P:Act('right');tick(.2)
   assert(r.pcAura:IsShown() and r.pcAura.pcDesign=='aura' and not r.scripts.OnUpdate)
   if themed then
    assert(r.hot.texture:find('WheelArt') and r.distance==0)
    if r.index==1 then
     local top=r.buttons[1]
     assert(r.pointer.point[3]+r.pointer.h/2 < 131+top.caption.point[3]-top.caption.h/2)
    end
   end
   local active=r.buttons[r.index]
   assert(math.abs(r.pcAura.point[2]-active.dx*131-active.bx)<.01)
   assert(math.abs(r.pcAura.point[3]-active.dy*131-active.by)<.01)
   if theme=='Modern' then
    local b=r.buttons[r.index]
    assert(math.abs(r.pcSpark.point[2]-b.dx*186)<.001 and math.abs(r.pcSpark.point[3]-b.dy*186)<.001)
   end
   assert(r.buttons[r.index].badge.w==44 and r.buttons[r.index].caption.alpha==1 and r.buttons[r.index].caption.text~='')
  end
  P:Act('close');assert(not r:IsShown() and P.frame.pcTrim:IsShown())
  for _,tile in ipairs(P.frame.pcBorderTiles) do assert(tile:IsShown()==themed) end
 end
 P:Wheel();P:Close();assert(not r.session and not r.scripts.OnUpdate)
 P:Open();assert(P.preview:IsShown() and P:GetText()=='saved draft' and #sent==0 and reloads==0)
 """)
 print(mode, 'PASS directions, snap, stop, reuse, mouse, D-pad, draft and explicit confirm')

# Use the frame events for both right-stick names, and the mapped-state
# fallback on clients which stop emitting events before the stick centres.
env={'__file__':str(test)}
exec(base,env)
l=env['l']
l.execute(r"""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
local F=getmetatable(P.openBindingOwner).__index
function F:SetTexCoord() end
function F:SetRotation(a) self.angle=a end
function P:ControllerBindingMode() return 'sony' end
P:NoteInput(true);P:Open();P:SetText('saved say draft')
local function stick(x,y,which) P.frame.scripts.OnGamePadStick(P.frame,which or 'Right',x,y) end
local function tick(dt) clock=clock+dt;P.frame.scripts.OnUpdate(P.frame,dt) end
local function edge(key,down) local b=P.buttons[key];b.scripts.OnClick(b,'LeftButton',down) end
local function tap(key) edge(key,true);edge(key,false) end
local function hold()
 edge('PADLSHOULDER',true);tick(.41)
 assert(P.tool.wheel and P.tool.releaseWheel and P.channelDial.help.text:find('Aim and release'))
end
local function up() edge('PADLSHOULDER',false) end
P:NoteInput(false)
stick(0,0,'Left');stick(.55,0,'Left');stick(1,0,'Camera');stick(0,0)
assert(not P:PadHints())
stick(1,0,'Left');assert(P:PadHints());stick(0,0,'Left')
local count=0
local function probe(i)
 P:Wheel();local t=P.tool
 assert(t.releaseWheel and P.channelDial.session==t)
 for j,item in ipairs(t.items) do
  item.run=function() assert(j==i and t==P.tool);count=count+1 end
 end
end
for i=1,8 do
 P.db.appearance=i%2==0 and {theme='Dark'} or nil
 probe(i)
 local z=(i-1)*math.pi/4
 local x,y=math.sin(z),math.cos(z)
 stick(0,0);stick(.4*x,.4*y);stick(0,0);assert(count==i-1)
 stick(x,y,'Camera')
 assert(P.tool.index==i and P.tool.aimed==i and count==i-1)
 stick(.28*x,.28*y);assert(count==i-1)
 stick(0,0);stick(0,0,'Camera')
 assert(count==i and not P.tool.aimed)
 P:Act('close')
end
-- Already-held aim, cancellation, changed input, missing axis and neutral repeats.
stick(1,0);probe(3);stick(1,0);stick(0,0);assert(count==8)
stick(1,0);P:Act('left');stick(0,0);assert(count==8 and P.tool.index==2)
stick(1,0);P:NoteInput(false);stick(0,0);assert(count==8)
stick(1,0);focus={};stick(0,0);focus=nil;assert(count==8)
stick(1,0);P.controllerHandoff=true;stick(0,0);P.controllerHandoff=nil;assert(count==8)
stick(1,0);P:Act('close');stick(0,0);assert(count==8 and not P.tool)
probe(3)
for _,bad in ipairs({{1},{0/0,0},{false,1}}) do
 stick(1,0);assert(P.tool.aimed==3)
 stick(bad[1],bad[2]);assert(P.tool.waitForCenter and not P.tool.aimed)
 stick(0,0);assert(count==8 and not P.tool.waitForCenter)
end
C_GamePad={GetActiveDeviceID=function()return 10 end,GetDeviceMappedState=function()error('lost device')end}
stick(1,0);tick(.2);assert(P.tool.waitForCenter and not P.tool.aimed)
C_GamePad=nil;stick(0,0);assert(count==8)
stick(1,0);tap('PAD1');stick(0,0);assert(count==9)
local sample={x=0}
C_GamePad={GetActiveDeviceID=function()return 10 end, GetDeviceMappedState=function()return {sticks={{x=0,y=0},sample}} end}
stick(1,0);tick(.2);assert(count==9 and P.tool.waitForCenter)
sample={x=0,y=0};tick(.1);assert(count==9 and not P.tool.waitForCenter)
sample={x=1,y=0};tick(.1);sample={x=0,y=0};tick(.1);tick(.1)
assert(count==10);C_GamePad=nil;P:Act('close')
-- Exercise the unmodified actions. Releasing L1 never chooses or sends.
local say=P:VoiceDestination()
P:NoteSpeaker('Newplayer-Realm','Say')
hold();stick(-1,-1);up()
assert(P.tool.wheel and P.tool.index==6 and P:VoiceDestination()==say)
stick(0,0);stick(0,0)
assert(P.tool.title=='Whisper' and P:GetText()=='saved say draft')
local selected=false
for i,item in ipairs(P.tool.items) do
 if item.whisperName=='Newplayer-Realm' then P.tool.index=i;tap('PAD1');selected=true;break end
end
assert(selected and not P.tool and P:GetText()=='' and P:VoiceDestination()=='/w Newplayer-Realm')
P:SetText('private draft')
hold();stick(0,1);stick(0,0);up()
assert(not P.tool and P:GetText()=='saved say draft' and P:VoiceDestination()==say)
hold();up();tap('PADDLEFT');stick(0,0)
assert(P.tool.wheel and P.tool.index==8)
tap('PAD1');assert(P.tool.wheel and P:VoiceDestination()==say)
tap('PAD4');assert(P.tool.title=='Recent' and P.tool.items[1].resume)
tap('PAD1');assert(P:GetText()=='private draft' and P:VoiceDestination()=='/w Newplayer-Realm')
assert(#sent==0 and reloads==0)
-- Incoming messages, never a sent whisper or the target, supply Reply.
assert(P:ChooseRoute('SAY'))
P:RememberIncomingVoiceWhisper('Newplayer-Realm',nil,nil,'private words')
P:InboxLine({name='Outgoing-Realm'},'sent text',true)
hold();up()
local r=P.channelDial
assert(r.chatLists[1].text.text=='Square  Inbox' and r.chatLists[2].text.text=='Triangle  Recent')
assert(r.chatLists[3].text.text=='L1  Keyboard' and r.chatLists[4].text.text=='R1  Recipe Plans')
assert(r.chatLists[1].count.text=='1' and r.chatLists[2].count.text=='1')
assert(r.chatLists[1].pcBadge:IsShown() and r.chatLists[2].pcBadge:IsShown() and not r.pcGuide)
stick(0,0);stick(-1,1)
assert(r.title.text=='REPLY TO' and r.help.text:find('Newplayer%-Realm') and not r.help.text:find('private words'))
P:RememberIncomingVoiceWhisper('Someone-Realm',nil,nil,'arrived during aim')
assert(r.chatLists[1].text.text=='Square  Inbox' and r.chatLists[1].count.text=='2' and P.tool.aimed==8 and r.help.text:find('Newplayer%-Realm'))
stick(0,0)
assert(not P.tool and P:VoiceDestination()=='/w Newplayer-Realm' and P:GetText()=='private draft')
P:Wheel();stick(0,0);stick(-1,1);tap('PAD3');stick(0,0)
assert(P.tool.title:find('Inbox') and P:GetText()=='private draft' and not P.repeatAction)
tap('PAD2');assert(P.tool.wheel and P.tool.items[8].sender=='Someone-Realm')
P:NoteInput(false);P:DrawTools()
assert(r.chatLists[1].text.text=='Inbox' and r.chatLists[2].text.text=='Recent')
assert(r.chatLists[3].text.text=='Keyboard' and r.chatLists[4].text.text=='Recipe Plans')
assert(r.chatLists[1].count.text=='2' and r.chatLists[2].count.text=='1')
P:WheelInboxCount(0)
assert(not r.chatLists[1].count:IsShown() and not r.chatLists[1].pcBadge:IsShown())
P:WheelInboxCount(2)
local function click(b)
 if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,'LeftButton') end
 b.scripts.OnClick(b,'LeftButton')
end
-- A delayed release must never use the new target under a reused button.
for _,b in ipairs({r.chatLists[1],r.chatLists[2],r.chatLists[3],r.chatLists[4],r.buttons[8]}) do
 local t=P.tool
 local function down() b.scripts.OnMouseDown(b,'LeftButton') end
 local function up() b.scripts.OnClick(b,'LeftButton');assert(P.tool==t and r:IsShown()) end
 down();b.scripts.OnLeave(b);up()
 down();P:NoteInput(true);P:NoteInput(false);up()
 down();focus=P.frame;up();focus=nil;up()
 down();P.voiceCapture=true;up();P.voiceCapture=nil
 down();P:CloseTools();P:Wheel();t=P.tool;up()
end
local draft=P:GetText()
click(r.chatLists[4]);assert(P.tool.items.planTitle and not P.searchField and not r:IsShown())
P:Act('close');assert(P.tool.items.chatWheel and P:GetText()==draft)
click(r.chatLists[3]);assert(P.open and not P.tool and not r:IsShown() and P:GetText()==draft)
P:Wheel();click(r.chatLists[1]);assert(P.tool.title:find('Inbox'))
P:Act('close');click(r.chatLists[2]);assert(P.tool.title=='Recent')
P:Act('close');click(r.buttons[8])
assert(P:VoiceDestination()=='/w Someone-Realm' and P:GetText()=='' and not P.tool)
P:SetText('/command');P:Wheel();P:Act('left');P:Act('select')
assert(P.tool.wheel and P:GetText()=='/command')
P:CloseTools();P:SetText('');P:ChooseRoute('SAY');P:Close()
SlashCmdList.PADCHAT('wheel')
assert(P.tool.wheel and P:GetText()=='saved say draft')
P:Close()
combat=true;SlashCmdList.PADCHAT('wheel');combat=false;assert(not P.open)
P.auctionOpen=true;SlashCmdList.PADCHAT('wheel');P.auctionOpen=nil;assert(not P.open)
-- L2 + Touchpad decides once, without showing the opposite surface first.
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
local device=11
local pad={buttons={false,false}}
C_GamePad={GetActiveDeviceID=function()return device end,GetDeviceMappedState=function()return pad end,
 ButtonBindingToIndex=function(k)return ({PADLTRIGGER=0,PADBACK=1})[k] end}
local function poll(l,t,dt)
 clock=clock+(dt or .04);pad.buttons={l,t};P:PollOpeningChord(dt or .04)
end
local function start()
 P:Close();poll(false,false);poll(true,false);poll(true,true)
 assert(not P.open and P.wheelHold and P.wheelHold.tapWheel and not P.tool)
end
start();poll(true,false);assert(P.open and P.tool.items.chatWheel and not P.wheelHold)
edge('PADLTRIGGER',false);assert(not P.openingRelease)
stick(0,0);stick(1,0);tap('PADRSHOULDER');stick(0,0)
assert(P.tool.items.planTitle and not P.searchField and P:GetText()=='saved say draft')
tap('PAD2');assert(P.tool.items.chatWheel)
tap('PADLSHOULDER');assert(P.open and not P.tool and P:GetText()=='saved say draft')
assert(not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown() and P.hint.text:find('Circle to wheel'))
tap('PAD2');assert(P.tool.items.chatWheel and P:GetText()=='saved say draft')
tap('PAD3');assert(P.tool.items.inboxTitle)
tap('PAD2');assert(P.tool.items.chatWheel)
tap('PAD1');assert(P.open and not P.tool and P:GetText()=='saved say draft')
tap('PAD2');assert(P.tool.items.chatWheel)
tap('PAD2');assert(not P.open and not P.chatWheelHome)
start();poll(false,true);poll(true,true,.45);assert(P.open and P.tool.items.chatWheel)
tap('PAD2');assert(not P.open)
start();poll(false,false,.29);assert(P.tool.items.chatWheel)
poll(true,true);assert(not P.open)
start();device=12;poll(true,true,.45);assert(not P.open and not P.wheelHold)
start();focus={};poll(false,false);focus=nil;assert(not P.open and not P.wheelHold)
start();combat=true;poll(true,true,.43);combat=false;poll(false,false);assert(not P.open)
start();P.auctionOpen=true;poll(true,false);P.auctionOpen=nil;assert(not P.open)
start();P:NoteInput(false);poll(false,false);assert(not P.open)
start();poll(true,true,.38);assert(not P.open);poll(true,true,.04)
assert(P.open and not P.tool and not P.wheelHold)
poll(true,true,.42);assert(not P.tool)
poll(false,false);assert(P.open and not P.tool and P:GetText()=='saved say draft')
assert(not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown())
P:NoteInput(false);P:RefreshInputHints()
assert(P.chatWheelButton:IsShown() and P.chatInbox:IsShown())
tap('PADDRIGHT');assert(not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown())
tap('PAD2');assert(P.tool.items.chatWheel and P:GetText()=='saved say draft')
tap('PAD2');assert(not P.open and not P.chatWheelHome)
-- A separate direct keyboard visit still closes in one press.
P:Open();tap('PAD2');assert(not P.open)
start();poll(false,false,.43);assert(P.open and not P.tool)
start();poll(true,true,1.1);poll(false,false);assert(not P.open)
P:Close();poll(false,false);poll(true,false);pad.buttons[2]=true
widgets.PadChatOpenTouch.scripts.OnClick(nil,'LeftButton',true)
assert(not P.open and P.wheelHold);poll(true,true,.43);assert(P.open and not P.tool)
P:Close();poll(false,false);poll(true,false)
widgets.PadChatOpenTouch.scripts.OnClick(nil,'LeftButton',true)
poll(true,false);assert(P.tool.items.chatWheel)
poll(false,false);assert(#sent==0 and reloads==0)
""")
print('PASS 8 channel releases, shoulder hold, neutral samples, input changes, D-pad and private draft restoration')
