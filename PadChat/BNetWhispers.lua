local _,P=...
-- Account IDs are not character names or game-account IDs. Keep only recipient
-- identities in memory, and pin a generation so recycled IDs cannot reroute text.
local function visible(value)
 return not (issecretvalue and issecretvalue(value)) and type(value)=='string' and value~='' and #value<=160 and not value:find('[%c/|;]')
end
local function account(id)
 if (issecretvalue and issecretvalue(id)) or type(id)~='number' or id<1 or id>2147483647 or id~=math.floor(id) then return end
 if not C_BattleNet or type(C_BattleNet.GetAccountInfoByID)~='function' then return end
 local ok,info=pcall(C_BattleNet.GetAccountInfoByID,id)
 if not ok or type(info)~='table' or info.bnetAccountID~=id or not visible(info.battleTag) then return end
 return info
end
function P:RememberBNetRecipient(id)
 local info=account(id);if not info then return end
 self.bnRecipients=self.bnRecipients or {}
 local entry=self.bnRecipients[id]
 if not entry or entry.tag~=info.battleTag then
  self.bnRecipientGeneration=(self.bnRecipientGeneration or 0)+1
  entry={id=id,tag=info.battleTag,generation=self.bnRecipientGeneration};self.bnRecipients[id]=entry
 end
 return entry
end
function P:FindBNetRecipient(name)
 if type(name)=='number' then return self:RememberBNetRecipient(name) end
 if not visible(name) or not BNGetNumFriends or not C_BattleNet or not C_BattleNet.GetFriendAccountInfo then return end
 local match
 for i=1,BNGetNumFriends() do
  local info=C_BattleNet.GetFriendAccountInfo(i)
  if info and (info.battleTag==name or info.accountName==name) then
   if match and match~=info.bnetAccountID then return end -- duplicate display names
   match=info.bnetAccountID
  end
 end
 return match and self:RememberBNetRecipient(match)
end
function P:BNetVoiceRoute(id,generation)
 local entry=self.bnRecipients and self.bnRecipients[tonumber(id)]
 if not entry or entry.generation~=generation then return nil,'Choose the Battle.net reply again' end
 local info=account(entry.id)
 if not info or info.battleTag~=entry.tag then return nil,'Battle.net recipient changed; choose the reply again' end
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
 return ok and success==true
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
  or self.tool or self.searchField or self.topKey or self.invitePicking or self.inviteReady or GetTime()>pending.expires or
  self:VoiceDestination()~=pending.command or self:GetText():gsub('[\r\n|]',' ')~=pending.body then return end
 if self:SendBNetVoice(pending.command,pending.body) then self.justSent=true;self:Learn(pending.body)
 else self.justSent=false;self:Print('Battle.net did not accept the whisper. Your draft was kept; nothing retried.') end
end
