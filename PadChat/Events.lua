local name,P=...
-- Keep only fixed stage labels. Never store the player, GUID or text.
local whisperStages={handoff='WoW chat handoff',picker='player list',name='name search',review='recipient check',draft='private draft'}
local function whisperStage()
 if P.tellHandoff or P.menuTell then return 'handoff' end
 if not P.open then return end
 local title=P.tool and P.tool.title
 if title=='Confirm whisper' or title=='Check player' then return 'review' end
 if P.searchField then return P.searchField.nameSearch and 'name' or nil end
 if title=='Whisper' then return 'picker' end
 if P.displayRoute and P.displayRoute:match('^/w ') then return 'draft' end
end
local diagnosticBuild='0.2.4-beta.6'
do
 local read=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
 if read then
  local ok,v=pcall(read,name,'Version')
  if ok and not (issecretvalue and issecretvalue(v)) and type(v)=='string' and #v<=48 and v:match('^%d[%w%.%-]+$') then diagnosticBuild=v end
 end
end
BINDING_HEADER_PADCHAT='PadChat'
BINDING_NAME_PADCHAT_REPLY='Voice reply to latest whisper'
BINDING_NAME_PADCHAT_CHANNEL='Cycle chat channel'
function PadChat_CycleChannel()
 if P.db and not P.conflictingAddon then P:CycleVoiceChannel() end
end
BINDING_NAME_PADCHAT_TOGGLE='Open / close controller keyboard'
local owner=P.NewFrame('Frame')
local toggle=P.NewFrame('Button','PadChatToggle');toggle:RegisterForClicks('AnyUp')
toggle:SetScript('OnClick',function(_,button)
 if (P.searchField or P.open and P.openedTell) and GetTime()<(P.searchToggleUntil or 0) then return end
 -- The two override bindings share this hidden button. Distinguish the
 -- source even when WoW doesn't report an active-device transition.
 if button=='RightButton' then P:NoteInput(false)
 elseif button=='LeftButton' then P:NoteInput(true)
 elseif P.hintPad==nil then P:NoteInput(false) end
 PadChat_Toggle()
end)
local noop=P.NewFrame('Button','PadChatShare');noop:RegisterForClicks('AnyDown','AnyUp')
-- Keep the inert Share target isolated. Catch a short L2 + touchpad click between mapped polls.
local chord=P.NewFrame('Button','PadChatOpenTouch');chord:RegisterForClicks('AnyDown')
chord:SetScript('OnClick',function(_,mouse,down)
 if mouse~='LeftButton' or not down or not P.db or P.openPrimaryDown or P.conflictingAddon or P.tvActionFailed
  or P.voiceCapture or P.numberInputSuspended or InCombatLockdown() or P:StudioModal()
  or P.optionsFrame and P.optionsFrame:IsShown() or P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then return end
 local button,modifier=P:ControllerOpenBinding()
 if button~='PADBACK' or modifier~='PADLTRIGGER' then return end
 local id=P:ActivePadID()
 if not id or id~=P.openDevice or not P:MappedButtonDown(P:ReadPadState(id),modifier) then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and not P:IsWhisperEditor(focus) and not P:FindKeyboardField(focus) then return end
 P.openPrimaryDown=true
 P:ToggleOpeningChord(id,button,modifier)
end)
function P:ControllerBindingMode()
 if not C_GamePad or not C_GamePad.GetAllDeviceIDs or not C_GamePad.GetDeviceRawState then return nil end
 local ok,ids=pcall(C_GamePad.GetAllDeviceIDs);if not ok or type(ids)~='table' then return nil end
 local found
 for _,id in ipairs(ids) do
  local good,raw=pcall(C_GamePad.GetDeviceRawState,id)
  if good and raw and raw.vendorID and raw.vendorID~=0 then
   local mode=raw.vendorID==1356 and 'sony' or raw.vendorID==1118 and raw.productID==654 and 'xbox'
   if not mode or found and found~=mode then return nil end
   found=mode
  end
 end
 return found
end
function P:ApplyOpenBindings()
 if InCombatLockdown() or (not self.tvActionFailed and self:DeferTradeBindings()) then return end
 ClearOverrideBindings(owner)
 if not P.db or P.tvActionFailed then return end
 if P.db.bindings.keyboard~='NONE' then SetOverrideBindingClick(owner,true,P.db.bindings.keyboard,toggle:GetName(),'RightButton') end
 local key=P.db.bindings.channelKey
 if key and key~='NONE' then SetOverrideBinding(owner,true,key,'PADCHAT_CHANNEL') end
 P:BridgeSlot(owner,12,toggle:GetName())
 -- Raw hardware IDs distinguish touchpad from Xbox Back, even when glyphs
 -- are overridden. In separate channel mode, the native tap stays available.
 local mode=P:ControllerBindingMode()
 self.boundControllerMode=mode
 local button,modifier=P:ControllerOpenBinding()
 local openKey=self:ControllerBindingKey(button,modifier)
 if openKey then
  local target=button=='PADBACK' and modifier=='PADLTRIGGER' and chord or modifier and noop or toggle
  SetOverrideBindingClick(owner,true,openKey,target:GetName(),'LeftButton')
 end
 local channelKey=P:ChannelBinding(P.db.bindings)
 if channelKey then SetOverrideBinding(owner,true,channelKey,'PADCHAT_CHANNEL') end
 if P.db.bindings.separateChannel then return end -- A tap on unmodified Share / Back belongs to WoW.
 local voice=P.db.voiceOptions
 if mode=='sony' and voice and voice.enabled and voice.pad=='SHARE' and voice.padMod=='NONE' then
  -- Native PlayStation Share is Social; the companion reads the physical
  -- button separately. Consume WoW's action without changing saved bindings.
  if button~='PADSOCIAL' then SetOverrideBindingClick(owner,true,'PADSOCIAL',noop:GetName(),'LeftButton') end
 elseif mode=='xbox' and button~='PADBACK' and voice and voice.enabled and voice.pad=='SHARE' and voice.padMod=='NONE' then SetOverrideBindingClick(owner,true,'PADBACK',noop:GetName(),'LeftButton') end
end
local function bindOpen() P:ApplyOpenBindings();if P.ApplyVoiceBindings then P:ApplyVoiceBindings() end end
local yieldControls
local function pauseBindings()
 if InCombatLockdown() then P.pausePending=true;return end
 P.pausePending=nil
 -- The block can originate while options, a key capture or the reload
 -- prompt owns the controller. Park those surfaces before clearing keys.
 yieldControls(true)
 if P.pttOwner then
  -- Only the non-sending probe and focus release remain for recovery.
  ClearOverrideBindings(P.pttOwner)
  P:BridgeSlot(P.pttOwner,2,'PadChatVoiceProbe')
  P:BridgeSlot(P.pttOwner,11,'PadChatPTTFinish')
 end
 bindOpen()
