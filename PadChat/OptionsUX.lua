local _,P=...
local function copy(t) local r={} for k,v in pairs(t or {}) do r[k]=v end return r end
local function same(a,b,keys) for _,k in ipairs(keys) do if a[k]~=b[k] then return false end end return true end
local openingKeys={'keyboard','button','modifier','separateChannel','channelKey','channelButton','channelModifier'}
local voiceKeys={'voiceControllerDevice','kind','key','mods','keyName','mic','enabled','startup','pad','padMod','review','vocabulary','autoHints','correctChat','draftFirst','wowWords','wowDirect'}
local appearanceKeys={'size','position','meter','sound','keyboardSize','anchor','theme','opacity','compact','battery','releaseWheel','effects'}
local openNames={PAD1='Cross / A',PAD2='Circle / B',PAD3='Square / X',PAD4='Triangle / Y',PADDUP='D-pad Up',PADDDOWN='D-pad Down',PADDLEFT='D-pad Left',PADDRIGHT='D-pad Right',AUTO='Automatic',NONE='None',PADBACK='Touchpad / Back',PADSOCIAL='Share / Create',PADFORWARD='Options / Start',PADLSTICK='L3 / left stick',PADRSTICK='R3 / right stick',PADLTRIGGER='L2 / LT',PADRTRIGGER='R2 / RT',PADLSHOULDER='L1 / LB',PADRSHOULDER='R1 / RB'}
local padNames=P.voiceButtonNames
local function choices(values,names) local r={} for _,v in ipairs(values) do r[#r+1]={value=v,label=names and names[v] or tostring(v)} end return r end
function P:AppearanceSettings()
 local s=copy(self.db.appearance)
 if s.size~=14 and s.size~=16 and s.size~=20 and s.size~=24 then s.size=16 end
 if s.position~='CENTER' and s.position~='BOTTOM' then s.position='TOP' end
 s.theme=self:ThemeName(s.theme)
 if s.keyboardSize~=.8 and s.keyboardSize~=.9 and s.keyboardSize~=1.15 and s.keyboardSize~=1.3 then s.keyboardSize=1 end
 if s.opacity~=.70 and s.opacity~=.80 and s.opacity~=.90 then s.opacity=.98 end
 if s.anchor~='TOP' and s.anchor~='CENTER' and s.anchor~='LEFT' and s.anchor~='RIGHT' then s.anchor='LOW' end
 if s.battery~='Off' and s.battery~='Low only' then s.battery='Always' end
 s.effects=self.Motion and self:Motion(s) or 'Full'
 s.releaseWheel=s.releaseWheel~=false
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
 -- The picker and dialogs reuse the same buttons. A controller or wheel
 -- can replace a choice while a physical mouse click is still held.
 -- A cancelled press must remain distinct from a direct accessibility
 -- activation, which may send OnClick without any physical mouse down.
 local function cancel() if b.uxPress then b.uxPress=false end end
 b:SetScript('OnLeave',cancel);b:SetScript('OnHide',cancel)
 b:SetScript('OnMouseDown',function(_,key)
  cancel()
  if key=='LeftButton' and not InCombatLockdown() then
   b.uxPress={options=self.pendingOptions,page=self.uxPage,modal=self.uxModal,action=b.uxAction,title=b.text:GetText()}
  end
 end)
 b:SetScript('OnClick',function(_,key)
  local press=b.uxPress
  if key then b.uxPress=nil else cancel() end
  if InCombatLockdown() then return end
  -- Controller activation intentionally dispatches without a mouse key.
  if key and (key~='LeftButton' or press==false or not self.optionsFrame:IsShown()) then return end
  if key and press and (press.options~=self.pendingOptions or press.page~=self.uxPage
   or press.modal~=self.uxModal or press.action~=b.uxAction or press.title~=b.text:GetText()) then return end
  self:UXFocus(b);fn(b)
 end)
 return b
end
function P:UXFocus(control)
 if not self.optionsFrame or not self.optionsFrame:IsShown() or self.voiceCapture or self.voiceWordsEditing then return end
 local controls=self.uxModal and self.uxModal.controls or self.uxControls
 for i,c in ipairs(controls or {}) do if c==control then
  if self.uxModal then self.uxModal.index=i;self.uxModal.anchor=c.optionRect.x+c.optionRect.w/2
   if self.uxModal.kind=='picker' and c.uxPickIndex then self.uxPicker.selected=c.uxPickIndex;self.uxPicker.pageSlot=nil end
  else self.uxIndex=i;self.uxAnchor=c.optionRect.x+c.optionRect.w/2 end
  self:UXHighlight();return
 end end
end
-- Describe the pending mapping without masking warnings, test results or capture prompts.
local genericHint='Choose Bind controller below for L2 + R3 or a custom combination. You can also change individual buttons in the table.'
local function deviceLabel(value,mode)
 if not value or not mode then return value end
 if value=='Share / Create / Back' then return mode=='sony' and 'Share / Create' or 'Back' end
 local left,right=value:match('^(.-) / (.+)$')
 if not left then return value end
 if left=='L3' or left=='R3' then return mode=='sony' and left or right..' click' end
 return mode=='sony' and left or right
end
local deviceNames={AUTO='Auto',PS5='PS5 DualSense',PS4='PS4 DualShock 4',XINPUT='Xbox / XInput'}
local optionTips={
 quickBind='Set the buttons for opening PadChat, talking or changing channels.',
 quickSetup='Set up your microphone and practise a voice message without sending it.',
 quickSize='Move the slider in steps to preview how many rows fit.',
 quickDelivery='Choose whether speech stays in a draft, waits for review or sends on release.',
 quickButtons='Check which buttons WoW recognises before changing your bindings.',
 quickStatus='Check the companion, controller and shortcut conflicts.',
 recovery='Check paused controls, release temporary shortcuts or review the last warning.',
 displayChoices='Choose Couch or Compact and set channel wheel selection.',
 quickDisplay='Set the layout, channel wheel and PadChat effects. Full effects work independently of WoW settings.',
 quickDictionary='Set how game names are corrected. Uncertain spellings wait for you to choose Fix name.',
 quickGuide='Learn chat, the Shopping List, vendor flips and how to check a sale.',
 quickVendor='Set the range, profit and timing for nearby vendor alerts. Show or hide shop profits separately.',
 voiceDictionary='Fix drafts corrects familiar WoW spellings. Suggest only lets you check each change. Direct chat has a separate switch.',
 voiceHints='Choose a pack for travel, professions or dungeons. You can preview its words before saving.',
 editHints='Edit your own spelling hints and decide where to apply personal corrections.',
 voiceRefresh='Scan for microphones again. Your current choice is kept.',
 voiceMic='Choose the microphone PadChat will listen to. Windows default follows your system setting.',
 voiceReview='Choose Draft to edit before sending. Send on release sends ordinary chat as soon as you let go.',
 voiceEnabled='Voice uses the Windows companion. You can still type with voice turned off.',
 voiceStartup='Choose when the Windows voice companion starts.',
 autoHints='Use your current activity to help recognise names and terms. Custom words take priority.',
 quickTest='Try your saved voice shortcut and microphone. The test sends nothing.',
 voiceTest='Try your saved voice shortcut and microphone. The test sends nothing.',
 voiceRestart='Restart the Windows companion and reload the game interface. Finish any trade first.',
 voiceRecover='Get the last failed voice message from this session. Check chat before sending it again.',
 autoSearch='Manual waits for your shortcut. On Search opens PadChat when you select the Auction House search box.',
 nativeNav='Change help with WoW menus. Navigation inside PadChat stays the same.',
 batteryChoice='A plug means wired. A question mark means WoW has no battery reading.',
 keyScale='Move the slider to fit more recipes or use larger text. TV mode is the largest.',
 themeChoice='Preview a theme with the D-pad or mouse. Choose one, then save to keep it.',
 appearanceReset='Restore the appearance defaults. Voice settings and shortcuts stay the same.',
 releaseControls='Close Settings and release temporary PadChat controls. Your saved buttons stay the same.',
 voiceSave='Apply changes in WoW and keep playing.',
}
-- Let the client measure in its active font. Keep the full binding for capture
-- and help, and break a long chord between the modifiers and the final key.
local tooWide=P.TextTooWide
local function showBinding(button,value)
 local line=button.text
 button.fullKey=value
 line:SetText(value)
 if not tooWide(line,button.optionRect.w-22) then return end
 local mods,key=value:match('^(.-%-)([^%-]+)$')
 if not mods then return end
 mods=mods:sub(1,-2):gsub('CTRL','Ctrl'):gsub('SHIFT','Shift'):gsub('ALT','Alt'):gsub('%-','+')
 key=key:gsub('MOUSEWHEELDOWN','Wheel down'):gsub('MOUSEWHEELUP','Wheel up'):gsub('NUMPAD','Num ')
 line:SetText(mods..'\n'..key)
end
-- Device names often differ only in a final number. Shorten the middle at
-- character boundaries, including on a picker row with a Current badge.
local function deviceText(s)
 return s:gsub('[%z\1-\31\127|]',' ')
end
local showDevice=P.FitMiddle
function P:ShortcutHint(b)
 if b==self.voiceMic and self.pendingVoice then
  local mic=self.pendingVoice.mic
  if mic and mic~='' and mic~='@windows-default' then return 'Selected microphone   /   '..deviceText(mic) end
 end
 if b==self.voiceSave then
  if self:VoiceSyncNeeded() then return 'Save in WoW now. Windows reads voice settings on your next reload or logout.' end
  if self:UXDirty() then return 'Apply changes now and keep playing.' end
  if self.voiceAwaitingSync then return 'Saved. Windows reads voice settings on reload or logout. To sync now, use Basics > Recovery > Reload UI.' end
  return 'Everything is saved. For an optional reload, choose Basics > Recovery.'
 end
 if b then
  for key,tip in pairs(optionTips) do if self[key]==b then return tip end end
 end
 if self.uxPage~='Controls' then return self.uxDefaultHint or genericHint end
 if b==self.bindController and self.comboFeedback then return self.comboFeedback end
 if b==self.voiceDevice then return 'Choose the controller for voice and tap-to-cycle. Save to apply. A specific choice waits for that type and never switches to another.' end
 if not b or not b.bindingRow then
  return self:PadHints() and genericHint or 'Click a shortcut in the Keyboard / mouse column to change it. Choose Save to apply.'
 end
 local row=b.bindingRow
 local key,pad,mod=self[row[1]],self[row[2]],self[row[3]]
 local k,p,m=key.fullKey or key.text:GetText(),pad.text:GetText(),mod.text:GetText()
 local action=row[4]
 local gamepad=p=='None' and 'No controller button assigned.' or p=='Automatic' and 'Automatic controller shortcut.' or
  ((m~='None' and 'Hold '..m..', then press ' or 'Press ')..p..'.')
 local tap=pad==self.voicePad and (self.pendingOptions.separateChannel and 'Hold to dictate. Tapping leaves your channel unchanged.' or 'Tap to switch channels. Hold to dictate.') or ''
 if pad==self.optionButton and self.pendingOptions and select(2,self:ControllerOpenBinding(self.pendingOptions)) then
  tap=self:TapForWheel(self.pendingOptions) and 'Tap for the wheel. Hold 0.4 seconds for the keyboard.'
   or 'Hold both buttons to open the channel wheel.'
 end
 if not self:PadHints() and b==key then
  return action..'    /    '..k..'      Click to change the key or mouse button.'..(tap~='' and '\n'..tap or '')
 end
 return action..'    /    '..gamepad..'    Keyboard or mouse: '..k..(tap~='' and '\n'..tap or '')
end
-- Keep a private copy until Save. These controls do not change any pending
-- keyboard or voice options and never require a settings reload.
local function vendorValue(p,field,value)
 if field.unit=='coins' then return p.Coins(value,' ',16) end
 if field.unit=='%' then return value..'%' end
 if field.key=='age' and value%60==0 then return (value/60)..' hr' end
 return value..' '..field.unit
end
local function vendorIndex(field,value)
 for i,v in ipairs(field.values) do if value==v then return i end end
 return 1
end
local function vendorStatus(p)
 local m=p.uxModal
 if not m or m.kind~='vendor' then return end
 local ok,status=pcall(p.VendorAlertPreview,p,m.values)
 p.vendorPanel.status:SetText(ok and status or 'Vendor check unavailable.')
end
local function vendorHints(p)
 local m=p.uxModal
 if not m or m.kind~='vendor' then return end
 local field=p.vendorAlertFields[m.index-2]
 local help=p:PadHints() and (p:ControllerBindingMode()=='sony'
  and 'D-pad to move and adjust     Cross to select     Circle to cancel'
  or 'D-pad to move and adjust     A to select     B to cancel')
  or 'Click a value to choose it, use + and - or scroll. Esc cancels.'
 p.uxModalText:SetText(help)
 local message=field and field.hint or ({
  [1]='Get a reminder near known vendors. The limits below only apply to nearby alerts.',
  [2]='Show all profitable packs at the shop using prices less than two hours old.',
  [10]='Restore the seven limits. Your on/off choices stay the same until you change them.',
  [11]='Apply these choices now. No reload needed.',
  [12]='Close without changing vendor alerts.'
 })[m.index]
 p.vendorPanel.hint:SetText(message or '')
 vendorStatus(p)
 for i,b in ipairs(m.controls) do
  local spec=p.vendorAlertFields[i-2]
  if b.reading then
   local value=m.values[b.field]
   b.reading:SetText(spec and vendorValue(p,spec,value) or value and 'On' or 'Off')
   if i==m.index and p.pendingAppearance.theme=='Contrast' then b.reading:SetTextColor(.04,.04,.04)
   elseif value==false then b.reading:SetTextColor(.80,.77,.75)
   else b.reading:SetTextColor(.58,1,.89) end
   if spec then
    for delta,btn in pairs(b.arrows) do
     local available=spec.values[vendorIndex(spec,value)+delta]~=nil
     if p.PaintKey then p:PaintKey(btn,false,false,p.pendingAppearance) end
     btn:SetAlpha(available and 1 or .4)
    end
   end
  end
 end
end
local function vendorStep(p,index,delta)
 local m=p.uxModal
 local spec=p.vendorAlertFields[index-2]
 if not m or m.kind~='vendor' or not spec or InCombatLockdown() then return end
 local current=m.values[spec.key]
 m.values[spec.key]=spec.values[vendorIndex(spec,current)+delta] or current
 m.index=index;p:UXHighlight()
end
local function vendorSelect(p,index)
 local m=p.uxModal
 if not m or m.kind~='vendor' or InCombatLockdown() then return end
 local spec=p.vendorAlertFields[index-2]
 local values=m.values
 if index<=2 then
  local key=m.controls[index].field
  values[key]=not values[key];p:UXHighlight()
 elseif spec then
  local items={}
  for i,v in ipairs(spec.values) do items[i]={label=vendorValue(p,spec,v),value=v} end
  local function back() p:ShowVendorLimits(values,index) end
  p:UXPick(spec.label,items,values[spec.key],function(value) values[spec.key]=value;back() end)
  p.uxPicker.onCancel=back
 elseif index==10 then
  local defaults=p:VendorLimits(true)
  for _,field in ipairs(p.vendorAlertFields) do values[field.key]=defaults[field.key] end
  p:UXHighlight()
 elseif index==11 then
  if p:SaveVendorLimits(values) then
   p:UXDismissModal();p:UXRefresh()
   p.voiceInfo:SetText('Vendor alerts saved. '..(values.nearby and 'Nearby reminders on.' or 'Nearby reminders off.')..
    (values.shop and ' Shop profits on.' or ' Shop profits off.'))
  end
 else p:UXDismissModal() end
end
local function buildVendorPanel(p)
 local panel=p.NewFrame('Frame',nil,p.uxModalFrame)
 panel:SetAllPoints()
 panel.controls={}
 local function row(caption,key,x,y,w)
  local i=#panel.controls+1
  local b=p:UXButton(panel,caption,x,-y,w,function() vendorSelect(p,i) end)
  panel.controls[i]=b
  if key then
   b.field=key
   local valueX= i<=2 and w-98 or 452
   b.text:SetSize(i<=2 and w-116 or 380,34)
   b.reading=label(b,'',valueX,-2,i<=2 and 80 or 204,34,16)
   b.reading:SetJustifyV('MIDDLE');b.reading:SetJustifyH(i<=2 and 'RIGHT' or 'CENTER')
  else b.text:SetJustifyH('CENTER') end
  return b,i
 end
 row('Nearby alerts','nearby',30,108,354)
 row('Shop profits','shop',396,108,354)
 for n,field in ipairs(p.vendorAlertFields) do
  local b,i=row(field.label,field.key,30,155+42*(n-1),720)
  b.arrows={}
  for _,step in ipairs({-1,1}) do
   local delta=step
   local a=p:UXButton(b,delta<0 and '-' or '+',delta<0 and 400 or 660,0,48,function()
    p:NoteInput(false);vendorStep(p,i,delta)
   end)
   a.text:SetJustifyH('CENTER')
   a:SetScript('OnEnter',function() p:UXFocus(b) end)
   b.arrows[delta]=a
  end
  if b.EnableMouseWheel then
   b:EnableMouseWheel(true)
   b:SetScript('OnMouseWheel',function(_,d)
    if d~=0 then p:NoteInput(false);vendorStep(p,i,d>0 and 1 or -1) end
   end)
  end
 end
 panel.hint=label(panel,'',30,-446,720,20,14)
 panel.status=label(panel,'',30,-466,720,20,15)
 panel.status:SetJustifyV('MIDDLE');panel.status:SetTextColor(.58,1,.89)
 local elapsed=0
 panel:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt
  if elapsed>=1 then
   elapsed=0
   if not InCombatLockdown() then vendorStatus(p) end
  end
 end)
 panel.hint:SetJustifyV('MIDDLE');panel.hint:SetTextColor(.86,.91,.96)
 row('Reset limits',nil,30,490,232)
 row('Save',nil,274,490,232)
 row('Cancel',nil,518,490,232)
 return panel
