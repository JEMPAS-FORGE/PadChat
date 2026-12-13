local _,P=...
local actions={PADDLEFT='left',PADDRIGHT='right',PADDUP='up',PADDDOWN='down',PAD1='select',PAD2='close',PAD3='delete',PAD4='space',PADLSHOULDER='channel',PADRSHOULDER='suggest',PADLTRIGGER='shift',PADRTRIGGER='symbols'}
local repeats={left=true,right=true,up=true,down=true,delete=true}
local searchFields={
 {'Auction House','AuctionHouseFrame','SearchBar','SearchBox'},
 {'Bags','BagItemSearchBox'},
 {'Professions','ProfessionsFrame','CraftingPage','RecipeList','SearchBox'},
 {'Professions','ProfessionsFrame','CraftingPage','MinimizedSearchBox'},
 {'Settings','SettingsPanel','SearchBox'},
}
local function searchText(box)
 local text=box:GetText()
 if issecretvalue and issecretvalue(text) then return nil end
 if type(text)=='string' and not text:find('[%c]') then return text end
end
function P:FindSearchField(focus)
 local field,label
 for _,path in ipairs(searchFields) do
  local box=_G
  for i=2,#path do box=box and box[path[i]] end
  if box and (not focus or focus==box)
   and (not box.IsForbidden or not box:IsForbidden())
   and not box:IsProtected() and box:IsObjectType('EditBox') and box:IsVisible()
   and box:IsEnabled() and not box:IsPassword() and not box:IsNumeric()
   and not box:IsMultiLine() and searchText(box)~=nil then
   if field and field~=box then return nil end
   field,label=box,path[1]
  end
 end
 return field,label
end
function P:FindKeyboardField(box)
 if box and self.NumberField then
  local number=self:NumberField(box)
  if number then return box,number.label,number end
 end
 return self:FindSearchField(box)
end
function P:OpenSearch()
 if self.open then return end
 local box=self:FindSearchField(GetCurrentKeyBoardFocus())
 if box then self:Open(box)
 else self:Print('Select a supported search box first.') end
end
function P:SearchFieldReady()
 local field=self.searchField
 local focus=GetCurrentKeyBoardFocus()
 return field and not InCombatLockdown() and (not focus or focus==self.pttBox)
  and (field.number and self:CurrentNumberField(field.number) or not field.number
   and self:FindSearchField(field.box)==field.box and searchText(field.box)==field.original)
end
function P:ApplySearchField()
 if not self.open or not self.searchField or InCombatLockdown() or self.tvActionFailed then return end
 if not self:SearchFieldReady() then self:Close();return end
 local field,text=self.searchField,self:GetText()
 if not self.model:Accepts(text) then return end
 if field.number then
  local now=self:CurrentNumberField(field.number)
  local value=tonumber(text)
  if not now then self:Close();return end
  if not value or value<now.min or value>now.max then
   self.preview:SetText('Enter a whole number from '..now.min..' to '..now.max..'.')
   return
  end
  self:Close()
  return self:WriteNumber(now,text)
 end
 self:Close()
 if not InCombatLockdown() and not GetCurrentKeyBoardFocus()
  and self:FindSearchField(field.box)==field.box and searchText(field.box)==field.original then
  field.box:SetText(text)
  return true
 end
end
local function label(parent,text,size)
 local f=parent:CreateFontString(nil,'OVERLAY');f:SetFont('Fonts\\FRIZQT__.TTF',size or 18,'OUTLINE');f:SetText(text);return f
end
local function border(parent,inset,r,g,b)
 for _,edge in ipairs({'TOP','BOTTOM','LEFT','RIGHT'}) do
  local t=parent:CreateTexture(nil,'BORDER');t:SetColorTexture(r,g,b,1)
  if edge=='TOP' or edge=='BOTTOM' then
   t:SetHeight(2);t:SetPoint(edge..'LEFT',parent,edge..'LEFT',inset,edge=='TOP' and -inset or inset);t:SetPoint(edge..'RIGHT',parent,edge..'RIGHT',-inset,edge=='TOP' and -inset or inset)
  else
   t:SetWidth(2);t:SetPoint('TOP'..edge,parent,'TOP'..edge,edge=='LEFT' and inset or -inset,-inset);t:SetPoint('BOTTOM'..edge,parent,'BOTTOM'..edge,edge=='LEFT' and inset or -inset,inset)
  end
 end
