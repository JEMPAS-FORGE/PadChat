-- Synthetic events. The keyboard, voice and timer callbacks here are the addon's own.
local seed,recovery,attempt,prompt,n=...
local function random(m)seed=(seed*48271)%2147483647;return (seed%m)+1 end
P:InitDB();P.db.controllerBlockSeen=recovery
local o=P.openBindingOwner
local function fire(...)o.scripts.OnEvent(o,...) end
fire('ADDON_LOADED','PadChat');fire('PLAYER_LOGIN')
P:Open();P:SetText('keep');P:Close()
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v)self.enabled=v end
function mt:IsGamePadButtonEnabled()return self.enabled end
P:RememberVoiceChannel('SAY')
P.db.voiceOptions.draftFirst=false
if prompt then
 assert(P:ShowReloadPrompt('reload'))
 P.reloadPrompt.cancel.scripts.OnClick()
 assert(not P.reloadPrompt:IsShown() and not bindings.PAD1 and not bindings.PAD2 and not bindings.ESCAPE)
 assert(P:ShowReloadPrompt('reload'))
 combat=true;fire('PLAYER_REGEN_DISABLED');P.reloadPrompt:Hide()
 combat=false;fire('PLAYER_REGEN_ENABLED')
 assert(not bindings.PAD1 and not bindings.PAD2 and not bindings.ESCAPE and not P.reloadCleanupPending)
end
local q={}
C_Timer.After=function(t,f)q[#q+1]={clock+t,f} end
local function tick(t)
 clock=clock+t
 local pending=q;q={}
 for _,cb in ipairs(pending)do if cb[1]<=clock then cb[2]()else q[#q+1]=cb end end
 o.scripts.OnUpdate(o,t)
end
local writes,combatCalls=0,0
for _,name in ipairs({'SetOverrideBinding','SetOverrideBindingClick','ClearOverrideBindings'})do
 local fn=_G[name]
 _G[name]=function(...)
  writes=writes+1
  if combat then combatCalls=combatCalls+1 end
  return fn(...)
 end
end
local frameShown,popup
local ah={IsVisible=function()return frameShown end}
AuctionHouseFrame=ah
local nav={activeInfo={frame=ah}}
SmartNavigation=nav
local mgr={};local pop={visiblePopups={}}
GamepadMode={FrameControlsManager=mgr,PopupHandler=pop}
local manager
GamepadSharedUtility={}
StaticPopup1={IsVisible=function()return popup end}
local errors={};local first={};local checked=0
local function record(err,sequence)
 errors[err]=(errors[err] or 0)+1
 first[err]=first[err] or table.concat(sequence,',')
end
local initial=#sent
for i=1,n do
 local seq={}
 local events={'CLOSED','HIDE','GROUP','CACHE','FOCUS','NAV','MOUSE','PAD','CONNECT','COMBAT','POPUP','DISMISS'}
 for j=#events,2,-1 do local k=random(j);events[j],events[k]=events[k],events[j] end
 manager={currentCoreBindingActive=false,bindingSetStack={{treatBindsAsCore=false}}}
 GamepadSharedUtility.InputBindingManager=manager
 frameShown=true;mgr.isUIFocused=true;mgr.focusedFrame=ah
 nav.bindingActive=true;nav.activeInfo={frame=ah}
 fire('AUCTION_HOUSE_SHOW')
 fire('GAME_PAD_DISCONNECTED')
 local closed=false
 local function evt(e)
  if e=='CLOSED' then fire('AUCTION_HOUSE_CLOSED');closed=true
  elseif e=='HIDE' then frameShown=false
  elseif e=='GROUP' then manager.bindingSetStack={}
  elseif e=='CACHE' then manager.currentCoreBindingActive=true
  elseif e=='FOCUS' then
   mgr.isUIFocused=false;mgr.focusedFrame=nil
   if i%2==0 then nav.activeInfo=nil end
  elseif e=='NAV' then nav.bindingActive=false
  elseif e=='MOUSE' then fire('GAME_PAD_ACTIVE_CHANGED',false)
  elseif e=='PAD' then fire('GAME_PAD_ACTIVE_CHANGED',true)
  elseif e=='CONNECT' then fire('GAME_PAD_CONNECTED')
  elseif e=='COMBAT' then combat=true;fire('PLAYER_REGEN_DISABLED');tick(.19);combat=false;fire('PLAYER_REGEN_ENABLED')
  elseif e=='POPUP' then popup=true;pop.visiblePopups={StaticPopup1}
  elseif e=='DISMISS' then popup=false;pop.visiblePopups={} end
 end
 local recorded={}
 for j,e in ipairs(events)do
  seq[#seq+1]=e
  local prev=writes
  evt(e);tick(({.01,.04,.16,.31})[random(4)])
  local pending=not closed or frameShown or mgr.isUIFocused or not manager.currentCoreBindingActive or next(manager.bindingSetStack)
  local reason=pending and 'transition' or nav.bindingActive and 'navigation' or popup and 'popup'
  if reason then
   checked=checked+1
   local function fault(tag)
    local key=tag..'-'..reason
    if not recorded[key] then record(key,seq);recorded[key]=true end
   end
   if writes>prev then fault(e=='COMBAT' and 'regen' or 'refresh') end
   if not frameShown and attempt=='keyboard' then
    PadChat_Toggle()
    if P.open then fault('keyboard');P:Close() end
   elseif not frameShown and attempt=='voice' then
    P:PrepareVoiceProbe()
    if P.pttBox:IsShown() then fault('probe') end
    P:PTTReleaseFocus();P:PreparePTT()
    if P.directVoiceToken then fault('ready') end
    if P.directVoiceToken or P.pttBox:IsShown() then fault('delivery') end
    P:AbortDirectVoice()
   end
  end
 end
 evt('DISMISS');evt('PAD')
 if i%3==0 then GamepadSharedUtility.InputBindingManager={bindingSetStack={}} end
 tick(.6);tick(.5);tick(.5)
 if P.tradeBindingPending or P.auctionSettleUntil then record('stuck',seq) end
 PadChat_Toggle()
 if not P.open then record('no-recovery',seq) else P:Close() end
 if P:GetText()~='keep' or #sent~=initial or focus then record('draft-or-focus',seq) end
end
assert(combatCalls==0)
return errors,first,checked
