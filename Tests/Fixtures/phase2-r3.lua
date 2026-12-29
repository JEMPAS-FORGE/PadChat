local m=GamepadSharedUtility.InputBindingManager
local manager={isUIFocused=false}
GamepadMode.FrameControlsManager=manager
local owner=P.openBindingOwner
local function fire(name,val) owner.scripts.OnEvent(owner,name,val) end
report={overridesInsideNative=0, cleanupsInsideNative=0, duringAuction=0, duringCrossbarReturn=0, early=0, reacquired=0}
local context='rest'
local native=false
local clearRaw,writeRaw=ClearOverrideBindings,SetOverrideBinding
function ClearOverrideBindings(f)
 if bindings.PADRSTICK and bindings.PADRSTICK.owner==f then
  if native then report.cleanupsInsideNative=report.cleanupsInsideNative+1 end
  if context=='post' then report.duringCrossbarReturn=report.duringCrossbarReturn+1 end
 end
 return clearRaw(f)
end
function SetOverrideBinding(f,prio,k,id)
 if k=='PADRSTICK' then
  if native then report.overridesInsideNative=report.overridesInsideNative+1 end
  if P.auctionOpen then report.duringAuction=report.duringAuction+1 end
  if context=='stack' then report.early=report.early+1 end
 end
 return writeRaw(f,prio,k,id)
end
local function cross(state)
 left=state;context='post'
 GamepadMode.OnCrossBarModifierChanged('left',state)
 context='rest'
end
local function panel()
 return {type='InputBindingSet',treatBindsAsCore=false,BindAll=function() end,RunOnBuried=function() end,Iterator=function() return pairs({}) end}
end
local hazard=false
m:BindToCoreBindingActive(function(active)
 assert(active~=m.currentCoreBindingActive)
 if hazard and not active then
  -- Inject a modifier edge in the listener gap as a stress case only.
  native=true;cross(true);native=false
 end
end)
local p=panel()
m:AddBindingSet(p)
context='stack';cross(true);poll();context='rest'
assert(not bindings.PADRSTICK)
cross(false);m:RemoveSet(p)
hazard=true;m:AddBindingSet(p);hazard=false
poll();assert(not bindings.PADRSTICK)
cross(false);m:RemoveSet(p)
-- Normal opening order, then pre-SHOW visibility and late CLOSED delivery.
for i=1,3 do
 trigger(true);assert(bindings.PADRSTICK)
 if i==1 then fire('AUCTION_HOUSE_SHOW')
 elseif i==2 then AuctionHouseFrame={IsVisible=function()return true end}
 else fire('AUCTION_HOUSE_SHOW');fire('AUCTION_HOUSE_CLOSED');manager.isUIFocused=true end
 cross(false);poll();assert(not bindings.PADRSTICK)
 if i==2 then fire('AUCTION_HOUSE_SHOW');AuctionHouseFrame=nil end
 if i~=3 then fire('AUCTION_HOUSE_CLOSED') end
 manager.isUIFocused=false
 clock=clock+1;owner.scripts.OnUpdate(owner,.05)
end
for i=1,30 do
 trigger(true);assert(bindings.PADRSTICK)
 fire('AUCTION_HOUSE_SHOW');m:AddBindingSet(p);poll()
 assert(not bindings.PADRSTICK)
 manager.isUIFocused=true
 fire('GAME_PAD_ACTIVE_CHANGED',false);poll()
 if i%2==0 then fire('GAME_PAD_ACTIVE_CHANGED',true);poll() end
 if i%3==0 then fire('AUCTION_HOUSE_CLOSED') end
 assert(not bindings.PADRSTICK)
 manager.isUIFocused=false;m:RemoveSet(p)
 if i%3~=0 then fire('AUCTION_HOUSE_CLOSED') end
 fire('GAME_PAD_ACTIVE_CHANGED',true);poll()
 assert(bindings.PADRSTICK)
 report.reacquired=report.reacquired+1
 trigger(false);assert(not bindings.PADRSTICK)
 clock=clock+1;owner.scripts.OnUpdate(owner,.05)
end
assert(report.duringAuction==0 and report.early==0)
press(true);press(false);assert(plain==1)
trigger(true);press(true);press(false);trigger(false)
assert(plain==1 and P.lastVoiceR3Edge=='up')