end
function P:BuildUI()
 if self.frame then return end
 local f=self.NewFrame('Frame','PadChatKeyboard',UIParent);self.frame=f
 f:SetSize(780,540);P:FitPanel(f,780,540,125);f:SetFrameStrata('DIALOG');f:EnableMouse(true)
 -- Escape uses WoW's normal special-frame handling. Hiding by any route must
 -- also release our temporary controller bindings and keep the draft.
 UISpecialFrames=UISpecialFrames or {};table.insert(UISpecialFrames,'PadChatKeyboard')
 f:SetScript('OnHide',function() if P.open then P:Close() end end)
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.035,.054,.082,.98)
 local paper=f:CreateTexture(nil,'ARTWORK');paper:SetPoint('TOPLEFT',18,-54);paper:SetSize(744,106);paper:SetColorTexture(.085,.125,.175,1)
 border(f,0,.58,.40,.15);border(f,4,.28,.18,.07)
 self.title=label(f,'PadChat',24);self.title:SetPoint('TOPLEFT',20,-17);self.title:SetTextColor(1,.82,.35)
 self.channel=label(f,'Say',18);self.channel:SetPoint('TOPRIGHT',-210,-10);self.channel:SetSize(420,40);self.channel:SetJustifyH('RIGHT');self.channel:SetTextColor(.47,.94,.86)
 self.optionsButton=self.NewFrame('Button','PadChatOptionsButton',f)
 self.optionsButton:SetSize(82,30);self.optionsButton:SetPoint('TOPRIGHT',-108,-12)
 local optionsFill=self.optionsButton:CreateTexture(nil,'BACKGROUND');optionsFill:SetAllPoints();optionsFill:SetColorTexture(.13,.19,.26,1)
 border(self.optionsButton,0,.58,.40,.15)
 local optionsText=label(self.optionsButton,'Options',16);optionsText:SetPoint('CENTER');optionsText:SetTextColor(1,.89,.66)
 self.optionsButton:SetScript('OnClick',function() P:ShowOptions() end)
 self.closeButton=self.NewFrame('Button','PadChatClose',f)
 self.closeButton:SetSize(82,30);self.closeButton:SetPoint('TOPRIGHT',-16,-12)
 local closeFill=self.closeButton:CreateTexture(nil,'BACKGROUND');closeFill:SetAllPoints();closeFill:SetColorTexture(.30,.15,.08,1)
 border(self.closeButton,0,.58,.40,.15)
 local closeText=label(self.closeButton,'Close',16);closeText:SetPoint('CENTER');closeText:SetTextColor(1,.89,.66)
 self.closeButton:SetScript('OnClick',function() P:Close() end)
 self.preview=label(f,'',18);self.preview:SetPoint('TOPLEFT',30,-56);self.preview:SetSize(720,102);self.preview:SetJustifyH('LEFT')
 self.keys={}
 for row=1,5 do
  self.keys[row]={}
  for col=1,10 do
   local b=self.NewFrame('Button',nil,f);b:SetSize(58,49)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   border(b,0,.48,.32,.12)
   b.text=label(b,'',row==1 and 17 or row==5 and 18 or 22);b.text:SetPoint('CENTER')
   b:SetScript('OnClick',function() P.model.row=row;P.model.col=col;P:Act('select') end)
   self.keys[row][col]=b
  end
 end
 -- The last key ends 377 units below the top. Reserve a separate footer
 -- rather than drawing instructions behind those buttons.
 self.hint=label(f,'D-pad / stick: move   X: select   Square: delete   Triangle: space',15);self.hint:SetPoint('TOP',0,-456);self.hint:SetSize(740,20);self.hint:SetTextColor(.86,.84,.78)
 self.hint2=label(f,'L1: channel   R1: words   L2: shift   R2: 123   Options: send   Circle: close',14);self.hint2:SetPoint('TOP',0,-480);self.hint2:SetSize(740,20);self.hint2:SetTextColor(.86,.84,.78)
 self.keyboardHint=label(f,'Keyboard / mouse: click keys   F9: toggle   Esc or Close: close (keeps draft)',14);self.keyboardHint:SetPoint('TOP',0,-504);self.keyboardHint:SetSize(740,20);self.keyboardHint:SetTextColor(.86,.84,.78)
 self.sendButton=self.NewFrame('Button','PadChatSend',nil,'SecureActionButtonTemplate')
 self.sendButton:SetAttribute('type','macro');self.sendButton:RegisterForClicks('AnyUp')
 -- Match the registered release phase regardless of the player's combat
 -- action-button preference. Otherwise key-down users prepare but never send.
 self.sendButton:SetAttribute('useOnKeyDown',false)
 self.sendButton:SetSize(140,49);self.sendButton:SetFrameStrata('FULLSCREEN_DIALOG')
 self.sendButton:SetScript('PreClick',function() P:PrepareSend() end)
 self.sendButton:SetScript('PostClick',function() if P.CommitBNetKeyboardSend then P:CommitBNetKeyboardSend() end;if P.justSent then P:SetText('');P:Close('sent') end end)
 self.sendButton:Hide()
 self.applySearchButton=self.NewFrame('Button','PadChatApplySearch')
 self.applySearchButton:RegisterForClicks('AnyUp')
 self.applySearchButton:SetScript('OnClick',function() P:ApplySearchField() end)
 self.keyboardOwner=self.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate');self.buttons={}
 self.keyboardOwner:SetFrameRef('send',self.sendButton)
 self.keyboardOwner:SetAttribute('_onstate-combat',[[
  if newstate=='active' then
   self:ClearBindings()
   self:GetFrameRef('send'):Hide()
  end
 ]])
 RegisterStateDriver(self.keyboardOwner,'combat','[combat] active; inactive')
 for key,action in pairs(actions) do
  local b=self.NewFrame('Button','PadChatAction'..key);b:RegisterForClicks('AnyDown','AnyUp')
  b:SetScript('OnClick',function(button,_,down)
   if not P.open then return end
   if P.openingRelease==key then
    if not down then P.openingRelease=nil end
    return
   end
   -- Some clients dispatch binding clicks only on release, or omit down.
   -- Handle those too, without acting twice on a full down/up sequence.
   if down then
    button.pressed=true;P:Act(action)
    if P.open and repeats[action] then P.repeatAction=action;P.repeatAt=GetTime()+.45 end
   else
    local wasPressed=button.pressed;button.pressed=nil
    if not wasPressed then P:Act(action) end
    if P.repeatAction==action then P.repeatAction=nil end
   end
  end);self.buttons[key]=b
 end
 if f.EnableGamePadStick then
  f:EnableGamePadStick(true)
  f:SetScript('OnGamePadStick',function(_,stick,x,y)
   if stick=='Left' or stick=='Movement' then P.stickEvents=true;if P.model:Stick(x,y,GetTime()) then P:Refresh() end end
  end)
 end
 f:SetScript('OnUpdate',function(_,dt)
  if not P.open then return end
  if P.searchField and not P:SearchFieldReady() then P:Close();return end
  if P.repeatAction and GetTime()>=P.repeatAt then P:Act(P.repeatAction);P.repeatAt=GetTime()+.18 end
  P.pollAt=(P.pollAt or 0)+dt
  if not P.stickEvents and P.pollAt>=.03 and C_GamePad and C_GamePad.GetDeviceMappedState then
   P.pollAt=0;local id=C_GamePad.GetActiveDeviceID();local state=id and C_GamePad.GetDeviceMappedState(id)
   local stick=state and state.sticks and state.sticks[1]
   if stick and P.model:Stick(stick.x or 0,stick.y or 0,GetTime()) then P:Refresh() end
  end
 end)
 f:Hide()
