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

function CK:RememberVoiceChannel(kind, target, replyType, generation)
    if not kind then return end
    local bn
    if kind=='BN_WHISPER' or kind=='REPLY' and replyType=='BN_WHISPER' then
        bn=self:FindBNetRecipient(target)
        if not bn or generation and generation~=bn.generation then return false end
        target=bn.id
    end
    local previous=self.voiceLastChannel
    self.pendingNativeWhisper=nil;self.tellHandoff=nil;self.menuTell=nil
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
    if not CK.PlayerText(name,100) or name:find('[/|;]') then return end
    if kind~='WHISPER' and kind~='BN_WHISPER' then return end
    return name,kind
end

local function whisperAddress(name)
    -- Forever accepts First-Last as the unambiguous full character name.
    -- Use an explicit recipient, never /r, which could switch recipients if
    -- another whisper arrives between the handshake and native text entry.
    if not CK.PlayerText(name,100) or name:find('[/|;]') then return end
    if name:find(' ',1,true) then
        if not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) or not name:match('^[^ ]+ [^ ]+$') then return end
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
    return route and CK.Normalize(route)==CK.Normalize(p.route) and
      (text==p.body or text:match('^ *(.-) *$')==p.body:match('^ *(.-) *$'))
end

-- Keep native chat out of the generic search editor. A controller shortcut
-- must bind the displayed recipient before WoW resets the edit box on blur.
-- On Forever, chat focus loss calls ClearGamepadFocus. Changing focus from
-- addon Lua can move the native binding stack into an insecure context.
-- Keep the edit box under WoW's control even during a controller mode change.
function CK:NativeChatOwnsFocus(box)
 if not box or issecretvalue and issecretvalue(box) or box.IsForbidden and box:IsForbidden() then return false end
 local frame=box.chatFrame
 if not frame or frame.editBox~=box then return false end
 if frame.ClearGamepadFocus or GamepadMode and GamepadMode.FrameControlsManager then return true end
 local enabled=InputUtil and InputUtil.IsGamepadUIEnabled
 if not enabled then return false end
 local ok,value=pcall(enabled)
 return not ok or issecretvalue and issecretvalue(value) or value==true
end
-- Forever's combined bags change the controller binding stack on both
-- focus edges. Check the UI style, not the last device that moved.
-- SetupGamepad installs both HookScript callbacks just once. Uninitializing
-- the controller interface leaves those callbacks on the same search box.
-- Remember a real UI transition until reload, never a connected device alone.
function CK:ObserveControllerStyle(current,previous)
 local pad=Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
 local seen=pad~=nil and not (issecretvalue and (issecretvalue(current) or issecretvalue(previous)))
  and (current==pad or previous==pad)
 local enabled=InputUtil and InputUtil.IsGamepadUIEnabled
 if not seen and enabled then
  local ok,value=pcall(enabled)
  seen=ok and not (issecretvalue and issecretvalue(value)) and value==true
 end
 if seen then
  self.bagControllerSetup=true
  -- Auction mode uses a separate, visit-scoped flag. It can change without
  -- a GAME_PAD_ACTIVE_CHANGED event if the current device stays the same.
  if self.auctionOpen then self.auctionControllerVisit=true end
 end
end
-- Test the destination too: a parked voice field can outlive a style change.
function CK:NativeBagSearch(box)
 if issecretvalue and (issecretvalue(box) or issecretvalue(BagItemSearchBox)) then return false end
 if not box or box~=BagItemSearchBox then return false end
 if self.bagControllerSetup then return true end
 local enabled=InputUtil and InputUtil.IsGamepadUIEnabled
 if enabled then
  local ok,value=pcall(enabled)
  if not ok or issecretvalue and issecretvalue(value) then return true end
  if value==true then self.bagControllerSetup=true end
  return value~=false
 end
 return GamepadMode and GamepadMode.FrameControlsManager and true or false
end
function CK:LeaveBagSearchAlone(focus)
 if not self:NativeBagSearch(focus) then return false end
 if self.db and not self.db.detailDisabled then
  self.bagFocusAt=GetTime();self.bagGuardAt=self.bagFocusAt
 end
 self:VoiceChannelNotice('Press Circle / B or Esc to leave Bag Search.\nThen highlight Search and open PadChat.')
 return true
