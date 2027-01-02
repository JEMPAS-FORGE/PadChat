"""Exercise real settings, drag events and layout with mock WoW inputs."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split("l.execute('''\nP:InitDB()")[0],env)
env['l'].execute(r'''
local F=getmetatable(CreateFrame('Frame')).__index
local vw,vh,cx,cy=1600,900,100,540
function UIParent:GetWidth() return vw end
function UIParent:GetHeight() return vh end
function UIParent:GetEffectiveScale() return .8 end
function F:SetScale(s) self.scale=s end
function F:GetScale() return self.scale or 1 end
function F:GetEffectiveScale() return self:GetScale()*.8 end
function F:GetTop() return 650 end
function F:GetLeft() return 100 end
function F:GetSize() return self.w,self.h end
function GetCursorPosition()return cx,cy end
function IsMouseButtonDown()return true end
local family='sony'
function P:ControllerBindingMode()return family end
P:InitDB()
local o=P.openBindingOwner
o.scripts.OnEvent(o,'PLAYER_LOGIN')
P:Open();P:SetText('preserve');P:ShowOptions()
local function hit(key)
 local b=P.optionActions[key]
 assert(bindings[key] and bindings[key].owner==P.optionOwner)
 b.scripts.OnClick(b)
end
local function chosen()
 local b=P.uxControls[P.uxIndex]
 return b and b.text:GetText()
end
hit('PADDRIGHT');hit('PADDRIGHT');hit('PAD1')
assert(P.uxPage=='Appearance',P.uxPage)
for i=1,4 do hit('PADDDOWN');print('down',i,chosen()) end
assert(P.uxControls[P.uxIndex]==P.moveWindows,chosen())
for index,key in ipairs({'chat','market','settings','bank','wheel'}) do
 hit('PAD1')
 assert(P.uxPicker and P.uxPicker.selected==1)
 for i=2,index do hit('PADDDOWN') end
 hit('PAD1')
 assert(P.uxModal.kind=='move' and P.uxModal.target.value==key and P.moveOutline:IsShown())
 assert(P.uxModalText.text:find(family=='sony' and 'Cross' or 'A to save'))
 hit('PADDLEFT');hit('PADDDOWN')
 local x,y=P.uxModal.pos.x,P.uxModal.pos.y
 hit('PAD1')
 assert(P:WindowPosition(key).x==x and P:WindowPosition(key).y==y)
 assert(not P.uxModal and not P.moveOutline:IsShown() and not P:UXDirty())
 family='xbox'
end
local old=P:WindowPosition('chat').x
hit('PAD1');hit('PAD1');hit('PADDRIGHT');hit('PAD2')
assert(not P.uxModal and old==P:WindowPosition('chat').x)
hit('PAD1');for i=1,5 do hit('PADDDOWN') end;hit('PAD1')
assert(P.uxModal.kind=='dialog');hit('PAD2');assert(P:WindowPosition('chat'))
hit('PAD1');for i=1,5 do hit('PADDDOWN') end;hit('PAD1');hit('PADDLEFT');hit('PAD1')
assert(not P.db.windowPositions)
hit('PAD2');assert(not P.optionsFrame:IsShown() and not bindings.PAD1)
P:Open()
local g=P.frame.pcGrip
assert(g and P.optionsFrame.pcGrip)
g.scripts.OnDragStart(g);cx=5000;cy=-5000;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
assert(P:WindowPosition('chat').x==1 and P:WindowPosition('chat').y==1 and not g.scripts.OnUpdate)
P:Close();vw=960;vh=650;P:Open()
local pt=P.frame.point
assert(pt[1]=='TOPLEFT' and math.abs((pt[4]+780)*P.frame:GetScale()-vw+12)<.01)
assert(math.abs((-pt[5]+P.panelHeight)*P.frame:GetScale()-vh+12)<.01)
g.scripts.OnDragStart(g);combat=true;g.scripts.OnUpdate(g)
assert(not P.windowDrag and P:WindowPosition('chat').x==1)
combat=false;SlashCmdList.PADCHAT('resetwindows')
assert(not P.db.windowPositions and #sent==0 and P:GetText()=='preserve')
-- A drag anywhere on a wheel must not select the button under the release.
function F:SetTexCoord(...) self.uv={...} end
function F:SetRotation(a) self.angle=a end
P:Wheel()
local r=P.channelDial
local holder=r.carrier
g=holder.pcGrip
assert(g and g~=P.frame.pcGrip and not r.pcGuide)
P:NoteInput(false);P:DrawTools()
assert(r.help.text:find('Click a channel') and r.help.text:find('Drag to move'))
assert(r.help.text:find('Right-click centre to exit',1,true))
local over=false
function g:IsMouseOver()return over end
g.scripts.OnMouseDown(g,'RightButton');g.scripts.OnMouseUp(g,'RightButton')
assert(P.tool.wheel)
over=true;g.scripts.OnMouseUp(g,'RightButton');assert(P.tool.wheel)
g.scripts.OnMouseDown(g,'RightButton');g.scripts.OnMouseUp(g,'RightButton')
assert(not P.open and not P.tool and #sent==0)
P:Open();P:Wheel();assert(P.tool.wheel and P.channelDial==r)
P:NoteInput(true);P:DrawTools()
local draft=P:GetText()
local wheel=P.tool
local function drag(b,x,y)
 cx=200;cy=420
 if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,'LeftButton') end
 b.scripts.OnDragStart(b)
 assert(P.windowDrag.key=='wheel' and not wheel.aimed)
 local index=wheel.index
 r.buttons[5].scripts.OnEnter(r.buttons[5])
 P:ToolStick(0,0);P:ToolStick(0,-1);P:ToolStick(0,0)
 assert(wheel.index==index and not wheel.aimed)
 cx=x;cy=y;g.scripts.OnUpdate(g);b.scripts.OnDragStop(b)
 if b.scripts.OnClick then b.scripts.OnClick(b,'LeftButton') end
 assert(not P.windowDrag and not g.scripts.OnUpdate and P.tool==wheel and #sent==0)
end
P:ToolStick(0,0);P:ToolStick(-1,1);assert(wheel.aimed==8)
drag(g,5000,-5000)
assert(P:WindowPosition('wheel').x==1 and P:WindowPosition('wheel').y==1)
assert(not P:WindowPosition('chat') and not P:WindowPosition('market'))
drag(r.chatLists[2],-5000,5000)
assert(P:WindowPosition('wheel').x==0 and P:WindowPosition('wheel').y==0)
drag(r.chatLists[1],5000,-5000)
drag(r.buttons[8],-5000,5000)
drag(r.buttons[2],5000,-5000)
P:CloseTools();assert(P:GetText()==draft)
P:Wheel();wheel=P.tool
assert(r.carrier==holder and holder.point[2]==UIParent)
assert(math.abs((holder.point[4]+holder.w)*P.frame:GetScale()-vw+12)<.01)
assert(math.abs((-holder.point[5]+holder.h)*P.frame:GetScale()-vh+12)<.01)
vw=860;vh=590;P:RefitPanels()
assert(math.abs((holder.point[4]+holder.w)*P.frame:GetScale()-vw+12)<.01)
assert(math.abs((-holder.point[5]+holder.h)*P.frame:GetScale()-vh+12)<.01)
g.scripts.OnDragStart(g);combat=true;g.scripts.OnUpdate(g);combat=false
assert(not P.windowDrag and P:WindowPosition('wheel').x==1)
g.scripts.OnDragStart(g);P:CloseTools()
assert(not P.windowDrag and not g.scripts.OnUpdate and not holder:IsShown())
P:Wheel();local button=r.chatLists[1]
button.scripts.OnMouseDown(button,'LeftButton');button.scripts.OnClick(button,'LeftButton')
assert(P.tool.title:find('Inbox') and #sent==0)
P:CloseTools();P:ResetWindows();vw=960;vh=650
assert(not P:WindowPosition('wheel') and P:GetText()==draft)
P:Wheel();assert(holder.point[2]==P.frame);P:CloseTools()
g=P.frame.pcGrip
assert(g.w>=770 and g.h>=46)
local close=P.closeButton
close.scripts.OnMouseDown(close);close.scripts.OnDragStart(close);assert(P.windowDrag)
close.scripts.OnDragStop(close);close.scripts.OnClick(close);assert(P.open)
local house={IsShown=function()return true end,GetEffectiveScale=function()return 1 end,
 GetLeft=function()return 300 end,GetRight=function()return 700 end,
 GetTop=function()return 640 end,GetBottom=function()return 200 end}
AuctionHouseFrame=house;P.searchField={auction=true,house=house}
vw=2048;vh=1050;P.frame:SetScale(1)
cx=100*.8;cy=650*.8;g.scripts.OnDragStart(g)
cx=889*.8;cy=792*.8;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
assert(P:WindowPosition('market').dock=='right')
local function positioned(x,top)
 local pt=P.frame.point
 assert(pt[2]==UIParent and math.abs(pt[4]-x)<.01 and math.abs(pt[5]+vh-top)<.01)
end
positioned(883,800)
house.GetRight=function()return 740 end
P:PositionWindow(P.frame,'market',780,540,1);positioned(933,800)
house.GetLeft=function()return 900 end;house.GetRight=function()return 1400 end
cx=100*.8;cy=650*.8;g.scripts.OnDragStart(g);cx=349*.8;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
assert(P:WindowPosition('market').dock=='left');positioned(337,800)
cx=100*.8;cy=650*.8;g.scripts.OnDragStart(g);cx=563*.8;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
assert(not P:WindowPosition('market').dock);positioned(563,650)
P.db.showRecipeTopTen=true
-- The outside of the metal trim lines up with the AH on either side.
P.tool={book={},items={{}}};P.searchField.market=true
for _,theme in ipairs({'Alliance','Horde'}) do
 P.db.appearance={theme=theme}
 local w,h=1091,596
 local right,left=700,950
 house.GetRight=function()return right end;house.GetLeft=function()return 50 end
 vw=2200
 P:SavePosition('market',{x=.5,y=.5,dock='right'})
 local width,s=P:MarketSize(true,vw,vh,h,1,theme)
 assert(width==w and s==1)
 P:PositionWindow(P.frame,'market',w,h,s)
 positioned(875+8+28,800-62)
 house.GetLeft=function()return left end;house.GetRight=function()return 1400 end
 P:SavePosition('market',{x=.5,y=.5,dock='left'})
 P:PositionWindow(P.frame,'market',w,h,s)
 positioned(left/.8-8-w-28,800-62)
 left=775
 width,s=P:MarketSize(true,vw,vh,h,1,theme)
 assert(width==w and s<1 and s>.79)
 P:PositionWindow(P.frame,'market',w,h,s)
 assert(math.abs((P.frame.point[4]+w+28)*s+8-left/.8)<.01)
 assert(P.frame.point[4]*s-28*s>=11.99)
end
-- Drag the expanded book into the narrower gap, then pull it out again.
local draw=P.DrawTools
P.DrawTools=function()end
P.tool={book={},items={{}}};P.searchField.market=true
P:SavePosition('market',nil)
vw=1830
house.GetLeft=function()return 50 end;house.GetRight=function()return 700 end
P:PlaceKeyboard()
assert(not P:WindowPosition('market') and P.frame.scale<1 and P.frame.pcBookLeft==0)
assert(math.abs((P.frame.point[4]-28)*P.frame.scale-883)<.01)
house.GetLeft=function()return 810 end;house.GetRight=function()return 1420 end
P:RefreshMarketDock()
assert(P.frame.pcBookLeft==311 and not P:WindowPosition('market'))
assert(math.abs((P.frame.point[4]+780+28)*P.frame.scale+8-810/.8)<.01)
house.GetLeft=function()return 50 end;house.GetRight=function()return 700 end
-- A manual position keeps the same body anchor when the drawer flips or closes.
for _,x in ipairs({.25,.85}) do
 P:SavePosition('market',{x=x,y=.5});P:PlaceKeyboard()
 local anchor=P.frame.point[4]
 assert(P.frame.pcBookLeft==(x>.5 and 311 or 0))
 P.db.showRecipeTopTen=false;P:PlaceKeyboard()
 assert(math.abs(anchor-P.frame.point[4])<.01)
 P.db.showRecipeTopTen=true;P:PlaceKeyboard()
 assert(math.abs(anchor-P.frame.point[4])<.01)
end
P:SavePosition('market',{x=.25,y=.5});P:PlaceKeyboard()
assert(g.w==774 and P.frame.w==780 and P.frame.pcBookSpan==1091 and P.frame.scale==1)
cx=100*.8;cy=650*.8;g.scripts.OnDragStart(g)
cx=911*.8;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
local fit=P.frame.scale
assert(P:WindowPosition('market').dock=='right' and fit<1 and P.frame.w==780 and P.frame.pcBookSpan==1091)
assert(math.abs((P.frame.point[4]-28)*fit-883)<.01)
assert(math.abs((P.frame.point[4]+1091+28)*fit-vw+12)<.01)
cx=100*.8;g.scripts.OnDragStart(g);cx=500*.8;g.scripts.OnUpdate(g);g.scripts.OnDragStop(g)
assert(not P:WindowPosition('market').dock and P.frame.scale==1)
P.DrawTools=draw;P.tool=nil;P.searchField.market=nil
P.db.appearance={};P:SavePosition('market',nil);P:PlaceKeyboard()
assert(g.w==774 and P.frame.w==780)
house.IsForbidden=function()return true end
cx=100*.8;g.scripts.OnDragStart(g);cx=349*.8;g.scripts.OnDragStop(g)
assert(not P:WindowPosition('market').dock)
-- The projecting crest and outer rails also frame the chat and settings panels.
P.searchField=nil
for _,theme in ipairs({'Horde','Alliance'}) do
 P.db.appearance={theme=theme,keyboardSize=1.3}
 P.pendingAppearance=P.db.appearance
 for _,res in ipairs({{720,450},{1440,900}})do
  vw,vh=res[1],res[2]
  for _,n in ipairs({0,1})do
   for _,key in ipairs({'chat','settings'})do
    P:SavePosition(key,{x=n,y=n})
    local f=P.frame
    if key=='chat' then P:PlaceKeyboard() else f=P.optionsFrame;f.padchatFit() end
    local s=f:GetScale()
    local x,y=f.point[4]*s,-f.point[5]*s
    assert(x-28*s>=11.99 and y-62*s>=11.99)
    assert(x+(f.w+28)*s<=vw-11.99 and y+(f.h+15)*s<=vh-11.99)
   end
  end
 end
end
local g=P.frame.pcGrip
local key=P:MainWindowKey()
local saved=P:WindowPosition(key)
g.scripts.OnDragStart(g)
assert(P.windowDrag)
vw=vw-120
g.scripts.OnDragStop(g)
assert(not P.windowDrag and not g.scripts.OnUpdate and P:WindowPosition(key)==saved)
print('PASS D-pad, title drag, scaled auction snapping, detach, reset, combat and draft')
''')
