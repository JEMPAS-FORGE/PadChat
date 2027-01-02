local _,P=...
-- The companion reads only this versioned, bounded settings record. WoW owns
-- its SavedVariables on reload or logout.
local pads={'SHARE','START','LSTICK','RSTICK','NORTH','SOUTH','WEST','EAST','UP','DOWN','LEFT','RIGHT','LSHOULDER','RSHOULDER','LTRIGGER','RTRIGGER','NONE'}
P.voiceButtonChoices=pads
local modifiers={'NONE','LTRIGGER','RTRIGGER','LSHOULDER','RSHOULDER'}
local padNames={SOUTH='Cross / A',WEST='Square / X',EAST='Circle / B',UP='D-pad Up',DOWN='D-pad Down',LEFT='D-pad Left',RIGHT='D-pad Right',SHARE='Share / Create / Back',START='Options / Start',NORTH='Triangle / Y',LSTICK='L3',RSTICK='R3',LSHOULDER='L1 / LB',RSHOULDER='R1 / RB',NONE='None',LTRIGGER='L2 / LT',RTRIGGER='R2 / RT'}
P.voiceButtonNames=padNames
local voiceButtons={START='PADFORWARD',NORTH='PAD4',SOUTH='PAD1',WEST='PAD3',EAST='PAD2',UP='PADDUP',DOWN='PADDDOWN',LEFT='PADDLEFT',RIGHT='PADDRIGHT',LSTICK='PADLSTICK',RSTICK='PADRSTICK',LSHOULDER='PADLSHOULDER',RSHOULDER='PADRSHOULDER',LTRIGGER='PADLTRIGGER',RTRIGGER='PADRTRIGGER'}
function P:VoicePadButton(pad)
 if pad=='SHARE' then
  local mode=self:ControllerBindingMode()
  return mode=='sony' and 'PADSOCIAL' or mode=='xbox' and 'PADBACK' or nil
 end
 return voiceButtons[pad]
