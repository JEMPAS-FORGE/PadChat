local _,P=...

-- The companion already treats /search <id> as a field-only delivery.
-- Reuse that wire format so spoken words can never be interpreted as an invite.
local function secret(value)
 return issecretvalue and issecretvalue(value)
end

function P:CanDictateToField(box)
 if self.StudioModal and self:StudioModal() then return false end
 if self:NativeBagSearch(box) or self:NativeAuctionEditor(box) then return false end
 if not box or secret(box) or box==self.pttBox or box==self.typeBox or InCombatLockdown() then return false end
 if box.IsForbidden and box:IsForbidden() or self.RestrictedField and self:RestrictedField(box) then return false end
 if box.IsNumeric and box:IsNumeric() and self.NumberField and not self:NumberField(box) then return false end
 return box.IsObjectType and (not box.IsForbidden or not box:IsForbidden())
  and box:IsObjectType('EditBox') and not box:IsProtected() and box:IsVisible()
  and box:IsEnabled() and not box:IsPassword() and box.GetCursorPosition and box.Insert
end

local function snapshot(box)
 local text=box:GetText()
 local cursor=box:GetCursorPosition()
 local kind=box.GetChatType and box:GetChatType()
 if secret(text) or secret(cursor) or secret(kind) or type(text)~='string' or type(cursor)~='number'
  or cursor<0 or cursor>#text or P:HasVoiceRecord(text) then return end
 local tell=box.GetTellTarget and box:GetTellTarget()
 local channel=box.GetChannelTarget and box:GetChannelTarget()
 if secret(tell) or secret(channel) then return end
 local target=(kind=='WHISPER' or kind=='BN_WHISPER') and tell or kind=='CHANNEL' and channel or nil
 return {text=text,cursor=cursor,kind=kind,target=target,tell=tell,channel=channel,visible=box:IsVisible()}
end

local function same(a,b)
 return a and b and a.text==b.text and a.cursor==b.cursor and a.kind==b.kind
  and a.tell==b.tell and a.channel==b.channel and a.visible==b.visible
end

local function accessible(f)
 local box=f.box
 return not P.tvActionFailed and not InCombatLockdown() and not (P.StudioModal and P:StudioModal())
  and not P:NativeBagSearch(box) and not P:NativeChatOwnsFocus(box) and not P:NativeAuctionEditor(box)
  and (not P.ControllerInputStable or P:ControllerInputStable())
  and (not box.IsForbidden or not box:IsForbidden())
  and not (P.RestrictedField and P:RestrictedField(box))
  and not box:IsProtected() and box:IsEnabled() and not box:IsPassword()
  and (not f.nativeChat or box.chatFrame:IsVisible())
end

function P:BeginVoiceField(box)
 if self:NativeChatOwnsFocus(box) then return end
 local visit=self.auctionVisit
 if not self:CanDictateToField(box) or GetCurrentKeyBoardFocus()~=box then return end
 local original=snapshot(box)
 if not original or ((original.kind=='BN_WHISPER' or original.kind=='WHISPER') and not original.target) then return end
 if (original.kind=='WHISPER' or original.kind=='BN_WHISPER') and
  (self.optionsFrame and self.optionsFrame:IsShown() or self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown()) then return end
 local number
 if box:IsNumeric() then
  number=self:NumberField(box)
  if not number or original.kind then return end
 end
 self.searchSequence=(self.searchSequence or 0)+1
 self.voiceField={box=box,original=original,id=self.searchSequence,phase='probe',number=number,visit=visit,
  nativeChat=box.chatFrame and box.chatFrame.editBox==box and box.SetChatType and box.SetTellTarget}
 local f=self.voiceField
 if f.nativeChat and (original.kind=='WHISPER' or original.kind=='BN_WHISPER') then
  f.whisperKind=original.kind
  f.whisperTarget=original.target
  if original.kind=='BN_WHISPER' then
   f.whisperAccount=self:FindBNetRecipient(original.target)
  end
 end
 return self:ParkVoiceField()
end

function P:ParkVoiceField()
 local f=self.voiceField
 if f and self:NativeChatOwnsFocus(f.box) then return end
 if not f or f.cancelled or not accessible(f) or GetCurrentKeyBoardFocus()~=f.box or
  not same(f.original,snapshot(f.box)) then return end
 -- Record only changes made synchronously by Blizzard's own focus-loss handler.
 f.switching=true
 self.pttBox:Show()
 if self.voiceField~=f or f.cancelled or not accessible(f) or GetCurrentKeyBoardFocus()~=f.box then
  f.switching=nil;f.cancelled=true;self.pttBox:Hide();return
 end
 self.pttBox:SetFocus()
 f.switching=nil
 f.parked=snapshot(f.box)
 if f.cancelled or not accessible(f) or GetCurrentKeyBoardFocus()~=self.pttBox or not f.parked or f.original.text~=f.parked.text then return end
 if not same(f.original,f.parked) and not (f.nativeChat and f.original.text=='') then return end
 return true
end

