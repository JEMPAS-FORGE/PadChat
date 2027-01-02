"""Direct controller movement on addon-owned widgets, without a second menu."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
g={'__file__':str(src)}
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'),g)
lua=g["lua"]
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil;focus=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local sentBefore=#sent
UIParent=UIParent or {}
function UIParent:GetEffectiveScale()return 1 end
local function widget(parent,kind,x,y,w,h)
 local f={parent=parent,children={},kind=kind,x=x,y=y,w=w,h=h,clicks=0}
 if parent then table.insert(parent.children,f) end
 function f:IsVisible()return not self.hidden and (not self.parent or self.parent:IsVisible()) end
 function f:IsObjectType(t)return self.kind==t end
 function f:IsProtected()return self.locked end
 function f:IsForbidden()return self.forbidden end
 function f:IsEnabled()return not self.disabled end
 function f:IsMouseEnabled()return true end
 function f:GetAttribute(k)if k=='type' then return self.secure end end
 function f:GetParent()return self.parent end
 function f:GetChildren()return unpack(self.children) end
 function f:GetNumChildren()return #self.children end
 function f:GetText()return self.name end
 function f:GetRect()return self.x,self.y+(self.parent and self.parent.offset or 0),self.w,self.h end
 function f:GetEffectiveScale()return 1 end
 function f:GetScript(k)if k=='OnClick' then return self.click end end
 function f:click()self.clicks=self.clicks+1 end
 function f:Click(k)assert(k=='LeftButton');self:click()end
 function f:Hide()self.hidden=true end
 return f
end
function IsInGroup()return false end
OddJobsFrame=widget(nil,'Frame',30,100,600,400)
local root=OddJobsFrame
local a=widget(root,'Button',40,444,100,30)
local b=widget(root,'Button',165,444,100,30)
local c=widget(root,'Button',40,390,150,32)
local d=widget(root,'Button',260,390,100,32)
local junk=widget(root,'Button',145,444,12,30);junk.locked=true
local junk2=widget(root,'Button',145,444,12,30);junk2.secure='macro'
local junk3=widget(root,'Button',145,444,12,30);junk3.disabled=true
local junk4=widget(root,'Button',145,444,12,30);junk4.forbidden=true
local popup=widget(nil,'Frame',40,280,180,95)
OddJobsDropdownPopup=popup;popup.hidden=true
local sub=widget(popup,'Button',50,313,130,25)
function c:click()popup.hidden=false end
function sub:click()popup.hidden=true;self.clicks=self.clicks+1 end
local scroll=widget(root,'ScrollFrame',45,200,480,150)
function scroll:GetVerticalScroll()return self.offset or 0 end
function scroll:GetVerticalScrollRange()return 400 end
function scroll:SetVerticalScroll(s)self.offset=s end
local rows={}
for i=1,16 do
 rows[i]=widget(scroll,'Button',45,350-i*30,470,29)
 rows[i].item={key=i,data={name='Player'}}
end
local function start()
 if P.open then P:Close() end
 P:Open()
 assert(P.model.rows[1][1].label=='Navigate',P.model.rows[1][1].label)
 P.model.row=1;P.model.col=1;P:Act('select')
 assert(not P.open and not P.tool and P.addonNav and P.addonOutline:IsShown(),'start')
end
local function down(key)P.addonOutline.scripts.OnGamePadButtonDown(nil,key)end
local function up(key)P.addonOutline.scripts.OnGamePadButtonUp(nil,key)end
local function tap(key)down(key);up(key)end
local function tick()P.addonOutline.scripts.OnUpdate(nil,.2)end
local function at(b)assert(P.addonNav and P.addonNav.current.b==b,'wrong focus')end
start();at(a)
do
 local saved=root.children
 root.children={a}
 local function interrupted(set,restore)
  local count=a.clicks
  down('PAD1');set();P.addonOutline.scripts.OnUpdate(nil,.02);restore();tick()
  up('PAD1');assert(a.clicks==count,'stale action after an interrupted hold')
 end
 interrupted(function()a.hidden=true end,function()a.hidden=false end)
 interrupted(function()a.disabled=true end,function()a.disabled=false end)
 interrupted(function()a.locked=true end,function()a.locked=false end)
 interrupted(function()a.secure='macro' end,function()a.secure=nil end)
 interrupted(function()a.w=a.w+10 end,function()a.w=a.w-10 end)
 interrupted(function()a.x=a.x+10 end,function()a.x=a.x-10 end)
 interrupted(function()popup.hidden=false end,function()popup.hidden=true end)
 down('PAD2');popup.hidden=false;P.addonOutline.scripts.OnUpdate(nil,.02);popup.hidden=true
 up('PAD2');assert(P.addonNav and not root.hidden)
 local click=a.click
 for _,key in ipairs({'req','item'}) do
  a[key]={sender='Player',key=123,data={name='Herb'}};tick()
  down('PAD1');a.click=function()error('new handler ran')end;up('PAD1')
  assert(P.addonNav and a.clicks==0)
  a.click=click;tick()
  down('PAD1');a.name='New action';up('PAD1');assert(a.clicks==0)
  a.name=nil;a[key]=nil;tick()
 end
 root.children=saved
 down('PAD1');tick();up('PAD1');assert(a.clicks==1);a.clicks=0
end
do
 local e=widget(root,'Button',470,444,100,30)
 local f=widget(root,'Button',40,390,510,32)
 local g=widget(root,'Button',40,350,510,32)
 local h=widget(root,'Button',235,300,100,30)
 local j=widget(root,'Button',470,300,100,30)
 c.hidden=true;d.hidden=true;scroll.hidden=true
 local saved=C_GamePad
 local pad={buttons={true}}
 C_GamePad={GetActiveDeviceID=function()return 8 end,GetDeviceMappedState=function()return pad end,
  ButtonBindingToIndex=function(key)if key=='PADDRIGHT' then return 0 end end}
 down('PADDRIGHT');at(b);pad.buttons[1]=false;tick();tick();at(b)
 assert(not P.addonNav.repeatKey and not P.addonNav.keys.PADDRIGHT)
 tap('PADDLEFT');at(a)
 pad.buttons[1]=true;down('PADDRIGHT');tick();tick();at(e);up('PADDRIGHT')
 C_GamePad=saved
 tap('PADDDOWN');at(f);tap('PADDDOWN');at(g);tap('PADDDOWN');at(j)
 tap('PADDUP');at(g);tap('PADDUP');at(f);tap('PADDUP');at(e)
 tap('PADDLEFT');at(b);tap('PADDLEFT');at(a)
 for _,v in ipairs({e,f,g,h,j}) do v.hidden=true end
 c.hidden=false;d.hidden=false;scroll.hidden=false
end
tap('PADDRIGHT');at(b);tap('PAD1');assert(b.clicks==1)
tap('PADDLEFT');tap('PADDDOWN');at(c);tap('PAD1');at(sub);tap('PAD2');at(c);assert(popup.hidden)
tap('PAD1');tap('PAD1');at(c);assert(sub.clicks==1)
tap('PADDDOWN');at(rows[1])
for i=2,10 do tap('PADDDOWN');at(rows[i]) end
assert(scroll.offset>=149)
down('PAD1');rows[10].item.key='new';up('PAD1');assert(rows[10].clicks==0)
tap('PAD1');assert(rows[10].clicks==1)
assert(P.addonOutline.caption.text:find('Close'))
tap('PAD2');assert(root.hidden and not P.addonNav and not P.addonOutline:IsGamePadButtonEnabled())
root.hidden=false
CraftServicesFrame=widget(nil,'Frame',700,200,300,200)
local cr=widget(CraftServicesFrame,'Button',750,310,60,30)
start();tap('PADRSHOULDER');at(cr);tap('PAD1');assert(cr.clicks==1)
CraftServicesFrame.hidden=true;tick();assert(not P.addonNav)
start();P.auctionOpen=true;tick();assert(not P.addonNav);P.auctionOpen=nil
start();combat=true;tick();assert(not P.addonNav and not P.addonOutline:IsShown());combat=false
start();P.padInactive=true;tick();assert(not P.addonNav);P.padInactive=nil
start();root.hidden=true;tick();assert(not P.addonNav and not P:AddonShortcut())
root.hidden=false

assert(not root.hidden)
-- Switching off navigation, blocked input or lost focus must never hide the window.
start();PadChat_Toggle();assert(not root.hidden and not P.addonNav)
start();down('PAD2');combat=true;up('PAD2');combat=false;assert(not P.addonNav and not root.hidden)
start();down('PAD2');root.locked=true;up('PAD2');root.locked=nil;assert(not root.hidden and not P.addonNav)
start();down('PAD2');local original=OddJobsFrame;OddJobsFrame=widget(nil,'Frame',20,20,100,100)
up('PAD2');assert(not root.hidden and not OddJobsFrame.hidden and not P.addonNav);OddJobsFrame=original
-- Back may dismiss the current layer only, even if a popup closes between edges.
start();popup.hidden=false;tick();at(sub);assert(P.addonOutline.caption.text:find('Back'))
down('PAD2');popup.hidden=true;up('PAD2');assert(P.addonNav and not root.hidden)
down('PAD2');popup.hidden=false;up('PAD2');assert(P.addonNav and not popup.hidden)
tap('PAD2');assert(popup.hidden and not root.hidden)
local price=widget(nil,'Frame',40,220,200,120)
OddJobsPriceFrame=price;price.edit=widget(price,'EditBox',50,255,80,20)
focus=price.edit;function price:Hide() self.hidden=true;focus=nil end
tick();assert(P.addonNav and not P.addonNav.current)
tap('PAD2');assert(price.hidden and P.addonNav and not root.hidden)
tap('PAD2');assert(root.hidden and not P.addonNav)
-- Keep a close path on a page without any usable controls.
local children=root.children;root.hidden=false;root.children={}
start();tap('PAD1');assert(not root.hidden);tap('PAD2');assert(root.hidden and not P.addonNav)
root.children=children;root.hidden=false;CraftServicesFrame.hidden=false
start();tap('PADRSHOULDER');at(cr);tap('PAD2');assert(not CraftServicesFrame.hidden and not root.hidden)
UISpecialFrames={'CraftServicesFrame'}
start();tap('PADRSHOULDER');at(cr);tap('PAD2');assert(CraftServicesFrame.hidden and not root.hidden)
start();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'GAME_PAD_DISCONNECTED',1);assert(not P.addonNav)
assert(not root.hidden and #sent==sentBefore and #deliveries==0)
""")
print('PASS original controls, native dropdown, shoulder switching, scroll, stale rows, protected controls and cleanup')
