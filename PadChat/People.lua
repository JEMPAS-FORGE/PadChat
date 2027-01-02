-- Friend, group, player and whisper pickers. Keep destinations separate from drafts.
local _,P=...
local toolsModule=P.toolModules.tools
local near=toolsModule.near
local safe,entry,short=toolsModule.safe,toolsModule.entry,toolsModule.short

-- A snapshot keeps selection stable while WoW reorders the friends list.
-- Recheck the selected identity at confirmation, never whisper by list index.
local function friendCount(fn)
 if type(fn)~='function' then return 0 end
 local ok,n=pcall(fn)
 if not ok or issecretvalue and issecretvalue(n) or type(n)~='number' or n<1 or n>10000 or n%1~=0 then return 0 end
 return n
end
local function characterAt(i)
 local f=C_FriendList.GetFriendInfoByIndex(i)
 if f and f.connected and safe(f.name) and #f.name<=100 and not f.name:find('[/;]') then return f.name end
end
local function stillConnected(name)
 for i=1,friendCount(C_FriendList and C_FriendList.GetNumFriends) do
  local ok,current=pcall(characterAt,i)
  if ok and current==name then return true end
 end
end
local function accountAt(i)
 local f=C_BattleNet.GetFriendAccountInfo(i)
 if not f or not safe(f.battleTag) then return end
 local who=P:RememberBNetRecipient(f.bnetAccountID)
 if not who or who.tag~=f.battleTag then return end
 local g=f.gameAccountInfo
 local online=g and g.isOnline and not g.isAppearOffline and not f.appearOffline
 local character=online and g.clientProgram==(BNET_CLIENT_WOW or 'WoW') and safe(g.characterName) and g.characterName
 if character and safe(g.realmName) then character=character..' - '..g.realmName end
 return who,online,character,f.appearOffline or g and (g.isAppearOffline or g.isOnline==false)
end
local function sameFriend(id,tag)
 local function match(i)
  local f=C_BattleNet.GetFriendAccountInfo(i)
  return f and f.bnetAccountID==id and f.battleTag==tag
 end
 for i=1,friendCount(BNGetNumFriends) do
  local ok,found=pcall(match,i)
  if ok and found then return true end
 end
