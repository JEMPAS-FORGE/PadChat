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
function P:OpenRecipient()
 if not self.open or self.tool or self.invitePicking or self.searchField or GetCurrentKeyBoardFocus() then return end
 local b=self:MailBox()
 if not b then self:VoiceChannelNotice('Open Send Mail and select To first.');return end
 self:Close()
 self:Open(b)
end
local function validName(s)
 -- WoW validates delivery. Preserve accents, realm suffixes and regional surnames.
 return P.PlayerText(s,100) and not s:find('[/#;.,!?]') and not s:find('  ',1,true)
end
function P:RecipientDraft(body)
 if issecretvalue and issecretvalue(body) or type(body)~='string' then return false end
 local text=body:match('^ *(.-) *$'):gsub('[.,!?]+$',''):gsub(' *%- *','-')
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
 if issecretvalue and issecretvalue(text) or type(text)~='string' then return false end
 text=text:match('^ *(.-) *$')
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
 if self.NoteMailAddress then self:NoteMailAddress(text) end
 self:Close()
 self:VoiceChannelNotice('To filled. Check the recipient before sending in WoW.')
 return true
end
-- Keep mail separate from the whisper picker. Mail needs a character
-- address, including its realm when appropriate, never an account tag.
local function rosterValue(fn,...)
 if type(fn)~='function' then return end
 local ok,v=pcall(fn,...)
 if ok and not (issecretvalue and issecretvalue(v)) then return v end
end
local function rosterCount(fn,...)
 local n=rosterValue(fn,...)
 return type(n)=='number' and n>=1 and n<=2000 and math.floor(n) or 0
end
local function mailText(s)
 return validName(s) and not s:match('^ ') and not s:match(' $') and s or nil
end
local function gameAddress(g)
 if not g or g.isAppearOffline or g.isOnline==false then return nil,'Character offline' end
 if g.clientProgram~=(BNET_CLIENT_WOW or 'WoW') then return nil,'No WoW character' end
 if g.wowProjectID and WOW_PROJECT_ID and g.wowProjectID~=WOW_PROJECT_ID then return nil,'Different WoW version' end
 if g.isInCurrentRegion==false then return nil,'Different region' end
 local name=mailText(g.characterName)
 if not name then return nil,'Character not available' end
 local check=not (g.isOnline and WOW_PROJECT_ID and g.wowProjectID==WOW_PROJECT_ID and g.isInCurrentRegion)
 if name:find('-',1,true) or g.realmID and g.realmID>0 and g.realmID==rosterValue(GetRealmID) then
  return name,nil,check
 end
 local realm=mailText(g.realmName) or mailText(g.realmDisplayName)
 -- If only a name is available, let the player check the realm and edit
 -- the draft. Never silently assume it is a same-realm address.
 if not realm then return name,nil,true end
 realm=realm:gsub(' ','')
 local here=rosterValue(GetNormalizedRealmName) or (rosterValue(GetRealmName) or ''):gsub(' ','')
 if realm~=here then name=name..'-'..realm end
 return name,nil,check
