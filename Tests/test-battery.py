"""Exercise the real TOC and mocked WoW gamepad readings, with no live input."""
from pathlib import Path
fixture=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute("+chr(39)*3+"\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
local messages={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) if text:find('Controller battery',1,true) then messages[#messages+1]=text end end}
local ticks=0
C_Timer.NewTicker=function(seconds,fn) assert(seconds==15);ticks=ticks+1;return fn end
local devices,active,values={},9,{[9]=3,[4]=0}
C_GamePad={GetAllDeviceIDs=function() return devices end,
 GetActiveDeviceID=function() return active end,
 GetPowerLevel=function(id) return values[id] end}
P:InitDB()
local owner=P.openBindingOwner
owner.scripts.OnEvent(owner,'PLAYER_LOGIN')
P:InitBattery()
assert(ticks==1 and P.batteryState=='Disconnected' and not P.keyboardBattery:IsShown())
local function event(name)
 P.batteryEvents.scripts.OnEvent(P.batteryEvents,name or 'GAME_PAD_POWER_CHANGED',123)
end
devices={9}
event('GAME_PAD_CONNECTED')
assert(P.batteryState=='High' and P.keyboardBattery:IsShown())
local map=P.screenBattery
assert(map and map:IsShown() and map.point[1]=='TOPRIGHT' and map.point[2]==UIParent)
assert(map.point[3]=='TOPRIGHT' and map.point[4]==-5 and map.point[5]==-5)
local w,h=map:GetSize()
local kw,kh=P.keyboardBattery:GetSize()
assert(w==24 and h==12 and kw==32 and kh==16)
-- Calendar right edge is about 34 UI units from the right on this layout.
assert(34+map.point[4]-w>=4 and -map.point[5]+h/2==11)
for _,parts in ipairs({map.cells,map.plug}) do
 for _,part in ipairs(parts) do
  assert(part.point[2]>=2 and part.point[2]+part.w<=w-4)
  assert(-part.point[3]>=2 and -part.point[3]+part.h<=h-2)
 end
end
Minimap=CreateFrame('Frame','TestMinimap')
owner.scripts.OnEvent(owner,'PLAYER_ENTERING_WORLD')
assert(P.screenBattery==map and not P.mapBattery)
P:PositionMinimapButton();Minimap:Hide()
assert(map:IsShown() and map.point[2]==UIParent)
messages={}
local function check(level,key)
 values[9]=level;event()
 assert(P.batteryState==key and map:IsShown() and P.keyboardBattery:IsShown())
 assert(map.unknown:IsShown()==(key=='Unknown') and map.plug[1]:IsShown()==(key=='Wired'))
 assert(map.cells[1]:IsShown()==(level~=nil and level>=0 and level<=3))
end
check(2,'Medium');check(1,'Low');check(1,'Low')
assert(#messages==1 and messages[1]:match('Low'))
check(5,'Unknown');check(1,'Low');assert(#messages==1)
combat=true;check(0,'Critical');event();combat=false
assert(#messages==2 and messages[2]:match('Critical'))
check(4,'Wired');check(5,'Unknown');check(nil,'Unknown');check(88,'Unknown')
local get=C_GamePad.GetPowerLevel
C_GamePad.GetPowerLevel=function() error('disconnected') end
event();assert(P.batteryState=='Unknown')
C_GamePad.GetPowerLevel=nil;event();assert(P.batteryState=='Unknown')
C_GamePad.GetPowerLevel=get;check(3,'High')
devices={9,4};active=4;P.batteryTicker()
assert(P.batteryState=='Critical' and #messages==3)
active=12;event();assert(P.batteryState=='Unknown')
active=9;P.batteryTicker();assert(P.batteryState=='High')
devices={};event('GAME_PAD_DISCONNECTED')
assert(not map:IsShown() and not P.keyboardBattery:IsShown())
devices={9};event('GAME_PAD_CONNECTED');P:Open();P:SetText('test draft');P:ShowOptions()
P:UXSetPage('Appearance')
assert(not P:UXDirty() and P.batteryStatus:GetText()=='Controller: High')
P.batteryChoice.scripts.OnClick()
assert(P:UXDirty() and P.pendingAppearance.battery=='Low only' and map:IsShown())
assert(P:UXSave() and not map:IsShown())
values[9]=1;event();assert(map:IsShown() and P.batteryStatus:GetText()=='Controller: Low')
local count=#messages
P.batteryChoice.scripts.OnClick()
assert(P.pendingAppearance.battery=='Off' and P:UXSave() and not map:IsShown())
values[9]=0;event();assert(not map:IsShown() and #messages==count)
SlashCmdList.PADCHAT('battery');assert(messages[#messages]:match('Critical'))
P.appearanceReset.scripts.OnClick()
assert(P.pendingAppearance.battery=='Always' and P:UXSave() and map:IsShown())
assert(P:GetText()=='test draft' and #sent==0 and P.db.appearanceWire=='PCA1;16;TOP;1;0')
C_GamePad=nil;event();assert(not map:IsShown() and not P.keyboardBattery:IsShown())
""")
print('Battery tests passed, including late minimap, reconnect, switching, levels, alerts, options and chat isolation.')