end
-- Forever's own arrow still moves and activates controls. Only provide fixed
-- neighbour references for visible, ordinary controls without an existing route.
-- No hooks on native widgets, controller bindings, callbacks or synthetic clicks.
local updateNavigation
do
 local owned,elapsed={},0
 local function safe(f)
  return f and not (issecretvalue and issecretvalue(f)) and f.IsForbidden and not f:IsForbidden()
    and f.IsProtected and not f:IsProtected()
 end
 local function visible(f)
  if issecretvalue and issecretvalue(f) then return true end
  return f and (not f.IsForbidden or not f:IsForbidden()) and f.IsVisible and f:IsVisible()
 end
 local function point(b)
  if not safe(b) or not b:IsVisible() or not b:IsRectValid() or not b.IsEnabled or not b:IsEnabled()
   or not (b:IsObjectType('Button') or b:IsObjectType('EditBox'))
   or SmartNavigation_IsFrameIgnored(b) then return end
  local x,y,w,h=b:GetScaledRect()
  if x and w>0 and h>0 then return {b=b,x=x+w/2,y=y+h/2} end
 end
 local function route(map,a,dir,b)
  if not a or not b or a==b then return end
  local row=map[a.b] or {};map[a.b]=row
  row[dir]=b.b
 end
 local function pair(map,a,b,horiz)
  route(map,a,horiz and 'RIGHT' or 'DOWN',b)
  route(map,b,horiz and 'LEFT' or 'UP',a)
 end
 local function line(map,horiz,...)
  local prev
  for i=1,select('#',...) do
   local p=point(select(i,...))
   if p then pair(map,prev,p,horiz);prev=p end
  end
 end
 -- Rows use screen positions, independent of bag order and reversed slot IDs.
 local function grid(map,items)
  local points={}
  for _,b in pairs(items) do
   local p=point(b)
   if p then points[#points+1]=p end
  end
  table.sort(points,function(a,b) return a.y>b.y end)
  local row,above={},{}
  local function finish()
   table.sort(row,function(a,b) return a.x<b.x end)
   local j=1
   for i,p in ipairs(row) do
    pair(map,row[i-1],p,true)
    while above[j] and above[j].x<p.x-3 do j=j+1 end
    if above[j] and math.abs(above[j].x-p.x)<3 then pair(map,above[j],p) end
   end
  end
  for _,p in ipairs(points) do
   if row[1] and row[1].y-p.y>3 then finish();above=row;row={} end
   row[#row+1]=p
  end
  finish()
 end
 local function collect(map)
  if P.db.nativeNavOff or P.tvActionFailed or P.navFault or P.open or P:StudioModal() or P:TradeActive()
    or P.optionsFrame and P.optionsFrame:IsShown() then return end
  if visible(MailFrame) then
   line(map,true,MailFrameTab1,MailFrameTab2)
   line(map,false,SendMailNameEditBox,SendMailSubjectEditBox,SendMailBodyEditBox)
   local prev
   for i=1,7 do
    local p=point(_G['MailItem'..i..'Button'])
    if p then pair(map,prev,p);prev=p end
   end
  end
  if visible(MerchantFrame) then
   local items={}
   for i=1,12 do items[i]=_G['MerchantItem'..i..'ItemButton'] end
   grid(map,items)
  end
  for i=0,13 do
   local bag=i==0 and ContainerFrameCombinedBags or _G['ContainerFrame'..i]
   if visible(bag) and type(bag.Items)=='table' then grid(map,bag.Items) end
  end
 end
 -- Only redirect a diagonal jump when an ordinary, aligned neighbour
 -- competes inside the same active group. Leave edge and scroll handling
 -- to Forever whenever its nearest candidate is already in the right lane.
 local function align(map,nav)
  local info=nav.activeInfo
  local source=nav.currentButton
  if not source or not info or info.useGrid or nav.bindingActive==false or nav.isCursorSuspended
   or nav.enabled==false or nav.GetAlpha and nav:GetAlpha()==0 or P.padInactive or P.numberInputSuspended
   or P.open or P.searchField or P.voiceCapture or P.voiceField or P.voiceDraft or P.directVoiceToken
   or P.voiceProbeToken or P:StudioModal() or P:TradeActive() or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
   or visible(P.optionsFrame) or visible(P.voiceOptionsFrame) then return end
  local groups=info.buttonGroups
  local group=groups and (groups.focusedGroup or groups.mainGroup)
  if not group or not group.buttons or not point(source) or source['smartNavigationCustomCursorAnchor-point'] then return end
  local x,y,w,h=source:GetScaledRect()
  x,y=x+w*.5,y+h*.5
  local found,lanes,total=false,{},0
  local function consider(key,forward,side,span,depth,button)
   if forward<=0 or side>forward then return end
   local lane=lanes[key]
   if not lane then lane={};lanes[key]=lane end
   local distance=forward*forward+side*side
   if not lane.near or distance<lane.near then lane.near=distance;lane.first=button;lane.offset=side end
   -- A row or column may drift slightly with spacing and screen scale.
   -- Ignore nested controls that sit inside the current button.
   -- A wide list row can overlap two columns. Prefer the centre line
   -- when a second visible button is closer but off to one side.
   if side>math.max(3,math.min(span*.4,depth*.55)) or forward<depth*.7 then return end
   -- In a column prefer a straight neighbour over a staggered one
   -- even if the latter is very slightly closer.
   local score=distance+side*side*6
   if not lane.score or score<lane.score then
    lane.best=distance;lane.score=score;lane.target=button;lane.ambiguous=false
   elseif score==lane.score and button~=lane.target then lane.ambiguous=true end
  end
  local function scan(buttons,scroll)
   local l,b,r,t
   if scroll then
    if not visible(scroll) or not scroll:IsRectValid() then return true end
    local sw,sh
    l,b,sw,sh=scroll:GetScaledRect();r,t=l+sw,b+sh
   end
   total=total+#buttons
   if total>512 then return false end
   for _,btn in ipairs(buttons) do
    if not (issecretvalue and issecretvalue(btn)) and btn.IsForbidden and not btn:IsForbidden()
     and (not btn.IsEnabled or btn:IsEnabled()) and btn:IsVisible() and btn:IsRectValid() and not SmartNavigation_IsFrameIgnored(btn) then
     local bx,by,bw,bh=btn:GetScaledRect()
     bx,by=bx+bw*.5,by+bh*.5
     if bw>0 and bh>0 and (not scroll or bx>l and bx<r and by>b and by<t) then
      if btn==source then found=true
      else
       local dx,dy=bx-x,by-y
       consider(dx>0 and 'RIGHT' or 'LEFT',math.abs(dx),math.abs(dy),math.min(h,bh),math.min(w,bw),btn)
       consider(dy>0 and 'UP' or 'DOWN',math.abs(dy),math.abs(dx),math.min(w,bw),math.min(h,bh),btn)
      end
     end
    end
   end
   return true
  end
  if not scan(group.buttons) then return end
  for _,section in ipairs(group.scrollFrames or {}) do
   if not scan(section.buttons,section.scrollFrame) then return end
  end
  if not found then return end
  for direction,lane in pairs(lanes) do
   local dir=SMART_NAV_INPUT_DIRECTION[direction].dirKey
   local to,near=lane.target,lane.first
   if to and to~=near and not lane.ambiguous and lane.best<=lane.near*9
    and lane.offset>math.max(3,math.min(w,h)*.25)
    and not source['smartNavigationDirectionBufferThreshold-'..dir]
    and not source['smartNavigationOutgoingCallbacks-'..dir]
    and not near['smartNavigationCustomCursorAnchor-point'] and not to['smartNavigationCustomCursorAnchor-point']
    and point(near) and point(to) then
    map[source]=map[source] or {};map[source][direction]=to
   end
  end
 end
 local function sync(map)
  -- Check the raw direction slot without running another addon's resolver.
  for from,row in pairs(owned) do
   for key,to in pairs(row) do
    local dir=SMART_NAV_INPUT_DIRECTION[key]
    if not safe(from) or from['smartNavigationOverride-'..dir.dirKey]~=to then
     row[key]=nil
    elseif not map[from] or map[from][key]~=to then
     SmartNavigation_ClearJumpNavigationOverridesInDirection(from,dir)
     row[key]=nil
    end
   end
   if not next(row) then owned[from]=nil end
  end
  for from,row in pairs(map) do
   for key,to in pairs(row) do
    local dir=SMART_NAV_INPUT_DIRECTION[key]
    local field='smartNavigationOverride-'..dir.dirKey
    if from[field]==nil and not P.tvActionFailed then
     SmartNavigation_AddJumpNavigationOverride(from,dir,to)
     if from[field]~=to then P.navFault=true;return end
     owned[from]=owned[from] or {};owned[from][key]=to
     if P.nativeIsolation and issecurevariable and issecurevariable(from,field)==false then
      P.navFault=true
      return
     end
    end
   end
  end
 end
 local previous,priorInfo
 function updateNavigation(dt)
  if InCombatLockdown() then return end
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  if (not mgr or not mgr.isUIFocused) and not next(owned) then
   previous=nil;priorInfo=nil;return
  end
  if P.ControllerInputStable and not P:ControllerInputStable() then return end
  -- Even a focused-group correction can touch a recycled auction row.
  -- Keep the whole group native, including adjacent bags and professions.
  local house=P.auctionOpen or visible(AuctionHouseFrame)
    or P.auctionClosedAt and GetTime()-P.auctionClosedAt<.25
  local active=not house and not P.panelMoving and mgr and mgr.isUIFocused and not P.db.nativeNavOff and not P.db.navPausedAfterBlock
    and not P.addonNav and not P.tradeReturning and not P.tradeOpen
    and not P.controllerHandoff and not P.nativeMenuActive and not visible(GameMenuFrame) and not visible(InspectFrame)
    and not visible(QuestFrame) and not visible(GossipFrame)
    and not visible(StaticPopup1) and not visible(StaticPopup2) and not visible(StaticPopup3) and not visible(StaticPopup4)
    and not P.navFault and not P.tvActionFailed and not P.padInactive and not P.open
    and not P.numberInputSuspended and not P.voiceCapture and not P.voiceDraft and not P.voiceField
    and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
  if not active and not next(owned) then previous=nil;priorInfo=nil;return end
  if not SMART_NAV_INPUT_DIRECTION or not SmartNavigation_AddJumpNavigationOverride
    or not SmartNavigation_ClearJumpNavigationOverridesInDirection or not SmartNavigation_IsFrameIgnored
    or not C_RestrictedActions or not C_RestrictedActions.IsAddOnRestrictionActive
    or not Enum or not Enum.AddOnRestrictionType or not Enum.AddOnRestrictionType.Combat then
   P.navUnavailable=true;return
  end
  P.navUnavailable=nil
  if C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat) then return end
  local nav=active and SmartNavigation
  local focus=nav and nav.currentButton
  local info=nav and nav.activeInfo
  if issecretvalue and (issecretvalue(focus) or issecretvalue(info)) then active=false;focus=nil;info=nil end
  if active and info then
   local frame,focused=info.frame,mgr.focusedFrame
   if issecretvalue and (issecretvalue(frame) or issecretvalue(focused))
    or frame and (frame==AuctionHouseFrame or frame==TradeFrame or focused and frame~=focused)
    or not frame and focused and (focused==AuctionHouseFrame or focused==TradeFrame) then
    active=false
   end
  end
  elapsed=elapsed+dt
  if active and focus==previous and info==priorInfo and elapsed<.1 then return end
  elapsed=0;previous=focus;priorInfo=info
  local map={}
  if active then
   local ok=true
   if info and info.buttonGroups then ok=pcall(align,map,nav)
   elseif not P.nativeIsolation then ok=pcall(collect,map) end
   if not ok then map={} end
  end
  if not pcall(sync,map) or (P.navFault and next(owned)) then
   P.navFault=true
   -- On failure release other links one by one. Never clear foreign routes.
   for b,row in pairs(owned) do
    for key,target in pairs(row) do
     pcall(function()
      local direction=SMART_NAV_INPUT_DIRECTION[key]
      if safe(b) and b['smartNavigationOverride-'..direction.dirKey]==target then
       SmartNavigation_ClearJumpNavigationOverridesInDirection(b,direction)
      end
     end)
    end
   end
   owned={}
  end
  if next(owned) then P.navUsed=true end
 end
end

-- React to a deliberate press only. No script on the native EditBox, no
-- native direction, focus or binding changes during the game's dispatch.
local mouseBox,mouseUp,crossDown,crossBox,crossDevice
local headerPress
local function resetSearchPress()
 headerPress=nil
 mouseBox,mouseUp,crossDown,crossBox,crossDevice=nil,nil,nil,nil,nil
end
local function cancelPanelPresses(keepMouse)
 headerPress=nil
 if not keepMouse and P.choicePress then P:CancelChoicePress() end
 if not keepMouse and P.tool then P.tool.listPress=nil end
 if P.tool and P.tool.order then
  if P.tool.armBuy then P.tool.armBuy=nil;P.hintsDirty=true end
  if not keepMouse then P.tool.mouseOrderPress=nil end
 end
 if P.open then
  P.repeatAction=nil;P.punctHold=nil;P.triggerHint=nil
  P.model.stickBlocked=true;P.model.stickDir=nil
 end
 if P.tool and P.tool.wheel then
  if not keepMouse then P.tool.mouseWheelPress=nil end
  P.tool.aimed=nil;P.tool.waitForCenter=true
 end
 if P.settingsPress then P.settingsPress={} end
 if P.browseKeys then
  local mouse=keepMouse and P.browseKeys.mouse
  P.browseKeys={mouse=mouse or nil}
  P.repeatAction=nil;P.openingRelease=nil
  P.model.stickBlocked=true;P.model.stickDir=nil
 end
end
-- Only the affected auction UI is suspended after an identified idle
-- controller handoff. Keep the latch for this UI session, including reopen.
function P:AuctionInputPaused()
 if not self.auctionPaused then return false end
 local ah=AuctionHouseFrame
 return self.auctionOpen or (ah and (ah.IsForbidden and ah:IsForbidden() or ah.IsVisible and ah:IsVisible()))
  or (self.auctionClosedAt and GetTime()-self.auctionClosedAt<.25) or false
end
-- A new visit never requests an editor. Unset legacy On entry settings
-- now mean Manual. Only an explicit On Search preference enables gestures.
function P:AuctionSearchOnClick()
 return self.db and self.db.marketOnClick==true and not self.db.autoSearchOff
end
local function searchAllowed()
 if P.auctionPaused then return false end
 return P.auctionOpen and P:AuctionSearchOnClick() and not P.open and not P.tvActionFailed
  and not P.conflictingAddon and not P.numberInputSuspended and not P.searchField and not P.voiceCapture
  and not P.voiceDraft and not P.voiceField and not P.directVoiceToken and not P.voiceProbeToken
  and not (P.optionsFrame and P.optionsFrame:IsShown()) and not (P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown())
  and not InCombatLockdown() and not P:TradeActive() and not P:StudioModal()
end
local function mouseTarget()
 if GetMouseFoci then
  local list=GetMouseFoci()
  return list and list[1]
 end
 return GetMouseFocus and GetMouseFocus()
end
-- The resting flag covers cities and inns without a zone name list. An
-- interaction also counts in an outpost. Combat always wins over either.
local function atService()
 if P.auctionOpen or P.bankOpen or P.vendorOpen or P.mailOpen or P.tradeOpen then return true end
 if IsResting then
  local ok,resting=pcall(IsResting)
  return ok and not (issecretvalue and issecretvalue(resting)) and (resting==true or resting==1)
 end
 return false
end
local function mouseArea()
 local node=mouseTarget()
 for i=1,24 do
  if issecretvalue and issecretvalue(node) or not node or node.IsForbidden and node:IsForbidden() then return end
  if node==P.frame or node==P.bagCover or node==P.minimapButton or node==P.inboxBadge then return 'inside' end
  if node==AuctionHouseFrame then return 'auction' end
  if node==WorldFrame or node==UIParent then return 'outside' end
  node=node.GetParent and node:GetParent()
 end
end
local function panelMouseDown()
 if not P.open then return end
 -- A real click can precede a device change. Drop the controller
 -- release immediately but let a PadChat button complete its own click.
 local ok,area=pcall(mouseArea)
 if not ok or not area or area=='inside' then
  if P.auctionOpen and P.browseKeys then cancelPanelPresses(true) end
  return
 end
 cancelPanelPresses()
 if not atService() then
  P:Close()
  return
 end
 if not P.auctionOpen or not P.browseKeys then return end
 local f=P.searchField
 if not f or not f.auction or P.order or P.voiceCapture or P.voiceDraft or P.voiceField
  or P.directVoiceToken or P.voiceProbeToken or P.directVoicePending then return end
 if P:BrowsingAuctionPanel() then
  -- Invalidate the previous press, never the recipe selection. Native
  -- edit boxes, page changes and purchases still have their own guards.
  P.tool.outsideClickUntil=GetTime()+1
 elseif area=='auction' then
  P.yieldAuctionField=f
  resetSearchPress()
 end
end
local function mousePress(event,button)
 if not P.auctionOpen then return end
 if button~='LeftButton' or not searchAllowed() then mouseBox,mouseUp=nil,nil;return end
 if event=='GLOBAL_MOUSE_DOWN' then
  mouseBox,mouseUp=nil,nil
  local box=P:AuctionBrowseBox()
  if box and mouseTarget()==box then mouseBox=box end
 elseif mouseBox and mouseTarget()==mouseBox then mouseUp=true
 else mouseBox=nil end
end
local function highlighted(box)
 return P:AuctionArrow()==box
end
local function crossState()
 local id=P:ActivePadID()
 if not id then return end
 if IsKeyDown then return id,not not IsKeyDown('PAD1') end
 local state=P:ReadPadState(id)
 if state and type(state.buttons)=='table' then return id,P:MappedButtonDown(state,'PAD1') end
end
-- Forever can leave the cursor on Price / Name / Available. Observe a
-- complete Down tap on that exact header. Don't touch native navigation.
local otherKeys={'PAD1','PAD2','PAD3','PAD4','PADLTRIGGER','PADRTRIGGER','PADLSHOULDER',
 'PADRSHOULDER','PADDUP','PADDLEFT','PADDRIGHT','PADBACK','PADFORWARD','PADLSTICK','PADRSTICK'}
local function headerInput()
 if not P.auctionOpen or P.open or P.padInactive
  or not C_GamePad or not C_GamePad.GetActiveDeviceID then return end
 local a=AuctionHouseFrame
 local browse=a and a.BrowseResultsFrame
 local arrow=SmartNavigation and SmartNavigation.currentButton
 if not browse or not arrow or issecretvalue and issecretvalue(arrow)
  or arrow.IsForbidden and arrow:IsForbidden() or arrow.owner~=browse or arrow.sortOrder==nil
  or not arrow:IsVisible() or not arrow:IsEnabled() or P:AuctionArrow()~=arrow then return end
 local id=P:ActivePadID()
 if not id then return end
 local state=P:ReadPadState(id)
 if C_GamePad.GetDeviceMappedState and (not state or type(state.buttons)~='table') then return end
 local function held(key)
  return P:MappedButtonDown(state,key) or IsKeyDown and IsKeyDown(key)
 end
 local down=not not held('PADDDOWN')
 local h=headerPress
 if not h and not down and P.RecoverBuyResults and browse.searchStarted and browse.browseResults and browse.browseResults[1] then
  P:RecoverBuyResults()
 end
 if not P.resultArrival then return end
 if h and h.device==id and h.arrow==arrow and h.mark==P.resultArrival and not down and not h.pressed then
  if h.hintAt and GetTime()>=h.hintAt then
   h.hintAt=nil
   for _,key in ipairs(otherKeys) do if held(key) then return end end
   if P.hintedResults~=h.mark and searchAllowed() and not GetCurrentKeyBoardFocus()
    and P.pttNotice and not P.pttNotice:IsShown() and P:ResultHeaderBox(h.mark) then
    P.hintedResults=h.mark
    P:VoiceChannelNotice('D-pad Down   Browse these results in PadChat')
   end
  end
  return h
 end
 if not searchAllowed() then return end
 for _,key in ipairs(otherKeys) do if held(key) then return end end
 if not h or h.device~=id or h.arrow~=arrow or h.mark~=P.resultArrival then
  -- Do not turn the Down press that arrived on the heading into another move.
  if not down then return {device=id,arrow=arrow,mark=P.resultArrival,hintAt=GetTime()+.65} end
  return
 end
 local now=GetTime()
 if down then
  if h.released then return end
  h.pressed=h.pressed or now
  return h
 end
 if now-h.pressed>2 then return end
 h.released=h.released or now
 if now-h.released<.04 then return h end
 local box=P:ResultHeaderBox(h.mark)
 if box then return nil,box,h.mark end
end
local function pollResultHeader()
 if not P.auctionOpen or P.open or not P:AuctionSearchOnClick() then headerPress=nil;return end
 local ok,nextPress,box,mark=pcall(headerInput)
 headerPress=ok and nextPress or nil
 if ok and box and P.resultArrival==mark then P:Open(box,true,mark) end
end
local function pollSearchPress()
 if not P.auctionOpen then return end
 if P.auctionPaused or not P:AuctionSearchOnClick() or P.open or P.tvActionFailed or P.numberInputSuspended
  or InCombatLockdown() then resetSearchPress();return end
 local released,mouse
 if mouseUp then
  released,mouse=mouseBox,true
  mouseBox,mouseUp=nil,nil
 end
 local id,down=crossState()
 if not id or id~=crossDevice or P.padInactive then
  crossBox=nil
 elseif down and crossDown==false then
  local box=P:AuctionBrowseBox()
  if box and searchAllowed() and highlighted(box) and not (IsKeyDown and (IsKeyDown('PADLTRIGGER') or IsKeyDown('PADRTRIGGER'))) then
   crossBox=box
  end
 elseif not down and crossDown then
  released=released or crossBox
  crossBox=nil
 end
 crossDevice,crossDown=id,down
 if not released or down or not searchAllowed() or P:AuctionBrowseBox()~=released then return end
 local focus=GetCurrentKeyBoardFocus()
 -- Keyboard focus can linger on Buy after a mouse click or trigger
 -- moves the controller to another window. Validate both edges of Cross.
 if mouse then
  if focus~=released then return end
 elseif not highlighted(released) or focus and focus~=released then return end
 resetSearchPress()
 P:Open(released,true)
 if P.open then P.searchToggleUntil=GetTime()+.2 end
end

-- Observe fixed controller fields only. Store folder identifiers only
-- through addonLabel, never arbitrary strings, frame names or UI text.
-- Snapshot state only on the first block. The native binding listener
-- runs before its core flag is updated, so record the two independently.
-- Keep only fixed categories, never frame references, names or text.
local function panelSnapshot()
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 local nav=SmartNavigation
 local owner=mgr and mgr.isUIFocused and mgr.focusedFrame
 local active=nav and nav.bindingActive and nav.activeInfo and nav.activeInfo.frame
 local panel=not owner and 'none' or owner==AuctionHouseFrame and 'auction'
  or owner==ContainerFrameCombinedBags and 'bags' or owner==ProfessionsFrame and 'professions' or 'other'
 local match=not active and 'inactive' or active==owner and 'same' or 'different'
 local stack=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 local function flag(value)
  if value==true then return 'on' elseif value==false then return 'off' end
  return 'unknown'
 end
 local core=stack and stack.currentCoreBindingActive
 local computed
 if stack and type(stack.bindingSetStack)=='table' then
  computed=true
  for i=1,32 do
   local entry=stack.bindingSetStack[i]
   if not entry then break end
   if not entry.treatBindsAsCore then computed=not not stack.assumeCoreBindingsUsable;break end
   if i==32 then computed=nil end
  end
 end
 return panel..'/'..match..'/'..flag(core)..'/'..flag(computed)
end
local function controllerTrace()
 if type(issecurevariable)~='function' then return end
 local found={}
 local function check(t,keys)
  if type(t)~='table' then return end
  for _,k in ipairs(keys) do
   local ok,secure,ownerName=pcall(issecurevariable,t,k)
   if ok and secure==false and not (issecretvalue and issecretvalue(ownerName)) then
    found[#found+1]=k..(ownerName==name and '=self' or '=external')
   end
  end
 end
 check(_G,{'SmartNavigation','GamepadMode','GamepadSharedUtility','SetPreferredGamepadInteractTarget'})
 check(GamepadMode,{'OnCrossBarModifierChanged','ToggleUIFocus','FrameControlsManager','DeactivateBindingGroup'})
 check(SmartNavigation,{'activeInfo','currentButton','rightStickScrolling','rightStickScrollBindings','navigationBindings'})
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 check(m,{'coreBindingListenerFunctions','currentCoreBindingActive','bindingSetStack','coreSet','activeBindings'})
 return #found==0 and 'clear' or table.concat(found,' ')
end
-- Check one flag and only record a transition. Never write to this table.
local coreStatus,elapsed=nil,0
-- Only retain a folder identifier verified by the installed addon registry.
-- Attribution is an observation, not proof of who originally tainted the UI.
local function addonLabel(value)
 if issecretvalue and issecretvalue(value) then return 'external' end
 if value==name then return 'self' end
 if type(value)=='string' and #value<=64 and value:match('^[%w_%-]+$') then
  local info=C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
  if type(info)=='function' then
   local ok,id=pcall(info,value)
   if ok and not (issecretvalue and issecretvalue(id)) and id==value then return value end
  end
 end
 return 'external'
end
local coreOrigin
function P:TraceCore(stage)
 if not self.db or self.db.detailDisabled or not self.nativeIsolation or type(issecurevariable)~='function' then return end
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 if type(m)~='table' then return end
 local ok,clean,origin=pcall(issecurevariable,m,'currentCoreBindingActive')
 if not ok or issecretvalue and (issecretvalue(clean) or issecretvalue(origin)) then return end
 local status=clean and 'clean' or origin==name and 'self' or 'external'
 if status==coreStatus and origin==coreOrigin then return end
 coreStatus,coreOrigin=status,origin
 local list=self.db.coreTransitions
 if type(list)~='table' or #list>32 then list={};self.db.coreTransitions=list end
 if #list>=32 then table.remove(list,1) end
 list[#list+1]={at=GetServerTime and GetServerTime() or 0,stage=stage,status=status,build=diagnosticBuild,
  owner=not clean and addonLabel(origin) or nil,
  auction=not not self.auctionOpen,keyboard=not not self.open}
end
P.openBindingOwner=owner
-- A panel can disappear without a matching close notification. Require two
-- independent signals, sampled across frames. A hidden UI alone is not an exit.
local handlePadEvent
-- Only act on a panel seen open in this visit. Alt-Z hides the parent,
-- not the panel's own IsShown flag. Never close a native frame here.
local function watchExit(field,frame,event,now)
 if not frame or not frame.IsShown or frame.IsForbidden and frame:IsForbidden() then return end
 local shown=frame:IsShown()
 if issecretvalue and issecretvalue(shown) then return end
 local previous=P[field]
 if shown then P[field]=true;return end
 if shown~=false or not previous then return end
 if previous==true then
  P[field]=now
  if event=='BANKFRAME_CLOSED' then
   P.bankPickup=nil;P.bankStart=nil;P.bankPressed=nil;P:EndBankAssist()
  elseif event=='TRADE_CLOSED' then P:CloseTradeCoins() end
  return
 end
 if now-previous<.4 then return end
 P[field]=nil
 handlePadEvent(owner,event)
end
-- Read visibility only. Never take focus from a bag search or close a native frame.
local function bagShown(frame)
 if not frame or not frame.IsShown or frame.IsForbidden and frame:IsForbidden() then return false end
 local shown=frame:IsShown()
 return not (issecretvalue and issecretvalue(shown)) and shown==true
end
local function watchBags(now)
 local shown=bagShown(ContainerFrameCombinedBags) or bagShown(ContainerFrame1)
 if not shown and P.sawPlayerBags then P.checkCrossAt=now+.25;P.crossFollowup=true end
 P.sawPlayerBags=shown
end
local function checkDepartures()
 local now=GetTime()
 if P.tradeOpen then watchExit('tradeSeen',TradeFrame,'TRADE_CLOSED',now) end
 if P.bankOpen then watchExit('bankSeen',BankFrame,'BANKFRAME_CLOSED',now) end
 if P.professionOpen then watchExit('professionSeen',ProfessionsFrame or TradeSkillFrame,'TRADE_SKILL_CLOSE',now) end
 if P.mailOpen then watchExit('mailSeen',MailFrame,'MAIL_CLOSED',now) end
end
local function definitelyAway()
 local a=AuctionHouseFrame
 if not a or a.IsForbidden and a:IsForbidden() or not a.IsShown or a:IsShown() or a.IsVisible and a:IsVisible() then return false end
 local kind=Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Auctioneer
 if not kind or not C_PlayerInteractionManager or not C_PlayerInteractionManager.IsInteractingWithNpcOfType then return false end
 local interacting=C_PlayerInteractionManager.IsInteractingWithNpcOfType(kind)
 return not (issecretvalue and issecretvalue(interacting)) and interacting==false
end
-- Permit only settings recovery when the native controller still reports the
-- old panel after CLOSED. Do not allow editor input or background rebinding.
function P:SettingsAfterAuction()
 if self.auctionOpen or not self.auctionClosedAt or GetTime()-self.auctionClosedAt<1
  or self.order or InCombatLockdown() or self:TradeActive() or self:TransferVisible() or self:StudioModal() then return false end
 local ok,away=pcall(definitelyAway)
 return ok and away
end
function P:CheckAuctionExit()
 local now=GetTime()
 if not self.auctionOpen or self.nextHouseCheck and now<self.nextHouseCheck then return end
 self.nextHouseCheck=now+.2
 local ok,away=pcall(definitelyAway)
 if not ok or not away or InCombatLockdown() or self:TradeActive() or self:TransferVisible() or self:StudioModal() then
  self.houseGoneSince=nil;return
 end
 if not self.houseGoneSince then
  -- Require a fresh press even if the frame briefly reappears before
  -- the missing close event is confirmed. Never touch native focus.
  self.houseGoneSince=now
  resetSearchPress()
  cancelPanelPresses(false)
  return
 end
 if now-self.houseGoneSince<.8 then return end
 self.houseGoneSince=nil
 if self.db then self.db.recoveredAuctionExit=GetServerTime and GetServerTime() or 0 end
 -- Reuse only our own close path. No native clicks, focus changes or order retries.
 handlePadEvent(owner,'AUCTION_HOUSE_CLOSED')
end
-- A filter or popup can release the auction before the native controller
-- is ready. Only resume on a later visit after a sustained clean handoff.
local function checkAuctionRecovery()
 if not P.auctionPaused or P.tvActionFailed or P.auctionOpen or not P.auctionClosedAt
  or GetTime()-P.auctionClosedAt<3 or type(issecurevariable)~='function' then return end
 local now=GetTime()
 if P.nextAuctionRecovery and now<P.nextAuctionRecovery then return end
 -- Loading screens and stalled frames provide no evidence of a clear
 -- controller stack. Restart the one-second observation after a gap.
 if P.nextAuctionRecovery and now-P.nextAuctionRecovery>.5 then P.auctionCleanAt=nil end
 P.nextAuctionRecovery=now+.25
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 if not m or P.open or InCombatLockdown() or P:TradeActive() or P:AuctionBindingBusy()
  or GetCurrentKeyBoardFocus() or P.voiceCapture or P.voiceProbeToken or P.directVoiceToken
  or not issecurevariable(m,'currentCoreBindingActive') or m.currentCoreBindingActive~=true
  or not issecurevariable(m,'bindingSetStack') or type(m.bindingSetStack)~='table'
  or next(m.bindingSetStack) then P.auctionCleanAt=nil;return end
 if not P.auctionCleanAt then P.auctionCleanAt=now;return end
 if now-P.auctionCleanAt<1 then return end
 P.auctionPaused=nil;P.auctionIncident=nil;P.auctionCleanAt=nil;P.nextAuctionRecovery=nil
 P.crossFollowup=true;P.checkCrossAt=now+.15
 P:Print('Controller focus restored. You can reopen the Auction House.')
end
yieldControls=function(paused)
 P.openDevice=nil;P.openPrimaryDown=true;P.openSearchBox=nil
 P.slotPress=nil;P.tellOpeningPress=nil;P.openingRelease=nil;P.wheelHold=nil
 if P.voiceField then P.voiceField.cancelled=true end
 if paused or P.voiceDraft or P.voiceField or P.directVoiceToken or P.directVoicePending or P.voiceProbeToken
  or P.pttBox and P.pttBox:IsShown() then
  if P.AbortDirectVoice then P:AbortDirectVoice() else P:PTTReleaseFocus() end
 end
 if P.coinBatch or P.coinShowUntil then P:CloseTradeCoins() end
 if P.addonNav then P:StopAddonNavigation() end
 if P.bankBound or P.bankPressed then P:EndBankAssist() end
 -- A secure state driver owns the protected prompt during lockdown.
 if not InCombatLockdown() and P.reloadPrompt and P.reloadPrompt:IsShown() then P.reloadPrompt:Hide() end
 if P.optionsFrame and P.optionsFrame:IsShown() then
  P.parkSettings=true
  P.optionsFrame:Hide()
  P.parkSettings=nil
 end
 if P:HasNumberOverride() then P:EndNumberAdjust() end
 if P.open then P:Close() end
 if not InCombatLockdown() and P.ReleaseUnusedControls then pcall(P.ReleaseUnusedControls,P) end
end
owner:SetScript('OnUpdate',function(_,dt)
 if P.PollVendorHint then pcall(P.PollVendorHint,P,dt) end
 if P.tradeOpen or P.bankOpen or P.professionOpen or P.mailOpen then pcall(checkDepartures) end
 if P.panelMoving and not P.tradeOpen and not P.bankOpen and not P.auctionOpen and not P.professionOpen then
  P.panelMoving=nil
 end
 if P.yieldBlockedPanel then
  P.yieldBlockedPanel=nil
  if P:HasNumberOverride() then pcall(P.EndNumberAdjust,P) end
  if P.open and P.searchField and not P.order then
   local ok,valid=pcall(P.SearchFieldReady,P)
   if not ok or not valid then pcall(P.Close,P) end
  end
 end
 if P.tradeOpen and P.PollTradeCoins and not pcall(P.PollTradeCoins,P,dt) then P:CloseTradeCoins() end
 if P.db and not P.conflictingAddon then
  local now=GetTime()
  if (ContainerFrameCombinedBags or ContainerFrame1 or P.sawPlayerBags) and now>=(P.nextBagWatch or 0) then
   P.nextBagWatch=now+.2;pcall(watchBags,now)
  end
  local menu=P:NativeMenuOpen()
  if menu and not P.nativeMenuActive then
   P.nativeMenuActive=true
   yieldControls()
  elseif not menu and P.nativeMenuActive then
   P.nativeMenuActive=nil
   P.crossFollowup=true;P.checkCrossAt=GetTime()+.15
  end
 end
 if P.speakers and P.speakers[1] then
  local now=GetTime()
  while P.speakers[1] and P.speakers[#P.speakers].untilTime<=now do table.remove(P.speakers) end
 end
 if (P.tellHandoff or P.menuTell) and not pcall(P.PollTellHandoff,P) then P.tellHandoff=nil;P.menuTell=nil;P.recentTell=nil end
 if P.yieldAuctionField then
  local f=P.yieldAuctionField;P.yieldAuctionField=nil
  if P.open and P.browseKeys and f==P.searchField and f.auctionVisit==P.auctionVisit and not P.order
   and not P.voiceCapture and not P.voiceDraft and not P.voiceField and not P.directVoiceToken
   and not P.voiceProbeToken and not P.directVoicePending and not InCombatLockdown() then
   P:Close(true)
  end
 end
 if P.hintsDirty then P:RefreshInputHints() end
 if P.auctionOpen then P:CheckAuctionExit() end
 if P.auctionPaused then
  if not pcall(checkAuctionRecovery) then P.auctionCleanAt=nil end
 end
 if P.checkCrossAt and not P.auctionPaused and not P.tvActionFailed and GetTime()>=P.checkCrossAt and not InCombatLockdown() and not P.auctionOpen then
  P.checkCrossAt=nil
  if not P.nativeMenuActive and P:ControllerInputStable() and not P:TradeActive() and P.ReleaseUnusedControls then
   pcall(P.ReleaseUnusedControls,P)
  end
  if P.crossFollowup then P.crossFollowup=nil;P.checkCrossAt=GetTime()+2 end
 end
 if P.bankPickup and GetTime()>=P.bankPickup.deadline then
  P:StopBankPickup('Transfer unconfirmed. Check your bags.')
 end
 if P.bankDelay or P.bankRecovery then pcall(P.TickBank,P,dt) end
 if P.bankOpen and P.UpdateBankStatus then
  P.bankStatusElapsed=(P.bankStatusElapsed or 0)+dt
  if P.bankStatusElapsed>=.2 then P.bankStatusElapsed=0;pcall(P.UpdateBankStatus,P) end
 end
 if P.bankOpen and not P.bankAssistFailed and P.BankAssist and (not P.bankRetry or GetTime()>=P.bankRetry)
  and not pcall(P.BankAssist,P) then
  -- A transient read during a panel rebuild should not disable the rest of the visit.
  -- Never retry a binding error or replay input. Store only the failing stage.
  if P.db then P.db.bankAssistFault=P.bankStep end
  P.bankFaultCount=(P.bankFaultCount or 0)+1
  P.bankAssistFailed=P.bankStep=='binding' or P.bankFaultCount>=3
  P.bankRetry=GetTime()+.5
  P:EndBankAssist()
 end
 if P.tradeHintUntil and (GetTime()>=P.tradeHintUntil or InCombatLockdown() or P.tvActionFailed) then
  P.tradeHintUntil=nil
  if P.tradeHintToken==P.pttNoticeToken then P.pttNotice:Hide() end
 end
 if P.db and not P.conflictingAddon then
  -- The frame may be gone while the controller still belongs to a native
  -- panel. Avoid adding new guides or acquiring number overrides in that gap.
  local returning=P.auctionSettleUntil and P:AuctionBindingBusy()
  if P.checkConnectionAt and not P.auctionPaused and GetTime()>=P.checkConnectionAt and P.CheckConnections and P.pttOwner
   and not P.open and not P.auctionOpen and not returning and not InCombatLockdown() and not P:TradeActive()
   and not (P.optionsFrame and P.optionsFrame:IsShown()) then
   P.checkConnectionAt=nil
   local last=P.connectionWarning
   local ok=pcall(P.CheckConnections,P)
   if ok and P.connectionWarning and last~=P.connectionWarning then
    P:Print('Check controls. %s. Help > Voice diagnostics > Connections.',P.connectionWarning)
   end
  end
  if (P.controllerHandoff or P.tradeReturning) and (not P.handoffUntil or GetTime()>=P.handoffUntil)
   and not returning and not P:TradeActive() and not InCombatLockdown()
   and not P:AuctionBindingBusy() then P.controllerHandoff=nil end
  if not returning then updateNavigation(dt) end
  if P.nativeIsolation and not P.db.detailDisabled then
   elapsed=elapsed+dt
   if elapsed>=.15 then elapsed=0;P:TraceCore('tick') end
  end
  pollSearchPress()
  pollResultHeader()
  if P.PollMarket and P.auctionOpen then P:PollMarket(dt) end
  if P.PollProfession then P:PollProfession(dt) end
  if (P.tradeBindingPending or P.auctionR3Pending) and not P.auctionPaused
   and not returning and not P:AuctionBindingBusy()
   and not P.tvActionFailed and not InCombatLockdown() and not P:TradeActive() then
   P.auctionR3Pending=nil
   if not P.tradeBindingPending then P:RecheckR3Bindings()
   else
    P.tradeBindingPending=nil
    bindOpen()
    if P.refreshVoiceSlots then P.refreshVoiceSlots() end
    if P.refreshDirectSlots then P.refreshDirectSlots() end
   end
  end
  if P.StudioModal and (P.open or P.slotPress) and P:StudioModal() then
   P.slotPress=nil;if P.open then P:Close() end
  end
  if P.slotPress and (not next(P.slotPress) or not P:StudioReady()) then P.slotPress=nil end
  if returning or P.controllerHandoff or P.panelMoving then
   if P:HasNumberOverride() and not InCombatLockdown() then P:EndNumberAdjust() end
  elseif P.PollNumberAdjust then P:PollNumberAdjust() end
  if not P.nativeMenuActive and not P.tvActionFailed and not P:AuctionInputPaused() then P:PollOpeningChord(dt) end
 end
 -- Release the hidden edit box if its companion disappears mid-handoff.
 if P.directVoiceDeadline and GetTime()>P.directVoiceDeadline then P:AbortDirectVoice() end
 if P.voiceProbeDeadline and GetTime()>P.voiceProbeDeadline then P.voiceProbeDeadline=nil;P:PTTReleaseFocus() end
  if P.voiceCheckDeadline and GetTime()>P.voiceCheckDeadline then P.voiceCheckDeadline=nil;if P.voiceInfo then P.voiceInfo:SetText('No companion acknowledgement. Mic audio has not been tested. Start PadChat Voice; close its Windows microphone/binding windows and return to WoW. '..P:VoiceTestInstructions()) end end end)
-- A block can be raised indirectly inside Blizzard's controller UI.
-- Keep only known source locations, never the stack or player input.
local function blockSource()
 if type(debugstack)~='function' then return end
 local ok,stack=pcall(debugstack,2,24,0)
 if not ok or (issecretvalue and issecretvalue(stack)) or type(stack)~='string' then return end
 local result={}
 for _,file in ipairs({'VoiceOptions','Numbers','VoiceField','VoicePTT','VoiceDirect','UI','Tools','Options','InputBindingManager','MainActionBarFrame','FrameControlsManager','SmartNavigation','InputFunctionBinding','InputBindingSet','HoldBindings','ContainerFrame','Blizzard_AuctionHouseFrame','Blizzard_AuctionHouseCommoditiesBuyFrame'}) do
  local count=0
  for line in stack:gmatch('[/\\%-]'..file..'%.lua%]?[\"]?%]?:(%d+)') do
   if #line<=6 then
    result[#result+1]=file..':'..line;count=count+1
    if count==3 or #result>=16 then break end
   end
  end
  if #result>=16 then break end
 end
 if #result>0 then
  -- Events.lua is the reporter. Any additional PadChat caller is ambiguous.
  local own=false
  for file in stack:gmatch('[ /\\]PadChat[/\\]([%w_]+)%.lua') do
   if file~='Events' then own=true;break end
  end
  return table.concat(result,' '),own
 end
end
-- Forever 71542. Match only the observed binding-group transitions, including
-- the fall-through catcher during focus toggles and panel removal during exit.
-- Full signatures use the same bounded location format as blockSource().
local function controllerStack(line,tail)
 return 'InputBindingManager:42 InputBindingManager:38 InputBindingManager:'..line..
  ' MainActionBarFrame:373 MainActionBarFrame:57 MainActionBarFrame:41 '..tail
end
local auctionHandoffs={
 [controllerStack(190,'FrameControlsManager:26 FrameControlsManager:25 FrameControlsManager:696 SmartNavigation:294 SmartNavigation:339 SmartNavigation:329 HoldBindings:229')]=true,
 [controllerStack(164,'FrameControlsManager:20 FrameControlsManager:16 FrameControlsManager:104 SmartNavigation:282')]=true,
 [controllerStack(164,'FrameControlsManager:621 FrameControlsManager:639 FrameControlsManager:705 HoldBindings:229')]=true,
 [controllerStack(190,'FrameControlsManager:122 FrameControlsManager:114 FrameControlsManager:549')]=true,
 [controllerStack(164,'FrameControlsManager:621 FrameControlsManager:639 FrameControlsManager:86')]=true,
}
-- The native Back key and the action bar can both fire after Forever
-- refuses a focus toggle. Only correlate known native callers with an
-- established idle transition, never a standalone spell or targeting error.
local backLines={SpellStopCasting=462,SpellStopTargeting=463,ClearTarget=464}
local function relatedAuctionBlock(api,source,focus,near)
 local incident=P.auctionIncident
 if not P.auctionPaused or not incident then return false end
 local now=GetTime()
 local age=now-incident.at
 if age<0 or age>5 then return false end
 if focus then return near and source=='MainActionBarFrame:373 MainActionBarFrame:355' end
 local line=backLines[api]
 if not near or not line or source~='MainActionBarFrame:'..line..' MainActionBarFrame:461 MainActionBarFrame:488' then return false end
 if line==462 then
  incident.backAt=now;incident.nextLine=463
 elseif incident.nextLine~=line or now~=incident.backAt then return false
 else incident.nextLine=line+1 end
 return true
end
-- Never downgrade an unknown stack, an active edit or a send.
local function idleAuctionHandoff(label,source,own)
 local focus=label=='SetPreferredGamepadInteractTarget()' or label=='SetPreferredGamepadInteractTarget'
 local api=label:gsub('%(%)$','')
 if not focus and not backLines[api] then return false end
 local near=P.auctionOpen or P.auctionClosedAt and GetTime()-P.auctionClosedAt<=3
 if not P.nativeIsolation or not P.db or not source or own~=false or InCombatLockdown()
  or P.open or P.searchField or P.browseKeys or P.voiceProbeToken or P.voiceCapture
  or P.slotPress or P.order or P.directChatSending or P.keyboardDispatch or P.keyboardBindingsActive
  or P:TradeActive() or P.reloadPrompt and P.reloadPrompt:IsShown()
  or P.voiceField or P.voiceDraft or P.directVoiceToken or P.directVoicePending
  or P.bnKeyboardSend or P.r3Writing or P.cleanupPending or P.HasNumberOverride and P:HasNumberOverride()
  or P.optionsFrame and P.optionsFrame:IsShown() or P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown()
  or P.pttBox and P.pttBox:IsShown() then return false end
 if focus and near and auctionHandoffs[source] then
  P.auctionIncident={at=GetTime()}
  return true
 end
 -- Opening/dismissing Blizzard's warning can itself switch native focus.
 -- Only recognise the actual popup dispatcher within this incident.
 if focus and P.auctionPaused and P.auctionIncident and auctionHandoffs[source]
  and GetTime()-P.auctionIncident.at<=60 and type(debugstack)=='function' then
  local ok,stack=pcall(debugstack,2,40,0)
  if ok and not (issecretvalue and issecretvalue(stack)) and type(stack)=='string'
   and stack:find('StaticPopupGamepad.lua',1,true) then return true end
 end
 return relatedAuctionBlock(api,source,focus,near)
end
-- Local diagnostic history. Record fixed event codes, never field contents,
-- chat, hardware identifiers, raw stacks or controller buttons. No polling.
local function appendTrace(key,record,limit)
 local list=P.db[key]
 if type(list)~='table' or #list>limit then list={};P.db[key]=list end
 if #list==limit then table.remove(list,1) end
 list[#list+1]=record
end
local function trace(code,keepSteps)
 if not P.db then return end
 if not P.db.detailDisabled then
  local now=GetTime()
  local steps=P.recentSteps or {};P.recentSteps=steps
  if #steps>=6 then table.remove(steps,1) end
  steps[#steps+1]={at=now,code=code}
  -- Follow-up events still belong in history. Keep the steps paired
  -- with the warning that actually paused controls.
  if code=='blocked' and not keepSteps then
   local snapshot={}
   for _,step in ipairs(steps) do
    if now-step.at<=120 then snapshot[#snapshot+1]=string.format('%5.1fs   %s',step.at-now,step.code) end
   end
   P.db.blockSteps=snapshot
  end
 end
 appendTrace('auctionTrace',{at=GetServerTime and GetServerTime() or 0,event=code},96)
end
function P:TraceMenuStep(section)
 if self.auctionOpen and self.db and not self.db.detailDisabled then
  local code=({ahList='shopping-list',ahMaterials='recipes',ahFind='find-recipe',ahResults='prices',ahOrder='order-review',ahBags='bags',ahWheel='auction-wheel',ahMatches='item-matches'})[section]
  if code and (not self.recentSteps or not self.recentSteps[1] or self.recentSteps[#self.recentSteps].code~=code) then trace(code) end
 end
end
-- An addon named by an actual client event and a sampled binding flag
-- are separate evidence. A native listener can run before that flag changes.
-- Keep non-auction bursts separate so they cannot evict auction evidence.
local function visiblePanels()
 local bits={}
 local function check(frame,tag)
  if frame and type(frame.IsShown)=='function' then
   local ok,shown=pcall(frame.IsShown,frame)
   if ok and not (issecretvalue and issecretvalue(shown)) and shown then bits[#bits+1]=tag end
  end
 end
 if P.tradeOpen then bits[#bits+1]='trade' end
 if P.TransferVisible and P:TransferVisible() then bits[#bits+1]='transfer' end
 check(QuestFrame,'quest');check(GossipFrame,'gossip');check(InspectFrame,'inspect')
 check(FriendsFrame,'social');check(GameMenuFrame,'menu');check(CharacterFrame,'character')
 check(WorldMapFrame,'map')
 check(ProfessionsFrame,'profession');check(AuctionHouseFrame,'auction')
 return #bits>0 and table.concat(bits,'+') or 'none'
end
-- Never record search text, item names, amounts or recipients. A warning
-- can be raised before close processing, or just after the order disappears.
local orderStages={quantity='quantity',pricing='pricing',ready='review',pending='pending',done='done',stop='stopped'}
local function auctionStage()
 if not P.db or P.db.detailDisabled then return end
 if P.auctionOpen then
  return P.order and orderStages[P.order.state] or P.houseGoneSince and 'leaving'
   or P.tool and P.tool.book and 'recipes' or P.tool and P.tool.auction=='ahList' and 'shopping'
   or P.searchField and P.searchField.job and 'results' or 'browse'
 end
 if P.auctionClosedAt and GetTime()-P.auctionClosedAt<=3 then return P.lastHouseStage end
end
local lastReported,lastReportTime
local function recordControllerBlock(addon,action,event)
 if not P.db or P.db.detailDisabled or issecretvalue and issecretvalue(action) or type(action)~='string' then return end
 local api=action:gsub('%(%)$','')
 if api~='SetPreferredGamepadInteractTarget' and not backLines[api] then return end
 local ownerLabel=addonLabel(addon)
 local now=GetTime()
 local context=P.auctionOpen and 'open' or P.auctionClosedAt and now-P.auctionClosedAt<=3 and 'exit' or 'other'
 local panelsOK,panels=pcall(visiblePanels)
 if not panelsOK then panels='unavailable' end
 local kind=event=='ADDON_ACTION_FORBIDDEN' and 'forbidden' or 'blocked'
 local key=context=='other' and 'otherControllerReports' or 'controllerReports'
 local history=P.db[key]
 local marketStage=auctionStage()
 if lastReported and lastReported.marketStage==marketStage and lastReported.action==api and lastReported.owner==ownerLabel and lastReported.context==context
  and lastReported.kind==kind and lastReported.visible==panels and now>=lastReportTime and now-lastReportTime<=2
  and type(history)=='table' and history[#history]==lastReported then
  lastReported.count=math.min(lastReported.count+1,999)
  lastReportTime=now
  return
 end
 local ok,panel=pcall(panelSnapshot)
 local sourceOK,source=pcall(blockSource)
 lastReportTime=now
 lastReported={build=diagnosticBuild,at=GetServerTime and GetServerTime() or 0,owner=ownerLabel,
  action=api,kind=kind,visible=panels,source=sourceOK and source or nil,coreOwner=coreOrigin and addonLabel(coreOrigin) or nil,
  stable=P.ControllerInputStable and P:ControllerInputStable() or false,
  overrides=not not P.keyboardBindingsActive,guides=not not P.navUsed,
  context=context,marketStage=marketStage,count=1,panel=ok and panel or 'unavailable',coreBefore=coreStatus,
  keyboard=not not P.open}
 if context~='other' then
  lastReported.route=P.auctionRoute;lastReported.filled=not not P.auctionFilled
  lastReported.previousFilled=not not P.previousAuctionFilled;lastReported.switched=not not P.auctionInputChanged
 end
 appendTrace(key,lastReported,16)
 P.lastControllerReport=lastReported
end
-- Only keep elapsed seconds and fixed labels on the first block. The
-- controller stack can already be changing when that event is delivered.
local function ageInSession(at)
 if at then return math.max(0,math.floor(GetTime()-at)) end
end
function P:TraceAuctionField(code)
 if self.auctionOpen and self.db and not self.db.detailDisabled and
  (code=='view-native' or code=='buy-quantity' or code=='plan-quantity' or code=='plan-quote' or code=='plan-confirm') then
  self.buyStep=code;self.buyStepAt=GetTime()
 end
 if self.auctionOpen and code=='fill' then
  self.auctionFilled=true;self.resultArrival=nil
  local browse=AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
  self.expiredResults=browse and browse.browseResults
 end
 if self.auctionOpen and (code=='voice-probe' or code=='search-editor' or code=='fill' or code=='fill-failed' or code=='helper-marker' or code=='results-down' or code=='results-jump' or code=='results-view' or code=='results-edit' or code=='results-empty' or code=='plan-quantity' or code=='plan-quote' or code=='plan-confirm' or code=='view-native') then trace(code) end
end
-- Personal diagnostic build only. Never ship a game-wide logging default.
-- This client did not write taintLog to Config.wtf after /reload.
local function setDetail(enabled)
 if InCombatLockdown() or not C_CVar or not C_CVar.GetCVarInfo or not C_CVar.SetCVar then return false end
 local ok,value,default,account,character,locked,secure,readonly=pcall(C_CVar.GetCVarInfo,'taintLog')
 if not ok or type(value)~='string' or (issecretvalue and issecretvalue(value)) then return false end
 local wanted=enabled and '2' or '0'
 if value==wanted then return true end
 if locked~=false or secure~=false or readonly~=false or not value:match('^[012]$') then return false end
 local called,changed=pcall(C_CVar.SetCVar,'taintLog',wanted)
 return called and changed==true
end
local function sent(text,kind,language,target)
 if not P.db or issecretvalue and (issecretvalue(text) or issecretvalue(kind) or issecretvalue(target))
  or type(text)~='string' or P:HasVoiceRecord(text) then return end
 if P:MatchesKeyboardSend(text,kind,target) then P.justSent=true
 elseif P.keyboardDispatch or P.bnKeyboardSend then return end
 P:Learn(text);P:RememberVoiceChannel(kind,target)
end
SLASH_PADCHAT1='/padchat';SLASH_PADCHAT2='/pc'
SlashCmdList.PADCHAT=function(text)
 if P.conflictingAddon then P:Print('Disable older ControllerKeyboard add-ons and restart WoW.');return end
 C_Timer.After(0,function()
  if text=='resetwindows' then
   if InCombatLockdown() then P:Print('Reset window positions outside combat.');return end
   P:ResetWindows()
  elseif text=='release' then
   if InCombatLockdown() then P:Print('Wait until combat ends, then type /pc release.');return end
   yieldControls()
   P:Print('PadChat released temporary controls. Your saved shortcuts are unchanged.')
  elseif text=='log off' or text=='log on' then
   local enabled=text=='log on'
   P.db.detailDisabled=not enabled
   if not enabled then
    P.recentSteps=nil;P.db.blockSteps=nil;P.lastControllerReport=nil
    P.bagFocusAt=nil;P.bagGuardAt=nil;P.buyStep=nil;P.buyStepAt=nil
    P.db.lastBlockedMarketStage=nil;P.lastHouseStage=nil
   end
   if setDetail(enabled) then P:Print(enabled and 'WoW detailed logging on.' or 'WoW detailed logging off.')
   else P:Print('Could not verify WoW logging. Use /console taintLog '..(enabled and '2' or '0')..' when safe.') end
  elseif text=='voice' then P:ShowVoiceOptions()
  elseif text=='options' or text=='settings' then P:ShowOptions()
  elseif text=='type' then
   if GetCurrentKeyBoardFocus() then return end
   if not P.open then P:Open(nil,true) end
   if P.open then P:BeginPhysicalTyping() end
  elseif text=='search' then P:OpenSearch()
  elseif text=='battery' and P.UpdateBattery then P:UpdateBattery();P:Print('Controller battery: %s',P.batteryLabel)
  elseif text=='bindings' then
   P:Print('Controller: %s. Back: %s. Share/Social: %s.',P:ControllerBindingMode() or 'unknown',GetBindingAction('PADBACK',true) or '',GetBindingAction('PADSOCIAL',true) or '')
   local ctx=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
   if ctx then
    local key=P:ControllerBindingKey('PADRSTICK','PADLTRIGGER')
    P:Print('R3: %s. L2 + R3 (%s): %s. With overrides: %s. Last PadChat R3 edge: %s.',GetBindingAction('PADRSTICK',false,ctx) or '',key or 'unmapped',key and GetBindingAction(key,false,ctx) or 'unavailable',key and GetBindingAction(key,true,ctx) or 'unavailable',P.lastVoiceR3Edge or 'none')
   end
   if P.auctionPaused then P:Print('Auction editing paused. Close the Auction House. Reload outside combat if controls stay stuck.') end
   if P.lastBlockedFunction then P:Print('Last blocked function: %s.',P.lastBlockedFunction)
   elseif P.db and P.db.lastBlockedAction then P:Print('Previous session blocked function: %s.',P.db.lastBlockedAction) end
   P:Print('WoW D-pad guides: %s.',P.db.navPausedAfterBlock and 'paused after a controller block' or P.db.nativeNavOff and 'off' or P.navFault and 'paused' or P.navUnavailable and 'unavailable' or P.navUsed and 'used this session' or 'waiting for a supported panel')
   local when=P.db and P.db.lastBlockedAt
   local where=P.db and P.db.lastBlockedContext
   if type(when)=='number' and when>0 and when<4102444800 and date
    and (where=='auction open' or where=='auction exit' or where=='other') then
    P:Print('Recorded %s (%s).',date('%Y-%m-%d %H:%M:%S',when),where)
   end
   local stage=P.db and whisperStages[P.db.lastBlockedWhisperStage]
   if stage then P:Print('Whisper step was %s.',stage) end
   local src=P.db and P.db.lastBlockedSource
   if type(src)=='string' and #src<=512 and src:match('^[%a%d_: ]+$') then P:Print('Source lines: %s',src) end
  elseif text=='clear' then P:SetText('')
  elseif text=='reply' then P:SelectLastVoiceWhisper()
  elseif text=='channel' then P:CycleVoiceChannel()
  elseif text=='plan' then P:StudioAction('Shopping List')
  elseif text=='wheel' then
   if not P.auctionOpen and not P.bankOpen and not P:TradeActive() and not P:NativeMenuOpen() and not P.controllerHandoff then P:StudioAction('Wheel') end
  else PadChat_Toggle() end
 end)
end
-- Backwards-compatible private commands for the existing local voice helper.
SLASH_PADCHATVOICE1='/ck'
SlashCmdList.PADCHATVOICE=function(text)
 if P.conflictingAddon then return end
 local cmd,arg=(text or ''):match('^(%S+)%s*(.-)$')
 if cmd=='voiceinvite' then P.justSent=P:InviteByVoice(arg) or false
 elseif cmd=='invitekey' then P.justSent=P:InviteByKey(arg) or false
 elseif cmd=='reply' and arg~='' then P:SelectVoiceReply(arg)
 else P:Print('Open: /padchat. Voice binding and microphone: /padchat voice.') end
end
for _,event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','PLAYER_LOGOUT','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD','GAME_PAD_ACTIVE_CHANGED','GAME_PAD_CONNECTED','GAME_PAD_DISCONNECTED','TRADE_SHOW','TRADE_CLOSED','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','ADDON_ACTION_BLOCKED','ADDON_ACTION_FORBIDDEN'}) do owner:RegisterEvent(event) end
owner:RegisterEvent('PLAYER_LEAVING_WORLD')
pcall(owner.RegisterEvent,owner,'INPUT_DEVICE_INTERFACE_TRANSITION')
for _,event in ipairs({'COMMODITY_PRICE_UPDATED','COMMODITY_PRICE_UNAVAILABLE','COMMODITY_PURCHASE_SUCCEEDED','COMMODITY_PURCHASE_FAILED'}) do
 owner:RegisterEvent(event)
end
owner:RegisterEvent('AUCTION_HOUSE_BROWSE_RESULTS_UPDATED')
owner:RegisterEvent('AUCTION_HOUSE_BROWSE_RESULTS_ADDED')
owner:RegisterEvent('AUCTION_HOUSE_BROWSE_FAILURE')
owner:RegisterEvent('COMMODITY_SEARCH_RESULTS_UPDATED')
owner:RegisterEvent('ITEM_SEARCH_RESULTS_UPDATED')
owner:RegisterEvent('REPLICATE_ITEM_LIST_UPDATE')
owner:RegisterEvent('PLAYER_MONEY')
owner:RegisterEvent('MERCHANT_SHOW')
owner:RegisterEvent('MERCHANT_UPDATE')
owner:RegisterEvent('MERCHANT_CLOSED')
owner:RegisterEvent('OWNED_AUCTIONS_UPDATED')
pcall(owner.RegisterEvent,owner,'AUCTION_CANCELED')
pcall(owner.RegisterEvent,owner,'AUCTION_HOUSE_AUCTION_CREATED')
owner:RegisterEvent('ITEM_KEY_ITEM_INFO_RECEIVED')
owner:RegisterEvent('GLOBAL_MOUSE_DOWN');owner:RegisterEvent('GLOBAL_MOUSE_UP')
-- Observe offers only. Never inspect the forbidden trade money frame,
-- move an item, change bindings or activate a confirmation.
-- An informational overlay only. Never attach to a Blizzard frame or
-- register input handlers. A duplicate SHOW must not restart the hint.
local function hideMarketHint()
 local f=P.marketHint
 if f then f:Hide() end
end
local function showMarketHint(bank,summary,run)
 if not P.db or not P.db.bindings or P.open or P.tvActionFailed or P.voiceCapture or not bank and P.auctionPaused
  or InCombatLockdown() or P:StudioModal() then return end
 local keys=P:AuctionOpenKeys()
 if not keys and not summary then return end
 if bank and not P:BankBox() then keys=nil end
 if not keys and not summary then return end
 local field=bank and 'bankHint' or 'marketHint'
 local f=P[field]
 if not f then
  f=P.NewFrame('Frame',nil,UIParent)
  P:InitNotice(f);f:SetFrameStrata('DIALOG')
  f:SetScript('OnUpdate',function(self,dt)
   self.elapsed=self.elapsed+dt
   local duration=self.duration
   if self.progress and self.target and self.progressValue~=self.target then
    local value=self.progressValue+(self.target-self.progressValue)*math.min(1,dt*12)
    if math.abs(self.target-value)<.001 then value=self.target end
    self.progressValue=value
    if value>0 then self.progress:SetWidth(math.max(1,self.trackWidth*value));self.progress:Show() end
   end
   if self.elapsed>=duration or P.open or bank and not P.bankOpen or not bank and not P.auctionOpen or P.tvActionFailed
    or P.voiceCapture or InCombatLockdown() then self:Hide();return end
   if self.elapsed>duration-.6 then self:SetAlpha((duration-self.elapsed)/.6) end
  end)
  P[field]=f
 end
 local title,body,tone
 f.duration=run and 5 or bank and 2.8 or 3
 if run and run.count then
  local stage=run.finished and (run.complete and 'In bags' or 'Check pickup') or 'Bank to bags'
  title=stage..'   •   '..run.count..(run.count==1 and ' plan' or ' plans')..
   (run.total and run.total>0 and ('   •   '..run.moved..' / '..run.total..' items') or '')
  body=summary or 'Bank search'
  tone=run.finished and (run.complete and 'ready' or 'check') or 'bank'
 elseif bank then
  local prompt=keys and ('Press  |cffffdc78'..keys..'|r  to search')
  title=summary and (prompt or 'Bank') or 'Bank search'
  body=summary or prompt
  tone='bank'
 else
  title='Open PadChat'
  body=keys:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
  tone='market'
 end
 local transfer=bank and run and run.total and run.total>0
 f.elapsed=0;f:SetAlpha(1)
 local width=P:ShowNotice(f,bank and 'bank' or 'market',tone,title,body,transfer)
 if transfer then
  if not f.track then
   f.track=f:CreateTexture(nil,'ARTWORK')
   f.track:SetPoint('BOTTOMLEFT',62,9);f.track:SetColorTexture(.13,.21,.28,1)
   f.progress=f:CreateTexture(nil,'OVERLAY')
   f.progress:SetPoint('BOTTOMLEFT',62,9)
  end
  f.trackWidth=width-93
  f.track:SetSize(f.trackWidth,4);f.track:Show()
  run.progressKey=run.progressKey or {}
  if f.progressKey~=run.progressKey then f.progressValue=0 end
  f.progressKey=run.progressKey;f.target=math.min(1,run.moved/run.total)
  f.progress:SetSize(math.max(1,f.trackWidth*f.progressValue),4)
  if f.progressValue==0 then f.progress:Hide() else f.progress:Show() end
  if not run.finished then f.progress:SetColorTexture(.23,.83,1,1)
  elseif run.complete then f.progress:SetColorTexture(.38,1,.61,1)
  else f.progress:SetColorTexture(1,.74,.32,1) end
 elseif f.track then
  f.target=nil;f.progressKey=nil;f.track:Hide();f.progress:Hide()
 end
end
function P:ShowBankHint(saved,message,run)
 showMarketHint(true,message or saved and self:BankValue() or nil,run)
end
-- This strip is a sibling of the bank. Follow its screen coordinates
-- without adding a child, an anchor or an input handler to the game UI.
do
 local width,height=368,56
 local function createStatus(p)
  local f=p.NewFrame('Frame',nil,UIParent)
  f:Hide();f:EnableMouse(false);f:SetFrameStrata('DIALOG');f:SetSize(width,height)
  p:NoticeSkin(f,'bank',30)
  f.title=f:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  f.detail=f:CreateFontString(nil,'OVERLAY','GameFontHighlight')
  for i,line in ipairs({f.title,f.detail}) do
   line:SetPoint('TOPLEFT',60,i==1 and -6 or -28);line:SetSize(width-82,22)
   line:SetJustifyH('LEFT')
   if line.SetWordWrap then line:SetWordWrap(false) end
  end
  f.detail:SetTextColor(.91,.93,.99)
  return f
 end
 local function position(f,b)
  local w=UIParent.GetWidth and UIParent:GetWidth() or 1024
  local h=UIParent.GetHeight and UIParent:GetHeight() or 768
  local scale=math.max(.1,math.min(1,(w-16)/width,(h-16)/height))
  local sw,sh=width*scale,height*scale
  local ratio=(b.GetEffectiveScale and b:GetEffectiveScale() or 1)/(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
  local x,y=12,h-90
  local left,bottom,top,right=b.GetLeft and b:GetLeft(),b.GetBottom and b:GetBottom(),b.GetTop and b:GetTop(),b.GetRight and b:GetRight()
  if left and bottom and top then
   x=left*ratio+6
   if bottom*ratio>=sh+14 then y=bottom*ratio-6
   elseif top*ratio+sh+14<=h then y=top*ratio+sh+6
   elseif right and right*ratio+sw+64<=w then x=right*ratio+54;y=bottom*ratio+sh+6
   else y=h-8;x=w-sw-10 end
  end
  x=math.floor(math.max(8,math.min(w-sw-8,x)))
  y=math.floor(math.max(sh+8,math.min(h-8,y)))
  if f.left==x and f.top==y and f.scaleValue==scale then return end
  f.left=x;f.top=y;f.scaleValue=scale
  if f.SetScale then f:SetScale(scale) end
  f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',x/scale,y/scale)
 end
 function P:UpdateBankStatus()
  local b,f=BankFrame,self.bankStatus
  local character=Enum and Enum.BankType and Enum.BankType.Character
  if not self.bankOpen or not self.db or not b or InCombatLockdown() or self.tvActionFailed
   or b.IsForbidden and b:IsForbidden() or not b.IsVisible or not b:IsVisible()
   or character and b.GetActiveBankType and b:GetActiveBankType()~=character then
   if f then f:Hide() end
   return
  end
  if not f then f=createStatus(self);self.bankStatus=f end
  position(f,b)
  local bank=self:BankSnapshot()
  local pending=self.bankDelay and (self.bankRetries or 3)
  local state,title,detail=self:BankSyncInfo(bank)
  if self.bankPickup and self.bankPickup.expected then
   state='scanning';title='Checking transfer...';detail='Waiting for bags and bank to agree'
  elseif pending then
   if pending==3 then state='scanning';title='Scanning bank...';detail='Checking your personal bank'
   else state='retry';title=self.bankReason or 'Checking bank';detail='Retrying '..(3-pending)..' of 3   /   Keep the bank open' end
  elseif self.bankRecovery then
   state='waiting';title=self.bankReason or 'Waiting for bank';detail='Checking again   /   Keep the bank open'
  elseif self.bankPickup then
   state='scanning';title='Updating bank...';detail='Collecting planned materials'
  elseif state~='synced' then
   state='partial';title='Scan incomplete';detail=(self.bankReason or 'Try again')..'   /   Reopen bank'
  end
  if f.snapshot~=bank or f.state~=state or f.retry~=pending or f.last~=detail or f.reason~=self.bankReason then
   f.reason=self.bankReason
   f.snapshot=bank;f.state=state;f.retry=pending;f.last=detail
   if state=='synced' then
    local count,types=0,0
    for _,qty in pairs(bank.items) do count=count+qty;types=types+1 end
    title='Bank synced   •   '..count..(count==1 and ' item' or ' items')
    detail=types..(types==1 and ' type' or ' types')..'   /   '..detail
   end
   self:NoticeSkin(f,'bank',30)
   f.title:SetText(title);f.detail:SetText(detail)
   local colour=state=='synced' and {.45,1,.67} or state~='partial' and {1,.82,.32} or {1,.49,.39}
   f.title:SetTextColor(colour[1],colour[2],colour[3])
  end
  if not f:IsShown() then f:Show() end
 end
end
-- Summarize public slot data only. Never read or write protected controls.
local function tradeLabel(text)
 if issecretvalue and issecretvalue(text) or type(text)~='string' or text=='' or text:find('[%c|]') then return end
 if #text<=26 then return text end
 local n=23
 while n>0 and text:byte(n+1)>=128 and text:byte(n+1)<192 do n=n-1 end
 return text:sub(1,n)..'...'
end
local function tradeBasket(fn,linkFn,previous)
 if not fn then return end
 local first,count=nil,0
 local snapshot={}
 local changed
 -- Compare all six slots, including secondary stacks hidden by "+ more".
 -- The identifiers stay in memory for this trade only.

 for i=1,6 do
  local ok,name,_,qty=pcall(fn,i)
  if not ok or issecretvalue and (issecretvalue(name) or issecretvalue(qty))
   or name and type(name)~='string' or qty and type(qty)~='number' then return 'Check WoW' end
  local id=name
  if name and linkFn then
   local read,link=pcall(linkFn,i)
   if read and not (issecretvalue and issecretvalue(link)) and type(link)=='string' then
    id=link:match('|H(item:[^|]+)|h') or name
   end
  end
  snapshot[i]={id=id,qty=qty,name=tradeLabel(name)}
  if previous and (previous[i].id~=id or previous[i].qty~=qty) then changed=changed or i end
  if name then
   count=count+1
   first=first or ((tradeLabel(name) or 'Item')..(type(qty)=='number' and qty>1 and ' x'..qty or ''))
  end
 end
 return first and first..(count>1 and ' + '..(count-1)..' more' or ''),snapshot,changed
end
local function tradeHint(event)
 if not P.tradeOpen or not P.pttNotice or InCombatLockdown() or P.tvActionFailed then return end
 local message='Give items in slots 1-6. For enchants use Will Not Be Traded.'
 if event~='TRADE_SHOW' then
  local ok,item,_,_,_,enchant=pcall(GetTradePlayerItemInfo,7)
  if not ok or issecretvalue and (issecretvalue(item) or issecretvalue(enchant)) then
   message='Review the items and any enchant in WoW.'
  elseif item then
   local change=tradeLabel(enchant)
   if P.lastEnchant and (P.lastEnchant~=enchant or P.lastEnchantItem~=item) then P.enchantChanged=true end
   P.lastEnchant=change and enchant or nil;P.lastEnchantItem=item
   message=(tradeLabel(item) or 'Item')..(change and ('   /   Check the enchant   '..change) or '   /   Wait for the enchant before accepting.')
  elseif P.lastEnchantItem then
   P.enchantChanged=true
   P.lastEnchant=nil;P.lastEnchantItem=nil
   message='Enchant slot cleared. Check the item before accepting.'
  elseif event=='PLAYER_TRADE_MONEY' or event=='REVIEW' then message='Check both sides of the trade before accepting.' end
 end
 local line='Pick up coins in PadChat, then place them in WoW.'
 local goods,review='',''
 if event~='TRADE_SHOW' and GetTradeTargetItemInfo then
  local give,ours,left=tradeBasket(GetTradePlayerItemInfo,GetTradePlayerItemLink,P.tradeOurs)
  local receive,theirs,right=tradeBasket(GetTradeTargetItemInfo,GetTradeTargetItemLink,P.tradeTheirs)
  if ours then P.tradeOurs=ours end
  if theirs then P.tradeTheirs=theirs end
  if event=='REVIEW' and ours and theirs then
   local function describe(v)
    if not v.id then return '-' end
    return (v.name or 'Check WoW')..(v.qty and v.qty>1 and ' x'..v.qty or '')
   end
   for i=1,6 do
    if ours[i].id or theirs[i].id then
     review=review..'\n'..i..'    '..describe(ours[i])..'     /     '..describe(theirs[i])
    end
   end
   if review~='' then review='\nYou give     /     You receive'..review end
  end
  if left or right then
   P.tradeSlotChange=(left and ('Your slot '..left) or '')..(left and right and ' + ' or '')..(right and ('Their slot '..right) or '')
   P.tradeSlotUntil=GetTime()+8
  end
  if review~='' then goods=review
  elseif give or receive then
   goods='\nGive   '..(give or '—')..'     /     Get   '..(receive or '—')
   if message:find('Will Not Be Traded',1,true) then message='Only put items you intend to give away in the top six slots.' end
  end
 end
 if event~='TRADE_SHOW' then
  local function coins(fn)
   if not fn then return end
   local ok,n=pcall(fn)
   if ok and not (issecretvalue and issecretvalue(n)) and type(n)=='number' and n>=0 and n<1e14 and n%1==0 then
    return P.Coins(n,' '),n
   end
  end
  local give,outgoing=coins(GetPlayerTradeMoney)
  local receive,incoming=coins(GetTargetTradeMoney)
  if give or receive then
   line='You give   '..(give or 'Check WoW')..'    /    You receive   '..(receive or 'Check WoW')
   if P.lastTradeAmounts and line~=P.lastTradeAmounts then
    P.tradeChangedAt=GetTime()
   end
   P.lastTradeAmounts=line
   if event=='REVIEW' and outgoing and incoming and (outgoing>0 or incoming>0) then
    local n=math.abs(outgoing-incoming)
    line=line..'\n'..(outgoing==incoming and 'No net gold change' or
     (outgoing>incoming and 'You pay   ' or 'You gain   ')..P.Coins(n,' '))
   end
   if P.tradeChangedAt and GetTime()-P.tradeChangedAt<4 then line='|cffffcb60Changed|r    '..line end
  end
 end
 if P.tradeSlotUntil and GetTime()<P.tradeSlotUntil then
  local warning='|cffffcb60'..P.tradeSlotChange..' changed|r'
  if P.lastEnchantItem then goods='\n'..warning..goods
  else message=warning..'   Check both sides before accepting.' end
 end
 if P.enchantChanged then message='|cffffcb60Enchant changed|r   '..message end
 local name=P.lastTrader and P.lastTrader.name
 local title=name and #name<=48 and ('Trade with '..name) or 'Trade'
 P:VoiceChannelNotice(message..goods..'\n'..line,'trade',title)
 P.tradeHintToken=P.pttNoticeToken
 return true
end
-- The ordinary shortcut can re-read the offers without opening an editor.
function P:ReviewTrade()
 local ok,shown=pcall(tradeHint,'REVIEW')
 return ok and shown
end
local function endTrade()
 P:CloseTradeCoins()
 if P.tradeOpen then
  P.tradeReturning=true
  if P.lastTrader then P.lastTrader.untilTime=GetTime()+120 end
 end
 P.lastEnchant=nil;P.lastEnchantItem=nil;P.enchantChanged=nil
 P.tradeOurs=nil;P.tradeTheirs=nil;P.tradeSlotChange=nil;P.tradeSlotUntil=nil
 P.tradeOpen=nil;P.tradeMoneyUpdate=nil;P.lastTradeAmounts=nil;P.tradeChangedAt=nil
 if P.tradeHintToken and P.tradeHintToken==P.pttNoticeToken then P.pttNotice:Hide() end
 P.tradeHintToken=nil;P.tradeHintUntil=nil
end
owner:RegisterEvent('TRADE_TARGET_ITEM_CHANGED');owner:RegisterEvent('TRADE_UPDATE');owner:RegisterEvent('TRADE_PLAYER_ITEM_CHANGED');owner:RegisterEvent('PLAYER_TRADE_MONEY')
pcall(owner.RegisterEvent,owner,'TRADE_MONEY_CHANGED')
pcall(owner.RegisterEvent,owner,'TRADE_ACCEPT_UPDATE')
owner:RegisterEvent('TRADE_SKILL_SHOW');owner:RegisterEvent('TRADE_SKILL_LIST_UPDATE')
pcall(owner.RegisterEvent,owner,'TRADE_SKILL_CLOSE')
owner:RegisterEvent('PLAYER_STARTED_MOVING');owner:RegisterEvent('PLAYER_STOPPED_MOVING')
owner:RegisterEvent('NEW_RECIPE_LEARNED')
owner:RegisterEvent('BAG_UPDATE_DELAYED')
pcall(owner.RegisterEvent,owner,'PLAYER_EQUIPMENT_CHANGED')
owner:RegisterEvent('BANKFRAME_OPENED');owner:RegisterEvent('BANKFRAME_CLOSED')
owner:RegisterEvent('PLAYERBANKSLOTS_CHANGED')
pcall(owner.RegisterEvent,owner,'BANK_TABS_CHANGED')
owner:RegisterEvent('ITEM_DATA_LOAD_RESULT')
owner:RegisterEvent('MAIL_CLOSED');owner:RegisterEvent('MAIL_SEND_SUCCESS')
owner:RegisterEvent('MAIL_SHOW');owner:RegisterEvent('MAIL_INBOX_UPDATE')
pcall(owner.RegisterEvent,owner,'MAIL_SEND_INFO_UPDATE')
if owner.RegisterUnitEvent then owner:RegisterUnitEvent('UNIT_SPELLCAST_SUCCEEDED','player')
else owner:RegisterEvent('UNIT_SPELLCAST_SUCCEEDED') end
local speakerEvents={CHAT_MSG_SAY='Say',CHAT_MSG_YELL='Yell',CHAT_MSG_CHANNEL='Channel',CHAT_MSG_PARTY='Party',
 CHAT_MSG_PARTY_LEADER='Party',CHAT_MSG_RAID='Raid',CHAT_MSG_RAID_LEADER='Raid'}
for event in pairs(speakerEvents) do owner:RegisterEvent(event) end
handlePadEvent=function(_,event,addon,blockedFunction,spellID)
 if event=='INPUT_DEVICE_INTERFACE_TRANSITION' then
  if P.auctionOpen then P.auctionInputChanged=true end
  if P.ObserveControllerStyle then P:ObserveControllerStyle(addon,blockedFunction) end
  return
 end
 if (event=='PLAYER_LOGIN' or event=='PLAYER_ENTERING_WORLD') and P.ObserveControllerStyle then P:ObserveControllerStyle() end
 if speakerEvents[event] then
  -- The second argument is the sender. Do not read or record the message.
  if P.db and not InCombatLockdown() and P.NoteSpeaker then pcall(P.NoteSpeaker,P,blockedFunction,speakerEvents[event]) end
  return
 end
 if event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_ENTERING_WORLD' then P.speakers=nil end
 if event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED' or event=='GAME_PAD_DISCONNECTED'
  or event=='TRADE_SHOW' or event=='AUCTION_HOUSE_SHOW' then
  P.tellHandoff=nil;P.menuTell=nil;P.recentTell=nil;P.nativeTellPrefix=nil
  -- A fresh voice request can start after the transition. Don't carry an
  -- earlier acknowledgement across a disconnect, combat or a new window.
  P.voiceDeliveryEpoch=(P.voiceDeliveryEpoch or 0)+1
 end
 if event=='PLAYER_STARTED_MOVING' then
  P.vendorMoving=true
  if (P.open or P.wheelHold) and not atService() then
   P.wheelHold=nil
   if P.open then P:Close() end
  end
  if P.auctionOpen or P.bankOpen or P.tradeOpen or P.professionOpen or P:HasNumberOverride() then
   P.panelMoving=true;P.bankPickup=nil;P.bankStart=nil;P.bankPressed=nil
   if P.tradeOpen then P:CloseTradeCoins() end
   resetSearchPress();cancelPanelPresses()
   P.yieldBlockedPanel=true
  end
  return
 elseif event=='PLAYER_STOPPED_MOVING' or event=='PLAYER_ENTERING_WORLD' or event=='PLAYER_LEAVING_WORLD' then
  P.panelMoving=nil;P.vendorMoving=nil
  if event=='PLAYER_STOPPED_MOVING' then return end
 end
 if event=='TRADE_SHOW' or event=='TRADE_CLOSED' then P.tradeSeen=nil end
 -- A new interaction can arrive without MAIL_CLOSED. Finish once,
 -- before a bank transfer can change the bag count, then discard the visit.
 if event=='MAIL_CLOSED' or event=='BANKFRAME_OPENED' or event=='AUCTION_HOUSE_SHOW' then
  if P.mailOpen and P.mailVisitStock and P.ReconcileMailBags then
   pcall(P.ReconcileMailBags,P,event~='MAIL_CLOSED')
  end
  P.mailVisitStock=nil
 elseif event=='PLAYER_LEAVING_WORLD' then P.mailVisitStock=nil end
 if event=='BANKFRAME_OPENED' or event=='BANKFRAME_CLOSED' then P.bankSeen=nil end
 if event=='TRADE_SKILL_SHOW' then P.professionOpen=true;P.professionSeen=nil end
 if event=='TRADE_SKILL_CLOSE' or event=='PLAYER_LEAVING_WORLD' then
  P.professionOpen=nil;P.professionSeen=nil;P.bookDue=nil
  if event=='TRADE_SKILL_CLOSE' then
   local f=P.searchField
   if f and not f.auctionVisit and f.label=='Recipe search' then P:Close() end
   P.yieldBlockedPanel=true
   return
  end
 end
 if P.tradeOpen then
  -- The two acceptance flags normally arrive as 0 or 1. A partial update
  -- cancels review, but cannot clear a previous acceptance.
  local accepted=event=='TRADE_ACCEPT_UPDATE'
  local locked=accepted and ((issecretvalue and (issecretvalue(addon) or issecretvalue(blockedFunction)))
   or addon==1 or addon==true or blockedFunction==1 or blockedFunction==true)
  if event=='PLAYER_REGEN_DISABLED' or event=='GAME_PAD_DISCONNECTED' or event=='ADDON_ACTION_BLOCKED'
   or event=='ADDON_ACTION_FORBIDDEN' or event=='TRADE_SHOW' or event=='PLAYER_LEAVING_WORLD'
   or locked or event=='AUCTION_HOUSE_SHOW' then
   if locked then P.coinsAccepted=true end
   P:CloseTradeCoins()
  elseif accepted or event=='PLAYER_TRADE_MONEY' or event=='TRADE_PLAYER_ITEM_CHANGED' or event=='TRADE_TARGET_ITEM_CHANGED'
   or event=='TRADE_MONEY_CHANGED' or event=='TRADE_UPDATE' or event=='PLAYER_MONEY' then
   if accepted and (addon==0 or addon==false) and (blockedFunction==0 or blockedFunction==false) then P.coinsAccepted=nil end
   P.tradeCoinRevision=(P.tradeCoinRevision or 0)+1
   P:ResetTradeReview('Trade changed. Review the amount again.')
  elseif P.coinBatch then
   local press=P.coinBatch.press
   local source=press and press.input or P.coinBatch.reviewInput
   if event=='DISPLAY_SIZE_CHANGED' or event=='UI_SCALE_CHANGED'
    or event=='GLOBAL_MOUSE_DOWN' and source and source~='mouse'
    or event=='GAME_PAD_ACTIVE_CHANGED' and (addon==false and source=='pad' or addon==true and source=='mouse') then
    P:ResetTradeReview('Input changed. Review the amount again.')
   end
  end
 end
 if P.conflictingAddon then return end
 if event=='AUCTION_HOUSE_SHOW' or event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD' then
  if event=='AUCTION_HOUSE_CLOSED' and P.auctionOpen then P.lastHouseStage=auctionStage()
  elseif event~='AUCTION_HOUSE_CLOSED' then P.lastHouseStage=nil end
  P.houseGoneSince=nil;P.nextHouseCheck=nil
 end
 if event=='DISPLAY_SIZE_CHANGED' or event=='UI_SCALE_CHANGED' then
  if P.tool then P.tool.listPress=nil end
  if P.choicePress then P:CancelChoicePress() end
 end
 if P.tool and P.tool.wheel and (event=='GAME_PAD_DISCONNECTED' or event=='GAME_PAD_ACTIVE_CHANGED'
  or event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED'
  or event=='UI_SCALE_CHANGED' or event=='DISPLAY_SIZE_CHANGED') then
  if event~='GAME_PAD_ACTIVE_CHANGED' or addon~=false then P.tool.mouseWheelPress=nil end
  P.tool.aimed=nil;P.tool.waitForCenter=true
 end
 if P.addonNav and (event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_REGEN_DISABLED'
  or event=='PLAYER_LEAVING_WORLD' or event=='AUCTION_HOUSE_SHOW' or event=='TRADE_SHOW'
  or event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='GAME_PAD_ACTIVE_CHANGED' and addon==false) then
  P:StopAddonNavigation()
 end
 if event=='PLAYER_REGEN_ENABLED' and P.addonOutline and not P.addonNav then
  pcall(P.addonOutline.EnableGamePadButton,P.addonOutline,false)
 end
 if (P.bankOpen or P.bankBound) and (event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_REGEN_DISABLED'
  or event=='PLAYER_REGEN_ENABLED' or event=='PLAYER_LEAVING_WORLD' or event=='AUCTION_HOUSE_SHOW'
  or event=='TRADE_SHOW' or event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN'
  or event=='GAME_PAD_ACTIVE_CHANGED' and addon==false) then
  if event~='GAME_PAD_ACTIVE_CHANGED' and event~='GAME_PAD_DISCONNECTED' then
   P.bankStart=nil;P.bankPickup=nil
  end
  P:EndBankAssist()
 end
 if event=='BANKFRAME_OPENED' or event=='BANKFRAME_CLOSED' or event=='PLAYERBANKSLOTS_CHANGED' or event=='BANK_TABS_CHANGED' then
  pcall(P.BankEvent,P,event);return
 end
 if P.bankOpen and (event=='PLAYER_LEAVING_WORLD' or event=='BAG_UPDATE_DELAYED') then pcall(P.BankEvent,P,event) end
 if event=='UNIT_SPELLCAST_SUCCEEDED' then
  if P.RecordCraft then pcall(P.RecordCraft,P,addon,blockedFunction,spellID) end
  return
 end
 if event=='MERCHANT_SHOW' or event=='MERCHANT_UPDATE' or event=='MERCHANT_CLOSED'
  or P.vendorHere and (event=='PLAYER_MONEY' or event=='BAG_UPDATE_DELAYED')
  or event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED' then
  pcall(P.VendorVisit,P,event)
 end
 if event=='MAIL_SHOW' then P.mailOpen=true;P.mailSeen=nil end
 if event=='MAIL_CLOSED' or event=='PLAYER_LEAVING_WORLD' then P.mailOpen=nil;P.mailSeen=nil;P.invoiceView=nil end
 if event=='BANKFRAME_CLOSED' or event=='MAIL_CLOSED' or event=='TRADE_CLOSED' or event=='TRADE_SKILL_CLOSE' then
  P.checkCrossAt=GetTime()+.3;P.crossFollowup=true
 end
 if event=='MAIL_SHOW' or event=='MAIL_INBOX_UPDATE' then
  if P.ReadSaleMail then pcall(P.ReadSaleMail,P) end
  if P.ReadInboxStock then pcall(P.ReadInboxStock,P,event=='MAIL_SHOW') end
  return
 end
 if event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD' then P.sellPreview=nil end
 if event=='AUCTION_HOUSE_AUCTION_CREATED' or event=='AUCTION_CANCELED' then
  if P.DepositEvent then pcall(P.DepositEvent,P,event,addon) end
  return
 end
 if event=='OWNED_AUCTIONS_UPDATED' then
  if P.ObserveRecipeSales then pcall(P.ObserveRecipeSales,P) end
  return
 end
 -- A named block belonging to another addon need not discard a read-only
 -- price lookup. All order, controller and attribution handling still runs.
 if P.flipScan and not pcall(P.VendorPriceEvent,P,event,addon) then P.flipScan=nil end
 if P.rankScan or P.priceScan then
  local block=event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN'
  if not block or (issecretvalue and issecretvalue(addon)) or type(addon)~='string'
    or addon=='' or addon==name or addon=='UNKNOWN' or addon=='<unknown>' then
   if event=='AUCTION_HOUSE_CLOSED' then
    -- A price widget failure must not strand input on the departing visit.
    if P.rankScan and not pcall(P.RankEvent,P,event) then P.rankScan=nil end
    if P.priceScan and not pcall(P.RecipePriceEvent,P,event,addon) then P.priceScan=nil end
   else
    if P.rankScan then P:RankEvent(event) end
    if P.priceScan then P:RecipePriceEvent(event,addon) end
   end
  end
 end
 if event=='REPLICATE_ITEM_LIST_UPDATE' then return end
 if event=='COMMODITY_SEARCH_RESULTS_UPDATED' or event=='ITEM_SEARCH_RESULTS_UPDATED' then return end
 if P.order then P:OrderEvent(event,addon,blockedFunction) end
 if event=='AUCTION_HOUSE_BROWSE_FAILURE' or event=='ITEM_KEY_ITEM_INFO_RECEIVED' then
  local f=P.searchField
  if f and f.market and f.job and f.auctionVisit==P.auctionVisit then
   if event=='AUCTION_HOUSE_BROWSE_FAILURE' and f.job.waiting then f.job.failed=true
   elseif event=='ITEM_KEY_ITEM_INFO_RECEIVED' and f.job.received then f.job.names=true end
  end
  return
 end
 if event=='AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' or event=='AUCTION_HOUSE_BROWSE_RESULTS_ADDED' then
  local f=P.searchField
  if P.auctionOpen and f and f.market and f.job and f.auctionVisit==P.auctionVisit then
   f.job.updated=true
  end
  -- Record a result arrival only. Never steal focus or open a panel on a network event.
  P.resultArrival=nil;P.expiredResults=nil
  if P.auctionOpen and P.NoteAuctionResults then pcall(P.NoteAuctionResults,P) end
  return
 end
 if event=='AUCTION_HOUSE_SHOW' or event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD' then
  P.resultArrival=nil;P.hintedResults=nil;P.expiredResults=nil;P.marketReplaced=nil
 end
 if event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' then
  -- A warning can open between the down and up edges of a press. Forget
  -- only our local gestures, even when another addon was named or logging
  -- is off. Never dismiss the prompt or change Blizzard bindings here.
  resetSearchPress()
  cancelPanelPresses()
  -- The reported addon can change during a burst. Leave native routes
  -- alone until WoW is back in gameplay, independent of diagnostic logging.
  if not (issecretvalue and issecretvalue(blockedFunction)) and
   (blockedFunction=='SetPreferredGamepadInteractTarget()' or blockedFunction=='SetPreferredGamepadInteractTarget') then
   P.controllerHandoff=true;P.handoffUntil=GetTime()+.5;P.yieldBlockedPanel=true
  end
  pcall(recordControllerBlock,addon,blockedFunction,event)
  if issecretvalue and issecretvalue(addon) or addon~=name then return end
 end
 if event=='GLOBAL_MOUSE_DOWN' or event=='GLOBAL_MOUSE_UP' then
  if event=='GLOBAL_MOUSE_DOWN' then
   P:NoteInput(false)
   if addon=='LeftButton' or addon=='RightButton' then panelMouseDown() end
  end
  if event=='GLOBAL_MOUSE_DOWN' and P.physicalTyping and P.typeBox.IsMouseOver and not P.typeBox:IsMouseOver() then
   P:EndPhysicalTyping()
  end
  headerPress=nil;mousePress(event,addon);return
 end
 if event=='GAME_PAD_ACTIVE_CHANGED' then
  -- A connected pad can become active while the pointer is still reading
  -- a recipe. Only an actual menu input should replace that preview.
  -- Keep all native handoff and held-button cleanup below intact.
  local panel=P.recipePanel
  local hovering=addon==true and P.hintPad==false and P.open and P.tool and P.tool.book
   and panel and panel:IsShown() and (P.recipeHover or panel.rank and panel.rank.hover)
  -- A stick waking up must not interrupt a real edit. Bound button
  -- presses still end typing, and device transitions still clear holds.
  local typing=addon==true and P.physicalTyping and P.physicalTyping.edited and GetCurrentKeyBoardFocus()==P.typeBox
  if type(addon)=='boolean' and not hovering and not typing then P:NoteInput(addon) end
  if addon==true and not typing then P:EndPhysicalTyping() end
  -- The mouse-down that switched input may already have arrived. Keep
  -- that first click, but discard edges belonging to the previous device.
  if addon==false then crossBox,crossDown=nil,nil
  else mouseBox,mouseUp=nil,nil end
  cancelPanelPresses(addon==false)
 elseif event=='AUCTION_HOUSE_SHOW' or event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD'
  or event=='GAME_PAD_DISCONNECTED' or event=='GAME_PAD_CONNECTED' or event=='PLAYER_REGEN_DISABLED'
  or event=='TRADE_SHOW' or event=='TRADE_CLOSED' then
  if event=='GAME_PAD_DISCONNECTED' then P:NoteInput(false) end
  P.wheelHold=nil
  resetSearchPress()
  cancelPanelPresses()
 end
 if event=='TRADE_PLAYER_ITEM_CHANGED' or event=='TRADE_TARGET_ITEM_CHANGED'
  or event=='TRADE_MONEY_CHANGED' or event=='TRADE_ACCEPT_UPDATE' then
  if not (issecretvalue and issecretvalue(addon)) then pcall(tradeHint,event) end
  return
 end
 if event=='PLAYER_TRADE_MONEY' or event=='TRADE_UPDATE' then
  if P.tradeOpen then
   local token={}
   P.tradeMoneyUpdate=token
   C_Timer.After(.4,function()
    if P.tradeMoneyUpdate==token then pcall(tradeHint,event) end
   end)
  end
  return
 end
 if event=='TRADE_SHOW' then
  P.tradeOpen=true;P.lastTradeAmounts=nil;P.tradeChangedAt=nil
  P.coinsAccepted=nil;P.coinShowUntil=GetTime()+2
  P.tradeOurs=nil;P.tradeTheirs=nil;P.tradeSlotChange=nil;P.tradeSlotUntil=nil
  P.lastEnchant=nil;P.lastEnchantItem=nil;P.enchantChanged=nil
  P:RememberTrader()
  P.tradeVoiceInterrupted=true
  P.tradeGeneration=(P.tradeGeneration or 0)+1
  P.openDevice=nil;P.openPrimaryDown=true;P.openSearchBox=nil
  P.slotPress=nil;P.tradeReturning=nil;P.tradeMoneyUpdate=nil
  -- Cancel before dropping focus. EndVoiceField normally restores a parked
  -- whisper, which would otherwise take focus back from the trade.
  if P.voiceField then P.voiceField.cancelled=true end
  if P.voiceDraft or P.voiceField or P.directVoiceToken or P.directVoicePending or P.voiceProbeToken
   or P.pttBox and P.pttBox:IsShown() then P:AbortDirectVoice() end
  if P.reloadPrompt and P.reloadPrompt:IsShown() then P.reloadPrompt:Hide() end
  if P.optionsFrame and P.optionsFrame:IsShown() then
   P.parkSettings=true
   P.optionsFrame:Hide()
   P.parkSettings=nil
  end
  if P.HasNumberOverride and P:HasNumberOverride() then P:EndNumberAdjust() end
  if P.open then P:Close() end
  pcall(tradeHint,event)
  -- A short trade can start and finish between probe and delivery.
  -- Retain the visit fence until a fresh probe, even after the trade ends.
  if P.searchField and P.searchField.auctionVisit and P.searchField.voiceID then
   P.auctionVoiceID=P.searchField.voiceID
   P.searchField.voiceID=nil
  end
  return
 end
 if event=='TRADE_CLOSED' then endTrade();return end
 if event=='PLAYER_LEAVING_WORLD' then
  yieldControls()
  P.whisperPreview=nil;P.inbox=nil;P.lastInboxSender=nil;P.recentPost=nil;P.leaderDraft=nil;P.sawPlayerBags=nil
  if P.inboxBadge then P.inboxBadge:Hide() end
  P.resumeAfterFight=nil;P.disconnectedAt=nil
  P.lastTrader=nil
  -- A zone transfer can skip AUCTION_HOUSE_CLOSED entirely.
  if P.auctionOpen or P.searchField and P.searchField.auctionVisit then
   P:NumberHouseChanged(false)
  end
  P.crossFollowup=nil;P.checkCrossAt=nil
  endTrade();P.tradeReturning=nil;P.auctionOpen=nil;P.auctionSettleUntil=nil;P.auctionClosedAt=nil;P.auctionR3Pending=nil
 end
 if event=='TRADE_SKILL_SHOW' or event=='TRADE_SKILL_LIST_UPDATE' or event=='NEW_RECIPE_LEARNED' then
  P.bookDue=P.bookDue or GetTime()+.2
  if P.searchField then P.searchField.groups=nil end
  return
 end
 if event=='ITEM_DATA_LOAD_RESULT' then
  local id,success=addon,blockedFunction
  local menu=P.tool and P.tool.book and P.tool.book.bestMenu
  if menu and menu.waiting and not (issecretvalue and issecretvalue(id)) and type(id)=='number'
   and menu.waiting[id] then menu.waiting[id]=nil end
  if P.recipePreview and not (issecretvalue and (issecretvalue(id) or issecretvalue(success))) and id then
   P:RefreshRecipeInfo(id,success==true)
  end
  if P.tool and P.tool.reportLoads then P:ReportItemLoaded(id,success);return end
  if P.tool and P.tool.loadingItems and not (issecretvalue and (issecretvalue(id) or issecretvalue(success)))
   and success and P.tool.loadingItems[id] then
   if P.tool.auction=='ahList' then P:ShoppingList()
   elseif P.tool.book then
    -- The item name changed. Keep the existing tabs, title and plan editor.
    if P.open and P:SearchFieldReady() and not P:StudioModal() then P:LoadBookSelection(P.tool,true) end
   else P:AuctionList('ahMaterials') end
  end
  return
 end
 if event=='GAME_PAD_CONNECTED' or event=='GAME_PAD_DISCONNECTED' then
  P.checkConnectionAt=GetTime()+1
  if event=='GAME_PAD_DISCONNECTED' and P.open then
   P.disconnectedAt=GetTime()
   if not InCombatLockdown() and not P.order and not P:TradeActive() and not P.voiceDraft and not P.voiceField then
    P:VoiceChannelNotice('Controller disconnected. Continue with the mouse or reconnect.')
   end
  elseif event=='GAME_PAD_CONNECTED' and P.disconnectedAt then
   P.disconnectedAt=nil
   if P.open and not InCombatLockdown() and not P.order and not P:TradeActive() and not P.voiceDraft and not P.voiceField then
    P:VoiceChannelNotice('Controller connected. Centre the sticks to continue.')
   end
  end
 end
 if event=='BAG_UPDATE_DELAYED' or event=='PLAYER_EQUIPMENT_CHANGED' then
  if P.open and P.bagLinks and not InCombatLockdown() then P:CheckLinkedItems() end
  if P.tool and P.RefreshBagDetails then P:RefreshBagDetails() end
  if event=='BAG_UPDATE_DELAYED' and P.tool and P.RefreshMaterialCounts then P:RefreshMaterialCounts() end
  return
 end
 if event=='MAIL_SEND_INFO_UPDATE' then
  P.outgoingItems=nil
  if GetSendMailItem and not InCombatLockdown() then
   local count=0
   for i=1,math.min(ATTACHMENTS_MAX_SEND or 12,32) do
    local ok,name=pcall(GetSendMailItem,i)
    if not ok or issecretvalue and issecretvalue(name) then return end
    if name then count=count+1 end
   end
   P.outgoingItems=count
  end
  return
 end
 if event=='MAIL_CLOSED' or event=='MAIL_SEND_SUCCESS' then
  P.outgoingItems=nil
  P.mailSession=(P.mailSession or 0)+1
  if P.searchField and (P.searchField.mailVisit or P.searchField.kind=='recipient') then P:Close() end
  return
 end
 if event=='AUCTION_HOUSE_SHOW' or event=='AUCTION_HOUSE_CLOSED' then
  P:TraceCore('auction-event')
  local wasOpen=P.auctionOpen
  if event=='AUCTION_HOUSE_SHOW' and not wasOpen then
   P.auctionIncident=nil
   P.auctionCleanAt=nil
   P.ordered=nil;P.activeListings=nil
   if P.RecipeHouse then P.recipeRate,P.recipeRateAssumed=P:RecipeHouse() end
  elseif event=='AUCTION_HOUSE_CLOSED' then P.recipeRate,P.recipeRateAssumed=nil,nil end
  P.auctionOpen=event=='AUCTION_HOUSE_SHOW'
  if P.auctionOpen then
   lastReported=nil
   P.auctionManual=P:ManualAuctionInput()
   -- Keep the previous visit through duplicate CLOSE notifications.
   P.previousAuctionRoute=P.auctionRoute
   P.previousAuctionFilled=P.auctionFilled
   P.auctionRoute='none'
   P.auctionFilled=false
   if P.open and not P.searchField then
    -- Close only our overlay. Close preserves the chat model and cancels
    -- a pending voice draft without sending it or submitting the field.
    P.auctionRoute='parked-chat'
    P:Close()
   end
   P.auctionEditorUsed=false
   P.auctionInputChanged=false
   -- Ordinary settings buttons accept release-only clicks. Return their
   -- bindings to WoW before a release can change a setting in a new visit.
   if P.optionBindingsActive and P.optionsFrame and P.optionsFrame:IsShown() then
    P.parkSettings=true
    P.optionsFrame:Hide()
    P.parkSettings=nil
   end
  elseif wasOpen and P.open and not P.searchField then
   -- Chat explicitly opened from Search belongs to the departing visit.
   P:Close()
  end
  trace(P.auctionOpen and (P.auctionManual and 'open-manual' or 'open') or 'close')
  P.auctionClosedAt=not P.auctionOpen and GetTime() or nil
  P.auctionSettleUntil=P.auctionClosedAt and P.auctionClosedAt+.25 or nil
  P.crossFollowup=not P.auctionOpen
  P.checkCrossAt=not P.auctionOpen and GetTime()+.55 or nil
  if P.NumberHouseChanged then P:NumberHouseChanged(event=='AUCTION_HOUSE_SHOW') end
  if not P.auctionOpen then hideMarketHint()
  elseif not wasOpen then pcall(showMarketHint) end
  return
 end
 if event=='PLAYER_LEAVING_WORLD' then hideMarketHint() end
 if event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD' or event=='GAME_PAD_ACTIVE_CHANGED' then
  if P.menuHold then
   P.buttons[P.menuHold.key].pressed=nil;P.menuHold=nil
   if P.open and not InCombatLockdown() then P:Refresh() end
  end
 end
 if event=='GAME_PAD_ACTIVE_CHANGED' then
  -- This synchronous event also fires when the last input changes.
  -- Cancel stale presses, but leave keyboard, mouse and voice slots intact.
  if P.auctionOpen then
   P.auctionInputChanged=true
   if P.AuctionControllerMode then P:AuctionControllerMode() end
  end
  if P.auctionOpen or P.auctionClosedAt and GetTime()-P.auctionClosedAt<=3 then
   trace(addon==false and 'pad-inactive' or 'pad-active')
  end
  P:TraceCore(addon==false and 'mouse' or 'gamepad')
  P.padInactive=addon==false
  P.slotPress=nil
  if P.padInactive then
   P.tellOpeningPress=nil
   P.openDevice=nil;P.openPrimaryDown=nil;P.numberSwitchPending=true
  end
 elseif event=='PLAYER_ENTERING_WORLD' or event=='GAME_PAD_CONNECTED' then P.padInactive=nil end
 if event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD' then P.tellOpeningPress=nil;P.numberInputSuspended=true
 elseif event=='GAME_PAD_CONNECTED' or event=='PLAYER_ENTERING_WORLD' then P.numberInputSuspended=nil end
 if event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED' then P.slotPress=nil end
 if P.EndNumberAdjust and (event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD'
  or event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_REGEN_ENABLED') then
  P:EndNumberAdjust()
 end
 if event=='ADDON_LOADED' and addon==name then
  P:InitDB()
  -- Keep input isolation independent of the native directional links.
  local action=P.db.lastBlockedAction
  P.nativeIsolation=action=='SetPreferredGamepadInteractTarget()' or action=='SetPreferredGamepadInteractTarget'
   or P.db.controllerBlockSeen==true
  if P.nativeIsolation then P.db.controllerBlockSeen=true;trace('native-isolation') end
  -- A previous controller transition marked our core flag. Prefer a
  -- separate Market draft even when Buy already has the mouse caret.
  P.privateBuy=P.nativeIsolation and type(P.db.handoffFlags)=='string'
   and P.db.handoffFlags:find('currentCoreBindingActive=self',1,true)~=nil
  if not P.db.detailDisabled then trace(setDetail(true) and 'detail-on' or 'detail-unverified') end
 elseif event=='PLAYER_LOGIN' then
  trace('login');P:TraceCore('login');P.db.diagnosticBuild=diagnosticBuild
  local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if loaded and (loaded('ControllerKeyboard') or loaded('ControllerKeyboardTouchpad')) then
   P.conflictingAddon=true;P:Print('Disable ControllerKeyboard and ControllerKeyboardTouchpad, then restart WoW to use PadChat.');return
  end
  P:BuildUI();P:InitPTT();bindOpen();P.bindingStartupComplete=true;P:InitMinimapButton();P:ControllerOnboarding()
  if P.InitInbox then pcall(P.InitInbox,P) end
  P.checkConnectionAt=GetTime()+2
  if P.InitBattery then P:InitBattery() end
  if SendChatMessage then hooksecurefunc('SendChatMessage',sent) end
  if C_ChatInfo and C_ChatInfo.SendChatMessage then hooksecurefunc(C_ChatInfo,'SendChatMessage',sent) end
  if P.db.voiceBlockedKeys and P.db.voiceBlockedKeys~='' then
   P:Print('Reserved shortcuts already in use. See Help > Voice diagnostics. Save and reload before using voice.')
  end
  local key,pad=P:OpeningLabels()
  local shortcut=key and pad and (key..' or '..pad) or key or pad or '/pc'
  if P:TapForWheel() then
   P:Print('Tap %s for the wheel. Hold for the keyboard. %s also opens the keyboard.',pad,key or '/pc')
  else P:Print('Ready. Open PadChat with %s. Options > Basics > Quick guide. Voice is optional.',shortcut) end
 elseif event=='PLAYER_REGEN_DISABLED' then
  if P.InboxBadge then pcall(P.InboxBadge,P) end
  P.resumeAfterFight=P.open and not P.searchField and not P.inviteReady and not P.bagLinks and P:GetText():find('%S') and true or nil
  if P.resumeAfterFight then
   -- Keep the model (including selection and original recipient) in place.
   -- Never restore a pending Send or an action held across combat.
   P.interruptedChat=P.model
  end
  if P.open then P:Close() end
  if P.optionsFrame and P.optionsFrame:IsShown() then P.optionsFrame:Hide() end
  if P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then P.voiceOptionsFrame:Hide() end
 elseif event=='DISPLAY_SIZE_CHANGED' or event=='UI_SCALE_CHANGED' then P:RefitPanels()
 elseif event=='PLAYER_REGEN_ENABLED' then
  if P.InboxBadge then pcall(P.InboxBadge,P) end
  if P.resumeAfterFight then
   P.resumeAfterFight=nil
   if not P.open and not P.auctionOpen and not P:TradeActive() and not P.tvActionFailed and P:GetText():find('%S') then
    local keys=P:AuctionOpenKeys()
    local home=P.model.draftHome
    local label=home and home.key==P.draftRoute and home.label
    local hint=keys and ('|cffffdc78'..keys..'|r   Resume') or 'Reopen PadChat to resume'
    P:VoiceChannelNotice((label and ('Draft kept for '..label) or 'Draft kept. Check the destination.')..'\n'..hint)
   end
  end
  P:RefitPanels()
  if P.cleanupPending and not P.open then
   if pcall(ClearOverrideBindings,P.keyboardOwner) then P.cleanupPending=nil end
   P.sendButton:Hide()
  end
  if P.releaseBrowsePending then
   P.releaseBrowsePending=nil
   if not P.browseKeys then pcall(P.browseInput.EnableGamePadButton,P.browseInput,false) end
  end
  if P.releaseSettingsPending then
   P.releaseSettingsPending=nil
   if not P.settingsPress then pcall(P.optionsFrame.EnableGamePadButton,P.optionsFrame,false) end
  end
  if P.releaseOptionsPending and not (P.optionsFrame and P.optionsFrame:IsShown())
   and pcall(ClearOverrideBindings,P.optionOwner) then P.releaseOptionsPending=nil end
  -- OnHide releases the prompt. A previous use doesn't need another
  -- override change after every combat, especially during UI handoff.
  if P.reloadPrompt and P.reloadPrompt:IsShown() then P.reloadPrompt:Hide() end
  if P.reloadCleanupPending then
   P.reloadCleanupPending=nil
   ClearOverrideBindings(P.reloadPrompt)
  end
  if P.pausePending then pauseBindings() else bindOpen() end
 elseif event=='GAME_PAD_ACTIVE_CHANGED' then
  -- Some clients report a different device family on activation. Recheck
  -- after native navigation has settled, only if the hardware changed.
  if not P.padInactive and not P.modeCheckPending and not P.tvActionFailed then
   P.modeCheckPending=true
   C_Timer.After(.15,function()
    P.modeCheckPending=nil
    if P.padInactive or P.tvActionFailed or InCombatLockdown() then return end
    local mode=P:ControllerBindingMode()
    if mode and mode~=P.boundControllerMode and not P:DeferTradeBindings() then
     P.r3CheckOnReturn=nil
     bindOpen()
    elseif P.r3CheckOnReturn then P:RecheckR3Bindings() end
   end)
  end
 elseif event=='PLAYER_ENTERING_WORLD' or event=='GAME_PAD_CONNECTED' or event=='GAME_PAD_DISCONNECTED' then
  C_Timer.After(.15,function()
   if P.tvActionFailed or P:DeferTradeBindings() then return end
   bindOpen()
   if P.db then P:InitMinimapButton();P:ControllerOnboarding() end
  end)
 elseif (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and addon==name then
  -- Keep only a bounded API identifier. Never store chat, item or field text.
  local action
  if not (issecretvalue and issecretvalue(blockedFunction)) and type(blockedFunction)=='string' then
   action=blockedFunction:match('^([%a_][%w_%.:]*%(%))') or blockedFunction:match('^([%a_][%w_%.:]*)$')
  end
  local label=action and action:sub(1,96) or 'Unknown'
  local source,own=blockSource()
  local stage=P.db and not P.db.detailDisabled and whisperStage() or nil
  local marketStage=auctionStage()
  local scoped=not P.tvActionFailed and idleAuctionHandoff(label,source,own)
  if P.db then
   if P.db.detailDisabled then P.db.blockSteps=nil end
   trace('blocked',P.tvActionFailed or (scoped and P.auctionPaused));P:TraceCore('blocked')
   -- One record per UI session survives a burst that fills blockedHistory.
   -- Save only fixed labels, booleans and the existing filtered locations.
   if not P.firstBlockRecorded and not P.db.detailDisabled then
    P.firstBlockRecorded=true
    local sampled,snapshot=pcall(panelSnapshot)
    appendTrace('firstBlocks',{at=GetServerTime and GetServerTime() or 0,build=diagnosticBuild,
     panel=sampled and snapshot or 'unavailable',action=label,source=source,whisperStage=stage,auction=not not P.auctionOpen,keyboard=not not P.open,
      bagFocusAge=ageInSession(P.bagFocusAt),bagGuardAge=ageInSession(P.bagGuardAt),
      buyStep=P.buyStep,buyStepAge=ageInSession(P.buyStepAt),
      marketStage=marketStage,
     private=not not P.browseKeys,overrides=not not P.keyboardBindingsActive,sending=not not P.directChatSending,
     route=P.auctionRoute,filled=not not P.auctionFilled,previous=P.previousAuctionRoute,
     previousFilled=not not P.previousAuctionFilled,switched=not not P.auctionInputChanged},12)
   end
   if label=='SetPreferredGamepadInteractTarget()' or label=='SetPreferredGamepadInteractTarget' then
    P.db.controllerBlockSeen=true
    if P.navUsed and P.nativeIsolation then
     P.db.navPausedAfterBlock=true
    end
    local ok,flags=pcall(controllerTrace)
    P.db.handoffFlags=ok and flags or 'unavailable'
    P.db.handoffIsolated=P.nativeIsolation==true
   end
   appendTrace('blockedHistory',{at=GetServerTime and GetServerTime() or 0,action=label,source=source,whisperStage=stage,marketStage=marketStage,
    sending=not not P.directChatSending,
    context=P.auctionOpen and 'auction open' or P.auctionClosedAt and GetTime()-P.auctionClosedAt<=3 and 'auction exit' or 'other',
    paused=P.tvActionFailed==true,scope=scoped and 'auction' or nil,build=diagnosticBuild},24)
  end
  -- Later errors go to history without displacing the first cause of a pause.
  if P.tvActionFailed then return end
  if scoped and P.auctionPaused then P.auctionCleanAt=nil;return end
  P.lastBlockedFunction=label
  if P.db then
   P.db.lastBlockedWhisperStage=stage
   P.db.lastBlockedMarketStage=marketStage
   P.db.lastBlockedAction=P.lastBlockedFunction
   P.db.lastBlockedBuild=diagnosticBuild
   P.db.lastBlockedSource=source
   P.db.lastBlockedAt=GetServerTime and GetServerTime() or nil
   P.db.lastBlockedContext=P.auctionOpen and 'auction open'
    or P.auctionClosedAt and GetTime()-P.auctionClosedAt<=3 and 'auction exit' or 'other'
  end
  if P.db then
   -- Three booleans only. No item, character or input content.
   P.db.lastBlockedAuctionMode=nil
   if P.db.lastBlockedContext~='other' then
    P.db.lastBlockedAuctionMode=(P.auctionManual and 'manual' or 'standard')
     ..(P.auctionEditorUsed and ' editor' or ' no-editor')
     ..(P.auctionInputChanged and ' switched' or ' no-switch-event')
   end
  end
  blockedFunction=P.lastBlockedFunction
  -- A refused reload does not compromise chat or the controller bindings.
  local api=blockedFunction:gsub('%(%)$','')
  if api=='Reload' or api=='ReloadUI' or api=='C_UI.Reload' then
   if P.reloadPrompt and P.reloadPrompt.request=='restart' then P.db.voiceRecoveryWire=nil end
   P:Print('WoW declined the reload. PadChat is still running. Use /reload when safe.')
   return
  end
  if P.r3Writing and type(blockedFunction)=='string' and blockedFunction:find('SetBinding',1,true) then
   P.r3ContextBlocked=true;P:Print('WoW declined the L2 + R3 binding. Voice remains available.');return
  end
  if scoped then
   -- WoW rejected its own focus change. Do not retry it, dismiss its
   -- warning, clear the companion slots, or rebuild bindings in dispatch.
   local first=not P.auctionPaused
   P.auctionPaused=true;P.navFault=true
   if P.marketHint then P.marketHint:Hide() end
   P.openPrimaryDown=nil;P.openDevice=nil;P.openSearchBox=nil
   resetSearchPress()
   if first then
    P:Print('WoW blocked controller focus. Close the Auction House. If controls do not recover, reload outside combat. Chat remains available.')
   end
   return
  end
  P.tvActionFailed=true;P.directVoicePending=nil;P.bnKeyboardSend=nil
  if P.EndNumberAdjust then P:EndNumberAdjust() end
  P:Print('WoW blocked %s. PadChat paused. Reload the interface when safe.',blockedFunction or 'a game action')
  C_Timer.After(0,pauseBindings)
 elseif event=='PLAYER_LOGOUT' and not P.searchField then P.db.draft=P:GetText() end
end
owner:SetScript('OnEvent',handlePadEvent)
