local _,P=...
local function visible(f)
 return f and (not f.IsForbidden or not f:IsForbidden()) and f.IsVisible and f:IsVisible()
end
local function locked(b)
 return b.IsForbidden and b:IsForbidden() or b.IsProtected and b:IsProtected()
  or b.IsSecurityDisableSetText and b:IsSecurityDisableSetText()
end
local function recipient()
 local form=SendMailFrame or MailFrame and MailFrame.SendMail
 if form and (not visible(form) or form.NameEditBox and SendMailNameEditBox and form.NameEditBox~=SendMailNameEditBox) then return end
 return SendMailNameEditBox or form and form.NameEditBox
end
function P:MailBox()
 local b=recipient()
 if b and self:FindSearchField(b)==b then return b end
end
function P:HighlightedRecipient()
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 local nav=SmartNavigation
 if self.open or not mgr or not mgr.isUIFocused or not nav or not nav.GetCurrentButton
  or nav.bindingActive==false or nav.isCursorSuspended or nav.IsCursorHidden and nav:IsCursorHidden() then return end
 local b=recipient()
 if b and visible(b) and nav:GetCurrentButton()==b then return b end
end
function P:OpenRecipient()
 if not self.open or self.tool or self.invitePicking or self.searchField or GetCurrentKeyBoardFocus() then return end
 local b=self:MailBox()
 if not b then self:VoiceChannelNotice('Open Send Mail and select To first.');return end
 self:Close()
 self:Open(b)
end
local function validName(s)
 -- WoW validates delivery. Preserve accents, realm suffixes and regional surnames.
 return s~='' and not s:find('[%c|/#;]') and not s:find('[.,!?]') and not s:find('%s%s')