end
function P:ShowVendorLimits(values,index)
 if not self.pendingOptions or InCombatLockdown() then return end
 self:UXDismissModal()
 for _,b in ipairs(self.uxModalButtons or {}) do b:Hide() end
 self.uxModalButtons={}
 self.vendorPanel=self.vendorPanel or buildVendorPanel(self)
 self.uxModal={kind='vendor',values=values or self:VendorLimits(),controls=self.vendorPanel.controls,index=index or 3,anchor=390}
 self.uxModalTitle:SetText('Vendor alerts')
 self.vendorPanel:Show();self.uxModalFrame:Show();self:UXHighlight()
end
function P:SettingsInputHints()
 -- Update the lesson in place on an input change. Rebuilding the modal
 -- would drop the selected action or fire a different button on release.
 local m=self.uxModal
 if m and m.guidePage then self.uxModalText:SetText(self:GuideText(m.guidePage)) end
 if self.uxModal and self.uxModal.kind=='vendor' then vendorHints(self) end
 local _,_,help=self:ControllerHelp()
 self.uxFooter:SetText(self:PadHints() and 'D-pad to move     '..help or 'Click to select     Esc to go back')
 if self.uxPicker and self.uxModal and self.uxModal.kind=='picker' then self:PickerHelp() end
 -- Leave diagnostics, capture prompts and unsaved-change warnings intact.
 if not self.uxModal and self.uxControls and self.uxHint and self.voiceInfo:GetText()==self.uxHint then
  self.uxHint=self:ShortcutHint(self.uxControls[self.uxIndex])
  self.voiceInfo:SetText(self.uxHint)
 end
end
function P:UXHighlight()
 local controls=self.uxModal and self.uxModal.controls or self.uxControls
 local selected=self.uxModal and self.uxModal.index or self.uxIndex
 local appearance=self.pendingAppearance
 if self.uxPicker and self.uxPicker.themes and controls[selected] then
  local entry=self.uxPicker.entries[controls[selected].uxPickIndex]
  if entry then
   appearance=copy(appearance);appearance.theme=entry.value
  end
 end
 if self.PaintStudio and appearance then
  local panel=self.optionsFrame
  if panel and panel.padchatFit and panel.pcFitTheme~=appearance.theme then
   panel.padchatFit(appearance.theme)
   self:ArrangeNotices()
  end
  self:PaintStudio(appearance)
 end
 for i,b in ipairs(controls or {}) do
  local on=i==selected;local active=b==self['uxTab'..(self.uxPage or '')]
  local chosen=b.uxPickIndex and self.uxPicker and self.uxPicker.entries[b.uxPickIndex].value==self.uxPicker.current
  if b.bindingRow then
   b.emptyChoice=b.text:GetText()=='None' or b.text:GetText()=='Unassigned'
  end
  if self.PaintKey then self:PaintKey(b,on,active or chosen or b==self.voiceSave and self:UXDirty(),appearance)
  elseif on then
   b.fill:SetColorTexture(1,.78,.32,1);b.text:SetTextColor(.09,.06,.01)
  elseif active or b==self.voiceSave and self:UXDirty() then
   b.fill:SetColorTexture(.035,.31,.30,1);b.text:SetTextColor(.94,1,.98)
  else
   b.fill:SetColorTexture(.115,.165,.235,1);b.text:SetTextColor(.96,.96,.92)
  end
  if chosen and b.currentLabel then
   if on and appearance.theme=='Contrast' then b.currentLabel:SetTextColor(.05,.05,.05) else b.currentLabel:SetTextColor(.8,1,.95) end
  end
  if b.uxStripe then b.uxStripe:SetColorTexture(.36,.94,.84,active and 1 or 0) end
 end
 if self.uxModal and self.uxModal.kind=='vendor' then vendorHints(self) end
 if not self.uxModal and self.voiceInfo and self.pendingOptions and self.uxHint then
  if self.voiceInfo:GetText()==self.uxHint then
   self.uxHint=self:ShortcutHint(controls[selected]);self.voiceInfo:SetText(self.uxHint)
  end
 end
end
-- These are the fields in PCV3 and PCA1 consumed by the Windows helper.
-- Theme and effects apply in-game now. The overlay picks them up at the
-- next normal SavedVariables flush, without interrupting play to sync art.
local companionKeys={'voiceControllerDevice','kind','key','mods','mic','enabled','startup','pad','padMod','review','vocabulary','correctChat','wowDirect'}
local voiceBindings={'kind','key','keyName','mods','enabled','pad','padMod'}
local function changingBindings(p)
 return not same(p.pendingOptions,p.db.bindings,openingKeys) or not same(p.pendingVoice,p.db.voiceOptions,voiceBindings)
end
local overlayKeys={'size','position','meter','sound'}
function P:VoiceSyncNeeded()
 return self.db.voiceGuideStep==3 or self.pendingVoice and
  (not same(self.pendingVoice,self.db.voiceOptions,companionKeys) or not same(self.pendingAppearance,self:AppearanceSettings(),overlayKeys))
end
function P:UXDirty()
 return self.pendingOptions and (not same(self.pendingOptions,self.db.bindings,openingKeys) or not same(self.pendingVoice,self.db.voiceOptions,voiceKeys) or not same(self.pendingAppearance,self:AppearanceSettings(),appearanceKeys)) or false
