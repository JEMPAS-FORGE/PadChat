local name,P=...
BINDING_HEADER_PADCHAT='PadChat'
BINDING_NAME_PADCHAT_REPLY='Voice reply to latest whisper'
BINDING_NAME_PADCHAT_CHANNEL='Cycle chat channel'
function PadChat_CycleChannel()
 if P.db and not P.conflictingAddon then P:CycleVoiceChannel() end
end
BINDING_NAME_PADCHAT_TOGGLE='Open / close controller keyboard'
local owner=P.NewFrame('Frame')
local toggle=P.NewFrame('Button','PadChatToggle');toggle:RegisterForClicks('AnyUp')
toggle:SetScript('OnClick',function()
 if P.searchField and GetTime()<(P.searchToggleUntil or 0) then return end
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
 if button~='PADBACK' or modifier~='PADLTRIGGER' or not C_GamePad or not C_GamePad.GetActiveDeviceID or not C_GamePad.GetDeviceMappedState then return end
 local id=C_GamePad.GetActiveDeviceID()
 if not id or id~=P.openDevice then return end
 local ok,state=pcall(C_GamePad.GetDeviceMappedState,id)
 if not ok or not P:MappedButtonDown(state,modifier) then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and not P:FindKeyboardField(focus) then return end
 P.openPrimaryDown=true;P.openingRelease=modifier
 PadChat_Toggle()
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
 if InCombatLockdown() then return end
 ClearOverrideBindings(owner)
 if not P.db or P.tvActionFailed then return end
 if P.db.bindings.keyboard~='NONE' then SetOverrideBindingClick(owner,true,P.db.bindings.keyboard,toggle:GetName(),'LeftButton') end
 local key=P.db.bindings.channelKey
 if key and key~='NONE' then SetOverrideBinding(owner,true,key,'PADCHAT_CHANNEL') end
 P:BridgeSlot(owner,12,toggle:GetName())
 -- Raw hardware IDs distinguish touchpad from Xbox Back, even when glyphs
 -- are overridden. In separate channel mode, the native tap stays available.
 local mode=P:ControllerBindingMode()
 local button,modifier=P:ControllerOpenBinding()
 local openKey=self:ControllerBindingKey(button,modifier)
 if openKey then
  local target=P.db.bindings.button=='PADBACK' and modifier=='PADLTRIGGER' and chord or modifier and noop or toggle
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
local function pauseBindings()
 if InCombatLockdown() then P.pausePending=true;return end
 P.pausePending=nil
 if P.AbortDirectVoice then P:AbortDirectVoice() else P:PTTReleaseFocus() end
 if P.keyboardOwner then P:Close() end
 if P.pttOwner then
  -- Only the non-sending probe and focus release remain for recovery.
  ClearOverrideBindings(P.pttOwner)
  P:BridgeSlot(P.pttOwner,2,'PadChatVoiceProbe')
  P:BridgeSlot(P.pttOwner,11,'PadChatPTTFinish')
 end
 bindOpen()
end
P.openBindingOwner=owner
owner:SetScript('OnUpdate',function(_,dt)
 if P.db and not P.conflictingAddon then
  if P.StudioModal and (P.open or P.slotPress) and P:StudioModal() then
   P.slotPress=nil;if P.open then P:Close() end
  end
  if P.slotPress and (not next(P.slotPress) or not P:StudioReady()) then P.slotPress=nil end
  if P.PollNumberAdjust then P:PollNumberAdjust() end
  if not P.tvActionFailed then P:PollOpeningChord(dt) end
 end
 -- Release the hidden edit box if its companion disappears mid-handoff.
 if P.directVoiceDeadline and GetTime()>P.directVoiceDeadline then P:AbortDirectVoice() end
 if P.voiceProbeDeadline and GetTime()>P.voiceProbeDeadline then P.voiceProbeDeadline=nil;P:PTTReleaseFocus() end
  if P.voiceCheckDeadline and GetTime()>P.voiceCheckDeadline then P.voiceCheckDeadline=nil;if P.voiceInfo then P.voiceInfo:SetText('No companion acknowledgement. Mic audio has not been tested. Start PadChat Voice; close its Windows microphone/binding windows and return to WoW. '..P:VoiceTestInstructions()) end end end)
local function sent(text,kind,language,target)
 if not P.db then return end
 P.justSent=true
 -- Suggestions are shared across channels. Keep private replies out of them.
 if kind~='WHISPER' and kind~='BN_WHISPER' and kind~='REPLY' then P:Learn(text) end
 P:RememberVoiceChannel(kind,target)
end
SLASH_PADCHAT1='/padchat';SLASH_PADCHAT2='/pc'
SlashCmdList.PADCHAT=function(text)
 if P.conflictingAddon then P:Print('Disable older ControllerKeyboard add-ons and restart WoW.');return end
 C_Timer.After(0,function()
  if text=='voice' then P:ShowVoiceOptions()
  elseif text=='options' or text=='settings' then P:ShowOptions()
  elseif text=='search' then P:OpenSearch()
  elseif text=='bindings' then
   P:Print('Controller: %s. Back: %s. Share/Social: %s.',P:ControllerBindingMode() or 'unknown',GetBindingAction('PADBACK',true) or '',GetBindingAction('PADSOCIAL',true) or '')
   local ctx=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
   if ctx then
    local key=P:ControllerBindingKey('PADRSTICK','PADLTRIGGER')
    P:Print('R3: %s. L2 + R3 (%s): %s. With overrides: %s. Last PadChat R3 edge: %s.',GetBindingAction('PADRSTICK',false,ctx) or '',key or 'unmapped',key and GetBindingAction(key,false,ctx) or 'unavailable',key and GetBindingAction(key,true,ctx) or 'unavailable',P.lastVoiceR3Edge or 'none')
   end
   if P.lastBlockedFunction then P:Print('Last blocked function: %s.',P.lastBlockedFunction)
   elseif P.db and P.db.lastBlockedAction then P:Print('Previous session blocked function: %s.',P.db.lastBlockedAction) end
  elseif text=='clear' then P:SetText('')
  elseif text=='reply' then P:SelectLastVoiceWhisper()
  elseif text=='channel' then P:CycleVoiceChannel()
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
for _,event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','PLAYER_LOGOUT','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD','GAME_PAD_ACTIVE_CHANGED','GAME_PAD_CONNECTED','GAME_PAD_DISCONNECTED','GROUP_ROSTER_UPDATE','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','ADDON_ACTION_BLOCKED','ADDON_ACTION_FORBIDDEN'}) do owner:RegisterEvent(event) end
owner:RegisterEvent('PLAYER_LEAVING_WORLD')
owner:RegisterEvent('MAIL_CLOSED');owner:RegisterEvent('MAIL_SEND_SUCCESS')
owner:SetScript('OnEvent',function(_,event,addon,blockedFunction)
 if P.conflictingAddon then return end
 if event=='MAIL_CLOSED' or event=='MAIL_SEND_SUCCESS' then
  P.mailSession=(P.mailSession or 0)+1
  if P.searchField and P.searchField.kind=='recipient' then P:Close() end
  return
 end
 if event=='AUCTION_HOUSE_SHOW' or event=='AUCTION_HOUSE_CLOSED' then
  if P.NumberHouseChanged then P:NumberHouseChanged(event=='AUCTION_HOUSE_SHOW') end
  return
 end
 if event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD' then P.numberInputSuspended=true
 elseif event=='GAME_PAD_CONNECTED' or event=='GAME_PAD_ACTIVE_CHANGED' or event=='PLAYER_ENTERING_WORLD' then P.numberInputSuspended=nil end
 if event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD' or event=='PLAYER_REGEN_DISABLED' then P.slotPress=nil end
 if P.EndNumberAdjust and (event=='GAME_PAD_DISCONNECTED' or event=='PLAYER_LEAVING_WORLD'
  or event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_REGEN_ENABLED' or event=='GAME_PAD_ACTIVE_CHANGED') then
  P:EndNumberAdjust()
 end
 if event=='ADDON_LOADED' and addon==name then P:InitDB()
 elseif event=='PLAYER_LOGIN' then
  local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if loaded and (loaded('ControllerKeyboard') or loaded('ControllerKeyboardTouchpad')) then
   P.conflictingAddon=true;P:Print('Disable ControllerKeyboard and ControllerKeyboardTouchpad, then restart WoW to use PadChat.');return
  end
  P:BuildUI();P:InitPTT();bindOpen();P:InitMinimapButton();P:ControllerOnboarding()
  if SendChatMessage then hooksecurefunc('SendChatMessage',sent) end
  if C_ChatInfo and C_ChatInfo.SendChatMessage then hooksecurefunc(C_ChatInfo,'SendChatMessage',sent) end
  if P.db.voiceBlockedKeys and P.db.voiceBlockedKeys~='' then
   P:Print('Reserved shortcuts already in use. See Help > Voice diagnostics. Save and reload before using voice.')
  end
  local key,pad=P:BindingDescription()
  P:Print('Ready. %s / %s: keyboard. /padchat options: settings. Voice shortcuts require the companion.',key,pad)
 elseif event=='PLAYER_REGEN_DISABLED' then
  if P.open then P:Close() end
  if P.optionsFrame and P.optionsFrame:IsShown() then P.optionsFrame:Hide() end
  if P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then P.voiceOptionsFrame:Hide() end
 elseif event=='DISPLAY_SIZE_CHANGED' or event=='UI_SCALE_CHANGED' then P:RefitPanels()
 elseif event=='PLAYER_REGEN_ENABLED' then
  P:RefitPanels()
  if P.cleanupPending then P.cleanupPending=nil;ClearOverrideBindings(P.keyboardOwner);P.sendButton:Hide() end
  if P.optionOwner then ClearOverrideBindings(P.optionOwner) end
  if P.pausePending then pauseBindings() else bindOpen() end
 elseif event=='PLAYER_ENTERING_WORLD' or event=='GAME_PAD_ACTIVE_CHANGED' or event=='GAME_PAD_CONNECTED' or event=='GAME_PAD_DISCONNECTED' or event=='GROUP_ROSTER_UPDATE' then C_Timer.After(.15,function() bindOpen();if P.db then P:InitMinimapButton();P:ControllerOnboarding() end end)
 elseif (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and addon==name then
  -- Keep only a bounded API identifier. Never store chat, item or field text.
  if P.tvActionFailed then return end
  local action
  if not (issecretvalue and issecretvalue(blockedFunction)) and type(blockedFunction)=='string' then
   action=blockedFunction:match('^([%a_][%w_%.:]*%(%))') or blockedFunction:match('^([%a_][%w_%.:]*)$')
  end
  P.lastBlockedFunction=action and action:sub(1,96) or 'Unknown'
  if P.db then P.db.lastBlockedAction=P.lastBlockedFunction end
  blockedFunction=P.lastBlockedFunction
  if P.r3Writing and type(blockedFunction)=='string' and blockedFunction:find('SetBinding',1,true) then
   P.r3ContextBlocked=true;P:Print('WoW declined the L2 + R3 binding. Voice remains available.');return
  end
  P.tvActionFailed=true;P.directVoicePending=nil;P.bnKeyboardSend=nil
  if P.EndNumberAdjust then P:EndNumberAdjust() end
  P:Print('WoW blocked %s. PadChat paused. Reload the interface when safe.',blockedFunction or 'a game action')
  C_Timer.After(0,pauseBindings)
 elseif event=='PLAYER_LOGOUT' and not P.searchField then P.db.draft=P:GetText() end
end)
