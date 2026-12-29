local name,P=...
PadChat=P
P.name=name
-- Lua 5.1 character classes can classify individual continuation bytes as
-- controls under a Windows locale. Validate complete UTF-8 before accepting
-- user text. Preserve single-line, pipe and control restrictions.
function P.InvalidDraft(s,multiline)
 if type(s)~='string' then return true end
 local i=1
 while i<=#s do
  local a=s:byte(i)
  if (a<32 and not (a==10 and multiline)) or a==124 or a==127 then return true end
  if a<128 then i=i+1
  else
   if a<194 or a>244 then return true end
   local count=a<224 and 2 or a<240 and 3 or 4
   for k=1,count-1 do
    local b=s:byte(i+k)
    if not b or b<128 or b>191 then return true end
   end
   local b=s:byte(i+1)
   if (a==194 and (b<160 or b==173)) or (a==224 and b<160) or (a==237 and b>=160)
     or (a==240 and b<144) or (a==244 and b>143) then return true end
   if a==226 and b==128 and (s:byte(i+2)==168 or s:byte(i+2)==169) then return true end
   i=i+count
  end
 end
 return false
end
-- Construct without a parent argument, then parent explicitly. Forever's
-- native controller navigation hooks parented frame creation.
function P.NewFrame(kind,name,parent,template)
 local f=CreateFrame(kind,name,nil,template)
 if parent then f:SetParent(parent) end
 return f
end
function P:Print(message,...)
 DEFAULT_CHAT_FRAME:AddMessage('|cff7ee7d6PadChat|r: '..string.format(message,...))
end
function P.Normalize(value) return string.lower(value or '') end
function P:InitDB()
 PadChatDB=type(PadChatDB)=='table' and PadChatDB or {};self.db=PadChatDB
 local action=self.db.lastBlockedAction
 if type(action)~='string' or #action>96 or not action:match('^[%a_][%w_%.:%(%)]+$') then self.db.lastBlockedAction=nil end
 local entries={}
 if type(self.db.words)=='table' then
  for word,count in pairs(self.db.words) do
   if type(word)=='string' and #word>=2 and #word<=30 and not word:find('[%c|]')
    and type(count)=='number' and count==count and count>0 and count<math.huge then
    entries[#entries+1]={word,math.min(1000000,math.floor(count))}
   end
  end
 end
 table.sort(entries,function(a,b) return a[2]==b[2] and a[1]<b[1] or a[2]>b[2] end)
 self.db.words={};for i=1,math.min(500,#entries) do self.db.words[entries[i][1]]=entries[i][2] end
 if type(self.db.draft)~='string' or #self.db.draft>1000 or self.db.draft:find('[%z\1-\8\11\12\14-\31]') then self.db.draft='' end
 self:InitOptions()
 self.model=self:NewModel(self.db.draft);self.open=false
 -- A saved draft has no reliable recipient after login or reload.
 self.draftRoute=self.db.draft:match('%S') and 'restored' or nil
end
function P:IsOpen() return self.open end
function P:GetText() return self.model and self.model.text or '' end
function P:SetText(text)
 local m=self.model
 m.retryVoice=nil
 if m.editor and m.text~=text then
  m.pos=nil;m.anchor=nil;m.back={};m.forward={};m.pair=nil;m.voiceUndo=nil;m.fix=nil;m.typingFix=nil;m.rememberPair=nil
 end
 self.model.text=text
 if not self.searchField then self.db.draft=text end
 self:Refresh()
end
function P:GetChatAttr(key)
 local v=self.voiceLastChannel or {chatType='SAY'}
 if key=='chatType' then return v.chatType end
 if key=='tellTarget' or key=='channelTarget' then return v.target end
end
function P:KnownNames()
 local names={}
 for _,v in ipairs(self.voiceRecentWhispers or {}) do if v.kind~='BN_WHISPER' then names[#names+1]=v.name end end
 return names
end
function P:Learn(text)
 for word in string.lower(text):gmatch("[%a][%a\128-\255'-]*") do
  if #word>=2 and #word<=30 then self.db.words[word]=math.min(1000000,(self.db.words[word] or 0)+1) end
 end
 -- Keep the personal dictionary bounded.
 local entries={};for word,count in pairs(self.db.words) do entries[#entries+1]={word,count} end
 table.sort(entries,function(a,b) return a[2]>b[2] end)
 for i=501,#entries do self.db.words[entries[i][1]]=nil end
end