end
function P:UXRefresh()
 if not self.pendingOptions then return end
 local o,v,a=self.pendingOptions,self.pendingVoice,self.pendingAppearance
 local mode=self:ControllerBindingMode()
 showBinding(self.optionKey,o.keyboard=='NONE' and 'Unassigned' or o.keyboard)
 showBinding(self.voiceKey,self:VoiceBindingKey(v))
 showBinding(self.channelKey,o.channelKey=='NONE' and 'Unassigned' or o.channelKey)
 self.optionButton.text:SetText(deviceLabel(openNames[o.button] or o.button,mode))
 self.voicePad.text:SetText(deviceLabel(v.pad=='SHARE' and 'Share / Back' or padNames[v.pad] or v.pad,mode))
 self.channelButton.text:SetText(deviceLabel(openNames[o.channelButton] or 'None',mode))
 self.optionModifier.text:SetText(deviceLabel(openNames[o.modifier] or 'None',mode))
 self.voicePadMod.text:SetText(deviceLabel(padNames[v.padMod] or 'None',mode))
 self.channelModifier.text:SetText(deviceLabel(openNames[o.channelModifier] or 'None',mode))
 self.voiceDevice.text:SetText('Voice controller: '..(deviceNames[v.voiceControllerDevice] or 'Auto'))
 self.channelMode.text:SetText('Tap PTT to change channel: '..(o.separateChannel and 'Off' or 'On'))
 if self.uxPage=='Controls' then self.bindingLabels:Show() else self.bindingLabels:Hide() end
 local mic=v.mic=='@windows-default' and 'Windows default' or v.mic=='' and 'Companion default' or deviceText(v.mic)
 showDevice(self.voiceMic.text,'Mic   /   '..mic,self.voiceMic.optionRect.w-22)
 self.voiceEnabled.text:SetText('Voice   '..(v.enabled and 'On' or 'Off'));self.voiceStartup.text:SetText('Windows startup   '..(v.startup=='KEEP' and 'Unchanged' or v.startup=='ON' and 'On' or 'Off'))
 self.voiceReview.text:SetText('Sending: '..(v.draftFirst and 'Draft + Send' or v.review and 'Review first' or 'On release'))
 self.quickSize.text:SetText('Interface size   '..math.floor(a.keyboardSize*100+.5)..'%')
 self.quickDelivery.text:SetText(self.voiceReview.text:GetText())
 local class=self.classStyles and self.classStyles[a.theme]
 self.themeChoice.text:SetText('Theme  '..(class and class.name or a.theme))
 local rows=P.RecipeRows(a.keyboardSize,UIParent.GetHeight and UIParent:GetHeight())
 self.keyScale.text:SetText('UI size  '..math.floor(a.keyboardSize*100+.5)..'%'..(a.keyboardSize==1.3 and '  TV mode' or '')..'   /   '..rows..' recipes')
 if self.optionsFrame and self.optionsFrame.padchatFit and self.lastPanelSize~=a.keyboardSize then
  self.lastPanelSize=a.keyboardSize;self.optionsFrame.padchatFit()
  self:ArrangeNotices()
 end
 self.appearanceSize.text:SetText('Text size: '..a.size);self.appearancePosition.text:SetText('Position: '..a.position)
 self.appearanceMeter.text:SetText('Mic meter: '..(a.meter and 'On' or 'Off'));self.appearanceSound.text:SetText('Ready sound: '..(a.sound and 'On' or 'Off'))
 self.autoSearch.text:SetText('Auction keyboard: '..(self:AuctionSearchOnClick() and 'On Search' or 'Manual'))
 self.nativeNav.text:SetText('WoW D-pad guides: '..(self.db.navPausedAfterBlock and 'Paused' or self.db.nativeNavOff and 'Off' or self.navFault and 'Paused' or self.navUnavailable and 'Unavailable' or 'On'))
 local dirty=self:UXDirty()
 self.uxDirtyLabel:SetText(dirty and 'Unsaved changes' or 'Settings saved')
 self.voiceSave.text:SetText((dirty or self.db.voiceGuideStep==3) and 'Save' or 'Saved')
 self:SettingsInputHints()
 if dirty then self.uxDirtyLabel:SetTextColor(1,.8,.37) else self.uxDirtyLabel:SetTextColor(.47,.94,.86) end
 local saved=self.db.voiceOptions
 local combo=deviceLabel(padNames[saved.pad] or 'None',mode)
 if saved.padMod and saved.padMod~='NONE' then combo=deviceLabel(padNames[saved.padMod] or 'None',mode)..' + '..combo end
 local keys=self:VoiceBindingKey(saved)..(saved.pad~='NONE' and '   /   '..combo or '')
 if self.uxPage=='Basics' then
  local key,pad=self:OpeningLabels()
  local shortcut=pad and key and (pad..'   or   '..key) or pad or key or '/pc'
  self.uxActiveVoice:SetText('Open PadChat    '..shortcut)
  if tooWide(self.uxActiveVoice,366) then
   local second=key and key:gsub(' %+ ','+') or shortcut
   self.uxActiveVoice:SetText('Open PadChat'..(key and pad and '    '..pad or '')..'\n'..second)
  end
 else
  self.uxActiveVoice:SetText(saved.enabled and 'Saved PTT    '..keys or 'Voice off')
 end
 local step=self.db.voiceGuideStep
 self.voiceGuide.text:SetText(step and ('Setup '..step..'/4'..(step<3 and '   Next' or step==3 and '   Go to Save' or '   Go to test')) or self.db.voiceGuideComplete and 'Setup complete / restart' or 'Guided setup')
 self.quickSetup.text:SetText(step and 'Resume voice setup    '..step..' / 4' or 'Guided voice setup')
 local n,total=self:HintBudget(v.vocabulary)
 self.autoHints.text:SetText('Automatic WoW hints: '..(v.autoHints~=false and 'On' or 'Off'))
 self.voiceHints.text:SetText('Spelling hints   /   '..(total==0 and 'Built-in' or n..' of '..total..' fit'))
 self.voiceDictionary.text:SetText('WoW dictionary   /   '..(v.wowWords=='off' and 'Off' or v.wowWords=='suggest' and 'Suggest only' or 'Fix drafts'))
 for _,title in ipairs(self.uxSections) do
  if title.uxPage==self.uxPage then title:Show() else title:Hide() end
 end
 if self.uxPage=='Appearance' then
  self.uxSample:Show()
  self.batteryChoice.text:SetText('Battery icon: '..a.battery)
  self.batteryStatus:SetText('Controller: '..(self.batteryLabel or 'No controller'))
  self.uxSampleText:SetFont('Fonts\\FRIZQT__.TTF',a.size,'OUTLINE')
  self.uxSampleText:SetText('Ready to speak')
  local horde,alliance=a.theme=='Horde',a.theme=='Alliance'
  local r,g,b=horde and 1 or alliance and .43 or a.theme=='Warcraft' and 1 or .32,horde and .48 or alliance and .79 or a.theme=='Warcraft' and .78 or .94,horde and .19 or alliance and 1 or a.theme=='Warcraft' and .37 or .83
 if self.classStyles and self.classStyles[a.theme] then r,g,b=unpack(self.classStyles[a.theme].color) end
  for i,bar in ipairs(self.uxSampleBars) do
   if a.meter then bar:SetColorTexture(r,g,b,i<=13 and 1 or .24);bar:Show() else bar:Hide() end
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
 -- A pooled button must not retain a private message via its callback.
 if self.uxModalText then self.uxModalText:SetText('') end
 for _,button in ipairs(self.uxModalPool or {}) do
  button.uxAction=nil
  if button.uxPress then button.uxPress=false end
 end
 if self.vendorPanel then self.vendorPanel:Hide() end
 if self.moveOutline then self.moveOutline:Hide() end
 if self.sizeSlider then self.sizeSlider:Hide() end
 if self.reportBox then self.reportBox:ClearFocus();self.reportBox:Hide() end
 if self.testingButtons then self.testingButtons=nil;self.uxModalFrame:SetScript('OnUpdate',nil) end
 self.uxModal=nil;self.uxPicker=nil;if self.uxModalFrame then self.uxModalFrame:Hide() end;self:UXHighlight()
end
local moveTargets={
 {value='chat',label='Chat and keyboard',w=780,h=540},
 {value='market',label='Auction House and Recipes',w=P.recipeWidth,h=636},
 {value='settings',label='Settings',w=780,h=550},
 {value='bank',label='Bank helper',w=350,h=232},
 {value='wheel',label='Selection wheel',w=P.wheelWidth,h=P.wheelHeight},
 {value='reset',label='Restore all window positions'}
}
function P:ResetWindows()
 if InCombatLockdown() or not self.db then return end
 self.db.windowPositions=nil
 self:RefitPanels()
 if self.bankCard then self.bankDrawn=nil end
 if self.optionsFrame and self.optionsFrame:IsShown() then self.voiceInfo:SetText('Window positions restored.')
 else self:Print('Window positions restored.') end
end
function P:DrawMovePreview()
 local m=self.uxModal
 if not m or m.kind~='move' or InCombatLockdown() then return end
 local t=m.target
 local w,h=UIParent:GetWidth(),UIParent:GetHeight()
 local a=self.pendingAppearance or self:AppearanceSettings()
 local size=a.keyboardSize or 1
 local height=t.value=='market' and 300+P.recipeStripHeight-P.recipeHeaderSaving+48*P.RecipeRows(size,h) or t.h
 local fitWidth=t.value=='wheel' and 780 or t.w
 local fitHeight=t.value=='wheel' and 540 or height
 local key=t.value=='wheel' and 'chat' or t.value
 local s=self:WindowFit(key,fitWidth,fitHeight,w,h,t.value=='bank' and 1 or size,a.theme)
 local f=self.moveOutline
 if not f then
  f=self.NewFrame('Frame',nil,UIParent);self.moveOutline=f
  f:EnableMouse(false);f:SetFrameStrata('TOOLTIP')
  local fill=f:CreateTexture(nil,'BACKGROUND');fill:SetAllPoints();fill:SetColorTexture(.04,.17,.23,.27)
  for _,edge in ipairs({'TOP','BOTTOM','LEFT','RIGHT'}) do
   local line=f:CreateTexture(nil,'BORDER');line:SetColorTexture(1,.81,.29,1);line:SetPoint(edge)
   if edge=='TOP' or edge=='BOTTOM' then line:SetPoint(edge..'LEFT');line:SetPoint(edge..'RIGHT');line:SetHeight(4)
   else line:SetPoint('TOP'..edge);line:SetPoint('BOTTOM'..edge);line:SetWidth(4) end
  end
  local bar=f:CreateTexture(nil,'ARTWORK');bar:SetPoint('TOPLEFT',4,-4);bar:SetPoint('TOPRIGHT',-4,-4);bar:SetHeight(42);bar:SetColorTexture(.09,.06,.03,.97)
  f.title=label(f,'',6,-6,230,38,16);f.title:SetJustifyH('CENTER')
 end
 local width=t.w
 if t.value=='market' then width,s=self:MarketSize(true,w,h,height,size,a.theme,true) end
 f.title:SetSize(width-12,38);f.title:SetText(t.label)
 f:SetScale(s);f:SetSize(width,height)
 self:PositionWindow(f,t.value,width,height,s,m.pos,a.theme);f:Show()
 local sony=self:ControllerBindingMode()=='sony'
 self.uxModalText:SetText('D-pad to move the gold outline\n'..(sony and 'Cross to save     Circle to cancel' or 'A to save     B to cancel')..
  '\n\nAcross '..math.floor(m.pos.x*100+.5)..'%     Down '..math.floor(m.pos.y*100+.5)..'%\n\n'..(t.value=='wheel' and 'Drag the centre of any selection wheel with your mouse.' or 'You can also drag a window by its title with the mouse.'))
end
function P:ChooseWindow()
 self:UXPick('Move windows',moveTargets,nil,function(key)
  if key=='reset' then
   self:UXDialog('Restore positions?','Return every PadChat window to its usual position. Your shortcuts and UI size will stay the same.',{
    {'Restore',function() self:ResetWindows() end},{'Cancel',function() end}},2)
   return
  end
  local target
  for _,row in ipairs(moveTargets) do if row.value==key then target=row end end
  local prev=self:WindowPosition(key)
  local pos=prev and copy(prev) or {x=key=='bank' and 1 or .5,y=.5}
  local function save()
   self:SavePosition(key,pos);self:RefitPanels()
   if key=='bank' then self.bankDrawn=nil end
   self.voiceInfo:SetText(target.label..' position saved.')
  end
  self:UXDialog('Move '..target.label,'',{{'Save position',save},{'Cancel',function() end}},1)
  local m=self.uxModal
  m.kind='move';m.target=target;m.pos=pos
  self:DrawMovePreview()
 end)
end
function P:UXModalButton(index,title,x,y,w,fn)
 self.uxModalPool=self.uxModalPool or {}
 local b=self.uxModalPool[index]
 if not b then
  b=self:UXButton(self.uxModalFrame,title,x,y,w,function(control)
   if self.uxModal and self.uxModalFrame:IsShown() and control:IsShown() and control.uxAction then control.uxAction() end
  end)
  self.uxModalPool[index]=b
 end
 b.uxAction=fn;b.uxPickIndex=nil;b:ClearAllPoints();b:SetPoint('TOPLEFT',x,y);b:SetSize(w,38);b.optionRect={x=x,y=-y,w=w};b.text:SetText(title);b.text:SetSize(w-22,34);b:Show()
 if b.currentLabel then b.currentLabel:Hide() end
 return b
end
function P:WelcomeController()
 self:UXFocus(self.quickBind)
 self:UXDialog('Set up your controller',
  'Choose how to open PadChat. You can use one button or hold a trigger or bumper first.\n\nUse the D-pad to highlight a choice. Check for conflicts before you save. You can chat without a microphone.\n\nTo change this later, open Basics > Controller buttons > Open PadChat.',{
   {'Set buttons',function() self:PickControllerPair('open') end},
   {'Quick guide',function() self:QuickGuide() end},
   {'Test buttons',function() self:TestControllerButtons() end},
   {'Later',function() self:UXClose() end}},1)
