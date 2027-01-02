local _,P=...
local letters={'qwertyuiop','asdfghjkl','zxcvbnm'}
local numbers={'1234567890','!?.,:-@()','[]+*/=#'}
local common={'thanks','hello','omw','ready','mana','heal','sorry','please','group','quest','dungeon','tank','wait','yes','no','good','need','help'}
local Model={};Model.__index=Model
function P:NewModel(text)
 return setmetatable({text=text or '',row=2,col=5,shift=false,numbers=false,stickDir=nil,stickAt=0,stickBlocked=false},Model)
end
local vocabulary={
 trade={'selling','buying','price','offer','trade','wts','wtb','each'},
 party={'ready','mana','pull','wait','tank','heal','summon','invite','dungeon','quest'},
 guild={'hello','anyone','available','group','dungeon','craft','need'},
 whisper={'thanks','invite','please','sure','meet','where','ready'}
}
function Model:ContextWords(add,prefix)
 if self.search or self.auction or self.mailRecipient or self.text:match('^%s*/') or self.anchor
   or self.pos and self.pos~=#self.text then return end
 local route=P.voiceLastChannel or {}
 local kind=route.chatType=='REPLY' and route.replyType or route.chatType
 local group=route.trade and 'trade' or (kind=='PARTY' or kind=='RAID' or kind=='INSTANCE_CHAT') and 'party'
   or (kind=='GUILD' or kind=='OFFICER') and 'guild' or (kind=='WHISPER' or kind=='BN_WHISPER') and 'whisper'
 for i,word in ipairs(vocabulary[group] or {}) do add(word,60-i) end
 -- Match previous words only on this exact destination. Never persist chat history.
 if not P.displayRoute or P.displayRoute=='unavailable' or P.model~=self then return end
 local prev=P.Normalize(self.text:sub(1,#self.text-#prefix)):match('([A-Za-z\128-\255]+)[ \n]+$')
 if not prev and #prefix<2 then return end
 for i,h in ipairs(P.sentDrafts or {}) do
  if h.route==P.displayRoute then
   local last
   for word in P.Normalize(h.text):gmatch('[A-Za-z\128-\255]+') do
    if #word>=2 and #word<=12 and (not prev or prev==last) then add(word,100-i) end
    last=word
   end
  end
 end
end
-- Complete at the insertion point. Never consume a following word merely
-- because it is next to the caret, or split a UTF-8 name or compound.
local function completion(m)
 if not m.smartTyping or m.fix or m.anchor or m.text:match('^%s*/') then return end
 local pos=m.pos or #m.text
 local left=m.text:sub(1,pos)
 local prefix=left:match('[A-Za-z\128-\255]+$') or ''
 local base=left:sub(1,#left-#prefix)
 local right=m.text:sub(pos+1)
 if base:match("[%w\128-\255'%-]$") or right:match("^[%d\128-\255'%-]") then return end
 return prefix,base,right,pos
end
local follow={
 ['looking']={'for group','for healer','for tank'},['looking for']={'a healer','a tank','a group'},
 ['need']={'a healer','a tank','an invite'},['on']={'my way'},['thank']={'you'},
 ['thanks']={'for the run','for the help'},['ready']={'to go','when you are'},
 ['can']={'you invite','you help'},['anyone']={'need help','want to join'},
 ['want']={'to buy','to sell'},['invite']={'please'},['where']={'are you','is everyone'},
}
local function phrases(m,keys)
 if not m.smartTyping or m.fix or m.voiceUndo or m.anchor or m.numbers or m.search or m.auction
  or m.text:match('^%s*/') or m.pos and m.pos~=#m.text then return end
 local text=P.Normalize(m.text):gsub(' +$','')
 local options=follow[text:match('(%a+ %a+)$')] or follow[text:match('(%a+)$')]
 if not options then return end
 local gap=m.text:match(' $') and '' or ' '
 local n=0
 for _,value in ipairs(options) do
  if m:Accepts(m.text..gap..value) then
   n=n+1
   local key={label=value,word=value,insert=gap..value..' ',first=#m.text,last=#m.text,original=m.text,caret=#m.text}
   if keys[n] and keys[n].empty then keys[n]=nil end
   table.insert(keys,n,key);keys[6]=nil
  end
 end
end
function Model:Rows(words)
 if self.numeric then
  local rows={}
  for r=1,3 do
   rows[r]={}
   for c=1,3 do local digit=tostring((r-1)*3+c);rows[r][c]={label=digit,char=digit} end
  end
  rows[4]={{label='Clear',action='clear'},{label='0',char='0'},{label='Delete',action='delete'}}
  rows[5]={{label='-1',action='less'},{label='Apply',action='apply'},{label='+1',action='more'}}
  self.rows=rows;return rows
 end
 local fragment,base,right,pos=completion(self)
 local rows={};local prefix=fragment or self.text:match('([A-Za-z\128-\255]+)$') or ''
 local found,seen={},{}
 local function add(word,score)
  if seen[word] then seen[word][2]=math.max(seen[word][2],score)
  elseif prefix=='' or word:sub(1,#prefix)==P.Normalize(prefix) then
   seen[word]={word,score};found[#found+1]=seen[word]
  end
 end
 self:ContextWords(add,prefix)
 for i,word in ipairs(common) do add(word,30-i) end
 for word,count in pairs(words or {}) do add(word,30+count) end
 table.sort(found,function(a,b) return a[2]==b[2] and a[1]<b[1] or a[2]>b[2] end)
 rows[1]={}
 for i=1,math.min(5,#found) do
  local name=found[i][1]
  local key={label=name,word=name}
  if fragment then
   if fragment:match('^[A-Z]') or fragment=='' and (base:match('^%s*$') or base:match('[.!?]%s+$')) then
    name=name:gsub('^[a-z]',string.upper)
   end
   local tail=right:match('^[A-Za-z]+') or ''
   local inside=fragment~='' and tail~='' and P.Normalize(name)==P.Normalize(fragment..tail)
    and not right:sub(#tail+1):match("^[%d\128-\255'%-]")
   local last=pos+(inside and #tail or 0)
   local after=self.text:sub(last+1)
   local space=after:match('^[%s.,!?:;%)%]]') and '' or ' '
   key.label=name;key.insert=name..space;key.first=#base;key.last=last
   key.original=self.text;key.caret=pos
  end
  rows[1][i]=key
 end
 phrases(self,rows[1])
 if self.voiceUndo and self.voiceUndo.after~=self.text then self.voiceUndo=nil end
 if self.voiceUndo then
  table.insert(rows[1],1,{label=self.voiceUndo.corrected and 'Undo fix' or 'Undo voice',action='undoVoice'})
  rows[1][6]=nil
 elseif #rows[1]==0 then rows[1][1]={label='No suggestion',empty=true} end
 if self.whisperChoices then
  rows[1]={}
  for _,choice in ipairs(self.whisperChoices) do rows[1][#rows[1]+1]=choice end
  if #rows[1]==0 then rows[1][1]={label='Check name',action='apply'} end
  rows[1][#rows[1]+1]={label='Realm  -',char='-',separator=true}
 elseif self.recipeFilter then
  rows[1]={{label=self.recipeFilter,action='apply'}}
 elseif self.auction then
  rows[1]={{label='Auction wheel',action='ahWheel'}}
  if self.text:match('%S') and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and P.FindRecipes then
   rows[1][2]={label='Find recipe',action='findRecipes'}
  end
  if self.showMarket then
   rows[1][#rows[1]+1]={label=self.market and 'WoW search' or 'Market',action='ahMarket'}
  end
 elseif self.mailRecipient then
  rows[1]={{label='Friends',action='mailFriends'},{label='Names',action='mailNames'},{label='Realm  -',char='-',separator=true},{label='Clear',action='clear'}}
 elseif not self.search and (self.friendPicker or self.bagPicker) then
  if rows[1][1].empty then rows[1]={} end
  local limit=5-(self.friendPicker and 2 or 0)-(self.bagPicker and 1 or 0)-(self.leaderPicker and 1 or 0)
  while #rows[1]>limit do table.remove(rows[1]) end
  if self.contactAction and self.text=='' and not self.voiceUndo and limit>(self.groupPicker and 1 or 0) then
   if #rows[1]>=limit then table.remove(rows[1]) end
   table.insert(rows[1],1,self.contactAction)
  elseif self.tradePicker and self.text=='' and not self.voiceUndo and limit>(self.groupPicker and 1 or 0) then
   if #rows[1]>=limit then table.remove(rows[1]) end
   table.insert(rows[1],1,{label='Whisper trader',action='tradeTell'})
  end
  if self.whisperKey and self.text=='' and not self.voiceUndo then
   local slots=limit-(self.groupPicker and 1 or 0)
   if slots>0 and (#rows[1]<slots or not rows[1][slots].action or rows[1][slots].action=='targetMenu') then
    if #rows[1]>=slots then table.remove(rows[1],slots) end
    local leading=rows[1][1] and rows[1][1].action
    table.insert(rows[1],leading and leading~='targetMenu' and 2 or 1,self.whisperKey)
   end
  end
  if self.groupPicker and self.text=='' and not self.voiceUndo then
   if #rows[1]>=limit then table.remove(rows[1]) end
   table.insert(rows[1],1,{label='Group',action='groupChat'})
  end
  if self.leaderPicker then table.insert(rows[1],self.voiceUndo and 2 or 1,{label='Leader',action='leader'}) end
  if self.friendPicker then
   rows[1][#rows[1]+1]={label='Battle.net',action='bnetFriends'}
   rows[1][#rows[1]+1]={label='Friends',action='friends'}
  end
  if self.bagPicker then rows[1][#rows[1]+1]={label='Items',action='items'} end
 end
 if self.mailNext then
  if rows[1][1].empty then rows[1]={} end
  rows[1][math.min(5,#rows[1]+1)]={label='Next: '..self.mailNext,action='mailNext'}
 end
 if not self.search and self.fix then rows[1]=self.fix.choices
 elseif self.voiceUndo and P.model==self and P.CanFixWords and P:CanFixWords() then
  local name=self.voiceUndo.nameFix
  -- Leave room for undo and repair. Random next words are distracting
  -- after dictation, especially when the transcript ends in punctuation.
  if name or self.text:match('[.!?]%s*$') or self.rememberPair then
   for i=#rows[1],1,-1 do if rows[1][i].word then table.remove(rows[1],i) end end
  end
  table.insert(rows[1],self.leaderPicker and 3 or 2,name and {label='Fix name',action='fixName'} or {label='Fix word',action='fixWord'})
 end
 if self.rememberPair and not self.fix and self.smartTyping and self.pair==self.rememberPair then
  table.insert(rows[1],math.min(3,#rows[1]+1),{label='Remember?',action='rememberPair'})
 end
 local before=self.text:sub(1,math.min(self.pos or #self.text,self.anchor or #self.text))
 local capital=self.smartTyping and not self.numbers and not self.fix and not self.text:match('^%s*/')
  and (before:match('^%s*$') or before:match('[.!?]%s+$'))
 self.upper=(not not capital)~=self.shift
 for r,chars in ipairs(self.numbers and numbers or letters) do
  rows[r+1]={}
  for i=1,#chars do
   local ch=chars:sub(i,i)
   if self.upper then ch=ch:upper() end
   rows[r+1][i]={label=ch,char=ch}
  end
 end
 rows[5]={{label='Space',action='space'},{label=self.shift and 'SHIFT' or 'Shift',action='shift'},
  {label=self.numbers and 'ABC' or '123',action='symbols'},{label='Invite',action='invite'},{label='Send',action='send'},
  {label='Options',action='options'},{label='Close',action='close'}}
 if self.search then
  rows[5][4]={label='Clear',action='clear'}
  rows[5][5]={label=self.whisperChoices and 'Check' or self.recipeFilter and 'Filter' or self.market and 'Search' or 'Apply',action='apply'}
  rows[5][6]={label='Cancel',action='close'}
  rows[5][7]={label='Edit',action='edit'}
  if self.auction and self.completion then rows[5][8]={label=(self.matchCount or 0)>1 and 'Matches' or 'Finish',action='ahComplete'} end
  if self.auction and self.showMarket and not self.market then
   rows[5][#rows[5]+1]={label=self.auctionChatHelp and 'Chat help' or 'Chat',action='ahChat'}
  end
 else
  if self.fix then
   rows[5][4]={label='Delete word',action='removeWord'}
   for i=5,7 do rows[5][i]=nil end
  else
   local keys=rows[5]
   rows[5]={keys[2],keys[3],keys[1],{label='Edit',action='edit'},keys[5]}
   if self.mailShortcut then
    rows[5][6]=rows[5][4]
    rows[5][4]={label='Mail To',action='mailTo'}
   elseif self.row==5 and self.col>5 then
    -- Closing mail must never clamp the highlighted Edit key onto Send.
    self.col=4
   end
  end
 end
 self.rows=rows;self.col=math.min(self.col,#rows[self.row]);return rows
end
-- The keyboard is centred. Use the same geometry for drawing and navigation.
function Model:KeyGeometry(row,col)
 local n=#self.rows[row]
 -- Give the space bar the middle of the chat row. Drawing, stick and
 -- D-pad use these same centres. The secure Send key stays in slot five.
 if row==5 and n==5 and not self.numeric and not self.search then
  local delta=col-3
  if delta==0 then return 390,204 end
  return 390+134*delta+(delta<0 and -39 or 39),126
 end
 local width=self.numeric and 158 or row==5 and (740-8*(n-1))/n or row==1 and math.min((self.auction or self.whisperChoices) and 212 or 140,(740-8*(n-1))/n) or 58
 return 390+(col-(n+1)/2)*(width+8),width
end
function Model:Move(dx,dy)
 local row=math.max(1,math.min(#self.rows,self.row+dy))
 if self.navRow~=self.row or self.navCol~=self.col or self.navCount~=#self.rows[self.row] then self.navX=nil end
 if row~=self.row and not self.rows[row][1].empty then
  self.navX=self.navX or self:KeyGeometry(self.row,self.col)
  local best,dist
  for col=1,#self.rows[row] do
   local gap=math.abs(self:KeyGeometry(row,col)-self.navX)
   if not dist or gap<dist then best,dist=col,gap end
  end
  self.row,self.col=row,best
 end
 if dx~=0 then
  local width=#self.rows[self.row]
  -- Wrap single steps across the current row. Explicit jumps still clamp.
  if math.abs(dx)==1 then self.col=(self.col-1+dx)%width+1
  else self.col=math.max(1,math.min(width,self.col+dx)) end
  self.navX=nil
 end
 self.navRow,self.navCol,self.navCount=self.row,self.col,#self.rows[self.row]
end

-- Keep the preferred slot when a final page is shorter. A page key at
-- either end does nothing, even when the cursor isn't on the first row.
function P:PageIndex(state,index,count,size,delta)
 local page=math.floor((index-1)/size)+delta
 if page<0 or page*size>=count then return index end
 state.pageSlot=state.pageSlot or (index-1)%size
 return math.min(count,page*size+state.pageSlot+1)
end
function Model:Accepts(text)
 if self.numeric and (not text:match('^%d*$') or #text>9) then return false end
 if #text>(self.maxBytes or 220) then return false end
 if self.maxLetters then
  local _,letters=text:gsub('[^\128-\191]','')
  return letters<=self.maxLetters
 end
 return true
end
function Model:Insert(text)
 local value=(self.replaceNumber and '' or self.text)..text
 if not self:Accepts(value) then return false end
 self.replaceNumber=nil
 self.text=value;return true
end
function Model:Delete()
 self.replaceNumber=nil
 local i=#self.text;while i>1 and self.text:byte(i)>=128 and self.text:byte(i)<192 do i=i-1 end
 self.text=self.text:sub(1,i-1)
end
function Model:Select(now)
 self.stickBlocked=true;self.stickDir=nil;self.freezeUntil=now+.14
 local key=self.rows[self.row][self.col]
 if key.char then
  -- The Realm key has a descriptive caption but inserts just a hyphen.
  if key.separator then
   if self:Insert(key.char) then
    self.row=self.lastLetterRow or 2
    self.col=math.min(self.lastLetterCol or 5,#self.rows[self.row])
    self.navX=nil
   end
  else
   self.lastLetterRow,self.lastLetterCol=self.row,self.col
   self:Insert(key.char);self.shift=false
  end
 elseif key.insert and self.editor then
  if key.original==self.text and (self.pos or #self.text)==key.caret and not self.anchor then
   local insert=key.insert
   if insert:sub(-1)==' ' and not self:Accepts(self.text:sub(1,key.first)..insert..self.text:sub(key.last+1)) then
    insert=insert:sub(1,-2)
   end
   if self:Replace(insert,key.first,key.last) or self.text:sub(key.first+1,key.last)==insert then
    self.pos=key.first+#insert;self.shift=false
   elseif P.model==self then P:VoiceChannelNotice('Word too long for this draft.') end
  end
 elseif key.word then
  local prefix=self.text:match('[A-Za-z\128-\255]+$')
  local base=prefix and self.text:sub(1,#self.text-#prefix) or self.text
  local value=base..key.word..' '
  if self.editor then
   if self.anchor or self.pos and self.pos~=#self.text then self:Insert(key.word)
   else self:Replace(key.word..' ',#base,#self.text) end
  elseif self:Accepts(value) then self.text=value end
 elseif key.action=='space' then self:Insert(' ')
 elseif key.action=='shift' then self.shift=not self.shift
 elseif key.action=='symbols' then self.numbers=not self.numbers
 else return key.action end
end
function Model:Stick(x,y,now,move)
 if type(x)~='number' or type(y)~='number' or x~=x or y~=y then return end
 local magnitude=math.max(math.abs(x),math.abs(y))
 if magnitude<.35 then self.stickBlocked=false;self.stickDir=nil;return end
 if self.stickBlocked or now<(self.freezeUntil or 0) or magnitude<.6 then return end
 local dir=math.abs(x)>=math.abs(y) and (x>0 and 'right' or 'left') or (y>0 and 'up' or 'down')
 if dir~=self.stickDir then self.stickDir=dir;self.stickAt=now+.48
 elseif now<self.stickAt then return
 else self.stickAt=now+.18 end
 if move then move(dir);return true end
 self:Move(dir=='left' and -1 or dir=='right' and 1 or 0,dir=='up' and -1 or dir=='down' and 1 or 0)
 return true
end
