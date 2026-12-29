"""Keep target attribution bounded and separate from PadChat failure handling."""
from pathlib import Path
src=Path(__file__).with_name('test-ah-focus-recovery.py')
ns={'__file__':str(src)}
exec(compile(src.read_text().split('cases={')[0],str(src),'exec'),ns)
case="""
P.db.detailDisabled=nil
P.db.controllerReports=nil
P.db.coreTransitions=nil
C_AddOns={GetAddOnInfo=function(id) if id=='TestAddon' then return id end end}
local action='SetPreferredGamepadInteractTarget()'
local prior=P.db.lastBlockedAction
for i=1,200 do event('ADDON_ACTION_FORBIDDEN','TestAddon',action) end
local history=P.db.controllerReports
assert(#history==1 and history[1].count==200 and history[1].owner=='TestAddon' and history[1].context=='open')
assert(not P.auctionPaused and not P.tvActionFailed and prior==P.db.lastBlockedAction)
event('ADDON_ACTION_BLOCKED','unverified',action)
assert(#history==2 and history[2].owner=='external')
P.db.detailDisabled=true
event('ADDON_ACTION_BLOCKED','TestAddon',action)
assert(#history==2)
P.db.detailDisabled=nil
GamepadSharedUtility={InputBindingManager={}}
function issecurevariable() return false,'TestAddon' end
P:TraceCore('tick')
assert(P.db.coreTransitions[1].owner=='TestAddon' and P.db.coreTransitions[1].status=='external')
for i=1,20 do
 visit('CLOSED')
 event('ADDON_ACTION_BLOCKED','TestAddon',action)
 visit('SHOW')
 event('ADDON_ACTION_BLOCKED','TestAddon',action)
end
assert(#history==16 and history[15].context=='exit' and history[16].context=='open')
assert(not P.auctionPaused and not P.tvActionFailed)
P:TraceMenuStep('ahWheel');P:TraceMenuStep('ahFind');P:TraceMenuStep('not-a-real-code')
visit('CLOSED')
P.directChatSending=true
event('ADDON_ACTION_BLOCKED','PadChat','UNKNOWN()')
assert(P.tvActionFailed and P.db.blockedHistory[1].sending and P.db.firstBlocks[1].sending)
local steps=P.db.blockSteps
assert(steps and #steps<=6 and steps[#steps]:find('blocked'))
assert(table.concat(steps):find('find%-recipe') and not table.concat(steps):find('not%-a%-real'))
assert(#sent==initial and #deliveries==0)
"""
exec(compile(ns['prefix']+ns['fixture']+case+'""")',str(src),'exec'),{'__file__':str(src)})
print('PASS foreign notices never pause PadChat, attribution bounded, sending classified')