end
local vk={BACKSPACE=8,TAB=9,ENTER=13,SPACE=32,PAGEUP=33,PAGEDOWN=34,END=35,HOME=36,LEFT=37,UP=38,RIGHT=39,DOWN=40,INSERT=45,DELETE=46,NUMLOCK=144,SCROLLLOCK=145,NUMPADPLUS=107,NUMPADMINUS=109,NUMPADMULTIPLY=106,NUMPADDIVIDE=111,NUMPADDECIMAL=110}
for number=0,9 do vk['NUMPAD'..number]=96+number end
local function copy(t) local o={} for k,v in pairs(t) do o[k]=v end return o end
local function choice(list,value,delta) delta=type(delta)=='number' and delta or 1;for i,v in ipairs(list) do if v==value then return list[(i-1+delta)%#list+1] end end return list[1] end
local function contains(list,value) for _,v in ipairs(list) do if value==v then return true end end end
local function encode(s) return (s:gsub('[^A-Za-z0-9 ._%-]',function(c) return string.format('%%%02X',c:byte()) end)) end
-- Choose only a key that has no native or addon override binding. Existing
-- player choices never enter this path. F9 remains the keyboard-opening key.
function P:UnusedVoiceDefault()
 for _,key in ipairs({121,118,117,122,123}) do
  local name='F'..tostring(key-111)
  local free=GetBindingAction~=nil and (not self.db.bindings or (self.db.bindings.keyboard~=name and self.db.bindings.channelKey~=name))
  if free then for _,overrides in ipairs({false,true}) do
   local ok,action=pcall(GetBindingAction,name,overrides)
   if not ok or type(action)~='string' or action~='' then free=false;break end
  end end
  if free then return {kind='keyboard',key=key,mods=0,keyName=name} end
 end
 -- Do not silently take somebody's gameplay key when every candidate is used.
 return {kind='keyboard',key=121,mods=0,keyName='F10',enabled=false}
end
function P:InitVoiceOptions()
 local step=self.db.voiceGuideStep
 if step~=1 and step~=2 and step~=3 and step~=4 then self.db.voiceGuideStep=nil end
 local s=self.db.voiceOptions
 if type(s)~='table' then s={mic='@windows-default',review=true,enabled=true,startup='KEEP',pad='SHARE',padMod='NONE',autoDefault=true};for k,v in pairs(self:UnusedVoiceDefault()) do s[k]=v end
  if self.voiceInitialShortcut then for k,v in pairs(self.voiceInitialShortcut) do s[k]=v end end
 end
 if (s.kind~='keyboard' and s.kind~='mouse') or type(s.key)~='number' or s.key~=s.key or s.key%1~=0 or s.key<4 or s.key>254
  or type(s.mods)~='number' or s.mods~=s.mods or s.mods%1~=0 or s.mods<0 or s.mods>7
  or type(s.keyName)~='string' or #s.keyName==0 or #s.keyName>24 or s.keyName:find('[^A-Z0-9]')
  or s.kind=='mouse' and s.key~=4 and s.key~=5 and s.key~=6 then for k,v in pairs(self:UnusedVoiceDefault()) do s[k]=v end end
 if type(s.mic)~='string' or #s.mic>512 or s.mic:find('%c') then s.mic='' end
 if not contains(pads,s.pad) then s.pad='SHARE' end
 if not contains(modifiers,s.padMod) then s.padMod='NONE' end
 if s.pad=='NONE' then s.padMod='NONE' end
 if s.startup~='ON' and s.startup~='OFF' then s.startup='KEEP' end
 s.vocabulary=type(s.vocabulary)=='string' and s.vocabulary or '';if #s.vocabulary>600 or s.vocabulary:find('[%c/;|]') then s.vocabulary='' end
 if s.voiceControllerDevice~='PS5' and s.voiceControllerDevice~='PS4' and s.voiceControllerDevice~='XINPUT' then s.voiceControllerDevice='AUTO' end
 s.autoHints=s.autoHints~=false
 s.enabled=s.enabled~=false;s.review=s.review==true;self.db.voiceOptions=s
end
function P:VoiceBindingKey(s)
 s=s or self.db.voiceOptions
 return ((s.mods%2==1) and 'CTRL-' or '')..((math.floor(s.mods/2)%2==1) and 'SHIFT-' or '')..(s.mods>=4 and 'ALT-' or '')..s.keyName
end
function P:VoiceControllerBindingName(s)
 s=s or self.db.voiceOptions
 local primary=padNames[s.pad] or 'None'
 return s.padMod=='NONE' and primary or (padNames[s.padMod] or 'None')..' + '..primary..' (hold modifier first)'
end
function P:VoiceTestInstructions()
 local s=self.db.voiceOptions
 if not s.enabled then return 'Saved voice is Off. Turn on Voice, choose Save, then reload or log out to sync.' end
 if self.voiceAwaitingSync then return 'Hold your current push-to-talk shortcut to test. Windows reads your new settings on reload or logout.' end
 local bindings=self:VoiceBindingKey(s)
 if s.pad~='NONE' then bindings=bindings..' or '..self:VoiceControllerBindingName(s) end
 return 'Hold '..bindings..', speak, then release with this panel open. This test sends nothing. Close the Windows companion configuration windows first; return focus to WoW.'
end
function P:UpdateSavedVoiceSummary()
 if not self.voiceSavedSummary then return end
 local saved=self.db.voiceOptions;local pending=self.pendingVoice;local changed=false
 for _,key in ipairs({'kind','key','mods','mic','enabled','startup','pad','padMod','review','vocabulary','draftFirst','correctChat','wowWords','wowDirect'}) do
  if pending and pending[key]~=saved[key] then changed=true;break end
 end
 local mic=saved.mic=='' and 'keep companion input' or saved.mic
 if #mic>65 then mic=mic:sub(1,62)..'...' end
 self.voiceSavedSummary:SetText('Saved in WoW: '..self:VoiceBindingKey(saved)..' | Controller: '..self:VoiceControllerBindingName(saved)..'\nMic: '..mic..' | Voice: '..(saved.enabled and 'On' or 'Off')..'\n'..(changed and 'Unsaved changes above. Windows reads saved changes on reload or logout.' or 'These are saved choices; a successful test checks the companion.'))
end
function P:VoiceShortcutProblem(s,opening)
 if not s then return end
 opening=opening or self.db.bindings
 if (opening.button and opening.button~='NONE' and opening.button==opening.modifier)
  or (opening.channelButton and opening.channelButton~='NONE' and opening.channelButton==opening.channelModifier) then
  return 'Choose different primary and held controller buttons.'
 end
 if s.kind=='mouse' and s.key~=4 and s.key~=5 and s.key~=6 then return 'Choose middle mouse, Mouse 4 or Mouse 5.' end
 if s.kind=='keyboard' and (s.key==27 or s.key==16 or s.key==17 or s.key==18) then return 'Escape and modifier keys cannot be used alone.' end
 if s.key>=112 and s.key<=123 and s.mods%4==3 then return 'Ctrl+Shift+function keys are reserved for PadChat communication.' end
 if s.mods>=4 and (s.key==9 or s.key==115 or s.key==32) then return 'That shortcut is reserved by Windows.' end
 if self:VoiceBindingKey(s)==opening.keyboard then return 'Voice and keyboard opening need different shortcuts.' end
 if opening.channelKey and opening.channelKey~='NONE' then
  if opening.channelKey==opening.keyboard or (s.enabled and opening.channelKey==self:VoiceBindingKey(s)) then return 'Choose a different shortcut for cycling channels.' end
 end
 local open,mod=self:ControllerOpenBinding(opening)
 local primary=self:VoicePadButton(s.pad)
 if s.enabled and open and open==primary and (s.padMod=='NONE' or mod==nil or mod=='PAD'..s.padMod) then return 'Voice and keyboard opening need different controller shortcuts.' end
 if opening.channelButton and opening.channelButton~='NONE' then
  local channel,why=self:ChannelBinding(opening)
  if not channel then return why end
  if channel==self:ControllerBindingKey(open,mod) then return 'Channel and keyboard opening need different shortcuts.' end
  if s.enabled and primary==opening.channelButton and
   (s.padMod=='NONE' or channel==self:ControllerBindingKey(primary,'PAD'..s.padMod)) then
   return 'Choose different channel and push-to-talk shortcuts.'
  end
 end
 if s.pad==s.padMod and s.pad~='NONE' then return 'Choose different primary and held controller buttons.' end
end
function P:WriteChatWords()
 local words={}
 if self.db.voiceOptions.correctChat and self.db.studio then
  for a,b in pairs(self.db.studio.dictionary or {}) do
   local function valid(v) return type(v)=='string' and #v<=60 and v:match("^[A-Za-z][A-Za-z'%-]*$") end
   if valid(a) and valid(b) and #words<60 then words[#words+1]=a..'='..b end
  end
 end
 if self.WarcraftChatWords then self:WarcraftChatWords(words,self.db.studio and self.db.studio.dictionary) end
 table.sort(words);self.db.chatWordPairs=table.concat(words,',')
end
function P:VoiceWireFor(s)
 return table.concat({'PCV3',s.kind,tostring(s.key),tostring(s.mods),encode(s.mic),s.enabled and '1' or '0',s.startup,s.pad,s.padMod,s.review and '1' or '0',encode(s.vocabulary or '')},';')
end
function P:WriteVoiceWire(s)
 local wire=self:VoiceWireFor(s)
 if self.db.voiceSettingsWire~=wire then self.voiceAwaitingSync=true end
 self.db.voiceSettingsWire=wire
end
function P:AddApprovedHint(value)
 local s=self.db.voiceOptions
 if not s or not s.key or not s.kind or not s.pad or not s.padMod or not s.startup
  or self.pendingVoice or not value:match("^[%a][%a'%-]*$") then return false end
 local original=s.vocabulary or ''
 for term in original:gmatch('[^,]+') do
  if term:match('^%s*(.-)%s*$'):lower()==value:lower() then return true end
 end
 local updated=original=='' and value or original..', '..value
 if not self:ValidVoiceWords(updated) then return false end
 s.vocabulary=updated
 self:WriteVoiceWire(s)
 self:VoiceChannelNotice('Speech hint saved for the next reload.')
 return true
end
function P:SaveVoiceOptions(s,keepBindings)
 if InCombatLockdown() then return false,'Save voice options outside combat.' end
 local problem=self:VoiceShortcutProblem(s);if problem then return false,problem end
 local valid,why=self:ValidVoiceWords(s.vocabulary or '');if not valid then return false,why end
 self.db.voiceOptions=copy(s);self.db.voiceOptions.autoDefault=nil
 self:WriteChatWords()
 self:WriteVoiceWire(s)
 if not keepBindings and self.ApplyVoiceBindings then self:ApplyVoiceBindings() end
 return true
end
-- SavedVariables is the supported addon-to-companion write boundary. A restart
-- never accepts pending settings or changes the saved microphone/binding.
function P:RestartVoiceFromGame()
 if InCombatLockdown() then return false,'Restart voice outside combat.' end
 if self.voiceCapture or self.voiceWordsEditing then return false,'Finish or cancel the current edit first.' end
 local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 if focus then self.voiceInfo:SetText('Close the active text box first. Your draft has been kept.');return false end
 if not self.voiceRestartConfirm or GetTime()>self.voiceRestartConfirm then
  self.voiceRestartConfirm=GetTime()+8
  self.voiceRestart.text:SetText('Confirm restart + reload')
  self.voiceInfo:SetText('Restart cancels unfinished dictation and reloads the UI. Saved settings and drafts stay unchanged; unsaved options are discarded. Click again within 8 seconds when safe. The Windows companion must already be running.')
  return false
 end
 self.voiceRestartConfirm=nil
 return self:ShowReloadPrompt('restart')
end
function P:PrepareReloadRestart()
 local now=GetServerTime and GetServerTime()
 if type(now)~='number' or now<1000000000 or now>9999999999 then return false end
 local serial=tonumber(self.db.voiceRecoverySerial) or 0
 serial=math.floor(serial)%999999999+1
 self.db.voiceRecoverySerial=serial
 self.db.voiceRecoveryWire='PCVR1;'..string.format('%.0f',now)..';'..serial
 return true
end
function P:GetVoiceMicrophones()
 local result={};local seen={}
 if C_VoiceChat and C_VoiceChat.GetAvailableInputDevices then
  local ok,devices=pcall(C_VoiceChat.GetAvailableInputDevices)
  if ok and type(devices)=='table' then for _,d in ipairs(devices) do
   if type(d)=='table' and type(d.displayName)=='string' and #d.displayName>0 and #d.displayName<=512 and not seen[d.displayName] then
    seen[d.displayName]=true;result[#result+1]=d.displayName
   end
  end end
 end
 table.sort(result);return result
end
local function label(f,value,x,y,w,h,size)
 local t=f:CreateFontString(nil,'OVERLAY');t:SetFont('Fonts\\FRIZQT__.TTF',size or 14,'OUTLINE');t:SetTextColor(1,.89,.66);t:SetText(value);t:SetPoint('TOPLEFT',x,y);t:SetSize(w,h);t:SetJustifyH('LEFT');return t
end
local function button(f,value,x,y,w,fn)
 local b=P.NewFrame('Button',nil,f);b:SetSize(w,36);b:SetPoint('TOPLEFT',x,y)
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.30,.22,.12,1);b.fill=bg
 b.text=label(b,value,8,-4,w-16,28);P:ConfigureOptionControl(b,x,y,w,fn);return b
end
function P:VoiceCaptureKey(key)
 if not self.voiceCapture then return end
 if key=='ESCAPE' then self:EndVoiceCapture('Binding cancelled.');return end
 if key=='LSHIFT' or key=='RSHIFT' or key=='LCTRL' or key=='RCTRL' or key=='LALT' or key=='RALT' then return end
 local n=vk[key] or key:match('^F(%d+)$') and tonumber(key:sub(2))+111
 if #key==1 and key:match('[A-Z0-9]') then n=key:byte() end
 if not n or key:match('^F%d+$') and (n<112 or n>135) then self.voiceInfo:SetText('Use a letter, number, function key or named navigation key.');return end
 self:SetVoiceCapture('keyboard',n,key)
end
function P:SetVoiceCapture(kind,key,name)
 local s=copy(self.pendingVoice);s.kind=kind;s.key=key;s.keyName=name
 s.mods=(IsControlKeyDown and IsControlKeyDown() and 1 or 0)+(IsShiftKeyDown and IsShiftKeyDown() and 2 or 0)+(IsAltKeyDown and IsAltKeyDown() and 4 or 0)
 local why=self:VoiceShortcutProblem(s,self.pendingOptions);if why then self.voiceInfo:SetText(why);return end
 self.pendingVoice=s;self:EndVoiceCapture('Binding selected. Choose Save. Windows syncs on reload or logout.');self:UpdateVoiceOptions();local warning=self:VoiceBindingWarnings(s);if warning~='' then self.voiceInfo:SetText(warning..'\nChange the binding or explicitly accept this warning when saving.') end
end
function P:EndVoiceCapture(message)
 self.voiceCapture=false;self.actionCapture=nil
 if self.voiceCaptureFrame then self.voiceCaptureFrame:Hide() end
 if message and self.voiceInfo then self.voiceInfo:SetText(message) end
end
function P:BeginVoiceCapture()
 self.voiceCapture=true;self.voiceCaptureAt=GetTime()+.25;self.voiceCaptureFrame:Show()
 self.voiceCaptureText:SetText('Press your keyboard shortcut or middle / side mouse button.\nHold Ctrl, Alt or Shift first if needed. Escape cancels.\n\nFor controller shortcuts, choose a button and optional held modifier on the Controls page.')
end
function P:UpdateVoiceOptions()
 local s=self.pendingVoice;if not s then return end
 if self.voiceConflictAccepted~=self:VoiceConflictSignature(s) then self.voiceSave.text:SetText('Save') end
 self.voiceKey.text:SetText('Bind push-to-talk: '..self:VoiceBindingKey(s))
 self.voiceMic.text:SetText(s.mic=='' and 'Microphone: keep current companion input' or 'Microphone: '..s.mic)
 self.voiceEnabled.text:SetText('Voice: '..(s.enabled and 'On' or 'Off'))
 self.voiceStartup.text:SetText('Start with Windows: '..(s.startup=='KEEP' and 'keep current' or s.startup))
 self.voicePad.text:SetText('Controller: '..padNames[s.pad])
 self.voicePadMod.text:SetText('Hold first: '..padNames[s.padMod])
 self.voiceReview.text:SetText('Send: '..(s.review and 'review, then press PTT again' or 'automatically on release'))
 self:UpdateSavedVoiceSummary()
 for i,c in ipairs(self.voiceControls) do local on=i==self.voiceIndex;c.fill:SetColorTexture(on and 1 or .30,on and .76 or .22,on and .23 or .12,1);c.text:SetTextColor(on and .12 or 1,on and .06 or .89,on and .01 or .66) end
end
function P:VoiceOptionsAction(action)
 if InCombatLockdown() or not self.pendingVoice then return end
 if self.voiceWordsEditing then if action=='close' then self:EndVoiceWords(false) end return end
 if self.voiceCapture then if action=='close' then self:EndVoiceCapture('Binding cancelled.') end return end
 if action=='close' then self.voiceOptionsFrame:Hide();self:ShowOptions();return end
 if action=='previous' then action='left' elseif action=='next' then action='right' end
 if action=='up' or action=='down' or action=='left' or action=='right' then
  self:CancelVoiceOptionConfirmation()
  self.voiceIndex,self.voiceNavX=self:NextOptionControl(self.voiceControls,self.voiceIndex,action,self.voiceNavX)
 elseif action=='activate' then
  local c=self.voiceControls[self.voiceIndex];local fn=c:GetScript('OnClick');if fn then fn(c,1) end
 end
 self:UpdateVoiceOptions()
end
function P:BuildVoiceOptions()
 if self.voiceOptionsFrame then return end
 local f=self.NewFrame('Frame','PadChatVoiceOptions',UIParent);self.voiceOptionsFrame=f
 f:SetSize(740,750);self:FitPanel(f,740,750);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetTexture('Interface\\DialogFrame\\UI-DialogBox-Background');bg:SetAlpha(.98)
 label(f,'PadChat Voice',20,-20,300,32,24)
 local _,_,controls=self:ControllerHelp();self.voiceHelp=label(f,'D-pad: move   '..controls,20,-64,700,25)
 self.voiceKey=button(f,'',20,-102,700,function() self:BeginVoiceCapture() end)
 self.voiceMic=button(f,'',20,-150,700,function(_,delta)
  local list=self:GetVoiceMicrophones();table.insert(list,1,'@windows-default');table.insert(list,1,'')
  if #list==2 and self.pendingVoice.mic~='@windows-default' and self.pendingVoice.mic~='' then self.voiceInfo:SetText('WoW has not listed any microphones. Connect a Windows microphone and select Refresh. Your existing choice is kept.');return end
  self.pendingVoice.mic=choice(list,self.pendingVoice.mic,delta)
  self:UpdateVoiceOptions()
 end)
 self.voicePad=button(f,'',20,-198,340,function(_,delta) self.pendingVoice.pad=choice(pads,self.pendingVoice.pad,delta);if self.pendingVoice.pad=='NONE' then self.pendingVoice.padMod='NONE' end;self:UpdateVoiceOptions() end)
 self.voicePadMod=button(f,'',380,-198,340,function(_,delta) if self.pendingVoice.pad=='NONE' then return end;self.pendingVoice.padMod=choice(modifiers,self.pendingVoice.padMod,delta);self:UpdateVoiceOptions() end)
 self.voiceEnabled=button(f,'',20,-246,190,function() self.pendingVoice.enabled=not self.pendingVoice.enabled;self:UpdateVoiceOptions() end)
 self.voiceStartup=button(f,'',225,-246,340,function(_,delta) self.pendingVoice.startup=choice({'KEEP','ON','OFF'},self.pendingVoice.startup,delta);self:UpdateVoiceOptions() end)
 self.voiceRefresh=button(f,'Refresh',580,-246,140,function() local list=self:GetVoiceMicrophones();self.voiceInfo:SetText(tostring(#list)..' microphone(s) available. Click Microphone to choose.');self:UpdateVoiceOptions() end)
 self.voiceReview=button(f,'',20,-292,700,function() self.pendingVoice.review=not self.pendingVoice.review;self:UpdateVoiceOptions() end)
 self.voiceTest=button(f,'Test saved PTT / mic (nothing sent)',20,-340,440,function() self.voiceCheckDeadline=GetTime()+12;self.voiceInfo:SetText(self:VoiceTestInstructions()) end)
 self.voiceRestart=button(f,'Restart voice + reload UI',480,-340,240,function() self:RestartVoiceFromGame() end)
 label(f,'The Windows companion must be installed and running. Recognition stays local.\nTap PTT: channel | Hold: speak | Release: send/review | Escape: cancel speech.\nChoose a microphone available to Windows. PadChat does not change game sound.',20,-389,700,72)
 self.voiceSavedSummary=label(f,'',20,-468,700,80)
 self.voiceInfo=label(f,'Save applies changes in WoW. Windows syncs on reload or logout.',20,-555,700,115)
 self.voiceSave=button(f,'Save',20,-690,230,function() self:SaveVoiceWithWarnings() end)
 self.voiceBack=button(f,'Back',580,-690,140,function() self:VoiceOptionsAction('close') end)
 self.voiceControls={self.voiceKey,self.voiceMic,self.voicePad,self.voicePadMod,self.voiceEnabled,self.voiceStartup,self.voiceRefresh,self.voiceReview,self.voiceTest,self.voiceRestart,self.voiceSave,self.voiceBack}
 self:BuildVoiceSetupControls(label,button)
 self.voiceCaptureFrame=self.NewFrame('Frame',nil,f);local capture=self.voiceCaptureFrame
 capture:SetAllPoints();capture:SetFrameStrata('TOOLTIP');capture:EnableMouse(true);capture:EnableKeyboard(true)
 if capture.SetPropagateKeyboardInput then capture:SetPropagateKeyboardInput(false) end
 local shade=capture:CreateTexture(nil,'BACKGROUND');shade:SetAllPoints();shade:SetColorTexture(.08,.06,.03,.98)
 self.voiceCaptureText=label(capture,'',30,-150,680,150,18)
 capture:SetScript('OnKeyDown',function(_,key) if GetTime()>=self.voiceCaptureAt then self:VoiceCaptureKey(key) end end)
 capture:SetScript('OnMouseDown',function(_,key)
  if GetTime()<self.voiceCaptureAt then return end
  local map={MiddleButton={4,'BUTTON3'},Button4={5,'BUTTON4'},Button5={6,'BUTTON5'}}
  if map[key] then self:SetVoiceCapture('mouse',map[key][1],map[key][2]) end
 end)
 capture:Hide()
 f:SetScript('OnHide',function() self:EndVoiceCapture();self:EndVoiceWords(false);self.voiceConflictAccepted=nil;self.voiceRestartConfirm=nil;self.pendingVoice=nil;if not InCombatLockdown() then ClearOverrideBindings(self.optionOwner) end end);f:Hide()
end
function P:ShowVoiceOptions()
 if InCombatLockdown() then return end
 self:BuildOptions();self:BuildVoiceOptions();self.optionsFrame:Hide();self.pendingVoice=copy(self.db.voiceOptions);self.voiceConflictAccepted=nil;self.voiceSave.text:SetText("Save");self.voiceRestart.text:SetText("Restart voice + reload UI");self.voiceIndex=1;self.voiceNavX=nil;self:UpdateVoiceOptions();local _,_,help=self:ControllerHelp();self.voiceHelp:SetText('D-pad: move   '..help);self.voiceInfo:SetText(self.voiceCompanionStatus or 'Companion status not checked. Hold your saved PTT here to test without sending. Windows syncs saved changes on reload or logout.');self.voiceOptionsFrame:Show();if self.db.voiceGuideStep then self.voiceGuide.text:SetText('Setup '..self.db.voiceGuideStep..'/4: next');self.voiceInfo:SetText(self:VoiceGuideText()) end
 for key,control in pairs(self.optionActions) do SetOverrideBindingClick(self.optionOwner,true,key,control:GetName(),'LeftButton') end
end
local voiceOwner=P.NewFrame('Frame')
local noop=P.NewFrame('Button','PadChatVoiceKey');noop:RegisterForClicks('AnyDown','AnyUp')
-- The companion reads the physical gesture. Give only its modified R3 a
-- named binding in the same context where Forever resolves native ping.
local voiceR3='PADCHAT_VOICE_R3'
local ping='TOGGLEPINGSYSTEM'
-- Native binding sets belong to Forever. A temporary override on our own
-- frame is enough to route the chord. Never edit the gameplay context.
function P:RefreshR3Context()
 local s=self.db and self.db.voiceOptions
 if not s or not s.enabled or s.pad~='RSTICK' or s.padMod~='LTRIGGER' or self.conflictingAddon
  or InCombatLockdown() or self.tvActionFailed then return end
 local ctx=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
 if not ctx or not C_KeyBindings or not C_KeyBindings.GetBindingContextForAction or
  not C_KeyBindings.IsBindingContextActive or not GetBindingAction or not GetBindingKey
  or not C_KeyBindings.IsBindingContextActive(ctx)
  or C_KeyBindings.GetBindingContextForAction(voiceR3)~=ctx or C_KeyBindings.GetBindingContextForAction(ping)~=ctx
  or GetBindingAction('PADRSTICK',false,ctx)~=ping then return end
 local key=self:ControllerBindingKey('PADRSTICK','PADLTRIGGER')
 if not key or key=='PADRSTICK' then return end
 local function available(action)
  return not action or action=='' or action==ping or action==voiceR3
 end
 if available(GetBindingAction(key,false,ctx)) and available(GetBindingAction(key,true,ctx)) then return key end
end
local r3Owner=P.NewFrame('Frame')
local r3OverrideKey
-- Forever can hold its native left crossbar modifier while keyboard Shift
-- stays up. Observe the physical trigger without installing handlers on
-- Blizzard's ping frames or intercepting the controller's other buttons.
local physicalOwner=P.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
local armed,driverInstalled,waitForRelease=false,false,false
local function releasePhysical()
 if armed and not InCombatLockdown() then ClearOverrideBindings(physicalOwner) end
 armed=false
end
-- The chat keyboard consumes L2 as Shift. Forever can then deliver L2+R3
-- as plain R3 without ever dispatching a crossbar modifier event. Reserve
-- the ping button before either edge, including on the wheel and in Inbox.
-- The companion still checks both physical buttons before it records.
local function chatOwnsInput()
 return P.keyboardBindingsActive and P.open and not P.searchField and not P.browseKeys
end
local function updatePhysical()
 if InCombatLockdown() or not r3OverrideKey then return end
 local left=IsKeyDown('PADLTRIGGER')
 if waitForRelease then
  if left or IsKeyDown('PADRSTICK') then return end
  waitForRelease=false
 end
 local chat=chatOwnsInput()
 if P.padInactive and not chat then releasePhysical();return end
 if not chat and not left and not armed then return end
 local stick=IsKeyDown('PADRSTICK')
 if not chat and not left and not stick then releasePhysical();return end
 local ctx=Enum.BindingContext.GamepadModeInGameCore
 local controls=GamepadMode and GamepadMode.FrameControlsManager
 -- A window can take focus before the game's binding stack changes.
 -- The explicit chord stays enabled. Plain R3 belongs to the active UI.
 if P:TradeActive() or (controls and controls.isUIFocused)
  or P:AuctionBindingBusy(true)
  or (P.StudioModal and P:StudioModal()) then
  releasePhysical();return
 end
 local manager=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 local s=P.db and P.db.voiceOptions
 local focus=GetCurrentKeyBoardFocus()
 if not s or not s.enabled or s.pad~='RSTICK' or s.padMod~='LTRIGGER'
  or P.tvActionFailed or P.conflictingAddon or not manager or manager.currentCoreBindingActive~=true
  or not C_KeyBindings.IsBindingContextActive(ctx)
  or (focus and focus~=P.pttBox and not (chat and focus==P.typeBox) and not (P.CanDictateToField and P:CanDictateToField(focus)))
  or (P:IsOpen() and not chat) or P.voiceCapture
  or (P.optionsFrame and P.optionsFrame:IsShown()) or (P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown())
  or (not chat and IsKeyDown('PADRTRIGGER')) or GetBindingAction('PADRSTICK',false,ctx)~=ping
  or GetBindingAction(r3OverrideKey,true,ctx)~=voiceR3 then
  releasePhysical();return
 end
 -- A panel can push a non-core group before its SHOW event and before
 -- the manager updates the cached core flag. Inspect both before arming.
 if P:GameplayBindingsPending() then releasePhysical();return end
 if armed or stick or GetBindingAction('PADRSTICK',true,ctx)~=ping then return end
 SetOverrideBinding(physicalOwner,true,'PADRSTICK',voiceR3)
 armed=true
end
function P:ChatVoiceInputChanged()
 if not r3OverrideKey or not driverInstalled or InCombatLockdown() then return end
 if chatOwnsInput() then
  updatePhysical()
 elseif armed and not IsKeyDown('PADRSTICK') and not IsKeyDown('PADLTRIGGER') then
  releasePhysical()
 end
end
function P:VoiceR3Up()
 if armed and not chatOwnsInput() and not IsKeyDown('PADLTRIGGER') then releasePhysical() end
end
physicalOwner:RegisterEvent('PLAYER_LEAVING_WORLD')
physicalOwner:RegisterEvent('GAME_PAD_DISCONNECTED')
physicalOwner:RegisterEvent('PLAYER_REGEN_DISABLED')
physicalOwner:SetScript('OnEvent',function()
 releasePhysical()
 waitForRelease=true
end)
-- Wait for the game's modifier dispatch to finish before adjusting R3.
-- Polling alone misses a trigger and stick arriving in the same frame.
-- Never register in the native action bar callback list.
local watchedMode
local function afterCrossbar(side)
 -- Keep override cleanup out of the modifier post-hook during both
 -- edges of a window change. The ordinary frame poll still releases R3.
 if P.padInactive or not r3OverrideKey or (side~='left' and side~='right') then return end
 local controls=GamepadMode and GamepadMode.FrameControlsManager
 if P:AuctionBindingBusy(true) or controls and controls.isUIFocused or P:GameplayBindingsPending() then return end
 updatePhysical()
end
local function syncR3Override(key)
 -- In recovery, leave the Blizzard modifier dispatcher untouched.
 -- Keep the explicit chord and physical trigger polling on our own frame.
 if not P.nativeIsolation and key and IsKeyDown and RegisterStateDriver and GamepadMode and watchedMode~=GamepadMode
  and type(GamepadMode.OnCrossBarModifierChanged)=='function' and hooksecurefunc then
  if pcall(hooksecurefunc,GamepadMode,'OnCrossBarModifierChanged',afterCrossbar) then
   watchedMode=GamepadMode
  end
 end
 if r3OverrideKey==key then return end
 local previous=r3OverrideKey
 r3OverrideKey=key
 if previous then ClearOverrideBindings(r3Owner) end
 -- Mirror the gameplay binding on the temporary route, on both edges.
 if key then SetOverrideBinding(r3Owner,true,key,voiceR3) end
 releasePhysical()
 if key and IsKeyDown and RegisterStateDriver then
  if not driverInstalled then
   physicalOwner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
   RegisterStateDriver(physicalOwner,'combat','[combat] active; inactive')
   driverInstalled=true
  end
  physicalOwner:SetScript('OnUpdate',updatePhysical)
 else
  physicalOwner:SetScript('OnUpdate',nil)
 end
end
function P:ApplyVoiceBindings()
 if InCombatLockdown() or (not self.tvActionFailed and self:DeferTradeBindings()) then return end
 ClearOverrideBindings(voiceOwner)
 local nativeKey=self:RefreshR3Context()
 syncR3Override(nativeKey)
 if self.tvActionFailed then return end
 -- Recheck at PLAYER_LOGIN, once native bindings are loaded, and after
 -- opening-binding changes. Only unchecked new defaults may be reselected.
 local initial=self.db and self.db.voiceOptions
 if initial and initial.autoDefault then
  local chosen=self:UnusedVoiceDefault()
  initial.kind=chosen.kind;initial.key=chosen.key;initial.mods=chosen.mods;initial.keyName=chosen.keyName;initial.enabled=chosen.enabled~=false
 end
 if self.db and self.db.voiceOptions and self.db.voiceOptions.enabled then
  SetOverrideBindingClick(voiceOwner,true,self:VoiceBindingKey(),noop:GetName(),'LeftButton')
  local s=self.db.voiceOptions
  local primary
  if s.pad~='SHARE' or s.padMod~='NONE' then primary=self:VoicePadButton(s.pad) end
  local held=s.padMod and s.padMod~='NONE' and 'PAD'..s.padMod or nil
  primary=self:ControllerBindingKey(primary,held)
  if primary and primary~=nativeKey then
   local ctx=Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
   -- A declined chord also belongs to the other action on the fallback path.
   if not (ctx and s.pad=='RSTICK' and s.padMod=='LTRIGGER') then
    SetOverrideBindingClick(voiceOwner,true,primary,noop:GetName(),'LeftButton')
   end
  end
 end
end
function P:RefreshVoiceBindings() if self.db then self:ApplyVoiceBindings() end end
voiceOwner:RegisterEvent('PLAYER_LOGIN');voiceOwner:RegisterEvent('PLAYER_REGEN_ENABLED')
voiceOwner:RegisterEvent('UPDATE_BINDINGS')
function P:RecheckR3Bindings()
 -- A binding reload can replace the context entry after login. Never rewrite
 -- overrides from their own update event. Combat exit uses the full refresh.
 if P.tvActionFailed or P.r3Writing or P.r3CheckPending or InCombatLockdown() then return end
 if P.padInactive then P.r3CheckOnReturn=true;return end
 P.r3CheckOnReturn=nil
 P.r3CheckPending=true
 C_Timer.After(0,function()
  if P.padInactive then P.r3CheckOnReturn=true
  elseif not P.tvActionFailed and not InCombatLockdown() and P:AuctionBindingBusy() then
   P.auctionR3Pending=true
  elseif not P.tvActionFailed and not InCombatLockdown() and not P:DeferTradeBindings() then
   syncR3Override(P:RefreshR3Context())
  end
  P.r3CheckPending=nil
 end)
end
voiceOwner:SetScript('OnEvent',function(_,event)
 if event=='UPDATE_BINDINGS' then P.checkConnectionAt=GetTime()+1;P:RecheckR3Bindings() else P:RefreshVoiceBindings() end
end)