end
function CK:ExplainNativeChat(box,requested)
 self:ObserveTell(box)
 local name=self:RecentTell(6)
 if name and requested and self.pendingNativeWhisper and GetCurrentKeyBoardFocus()==box then
  self.tellHandoff={record=self.recentTell,box=box,name=name,deadline=GetTime()+12}
  self:VoiceChannelNotice('Reply to '..name..'\nCircle / B or Esc, then dictate on Confirm whisper.','whisper')
 elseif name then
  self:VoiceChannelNotice('Close WoW chat with Circle / B or Esc.\nOpen PadChat and check the recipient.')
 elseif self:IsWhisperEditor(box) then
  self:VoiceChannelNotice('Finish or close the WoW whisper first.\nUse [Reply] in chat or choose the player in Inbox.','whisper')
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
  if entry then return {kind=kind,target=entry.id,generation=entry.generation,nativeName=name,
   command=self:BNetVoiceRoute(entry.id,entry.generation),text=text} end
 elseif kind=='WHISPER' then
  local address=whisperAddress(name)
  if address and address:find('%S') then return {kind=kind,target=name,command='/w '..address,text=text} end
 end
end
-- Blizzard can clear the text and restore sticky chat on deactivation.
-- Preserve the captured draft only for the same confirmed account.
function CK:SameBNetEditor(box,tell)
 if box.IsForbidden and box:IsForbidden() then return false end
 local kind,name,text=box:GetChatType(),box:GetTellTarget(),box:GetText()
 if issecretvalue and (issecretvalue(kind) or issecretvalue(name) or issecretvalue(text)) then return false end
 if name~=tell.nativeName or text~='' and text~=tell.text then return false end
 if kind~='BN_WHISPER' then
  local sticky=box.GetStickyType and box:GetStickyType()
  if text~='' or issecretvalue and issecretvalue(sticky) or kind~='SAY' and (not sticky or kind~=sticky) then return false end
 end
 local who=self:FindBNetRecipient(name)
 return who and who.id==tell.target and who.generation==tell.generation
end
-- A controller focus change can dismiss Tell before the opening button
-- reaches us. Keep only a short-lived name, never draft text or a send route.
local function emptyCharacterTell(p,box)
 if not box or not p:IsWhisperEditor(box) or not p:CanDictateToField(box) then return end
 local kind,name,text=box:GetChatType(),box:GetTellTarget(),box:GetText()
 if issecretvalue and (issecretvalue(kind) or issecretvalue(name) or issecretvalue(text)) then return end
 local prefix=p.nativeTellPrefix
 if prefix and prefix.box==box and text==prefix.text and kind~='BN_WHISPER' and not prefix.name:find('#',1,true) then
  if kind=='WHISPER' and name and name~='' and whisperAddress(name)~=whisperAddress(prefix.name) then return end
  return prefix.name
 end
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
-- Only continue a requested empty Tell after WoW itself releases focus.
-- Wait through the menu transition and never run in a chat or binding hook.
function CK:PollTellHandoff()
 local menu=self.menuTell
 if menu then
  if GetTime()>menu.deadline or GetCurrentKeyBoardFocus()~=menu.box or self.open or InCombatLockdown()
   or self:TradeActive() or self.auctionOpen or self.tvActionFailed then self.menuTell=nil;return end
  if self:NativeMenuOpen() or self.nativeMenuActive or not self:ControllerInputStable() then return end
  self.menuTell=nil
  if emptyCharacterTell(self,menu.box)==menu.name then self:ExplainNativeChat(menu.box,true) end
  return
 end
 local request=self.tellHandoff
 if not request then return end
 local now=GetTime()
 if now>request.deadline or self.recentTell~=request.record or not self.pendingNativeWhisper
  or self.open or self.searchField or self.conflictingAddon or self.tvActionFailed
  or self:RecentTell(6)~=request.name or self.voiceCapture or self.directVoiceToken
  or self.bankOpen or self.mailOpen or self.professionOpen or self.invitePicking or self.inviteReady
  or self.bagLinks or self.inviteBattleNet or self:GetText():match('^%s*/') or self.model.fix
  or self.optionsFrame and self.optionsFrame:IsShown() or self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() then
  self.tellHandoff=nil;return
 end
 local focus=GetCurrentKeyBoardFocus()
 if focus then
  request.clearAt=nil
  if focus~=request.box or emptyCharacterTell(self,focus)~=request.name then
   self.tellHandoff=nil;self.recentTell=nil
  end
  return
 end
 if self:NativeMenuOpen() or self.nativeMenuActive or self.controllerHandoff or not self:ControllerInputStable()
  or self:StudioModal() or self:AuctionReturning() then request.clearAt=nil;return end
 if not request.clearAt then request.clearAt=now+.18;return end
 if now<request.clearAt then return end
 -- A last keystroke can land between polls. Reject any non-empty draft,
 -- except the exact /w prefix recorded when the player chose Whisper.
 local box=request.box
 if box.IsForbidden and box:IsForbidden() or box.IsProtected and box:IsProtected() then
  self.tellHandoff=nil;self.recentTell=nil;return
 end
 local kind,name=box:GetChatType(),box:GetTellTarget()
 if issecretvalue and (issecretvalue(kind) or issecretvalue(name)) or kind=='BN_WHISPER'
  or kind=='WHISPER' and name and name~='' and whisperAddress(name)~=whisperAddress(request.name) then
  self.tellHandoff=nil;self.recentTell=nil;return
 end
 local text=box:GetText()
 local prefix=self.nativeTellPrefix
 if issecretvalue and issecretvalue(text) or text~='' and not (prefix and prefix.box==request.box and prefix.text==text and prefix.name==request.name) then
  self.tellHandoff=nil;self.recentTell=nil;return
 end
 local active=ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow()
 if active and active~=request.box then self.tellHandoff=nil;self.recentTell=nil;return end
 if active and active.IsVisible and active:IsVisible() then request.clearAt=nil;return end
 self.tellHandoff=nil
 self:Open(nil,true,nil,request)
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
  if self.pendingNativeWhisper or self:VoiceDestination()~=command then return name end
 end