end
local lessons={'Send your first message','Plan a craft','Check a vendor deal','Check what sold'}
function P:GuideText(i)
 local controller=self:PadHints()
 local mode=self:ControllerBindingMode()
 local function button(id) return deviceLabel(openNames[id],mode) end
 if i==1 then
  local key,pad,modifier=self:OpeningLabels()
  if not controller then
   local open=key and 'Press '..key..' or right-click the PadChat minimap icon.' or 'Right-click the PadChat minimap icon or type /pc.'
   return open..' Click the message box to type. Enter finishes editing and leaves the draft open.\n\nClick the channel above the draft or type /pc wheel in WoW chat. Choose Whisper to find a player or Reply for the last sender.\n\nCheck the name before you click Send. Esc backs out.'
  end
  local open=pad and 'Open PadChat with '..pad..'.' or 'Choose Set buttons to pick a keyboard shortcut. Save it before you start.'
  local wheel=modifier and 'Hold both buttons from gameplay to open Channels.' or 'On the PadChat keyboard, hold '..button('PADLSHOULDER')..' for Channels.'
  if self:TapForWheel() then
   open='Tap '..pad..' for the wheel.'
   wheel='Hold for 0.4 seconds to open the keyboard.'
  end
  local aim=self.pendingAppearance.releaseWheel and 'Aim the right stick and let it return to centre.' or 'Aim the right stick and press '..button('PAD1')..'.'
  return open..' '..wheel..'\n\n'..aim..' Choose Reply to draft a message to the last whisper sender.\n\nOn the wheel, '..button('PAD3')..' opens Inbox and '..button('PAD4')..' opens Recent. Check the name before you choose Send.'
 elseif i==2 then
  local start=controller and 'On the chat wheel press '..button('PADRSHOULDER')..' for Recipe Plans.' or 'Click Recipe Plans on the chat wheel or type /pc plan.'
  return 'Open your profession once to learn recipes. '..start..'\n\nSave a craft count. At the Auction House, Recipes > Shopping List combines all plans. Missing Materials shows what to buy. Pickups shows bank and mail supplies.\n\nBuying or crafting keeps the plan. In Planned Crafts, save 0 to remove it.'
 elseif i==3 then
  local refresh=controller and 'Move left once to Flips. Press '..button('PAD4')..' to refresh.' or 'Click Flips, then Refresh.'
  return 'At the Auction House, open PadChat and choose Sales. '..refresh..'\n\nBase is the normal pack price. Seen is the price from your visit. An asking price does not guarantee a sale.\n\nIn Basics > Vendor alerts, try a new range or profit limit. The preview explains whether a nearby shop qualifies before you save.'
 end
 return 'Open your mailbox before collecting auction gold. Sales shows paid invoices. Review repeats lets you check older entries. Purchases includes matched vendor purchases.\n\nOverview separates money received, known costs and lost deposits. A sale without a cost counts towards proceeds. Select it in Sales to enter the total. Reopen it to undo your last cost edit.\n\nIf WoW blocks an action, finish any transaction safely and check Basics > Recovery.'