function P:VoiceFieldValid()
 local f=self.voiceField
 -- Whisper editors can survive a complete auction visit, even during
 -- SetFocus or Insert. A reply still needs the original interaction.
 if not f or f.cancelled or f.visit~=self.auctionVisit or not accessible(f) then return false end
 if f.number and not self:CurrentNumberField(f.number) then return false end
 local focus=GetCurrentKeyBoardFocus()
 if f.parked then
  return (not focus or focus==self.pttBox) and same(f.parked,snapshot(f.box))
 end
 return focus==f.box and same(f.original,snapshot(f.box))
end

function P:ResumeVoiceField()
 local f=self.voiceField
 if f and self:NativeChatOwnsFocus(f.box) then return end
 if not f or not f.original or not f.parked or not self:VoiceFieldValid() then return end
 local box,original=f.box,f.original
 if f.nativeChat and original.text=='' then
  if not box:IsVisible() then box:Show() end
  if original.kind~=f.parked.kind then box:SetChatType(original.kind) end
  if original.target~=f.parked.target then
   if original.kind=='WHISPER' or original.kind=='BN_WHISPER' then box:SetTellTarget(original.target)
   elseif original.kind=='CHANNEL' then box:SetChannelTarget(original.target) end
  end
 end
 -- Show and chat setters may have activated a different editor or changed
 -- the controller UI. The original snapshot alone cannot grant focus.
 local focus=GetCurrentKeyBoardFocus()
 if secret(focus) or focus and focus~=self.pttBox and focus~=box then return end
 if self.voiceField~=f or f.cancelled or f.visit~=self.auctionVisit or not box:IsVisible() or not accessible(f) then return end
 if focus~=box then box:SetFocus() end
 f.parked=nil
 return self:VoiceFieldValid()
end

function P:EndVoiceField()
 if self.voiceField then
  self:ResumeVoiceField()
  self.voiceField=nil
 end
end

function P:CommitVoiceField(words)
 local f=self.voiceField
 if not self:ResumeVoiceField() then return 'REFUSED' end
 local box,o=f.box,f.original
 -- These Auctionator fields use the native edit-box path, including its
 -- caret and draft checks. Treat only the actual search inputs as queries.
 local shopping=AuctionatorShoppingFrame and AuctionatorShoppingFrame.SearchOptions
 local cancelling=AuctionatorCancellingFrame
 if not o.kind and ((shopping and box==shopping.SearchString) or
    (cancelling and box==cancelling.SearchFilter) or box==BrowseName) then
  words=words:gsub('[.!?]+$','')
  if not words:match('%S') then return 'REFUSED' end
 end
 if f.number then
  local value=self:ParseWholeNumber(words)
  if not value then
   self:VoiceChannelNotice('Say one whole number, for example, twenty five.')
   return 'REFUSED'
  end
  local applied=self:WriteNumber(f.number,value)
  if applied then
   f.number.original=box:GetText()
   f.original=snapshot(box)
   return 'ISSUED'
  end
  return 'REFUSED'
 end
 if box:IsNumeric() then return 'REFUSED' end
 local before=o.text:sub(1,o.cursor)
 local after=o.text:sub(o.cursor+1)
 if not box:IsNumeric() and after=='' and before:match('[%w\128-\255]$') and words:match('^[%w\128-\255]') then words=' '..words end
 local value=before..words..after
 if f.whisperKind and (#value>245 or P.InvalidDraft(value) or value:match('^%s*/')) then return 'REFUSED' end
 local bytes,letters=box:GetMaxBytes(),box:GetMaxLetters()
 if bytes>0 and #value>bytes or letters>0 and #value:gsub('[\128-\191]','')>letters then return 'REFUSED' end
 -- Use the captured byte caret even if focus changes cleared native selection.
 box:SetCursorPosition(o.cursor)
 if not self:VoiceFieldValid() or GetCurrentKeyBoardFocus()~=box then return 'REFUSED' end
 -- A display name or numeric ID may now point at another account. Do
 -- this before insertion as well as checking the recipient at commit.
 if f.whisperKind=='BN_WHISPER' and (not f.whisperAccount or
   f.whisperTarget~=f.whisperAccount.tag and self:FindBNetRecipient(f.whisperTarget)~=f.whisperAccount) then return 'REFUSED' end
 box:Insert(words)
 f.original=snapshot(box)
 if not f.original or f.original.text~=value then return 'REFUSED' end
 if not f.whisperKind then return 'ISSUED' end
 -- Insertion may run native text-change scripts. Recheck the conversation
 -- before issuing exactly one whisper from this bound commit callback.
 if not self:VoiceFieldValid() or f.original.kind~=f.whisperKind or f.original.target~=f.whisperTarget then return 'REFUSED' end
 if f.whisperKind=='BN_WHISPER' then
  local result=self:SendFocusedBNetReply(f.whisperAccount,f.whisperTarget,value)
  if result~='ISSUED' then return result end
 else
  local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  if type(send)~='function' then return 'REFUSED' end
  local ok,result=pcall(send,value,'WHISPER',box.languageID,f.whisperTarget)
  if not ok or result==false or self.tvActionFailed then return 'ERROR' end
 end
 if self:VoiceFieldValid() then
  box:SetText('')
  f.original=snapshot(box)
 end
 return 'ISSUED'
end