end
local function routeKey(command)
 if not command then return 'unavailable' end
 return command..'|'..(P:ChannelIdentity(command) or '')
end
function P:RefreshDestination()
 local command,destination=self:VoiceDestination()
 local route=routeKey(command)
 if self.displayRoute~=route then self.routeConfirm=nil end
 self.displayRoute=route
 if not self:GetText():match('%S') then
  self.draftRoute=nil;self.routeConfirm=nil
 elseif not self.draftRoute and not self:GetText():match('^%s*/') then self.draftRoute=route end
 self.channel:SetText(destination or 'Unavailable channel')
end
function P:ConfirmDraftRoute()
 local command,label=self:VoiceDestination()
 local route=routeKey(command)
 if not command then
  self:RefreshDestination();self:VoiceChannelNotice(label or 'Choose another channel.');return false
 end
 if self.displayRoute==route and self.draftRoute==route then return true end
 local confirm=self.routeConfirm
 self:RefreshDestination()
 if confirm and confirm.route==route and confirm.text==self:GetText() and GetTime()<confirm.untilTime then
  self.draftRoute=route;self.routeConfirm=nil;return true
 end
 self.routeConfirm={route=route,text=self:GetText(),untilTime=GetTime()+6}
 self:VoiceChannelNotice('Destination changed to '..label..'. Nothing sent.\nPress Send again within 6 seconds to confirm.')
 return false
