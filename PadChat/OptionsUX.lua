local _,P=...
local function copy(t) local r={} for k,v in pairs(t or {}) do r[k]=v end return r end
local function same(a,b,keys) for _,k in ipairs(keys) do if a[k]~=b[k] then return false end end return true end
local openingKeys={'keyboard','button','modifier','separateChannel','channelKey','channelButton','channelModifier'}
local voiceKeys={'voiceControllerDevice','kind','key','mods','keyName','mic','enabled','startup','pad','padMod','review','vocabulary','autoHints','correctChat','draftFirst'}
local appearanceKeys={'size','position','meter','sound','keyboardSize','anchor','theme','opacity','compact','battery'}
local openNames={PAD1='Cross / A',PAD2='Circle / B',PAD3='Square / X',PAD4='Triangle / Y',PADDUP='D-pad Up',PADDDOWN='D-pad Down',PADDLEFT='D-pad Left',PADDRIGHT='D-pad Right',AUTO='Automatic',NONE='None',PADBACK='Touchpad / Back',PADSOCIAL='Share / Create',PADFORWARD='Options / Start',PADLSTICK='L3 / left stick',PADRSTICK='R3 / right stick',PADLTRIGGER='L2 / LT',PADRTRIGGER='R2 / RT',PADLSHOULDER='L1 / LB',PADRSHOULDER='R1 / RB'}
local padNames=P.voiceButtonNames
local function choices(values,names) local r={} for _,v in ipairs(values) do r[#r+1]={value=v,label=names and names[v] or tostring(v)} end return r end
function P:AppearanceSettings()
 local s=copy(self.db.appearance)
 if s.size~=14 and s.size~=16 and s.size~=20 and s.size~=24 then s.size=16 end
 if s.position~='CENTER' and s.position~='BOTTOM' then s.position='TOP' end
 if s.theme~='Classic' and s.theme~='Contrast' and s.theme~='Dark' then s.theme='Warcraft' end
 if s.keyboardSize~=.8 and s.keyboardSize~=1.15 and s.keyboardSize~=1.3 then s.keyboardSize=1 end
 if s.opacity~=.70 and s.opacity~=.80 and s.opacity~=.90 then s.opacity=.98 end
 if s.anchor~='TOP' and s.anchor~='CENTER' and s.anchor~='LEFT' and s.anchor~='RIGHT' then s.anchor='LOW' end
 if s.battery~='Off' and s.battery~='Low only' then s.battery='Always' end
 s.compact=s.compact~=false
 s.meter=s.meter~=false;s.sound=s.sound==true;return s
end
local function label(f,value,x,y,w,h,size)
 local t=f:CreateFontString(nil,'OVERLAY');t:SetFont('Fonts\\FRIZQT__.TTF',size or 16,'OUTLINE');t:SetTextColor(1,.89,.66);t:SetText(value);t:SetPoint('TOPLEFT',x,y);t:SetSize(w,h);t:SetJustifyH('LEFT');t:SetJustifyV('TOP');return t
end
function P:UXButton(f,value,x,y,w,fn,page)
 local b=self.NewFrame('Button',nil,f);b:SetSize(w,38);b:SetPoint('TOPLEFT',x,y);b.optionRect={x=x,y=-y,w=w};b.uxPage=page
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.30,.22,.12,1);b.fill=bg
 if self.MenuRow then self:MenuRow(b) end
 b.text=label(b,value,12,-2,w-22,34,w<=200 and 15 or 16)
 b.text:SetJustifyV('MIDDLE')
 b:SetScript('OnEnter',function() self:UXFocus(b) end)
 b:SetScript('OnClick',function() if InCombatLockdown() then return end;self:UXFocus(b);fn(b) end)
 return b
end
function P:UXFocus(control)
 if not self.optionsFrame or not self.optionsFrame:IsShown() or self.voiceCapture or self.voiceWordsEditing then return end
 local controls=self.uxModal and self.uxModal.controls or self.uxControls
 for i,c in ipairs(controls or {}) do if c==control then
  if self.uxModal then self.uxModal.index=i;self.uxModal.anchor=c.optionRect.x+c.optionRect.w/2
   if self.uxModal.kind=='picker' and c.uxPickIndex then self.uxPicker.selected=c.uxPickIndex end
  else self.uxIndex=i;self.uxAnchor=c.optionRect.x+c.optionRect.w/2 end
  self:UXHighlight();return
 end end
end
-- Describe the pending mapping without masking warnings, test results or capture prompts.
local genericHint='Choose a shortcut to edit it. For a controller combo, choose the button and then the trigger or bumper to hold first.'
local function deviceLabel(value,mode)
 if not value or not mode then return value end
 if value=='Share / Create / Back' then return mode=='sony' and 'Share / Create' or 'Back' end
 local left,right=value:match('^(.-) / (.+)$')
 if not left then return value end
 if left=='L3' or left=='R3' then return mode=='sony' and left or right..' click' end
 return mode=='sony' and left or right
end
local deviceNames={AUTO='Auto',PS5='PS5 DualSense',PS4='PS4 DualShock 4',XINPUT='Xbox / XInput'}
function P:ShortcutHint(b)
 if b==self.voiceDevice then return 'Choose the controller for voice and tap-to-cycle. Save & reload to apply. A specific choice waits for that type and never switches to another.' end
 if not b or not b.bindingRow then return genericHint end
 local row=b.bindingRow
 local key,pad,mod=self[row[1]],self[row[2]],self[row[3]]
 local k,p,m=key.text:GetText(),pad.text:GetText(),mod.text:GetText()
 local action=row[4]
 local gamepad=p=='None' and 'No controller button assigned.' or p=='Automatic' and 'Automatic controller shortcut.' or
  ((m~='None' and 'Hold '..m..', then press ' or 'Press ')..p..'.')
 local tap=pad==self.voicePad and (self.pendingOptions.separateChannel and 'Hold to dictate. Tapping leaves your channel unchanged.' or 'Tap to switch channels. Hold to dictate.') or ''
 return action..'    /    '..gamepad..'    Keyboard or mouse: '..k..(tap~='' and '\n'..tap or '')