end
function CK:SelectNativeVoiceWhisper(name)
    -- A mouse reply from Inbox deliberately belongs to WoW. Closing an
    -- empty editor must not bring the player back to Confirm whisper.
    if self.openingInboxChat then return end
    self.menuTell=nil;self.tellHandoff=nil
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
        if kind~='WHISPER' or not selected or CK.Normalize(selected)~=CK.Normalize(address) then return end
    elseif not SLASH_WHISPER1 or draft~=SLASH_WHISPER1..' '..name..' ' then return
    else self.nativeTellPrefix={box=box,text=draft,name=name} end
    if self:NativeChatOwnsFocus(box) then
        -- A menu can still be active inside SendTell. Wait for its close and
        -- observe the same empty editor again, without binding any controls.
        if self:NativeMenuOpen() then
            self.menuTell={box=box,name=name,deadline=GetTime()+2}
            self.pendingNativeWhisper=true
        else self:ExplainNativeChat(box,true) end
        return
    end
    self:ObserveTell(box)
    self:RememberVoiceChannel('WHISPER',name)
    self:VoiceChannelNotice('Whisper to '..name..'\nType in PadChat or hold PTT to speak.','whisper')
end

function CK:VoiceReplyChoices()
    local choices,seen={},{}
    local function add(name,kind,generation)
        if kind=='BN_WHISPER' then
            local entry=self:FindBNetRecipient(name)
            if not entry or generation and generation~=entry.generation or seen['bn:'..entry.id] then return false end
            local command,label=self:BNetVoiceRoute(entry.id,entry.generation)
            if not command then return false end
            seen['bn:'..entry.id]=true
            choices[#choices+1]={chatType='REPLY',target=entry.id,replyType='BN_WHISPER',label=label,bnGeneration=entry.generation}
            return true
        end
        if kind~='WHISPER' then return false end
        local address=whisperAddress(name)
        if not address or seen[CK.Normalize(address)] then return false end
        seen[CK.Normalize(address)]=true
        choices[#choices+1]={chatType='REPLY',target=name,replyType='WHISPER',label='Reply to '..name}
        return true
    end
    local name,kind=self:VoiceReplyTarget()
    local nextTell=ChatFrameUtil and ChatFrameUtil.GetNextTellTarget or ChatEdit_GetNextTellTarget
    local visited={}
    for i=1,20 do
        if issecretvalue and (issecretvalue(name) or issecretvalue(kind)) then break end
        if type(name)~='string' or name=='' then break end
        local key=tostring(kind)..':'..CK.Normalize(name)
        if visited[key] then break end
        visited[key]=true;add(name,kind)
        if not nextTell then break end
        name,kind=nextTell(name,kind)
    end
    -- Preserve senders already seen this session, even if the native recent
    -- list is displaced by more whispers. Only names are used for reply choices.
    for _,entry in ipairs(self.voiceRecentWhispers or {}) do
        if entry.kind~='BN_WHISPER' or self:BNetVoiceRoute(entry.id,entry.generation) then add(entry.id or entry.name,entry.kind,entry.generation) end
    end
    local selected=self.voiceLastChannel
    if selected and selected.chatType=='REPLY' and (selected.replyType~='BN_WHISPER' or self:BNetVoiceRoute(selected.target,selected.bnGeneration)) then add(selected.target,selected.replyType,selected.bnGeneration) end
    return choices
end

-- Keep at most three incoming lines per recent contact in volatile memory.
-- Never put incoming text into an editor, saved variables or diagnostics.
local function rememberLine(self,row,old,message,outgoing,lineID)
    -- Keep reply addresses free of content even when another view holds a reference.
    self.whisperPreview=self.whisperPreview or setmetatable({},{__mode='k'})
    local lines=old and self.whisperPreview[old] or {}
    self.whisperPreview[row]=lines
    if issecretvalue and issecretvalue(message) or type(message)~='string' or #message>1024 or self:HasVoiceRecord(message) then return end
    local text=message:gsub('|H[^|]*|h(.-)|h','%1'):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('[%z\1-\31\127]',' ')
    if CK.InvalidDraft(text) or not text:find('%S') then return end
    if self.InboxLine then pcall(self.InboxLine,self,row,text,outgoing,lineID) end
    if outgoing then return end
    table.insert(lines,1,text)
    lines[4]=nil
end
function CK:IncomingLines(route)
    route=route and route:match('^([^|]+)')
    if not route or route~=self:VoiceDestination() then return end
    for _,v in ipairs(self.voiceRecentWhispers or {}) do
        local lines=self.whisperPreview and self.whisperPreview[v]
        if lines and #lines>0 then
            if v.kind=='WHISPER' and whisperAddress(v.name) and CK.Normalize(route)=='/w '..CK.Normalize(whisperAddress(v.name))
             or v.kind=='BN_WHISPER' and route=='/bnw '..v.id..'.'..v.generation then return lines end
        end
    end
end
function CK:RememberIncomingVoiceWhisper(name,kind,id,message,lineID)
    local previous
    if kind=='BN_WHISPER' then
        local entry=self:RememberBNetRecipient(id);if not entry then return end
        local recent=self.voiceRecentWhispers or {}
        for i=#recent,1,-1 do if recent[i].kind=='BN_WHISPER' and recent[i].id==id then
            local old=table.remove(recent,i)
            if old.generation==entry.generation then previous=old end
        end end
        local row={name=entry.tag,kind='BN_WHISPER',id=id,generation=entry.generation}
        rememberLine(self,row,previous,message,false,lineID)
        table.insert(recent,1,row)
        while #recent>12 do table.remove(recent) end
        self.voiceRecentWhispers=recent;return
    end
    local address=whisperAddress(name)
    if not address then return end
    local recent=self.voiceRecentWhispers or {}
    for i=#recent,1,-1 do
        local other=recent[i].kind=='WHISPER' and whisperAddress(recent[i].name)
        if other and CK.Normalize(other)==CK.Normalize(address) then previous=table.remove(recent,i) end
    end
    local row={name=name,kind='WHISPER'}
    rememberLine(self,row,previous,message,false,lineID)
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
    if self:RememberVoiceChannel('REPLY',recent.id,'BN_WHISPER',recent.generation)==false then
        self:VoiceChannelNotice('Battle.net contact changed. Choose again.','whisper');return
    end
    self:VoiceChannelNotice(label,'whisper')
end

function CK:SelectVoiceReply(name)
    if not whisperAddress(name) then self:VoiceChannelNotice('Choose a full in-game character name');return false end
    self:RememberIncomingVoiceWhisper(name)
    self:RememberVoiceChannel('REPLY',name,'WHISPER')
    self:VoiceChannelNotice('Voice chat: Reply to '..name..'\nUse your push-to-talk shortcut to speak','whisper')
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

function CK:VoiceChannelNotice(message,source,heading)
    local f=self.pttNotice
    if not f then return end
    if self.ShowNotice then
        if source=='chat' or source=='whisper' then
            local title,detail=message:match('^([^\n]+)\n(.+)$')
            if title then heading,message=title,detail end
        end
        local _,height=self:ShowNotice(f,'message',source or 'general',heading,message)
        self.noticeHeight=height
        f.fadeAt=source~='trade' and GetTime()+3 or nil
        f:SetAlpha(1)
    else
        f.text:SetText(message);f:Show()
    end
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
    if self:RememberVoiceChannel(nextChannel.chatType,nextChannel.target,nextChannel.replyType,nextChannel.bnGeneration)==false then
        self:VoiceChannelNotice('Battle.net contact changed. Choose again.','whisper');return
    end
    local label=nextChannel.label
    if current.chatType=='YELL' and not general then label=label..' - General unavailable here' end
    local hint=self.db.bindings.separateChannel and 'Use your channel shortcut to cycle' or 'Tap your voice shortcut to cycle'
    self:VoiceChannelNotice('Chat: '..label..'\n'..hint,nextChannel.chatType=='REPLY' and 'whisper' or 'chat')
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

-- Showing a window or changing its text can synchronously open native
-- chat or bag search. Recheck ownership immediately before taking focus.
function CK:NativeEditorBusy()
    local focus=GetCurrentKeyBoardFocus()
    if issecretvalue and issecretvalue(focus) or focus and focus.IsForbidden and focus:IsForbidden() then return true end
    return self:NativeChatOwnsFocus(focus) or self:LeaveBagSearchAlone(focus) or self.NativeAuctionEditor and self:NativeAuctionEditor(focus)
end
function CK:FocusVoiceMarker()
    if self:NativeEditorBusy() then
        if self.AbortDirectVoice then self:AbortDirectVoice() else self:PTTReleaseFocus() end
        return false
    end
    self.pttBox:SetFocus();self.pttBox:HighlightText()
    return true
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
    if self:NativeChatOwnsFocus(focus) or self:NativeBagSearch(focus) then return end
    if focus and focus~=self.pttBox then
        local name=focus.GetName and focus:GetName()
        if not name or not name:match('^ChatFrame%d+EditBox$') or focus:GetText()~='' then return end
    end
    local active=self:ShouldLeaveVoiceUIFocus()
    self.pttBox:SetText('CKPTT_EXIT:'..tostring(GetTime())..'|'..(active and '1' or '0'))
    self.pttBox:Show();self:FocusVoiceMarker()
end

function CK:ChannelIdentity(command)
    if command and command:match('^/%d+$') then
        return self.voiceLastChannel and self.voiceLastChannel.channelName
    end
end

-- The open keyboard is an editable field. Reuse the field protocol so the
-- companion never treats a spoken "invite ..." as an invitation here.
-- The visible channel can follow a newly received whisper while the
-- draft still belongs to the previous player. Check both at delivery.
function CK:VoiceDraftMatches(cmd,identity)
 if not cmd then return false end
 local route=self.draftRoute
 if not route or not (route:match('^/w ') or route:match('^/bnw ') or cmd:match('^/w ') or cmd:match('^/bnw ')) then return true end
 return route==cmd..'|'..(identity or '')
end
function CK:PrivateDraftConflict()
    local from,to=self.draftRoute,self.displayRoute
    if not from or not to or from==to or to=='unavailable' or self.bagLinks or self.inviteReady
        or self.inviteBattleNet or not self.model or self.model.fix then return false end
    return from:match('^/w ') or from:match('^/bnw ') or to:match('^/w ') or to:match('^/bnw ')
end
function CK:PrivateDraftHint()
    return 'Different draft. Return to its chat or choose Edit > Start fresh.'
end
function CK:DraftVoiceReady()
    local d=self.voiceDraft
    -- Reasons cross the companion boundary. Keep them independent of
    -- draft contents and player names, including after a whisper switch.
    if not d or self.tool or not self.open or self.searchField or self.invitePicking or self.model~=d.model then
        return false,'Reopen the chat draft and hold push-to-talk again.'
    end
    if InCombatLockdown() then return false,'Try dictating again after combat.' end
    if self.pendingNativeWhisper then return false,'Choose the whisper recipient before dictating.' end
    if d.cancelled or self:GetText()~=d.before then return false,'Draft edited. Check the text and dictate again.' end
    if d.before:match('^%s*/') then return false,self:CommandDraftHint() end
    if self.model.pos~=d.pos or self.model.anchor~=d.anchor then
        return false,'Cursor moved. Choose where to insert and dictate again.'
    end
    if GetTime()>d.expires then return false,'Dictation timed out. Hold push-to-talk again.' end
    local cmd,reason=self:VoiceDestination()
    if not cmd then return false,reason or 'Choose a chat destination first.' end
    if cmd~=d.command or self:ChannelIdentity(cmd)~=d.identity then
        return false,'Recipient or channel changed. Check who will receive your message.'
    end
    if not self:VoiceDraftMatches(cmd,d.identity) then
        return false,self:PrivateDraftHint()
    end
    return true
end

function CK:CommandDraftHint()
    return 'Slash command in draft. Choose Edit > Clear command to dictate.'
end

function CK:VoiceTransportDestination()
    if self.searchField and self.searchField.nameSearch then return nil,'Choose the whisper recipient before dictating.' end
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
        local ready,reason=self:DraftVoiceReady()
        if ready then return '/search '..self.voiceDraft.id,'PadChat draft' end
        return nil,reason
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
    self:FocusVoiceMarker()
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
 if self.auctionPaused or self:TradeActive() or self:AuctionBindingBusy() then self.tradeBindingPending=true;return true end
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
    notice:SetFrameStrata('TOOLTIP')
    if self.InitNotice then
        self:InitNotice(notice)
        notice:SetScript('OnUpdate',function(f)
            if not f.fadeAt then return end
            local remaining=f.fadeAt-GetTime()
            if remaining<.35 then f:SetAlpha(math.max(0,remaining/.35)) end
        end)
    else
        notice.text=notice:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
        notice.text:SetAllPoints();notice:Hide()
    end
    self.pttNotice=notice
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
    owner:RegisterEvent('CHAT_MSG_WHISPER');owner:RegisterEvent('CHAT_MSG_WHISPER_INFORM');owner:RegisterEvent('CHAT_MSG_BN_WHISPER');owner:RegisterEvent('CHAT_MSG_BN_WHISPER_INFORM')
    owner:SetScript('OnEvent',function(_,event,message,sender,...)
        if event=='CHAT_MSG_WHISPER' then CK:RememberIncomingVoiceWhisper(sender,nil,nil,message,select(9,...))
        elseif event=='CHAT_MSG_WHISPER_INFORM' then
            if whisperAddress(sender) then rememberLine(CK,{name=sender,kind='WHISPER'},nil,message,true) end
        elseif event=='CHAT_MSG_BN_WHISPER' or event=='CHAT_MSG_BN_WHISPER_INFORM' then
            local id=select(11,...)
            if event=='CHAT_MSG_BN_WHISPER' then CK:RememberIncomingVoiceWhisper(sender,'BN_WHISPER',id,message,select(9,...))
            else
                -- A delayed receipt belongs in the inbox. It cannot select a
                -- destination for a newer keyboard draft or voice recording.
                local v=CK:RememberBNetRecipient(id)
                if v then rememberLine(CK,{name=v.tag,id=id,generation=v.generation,kind='BN_WHISPER'},nil,message,true) end
            end
        else C_Timer.After(.1,bind) end
    end)
    if ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.SendTell and hooksecurefunc then
        hooksecurefunc(ChatFrameUtil,'SendTell',function(name) CK:SelectNativeVoiceWhisper(name) end)
        -- Native Reply can set the active target directly without SendTell.
        -- Read the editor that actually opened, never the last incoming name.
        local function nativeReply()
            local box=ChatFrameUtil.GetActiveWindow()
            if box and box==GetCurrentKeyBoardFocus() and CK:NativeChatOwnsFocus(box) then
                local ok,name=pcall(emptyCharacterTell,CK,box)
                if ok and name then CK:SelectNativeVoiceWhisper(name) end
            end
        end
        for _,key in ipairs({'ReplyTell','ReplyTell2'}) do
            if type(ChatFrameUtil[key])=='function' then hooksecurefunc(ChatFrameUtil,key,nativeReply) end
        end
    end
    if self.InitWhisperLinks then pcall(self.InitWhisperLinks,self) end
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
 if self:NativeBagSearch(box) or self.NativeAuctionEditor and self:NativeAuctionEditor(box) then return end
 if self.ControllerInputStable and not self:ControllerInputStable() then return end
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
-- Reuse the companion's destination-rich Quest profile. Only the fixed
-- profile name crosses the wire, never a zone, quest, or destination.
local capitals={Orgrimmar=true,Undercity=true,['Thunder Bluff']=true,Stormwind=true,
 ['Stormwind City']=true,Ironforge=true,Darnassus=true}
local function travelling()
 if visiblePanel(TaxiFrame) or visiblePanel(WorldMapFrame) then return true end
 if type(GetRealZoneText)~='function' then return false end
 local ok,zone=pcall(GetRealZoneText)
 return ok and not (issecretvalue and issecretvalue(zone)) and type(zone)=='string' and capitals[zone]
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
 if not field and travelling() then return 'Quest' end
 return 'General'
end
-- Stable IDs, independent of picker order. Existing companions echo this
-- digits-and-dots token verbatim. No extra copy or keypress is needed.
local voiceThemes={Warcraft=1,Modern=2,Horde=3,Alliance=4,Dark=5,Contrast=6,
 DeathKnight=7,DemonHunter=8,Druid=9,Evoker=10,Hunter=11,Mage=12,Monk=13,
 Paladin=14,Priest=15,Rogue=16,Shaman=17,Warlock=18,Warrior=19}
local function showVoiceQuery(self,mode,cmd,label)
 local a=self.db and self.db.appearance
 local style=a and voiceThemes[a.theme]
 if style and mode~='RECOVER' and #self.voiceProbeToken<=32 then
  local motion=a.effects=='Off' and 0 or a.effects=='Subtle' and 1 or 2
  self.voiceProbeToken=self.voiceProbeToken..string.format('.77.%02d%d',style,motion)
 end
 local function wire(value) return ((value or ''):gsub('[^A-Za-z0-9 ._%-]',function(c) return string.format('%%%02X',c:byte()) end)) end
 self.voiceProbeMarker='PCVQ2;'..self.voiceProbeToken..';'..mode..';'..wire(cmd)..';'..wire(label)
 self.pttBox:SetText(self.voiceProbeMarker)
 self.pttBox:Show();self:FocusVoiceMarker()
end
function CK:PrepareVoiceProbe()
 if self.searchField and self.searchField.nameSearch then return end
 if self.ControllerInputStable and not self:ControllerInputStable() then return end
 local replyCommand
 if self.physicalTyping then
  if self:BridgeBlocked() or self.tvActionFailed or self.conflictingAddon then return end
  replyCommand=self:FinishTypedWhisper()
  if not replyCommand then return end
 end
 local chat=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
 if self:LeaveBagSearchAlone(chat) then return end
 if self.NativeAuctionEditor and self:NativeAuctionEditor(chat) then
  self:VoiceChannelNotice('Leave the WoW field first. Open PadChat Market to dictate a search.')
  return
 end
 if self:NativeChatOwnsFocus(chat) then self:ExplainNativeChat(chat,true);return end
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
 if self.StudioModal and self:StudioModal() then return end
 if self.tool then
  local rows=self.tool.items
  if not rows or not (rows.voiceTell or rows.inboxTitle and self.InboxVoiceReply)
   or not self.open or self.searchField or GetCurrentKeyBoardFocus() or self.voiceCapture
   or self.voiceField or self.voiceRecoveryRequested or self.testingButtons or self.tvActionFailed
   or self.voiceProbeToken or self.directVoicePending or InCombatLockdown() then return end
  local reason
  if rows.voiceTell then replyCommand,reason=rows.voiceTell()
  else replyCommand,reason=self:InboxVoiceReply() end
  if trade~=self.tradeGeneration or self:TradeActive() or GetCurrentKeyBoardFocus()
   or self:StudioModal() or InCombatLockdown() or self.tvActionFailed then return end
  if not replyCommand then
   -- The companion copies its query even on non-conversation rows. Give it
   -- an explicit refusal so Ctrl+C stays in PadChat and never starts a mic.
   self.voiceProbeToken=tostring(GetTime());self.voiceProbeDeadline=GetTime()+3
   self.deliveryStatus=reason
   return showVoiceQuery(self,'NORMAL',nil,reason)
  end
 end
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
 -- Stop an earlier delete or cursor hold before snapshotting the draft.
 self:StopRepeat()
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
 if replyCommand and (not self.voiceDraft or self.voiceDraft.command~=replyCommand) then
  self.voiceDraft=nil;cmd=nil;label='Recipient changed. Choose the conversation again.'
 end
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
 if square and mode=='NORMAL' and self.searchField and self.searchField.recipeEdit and cmd and cmd:match('^/search %d+$') then
  label='Recipe filter (Square)'
 end
 showVoiceQuery(self,mode,cmd,label)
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
