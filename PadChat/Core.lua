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
-- Windows Lua character classes can interpret parts of a UTF-8 name as
-- whitespace, punctuation or controls. Preserve every non-ASCII byte for
-- recipient identity. Search suggestions may relax spelling separately.
function P.Normalize(s)
 return (string.gsub(s or '','[A-Z]',string.lower))
end
function P.PlayerText(s,limit)
 if issecretvalue and issecretvalue(s) or type(s)~='string' or #s==0 or #s>limit or P.InvalidDraft(s) then return false end
 -- Only ordinary ASCII spaces can separate a regional first and last name.
 return not (s:find('\194\160') or s:find('\225\154\128') or s:find('\226\128[\128-\143\170-\175]')
  or s:find('\226\129[\159-\175]') or s:find('\227\128\128') or s:find('\239\187\191'))
end
function P:InitDB()
 PadChatDB=type(PadChatDB)=='table' and PadChatDB or {};self.db=PadChatDB
 if self.SyncTheme then self:SyncTheme() end
 local action=self.db.lastBlockedAction
 if type(action)~='string' or #action>96 or not action:match('^[%a_][%w_%.:%(%)]+$') then self.db.lastBlockedAction=nil end
 local entries={}
 if type(self.db.words)=='table' then
  for word,count in pairs(self.db.words) do
   if type(word)=='string' and #word>=2 and #word<=30 and not P.InvalidDraft(word)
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
 -- The retired PadUI setup shortcut can survive every reload as a draft.
 -- Only retire the bare saved shortcut. Keep an Undo entry in this editor.
 if not SLASH_PADUI1 and self.db.draft:lower():match('^%s*/padui%s*$') then
  self:EditorInit(self.model)
  if self.model:Replace('',0,#self.db.draft) then
   self.db.draft='';self.draftRoute=nil
  end
 end
end
function P:IsOpen() return self.open end
function P:GetText() return self.model and self.model.text or '' end
-- The private Auction House surface records raw down edges separately.
-- Only retire movement that already fired. Confirmations still need their
-- original up edge, and an unrelated release must never edit a new field.
function P:StopRepeat()
 if self.repeatAction and self.browseKeys then
  local press=self.browseKeys[self.repeatKey]
  if type(press)=='table' and press.moved then self.browseKeys[self.repeatKey]=nil end
 end
 self.repeatAction=nil;self.repeatKey=nil;self.repeatPress=nil
end
function P:SetText(text)
 local m=self.model
 if m.text~=text then self:StopRepeat() end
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
 for word in P.Normalize(text):gmatch("[A-Za-z\128-\255][A-Za-z\128-\255'-]*") do
  if #word>=2 and #word<=30 and not P.InvalidDraft(word) then self.db.words[word]=math.min(1000000,(self.db.words[word] or 0)+1) end
 end
 -- Keep the personal dictionary bounded.
 local entries={};for word,count in pairs(self.db.words) do entries[#entries+1]={word,count} end
 table.sort(entries,function(a,b) return a[2]>b[2] end)
 for i=501,#entries do self.db.words[entries[i][1]]=nil end
end
