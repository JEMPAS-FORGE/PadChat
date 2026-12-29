local _, P = ...
-- Companion handoff uses the small existing bridge edit box, never OPENCHAT.
-- Sending occurs only in the normal input-bound button callback. Do not call
-- it from timers/text-change callbacks, bypass restrictions or retry a send.
local previousPrepare, previousInit, previousRelease = P.PreparePTT, P.InitPTT, P.PTTReleaseFocus
local channels = {['/s']='SAY',['/y']='YELL',['/p']='PARTY',['/ra']='RAID',
 ['/g']='GUILD',['/o']='OFFICER',['/i']='INSTANCE_CHAT',['/rw']='RAID_WARNING',['/e']='EMOTE'}
local function checksum(value)
 local a,b=1,0
 for i=1,#value do a=(a+value:byte(i))%65521;b=(b+a)%65521 end
 return string.format('%.0f',b*65536+a)
end
local function decode(value)
 if value:gsub('%%[0-9A-F][0-9A-F]',''):find('[^A-Za-z0-9_.~-]') then return end
 return value:gsub('%%([0-9A-F][0-9A-F])',function(v) return string.char(tonumber(v,16)) end)
end
local function destination(command)
 local id=P.ParseBNetVoiceRoute and P:ParseBNetVoiceRoute(command)
 if id then return 'BN_WHISPER',id end
 if command:match('^/search [1-9]%d*$') then return 'SEARCH' end
 if channels[command] then return channels[command] end
 local target=command:match('^/w ([^%s/|;%c]+)$')
 if target and #target<=100 then return 'WHISPER',target end
 local id=tonumber(command:match('^/([1-9]%d?)$'))
 if id and id>=1 and id<=99 then return 'CHANNEL',tostring(id) end
end
function P:DirectVoiceMarker(value)
 self.directVoiceMarker=value;self.directVoiceWriting=true
 self.pttBox:SetText(value);self.directVoiceWriting=false
 self.pttBox:HighlightText()
end
function P:ReceiveDirectVoice(value)
 if self.directVoiceWriting or not self.directVoiceToken then return end
 local id,token,command,encoded,sum=value:match('^PCVD1;(%d+);([0-9.]+);([^;]+);([^;]*);(%d+)$')
 local valid=id and #id<=10 and token==self.directVoiceToken and
  self.directVoiceDeadline and GetTime()<=self.directVoiceDeadline and #value<=2200
 local body=valid and decode(encoded)
 local kind,target
 if valid then kind,target=destination(command) end
 local market=kind=='SEARCH' and self.searchField and self.searchField.auction and self.searchField.market
 if not body or #body==0 or #body>245-#command-1 or
  (market and P.InvalidDraft(body)) or (not market and body:find('[%c|]')) or
  body:match('^%s*$') or not kind or checksum(command..'\n'..body)~=sum then
  -- Held keys may type into the invisible transport. Keep acknowledgements
  -- immutable; an incomplete/malformed payload can never become a send.
  self:DirectVoiceMarker(self.directVoiceMarker);return
 end
 if self.directVoicePending or self.directVoiceConsumed then
  self:DirectVoiceMarker(self.directVoiceMarker);return
 end
 self.directVoiceDeadline=GetTime()+3
 self.directVoicePending={id=id,token=token,command=command,body=body,kind=kind,
  target=target,expires=self.directVoiceDeadline}
 self:DirectVoiceMarker('PCVD_ACK1:'..token..';'..id..';READY')
end
function P:AppendVoiceDraft(body)
 local d=self.voiceDraft
 if not self:DraftVoiceReady() then return 'REFUSED' end
 if self.DraftPhrase then return self:DraftPhrase(body) and 'ISSUED' or 'REFUSED' end
 local phrase=body:match('^%s*(.-)%s*$')
 if phrase=='' or phrase:sub(1,1)=='/' then return 'REFUSED' end
 local gap=d.before:match('%S$') and not phrase:match('^[.,!?]') and ' ' or ''
 local after=d.before..gap..phrase
 if not self.model:Accepts(after) then
  self:VoiceChannelNotice('Draft full. Shorten the message and try again.')
  return 'REFUSED'
 end
 self.model.voiceUndo={before=d.before,after=after,route=self.draftRoute}
 self:SetText(after)
 return 'ISSUED'
