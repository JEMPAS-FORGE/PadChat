local _,P=...
local keys={'F9','F6','F7','F12','CTRL-F9','SHIFT-F9','ALT-F9'}
local channelButtons={'NONE','PADBACK','PADSOCIAL','PADFORWARD','PADLSTICK','PADRSTICK','PAD1','PAD2','PAD3','PAD4','PADDUP','PADDDOWN','PADDLEFT','PADDRIGHT','PADLSHOULDER','PADRSHOULDER','PADLTRIGGER','PADRTRIGGER'}
local buttons={'AUTO'}
for _,key in ipairs(channelButtons) do buttons[#buttons+1]=key end
P.openButtonChoices=buttons
P.channelButtonChoices=channelButtons
local modifiers={'NONE','PADLTRIGGER','PADRTRIGGER','PADLSHOULDER','PADRSHOULDER'}
local names={AUTO='Automatic',NONE='None',PADBACK='Touchpad / Back',PADSOCIAL='Share / Create',
 PADFORWARD='Options / Start',PADLSTICK='L3 / left stick',PADRSTICK='R3 / right stick',
 PADLTRIGGER='L2 / LT',PADRTRIGGER='R2 / RT',PADLSHOULDER='L1 / LB',PADRSHOULDER='R1 / RB'}
for key,name in pairs({PAD1='Cross / A',PAD2='Circle / B',PAD3='Square / X',PAD4='Triangle / Y',PADDUP='D-pad Up',PADDDOWN='D-pad Down',PADDLEFT='D-pad Left',PADDRIGHT='D-pad Right'}) do names[key]=name end

-- Keep a single spelling for each chord so collision checks also work after login.
function P:ValidActionKey(key)
 if key=='NONE' then return true end
 if type(key)~='string' or #key>40 then return false end
 local base=key
 for _,prefix in ipairs({'CTRL-','SHIFT-','ALT-'}) do
  if base:sub(1,#prefix)==prefix then base=base:sub(#prefix+1) end
 end
 local fn=tonumber(base:match('^F(%d+)$'))
 if key:find('CTRL-SHIFT-',1,true) and fn and fn<=12 then return false end
 if key:find('ALT-',1,true) and (base=='F4' or base=='TAB' or base=='SPACE') then return false end
 if base:match('^[A-Z0-9]$') or (#base==1 and base:match('%p')) then return true end
 if fn then return fn>=1 and fn<=24 end
 if base:match('^BUTTON[3-5]$') or base:match('^NUMPAD%d$') then return true end
 return ({HOME=true,END=true,INSERT=true,DELETE=true,PAGEUP=true,PAGEDOWN=true,LEFT=true,RIGHT=true,UP=true,DOWN=true,TAB=true,SPACE=true,ENTER=true,NUMPADPLUS=true,NUMPADMINUS=true,NUMPADMULTIPLY=true,NUMPADDIVIDE=true,NUMPADDECIMAL=true,MOUSEWHEELUP=true,MOUSEWHEELDOWN=true})[base]==true
end
local function contains(list,value) for _,v in ipairs(list) do if v==value then return true end end end
local function nextChoice(list,value) for i,v in ipairs(list) do if v==value then return list[i%#list+1] end end;return list[1] end
function P:InitOptions()
 local s=type(self.db.bindings)=='table' and self.db.bindings or {};self.db.bindings=s
 if not self:ValidActionKey(s.channelKey) then s.channelKey='NONE' end
 if not self:ValidActionKey(s.keyboard) then s.keyboard='F9' end
 if not contains(buttons,s.button) then s.button='AUTO' end
 if not contains(modifiers,s.modifier) then s.modifier='NONE' end
 if s.button=='AUTO' or s.button=='NONE' or s.modifier==s.button then s.modifier='NONE' end
 if not contains(channelButtons,s.channelButton) then s.channelButton='NONE' end
 if not contains(modifiers,s.channelModifier) or s.channelButton=='NONE' or s.channelModifier==s.channelButton then s.channelModifier='NONE' end
 s.separateChannel=s.separateChannel==true
 if self.InitVoiceOptions then self:InitVoiceOptions() end
end
function P:ControllerOpenBinding(candidate)
 local s=candidate or self.db.bindings
 if s.button=='AUTO' then
  if self:ControllerBindingMode()~='sony' then return end
  -- Forever assigns the plain touchpad to native panels as they appear,
  -- even when the global binding table is empty at login.
  if Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore then
   if self:ControllerBindingKey('PADBACK','PADLTRIGGER') then return 'PADBACK','PADLTRIGGER' end
   return
  end
  if GetBindingAction then
   local ok,action=pcall(GetBindingAction,'PADBACK',false)
   if not ok then return end
   if action and action~='' then
    if self:ControllerBindingKey('PADBACK','PADLTRIGGER') then return 'PADBACK','PADLTRIGGER' end
    return
   end
  end
  return 'PADBACK'
 end
 if s.button~='NONE' then return s.button,s.modifier~='NONE' and s.modifier or nil end
end
function P:ControllerBindingKey(button,modifier)
 if not button then return end
 if not modifier or modifier=='NONE' then return button end
 local parts={}
 -- Forever's native trigger actions are separate from legacy emulation CVars.
 -- Resolve the actual bound trigger only while its native context is active;
 -- do not assume that every L2 is Shift or alter the player's global bindings.
 local context=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
 local active=false
 if context and C_KeyBindings and C_KeyBindings.IsBindingContextActive then
  local ok,value=pcall(C_KeyBindings.IsBindingContextActive,context);active=ok and value==true
 end
 if active and GetBindingKey then
  local found={}
  for _,entry in ipairs({{GAMEPAD_MOD_LEFT,'GAMEPADLEFTMOD'},{GAMEPAD_MOD_RIGHT,'GAMEPADRIGHTMOD'}}) do
   local name=entry[1]
   if name=='ALT' or name=='CTRL' or name=='SHIFT' then
    local values={pcall(GetBindingKey,entry[2],nil,context)}
    if not values[1] or not values[2] then values={pcall(GetBindingKey,entry[2],1)} end
    if values[1] then
     for i=2,#values do
      if type(values[i])=='string' and values[i]:upper()==modifier then found[name]=true end
     end
    end
   end
  end
  for _,name in ipairs({'ALT','CTRL','SHIFT'}) do if found[name] then parts[#parts+1]=name end end
 end
 -- Retain legacy/custom gamepad emulation when no active native action owns it.
 if #parts==0 then
  local read=C_CVar and C_CVar.GetCVar or GetCVar
  for _,entry in ipairs({{'ALT','GamePadEmulateAlt'},{'CTRL','GamePadEmulateCtrl'},{'SHIFT','GamePadEmulateShift'}}) do
   local ok,value=false,nil
   if read then ok,value=pcall(read,entry[2]) end
   if ok and type(value)=='string' and value:upper()==modifier then parts[#parts+1]=entry[1] end
  end
 end
 if #parts==0 then return nil,'WoW is not exposing '..(names[modifier] or modifier)..' as a binding modifier. Your current controls are kept; choose another held modifier in Custom controls.' end
 return table.concat(parts,'-')..'-'..button
end
function P:ChannelBinding(settings)
 if settings.channelButton and settings.channelButton~='NONE' then
  return self:ControllerBindingKey(settings.channelButton,settings.channelModifier)
 end
end
local function openingButtons(self,mode)
 local button,modifier=self:ControllerOpenBinding()
 local function label(code)
  local text=names[code]
  if not text then return end
  local sony,xbox=text:match('^(.-) / (.+)$')
  if sony and mode then return mode=='sony' and sony or xbox end
  return text
 end
 local pad=button and label(button)
 if pad and modifier then pad=label(modifier) and label(modifier)..' + '..pad end
 return pad,modifier
end
function P:BindingDescription(mode)
 return self.db.bindings.keyboard,openingButtons(self,mode) or 'None'
end
-- Use plain labels in chat, settings and tooltips. Only the auction prompts
-- put a colour change between bindings. A literal minus is also a valid key.
function P:OpeningLabels()
 local pad,modifier=openingButtons(self,self:ControllerBindingMode())
 local key=self.db.bindings.keyboard
 if key=='NONE' or not self:ValidActionKey(key) then key=nil end
 if key then key=key:gsub('(%u+)%-','%1 + '):gsub('|','||') end
 return key,pad,modifier
end
function P:AuctionOpenKeys()
 local key,pad=self:OpeningLabels()
 if pad and key then return pad..'|r  or  |cffffdc78'..key end
 return pad or key
end
local ours={PADCHAT_TOGGLE=true,PADCHAT_CHANNEL=true,PADCHAT_VOICE_R3=true,
 PadChatOpenTouch=true,PadChatToggle=true,PadChatVoiceKey=true,PadChatShare=true}
function P:BindingConflicts(key)
 local results,seen={},{}
 if not key or key=='NONE' or not GetBindingAction then return results end
 local function inspect(ctx)
  for _,over in ipairs({false,true}) do
   local ok,action
   if ctx then ok,action=pcall(GetBindingAction,key,over,ctx)
   else ok,action=pcall(GetBindingAction,key,over) end
   if ok and type(action)=='string' and action~='' and not seen[action] then
    seen[action]=true
    local name=action:match('^CLICK ([^:]+):') or action
    if not ours[name] and not name:match('^PadChatSettingsActionPAD[A-Z0-9]+$') then
     results[#results+1]=action
    end
   end
  end
 end
 inspect()
 local ctx=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
 if ctx and key:find('PAD',1,true) then inspect(ctx) end
 return results
end
function P:BindingWarning()
 local s=self.db.bindings;local button,modifier=self:ControllerOpenBinding();local warnings={}
 if button=='PADSOCIAL' or button=='PADBACK' and self:ControllerBindingMode()=='xbox' then
  warnings[#warnings+1]='Share / Back is also used by the optional voice companion. Do not use both shortcuts together.'
 end
 if modifier and not self:ControllerBindingKey(button,modifier) then warnings[#warnings+1]='WoW exposes no binding for that modifier. The physical shortcut may also trigger a native action.' end
 if modifier then warnings[#warnings+1]='Hold '..names[modifier]..' first, then press '..names[button]..'. The button alone keeps its WoW action.' end
 for _,primary in ipairs({button or false,s.channelButton or false}) do
  if primary and primary~='NONE' and contains(modifiers,primary) then
   warnings[#warnings+1]=(names[primary] or primary)..' also controls WoW action bars or windows. Check your normal controls after saving.'
  end
 end
 if GetBindingAction then
  for _,key in pairs({s.keyboard,(self:ControllerBindingKey(button,modifier)),(self:ChannelBinding(s)),s.channelKey}) do
   for _,action in ipairs(self:BindingConflicts(key)) do
    warnings[#warnings+1]=key..' is already assigned to '..action..'.'
   end
  end
 end
 if s.button=='AUTO' and not button then warnings[#warnings+1]='No automatic opening button for this controller. Choose L3 or R3 and an optional held trigger, then Save. Share / Back remains available for voice.' end
 return #warnings>0 and table.concat(warnings,'\n') or 'No existing binding conflicts detected.'
end
function P:SaveOpeningBindings(key,button,modifier)
 if InCombatLockdown() then return false,'Change bindings outside combat.' end
 if not self:ValidActionKey(key) or not contains(buttons,button) or not contains(modifiers,modifier) then return false,'Unsupported binding.' end
 if button=='AUTO' or button=='NONE' then modifier='NONE' end
 local candidate={keyboard=key,button=button,modifier=modifier,separateChannel=self.db.bindings.separateChannel,channelButton=self.db.bindings.channelButton,channelModifier=self.db.bindings.channelModifier,channelKey=self.db.bindings.channelKey}
 if self.VoiceShortcutProblem then
  local problem=self:VoiceShortcutProblem(self.db.voiceOptions,candidate)
  if problem then return false,problem end
 end
 self:Close()
 self.db.bindings=candidate
 self.openDevice=nil;self.openPrimaryDown=true
 if self.ApplyOpenBindings then self:ApplyOpenBindings() end
 if self.UpdateOptions then self:UpdateOptions() end
 return true
end
-- A controller can go away between the input event and the next frame.
-- Keep failed reads distinct from a real neutral sample.
function P:ActivePadID()
 if not C_GamePad or not C_GamePad.GetActiveDeviceID then return end
 local ok,id=pcall(C_GamePad.GetActiveDeviceID)
 if ok and id then return id end
end
function P:ReadPadState(id)
 if not id or not C_GamePad or not C_GamePad.GetDeviceMappedState then return end
 local ok,state=pcall(C_GamePad.GetDeviceMappedState,id)
 if ok and type(state)=='table' then return state end
end
local function buttonSlot(binding)
 if not C_GamePad or not C_GamePad.ButtonBindingToIndex then return end
 local ok,index=pcall(C_GamePad.ButtonBindingToIndex,binding)
 if ok and type(index)=='number' and index>=0 and index%1==0 then return index+1 end
end
function P:MappedButtonDown(state,binding)
 if type(state)~='table' or type(state.buttons)~='table' then return false end
 local slot=buttonSlot(binding)
 return slot~=nil and state.buttons[slot]==true
end
-- A click is sufficient for a single action. For auto-repeat confirm the
-- same button on the same device, but keep event-only clients working.
function P:CaptureRepeat(key)
 if not C_GamePad or not C_GamePad.GetActiveDeviceID or not C_GamePad.GetDeviceMappedState
  or not C_GamePad.ButtonBindingToIndex then return end
 return {key=key,device=self:ActivePadID(),slot=buttonSlot(key)}
end
function P:RepeatHeld(press)
 if not press then return true end
 if not press.device or not press.slot or self:ActivePadID()~=press.device or buttonSlot(press.key)~=press.slot then return false end
 local state=self:ReadPadState(press.device)
 return state and type(state.buttons)=='table' and state.buttons[press.slot]==true
end
-- Resolve Automatic and explicit Touchpad bindings the same way.
function P:TapForWheel(candidate)
 local button,modifier=self:ControllerOpenBinding(candidate)
 return button=='PADBACK' and modifier=='PADLTRIGGER'
end
local function worldReady(p)
 return not p.open and not p.auctionOpen and not p.bankOpen and not p.addonNav
  and not p.controllerHandoff and not p.padInactive and not p.inviteReady
  and not p.tellHandoff and not p.menuTell and not p.directVoicePending
  and not (p.recentTell and not p.recentTell.offered and p:RecentTell(6))
  and not p:HasNumberOverride() and p:StudioReady()
  and not p:HighlightedField() and not p:ManualAuctionInput()
end
local function wheelReady(p)
 return p.open and p.keyboardBindingsActive and not p.openedTell and not p.topKey
  and not p.auctionOpen and not p.bankOpen and not p.inviteReady and not p.controllerHandoff
  and not p.menuHold and not p.punctHold and not p.padInactive and p.hintPad
  and not p.model.numeric and not p:NativeMenuOpen() and p:StudioReady()
end
function P:ToggleOpeningChord(id,button,modifier)
 local touch=button=='PADBACK' and modifier=='PADLTRIGGER'
 local start=modifier and not self.open and not GetCurrentKeyBoardFocus()
 self.wheelHold=nil
 self:NoteInput(true)
 -- Wait for release or the hold threshold before building either surface.
 -- A native editor, Auction House or bank shortcut keeps its existing action.
 if touch and start and worldReady(self) then
  self.wheelHold={tapWheel=true,at=GetTime(),id=id,button=button,modifier=modifier,
   model=self.model,text=self:GetText(),route=self.displayRoute}
  return
 end
 self.openingRelease=modifier
 PadChat_Toggle()
 if start and not touch and wheelReady(self) then
  self.wheelHold={at=GetTime(),id=id,button=button,modifier=modifier,model=self.model,text=self:GetText(),route=self.displayRoute}
 end
end
function P:PollOpeningChord(dt)
 if self:TradeActive() or self:TransferVisible() or self.ControllerInputStable and not self:ControllerInputStable() then
  self.wheelHold=nil;self.openDevice=nil;self.openPrimaryDown=true;self.openSearchBox=nil
  return
 end
 self.openPoll=(self.openPoll or 0)+dt;if self.openPoll<.03 then return end;self.openPoll=0
 local button,modifier=self:ControllerOpenBinding()
 local hold=self.wheelHold;self.wheelHold=nil
 local focus=GetCurrentKeyBoardFocus()
 -- Mouse focus alone must not install scripts on auction fields. Only
 -- resolve the target on an actual shortcut edge while browsing.
 if (issecretvalue and issecretvalue(focus)) or (focus and focus.IsForbidden and focus:IsForbidden()) then
  self.openDevice=nil;self.openSearchBox=nil;return
 end
 local bar=focus and self.auctionOpen and AuctionHouseFrame and AuctionHouseFrame.SearchBar
 local manual=focus and not focus.chatFrame and (bar and bar.SearchBox==focus or self:ManualAuctionInput())
 local whisper=focus and self:IsWhisperEditor(focus)
 if focus and not self.open then
  if whisper then self:ObserveTell(focus) else self.recentTell=nil end
 end
 local search=(manual or whisper) and focus or focus and self:FindKeyboardField(focus)
 if focus and focus==BagItemSearchBox and self.db and not self.db.detailDisabled then self.bagFocusAt=GetTime() end
 if not manual and self.WatchVoiceSearchBox
  and (search and not whisper or self.CanDictateToField and self:CanDictateToField(focus)) then self:WatchVoiceSearchBox(focus) end
 -- A mouse click can focus Tell while the pad is idle. Sample an UP
 -- baseline for that editor, without treating an inactive pad as input.
 local watchTell=whisper and not self.open and not self.numberInputSuspended
 -- A plain controller shortcut fires on release. WoW may have closed
 -- Tell on the down edge. Keep only that exact press for a short time.
 local press=self.tellOpeningPress
 local releasing=press and not focus and not modifier and press.key==button and press.id==self.openDevice
  and GetTime()-press.at<=1.5 and self:RecentTell(6)==press.name
 if not releasing and (not watchTell or press and press.box~=focus) then self.tellOpeningPress=nil end
 if (self.padInactive and not watchTell) or not button or not modifier and not search and not releasing then
  self.openPrimaryDown=nil;self.openDevice=nil;self.openSearchBox=nil;self.openPoll=0;return
 end
 local id=self:ActivePadID()
 local state=self:ReadPadState(id)
 if not state or type(state.buttons)~='table' then self.openPrimaryDown=true;self.openDevice=nil;return end
 local down=self:MappedButtonDown(state,button)
 -- Reconnects/device changes cannot turn an already held button into a click.
 if self.padInactive then
  self.openDevice=id;self.openSearchBox=search;self.openPrimaryDown=down;return
 end
 if not modifier and watchTell and down and self.openPrimaryDown==false and self.openDevice==id then
  local name=self:RecentTell(6)
  self.tellOpeningPress=name and {name=name,key=button,at=GetTime(),id=id,box=focus} or nil
 end
 local tellEdge=releasing or modifier and down and self.openPrimaryDown==false and
  (watchTell or not focus and self.openSearchBox and self:RecentTell(6))
 if self.openDevice~=id or self.openSearchBox~=search and not tellEdge then
  self.openDevice=id;self.openSearchBox=search;self.openPrimaryDown=down;return
 end
 local wasDown=self.openPrimaryDown;self.openPrimaryDown=down;self.openSearchBox=search
 if not down then self.tellOpeningPress=nil end
 if hold and hold.tapWheel then
  -- A new field, device or editor cannot inherit a press from gameplay.
  if not wasDown or hold.id~=id or hold.button~=button or hold.modifier~=modifier
   or focus or not self.hintPad or self.model~=hold.model or self.displayRoute~=hold.route
   or self:GetText()~=hold.text or not worldReady(self) then return end
  local elapsed=GetTime()-hold.at
  if elapsed<0 or elapsed>=1 then return end
  local trigger=self:MappedButtonDown(state,modifier)
  if down and trigger and elapsed<.4 then self.wheelHold=hold;return end
  self.openingRelease=trigger and modifier or nil
  self:Open(nil,true)
  if wheelReady(self) then
   -- The tap and the hold share one home until this chat session closes.
   -- Changing channels can replace the draft model, so don't attach it there.
   self.chatWheelHome=true
   if elapsed<.4 then self:Wheel(function() self:Close() end) else self:Refresh() end
  end
  return
 end
 if hold and wasDown and down and hold.id==id and hold.button==button and hold.modifier==modifier
  and self.openingRelease==modifier and not focus and self:MappedButtonDown(state,modifier)
  and self.model==hold.model and self.displayRoute==hold.route and self:GetText()==hold.text and wheelReady(self) then
  local elapsed=GetTime()-hold.at
  if elapsed<.4 then self.wheelHold=hold
  elseif elapsed<1 then self:Wheel() end
  return
 end
 local activate=modifier and down and not wasDown and self:MappedButtonDown(state,modifier)
  or not modifier and not down and wasDown
 if activate and manual and self:FindKeyboardField(focus)~=focus then return end
 if activate and (not focus or search) and not InCombatLockdown()
  and not self.conflictingAddon and not self.tvActionFailed
  and not (self.optionsFrame and self.optionsFrame:IsShown()) and not (self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown()) then
  -- Release polling covers EditBoxes that suppress the controller binding.
  -- Ignore a duplicate toggle if WoW dispatches that same release later.
  if whisper or search and not modifier then self.searchToggleUntil=GetTime()+.2 end
  self:ToggleOpeningChord(id,button,modifier)
 end
end
-- Navigate by the same logical rectangles used to place the buttons. Retain
-- the horizontal position when crossing a full-width row; never wrap at edges.
function P:NextOptionControl(controls,index,direction,anchor)
 local current=controls[index];local rect=current and current.optionRect
 if not rect then return index,anchor end
 local horizontal=direction=='left' or direction=='right'
 local sign=(direction=='left' or direction=='up') and -1 or 1
 anchor=anchor or rect.x+rect.w/2
 local best,bestDistance,bestGap,bestCenter
 for i,control in ipairs(controls) do
  local r=control.optionRect
  local usable=(not control.IsShown or control:IsShown()~=false) and (not control.IsEnabled or control:IsEnabled()~=false)
  if i~=index and r and usable then
   if horizontal then
    local distance=(r.x+r.w/2-rect.x-rect.w/2)*sign
    if r.y==rect.y and distance>0 and (not bestDistance or distance<bestDistance) then best=i;bestDistance=distance end
   else
    local distance=(r.y-rect.y)*sign
    local gap=math.max(r.x-anchor,anchor-r.x-r.w,0)
    local center=math.abs(r.x+r.w/2-anchor)
    if distance>0 and (not bestDistance or distance<bestDistance or distance==bestDistance and (gap<bestGap or gap==bestGap and center<bestCenter)) then
     best=i;bestDistance=distance;bestGap=gap;bestCenter=center
    end
   end
  end
 end
 if not best then return index,anchor end
 local target=controls[best].optionRect
 return best,horizontal and target.x+target.w/2 or anchor
end
function P:CancelVoiceOptionConfirmation()
 self.voiceRestartConfirm=nil;self.voiceConflictAccepted=nil
 if self.voiceRestart then self.voiceRestart.text:SetText('Restart voice + reload UI') end
 if self.voiceSave then self.voiceSave.text:SetText('Save') end
end
function P:FocusOptionControl(control)
 if InCombatLockdown() or self.voiceCapture or self.voiceWordsEditing then return end
 local voice=self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown()
 if not voice and (not self.optionsFrame or not self.optionsFrame:IsShown()) then return end
 local controls=voice and self.voiceControls or self.optionControls
 for i,c in ipairs(controls or {}) do
  if c==control then
   if voice then
    if self.voiceIndex~=i then self:CancelVoiceOptionConfirmation() end
    self.voiceIndex=i;self.voiceNavX=c.optionRect.x+c.optionRect.w/2;self:UpdateVoiceOptions()
   else
    if self.optionIndex~=i and self.optionsReloadConfirm then self:UpdateOptions(true) end
    self.optionIndex=i;self.optionNavX=c.optionRect.x+c.optionRect.w/2;self:HighlightOption()
   end
   return
  end
 end
end
function P:ConfigureOptionControl(control,x,y,width,fn)
 control.optionRect={x=x,y=-y,w=width}
 control:SetScript('OnEnter',function() self:FocusOptionControl(control) end)
 control:SetScript('OnClick',function(_,...) self:FocusOptionControl(control);return fn(control,...) end)
end

local function text(parent,value,size)
 local label=parent:CreateFontString(nil,'OVERLAY');label:SetFont('Fonts\\FRIZQT__.TTF',size or 16,'OUTLINE');label:SetText(value);label:SetTextColor(1,.89,.66);return label
end
local function button(parent,value,x,y,width,fn)
 local b=P.NewFrame('Button',nil,parent);b:SetSize(width,36);b:SetPoint('TOPLEFT',x,y)
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.30,.22,.12,1);b.fill=bg
 b.text=text(b,value);b.text:SetPoint('CENTER');P:ConfigureOptionControl(b,x,y,width,fn);return b
end
-- Ordinary Lua reloads can be declined on Forever. The only executable
-- action here is a fixed slash command on a separate hardware-click button.
-- Keep the settings frames unprotected and never re-use a pooled modal button.
-- Settings must stay on private input even on the first auction visit.
-- A second native window can still own navigation after CLOSED.
function P:AuctionSettingsBusy()
 return self.auctionOpen or self:ManualAuctionInput()
  or self.auctionSettleUntil and self:AuctionBindingBusy()
end
-- Background binding maintenance waits for gameplay. A deliberate reload
-- over a different stable panel need not wait for every native window to close.
function P:ReloadBlockReason()
 if self.auctionOpen then return 'Close the Auction House before reloading.' end
 if self:ManualAuctionInput() or self.auctionSettleUntil and GetTime()<self.auctionSettleUntil then
  local f=AuctionHouseFrame
  if f and not (f.IsForbidden and f:IsForbidden()) and f.IsVisible and f:IsVisible() then
   return 'Close the Auction House before reloading.'
  end
  if not self:SettingsAfterAuction() then return 'Close other windows and release the controls. Try Reload UI again.' end
 end
end
-- Use the same checks when showing and confirming the prompt. A Blizzard
-- warning is a separate blocker from combat and must be handled by the player.
local function reloadWaitReason(p)
 if InCombatLockdown() then return 'WoW is in combat lockdown. Wait for combat to end, then try Reload UI again.' end
 if p.ControllerInputStable and not p:ControllerInputStable() then return 'Wait for WoW to finish switching panels.' end
 if p:TradeActive() then return 'Finish or close the trade before reloading.' end
 if p:TransferVisible() then return 'Resolve the transfer dialog before reloading.' end
 if p:StudioModal() then return 'Close the WoW popup or menu first. Then try Reload UI again or type /reload when safe.' end
 if p.voiceCapture then return 'Finish or cancel shortcut recording before reloading.' end
 if p.voiceWordsEditing then return 'Finish editing voice words before reloading.' end
 if p.directVoicePending then return 'Finish or cancel dictation before reloading.' end
 if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return 'A text box is active. Finish editing and close it before reloading.' end
end
function P:ReloadReady()
 return reloadWaitReason(self)==nil
end
function P:BuildReloadPrompt()
 if self.reloadPrompt then return end
 local f=self.NewFrame('Frame','PadChatReloadPrompt',UIParent,'SecureHandlerStateTemplate')
 self.reloadPrompt=f;f:Hide();f:SetSize(510,170);self:FitPanel(f,510,170)
 f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.065,.047,.038,.99)
 if self.MenuEdge then self:MenuEdge(f) end
 local header=text(f,'Reload interface?',21);header:SetPoint('TOP',0,-17)
 local note=text(f,'',15);note:SetPoint('TOP',0,-48);note:SetSize(472,57)
 f.header=header;f.note=note
 local function control(name,x,template)
  local b=self.NewFrame('Button',name,f,template)
  b:SetPoint('TOPLEFT',x,-113);b:SetSize(228,38);b:RegisterForClicks('LeftButtonUp')
  b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
  b.text=text(b,'',16);b.text:SetPoint('CENTER')
  if self.MenuRow then self:MenuRow(b) end
  if self.PaintKey then self:PaintKey(b,false,x==18)
  else b.fill:SetColorTexture(.32,.21,.11,1) end
  b:SetHighlightTexture('Interface\\Buttons\\UI-Common-MouseHilight')
  return b
 end
 local yes=control('PadChatReloadConfirm',18,'SecureActionButtonTemplate')
 local no=control('PadChatReloadCancel',264)
 f.confirm=yes;f.cancel=no
 yes:SetAttribute('useOnKeyDown',false)
 yes:SetAttribute('type1','macro')
 yes:SetAttribute('macrotext1','')
 yes:SetScript('PreClick',function(b,key)
  if InCombatLockdown() then return end
  b:SetAttribute('macrotext1','')
  if key~='LeftButton' or not f:IsShown() or not f.request then return end
  local reason=P:ReloadBlockReason() or reloadWaitReason(P)
  if reason then note:SetText(reason);return end
  if f.request=='restart' and not P:PrepareReloadRestart() then
   note:SetText('Restart unavailable. Use Restart voice in the Windows tray.');return
  end
  f.executing=true
  b:SetAttribute('macrotext1','/reload')
 end)
 yes:SetScript('PostClick',function(b)
  if InCombatLockdown() then return end
  b:SetAttribute('macrotext1','')
  if f.executing then
   f.executing=nil
   note:SetText('If the interface stays open, cancel here and use /reload in WoW.')
  end
 end)
 no:SetScript('OnClick',function() if not InCombatLockdown() then f:Hide() end end)
 f:SetScript('OnHide',function()
  f.request=nil;f.executing=nil
  if InCombatLockdown() then P.reloadCleanupPending=true
  else ClearOverrideBindings(f);yes:SetAttribute('macrotext1','') end
 end)
 f:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings();self:Hide() end]])
 RegisterStateDriver(f,'combat','[combat] active; inactive')
end
function P:ShowReloadPrompt(reason)
 local blocked=self:ReloadBlockReason() or reloadWaitReason(self)
 if blocked then
  local info=self.voiceInfo or self.optionWarning
  if info then info:SetText(blocked) end
  return false
 end
 self:BuildReloadPrompt()
 local f=self.reloadPrompt
 self.uxAllowHide=true
 if self.optionsFrame and self.optionsFrame:IsShown() then self.optionsFrame:Hide() end
 if self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() then self.voiceOptionsFrame:Hide() end
 self.uxAllowHide=nil
 f.request=reason or 'reload'
 f.header:SetText(reason=='restart' and 'Restart voice and reload?' or 'Reload interface?')
 f.note:SetText(reason=='restart' and 'Finish dictation first. Restarting voice discards unfinished speech.'
  or reason=='saved' and 'Settings saved. Reload to apply them to the voice companion. Your draft is kept.'
  or 'Finish dictation first. Your saved settings and PadChat draft are kept.')
 local sony=self:ControllerBindingMode()=='sony'
 f.confirm.text:SetText((sony and 'Cross' or 'A')..'    Reload UI')
 f.cancel.text:SetText((sony and 'Circle' or 'B')..(reason=='saved' and '    Later' or '    Cancel'))
 f:Show()
 SetOverrideBindingClick(f,true,'PAD1',f.confirm:GetName(),'LeftButton')
 SetOverrideBindingClick(f,true,'PAD2',f.cancel:GetName(),'LeftButton')
 SetOverrideBindingClick(f,true,'ESCAPE',f.cancel:GetName(),'LeftButton')
 return true
end
function P:CancelOptionsReload()
 self.optionsReloadConfirm=nil
 if self.optionReload then self.optionReload.text:SetText('Reload UI') end
end
function P:RequestOptionsReload()
 if not self.optionsFrame or not self.optionsFrame:IsShown() or not self.pendingOptions then return false end
 if InCombatLockdown() then
  self:CancelOptionsReload();self.optionWarning:SetText('Reload the UI outside combat.');return false
 end
 if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
  self:CancelOptionsReload();self.optionWarning:SetText('Close the active text box and finish dictation before reloading. Your draft is kept.');return false
 end
 if not self.optionsReloadConfirm or GetTime()>self.optionsReloadConfirm then
  self.optionsReloadConfirm=GetTime()+10
  self.optionReload.text:SetText('Confirm reload')
  self.optionWarning:SetText('Reload the interface now? Saved settings and drafts are kept; unsaved options are discarded. Finish dictation first. Select again within 10 seconds to confirm, or move away / close to cancel.')
  return false
 end
 self:CancelOptionsReload();return self:ShowReloadPrompt()
end
function P:BuildOptions()
 if self.optionsFrame then return end
 local f=self.NewFrame('Frame','PadChatOptions',UIParent);self.optionsFrame=f
 f:SetSize(690,445);self:FitPanel(f,690,445);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetTexture('Interface\\DialogFrame\\UI-DialogBox-Background');bg:SetAlpha(.98)
 local title=text(f,'PadChat Options',24);title:SetPoint('TOPLEFT',20,-20)
 self.optionClose=button(f,'Close',586,-14,84,function() f:Hide() end)
 local _,_,controls=self:ControllerHelp();local help=text(f,'D-pad: move   '..controls);self.optionHelp=help;help:SetPoint('TOPLEFT',20,-63);help:SetSize(650,28);help:SetJustifyH('LEFT')
 self.optionKey=button(f,'',20,-100,310,function() self.pendingOptions.keyboard=nextChoice(keys,self.pendingOptions.keyboard);self:UpdateOptions(true) end)
 self.optionButton=button(f,'',20,-148,310,function() self.pendingOptions.button=nextChoice(buttons,self.pendingOptions.button);self:UpdateOptions(true) end)
 self.optionModifier=button(f,'',346,-148,324,function()
  if self.pendingOptions.button=='AUTO' or self.pendingOptions.button=='NONE' then self.optionWarning:SetText('Choose a controller button before adding a held modifier.');return end
  self.pendingOptions.modifier=nextChoice(modifiers,self.pendingOptions.modifier);self:UpdateOptions(true)
 end)
 self.optionWarning=text(f,'',14);self.optionWarning:SetPoint('TOPLEFT',20,-205);self.optionWarning:SetSize(650,95);self.optionWarning:SetJustifyH('LEFT')
 self.optionVoice=button(f,'Voice settings: binding, microphone and startup',20,-315,650,function() self:ShowVoiceOptions() end)
 self.optionSave=button(f,'Save opening controls',20,-385,235,function()
  local s=self.pendingOptions;local ok,why=self:SaveOpeningBindings(s.keyboard,s.button,s.modifier)
  if not ok then self.optionWarning:SetText(why) else self:Print('Opening controls saved. '..self:BindingWarning()) end
 end)
 self.optionReset=button(f,'Reset defaults',270,-385,190,function()
  local ok,why=self:SaveOpeningBindings('F9','AUTO','NONE');if not ok then self.optionWarning:SetText(why) end
 end)
 self.optionReload=button(f,'Reload UI',480,-385,190,function() self:RequestOptionsReload() end)
 self.optionControls={self.optionKey,self.optionButton,self.optionModifier,self.optionSave,self.optionReset,self.optionClose,self.optionVoice,self.optionReload}
 self.optionOwner=self.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
 -- Options panels are deliberately unprotected. Restricted frame handles
 -- cannot Hide them during combat; PLAYER_REGEN_DISABLED handles those panels
 -- in Events.lua. Only release this protected owner's bindings here.
 self.optionOwner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
 RegisterStateDriver(self.optionOwner,'combat','[combat] active; inactive')
 self.optionActions={}
 for key,action in pairs({PADDUP='up',PADDDOWN='down',PADDLEFT='left',PADDRIGHT='right',PAD1='activate',PAD2='close',ESCAPE='close'}) do
  local control=self.NewFrame('Button','PadChatOptionAction'..key);control:RegisterForClicks('AnyUp')
  control:SetScript('OnClick',function() self:OptionsAction(action) end);self.optionActions[key]=control
 end
 f:SetScript('OnUpdate',function()
  if self.optionsReloadConfirm and GetTime()>self.optionsReloadConfirm then self:UpdateOptions(true) end
 end)
 f:SetScript('OnHide',function()
  self:CancelOptionsReload();self.pendingOptions=nil
  if not InCombatLockdown() then ClearOverrideBindings(self.optionOwner) end
 end);f:Hide()
end
function P:HighlightOption()
 for i,control in ipairs(self.optionControls) do
  local selected=i==self.optionIndex
  control.fill:SetColorTexture(selected and 1 or .30,selected and .76 or .22,selected and .23 or .12,1)
  control.text:SetTextColor(selected and .12 or 1,selected and .06 or .89,selected and .01 or .66)
 end
end
function P:OptionsAction(action)
 if self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() then self:VoiceOptionsAction(action);return end
 if InCombatLockdown() or not self.pendingOptions or not self.optionsFrame:IsShown() then return end
 if action~='activate' and self.optionsReloadConfirm then self:UpdateOptions(true) end
 if action=='close' then self.optionsFrame:Hide();return end
 if action=='previous' then action='left' elseif action=='next' then action='right' end
 if action=='up' or action=='down' or action=='left' or action=='right' then
  self.optionIndex,self.optionNavX=self:NextOptionControl(self.optionControls,self.optionIndex,action,self.optionNavX)
 elseif action=='activate' then
  local control=self.optionControls[self.optionIndex];local fn=control:GetScript('OnClick');if fn then fn(control) end
 end
 if self.optionsFrame:IsShown() then self:HighlightOption() end
end
function P:UpdateOptions(pending)
 if not self.optionsFrame then return end
 self:CancelOptionsReload()
 if not pending then local s=self.db.bindings;self.pendingOptions={keyboard=s.keyboard,button=s.button,modifier=s.modifier} end
 local s=self.pendingOptions
 self.optionKey.text:SetText('Keyboard: '..s.keyboard)
 self.optionButton.text:SetText('Controller: '..names[s.button])
 self.optionModifier.text:SetText('Hold first: '..names[s.modifier])
 -- Check the pending selection without committing it.
 local saved=self.db.bindings;self.db.bindings=s;self.optionWarning:SetText(self:BindingWarning());self.db.bindings=saved
end
function P:ShowOptions()
 if InCombatLockdown() then self:Print('Open Options outside combat.');return end
 if self.conflictingAddon then self:Print('Disable older keyboard add-ons first.');return end
 self:Close();self:BuildOptions();local _,_,help=self:ControllerHelp();self.optionHelp:SetText('D-pad: move   '..help);self:UpdateOptions();self.optionIndex=1;self.optionNavX=nil;self:HighlightOption();self.optionsFrame:Show()
 for key,control in pairs(self.optionActions) do SetOverrideBindingClick(self.optionOwner,true,key,control:GetName(),'LeftButton') end
end

function P:ControllerOnboarding()
 if not self.db or self.db.controllerSetupSeen or self.db.bindings.button~='AUTO' or self:ControllerOpenBinding() then return end
 -- A connect event can arrive inside the game menu, a purchase, dictation
 -- or another settings dialog. Leave that owner and the pending edits alone.
 if InCombatLockdown() or GetCurrentKeyBoardFocus() or self.open or self.conflictingAddon or self.tvActionFailed
  or self.auctionOpen or self.bankOpen or self.vendorOpen or self.tradeOpen or self.professionOpen
  or self.voiceCapture or self.voiceChatVisit or self.directVoicePending or self.voiceField or self.controllerHandoff
  or self.pendingOptions or self.optionsFrame and self.optionsFrame:IsShown()
  or self:StudioModal() or not self:ControllerInputStable() then return end
 if not C_GamePad or not C_GamePad.GetAllDeviceIDs then return end
 local ok,ids=pcall(C_GamePad.GetAllDeviceIDs)
 if not ok or type(ids)~='table' or #ids==0 then return end
 self:ShowOptions(true)
 -- ShowSettingsUX can decline a request even after the initial checks.
 if not self.optionsFrame or not self.optionsFrame:IsShown() or not self.pendingOptions then return end
 self:WelcomeController()
 self.db.controllerSetupSeen=true
end
