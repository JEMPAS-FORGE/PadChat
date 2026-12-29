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
 if not P.InvalidDraft(text,mode=='multiline') then return text end
end
function P:FindSearchField(focus)
 if focus and issecretvalue and issecretvalue(focus) then return end
 if focus and self.FieldWriteLocked and self:FieldWriteLocked(focus) then return end
 if focus and self.AddonNoteContext and self:AddonNoteContext(focus) then
  if searchText(focus,'addonNote') then return focus,'Odd Jobs note',nil,'addonNote' end
  return
 end
 if focus and self.ExtraField then
  local b,l,mode=self:ExtraField(focus)
  if b and searchText(b,mode) then return b,l,nil,mode end
 end
 local field,label
 for _,path in ipairs(searchFields) do
  local box=_G
  for i=2,#path do box=box and box[path[i]] end
  if box and (not focus or focus==box)
   and (focus or not self.FieldWriteLocked or not self:FieldWriteLocked(box))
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
 if box then self:Open(box,true)
 else self:Print('Select a supported search box first.') end
end
-- Keyboard focus, the yellow arrow and the panel that owns the D-pad can
-- disagree while switching windows. Read the native state without calling
-- controller methods or changing bindings. Never persist frame references.
local function readPanel(box,expected)
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 if not mgr or not mgr.isUIFocused then return expected==nil end
 local nav=SmartNavigation
 local info=nav and nav.bindingActive~=false and nav.activeInfo
 local owner=mgr.focusedFrame
 if info and info.frame then
  if owner and owner~=info.frame then return false end
  owner=info.frame
 end
 if not owner then return expected==nil end
 if expected and expected~=owner then return false end
 local node=box
 for depth=1,20 do
  if not node or issecretvalue and issecretvalue(node) or node.IsForbidden and node:IsForbidden() then return false end
  if node==owner then return true,owner end
  node=node.GetParent and node:GetParent()
 end
 return false
end
function P:AuctionPanelMatches(box,expected)
 local ok,valid,owner=pcall(readPanel,box,expected)
 if ok and valid then return true,owner end
 return false
end
-- Mirror the native visible/clickable checks when interpreting a physical
-- Cross press. A cached currentButton can outlive its yellow arrow.
local function readArrow()
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 local nav=SmartNavigation
 if not mgr or not mgr.isUIFocused or not nav or nav.bindingActive==false or nav.isCursorSuspended then return end
 local target=nav.currentButton
 if not target or issecretvalue and issecretvalue(target) or target.IsForbidden and target:IsForbidden()
  or target.blockSmartNavClick or nav.GetAlpha and nav:GetAlpha()==0 then return end
 return target
end
function P:AuctionArrow()
 local ok,target=pcall(readArrow)
 if ok and target and self:AuctionPanelMatches(target) then return target end
end
-- Buy and item detail pages can reuse the very same SearchBar.
local function pageMatches(house,mode)
 if not house then return true end
 if AuctionHouseFrame~=house or house.IsForbidden and house:IsForbidden() then return false end
 local current=house.displayMode
 return not (issecretvalue and issecretvalue(current)) and current==mode
end
local function sameField(p,field)
 -- Closing the keyboard can synchronously close and reopen the same UI.
 -- A reused field with identical text still belongs to a different visit.
 if field.mailVisit and field.mailVisit~=(p.mailSession or 0) then return false end
 if field.auctionVisit and (not p.auctionOpen or field.auctionVisit~=p.auctionVisit
  or not p:AuctionPanelMatches(field.box,field.panel)) then return false end
 if not pageMatches(field.house,field.pageMode) then return false end
 if field.auction and p:AuctionBrowseBox()~=field.box then return false end
 if field.cancelled or p.StudioModal and p:StudioModal() then return false end
 local box,label,_,kind=p:FindSearchField(field.box)
 return box==field.box and kind==field.kind and label==field.label and searchText(box,kind)==field.original
  and (not field.kind or p:FieldContext(box)==field.context)
end
-- Only the shared Buy search or quantity selected when opening the keyboard may
-- keep native focus. The current visit, widget and text are checked separately.
local function ownsAuctionFocus(field,focus)
 return field and field.focusedAuction and focus==field.box
end
function P:SearchFieldReady()
 local field=self.searchField
 local focus=GetCurrentKeyBoardFocus()
 return field and not field.cancelled and not InCombatLockdown()
  and (field.auctionVisit or not (self.auctionOpen or self:AuctionReturning()))
  and (not field.auctionVisit or self.auctionOpen and field.auctionVisit==self.auctionVisit and not self:TradeActive())
  and (not focus or focus==self.pttBox or self.recipePanel and focus==self.recipePanel.recipeInput and self:RecipeInputActive()
   or ownsAuctionFocus(field,focus) or field.kind=='recipient' and focus==field.box)
  and (field.number and self:CurrentNumberField(field.number) or not field.number
   and sameField(self,field))
end
function P:ApplySearchField()
 if self.tool or self.StudioModal and self:StudioModal() then return end
 if not self.open or not self.searchField or InCombatLockdown() or self.tvActionFailed then return end
 if not self:SearchFieldReady() then self:Close();return end
 local field,text=self.searchField,self:GetText()
 -- Only a deliberate Search or ingredient selection may issue a Market
 -- query. Voice delivery stages the draft for review.
 if field.recipeEdit then return true end
 if field.market then self:VoiceChannelNotice('Review your words, then choose Search.');return true end
 local session=self.auctionVisit
 if not self.model:Accepts(text) then self:VoiceChannelNotice('Field limit reached. Shorten the text.');return end
 if field.kind=='recipient' then return self:SetRecipient(field,text) end
 if field.kind=='addonNote' and self:CheckAddonNote(field,text)==false then return end
 if field.number then
  local now=self:CurrentNumberField(field.number)
  local value=tonumber(text)
  if not now then self:Close();return end
  if not value or value<now.min or value>now.max then
   self.preview:SetText('Enter a whole number from '..now.min..' to '..now.max..'.')
   return
  end
  self:Close()
  if self.open or session~=self.auctionVisit or self:AuctionReturning() then return end
  return self:WriteNumber(now,text)
 end
 self:Close()
 -- The old field can remain visible even if another window opened
 -- and closed in a focus or hide callback.
 if self.open or session~=self.auctionVisit or self:AuctionReturning() then return end
 local focus=GetCurrentKeyBoardFocus()
 if not InCombatLockdown() and not (field.auctionVisit and self:TradeActive()) and (not focus or ownsAuctionFocus(field,focus))
  and sameField(self,field) and not self.tvActionFailed and not text:find('|',1,true) then
  if field.auction and self.TraceCore then self:TraceCore('before-fill') end
  -- Reapplying an unchanged search need not run native text-change callbacks.
  local ok=((field.auction or field.house) and text==field.original) or pcall(field.box.SetText,field.box,text)
  if field.auction and self.TraceCore then self:TraceCore('after-fill') end
  local applied=ok and not self.tvActionFailed and searchText(field.box,field.kind)==text
  if field.auction and self.TraceAuctionField then self:TraceAuctionField(applied and 'fill' or 'fill-failed') end
  if applied and field.kind=='addonNote' then return self:CommitAddonNote(field) end
  if applied and field.auction then
   self:RememberAuctionSearch(text)
  end
  return applied
 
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
-- Keep controller focus on our own buttons, independent of WoW's navigation
-- and the draft cursor. Returning never has to reconstruct a list position.
local function aboveFirstRow(p)
 local t,m=p.tool,p.model
 if t then
  if t.book then return not t.book.edit and (t.book.right and t.index or t.book.row)==1 end
  return not t.wheel and t.index<=(t.auction and 1 or 2)
 end
 return m.row==1 or m.row==2 and m.rows[1][1].empty
end
-- The caret lives in PadChat's preview. A pending move never changes the
-- edit selection, sends a message or takes keyboard focus from WoW.
local function hasDraft(p)
 local m=p.model
 return m and m.editor and m.text~='' and not m.numeric and not m.fix and not p.tool
  and not p.invitePicking and not p.inviteReady and not p.voiceCapture and not p.voiceDraft
end
local function cursorRepeat(p,top,action)
 return top=='cursor' and p.topKey=='cursor' and (action=='left' or action=='right')
