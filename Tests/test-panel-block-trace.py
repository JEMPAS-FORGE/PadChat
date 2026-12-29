"""Simulated player panel blocks and AH events stay separate from sampled state."""
from pathlib import Path
src=Path(__file__).with_name('test-ah-focus-recovery.py')
ns={'__file__':str(src)}
exec(compile(src.read_text().split('cases={')[0],str(src),'exec'),ns)
case="""
P.db.detailDisabled=nil
P.db.controllerReports=nil;P.db.otherControllerReports=nil;P.db.coreTransitions=nil
local now=100
GetTime=function() return now end
visit('CLOSED');now=105
local action='SetPreferredGamepadInteractTarget()'
local prior=P.db.lastBlockedAction
local writes=0
local function write() writes=writes+1 end
ClearOverrideBindings=write;SetOverrideBinding=write;SetOverrideBindingClick=write
C_AddOns={GetAddOnInfo=function(id) if id=='First' or id=='Second' then return id end end}
GamepadSharedUtility={InputBindingManager={}}
function issecurevariable() return false,'Second' end
P:TraceCore('tick')
assert(not P.db.otherControllerReports and P.db.coreTransitions[1].owner=='Second')
function debugstack() return 'PRIVATE /InputBindingManager.lua:42 /MainActionBarFrame.lua:373 /PRIVATE.lua:14' end
AuctionHouseFrame=nil
QuestFrame={IsShown=function()return true end}
for i=1,6 do
 event('ADDON_ACTION_BLOCKED','First',action)
 now=now+0.15
end
local r=P.db.otherControllerReports
assert(r and #r==1 and r[1].count==6 and r[1].visible=='quest',r and r[1].visible)
assert(r[1].owner=='First' and r[1].coreOwner=='Second' and r[1].kind=='blocked' and r[1].context=='other')
assert(r[1].source=='InputBindingManager:42 MainActionBarFrame:373')
assert(not r[1].route and not r[1].keyboard and not P.db.controllerReports)
now=now+5
event('ADDON_ACTION_BLOCKED','First',action)
assert(#r==2)
QuestFrame=nil;InspectFrame={IsShown=function() return true end}
event('ADDON_ACTION_BLOCKED','First',action)
event('ADDON_ACTION_FORBIDDEN','First',action)
assert(#r==4 and r[3].visible=='inspect' and r[4].kind=='forbidden')
event('ADDON_ACTION_BLOCKED','Private text',action)
assert(r[5].owner=='external')
P.db.detailDisabled=true
event('ADDON_ACTION_BLOCKED','First',action)
P.db.detailDisabled=nil
event('ADDON_ACTION_BLOCKED','First','OtherAction()')
assert(#r==5)
for i=1,30 do now=now+3;event('ADDON_ACTION_BLOCKED','First',action) end
assert(#r==16 and r[16].count==1)
assert(writes==0 and not P.auctionPaused and not P.tvActionFailed and prior==P.db.lastBlockedAction)
assert(#sent==initial and #deliveries==0)
visit('SHOW')
event('ADDON_ACTION_BLOCKED','First',action)
assert(#r==16 and #P.db.controllerReports==1 and P.db.controllerReports[1].context=='open')
"""
exec(compile(ns['prefix']+ns['fixture']+case+'""")',str(src),'exec'),{'__file__':str(src)})
print('PASS separate quest/inspect and auction traces, safe attribution, no side effects')
