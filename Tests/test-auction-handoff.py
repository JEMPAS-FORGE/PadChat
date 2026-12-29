"""Protect native menu handoff against a queued R3 refresh and device events."""
from pathlib import Path
src=Path(__file__).with_name("test-r3-context.py")
base=src.read_text(encoding="utf8").split("local function dispatch(k,edge)")[0]
env={'__file__':str(src)}
case="""
local o=P.openBindingOwner
local owner
for _,f in pairs(widgets) do if f.events and f.events.UPDATE_BINDINGS then owner=f end end
local function event(e) o.scripts.OnEvent(o,e) end
local function update() owner.scripts.OnEvent(owner,'UPDATE_BINDINGS') end
local queue={}
C_Timer.After=function(_,f) table.insert(queue,f) end
local function flush() local old=queue;queue={};for _,f in ipairs(old) do f() end end
local function frame(t) clock=clock+t;o.scripts.OnUpdate(o,.04);flush() end
local calls=0
for _,n in ipairs({'ClearOverrideBindings','SetOverrideBindingClick','SetOverrideBinding'}) do
 local orig=_G[n];_G[n]=function(...) calls=calls+1;return orig(...) end
end
local visible=true
GamepadMode={FrameControlsManager={isUIFocused=true}}
map[key]=nil
update()
event('AUCTION_HOUSE_SHOW')
AuctionHouseFrame={IsVisible=function() return visible end}
flush()
assert(writes==0 and calls==0,'Queued R3 changed bindings during visit. Context writes after initial setup '..writes..', override calls '..calls)
update();flush()
event('AUCTION_HOUSE_CLOSED');frame(.4)
assert(writes==0 and calls==0,'Still visible')
visible=false;frame(.02)
assert(writes==0 and calls==0,'Still UI focused')
GamepadMode.FrameControlsManager.isUIFocused=false
frame(.5);frame(.5)
assert(writes==0 and map[key]==nil and bindings[key].name==voice and map.PADRSTICK==ping and calls==0,'Keep the temporary chord without writing the gameplay context')
event('AUCTION_HOUSE_SHOW')
event('GAME_PAD_CONNECTED');flush();frame(.3)
assert(calls==0,'Device refresh while open')
event('AUCTION_HOUSE_CLOSED');frame(.05)
assert(calls==0,'Device refresh during close')
event('AUCTION_HOUSE_SHOW');frame(.6)
assert(calls==0,'Closed timer leaked into next visit')
event('AUCTION_HOUSE_CLOSED');combat=true;frame(.6);assert(calls==0)
combat=false;frame(.3);flush()
assert(calls>0 and map.PADRSTICK==ping)
local total=calls;frame(.7);frame(.7);assert(total==calls,'Refresh loop')
function GetServerTime() return 1797760000 end
function debugstack() return 'private /InputBindingManager.lua:42: /MainActionBarFrame.lua:373: /FrameControlsManager.lua:122: /FrameControlsManager.lua:690: private' end
local sentBefore=#sent
event('AUCTION_HOUSE_SHOW');event('AUCTION_HOUSE_CLOSED')
o.scripts.OnEvent(o,'ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
flush();frame(.5)
assert(P.tvActionFailed and not bindings['CTRL-SHIFT-F10'] and bindings['CTRL-SHIFT-F2'])
assert(P.db.lastBlockedAt==1797760000 and P.db.lastBlockedContext=='auction exit')
assert(P.db.lastBlockedSource=='InputBindingManager:42 MainActionBarFrame:373 FrameControlsManager:122 FrameControlsManager:690',P.db.lastBlockedSource)
assert(#sent==sentBefore)
"""
exec(compile(base+case+'""")',str(src),'exec'),env)
print("PASS auction transition, delayed R3, reconnect, rapid reopen, lockout, source diagnostics")
