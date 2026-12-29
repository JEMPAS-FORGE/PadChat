local _, CK = ...
-- This bridge only reads Blizzard chat state. Native typing/sending is done by
-- the user's PTT helper through normal keyboard input, including in combat.
local prefix = {SAY='/s', YELL='/y', PARTY='/p', RAID='/ra', GUILD='/g',
    OFFICER='/o', INSTANCE_CHAT='/i', RAID_WARNING='/rw', EMOTE='/e'}

-- Focus can move between a successful helper copy and the OS paste.
-- Never carry a recognizable record from the field into a draft or reply.
function CK:HasVoiceRecord(text)
 return text:find('PCVD1;%d+;') or text:find('PCVS1;[%d.]+;') or text:find('PCVQ2;[%d.]+;')
  or text:find('PCVD_ACK1:[%d.]+;') or text:find('CKPTT_READY3:[%d.]+;') or text:find('PCVRD1;[%d.]+;')
end

function CK:RememberVoiceChannel(kind, target, replyType)
    if not kind then return end
    local bn
    if kind=='BN_WHISPER' or kind=='REPLY' and replyType=='BN_WHISPER' then
        bn=self:FindBNetRecipient(target);if not bn then return end
        target=bn.id
    end
    local previous=self.voiceLastChannel
    self.pendingNativeWhisper=nil
    -- Keep the selected Reply destination after our own successful whisper.
    if previous and previous.chatType=='REPLY' and previous.target==target and previous.replyType==kind and (not bn or previous.bnGeneration==bn.generation) then return end
    self.voiceLastChannel = {chatType=kind, target=target, replyType=replyType, bnGeneration=bn and bn.generation}
    -- Slot numbers survive channel changes. Pin the full zone or custom name.
    if kind=='CHANNEL' then
        local entry=self:VoiceChannelEntry(target)
        self.voiceLastChannel.trade=entry and self:IsVoiceTradeChannel(entry.name) or false
        self.voiceLastChannel.channelName=entry and not entry.disabled and entry.name or nil
    end
    if self.open and not self.searchField and self.RefreshDestination then self:RefreshDestination() end
end

function CK:VoiceReplyTarget()
    local name,kind
    if ChatFrameUtil and ChatFrameUtil.GetLastTellTarget then name,kind=ChatFrameUtil.GetLastTellTarget()
    elseif ChatEdit_GetLastTellTarget then name,kind=ChatEdit_GetLastTellTarget() end
    kind=kind or 'WHISPER'
    if issecretvalue and issecretvalue(name) then return end
    if type(name)~='string' or name=='' or #name>100 or name:find('[%c/|;]') then return end
    if kind~='WHISPER' and kind~='BN_WHISPER' then return end
    return name,kind
end

local function whisperAddress(name)
    -- Forever accepts First-Last as the unambiguous full character name.
    -- Use an explicit recipient, never /r, which could switch recipients if
    -- another whisper arrives between the handshake and native text entry.
    if issecretvalue and issecretvalue(name) then return end
    if type(name)~='string' or name=='' or #name>100 or name:find('[%c/|;]') then return end
    if name:find('%s') then
        if not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) or not name:match('^[^%s]+ [^%s]+$') then return end
        name=name:gsub(' ','-')
    end
    return name
end

function CK:MatchesKeyboardSend(text,kind,target)
    local p=self.keyboardDispatch
    if not p or not self.open or self.searchField or p.model~=self.model or p.draft~=self:GetText()
     or GetTime()>p.expires or self.tvActionFailed then return false end
    local route=prefix[kind or 'SAY']
    if kind=='WHISPER' then
        local name=whisperAddress(target)
        if not name then return false end
        route='/w '..name
    elseif kind=='CHANNEL' then
        local id=tonumber(target)
        if not id then return false end
        route='/'..id
    end
    return route and route:lower()==p.route:lower() and
      (text==p.body or text:match('^%s*(.-)%s*$')==p.body:match('^%s*(.-)%s*$'))
end

-- Keep native chat out of the generic search editor. A controller shortcut
-- must bind the displayed recipient before WoW resets the edit box on blur.
-- On Forever, chat focus loss calls ClearGamepadFocus. Changing focus from
-- addon Lua can move the native binding stack into an insecure context.
-- Keep the edit box under WoW's control even during a controller mode change.
function CK:NativeChatOwnsFocus(box)
 if not box or issecretvalue and issecretvalue(box) or box.IsForbidden and box:IsForbidden() then return false end
 local frame=box.chatFrame
 return frame and frame.editBox==box and (frame.ClearGamepadFocus or GamepadMode and GamepadMode.FrameControlsManager) and true or false
end
function CK:ExplainNativeChat(box)
 self:ObserveTell(box)
 if self:RecentTell(6) then
  self:VoiceChannelNotice('Press Esc in WoW, then open PadChat.\nCheck the whisper recipient before sending.')
 else
  self:VoiceChannelNotice('Finish chat in WoW first.\nThen open PadChat and choose a recipient.')
 end
end
function CK:IsWhisperEditor(box)
 if not box or issecretvalue and issecretvalue(box) or box.IsForbidden and box:IsForbidden()
  or not box.chatFrame or box.chatFrame.editBox~=box or not box.GetChatType or not box.GetTellTarget then return end
 local kind=box:GetChatType()
 if not (issecretvalue and issecretvalue(kind)) and (kind=='WHISPER' or kind=='BN_WHISPER') then return true end
 local prefix=self.nativeTellPrefix
 if prefix and prefix.box==box then
  local text=box:GetText()
  return not (issecretvalue and issecretvalue(text)) and prefix.text==text
 end
end
function CK:ReadWhisperEditor(box)
 if not self:IsWhisperEditor(box) or not self:CanDictateToField(box) or GetCurrentKeyBoardFocus()~=box
  or self.inviteReady or self.inviteBattleNet or self.bagLinks or self.voiceProbeToken or self.voiceField
  or self.directVoicePending or self.voiceDraft or self.auctionOpen or self:TradeActive() then return end
 local kind,name,text=box:GetChatType(),box:GetTellTarget(),box:GetText()
 if issecretvalue and (issecretvalue(kind) or issecretvalue(name) or issecretvalue(text)) then return end
 local prefix=self.nativeTellPrefix
 if prefix and prefix.box==box and prefix.text==text and kind~='BN_WHISPER' then
  if kind=='WHISPER' and name and name~='' and whisperAddress(name)~=whisperAddress(prefix.name) then return end
  kind,name,text='WHISPER',prefix.name,''
 end
 if self.InvalidDraft(text) or #text>220 or text:match('^%s*/') or self:HasVoiceRecord(text) then return end
 if kind=='BN_WHISPER' then
  local entry=self:FindBNetRecipient(name)
  if entry then return {kind=kind,target=entry.id,command=self:BNetVoiceRoute(entry.id,entry.generation),text=text} end
 elseif kind=='WHISPER' then
  local address=whisperAddress(name)
  if address and address:find('%S') then return {kind=kind,target=name,command='/w '..address,text=text} end
 end
end
-- A controller focus change can dismiss Tell before the opening button
-- reaches us. Keep only a short-lived name, never draft text or a send route.
local function emptyCharacterTell(p,box)
 if not box or not p:IsWhisperEditor(box) or not p:CanDictateToField(box) then return end
 local kind,name,text=box:GetChatType(),box:GetTellTarget(),box:GetText()
 if issecretvalue and (issecretvalue(kind) or issecretvalue(name) or issecretvalue(text)) then return end
 if kind=='WHISPER' and text=='' and whisperAddress(name) and not name:find('#',1,true) then return name end