end
function P:UXHighlight()
 if self.PaintStudio and self.pendingAppearance then self:PaintStudio(self.pendingAppearance) end
 local controls=self.uxModal and self.uxModal.controls or self.uxControls
 local selected=self.uxModal and self.uxModal.index or self.uxIndex
 for i,b in ipairs(controls or {}) do
  local on=i==selected;local active=b==self['uxTab'..(self.uxPage or '')]
  local chosen=b.uxPickIndex and self.uxPicker and self.uxPicker.entries[b.uxPickIndex].value==self.uxPicker.current
  if b.bindingRow then
   b.emptyChoice=b.text:GetText()=='None' or b.text:GetText()=='Unassigned'
  end
  if self.PaintKey then self:PaintKey(b,on,active or chosen or b==self.voiceSave and self:UXDirty(),self.pendingAppearance)
  elseif on then
   b.fill:SetColorTexture(1,.78,.32,1);b.text:SetTextColor(.09,.06,.01)
  elseif active or b==self.voiceSave and self:UXDirty() then
   b.fill:SetColorTexture(.035,.31,.30,1);b.text:SetTextColor(.94,1,.98)
  else
   b.fill:SetColorTexture(.115,.165,.235,1);b.text:SetTextColor(.96,.96,.92)
  end
  if chosen and b.currentLabel then
   if on and self.pendingAppearance.theme=='Contrast' then b.currentLabel:SetTextColor(.05,.05,.05) else b.currentLabel:SetTextColor(.8,1,.95) end
  end
  if b.uxStripe then b.uxStripe:SetColorTexture(.36,.94,.84,active and 1 or 0) end
 end
 if not self.uxModal and self.uxPage=='Controls' and self.voiceInfo and self.pendingOptions and self.uxHint then
  if self.voiceInfo:GetText()==self.uxHint then
   self.uxHint=self:ShortcutHint(controls[selected]);self.voiceInfo:SetText(self.uxHint)
  end
 end
end
function P:UXDirty()
 return self.pendingOptions and (not same(self.pendingOptions,self.db.bindings,openingKeys) or not same(self.pendingVoice,self.db.voiceOptions,voiceKeys) or not same(self.pendingAppearance,self:AppearanceSettings(),appearanceKeys)) or false