end
function P:PlaceCaret()
 local m,c=self.model,self.caret
 if self.topKey~='cursor' or not c or c.model~=m or c.text~=m.text
  or not self.open or not hasDraft(self) or InCombatLockdown() then return false end
 m.pos=c.pos;m.anchor=nil
 if self.searchField then self.searchField.voiceID=nil end
 m.row=m.lastLetterRow or 2
 m.col=math.min(m.lastLetterCol or 5,#m.rows[m.row]);m.navX=nil;m.stickBlocked=true
 self.topKey=nil;self.caret=nil;self.repeatAction=nil
 return true
end
local function draftAction(p,k,action)
 local m=p.model
 if not hasDraft(p) then
  p.topKey=nil
 elseif k=='draft' then
  if action=='select' then
   p.topKey='cursor'
   p.caret={model=m,text=m.text,pos=m.pos or #m.text}
  elseif action=='up' then p.topKey='options'
  elseif action=='close' or action=='down' then p.topKey=nil end
 else
  local caret=p.caret
  if not caret or caret.model~=m or caret.text~=m.text then p.topKey=nil
  elseif action=='close' then p.topKey=nil
  elseif action=='select' then
   p:PlaceCaret()
  elseif action=='space' and p:CanFixWords() then
   p:FixWords(nil,caret.pos);return true
  elseif action=='channel' or action=='suggest' then
   caret.pos=m:StepWord(caret.pos,action=='suggest')
   p:DrawTopFocus()
   return true
  elseif action=='up' then caret.pos=0
  elseif action=='down' then caret.pos=#m.text
  elseif action=='left' or action=='right' then
   caret.pos=m:StepCaret(caret.pos,action=='right')
   p:DrawTopFocus()
   return true
  end
 end
 p.repeatAction=nil
 p:Refresh()
 return true
end
-- A destination is selectable only in an ordinary chat draft. It never
-- doubles as a channel control on a field, picker, purchase or invite.
local function channelAvailable(p)
 return p.open and not p.tool and not p.searchField and not p.invitePicking and not p.inviteReady
  and not p.model.fix and not p.model.numeric and not p.voiceDraft and not p.voiceCapture
  and not p.auctionOpen and not p.tvActionFailed and not InCombatLockdown()
end
local function showChannels(p)
 p:EndPhysicalTyping()
 if not channelAvailable(p) or p.topKey=='cursor' or (p.StudioModal and p:StudioModal()) or GetCurrentKeyBoardFocus() then return end
 p.topKey=nil;p.repeatAction=nil;p:Wheel()
end
local function topAction(p,action)
 local t,k=p.tool,p.topKey
 if p.invitePicking or t and (t.wheel or t.book and t.book.edit) then return end
 if k=='draft' or k=='cursor' then return draftAction(p,k,action) end
 if k=='channels' or k=='options' or k=='close' then
  if action=='select' then
   if k=='channels' then showChannels(p);return true end
   if k=='options' then p:ShowOptions(true) else p:Close() end
   return true
  elseif action=='left' or action=='right' then
   if channelAvailable(p) then
    local keys=action=='left' and {channels='close',options='channels',close='options'}
     or {channels='options',options='close',close='channels'}
    p.topKey=keys[k]
   else p.topKey=k=='options' and 'close' or 'options' end
  elseif action=='down' or action=='close' then
   p.topKey=action=='down' and (hasDraft(p) and 'draft' or t and (t.book and t.book.lastTop or t.auction=='ahList' and t.lastListTab)) or nil
  elseif action~='up' then
   p.topKey=nil
   return
  end
 elseif t and t.book then
  return p:BookTopAction(t,action)
 elseif t and t.auction=='ahList' and (k or action=='up' and aboveFirstRow(p)) then
  if not k then p.topKey=p.searchField.planRecipes and 'crafts' or 'missing'
  elseif action=='left' then p.topKey=k=='clearList' and 'crafts' or 'missing'
  elseif action=='right' then p.topKey=k~='missing' and t.canClear and 'clearList' or 'crafts'
  elseif action=='up' then t.lastListTab=k;p.topKey='options'
  elseif action=='down' or action=='close' then p.topKey=nil
  elseif action=='select' or action=='delete' then
   p.topKey=nil
   if k=='clearList' and action=='select' then p:ReviewClearList();return true end
   local crafts=k=='crafts'
   if action=='delete' then crafts=not p.searchField.planRecipes end
   p:ChooseListTab(crafts)
   return true
  else return true end
 elseif action=='up' and aboveFirstRow(p) then
  p.topKey=hasDraft(p) and 'draft' or 'options'
 else return end
 p.repeatAction=nil
 p:Refresh()
 return true
end
local function voiceShortcut(p,mode)
 local v=p.db.voiceOptions
 if not v or not v.enabled then return end
 if not mode or not p:PadHints() or v.pad=='NONE' then
  if v.keyName and v.keyName~='' and v.mods then return p:VoiceBindingKey(v) end
  return
 end
 local function button(code)
  local name=p.voiceButtonNames and p.voiceButtonNames[code]
  if not name or code=='NONE' then return end
  if code=='SHARE' then return mode=='sony' and 'Share / Create' or 'Back' end
  if mode=='xbox' and (code=='LSTICK' or code=='RSTICK') then return code=='LSTICK' and 'LS' or 'RS' end
  local ps,xbox=name:match('^(.-) / (.+)$')
  return ps and (mode=='sony' and ps or xbox) or name
 end
 local key,held=button(v.pad),button(v.padMod)
 if key then return (held and held..' + ' or '')..key end
end
function P:DrawTopFocus()
 local k=self.topKey
 if self.PaintKey then
  self:PaintKey(self.optionsButton,k=='options',true)
  self:PaintKey(self.closeButton,k=='close',true)
 end
 if k=='draft' or k=='cursor' then
  local ps=self:ControllerBindingMode()=='sony'
  local accept=self:PadGlyph('PAD1',ps and 'Cross' or 'A')
  local cancel=self:PadGlyph('PAD2',ps and 'Circle' or 'B')
  for _,edge in ipairs(self.draftBorder) do edge:Show() end
  if k=='cursor' and self.caret then
   local pos=self.caret.pos
   self.preview:SetText(self.model:Preview({first=pos,last=pos}))
   self.hint:SetText('Left / Right   Letter      '..(ps and 'L1 / R1' or 'LB / RB')..'   Word      Up   Start      Down   End')
   local fix=self:CanFixWords() and ('        '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'   Fix word') or ''
   self.hint2:SetText(accept..'   Type here'..fix..'        '..cancel..'   Cancel')
  else
   self.hint:SetText(accept..'   Move cursor')
   self.hint2:SetText('Down    Keyboard        Up    Options / Close')
  end
  local voice=k=='cursor' and voiceShortcut(self,self:ControllerBindingMode())
  local word=k=='cursor' and self.caret and self:CanFixWords() and self:CursorToken(self.caret.pos)
  local target=word and #word<=24 and ('Fix word   '..word..'      ') or ''
  if k=='draft' then
   self.keyboardHint:SetText('Use Left or Right to place the cursor, then choose Type here.')
  else
   self.keyboardHint:SetText(target..(voice and 'Hold '..voice..' to dictate here.' or ''))
  end
  return
 end
 if k=='channels' then
  local ps=self:ControllerBindingMode()=='sony'
  self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Choose a channel or whisper')
  self.hint2:SetText('Right  Options       Down  Return to draft')
  self.keyboardHint:SetText('Switch conversations without losing your draft.')
 elseif k=='options' or k=='close' then
  local ps=self:ControllerBindingMode()=='sony'
  self.hint:SetText('Left / Right    Choose      '..(ps and 'Cross' or 'A')..'    '..(k=='options' and 'Open settings' or 'Close PadChat'))
  self.hint2:SetText('Down    Previous row        '..(ps and 'Circle' or 'B')..'    Back')
  self.keyboardHint:SetText(self.searchField and 'Leaving this editor discards unapplied changes.' or 'Send is paused here. Move back to the keyboard to send.')
 elseif k=='clearList' then
  local ps=self:ControllerBindingMode()=='sony'
  self.hint:SetText('Left    Planned Crafts       '..(ps and 'Cross' or 'A')..'    Review clear list')
  self.hint2:SetText('Down    Return to list')
  self.keyboardHint:SetText('Clear planned quantities for this character. You’ll confirm first.')
 elseif k=='missing' or k=='crafts' then
  self.hint:SetText('Left / Right    Choose tab       '..(self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'    Open tab')
  self.hint2:SetText('Down    Return to list        Up    Options / Close')
  self.keyboardHint:SetText(k=='crafts' and 'Choose what to craft and how many times.' or 'See what you still need after counting your bags.')
 elseif not k and not self.tool and not self.model.fix and self.model.row==1 then
  local key=self.model.rows[1][self.model.col]
  local undo=self.model.voiceUndo
  if key and key.action=='fixName' and undo and undo.nameFix then
   local fix=undo.nameFix
   self.preview:SetText(self.model:Preview({first=fix.first,last=fix.last}))
   self.hint:SetText((self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'   Replace with '..fix.name..'       Down   Keyboard')
   self.keyboardHint:SetText('Only your draft changes. You can undo this edit.')
  elseif hasDraft(self) then
   self.hint:SetText('Up    Edit text        '..(self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'    Select        Down    Keyboard')
  elseif self.model.recipeFilter then
   self.hint:SetText((self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'    Filter     Down    Type')
  elseif self.model.auction then
   self.hint:SetText((self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'    Open wheel        Down    Type        Up    Options / Close')
  else
   self.hint:SetText('Left / Right    Choose        '..(self:ControllerBindingMode()=='sony' and 'Cross' or 'A')..'    Select        Up    Options / Close')
  end
 end
end
-- A release-only binding can target the new keyboard even though the
-- press belonged to the previous window. Send and Apply bypass the
-- ordinary action buttons, so they need the same protection as Cross.
local function confirmDown(p,state,key)
 if p:MappedButtonDown(state,key) then return true end
 if IsKeyDown then
  local ok,down=pcall(IsKeyDown,key)
  return ok and down
 end
end
local function inheritedConfirm(p,release)
 local held=p.inheritedConfirm
 if not held then return false end
 local state=shoulderState()
 if (held.cross and confirmDown(p,state,'PAD1')) or (held.start and confirmDown(p,state,'PADFORWARD')) then
  held.neutral=nil
 elseif (release and not (held.cross and held.start)) or (held.neutral and GetTime()-held.neutral>=.08) then
  -- If the old window swallowed the up event, recover after a short
  -- neutral interval. A poll may see neutral just before the click.
  -- Two held buttons can generate two release callbacks in one frame.
  p.inheritedConfirm=nil
 else
  held.neutral=held.neutral or GetTime()
 end
 return true
end
function P:ConfirmSearch()
  if inheritedConfirm(self,true) or self.voiceCapture or self.testingButtons or self.voiceWordsEditing then return end
  local t=P.tool
  if t and (t.auctionWheel or t.auction=='ahSales' or t.auction=='ahBought' or t.auction=='ahSummary' or t.auction=='ahActive' or t.auction=='ahSell' or t.auction=='ahCost' or t.auction=='ahClear' or t.auction=='ahGuide' or t.auction=='ahMatches' or t.auction=='ahFind') then return end
  if self.topKey then
   if t and t.book and self.topKey~='options' and self.topKey~='close' then P:Act('plan') end
   return
  end
  if t and t.auction then
   if t.order or t.review then return end
   if t.empty or not P.searchField or not P:SearchFieldReady() then return end
   if P.searchField.market and t.auction=='ahResults' then return end
   if t.book and (not t.book.right or P.searchField.market) then P:Act('plan');return end
   if t.auction=='ahUses' then return end
   if t.auction=='ahList' then
    if t.items[t.index].item then P:ShoppingUses(t) else P:Act('select') end
    return
   end
   local field=P.searchField
   local row=t.items[t.index]
   if not row then return end
   if t.viewListing then row.run() else P:Act('select') end
   -- A changed bag slot reopens the picker. Never apply a fallback draft.
   if P.tool or P.searchField~=field or P:GetText()~=row.label then return end
  end
  if P.searchField and P.searchField.recipeEdit then return P:FinishRecipeFilter(true) end
  if P.searchField and P.searchField.market then return P:RequestMarket(P:GetText()) end
  P:ApplySearchField()
end
-- Use a private input surface for auction editing from the first visit. Never install a
-- handler on the game's navigation frame, its binding groups or its rows.
-- Price and item-data refreshes can rebuild the ingredient array mid-press.
-- Check the selected recipe and ingredient, without requiring the old array.
local function sameRecipePress(p,press)
 local t=p.tool
 if not t or t~=press.tool or press.field~=p.searchField or press.top~=p.topKey or not p:RecipeInputActive()
  or p.order or p.voiceCapture or p.tvActionFailed or not p:SearchFieldReady() or p:StudioModal() then return end
 local b=t.book
 if press.group~=b.group or press.tab~=b.tab or press.recipe~=b.row or press.right~=b.right
  or press.recipeID~=(b.items[b.row] or {}).id
  or b.right and (press.index~=t.index or press.partID~=(t.items[t.index] or {}).item) then return end
 return true
end
-- A small underline lets the companion request the recipe destination.
-- Only the companion's normal microphone overlay may announce readiness.
function P:RecipeSquareHeld()
 local press=self.browseKeys and self.browseKeys.PAD3
 return type(press)=='table' and press.cue and self.recipeCue and self.recipeCue:IsShown()
  and GetTime()-press.filterAt<2 and sameRecipePress(self,press)
end
local function updateRecipeHold(p,press)
 if type(press)~='table' or not press.filterAt or press.filterHandled or GetTime()-press.filterAt<.45 then return end
 press.filterHandled=true
 if not sameRecipePress(p,press) then return end
 local v=p.db.voiceOptions
 if not v or not v.enabled or v.pad=='NONE' then
  p:VoiceChannelNotice('Enable controller dictation in Voice settings, or select the recipe filter to type.');return
 end
 if not p.recipeCue then
  local f=p.NewFrame('Frame',nil,p.recipePanel)
  f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetSize(240,56);f:SetFrameStrata('TOOLTIP')
  local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(f);bg:SetColorTexture(.03,.06,.12,1)
  local title=f:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  title:SetPoint('CENTER',f,'CENTER',0,14);title:SetText('Connecting to voice...')
  local note=f:CreateFontString(nil,'OVERLAY','GameFontHighlight')
  note:SetPoint('CENTER',f,'CENTER',0,-14);note:SetText('Keep holding until green')
  -- Use an even, thin rule at screen centre instead of a second microphone meter.
  for i=1,7 do
   local tick=f:CreateTexture(nil,'ARTWORK')
   tick:SetSize(8,4);tick:SetPoint('CENTER',f,'CENTER',(i-4)*10,0)
   if i==1 or i==4 or i==5 or i==7 then tick:SetColorTexture(1,.71,.08,1)
   else tick:SetColorTexture(.04,.85,.94,1) end
  end
  p.recipeCue=f
 end
 press.cue=true;p.recipeCue:Show()
end
function P:BeginBrowseInput()
 if not self.auctionOpen or not self.searchField
  or not self.frame.EnableGamePadButton or not self.frame.IsGamePadButtonEnabled then return end
 if not self.browseInput then
  local frame=self.NewFrame('Frame',nil,self.frame)
  frame:Hide()
  frame:SetAllPoints(self.frame)
  frame:SetScript('OnGamePadButtonDown',function(_,key)
   if not P.browseKeys or not P.open or InCombatLockdown() then return end
   P:NoteInput(true)
   if P.browseKeys[key] or P.openingRelease==key then return end
   if P.tool and P.tool.auctionWheel and P.tool.aimed then
    P.tool.aimed=nil;P.tool.waitForCenter=true
   end
   local action=actions[key]
   if not action and key~='PADFORWARD' then return end
   local top=P.topKey
   local book=P.tool and P.tool.book
   local matchPress=action=='space' and not P.tool and not top and P.searchField and P.searchField.auction
   local filterPress=action=='delete' and book and P:RecipeInputActive()
   local typePress=action=='select' and top=='recipeSearch' and P:RecipeInputActive()
   P.browseKeys[key]={filterAt=filterPress and GetTime(),backAt=action=='close' and GetTime(),tool=P.tool,top=top,index=P.tool and P.tool.index,
    matchAt=matchPress and GetTime(),field=(matchPress or filterPress or typePress) and P.searchField,
    draft=(matchPress or action=='select' or key=='PADFORWARD') and P:GetText(),
    row=P.model.row,col=P.model.col,items=P.tool and P.tool.items,recipe=book and book.row,right=book and book.right,edit=book and book.edit}
   if filterPress or typePress then
    local press=P.browseKeys[key]
    press.typePress=typePress
    press.group,press.tab=book.group,book.tab
    press.recipeID=(book.items[book.row] or {}).id
    press.partID=(P.tool.items[P.tool.index] or {}).item
   end
   if action=='up' or action=='down' or action=='left' or action=='right' or
    (action=='delete' and not P.tool) then
    P.browseKeys[key].moved=true
    P:Act(action)
    if cursorRepeat(P,top,action) or P.open and not P.topKey and not top and (not P.tool or action=='up' or action=='down') then
     P.repeatAction=action;P.repeatStart=GetTime();P.repeatAt=P.repeatStart+.45
    end
   end
  end)
  frame:SetScript('OnGamePadButtonUp',function(_,key)
   if not P.browseKeys then return end
   local press=P.browseKeys[key]
   P.browseKeys[key]=nil
   if P.openingRelease==key then P.openingRelease=nil;return end
   local action=actions[key]
   if P.repeatAction==action then P.repeatAction=nil end
   if key=='PAD3' and P.recipeCue then P.recipeCue:Hide() end
   if type(press)=='table' and press.filterAt and (press.filterHandled or GetTime()-press.filterAt>=.45) then return end
   if type(press)=='table' and press.typePress then
    if sameRecipePress(P,press) then P:EditRecipeFilter(P.tool) end
    return
   end
   if not press or press==true or press.moved or not P.open or InCombatLockdown()
    or press.top~=P.topKey or press.tool~=P.tool or press.index~=(P.tool and P.tool.index) then return end
   local book=P.tool and P.tool.book
   if action=='select' or key=='PADFORWARD' then
    if press.draft~=P:GetText() or press.row~=P.model.row or press.col~=P.model.col or press.items~=(P.tool and P.tool.items) or
     book and (press.recipe~=book.row or press.right~=book.right or press.edit~=book.edit) then return end
   end
   if press.filterAt then
    if not book or book.edit or press.field~=P.searchField or press.items~=P.tool.items
     or press.recipe~=book.row or press.right~=book.right or P.voiceCapture or P.order then return end
   end
   -- Don't carry a shoulder held during a pending order into its receipt.
   if action=='suggest' and P.tool and P.tool.order and press.items~=P.tool.items then return end
   if press.matchAt then
    if press.field~=P.searchField or press.draft~=P:GetText() or P.voiceCapture then return end
    if GetTime()-press.matchAt>=.5 and P.model.completion then P:ShowAuctionMatches();return end
   end
   -- A deliberate hold is handled once, on release, in PadChat only.
   -- Keep the normal cancel path for orders, quantity edits and dialogs.
   if press.backAt and GetTime()-press.backAt>=.55 and not P.topKey and P.searchField and P.searchField.auction and not P.searchField.recipeEdit
    and not P.order and not (P.tool and (P.tool.wheel or P.tool.order or P.tool.auction=='ahClear' or book and book.edit)) then
    P:BackToAuctionWheel(P.tool and P.tool.returnWheel);return
   end
   if action=='select' and P.tool and P.tool.order then
    if press.index==2 and not P.tool.armBuy then return end
    P:OrderPress(press.index,press.items[press.index]);return
   end
   if key=='PADFORWARD' then P:ConfirmSearch()
   elseif action then P:Act(action) end
  end)
  self.browseInput=frame
 end
 -- Acquire for one edit only. A callback may close or replace this edit
 -- while the input surface is being enabled.
 local panel=self.browseInput
 local edit=self.searchField
 local acquired=pcall(panel.EnableGamePadButton,panel,true)
 local ok,enabled=pcall(panel.IsGamePadButtonEnabled,panel)
 if not acquired or not ok or not enabled or not self.open or self.searchField~=edit
  or not self.auctionOpen or edit.auctionVisit~=self.auctionVisit or InCombatLockdown() then
  if not self.browseKeys then
   if InCombatLockdown() then self.releaseBrowsePending=true
   else pcall(panel.EnableGamePadButton,panel,false) end
  end
  return
 end
 self.browseKeys={}
 self.browseInput:Show()
 if self.TraceCore then self:TraceCore('browse-input') end
end
-- Only an explicit click or /pc type may give this edit box focus. The
-- ordinary draft model still owns undo, byte limits, recipients and sending.
local function canType(p)
 return channelAvailable(p) and p.model.editor and not p.topKey and not p.bagLinks
  and not p.voiceField and not p.voiceProbeToken and not p.directVoicePending
  and not p.menuHold and not p.pendingNativeWhisper and not p:StudioModal() and not p:TradeActive()
  and not p.testingButtons and not p.voiceWordsEditing and not p:AuctionReturning()
end
local function sameDraft(p,s)
 if not s or not canType(p) or s.model~=p.model or s.text~=p:GetText() then return false end
 local command=p:VoiceDestination()
 return command==s.command and p:ChannelIdentity(command)==s.channel
end
local function syncCaret(box,m)
 local pos=box.GetCursorPosition and box:GetCursorPosition() or #m.text
 if type(pos)=='number' and pos>=0 and pos<=#m.text then m.pos=pos;m.anchor=nil end
end
function P:EndPhysicalTyping()
 local s=self.physicalTyping
 if not s then return end
 self.physicalTyping=nil
 local box=self.typeBox
 if self.model==s.model and s.text==self:GetText() and box:GetText()==s.text then
  syncCaret(box,s.model)
  if s.text~='' then self.preview:SetText(s.model:Preview()) end
 end
 if GetCurrentKeyBoardFocus()==box then box:ClearFocus() end
 box:Hide();box:SetText('')
 self.preview:Show()
 if canType(self) then self.typeButton:Show() end
end
function P:BeginPhysicalTyping()
 if GetCurrentKeyBoardFocus() or not self.typeButton or not canType(self) then return end
 self:NoteInput(false)
 local command=self:VoiceDestination()
 if not command or self.InvalidDraft(self:GetText()) or self:HasVoiceRecord(self:GetText()) then return end
 local box,m=self.typeBox,self.model
 self.physicalTyping={model=m,text=m.text,command=command,channel=self:ChannelIdentity(command)}
 self.repeatAction=nil;self.routeConfirm=nil
 self.typeButton:Hide();self.preview:Hide()
 box:SetText(m.text);box:Show()
 if not GetCurrentKeyBoardFocus() and sameDraft(self,self.physicalTyping) then box:SetFocus() end
 if GetCurrentKeyBoardFocus()~=box then self:EndPhysicalTyping();return end
 if box.SetCursorPosition then box:SetCursorPosition(m.pos or #m.text) end
end
local function buildPhysicalTyping(p,f)
 local button=p.NewFrame('Button',nil,f)
 p.typeButton=button
 button:SetPoint('TOPLEFT',22,-57);button:SetSize(736,100);button:Hide()
 button:SetScript('OnClick',function() p:BeginPhysicalTyping() end)
 local hover=button:CreateTexture(nil,'OVERLAY')
 hover:SetPoint('BOTTOMLEFT',6,0);hover:SetSize(724,2);hover:SetColorTexture(.5,.9,.81,1);hover:Hide()
 button:SetScript('OnEnter',function() hover:Show() end)
 button:SetScript('OnLeave',function() hover:Hide() end)
 local box=p.NewFrame('EditBox',nil,f)
 p.typeBox=box
 box:SetAutoFocus(false);box:Hide();box:EnableMouse(true)
 box:SetPoint('TOPLEFT',32,-84);box:SetSize(716,42)
 box:SetFont('Fonts\\FRIZQT__.TTF',18,'OUTLINE');box:SetTextColor(1,.98,.90)
 local rule=box:CreateTexture(nil,'ARTWORK')
 rule:SetPoint('BOTTOMLEFT');rule:SetSize(716,2);rule:SetColorTexture(.5,.9,.81,1)
 local title=label(box,'Keyboard     /     Edit message',15)
 title:SetPoint('BOTTOMLEFT',box,'TOPLEFT',0,2);title:SetTextColor(1,.82,.43)
 local tip=label(box,'Enter to review     •     Click Send when ready     •     Esc to close and keep your draft',14)
 tip:SetPoint('TOPLEFT',box,'BOTTOMLEFT',0,-6);tip:SetTextColor(.85,.9,.96)
 box:SetScript('OnTextChanged',function(input,user)
  if not user then return end
  local s=p.physicalTyping
  if GetCurrentKeyBoardFocus()~=input or not sameDraft(p,s) then p:EndPhysicalTyping();return end
  local value=input:GetText()
  if value==s.text then return end
  if p.InvalidDraft(value) or p:HasVoiceRecord(value) or not s.model:Replace(value,0,#s.text) then
   input:SetText(s.text)
   if input.SetCursorPosition then input:SetCursorPosition(s.model.pos or #s.text) end
   p:VoiceChannelNotice('Edit skipped. Use one line within the message limit, without pipes or voice codes.')
   return
  end
  s.text=value;syncCaret(input,s.model)
  s.model.retryVoice=nil;p.routeConfirm=nil
  p:Refresh()
 end)
 box:SetScript('OnEditFocusLost',function() p:EndPhysicalTyping() end)
 box:SetScript('OnEnterPressed',function() p:EndPhysicalTyping() end)
 box:SetScript('OnEscapePressed',function() if p.physicalTyping then p:Close() end end)
 box:SetScript('OnHide',function() p:EndPhysicalTyping() end)
end
function P:BuildUI()
 if self.frame then return end
 local f=self.NewFrame('Frame','PadChatKeyboard',UIParent);self.frame=f
 f:SetSize(780,540);P:FitPanel(f,780,540,125);f:SetFrameStrata('DIALOG');f:EnableMouse(true)
 -- Consume wheel events over padding and partially filled pages too.
 if f.EnableMouseWheel then
  f:EnableMouseWheel(true)
  f:SetScript('OnMouseWheel',function(_,delta)
   if P.open and P.tool and P.tool.auction then P:AuctionScroll(delta) end
  end)
 end
 -- Escape uses WoW's normal special-frame handling. Hiding by any route must
 -- also release our temporary controller bindings and keep the draft.
 f:SetScript('OnHide',function() if P.open then P:Close() end end)
 local bg=f:CreateTexture(nil,'BACKGROUND');self.studioBackground=bg;bg:SetAllPoints();bg:SetColorTexture(.035,.054,.082,.98)
 local paper=f:CreateTexture(nil,'ARTWORK');self.studioPaper=paper;paper:SetPoint('TOPLEFT',18,-54);paper:SetSize(744,106);paper:SetColorTexture(.085,.125,.175,1)
 border(f,0,.68,.52,.23);border(f,4,.28,.22,.14)
 local baseline=f:CreateTexture(nil,'BORDER');baseline:SetSize(740,1);baseline:SetPoint('BOTTOMLEFT',20,94);baseline:SetColorTexture(.25,.35,.43,1)
 local rail=f:CreateTexture(nil,'ARTWORK',nil,1);self.studioRail=rail;rail:SetSize(3,106);rail:SetPoint('TOPLEFT',18,-54);rail:SetColorTexture(.31,.79,.72,1)
 if self.MenuCrest then self:MenuCrest(f,18,-9,36) end
 self.title=label(f,'PadChat',23);self.title:SetPoint('TOPLEFT',62,-15);self.title:SetTextColor(1,.82,.35)
 self.channel=label(f,'Say',18);self.channel:SetPoint('TOPRIGHT',-210,-10);self.channel:SetSize(350,40);self.channel:SetJustifyH('RIGHT');self.channel:SetTextColor(.47,.94,.86)
 -- The gold chevron belongs to the existing destination, so this
 -- doesn't add a row or move the keyboard or the secure Send button.
 local destinationButton=self.NewFrame('Button',nil,f)
 self.destinationButton=destinationButton
 destinationButton:SetPoint('TOPRIGHT',-193,-11);destinationButton:SetSize(367,34)
 destinationButton.line=destinationButton:CreateTexture(nil,'OVERLAY')
 destinationButton.line:SetPoint('BOTTOMRIGHT',-3,0);destinationButton.line:SetSize(90,2)
 destinationButton.line:SetColorTexture(1,.82,.33,1);destinationButton.line:Hide()
 for i=0,4 do
  local mark=destinationButton:CreateTexture(nil,'OVERLAY')
  mark:SetSize(11-2*i,1);mark:SetPoint('RIGHT',-3-i,2-i);mark:SetColorTexture(1,.82,.33,1)
 end
 destinationButton:SetScript('OnEnter',function(b) b.over=true;b.line:Show() end)
 destinationButton:SetScript('OnLeave',function(b) b.over=nil;if P.topKey~='channels' then b.line:Hide() end end)
 destinationButton:SetScript('OnClick',function() showChannels(P) end)
 destinationButton:Hide()
 self.optionsButton=self.NewFrame('Button','PadChatOptionsButton',f)
 self.optionsButton:SetSize(82,30);self.optionsButton:SetPoint('TOPRIGHT',-108,-12)
 local optionsFill=self.optionsButton:CreateTexture(nil,'BACKGROUND');optionsFill:SetAllPoints();optionsFill:SetColorTexture(.13,.19,.26,1)
 border(self.optionsButton,0,.58,.40,.15)
 local optionsText=label(self.optionsButton,'Options',16);optionsText:SetPoint('CENTER');optionsText:SetTextColor(1,.89,.66)
 self.optionsButton.fill,self.optionsButton.text=optionsFill,optionsText
 self.optionsButton:SetScript('OnClick',function() P:ShowOptions(true) end)
 self.closeButton=self.NewFrame('Button','PadChatClose',f)
 self.closeButton:SetSize(82,30);self.closeButton:SetPoint('TOPRIGHT',-16,-12)
 local closeFill=self.closeButton:CreateTexture(nil,'BACKGROUND');closeFill:SetAllPoints();closeFill:SetColorTexture(.30,.15,.08,1)
 border(self.closeButton,0,.58,.40,.15)
 local closeText=label(self.closeButton,'Close',16);closeText:SetPoint('CENTER');closeText:SetTextColor(1,.89,.66)
 self.closeButton.fill,self.closeButton.text=closeFill,closeText
 self.closeButton:SetScript('OnClick',function() P:Close() end)
 self.preview=label(f,'',18);self.preview:SetPoint('TOPLEFT',30,-56);self.preview:SetSize(720,102);self.preview:SetJustifyH('LEFT')
 buildPhysicalTyping(self,f)
 self.draftBorder={}
 for i,bounds in ipairs({{18,54,744,2},{18,158,744,2},{18,54,2,106},{760,54,2,106}}) do
  local edge=f:CreateTexture(nil,'OVERLAY')
  edge:SetPoint('TOPLEFT',bounds[1],-bounds[2]);edge:SetSize(bounds[3],bounds[4])
  edge:SetColorTexture(1,.79,.28,1);edge:Hide()
  self.draftBorder[i]=edge
 end
 self.keys={}
 for row=1,5 do
  self.keys[row]={}
  for col=1,10 do
   local b=self.NewFrame('Button',nil,f);b:SetSize(58,49)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   border(b,0,.28,.34,.39)
   b.text=label(b,'',row==1 and 17 or row==5 and 14 or 22);b.text:SetPoint('CENTER')
   -- The grid is reused when the auction window reopens. Only accept
   -- a mouse release on the same key and unchanged private edit.
   b:SetScript('OnMouseDown',function(_,button)
    if not P.browseKeys or button~='LeftButton' then return end
    P.browseKeys.mouse={key=b,field=P.searchField,draft=P:GetText(),label=b.text:GetText(),tool=P.tool}
   end)
   b:SetScript('OnClick',function(_,button)
    if not P.open then return end
    if P.browseKeys and button=='LeftButton' then
     local press=P.browseKeys.mouse
     P.browseKeys.mouse=nil
     if not press or press.key~=b or press.field~=P.searchField or press.draft~=P:GetText()
      or press.label~=b.text:GetText() or press.tool~=P.tool then return end
    end
    P.topKey=nil;P.repeatAction=nil;P.model.navX=nil;P.model.row=row;P.model.col=col;P:Act('select')
   end)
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
 self.sendButton:SetScript('PostClick',function()
  local pending=P.keyboardDispatch or P.bnKeyboardSend
  P.keyboardDispatch=nil
  if not InCombatLockdown() then P.sendButton:SetAttribute('macrotext','') end
  if P.CommitBNetKeyboardSend then P:CommitBNetKeyboardSend() end
  local done=P.justSent
  P.justSent=false
  if done and P.open and not P.searchField and (not pending or
   pending.model==P.model and pending.draft==P:GetText()) then
   if P.RememberDraft then P:RememberDraft() end
   P:SetText('');P:Close('sent')
  end
 end)
 self.sendButton:Hide()
 self.applySearchButton=self.NewFrame('Button','PadChatApplySearch')
 self.applySearchButton:RegisterForClicks('AnyUp')
 self.applySearchButton:SetScript('OnClick',function() P:ConfirmSearch() end)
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
   P:NoteInput(true)
   if key=='PAD1' and inheritedConfirm(P,not down) then button.pressed=nil;return end
   if P.openingRelease==key then
    if not down then P.openingRelease=nil end
    return
   end
   if P.punctHold and key~='PAD4' then P.punctHold.used=true end
   if key=='PAD4' and P.punctHold then
    if not down then
     local h=P.punctHold;P.punctHold=nil;button.pressed=nil
     if not h.used and h.model==P.model and h.text==P:GetText() and P:CanPunctuate() then
      if GetTime()-h.at>=.42 then P:PunctuationMenu() else P:Act('space') end
     end
    end
    return
   end
   if menuClick(P,button,key,down) then return end
   if key=='PAD4' and down and P.CanPunctuate and P:CanPunctuate() then
    P.punctHold={model=P.model,text=P:GetText(),at=GetTime()};P.repeatAction=nil;return
   end
   if not down and P.triggerHint==key then P.triggerHint=nil end
   -- Some clients dispatch binding clicks only on release, or omit down.
   -- Handle those too, without acting twice on a full down/up sequence.
   if down then
    local top=P.topKey
    if top and action=='select' then button.pressed=top;return end
    local removingWord=action=='delete' and P.model.fix
    if not P.tool and not P.topKey and not P.searchField and (action=='shift' or action=='symbols') then P.triggerHint=key end
    local editor=P.model
    button.pressed=true;P:Act(action)
    -- Next and mail friend selection can close and reopen PadChat inside
    -- this press. Opening clears key state. Consume the matching release
    -- so it cannot type the highlighted letter into the new editor.
    if action=='select' and P.open and P.model~=editor then button.pressed=true end
    if cursorRepeat(P,top,action) or not removingWord and P.open and not top and not P.topKey and (not P.tool or P.tool.auction and (action=='up' or action=='down')) and repeats[action] then P.repeatAction=action;P.repeatStart=GetTime();P.repeatAt=P.repeatStart+.45 end
   else
    local wasPressed=button.pressed;button.pressed=nil
    if not wasPressed or type(wasPressed)=='string' and wasPressed==P.topKey then P:Act(action) end
    if P.repeatAction==action then P.repeatAction=nil end
    if wasPressed and (action=='shift' or action=='symbols') and P.open and not P.tool and not P.searchField then P:Refresh() end
   end
  end);self.buttons[key]=b
 end
 -- Only the wheel reads the right stick. Keep normal typing on the left.
 local function moveStick(dir) P:Act(dir) end
 local function routeStick(x,y,right)
  if not P.open or InCombatLockdown() or type(x)~='number' or type(y)~='number' or x~=x or y~=y then return end
  if right then
   P.rightHeld=x*x+y*y>.12
   if P.tool and P.tool.wheel then P:ToolStick(x,y) end
   return
  end
  if P.tool and P.tool.wheel then return end
  if not P:PartyPickerStick(y) and not (P.ToolStick and P:ToolStick(x,y)) then
   P.model:Stick(x,y,GetTime(),moveStick)
  end
 end
 if f.EnableGamePadStick then
  f:EnableGamePadStick(true)
  f:SetScript('OnGamePadStick',function(_,stick,x,y)
   if x and y and x*x+y*y>.25 then P:NoteInput(true) end
   if stick=='Left' or stick=='Movement' then
    P.leftEventAt=GetTime();routeStick(x,y)
   elseif stick=='Right' or stick=='Camera' then
    P.rightEventAt=GetTime();routeStick(x,y,true)
   end
  end)
 end
 f:SetScript('OnUpdate',function(_,dt)
  if not P.open then return end
  if P.inheritedConfirm then inheritedConfirm(P,false) end
  if P.searchField and not P:SearchFieldReady() then P:Close();return end
  local square=P.browseKeys and P.browseKeys.PAD3
  updateRecipeHold(P,square)
  if P.recipeCue and P.recipeCue:IsShown() and not P:RecipeSquareHeld() then
   P.recipeCue:Hide()
   if type(square)=='table' and square.cue and sameRecipePress(P,square) then
    local v,names=P.db.voiceOptions,P.voiceButtonNames or {}
    local key=names[v.pad]
    if key and names[v.padMod] and v.padMod~='NONE' then key=names[v.padMod]..' + '..key end
    P:VoiceChannelNotice('Recipe voice did not connect. Try '..(key or 'your voice shortcut')..' or select the filter to type.')
   end
  end
  if P.menuHold then updateMenu(P) end
  local h=P.punctHold
  if h and not h.used and GetTime()-h.at>=.42 then
   h.used=true
   if P:CanPunctuate() and h.model==P.model and h.text==P:GetText() and not InCombatLockdown() then P:PunctuationMenu() end
  end
  if P.PollBagLink then P:PollBagLink() end
  if P.repeatAction and GetTime()>=P.repeatAt then
   -- Stop at the first row. Enter the controls only on a fresh press.
   if P.repeatAction=='up' and not P.invitePicking and aboveFirstRow(P) then P.repeatAction=nil
   else
    local action=P.repeatAction
    local fast=not P.tool and not P.invitePicking and not P.model.numeric
     and (action=='left' or action=='right' or action=='up' or action=='down')
    local held=GetTime()-(P.repeatStart or GetTime())
    P:Act(action)
    P.repeatAt=GetTime()+(fast and math.max(.085,.18-math.max(0,held-.85)*.09) or .18)
   end
  end
  P.pollAt=(P.pollAt or 0)+dt
  local wheel=P.tool and P.tool.wheel
  local poll=wheel and (not P.rightEventAt or GetTime()-P.rightEventAt>.15) or not wheel and not P.leftEventAt
  local checkMenus=P.CanHoldMenus and not P.tool and not P.searchField and not P.invitePicking
  if (poll or checkMenus) and P.pollAt>=.03 and C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
   P.pollAt=0
   local id=C_GamePad.GetActiveDeviceID()
   if not id then return end
   local ok,state=pcall(C_GamePad.GetDeviceMappedState,id)
   if checkMenus and ok then updateMenu(P,state) end
   local stick=poll and ok and state and state.sticks and state.sticks[wheel and 2 or 1]
   if stick then routeStick(stick.x or 0,stick.y or 0,wheel) end
  end
 end)
 f:Hide()
end
local function routeKey(command)
 if not command then return 'unavailable' end
 return command..'|'..(P:ChannelIdentity(command) or '')
end
-- Inactive conversations are session-only. No private text or recipient
-- history is added to SavedVariables. A passive destination change never
-- grants approval to send the old draft to the new recipient.
local function resumeTyping(m)
 -- A second Cross after choosing a conversation must never land on Send.
 if m.row==5 and m.col==5 then
  m.row,m.col=m.lastLetterRow or 2,m.lastLetterCol or 5
  m.navX=nil
 end
 m.stickBlocked=true;m.stickDir=nil
end
local function recoverConversation(p,key)
 if not p.conversations or p.bagLinks or p.inviteReady or p:GetText()~='' or p.searchField then return end
 for i,v in ipairs(p.conversations) do
  if v.key==key and v.model then
   p.model=table.remove(p.conversations,i).model
   resumeTyping(p.model)
   p.draftRoute=key;p.routeConfirm=nil;p.db.draft=p.model.text
   return
  end
 end
end
local channelColors={INSTANCE_CHAT={1,.62,.20},GUILD={.35,1,.40},PARTY={.60,.76,1},RAID={1,.59,.24},
 WHISPER={1,.58,1},BN_WHISPER={.38,.88,1},YELL={1,.47,.47},SAY={1,1,1}}
function P:SwitchDraft(old,previous,consume)
 local current=self.displayRoute
 if not current or current=='unavailable' or self.searchField then return end
 local m=self.model
 local label=self.lastRouteLabel
 -- A native chat event can move displayRoute while we're composing.
 -- Only park text under the original, known identity, never under the
 -- intervening recipient. Keep the real previous channel for rollback.
 local home=m.draftHome
 local channel=previous
 if not consume and home and home.key==self.draftRoute and home.key~=old and m.text:match('%S') then
  old,channel,label=home.key,home.channel,home.label
 end
 -- Two texts for a single destination can coexist after a passive
 -- change. Don't discard either one, even when the buffer is full.
 if not consume and m.text:match('%S') then
  for _,v in ipairs(self.conversations or {}) do
   if v.key==old and v.model and not self.bagLinks and not m.fix and not m.text:match('^%s*/') then
    self.voiceLastChannel=previous;self:RefreshDestination()
    self:VoiceChannelNotice('Another draft is saved here. Finish or clear this one first.');return false
   end
  end
 end
 if current==old then
  if consume then self:SetText('') end
  recoverConversation(self,current)
  return
 end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 self.repeatAction=nil;self.routeConfirm=nil
 local recent=self.conversations or {}
 self.conversations=recent
 if self.bagLinks or self.inviteReady or self.inviteBattleNet or m.fix or m.text:match('^%s*/')
  or (self.draftRoute and self.draftRoute~=old) or not old or old=='unavailable' then return end
 local restore,stored
 for i=#recent,1,-1 do
  if recent[i].key==current then restore=table.remove(recent,i).model
  elseif recent[i].key==old then
   if recent[i].model and (consume or not m.text:match('%S')) then stored=true
   else table.remove(recent,i) end
  end
 end
 if #recent>=12 then
  local free
  for i=#recent,1,-1 do if not recent[i].model then free=i;break end end
  if free then table.remove(recent,free)
  elseif m.text:match('%S') and not consume then
   self.voiceLastChannel=previous;self:RefreshDestination()
   self:VoiceChannelNotice('12 drafts saved. Finish one in Recent first.');return false
  end
 end
 if not stored and #recent<12 then
  table.insert(recent,1,{key=old,channel=channel or {chatType='SAY'},label=label,
   model=not consume and m.text:match('%S') and m or nil})
 end
 self.model=restore or self:NewModel('')
 resumeTyping(self.model)
 self.draftRoute=restore and current or nil
 self.db.draft=self.model.text
end
function P:RefreshDestination()
 local command,destination=self:VoiceDestination()
 local route=routeKey(command)
 if self.displayRoute~=route then self.routeConfirm=nil;self.lastRouteLabel=self.currentRouteLabel end
 self.currentRouteLabel=destination
 self.displayRoute=route
 if not self.bagLinks and not self:GetText():match('%S') then
  self.draftRoute=nil;self.routeConfirm=nil
 elseif not self.draftRoute and not self:GetText():match('^%s*/') then self.draftRoute=route end
 local m=self.model
 if not self.draftRoute then m.draftHome=nil
 elseif self.draftRoute==route and command and (not m.draftHome or m.draftHome.key~=route) then
  m.draftHome={key=route,label=destination,channel=self.voiceLastChannel or {chatType='SAY'}}
 end
 self.channel:SetText(destination or 'Unavailable channel')
 if self.destinationButton and self.channel.GetStringWidth then
  local width=math.max(76,math.min(350,self.channel:GetStringWidth()+6))
  self.destinationButton:SetSize(width+17,34)
  self.destinationButton.line:SetSize(width+14,2)
 end
 local v=self.voiceLastChannel or {chatType='SAY'}
 local kind=v.chatType=='REPLY' and v.replyType or v.chatType
 local c=ChatTypeInfo and ChatTypeInfo[kind]
 if c and c.r and c.g and c.b then self.channel:SetTextColor(c.r,c.g,c.b)
 else self.channel:SetTextColor(unpack(channelColors[kind] or {1,.88,.55})) end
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
local function bindCross(p,target)
 if p.keyboardBindingsActive and p.crossTarget~=target and not p.browseKeys
  and not InCombatLockdown() and not p:AuctionReturning() and not (p.auctionOpen and p:ManualAuctionInput()) then
  SetOverrideBindingClick(p.keyboardOwner,true,'PAD1',target,'LeftButton')
  p.crossTarget=target
 end
end
local keyTips={
 groupChat='Choose party, raid or a private whisper to a group member.',
 mailNext='Fill this field and continue. Review the letter in WoW.',
 friends='Choose a WoW friend to whisper.', bnetFriends='Choose a Battle.net friend to whisper.',
 items='Link a bag item in your message.',leader='Whisper a group leader before joining.',
 edit='Move, undo or correct text.',mailFriends='Choose a friend to fill To. You send the mail in WoW.',
 mailNames='Choose a recent character name for To.',ahWheel='Choose Market, Recipes, Sales or another auction tool.',
}
function P:Refresh()
 if not self.frame then return end
 if self.physicalTyping and not sameDraft(self,self.physicalTyping) then self:EndPhysicalTyping() end
 for _,edge in ipairs(self.draftBorder or {}) do edge:Hide() end
 if self.topKey=='cursor' and (not self.caret or self.caret.model~=self.model or self.caret.text~=self.model.text) then self.topKey=nil end
 if (self.topKey=='draft' or self.topKey=='cursor') and not hasDraft(self) then self.topKey=nil end
 if self.topKey~='cursor' then self.caret=nil end
 if self.destinationButton then
  local b=self.destinationButton
  if channelAvailable(self) and self.topKey~='cursor' then
   b:Show()
   if b.over or self.topKey=='channels' then b.line:Show() else b.line:Hide() end
  else
   b.over=nil;b:Hide()
   if self.topKey=='channels' then self.topKey=nil end
  end
 end
 if self.invitePicking and self.partyPicker then
  if self.typeButton then self.typeButton:Hide() end
  self:DrawPartyPicker();return
 end
 local search=self.searchField
 if self.inviteReady and not search and self:GetText()~=self.inviteExact and not (self.inviteBattleNet and self:GetText()==self.inviteBattleNet.draft) then
  self.inviteReady=nil;self.inviteExact=nil;self.inviteBattleNet=nil
 end
 local first=self:ControllerHelp()
 local controller=self:ControllerBindingMode()
 local talk=voiceShortcut(self,controller)
 if self.PadGlyph then
  local ps=controller=='sony'
  first=self:PadGlyph('PAD1',ps and 'Cross' or 'A')..' select    '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..' delete    '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..' space'
 end
 self.hint:SetText('D-pad  Move      '..first)
 local sony=controller=='sony'
 local confirm=sony and 'Options' or controller=='xbox' and 'Start' or 'Options / Start'
 local function shortcut(action) return '|cffffd36b'..confirm..'  '..action..'|r' end
 if search then
  self.hint2:SetText((sony and 'R1 words    L2 shift    R2 numbers    Circle cancel' or 'RB words    LT shift    RT numbers    B cancel')..'      '..shortcut('Apply'))
 else
  self.hint2:SetText((sony and 'L1 channel    R1 words    L2 shift    R2 symbols    Circle close' or 'LB channel    RB words    LT shift    RT symbols    B close')..'      '..shortcut('Send'))
 end
 if not search then self.db.draft=self:GetText() end
 if self.open and self.EditorInit and not self.model.numeric then self:EditorInit(self.model) end
 local words=self:GetText()
 if self.voiceDraft and words~=self.voiceDraft.before then self.voiceDraft.cancelled=true end
 local prompt=search and 'Type your search' or 'Type a message'
 if self.typeButton and canType(self) then
  if not self.physicalTyping then self.typeButton:Show() end
  if not self:PadHints() then prompt=talk and 'Click here to type, use the keys below' or 'Click here to type or use the keys below' end
 elseif self.typeButton then self.typeButton:Hide() end
 self.preview:SetText(words=='' and (prompt..(talk and ' or hold '..talk..' to dictate.' or '.')) or self.model.editor and self.model:Preview() or words)
 if words=='' then self.preview:SetTextColor(.72,.82,.92) else self.preview:SetTextColor(1,.98,.90) end
 self.keyboardHint:SetText(search and 'Apply fills the field. Choose Search in WoW when ready.'
  or 'Close keeps your draft. Choose Send when ready.')
 if not search and self.CanPunctuate and self:CanPunctuate() then
  self.keyboardHint:SetText('Hold '..self:PadGlyph('PAD4',sony and 'Triangle' or 'Y')..' for punctuation. Close keeps your draft.')
 end
 if search and search.kind then
  local value=self.bankOpen and search.label=='Bank search' and self.BankValue and self:BankValue()
  self.keyboardHint:SetText(value or 'Edit here. Apply updates only this field. Finish in WoW.')
  if words=='' then self.preview:SetText('Enter '..search.label..(talk and ' or hold '..talk..' to dictate.' or '.')) end
 end
 if search and search.number then
  self.preview:SetText((self:GetText()=='' and 'Enter a number' or self:GetText())..
   (self.model.replaceNumber and '     First digit replaces this value' or ''))
  self.hint:SetText('D-pad  Move      '..first:gsub(' space$',' clear'))
  self.hint2:SetText((sony and 'L1 / R1    -1 / +1       Circle cancel' or 'LB / RB    -1 / +1       B cancel')..'      '..shortcut('Apply'))
  local num=search.number
  local purpose=num.payment=='C.O.D.' and 'The recipient pays you. Review in WoW.'
   or num.payment=='Send money' and 'You pay the recipient. Review in WoW.'
   or num.mailVisit and 'Review the recipient and payment in WoW.' or num.money and 'Check the price before posting in WoW.'
   or num.buy and 'Review the purchase in WoW.' or (num.owner or num.saleID) and 'Review the listing in WoW.' or 'Check the total in WoW before confirming.'
  self.keyboardHint:SetText('Range '..num.min..' - '..num.max..'     '..purpose)
  if num.saleID and self.SaleTotalPreview then
   local ok,preview=pcall(self.SaleTotalPreview,self,num,self:GetText())
   if ok and preview then self.preview:SetText(self.preview:GetText()..'\n'..preview) end
  end
 end
 if search then self.channel:SetTextColor(1,.88,.55);self.channel:SetText(search.label)
 else
  self:RefreshDestination()
 end
 self.model.auction=search and search.auction
 self.model.market=self.model.auction and search.market
 self.model.showMarket=self.model.auction and self.MarketAvailable and self:MarketAvailable()
 self.model.auctionChatHelp=self.model.auction and self:ManualAuctionInput()
 self.model.completion=nil;self.model.matchCount=0
 local filter=search and search.recipeEdit
 local recipes=filter and self:RecipeMatches()
 self.model.recipeFilter=filter and (not words:match('%S') and 'All recipes' or #recipes==0 and 'No matches' or #recipes==1 and 'Show 1 match' or 'Show '..#recipes..' matches')
 if self.model.auction and not filter and not self.tool and self.AuctionPrediction then
  self.model.completion,self.model.matchCount=self:AuctionPrediction(words)
 end
 if self.model.auction then
  self.channel:SetText(search.market and 'Auction House  /  Market' or 'Auction House  /  WoW search')
  local apply=search.market and 'Search' or 'Apply'
  self.hint2:SetText((sony and 'L1  Bags      R1  Results      Circle  Back' or 'LB  Bags      RB  Results      B  Back')..'      '..shortcut(apply))
 elseif search and search.number and search.number.owner then
  self.hint2:SetText((sony and 'L1/R1 ±1     L2/R2 ±10     Circle cancel' or 'LB/RB ±1     LT/RT ±10     B cancel')..'      '..shortcut('Apply'))
 end
 self.model.mailRecipient=search and search.kind=='recipient'
 self.model.mailNext=nil
 if search and search.mailVisit and self.MailStep then
  local _,title=self:MailStep(search)
  self.model.mailNext=title
 end
 self.model.friendPicker=not search and not self.inviteReady and self.FriendWhispers
 self.model.leaderPicker=self.model.friendPicker and self.finderAtOpen
 self.model.groupPicker=self.model.friendPicker and self.groupAtOpen
 self.model.tradePicker=self.model.friendPicker and not self.bagLinks and self.traderAtOpen
 self.model.contactAction=nil
 if self.model.friendPicker and not self.bagLinks and not self.auctionOpen and not self.model.leaderPicker and not self.model.tradePicker then
  if self.displayRoute and (self.displayRoute:match('^/w ') or self.displayRoute:match('^/bnw ')) then
   if self.IncomingLines and self:IncomingLines(self.displayRoute) then self.model.contactAction={label='Messages',action='readMessages'} end
  elseif self.chatNameAtOpen and self:RecentTell(60)==self.chatNameAtOpen then
   self.model.contactAction={label='From chat',action='fromChat'}
  elseif self.AddonShortcut and self:AddonShortcut() then self.model.contactAction={label='Navigate',action='addonNav'}
  elseif self.targetAtOpen then self.model.contactAction={label='Target',action='targetMenu'}
  elseif self.CanLaunchAddons and self:CanLaunchAddons() then self.model.contactAction={label='AddOns',action='addonWheel'} end
 end
 self.model.bagPicker=not search and self.BagItemMenu and C_Container and C_Container.GetContainerItemLink and not self.inviteReady
 self.model.mailShortcut=not search and not self.model.fix and self.MailBox and self:MailBox() and true or false
 self.model.smartTyping=not search and not self.invitePicking and not self.inviteReady and not self.inviteBattleNet and not self.model.numeric
 local rows=self.model:Rows(search and {} or self.db.words)
 local retry=self.DraftRetry and self:DraftRetry()
 if retry then
  if rows[1][1].empty then rows[1]={} end
  if #rows[1]>=5 then
   for i=#rows[1],1,-1 do
    if rows[1][i].word then table.remove(rows[1],i);break end
   end
  end
  table.insert(rows[1],1,{action='retryVoice',label='Retry voice'})
  rows[1][6]=nil
 end
 if filter and not self.tool then
  self.channel:SetText(filter.group.name..'  /  Recipes')
  self.hint2:SetText((sony and 'Circle  Cancel' or 'B  Cancel')..'       '..shortcut('Filter'))
  if words=='' then self.preview:SetText(talk and 'Type a recipe or hold '..talk..' to dictate.' or 'Type a recipe name.') end
  self.keyboardHint:SetText(not words:match('%S') and 'Filter this profession by recipe name.'
   or recipes[1] and 'Closest match    '..recipes[1].name or 'No matches. Try a shorter name.')
 elseif self.model.auction and not self.tool then
  local key=rows[self.model.row] and rows[self.model.row][self.model.col]
  local tip=not self.topKey and key and key.action=='ahWheel' and (self:PadHints() and ('Hold '..(sony and 'Circle' or 'B')..' to open the wheel from a list or keyboard.') or 'Click Auction wheel for Recipes, Sales, Recent and Bags.')
  local nextStep=search.market and 'Search shows prices here.' or 'Apply fills the box. Then choose Search in WoW.'
  if words=='' then
   if search.market then
    local prompt=talk and 'Type an item or hold '..talk..' to dictate.' or 'Type an item or recipe name.'
    self.preview:SetText(prompt..'\n'..(self:PadHints() and (sony and 'X' or 'A')..' on Auction wheel opens Recipes, Sales and more.' or 'Click Auction wheel for Recipes, Sales, Recent and Bags.'))
   else self.preview:SetText(tip and ('|cffffd46a'..key.label..'|r\n'..tip) or (talk and 'Type an item or hold '..talk..' to dictate.' or 'Type an item or recipe name.')) end
  end
  local match=self.model.completion
  local caption=match and (#match<=42 and match or 'Choose an item name')
  self.keyboardHint:SetText(key and key.action=='findRecipes' and 'Find this text in your professions. No auction search.'
   or key and key.action=='ahMarket' and (search.market and "Keep your text. Choose Apply next to fill WoW's search box." or 'Keep your text. Choose Search in Market to see prices.')
   or caption and self:PadHints() and ((sony and 'Hold Triangle' or 'Hold Y')..'  Matches     /     '..caption)
   or (words~='' and tip) or nextStep)
 end
 if search and search.kind=='recipient' then
  rows[5][5].label='Set To'
  if words=='' then self.preview:SetText('Choose Friends or type a character name.'..(talk and ' Hold '..talk..' to dictate.' or '')) end
  self.hint2:SetText((sony and 'R1 Friends     L2 shift     Circle cancel' or 'RB Friends     LT shift     B cancel')..'      '..shortcut('Set To'))
  self.keyboardHint:SetText(self.model.mailNext and 'Next fills To and opens the subject. Set To fills only the address.' or 'Names includes recent whispers. Review and send in WoW.')
 elseif search and search.mailVisit and not search.number then
  self.channel:SetText(search.box==SendMailSubjectEditBox and 'Mail  /  Subject' or 'Mail  /  Body')
  self.hint2:SetText((sony and 'Circle cancel' or 'B cancel')..'      '..shortcut('Apply'))
  local address=type(search.context)=='string' and search.context:match('^%d+/(.+)$')
  local nextStep=self.model.mailNext and 'Next opens Body. Apply fills just the subject.' or 'Apply fills Body. Send in WoW.'
  if not self.model.mailNext and self.outgoingItems and self.outgoingItems>0 then
   nextStep=self.outgoingItems..' attached. Review in WoW before sending.'
  end
  if address and not address:find('[%c|]') and #address<=40 then
   self.keyboardHint:SetText('To  '..address..'     /     '..nextStep)
  else self.keyboardHint:SetText(nextStep) end
 elseif search and search.kind=='auctionFilter' then
  if words=='' then self.preview:SetText(talk and 'Type an item or hold '..talk..' to dictate.' or 'Type an item name.') end
  self.keyboardHint:SetText('Apply fills the filter. Review the results in Auctionator.')
 elseif self.model.mailShortcut then
  self.keyboardHint:SetText('Choose Mail To, then Friends to address mail. Send posts to chat.')
 end
 if not search and rows[5][4].action~='mailTo' and self.db.voiceOptions and self.db.voiceOptions.enabled then
  local undo=self.model.voiceUndo
  local shoulder=self:ControllerBindingMode()=='sony' and 'R1' or 'RB'
  local hint=talk and ('Hold '..talk..' to dictate.') or 'Close keeps your draft.'
  if self:CanPunctuate() then hint=hint..'     Hold '..self:PadGlyph('PAD4',sony and 'Triangle' or 'Y')..' for punctuation.' end
  if undo then
   hint=shoulder..(undo.corrected and '   Undo fix' or '   Undo voice')
   if undo.nameFix and self:CanFixWords() then hint='Fix name    '..undo.nameFix.name..'?'
   elseif self.CanFixWords and self:CanFixWords() then hint=hint..' or Fix word' end
  end
  if self.model.rememberPair and self.model.rememberPair==self.model.pair then
   hint='Choose Remember? to save this correction.'
  end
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
 elseif not search and words=='' and self.displayRoute and self.displayRoute:sub(1,3)=='/w ' then
  self.keyboardHint:SetText((self.currentRouteLabel or 'Whisper')..'    /    Only this person will receive your message.')
 elseif self.model.leaderPicker and words=='' and self.displayRoute:sub(1,3)~='/w ' then
  self.keyboardHint:SetText((sony and 'Tap R1' or 'Tap RB')..' for Leader. '..(self.leaderAtOpen and ('Check '..self.leaderAtOpen..' before whispering.') or 'Choose a name to whisper.'))
 elseif self.model.leaderPicker and words=='' then
  self.keyboardHint:SetText('Whisper ready. Check the name above before sending.')
 elseif self.model.groupPicker and words=='' and rows[5][4].action~='mailTo' then
  self.keyboardHint:SetText('Choose Group for group chat or a private whisper to a member.')
 elseif self.model.bagPicker and words=='' and rows[5][4].action~='mailTo' then
  self.keyboardHint:SetText('Choose Friends for a whisper.')
 end
 for r=1,5 do for c=1,10 do
  local b=self.keys[r][c];local key=rows[r][c]
  if key then
   local center,width=self.model:KeyGeometry(r,c)
   b:SetSize(width,49);b:ClearAllPoints();b:SetPoint('TOPLEFT',center-width/2,-172-(r-1)*54)
   b.text:SetSize(width-6,46)
   b.text:SetText(key.label)
   local focus=not self.topKey and not self.tool and self.model.row==r and self.model.col==c
   if focus and not b.keyMark then
    b.keyMark=b:CreateTexture(nil,'OVERLAY')
    b.keyMark:SetSize(32,4);b.keyMark:SetPoint('BOTTOM',0,5);b.keyMark:SetColorTexture(1,.86,.38,1)
   end
   if b.keyMark then if focus then b.keyMark:Show() else b.keyMark:Hide() end end
   if self.PaintKey then self:PaintKey(b,not self.topKey and self.model.row==r and self.model.col==c,key.action=='send' or key.action=='apply' or key.action=='ahMarket' and not self.model.market or key.action=='undoVoice' or key.action=='friends' or key.action=='mailFriends' or key.action=='bnetFriends' or key.action=='items' and self.WarcraftTheme and self:WarcraftTheme())
   elseif not self.topKey and self.model.row==r and self.model.col==c then b.fill:SetColorTexture(1,.76,.23,1);b.text:SetTextColor(.12,.06,.01)
   elseif key.action=='send' or key.action=='apply' or key.action=='undoVoice' then
    b.fill:SetColorTexture(.035,.31,.30,1);b.text:SetTextColor(.88,1,.98)
   else b.fill:SetColorTexture(.115,.165,.235,1);b.text:SetTextColor(.96,.94,.86) end
   b:Show()
  else b:Hide() end
 end end
 -- The secure Send overlay belongs to chat. An auction redraw must not
 -- move, resize or hide it again on every key press.
 if not InCombatLockdown() then
  if self.open and not search and not self.tool and not self.model.fix and not (self.auctionOpen and self:ManualAuctionInput()) and self.topKey~='cursor' and self.topKey~='draft' then
   local send=self.keys[5][5]
   if not self.sendButton:IsShown() or self.sendMailLayout~=self.model.mailShortcut then
    self.sendMailLayout=self.model.mailShortcut
    self.sendButton:ClearAllPoints();self.sendButton:SetPoint('TOPLEFT',send,'TOPLEFT');self.sendButton:SetSize(send:GetSize())
    self.sendButton:Show()
   end
  elseif self.sendButton:IsShown() then
   self.sendButton:Hide();self.sendButton:ClearAllPoints()
  end
 end
 if self.tool then self:DrawTools()
 elseif self.open and self.model.fix then
  local f=self.model.fix
  local voice=self.db.voiceOptions and self.db.voiceOptions.enabled
  local how=voice and 'Type or dictate a replacement.' or 'Type a replacement.'
  if #f.choices>1 then how=voice and 'Choose a suggestion, type or dictate a replacement.' or 'Choose a suggestion or type a replacement.' end
  self.hint:SetText(how)
  self.hint2:SetText(sony and 'Cross   Select       Square   Delete word       Circle   Cancel' or 'A   Select       X   Delete word       B   Cancel')
  self.keyboardHint:SetText(#f.words>1 and (sony and 'L1 / R1   Switch words' or 'LB / RB   Switch words') or '')
 elseif self.open and self.CanHoldMenus and not search and not self.inviteReady and not self.invitePicking then
  local l,r=sony and 'L1' or 'LB',sony and 'R1' or 'RB'
  local wheel,menus=self:CanHoldMenus(left),self:CanHoldMenus(right)
  if wheel or menus then
   self.hint:SetText('D-pad  Move      '..first..(sony and '    Circle close' or '    B close'))
   local layout=self.model.numbers and (sony and 'R2 letters' or 'RT letters') or (sony and 'L2 shift    R2 symbols' or 'LT shift    RT symbols')
   self.hint2:SetText((wheel and 'Hold '..l..'  Channels' or l..'  Channel')..'    '..(menus and 'Hold '..r..'  Shortcuts' or r..'  Words')..
    '    '..layout..'      '..shortcut('Send'))
  end
  if self.triggerHint then
   local shift=self.triggerHint=='PADLTRIGGER'
   local glyph=self:PadGlyph(self.triggerHint,shift and (sony and 'L2' or 'LT') or (sony and 'R2' or 'RT'))
   self.keyboardHint:SetText(glyph..(shift and '   Shift    Choose a letter to type in the other case.' or self.model.numbers and '   Symbols    Tap again for letters.' or '   Letters    Tap again for symbols.'))
  elseif self.menuHold and not self.menuHold.used then
   if self.menuHold.key==right then self:MenuHints(sony)
   else self.keyboardHint:SetText('Hold '..self:PadGlyph(left,l)..' for the channel wheel. Aim with the right stick.') end
  end
 end
 if not InCombatLockdown() then
  if not self.tool and not self.topKey and not self.menuHold and not self.triggerHint and not self.model.fix and not self.inviteReady then
   local key=rows[self.model.row] and rows[self.model.row][self.model.col]
   local private=self.displayRoute and (self.displayRoute:match('^/w ') or self.displayRoute:match('^/bnw '))
   local tip=key and keyTips[key.action]
   if key and key.action=='fromChat' and self.chatNameAtOpen then
    self.keyboardHint:SetText('Confirm a whisper to '..self.chatNameAtOpen..'.')
   elseif key and key.action=='tradeTell' and self.traderAtOpen then
    self.keyboardHint:SetText(self:LastTrader()==self.traderAtOpen and ('Whisper '..self.traderAtOpen.name..' about your last trade.') or 'Last trade expired. Choose Whisper to find a player.')
   elseif key and key.action=='targetMenu' and self.targetAtOpen then
    self.keyboardHint:SetText('Whisper '..self.targetAtOpen.name..', invite them or link an item.')
   elseif key and key.action=='addonWheel' then
    self.keyboardHint:SetText('Open an addon. Aim the right stick and release to choose.')
   elseif key and key.action=='addonNav' then
    self.keyboardHint:SetText('Use the D-pad to move. Circle / B goes back or closes supported windows.')
   elseif key and key.action=='readMessages' then
    self.keyboardHint:SetText('Read recent whispers from this person. Your draft stays here.')
   elseif tip and words=='' and not private and not self.bagLinks and not self.model.voiceUndo and not self.model.completion then self.keyboardHint:SetText(tip)
   elseif not search and words=='' and not self.bagLinks and not self.model.leaderPicker and not self.model.groupPicker and not self.model.mailShortcut
    and self.displayRoute and not private and not self.model.voiceUndo then
    self.keyboardHint:SetText(self.model.contactAction and self.model.contactAction.action=='fromChat'
     and ('Choose From chat to whisper '..self.chatNameAtOpen..'.')
     or self.padInactive and 'Click the channel above to change it or start a whisper.'
     or self.model.contactAction and self.model.contactAction.action=='addonNav' and 'Choose Navigate to control the open addon window.'
     or self.model.contactAction and self.targetAtOpen and ('Target   /   '..self.targetAtOpen.name..'     Choose Target for actions.') or 'Move up for friends and items. Close keeps your draft.')
   end
  end
  if retry and not self.topKey and not self.menuHold and not self.triggerHint then
   local enough=self.model:Accepts(words..(words:match('%S$') and not retry.body:match('^[.,!?;:]') and ' ' or '')..retry.body)
   self.keyboardHint:SetText(enough and 'Retry voice adds the missed words to this draft. Nothing is sent.' or 'Shorten your draft, then choose Retry voice.')
  end
  if not self.tool then self:DrawTopFocus() end
  if not self.tool and not self:PadHints() and not self.topKey then
   if self.model.fix then
    self.hint2:SetText('Click a suggestion or use the on-screen keys.')
   elseif self.model.auction and not filter then
    self.hint:SetText(self.model.showMarket and 'Click the on-screen keys to edit. Switching views keeps your text.' or 'Click the on-screen keys to edit your search.')
    self.hint2:SetText(search.market and 'Click Search to see prices, or WoW search to switch views.' or
     (self.model.showMarket and 'Click Apply to fill the Buy search box, or Market to compare prices here.' or 'Click Apply to fill the search box.'))
   elseif search then
    self.hint:SetText('Click the on-screen keys to edit the field.')
    self.hint2:SetText('Use the highlighted action to finish, or click Close to cancel.')
   elseif self.inviteReady then
    self.hint:SetText('Check the player name before clicking Send.')
    self.hint2:SetText('Click Close to leave without inviting.')
   else
    self.hint:SetText(self.physicalTyping and 'Type or paste one line. Press Enter to review it.' or
     self.typeButton:IsShown() and 'Click the message to type. Click the channel above to change who receives it.' or 'Click the on-screen keys to edit your message.')
    self.hint2:SetText('Click Send when ready. Esc or Close keeps your draft.')
    if not self.bagLinks and not retry and not self.model.voiceUndo and not (self.model.contactAction and self.model.contactAction.action=='fromChat') then
     local private=self.displayRoute and (self.displayRoute:match('^/w ') or self.displayRoute:match('^/bnw '))
     self.keyboardHint:SetText(private and 'Whisper ready. Check the name above before sending.' or
      (talk and not self.physicalTyping and 'Hold '..talk..' to dictate.     ' or '')..#words..' / 220 bytes')
    end
   end
  end
  local target=not self.topKey and not self.tool and not search and not self.model.fix and self.model.row==5 and self.model.col==5 and not self.invitePicking and self.sendButton:GetName() or self.buttons.PAD1:GetName()
  if self.open and not (search and search.auction) then bindCross(self,target) end
 end
end
function P:Open(searchBox,fromToggle,headingMark)
 if self.NativeMenuOpen and self:NativeMenuOpen() then return end
 if self.bankOpen and self.EndBankAssist then self:EndBankAssist() end
 if self:TradeActive() then
  if self.ReviewTrade and self:ReviewTrade() then return end
  self:VoiceChannelNotice('Enter gold in WoW. After trading, use the chat wheel to Whisper.');return
 end
 local explicitField=searchBox
 if self.voiceCapture or self.testingButtons or self.voiceWordsEditing then return end
 -- The frame can appear before SHOW or linger past CLOSED. In that gap
 -- there is no valid visit to own private input. Don't fall back to chat.
 if self.auctionOpen and self:AuctionReturning() or not self.auctionOpen and self:ManualAuctionInput() then
  self:Print('Wait for the Auction House to finish opening or closing.');return
 end
 if self.auctionPaused and self:AuctionInputPaused() then
  self:Print('Auction editing paused. Close the Auction House for chat, or reload when safe.');return
 end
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
 local tell
 if focus and self:NativeChatOwnsFocus(focus) then self:ExplainNativeChat(focus);return end
 if fromToggle and not searchBox and focus and self:IsWhisperEditor(focus) then
  local ok,selected=pcall(self.ReadWhisperEditor,self,focus)
  if not ok or not selected or not selected.command then
   self:VoiceChannelNotice('Check the whisper recipient and draft in WoW. Nothing sent.');return
  end
  local key=routeKey(selected.command)
  -- SendTell can have selected the voice destination while an older
  -- conversation still owns the draft. SwitchDraft parks it by draftHome.
  local home=self.model.draftHome
  local current=home and home.key==self.draftRoute and home.key or routeKey(self:VoiceDestination())
  local draft=self:GetText()
  if draft:match('%S') and (draft:match('^%s*/') or self.model.fix or current=='unavailable'
    or self.draftRoute and current~=self.draftRoute or current==key and selected.text~='' and draft~=selected.text) then
   self:VoiceChannelNotice('Finish your existing PadChat draft first. Your whisper is still in WoW.');return
  end
  for _,v in ipairs(self.conversations or {}) do
   if v.key==key and v.model and selected.text~='' and v.model.text~=selected.text then
    self:VoiceChannelNotice('You have a saved draft for this whisper. Nothing sent.');return
   end
  end
  if GetCurrentKeyBoardFocus()~=focus then return end
  local trade,visit=self.tradeGeneration,self.auctionVisit
  local released=pcall(focus.ClearFocus,focus)
  if trade~=self.tradeGeneration or visit~=self.auctionVisit then return end
  if not released or GetCurrentKeyBoardFocus() or self.tvActionFailed or self.open or self.auctionOpen
   or self:TradeActive() or InCombatLockdown() or self:StudioModal() then return end
  tell=selected;focus=nil;self.nativeTellPrefix=nil;self.recentTell=nil
 end
 if not tell and not searchBox and not focus and self.HighlightedField then searchBox=self:HighlightedField() end
 if fromToggle and self.bankOpen and not tell and not focus and not searchBox and self.BankBox then
  searchBox=self:BankBox()
 end
 if fromToggle and not focus and not searchBox and self.AuctionShortcut then searchBox,headingMark=self:AuctionShortcut() end
 local box,label,number,kind
 if searchBox or focus then box,label,number,kind=self:FindKeyboardField(searchBox or focus) end
 if (focus and focus~=box) or (searchBox and box~=searchBox) then self:Print('Finish the current text box first.');return end
 -- In controller recovery a missing field (e.g. a different auction tab)
 -- must never silently open the normal chat keyboard over the auction UI.
 if self.auctionOpen and self:ManualAuctionInput() and not box then
  self:Print('Select an auction search or quantity. Close the Auction House to chat.')
  return
 end
 if box then
  local session=self.auctionVisit
  local visit=self.auctionOpen and self.auctionVisit or nil
  local house=visit and AuctionHouseFrame
  if house and (not house.SearchBar or house.SearchBar.SearchBox~=box) then house=nil end
  local pageMode=house and house.displayMode
  if issecretvalue and issecretvalue(pageMode) then return end
  local panel
  if self.auctionOpen then
   local valid
   valid,panel=self:AuctionPanelMatches(box)
   if not valid then self:Print('Select Search or a quantity in the active window.');return end
   if number then number.panel=panel end
  end
  local text=searchText(box,kind)
  if not text then return end
  local context=kind and self:FieldContext(box)
  if issecretvalue and issecretvalue(context) or context==false then return end
  local mailVisit=(kind=='recipient' or box==SendMailSubjectEditBox or box==SendMailBodyEditBox or number and number.mailVisit) and (self.mailSession or 0) or nil
  -- A click followed by the keyboard shortcut edits a draft without
  -- forcing Forever through a controller focus change. A probe alone
  -- still cannot claim a focused Buy field during recovery.
  local buyFocused=focus==box and self.AuctionBrowseBox and self:AuctionBrowseBox()==box
  if buyFocused and not fromToggle and self:ManualAuctionInput() then return end
  local quantityFocused=focus==box and number and number.owner and self.auctionOpen
  -- The native SearchBox also stays visible on an item detail page.
  -- Leave its focus alone when the player opens the private editor.
  local keepFocus=quantityFocused or focus==box and (house~=nil or kind=='auctionFilter' or number and number.session) and fromToggle
  if focus==box and not keepFocus then box:ClearFocus() end
  if self.open or session~=self.auctionVisit or self:AuctionReturning() or mailVisit and mailVisit~=(self.mailSession or 0) then return end
  if self.tvActionFailed or InCombatLockdown() or self:StudioModal() then return end
  local current=GetCurrentKeyBoardFocus()
  if visit and (not self.auctionOpen or visit~=self.auctionVisit or not self:AuctionPanelMatches(box,panel)) then return end
  if not pageMatches(house,pageMode) then return end
  if keepFocus and buyFocused and self:AuctionBrowseBox()~=box then return end
  if (current and not ((keepFocus or kind=='recipient') and current==box)) or self:FindKeyboardField(box)~=box or searchText(box,kind)~=text or kind and self:FieldContext(box)~=context
   or (number and not self:CurrentNumberField(number)) then return end
  self.searchField={box=box,label=label,original=text,chatModel=self.model,number=number,kind=kind,context=context,mailVisit=mailVisit,
   auctionVisit=visit,panel=panel,focusedAuction=keepFocus,house=house,pageMode=pageMode}
  -- Keep the original for comparison. Only explicit Apply can change it.
  local contaminated=not number and house and self:HasVoiceRecord(text)
  self.model=self:NewModel(contaminated and '' or text)
  if contaminated and self.TraceAuctionField then self:TraceAuctionField('helper-marker') end
  if not number and self.AuctionBrowseBox and box==self:AuctionBrowseBox() then
   self.searchField.auction=true
   if self.TraceAuctionField then self:TraceAuctionField('search-editor') end
   self.model.row=1;self.model.col=1
  end
  self.model.search=true;self.model.multiline=kind=='multiline'
  if number then
   self.model.numeric=true;self.model.replaceNumber=text~='';self.model.row=2;self.model.col=2
  end
  local bytes,letters=box:GetMaxBytes(),box:GetMaxLetters()
  self.model.maxBytes=bytes>0 and bytes or (kind=='multiline' and 2048 or nil)
  self.model.maxLetters=letters>0 and letters or nil
 end
 if self.auctionOpen then self.auctionEditorUsed=true end
 local offer=fromToggle and not tell and not box and not focus and not self.auctionOpen and not self.inviteReady
  and not self.inviteBattleNet and not self.bagLinks and not self:GetText():match('^%s*/') and self:TakeTellChoice()
 self.chatNameAtOpen=fromToggle and not tell and not box and not focus and not offer and not self.auctionOpen
  and self:GetText()=='' and self:RecentTell(60) or nil
 if not offer and not tell and not box and self.conversations and not self.auctionOpen then recoverConversation(self,routeKey(self:VoiceDestination())) end
 if not box and self.interruptedChat then
  if self.interruptedChat==self.model and not self.inviteReady then
   resumeTyping(self.model)
   self.routeConfirm=nil
  end
  self.interruptedChat=nil
 end
 -- Keep key positions stable throughout this draft, even as listings change.
 self.groupAtOpen=not box and IsInGroup and IsInGroup()
 self.targetAtOpen=not box and not tell and not self.auctionOpen and self.PlayerTarget and self:PlayerTarget() or nil
 self.traderAtOpen=not box and not tell and not self.auctionOpen and self.LastTrader and self:LastTrader() or nil
 self.finderAtOpen=not box and not self.auctionOpen and self.FinderVisible and self:FinderVisible()
 self.leaderAtOpen=self.finderAtOpen and self.FinderTarget and self:FinderTarget()
 self.addonWheelVisit=(self.addonWheelVisit or 0)+1
 self:BuildUI();self.open=true;self.model.stickBlocked=true;self.model.stickDir=nil;self.leftEventAt=nil;self.rightEventAt=nil;self.rightHeld=false
 if self.PlaceKeyboard then self:PlaceKeyboard() end
 self.frame:Show()
 local state
 if C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
  local ok,value=pcall(C_GamePad.GetDeviceMappedState,C_GamePad.GetActiveDeviceID());if ok then state=value end
 end
 local stick=state and state.sticks and state.sticks[2]
 if stick then self.rightHeld=(stick.x or 0)^2+(stick.y or 0)^2>.12 end
 local openingField=self.searchField
 self:BeginBrowseInput()
 if not self.open or self.searchField~=openingField then return end
 if self.auctionOpen and self.searchField then
  if self.browseKeys then
   self.auctionRoute='private'
  else
   self.auctionRoute='unavailable'
   self:Close()
   self:Print('Controller input unavailable. Your auction field and chat draft are unchanged.')
   return
  end
 end
 self.keyboardBindingsActive=not self.browseKeys
 if self.keyboardBindingsActive then
  local cross=confirmDown(self,state,'PAD1')
  local start=confirmDown(self,state,'PADFORWARD')
  if cross or start then self.inheritedConfirm={cross=cross,start=start} end
 end
 for key,b in pairs(self.buttons) do
  -- Opening while a trigger is held must not turn its later release into
  -- a Shift/Symbols action in clients which send release-only clicks.
  b.pressed=not (key=='PAD1' and self.inheritedConfirm) and self:MappedButtonDown(state,key) or nil
  if self.browseKeys then self.browseKeys[key]=b.pressed
  else SetOverrideBindingClick(self.keyboardOwner,true,key,b:GetName(),'LeftButton') end
 end
 -- The private auction surface handles Circle and Options itself. Avoid
 -- even an Escape override here. Leave the physical Escape key to WoW.
 if not self.browseKeys then
  self.crossTarget=self.buttons.PAD1:GetName()
  SetOverrideBindingClick(self.keyboardOwner,true,'ESCAPE',self.closeButton:GetName(),'LeftButton')
  local confirm=box and self.applySearchButton or self.sendButton
  SetOverrideBindingClick(self.keyboardOwner,true,'PADFORWARD',confirm:GetName(),'LeftButton')
 end
 self:Refresh()
 if tell then
  if not self:ChooseRoute(tell.kind,tell.target) or self:VoiceDestination()~=tell.command
   or tell.text~='' and self:GetText()~='' and self:GetText()~=tell.text then
   self:Close();self:VoiceChannelNotice('Whisper changed. Choose the recipient again. Nothing sent.');return
  end
  if tell.text~='' then self:SetText(tell.text) end
  self.openedTell=true;self.searchToggleUntil=GetTime()+.2
  return
 end
 if offer then
  self.openedTell=true;self.searchToggleUntil=GetTime()+.2
  self:ConfirmChatRecipient(offer)
  return
 end
 local saved=self.interruptedSearch
 if saved and self.searchField and self.searchField.auction then
  self.interruptedSearch=nil
  local field=self.searchField
  if fromToggle and not headingMark and self.browseKeys and saved.visit==self.auctionVisit
   and saved.box==field.box and saved.page==field.pageMode and saved.original==field.original
   and GetTime()<=saved.deadline and self:SearchFieldReady() and self.model:Accepts(saved.text)
   and (not saved.market or self:MarketAvailable()) then
   if saved.market then self:ToggleMarket() end
   if self.searchField==field and (not not field.market)==saved.market then
    self:SetText(saved.text)
    self:VoiceChannelNotice('Search restored. Review it before continuing.')
    return
   end
  end
 end
 -- Only the player's shortcut can jump into a completed search. A click
 -- on an EditBox (including controller Cross) always means edit.
 if headingMark then
  if not self.browseKeys or self.resultArrival~=headingMark or not self:HasAuctionResults() then
   self:Close();return
  end
  self.searchField.fromHeading=true
  self:AuctionList('ahResults')
  if not self.tool or self.tool.empty then self:Close();return end
  self:TraceAuctionField(explicitField and 'results-down' or 'results-jump')
  return
 end
 if fromToggle and not explicitField and self.browseKeys and self.model.auction then
  -- The shortcut has a predictable home even after a search. A focused
  -- field stays in the editor and heading navigation still opens results.
  if not focus and self:MarketAvailable() then
   self:AuctionWheel(true)
  elseif self.HasAuctionResults and self:HasAuctionResults() and not self:MarketAvailable() then
   self:AuctionList('ahResults')
   self:TraceAuctionField('results-jump')
  end
 end
end
function P:ReleaseKeyboardInput(rechecking)
 self:EndPhysicalTyping()
 local ownedBindings=self.keyboardBindingsActive
 self.keyboardBindingsActive=nil
 if self.browseInput and (self.browseKeys or self.browseInput:IsShown()) then
  self.browseKeys=nil
  self.browseInput:Hide()
  if not InCombatLockdown() then
   pcall(self.browseInput.EnableGamePadButton,self.browseInput,false)
  else self.releaseBrowsePending=true end
  if self.TraceCore then self:TraceCore('close-input') end
 end
 if ownedBindings then
  self.cleanupPending=true
  if not InCombatLockdown() and pcall(ClearOverrideBindings,self.keyboardOwner) then self.cleanupPending=nil end
 end
 if not rechecking and not self.auctionOpen and (ownedBindings or self.cleanupPending) then
  self.checkCrossAt=GetTime()+.55;self.crossFollowup=true
 end
end
function P:Close()
 -- Release input before any editor, quote or recipe rendering cleanup can fail.
 self:ReleaseKeyboardInput()
 if self.recipeCue then self.recipeCue:Hide() end
 if self.recipePanel and not InCombatLockdown() and GetCurrentKeyBoardFocus()==self.recipePanel.recipeInput then self.recipePanel.recipeInput:ClearFocus() end
 if self.searchField and self.searchField.recipeEdit then
  self:StopRecipePrices()
  self.searchField.recipeEdit=nil;self.searchField.voiceID=nil
  self.searchField.cancelled=true
 end
 self.keyboardDispatch=nil;self.bnKeyboardSend=nil;self.justSent=false
 -- Keep only an interrupted Buy query, in memory and in this visit.
 -- Never restore an action, price, quantity, result or purchase state.
 local f=self.searchField
 if self.open and f and f.auction and f.auctionVisit and f.auctionVisit==self.auctionVisit
  and not f.recipeEdit and not f.cancelled and not f.number and not self.tool and not self.order and not self.tvActionFailed
  and self:StudioModal() then
  local text=self:GetText()
  if text~=f.original and text:match('%S') and not self.InvalidDraft(text) and not self:HasVoiceRecord(text) then
   self.interruptedSearch={text=text,visit=f.auctionVisit,box=f.box,page=f.pageMode,
    original=f.original,market=not not f.market,deadline=GetTime()+120}
  end
 end
 self.openedTell=nil;self.chatNameAtOpen=nil;self.tellOpeningPress=nil
 self.triggerHint=nil;self.punctHold=nil
 self.inheritedConfirm=nil
 self.topKey=nil;self.caret=nil
 if self.bagCover then self.bagCover:Hide() end
 self.bagLinks=nil
 if self.invitePicking then self:HidePartyPicker() end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.model then
  local f=self.model.fix
  if f then self.model.pos,self.model.anchor=f.pos,f.anchor;self.model.fix=nil end
  self.model.voiceUndo=nil
 end
 self.routeConfirm=nil
 self.menuHold=nil
 self.open=false;self.slotPress=nil;if self.tool then self:CloseTools() end;self.repeatAction=nil;self.invitePicking=nil;self.inviteBattleNet=nil
 if self.searchField then self.model=self.searchField.chatModel;self.searchField=nil end
 if self.frame then self.frame:Hide() end
 if not InCombatLockdown() then
  self.crossTarget=nil
  if self.sendButton:IsShown() then self.sendButton:Hide();self.sendButton:ClearAllPoints() end
 end
end
function P:AuctionChat()
 if not self.open or not self.searchField or not self.searchField.auction or not self:SearchFieldReady() then return end
 if self.auctionOpen and self:ManualAuctionInput() then
  self:VoiceChannelNotice('Close the Auction House to chat. Your search is still open.')
  return
 end
 if ownsAuctionFocus(self.searchField,GetCurrentKeyBoardFocus()) then
  self:VoiceChannelNotice('Finish editing Search before switching to chat.');return
 end
 local held=self.buttons.PAD1.pressed
 -- Never route the release of Chat to a previously highlighted Send.
 local draft=self.searchField.chatModel
 draft.row=2;draft.col=5
 self:Close();self:Open()
 if held and self.open then self.buttons.PAD1.pressed=true end
end
function P:Act(action)
 if not self.open or InCombatLockdown() then return end
 self:EndPhysicalTyping()
 if self.recipePanel and GetCurrentKeyBoardFocus()==self.recipePanel.recipeInput then
  self.recipePanel.recipeInput:ClearFocus()
 end
 if self.StudioModal and self:StudioModal() or self.searchField and not self:SearchFieldReady() then self:Close();return end
 if self.tool and self.tool.auction=='ahClear' then
  if action=='close' or action=='select' then self:ToolAction(action)
  elseif action=='up' or action=='down' then
   self.tool.index=action=='up' and 1 or 2;self:DrawTools()
  end
  return
 end
 if self.tool and self.tool.order then
  if action=='close' then self:OrderBack()
  elseif action=='suggest' then self:ReturnToMaterials()
  elseif action=='up' or action=='down' then
   self.tool.index=action=='up' and 1 or #self.tool.items
   self.tool.armBuy=self.tool.index==2 and self.browseKeys and self.browseKeys.PADDDOWN~=nil
   self:DrawTools()
  end
  return
 end
 if action=='up' and self.tool and self.tool.auction=='ahResults' and self.tool.index==1
  and self.searchField and self.searchField.fromHeading and not self.topKey then self:Close();return end
 if topAction(self,action) then return end
 if self.tool then self:ToolAction(action);return end
 if self.model.fix and self:WordFixAction(action) then return end
 if self.model.numeric then
  if action=='select' then
   local key=self.model.rows[self.model.row][self.model.col]
   if key.action then action=key.action end
  end
  local tens=self.searchField.number.owner and (action=='shift' or action=='symbols')
  if tens or action=='channel' or action=='less' or action=='suggest' or action=='more' then
   local delta=(action=='less' or action=='channel') and -1 or 1
   if tens then delta=action=='shift' and -10 or 10 end
   local bounds=self:CurrentNumberField(self.searchField.number)
   if not bounds then self:Close();return end
   local value=(tonumber(self:GetText()) or 0)+delta
   if tens then value=math.min(bounds.max,math.max(bounds.min,value)) end
   if value>=bounds.min and value<=bounds.max and self.model:Accepts(tostring(value)) then self.model.replaceNumber=nil;self:SetText(tostring(value)) end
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
   if picked=='ahResults' or picked=='ahBags' or picked=='ahMaterials' or picked=='ahRecent' then self:AuctionList(picked);return
   elseif picked=='ahChat' then self:AuctionChat();return
   elseif picked=='retryVoice' then self:RetryDraft();return
   elseif picked=='findRecipes' then self:FindRecipes();return
   elseif picked=='ahWheel' then self:AuctionWheel();return
   elseif picked=='ahMarket' then self:ToggleMarket();return
   elseif picked=='ahComplete' then
    local name=self.model.completion
    if self.model.matchCount>1 then self:ShowAuctionMatches()
    elseif name and name==self:AuctionPrediction(self:GetText()) then self:ChooseAuctionName(self.searchField,self:GetText(),name) end
    return
   elseif picked=='ahList' then self:ShoppingList(false);return
   elseif picked=='rememberPair' then self:ReviewCorrection();return
   elseif picked=='fixName' then self:AcceptNameFix();return
   elseif picked=='fixWord' then self:FixWords();return
   elseif picked=='edit' and self.EditMenu then self:EditMenu();return
   elseif picked=='wheel' and self.Wheel then self:Wheel();return
   elseif picked=='quick' and self.QuickMenu then self:QuickMenu();return
   elseif picked=='undoVoice' then
    local undo=self.model.voiceUndo
    if undo and self:GetText()==undo.after then
     self.model.voiceUndo=nil;self.draftRoute=undo.route;self.routeConfirm=nil
     if self.model.editor and self.model.back[#self.model.back] and self.model.back[#self.model.back].text==undo.before then self.model:Travel(false);self:Refresh() else self:SetText(undo.before) end;return
    end
   elseif picked=='fromChat' then
    local name=self.chatNameAtOpen
    if name and self:RecentTell(60)==name and not self.searchField and self:GetText()=='' then
     self:ConfirmChatRecipient(name)
    else
     self.chatNameAtOpen=nil;self:Refresh();self:VoiceChannelNotice('Choose the player in chat again.')
    end
    return
   elseif picked=='tradeTell' then
    local who=self:LastTrader()
    if who and who==self.traderAtOpen and self:GetText()=='' and not self.bagLinks then
     self.traderAtOpen=nil;self:ChooseRoute('WHISPER',who.name)
    else
     self.traderAtOpen=nil;self:Refresh()
     self:VoiceChannelNotice('Last trade expired. Choose Whisper to find a player.')
    end
    return
   elseif picked=='addonWheel' then self:AddonWheel();return
   elseif picked=='addonNav' then self:StartAddonNavigation('Navigate');return
   elseif picked=='targetMenu' then self:TargetActions();return
   elseif picked=='readMessages' then self:ReadWhispers();return
   elseif picked=='groupChat' then self:GroupChat();return
   elseif picked=='leader' then self:LeaderWhisper();return
   elseif picked=='bnetFriends' then self:FriendWhispers(true);return
   elseif picked=='friends' then self:FriendWhispers();return
   elseif picked=='items' then self:BagItemMenu();return
   elseif picked=='invite' and self.bagLinks then self:VoiceChannelNotice('Remove linked items before inviting.');return
   elseif picked=='mailFriends' then self:MailFriends();return
   elseif picked=='mailNames' then self:MailNames();return
   elseif picked=='mailNext' then self:NextMailField();return
   elseif picked=='mailTo' then self:OpenRecipient();return
   elseif picked=='invite' then self:ChooseInvite()
   elseif picked=='apply' then
    if self.searchField and self.searchField.recipeEdit then self:FinishRecipeFilter(true)
    elseif self.searchField and self.searchField.market then self:RequestMarket(self:GetText()) else self:ApplySearchField() end
    return
   elseif picked=='clear' then
    if self.model.auction then self:Edit('clear');return end
    self:SetText('')
   elseif picked=='options' then self:ShowOptions(true);return
   elseif picked=='close' then
    if self.model.recipeFilter then self:FinishRecipeFilter(false) else self:Close() end
    return
   end
  elseif action=='space' then self.model:Insert(' ')
  elseif action=='delete' then self.model:Delete()
  elseif action=='shift' then self.model.shift=not self.model.shift
  elseif action=='symbols' then self.model.numbers=not self.model.numbers
  elseif self.model.recipeFilter and (action=='channel' or action=='suggest') then
   self.model.row=1;self.model.col=1
  elseif self.model.auction and (action=='channel' or action=='suggest') then
   self:AuctionList(action=='channel' and 'ahBags' or 'ahResults');return
  elseif action=='suggest' and self.searchField and self.searchField.kind=='recipient' then self:MailFriends();return
  elseif action=='suggest' and not self.model.rows[1][1].empty then
   local m=self.model
   if not m.lastLetterRow and m.row>=2 and m.row<=4 then m.lastLetterRow,m.lastLetterCol=m.row,m.col end
   m.navX=nil;m.row=1;m.col=1
  elseif action=='channel' and not self.searchField then
   if self.voiceDraft then self.voiceDraft.cancelled=true end
   local previous,old=self.voiceLastChannel,self.displayRoute
   self:CycleVoiceChannel(true)
   self:SwitchDraft(old,previous)
  elseif action=='close' then
   if self.model.recipeFilter then self:FinishRecipeFilter(false) else self:Close() end
   return
  end
 end
 self:Refresh()
end
function P:BuildMacroText()
 if self.topKey or self.invitePicking or self.searchField or self.model and self.model.fix then return nil end
 if self.inviteBattleNet and self:GetText()==self.inviteBattleNet.draft then return '/ck invitekey '..self.inviteBattleNet.key end
 if self.inviteReady and self:GetText():match('^/invite ') then return self:GetText() end
 local prefix=self:VoiceDestination();local text=self:GetText():gsub('[\r\n|]',' ')
 if self.bagLinks then return self:ItemMacro(prefix,text) end
 if prefix and not prefix:match('^/bnw ') and text:match('%S') then return prefix..' '..text end
end
-- A chat hook reports every addon's messages. Only a matching dispatch
-- between this button's PreClick and PostClick can retire this draft.
local function armKeyboard(p)
 local macro=p.open and p:BuildMacroText()
 if not macro then return end
 if not p.inviteReady and not p.inviteBattleNet then
  local route=p:VoiceDestination()
  if not route or macro:sub(1,#route+1)~=route..' ' then return end
  local body=macro:sub(#route+2)
  if body:find('{',1,true) and ChatFrameUtil and ChatFrameUtil.SubstituteChatMessageBeforeSend then
   local ok,value=pcall(ChatFrameUtil.SubstituteChatMessageBeforeSend,body)
   if ok and type(value)=='string' then body=value end
  end
  p.keyboardDispatch={route=route,body=body,model=p.model,draft=p:GetText(),expires=GetTime()+1}
 end
 p.sendButton:SetAttribute('macrotext',macro)
end
function P:KeyboardSendInterrupted()
 return self:TradeActive() or self:AuctionReturning() or self.tvActionFailed or self.voiceCapture
  or self.testingButtons or self.voiceWordsEditing or self.voiceField
  or self.voiceProbeToken and (not self.voiceProbeDeadline or GetTime()<=self.voiceProbeDeadline)
  or self.voiceDraft and not self.voiceDraft.cancelled and (not self.voiceDraft.expires or GetTime()<=self.voiceDraft.expires)
  or self.directVoicePending and (not self.directVoicePending.expires or GetTime()<=self.directVoicePending.expires)
  or GetCurrentKeyBoardFocus() or self:StudioModal()
end
function P:PrepareSend()
 self.justSent=false;self.bnKeyboardSend=nil;self.keyboardDispatch=nil
 if InCombatLockdown() then return end
 self.sendButton:SetAttribute('macrotext','')
 if self.physicalTyping then
  local valid=sameDraft(self,self.physicalTyping) and self.typeBox:GetText()==self:GetText()
  self:EndPhysicalTyping()
  if not valid then return end
 end
 if self.model and self.model.fix or self:KeyboardSendInterrupted() or inheritedConfirm(self,true) then return end
 -- Options / Start is normally Send. At the title, Cross / A alone
 -- selects the highlighted control. Disarm even a previously prepared send.
 if self.topKey or self.invitePicking then return end
 if self.tool then return end
 local draft=self:GetText()
 if self:HasVoiceRecord(draft) then
  self:VoiceChannelNotice('Voice status text detected. Clear it before sending.');return
 end
 if self.bagLinks then
  if not self.open or self.searchField or self.inviteReady or not self:ConfirmDraftRoute() then return end
  armKeyboard(self)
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
   local model=self.model
   local ok,restricted=pcall(C_ChatInfo and C_ChatInfo.PerformEmote,token,target)
   if not self.open or self.model~=model or self:GetText()~=draft then return end
   self.justSent=ok and not restricted
   if not self.justSent then self:Print('WoW could not perform that emote. Your draft was kept.') end
   return
  end
 end
 if self.open and not self.searchField and not self.invitePicking and not draft:match('^%s*/') and draft:match('%S')
  and not self:ConfirmDraftRoute() then return end
 if not self.searchField and self:PrepareBNetKeyboardSend() then self.sendButton:SetAttribute('macrotext','');return end
 armKeyboard(self)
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
 p.inviteEntries=selectable;p.inviteIndex=1;p.invitePage={}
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
 if not self:PadHints() then
  f.filter.text:SetText(self.inviteOnly and 'Show everyone' or 'Available only')
  f.back.text:SetText('Back');f.prev.text:SetText('<');f.next.text:SetText('>')
 end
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
 if not self:PadHints() then f.help:SetText('Click a player     Scroll to move') end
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
 bindCross(self,self.buttons.PAD1:GetName())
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
  if step and math.abs(step)==PAGE then
   self.inviteIndex=self:PageIndex(self.invitePage,self.inviteIndex,#list,PAGE,step/PAGE)
  elseif step then
   self.invitePage.pageSlot=nil;self.inviteIndex=math.max(1,math.min(#list,self.inviteIndex+step))
  end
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
 if P.addonNav then P:StopAddonNavigation();return end
 if P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown() then P.voiceOptionsFrame:Hide()
 elseif P.optionsFrame and P.optionsFrame:IsShown() then P.optionsFrame:Hide()
 elseif P.open then P:Close() else P:Open(nil,true) end
end
