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
local function searchText(box,mode)
 local text=box:GetText()
 if issecretvalue and issecretvalue(text) then return nil end
 if type(text)=='string' and not text:find('[|]') and not (mode=='multiline' and text:gsub('\n','') or text):find('[%c]') then return text end
end
function P:FindSearchField(focus)
 if focus and issecretvalue and issecretvalue(focus) then return end
 if focus and self.ExtraField then
  local b,l,mode=self:ExtraField(focus)
  if b and searchText(b,mode) then return b,l,nil,mode end
 end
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
local function sameField(p,field)
 if field.cancelled or p.StudioModal and p:StudioModal() then return false end
 local box,label,_,kind=p:FindSearchField(field.box)
 return box==field.box and kind==field.kind and label==field.label and searchText(box,kind)==field.original
  and (not field.kind or p:FieldContext(box)==field.context)
end
function P:SearchFieldReady()
 local field=self.searchField
 local focus=GetCurrentKeyBoardFocus()
 return field and not field.cancelled and not InCombatLockdown() and (not focus or focus==self.pttBox or field.kind=='recipient' and focus==field.box)
  and (field.number and self:CurrentNumberField(field.number) or not field.number
   and sameField(self,field))
end
function P:ApplySearchField()
 if self.tool or self.StudioModal and self:StudioModal() then return end
 if not self.open or not self.searchField or InCombatLockdown() or self.tvActionFailed then return end
 if not self:SearchFieldReady() then self:Close();return end
 local field,text=self.searchField,self:GetText()
 if not self.model:Accepts(text) then self:VoiceChannelNotice('Field limit reached. Shorten the text.');return end
 if field.kind=='recipient' then return self:SetRecipient(field,text) end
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
  and sameField(self,field) and not self.tvActionFailed and not text:find('|',1,true) then
  local ok=pcall(field.box.SetText,field.box,text)
  return ok and not self.tvActionFailed and searchText(field.box,field.kind)==text
 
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
-- Both shoulders already belong to the open keyboard. Defer their tap
-- until release so a menu cannot also change channel or jump to words.
local left,right='PADLSHOULDER','PADRSHOULDER'
local comboKeys={PADDUP=true,PADDLEFT=true,PADDRIGHT=true,PADDDOWN=true,PAD3=true,PAD4=true}
local function beginMenu(p,key)
 if p.menuHold or not p.CanHoldMenus or not p:CanHoldMenus(key) or not p:StudioReady() then return end
 p.repeatAction=nil
 p.menuHold={key=key,at=GetTime()}
 p:Refresh()
end
local function finishMenu(p,tap)
 local h=p.menuHold
 p.menuHold=nil
 if not h or not p.open or InCombatLockdown() or p.tool or not p:StudioReady() then return end
 if tap and not h.used and p:CanHoldMenus(h.key) then
  if h.key==left and GetTime()-h.at>=.4 then p:Wheel();return end
  if h.key==left or GetTime()-h.at<.4 then p:Act(actions[h.key]);return end
 end
 p:Refresh()
end
local function shoulderState()
 if not C_GamePad or not C_GamePad.GetActiveDeviceID or not C_GamePad.GetDeviceMappedState or not C_GamePad.ButtonBindingToIndex then return end
 local id=C_GamePad.GetActiveDeviceID()
 if not id then return end
 local ok,state=pcall(C_GamePad.GetDeviceMappedState,id)
 if ok and state and state.buttons then return state end
end
local function menuClick(p,b,key,down)
 if not p.CanHoldMenus then return end
 local h=p.menuHold
 if key==left or key==right then
  -- Windows handles the ordered shoulder hold. Consume both keyboard taps
  -- even if the user cancels or WoW loses focus before either release.
  if h and key~=h.key and not p.tool then
   h.used=true;b.pressed=down or nil;p.repeatAction=nil
   if h.key==right then p.keyboardHint:SetText('Windows desktop    Hold both until the countdown ends. Release to cancel.') end
   return true
  end
  if down and not b.pressed and not h then beginMenu(p,key);h=p.menuHold end
  if h and h.key==key then
   b.pressed=down or nil
   if not down then
    -- In release-only mode the shoulder can come up before the other
    -- button. Consume its pending release so Square cannot delete text.
    if key==right and not h.used and not p.tool then
     local state=shoulderState()
     for k in pairs(comboKeys) do
      if not p.buttons[k].pressed and p:MappedButtonDown(state,k) then
       p.buttons[k].pressed=true;h.used=true
       if p:CanHoldMenus(right) then p:OpenComboMenu(k) end
       break
      end
     end
    end
    finishMenu(p,true)
   end
   return true
  end
 end
 if not h and comboKeys[key] and not p.tool and not p.searchField and not p.buttons[right].pressed
  and p:MappedButtonDown(shoulderState(),right) then beginMenu(p,right);h=p.menuHold end
 if not h or h.used or not down and b.pressed then return end
 if h.key==right and comboKeys[key] then
  h.used=true;b.pressed=down or nil;p.repeatAction=nil
  if p:CanHoldMenus(right) then p:OpenComboMenu(key) end
  return true
 end
 -- A second, unrelated action cancels the pending shoulder tap.
 h.used=true