end
function CK:ObserveTell(box)
 if self:NativeChatOwnsFocus(box) and self:IsWhisperEditor(box) then self.pendingNativeWhisper=true end
 if self.open or self.auctionOpen or self:TradeActive() or self.voiceField or self.voiceProbeToken
  or self.voiceDraft or self.directVoicePending or self.tvActionFailed or InCombatLockdown() then
  self.recentTell=nil;return
 end
 local ok,name=pcall(emptyCharacterTell,self,box)
 if not ok or not name then self.recentTell=nil;return end
 local v=self.recentTell
 if not v or v.name~=name then
  v={name=name,visit=self.auctionVisit,trade=self.tradeGeneration}
  self.recentTell=v
 end
 v.at=GetTime()
end
function CK:RecentTell(seconds)
 local v=self.recentTell
 if v and v.visit==self.auctionVisit and v.trade==self.tradeGeneration and GetTime()-v.at<=seconds
  and not self.auctionOpen and not self:TradeActive() and not self.voiceField and not self.voiceProbeToken
  and not self.voiceDraft and not self.directVoicePending and not self.tvActionFailed and not InCombatLockdown()
  and whisperAddress(v.name) then return v.name end
end
function CK:TakeTellChoice()
 -- Some controller chat windows remain active without keyboard focus.
 local ok,box=pcall(function() return ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow() end)
 if ok and box then
  local valid,name=pcall(emptyCharacterTell,self,box)
  if valid and name then self:ObserveTell(box)
  else
   local safe,visible=pcall(function() return box.IsVisible and box:IsVisible() end)
   if not valid or not safe or visible then self.recentTell=nil;return end
  end
 end
 -- Allow time to put down the mouse and pick up the controller.
 -- A lost-focus destination is only an offer, never a send route.
 local name=self:RecentTell(6)
 if self.recentTell and not self.recentTell.offered and name then
  self.recentTell.offered=true
  local command='/w '..whisperAddress(name)
  if self:VoiceDestination()~=command then return name end
 end
end
function CK:SelectNativeVoiceWhisper(name)
    self.recentTell=nil
    self.nativeTellPrefix=nil
    local address=whisperAddress(name)
    if not address or not self.db or self.conflictingAddon or self.tvActionFailed then return end
    -- The user chose Send Message. Keep the native editor and its focus intact.
    -- Only adopt a native empty whisper or the exact prefix WoW opened for it.
    local box=ChatFrameUtil.GetActiveWindow()
    if not box or GetCurrentKeyBoardFocus()~=box then return end
    local draft=box:GetText()
    if issecretvalue and issecretvalue(draft) then return end
    if type(draft)~='string' then return end
    local kind=box:GetChatType()
    if issecretvalue and issecretvalue(kind) then return end
    if kind=='BN_WHISPER' then return end
    if draft:match('^%s*$') then
        local selected=whisperAddress(box:GetTellTarget())
        if kind~='WHISPER' or not selected or selected:lower()~=address:lower() then return end
    elseif not SLASH_WHISPER1 or draft~=SLASH_WHISPER1..' '..name..' ' then return
    else self.nativeTellPrefix={box=box,text=draft,name=name} end
    if self:NativeChatOwnsFocus(box) then self:ExplainNativeChat(box);return end
    self:ObserveTell(box)
    self:RememberVoiceChannel('WHISPER',name)
    self:VoiceChannelNotice('Whisper to '..name..'\nOpen PadChat to type or hold PTT to dictate.')
end

