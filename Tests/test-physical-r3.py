from pathlib import Path
import hashlib
import json
import runpy
import xml.etree.ElementTree as ET

here = Path(__file__).resolve().parents[1]
lua = runpy.run_path(str(here/'Tests/test-runtime.py'))['l']
source = here/'API/HoldBindings.lua'
def pinned(path, sha):
    data = path.read_bytes()
    assert hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest() == sha
    return data.decode()
lua.execute("""
GamepadMode={}
CallbackRegistryMixin={}
function Mixin(f)
 f.OnLoad=CallbackRegistryMixin.OnLoad
 function f:GenerateCallbackEvents() end
 function f:RegisterCallback(key,callback,owner) self[key]=function(...) callback(owner,...) end end
 function f:TriggerEvent(key,...) if self[key] then self[key](...) end end
 return f
end
function CallbackRegistryMixin.OnLoad() end
EventUtil={ContinueOnVariablesLoaded=function() end}
RadialWheelFrameMixin={}
InputUtil={IsGamepadUIEnabled=function() return true end}
""")
lua.execute(pinned(source,'c33a2e2e58f8249131b70204b0480fa4fedcca84'))
lua.execute(pinned(here/'API/Blizzard_PingUI.lua','95008f1284208c614b68104a96515e5f323aaca0'))
action = ET.parse(here/'PadChat/Bindings.xml').find(".//Binding[@name='PADCHAT_VOICE_R3']")
lua.globals().voiceEdge=lua.eval('function(keystate) '+action.text+' end')
lua.execute("""
local ping,voice='TOGGLEPINGSYSTEM','PADCHAT_VOICE_R3'
Enum={BindingContext={GamepadModeInGameCore=9},PingMode={KeyDown=1}}
local core, chord, left, stick=true,voice,false,false
GamepadSharedUtility={InputBindingManager=setmetatable({IsOnlyCoreBindingSetActive=function() error('Do not enter the native binding stack') end},
 {__index=function(_,k) if k=='currentCoreBindingActive' then return core end end})}
C_KeyBindings={IsBindingContextActive=function() return true end,GetBindingContextForAction=function() return 9 end}
function SetBinding() error('Fixture starts with existing context binding') end
function GetBindingKey(action) if action==ping then return 'PADRSTICK' end end
function GetBindingAction(key,over,ctx)
 assert(ctx==9)
 if key=='SHIFT-PADRSTICK' then return chord end
 if key=='PADRSTICK' then return over and bindings[key] and bindings[key].name or ping end
end
function P:ControllerBindingKey() return 'SHIFT-PADRSTICK' end
local right=false
function IsKeyDown(key) return key=='PADLTRIGGER' and left or key=='PADRTRIGGER' and right or key=='PADRSTICK' and stick or false end
function IsShiftKeyDown() return false end
local watcher
for _,f in pairs(widgets) do
 if f~=P.openBindingOwner and f.events and f.events.PLAYER_LEAVING_WORLD then watcher=f end
end
local function event(e) watcher.scripts.OnEvent(watcher,e) end
local function poll() if watcher.scripts.OnUpdate then watcher.scripts.OnUpdate(watcher,0.016) end end
local function trigger(down)
 left=down;GamepadMode.OnCrossBarModifierChanged('left',down);poll()
end
local plain=0
local wheels=0
local wheelRelease=0
PingManager={DeterminePingTargetAndSend=function() plain=plain+1 end}
C_Timer.NewTimer=function(_,fn) return {fire=fn,Cancel=function(self) self.cancelled=true end} end
PingListenerFrame=setmetatable({GetPingMode=function() return 1 end,SetCursorPositions=function() end,
 Show=function() end,Hide=function() end,BeginPendingPing=function(self) wheels=wheels+1;self.pendingPingInfo=true end,
 EndPendingPing=function(self) wheelRelease=wheelRelease+1;self.pendingPingInfo=nil end},{__index=PingListenerFrameMixin})
local function press(down)
 stick=down
 if GetBindingAction('PADRSTICK',true,9)==voice then voiceEdge(down and 'down' or 'up')
 else
  GamepadMode.TogglePingSystem(down)
  if not down and PingListenerFrame.pendingPingInfo then PingFrameMixin.EndGamepadStickSelection() end
 end
end
local function hold()
 local timer=PingListenerFrame.radialTimer
 if timer and not timer.cancelled then timer.fire() end
end
local saved=P.db.voiceOptions
saved.pad='RSTICK';saved.padMod='LTRIGGER';saved.enabled=true;saved.autoDefault=nil
local register=GamepadMode.RegisterCrossBarModifierStateChanged
local dispatch=GamepadMode.OnCrossBarModifierChanged
local inside=false
GamepadMode.OnCrossBarModifierChanged=function(...)
 inside=true
 dispatch(...)
 inside=false
end
local write=SetOverrideBinding
function SetOverrideBinding(...)
 assert(not inside,'R3 binding modified during native dispatch')
 return write(...)
end
local writes=0
GamepadMode.RegisterCrossBarModifierStateChanged=function(...)
 writes=writes+1
 return register(...)
end
P:Close();focus=nil;P:ApplyVoiceBindings()
assert(writes==0,'PadChat registered inside the native modifier dispatcher')
GamepadMode.FrameControlsManager={isUIFocused=true}
trigger(true);assert(not bindings.PADRSTICK);trigger(false)
GamepadMode.FrameControlsManager.isUIFocused=false
AuctionHouseFrame={IsVisible=function() return true end}
trigger(true);assert(not bindings.PADRSTICK);trigger(false)
local ahOwner=P.openBindingOwner
ahOwner.scripts.OnEvent(ahOwner,'AUCTION_HOUSE_SHOW')
AuctionHouseFrame=nil
trigger(true);assert(not bindings.PADRSTICK);trigger(false)
ahOwner.scripts.OnEvent(ahOwner,'AUCTION_HOUSE_CLOSED')
trigger(true);assert(bindings.PADRSTICK,'L2+R3 lost during return to gameplay');trigger(false)
assert(not bindings.PADRSTICK)
local function input(on)
 P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'GAME_PAD_ACTIVE_CHANGED',on)
end
input(false);trigger(true);assert(not bindings.PADRSTICK);trigger(false)
input(true);trigger(true);assert(bindings.PADRSTICK)
input(false);poll();assert(not bindings.PADRSTICK);trigger(false);input(true)
TradeFrame={IsVisible=function() return true end}
trigger(true);assert(not bindings.PADRSTICK);trigger(false)
TradeFrame=nil
press(true);press(false);assert(plain==1)
press(true);hold();press(false);assert(wheels==1 and wheelRelease==1)
for i=1,5 do
 trigger(true);press(true)
 if i%2==0 then hold();trigger(false);assert(bindings.PADRSTICK) end
 press(false);trigger(false)
 assert(not bindings.PADRSTICK and P.lastVoiceR3Edge=='up')
end
assert(plain==1 and wheels==1)
right=true;trigger(true);assert(not bindings.PADRSTICK);trigger(false);right=false
trigger(true);focus=P.pttBox;poll();assert(bindings.PADRSTICK)
focus=nil;trigger(false);assert(not bindings.PADRSTICK)
press(true);trigger(true);hold();press(false);poll();assert(bindings.PADRSTICK)
press(true);press(false);trigger(false);assert(wheels==2 and wheelRelease==2 and plain==1)
core=false;trigger(true);assert(not bindings.PADRSTICK);trigger(false);core=true
chord='ANOTHER_ADDON';trigger(true);assert(not bindings.PADRSTICK);trigger(false);chord=voice
bindings.PADRSTICK={name='OTHER',owner={}};trigger(true);assert(bindings.PADRSTICK.name=='OTHER')
trigger(false);bindings.PADRSTICK=nil
trigger(true);core=false;poll();assert(not bindings.PADRSTICK);trigger(false);core=true
trigger(true);saved.enabled=false;poll();assert(not bindings.PADRSTICK)
saved.enabled=true;trigger(false);saved.pad='SHARE';trigger(true);assert(not bindings.PADRSTICK)
saved.pad='RSTICK';trigger(false);trigger(true);event('GAME_PAD_DISCONNECTED');assert(not bindings.PADRSTICK)
poll();assert(not bindings.PADRSTICK,'Rearmed a disconnected controller while still held')
trigger(false);trigger(true)
local owner=bindings.PADRSTICK.owner
assert(owner.driver[1]=='combat')
combat=true
-- Execute the actual state snippet as the simulated secure driver.
local snippet=assert(loadstring(owner.attrs['_onstate-combat']))
setfenv(snippet,{self={ClearBindings=function() bindings.PADRSTICK=nil end},newstate='active'});snippet()
event('PLAYER_REGEN_DISABLED');assert(not bindings.PADRSTICK);trigger(false);trigger(true);assert(not bindings.PADRSTICK)
combat=false;trigger(false);press(true);press(false);assert(plain==2)
""")
print('PASS physical L2, native R3 tap/hold, both release orders, raw-first, remaps, menu, feature disable, disconnect and combat fallback.')