end
function P:UXRefresh()
 if not self.pendingOptions then return end
 local o,v,a=self.pendingOptions,self.pendingVoice,self.pendingAppearance
 local mode=self:ControllerBindingMode()
 self.optionKey.text:SetText(o.keyboard=='NONE' and 'Unassigned' or o.keyboard)
 self.voiceKey.text:SetText(self:VoiceBindingKey(v))
 self.channelKey.text:SetText(o.channelKey=='NONE' and 'Unassigned' or o.channelKey)
 self.optionButton.text:SetText(deviceLabel(openNames[o.button] or o.button,mode))
 self.voicePad.text:SetText(deviceLabel(v.pad=='SHARE' and 'Share / Back' or padNames[v.pad] or v.pad,mode))
 self.channelButton.text:SetText(deviceLabel(openNames[o.channelButton] or 'None',mode))
 self.optionModifier.text:SetText(deviceLabel(openNames[o.modifier] or 'None',mode))
 self.voicePadMod.text:SetText(deviceLabel(padNames[v.padMod] or 'None',mode))
 self.channelModifier.text:SetText(deviceLabel(openNames[o.channelModifier] or 'None',mode))
 self.voiceDevice.text:SetText('Voice controller: '..(deviceNames[v.voiceControllerDevice] or 'Auto'))
 self.channelMode.text:SetText('Tap PTT to change channel: '..(o.separateChannel and 'Off' or 'On'))
 if self.uxPage=='Controls' then self.bindingLabels:Show() else self.bindingLabels:Hide() end
 self.voiceMic.text:SetText(v.mic=='@windows-default' and 'Microphone: follow Windows default' or v.mic=='' and 'Microphone: keep companion choice' or 'Microphone: '..v.mic)
 self.voiceEnabled.text:SetText('Voice: '..(v.enabled and 'On' or 'Off'));self.voiceStartup.text:SetText('Windows startup: '..(v.startup=='KEEP' and 'Keep current' or v.startup))
 self.voiceReview.text:SetText('Sending: '..(v.draftFirst and 'Draft + Send' or v.review and 'Review first' or 'On release'))
 self.themeChoice.text:SetText('Theme  '..a.theme)
 self.keyScale.text:SetText('Keyboard  '..math.floor(a.keyboardSize*100+.5)..'%')
 self.appearanceSize.text:SetText('Text size: '..a.size);self.appearancePosition.text:SetText('Position: '..a.position)
 self.appearanceMeter.text:SetText('Mic meter: '..(a.meter and 'On' or 'Off'));self.appearanceSound.text:SetText('Ready sound: '..(a.sound and 'On' or 'Off'))
 local dirty=self:UXDirty()
 local _,_,help=self:ControllerHelp()
 self.uxDirtyLabel:SetText(dirty and 'Unsaved changes' or 'Settings saved')
 self.uxFooter:SetText('D-pad to move     '..help)
 if dirty then self.uxDirtyLabel:SetTextColor(1,.8,.37) else self.uxDirtyLabel:SetTextColor(.47,.94,.86) end
 local saved=self.db.voiceOptions
 local combo=deviceLabel(padNames[saved.pad] or 'None',mode)
 if saved.padMod and saved.padMod~='NONE' then combo=deviceLabel(padNames[saved.padMod] or 'None',mode)..' + '..combo end
 local keys=self:VoiceBindingKey(saved)..(saved.pad~='NONE' and '   /   '..combo or '')
 self.uxActiveVoice:SetText(saved.enabled and 'Saved PTT    '..keys or 'Voice off')
 local n,total=self:HintBudget(v.vocabulary)
 self.autoHints.text:SetText('Automatic WoW hints: '..(v.autoHints~=false and 'On' or 'Off'))
 self.voiceHints.text:SetText('Spelling hints   /   '..(total==0 and 'Built-in' or n..' of '..total..' fit'))
 if self.uxPage=='Appearance' then
  self.uxSample:Show()
  self.batteryChoice.text:SetText('Battery icon: '..a.battery)
  self.batteryStatus:SetText('Controller: '..(self.batteryLabel or 'No controller'))
  self.uxSampleText:SetFont('Fonts\\FRIZQT__.TTF',a.size,'OUTLINE')
  self.uxSampleText:SetText('READY - SPEAK NOW')
  for i,bar in ipairs(self.uxSampleBars) do
   if a.meter then bar:Show() else bar:Hide() end
  end
 else self.uxSample:Hide() end
 self.uxControls={}
 for _,b in ipairs(self.uxAllControls) do
  if not b.uxPage or b.uxPage==self.uxPage then b:Show();self.uxControls[#self.uxControls+1]=b else b:Hide() end
 end
 self.uxIndex=math.max(1,math.min(self.uxIndex or 1,#self.uxControls));self:UXHighlight()
end
function P:UpdateOptions() self:UXRefresh() end
function P:UpdateVoiceOptions() self:UXRefresh() end
function P:UpdateSavedVoiceSummary() self:UXRefresh() end
function P:UXDismissModal()
 if self.reportBox then self.reportBox:ClearFocus();self.reportBox:Hide() end
 if self.testingButtons then self.testingButtons=nil;self.uxModalFrame:SetScript('OnUpdate',nil) end
 self.uxModal=nil;self.uxPicker=nil;if self.uxModalFrame then self.uxModalFrame:Hide() end;self:UXHighlight()
end
function P:UXModalButton(index,title,x,y,w,fn)
 self.uxModalPool=self.uxModalPool or {}
 local b=self.uxModalPool[index]
 if not b then b=self:UXButton(self.uxModalFrame,title,x,y,w,function(control) control.uxAction() end);self.uxModalPool[index]=b end
 b.uxAction=fn;b.uxPickIndex=nil;b:ClearAllPoints();b:SetPoint('TOPLEFT',x,y);b:SetSize(w,38);b.optionRect={x=x,y=-y,w=w};b.text:SetText(title);b.text:SetSize(w-22,34);b:Show()
 if b.currentLabel then b.currentLabel:Hide() end
 return b
end
function P:UXDialog(title,message,actions,initial)
 self:UXDismissModal();local f=self.uxModalFrame
 self.uxModalTitle:SetText(title);self.uxModalText:SetText(message)
 for _,b in ipairs(self.uxModalButtons or {}) do b:Hide() end
 self.uxModalButtons={};local controls={};local count=#actions
 for i,a in ipairs(actions) do
  local w=math.floor(700/count)-12
  local b=self:UXModalButton(i,a[1],30+(i-1)*(w+12),-410,w,function() self:UXDismissModal();a[2]() end)
  controls[#controls+1]=b;self.uxModalButtons[#self.uxModalButtons+1]=b
 end
 self.uxModal={kind='dialog',controls=controls,index=initial or #controls};f:Show();self:UXHighlight()
end
function P:UXPick(title,entries,current,apply)
 if #entries==0 then self.voiceInfo:SetText('No choices are available. Your saved selection is kept.');return end
 self:UXDismissModal();self.uxPicker={entries=entries,current=current,apply=apply,title=title,selected=1}
 for i,e in ipairs(entries) do if e.value==current then self.uxPicker.selected=i;break end end
 self:UXDrawPicker()
end
function P:UXDrawPicker()
 local p=self.uxPicker;local page=math.floor((p.selected-1)/6);local first=page*6+1
 self.uxModalTitle:SetText(p.title)
 local ps=self:ControllerBindingMode()=='sony'
 local pages=math.ceil(#p.entries/6)
 self.uxModalText:SetText('Up / down to move     '..(ps and 'Cross to select     Circle to cancel' or 'A to select     B to cancel')..
  (pages>1 and ('\nPage '..(page+1)..' of '..pages..'     Left / right to change page') or ''))
 for _,b in ipairs(self.uxModalButtons or {}) do b:Hide() end
 self.uxModalButtons={};local controls={}
 for i=first,math.min(#p.entries,first+5) do
  local entry=p.entries[i];local ix=i
  local b=self:UXModalButton(i-first+1,entry.label,30,-(135+(i-first)*43),700,function()
   local apply=p.apply;self.uxPicker=nil;self:UXDismissModal();apply(entry.value);self:UXRefresh()
  end)
  if entry.value==p.current then
   if not b.currentLabel then
    b.currentLabel=label(b,'Current',596,-10,90,22,15);b.currentLabel:SetJustifyH('RIGHT')
   end
   b.currentLabel:SetTextColor(.73,.99,.92);b.currentLabel:Show();b.text:SetSize(575,34)
  end
  controls[#controls+1]=b;self.uxModalButtons[#self.uxModalButtons+1]=b;b.uxPickIndex=ix
 end
 local cancel=self:UXModalButton(#controls+1,'Cancel',530,-410,200,function() self.uxPicker=nil;self:UXDismissModal() end)
 controls[#controls+1]=cancel;self.uxModalButtons[#self.uxModalButtons+1]=cancel
 self.uxModal={kind='picker',controls=controls,index=p.selected-first+1};self.uxModalFrame:Show();self:UXHighlight()
end
function P:UXPickField(title,list,object,field,names)
 local items=choices(list,names)
 if names==padNames or names==openNames then
  local mode=self:ControllerBindingMode()
  for _,item in ipairs(items) do item.label=deviceLabel(item.label,mode) end
 end
 self:UXPick(title,items,object[field],function(value) object[field]=value
  if field=='button' and (value=='AUTO' or value=='NONE') then object.modifier='NONE' end
  if field=='channelButton' and value=='NONE' then object.channelModifier='NONE' end
  if field=='pad' and value=='NONE' then object.padMod='NONE' end
  self.voiceConflictAccepted=nil;self.uxAcceptWarnings=nil
 end)
end
function P:UXSave()
 local o,v=self.pendingOptions,self.pendingVoice
 local problem=self:VoiceShortcutProblem(v,o);if problem then self.voiceInfo:SetText(problem);return false end
 local ok,why=self:ValidVoiceWords(v.vocabulary or '');if not ok then self.voiceInfo:SetText(why);return false end
 local old=self.db.bindings;self.db.bindings=copy(o)
 local saved,reason=self:SaveVoiceOptions(v)
 if not saved then self.db.bindings=old;self.voiceInfo:SetText(reason);return false end
 self.db.appearance=copy(self.pendingAppearance)
 if self.UpdateBattery then self:UpdateBattery() end
 local a=self.db.appearance;self.db.appearanceWire=table.concat({'PCA1',a.size,a.position,a.meter and '1' or '0',a.sound and '1' or '0'},';')
 if self.db.voiceGuideStep==3 then self.db.voiceGuideStep=4 end
 self:ApplyOpenBindings();return true
end
function P:UXSaveReload(accepted)
 if InCombatLockdown() then return end
 local v=self.pendingVoice;local warning=self:VoiceBindingWarnings(v)
 local saved=self.db.bindings;self.db.bindings=self.pendingOptions;local openWarning=self:BindingWarning();self.db.bindings=saved
 if openWarning~='No existing binding conflicts detected.' then warning=warning..'\n'..openWarning end
 if warning:match('%S') and accepted~=warning then
  self:UXDialog('Binding notice',warning,{{'Accept & save',function() self:UXSaveReload(warning) end},{'Stay',function() end}});return
 end
 self.uxAcceptWarnings=nil
 if not self:UXSave() then return end
 self:ShowReloadPrompt('saved')
end
function P:UXLeave(after)
 if not self:UXDirty() then after();return end
 self:UXDialog('Keep your changes?','Save applies your choices and reloads the interface. Discard keeps the saved settings. Stay returns to editing.',{
  {'Save & reload',function() self:UXSaveReload() end},
  {'Discard',function() self.pendingOptions=copy(self.db.bindings);self.pendingVoice=copy(self.db.voiceOptions);self.pendingAppearance=self:AppearanceSettings();after() end},
  {'Stay',function() end}})
end
function P:UXClose()
 self:UXLeave(function() self.uxAllowHide=true;self.optionsFrame:Hide() end)
end
function P:UXReload()
 self:UXLeave(function() self:ShowReloadPrompt() end)
end
function P:UXSetPage(page)
 self.uxPage=page;self.uxIndex=({Controls=1,Voice=2,Appearance=3,Help=4})[page] or 1;self.uxAnchor=nil;self.voiceRecoveryRequested=nil;self:UXDismissModal();self:UXRefresh()
 self.uxTitle:SetText('PadChat   /   '..page)
 self.voiceInfo:SetText(page=='Appearance' and 'Battery shows at the top right of the screen and beside the keyboard title. A plug means wired. A ? means WoW has no reading. Save & reload to apply.' or page=='Help' and 'Voice tests send nothing. Recovery copies the last failed message from this companion session; check chat before sending it again.' or page=='Voice' and 'Automatic hints adapt to trade, dungeon and quest activity. Your custom words come first. Change push-to-talk shortcuts under Controls.' or genericHint)
 self.uxHint=page=='Controls' and genericHint or nil
end
function P:UXAction(action)
 if InCombatLockdown() or not self.pendingOptions or not self.optionsFrame:IsShown() then return end
 if self.voiceCapture then if action=='close' then self:EndVoiceCapture('Binding cancelled.') end return end
 if self.voiceWordsEditing then if action=='close' then self:EndVoiceWords(false) end return end
 if action=='previous' then action='left' elseif action=='next' then action='right' end
 if self.uxModal then
  if action=='close' then self.uxPicker=nil;self:UXDismissModal();return end
  local m=self.uxModal
  if m.kind=='picker' and action~='activate' then
   local p=self.uxPicker;local delta=action=='up' and -1 or action=='down' and 1 or action=='left' and -6 or action=='right' and 6 or 0
   p.selected=math.max(1,math.min(#p.entries,p.selected+delta));self:UXDrawPicker();return
  elseif action=='activate' then local b=m.controls[m.index];b:GetScript('OnClick')(b)
  else m.index,m.anchor=self:NextOptionControl(m.controls,m.index,action,m.anchor);self:UXHighlight() end
  return
 end
 if action=='close' then self:UXClose();return end
 if action=='activate' then local b=self.uxControls[self.uxIndex];if b then b:GetScript('OnClick')(b) end
 else self.uxIndex,self.uxAnchor=self:NextOptionControl(self.uxControls,self.uxIndex,action,self.uxAnchor);self:UXHighlight() end
end
function P:OptionsAction(action) self:UXAction(action) end
function P:VoiceOptionsAction(action) self:UXAction(action) end
function P:BuildOptions() self:BuildSettingsUX() end
function P:BuildVoiceOptions() self:BuildSettingsUX() end
function P:ShowOptions() self:ShowSettingsUX('Controls') end
function P:ShowVoiceOptions() self:ShowSettingsUX('Voice') end
function P:ShowSettingsUX(page)
 if self.reloadPrompt and self.reloadPrompt:IsShown() then return end
 if InCombatLockdown() then self:Print('Open Options outside combat.');return end
 if self.conflictingAddon then self:Print('Disable older keyboard add-ons first.');return end
 if self.EndNumberAdjust then self:EndNumberAdjust() end
 self:Close();self:BuildSettingsUX()
 if not self.pendingOptions then self.pendingOptions=copy(self.db.bindings);self.pendingVoice=copy(self.db.voiceOptions);self.pendingAppearance=self:AppearanceSettings() end
 self.optionsFrame:Show();self:UXSetPage(page)
 for key,b in pairs(self.optionActions) do SetOverrideBindingClick(self.optionOwner,true,key,b:GetName(),'LeftButton') end
end
function P:BeginActionCapture(field,title)
 self:BeginVoiceCapture();self.actionCapture=field
 self.voiceCaptureText:SetText(title..'\nPress a key, scroll, or press a middle or side mouse button. Hold Ctrl, Shift or Alt for a combo.\nBackspace clears this shortcut. Escape cancels.')
end
function P:CaptureActionKey(key)
 if key=='ESCAPE' then self:EndVoiceCapture('Binding cancelled.');return end
 if key=='LCTRL' or key=='RCTRL' or key=='LSHIFT' or key=='RSHIFT' or key=='LALT' or key=='RALT' then return end
 local prefix=(IsControlKeyDown and IsControlKeyDown() and 'CTRL-' or '')..(IsShiftKeyDown and IsShiftKeyDown() and 'SHIFT-' or '')..(IsAltKeyDown and IsAltKeyDown() and 'ALT-' or '')
 local chord=key=='BACKSPACE' and 'NONE' or prefix..key
 if not self:ValidActionKey(chord) then self.voiceCaptureText:SetText('That key is unavailable. Try another shortcut, or press Escape.');return end
 local field=self.actionCapture;local previous=self.pendingOptions[field];self.pendingOptions[field]=chord
 local problem=self:VoiceShortcutProblem(self.pendingVoice,self.pendingOptions)
 if problem then self.pendingOptions[field]=previous;self.voiceCaptureText:SetText(problem..' Try another shortcut, or press Escape.');return end
 self:EndVoiceCapture('Shortcut selected. Save & reload to apply.');self:UXRefresh()
end
local inputNames={
 {'PADLTRIGGER','L2 / LT'},{'PADRTRIGGER','R2 / RT'},{'PADLSHOULDER','L1 / LB'},{'PADRSHOULDER','R1 / RB'},
 {'PADLSTICK','L3'},{'PADRSTICK','R3'},{'PADBACK','Touchpad / Back'},{'PADSOCIAL','Share'},
 {'PADFORWARD','Options / Start'},{'PAD1','Cross / A'},{'PAD2','Circle / B'},{'PAD3','Square / X'},{'PAD4','Triangle / Y'},
 {'PADDUP','Up'},{'PADDDOWN','Down'},{'PADDLEFT','Left'},{'PADDRIGHT','Right'}}
function P:TestControllerButtons()
 self.voiceRecoveryRequested=nil
 self:UXDialog('Controller test','Release the buttons, then try a shortcut.',{{'Close',function() end}})
 self.testingButtons=true
 local elapsed,last=0,'None'
 self.uxModalFrame:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt
  if elapsed<.03 then return end
  elapsed=0
  local state
  if C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
   local id=C_GamePad.GetActiveDeviceID()
   if id then local ok,s=pcall(C_GamePad.GetDeviceMappedState,id);if ok then state=s end end
  end
  local held={}
  for _,entry in ipairs(inputNames) do
   if self:MappedButtonDown(state,entry[1]) or IsKeyDown and IsKeyDown(entry[1]) then
    held[#held+1]=entry[2]
   end
  end
  local now=#held>0 and table.concat(held,' + ') or 'None'
  if #held>1 then last=now end
  self.uxModalText:SetText('Held now: '..now..'\nLast combination: '..last..
   '\n\nSaved voice shortcut: '..self:VoiceControllerBindingName(self.db.voiceOptions)..
   '\nThis shows input received by WoW. Gameplay actions can differ in menus and combat.\n\nRelease the buttons and press Circle / B to exit.')
 end)
end
function P:DiagnosticReport()
 local version=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata('PadChat','Version') or 'unknown'
 local v=self.db.voiceOptions or {}
 local keys=(self.db.voiceBlockedKeys or ''):gsub('[^0-9,]',''):sub(1,40)
 return table.concat({'PadChat '..version,'Helper '..(self.helperBuild or 'unchecked'),
  'Voice '..(v.enabled and 'on' or 'off'),v.draftFirst and 'draft' or v.review and 'review' or 'direct',
  v.mic=='@windows-default' and 'default mic' or 'selected mic',
  self.tvActionFailed and 'blocked' or 'active',
  'Ctrl+Shift+F conflicts '..(keys~='' and keys or 'none')},' / ')
end
function P:SelectDiagnosticReport()
 self:UXDialog('Copy diagnostics','Press Ctrl+C to copy the selected report. It excludes messages, player and device names. Nothing is sent automatically.',{{'Close',function() end}})
 if not self.reportBox then
  local box=self.NewFrame('EditBox',nil,self.uxModalFrame)
  box:SetAutoFocus(false);box:SetFontObject(GameFontNormal);box:SetSize(680,64);box:SetPoint('TOPLEFT',40,-296)
  box:SetScript('OnEscapePressed',function() self:UXDismissModal() end)
  self.reportBox=box
 end
 local box=self.reportBox
 box:SetText(self:DiagnosticReport());box:Show();box:SetFocus();box:HighlightText()
end
function P:ShowVoiceDiagnostics()
 self.voiceRecoveryRequested=nil
 local version=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata('PadChat','Version')
 local status=self.tvActionFailed and 'Paused by WoW. Reload the interface when safe.' or 'Addon active'
 local info={status,'Last delivery: '..(self.deliveryStatus or 'No result this session.'),
  'Last blocked action: '..(self.lastBlockedFunction or (self.db.lastBlockedAction and self.db.lastBlockedAction..' (previous session)') or 'None reported'),
  'Saved voice: '..self:VoiceBindingKey()..' / '..self:VoiceControllerBindingName(self.db.voiceOptions),
  'Last hint profile: '..(self.lastSpeechHints or 'No recording requested'),
  'Last R3 binding event: '..(self.lastVoiceR3Edge or 'None'),
  'Companion: '..(self.voiceCompanionStatus or 'No response yet. Use the microphone test in Help.'):match('^[^\n]*')}
 table.insert(info,2,'Helper: '..(self.helperBuild or 'not checked yet'))
 local keys=self.db.voiceBlockedKeys
 if keys and keys~='' then table.insert(info,1,'Ctrl+Shift+F'..keys:gsub(',',', F')..' in use. Resolve and reload before dictating.') end
 self:UXDialog('PadChat '..(version or '')..' diagnostics',table.concat(info,'\n'),{{'Copy diagnostics',function() self:SelectDiagnosticReport() end},{'Close',function() end}})
end
function P:BuildSettingsUX()
 if self.uxBuilt then return end;self.uxBuilt=true
 local f=self.NewFrame('Frame','PadChatSettings',UIParent);self.optionsFrame=f;self.voiceOptionsFrame=f
 f:SetSize(780,550);self:FitPanel(f,780,550);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
 local bg=f:CreateTexture(nil,'BACKGROUND');self.settingsBackground=bg;bg:SetAllPoints();bg:SetColorTexture(.035,.054,.082,.99)
 local line=f:CreateTexture(nil,'ARTWORK');line:SetPoint('TOPLEFT',20,-461);line:SetSize(740,1);line:SetColorTexture(.25,.35,.43,1)
 table.insert(UISpecialFrames,'PadChatSettings')
 if self.MenuCrest then self:MenuCrest(f,20,-11,42);self:MenuEdge(f) end
 self.uxTitle=label(f,'PadChat Options',74,-18,320,35,23)
 self.uxTitle:SetTextColor(1,.83,.43)
 self.uxActiveVoice=label(f,'',394,-9,366,48,15);self.uxActiveVoice:SetJustifyH('RIGHT');self.uxActiveVoice:SetJustifyV('MIDDLE');self.uxActiveVoice:SetTextColor(.47,.94,.86)
 self.uxDirtyLabel=label(f,'',20,-469,220,23,15)
 self.uxFooter=label(f,'',240,-469,520,23,15);self.uxFooter:SetJustifyH('RIGHT');self.uxFooter:SetTextColor(.8,.87,.96)
 local note=f:CreateTexture(nil,'BORDER');self.settingsNotice=note;note:SetPoint('TOPLEFT',20,-379);note:SetSize(740,78);note:SetColorTexture(.085,.125,.175,1)
 self.voiceInfo=label(f,'',32,-380,716,76,15);self.voiceInfo:SetJustifyV('MIDDLE');self.optionWarning=self.voiceInfo
 self.voiceInfo:SetTextColor(.86,.91,.96)
 self.uxAllControls={}
 local function add(name,title,x,y,w,fn,page)
  local b=self:UXButton(f,title,x,y,w,fn,page);self[name]=b;table.insert(self.uxAllControls,b);return b
 end
 for i,page in ipairs({'Controls','Voice','Appearance','Help'}) do
  local target=page;local tab=add('uxTab'..page,page,20+(i-1)*188,-65,176,function() self:UXSetPage(target) end)
  tab.text:SetJustifyH('CENTER')
  tab.uxStripe=tab:CreateTexture(nil,'ARTWORK');tab.uxStripe:SetSize(176,3);tab.uxStripe:SetPoint('BOTTOM',0,0)
 end
 self.bindingLabels=self.NewFrame('Frame',nil,f)
 self.bindingLabels:SetAllPoints()
 local function heading(text,x,y,width,height)
  label(self.bindingLabels,text,x,y,width,height,16)
 end
 local keyX,keyW=205,182
 local padX,padW=397,194
 local modX,modW=601,159
 heading('Action',20,-117,180,26)
 heading('Keyboard / mouse',keyX,-117,keyW,26)
 heading('Controller button',padX,-117,padW,26)
 heading('Hold first',modX,-117,modW,26)
 local function bindingRow(action,y,key,bindKey,pad,bindPad,modifier,bindModifier)
  heading(action,20,y-10,180,26)
  add(key,'',keyX,y,keyW,bindKey,'Controls')
  add(pad,'',padX,y,padW,bindPad,'Controls')
  add(modifier,'',modX,y,modW,bindModifier,'Controls')
  local row={key,pad,modifier,action}
  self[key].bindingRow=row;self[pad].bindingRow=row;self[modifier].bindingRow=row
 end
 local heldButtons={'NONE','PADLTRIGGER','PADRTRIGGER','PADLSHOULDER','PADRSHOULDER'}
 bindingRow('Open keyboard',-146,
  'optionKey',function() self:BeginActionCapture('keyboard','Open PadChat keyboard') end,
  'optionButton',function() self:UXPickField('Open keyboard: controller button',self.openButtonChoices,self.pendingOptions,'button',openNames) end,
  'optionModifier',function()
   if self.pendingOptions.button=='AUTO' or self.pendingOptions.button=='NONE' then self.voiceInfo:SetText('Choose an opening button first to add a held modifier.');return end
   self:UXPickField('Open keyboard: hold first',heldButtons,self.pendingOptions,'modifier',openNames)
  end)
 bindingRow('Push to talk',-193,
  'voiceKey',function() self:BeginVoiceCapture() end,
  'voicePad',function() self:UXPickField('Push to talk: controller button',self.voiceButtonChoices,self.pendingVoice,'pad',padNames) end,
  'voicePadMod',function()
   if self.pendingVoice.pad=='NONE' then self.voiceInfo:SetText('Choose a push-to-talk button first to add a held modifier.');return end
   self:UXPickField('Push to talk: hold first',{'NONE','LTRIGGER','RTRIGGER','LSHOULDER','RSHOULDER'},self.pendingVoice,'padMod',padNames)
  end)
 bindingRow('Cycle chat channel',-240,
  'channelKey',function() self:BeginActionCapture('channelKey','Cycle chat channel') end,
  'channelButton',function() self:UXPickField('Cycle channel: controller button',self.channelButtonChoices,self.pendingOptions,'channelButton',openNames) end,
  'channelModifier',function()
   if self.pendingOptions.channelButton=='NONE' then self.voiceInfo:SetText('Choose a channel button first to add a held modifier.');return end
   self:UXPickField('Cycle channel: hold first',heldButtons,self.pendingOptions,'channelModifier',openNames)
  end)
 add('channelMode','',20,-288,350,function()
  self.pendingOptions.separateChannel=not self.pendingOptions.separateChannel;self:UXRefresh()
  local o=self.pendingOptions
  self.uxHint=not o.separateChannel and 'Tap your voice shortcut to switch channels. Hold it to dictate.' or
   (o.channelButton=='NONE' and o.channelKey=='NONE' and 'A tap now leaves the channel alone. To add a separate shortcut, choose a key or button in Cycle chat channel.' or 'A quick tap leaves the channel alone. Use your Cycle chat channel shortcut to switch.')
  self.voiceInfo:SetText(self.uxHint)
 end,'Controls')
 add('voiceDevice','',380,-288,380,function()
  self:UXPickField('Controller for push-to-talk',{'AUTO','PS5','PS4','XINPUT'},self.pendingVoice,'voiceControllerDevice',deviceNames)
 end,'Controls')
 add('optionReset','Reset opening keys',20,-334,242,function() self:UXDialog('Reset opening controls?','This changes the pending opening controls to F9 and Automatic. Voice controls stay unchanged.',{{'Reset',function() self.pendingOptions={keyboard='F9',button='AUTO',modifier='NONE',separateChannel=self.pendingOptions.separateChannel,channelButton=self.pendingOptions.channelButton,channelModifier=self.pendingOptions.channelModifier,channelKey=self.pendingOptions.channelKey};self:UXRefresh() end},{'Stay',function() end}}) end,'Controls')
 add('studioOptions','Extra shortcuts',269,-334,242,function()
  self:UXLeave(function()
   self.uxAllowHide=true;self.optionsFrame:Hide();self.uxAllowHide=nil
   if not self.open then self:Open() end
   if self.open and self.ShortcutMenu and not self.searchField then self:ShortcutMenu() end
  end)
 end,'Controls')
 add('optionReload','Reload UI',518,-334,242,function() self:UXReload() end,'Controls')
 add('voiceMic','',20,-130,740,function() local list={{value='@windows-default',label='Follow Windows default microphone'},{value='',label='Keep current companion choice'}};for _,name in ipairs(self:GetVoiceMicrophones()) do list[#list+1]={value=name,label=name} end;self:UXPick('Microphone',list,self.pendingVoice.mic,function(v) self.pendingVoice.mic=v end) end,'Voice')
 add('voiceEnabled','',20,-180,230,function() self.pendingVoice.enabled=not self.pendingVoice.enabled;self:UXRefresh() end,'Voice')
 add('voiceStartup','',270,-180,490,function() self:UXPickField('Start with Windows',{'KEEP','ON','OFF'},self.pendingVoice,'startup',{KEEP='Keep current choice',ON='On',OFF='Off'}) end,'Voice')
 add('voiceReview','',20,-230,490,function()
  local v=self.pendingVoice
  self:UXPick('Ordinary chat delivery',{
   {value='draft',label='Draft in PadChat, then choose Send'},
   {value='review',label='Review, then press PTT again'},
   {value='send',label='Send on release'}},
   v.draftFirst and 'draft' or v.review and 'review' or 'send',function(choice)
    v.draftFirst=choice=='draft';v.review=choice=='review'
    self.voiceInfo:SetText('Voice uses the Windows clipboard and simulated shortcuts. Draft needs the keyboard outside combat. Focused fields keep their own behaviour.')
   end)
 end,'Voice')
 add('voiceRefresh','Refresh microphones',530,-230,230,function() self.voiceInfo:SetText(tostring(#self:GetVoiceMicrophones())..' microphone(s) found. Select Microphone to choose. Existing input is kept.');end,'Voice')
 add('voiceHints','',20,-280,360,function() self:ChooseVoiceHints() end,'Voice')
 add('editHints','Words & corrections',400,-280,360,function()
  local v=self.pendingVoice
  self:UXDialog('Words and corrections','Hints help recognition. Saved corrections replace whole English words in drafts. Optionally use them for direct chat before review with the 0.2.4 helper. Fields and recipients stay unchanged. Save and reload after editing.',{
   {'Edit hints',function() self:BeginVoiceWords() end},
   {v.correctChat and 'Use in drafts only' or 'Use in chat too',function() v.correctChat=not v.correctChat;self:UXRefresh();self.voiceInfo:SetText(v.correctChat and 'Saved corrections will also apply to direct chat after Save & reload.' or 'Corrections now apply to PadChat drafts only.') end},
   {'Cancel',function() end}})
 end,'Voice')
 add('autoHints','',20,-330,360,function()
  local v=self.pendingVoice;v.autoHints=not v.autoHints;self:UXRefresh()
  self.voiceInfo:SetText(v.autoHints and 'At the start of each message, PadChat adds relevant WoW terms after your own words. Save and reload to apply.' or 'Only your saved words and the usual speech model hints will be used. Save and reload to apply.')
 end,'Voice')
 add('quickTest','Test PTT and mic without sending',400,-330,360,function() self.voiceTest:GetScript('OnClick')(self.voiceTest) end,'Voice')
 add('appearanceSize','',20,-130,360,function() self:UXPickField('Overlay text size',{14,16,20,24},self.pendingAppearance,'size',{[14]='Small (14)',[16]='Medium (16)',[20]='Large (20)',[24]='Extra large (24)'}) end,'Appearance')
 add('appearancePosition','',400,-130,360,function() self:UXPickField('Overlay position',{'TOP','CENTER','BOTTOM'},self.pendingAppearance,'position',{TOP='Top centre',CENTER='Screen centre',BOTTOM='Bottom centre'}) end,'Appearance')
 add('appearanceMeter','',20,-180,360,function() self.pendingAppearance.meter=not self.pendingAppearance.meter;self:UXRefresh() end,'Appearance')
 add('appearanceSound','',400,-180,360,function() self.pendingAppearance.sound=not self.pendingAppearance.sound;self:UXRefresh() end,'Appearance')
 add('themeChoice','',20,-238,242,function() self:UXPickField('Colour theme',{'Warcraft','Classic','Dark','Contrast'},self.pendingAppearance,'theme',{Warcraft='Warcraft',Dark='Dark',Classic='Classic',Contrast='High contrast'}) end,'Appearance')
 add('keyScale','',269,-238,242,function() self:UXPickField('Keyboard scale',{.8,1,1.15,1.3},self.pendingAppearance,'keyboardSize',{[.8]='Small (80%)',[1]='Normal (100%)',[1.15]='Large (115%)',[1.3]='TV (130%)'}) end,'Appearance')
 add('appearanceReset','Restore appearance',518,-238,242,function() self.pendingAppearance={size=16,position='TOP',meter=true,sound=false,theme='Warcraft',keyboardSize=1,anchor='LOW',compact=true,opacity=.98,battery='Always'};self:UXRefresh() end,'Appearance')
 add('batteryChoice','',20,-291,255,function()
  local a=self.pendingAppearance
  a.battery=({Always='Low only',['Low only']='Off',Off='Always'})[a.battery]
  self:UXRefresh()
 end,'Appearance')
 local sample=self.NewFrame('Frame',nil,f);self.uxSample=sample
 sample:SetSize(740,70);sample:SetPoint('TOPLEFT',20,-296)
 self.batteryStatus=label(sample,'',3,-40,266,25,15)
 label(sample,'Mic preview',278,-15,128,26,15)
 self.uxSampleText=label(sample,'',390,-8,350,34,16);self.uxSampleText:SetJustifyH('CENTER');self.uxSampleText:SetTextColor(.46,1,.57)
 self.uxSampleBars={}
 for i=1,20 do
  local bar=sample:CreateTexture(nil,'ARTWORK');bar:SetPoint('TOPLEFT',446+(i-1)*12,-48);bar:SetSize(9,6)
  bar:SetColorTexture(.25,.93,.58,i<=13 and 1 or .22);self.uxSampleBars[i]=bar
 end
 add('voiceTest','Test saved PTT / microphone',20,-130,360,function() self.voiceRecoveryRequested=nil;self.voiceCheckDeadline=GetTime()+12;self.voiceInfo:SetText(self:VoiceTestInstructions()) end,'Help')
 add('voiceRestart','Restart voice + reload UI',400,-130,360,function()
  self:UXLeave(function() self:ShowReloadPrompt('restart') end)
 end,'Help')
 add('voiceRecover','Copy last failed message',20,-180,740,function() self.voiceRecoveryRequested=true;self.voiceInfo:SetText('Hold your saved PTT now to retrieve and copy the last failed message. No microphone recording or message sending. Recovery lasts only for this companion session.');end,'Help')
 -- Reuse the established binding-capture and vocabulary editor implementations.
 self.voiceControls={};self:BuildVoiceSetupControls(label,function(parent,title,x,y,w,fn) return self:UXButton(parent,title,x,y,w,fn,'Help') end)
 local function relocate(b,x,y,w) b:ClearAllPoints();b:SetPoint('TOPLEFT',x,y);b:SetSize(w,38);b.text:SetSize(w-16,34);b.optionRect={x=x,y=-y,w=w};b.uxPage='Help';table.insert(self.uxAllControls,b) end
 relocate(self.voiceGuide,20,-230,360);relocate(self.voiceWords,400,-230,360);relocate(self.voicePrevious,20,-280,740)
 add('buttonTest','Test controller buttons',20,-330,360,function() self:TestControllerButtons() end,'Help')
 add('voiceDetails','Voice diagnostics',400,-330,360,function() self:ShowVoiceDiagnostics() end,'Help')
 self.voiceCaptureFrame=self.NewFrame('Frame',nil,f);local capture=self.voiceCaptureFrame;capture:SetAllPoints();capture:SetFrameStrata('TOOLTIP');capture:EnableMouse(true);capture:EnableKeyboard(true)
 if capture.SetPropagateKeyboardInput then capture:SetPropagateKeyboardInput(false) end
 local shade=capture:CreateTexture(nil,'BACKGROUND');shade:SetAllPoints();shade:SetColorTexture(.08,.06,.03,.98)
 self.voiceCaptureText=label(capture,'',30,-150,720,160,18)
 capture:SetScript('OnKeyDown',function(_,key) if GetTime()>=self.voiceCaptureAt then if self.actionCapture then self:CaptureActionKey(key) else self:VoiceCaptureKey(key) end end end)
 capture:SetScript('OnMouseDown',function(_,key) if GetTime()<self.voiceCaptureAt then return end;local map={MiddleButton={4,'BUTTON3'},Button4={5,'BUTTON4'},Button5={6,'BUTTON5'}};if map[key] then if self.actionCapture then self:CaptureActionKey(map[key][2]) else self:SetVoiceCapture('mouse',map[key][1],map[key][2]) end end end)
 capture:EnableMouseWheel(true);capture:SetScript('OnMouseWheel',function(_,delta) if self.actionCapture and GetTime()>=self.voiceCaptureAt then self:CaptureActionKey(delta>0 and 'MOUSEWHEELUP' or 'MOUSEWHEELDOWN') end end);capture:Hide()
 add('voiceSave','Save & reload UI',20,-500,270,function() self:UXSaveReload() end)
 add('optionClose','Close',600,-500,160,function() self:UXClose() end)
 self.optionSave=self.voiceSave;self.voiceBack=self.optionClose
 local modal=self.NewFrame('Frame',nil,f);self.uxModalFrame=modal;modal:SetAllPoints();modal:SetFrameStrata('TOOLTIP');modal:EnableMouse(true)
 local shade2=modal:CreateTexture(nil,'BACKGROUND');shade2:SetAllPoints();shade2:SetColorTexture(.035,.054,.082,1)
 self.settingsDialog=shade2
 if self.MenuCrest then self:MenuCrest(modal,30,-15,42);self:MenuEdge(modal) end
 self.uxModalTitle=label(modal,'',84,-23,646,44,23);self.uxModalText=label(modal,'',30,-74,700,320,17);modal:Hide()
 self.optionOwner=self.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate');self.optionOwner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
 RegisterStateDriver(self.optionOwner,'combat','[combat] active; inactive');self.optionActions={}
 for key,action in pairs({PADDUP='up',PADDDOWN='down',PADDLEFT='left',PADDRIGHT='right',PAD1='activate',PAD2='close'}) do
  local b=self.NewFrame('Button','PadChatSettingsAction'..key);b:RegisterForClicks('AnyUp');b:SetScript('OnClick',function() self:UXAction(action) end);self.optionActions[key]=b
 end
 f:SetScript('OnHide',function()
  if self.uxHiding then return end;self.uxHiding=true
  self:EndVoiceCapture();self:EndVoiceWords(false);self:UXDismissModal();self.voiceRecoveryRequested=nil
  if not InCombatLockdown() then ClearOverrideBindings(self.optionOwner) end
  if not self.uxAllowHide and self:UXDirty() and not InCombatLockdown() then
   f:Show();for key,b in pairs(self.optionActions) do SetOverrideBindingClick(self.optionOwner,true,key,b:GetName(),'LeftButton') end
   self:UXClose()
  elseif self.uxAllowHide or not self:UXDirty() then self.pendingOptions=nil;self.pendingVoice=nil;self.pendingAppearance=nil end
  self.uxAllowHide=nil;self.uxHiding=nil
 end)
 self.uxAllowHide=true;f:Hide()
end

function P:VoiceRecoveryRetrieved(words,uncertain)
 if words=='' then self.voiceInfo:SetText('No failed message is available in this companion session.');return end
 local warning=uncertain and 'Delivery was uncertain: check chat before sending again.' or 'The previous attempt was stopped before sending.'
 local function useDraft()
  self:UXLeave(function()
   if self.tvActionFailed or GetCurrentKeyBoardFocus() or InCombatLockdown() then
    self.voiceInfo:SetText('Keyboard unavailable. Your copy is on the clipboard.');return
   end
   self.uxAllowHide=true;self.optionsFrame:Hide();self:Open()
   if self.open and not self.searchField then
    self.draftRoute='recovered';self.routeConfirm=nil;self:SetText(words)
   end
  end)
 end
 local actions={{'Close',function() end}}
 local safeDraft=not words:match('^%s*/') and self.model:Accepts(words)
 if not safeDraft then warning=warning..' This text cannot fit safely in the keyboard. Use the clipboard copy.' end
 if not self.tvActionFailed and safeDraft then
  table.insert(actions,1,{'Use as draft',function()
   if self:GetText()~='' then
    self:UXDialog('Replace your current draft?','The recovered message is already on the clipboard. Replacing the draft discards the existing text.',
     {{'Keep existing draft',function() end},{'Replace draft',useDraft}},1)
   else useDraft() end
  end})
 end
 self:UXDialog('Recovered message',warning..'\nCopied to the Windows clipboard. Nothing has been resent.\n\n'..words,actions)
end
local oldEndWords=P.EndVoiceWords
function P:EndVoiceWords(save)
 oldEndWords(self,save)
 if self.uxBuilt then self:UXRefresh() end
end
