local _,P=...
function P:VoiceBindingWarnings(s)
 local messages={};local keys={self:VoiceBindingKey(s)}
 local pad=self:VoicePadButton(s.pad)
 if pad then
  local chord=self:ControllerBindingKey(pad,s.padMod~='NONE' and 'PAD'..s.padMod or nil)
  if not chord then messages[#messages+1]='WoW does not expose this held modifier. Its native button action may also fire.' end
  keys[#keys+1]=chord or pad
 end
 if not s.enabled then return '' end
 for _,key in ipairs(keys) do
  for _,action in ipairs(self:BindingConflicts(key)) do
   messages[#messages+1]=key..' is bound to '..action..'.'
  end
 end
 if s.pad=='RSTICK' and s.padMod=='LTRIGGER' then
  messages[#messages+1]='Hold L2 first. Plain R3 keeps ping. Combat can still trigger ping with this combo.'
 end
 return table.concat(messages,'\n')
end
function P:VoiceConflictSignature(s)
 return self:VoiceBindingKey(s)..';'..s.pad..';'..s.padMod..';'..self:VoiceBindingWarnings(s)
end
function P:SaveVoiceWithWarnings()
 local s=self.pendingVoice;if not s then return end
 local warning=self:VoiceBindingWarnings(s);local signature=self:VoiceConflictSignature(s)
 if warning~='' and self.voiceConflictAccepted~=signature then
  self.voiceConflictAccepted=signature;self.voiceSave.text:SetText('Accept conflicts & reload')
  self.voiceInfo:SetText(warning..'\nChoose another binding, or activate Accept conflicts & reload to keep it.');return
 end
 local ok,why=self:SaveVoiceOptions(s);if not ok then self.voiceInfo:SetText(why);return end
 if self.db.voiceGuideStep then self.db.voiceGuideStep=4 end
 self:EndVoiceCapture();self:ShowReloadPrompt('saved')
end
function P:VoiceGuideText()
 local step=self.db.voiceGuideStep
 if step==1 then return 'Setup 1/4: use the Windows default or choose a named input under Microphone, then choose Setup next.' end
 if step==2 then return 'Setup 2/4: open Controls and choose a shortcut in the Push to talk row. To keep your current shortcut, choose Setup next.' end
 if step==3 then return 'Setup 3/4: Save & reload UI somewhere safe. This applies the microphone and PTT; setup resumes here after reload.' end
 if step==4 then return 'Setup 4/4: '..self:VoiceTestInstructions() end
 return 'Choose Guided setup for microphone, PTT, apply and a safe voice test.'
end
function P:PreviousVoiceGuide()
 local step=self.db.voiceGuideStep
 if type(step)~='number' or step<1 or step>4 then self.voiceInfo:SetText('Choose Guided setup to begin. Back returns to PadChat Options.');return end
 -- Going back changes only the guide, never saved microphone/PTT choices.
 self.db.voiceGuideStep=math.max(1,step-1)
 self.voiceGuide.text:SetText('Setup '..self.db.voiceGuideStep..'/4: next')
 self.voiceInfo:SetText(self:VoiceGuideText())
end
function P:NextVoiceGuide()
 local step=self.db.voiceGuideStep
 if not step or self.db.voiceGuideComplete then self.db.voiceGuideComplete=nil;step=1
 elseif step==1 then
  if self.pendingVoice.mic=='' then self.voiceInfo:SetText('Select a microphone first. Setup does not guess or switch your input.');return end
  step=2
 elseif step==2 then local why=self:VoiceShortcutProblem(self.pendingVoice);if why then self.voiceInfo:SetText(why);return end;step=3
 end
 self.db.voiceGuideStep=step;self.voiceGuide.text:SetText('Setup '..step..'/4: next')
 self.voiceInfo:SetText(self:VoiceGuideText())
end
function P:VoiceGuideChecked(state,words)
 if state=='test' and words~='' and self.db.voiceGuideStep==4 then
  self.db.voiceGuideStep=nil;self.db.voiceGuideComplete=true
  self.voiceGuide.text:SetText('Setup complete / restart')
 end
end
-- Mirror the installed speech worker's 125 UTF-8 byte prompt, including its
-- fixed prefix, comma separators and period. Never alter saved terms here.
function P:HintBudget(value)
 local used,total,bytes,seen=0,0,#'World of Warcraft. .',{}
 for word in (value or ''):gmatch('[^,]+') do
  word=word:match('^%s*(.-)%s*$'):gsub('%s+',' ')
  local key=word:lower()
  if word~='' and not seen[key] then
   seen[key]=true;total=total+1
   bytes=bytes+#word+(total==1 and 0 or 2)
   if bytes<=125 then used=total end
  end
 end
 return used,total
end
local packs={
 {label='Dungeons',value='Deadmines, Shadowfang Keep, Scarlet Monastery, Blackfathom Deeps, Razorfen Kraul'},
 {label='Group play',value='aggro, DPS, tank, healer, cooldown, debuff, dispel, interrupt, threat, resurrect'},
 {label='Trade and crafting',value='copper ore, linen cloth, light leather, peacebloom, silverleaf, enchanting, alchemy'},
 {label='Alliance travel',value='Stormwind, Ironforge, Darnassus, Westfall, Loch Modan, Elwynn Forest, Dun Morogh'},
 {label='Horde travel',value='Orgrimmar, Undercity, Thunder Bluff, Crossroads, Durotar, Mulgore, the Barrens'},
 {label='Built-in hints only',value=''},
}
function P:ChooseVoiceHints()
 self:UXPick('Spelling hints',packs,nil,function(value)
  local existing=self.pendingVoice.vocabulary or ''
  local function use(text)
   self.pendingVoice.vocabulary=text;self:UXRefresh()
   self.voiceInfo:SetText('Hints selected. Save and reload to apply them. Your speech model stays the same.')
  end
  local actions={}
  if existing~='' and value~='' then
   local merged=existing..', '..value
   local n,total=self:HintBudget(merged)
   if n==total and self:ValidVoiceWords(merged) then
    actions[#actions+1]={'Add to mine',function() use(merged) end}
   end
  end
  actions[#actions+1]={existing=='' and 'Use hints' or 'Replace mine',function() use(value) end}
  actions[#actions+1]={'Cancel',function() end}
  local info=value=='' and 'Use the built-in Warcraft hints only.' or value
  if existing~='' then
   info=info..'\n\nReplace mine removes your current custom words when you save.'
   if value~='' and #actions==2 then info=info..' Both lists together would exceed the hint limit.' end
  end
  self:UXDialog('Review spelling hints',info,actions)
 end)
end
function P:BeginVoiceWords()
 if self.voiceCapture then return end
 local vocabulary=self.pendingVoice.vocabulary or ''
 -- Only resume an interrupted edit on an explicit return to Edit hints.
 -- A newer vocabulary selection wins. Keep and Cancel still work as usual.
 local resume=self.parkedWordsBase==vocabulary
 self.parkedWordsBase=nil
 self.voiceWordsEditing=true;self.voiceWordsFrame:Show()
 if not resume then self.voiceWordsBox:SetText(vocabulary) end
 self.voiceWordsBox:SetFocus()
end
function P:EndVoiceWords(save)
 if save then
  local text=self.voiceWordsBox:GetText();local ok,why=self:ValidVoiceWords(text)
  if not ok then
   local warning=self.voiceWordsStatus or self.voiceInfo
   warning:SetText(why);return
  end
  self.pendingVoice.vocabulary=text
 end
 if self.voiceWordsBox and GetCurrentKeyBoardFocus()==self.voiceWordsBox then self.voiceWordsBox:ClearFocus() end
 self.voiceWordsEditing=false;if self.voiceWordsFrame then self.voiceWordsFrame:Hide() end
end
function P:ValidVoiceWords(text)
 if type(text)~='string' or #text>600 or text:find('[%c/;|"\\]') then return false,'Use comma-separated words/names, at most 600 bytes; no commands or control characters.' end
 local count=0
 for term in text:gmatch('[^,]+') do
  term=term:match('^%s*(.-)%s*$')
  if term~='' then count=count+1;if #term>60 or term:gsub('[\128-\255]',''):find("[^%w .'-]") then return false,'Use short words or player names, separated by commas.' end end
 end
 if count>32 then return false,'Use at most 32 custom words or names.' end
 return true
end
function P:BuildVoiceSetupControls(label,button)
 local f=self.voiceOptionsFrame
 self.voiceGuide=button(f,'Guided setup',340,-16,180,function() self:NextVoiceGuide() end)
 self.voiceWords=button(f,'WoW words / names',540,-16,180,function() self:BeginVoiceWords() end)
 table.insert(self.voiceControls,self.voiceGuide);table.insert(self.voiceControls,self.voiceWords)
 self.voicePrevious=button(f,'Previous setup step',270,-690,240,function() self:PreviousVoiceGuide() end)
 table.insert(self.voiceControls,self.voicePrevious)
 local edit=self.NewFrame('Frame',nil,f);self.voiceWordsFrame=edit;edit:SetAllPoints();edit:SetFrameStrata('TOOLTIP');edit:EnableMouse(true)
 local shade=edit:CreateTexture(nil,'BACKGROUND');shade:SetAllPoints();shade:SetColorTexture(.035,.054,.082,1)
 local field=edit:CreateTexture(nil,'ARTWORK');field:SetPoint('TOPLEFT',24,-229);field:SetSize(730,46);field:SetColorTexture(.115,.165,.235,1)
 label(edit,'Optional recognition hints',24,-80,690,40,22)
 label(edit,'Separate names or words with commas. Put the most important first.\nUp to 32 terms or 600 bytes can be saved. Only the first words that fit reach the speech model. Enter keeps your edits. Escape cancels.',24,-120,710,96)
 self.voiceWordsStatus=label(edit,'',24,-285,710,38,15)
 local box=self.NewFrame('EditBox',nil,edit);self.voiceWordsBox=box;box:SetSize(706,40);box:SetPoint('TOPLEFT',36,-232);box:SetFontObject(GameFontNormal);box:SetAutoFocus(false);box:SetMaxLetters(600)
 box:SetScript('OnEnterPressed',function() self:EndVoiceWords(true) end);box:SetScript('OnEscapePressed',function() self:EndVoiceWords(false) end)
 box:SetScript('OnTextChanged',function()
  if not self.voiceWordsStatus then return end
  local used,total=self:HintBudget(box:GetText())
  self.voiceWordsStatus:SetText(used==total and (total..' custom hints fit') or ('Only the first '..used..' of '..total..' fit. Shorten or reorder the list.'))
 end)
 button(edit,'Keep hints',24,-325,200,function() self:EndVoiceWords(true) end);button(edit,'Cancel',500,-325,200,function() self:EndVoiceWords(false) end);edit:Hide()
end