end
function P:RecipientDraft(body)
 local text=body:match('^%s*(.-)%s*$'):gsub('[.,!?]+$',''):gsub('%s*%-%s*','-')
 if not validName(text) or not self.model:Accepts(text) then
  self:VoiceChannelNotice('Say a character name or choose Names. Nothing was sent.');return false
 end
 if text~=self:GetText() then
  if not self.model:Replace(text,0,#self:GetText()) then return false end
  self:Refresh()
 end
 return true
end
function P:SetRecipient(field,text)
 if not self:SearchFieldReady() or self.searchField~=field or self.tvActionFailed then return false end
 text=text:match('^%s*(.-)%s*$')
 if not validName(text) then
  self:VoiceChannelNotice('Enter a character name, or choose Names.');return false
 end
 local b=field.box
 if self:MailBox()~=b or GetCurrentKeyBoardFocus() and GetCurrentKeyBoardFocus()~=b then return false end
 local ok=pcall(b.SetText,b,text)
 local actual=ok and self:MailBox()==b and b:GetText()
 if self.tvActionFailed or not actual or issecretvalue and issecretvalue(actual) or actual~=text then
  self:VoiceChannelNotice('Could not verify To. Check the name in WoW before sending.');return false
 end
 self:Close()
 self:VoiceChannelNotice('To filled. Check the recipient before sending in WoW.')
 return true
end
function P:MailNames()
 if not self.searchField or self.searchField.kind~='recipient' or not self:SearchFieldReady() then return end
 local names,seen={},{}
 local function add(n)
  if not n or issecretvalue and issecretvalue(n) or type(n)~='string' or not validName(n) or not self.model:Accepts(n) or seen[n] then return end
  seen[n]=true
  names[#names+1]={label=n,run=function()
   if not self:SearchFieldReady() then self:Close();return end
   self:CloseTools();self:RecipientDraft(n)
  end}
 end
 if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
  for i=1,C_FriendList.GetNumFriends() do
   local friend=C_FriendList.GetFriendInfoByIndex(i)
   if friend then add(friend.name) end
  end
 end
 for _,v in ipairs(self.voiceRecentWhispers or {}) do if v.kind=='WHISPER' then add(v.name) end end
 if #names==0 then self:VoiceChannelNotice('No character friends or recent whispers. Type the name or hold PTT.');return end
 table.sort(names,function(a,b) return a.label<b.label end)
 self:Tools('Mail to a character',names)
end
-- Only named edit boxes, never button clicks, chat routing or form submission.
local function describe(b)
 if not b or issecretvalue and issecretvalue(b) or locked(b) or not visible(b) or not b.IsObjectType
  or not b:IsObjectType('EditBox') or not b:IsEnabled() or b:IsNumeric() or b:IsPassword()
  or b.GetChatType or b.chatFrame then return end
 if b==recipient() then return 'Mail  /  To','recipient' end
 if b==SendMailSubjectEditBox then return 'Mail subject','text' end
 if b==SendMailBodyEditBox then return 'Mail body','multiline' end
 if b==MacroFrameText and MacroFrame and type(MacroFrame.selectedMacro)=='number' then return 'Macro text (edit only)','multiline' end
 local friends=FriendsFrame and FriendsFrame.BroadcastFrame or FriendsTabHeader and FriendsTabHeader.BroadcastFrame
 if friends and b==friends.EditBox then return 'Friend status','text' end
 if b==GuildBankItemSearchBox or b==BankItemSearchBox or BankFrame and b==BankFrame.SearchBox then return 'Bank search','query' end
 if b==TradeSkillFrameSearchBox then return 'Recipe search','query' end
 if b==FriendsFrameSearchBox or b==GuildRosterSearchBox or b==GuildFinderSearchBox then return 'Player search','query' end
 -- Addons can provide their own search box under one of these native pages.
 -- Require both a known parent and an exact search widget on that parent.
 local parent=b.GetParent and b:GetParent()
 for depth=1,6 do
  if not parent or locked(parent) or not visible(parent) then return end
  if parent.SearchBox==b or parent.SearchBar and parent.SearchBar.SearchBox==b then
   if parent==GuildFrame or parent==GuildRosterFrame or parent==FriendsFrame then return 'Player search','query' end
   if parent==GuildBankFrame or parent==BankFrame or BankFrame and parent==BankFrame.BankPanel then return 'Bank search','query' end
   if parent==TradeSkillFrame or parent==ProfessionsFrame then return 'Recipe search','query' end
  end
  parent=parent.GetParent and parent:GetParent()
 end
end
function P:ExtraField(box)
 if self.tvActionFailed or InCombatLockdown() or self:StudioModal() then return end
 local ok,label,kind=pcall(describe,box)
 if ok and label then return box,label,kind end
end
function P:FieldContext(b)
 if b and b==recipient() then return self.mailSession or 0 end
 if b==MacroFrameText then return MacroFrame and MacroFrame.selectedMacro end
 if b==SendMailSubjectEditBox or b==SendMailBodyEditBox then
  local name=SendMailNameEditBox and SendMailNameEditBox:GetText()
  if not (issecretvalue and issecretvalue(name)) then return name end
 end
end
function P:RestrictedField(b)
 if not b then return end
 local panel=LFGListFrame
 local parent=b.GetParent and b:GetParent()
 if parent and parent.EditBox==b and parent.secureReferenceStr then return true end
 return b.IsSecurityDisableSetText and b:IsSecurityDisableSetText()
  or panel and (panel.SearchPanel and panel.SearchPanel.SearchBox==b or panel.EntryCreation and panel.EntryCreation.Name==b)
  or LFGListApplicationDialog and LFGListApplicationDialog.Description and b==LFGListApplicationDialog.Description.EditBox
  or LFGListApplicationDialogDescription and b==LFGListApplicationDialogDescription.EditBox
  or LFGListCreationDescription and LFGListCreationDescription.EditBox==b
  or (b==MacroFrameText or b==SendMailSubjectEditBox or b==SendMailNameEditBox or b==recipient() or b==SendMailBodyEditBox) and not self:FindSearchField(b)
end
local function currency(frame,box)
 if not visible(frame) or locked(frame) then return end
 for _,part in ipairs({'Gold','Silver','Copper'}) do
  if frame[part..'Box']==box or frame[part:lower()]==box then return part end
 end
end
function P:MoneyPart(box)
 local ah=AuctionHouseFrame
 if visible(ah) then
  for _,key in ipairs({'CommoditiesSellFrame','ItemSellFrame'}) do
   local owner=ah[key]
   local value=visible(owner) and owner.PriceInput and currency(owner.PriceInput.MoneyInputFrame,box)
   if value then
    local item=owner:GetItem()
    if item and not (issecretvalue and issecretvalue(item)) then return value,'Listing',item end
   end
  end
  return
 end
 local unit=currency(SendMailMoney,box)
 if unit then
  local who=SendMailNameEditBox and SendMailNameEditBox:GetText()
  if not who or issecretvalue and issecretvalue(who) then return false end
  return unit,'Mail',who
 end
 unit=currency(TradePlayerInputMoneyFrame,box)
 if unit then
  local id=UnitGUID and UnitGUID('NPC')
  if id and not (issecretvalue and issecretvalue(id)) then return unit,'Trade',id end
  return false
 end
end
-- Preserve Forever's own protected stack selector. It already binds both directions.
function P:ExplainStack()
 if visible(StackSplitFrame) then
  local f=StackSplitFrame
  local label='Split stack'
  if not locked(f) and not (issecretvalue and (issecretvalue(f.split) or issecretvalue(f.maxStack))) and type(f.split)=='number' and type(f.maxStack)=='number' then label=label..'   '..f.split..' / '..f.maxStack end
  self:VoiceChannelNotice(label..'     D-pad left / right to adjust. Confirm or cancel in WoW.')
  return true
 end
end