function CK:VoiceReplyChoices()
    local choices,seen={},{}
    local function add(name,kind)
        if kind=='BN_WHISPER' then
            local entry=self:FindBNetRecipient(name)
            if not entry or seen['bn:'..entry.id] then return false end
            local command,label=self:BNetVoiceRoute(entry.id,entry.generation)
            if not command then return false end
            seen['bn:'..entry.id]=true
            choices[#choices+1]={chatType='REPLY',target=entry.id,replyType='BN_WHISPER',label=label}
            return true
        end
        if kind~='WHISPER' then return false end
        local address=whisperAddress(name)
        if not address or seen[address:lower()] then return false end
        seen[address:lower()]=true
        choices[#choices+1]={chatType='REPLY',target=name,replyType='WHISPER',label='Reply to '..name}
        return true
    end
    local name,kind=self:VoiceReplyTarget()
    local nextTell=ChatFrameUtil and ChatFrameUtil.GetNextTellTarget or ChatEdit_GetNextTellTarget
    local visited={}
    for i=1,20 do
        if issecretvalue and (issecretvalue(name) or issecretvalue(kind)) then break end
        if type(name)~='string' or name=='' then break end
        local key=tostring(kind)..':'..name:lower()
        if visited[key] then break end
        visited[key]=true;add(name,kind)
        if not nextTell then break end
        name,kind=nextTell(name,kind)
    end
    -- Preserve senders already seen this session, even if the native recent
    -- list is displaced by more whispers. Only names are used for reply choices.
    for _,entry in ipairs(self.voiceRecentWhispers or {}) do
        if entry.kind~='BN_WHISPER' or self:BNetVoiceRoute(entry.id,entry.generation) then add(entry.id or entry.name,entry.kind) end
    end
    local selected=self.voiceLastChannel
    if selected and selected.chatType=='REPLY' and (selected.replyType~='BN_WHISPER' or self:BNetVoiceRoute(selected.target,selected.bnGeneration)) then add(selected.target,selected.replyType) end
    return choices
end

-- Keep at most three incoming lines per recent contact in volatile memory.
-- Never put incoming text into an editor, saved variables or diagnostics.
local function rememberLine(self,row,old,message)
    -- Keep reply addresses free of content even when another view holds a reference.
    self.whisperPreview=self.whisperPreview or setmetatable({},{__mode='k'})
    local lines=old and self.whisperPreview[old] or {}
    self.whisperPreview[row]=lines
    if issecretvalue and issecretvalue(message) or type(message)~='string' or #message>1024 or self:HasVoiceRecord(message) then return end
    local text=message:gsub('|H[^|]*|h(.-)|h','%1'):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('[%c]',' ')
    if text:find('|',1,true) or not text:find('%S') then return end
    table.insert(lines,1,text)
    lines[4]=nil
end
function CK:IncomingLines(route)
    route=route and route:match('^([^|]+)')
    if not route or route~=self:VoiceDestination() then return end
    for _,v in ipairs(self.voiceRecentWhispers or {}) do
        local lines=self.whisperPreview and self.whisperPreview[v]
        if lines and #lines>0 then
            if v.kind=='WHISPER' and whisperAddress(v.name) and route:lower()=='/w '..whisperAddress(v.name):lower()
             or v.kind=='BN_WHISPER' and route=='/bnw '..v.id..'.'..v.generation then return lines end
        end
    end
end
function CK:RememberIncomingVoiceWhisper(name,kind,id,message)
    local previous
    if kind=='BN_WHISPER' then
        local entry=self:RememberBNetRecipient(id);if not entry then return end
        local recent=self.voiceRecentWhispers or {}
        for i=#recent,1,-1 do if recent[i].kind=='BN_WHISPER' and recent[i].id==id then
            local old=table.remove(recent,i)
            if old.generation==entry.generation then previous=old end
        end end
        local row={name=entry.tag,kind='BN_WHISPER',id=id,generation=entry.generation}
        rememberLine(self,row,previous,message)
        table.insert(recent,1,row)
        while #recent>12 do table.remove(recent) end
        self.voiceRecentWhispers=recent;return
    end
    local address=whisperAddress(name)
    if not address then return end
    local recent=self.voiceRecentWhispers or {}
    for i=#recent,1,-1 do
        if recent[i].kind=='WHISPER' and whisperAddress(recent[i].name):lower()==address:lower() then previous=table.remove(recent,i) end
    end
    local row={name=name,kind='WHISPER'}
    rememberLine(self,row,previous,message)
    table.insert(recent,1,row)
    while #recent>12 do table.remove(recent) end
    self.voiceRecentWhispers=recent
end

function CK:SelectLastVoiceWhisper()
    if self.tvActionFailed or self:IsOpen() or GetCurrentKeyBoardFocus() or self.voiceCapture then return end
    local recent=self.voiceRecentWhispers and self.voiceRecentWhispers[1]
    if not recent then self:VoiceChannelNotice('No whisper received yet');return end
    if recent.kind~='BN_WHISPER' then return self:SelectVoiceReply(recent.name) end
    local cmd,label=self:BNetVoiceRoute(recent.id,recent.generation)
    if not cmd then self:VoiceChannelNotice(label);return end
    self:RememberVoiceChannel('REPLY',recent.id,'BN_WHISPER')
    self:VoiceChannelNotice(label)
end

function CK:SelectVoiceReply(name)
    if not whisperAddress(name) then self:VoiceChannelNotice('Choose a full in-game character name');return false end
    self:RememberIncomingVoiceWhisper(name)
    self:RememberVoiceChannel('REPLY',name,'WHISPER')
    self:VoiceChannelNotice('Voice chat: Reply to '..name..'\nUse your push-to-talk shortcut to speak')
    return true
end

function CK:VoiceChannelEntry(target)
    local wanted=tonumber(target)
    if not wanted or not GetChannelList then return end
    local channels={GetChannelList()}
    for i=1,#channels,3 do
        if tonumber(channels[i])==wanted and type(channels[i+1])=='string' then
            return {id=wanted,name=channels[i+1],disabled=channels[i+2]}
        end
    end
end

function CK:IsVoiceTradeChannel(name)
    -- The current English client reports Trade or Trade - City. Do not confuse
    -- Trade (Services) or custom channels beginning with Trade with this one.
    return type(name)=='string' and (name=='Trade' or name:match('^Trade%s*%-%s*City$')~=nil)
end

function CK:QuickGeneralChannel()
    local channels = {GetChannelList()}
    for i=1,#channels,3 do
        local id,name,disabled=channels[i],channels[i+1],channels[i+2]
        if not disabled and type(name)=='string' and (name=='General' or name:match('^General%s*%-')) then
            return id
        end
    end
end

function CK:QuickTradeChannel()
    if not GetChannelList then return end
    local channels={GetChannelList()}
    for i=1,#channels,3 do
        local id,name,disabled=channels[i],channels[i+1],channels[i+2]
        if not disabled and self:IsVoiceTradeChannel(name) then return id end
    end
end

function CK:VoiceChannelNotice(message,source)
    if not self.pttNotice then return end
    local height=90
    if source=='trade' then
        local _,lines=message:gsub('\n','')
        height=math.max(138,math.min(420,64+lines*28))
    end
    if self.noticeHeight~=height then self.pttNotice:SetHeight(height);self.noticeHeight=height end
    self.pttNotice.text:SetText(message)
    self.pttNotice:Show()
    self.pttNoticeToken=(self.pttNoticeToken or 0)+1
    local token=self.pttNoticeToken
    -- A trade can change every keystroke. Replace its single deadline
    -- instead of queuing delayed callbacks for obsolete coin amounts.
    self.tradeHintUntil=nil
    if source=='trade' then self.tradeHintUntil=GetTime()+8;return end
    C_Timer.After(3,function() if CK.pttNoticeToken==token then CK.pttNotice:Hide() end end)
end

function CK:CycleVoiceChannel(fromKeyboard)
    if self:TradeActive() or self.TransferVisible and self:TransferVisible() then return end
    if self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() or self.optionsFrame and self.optionsFrame:IsShown() then return end
    if self.searchField or self.tvActionFailed or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then return end
    if self.open and not fromKeyboard and self:GetText():match('%S') then
        self:VoiceChannelNotice('Draft kept. Use the keyboard channel control to change destination.')
        return
    end
    local current=self.voiceLastChannel or {chatType='SAY'}
    local general=self:QuickGeneralChannel()
    local choices={{chatType='SAY',label='Say'},{chatType='YELL',label='Yell'}}
    if general then choices[#choices+1]={chatType='CHANNEL',target=general,label='General (/'..general..')'} end
    local trade=self:QuickTradeChannel()
    if trade then choices[#choices+1]={chatType='CHANNEL',target=trade,label='Trade (/'..trade..')'} end
    if IsInGroup() then choices[#choices+1]={chatType='PARTY',label='Party'} end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        choices[#choices+1]={chatType='INSTANCE_CHAT',label='Instance group'}
    end
    if IsInRaid() then choices[#choices+1]={chatType='RAID',label='Raid'} end
    if IsInGuild() then choices[#choices+1]={chatType='GUILD',label='Guild'} end
    for _,reply in ipairs(self:VoiceReplyChoices()) do choices[#choices+1]=reply end
    local index=0
    for i,v in ipairs(choices) do
        local sameTarget=v.chatType~='CHANNEL' or tonumber(v.target)==tonumber(current.target)
        if v.chatType=='REPLY' then sameTarget=v.target==current.target and v.replyType==current.replyType end
        if v.chatType==current.chatType and sameTarget then index=i;break end
    end
    local nextChannel=choices[index%#choices+1]
    self:RememberVoiceChannel(nextChannel.chatType,nextChannel.target,nextChannel.replyType)
    local label=nextChannel.label
    if current.chatType=='YELL' and not general then label=label..' - General unavailable here' end
    local hint=self.db.bindings.separateChannel and 'Use your channel shortcut to cycle' or 'Tap your voice shortcut to cycle'
    self:VoiceChannelNotice('Chat: '..label..'\n'..hint)
end

function CK:VoiceDestination()
    local v = self.voiceLastChannel or {chatType='SAY'}
    local kind, target = v.chatType, v.target
    if kind=='BN_WHISPER' or kind=='REPLY' and v.replyType=='BN_WHISPER' then
        return self:BNetVoiceRoute(target,v.bnGeneration)
    end
    if kind=='REPLY' then
        if v.replyType~='WHISPER' then return nil,'Choose an in-game whisper recipient first' end
        local address=whisperAddress(target)
        if not address then return nil,'This whisper recipient cannot be addressed safely' end
        return '/w '..address,'Reply to '..target
    end
    if kind=='PARTY' and not IsInGroup() then return nil,'You are no longer in a party' end
    if (kind=='RAID' or kind=='RAID_WARNING') and not IsInRaid() then return nil,'You are no longer in a raid' end
    if (kind=='GUILD' or kind=='OFFICER') and not IsInGuild() then return nil,'No guild is available' end
    if kind=='INSTANCE_CHAT' and (not LE_PARTY_CATEGORY_INSTANCE or not IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) then return nil,'No instance group is available' end
    if kind=='WHISPER' then
        local address=whisperAddress(target)
        if not address then return nil,'Select a whisper recipient first' end
        return '/w '..address, 'Whisper '..target
    end
    if kind=='CHANNEL' then
        local id=tonumber(target)
        if not id or id<1 or id>99 or id~=math.floor(id) or (GetChannelName(id) or 0)==0 then
            return nil,'The previous chat channel is unavailable'
        end
        local entry=self:VoiceChannelEntry(id)
        if not entry or entry.disabled or entry.name=='' then
            return nil,v.trade and 'Trade is unavailable here; tap your voice shortcut to choose another channel' or 'The previous chat channel is unavailable'
        end
        if v.trade and (not entry or not self:IsVoiceTradeChannel(entry.name)) then
            return nil,'Trade is no longer available; tap your voice shortcut to choose another channel'
        end
        if v.channelName~=entry.name then
            return nil,'Channel changed. Select the destination again.'
        end
        local general=GetChannelList and self:QuickGeneralChannel()
        local trade=entry and self:IsVoiceTradeChannel(entry.name)
        return '/'..id, trade and 'Trade' or general==id and 'General' or 'Channel '..id
    end
    if not prefix[kind] then return nil,'This chat destination is not supported' end
    return prefix[kind],kind=='INSTANCE_CHAT' and 'Instance group' or kind
end

function CK:PTTReleaseFocus()
    self.voiceProbeToken=nil;self.voiceProbeDeadline=nil;self.voiceProbeMarker=nil
    if self.pttBox then self.pttBox:ClearFocus(); self.pttBox:Hide() end
end

function CK:ShouldLeaveVoiceUIFocus()
    if self:AuctionBindingBusy(true) then return false end
    local manager=GamepadMode and GamepadMode.FrameControlsManager
    if not manager or not manager.isUIFocused then return false end
    if manager.GetShownFrameCount and manager:GetShownFrameCount()>0 then return false end
    local popups=GamepadMode.PopupHandler
    if popups and popups.visiblePopups and #popups.visiblePopups>0 then return false end
    return true
end

function CK:ReturnPTTToGame()
    if self.searchField or self.tradeVoiceInterrupted or self:TradeActive() or self.StudioModal and self:StudioModal() then return end
    -- Read navigation state; the companion invokes the native TOGGLEUIFOCUS
    -- binding only when necessary. Never call protected navigation from Lua.
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if issecretvalue and issecretvalue(focus) or focus and focus.IsForbidden and focus:IsForbidden() then return end
    if self:NativeChatOwnsFocus(focus) then return end
    if focus and focus~=self.pttBox then
        local name=focus.GetName and focus:GetName()
        if not name or not name:match('^ChatFrame%d+EditBox$') or focus:GetText()~='' then return end
    end
    local active=self:ShouldLeaveVoiceUIFocus()
    self.pttBox:SetText('CKPTT_EXIT:'..tostring(GetTime())..'|'..(active and '1' or '0'))
    self.pttBox:Show();self.pttBox:SetFocus();self.pttBox:HighlightText()
end

function CK:ChannelIdentity(command)
    if command and command:match('^/%d+$') then
        return self.voiceLastChannel and self.voiceLastChannel.channelName
    end
end

-- The open keyboard is an editable field. Reuse the field protocol so the
-- companion never treats a spoken "invite ..." as an invitation here.
function CK:DraftVoiceReady()
    local d=self.voiceDraft
    if not d or d.cancelled or self.tool or not self.open or self.model.pos~=d.pos or self.model.anchor~=d.anchor or self.searchField or self.invitePicking
        or InCombatLockdown() or self.model~=d.model or self:GetText()~=d.before
        or d.before:match('^%s*/') or GetTime()>d.expires then return false end
    local cmd=self:VoiceDestination()
    return cmd and cmd==d.command and self:ChannelIdentity(cmd)==d.identity
end

function CK:VoiceTransportDestination()
    if self.tradeVoiceInterrupted or self:TradeActive() then
        return nil,'Trade interrupted dictation. Hold push-to-talk again after closing Trade.'
    end
    if self.voiceSettingsInterrupted then
        return nil,'Settings opened. Hold push-to-talk again.'
    end
    if self.auctionPaused and self:AuctionInputPaused() then
        return nil,'Auction editing paused. Close the Auction House before dictating.'
    end
    -- A late delivery shortcut after AH close must not negotiate /say
    -- (or a whisper). Only a fresh probe can authorize another route.
    if self.auctionVoiceID and (not self.searchField or self.searchField.voiceID~=self.auctionVoiceID) then
        return nil,'Auction field closed. Hold push-to-talk again.'
    end
    if self.voiceDraft then
        if self:DraftVoiceReady() then return '/search '..self.voiceDraft.id,'PadChat draft' end
        return nil,'Draft or destination changed. Check your keyboard.'
    end
    if self.voiceField then
        if self:VoiceFieldValid() then
            if self.voiceField.number then return '/search '..self.voiceField.id,self.voiceField.number.label end
            local kind=self.voiceField.whisperKind
            local label=kind=='BN_WHISPER' and 'Battle.net whisper' or kind=='WHISPER' and 'Character whisper' or 'Text field'
            return '/search '..self.voiceField.id,label
        end
        return nil,'The original text field changed'
    end
    local field=self.searchField
    if not field then
        -- Losing native focus must not redirect a delayed PTT to the last
        -- public channel. Only a new selection or actual send clears the flag.
        if self.pendingNativeWhisper then
            return nil,'Open PadChat and select the recipient or channel before dictating.'
        end
        -- Mouse and controller focus can vanish before a voice request arrives.
        -- An auction edit must never become an implicit send to the last channel.
        if self.auctionOpen then
            return nil,'Select an auction field in PadChat, or close the Auction House to chat.'
        end
        if self:AuctionReturning() or self.voiceChatVisit and self.voiceChatVisit~=(self.auctionVisit or 0) then
            return nil,'Auction window changed. Hold push-to-talk again.'
        end
        return self:VoiceDestination()
    end
    if self.tool or self.model.pos~=field.voicePos or self.model.anchor~=field.voiceAnchor or not field.voiceID or not self:SearchFieldReady() or self:GetText()~=field.voiceDraft then
        return nil,'Search changed. Hold push-to-talk again.'
    end
    return '/search '..field.voiceID,field.recipeEdit and 'Recipe filter' or (field.number or field.kind) and field.label or field.label..' search'
end

function CK:PreparePTT(invite)
    if self:TradeActive() or self.tradeVoiceInterrupted or self:AuctionReturning() or self.StudioModal and self:StudioModal() then
        -- Invalidate the previous READY marker without showing an EditBox
        -- or changing the native field's keyboard focus.
        if self.pttBox and not self.pttBox:IsShown() then self.pttBox:SetText('') end
        return
    end
    if invite then
        self:VoiceChannelNotice('Use Invite on the PadChat keyboard. Choose a player and confirm with Send.')
        return
    end
    if self.voiceDraft and invite then return end
    if self.voiceField then
        if invite or self.voiceField.phase~='recording' or not self:ParkVoiceField() then return end
        self.voiceField.phase='delivery'
    elseif self.searchField and (invite or not self.searchField.voiceID) then return
    elseif self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() or self.optionsFrame and self.optionsFrame:IsShown() then return end
    -- Never overwrite an existing input field/draft or reopen the full keyboard.
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus~=self.pttBox then return end
    if self.tvActionFailed then return end
    local cmd,label
    cmd,label=self:VoiceTransportDestination()
    if self.probeChannelName and self:ChannelIdentity(cmd)~=self.probeChannelName and not invite then
        cmd=nil;label='Channel changed during dictation. Select it again.'
    end
    self.probeChannelName=nil
    if not self.searchField and not self.voiceDraft and self:IsOpen() then
        cmd=nil;label='Hold push-to-talk again to start a keyboard draft.'
    end
    local marker
    -- Pipes start WoW formatting escapes: "|Reply" loses its separator as |R.
    -- Version 2 uses semicolons, which are forbidden in whisper addresses.
    if cmd then
        if not cmd:match('^/search ') then self.voiceChatVisit=self.auctionVisit or 0 end
        marker='CKPTT_READY2:'..tostring(GetTime())..';'..cmd..';'..label
    else self.deliveryStatus=label;marker='CKPTT_DENIED:'..tostring(GetTime())..'|'..label end
    self.pttBox:Show()
    self.pttBox:SetText(marker)
    self.pttBox:SetFocus()
    self.pttBox:HighlightText()
end

-- Protect the saved native action and any other addon's active override.
-- Never persist arbitrary action names. The helper only reads numeric slots.
-- Trade events and frame visibility can change on different frames.
-- Keep automatic refreshes out of both sides of that transition.
function CK:TradeActive()
 local frame=TradeFrame
 return self.tradeOpen or frame and (frame.IsForbidden and frame:IsForbidden()
  or frame.IsVisible and frame:IsVisible() or not frame.IsVisible and frame.IsShown and frame:IsShown())
end
-- The frame can disappear before Forever finishes removing the navigation
-- group. Check both snapshots without invoking the native controller manager.
local function gameplayPending()
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 if not m then return false end
 local core,stack=m.currentCoreBindingActive,m.bindingSetStack
 if issecretvalue and (issecretvalue(core) or issecretvalue(stack)) then return true end
 if core==false then return true end
 if type(stack)~='table' then return false end
 if core==nil and next(stack)==nil then return false end
 if not core then return true end
 for i=1,32 do
  local entry=stack[i]
  if issecretvalue and issecretvalue(entry) then return true end
  if not entry then return false end
  if type(entry)~='table' then return true end
  local treated=entry.treatBindsAsCore
  if issecretvalue and issecretvalue(treated) or not treated then return true end
 end
 return true
end
function CK:GameplayBindingsPending()
 local ok,busy=pcall(gameplayPending)
 return not ok or busy
end
local function auctionVisible()
 local frame=AuctionHouseFrame
 if issecretvalue and issecretvalue(frame) then return true end
 if not frame then return false end
 if frame.IsForbidden and frame:IsForbidden() then return true end
 if frame.IsVisible then return frame:IsVisible() end
 return frame.IsShown and frame:IsShown()
end
-- Background binding maintenance must also wait when WoW changes panels
-- without a fresh auction or trade event (Inspect, quests, popups, etc.).
-- A deliberate shortcut remains available. Never call a native focus setter.
local function panelOwnsInput(p)
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 return p.addonNav or mgr and mgr.isUIFocused or SmartNavigation and SmartNavigation.bindingActive
  or p:GameplayBindingsPending()
end
function CK:AuctionBindingBusy(physicalPress)
 if not physicalPress and self.bindingStartupComplete then
  local ok,busy=pcall(panelOwnsInput,self)
  if not ok or issecretvalue and issecretvalue(busy) or busy then return true end
 end
 if self.auctionOpen or auctionVisible() then return true end
 -- After CLOSED the trade or its confirmation can still own navigation.
 -- Do not refresh overrides on an early core flag or an early empty stack.
 if self.tradeReturning then
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  if self:TradeActive() or mgr and mgr.isUIFocused or SmartNavigation and SmartNavigation.bindingActive
   or self:GameplayBindingsPending() or self.TransferVisible and self:TransferVisible() then return true end
  if not physicalPress then self.tradeReturning=nil end
 end
 -- A modal may still own input after the manager has reported core.
 if self.StudioModal and self:StudioModal() then return true end
 -- Keep the existing physical chord responsive as soon as the native
 -- gameplay binding group is active. The delay is for background writes.
 if self.auctionSettleUntil then
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  if (not physicalPress and GetTime()<self.auctionSettleUntil) or mgr and mgr.isUIFocused then return true end
  -- OnHide clears the selected panel before DeactivateBinding releases
  -- navigation. Neither an empty panel nor an empty stack is enough.
  local nav=SmartNavigation
  if nav and nav.bindingActive then
   local info=nav.activeInfo
   if not info or not info.frame or info.frame==AuctionHouseFrame then return true end
  end
  if self:GameplayBindingsPending() then return true end
  if not physicalPress then self.auctionSettleUntil=nil end
 end
 return false
end
-- A shortcut can outrun the background refresh. If the auction frame is
-- already gone but the native binding group is still releasing, wait.
-- Another visible panel can legitimately keep UI focus after auction close.
local function differentPanel()
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 local f=mgr and mgr.isUIFocused and mgr.focusedFrame
 if issecretvalue and issecretvalue(f) or not f or f==AuctionHouseFrame then return false end
 local info=SmartNavigation and SmartNavigation.bindingActive~=false and SmartNavigation.activeInfo
 if info and info.frame and info.frame~=f then return false end
 return f.IsVisible and not (f.IsForbidden and f:IsForbidden()) and f:IsVisible()
end
function CK:AuctionReturning()
 if self.auctionOpen then
  -- HIDE and CLOSED are distinct. A hidden visit owns no new editor.
  local a=AuctionHouseFrame
  if issecretvalue and issecretvalue(a) or not a or a.IsForbidden and a:IsForbidden() then return true end
  return (a.IsVisible or a.IsShown) and not auctionVisible() or false
 end
 if auctionVisible() then return true end
 if not self.auctionSettleUntil or not self:AuctionBindingBusy(true) then return false end
 local ok,other=pcall(differentPanel)
 return not ok or not other
end
function CK:DeferTradeBindings()
 if self:TradeActive() or self:AuctionBindingBusy() then self.tradeBindingPending=true;return true end
end
function CK:BridgeSlot(owner,index,button,action)
 local key='CTRL-SHIFT-F'..index
 self.bridgeConflicts=self.bridgeConflicts or {}
 local conflict,installed
 if GetBindingAction then
  for _,withOverrides in ipairs({false,true}) do
   local ok,v=pcall(GetBindingAction,key,withOverrides)
   if not ok or type(v)~='string' then conflict='unavailable';break end
   local ours=withOverrides and (button and (v=='CLICK '..button..':LeftButton' or v=='CLICK '..button) or action and v==action and self.bridgeOwned and self.bridgeOwned[index])
   if ours then installed=true end
   if v~='' and not ours then conflict='in use';break end
  end
 end
 self.bridgeConflicts[index]=conflict
 self.bridgeOwned=self.bridgeOwned or {}
 if self.db then
  local keys={}
  for i=1,12 do if self.bridgeConflicts[i] then keys[#keys+1]=i end end
  self.db.voiceBlockedKeys=table.concat(keys,',')
 end
 if conflict then self.bridgeOwned[index]=nil;return end
 if installed and self.bridgeOwned[index] then return end
 if button then SetOverrideBindingClick(owner,true,key,button,'LeftButton')
 else SetOverrideBinding(owner,true,key,action) end
 self.bridgeOwned[index]=true
end
function CK:BridgeBlocked()
 local c=self.bridgeConflicts or {}
 for _,i in ipairs({1,2,5,10,11}) do if c[i] then return 'Ctrl+Shift+F'..i end end
end
function CK:InitPTT()
    if self.pttOwner or InCombatLockdown() then return end
    local owner=CK.NewFrame('Frame')
    self.pttOwner=owner
    local notice=CK.NewFrame('Frame',nil,UIParent)
    notice:SetSize(750,90);notice:SetPoint('TOP',UIParent,'TOP',0,-125)
    notice:SetFrameStrata('TOOLTIP')
    notice.text=notice:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
    notice.text:SetAllPoints();notice:Hide();self.pttNotice=notice
    local box=CK.NewFrame('EditBox',nil,UIParent)
    box:SetSize(1,1);box:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',0,0)
    box:SetFontObject(GameFontNormal);box:SetAutoFocus(false);box:SetMaxLetters(2400);box:SetAlpha(0)
    box:SetScript('OnKeyDown',function(_,key)
        if key=='F10' then CK:PreparePTT() elseif key=='F11' then CK:PTTReleaseFocus() end
    end)
    box:SetScript('OnEscapePressed',function() CK:PTTReleaseFocus() end)
    box:SetScript('OnTextChanged',function()
        if CK.voiceProbeWriting then return end
        CK:ReadVoiceStatus(box:GetText())
        CK:RestoreVoiceProbeMarker()
    end)
    box:Hide();self.pttBox=box
    local prepare=CK.NewFrame('Button','PadChatPTTPrepare')
    prepare:RegisterForClicks('AnyUp');prepare:SetScript('OnClick',function() CK:PreparePTT() end)
    local finish=CK.NewFrame('Button','PadChatPTTFinish')
    finish:RegisterForClicks('AnyUp');finish:SetScript('OnClick',function() CK:PTTReleaseFocus() end)
    local noop=CK.NewFrame('Button','PadChatPTTNoop')
    noop:RegisterForClicks('AnyDown','AnyUp')
    local cycle=CK.NewFrame('Button','PadChatPTTCycle')
    -- Reuse the helper's short tap. Do not claim a native controller binding.
    cycle:RegisterForClicks('AnyUp');cycle:SetScript('OnClick',function()
        if CK.db and CK.db.bindings.separateChannel then return end
        if not CK.open then CK:CycleVoiceChannel();return end
        if InCombatLockdown() or CK.tvActionFailed or CK.tool or CK.topKey or CK.order
            or CK.voiceCapture or CK.voiceDraft or CK.voiceField or CK.directVoiceToken or CK.voiceProbeToken
            or CK.invitePicking or CK.inviteReady or CK:TradeActive() or CK:StudioModal()
            or GetCurrentKeyBoardFocus() then return end
        if CK.searchField then
            if CK.searchField.market and CK.browseKeys then CK:AuctionWheel() end
        elseif CK:StudioReady() then CK:Wheel() end
    end)
    local exit=CK.NewFrame('Button','PadChatPTTExit')
    exit:RegisterForClicks('AnyUp');exit:SetScript('OnClick',function() CK:ReturnPTTToGame() end)
    local invite=CK.NewFrame('Button','PadChatPTTInvite')
    invite:RegisterForClicks('AnyUp');invite:SetScript('OnClick',function() CK:PreparePTT(true) end)
    local characterInvite=CK.NewFrame('Button','PadChatPTTCharacterInvite')
    characterInvite:RegisterForClicks('AnyUp');characterInvite:SetScript('OnClick',function() CK:PreparePTT('character') end)
    local probe=CK.NewFrame('Button','PadChatVoiceProbe');probe:RegisterForClicks('AnyUp');probe:SetScript('OnClick',function() CK:PrepareVoiceProbe() end)
    local function bind()
        if InCombatLockdown() or CK.tvActionFailed or CK:DeferTradeBindings() then return end
        CK:BridgeSlot(owner,2,probe:GetName())
        CK:BridgeSlot(owner,10,prepare:GetName())
        CK:BridgeSlot(owner,11,finish:GetName())
        -- No native OPENCHAT or legacy Enter handoff.
        CK:BridgeSlot(owner,8,cycle:GetName())
        -- Legacy exit was used only by native chat paste.
        CK:BridgeSlot(owner,6,nil,'TOGGLEUIFOCUS')
        -- Create is reserved for voice. Touchpad click remains PADBACK.
        -- Device-aware voice reservations are owned by Events/VoiceOptions.
    end
    self.refreshVoiceSlots=bind
    owner:RegisterEvent('PLAYER_ENTERING_WORLD');owner:RegisterEvent('PLAYER_REGEN_ENABLED')
    owner:RegisterEvent('CHAT_MSG_WHISPER');owner:RegisterEvent('CHAT_MSG_BN_WHISPER');owner:RegisterEvent('CHAT_MSG_BN_WHISPER_INFORM')
    owner:SetScript('OnEvent',function(_,event,message,sender,...)
        if event=='CHAT_MSG_WHISPER' then CK:RememberIncomingVoiceWhisper(sender,nil,nil,message)
        elseif event=='CHAT_MSG_BN_WHISPER' or event=='CHAT_MSG_BN_WHISPER_INFORM' then
            local id=select(11,...)
            if event=='CHAT_MSG_BN_WHISPER' then CK:RememberIncomingVoiceWhisper(sender,'BN_WHISPER',id,message)
            else CK:RememberVoiceChannel('BN_WHISPER',id) end
        else C_Timer.After(.1,bind) end
    end)
    if ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.SendTell and hooksecurefunc then
        hooksecurefunc(ChatFrameUtil,'SendTell',function(name) CK:SelectNativeVoiceWhisper(name) end)
    end
    bind()
end

function CK:RestoreVoiceProbeMarker()
 -- A held movement key can replace the selected query before Ctrl+C reads it.
 -- Protect only our active transport; valid companion replies clear the token
 -- in ReadVoiceStatus first. Ordinary chat/search fields remain untouched.
 local marker=self.voiceProbeMarker
 if not marker or not self.voiceProbeToken or not self.voiceProbeDeadline or GetTime()>self.voiceProbeDeadline then return end
 if self.pttBox:GetText()~=marker then
  self.voiceProbeWriting=true;self.pttBox:SetText(marker);self.voiceProbeWriting=nil
  self.pttBox:HighlightText()
 end
end

-- A focused Blizzard EditBox may handle function keys before override bindings.
-- Listen only on already recognised fields and keep their native scripts intact.
local voiceSearchBoxes=setmetatable({},{__mode='k'})
function CK:WatchVoiceSearchBox(box)
 if self:NativeChatOwnsFocus(box) then return end
 -- Never attach listeners to a modal confirmation's text field.
 if self.StudioModal and self:StudioModal() then return end
 if voiceSearchBoxes[box] or InCombatLockdown() or not box.HookScript then return end
 box:HookScript('OnKeyDown',function(field,key)
  -- Native chat can consume the configured function key. Only a live
  -- whisper may use this fallback. Ordinary typing must stay in WoW.
  if type(key)=='string' and key:match('^F%d+$') and CK.db and CK.db.bindings
   and not CK.open and not CK.voiceCapture and not CK.conflictingAddon and not CK.tvActionFailed
   and not InCombatLockdown() and GetCurrentKeyBoardFocus()==field and CK:IsWhisperEditor(field) then
   local binding=(IsControlKeyDown() and 'CTRL-' or '')..(IsShiftKeyDown() and 'SHIFT-' or '')..(IsAltKeyDown() and 'ALT-' or '')..key
   if binding==CK.db.bindings.keyboard and CK:ValidActionKey(binding) and CK:CanDictateToField(field) then
    PadChat_Toggle()
    return
   end
  end
  if (key=='F2' or key=='F10') and IsControlKeyDown() and IsShiftKeyDown() and not IsAltKeyDown()
   and GetCurrentKeyBoardFocus()==field and not InCombatLockdown()
   and not CK.conflictingAddon and not CK.voiceCapture then
   if key=='F2' and (CK:FindSearchField(field)==field or CK.CanDictateToField and CK:CanDictateToField(field)) then CK:PrepareVoiceProbe()
   elseif key=='F10' and CK.voiceField and CK.voiceField.box==field then CK:PreparePTT() end
  end
 end)
 if self.CanDictateToField and self:CanDictateToField(box) then
  box:HookScript('OnEditFocusLost',function(field)
   local f=CK.voiceField
   if f and f.box==field and not f.switching then
    f.cancelled=true;f.original=nil;f.parked=nil
   end
  end)
 end
 voiceSearchBoxes[box]=true
end

-- Describe the visible activity only. The delivery command, recipient and
-- ACK never use this label, and the previous companion can still display it.
local function visiblePanel(panel)
 if not panel or not panel.IsVisible or (panel.IsForbidden and panel:IsForbidden()) then return false end
 return panel:IsVisible()
end
function CK:SpeechHintProfile(label)
 if self.db and self.db.voiceOptions and self.db.voiceOptions.autoHints==false then return 'Manual' end
 local field=self.searchField or self.voiceField
 if field and field.number then return 'Number' end
 if self.searchField then
  local name=self.searchField.label
  if self.searchField.kind=='auctionFilter' or name=='Auction House' or name=='Professions' or name=='Bags' or name=='Recipe search' or name=='Bank search' then return 'Trade' end
  return 'Manual'
 end
 if self.voiceField and not self.voiceField.whisperKind then
  local box=self.voiceField.box
  local shopping=AuctionatorShoppingFrame and AuctionatorShoppingFrame.SearchOptions
  if box and (box==BrowseName or shopping and box==shopping.SearchString or
   AuctionatorCancellingFrame and box==AuctionatorCancellingFrame.SearchFilter) then return 'Trade' end
 end
 if label=='Trade' or visiblePanel(AuctionHouseFrame) or visiblePanel(AuctionFrame)
  or visiblePanel(TradeFrame) or visiblePanel(ProfessionsFrame) or visiblePanel(TradeSkillFrame) then return 'Trade' end
 if visiblePanel(QuestFrame) or visiblePanel(QuestLogFrame) then return 'Quest' end
 if IsInInstance then
  local active,kind=IsInInstance()
  if active and (kind=='party' or kind=='raid') then return 'Dungeon' end
 end
 return 'General'
end
function CK:PrepareVoiceProbe()
 if self.physicalTyping then return end
 local chat=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 if self:NativeChatOwnsFocus(chat) then self:ExplainNativeChat(chat);return end
 local trade=self.tradeGeneration
 if self:TradeActive() then
  self.tradeVoiceInterrupted=true
  self:VoiceChannelNotice('Enter gold in WoW. Dictation resumes after you close Trade.')
  return
 end
 if self:AuctionReturning() then
  self.auctionVoiceID='returning'
  self:VoiceChannelNotice('Wait for the Auction House to close, then hold push-to-talk again.')
  return
 end
 if self.auctionPaused and self:AuctionInputPaused() then
  -- Fence delayed release after closing the house until the next fresh probe.
  self.auctionVoiceID='paused'
  self:VoiceChannelNotice('Auction editing paused. Close the Auction House before dictating.')
  return
 end
 local blocked=self:BridgeBlocked()
 if blocked then self:VoiceChannelNotice(blocked..' is in use. Check Help > Voice diagnostics.');return end
 local square=self.RecipeSquareHeld and self:RecipeSquareHeld()
 -- A fresh helper probe in Recipes targets the local filter, even with
 -- controller focus on a recipe. Never fall through to chat on a failed handoff.
 if self.recipePanel and self:RecipeInputActive() then
  if self.voiceRecoveryRequested or self.testingButtons or self.voiceField or self.voiceDraft then return end
  local t,field=self.tool,self.searchField
  if self.recipeCue then self.recipeCue:Hide() end
  self:EditRecipeFilter(t)
  if not self.open or self.searchField~=field or not field.recipeEdit or field.recipeEdit.tool~=t
   or self.tool or not self:SearchFieldReady() then return end
 end
 if self.tool or self.StudioModal and self:StudioModal() then return end
 local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 if self.AdjustingNumber then
  local box,stale=self:AdjustingNumber()
  if stale then return end
  if box and not focus then
   self:Open(box)
   if not self.searchField or self.searchField.box~=box then return end
  elseif box then self:EndNumberAdjust() end
 end
 -- Key-down on the field and key-up on the override can be the same request.
 if focus==self.pttBox and (self.searchField or self.voiceField or self.voiceDraft) and self.voiceProbeToken
  and self.voiceProbeDeadline and GetTime()<=self.voiceProbeDeadline then return end
 local fieldStarted=false
 local mail=not self.open and not self.voiceCapture and not (self.optionsFrame and self.optionsFrame:IsShown())
  and not self.auctionOpen and self.HighlightedField and self:MailBox() and (focus and focus==self:MailBox() and focus or not focus and self:HighlightedField())
 if mail and mail~=SendMailSubjectEditBox and mail~=SendMailBodyEditBox and mail~=self:MailBox() then mail=nil end
 if mail then
  self:Open(mail)
  if not self.searchField or self.searchField.box~=mail then return end
  self.searchField.directRecipient=self.searchField.kind=='recipient' and self.searchField.original==''
  focus=GetCurrentKeyBoardFocus()
 end
 local number=focus and self.NumberField and self:NumberField(focus)
 -- Keep the original caret-preserving direct voice path on Auctionator.
 local direct=self.CanDictateToField and self:CanDictateToField(focus)
 if direct and self.FindSearchField then
  local known,_,_,fieldKind=self:FindSearchField(focus)
  direct=not known or fieldKind=='auctionFilter'
 end
 if direct and not (number and number.money)
  and not self.voiceCapture and not self.tvActionFailed and not self:IsOpen() then
  self:AbortDirectVoice()
  self:WatchVoiceSearchBox(focus)
  if not self:BeginVoiceField(focus) then self:AbortDirectVoice();return end
  fieldStarted=true;focus=GetCurrentKeyBoardFocus()
 end
 if focus and not self.voiceCapture and not self.tvActionFailed and not self:IsOpen()
    and not (self.optionsFrame and self.optionsFrame:IsShown())
    and not InCombatLockdown() and self.FindSearchField and (self:FindSearchField(focus)==focus or number and number.money) then
  local requestedField=focus
  self:Open(requestedField)
  if not self.searchField or self.searchField.box~=requestedField then return end
  focus=GetCurrentKeyBoardFocus()
 end
 local field=self.open and self.searchField
 local editingAuction=field and field.focusedAuction and focus==field.box
  and not self.tool and not self.tvActionFailed and self:SearchFieldReady()
 if (focus and focus~=self.pttBox and not editingAuction) or self.voiceCapture then
  self.voiceCheckDeadline=nil
  if self.voiceInfo then self.voiceInfo:SetText(self.voiceCapture and 'Finish or cancel binding capture before testing voice. No microphone test started.' or 'A text box has focus. Close chat/search or finish editing WoW words, then test again. Your text was left untouched; no microphone test started.') end
  return
 end
 -- Snapshot the visible insertion point before recording a draft. Never
 -- continue into a different field or chat if the editor changed.
 if self.topKey=='cursor' then
  if self.voiceRecoveryRequested or self.testingButtons or self.tvActionFailed or self.voiceField
   or self.tool or not self:PlaceCaret() then return end
  self:Refresh()
  if not self.open or self.searchField~=field then return end
 end
 -- A fresh probe supersedes an abandoned handoff, never an ordinary draft.
 if not fieldStarted and self.AbortDirectVoice then self:AbortDirectVoice() end
 self.voiceProbeToken=tostring(GetTime());self.voiceProbeDeadline=GetTime()+3
 local mode=not self.voiceField and self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() and 'TEST' or 'NORMAL'
 if mode=='NORMAL' and not self.voiceRecoveryRequested and not self.voiceField and not self.open
  and not self.testingButtons and not self.tvActionFailed and self.db and self.db.voiceOptions and self.db.voiceOptions.draftFirst then
  -- Never fall through to automatic delivery when the draft UI is unavailable.
  if not InCombatLockdown() and not focus then self:Open() end
  if not self.open or self.searchField then mode='NORMAL';self.voiceProbeDenied=true end
 end
 -- Opening an editor or releasing old focus can synchronously run a
 -- complete trade. Do not clear the interruption from that older probe.
 if trade~=self.tradeGeneration or self:TradeActive() or self.TransferVisible and self:TransferVisible() then
  if self.voiceField then self.voiceField.cancelled=true end
  self:AbortDirectVoice()
  return
 end
 self.auctionVoiceID=nil
 self.tradeVoiceInterrupted=nil
 self.voiceSettingsInterrupted=nil
 -- A new probe is the only point where a different visit may authorize chat.
 self.voiceChatVisit=self.auctionVisit or 0
 if self.searchField and self:SearchFieldReady() then
  self.searchSequence=(self.searchSequence or 0)+1
  self.searchField.directID=self.searchField.directRecipient and self.searchSequence or nil
  self.searchField.directRecipient=nil
  if self.searchField.auction and self.TraceAuctionField then self:TraceAuctionField('voice-probe') end
  self.searchField.voiceID=self.searchSequence
  if self.searchField.auctionVisit then self.auctionVoiceID=self.searchSequence end
  self.searchField.voiceDraft=self:GetText()
  self.searchField.voicePos=self.model.pos;self.searchField.voiceAnchor=self.model.anchor
 elseif mode=='NORMAL' and self.open and not self.searchField and not self.voiceField and not self.voiceRecoveryRequested then
  self.searchSequence=(self.searchSequence or 0)+1
  local command=self:VoiceDestination()
  self.voiceDraft={id=self.searchSequence,model=self.model,fix=self.model.fix~=nil,before=self:GetText(),pos=self.model.pos,anchor=self.model.anchor,
   command=command,identity=self:ChannelIdentity(command),expires=GetTime()+120}
 end
 local cmd,label=self:VoiceTransportDestination()
 if not cmd and self.auctionOpen and not field and not self.voiceField and not self.voiceDraft
  and mode=='NORMAL' and not self.voiceRecoveryRequested and not self.testingButtons and not self.tvActionFailed then
  self.voiceProbeDenied=nil;self.voiceProbeToken=nil;self.voiceProbeDeadline=nil
  self.auctionVoiceID='no-field'
  self.deliveryStatus=label;self:VoiceChannelNotice(label)
  return
 end
 if self.voiceProbeDenied then cmd=nil;label='Draft unavailable. Open PadChat outside combat.';self.voiceProbeDenied=nil end
 if self.voiceRecoveryRequested then mode='RECOVER' end
 if self.testingButtons then
  mode='NORMAL';cmd=nil;label='Controller test active. Close the test to dictate.'
 elseif self.tvActionFailed and mode~='RECOVER' then
  mode='NORMAL';cmd=nil;label='PadChat paused by WoW. Reload the interface when safe.'
 end
 if not cmd and mode=='NORMAL' and not self.testingButtons then self.deliveryStatus=label end
 self.probeChannelName=mode=='NORMAL' and self:ChannelIdentity(cmd) or nil
 if mode~='RECOVER' and (cmd or mode=='TEST') and label then
  local ok,profile=pcall(self.SpeechHintProfile,self,label)
  if not ok then profile='General' end
  self.lastSpeechHints=profile
  if profile~='General' and not (profile=='Trade' and label=='Trade') then
   label=label..' ['..profile..']'
  end
 end
 local function wire(value) return ((value or ''):gsub('[^A-Za-z0-9 ._%-]',function(c) return string.format('%%%02X',c:byte()) end)) end
 if square and mode=='NORMAL' and self.searchField and self.searchField.recipeEdit and cmd and cmd:match('^/search %d+$') then
  label='Recipe filter (Square)'
 end
 self.voiceProbeMarker='PCVQ2;'..self.voiceProbeToken..';'..mode..';'..wire(cmd)..';'..wire(label)
 self.pttBox:SetText(self.voiceProbeMarker)
 self.pttBox:Show();self.pttBox:SetFocus();self.pttBox:HighlightText()
end
function CK:ReadVoiceStatus(value)
 if type(value)~='string' or #value>2200 then return end
 local recoveryToken,uncertain,encoded=value:match('^PCVRD1;([0-9.]+);([01]);([A-Za-z0-9%% ._-]*)$')
 if recoveryToken then
  if recoveryToken~=self.voiceProbeToken or not self.voiceProbeDeadline or GetTime()>self.voiceProbeDeadline or not self.voiceRecoveryRequested then return end
  local words=encoded:gsub('%%(%x%x)',function(hex) return string.char(tonumber(hex,16)) end)
  if #words>600 or words:find('[%c|]') then return end
  self.helperContact=GetTime()
  self.voiceProbeToken=nil;self.voiceProbeDeadline=nil;self.voiceRecoveryRequested=nil;self:PTTReleaseFocus()
  if self.VoiceRecoveryRetrieved then self:VoiceRecoveryRetrieved(words,uncertain=='1') end
  return
 end
 local token,state,level,words=value:match('^PCVS1;([0-9.]+);([a-z]+);(%d+);([A-Za-z0-9%% ._-]*)$')
 if not token or token~=self.voiceProbeToken or not self.voiceProbeDeadline or GetTime()>self.voiceProbeDeadline or not ({ready=true,loading=true,disabled=true,error=true,test=true})[state] then return end
 words=words:gsub('%%(%x%x)',function(hex) return string.char(tonumber(hex,16)) end)
 if words:find('[%c|]') then return end
 self.voiceProbeDeadline=nil;self.voiceProbeToken=nil;self.voiceCheckDeadline=nil
 if state~='test' then
  self.helperBuild=words:match('^helper%-(%d+%.%d+%.%d+%-beta%.%d+)$') or 'legacy / unknown'
  if words:match('^helper%-') then words='' end
 end
 self.helperContact=GetTime();self.helperState=state
 if state=='test' then self.lastTestAt=GetTime() end
 self.voiceCompanionStatus='Last check: companion '..state..' | Last reported mic level: '..math.min(100,tonumber(level))..'%'
 if words~='' then self.voiceCompanionStatus=self.voiceCompanionStatus..'\nTest recognised: '..words..' (nothing sent)' end
 if self.voiceInfo then self.voiceInfo:SetText(self.voiceCompanionStatus) end
 if self.VoiceGuideChecked then self:VoiceGuideChecked(state,words) end
 self:PTTReleaseFocus()
end