end
function P:FriendWhispers(accountsOnly,back,recentOnly)
 if not self.open or self.searchField or self.inviteReady or self.invitePicking or self.tvActionFailed or InCombatLockdown() then return end
 local list,seen={},{}
 local favorites=self:Studio().favorites or {}
 local title=recentOnly and 'Recent friends' or accountsOnly and 'Battle.net whispers' or 'Whisper a friend'
 local function add(key,name,label,rank,run,generation)
  if seen[key] then return end
  if recentOnly then
   local position
   for i,v in ipairs(self.friendHistory or {}) do
    if v.key==key and v.generation==generation then position=i;break end
   end
   if not position then
    for i,v in ipairs(self.voiceRecentWhispers or {}) do
     if generation and v.id and v.generation==generation and v.name==name and key=='b'..v.id
       or not generation and v.kind=='WHISPER' and key=='w'..P.Normalize(v.name) then position=i+10;break end
    end
   end
   if not position then return end
   rank=position
  end
  seen[key]=true
  -- Never persist session-scoped Battle.net IDs. Resolve tag and ID again at whisper time.
  local pinKey=generation and 'tag:'..P.Normalize(name) or 'wow:'..P.Normalize(name)
  local pinned=favorites[pinKey]==true
  local row={label=(pinned and '*  ' or '')..label,sort=P.Normalize(name),rank=rank,run=run,
   friendKey=pinKey,pinned=pinned}
  row.pinFriend=function()
   if not pinned then
    local n=0;for _ in pairs(favorites) do n=n+1 end
    if n>=20 then self:VoiceChannelNotice('20 favourites saved. Unpin one first.');return end
   end
   favorites[pinKey]=not pinned or nil
   self:Studio().favorites=favorites
   self.lastFriend=self.lastFriend or {};self.lastFriend[title]=pinKey
   self:FriendWhispers(accountsOnly,back,recentOnly)
  end
  row.friendInfo=generation and ('Battle.net   /   '..label:gsub('^B%.net  %-  ','')) or ('WoW character   /   '..name)
  list[#list+1]=row
 end
 local function retry(message)
  self:FriendWhispers(accountsOnly,back,recentOnly)
  if self.tool then self.keyboardHint:SetText(message) end
 end
 local wowCount=not accountsOnly and friendCount(C_FriendList and C_FriendList.GetNumFriends) or 0
 for i=1,wowCount do
  local ok,name=pcall(characterAt,i)
  if ok and name then
   add('w'..P.Normalize(name),name,'WoW  -  '..name,1,function()
    if not stillConnected(name) then retry('That character is no longer online. Choose another friend.');return end
    self:ChooseRoute('WHISPER',name)
   end)
  end
 end
 for i=1,friendCount(BNGetNumFriends) do
  local ok,who,online,character,offline=pcall(accountAt,i)
  if ok and who then
   local id,g=who.id,who.generation
   local suffix=character and ('  ('..character..')') or offline and '  (offline)' or ''
   local label=accountsOnly and who.tag..suffix or 'B.net  -  '..who.tag..suffix
   add('b'..id,who.tag,label,online and 1 or offline and 3 or 2,function()
    if self.bagLinks then self.keyboardHint:SetText('Remove linked items first or choose a WoW character.');return end
    if not sameFriend(id,who.tag) or not self:BNetVoiceRoute(id,g) then retry('Battle.net friend changed. Please choose again.');return end
    self:ChooseRoute('BN_WHISPER',id,nil,nil,g)
   end,g)
  end
 end
 table.sort(list,function(a,b)
  if not recentOnly and a.pinned~=b.pinned then return a.pinned end
  if a.rank~=b.rank then return a.rank<b.rank end
  if a.sort~=b.sort then return a.sort<b.sort end
  return a.label<b.label
 end)
 if #list==0 and not recentOnly then
  local label=accountsOnly and 'No BattleTags available  -  Refresh' or 'No friends available  -  Refresh'
  list[1]=entry(label,function() self:FriendWhispers(accountsOnly,back) end)
 end
 if recentOnly then
  list[#list+1]=entry('All friends',function() self:FriendWhispers(false,back) end)
 end
 local initial
 for i,row in ipairs(list) do
  if row.friendKey and self.lastFriend and row.friendKey==self.lastFriend[title] then initial=i;break end
 end
 self:Tools(title,list,false,back,nil,nil,nil,initial)
end

-- Forever's Browse list stores selection in a tree node. Read the native
-- selection without moving the cursor, opening a menu or requesting a search.
local function finderPanel()
 local function visible(panel)
  return panel and panel.IsVisible and not (panel.IsForbidden and panel:IsForbidden()) and panel:IsVisible()
 end
 if visible(LFGBrowseFrame) then return LFGBrowseFrame end
 local panel=LFGListFrame and LFGListFrame.SearchPanel
 if visible(panel) then return panel end
end
function P:FinderVisible()
 local ok,panel=pcall(finderPanel)
 return ok and panel~=nil
end
local function selectedListing(panel)
 if panel.searching or panel.searchFailed then return end
 if panel~=LFGBrowseFrame then return panel.selectedResult end
 local selection=panel.selectionBehavior
 if not selection or not selection:HasSelection() then return end
 local node=selection:GetSelectedElementData()[1]
 return node and node.data and node.data.resultID
end
local function listingName(id)
 if issecretvalue and issecretvalue(id) or type(id)~='number' or id<=0 then return end
 local result=C_LFGList.GetSearchResultInfo(id)
 if not result or result.isDelisted or result.hasSelf or result.searchResultID and result.searchResultID~=id then return end
 local name=result.leaderName
 if safe(name) and #name<=100 and not name:find('[/;]') then return name end
end
local function selectedLeader()
 local panel=finderPanel()
 if not panel then return end
 local id=selectedListing(panel)
 if id then return listingName(id),id,panel end
end
local function stillListed(panel,id,name,selected)
 if finderPanel()~=panel or panel.searching or panel.searchFailed or listingName(id)~=name then return false end
 local current=selectedListing(panel)
 if selected or current then return current==id end
 for _,result in ipairs(panel.results or {}) do if result==id then return true end end
 return false
end
function P:FinderTarget()
 local ok,name=pcall(selectedLeader)
 if ok and name then return short(name,32) end
end
function P:LeaderWhisper()
 if not self.open or self.searchField or self.inviteReady or self.auctionOpen then return end
 local list,seen={},{}
 local function read()
  local panel=finderPanel()
  if not panel or panel.searching or panel.searchFailed then return end
  local selected=selectedListing(panel)
  local function add(id)
   local ok,name=pcall(listingName,id)
   if not ok or not name or seen[name] then return end
   seen[name]=true
   list[#list+1]=entry(name,function()
    local checked,valid=pcall(stillListed,panel,id,name,selected)
    if not checked or not valid then
     self:LeaderWhisper()
     self.keyboardHint:SetText('Listing changed. Check the leader and choose again.')
     return
    end
    if self:GetText():match('^%s*/') then
     self.keyboardHint:SetText('Clear the slash command before choosing a leader.')
     return
    end
    if self:ChooseRoute('WHISPER',name) then
     self.leaderDraft={route=self:VoiceDestination(),check=function() return stillListed(panel,id,name,selected) end}
     if self:GetText()=='' then self.keyboardHint:SetText('Edit > Quick replies > Group Finder for introductions.') end
    end
   end)
  end
  -- Never substitute a different listing for a selected but hidden leader.
  if selected then add(selected);return true end
  for _,id in ipairs(panel.results or {}) do add(id) end
 end
 local ok,selected=pcall(read)
 if not ok or #list==0 then
  list={entry('Refresh leaders',function() self:LeaderWhisper() end)}
  list[1].hint=selected and 'Leader name unavailable. Check the listing and refresh.'
   or 'Select a group in Group Finder, then refresh here.'
 end
 self:Tools('Whisper group leader',list)
end
-- Keep unfinished conversations first, newest first within each group.
-- The wheel count and list share availability and channel identity checks.
local function conversationRows(self,seen)
 local rows,count={},0
 local held=self.heldInboxDraft
 if held then
  local row
  row=entry('Earlier draft   -   Check destination',function()
   if self.tool and self.tool.items[self.tool.index]==row then self:ResumeInboxDraft(held) end
  end)
  row.editHint='Restore the earlier draft without sending. Check the destination before using it.'
  rows[1]=row;count=1
 end
 for _,record in ipairs(self.conversations or {}) do
  local v=record.channel
  local mode=v.chatType=='REPLY' and v.replyType or v.chatType
  local tag=mode..tostring(v.target)
  local function valid()
   if mode=='BN_WHISPER' then return self:BNetVoiceRoute(v.target,v.bnGeneration) end
   if mode=='CHANNEL' then
    local e=self:VoiceChannelEntry(v.target)
    return e and not e.disabled and e.name==v.channelName
   end
   return true
  end
  if not seen[tag] and safe(record.label) and valid() then
   seen[tag]=true
   local row=entry((record.model and 'Draft   -   ' or '')..record.label,function()
    if not valid() then self:VoiceChannelNotice('Conversation changed. Choose again.');self:CloseTools();return end
    self:ChooseRoute(v.chatType,v.target,v.replyType,nil,v.bnGeneration)
   end)
   if record.model then
    count=count+1;row.resume=true;row.recipient=record.label;table.insert(rows,count,row)
   else rows[#rows+1]=row end
  end
 end
 return rows,count
end
function P:ConfirmChatRecipient(name)
 local function cancel() self:Close() end
 local record=self.recentTell
 local function accept()
  if self.recentTell~=record or self:RecentTell(60)~=name or GetCurrentKeyBoardFocus() or self:TradeActive() or self.auctionOpen then
   cancel();self:VoiceChannelNotice('Choose the player in chat again. Nothing sent.');return
  end
  if self:ChooseRoute('WHISPER',name) then self.recentTell=nil;return true end
 end
 local rows={entry('Whisper '..name,accept),entry('Cancel',cancel)}
 -- Voice is an explicit choice of the highlighted name, never of Cancel
 -- or of a more recent whisper. It can only start an editable draft.
 rows.voiceTell=function()
  if self.tool and self.tool.items==rows and self.tool.index==1 and not self.topKey and not self.tool.review
   and self.recentTell==record and self:RecentTell(60)==name and not self.bagLinks and not self.model.fix
   and not self:GetText():match('^%s*/') and accept() then
   local expected='/w '..name:gsub(' ','-')
   if self:VoiceDestination()==expected then return expected end
  end
  return nil,'Select the whisper recipient before dictating.'
 end
 self:Tools('Confirm whisper',rows,false,cancel)
end
-- Never use a moving unit token as a whisper destination. Resolve the
-- name, then require the same character when a roster row is selected.
local function person(unit)
 if not UnitFullName or not UnitGUID or not UnitIsPlayer or not UnitIsPlayer(unit)
  or UnitIsUnit and UnitIsUnit(unit,'player') then return end
 local name,realm=UnitFullName(unit)
 local guid=UnitGUID(unit)
 if not safe(name) or not safe(guid) or issecretvalue and issecretvalue(realm) then return end
 if realm and realm~='' then
  if not safe(realm) then return end
  name=name..'-'..realm:gsub(' ','')
 end
 if name:find('[/;]') or #name>100 then return end
 return name,guid
end
function P:PlayerTarget()
 if InCombatLockdown() or not UnitIsUnit then return end
 local ok,name,guid=pcall(person,'target')
 if ok and name then return {name=name,guid=guid} end
end
function P:TargetActions()
 local who=self.targetAtOpen
 local rows={}
 local function valid()
  local now=self:PlayerTarget()
  return who and now and now.guid==who.guid and now.name==who.name and self.open
   and not self:TradeActive() and not self.searchField and not self.bagLinks and self:GetText()=='' and not self.inviteReady
 end
 local function changed()
  self.targetAtOpen=nil;self:CloseTools()
  self:VoiceChannelNotice('Target changed. Reopen PadChat to check the name.')
 end
 if not valid() then return changed() end
 local function action(label,hint,run)
  local row=entry(label,function()
   if not self.tool or self.tool.items~=rows then return end
   if not valid() then return changed() end
   self:CloseTools();run()
  end)
  row.editHint=hint;rows[#rows+1]=row
 end
 action('Whisper','Write a private message to '..who.name..'.',function() self:ChooseRoute('WHISPER',who.name) end)
 action('Invite to group','Review the invite, then use Send.',function()
  if not self:ConfirmInviteTarget(who.name) then self:VoiceChannelNotice('Invite unavailable. Check your target.') end
 end)
 action('Link an item','Choose gear or a bag item for a whisper to '..who.name..'.',function()
  if self:ChooseRoute('WHISPER',who.name) then self:BagItemMenu() end
 end)
 action('Quick messages','Choose a saved phrase for a whisper to '..who.name..'.',function()
  if self:ChooseRoute('WHISPER',who.name) then self:QuickMenu(false) end
 end)
 self:Tools(who.name,rows)
end
function P:ReadWhispers(back)
 local route=self.displayRoute
 local lines=self.IncomingLines and self:IncomingLines(route)
 if not lines then self:VoiceChannelNotice('No recent whispers here.');return end
 local list={}
 for i,line in ipairs(lines) do
  local row=entry(i==1 and 'Latest' or i==2 and 'Previous' or 'Earlier',function() self:CloseTools() end)
  row.incoming=line
  row.editHint='Choose to return to your draft. Nothing is sent.'
  list[i]=row
 end
 if self.InboxMenu then
  self:ReadInboxRoute(route)
  list[#list+1]=entry('Full conversation',function() self:ReadInboxRoute(route,true) end)
 end
 self:Tools('Received this session',list,false,back)
end
function P:RememberTrader()
 self.lastTrader=nil
 local ok,name=pcall(person,'NPC')
 if ok and name then self.lastTrader={name=name} end
end
function P:LastTrader()
 local t=self.lastTrader
 if t and t.untilTime and t.untilTime>GetTime() and not self:TradeActive() then return t end
end
-- Native role and subgroup data are optional. Never drop a valid player
-- just because this client has no role information.
local function groupDetails(row,unit,index)
 if index and GetRaidRosterInfo then
  local _,_,group=GetRaidRosterInfo(index)
  if not (issecretvalue and issecretvalue(group)) and type(group)=='number' and group>=1 and group<=8 then
   row.subgroup='Group '..group
  end
 end
 if UnitGroupRolesAssigned then
  local role=UnitGroupRolesAssigned(unit)
  if not (issecretvalue and issecretvalue(role)) then
   row.role=({TANK='Tank',HEALER='Healer',DAMAGER='Damage'})[role]
  end
 end
end
function P:GroupChat(back)
 if not self.open or self.searchField or self:TradeActive() then return end
 if not IsInGroup() then self:CloseTools();self:VoiceChannelNotice('You have left the group.');return end
 local raid=IsInRaid()
 local list={}
 local function channel(label,kind)
  list[#list+1]=entry(label,function() self:ChooseRoute(kind) end)
 end
 if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then channel('Instance group','INSTANCE_CHAT') end
 if raid then channel('Raid','RAID') end
 channel(raid and 'Party (your subgroup)' or 'Party','PARTY')
 local first=#list+1
 local function member(unit,index)
  local name,guid=person(unit)
  if not name then return end
  local leader=UnitIsGroupLeader and UnitIsGroupLeader(unit)
  local row=entry((leader and 'Leader - ' or '')..name,function()
   local ok,now,id=pcall(person,unit)
   if not ok or now~=name or id~=guid or not IsInGroup() or (leader and not UnitIsGroupLeader(unit)) then
    self:VoiceChannelNotice('Group changed. Choose a player again.')
    return self:GroupChat(back)
   end
   self:ChooseRoute('WHISPER',name)
  end)
  row.person=true
  pcall(groupDetails,row,unit,raid and index)
  row.detail=table.concat({row.subgroup or row.role,row.subgroup and row.role or nil},'  /  ')
  table.insert(list,leader and first or #list+1,row)
 end
 local total=GetNumGroupMembers and GetNumGroupMembers() or 0
 for i=1,math.min(raid and 40 or 4,total-(raid and 0 or 1)) do pcall(member,(raid and 'raid' or 'party')..i,i) end
 self:Tools('Group chat',list,false,back)
end
-- Store only public speaker names for a short, session-only picker.
-- Neither message bodies nor a history of people in range belong in SavedVariables.
do
 local function validName(s)
  if not P.PlayerText(s,100) then return false end
  if s:match('^[%a\128-\255]+$') or s:match('^[%a\128-\255]+%-[%a\128-\255][%a\128-\255%-\']*$') then return true end
  return RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()
   and s:match('^[%a\128-\255]+ [%a\128-\255]+$')
 end
 P.ValidCharacterName=validName
 function P:NoteSpeaker(name,source)
  if not validName(name) or self.conflictingAddon then return end
  local mine,realm
  if UnitFullName then mine,realm=UnitFullName('player') elseif UnitName then mine=UnitName('player') end
  if safe(mine) and (name==mine or safe(realm) and name==mine..'-'..realm:gsub(' ','')) then return end
  local list=self.speakers or {}
  self.speakers=list
  local now=GetTime()
  for i=#list,1,-1 do
   if list[i].name==name or now>=list[i].untilTime then table.remove(list,i) end
  end
  table.insert(list,1,{name=name,source=source,untilTime=now+300})
  list[21]=nil
 end
 function P:WhisperTarget(who)
  if not self.open or self.searchField or self.tool or self:GetText()~='' or self.bagLinks or self.inviteReady
   or self:TradeActive() or self.auctionOpen or self:NativeMenuOpen() or GetCurrentKeyBoardFocus()
   or not self:ControllerInputStable() or self:StudioModal() or InCombatLockdown() then return end
  local current=self:PlayerTarget()
  if not who or not current or who.guid~=current.guid or who.name~=current.name then
   self.targetAtOpen=current
   self:Refresh()
   self:VoiceChannelNotice('Target changed. Check the new name before choosing.')
   return
  end
  self:ChooseRoute('WHISPER',who.name)
 end
 local function key(s)
  return (P.Normalize(s):gsub('[ %-]',''))
 end
 -- Keep the original name on every row and every route. These aliases
 -- let an English keyboard or transcript find a Latin spelling without
 -- the accents. Exact spelling wins, and a suggestion still needs review.
 local accents={}
 for plain,variants in pairs({
  a='ÀÁÂÃÄÅĀĂĄàáâãäåāăą',ae='Ææ',c='ÇĆČçćč',d='ÐĎĐðďđ',
  e='ÈÉÊËĒĖĘĚèéêëēėęě',g='Ğğ',i='ÌÍÎÏĪĮİìíîïīįı',l='ŁĽłľ',n='ÑŃŇñńň',
  o='ÒÓÔÕÖØŌŐòóôõöøōő',oe='Œœ',r='ŘŔřŕ',s='ŚŠŞśšş',ss='ß',t='ŤŢťţ',
  u='ÙÚÛÜŪŮŰùúûüūůű',y='ÝŸýÿ',z='ŹŻŽźżž',
 }) do
  for c in variants:gmatch('[\194-\223][\128-\191]') do accents[c]=plain end
 end
 local function folded(s)
  return (s:gsub('[\194-\223][\128-\191]',accents))
 end
 local function choiceLabel(name)
  -- Preserve the realm suffix when two names have the same long prefix.
  if #name<=23 then return name end
  local tail=name:sub(-6):gsub('^[\128-\191]+','')
  return short(name,16)..tail
 end
 -- Optional spelling help in a chat draft. Never pick a destination, export
 -- a roster to the voice companion or turn the name into an invite.
 function P:SpokenPlayerName(phrase)
  if InCombatLockdown() or self.db.voiceOptions.autoHints==false or #phrase<5 or #phrase>40
   or not (phrase:match('^%a+$') or phrase:match('^%a+ %a+$')) then return end
  local joined=phrase:find(' ',1,true)
  local query=folded(key(phrase))
  local chosen,result,ambiguous
  local function consider(name)
   if ambiguous or not validName(name) then return end
   local first=name:match('^([%a\128-\255]+)%-') or name
   local spelling=key(first)
   local candidate=folded(spelling)
   if spelling==query and not joined then ambiguous=true;return end
   if candidate==query or not joined and near(query,candidate) then
    if chosen and chosen~=name then ambiguous=true;return end
    chosen,result=name,first
   end
  end
  local now=GetTime()
  for _,speaker in ipairs(self.speakers or {}) do
   if now<speaker.untilTime then consider(speaker.name) end
  end
  if UnitIsUnit and not ambiguous then
   for i=0,4 do
    local ok,name=pcall(person,i==0 and 'target' or 'party'..i)
    if ok and name then consider(name) end
   end
  end
  if not ambiguous and result and P.Normalize(result)~=phrase then return result end
 end
 -- Search with a separate model. A name is never chat text or an executable
 -- slash command, even if the player switches devices or closes the keyboard.
 function P:FindWhisperPlayer(rows)
  if not self.open or self.searchField or self.bagLinks or self.inviteReady or self.voiceDraft or self.voiceCapture
   or self.tvActionFailed or self.auctionOpen or self:TradeActive() or self:StudioModal() or InCombatLockdown()
   or GetCurrentKeyBoardFocus() or not self.tool or self.tool.items~=rows then return end
  local names={}
  for _,row in ipairs(rows) do
   if row.whisperName and validName(row.whisperName) then names[#names+1]=row.whisperName end
  end
  local m=self:NewModel('')
  m.search=true;m.maxBytes=100
  self.searchField={nameSearch=names,label='Whisper  /  Find player',chatModel=self.model,input=m}
  self.model=m
  self:CloseTools()
 end
 function P:WhisperMatches(field,text)
  if field.last==text then return field.choices end
  local q=key(text)
  local choices={}
  if text=='' or q~='' and text:match('^[%a\128-\255%- \']+$') then
   -- Rank the original names. Never correct a typed destination in place.
   -- Keep roster/recency order within each rank and retain the full realm.
   local buckets={{},{},{},{},{},{},{}}
   local simple=folded(q)
   for _,name in ipairs(field.nameSearch) do
    if validName(name) then
     local full=key(name)
     local first,other=name:match('^([^ %-]+)[ %-](.+)$')
     local character=first and key(first) or full
     local realm=other and key(other)
     local rank
     if q=='' or full==q then rank=1
     elseif character==q then rank=2
     elseif folded(full)==simple or folded(character)==simple then rank=3
     elseif full:sub(1,#q)==q then rank=4
     elseif realm and realm:sub(1,#q)==q then rank=5
     elseif folded(full):sub(1,#simple)==simple or realm and folded(realm):sub(1,#simple)==simple then rank=6
     elseif #q>=4 and (near(q,character) or first and near(q,full)) then rank=7 end
     if rank then
      local bucket=buckets[rank]
      if #bucket<3 then bucket[#bucket+1]=name end
      if #buckets[1]==3 then break end
     end
    end
   end
   for rank,bucket in ipairs(buckets) do
    for _,name in ipairs(bucket) do
     if #choices>=3 then break end
     choices[#choices+1]={label=choiceLabel(name),action='whisperMatch',name=name,similar=rank==3 or rank>=6}
    end
   end
  end
  field.last=text;field.choices=choices
  return choices
 end
 function P:ExitWhisperSearch(field,name)
  if not field or self.searchField~=field or not field.nameSearch or field.input~=self.model or not self.open then return end
  self:EndPhysicalTyping()
  self.searchField=nil;self.model=field.chatModel
  self:CloseTools()
  if name then self:ChooseRoute('WHISPER',name)
  else self:Recipients('Whisper') end
 end
 function P:ReviewWhisperName(name)
  local field=self.searchField
  if not field or not field.nameSearch or self.tool or not self:SearchFieldReady() or self:StudioModal()
   or self.voiceCapture or self.tvActionFailed or not self.open then return end
  local original=self:GetText()
  name=name or original:match('^ *(.-) *$')
  if not validName(name) or #name<2 then
   self:VoiceChannelNotice('Choose a name or type the full character name.');return
  end
  local rows={}
  rows[1]=entry('Whisper '..name,function()
   if self.tool and self.tool.items==rows and self.searchField==field and self:GetText()==original
    and self:SearchFieldReady() and not self.tvActionFailed and not self:StudioModal() then
    self:ExitWhisperSearch(field,name)
   end
  end)
  rows[2]=entry('Edit name',function() self:CloseTools() end)
  self:Tools('Check player',rows)
 end
end
function P:Recipients(kind,back)
 local list,seen={},{}
 local function add(label,name,reply,valid,generation)
  if not safe(label) or not name then return end
  local tag=reply..tostring(name)
  if kind=='Whisper' then tag=P.Normalize(tag):gsub(' ','-') end
  if seen[tag] then return end
  seen[tag]=true
  list[#list+1]=entry(label,function()
   if not self.tool or self.tool.items~=list then return end
   if valid and not valid() then self:VoiceChannelNotice('Selection changed. Choose again.');self:CloseTools();return end
   self:ChooseRoute('REPLY',name,reply,nil,generation)
  end)
  if kind=='Whisper' then list[#list].whisperName=name end
 end
 if kind=='Whisper' then
  local clicked=self:RecentTell(60)
  if clicked then add('From chat - '..clicked,clicked,'WHISPER',function() return self:RecentTell(60)==clicked end) end
  local trader=self:LastTrader()
  if trader then add('Last trade - '..trader.name,trader.name,'WHISPER',function() return self:LastTrader()==trader end) end
  local ok,name,id,panel=pcall(selectedLeader)
  if ok and name then
   add('Group leader - '..name,name,'WHISPER',function()
    local valid,match=pcall(stillListed,panel,id,name,true)
    return valid and match
   end)
  elseif self:FinderVisible() then
   list[#list+1]=entry('Group leaders',function() self:LeaderWhisper() end)
  end
  local target=self:PlayerTarget()
  if target then
   add('Target - '..target.name,target.name,'WHISPER',function()
    local current=self:PlayerTarget()
    return current and current.guid==target.guid and current.name==target.name
   end)
  end
  list[#list+1]=entry('Find player',function() self:FindWhisperPlayer(list) end)
  for _,who in ipairs(self.speakers or {}) do
   if GetTime()<who.untilTime then
    add(who.source..' - '..who.name,who.name,'WHISPER',function() return GetTime()<who.untilTime end)
   end
  end
  local valid,roster=pcall(self.InviteRoster,self)
  if valid and type(roster)=='table' then for _,v in ipairs(roster) do if not v.accountID and not v.reason and safe(v.name) then add(v.name,v.name,'WHISPER') end end end
  local draft=self:GetText()
  local fullName=RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() and draft:match('^[%a\128-\255]+ [%a\128-\255]+$')
  if #draft<=64 and (fullName or draft:match('^[%a\128-\255]+%-?[%a\128-\255]*$')) then
   list[#list+1]=entry('Use typed name - '..draft,function()
    if self:GetText()==draft then self:ChooseRoute('WHISPER',draft,nil,true) end
   end)
  end
 elseif kind=='Battle.net' then
  return self:FriendWhispers(true,function() self:Wheel() end)
 end
 if kind=='Recent' then
  local saved=conversationRows(self,seen)
  for _,row in ipairs(saved) do list[#list+1]=row end
  for _,r in ipairs(self:VoiceReplyChoices()) do
   local check
   if r.replyType=='BN_WHISPER' then
    local id,g=r.target,r.bnGeneration
    if g then check=function() return self:BNetVoiceRoute(id,g) end end
   end
   if r.replyType~='BN_WHISPER' or check then add(r.label,r.target,r.replyType,check,r.bnGeneration) end
  end
 end
 if kind=='Recent' and #list==0 then
  list[1]=entry('Choose a channel',function() self:Wheel(back) end)
  list[1].firstChat=true
 end
 self:Tools(kind,list,false,function() self:Wheel(back) end)
end
function P:Wheel(back)
 if self.searchField then return end
 local list={}
 for _,v in ipairs({{'Say','SAY'},{'Party','PARTY'},{'Guild','GUILD'},{'Raid','RAID'},{'Trade','CHANNEL'},{'Whisper'},{'Battle.net'}}) do
  local label,kind=v[1],v[2]
  if kind=='PARTY' and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then label='Group' end
  list[#list+1]=entry(label,function()
   if label=='Group' then self:GroupChat(function() self:Wheel(back) end)
   elseif not kind then self:Recipients(label)
   elseif kind=='CHANNEL' then
    local id=self:QuickTradeChannel()
    if not id then self:VoiceChannelNotice('Trade is unavailable here.');return end
    self:ChooseRoute(kind,id)
   else self:ChooseRoute(kind) end
  end)
 end
 local sender=self:WheelSender()
 local reply=entry('Reply',function()
  if not self.tool or self.tool.items~=list or self.controllerHandoff or GetCurrentKeyBoardFocus() then return end
  if not sender then self:VoiceChannelNotice('No whisper to reply to. Check Inbox.');return end
  self:ReplyToThread(sender)
 end)
 reply.reply=true;reply.sender=sender and sender.name
 list[8]=reply
 local _,count=conversationRows(self,{})
 list.chatWheel=true
 list.planShortcut=self.WorldShoppingList and not self.auctionOpen and not self.bankOpen
  and not self.model.fix and not self.inviteReady and not self.bagLinks
 list.recentCount=count
 list.recentLabel=count>0 and 'Recent ('..count..')' or 'Recent'
 self:Tools('Choose a destination',list,true,back)
end
function P:QuickMenu(save,parent)
 if self.searchField then return end
 local entries={}
 for i=1,6 do
  local text=self:QuickText(i)
  entries[#entries+1]=entry(i..'   '..text,function()
   if save then
    local draft=self:GetText()
    if not safe(draft) or not draft:match('%S') or draft:match('^%s*/') then self:VoiceChannelNotice('Draft a short plain message first.');return end
    self:Studio().quick[i]=draft;self:VoiceChannelNotice('Saved phrase '..i..'.');self:CloseTools()
   else self:CloseTools();self:Edit('insert',text) end
  end)
 end
 if not save then
  local function back() self:QuickMenu(false,parent) end
  if self.PhraseGroups then
   entries[11]=entry('Quick replies',function() self:PhraseGroups(back) end)
   entries[12]=entry('Inbox  ('..self:UnreadCount()..')',function() self:InboxMenu(back) end)
  end
  entries[9]=entry('Recent messages',function() self:HistoryMenu(back) end)
  entries[10]=entry('Recent friends',function() self:FriendWhispers(false,back,true) end)
  entries[7]=entry('Save draft to a slot',function() self:QuickMenu(true,parent) end)
  entries[8]=entry('Restore defaults...',function()
   self:Tools('Replace all six saved phrases?',{entry('Keep phrases',function() self:QuickMenu(false,parent) end),entry('Restore defaults',function() self:Studio().quick={};self:QuickMenu(false,parent) end)})
  end)
 end
 self:Tools(save and 'Replace a slot with your current draft' or 'Quick messages',entries,false,save and function() self:QuickMenu(false,parent) end or parent,nil,nil,nil,not save and self.quickIndex or 1)
end