end
local function updateMenu(p,state)
 if not p.CanHoldMenus or InCombatLockdown() then return end
 local h=p.menuHold
 if h and not h.used and h.key==left and GetTime()-h.at>=.4 then
  h.used=true
  if p:CanHoldMenus(left) and p:StudioReady() then p:Wheel() end
 end
 -- Release-only clients need the mapped shoulder state. Never treat a
 -- mapped release as a tap, and ignore buttons held while opening.
 if not state or not state.buttons or not C_GamePad or not C_GamePad.ButtonBindingToIndex then return end
 if p.tool or p.searchField or p.invitePicking then return end
 if h then
  if p:MappedButtonDown(state,left) and p:MappedButtonDown(state,right) then h.used=true end
  if p:MappedButtonDown(state,h.key) then h.missing=nil
  elseif not h.missing then h.missing=GetTime()
  elseif GetTime()-h.missing>.12 then
   if h.used then p.buttons[left].pressed=nil;p.buttons[right].pressed=nil end
   finishMenu(p,false)
  end
 elseif not p.buttons[left].pressed and not p.buttons[right].pressed then
  if p:MappedButtonDown(state,right) then beginMenu(p,right)
  elseif p:MappedButtonDown(state,left) then beginMenu(p,left) end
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
 local bg=f:CreateTexture(nil,'BACKGROUND');self.studioBackground=bg;bg:SetAllPoints();bg:SetColorTexture(.035,.054,.082,.98)
 local paper=f:CreateTexture(nil,'ARTWORK');self.studioPaper=paper;paper:SetPoint('TOPLEFT',18,-54);paper:SetSize(744,106);paper:SetColorTexture(.085,.125,.175,1)
 border(f,0,.68,.52,.23);border(f,4,.28,.22,.14)
 local baseline=f:CreateTexture(nil,'BORDER');baseline:SetSize(740,1);baseline:SetPoint('TOPLEFT',20,-445);baseline:SetColorTexture(.25,.35,.43,1)
 local rail=f:CreateTexture(nil,'ARTWORK',nil,1);self.studioRail=rail;rail:SetSize(3,106);rail:SetPoint('TOPLEFT',18,-54);rail:SetColorTexture(.31,.79,.72,1)
 if self.MenuCrest then self:MenuCrest(f,18,-9,36) end
 self.title=label(f,'PadChat',23);self.title:SetPoint('TOPLEFT',62,-15);self.title:SetTextColor(1,.82,.35)
 self.channel=label(f,'Say',18);self.channel:SetPoint('TOPRIGHT',-210,-10);self.channel:SetSize(350,40);self.channel:SetJustifyH('RIGHT');self.channel:SetTextColor(.47,.94,.86)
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
   border(b,0,.28,.34,.39)
   b.text=label(b,'',row==1 and 17 or row==5 and 14 or 22);b.text:SetPoint('CENTER')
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
 self.sendButton:SetScript('PostClick',function() if P.CommitBNetKeyboardSend then P:CommitBNetKeyboardSend() end;if P.justSent then if P.RememberDraft then P:RememberDraft() end;P:SetText('');P:Close('sent') end end)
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
   if menuClick(P,button,key,down) then return end
   -- Some clients dispatch binding clicks only on release, or omit down.
   -- Handle those too, without acting twice on a full down/up sequence.
   if down then
    button.pressed=true;P:Act(action)
    if P.open and not P.tool and repeats[action] then P.repeatAction=action;P.repeatAt=GetTime()+.45 end
   else
    local wasPressed=button.pressed;button.pressed=nil
    if not wasPressed then P:Act(action) end
    if P.repeatAction==action then P.repeatAction=nil end
   end
  end);self.buttons[key]=b
 end
 -- The wheel owns the right stick only. Normal keyboard and picker movement
 -- still use the left stick. Keep separate fallback polling for each stick.
 local function routeStick(right,x,y)
  if not P.open or InCombatLockdown() then return end
  if P.tool and P.tool.wheel then
   if right then P:ToolStick(x,y) end
  elseif not right and not P:PartyPickerStick(y) and not (P.ToolStick and P:ToolStick(x,y)) and P.model:Stick(x,y,GetTime()) then
   P:Refresh()
  end
 end
 if f.EnableGamePadStick then
  f:EnableGamePadStick(true)
  f:SetScript('OnGamePadStick',function(_,stick,x,y)
   if stick=='Right' or stick=='Camera' then
    if P.tool and P.tool.wheel then P.tool.rightEventAt=GetTime();routeStick(true,x,y) end
   elseif stick=='Left' or stick=='Movement' then
    P.stickEvents=true;routeStick(false,x,y)
   end
  end)
 end
 f:SetScript('OnUpdate',function(_,dt)
  if not P.open then return end
  if P.searchField and not P:SearchFieldReady() then P:Close();return end
  if P.menuHold then updateMenu(P) end
  if P.PollBagLink then P:PollBagLink() end
  if P.repeatAction and GetTime()>=P.repeatAt then P:Act(P.repeatAction);P.repeatAt=GetTime()+.18 end
  P.pollAt=(P.pollAt or 0)+dt
  local wheel=P.tool and P.tool.wheel
  local poll=wheel and (not P.tool.rightEventAt or GetTime()-P.tool.rightEventAt>.15) or not wheel and not P.stickEvents
  local checkMenus=P.CanHoldMenus and not P.tool and not P.searchField and not P.invitePicking
  if (poll or checkMenus) and P.pollAt>=.03 and C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
   P.pollAt=0
   local id=C_GamePad.GetActiveDeviceID()
   if not id then return end
   local ok,state=pcall(C_GamePad.GetDeviceMappedState,id)
   if checkMenus and ok then updateMenu(P,state) end
   local stick=poll and ok and state and state.sticks and state.sticks[wheel and 2 or 1]
   if stick then routeStick(wheel,stick.x or 0,stick.y or 0) end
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
 if not self.bagLinks and not self:GetText():match('%S') then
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
 if self.invitePicking and self.partyPicker then self:DrawPartyPicker();return end
 local search=self.searchField
 if self.inviteReady and not search and self:GetText()~=self.inviteExact and not (self.inviteBattleNet and self:GetText()==self.inviteBattleNet.draft) then
  self.inviteReady=nil;self.inviteExact=nil;self.inviteBattleNet=nil
 end
 local first,second=self:ControllerHelp()
 if self.PadGlyph then
  local ps=self:ControllerBindingMode()=='sony'
  first=self:PadGlyph('PAD1',ps and 'Cross' or 'A')..' select    '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..' delete    '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..' space'
 end
 self.hint:SetText('D-pad / stick: move   '..first)
 local sony=self:ControllerBindingMode()=='sony'
 self.hint2:SetText(search and (sony and 'R1 words    L2 shift    R2 numbers    Options apply    Circle cancel' or 'RB words    LT shift    RT numbers    Start apply    B cancel') or second)
 if not search then self.db.draft=self:GetText() end
 if self.open and self.EditorInit and not self.model.numeric then self:EditorInit(self.model) end
 local words=self:GetText()
 if self.voiceDraft and words~=self.voiceDraft.before then self.voiceDraft.cancelled=true end
 self.preview:SetText(words=='' and (search and 'Type or dictate your search' or 'Type here or hold push-to-talk to draft a message.') or self.model.editor and self.model:Preview() or words)
 if words=='' then self.preview:SetTextColor(.72,.82,.92) else self.preview:SetTextColor(1,.98,.90) end
 self.keyboardHint:SetText(search and 'Type and apply, or hold push-to-talk to fill this field. Use the game’s Search button to submit.'
  or 'Close keeps your draft. Choose Send when ready.')
 if search and search.kind then
  self.keyboardHint:SetText('Edit here. Apply updates only this field. Finish in WoW.')
  if words=='' then self.preview:SetText('Enter '..search.label) end
 end
 if search and search.number then
  self.preview:SetText((self:GetText()=='' and 'Enter a number' or self:GetText())..
   (self.model.replaceNumber and '     First digit replaces this value' or ''))
  self.hint:SetText(sony and 'D-pad to move    Cross to select    Square to delete    Triangle to clear' or 'D-pad to move    A to select    X to delete    Y to clear')
  self.hint2:SetText(sony and 'L1 / R1    -1 / +1       Options to apply       Circle to cancel' or 'LB / RB    -1 / +1       Start to apply       B to cancel')
  self.keyboardHint:SetText('Apply changes the number only. Check the total in WoW before confirming.')
 end
 if search then self.channel:SetText(search.label)
 else
  self:RefreshDestination()
 end
 self.model.mailRecipient=search and search.kind=='recipient'
 self.model.friendPicker=not search and not self.inviteReady and self.FriendWhispers
 self.model.bagPicker=not search and self.BagItemMenu and C_Container and C_Container.GetContainerItemLink and not self.inviteReady
 local rows=self.model:Rows(search and {} or self.db.words)
 if search and search.kind=='recipient' then
  rows[5][5].label='Set To'
  if words=='' then self.preview:SetText('Choose Friends, type a character name or hold PTT.') end
  self.hint2:SetText(sony and 'R1 Friends     L2 shift     Options set To     Circle cancel' or 'RB Friends     LT shift     Start set To     B cancel')
  self.keyboardHint:SetText('Friends fills To. Names includes recent whispers. Review and send in WoW.')
 elseif not search and self.MailBox and self:MailBox() then
  rows[5][4]={label='Mail To',action='mailTo'}
  self.keyboardHint:SetText('Choose Mail To, then Friends to address mail. Send posts to chat.')
 end
 if not search and rows[5][4].action~='mailTo' and self.db.voiceOptions and self.db.voiceOptions.enabled then
  local undo=self.model.voiceUndo
  local shoulder=self:ControllerBindingMode()=='sony' and 'R1' or 'RB'
  local hint=undo and ('Draft only    '..shoulder..' then Select to undo voice') or 'Hold PTT to add words. Send when ready.'
  self.keyboardHint:SetText(hint..'     '..#words..' / 220 bytes')
  if self.WarcraftTheme and self:WarcraftTheme() then self.keyboardHint:SetTextColor(1,.82,.43) else self.keyboardHint:SetTextColor(.47,.94,.86) end
 else self.keyboardHint:SetTextColor(.85,.80,.69) end
 if not search and self.bagLinks then
  local labels={}
  for _,v in ipairs(self.bagLinks) do labels[#labels+1]=v.label end
  local preview=words=='' and '' or (self.model.editor and self.model:Preview() or words)..' '
  self.preview:SetText(preview..table.concat(labels,' '))
  self.preview:SetTextColor(1,.96,.83)
  self.keyboardHint:SetText(self:BagRouteBlocked() and 'Choose a WoW channel or character whisper to send item links. Battle.net is selected.'
   or 'Items to remove a link. Closing drops links and keeps your text.')
 elseif self.model.bagPicker and words=='' and rows[5][4].action~='mailTo' then
  self.keyboardHint:SetText('Choose Battle.net or Friends to whisper. Hold PTT to dictate.')
 end
 for r=1,5 do for c=1,10 do
  local b=self.keys[r][c];local key=rows[r][c]
  if key then
   local width=self.model.numeric and 158 or r==5 and (740-8*(#rows[r]-1))/#rows[r] or r==1 and 140 or 58
   local total=#rows[r]*(width+8)-8
   b:SetSize(width,49);b:ClearAllPoints();b:SetPoint('TOPLEFT',(780-total)/2+(c-1)*(width+8),-172-(r-1)*54)
   b.text:SetSize(width-6,46)
   b.text:SetText(key.label)
   if self.PaintKey then self:PaintKey(b,self.model.row==r and self.model.col==c,key.action=='send' or key.action=='apply' or key.action=='undoVoice' or key.action=='friends' or key.action=='mailFriends' or key.action=='bnetFriends' or key.action=='items' and self.WarcraftTheme and self:WarcraftTheme())
   elseif self.model.row==r and self.model.col==c then b.fill:SetColorTexture(1,.76,.23,1);b.text:SetTextColor(.12,.06,.01)
   elseif key.action=='send' or key.action=='apply' or key.action=='undoVoice' then
    b.fill:SetColorTexture(.035,.31,.30,1);b.text:SetTextColor(.88,1,.98)
   else b.fill:SetColorTexture(.115,.165,.235,1);b.text:SetTextColor(.96,.94,.86) end
   b:Show()
  else b:Hide() end
 end end
 local send=self.keys[5][5];self.sendButton:ClearAllPoints();self.sendButton:SetPoint('TOPLEFT',send,'TOPLEFT');self.sendButton:SetSize(send:GetSize())
 if self.open and not search and not self.tool then self.sendButton:Show() else self.sendButton:Hide() end
 if self.tool then self:DrawTools()
 elseif self.open and self.CanHoldMenus and not search and not self.inviteReady and not self.invitePicking then
  local l,r=sony and 'L1' or 'LB',sony and 'R1' or 'RB'
  local wheel,menus=self:CanHoldMenus(left),self:CanHoldMenus(right)
  if wheel or menus then
   self.hint:SetText('Stick / D-pad    '..first..(sony and '    Circle close' or '    B close'))
   self.hint2:SetText(l..(wheel and ' channel / hold for wheel' or ' channel')..'    '..r..(menus and ' words / hold for menus' or ' words')..
    (sony and '    L2 shift    R2 symbols    Options send' or '    LT shift    RT symbols    Start send'))
  end
  if self.menuHold and not self.menuHold.used then
   if self.menuHold.key==right then self:MenuHints(sony)
   else self.keyboardHint:SetText('Hold '..l..' for the channel wheel. Aim with the right stick.') end
  end
 end
 if not InCombatLockdown() then
  local target=not self.tool and not search and self.model.row==5 and self.model.col==5 and not self.invitePicking and self.sendButton:GetName() or self.buttons.PAD1:GetName()
  if self.open then SetOverrideBindingClick(self.keyboardOwner,true,'PAD1',target,'LeftButton') end
 end
end
function P:Open(searchBox)
 if self.reloadPrompt and self.reloadPrompt:IsShown() then return end
 if self.open then return end
 if self.tvActionFailed then self:Print('PadChat paused after a blocked action. Reload the interface when safe.');return end
 if InCombatLockdown() then self:Print('Open the keyboard outside combat. Voice typing remains separate.');return end
 local focus=GetCurrentKeyBoardFocus()
 if self.ExplainStack and self:ExplainStack() then return end
 if self.StudioModal and self:StudioModal() then return end
 if self.AdjustingNumber then
  local adjusting,stale=self:AdjustingNumber()
  self:EndNumberAdjust()
  if stale then return end
  searchBox=searchBox or adjusting
 end
 if not searchBox and not focus and self.HighlightedRecipient then searchBox=self:HighlightedRecipient() end
 local box,label,number,kind
 if searchBox or focus then box,label,number,kind=self:FindKeyboardField(searchBox or focus) end
 if (focus and focus~=box) or (searchBox and box~=searchBox) then self:Print('Finish the current text box first.');return end
 if box then
  local text=searchText(box,kind)
  if not text then return end
  local context=kind and self:FieldContext(box)
  if context and issecretvalue and issecretvalue(context) then return end
  if focus==box then box:ClearFocus() end
  if self.tvActionFailed or InCombatLockdown() or self:StudioModal() then return end
  if (GetCurrentKeyBoardFocus() and not (kind=='recipient' and GetCurrentKeyBoardFocus()==box)) or self:FindKeyboardField(box)~=box or searchText(box,kind)~=text or kind and self:FieldContext(box)~=context
   or (number and not self:CurrentNumberField(number)) then return end
  self.searchField={box=box,label=label,original=text,chatModel=self.model,number=number,kind=kind,context=context}
  self.model=self:NewModel(text)
  self.model.search=true;self.model.multiline=kind=='multiline'
  if number then
   self.model.numeric=true;self.model.replaceNumber=text~='';self.model.row=2;self.model.col=2
  end
  local bytes,letters=box:GetMaxBytes(),box:GetMaxLetters()
  self.model.maxBytes=bytes>0 and bytes or (kind=='multiline' and 2048 or nil)
  self.model.maxLetters=letters>0 and letters or nil
 end
 self:BuildUI();self.open=true;self.model.stickBlocked=true;self.model.stickDir=nil;self.stickEvents=false
 if self.PlaceKeyboard then self:PlaceKeyboard() end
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
 if self.bagCover then self.bagCover:Hide() end
 self.bagLinks=nil
 if self.invitePicking then self:HidePartyPicker() end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.model then self.model.voiceUndo=nil end
 self.routeConfirm=nil
 self.menuHold=nil
 self.open=false;self.slotPress=nil;if self.tool then self:CloseTools() end;self.repeatAction=nil;self.invitePicking=nil;self.inviteBattleNet=nil
 if self.searchField then self.model=self.searchField.chatModel;self.searchField=nil end
 if self.frame then self.frame:Hide() end
 if not InCombatLockdown() then ClearOverrideBindings(self.keyboardOwner);self.sendButton:Hide() else self.cleanupPending=true end
end
function P:Act(action)
 if not self.open or InCombatLockdown() then return end
 if self.StudioModal and self:StudioModal() or self.searchField and not self:SearchFieldReady() then self:Close();return end
 if self.tool then self:ToolAction(action);return end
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
 if self.invitePicking then self:PartyPickerAction(action);return end
 do
  if action=='left' then self.model:Move(-1,0)
  elseif action=='right' then self.model:Move(1,0)
  elseif action=='up' then self.model:Move(0,-1)
  elseif action=='down' then self.model:Move(0,1)
  elseif action=='select' then
   local picked=self.model:Select(GetTime())
   if picked=='edit' and self.EditMenu then self:EditMenu();return
   elseif picked=='wheel' and self.Wheel then self:Wheel();return
   elseif picked=='quick' and self.QuickMenu then self:QuickMenu();return
   elseif picked=='undoVoice' then
    local undo=self.model.voiceUndo
    if undo and self:GetText()==undo.after then
     self.model.voiceUndo=nil;self.draftRoute=undo.route;self.routeConfirm=nil
     if self.model.editor and self.model.back[#self.model.back] and self.model.back[#self.model.back].text==undo.before then self.model:Travel(false);self:Refresh() else self:SetText(undo.before) end;return
    end
   elseif picked=='bnetFriends' then self:FriendWhispers(true);return
   elseif picked=='friends' then self:FriendWhispers();return
   elseif picked=='items' then self:BagItemMenu();return
   elseif picked=='invite' and self.bagLinks then self:VoiceChannelNotice('Remove linked items before inviting.');return
   elseif picked=='mailFriends' then self:MailFriends();return
   elseif picked=='mailNames' then self:MailNames();return
   elseif picked=='mailTo' then self:OpenRecipient();return
   elseif picked=='invite' then self:ChooseInvite()
   elseif picked=='apply' then self:ApplySearchField();return
   elseif picked=='clear' then self:SetText('')
   elseif picked=='options' then self:ShowOptions();return
   elseif picked=='close' then self:Close();return end
  elseif action=='space' then self.model:Insert(' ')
  elseif action=='delete' then self.model:Delete()
  elseif action=='shift' then self.model.shift=not self.model.shift
  elseif action=='symbols' then self.model.numbers=not self.model.numbers
  elseif action=='suggest' and self.searchField and self.searchField.kind=='recipient' then self:MailFriends();return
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
 if self.bagLinks then return self:ItemMacro(prefix,text) end
 if prefix and not prefix:match('^/bnw ') and text:match('%S') then return prefix..' '..text end
end
function P:PrepareSend()
 self.justSent=false;self.bnKeyboardSend=nil
 if InCombatLockdown() then return end
 self.sendButton:SetAttribute('macrotext','')
 if self.invitePicking then return end
 if self.tvActionFailed or self.tool or self.StudioModal and self:StudioModal() then return end
 local draft=self:GetText()
 if self.bagLinks then
  if not self.open or self.searchField or self.inviteReady or not self:ConfirmDraftRoute() then return end
  self.sendButton:SetAttribute('macrotext',self:BuildMacroText() or '')
  return
 end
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
-- Party picker lives inside the keyboard frame. It borrows the keyboard's
-- existing actions only while visible and never owns a protected send button.
local PAGE=6
local function paint(t,c) t:SetColorTexture(c[1],c[2],c[3],1) end
local function ink(t,c) t:SetTextColor(c[1],c[2],c[3],1) end
local gold={1,.82,.43}
local white={.97,.97,1}
local quiet={.68,.75,.82}
local mint={.44,.94,.75}
local skins={
 Warcraft={{.062,.052,.046},{.18,.17,.15},{.36,.15,.04},{.57,.41,.22}},
 Dark={{.033,.051,.083},{.079,.113,.16},{.15,.17,.19},{.17,.22,.29}},
 Classic={{.082,.052,.034},{.16,.106,.066},{.25,.17,.076},{.32,.22,.11}},
 Contrast={{0,0,0},{.097,.097,.11},{.09,.155,.27},{.36,.38,.42}}
}
local function rect(f,x,y,w,h,c,layer)
 local t=f:CreateTexture(nil,layer or 'ARTWORK')
 t:SetPoint('TOPLEFT',f,'TOPLEFT',x,-y);t:SetSize(w,h);paint(t,c)
 return t
end
local function caption(f,x,y,w,h,size,color,align)
 local s=label(f,'',size)
 s:SetPoint('TOPLEFT',f,'TOPLEFT',x,-y);s:SetSize(w,h)
 s:SetJustifyH(align or 'LEFT');ink(s,color)
 if s.SetWordWrap then s:SetWordWrap(false) end
 return s
end
local function fit(s,value)
 s:SetText(value)
 if not s.IsTruncated then return end
 while #value>0 and s:IsTruncated() do
  local i=#value
  while i>1 and value:byte(i)>=128 and value:byte(i)<192 do i=i-1 end
  value=value:sub(1,i-1)
  s:SetText(value..'...')
 end
end
local function pickerButton(f,x,y,w,h,action)
 local b=P.NewFrame('Button',nil,f)
 b:SetPoint('TOPLEFT',f,'TOPLEFT',x,-y);b:SetSize(w,h)
 b.bg=rect(b,0,0,w,h,skins.Dark[2],'BACKGROUND')
 b.text=caption(b,3,0,w-6,h,16,gold,'CENTER')
 b:SetScript('OnClick',function() if P.invitePicking then P:Act(action) end end)
 b:SetScript('OnEnter',function() ink(b.text,white) end)
 b:SetScript('OnLeave',function() ink(b.text,gold) end)
 return b
end
function P:BuildPartyPicker()
 if self.partyPicker then return self.partyPicker end
 local f=self.NewFrame('Frame',nil,self.frame)
 self.partyPicker=f
 f:SetPoint('TOPLEFT',self.frame,'TOPLEFT',6,-6);f:SetSize(768,528)
 f:SetFrameLevel(self.frame:GetFrameLevel()+4);f:EnableMouse(true)
 f.base=rect(f,0,0,768,528,skins.Dark[1],'BACKGROUND')
 f.line=rect(f,16,78,736,1,skins.Dark[4])
 f.rule=rect(f,16,447,736,1,skins.Dark[4])
 local crest=f:CreateTexture(nil,'ARTWORK')
 crest:SetPoint('TOPLEFT',f,'TOPLEFT',19,-13);crest:SetSize(52,52)
 crest:SetTexture('Interface\\AddOns\\PadChat\\PadChatIconWarcraft')
 f.heading=caption(f,84,10,436,32,25,gold)
 f.heading:SetText('Invite a player')
 f.count=caption(f,85,43,426,22,16,quiet)
 f.filter=pickerButton(f,530,18,221,42,'space')
 f.empty=caption(f,28,203,712,50,21,white,'CENTER')
 f.tip=caption(f,26,253,716,40,17,quiet,'CENTER')
 f.rows={}
 for i=1,PAGE do
  local row=self.NewFrame('Button',nil,f)
  f.rows[i]=row
  row:SetPoint('TOPLEFT',f,'TOPLEFT',16,-(88+(i-1)*59));row:SetSize(736,54)
  row.rim=rect(row,0,0,736,54,gold,'BACKGROUND')
  row.fill=rect(row,1,1,734,52,skins.Dark[2],'BORDER')
  row.bar=rect(row,0,0,5,54,gold)
  row.arrow=caption(row,7,0,26,54,21,gold,'CENTER')
  row.nameText=caption(row,38,4,444,25,20,white)
  row.detail=caption(row,39,29,444,20,15,quiet)
  row.stateBG=rect(row,496,11,224,32,skins.Dark[1])
  row.state=caption(row,500,11,216,32,16,mint,'CENTER')
  row:SetScript('OnClick',function(b)
   if not P.invitePicking or not b.index or not b:IsShown() then return end
   P.inviteIndex=b.index;P:Act('select')
  end)
  row:SetScript('OnEnter',function(b)
   if P.invitePicking and b.index and P.inviteIndex~=b.index then ink(b.nameText,gold) end
  end)
  row:SetScript('OnLeave',function(b)
   if P.invitePicking and b.index and P.inviteIndex~=b.index then
    local e=P.inviteEntries[b.index];ink(b.nameText,e and e.reason and quiet or white)
   end
  end)
 end
 f.note=caption(f,20,453,729,25,16,quiet,'CENTER')
 f.back=pickerButton(f,16,485,147,33,'close')
 f.help=caption(f,168,482,355,38,16,white,'CENTER')
 f.prev=pickerButton(f,534,485,55,33,'channel')
 f.page=caption(f,589,482,108,38,16,quiet,'CENTER')
 f.next=pickerButton(f,697,485,55,33,'suggest')
 if f.EnableMouseWheel then
  f:EnableMouseWheel(true)
  f:SetScript('OnMouseWheel',function(_,delta)
   if P.invitePicking then P:Act(delta>0 and 'up' or 'down') end
  end)
 end
 return f
end
local function collect(p,keep)
 local selectable,other={},{}
 for _,e in ipairs(p:InviteRoster()) do
  local t=e.reason and other or selectable
  t[#t+1]=e
 end
 p.inviteTotal=#selectable+#other;p.inviteAvailable=#selectable
 if not p.inviteOnly then for _,e in ipairs(other) do selectable[#selectable+1]=e end end
 p.inviteEntries=selectable;p.inviteIndex=1
 if keep then for i,e in ipairs(selectable) do if e.key==keep then p.inviteIndex=i;break end end end
end
function P:DrawPartyPicker()
 local f=self.partyPicker
 local rows=self.inviteEntries
 if not self.invitePicking or not f or not rows then return end
 local wow=self.WarcraftTheme and self:WarcraftTheme()
 local skin=wow and skins.Warcraft or skins[(self.db.appearance or {}).theme] or skins.Dark
 paint(f.base,skin[1]);paint(f.line,skin[4]);paint(f.rule,skin[4])
 local sony=self:ControllerBindingMode()=='sony'
 local pages=math.max(1,math.ceil(#rows/PAGE))
 local page=math.ceil(self.inviteIndex/PAGE)
 f.count:SetText(self.inviteAvailable..' available   /   '..self.inviteTotal..' total')
 f.filter.text:SetText((sony and 'Triangle' or 'Y')..(self.inviteOnly and '    Show everyone' or '    Available only'))
 f.back.text:SetText(sony and 'Circle    Back' or 'B    Back')
 f.prev.text:SetText(sony and 'L1' or 'LB');f.next.text:SetText(sony and 'R1' or 'RB')
 for _,b in ipairs({f.filter,f.back,f.prev,f.next}) do paint(b.bg,skin[2]) end
 if pages>1 then
  f.page:SetText(page..' / '..pages);f.prev:Show();f.next:Show()
 else
  f.page:SetText('');f.prev:Hide();f.next:Hide()
 end
 if #rows==0 then
  f.empty:SetText(self.inviteTotal==0 and 'No players to show' or 'No available players right now')
  f.tip:SetText(self.inviteTotal==0 and 'Target a player or add a friend, then reopen Invite.' or 'Choose Show everyone to see why.')
 else f.empty:SetText('');f.tip:SetText('') end
 for i,b in ipairs(f.rows) do
  local index=(page-1)*PAGE+i
  local e=rows[index]
  if not e then b.index=nil;b:Hide()
  else
   b.index=index
   local on=index==self.inviteIndex
   local accent=on and gold or skin[2]
   paint(b.rim,accent);paint(b.bar,accent);paint(b.fill,on and skin[3] or skin[2])
   b.arrow:SetText(on and '>' or '')
   local primary=e.gameID and e.aliases[1] or e.name
   local secondary=e.gameID and ('Battle.net'..(e.name~=primary and '   /   '..e.name or '')) or 'WoW character'
   fit(b.nameText,primary);fit(b.detail,secondary)
   ink(b.nameText,on and gold or e.reason and quiet or white)
   ink(b.detail,on and white or quiet)
   paint(b.stateBG,e.reason and skin[1] or {.032,.205,.16})
   ink(b.state,e.reason and (e.reason=='Offline' and quiet or gold) or mint)
   fit(b.state,e.reason or 'Can invite')
   b:Show()
  end
 end
 if self.TrimPicker then self:TrimPicker(f,wow) end
 local selected=rows[self.inviteIndex]
 f.help:SetText(selected and ('D-pad / stick    Move'..(not selected.reason and (sony and '      Cross    Select' or '      A    Select') or '')) or '')
 f.note:SetText(self.inviteFeedback or (selected and (selected.reason and 'Select an available player to prepare an invitation.' or 'Select a player, then review and send the invitation.') or ''))
end
function P:ChooseInvite()
 if not self.open or self.searchField or self.tool or self.tvActionFailed or InCombatLockdown() then return end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 self.invitePicking=true;self.inviteOnly=false;self.inviteFeedback=nil
 self.repeatAction=nil;self.inviteStickArmed=false
 collect(self)
 local f=self:BuildPartyPicker()
 for _,row in ipairs(self.keys) do for _,key in ipairs(row) do key:Hide() end end
 self.sendButton:Hide();self.optionsButton:Hide();self.closeButton:Hide()
 if self.model.row==5 and self.model.col==5 then
  SetOverrideBindingClick(self.keyboardOwner,true,'PAD1',self.buttons.PAD1:GetName(),'LeftButton')
 end
 f:Show()
 self:Refresh()
end
function P:HidePartyPicker()
 self.invitePicking=nil;self.inviteEntries=nil;self.inviteFeedback=nil
 self.repeatAction=nil;self.model.stickBlocked=true;self.model.stickDir=nil
 if self.partyPicker then self.partyPicker:Hide();self.optionsButton:Show();self.closeButton:Show() end
end
function P:PartyPickerAction(action)
 local list=self.inviteEntries
 if not list or self.tvActionFailed then return end
 local current=list[self.inviteIndex]
 self.inviteFeedback=nil
 if action=='close' then self:HidePartyPicker();self:Refresh();return
 elseif action=='space' then
  self.inviteOnly=not self.inviteOnly;collect(self,current and current.key)
 elseif action=='select' and current then
  -- Never treat a missing roster entry as an invitation to a typed name.
  collect(self,current.key)
  local selected=self.inviteEntries[self.inviteIndex]
  if not selected or selected.key~=current.key or selected.name~=current.name or selected.guid~=current.guid or selected.reason~=current.reason then
   self.inviteFeedback='The player list changed. Choose again.'
  elseif selected.reason then self.inviteFeedback='Cannot invite this player right now.'
  elseif self:ConfirmInviteTarget(selected.key) then
   self:HidePartyPicker();self:Refresh();return
  else self.inviteFeedback='Player unavailable. Choose again.' end
 elseif #list>0 then
  local step=({up=-1,down=1,left=-PAGE,right=PAGE,channel=-PAGE,suggest=PAGE})[action]
  if step then self.inviteIndex=math.max(1,math.min(#list,self.inviteIndex+step)) end
 end
 self:DrawPartyPicker()
end
function P:PartyPickerStick(y)
 if not self.invitePicking then return false end
 if type(y)~='number' then return true end
 local now=GetTime()
 if math.abs(y)<.35 then self.inviteStickArmed=true;self.inviteStickDir=nil
 elseif self.inviteStickArmed and math.abs(y)>.6 then
  local dir=y>0 and 'up' or 'down'
  if dir~=self.inviteStickDir or now>=self.inviteStickAt then
   self.inviteStickAt=now+(dir==self.inviteStickDir and .18 or .43)
   self.inviteStickDir=dir;self:Act(dir)
  end
 end
 return true
end
function P:ConfirmInviteTarget(name)
 if not name or name:find('[%c/;|]') then return false end
 self.invitePicking=nil;self.inviteExact='/invite '..name;self.inviteReady=true;self:SetText(self.inviteExact);return true
end
function PadChat_Toggle()
 if P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then P.voiceOptionsFrame:Hide()
 elseif P.optionsFrame and P.optionsFrame:IsShown() then P.optionsFrame:Hide()
 elseif P.open then P:Close() else P:Open() end
end
