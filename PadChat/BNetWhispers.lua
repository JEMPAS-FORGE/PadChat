local _,P=...
-- Account IDs are not character names or game-account IDs. Keep only recipient
-- identities in memory, and pin a generation so recycled IDs cannot reroute text.
local function secret(v)
 return issecretvalue and issecretvalue(v)
end
local function validID(v)
 return not secret(v) and type(v)=='number' and v>=1 and v<=2147483647 and v%1==0
end
local function visible(value)
 return not secret(value) and type(value)=='string' and value~='' and #value<=160 and not value:find('[%c/|;]')
end
-- Read only the account fields needed for the requested lookup. A partial
-- or restricted API row must not select an unrelated whisper recipient.
local function readIdentity(fn,index,needName)
 local info=fn(index)
 if secret(info) or type(info)~='table' then return end
 local id,tag=info.bnetAccountID,info.battleTag
 if not validID(id) or not visible(tag) then return end
 if needName then
  local name=info.accountName
  if secret(name) or name~=nil and type(name)~='string' then return end
  return id,tag,name
 end
 return id,tag
end
local function account(id,expectedName)
 if not validID(id) then return end
 if not C_BattleNet or type(C_BattleNet.GetAccountInfoByID)~='function' then return end
 local ok,actual,tag,name=pcall(readIdentity,C_BattleNet.GetAccountInfoByID,id,expectedName)
 if ok and actual==id and (not expectedName or expectedName==name) then return tag end
end
function P:RememberBNetRecipient(id,expectedTag,expectedName)
 local tag=account(id,expectedName)
 if not tag or expectedTag and tag~=expectedTag then return end
 self.bnRecipients=self.bnRecipients or {}
 local entry=self.bnRecipients[id]
 if not entry or entry.tag~=tag then
  self.bnRecipientGeneration=(self.bnRecipientGeneration or 0)+1
  entry={id=id,tag=tag,generation=self.bnRecipientGeneration};self.bnRecipients[id]=entry
 end
 return entry
end
function P:FindBNetRecipient(name)
 if secret(name) then return end
 if type(name)=='number' then return self:RememberBNetRecipient(name) end
 if not visible(name) or type(BNGetNumFriends)~='function' or not C_BattleNet or type(C_BattleNet.GetFriendAccountInfo)~='function' then return end
 local ok,count=pcall(BNGetNumFriends)
 if not ok or secret(count) or type(count)~='number' or count<1 or count>10000 or count%1~=0 then return end
 -- A missing friend can hide a duplicate display name. Wait for a complete
 -- roster and verify the chosen name against the account ID before pinning it.
 local match,tag,display
 local seen={}
 for i=1,count do
  local found,id,battleTag,accountName=pcall(readIdentity,C_BattleNet.GetFriendAccountInfo,i,true)
  if not found or not id or seen[id] then return end
  seen[id]=true
  if battleTag==name or accountName==name then
   if match then return end
   match,tag=id,battleTag
   if tag~=name then display=name end
  end
 end
 if not match then return end
 local fresh,size=pcall(BNGetNumFriends)
 if not fresh or secret(size) or size~=count then return end
 return self:RememberBNetRecipient(match,tag,display)
end
function P:BNetVoiceRoute(id,generation)
 local entry=self.bnRecipients and self.bnRecipients[tonumber(id)]
 if not entry or entry.generation~=generation then return nil,'Choose the Battle.net reply again' end
 if account(entry.id)~=entry.tag then return nil,'Battle.net recipient changed; choose the reply again' end
 -- A Battle.net app conversation can have no active game account. The
 -- account identity is pinned above; SendWhisper decides reachability.
 return '/bnw '..entry.id..'.'..entry.generation,'Battle.net: '..entry.tag
end
function P:ParseBNetVoiceRoute(command)
 local id,generation=(command or ''):match('^/bnw ([1-9]%d*)%.([1-9]%d*)$')
 id,generation=tonumber(id),tonumber(generation)
 if id and generation and self:BNetVoiceRoute(id,generation)==command then return id,generation end
end
local function issueWhisper(id,body)
 if not id or type(body)~='string' or #body>245 or body:find('[%c|]') or not body:match('%S') then return false end
 local send=C_BattleNet and C_BattleNet.SendWhisper
 if type(send)~='function' then return false end
 -- Called only by the user's bound Send/commit callback, never by receipt,
 -- timers, retries or text-change events. Respect the API's explicit refusal.
 local ok,success=pcall(send,id,body)
 return ok and not secret(success) and success==true
end
function P:SendBNetVoice(command,body)
 return issueWhisper(self:ParseBNetVoiceRoute(command),body)
end
function P:SendFocusedBNetReply(recipient,name,body)
 -- The open conversation can be with a friend using the Battle.net app.
 -- Pin the account identity; let Battle.net report whether it accepts the DM.
 if not recipient or self:FindBNetRecipient(name)~=recipient then return 'REFUSED' end
 return issueWhisper(recipient.id,body) and 'ISSUED' or 'ERROR'
end
function P:PrepareBNetKeyboardSend()
 self.bnKeyboardSend=nil
 if not self.open or InCombatLockdown() or self.invitePicking or self.inviteReady then return false end
 local command=self:VoiceDestination()
 if not command or not self:ParseBNetVoiceRoute(command) then return false end
 local body=self:GetText():gsub('[\r\n|]',' ')
 if body:match('%S') and #body<=245 then self.bnKeyboardSend={command=command,body=body,draft=self:GetText(),model=self.model,expires=GetTime()+1} end
 return true
end
function P:CommitBNetKeyboardSend()
 local pending=self.bnKeyboardSend;self.bnKeyboardSend=nil
 if not pending then return end
 if not self.open or InCombatLockdown() or self:KeyboardSendInterrupted() or self.model~=pending.model
  or self.tool or self.searchField or self.topKey or self.invitePicking or self.inviteReady or self.model and self.model.fix then return end
 if GetTime()>=pending.expires or self:GetText()~=pending.draft or self:VoiceDestination()~=pending.command then
  self:VoiceChannelNotice('Whisper paused\nCheck the recipient and draft before sending.','whisper');return
 end
 if self:SendBNetVoice(pending.command,pending.body) then self.justSent=true;self:Learn(pending.body)
 else
  self.justSent=false
  self:VoiceChannelNotice('Delivery unconfirmed\nDraft kept. Check Battle.net before trying again.','whisper')
 end
end
