"""Run the real deferred refresh dispatcher with independently timed native focus and binding changes."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-handoff.py')
parts=src.read_text().split("event('AUCTION_HOUSE_SHOW')\nevent('GAME_PAD_CONNECTED')")[0]
script=parts+"""
local m={currentCoreBindingActive=false,bindingSetStack={{treatBindsAsCore=false}}}
GamepadSharedUtility={InputBindingManager=m}
event('AUCTION_HOUSE_SHOW')
event('GAME_PAD_CONNECTED');flush()
event('AUCTION_HOUSE_CLOSED')
-- Frame focus clears first. A popup or a panel still owns the native controls.
for i=1,30 do frame(.03) end
assert(calls==0 and P.tradeBindingPending,'binding refresh during native ownership: '..calls)
m.currentCoreBindingActive=true
frame(.2)
assert(calls==0,'manager cache is ahead of stack')
m.bindingSetStack={}
m.currentCoreBindingActive=false
frame(.3)
assert(calls==0,'stack is ahead of cache')
m.currentCoreBindingActive=true
frame(.1);frame(.1)
assert(calls>0 and not P.tradeBindingPending,'no refresh after gameplay ownership returned')
local after=calls
for i=1,20 do frame(.1) end
assert(after==calls and writes==0 and map.PADRSTICK==ping,'duplicate refresh, saved binding change or lost ping')
""" + '"""' + '\nexec(compile(base+case+\'""")\',str(src),\'exec\'),env)\n'
exec(compile(script,str(src),'exec'),{'__file__':str(src)})
print('PASS deferred refresh waits for both native signals, then runs once')