end
function P:Refresh()
 if not self.frame then return end
 local search=self.searchField
 local first,second=self:ControllerHelp()
 self.hint:SetText('D-pad / stick: move   '..first)
 self.hint2:SetText(search and 'R1: words   L2: shift   R2: 123   Options / Start: apply   Circle / B: cancel' or second)
 if not search then self.db.draft=self:GetText() end
 local words=self:GetText()
 if self.voiceDraft and words~=self.voiceDraft.before then self.voiceDraft.cancelled=true end
 self.preview:SetText(words=='' and (search and 'Type or dictate your search' or 'Type here or hold push-to-talk to draft a message.') or words)
 if words=='' then self.preview:SetTextColor(.72,.82,.92) else self.preview:SetTextColor(1,.98,.90) end
 self.keyboardHint:SetText(search and 'Type and apply, or hold push-to-talk to fill this field. Use the game’s Search button to submit.'
  or 'Close keeps your draft. Choose Send when ready.')
 if search and search.number then
  self.preview:SetText((self:GetText()=='' and 'Enter a number' or self:GetText())..
   (self.model.replaceNumber and '     First digit replaces this value' or ''))
  self.hint:SetText('D-pad: move    Cross / A: select    Square / X: delete    Triangle / Y: clear')
  self.hint2:SetText('L1 / R1: -1 / +1    Options / Start: apply    Circle / B: cancel')
  self.keyboardHint:SetText('Apply changes the number only. Check the total in WoW before confirming.')
 end
 if search then self.channel:SetText(search.label)
 else
  self:RefreshDestination()
 end
 local rows=self.model:Rows(search and {} or self.db.words)
 if not search and self.db.voiceOptions and self.db.voiceOptions.enabled then
  local undo=self.model.voiceUndo
  local shoulder=self:ControllerBindingMode()=='sony' and 'R1' or 'RB'
  local hint=undo and ('Draft only    '..shoulder..' then Select to undo voice') or 'Hold PTT to add words. Send when ready.'
  self.keyboardHint:SetText(hint..'     '..#words..' / 220 bytes')
  self.keyboardHint:SetTextColor(.47,.94,.86)
 else self.keyboardHint:SetTextColor(.85,.80,.69) end
 for r=1,5 do for c=1,10 do
  local b=self.keys[r][c];local key=rows[r][c]
  if key then
   local width=self.model.numeric and 158 or r==5 and (740-8*(#rows[r]-1))/#rows[r] or r==1 and 140 or 58
   local total=#rows[r]*(width+8)-8
   b:SetSize(width,49);b:ClearAllPoints();b:SetPoint('TOPLEFT',(780-total)/2+(c-1)*(width+8),-172-(r-1)*54)
   b.text:SetSize(width-6,46)
   b.text:SetText(key.label)
   if self.model.row==r and self.model.col==c then b.fill:SetColorTexture(1,.76,.23,1);b.text:SetTextColor(.12,.06,.01)
   elseif key.action=='send' or key.action=='apply' or key.action=='undoVoice' then
    b.fill:SetColorTexture(.035,.31,.30,1);b.text:SetTextColor(.88,1,.98)
   else b.fill:SetColorTexture(.115,.165,.235,1);b.text:SetTextColor(.96,.94,.86) end
   b:Show()
  else b:Hide() end
 end end
 if self.invitePicking then
  self.preview:SetText('Choose a friend with up/down; X confirms; Circle returns')
  local names={};for i=math.max(1,self.inviteIndex-1),math.min(#self.inviteChoices,self.inviteIndex+2) do
   local key=self.inviteChoices[i];names[#names+1]=(i==self.inviteIndex and '> ' or '  ')..(self.inviteLabels[key] or key)
  end
  self.preview:SetText(table.concat(names,'\n'));self.preview:SetHeight(250)
  for r=1,5 do for c=1,10 do self.keys[r][c]:Hide() end end;self.sendButton:Hide()
 else
  self.preview:SetHeight(102)
  local send=self.keys[5][5];self.sendButton:ClearAllPoints();self.sendButton:SetPoint('TOPLEFT',send,'TOPLEFT');self.sendButton:SetSize(send:GetSize())
  if self.open and not search then self.sendButton:Show() else self.sendButton:Hide() end
 end
 if not InCombatLockdown() then
  local target=not search and self.model.row==5 and self.model.col==5 and not self.invitePicking and self.sendButton:GetName() or self.buttons.PAD1:GetName()
  if self.open then SetOverrideBindingClick(self.keyboardOwner,true,'PAD1',target,'LeftButton') end
 end
end
function P:Open(searchBox)
 if self.open then return end
 if self.tvActionFailed then self:Print('PadChat paused after a blocked action. Reload the interface when safe.');return end
 if InCombatLockdown() then self:Print('Open the keyboard outside combat. Voice typing remains separate.');return end
 local focus=GetCurrentKeyBoardFocus()
 if self.AdjustingNumber then
  local adjusting,stale=self:AdjustingNumber()
  self:EndNumberAdjust()
  if stale then return end
  searchBox=searchBox or adjusting
 end
 local box,label,number
 if searchBox or focus then box,label,number=self:FindKeyboardField(searchBox or focus) end
 if (focus and focus~=box) or (searchBox and box~=searchBox) then self:Print('Finish the current text box first.');return end
 if box then
  local text=searchText(box)
  if focus==box then box:ClearFocus() end
  if GetCurrentKeyBoardFocus() or self:FindKeyboardField(box)~=box or searchText(box)~=text
   or (number and not self:CurrentNumberField(number)) then return end
  self.searchField={box=box,label=label,original=text,chatModel=self.model,number=number}
  self.model=self:NewModel(text)
  self.model.search=true
  if number then
   self.model.numeric=true;self.model.replaceNumber=text~='';self.model.row=2;self.model.col=2
  end
  local bytes,letters=box:GetMaxBytes(),box:GetMaxLetters()
  self.model.maxBytes=bytes>0 and bytes or nil
  self.model.maxLetters=letters>0 and letters or nil
 end
 self:BuildUI();self.open=true;self.model.stickBlocked=true;self.model.stickDir=nil;self.stickEvents=false
 self.frame:Show()
 local state
 if C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
  local ok,value=pcall(C_GamePad.GetDeviceMappedState,C_GamePad.GetActiveDeviceID());if ok then state=value end
 end
 for key,b in pairs(self.buttons) do
  -- Opening while a trigger is held must not turn its later release into
  -- a Shift/Symbols action in clients which send release-only clicks.
  b.pressed=self:MappedButtonDown(state,key) or nil
  SetOverrideBindingClick(self.keyboardOwner,true,key,b:GetName(),'LeftButton')
 end
 local confirm=box and self.applySearchButton or self.sendButton
 SetOverrideBindingClick(self.keyboardOwner,true,'PADFORWARD',confirm:GetName(),'LeftButton')
 self:Refresh()
end
function P:Close()
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.model then self.model.voiceUndo=nil end
 self.routeConfirm=nil
 self.open=false;self.repeatAction=nil;self.invitePicking=nil;self.inviteBattleNet=nil
 if self.searchField then self.model=self.searchField.chatModel;self.searchField=nil end
 if self.frame then self.frame:Hide() end
 if not InCombatLockdown() then ClearOverrideBindings(self.keyboardOwner);self.sendButton:Hide() else self.cleanupPending=true end
end
function P:Act(action)
 if not self.open or InCombatLockdown() then return end
 if self.searchField and not self:SearchFieldReady() then self:Close();return end
 if self.model.numeric then
  if action=='select' then
   local key=self.model.rows[self.model.row][self.model.col]
   if key.action then action=key.action end
  end
  if action=='channel' or action=='less' or action=='suggest' or action=='more' then
   local delta=(action=='less' or action=='channel') and -1 or 1
   local bounds=self:CurrentNumberField(self.searchField.number)
   if not bounds then self:Close();return end
   local value=(tonumber(self:GetText()) or 0)+delta
   if value>=bounds.min and value<=bounds.max then self.model.replaceNumber=nil;self:SetText(tostring(value)) end
   return
  elseif action=='space' or action=='clear' then self.model.replaceNumber=nil;self:SetText('');return
  elseif action=='apply' then self:ApplySearchField();return
  elseif action=='symbols' or action=='shift' then return end
 end
 if self.invitePicking then
  if action=='close' then self.invitePicking=nil
  elseif action=='up' or action=='down' then self.inviteIndex=math.max(1,math.min(#self.inviteChoices,self.inviteIndex+(action=='up' and -1 or 1)))
  elseif action=='select' then self:ConfirmInviteTarget(self.inviteChoices[self.inviteIndex]) end
 else
  if action=='left' then self.model:Move(-1,0)
  elseif action=='right' then self.model:Move(1,0)
  elseif action=='up' then self.model:Move(0,-1)
  elseif action=='down' then self.model:Move(0,1)
  elseif action=='select' then
   local picked=self.model:Select(GetTime())
   if picked=='undoVoice' then
    local undo=self.model.voiceUndo
    if undo and self:GetText()==undo.after then
     self.model.voiceUndo=nil;self.draftRoute=undo.route;self.routeConfirm=nil
     self:SetText(undo.before);return
    end
   elseif picked=='invite' then self:ChooseInvite()
   elseif picked=='apply' then self:ApplySearchField();return
   elseif picked=='clear' then self:SetText('')
   elseif picked=='options' then self:ShowOptions();return
   elseif picked=='close' then self:Close();return end
  elseif action=='space' then self.model:Insert(' ')
  elseif action=='delete' then self.model:Delete()
  elseif action=='shift' then self.model.shift=not self.model.shift
  elseif action=='symbols' then self.model.numbers=not self.model.numbers
  elseif action=='suggest' then self.model.row=1;self.model.col=1
  elseif action=='channel' and not self.searchField then
   if self.voiceDraft then self.voiceDraft.cancelled=true end
   -- An explicit keyboard cycle can move a public draft immediately.
   local public=self.draftRoute=='/s|' or self.draftRoute=='/y|'
   self:CycleVoiceChannel(true)
   if public then self.draftRoute=self.displayRoute end
  elseif action=='close' then self:Close();return end
 end
 self:Refresh()
end
function P:BuildMacroText()
 if self.invitePicking or self.searchField then return nil end
 if self.inviteBattleNet and self:GetText()==self.inviteBattleNet.draft then return '/ck invitekey '..self.inviteBattleNet.key end
 if self.inviteReady and self:GetText():match('^/invite ') then return self:GetText() end
 local prefix=self:VoiceDestination();local text=self:GetText():gsub('[\r\n|]',' ')
 if prefix and not prefix:match('^/bnw ') and text:match('%S') then return prefix..' '..text end
end
function P:PrepareSend()
 self.justSent=false;self.bnKeyboardSend=nil
 if InCombatLockdown() then return end
 self.sendButton:SetAttribute('macrotext','')
 if self.tvActionFailed then return end
 local draft=self:GetText()
 if self.open and not self.searchField and not self.invitePicking and draft:match('^%s*/') then
  self.sendButton:SetAttribute('macrotext','')
  if draft:find('[%c|]') then self:Print('Enter one emote on a single line.');return end
  -- Explicit selections from the Invite menu use the regular invite handler.
  if not (self.inviteReady and draft:match('^/invite ')) then
   local command,target=draft:match('^%s*(/%S*)%s*(.-)%s*$')
   local key=string.upper(command)
   local token=hash_EmoteTokenList and hash_EmoteTokenList[key]
   if not token and (key=='/LOL' or key=='/LAUGH') then token='LAUGH' end
   if not token then self:Print('Unknown keyboard emote. Try /lol, /wave or /dance.');return end
   -- Same return convention as the Forever chat editor: true means restricted.
   local ok,restricted=pcall(C_ChatInfo and C_ChatInfo.PerformEmote,token,target)
   self.justSent=ok and not restricted
   if not self.justSent then self:Print('WoW could not perform that emote. Your draft was kept.') end
   return
  end
 end
 if self.open and not self.searchField and not self.invitePicking and not draft:match('^%s*/') and draft:match('%S')
  and not self:ConfirmDraftRoute() then return end
 if not self.searchField and self:PrepareBNetKeyboardSend() then self.sendButton:SetAttribute('macrotext','');return end
 self.sendButton:SetAttribute('macrotext',self.open and self:BuildMacroText() or '')
end
function P:ChooseInvite()
 self.invitePicking=true;self.inviteChoices=self:QueryInviteNames('');self.inviteIndex=1
 if #self.inviteChoices==0 then self.invitePicking=nil;self:Print('No friends or recent whisper senders are available yet.') end
end
function P:ConfirmInviteTarget(name)
 if not name or name:find('[%c/;|]') then return false end
 self.invitePicking=nil;self.inviteReady=true;self:SetText('/invite '..name);return true
end
function PadChat_Toggle()
 if P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then P.voiceOptionsFrame:Hide()
 elseif P.optionsFrame and P.optionsFrame:IsShown() then P.optionsFrame:Hide()
 elseif P.open then P:Close() else P:Open() end
end
