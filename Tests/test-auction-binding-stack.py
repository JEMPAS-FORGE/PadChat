"""Run the trigger monitor against Forever's actual input binding manager."""
from pathlib import Path
import hashlib
p=Path(__file__).resolve().parents[1]
file=p/'API/InputBindingStack-InputBindingManager.lua'
assert hashlib.sha256(file.read_bytes()).hexdigest()=='cc6a80ad885c329d98d330beF8442FE093E75CFC86C9054B8774D507F5FFD518'.lower()
src=p/'Tests/test-physical-r3.py'
base=src.read_text().split("assert(writes==0,'PadChat registered")[0]
env={'__file__':str(src)}
case="""
GamepadSharedUtility={BindingStack={}}
function InGlue() return false end
function InputUtil.RegisterForInterfaceTransitions() end
function InputUtil.RegisterGamepadInit() end
function InputUtil.RegisterGamepadUninit() end
""" + file.read_text().replace(chr(92),chr(92)*2)+"""
local m=GamepadSharedUtility.InputBindingManager
local function panel(core)
 return {type='InputBindingSet',treatBindsAsCore=core,BindAll=function() end,RunOnBuried=function() end,Iterator=function() return pairs({}) end}
end
local changes,sentBefore=0,#sent
m:BindToCoreBindingActive(function(active) changes=changes+1 end)
local owner=P.openBindingOwner
local function auctionEvent(key) owner.scripts.OnEvent(owner,key) end
local function switchInput(active)
 owner.scripts.OnEvent(owner,'GAME_PAD_ACTIVE_CHANGED',active)
 poll()
 assert(not bindings.PADRSTICK and not P.tvActionFailed)
end
GamepadMode.FrameControlsManager={isUIFocused=false}
local controls=GamepadMode.FrameControlsManager
for i=1,25 do
 local a,b=panel(false),panel(false)
 trigger(true);assert(bindings.PADRSTICK)
 auctionEvent('AUCTION_HOUSE_SHOW')
 m:AddBindingSet(a);poll();assert(not bindings.PADRSTICK and not m.currentCoreBindingActive)
 controls.isUIFocused=true
 m:AddBindingSet(b);poll()
 switchInput(false)
 controls.isUIFocused=false
 m:RemoveSet(a);poll();assert(not bindings.PADRSTICK)
 if i%2==1 then switchInput(true) end
 controls.isUIFocused=true
 m:RemoveSet(b);poll()
 assert(m.currentCoreBindingActive and not bindings.PADRSTICK)
 controls.isUIFocused=false
 if i%2==0 then switchInput(true) end
 poll();assert(not bindings.PADRSTICK)
 m:AddBindingSet(b)
 auctionEvent('AUCTION_HOUSE_CLOSED');poll();assert(not bindings.PADRSTICK)
 m:RemoveSet(b);poll();assert(m.currentCoreBindingActive and bindings.PADRSTICK)
 trigger(false);assert(not bindings.PADRSTICK)
end
assert(changes==100 and #m.bindingSetStack==0)
assert(writes==0 and #sent==sentBefore)
"""
exec(compile(base+case+'""")',str(src),'exec'),env)
print('PASS 25 mixed mouse/controller auction and popup cycles using Forever InputBindingManager')