end
local function mailRoster(p)
 local rows,seen={},{}
 local function add(name,tag,check)
  name=mailText(name)
  if not name or not p.model:Accepts(name) then return false end
  local key=P.Normalize(name)
  local row=seen[key]
  if not row then
   row={name=name,review=check};rows[#rows+1]=row;seen[key]=row
  elseif not check then row.review=false end
  if tag then row.tag=tag end
  row.label=name..(row.tag and '   /   '..row.tag or '')..(row.review and '   (check realm)' or '')
  return true
 end
 local friends=C_FriendList
 for i=1,rosterCount(friends and friends.GetNumFriends) do
  local f=rosterValue(friends.GetFriendInfoByIndex,i)
  if f then pcall(function() add(f.name) end) end
 end
 local function account(i)
  local a=rosterValue(C_BattleNet.GetFriendAccountInfo,i)
  if a and a.appearOffline then return end
  local tag=a and a.battleTag
  tag=not (issecretvalue and issecretvalue(tag)) and type(tag)=='string' and mailText(tag:match('^([^#]+)')) or 'Battle.net'
  local found,reason=false,nil
  local function game(g)
   if not g or g.isAppearOffline or g.isOnline==false then return end
   local name,why,check=gameAddress(g)
   if (not name or check) and g.gameAccountID and g.gameAccountID>0 then
    local detail=rosterValue(C_BattleNet.GetGameAccountInfoByID,g.gameAccountID)
    if detail and detail.gameAccountID==g.gameAccountID and detail.isOnline and not detail.isAppearOffline
      and (not g.characterName or g.characterName=='' or g.characterName==detail.characterName)
      and (not g.wowProjectID or detail.wowProjectID==g.wowProjectID) and g.isInCurrentRegion~=false then
     local full,_,review=gameAddress(detail)
     if full and (not name or not review) then name,check=full,review end
    end
   end
   if name then
    if add(name,tag,check) then found=true else reason='Too long for To' end
   elseif g.clientProgram==(BNET_CLIENT_WOW or 'WoW') then reason=why end
  end
  if a then pcall(game,a.gameAccountInfo) end
  for j=1,rosterCount(C_BattleNet.GetFriendNumGameAccounts,i) do
   pcall(game,rosterValue(C_BattleNet.GetFriendGameAccountInfo,i,j))
  end
  if not found and a and a.bnetAccountID then
   local other=rosterValue(C_BattleNet.GetAccountInfoByID,a.bnetAccountID)
   if other and other.bnetAccountID==a.bnetAccountID and not other.appearOffline then pcall(game,other.gameAccountInfo) end
  end
  if not found and reason then rows[#rows+1]={label=tag..'   /   '..reason,unavailable=true} end
 end
 if C_BattleNet then for i=1,rosterCount(BNGetNumFriends) do pcall(account,i) end end
 table.sort(rows,function(a,b)
  if a.unavailable~=b.unavailable then return not a.unavailable end
  return P.Normalize(a.label)<P.Normalize(b.label)
 end)
 return rows
end
function P:MailFriends()
 local field=self.searchField
 if not self.open or not field or field.kind~='recipient' or not self:SearchFieldReady()
  or self.tvActionFailed or self.voiceField or self:StudioModal() then return end
 local entries=mailRoster(self)
 for _,item in ipairs(entries) do
  item.run=function()
   if self.searchField~=field or not self:SearchFieldReady() then self:Close();return end
   if item.unavailable then self:MailFriends();return end
   -- A roster index can point to somebody else after a login or logout.
   local found=false
   for _,current in ipairs(mailRoster(self)) do
    if current.name==item.name and current.label==item.label then found=true;break end
   end
   if not found then
    self:MailFriends();self:VoiceChannelNotice('Friend changed. Choose the character again.');return
   end
   self:CloseTools()
   if not self:RecipientDraft(item.name) then return end
   if item.review then
    self.keyboardHint:SetText('Check the character and realm. Edit the name if needed, then choose Set To.')
    self:VoiceChannelNotice('Check the realm before choosing Set To. Nothing sent.')
   elseif field.original=='' or field.original==item.name then
    if self:MailStep(field) then self:NextMailField() else self:ApplySearchField() end
   else self:VoiceChannelNotice('Review the replacement and choose Set To. Cancel keeps the original.') end
  end
 end
 if #entries==0 then
  entries[1]={label='Refresh friends',unavailable=true,run=function() self:MailFriends() end}
 end
 self:Tools('Mail to a friend',entries)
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
 for _,friend in ipairs(mailRoster(self)) do if not friend.review then add(friend.name) end end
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
 if P.auctionOpen and visible(AuctionHouseFrame) then
  local shop=AuctionatorShoppingFrame
  local cancel=AuctionatorCancellingFrame
  if visible(shop) and shop.SearchOptions and shop.SearchOptions.SearchString==b then
   return 'Auctionator  /  Shopping','auctionFilter'
  end
  if visible(cancel) and cancel.SearchFilter==b then return 'Auctionator  /  Cancelling','auctionFilter' end
 end
 if b==recipient() then return 'Mail  /  To','recipient' end
 if (b==SendMailSubjectEditBox or b==SendMailBodyEditBox) and SendMailFrame and not visible(SendMailFrame) then return end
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
 if self.AddonNoteContext and OddJobsFrame then
  local context=self:AddonNoteContext(b)
  if context then return context end
 end
 if b and b==recipient() then return self.mailSession or 0 end
 if self.auctionOpen and b then
  if AuctionatorShoppingFrame and AuctionatorShoppingFrame.SearchOptions and AuctionatorShoppingFrame.SearchOptions.SearchString==b then return AuctionatorShoppingFrame end
  if AuctionatorCancellingFrame and AuctionatorCancellingFrame.SearchFilter==b then return AuctionatorCancellingFrame end
 end
 if b==MacroFrameText then return MacroFrame and MacroFrame.selectedMacro end
 if b==SendMailSubjectEditBox or b==SendMailBodyEditBox then
  local to=recipient()
  if to and locked(to) then return false end
  local name=to and to:GetText()
  if issecretvalue and issecretvalue(name) then return false end
  return tostring(self.mailSession or 0)..'/'..(name or '')
 end
end
-- Native edit restrictions can change without the box being replaced.
-- Never fall through to another editing route if a check becomes unavailable.
local function writeLocked(b)
 if issecretvalue and issecretvalue(b) or not b or locked(b) then return true end
 local parent=b.GetParent and b:GetParent()
 if parent and (parent.IsForbidden and parent:IsForbidden() or parent.EditBox==b and parent.secureReferenceStr) then return true end
 return false
end
function P:FieldWriteLocked(b)
 local ok,blocked=pcall(writeLocked,b)
 return not ok or blocked
end
function P:RestrictedField(b)
 if not b then return end
 if self:FieldWriteLocked(b) then return true end
 local panel=LFGListFrame
 return panel and (panel.SearchPanel and panel.SearchPanel.SearchBox==b or panel.EntryCreation and panel.EntryCreation.Name==b)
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
   if visible(owner) then
    local value=owner.PriceInput and currency(owner.PriceInput.MoneyInputFrame,box)
    local label=key=='ItemSellFrame' and 'Buyout' or 'Price per item'
    if not value and key=='ItemSellFrame' and visible(owner.SecondaryPriceInput) then
     value=currency(owner.SecondaryPriceInput.MoneyInputFrame,box)
     label='Starting bid'
    end
    if value then
     local item=owner:GetItem()
     if not (issecretvalue and issecretvalue(item)) and item then return value,'Listing',item,label end
    end
   end
  end
  return
 end
 local unit=currency(SendMailMoney,box)
 if unit then
  local to=recipient()
  local who=to and not locked(to) and to:GetText()
  if not who or issecretvalue and issecretvalue(who) then return false end
  -- The same edit boxes can either pay the recipient or charge them.
  local mode
  if SendMailSendMoneyButton or SendMailCODButton then
   local send,cod=SendMailSendMoneyButton,SendMailCODButton
   if not send or not cod or not visible(send) or not visible(cod) then return false end
   local giving,charging=send:GetChecked(),cod:GetChecked()
   if issecretvalue and (issecretvalue(giving) or issecretvalue(charging)) or (not giving)==(not charging) then return false end
   mode=giving and 'Send money' or 'C.O.D.'
  end
  return unit,'Mail',who,mode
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

-- Only a known, visible editor on the active native panel. Do not move
-- Blizzard's arrow, fake a click, or infer a destination from nearby text.
local function markedField(p)
 local nav=SmartNavigation
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 if not nav or not mgr or not mgr.isUIFocused or nav.bindingActive==false or nav.isCursorSuspended
  or nav.IsCursorHidden and nav:IsCursorHidden() or nav.GetAlpha and nav:GetAlpha()==0 then return end
 local b
 if not p.auctionOpen and nav.GetCurrentButton and recipient() then b=nav:GetCurrentButton() else b=nav.currentButton end
 if not b or issecretvalue and issecretvalue(b) or b==p.pttBox or p:FieldWriteLocked(b)
  or b.blockSmartNavClick or not p:AuctionPanelMatches(b) then return end
 if p.auctionOpen then
  -- Let Buy, its results and the recovery path keep their existing rules.
  local _,_,_,kind=p:FindSearchField(b)
  if kind=='auctionFilter' then return b end
  local n=p:NumberField(b)
  if n and n.session and n.money then return b end
  return
 end
 if p:FindSearchField(b)==b then return b end
 local n=p:NumberField(b)
 if n and (n.mailVisit or n.spinner) then return b end
end
function P:HighlightedField()
 if self.open or self:StudioModal() or InCombatLockdown() or GetCurrentKeyBoardFocus() or self.auctionOpen and self:ManualAuctionInput() then return end
 local ok,b=pcall(markedField,self)
 if ok then return b end
end

function P:MailStep(field)
 if not field or field.mailVisit==nil or field.mailVisit~=(self.mailSession or 0) then return end
 local dest,title
 if field.kind=='recipient' then dest,title=SendMailSubjectEditBox,'Subject'
 elseif field.box==SendMailSubjectEditBox then dest,title=SendMailBodyEditBox,'Body' end
 if dest and dest~=field.box and self:FindSearchField(dest)==dest then return dest,title end
end
function P:NextMailField()
 local f=self.searchField
 local dest=self:MailStep(f)
 if self.voiceDraft or self.voiceField or self.tool then return end
 if not dest or not self:SearchFieldReady() then
  self:VoiceChannelNotice('Mail changed. Check the address in WoW before continuing.')
  return
 end
 local to=recipient()
 if not to or self:MailBox()~=to then return end
 local name=to:GetText()
 if issecretvalue and issecretvalue(name) then return end
 if f.kind=='recipient' then name=self:GetText():match('^%s*(.-)%s*$') end
 if not self:ApplySearchField() or self.open or self.tvActionFailed or InCombatLockdown() or self:StudioModal()
  or self.auctionOpen or GetCurrentKeyBoardFocus() or self:MailStep(f)~=dest or self:MailBox()~=to then return end
 local actual=to:GetText()
 if issecretvalue and issecretvalue(actual) or actual~=name then return end
 self:Open(dest)
end
