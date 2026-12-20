local _,P=...
local letters={'qwertyuiop','asdfghjkl','zxcvbnm'}
local numbers={'1234567890','!?.,:-@()','[]+*/=#'}
local common={'thanks','hello','omw','ready','mana','heal','sorry','please','group','quest','dungeon','tank','wait','yes','no','good','need','help'}
local Model={};Model.__index=Model
function P:NewModel(text)
 return setmetatable({text=text or '',row=2,col=5,shift=false,numbers=false,stickDir=nil,stickAt=0,stickBlocked=false},Model)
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
 local rows={};local prefix=self.text:match('([%a]+)$') or ''
 local found,seen={},{}
 local function add(word,score)
  if not seen[word] and (prefix=='' or word:sub(1,#prefix)==string.lower(prefix)) then seen[word]=true;found[#found+1]={word,score} end
 end
 for i,word in ipairs(common) do add(word,30-i) end
 for word,count in pairs(words or {}) do add(word,30+count) end
 table.sort(found,function(a,b) return a[2]==b[2] and a[1]<b[1] or a[2]>b[2] end)
 rows[1]={};for i=1,math.min(5,#found) do rows[1][i]={label=found[i][1],word=found[i][1]} end
 if self.voiceUndo and self.voiceUndo.after~=self.text then self.voiceUndo=nil end
 if self.voiceUndo then
  table.insert(rows[1],1,{label='Undo voice',action='undoVoice'})
  rows[1][6]=nil
 elseif #rows[1]==0 then rows[1][1]={label='No suggestion',empty=true} end
 if self.mailRecipient then
  rows[1]={{label='Friends',action='mailFriends'},{label='Names',action='mailNames'},{label='Realm  -',char='-'},{label='Clear',action='clear'}}
 elseif not self.search and (self.friendPicker or self.bagPicker) then
  if rows[1][1].empty then rows[1]={} end
  local limit=5-(self.friendPicker and 2 or 0)-(self.bagPicker and 1 or 0)
  while #rows[1]>limit do table.remove(rows[1]) end
  if self.friendPicker then
   rows[1][#rows[1]+1]={label='Battle.net',action='bnetFriends'}
   rows[1][#rows[1]+1]={label='Friends',action='friends'}
  end
  if self.bagPicker then rows[1][#rows[1]+1]={label='Items',action='items'} end
 end
 for r,chars in ipairs(self.numbers and numbers or letters) do
  rows[r+1]={};for i=1,#chars do local ch=chars:sub(i,i);rows[r+1][i]={label=self.shift and ch:upper() or ch,char=ch} end
 end
 rows[5]={{label='Space',action='space'},{label=self.shift and 'SHIFT' or 'Shift',action='shift'},
  {label=self.numbers and 'ABC' or '123',action='symbols'},{label='Invite',action='invite'},{label='Send',action='send'},
  {label='Options',action='options'},{label='Close',action='close'}}
 if self.search then
  rows[5][4]={label='Clear',action='clear'}
  rows[5][5]={label='Apply',action='apply'}
  rows[5][6]={label='Cancel',action='close'}
  rows[5][7]={label='Edit',action='edit'}
 else
  rows[5][8]={label='Edit',action='edit'}
  rows[5][9]={label='Wheel',action='wheel'}
  rows[5][10]={label='Quick',action='quick'}
 end
 self.rows=rows;self.col=math.min(self.col,#rows[self.row]);return rows
end
function Model:Move(dx,dy)
 self.row=math.max(1,math.min(5,self.row+dy));self.col=math.max(1,math.min(#self.rows[self.row],self.col+dx))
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
 if key.char then self:Insert(self.shift and key.char:upper() or key.char);self.shift=false
 elseif key.word then
  local prefix=self.text:match('[%a]+$')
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
function Model:Stick(x,y,now)
 if type(x)~='number' or type(y)~='number' or x~=x or y~=y then return end
 local magnitude=math.max(math.abs(x),math.abs(y))
 if magnitude<.35 then self.stickBlocked=false;self.stickDir=nil;return end
 if self.stickBlocked or now<(self.freezeUntil or 0) or magnitude<.6 then return end
 local dir=math.abs(x)>=math.abs(y) and (x>0 and 'right' or 'left') or (y>0 and 'up' or 'down')
 if dir~=self.stickDir then self.stickDir=dir;self.stickAt=now+.48
 elseif now<self.stickAt then return
 else self.stickAt=now+.18 end
 self:Move(dir=='left' and -1 or dir=='right' and 1 or 0,dir=='up' and -1 or dir=='down' and 1 or 0)
 return true
end
