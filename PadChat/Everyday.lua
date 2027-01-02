local _,P=...
-- Normal PadChat tool pages share the existing pointer and controller paths.
local function secret(x) return issecretvalue and issecretvalue(x) end
local function read(fn,...)
 if type(fn)~='function' then return end
 local ok,x=pcall(fn,...)
 if ok and not secret(x) then return x end
end
local function plain(value,n)
 return not secret(value) and type(value)=='string' and #value<=n and value:find('%S') and not P.InvalidDraft(value)
end
local function safeText(text)
 return plain(text,200) and not text:match('^%s*/') and not P:HasVoiceRecord(text)
end
local function available()
 return P.open and not P.tvActionFailed and not InCombatLockdown() and not P.voiceCapture and not P:StudioModal()
end
local function chat()
 return available() and not P.searchField and not P.inviteReady and not P.invitePicking and not P.model.numeric
end
local function add(rows,label,hint,run,preview)
 local item={label=label,editHint=hint,incoming=preview}
 item.run=function()
  if available() and P.tool and P.tool.items==rows and not P.tool.review then run() end
 end
 rows[#rows+1]=item
 return item
end
local function close() P:CloseTools() end
local function show(title,rows,back,index)
 P:Tools(title,rows,false,back,nil,nil,nil,math.min(#rows,index or 1))
end
local function tell(s) P:VoiceChannelNotice(s) end
local function keyFor(row)
 return row.id and ('b:'..row.id..'.'..row.generation) or 'w:'..P.Normalize(row.name):gsub(' ','-')
end
local function pinKey(row)
 return (row.id and 'tag:' or 'wow:')..P.Normalize(row.name)
end
function P:UnreadCount()
 local n=0
 for _,t in ipairs(self.inbox or {}) do
  local b=t.id and self.bnRecipients and self.bnRecipients[t.id]
  if not t.id or b and b.generation==t.generation then n=n+t.unread end
 end
 return n
end
function P:RefreshInboxLabel(n)
 if not self.chatInbox then return end
 n=n or self:UnreadCount()
 self.chatInbox.text:SetText(n>0 and ('Inbox ('..(n>99 and '99+' or n)..')') or 'Inbox')
end
function P:InboxBadge()
 local b=self.inboxBadge
 local n=self:UnreadCount()
 self:RefreshInboxLabel(n)
 if self.tool and self.tool.inboxButton then self:WheelInboxCount(n) end
 if not b then return end
 if n==0 or self.db.quietInbox then b:Hide();return end
 local accent=self:NoticeSkin(b,'whisper',20)
 b.accent=accent
 b.count:SetTextColor(unpack(accent))
 b.count:SetText(n..(n==1 and ' whisper' or ' whispers'))
 b.text:SetText(InCombatLockdown() and 'After combat' or 'Open Inbox')
 if InCombatLockdown() then b.open.held=nil;b.text:SetTextColor(.94,.93,1) end
 b.open:EnableMouse(not InCombatLockdown())
 self:StackNotice(b,'inbox',282,38)
end
function P:InitInbox()
 if self.inboxBadge then return end
 local b=self.NewFrame('Frame',nil,UIParent)
 b:Hide();b:EnableMouse(false);b:SetFrameStrata('HIGH')
 local font=STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF'
 b.count=self:NoticeLabel(b);b.count:SetFont(font,16,'')
 b.count:SetPoint('LEFT',b,'LEFT',45,0);b.count:SetSize(114,28)
 local rule=b:CreateTexture(nil,'ARTWORK')
 rule:SetPoint('LEFT',b,'LEFT',160,0);rule:SetSize(1,18);rule:SetColorTexture(.82,.73,.87,.4)
 b.text=self:NoticeLabel(b);b.text:SetFont(font,14,'');b.text:SetTextColor(.94,.93,1)
 b.text:SetPoint('RIGHT',b,'RIGHT',-17,0);b.text:SetSize(100,28);b.text:SetJustifyH('CENTER')
 -- One hit area across the seal, count and caption. Keep the other
 -- notifications click-through and never acquire gamepad focus here.
 local link=self.NewFrame('Button',nil,b);b.open=link
 link:SetAllPoints(b)
 local function clear()
  link.held=nil;b.text:SetTextColor(.94,.93,1)
  if b.accent then b.count:SetTextColor(unpack(b.accent)) end
 end
 link:SetScript('OnLeave',clear);link:SetScript('OnHide',clear)
 link:SetScript('OnEnter',function()
  if InCombatLockdown() then return end
  b.count:SetTextColor(1,.93,.81);b.text:SetTextColor(1,.84,.45)
 end)
 link:SetScript('OnMouseDown',function(_,key)
  link.held=key=='LeftButton' and b:IsShown() and not InCombatLockdown()
 end)
 link:SetScript('OnClick',function(_,key)
  local held=link.held;clear()
  if held and key=='LeftButton' and not InCombatLockdown() and b:IsShown() and not P.db.quietInbox and P:UnreadCount()>0 then
   P:NoteInput(false);P:OpenInboxNotice()
  end
 end)
 b:SetScript('OnHide',function() clear();P:ArrangeNotices() end)
 self.inboxBadge=b
end
local function lineKey(id)
 if not secret(id) and type(id)=='number' and id>0 and id%1==0 then return tostring(id) end
end
-- Store only event-confirmed lines. No chat body, account ID or unread state is saved.
function P:InboxLine(row,message,outgoing,lineID)
 if not row or not plain(row.name,160) or not plain(message,1024) then return end
 local key=keyFor(row)
 local list=self.inbox or {};self.inbox=list
 local thread
 for i=#list,1,-1 do
  local v=list[i]
  if v.key==key then thread=table.remove(list,i)
  elseif row.id and v.id==row.id then table.remove(list,i) end
 end
 thread=thread or {key=key,name=row.name,id=row.id,generation=row.generation,lines={},unread=0}
 table.insert(thread.lines,1,{text=message,mine=outgoing,at=GetTime(),replyID=not outgoing and lineKey(lineID) or nil})
 thread.lines[31]=nil
 if not outgoing then
  thread.unread=math.min(30,thread.unread+1)
  -- Sent messages also reorder the inbox. Only an incoming line sets Reply.
  self.lastInboxSender=key
 end
 table.insert(list,1,thread);list[21]=nil
 self:InboxBadge()
end
local function current(thread)
 for _,v in ipairs(P.inbox or {}) do
  if v==thread then
   if v.id and not P:BNetVoiceRoute(v.id,v.generation) then return end
   return true
  end
 end
end
function P:WheelSender()
 for _,v in ipairs(self.inbox or {}) do
  if v.key==self.lastInboxSender and current(v) then return v end
 end
end
-- A chat filter may run before or after CHAT_MSG_WHISPER and once per chat
-- window. Only the actual inbox event creates a destination. The local link
-- carries no name, BattleTag, text or send command. Old links expire with the
-- corresponding inbox line, including on reload or a Battle.net ID change.
function P:InitWhisperLinks()
 if self.replyLinkPrefix or not EventRegistry or not EventRegistry.RegisterCallback then return end
 local filter=ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
 if not filter then return end
 local prefix='addon:PadChat:reply:'..math.floor(GetTime()*1000)..':'
 self.replyLinkPrefix=prefix
 local function decorate(_,event,message,...)
  if not P.db or P.conflictingAddon or P.tvActionFailed or secret(message) or type(message)~='string'
   or message=='' or #message>1024 or P:HasVoiceRecord(message) or message:find('|H'..prefix,1,true) then return false end
  local id=lineKey(select(10,...)) -- event argument 11
  if not id or secret(select(1,...)) then return false end
  if event=='CHAT_MSG_BN_WHISPER' and not lineKey(select(12,...)) then return false end
  return false,message..'  |cff83dff5|H'..prefix..id..'|h[Reply]|h|r',...
 end
 EventRegistry:RegisterCallback('SetItemRef',function(_,link,_,button)
  if secret(link) or type(link)~='string' or link:sub(1,#prefix)~=prefix or secret(button) or button~='LeftButton' then return end
  local id=link:sub(#prefix+1)
  if not id:match('^%d+$') then return end
  local found
  for _,v in ipairs(P.inbox or {}) do
   for _,line in ipairs(v.lines) do
    if line.replyID==id then
     if found and found~=v then tell('Choose the conversation in Inbox.');return end
     found=v
    end
   end
  end
  if not found or not current(found) then tell('This reply link has expired. Choose a conversation in Inbox.');return end
  P:OpenWhisperLink(found)
 end,self)
 filter('CHAT_MSG_WHISPER',decorate)
 filter('CHAT_MSG_BN_WHISPER',decorate)
end
function P:OpenWhisperLink(thread)
 if self.conflictingAddon or self.tvActionFailed or InCombatLockdown() then return end
 if GetCurrentKeyBoardFocus() then tell('Finish editing or close WoW chat first. Then click [Reply] again.');return end
 if self.voiceCapture or self.voiceDraft or self.voiceField or self.voiceProbeToken or self.directVoicePending
  or self.directVoiceToken or self.voiceRecoveryRequested or self.testingButtons or self:TradeActive()
  or self.auctionOpen or self.bankOpen or self.mailOpen or self.professionOpen or self:AuctionReturning()
  or self:NativeMenuOpen() or not self:ControllerInputStable() or self:StudioModal() or self.controllerHandoff
  or self.uxModal or self.order or self.optionsFrame and self.optionsFrame:IsShown()
  or self.voiceOptionsFrame and self.voiceOptionsFrame:IsShown() or self.searchField or self.tool
  or self.invitePicking or self.inviteReady or self.inviteBattleNet or self.bagLinks then
  tell('Finish the current action, then click [Reply] again.');return
 end
 self:NoteInput(false)
 local opened=not self.open
 if opened then self:Open(nil,nil,nil,nil,true) end
 if not self.open then return end
 if self.tool or self.searchField or not self:ReplyToThread(thread) then
  if opened then self:Close() end
 end
end
-- An unaddressed draft must never travel into a private reply. Keep its
-- editor and undo history separate from the recipient-indexed drafts.
function P:ResumeInboxDraft(held)
 if not held or held~=self.heldInboxDraft or not chat() or self.bagLinks or self.inviteBattleNet
  or self.voiceDraft or self.model.fix or GetCurrentKeyBoardFocus() then return end
 if self:GetText():match('%S') then
  tell('Finish your current draft before returning to the earlier one.');return
 end
 self.heldInboxDraft=nil
 self.model=held
 self.model.stickBlocked=true;self.model.stickDir=nil
 self.draftRoute='restored';self.routeConfirm=nil
 self:CloseTools()
 tell('Draft restored. Check the destination before sending.')
end
-- Reply to the conversation shown when the wheel opened, even if another
-- player whispers before release. Recheck membership and Battle.net identity.
function P:ReplyToThread(v)
 if not chat() or not current(v) then tell('Conversation unavailable. Check Inbox.');return end
 local text=self:GetText()
 if self.bagLinks or self.inviteBattleNet or self.model.fix or self.voiceDraft or GetCurrentKeyBoardFocus() or text:match('^%s*/') then
  local reason='Finish the command, link or edit before replying.'
  if self.tool and self.tool.items.inboxTitle then self.keyboardHint:SetText(reason) end
  tell(reason);return
 end
 local kind,target=v.id and 'BN_WHISPER' or 'WHISPER',v.id or v.name
 if text:match('%S') and (not self.displayRoute or self.displayRoute=='unavailable' or self.draftRoute=='restored'
  or self.draftRoute and self.draftRoute~=self.displayRoute and (not self.model.draftHome or self.model.draftHome.key~=self.draftRoute)) then
  if self.heldInboxDraft then tell('Finish your current draft first. The earlier draft is in Recent.');return end
  local model,route=self.model,self.draftRoute
  self.model=self:NewModel('');self.draftRoute=nil;self.routeConfirm=nil
  if not self:ChooseRoute(kind,target,nil,nil,v.generation) then
   self.model=model;self.draftRoute=route;self:Refresh();return
  end
  self.heldInboxDraft=model
  self:VoiceChannelNotice(self.currentRouteLabel..'\nEarlier draft kept in Recent for this session.','whisper')
  return true
 end
 return self:ChooseRoute(kind,target,nil,nil,v.generation)
end
function P:MarkWhisperRead(thread)
 if current(thread) then thread.unread=0;self:InboxBadge() end
end
-- The native chat openers address an empty whisper. Only the player
-- types and sends. Do not replace another editor, paste a PadChat draft,
-- or derive the destination from the latest incoming whisper.
local function nativeTarget(thread)
 local api=ChatFrameUtil
 if not api or not api.GetActiveWindow or not api.ChooseBoxForSend then return end
 if not thread.id then
  if api.SendTell then return api.SendTell,thread.name end
  return
 end
 -- A display name is usable only when it resolves to this exact account.
 -- Duplicate names and incomplete rosters stay on the ID-based editor.
 local name=read(BNGetDisplayName,thread.id)
 local who=name and P:FindBNetRecipient(name)
 if api.SendBNetTell and who and who.id==thread.id and who.generation==thread.generation then
  return api.SendBNetTell,name
 end
end
local function emptyChatBox()
 local api=ChatFrameUtil
 local active=api.GetActiveWindow()
 if secret(active) or active or GetCurrentKeyBoardFocus() then return end
 if api.GetChatFocusOverride then
  local override=api.GetChatFocusOverride()
  if secret(override) or override then return end
 end
 local box=api.ChooseBoxForSend()
 if secret(box) or not box or box.IsForbidden and box:IsForbidden() or not box.GetText then return end
 local text=box:GetText()
 if not secret(text) and text=='' then return box end
end
local function replyBlocked()
 return InCombatLockdown() or P.tvActionFailed or P.conflictingAddon or P.voiceCapture or P.voiceDraft
  or P.voiceField or P.voiceProbeToken or P.directVoicePending or P.directVoiceToken or P.keyboardDispatch
  or P.controllerHandoff or P:TradeActive() or P:StudioModal() or P:NativeMenuOpen()
  or P:AuctionReturning() or P.auctionOpen or not P:ControllerInputStable() or GetCurrentKeyBoardFocus()
end
function P:MouseInboxReply(row)
 local t=self.tool
 local thread=row.inboxThread or row.replyThread
 if not t or t.review or t.items[t.index]~=row or not t.items.inboxTitle or not thread or not chat()
  or self.inviteBattleNet or self.bagLinks or self.model.fix or replyBlocked() then return end
 if not current(thread) or not thread.id and not P.ValidCharacterName(thread.name) then
  tell('Conversation changed. Reopen Inbox.');return
 end
 local open,name=nativeTarget(thread)
 if not open then
  -- Keep a verified recipient even if this client lacks a native opener.
  if self:ReplyToThread(thread) then
   self:MarkWhisperRead(thread)
   self:BeginPhysicalTyping()
  end
  return
 end
 local box=read(emptyChatBox)
 if not box then tell('Finish the current WoW chat first. Your draft is unchanged.');return end
 local last=thread.lines[1]
 -- Release PadChat's overrides before WoW opens its own keyboard.
 self:Close()
 if self.open or self.cleanupPending or replyBlocked() or not current(thread) or read(emptyChatBox)~=box then return end
 local fn,recipient=nativeTarget(thread)
 if fn~=open or recipient~=name then tell('Recipient changed. Reopen Inbox.');return end
 self.tellHandoff=nil;self.menuTell=nil;self.recentTell=nil;self.nativeTellPrefix=nil
 self.pendingNativeWhisper=true
 self.openingInboxChat=true
 local ok=pcall(open,name)
 self.openingInboxChat=nil
 if not ok or read(ChatFrameUtil.GetActiveWindow)~=box or GetCurrentKeyBoardFocus()~=box then
  tell('WoW could not open a whisper. Use [Reply] in chat to write in PadChat.');return
 end
 if thread.lines[1]==last then self:MarkWhisperRead(thread) end
end
-- Keep the thread displayed on screen. Incoming whispers reorder the live
-- inbox, so neither its numeric index nor the last sender identifies a row.
function P:InboxVoiceReply()
 local t=self.tool
 local rows=t and t.items
 local row=rows and rows[t.index]
 local v=row and (row.inboxThread or rows.inboxThread)
 if not v or self.topKey or t.review then return nil,'Highlight a conversation in Inbox to dictate a reply.' end
 if not current(v) then return nil,'Conversation unavailable. Reopen Inbox and choose the recipient again.' end
 local expected=v.id and ('/bnw '..v.id..'.'..v.generation) or ('/w '..v.name:gsub(' ','-'))
 if not self:ReplyToThread(v) then return nil,'Choose Reply in Inbox and check your draft first.' end
 if self.tool or not chat() or not current(v) or self:VoiceDestination()~=expected then
  return nil,'Recipient changed. Choose the conversation again.'
 end
 return expected
end
function P:InboxMenu(back)
 if not chat() then return end
 self:InboxBadge()
 local rows,ordered={inboxTitle='Inbox',inboxBack=back},{}
 local pins=self:Studio().favorites
 for i,v in ipairs(self.inbox or {}) do
  if current(v) then ordered[#ordered+1]={v=v,rank=i+(pins[pinKey(v)] and 0 or 25)+(v.unread>0 and 0 or 50)} end
 end
 table.sort(ordered,function(a,b) return a.rank<b.rank end)
 local function again() self:InboxMenu(back) end
 for _,item in ipairs(ordered) do
  local v=item.v
  local label=(v.unread>0 and '('..v.unread..') ' or '')..(pins[pinKey(v)] and '* ' or '')..v.name
  local row=add(rows,label,(v.id and 'Battle.net' or 'Character')..'   •   '..#v.lines..' this session. Open to read or reply.',function() self:InboxThread(v,again) end)
  row.inboxThread=v
 end
 if #ordered==0 then add(rows,'No conversations yet','Whispers appear here for this session.',close) end
 add(rows,self.db.quietInbox and 'Show unread alert' or 'Hide unread alert','Only the unread count appears on screen.',function()
  self.db.quietInbox=not self.db.quietInbox;self:InboxBadge();again()
 end)
 add(rows,'Clear inbox','Forget messages on this character for this session.',function()
  local confirm={inboxTitle='Clear inbox?'}
  add(confirm,'Keep messages','Return to the inbox.',again)
  add(confirm,'Clear messages','Keep your drafts and favourites.',function()
   self.inbox=nil;self.lastInboxSender=nil;self.whisperPreview=nil;self:InboxBadge();again()
  end)
  show('Clear this inbox?',confirm,again)
 end)
 show('Inbox   /   '..self:UnreadCount()..' unread',rows,back)
end
local function readText(line,back,thread)
 local parts={}
 local text=line.text
 while #text>0 do
  local n=math.min(64,#text)
  while n>0 and text:byte(n+1) and text:byte(n+1)>=128 and text:byte(n+1)<192 do n=n-1 end
  if n==0 then return end
  parts[#parts+1]=text:sub(1,n);text=text:sub(n+1)
 end
 local rows={inboxTitle='Inbox  /  Message',inboxThread=thread}
 for i,part in ipairs(parts) do add(rows,'Part '..i..' / '..#parts,'Choose any part to go back.',back,part) end
 show(line.mine and 'You' or 'Received',rows,back)
end
function P:InboxThread(v,back)
 if not chat() or not current(v) then tell('Conversation unavailable. Choose a contact again.');return end
 self:MarkWhisperRead(v)
 local rows={inboxTitle=v.id and 'Inbox  /  Battle.net' or 'Inbox  /  Whisper',inboxThread=v}
 local function again() self:InboxThread(v,back) end
 local function reply(quick)
  if self:ReplyToThread(v) and quick then self:PhraseGroups() end
 end
 local last=v.lines[1]
 local preview=(last.mine and 'You   ' or 'Them   ')..last.text
 rows.inboxPreview=preview
 local write=add(rows,'Reply','Open a private reply to '..v.name..'.',function() reply(false) end,preview)
 write.replyThread=v
 add(rows,'Quick replies','Choose a phrase for this conversation.',function() reply(true) end,preview)
 local pins=self:Studio().favorites
 local k=pinKey(v)
 add(rows,pins[k] and 'Remove favourite' or 'Favourite','Favourites also appear first in Friends. Saves the contact name only.',function()
  if not current(v) then return end
  local n=0;for _ in pairs(pins) do n=n+1 end
  if not pins[k] and n>=20 then tell('Unpin a favourite first.');return end
  pins[k]=not pins[k] or nil;again()
 end)
 add(rows,'Refresh conversation','Read new messages without switching drafts.',again)
 for _,line in ipairs(v.lines) do
  local who=line.mine and 'You' or 'Them'
  local minutes=math.max(0,math.floor((GetTime()-line.at)/60))
  add(rows,who..'  •  '..line.text,(minutes==0 and 'Just now' or minutes..'m ago')..'   •   Select to read the full message.',function() readText(line,again,v) end,line.text)
 end
 show(v.name,rows,back)
end

function P:ReadInboxRoute(route,open)
 if type(route)~='string' then return end
 local cmd=route:match('^[^|]+')
 if not cmd or cmd~=self:VoiceDestination() then return end
 for _,v in ipairs(self.inbox or {}) do
  local dest=v.id and '/bnw '..v.id..'.'..v.generation or '/w '..v.name:gsub(' ','-')
  if P.Normalize(dest)==P.Normalize(cmd) and current(v) then
   if open then self:InboxThread(v,function() self:InboxMenu() end) else self:MarkWhisperRead(v) end
   return
  end
 end
 if open then self:InboxMenu() end
end
local phrases={
 ['Party']={'On my way.','Give me a minute, please.','Ready when you are.','Thanks for the group!'},
 ['Dungeon']={'Mana break, please.','I can interrupt the next cast.','Please mark the next target.','Waiting for everyone to catch up.'},
 ['Raid']={'Ready for the pull.','Which group am I in?','I can help with adds.','Can I get a summon, please?'},
 ['Guild']={'Anyone up for a dungeon?','Can anyone help with a quest?','Happy to help. Where are you?','Thanks, everyone!'},
 ['Trade']={'How much for the stack?','I have the materials.','Can we meet at the bank?','Thanks for the trade!'},
 ['Group Finder']={'Hi! Do you still have a spot?','Hi, I can heal if you need one.','Hi, I can tank if you need one.','Hi, do you need another DPS?'},
 ['Whisper']={'Hey! What can I help with?','One moment, please.','Where should we meet?','Thanks!'},
 ['Mail']={'Here are the materials you asked for.','Thanks for your help!','Sending the rest of the order.','Please let me know when it arrives.'}
}
local function prefs()
 local id=read(UnitGUID,'player')
 if not plain(id,128) then return end
 local db=P.db
 if type(db.everyday)~='table' then db.everyday={} end
 if type(db.everyday[id])~='table' then db.everyday[id]={} end
 return db.everyday[id]
end
local function preferred(p)
 local r=p.voiceLastChannel or {}
 if p.leaderDraft and p.leaderDraft.route==p:VoiceDestination() then return 'Group Finder' end
 if p.traderAtOpen or p:TradeActive() then return 'Trade' end
 return ({INSTANCE_CHAT='Dungeon',GUILD='Guild',OFFICER='Guild',PARTY='Party',RAID='Raid',RAID_WARNING='Raid',WHISPER='Whisper',REPLY='Whisper',BN_WHISPER='Whisper',CHANNEL='Trade'})[r.chatType] or 'Party'
end
function P:PhraseGroups(back)
 if not chat() then return end
 local first=preferred(self)
 local rows={}
 local function category(k)
  add(rows,k,'Insert a phrase into the current draft. The destination stays the same.',function()
   self:PhraseList(k,function() self:PhraseGroups(back) end)
  end)
 end
 category(first)
 for _,k in ipairs({'Group Finder','Party','Dungeon','Raid','Trade','Guild','Whisper'}) do if k~=first then category(k) end end
 add(rows,'My six shortcuts','Use your original six quick messages.',function() self:QuickMenu(false,back) end)
 show('Quick replies   /   '..first..' first',rows,back)
end
function P:PhraseList(k,back)
 local rows={}
 local field,original,model=self.searchField,self:GetText(),self.model
 local mail=k=='Mail'
 local route=not mail and self:VoiceDestination()
 local function same()
  if not available() or self.model~=model or self:GetText()~=original then return false end
  if mail then return field and self.searchField==field and self:SearchFieldReady() and field.mailVisit
   and (field.box==SendMailBodyEditBox or field.box==SendMailSubjectEditBox) end
  return chat() and route and self:VoiceDestination()==route and not self.bagLinks and not original:match('^%s*/')
 end
 if not phrases[k] or not same() then tell('Finish the current command or item link first.');return end
 local db=prefs()
 local custom=db and db[k]
 local function again() self:PhraseList(k,back) end
 local function insert(text)
  if not same() then tell('Destination or draft changed. Open the list again.');return end
  if k=='Group Finder' and self.leaderDraft and self.leaderDraft.route==route and not read(self.leaderDraft.check) then
   tell('Listing changed. Choose the leader again.');return
  end
  local pos=model.pos or #original
  local before=original:sub(1,pos)
  local after=original:sub(pos+1)
  local value=(before:find('[^ \n]$') and ' ' or '')..text..(after:find('^%S') and ' ' or '')
  if not model:Accepts(before..value..after) then tell('That phrase will not fit. Shorten your draft first.');return end
  close();self:Edit('insert',value);self:Refresh()
 end
 if safeText(custom) then add(rows,'My saved '..(mail and 'message' or 'reply'),'Insert your saved text.',function() insert(custom) end,custom) end
 for _,text in ipairs(phrases[k]) do
  add(rows,text,'Add to the draft and review before sending.',function() insert(text) end,text)
 end
 if db then
  add(rows,'Save my draft here','Save one personal phrase for this category on this character.',function()
   if not same() or not safeText(original) then tell('Write a plain message first. Maximum 200 bytes.');return end
   local confirm={}
   add(confirm,'Keep current settings','Go back without saving.',again)
   add(confirm,'Save this text','Stored locally for this character. Replaces your saved phrase here.',function()
    if same() then db[k]=original;again() end
   end,original)
   show('Save a personal phrase?',confirm,again)
  end)
  if custom then add(rows,'Forget saved phrase','Remove only this personal phrase.',function() db[k]=nil;again() end) end
 end
 show(k..'   /   Choose a phrase',rows,back)
end
local function remember(list,name,cap)
 for i=#list,1,-1 do if P.Normalize(list[i])==P.Normalize(name) then table.remove(list,i) end end
 table.insert(list,1,name);list[cap+1]=nil
end
function P:NoteMailAddress(name)
 if not plain(name,100) then return end
 self.recentPost=self.recentPost or {}
 remember(self.recentPost,name,12)
end
function P:AddressBook(back)
 local f=self.searchField
 local function same() return f and f.kind=='recipient' and self.searchField==f and self:SearchFieldReady() and self:MailBox()==f.box end
 if not same() then return end
 local db=prefs()
 local pins=db and type(db.addresses)=='table' and db.addresses or {}
 local rows,seen={},{}
 local function again() self:AddressBook(back) end
 local function list(items,label)
  for _,name in ipairs(items) do
   if plain(name,100) and not seen[P.Normalize(name)] then
    seen[P.Normalize(name)]=true
    add(rows,label..'   '..name,'Check the character and realm. Choose Set To separately.',function()
     if same() then close();self:RecipientDraft(name) end
    end,name)
   end
  end
 end
 list(pins,'*');list(self.recentPost or {},'Recent')
 local name=self:GetText():match('^ *(.-) *$')
 local pinned=false
 for _,v in ipairs(pins) do if v==name then pinned=true end end
 if db then
  add(rows,pinned and 'Remove favourite' or 'Favourite this name','Type or choose a name first. Stores up to 12 addresses on this character.',function()
   if not same() or self:GetText()~=name or not plain(name,100) or not P.PlayerText(name,100) or name:find('[/#;.,!?]') then tell('Enter a valid character name first.');return end
   if pinned then
    for i,v in ipairs(pins) do if v==name then table.remove(pins,i);break end end
   elseif #pins>=12 then tell('Remove a favourite first.');return
   else remember(pins,name,12) end
   db.addresses=pins;again()
  end,name)
 end
 add(rows,'Friends','Choose a character from your friends list.',function() if same() then self:MailFriends() end end)
 add(rows,'Clear recent names','Forget recent To entries for this session.',function() self.recentPost=nil;again() end)
 show('Mail addresses',rows,back)
end

local function when(snapshot)
 local at=snapshot and snapshot.at
 local now=read(time)
 if not snapshot or snapshot.partial or type(at)~='number' or not now or at>now then return 'Incomplete' end
 local age=now-at
 return age<60 and 'Just checked' or age<3600 and math.floor(age/60)..'m ago' or math.floor(age/3600)..'h ago'
end
local function itemName(id)
 return read(C_Item and C_Item.GetItemNameByID,id) or read(GetItemInfo,id) or ('Item '..id)
end
local function stockPage(title,rows,back,session,index)
 show(title,rows,back,index)
 if P.tool and P.tool.items==rows then P.tool.stockSession=session end
end
local function amountMenu(q,back,index)
 if not P.bankOpen or P.bankVisit~=q.visit then close();return end
 local rows={}
 local function change(label,delta)
  local slot=#rows+1
  add(rows,label,'Change the withdrawal amount. No items move yet.',function()
   q.n=math.min(q.count,math.max(1,q.n+delta));amountMenu(q,back,slot)
  end)
 end
 local heading=q.deposit and 'Deposit' or 'Withdraw'
 if not q.deposit then
  change('− 1',-1);change('+ 1',1);change('− 10',-10);change('+ 10',10)
  change('One',-q.count);change('Whole stack',q.count)
 end
 add(rows,'Review '..q.n..'   '..q.name,'Check the amount and direction before moving this stack.',function()
  local confirm={}
  local function cancel() amountMenu(q,back,#rows) end
  add(confirm,'Go back','Leave this item in place.',cancel)
  add(confirm,heading..' '..q.n,'One move only. Your bank must still be open.',function() P:MoveStock(q) end,
   (q.deposit and 'Bags to bank   ' or 'Bank to bags   ')..q.name..' x'..q.n)
  stockPage(heading..'   /   '..q.name,confirm,cancel,q)
 end)
 stockPage(heading..' '..q.n..' / '..q.count..'   '..q.name,rows,back,q,index)
end
function P:StockMenu(back,filter,deposits)
 if not available() or self.searchField and (self.searchField.label~='Bank search' or not self:SearchFieldReady()) then return end
 local visit=self.bankVisit or 0
 local rows,data={},{}
 local live=self.bankOpen and not self.bankStart and not self.bankDelay and not self.bankPickup and read(self.ReadPersonalBank,self)
 local bank=self:BankSnapshot()
 local items=bank and bank.items or {}
 local needle=type(filter)=='string' and filter:lower():match('^%s*(.-)%s*$') or ''
 local function again() self:StockMenu(back,filter,deposits) end
 local function include(id,n,src)
  if not items[id] or type(n)~='number' or n<=0 then return end
  local name=itemName(id)
  if needle~='' and not name:lower():find(needle,1,true) and tostring(id)~=needle then return end
  local loc=bank.locations and bank.locations[id]
  local slot=src or loc
  data[#data+1]={id=id,name=name,count=slot and slot.count or n,total=items[id],shown=n,
   visit=visit,bag=slot and slot.bag,slot=slot and slot.slot,deposit=deposits,
   where=src and ('Bag '..src.bag..' #'..src.slot) or loc and (loc.where..' #'..loc.slot..(loc.more and ' +' or '')) or 'Last saved'}
 end
 if live then
  add(rows,deposits and 'View bank' or 'Deposit matching items','Only stacks already found in your personal bank. Each move needs confirmation.',function() self:StockMenu(back,filter,not deposits) end)
 end
 if needle~='' then
  add(rows,'Show all','Remove the filter. Keep your original draft.',function() self:StockMenu(back,nil,deposits) end)
 elseif bank and safeText(self:GetText()) and not self.bagLinks then
  local value=self:GetText()
  add(rows,'Filter by draft','Use the unsent text as a name or item ID. Your draft stays here.',function()
   if self:GetText()==value then self:StockMenu(back,value,deposits) end
  end)
 end
 if deposits and live then
  for bag=0,math.min(NUM_BAG_SLOTS or 4,4) do
   local n=read(C_Container.GetContainerNumSlots,bag)
   if type(n)=='number' and n<=512 then
    for i=1,n do
     local v=read(C_Container.GetContainerItemInfo,bag,i)
     if not secret(v) and type(v)=='table' and not secret(v.itemID) and not secret(v.stackCount) and not secret(v.isLocked)
      and not v.isLocked and type(v.stackCount)=='number' and v.stackCount>1 then
      include(v.itemID,v.stackCount,{bag=bag,slot=i,count=v.stackCount})
     elseif not secret(v) and type(v)=='table' and not secret(v.itemID) and not secret(v.stackCount) and not secret(v.isLocked)
      and not v.isLocked and v.stackCount==1 and items[v.itemID] then
      local ok,_,_,_,_,_,_,_,stack=pcall(C_Item and C_Item.GetItemInfo or GetItemInfo,v.itemID)
      if ok and not secret(stack) and type(stack)=='number' and stack>1 then include(v.itemID,1,{bag=bag,slot=i,count=1}) end
     end
    end
   end
  end
 else
  for id,n in pairs(items) do if type(id)=='number' then include(id,n) end end
 end
 table.sort(data,function(a,b)
  if a.name~=b.name then return a.name<b.name end
  if a.bag~=b.bag then return (a.bag or 0)<(b.bag or 0) end
  return (a.slot or 0)<(b.slot or 0)
 end)
 for _,q in ipairs(data) do
  local action=not live and 'Visit your bank to move items.' or deposits and 'Review deposit' or 'Select quantity'
  add(rows,q.name..'   x'..q.shown,q.where..'   •   '..when(bank)..'   •   '..action,function()
   if live and q.slot and self.bankOpen and self.bankVisit==visit then
    q.n=q.deposit and q.count or 1;amountMenu(q,again)
   else tell('Open your personal bank and check the list again.') end
  end,'Bank '..q.total..'   •   '..q.name..'   •   '..q.where)
 end
 if #data==0 then add(rows,bank and 'No matches' or 'Visit your bank first','Open a personal bank to update this list.',back or close) end
 add(rows,'Refresh','Check current availability.',again)
 if bank and needle=='' and not self.searchField and self:GetText()=='' then
  add(rows,'Find an item','Type a name in an unsent draft. Open Bank items and choose Filter by draft.',function()
   close();tell('Type a name, then Edit > Bank items > Filter by draft. Leave it unsent.')
  end)
 end
 stockPage((deposits and live and 'Matching stacks' or 'Bank items')..'   /   '..#data..(live and '' or '   •   Saved'),rows,back,{visit=visit})
end

function P:RecoveryMenu()
 if not self.pendingOptions or not self.optionsFrame:IsShown() or InCombatLockdown() then return end
 local function release()
  if InCombatLockdown() or self:NativeMenuOpen() then return end
  self:UXLeave(function()
   self.uxAllowHide=true;self.optionsFrame:Hide()
   self:EndNumberAdjust();self:EndBankAssist();self:ReleaseUnusedControls()
   self.crossFollowup=true;self.checkCrossAt=GetTime()+.3
   self:Print('PadChat released its temporary controls. Saved shortcuts are unchanged.')
  end)
 end
 local paused=self.db.navPausedAfterBlock
 local state=self:ControllerStatus()
 local note=paused and 'WoW D-pad guides paused after a warning. Your normal PadChat controls are separate.' or
  (self.db.nativeNavOff and 'WoW D-pad guides are off.' or 'WoW D-pad guides are enabled.')
 self:UXDialog('Controller recovery',state..'\n'..note..'\n\n'..self:BlockSummary()..
  '\n\nRelease closes PadChat and clears its temporary buttons. Your shortcuts stay saved.',{
   {'Release',release},
   {'Last block',function() self:ShowBlockSteps(true) end},
   {'Reload UI',function() self:UXReload() end},
   {'Back',function() end}
  },4)
end
function P:DisplayChoices(initial)
 local a=self.pendingAppearance
 if not a then return end
 local function apply(size,text,opacity,compact)
  a.keyboardSize=size;a.size=text;a.opacity=opacity;a.compact=compact
  self:UXRefresh()
  self.voiceInfo:SetText('Display preset selected. Save to keep it or discard to revert.')
 end
 self:UXDialog('Display and wheels',
  'Couch uses 130% UI and larger text. Compact uses 90% UI and a small keypad. Both fit your screen.\n\n'..
  'PadChat effects   •   '..a.effects..'\nFull adds glints and a wheel pulse. Subtle softens movement. Off uses instant highlights.\n\n'..
  'Chat, Market and AddOns   •   '..(a.releaseWheel and 'Aim and release' or 'Aim and confirm')..
  '\n'..(a.releaseWheel and 'Point the right stick and let it centre to choose.' or 'Point the right stick, then press Cross / A to choose.')..' The D-pad always uses Cross / A. Selecting a channel never sends a message.',{
   {'Couch',function() apply(1.3,24,.98,false) end},
   {'Compact',function() apply(.9,16,.80,true) end},
   {'Wheel mode',function() a.releaseWheel=not a.releaseWheel;self:UXRefresh();self:DisplayChoices() end},
   {'Effects',function()
    a.effects=({Full='Subtle',Subtle='Off',Off='Full'})[a.effects] or 'Full'
    self:UXRefresh();self:DisplayChoices(4)
   end},
   {'Done',function() end}
  },initial or 5)
end
-- Only collect terms on request, never from message contents. The original
-- hints dialog previews the exact list and applies only on explicit save.
function P:LocalVoiceHints(packs)
 local choices={}
 for i,v in ipairs(packs) do choices[i]=v end
 local function pack(label,collect)
  local text,seen='',{}
  local function addTerm(s)
   if not plain(s,60) or s:find(',',1,true) or not self:ValidVoiceWords(s) or seen[s:lower()] then return end
   local t=text=='' and s or text..', '..s
   local used,total=self:HintBudget(t)
   if used==total and total<=20 then text=t;seen[s:lower()]=true end
  end
  collect(addTerm)
  if text~='' then choices[#choices+1]={label=label,value=text} end
 end
 pack('My location',function(term)
  term(read(GetSubZoneText));term(read(GetRealZoneText));term(read(GetZoneText));term(read(GetBindLocation))
 end)
 pack('My group names',function(term)
  term(read(UnitName,'player'))
  for i=1,4 do term(read(UnitName,'party'..i)) end
  if read(IsInRaid) then for i=1,40 do term(read(UnitName,'raid'..i)) end end
 end)
 pack('My action bar spells',function(term)
  if type(GetActionInfo)~='function' then return end
  for i=1,120 do
   local ok,kind,id=pcall(GetActionInfo,i)
   if ok and not secret(kind) and kind=='spell' and not secret(id) and type(id)=='number' then
    term(read(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id))
   end
  end
 end)
 return choices
end