end
function P:QuickGuide(page)
 local i=page or 1
 local actions={}
 if i>1 then actions[#actions+1]={'Previous',function() self:QuickGuide(i-1) end} end
 if i<#lessons then actions[#actions+1]={'Next',function() self:QuickGuide(i+1) end} end
 local nextStep=#actions
 if i==1 then
  if not self:ControllerOpenBinding() then
   actions[#actions+1]={'Set buttons',function() self:PickControllerPair('open') end}
  end
  actions[#actions+1]={'Voice help',function()
   self:UXDialog('Try voice typing',
    'Voice is optional. The Windows companion runs speech recognition on your PC.\n\nChoose Guided voice setup on Basics to check your microphone and push-to-talk shortcut. Start with Voice > Test mic. Wait for READY, speak and release. The test sends nothing.\n\nFor a whisper, choose Draft + Send and check the recipient before sending. Clipboard history can retain dictated text.',{
     {'Back to guide',function() self:QuickGuide() end},
     {'Voice settings',function() self:UXSetPage('Voice');self:UXFocus(self.quickTest) end}},1)
  end}
 end
 actions[#actions+1]={'Done',function() end}
 self:UXDialog(i..' / '..#lessons..'     '..lessons[i],self:GuideText(i),actions,i==#lessons and #actions or nextStep)
 self.uxModal.guidePage=i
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
-- Preview inside a fixed modal. Moving the parent during a drag moves the
-- slider out from under the pointer. Only Use size changes pending settings.
P.uiSizes={.8,.9,1,1.15,1.3}
local sizeNames={'Small','Compact','Normal','Large','TV mode'}
local function sizePercent(size) return math.floor(size*100+.5)..'%' end
function P:PreviewSize(step)
 local m=self.uxModal
 if not m or m.kind~='size' or InCombatLockdown() then return end
 step=math.max(1,math.min(#self.uiSizes,math.floor(step+.5)))
 local size=self.uiSizes[step]
 local n=P.RecipeRows(size,UIParent.GetHeight and UIParent:GetHeight())
 local bar=self.sizeSlider
 m.step=step
 bar.title:SetText(sizeNames[step]..'   '..sizePercent(size))
 bar.count:SetText(n..' recipes, '..(n-2)..' ingredients visible at once')
 local parentScale=self.optionsFrame.GetScale and self.optionsFrame:GetScale() or 1
 bar.sample:SetFont('Fonts\\FRIZQT__.TTF',math.floor(17*size/parentScale+.5),'OUTLINE')
 bar.fill:SetSize(math.max(1,(step-1)*145),6)
 for i,tick in ipairs(bar.ticks) do
  if step==i then tick:SetTextColor(1,.82,.33) else tick:SetTextColor(.82,.86,.92) end
 end
end
function P:ChooseUISize()
 local step=3
 for i,size in ipairs(self.uiSizes) do if size==self.pendingAppearance.keyboardSize then step=i end end
 local bar=self.sizeSlider
 if not bar then
  bar=self.NewFrame('Slider',nil,self.uxModalFrame)
  self.sizeSlider=bar
  bar:SetSize(600,44);bar:SetPoint('TOPLEFT',90,-181);bar:EnableMouse(true)
  bar:SetOrientation('HORIZONTAL');bar:SetMinMaxValues(1,#self.uiSizes);bar:SetValueStep(1)
  if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
  local function block(layer,x,y,w,h,r,g,b)
   local part=bar:CreateTexture(nil,layer)
   part:SetPoint('TOPLEFT',x,-y);part:SetSize(w,h);part:SetColorTexture(r,g,b,1)
   return part
  end
  block('BACKGROUND',8,17,584,10,.46,.33,.17)
  block('BORDER',10,19,580,6,.055,.09,.15)
  bar.fill=block('ARTWORK',10,19,1,6,.93,.64,.16)
  local function centred(text,x,y,w,h,font)
   local line=label(bar,text,x,y,w,h,font)
   line:SetJustifyH('CENTER');line:SetJustifyV('MIDDLE')
   return line
  end
  bar.title=centred('',0,62,600,36,23)
  bar.ticks={}
  for i,size in ipairs(self.uiSizes) do
   local x=10+(i-1)*145
   block('ARTWORK',x-2,13,4,18,.95,.8,.48)
   bar.ticks[i]=centred(sizePercent(size),x-46,-46,92,28,17)
  end
  local thumb=bar:CreateTexture(nil,'OVERLAY')
  thumb:SetSize(20,32);thumb:SetColorTexture(1,.8,.33,1)
  bar:SetThumbTexture(thumb)
  bar.count=centred('',0,-101,600,30,18)
  bar.sample=centred('Elixir of Greater Strength',0,-146,600,44,17)
  bar.sample:SetTextColor(.8,.93,1)
  bar:SetScript('OnValueChanged',function(_,value)
   self:PreviewSize(value)
   if self.uxModal and self.uxModal.kind=='size' and self.uxModal.index~=1 then
    self.uxModal.index=1;self:UXHighlight()
   end
  end)
 end
 local m
 local ps=self:ControllerBindingMode()=='sony'
 self:UXDialog('PadChat UI size','Left / Right   Adjust      '..(ps and 'Cross   Use size      Circle   Cancel' or 'A   Use size      B   Cancel'),{
  {'Use size',function()
   self.pendingAppearance.keyboardSize=self.uiSizes[m.step]
   self:UXRefresh()
  end},
  {'Cancel',function() end}
 },1)
 m=self.uxModal;m.kind='size'
 bar:Show();bar:SetValue(step);self:PreviewSize(step)
end
function P:UXPick(title,entries,current,apply)
 if #entries==0 then self.voiceInfo:SetText('No choices are available. Your saved selection is kept.');return end
 self:UXDismissModal();self.uxPicker={entries=entries,current=current,apply=apply,title=title,selected=1}
 for i,e in ipairs(entries) do if e.value==current then self.uxPicker.selected=i;break end end
 self:UXDrawPicker()
end
function P:PickerHelp()
 local p=self.uxPicker
 local pages=math.ceil(#p.entries/6)
 local page=math.floor((p.selected-1)/6)+1
 local pad=self:PadHints()
 local help=pad and ('Up / down to move     '..(self:ControllerBindingMode()=='sony' and 'Cross to select     Circle to cancel' or 'A to select     B to cancel')) or 'Click a choice     Esc to cancel'
 local turn=pad and 'Left / right to change page' or self.uxModalFrame.EnableMouseWheel and 'Scroll or click Next / Previous' or 'Click Next / Previous'
 self.uxModalText:SetText(help..(pages>1 and ('\nPage '..page..' of '..pages..'     '..turn) or ''))
end
function P:UXDrawPicker()
 local p=self.uxPicker;local page=math.floor((p.selected-1)/6);local first=page*6+1
 self.uxModalTitle:SetText(p.title)
 local pages=math.ceil(#p.entries/6)
 self:PickerHelp()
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
  if entry.mic then showDevice(b.text,entry.label,entry.value==p.current and 575 or 678) end
  controls[#controls+1]=b;self.uxModalButtons[#self.uxModalButtons+1]=b;b.uxPickIndex=ix
 end
 -- Mouse users need the same pages as D-pad users. Keep the two
 -- navigation controls separate from the six pooled rows and Cancel.
 if pages>1 then
  local function pageButton(name,title,x,direction)
   local b=self[name]
   if not b then
    b=self:UXButton(self.uxModalFrame,title,x,-410,224,function() self:UXAction(direction) end)
    self[name]=b
   end
   b:Show();self.uxModalButtons[#self.uxModalButtons+1]=b
  end
  if page>0 then pageButton('uxPreviousPage','< Previous',30,'left') end
  if page+1<pages then pageButton('uxNextPage','Next >',267,'right') end
 end
 local cancel=self:UXModalButton(#controls+1,'Cancel',530,-410,200,function() self:UXAction('close') end)
 controls[#controls+1]=cancel;self.uxModalButtons[#self.uxModalButtons+1]=cancel
 self.uxModal={kind='picker',controls=controls,index=p.selected-first+1};self.uxModalFrame:Show();self:UXHighlight()
end
function P:UXPickField(title,list,object,field,names)
 local items=choices(list,names)
 if field=='theme' and self.classStyles then
  for _,item in ipairs(items) do
   local class=self.classStyles[item.value]
   if class then item.label=class.label end
  end
 end
 if names==padNames or names==openNames then
  local mode=self:ControllerBindingMode()
  for _,item in ipairs(items) do item.label=deviceLabel(item.label,mode) end
 end
 self:UXPick(title,items,object[field],function(value) self.comboFeedback=nil;object[field]=value
  if field=='button' and (value=='AUTO' or value=='NONE') then object.modifier='NONE' end
  if field=='channelButton' and value=='NONE' then object.channelModifier='NONE' end
  if field=='pad' and value=='NONE' then object.padMod='NONE' end
  self.voiceConflictAccepted=nil;self.uxAcceptWarnings=nil
 end)
end
-- Both halves are staged together. Cancelling either step leaves the
-- original pending pair, the live bindings and the helper record alone.
local comboRows={
 voice={'Push to talk','pad','padMod'},
 open={'Open PadChat','button','modifier'},
 channel={'Cycle chat channel','channelButton','channelModifier'}
}
local function comboLabel(name,mode)
 if name=='RSTICK' or name=='PADRSTICK' then return mode=='sony' and 'R3' or 'R3 / right stick click' end
 if name=='LSTICK' or name=='PADLSTICK' then return mode=='sony' and 'L3' or 'L3 / left stick click' end
 return deviceLabel(padNames[name] or openNames[name] or name,mode)
end
function P:StageControllerPair(action,held,primary)
 local row=comboRows[action]
 local v,o=copy(self.pendingVoice),copy(self.pendingOptions)
 local target=action=='voice' and v or o
 target[row[2]],target[row[3]]=primary,held
 local problem=self:VoiceShortcutProblem(v,o)
 if problem then
  self:UXDialog('Shortcut unavailable',problem..' Your previous choice was kept.',{
   {'Try again',function() self:PickControllerPair(action) end},{'Back',function() end}})
  return
 end
 local live=action=='voice' and self.pendingVoice or self.pendingOptions
 live[row[2]],live[row[3]]=primary,held
 self.voiceConflictAccepted=nil;self.uxAcceptWarnings=nil
 local mode=self:ControllerBindingMode()
 local summary=(held=='NONE' and '' or 'Hold '..comboLabel(held,mode)..', then ')..'press '..comboLabel(primary,mode)
 self.uxHint=row[1]..'    '..summary..'.  Save to apply.'
 if action=='voice' and held=='LTRIGGER' and primary=='RSTICK' then
  self.uxHint=self.uxHint..' WoW may ping in combat. Choose another combination if needed.'
 end
 if action=='voice' and not v.enabled then self.uxHint=self.uxHint..' Voice is off. Enable it on the Voice tab.' end
 self.comboFeedback=self.uxHint;self:UXRefresh();self.voiceInfo:SetText(self.uxHint)
end
function P:PickControllerPair(action)
 local row=comboRows[action]
 local voice=action=='voice'
 local settings=voice and self.pendingVoice or self.pendingOptions
 local mode=self:ControllerBindingMode()
 local holds={{value='NONE',label='Single button'}}
 for _,token in ipairs({'LTRIGGER','RTRIGGER','LSHOULDER','RSHOULDER'}) do
  local key=voice and token or 'PAD'..token
  holds[#holds+1]={value=key,label='Hold '..comboLabel(key,mode)}
 end
 self:UXPick(row[1]..'   /   Hold first',holds,settings[row[3]],function(held)
  local buttons=voice and self.voiceButtonChoices or self.channelButtonChoices
  local entries={}
  for _,key in ipairs(buttons) do
   if key~='NONE' and key~=held then
    entries[#entries+1]={value=key,label=comboLabel(key,mode)}
   end
  end
  local prefix=held=='NONE' and 'Button' or comboLabel(held,mode)..' + ...'
  self:UXPick(row[1]..'   /   '..prefix,entries,settings[row[2]],function(primary)
   self:StageControllerPair(action,held,primary)
  end)
 end)
end
function P:ControllerSetup()
 self:UXPick('Bind controller',{
  {value='preset',label='Push to talk    L2 + R3   /   LT + right stick click'},
  {value='voice',label='Custom push to talk'},
  {value='open',label='Open PadChat'},
  {value='channel',label='Cycle chat channel'}
 },nil,function(action)
  if action=='preset' then self:StageControllerPair('voice','LTRIGGER','RSTICK')
  else self:PickControllerPair(action) end
 end)
end
function P:UXSave()
 if InCombatLockdown() then return false end
 local o,v=self.pendingOptions,self.pendingVoice
 local bindingsChanged=not same(o,self.db.bindings,openingKeys)
 local sync=self:VoiceSyncNeeded()
 local finishGuide=self.db.voiceGuideStep==3 and sync
 local rebind=changingBindings(self)
 local voiceChanged=not same(v,self.db.voiceOptions,voiceKeys) or finishGuide
 if voiceChanged or bindingsChanged then
  local problem=self:VoiceShortcutProblem(v,o);if problem then self.voiceInfo:SetText(problem);return false end
  local ok,why=self:ValidVoiceWords(v.vocabulary or '');if not ok then self.voiceInfo:SetText(why);return false end
  local old=self.db.bindings;self.db.bindings=copy(o)
  if voiceChanged then
   local saved,reason=self:SaveVoiceOptions(v,not rebind)
   if not saved then self.db.bindings=old;self.voiceInfo:SetText(reason);return false end
  end
 end
 self.db.appearance=copy(self.pendingAppearance)
 if self.UpdateBattery then self:UpdateBattery() end
 local a=self.db.appearance;self.db.appearanceWire=table.concat({'PCA1',a.size,a.position,a.meter and '1' or '0',a.sound and '1' or '0'},';')
 if sync then self.voiceAwaitingSync=true end
 if finishGuide then self.db.voiceGuideStep=4 end
 self:SyncTheme()
 if rebind then self:ApplyOpenBindings() end
 return true
end
function P:UXSaveReload(accepted,after)
 if InCombatLockdown() then return end
 local sync=self:VoiceSyncNeeded()
 if not sync and not self:UXDirty() then return end
 -- Only changing the actual shortcuts writes override bindings.
 local updateInputs=changingBindings(self)
 local blocked=updateInputs and self:ReloadBlockReason()
 if blocked then
  self.voiceInfo:SetText('Close other windows and release the controls before saving shortcuts. Your choices are still here.')
  return
 end
 if updateInputs then
  local problem=self:VoiceShortcutProblem(self.pendingVoice,self.pendingOptions)
  if problem then self.voiceInfo:SetText(problem);return end
  local v=self.pendingVoice;local warning=self:VoiceBindingWarnings(v)
  local saved=self.db.bindings;self.db.bindings=self.pendingOptions;local openWarning=self:BindingWarning();self.db.bindings=saved
  if openWarning~='No existing binding conflicts detected.' then warning=warning..'\n'..openWarning end
  if warning:match('%S') and accepted~=warning then
   self:UXDialog('Binding notice',warning,{{'Accept & save',function() self:UXSaveReload(warning,after) end},{'Stay',function() end}});return
  end
 end
 self.uxAcceptWarnings=nil
 if not self:UXSave() then return end
 self:UXRefresh()
 if after then after()
 else
  self.uxHint=self.voiceAwaitingSync and 'Saved in WoW. Windows reads voice settings on reload or logout. To sync now, use Basics > Recovery > Reload UI.' or 'Settings applied.'
  self.voiceInfo:SetText(self.uxHint)
 end
end
function P:UXLeave(after)
 if not self:UXDirty() then after();return end
 local sync=self:VoiceSyncNeeded()
 self:UXDialog('Keep your changes?',sync and 'Save in WoW now. Windows reads voice settings on your next reload or logout.' or 'Save applies your choices now. Discard keeps your previous settings.',{
  {'Save',function() self:UXSaveReload(nil,after) end},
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
 self.comboFeedback=nil
 self.uxPage=page;self.uxIndex=({Controls=1,Voice=2,Appearance=3,Help=4,Basics=5})[page] or 1;self.uxAnchor=nil;self.voiceRecoveryRequested=nil;self:UXDismissModal();self:UXRefresh()
 self.uxTitle:SetText('PadChat   /   Settings')
 local summaries={
  Basics=self.db.navPausedAfterBlock and 'WoW D-pad guides paused after a warning. Choose Recovery for details.' or 'New to PadChat? Choose Quick guide. Use Interface size for larger text or Recovery after a warning.',
  Appearance='Choose Move windows to place panels with the D-pad. You can also drag a title with the mouse. Positions save immediately.',
  Help='Check D-pad guides, test your microphone or recover missed words.',
  Voice='Choose Test mic to practise without sending. Set your push-to-talk shortcut on the Controls tab.',
 }
 self.uxDefaultHint=summaries[page] or self:ShortcutHint(nil)
 self.voiceInfo:SetText(self.uxDefaultHint)
 self.uxHint=self.uxDefaultHint
end
function P:UXAction(action)
 if InCombatLockdown() or not self.pendingOptions or not self.optionsFrame:IsShown() then return end
 if self.voiceCapture then if action=='close' then self:EndVoiceCapture('Binding cancelled.') end return end
 if self.voiceWordsEditing then if action=='close' then self:EndVoiceWords(false) end return end
 if action=='previous' then action='left' elseif action=='next' then action='right' end
 if self.uxModal then
  if action=='close' then
   local back=self.uxPicker and self.uxPicker.onCancel
   self:UXDismissModal();if back then back() end;return
  end
  local m=self.uxModal
  if m.kind=='vendor' and self.vendorAlertFields[m.index-2] and (action=='left' or action=='right') then
   vendorStep(self,m.index,action=='left' and -1 or 1);return
  end
  if m.kind=='move' then
   if action=='activate' then
    local b=m.controls[1];b:GetScript('OnClick')(b)
   else
    local dx=action=='left' and -1 or action=='right' and 1 or 0
    local dy=action=='up' and -1 or action=='down' and 1 or 0
    m.pos.x=math.max(0,math.min(1,m.pos.x+dx*.05))
    m.pos.y=math.max(0,math.min(1,m.pos.y+dy*.05))
    self:DrawMovePreview()
   end
   return
  end
  if m.kind=='size' and action~='activate' then
   if action=='left' or action=='right' then
    self.sizeSlider:SetValue(math.max(1,math.min(#self.uiSizes,m.step+(action=='left' and -1 or 1))))
    m.index=1;self:UXHighlight()
   end
   return
  end
  if m.kind=='picker' and action~='activate' then
   local p=self.uxPicker;local delta=action=='up' and -1 or action=='down' and 1 or action=='left' and -6 or action=='right' and 6 or 0
   local nextIndex
   if math.abs(delta)==6 then nextIndex=self:PageIndex(p,p.selected,#p.entries,6,delta/6)
   else nextIndex=math.max(1,math.min(#p.entries,p.selected+delta)) end
   if nextIndex==p.selected then return end
   if math.abs(delta)==1 then p.pageSlot=nil end
   p.selected=nextIndex;self:UXDrawPicker();return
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
function P:ShowOptions(simple) self:ShowSettingsUX(simple==true and 'Basics' or 'Controls') end
function P:ShowVoiceOptions() self:ShowSettingsUX('Voice') end
-- Opening settings from a private auction keyboard must not put Cross and
-- the D-pad back on the game's override stack. Match both edges to the
-- same selection, including a held button across mouse and controller use.
local menuKeys={PADDUP='up',PADDDOWN='down',PADDLEFT='left',PADDRIGHT='right',PAD1='activate',PAD2='close'}
-- Navigation can transfer between two frames without a device change or
-- CLOSED event. Do not accept a release across a popup or ownership change.
local function settingsPanel()
 if InCombatLockdown() or P:StudioModal() or P:AuctionReturning() and not P:SettingsAfterAuction() then return end
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 local focused=mgr and mgr.isUIFocused and mgr.focusedFrame
 local nav=SmartNavigation
 local info=nav and nav.bindingActive~=false and nav.activeInfo
 local active=info and info.frame
 if issecretvalue and (issecretvalue(focused) or issecretvalue(active)) then return end
 if focused and active and focused~=active then return end
 return true,focused or active or false
end
local function privateDown(f,key)
 local pressed=P.settingsPress
 if not pressed or not menuKeys[key] or pressed[key] or InCombatLockdown() then return end
 P:NoteInput(true)
 local ok,safe,panel=pcall(settingsPanel)
 if not ok or not safe then return end
 pressed[key]={page=P.uxPage,modal=P.uxModal,index=P.uxModal and P.uxModal.index or P.uxIndex,panel=panel}
end
local function privateUp(f,key)
 local pressed=P.settingsPress
 local edge=pressed and pressed[key]
 if not edge then return end
 pressed[key]=nil
 local ok,safe,panel=pcall(settingsPanel)
 if ok and safe and panel==edge.panel and edge.page==P.uxPage and edge.modal==P.uxModal
  and edge.index==(P.uxModal and P.uxModal.index or P.uxIndex) then P:UXAction(menuKeys[key]) end
end
local function takeSettings(p)
 if p.settingsPress or p.optionBindingsActive then return true end
 if p:AuctionSettingsBusy() then
  local f=p.optionsFrame
  if not f.EnableGamePadButton or not f.IsGamePadButtonEnabled then return false end
  f:SetScript('OnGamePadButtonDown',privateDown)
  f:SetScript('OnGamePadButtonUp',privateUp)
  local ok=pcall(f.EnableGamePadButton,f,true)
  local checked,active=pcall(f.IsGamePadButtonEnabled,f)
  if not ok or not checked or not active then
   pcall(f.EnableGamePadButton,f,false)
   return false
  end
  p.settingsPress={}
 else
  if not p.optionOwner then
   p.optionOwner=p.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
   p.optionOwner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
   RegisterStateDriver(p.optionOwner,'combat','[combat] active; inactive')
  end
  p.optionBindingsActive=true
  for key,b in pairs(p.optionActions) do SetOverrideBindingClick(p.optionOwner,true,key,b:GetName(),'LeftButton') end
 end
 return true
end
-- Only remove overrides owned by a closed PadChat surface. Do not write a
-- gameplay binding or touch Blizzard's focus manager, even for a stuck Jump.
function P:ReleaseUnusedControls()
 if InCombatLockdown() then return end
 local action=GetBindingAction('PAD1',true)
 if issecretvalue and issecretvalue(action) then return end
 local target=type(action)=='string' and (action:match('^CLICK ([^:]+)') or action) or ''
 local function owns(button)
  return button and button.GetName and button:GetName()==target
 end
 local route='other'
 if self.buttons and owns(self.buttons.PAD1) or owns(self.sendButton) or owns(self.applySearchButton) then
  route='keyboard'
 elseif self.optionActions and owns(self.optionActions.PAD1) then route='settings'
 elseif self.reloadPrompt and owns(self.reloadPrompt.confirm) then route='reload'
 elseif action=='CLICK :LeftButton' or action=='CLICK :' or action=='CLICK ' then route='empty-click'
 elseif action=='CLICK InputFunctionBindingButton_PAD1:LeftButton' then route='native-ui'
 elseif action=='JUMP' then route='jump'
 elseif not action or action=='' then route='none' end
 if self.db and not self.db.detailDisabled then
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  local trace=self.db.controlReturn
  if type(trace)~='table' or #trace>12 then trace={};self.db.controlReturn=trace end
  if #trace==12 then table.remove(trace,1) end
  self.db.lastCrossRoute=route
  trace[#trace+1]={at=GetServerTime and GetServerTime() or 0,route=route,editor=not not self.open,
   settings=self.optionsFrame and self.optionsFrame:IsShown() or false,number=self:HasNumberOverride(),
   focused=not not (mgr and mgr.isUIFocused),nav=not not (SmartNavigation and SmartNavigation.bindingActive),
   pending=self:GameplayBindingsPending(),settling=not not self.auctionSettleUntil}
 end
 -- A native panel can replace Cross while a direction or Back is still
 -- routed to a closed editor. Inspect only the exact targets we own.
 local function stale(buttons)
  for key,b in pairs(buttons or {}) do
   local ok,value=pcall(GetBindingAction,key,true)
   if ok and not (issecretvalue and issecretvalue(value)) and type(value)=='string' and b.GetName then
    local name=b:GetName()
    if name and value:match('^CLICK ([^:]+)')==name then return true end
   end
  end
 end
 if not self.open and self.keyboardOwner and not self.frame:IsShown() then
  if route=='keyboard' or self.cleanupPending or stale(self.buttons)
   or stale({ESCAPE=self.closeButton,PADFORWARD=self.applySearchButton}) or stale({PADFORWARD=self.sendButton}) then
   self.keyboardBindingsActive=true
  end
  if self.keyboardBindingsActive or self.browseKeys or self.browseInput and self.browseInput:IsShown() then
   self:ReleaseKeyboardInput(true)
  end
 end
 if self.optionsFrame and not self.optionsFrame:IsShown() then
  if self.optionOwner and (self.releaseOptionsPending or self.optionBindingsActive or route=='settings' or stale(self.optionActions)) then
   if pcall(ClearOverrideBindings,self.optionOwner) then
    self.optionBindingsActive=nil;self.releaseOptionsPending=nil
   else self.releaseOptionsPending=true end
  end
  if self.settingsPress then
   self.settingsPress=nil;pcall(self.optionsFrame.EnableGamePadButton,self.optionsFrame,false)
  end
 end
 if route=='reload' and not self.reloadPrompt:IsShown() then ClearOverrideBindings(self.reloadPrompt) end
end
function P:ShowSettingsUX(page)
 if self:NativeMenuOpen() then return end
 if self.ControllerInputStable and not self:ControllerInputStable() then return end
 if self:TradeActive() or self:TransferVisible() then return end
 if self.reloadPrompt and self.reloadPrompt:IsShown() then return end
 if InCombatLockdown() then self:Print('Open Options outside combat.');return end
 if self.conflictingAddon then self:Print('Disable older keyboard add-ons first.');return end
 if self.EndNumberAdjust then self:EndNumberAdjust() end
 self:BuildSettingsUX()
 if self:AuctionSettingsBusy() and not takeSettings(self) then
  self:Print('Close the Auction House to open PadChat settings.');return
 end
 -- Settings can open during ClearFocus, SetFocus or Insert. Invalidate
 -- outstanding voice work without clearing focus or starting a new probe.
 if self.voiceChatVisit~=nil or self.directVoicePending or self.directVoiceConsumed then
  self.voiceSettingsInterrupted=true
 end
 if self.voiceField then self.voiceField.cancelled=true end
 self:Close()
 if not self.pendingOptions then self.pendingOptions=copy(self.db.bindings);self.pendingVoice=copy(self.db.voiceOptions);self.pendingAppearance=self:AppearanceSettings() end
 self.optionsFrame:Show();self:UXSetPage(page)
 self:ArrangeNotices()
 takeSettings(self)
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
 self:EndVoiceCapture('Shortcut selected. Save to apply.');self:UXRefresh()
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
 local elapsed,last,displayed=0,'None',nil
 self.uxModalFrame:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt
  if elapsed<.03 then return end
  elapsed=0
  local state=self:ReadPadState(self:ActivePadID())
  local held={}
  for _,entry in ipairs(inputNames) do
   if self:MappedButtonDown(state,entry[1]) or IsKeyDown and IsKeyDown(entry[1]) then
    held[#held+1]=entry[2]
   end
  end
  local now=#held>0 and table.concat(held,' + ') or 'None'
  if now==displayed then return end
  displayed=now
  if #held>1 then last=now end
  self.uxModalText:SetText('Held now: '..now..'\nLast combination: '..last..
   '\n\nSaved voice shortcut: '..self:VoiceControllerBindingName(self.db.voiceOptions)..
   '\nThis shows input received by WoW. Gameplay actions can differ in menus and combat.\n\nRelease the buttons and press Circle / B to exit.')
 end)
end
local marketSteps={quantity='Choosing quantity',pricing='Checking price',review='Reviewing price',
 pending='Awaiting purchase result',done='Purchase confirmed',stopped='Checkout interrupted',
 shopping='Shopping list',recipes='Recipes',results='Search results',browse='Browsing',leaving='Leaving the Auction House'}
local function warningStep(code)
 local step=marketSteps[code]
 if not step then return end
 if code=='pending' or code=='stopped' then return step..'. Check mail and gold before retrying.' end
 if code=='done' then return step..'. Collect your mail.' end
 return step
end
function P:DiagnosticReport()
 local version=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata('PadChat','Version') or 'unknown'
 local v=self.db.voiceOptions or {}
 local keys=(self.db.voiceBlockedKeys or ''):gsub('[^0-9,]',''):sub(1,40)
 return table.concat({'PadChat '..version,'Helper '..(self.helperBuild or 'unchecked'),
  'Voice '..(v.enabled and 'on' or 'off'),v.draftFirst and 'draft' or v.review and 'review' or 'direct',
  v.mic=='@windows-default' and 'default mic' or 'selected mic',
  self.tvActionFailed and 'blocked' or 'active',
  'Ctrl+Shift+F conflicts '..(keys~='' and keys or 'none'),
  not self.db.detailDisabled and self.db.lastBlockedAction and marketSteps[self.db.lastBlockedMarketStage]
   and ('Last PadChat AH warning during '..marketSteps[self.db.lastBlockedMarketStage]) or nil},' / ')
end
function P:SelectDiagnosticReport()
 if self:NativeEditorBusy() then return end
 self:UXDialog('Copy diagnostics','Press Ctrl+C to copy the selected report. It excludes messages, player and device names. Nothing is sent automatically.',{{'Close',function() end}})
 if not self.reportBox then
  local box=self.NewFrame('EditBox',nil,self.uxModalFrame)
  box:SetAutoFocus(false);box:SetFontObject(GameFontNormal);box:SetSize(680,64);box:SetPoint('TOPLEFT',40,-296)
  box:SetScript('OnEscapePressed',function() self:UXDismissModal() end)
  self.reportBox=box
 end
 local box=self.reportBox
 box:SetText(self:DiagnosticReport());box:Show()
 if self:NativeEditorBusy() then box:Hide();self:UXDismissModal();return end
 box:SetFocus();box:HighlightText()
end
-- Read-only checks. Never claim a microphone was tested at login. An
-- inbound probe proves recent contact, not that a worker is still running.
function P:CheckConnections()
 local db=self.db
 local b,v=db.bindings,db.voiceOptions
 local active,device=pcall(C_GamePad and C_GamePad.GetActiveDeviceID)
 local pad=active and not (issecretvalue and issecretvalue(device)) and device and 'Detected' or 'No active pad'
 local keys,seen={},{}
 local function check(key)
  if not key or key=='NONE' or seen[key] then return end
  seen[key]=true
  local conflicts=self:BindingConflicts(key)
  if #conflicts>0 then keys[#keys+1]=key..'  '..conflicts[1]:sub(1,38) end
 end
 local btn,mod=self:ControllerOpenBinding()
 check(b.keyboard);check(self:ControllerBindingKey(btn,mod));check(b.channelKey);check(self:ChannelBinding(b))
 if v and v.enabled then
  check(self:VoiceBindingKey(v))
  local main=self:VoicePadButton(v.pad)
  local chord=main and self:ControllerBindingKey(main,v.padMod and v.padMod~='NONE' and 'PAD'..v.padMod or nil)
  if main and not chord then keys[#keys+1]='Check held modifier in Controls' else check(chord) end
  local bridge=self:BridgeBlocked()
  if bridge then keys[#keys+1]=bridge..'  Voice shortcut in use' end
 end
 local age=self.helperContact and math.max(0,math.floor(GetTime()-self.helperContact))
 local voice=not (v and v.enabled) and 'Off' or age and ('Last reply '..age..'s ago  '..(self.helperState or '')) or 'Waiting for first PTT'
 local state=self.tvActionFailed and 'Paused' or self.auctionPaused and 'Auction input paused' or 'Active'
 local lines={'PadChat    '..state,'Controller    '..pad,'Voice    '..voice,
  'Microphone    '..(self.lastTestAt and 'Test response received' or 'Not tested this session'),
  #keys>0 and 'Check bindings in Controls' or 'No binding conflicts detected'}
 for i=1,math.min(#keys,4) do lines[#lines+1]=keys[i] end
 if #keys>4 then lines[#lines+1]='And '..(#keys-4)..' more' end
 self.connectionReport=table.concat(lines,'\n')
 self.connectionWarning=keys[1]
 return self.connectionReport
end
function P:ShowConnections()
 self:UXDialog('Connections',self:CheckConnections(),{
  {'Refresh',function() self:ShowConnections() end},
  {'Controls',function() self:UXSetPage('Controls') end},
  {'Back',function() self:ShowVoiceDiagnostics() end}})
end
local function warningBuild(build)
 if type(build)~='string' or #build>48 or not build:match('^%d[%w%.%-]+$') then return '' end
 return '  ('..(build:match('%.(ui%d+)$') or build)..')'
end
function P:ControllerStatus()
 if self.tvActionFailed then return 'PadChat paused by WoW. Reload the UI when safe.' end
 if self.auctionPaused then return 'AH controls paused. Close the Auction House to recover.' end
 return 'PadChat active'
end
local controllerActions={
 SetPreferredGamepadInteractTarget='Controller focus',
 SpellStopCasting='Back while casting',SpellStopTargeting='Back while targeting',ClearTarget='Clear target'}
local function latestController(self)
 local db=self.db
 if db.detailDisabled then return end
 -- The first controller window can open before the Auction House, and the
 -- last can close well after it. The two bounded histories share a clock.
 local latest
 for _,key in ipairs({'controllerReports','otherControllerReports'}) do
  local history=db[key]
  local r=type(history)=='table' and history[#history]
  if type(r)=='table' and type(r.at)=='number' and r.at>0 and r.at<1e11
   and type(r.owner)=='string' and #r.owner<=64 and r.owner:match('^[%w_%-]+$')
   and (not latest or r.at>latest.at or r.at==latest.at and r==self.lastControllerReport) then
   latest=r
  end
 end
 if not latest or latest.owner=='self' or latest.owner=='PadChat' then return end
 if self.lastBlockedFunction or db.lastBlockedAction then
  if type(db.lastBlockedAt)~='number' or latest.at<=db.lastBlockedAt then return end
 end
 return latest
end
local function controllerWarning(self,r)
 local owner=r.owner=='external' and 'another addon' or r.owner
 local context=r.context=='other' and 'Controller' or 'AH controller'
 local when=r==self.lastControllerReport and 'This session' or 'Previous session'
 return when..warningBuild(r.build)..'   '..context..' warning\nWoW named '..owner..'.'
end
function P:BlockSummary()
 local db=self.db
 local action=self.lastBlockedFunction or db.lastBlockedAction
 local build=db.lastBlockedBuild
 -- Before build stamps were saved on the warning, the same incident
 -- could also be in the bounded history. Never guess from login version.
 if action and not build and not db.detailDisabled and type(db.blockedHistory)=='table' and db.lastBlockedAt then
  for _,r in ipairs(db.blockedHistory) do
   if type(r)=='table' and r.at==db.lastBlockedAt and r.action==action then build=r.build;break end
  end
 end
 local line=action and ((self.lastBlockedFunction and 'This session' or 'Previous session')..warningBuild(build)..'   '..action)
  or 'No PadChat warning recorded.'
 local r=latestController(self)
 if r then
  local other=controllerWarning(self,r)
  return action and other..'\nPadChat   '..line or other
 end
 return line
end
function P:ShowBlockSteps(fromRecovery)
 local db=self.db
 local r=latestController(self)
 if r then
  local lines={controllerWarning(self,r)}
  lines[#lines+1]=warningStep(r.marketStage)
  if controllerActions[r.action] then
   lines[#lines+1]='\n'..controllerActions[r.action]..'     '..r.action..'()'
  end
  if type(r.count)=='number' and r.count>1 and r.count<=999 and r.count==math.floor(r.count) then
   lines[#lines+1]='Repeated '..r.count..' times'
  end
  lines[#lines+1]='\nWoW named an addon during the warning. The original cause may be elsewhere.'
  lines[#lines+1]='Close the popup and the open window. If controls still fail, reload outside combat.'
  self:UXDialog('Last block',table.concat(lines,'\n'),{
   {'Reload UI',function() self:UXReload() end},
   {'Back',function() if fromRecovery then self:RecoveryMenu() else self:ShowVoiceDiagnostics() end end}},2)
  return
 end
 local lines={self:BlockSummary()}
 if not db.detailDisabled and db.lastBlockedAction then lines[#lines+1]=warningStep(db.lastBlockedMarketStage) end
 if db.lastBlockedAction and db.lastBlockedContext then lines[#lines+1]='PadChat   '..db.lastBlockedContext end
 for _,s in ipairs(not db.detailDisabled and type(db.blockSteps)=='table' and db.blockSteps or {}) do
  if type(s)=='string' and #s<60 then lines[#lines+1]=s end
 end
 self:UXDialog('Last block',table.concat(lines,'\n'),{
  {'Reload UI',function() self:UXReload() end},
  {'Back',function() if fromRecovery then self:RecoveryMenu() else self:ShowVoiceDiagnostics() end end}})
end
function P:ShowVoiceDiagnostics()
 self.voiceRecoveryRequested=nil
 local version=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata('PadChat','Version')
 local info={self:ControllerStatus(),'Last delivery: '..(self.deliveryStatus or 'No result this session.'),
  self:BlockSummary(),
  'Saved voice: '..self:VoiceBindingKey()..' / '..self:VoiceControllerBindingName(self.db.voiceOptions),
  'Last hint profile: '..(self.lastSpeechHints or 'No recording requested'),
  'Last R3 binding event: '..(self.lastVoiceR3Edge or 'None'),
  'Companion: '..(self.voiceCompanionStatus or 'No response yet. Use the microphone test in Help.'):match('^[^\n]*')}
 table.insert(info,2,'Helper: '..(self.helperBuild or 'not checked yet'))
 local keys=self.db.voiceBlockedKeys
 if keys and keys~='' then table.insert(info,1,'Ctrl+Shift+F'..keys:gsub(',',', F')..' in use. Resolve and reload before dictating.') end
 self:UXDialog('PadChat '..(version or '')..' diagnostics',table.concat(info,'\n'),{{'Copy diagnostics',function() self:SelectDiagnosticReport() end},
  {'Connections',function() self:ShowConnections() end},{'Last block',function() self:ShowBlockSteps() end},{'Close',function() end}})
end
function P:PickDelivery()
  local v=self.pendingVoice
  self:UXPick('Ordinary chat delivery',{
   {value='draft',label='Draft in PadChat, then choose Send'},
   {value='review',label='Review, then press PTT again'},
   {value='send',label='Send on release'}},
   v.draftFirst and 'draft' or v.review and 'review' or 'send',function(choice)
    v.draftFirst=choice=='draft';v.review=choice=='review'
    self.voiceInfo:SetText('Voice uses the Windows clipboard and simulated shortcuts. Draft needs the keyboard outside combat. Focused fields keep their own behaviour.')
   end)
end
function P:BuildSettingsUX()
 if self.uxBuilt then return end;self.uxBuilt=true
 local f=self.NewFrame('Frame','PadChatSettings',UIParent);self.optionsFrame=f;self.voiceOptionsFrame=f
 f:SetSize(780,550);self:FitPanel(f,780,550);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
 self:WindowGrip(f,'settings',770,55)
 local bg=f:CreateTexture(nil,'BACKGROUND');self.settingsBackground=bg;bg:SetAllPoints();bg:SetColorTexture(.035,.054,.082,.99)
 local line=f:CreateTexture(nil,'ARTWORK');line:SetPoint('TOPLEFT',20,-461);line:SetSize(740,1);line:SetColorTexture(.25,.35,.43,1)
 if self.MenuCrest then self:MenuCrest(f,20,-11,42);self:MenuEdge(f) end
 self.uxTitle=label(f,'PadChat Options',74,-18,320,35,23)
 self.uxTitle:SetTextColor(1,.83,.43)
 self.uxActiveVoice=label(f,'',394,-9,366,48,15);self.uxActiveVoice:SetJustifyH('RIGHT');self.uxActiveVoice:SetJustifyV('MIDDLE');self.uxActiveVoice:SetTextColor(.47,.94,.86)
 self.uxDirtyLabel=label(f,'',20,-469,220,23,15)
 self.uxFooter=label(f,'',240,-469,520,23,15);self.uxFooter:SetJustifyH('RIGHT');self.uxFooter:SetTextColor(.8,.87,.96)
 local note=f:CreateTexture(nil,'BORDER');self.settingsNotice=note;note:SetPoint('TOPLEFT',20,-379);note:SetSize(740,78);note:SetColorTexture(.085,.125,.175,1)
 self.voiceInfo=label(f,'',34,-380,712,76,16);self.voiceInfo:SetJustifyV('MIDDLE');self.optionWarning=self.voiceInfo
 self.voiceInfo:SetTextColor(.86,.91,.96)
 self.uxAllControls={}
 local icons={uxTabBasics=0,uxTabControls=1,uxTabVoice=2,uxTabAppearance=3,uxTabHelp=4,
  quickBind=1,quickSetup=2,quickSize=5,quickDelivery=6,quickButtons=7,quickStatus=8}
 local function add(name,title,x,y,w,fn,page)
  local b=self:UXButton(f,title,x,y,w,fn,page)
  b.pcSymbol=icons[name]
  if b.pcSymbol and b.text.ClearAllPoints then
   local inset=page and 39 or 32
   b.text:ClearAllPoints();b.text:SetPoint('TOPLEFT',inset,-2);b.text:SetSize(w-inset-7,34)
  end
  self[name]=b;table.insert(self.uxAllControls,b);return b
 end
 for i,page in ipairs({'Controls','Voice','Appearance','Help','Basics'}) do
  local target=page;local tab=add('uxTab'..page,page,20+(i%5)*149,-65,143,function() self:UXSetPage(target) end)
  tab.text:SetJustifyH('CENTER')
  tab.uxStripe=tab:CreateTexture(nil,'OVERLAY');tab.uxStripe:SetSize(115,3);tab.uxStripe:SetPoint('BOTTOM',0,1)
 end
 -- Section labels live on the panel, outside the controller focus list.
 self.uxSections={}
 local function section(page,text,x,y,width,indent)
  local title=self.NewFrame('Frame',nil,f)
  title:SetSize(width,24);title:SetPoint('TOPLEFT',x,-y);title.uxPage=page
  local caption=label(title,text,2,0,indent-4,24,16)
  caption:SetJustifyV('MIDDLE');caption:SetTextColor(1,.82,.42)
  local rule=title:CreateTexture(nil,'ARTWORK')
  rule:SetPoint('TOPLEFT',indent,-12);rule:SetSize(width-indent,1);rule:SetColorTexture(.78,.6,.29,.62)
  self.uxSections[#self.uxSections+1]=title
 end
 section('Basics','Controller & display',20,112,360,187)
 section('Basics','Voice & chat',400,112,360,130)
 section('Basics','Shortcuts',20,288,740,104)
 section('Voice','Microphone & delivery',20,112,740,209)
 section('Voice','Spelling & corrections',20,239,740,203)
 add('quickBind','Controller buttons',20,-141,360,function() self:ControllerSetup() end,'Basics')
 add('quickSetup','Guided voice setup',400,-141,360,function()
  self:UXSetPage('Help');self:UXFocus(self.voiceGuide)
  if self.db.voiceGuideStep then self.voiceInfo:SetText(self:VoiceGuideText());self:FocusVoiceStep() else self:NextVoiceGuide() end
 end,'Basics')
 add('quickSize','',20,-190,360,function() self:ChooseUISize() end,'Basics')
 add('quickDelivery','',400,-190,360,function() self:PickDelivery() end,'Basics')
 add('quickButtons','Test controller',20,-239,360,function() self:TestControllerButtons() end,'Basics')
 add('quickStatus','Check connections',400,-239,360,function() self:ShowConnections() end,'Basics')
 add('quickGuide','Quick guide',20,-318,136,function() self:QuickGuide() end,'Basics')
 add('quickDisplay','Display',164,-318,111,function() self:DisplayChoices() end,'Basics')
 add('recovery','Recovery',283,-318,127,function() self:RecoveryMenu() end,'Basics')
 add('quickDictionary','WoW dictionary',418,-318,171,function() self:WarcraftSettings() end,'Basics')
 add('quickVendor','Vendor alerts',597,-318,163,function() self:ShowVendorLimits() end,'Basics')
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
 bindingRow('Open PadChat',-146,
  'optionKey',function() self:BeginActionCapture('keyboard','Open PadChat keyboard') end,
  'optionButton',function() self:UXPickField('Open PadChat: controller button',self.openButtonChoices,self.pendingOptions,'button',openNames) end,
  'optionModifier',function()
   if self.pendingOptions.button=='AUTO' or self.pendingOptions.button=='NONE' then self.voiceInfo:SetText('Choose an opening button first to add a held modifier.');return end
   self:UXPickField('Open PadChat: hold first',heldButtons,self.pendingOptions,'modifier',openNames)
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
 add('releaseControls','Release controls',518,-334,242,function()
  self:UXLeave(function()
   self.uxAllowHide=true;self.optionsFrame:Hide()
   self:EndNumberAdjust()
   self:ReleaseUnusedControls()
   self:Print('PadChat controls released. Close any remaining WoW windows to return to gameplay.')
  end)
 end,'Controls')
 add('voiceMic','',20,-141,464,function() local list={{value='@windows-default',label='Follow Windows default microphone'},{value='',label='Keep current companion choice'}};for _,name in ipairs(self:GetVoiceMicrophones()) do list[#list+1]={value=name,label=deviceText(name),mic=true} end;self:UXPick('Microphone',list,self.pendingVoice.mic,function(v) self.pendingVoice.mic=v end) end,'Voice')
 add('voiceEnabled','',20,-190,144,function() self.pendingVoice.enabled=not self.pendingVoice.enabled;self:UXRefresh() end,'Voice')
 add('voiceStartup','',448,-190,312,function() self:UXPickField('Start with Windows',{'KEEP','ON','OFF'},self.pendingVoice,'startup',{KEEP='Keep current choice',ON='On',OFF='Off'}) end,'Voice')
 add('voiceReview','',176,-190,260,function() self:PickDelivery() end,'Voice')
 add('voiceRefresh','Refresh',496,-141,119,function() self.voiceInfo:SetText(tostring(#self:GetVoiceMicrophones())..' microphone(s) found. Select Microphone to choose. Existing input is kept.');end,'Voice')
 add('voiceHints','',20,-268,360,function() self:ChooseVoiceHints() end,'Voice')
 add('voiceDictionary','',400,-268,360,function() self:WarcraftSettings() end,'Voice')
 add('editHints','Words & corrections',400,-317,360,function()
  local v=self.pendingVoice
  self:UXDialog('Words and corrections','Hints help recognition. Personal corrections replace words in drafts. Choose Use in chat too for direct chat. WoW dictionary handles game terms separately. Windows reads saved changes on reload or logout.',{
   {'Edit hints',function() self:BeginVoiceWords() end},
   {v.correctChat and 'Use in drafts only' or 'Use in chat too',function() v.correctChat=not v.correctChat;self:UXRefresh();self.voiceInfo:SetText(v.correctChat and 'Save to apply direct chat corrections on the next reload or logout.' or 'Corrections now apply to PadChat drafts only.') end},
   {'WoW dictionary',function() self:WarcraftSettings() end},
   {'Cancel',function() end}})
 end,'Voice')
 add('autoHints','',20,-317,360,function()
  local v=self.pendingVoice;v.autoHints=not v.autoHints;self:UXRefresh()
  self.voiceInfo:SetText(v.autoHints and 'PadChat adds relevant WoW terms after your own words. Choose Save to keep this preference.' or 'Only your saved words and the usual speech model hints will be used. Choose Save to keep this preference.')
 end,'Voice')
 add('quickTest','Test mic',627,-141,133,function() self.voiceTest:GetScript('OnClick')(self.voiceTest) end,'Voice')
 add('keyScale','',20,-130,360,function() self:ChooseUISize() end,'Appearance')
 add('themeChoice','',400,-130,360,function()
  self:UXPickField('Preview theme',self.themeChoices,self.pendingAppearance,'theme',{
   Warcraft='Warcraft     Default',Modern='Modern     Navy and fine gold',
   Horde='Horde     Iron, tusks and crossed axes',Alliance='Alliance     Silver, blue and the lion shield',
   Dark='Dark',Contrast='High contrast'})
  self.uxPicker.themes=true;self:UXHighlight()
 end,'Appearance')
 add('appearanceSize','',20,-180,360,function() self:UXPickField('Overlay text size',{14,16,20,24},self.pendingAppearance,'size',{[14]='Small (14)',[16]='Medium (16)',[20]='Large (20)',[24]='Extra large (24)'}) end,'Appearance')
 add('appearancePosition','',400,-180,360,function() self:UXPickField('Overlay position',{'TOP','CENTER','BOTTOM'},self.pendingAppearance,'position',{TOP='Top centre',CENTER='Screen centre',BOTTOM='Bottom centre'}) end,'Appearance')
 add('appearanceMeter','',20,-238,184,function() self.pendingAppearance.meter=not self.pendingAppearance.meter;self:UXRefresh() end,'Appearance')
 add('appearanceSound','',211,-238,184,function() self.pendingAppearance.sound=not self.pendingAppearance.sound;self:UXRefresh() end,'Appearance')
 add('displayChoices','Display & effects',402,-238,180,function() self:DisplayChoices() end,'Appearance')
 add('appearanceReset','Restore defaults',589,-238,171,function() self.pendingAppearance={size=16,position='TOP',meter=true,sound=false,theme=self.defaultTheme,keyboardSize=1,anchor='LOW',compact=true,opacity=.98,battery='Always',releaseWheel=true,effects='Full'};self:UXRefresh() end,'Appearance')
 add('batteryChoice','',20,-291,255,function()
  local a=self.pendingAppearance
  a.battery=({Always='Low only',['Low only']='Off',Off='Always'})[a.battery]
  self:UXRefresh()
 end,'Appearance')
 local sample=self.NewFrame('Frame',nil,f);self.uxSample=sample
 sample:SetSize(740,70);sample:SetPoint('TOPLEFT',20,-296)
 self.batteryStatus=label(sample,'',3,-40,266,25,15)
 add('moveWindows','Move windows',286,-291,196,function() self:ChooseWindow() end,'Appearance')
 label(sample,'Mic preview',273,-40,162,25,15)
 self.uxSampleText=label(sample,'',467,-8,270,34,16);self.uxSampleText:SetJustifyH('CENTER');self.uxSampleText:SetTextColor(.46,1,.57)
 self.uxSampleBars={}
 for i=1,20 do
  local bar=sample:CreateTexture(nil,'ARTWORK');bar:SetPoint('TOPLEFT',481+(i-1)*12,-48);bar:SetSize(9,6)
  bar:SetColorTexture(.25,.93,.58,i<=13 and 1 or .22);self.uxSampleBars[i]=bar
 end
 add('voiceTest','Test saved PTT / microphone',20,-130,360,function() self.voiceRecoveryRequested=nil;self.voiceCheckDeadline=GetTime()+12;self.voiceInfo:SetText(self:VoiceTestInstructions()) end,'Help')
 add('voiceRestart','Restart voice + reload UI',400,-130,360,function()
  self:UXLeave(function() self:ShowReloadPrompt('restart') end)
 end,'Help')
 add('autoSearch','',400,-180,360,function()
  local enable=not self:AuctionSearchOnClick()
  self.db.marketOnClick=enable or nil
  self.db.autoSearchOff=not enable or nil
  self:UXRefresh()
  self.voiceInfo:SetText(enable and 'Select Search to open the keyboard or use your PadChat shortcut.'
   or 'Use your PadChat shortcut on Buy. Opening the Auction House leaves PadChat closed.')
 end,'Help')
 add('voiceRecover','Recover last voice message',20,-180,360,function() self.voiceRecoveryRequested=true;self.voiceInfo:SetText('Hold your saved PTT now to retrieve and copy the last failed message. No microphone recording or message sending. Recovery lasts only for this companion session.');end,'Help')
 -- Reuse the established binding-capture and vocabulary editor implementations.
 self.voiceControls={};self:BuildVoiceSetupControls(label,function(parent,title,x,y,w,fn) return self:UXButton(parent,title,x,y,w,fn,'Help') end)
 local function relocate(b,x,y,w) b:ClearAllPoints();b:SetPoint('TOPLEFT',x,y);b:SetSize(w,38);b.text:SetSize(w-16,34);b.optionRect={x=x,y=-y,w=w};b.uxPage='Help';table.insert(self.uxAllControls,b) end
 relocate(self.voiceGuide,20,-230,360);relocate(self.voiceWords,400,-230,360);relocate(self.voicePrevious,20,-280,360)
 add('nativeNav','',400,-280,360,function()
  if self.db.navPausedAfterBlock then self.db.navPausedAfterBlock=nil;self.db.nativeNavOff=false
  else self.db.nativeNavOff=not self.db.nativeNavOff end
  self:UXRefresh()
  self.voiceInfo:SetText(self.db.nativeNavOff and 'WoW controls navigation. PadChat menus keep their own D-pad layout.'
   or 'Aligns supported WoW controls outside combat. WoW handles Auction House navigation.')
 end,'Help')
 add('buttonTest','Test controller buttons',20,-330,360,function() self:TestControllerButtons() end,'Help')
 add('voiceDetails','Voice diagnostics',400,-330,360,function() self:ShowVoiceDiagnostics() end,'Help')
 self.voiceCaptureFrame=self.NewFrame('Frame',nil,f);local capture=self.voiceCaptureFrame;capture:SetAllPoints();capture:SetFrameStrata('TOOLTIP');capture:EnableMouse(true);capture:EnableKeyboard(true)
 if capture.SetPropagateKeyboardInput then capture:SetPropagateKeyboardInput(false) end
 local shade=capture:CreateTexture(nil,'BACKGROUND');shade:SetAllPoints();shade:SetColorTexture(.08,.06,.03,.98)
 self.voiceCaptureText=label(capture,'',30,-150,720,160,18)
 capture:SetScript('OnKeyDown',function(_,key) if GetTime()>=self.voiceCaptureAt then if self.actionCapture then self:CaptureActionKey(key) else self:VoiceCaptureKey(key) end end end)
 capture:SetScript('OnMouseDown',function(_,key) if GetTime()<self.voiceCaptureAt then return end;local map={MiddleButton={4,'BUTTON3'},Button4={5,'BUTTON4'},Button5={6,'BUTTON5'}};if map[key] then if self.actionCapture then self:CaptureActionKey(map[key][2]) else self:SetVoiceCapture('mouse',map[key][1],map[key][2]) end end end)
 capture:EnableMouseWheel(true);capture:SetScript('OnMouseWheel',function(_,delta) if self.actionCapture and GetTime()>=self.voiceCaptureAt then self:CaptureActionKey(delta>0 and 'MOUSEWHEELUP' or 'MOUSEWHEELDOWN') end end);capture:Hide()
 add('voiceSave','Saved',20,-500,270,function()
  if self:UXDirty() or self:VoiceSyncNeeded() then self:UXSaveReload() end
 end)
 add('bindController','Bind controller',303,-500,284,function() self:ControllerSetup() end,'Controls')
 add('optionClose','Close',600,-500,160,function() self:UXClose() end)
 self.optionSave=self.voiceSave;self.voiceBack=self.optionClose
 local modal=self.NewFrame('Frame',nil,f);self.uxModalFrame=modal;modal:SetAllPoints();modal:SetFrameStrata('TOOLTIP');modal:EnableMouse(true)
 local shade2=modal:CreateTexture(nil,'BACKGROUND');shade2:SetAllPoints();shade2:SetColorTexture(.035,.054,.082,1)
 self.settingsDialog=shade2
 if self.voiceMic.text.SetWordWrap then self.voiceMic.text:SetWordWrap(false) end
 if modal.EnableMouseWheel then
  modal:EnableMouseWheel(true)
  modal:SetScript('OnMouseWheel',function(_,delta)
   if not self.uxModal or self.uxModal.kind~='picker' or not self.uxPicker or delta==0 or InCombatLockdown() then return end
   self:NoteInput(false)
   self:UXAction(delta<0 and 'right' or 'left')
   if self.uxPicker then self:PickerHelp() end
  end)
 end
 if self.MenuCrest then self:MenuCrest(modal,30,-15,42);self:MenuEdge(modal) end
 self.uxModalTitle=label(modal,'',84,-23,646,44,23);self.uxModalText=label(modal,'',30,-74,700,320,17);modal:Hide()
 self.optionActions={}
 for key,action in pairs({PADDUP='up',PADDDOWN='down',PADDLEFT='left',PADDRIGHT='right',PAD1='activate',PAD2='close',ESCAPE='close'}) do
  local b=self.NewFrame('Button','PadChatSettingsAction'..key);b:RegisterForClicks('AnyUp')
  b:SetScript('OnClick',function()
   self:NoteInput(key~='ESCAPE')
   if self.optionBindingsActive and not self:NativeMenuOpen() and (not self:AuctionReturning() or self:SettingsAfterAuction()) then self:UXAction(action) end
  end)
  self.optionActions[key]=b
 end
 f:SetScript('OnHide',function()
  if self.uxHiding then return end;self.uxHiding=true
  self:ArrangeNotices()
  if not self.auctionOpen and (self.optionBindingsActive or self.settingsPress) then
   self.checkCrossAt=GetTime()+.55;self.crossFollowup=true
  end
  if self.settingsPress then
   self.settingsPress=nil
   if InCombatLockdown() then self.releaseSettingsPending=true
   else pcall(f.EnableGamePadButton,f,false) end
  end
  if self.optionBindingsActive then
   self.optionBindingsActive=nil
   if InCombatLockdown() or not pcall(ClearOverrideBindings,self.optionOwner) then self.releaseOptionsPending=true end
  end
  if self.parkSettings and self.voiceWordsEditing and self.pendingVoice then
   self.parkedWordsBase=self.pendingVoice.vocabulary or ''
  elseif not self.parkSettings then self.parkedWordsBase=nil end
  self:EndVoiceCapture();self:EndVoiceWords(false);self:UXDismissModal();self.voiceRecoveryRequested=nil
  if not self.parkSettings and not self.uxAllowHide and self:UXDirty() and not InCombatLockdown() then
   if takeSettings(self) then f:Show();self:UXClose() end
  elseif self.uxAllowHide or not self:UXDirty() then self.pendingOptions=nil;self.pendingVoice=nil;self.pendingAppearance=nil end
  self.uxAllowHide=nil;self.uxHiding=nil
 end)
 self.uxAllowHide=true;f:Hide()
end

function P:VoiceRecoveryRetrieved(words,uncertain)
 if P.InvalidDraft(words) or not words:match('%S') or self:HasVoiceRecord(words) then
  self.voiceInfo:SetText('No failed message is available in this companion session.');return
 end
 local warning=uncertain and 'Delivery was uncertain: check chat before sending again.' or 'The previous attempt was stopped before sending.'
 local original,model=self:GetText(),self.model
 local function useDraft(append)
  self:UXLeave(function()
   if self.model~=model or self:GetText()~=original or self.tvActionFailed or GetCurrentKeyBoardFocus() or InCombatLockdown() then
    self.voiceInfo:SetText('Keyboard unavailable. Your copy is on the clipboard.');return
   end
   self.uxAllowHide=true;self.optionsFrame:Hide();self:Open()
   if self.open and not self.searchField and self.model==model and self:GetText()==original then
    self:EditorInit(model)
    if append then
     if not model:Replace(append,#original,#original) then return end
    else self:SetText(words) end
    self.draftRoute='recovered';self.routeConfirm=nil;self:Refresh()
    self:VoiceChannelNotice('Review the destination and text before sending.')
   end
  end)
 end
 local actions={{'Close',function() end}}
 local safeDraft=not words:match('^%s*/') and self.model:Accepts(words)
 if not safeDraft then warning=warning..' This text cannot fit safely in the keyboard. Use the clipboard copy.' end
 if not self.tvActionFailed and safeDraft then
  local append=(original:match('%s$') and '' or ' ')..words
  if original:match('%S') and not original:match('^%s*/') and not self.bagLinks and not self.searchField
   and not self.inviteReady and model:Accepts(original..append) then
   table.insert(actions,1,{'Add to draft',function() useDraft(append) end})
  end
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