end
-- A refused private draft can be retried locally. Keep the text on
-- that model only, never replay a send, field edit, or spoken command.
function P:DraftRetry()
 local m=self.model
 local r=m and m.retryVoice
 if not r then return end
 if GetTime()>r.expires then m.retryVoice=nil;return end
 if not self.open or self.searchField or self.tool or self.auctionOpen or self.tvActionFailed or self.voiceDraft
  or self.invitePicking or self.inviteReady or self.bagLinks or m.fix or m.anchor or m.text:match('^%s*/')
  or InCombatLockdown() or self:StudioModal() then return end
 local cmd=self:VoiceDestination()
 if cmd==r.command and self:ChannelIdentity(cmd)==r.identity and (not self.draftRoute or self.draftRoute==self.displayRoute) then return r end
end
function P:RetryDraft()
 if self.directVoicePending or self.directVoiceDeadline or self.voiceProbeToken then return end
 local r=self:DraftRetry()
 if not r then self:Refresh();return end
 local m=self.model
 local text=m.text
 local gap=text:match('%S$') and not r.body:match('^[.,!?;:]') and ' ' or ''
 local before={before=text,route=self.draftRoute,pos=m.pos,anchor=m.anchor}
 if not m:Replace(gap..r.body,#text,#text) then
  self:VoiceChannelNotice('Shorten the draft before retrying.');return
 end
 m.retryVoice=nil;before.after=m.text;m.voiceUndo=before
 m.row=2;m.col=5;m.navX=nil
 self:Refresh()
 self:VoiceChannelNotice('Restored to the draft. Review before sending.')
end
function P:CommitDirectVoice()
 local pending=self.directVoicePending
 if not pending then return end
 local search,voice,draft,visit=self.searchField,self.voiceField,self.voiceDraft,self.auctionVisit
 -- Refuse a different input field, stale channel, menu, or changed draft.
 local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 local command=self:VoiceTransportDestination()
 local problem
 if self.tvActionFailed then problem='WoW blocked an action. Reload the interface when safe.'
 elseif self.tool or self.StudioModal and self:StudioModal() then problem='A new menu opened. Nothing sent.'
 elseif GetTime()>pending.expires then problem='Delivery timed out.'
 elseif command~=pending.command or self:ChannelIdentity(command)~=self.deliveryChannelName then
  problem='Destination or field changed before delivery.'
 elseif focus and focus~=self.pttBox then problem='A different text box took focus.'
 elseif self:IsOpen() and pending.kind~='SEARCH' then problem='PadChat keyboard is open.'
 elseif not self.voiceField and (self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() or
  self.optionsFrame and self.optionsFrame:IsShown()) then problem='Options are open.' end
 self.directVoicePending=nil;self.directVoiceConsumed=true
 self:PTTReleaseFocus()
 -- ClearFocus/Hide may synchronously run scripts. Check again at the API
 -- boundary, including a complete auction open/close between the two edges.
 if not self.directVoiceConsumed or self.voiceProbeToken then return end
 local replaced=search~=self.searchField or voice~=self.voiceField or draft~=self.voiceDraft or visit~=self.auctionVisit
 if not problem then
  local current=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if current or self.tvActionFailed or replaced or GetTime()>pending.expires or self.tool
    or (pending.kind~='SEARCH' and self:IsOpen()) or self:VoiceTransportDestination()~=pending.command
    or self:ChannelIdentity(pending.command)~=self.deliveryChannelName
    or self.StudioModal and self:StudioModal() then
   problem='Window or destination changed. Nothing sent.'
  end
 end
 local state='REFUSED'
 local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
 if not problem and pending.kind=='SEARCH' and self.voiceDraft then
  state=self:AppendVoiceDraft(pending.body)
 elseif not problem and pending.kind=='SEARCH' and self.voiceField then
  state=self:CommitVoiceField(pending.body)
  if self.voiceField==voice and voice.original and not voice.parked then self:ParkVoiceField() end
 elseif not problem and pending.kind=='SEARCH' then
  local query=pending.body:gsub('[.!?]+$','')
  if self.searchField and (self.searchField.market and self.searchField.auction or self.searchField.kind=='auctionFilter') then
   -- Remove a final recognizer stop as a whole code point.
   query=query:gsub('。$',''):gsub('！$',''):gsub('？$','')
  end
  if self.searchField and self.searchField.number then
   query=self:ParseWholeNumber(pending.body)
   if not query then self:VoiceChannelNotice('Say one whole number, for example, twenty five.') end
  end
  if query and query:match('%S') and self.searchField and self:SearchFieldReady() and self.model:Accepts(query) then
   if self.searchField.number and self.searchField.number.money then
    self:SetText(query);self:VoiceChannelNotice('Review the amount. Apply only changes the field.');state='ISSUED'
   elseif self.searchField.market and self.searchField.auction then
    -- Keep dictation in the Market editor. It replaces the search as one
    -- undoable edit, never submitting the query or touching the native box.
    local m=self.model
    if not self:HasVoiceRecord(query) and not query:match('^%s*/')
     and (query==m.text or m:Replace(query,0,#m.text)) then
     m.pair=nil
     self:Refresh()
     state='ISSUED'
     self:VoiceChannelNotice(self.searchField and self.searchField.recipeEdit and 'Choose Filter to see matching recipes.' or 'Review the search. Edit > Undo restores the previous text.')
    end
   elseif self.searchField.kind=='recipient' then
    local field=self.searchField
    if self:RecipientDraft(query) then
     if field.directID==field.voiceID and not query:match('%s') then
      state=self:ApplySearchField() and 'ISSUED' or 'REFUSED'
     else
      self:VoiceChannelNotice('Check the name, then choose Set To.');state='ISSUED'
     end
    end
   elseif self.searchField.kind=='auctionFilter' then
    if not self:HasVoiceRecord(query) and not query:match('^%s*/') and
     (query==self:GetText() or self.model:Replace(query,0,#self:GetText())) then
     self:Refresh();state='ISSUED';self:VoiceChannelNotice('Review the filter and choose Apply.')
    end
   elseif self.searchField.kind and self.searchField.kind~='query' then
    state=self:DraftPhrase(pending.body) and 'ISSUED' or 'REFUSED'
    if state=='ISSUED' then self:VoiceChannelNotice('Review your text and choose Apply.') end
   else
    self:SetText(query)
    state=self:ApplySearchField() and 'ISSUED' or 'REFUSED'
   end
  end
 elseif not problem and pending.kind=='BN_WHISPER' then
  state=self:SendBNetVoice(pending.command,pending.body) and 'ISSUED' or 'ERROR'
 elseif not problem and type(send)=='function' then
  -- Consume before invoking: even an error after issuance must not retry.
  self.directChatSending=true
  local ok,result=pcall(send,pending.body,pending.kind,nil,pending.target)
  self.directChatSending=nil
  state=ok and result~=false and not self.tvActionFailed and 'ISSUED' or 'ERROR'
 end
 self.deliveryStatus=problem or (state=='ISSUED' and
  (pending.kind=='SEARCH' and 'Field request processed.' or 'Send requested. Check chat for delivery.')
  or state=='ERROR' and 'WoW reported an error. Check chat before retrying.'
  or 'Request declined. Check the field and destination.')
 -- A new probe, abort or replacement editor owns its own acknowledgement.
 if replaced or not self.directVoiceConsumed or self.voiceProbeToken or self.auctionVisit~=visit
  or self.voiceField~=voice or self.voiceDraft~=draft or self.searchField and self.searchField~=search then return end
 if draft and pending.kind=='SEARCH' and draft.model==self.model and not search and not voice then
  if state=='ISSUED' then self.model.retryVoice=nil
  elseif state=='REFUSED' and not draft.cancelled and not draft.fix and not self.tvActionFailed and draft.command and not draft.before:match('^%s*/')
    and not self.inviteReady and not self.bagLinks and not self.model.fix and not self:HasVoiceRecord(pending.body)
    and not P.InvalidDraft(pending.body) and not pending.body:match('^%s*/') and pending.body:match('%S') then
   self.model.retryVoice={body=pending.body,command=draft.command,identity=draft.identity,expires=GetTime()+120}
  end
 end
 if self.voiceDraft and state=='ISSUED' then self.deliveryStatus='Added to draft. Choose Send when ready.' end
 self.voiceDraft=nil
 if self.open and draft and not self.tvActionFailed and not InCombatLockdown() then self:Refresh() end
 self:DirectVoiceMarker('PCVD_ACK1:'..pending.token..';'..pending.id..';'..state..';0')
 if self.voiceField then self.voiceField.phase='receipt' end
 -- A newly opened chat/search draft must retain its focus on refusal. The
 -- companion will treat an unavailable acknowledgement as uncertain, not retry.
 local current=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 local staleAuction=state~='ISSUED' and search and search.auctionVisit and
  (self.searchField~=search or not search.voiceID or not self:SearchFieldReady() or self:VoiceTransportDestination()~=pending.command)
 if not staleAuction and not (voice and voice.visit~=self.auctionVisit) and not self.tvActionFailed
  and not self.tradeVoiceInterrupted and not self:TradeActive() and not (self.TransferVisible and self:TransferVisible())
  and (not focus or focus==self.pttBox) and (not current or current==self.pttBox) then
  self.directVoiceDeadline=GetTime()+3
  self.pttBox:Show();self.pttBox:SetFocus();self.pttBox:HighlightText()
  self:DirectVoiceMarker('PCVD_ACK1:'..pending.token..';'..pending.id..';'..state..';'..(state=='ISSUED' and pending.kind~='SEARCH' and self:ShouldLeaveVoiceUIFocus() and '1' or '0'))
 end
end
function P:PTTReleaseFocus()
 previousRelease(self)
 local f=self.voiceField
 if f and f.phase=='probe' then
  if self:ResumeVoiceField() then f.phase='recording' else f.cancelled=true end
 elseif f and f.phase=='receipt' then self:EndVoiceField() end
 if self.directVoiceConsumed then self.directVoiceToken=nil;self.directVoicePending=nil;self.directVoiceDeadline=nil end
end
function P:AbortDirectVoice()
 self.voiceDraft=nil
 self.directVoiceToken=nil;self.directVoicePending=nil;self.directVoiceConsumed=nil
 self.directVoiceDeadline=nil;self.directVoiceMarker=nil
 self.voiceProbeToken=nil;self.voiceProbeDeadline=nil
 previousRelease(self)
 if self.voiceField then self:EndVoiceField() end
end
function P:PreparePTT(invite)
 if self.voiceField and self.voiceField.phase=='delivery' and self.directVoiceToken then return end
 self.directVoicePending=nil;self.directVoiceToken=nil;self.directVoiceConsumed=nil
 self.directVoiceDeadline=nil
 previousPrepare(self,invite)
 -- Invites retain their independently guarded legacy path.
 if not self.pttBox:IsShown() then return end
 self.directVoiceDeadline=GetTime()+3
 if invite then return end
 local token,command,label=self.pttBox:GetText():match('^CKPTT_READY2:([0-9.]+);([^;]+);(.+)$')
 if token and destination(command) then
  self.deliveryChannelName=self:ChannelIdentity(command)
  self.directVoiceToken=token
  self:DirectVoiceMarker('CKPTT_READY3:'..token..';'..command..';'..label)
 end
end
function P:InitPTT()
 previousInit(self)
 if self.directVoiceButton or not self.pttBox then return end
 self.pttBox:SetMaxLetters(2400)
 local changed=self.pttBox:GetScript('OnTextChanged')
 self.pttBox:SetScript('OnTextChanged',function(box,...)
  if self.directVoiceToken then self:ReceiveDirectVoice(box:GetText())
  elseif changed then changed(box,...) end
 end)
 local button=self.NewFrame('Button','PadChatPTTDirectSend')
 button:RegisterForClicks('AnyUp')
 button:SetScript('OnClick',function() self:CommitDirectVoice() end)
 self.directVoiceButton=button
 local abort=self.NewFrame('Button','PadChatPTTAbort')
 abort:RegisterForClicks('AnyUp');abort:SetScript('OnClick',function() self:AbortDirectVoice() end)
 self.pttBox:SetScript('OnEscapePressed',function() self:AbortDirectVoice() end)
 local function bind()
  if not InCombatLockdown() and not self.tvActionFailed and not self:DeferTradeBindings() then
   self:BridgeSlot(self.pttOwner,1,button:GetName())
   self:BridgeSlot(self.pttOwner,5,abort:GetName())
  end
 end
 self.refreshDirectSlots=bind
 local events=self.pttOwner:GetScript('OnEvent')
 self.pttOwner:SetScript('OnEvent',function(frame,event,...)
  if events then events(frame,event,...) end
  if event=='PLAYER_ENTERING_WORLD' or event=='PLAYER_REGEN_ENABLED' then
   C_Timer.After(.1,bind)
  end
 end)
 bind()
end
