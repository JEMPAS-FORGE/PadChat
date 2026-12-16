local _,P=...
-- Byte offsets always sit between complete UTF-8 code points. Undo state,
-- clipboard and recall live only for this session, never in SavedVariables.
local function boundary(s,i)
 i=math.max(0,math.min(#s,i))
 while i>0 and (s:byte(i+1) or 0)>=128 and s:byte(i+1)<192 do i=i-1 end
 return i
end
local function push(t,v)
 t[#t+1]=v;if #t>24 then table.remove(t,1) end
end
local function snapshot(m)
 return {text=m.text,pos=m.pos,anchor=m.anchor,route=P.model==m and not P.searchField and P.draftRoute}
end
local function span(m)
 local i=boundary(m.text,m.pos or #m.text)
 local j=boundary(m.text,m.anchor or i)
 return math.min(i,j),math.max(i,j)
end
local function word(s)
 return type(s)=='string' and #s>0 and #s<=36 and s:match("^[%a\128-\255][%a\128-\255'%-]*$")~=nil
end
function P:EditorInit(m)
 if m.editor then return end
 m.editor=true;m.back={};m.forward={}
 function m:Replace(value,first,last)
  if self.numeric then return end
  local a,b=span(self)
  a,b=first or a,last or b
  if value:find('|',1,true) or (self.multiline and value:gsub('\n','') or value):find('[%c]') then return false end
  local result=self.text:sub(1,a)..value..self.text:sub(b+1)
  if result==self.text or not self:Accepts(result) then return false end
  local old=self.text:sub(a+1,b)
  self.pair=nil
  if word(old) and word(value) and old~=value then self.pair={old:lower(),value} end
  push(self.back,snapshot(self));self.forward={}
  self.pos=a+#value;self.anchor=nil;self.text=result;self.voiceUndo=nil
  return true
 end
 function m:Insert(value) return self:Replace(value) end
 function m:Delete()
  local a,b=span(self)
  self:Replace('',a==b and boundary(self.text,a-1) or a,b)
 end
 function m:Travel(redo)
  local src,dst=self.back,self.forward
  if redo then src,dst=dst,src end
  local entry=table.remove(src)
  if entry then
   push(dst,snapshot(self))
   self.text,self.pos,self.anchor=entry.text,entry.pos,entry.anchor
   if entry.route and P.model==self and not P.searchField then P.draftRoute=entry.route;P.routeConfirm=nil end
   self.voiceUndo=nil;self.pair=nil
  end
 end
 function m:Preview()
  local a,b=span(self)
  if a==b and b==#self.text and b<=160 and not self.multiline then return self.text end
  local start=boundary(self.text,math.max(0,a-66))
  local stop=boundary(self.text,math.min(#self.text,a+94))
  local mark=a==b and b==#self.text and '' or a==b and '|cffffcc47^|r' or '|cffffcc47['..self.text:sub(a+1,boundary(self.text,math.min(b,stop)))..']|r'
  local out=(start>0 and '... ' or '')..self.text:sub(start+1,a)..mark..self.text:sub(b+1,stop)..(stop<#self.text and ' ...' or '')
  return (out:gsub('\n','  /  '))
 end
end
function P:Edit(action,arg)
 local m=self.model
 if not self.open or not m or m.numeric or self.invitePicking or self.tvActionFailed or InCombatLockdown() then return end
 if self.searchField and not self:SearchFieldReady() then self:Close();return end
 self:EditorInit(m)
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.searchField then self.searchField.voiceID=nil end
 local s=m.text;local a,b=span(m);local caret=m.pos or #s
 local function move(i) m.pos=boundary(s,i);m.anchor=nil end
 if action=='prev' then move(a==b and a-1 or a)
 elseif action=='next' then
  local n=b+1;while n<#s and boundary(s,n)~=n do n=n+1 end
  move(a==b and n or b)
 elseif action=='start' then move(0)
 elseif action=='end' then move(#s)
 elseif action=='all' then m.anchor=0;m.pos=#s
 elseif action=='word' or action=='backWord' or action=='nextWord' then
  local left,right
  for i,w,j in s:gmatch("()([%w\128-\255'%-]+)()") do
   if action=='nextWord' then
    if i-1>=b then left,right=i-1,j-1;break end
   elseif i-1<a or action=='word' and i-1==a then
    left,right=i-1,j-1
   elseif not left and action=='word' then left,right=i-1,j-1;break end
  end
  if left then m.anchor=left;m.pos=right end
 elseif action=='delWord' then
  if a==b then
   local before=s:sub(1,a)
   a=(before:find('%S+%s*$') or 1)-1
  end
  m:Replace('',a,b)
 elseif action=='clear' then m:Replace('',0,#s)
 elseif action=='undo' or action=='redo' then m:Travel(action=='redo')
 elseif action=='copy' or action=='cut' then
  if a==b then a,b=0,#s end
  if b-a<=1000 then self.localClip=s:sub(a+1,b) end
  if action=='cut' and b-a<=1000 then m:Replace('',a,b) end
 elseif action=='paste' then
  if not self.localClip or not m:Insert(self.localClip) then self:VoiceChannelNotice('Nothing pasted. Check the copied text and space available.') end
 elseif action=='insert' and arg then
  if not m:Insert(arg) then self:VoiceChannelNotice('Draft unchanged. Check the length.') end
 end
 self:Refresh()
end
function P:RememberDraft()
 local text=self:GetText()
 if not self.open or self.searchField or self.invitePicking or not text:match('%S') or text:match('^%s*/') or text:find('[%c|]') then return end
 local route=self.draftRoute
 if not route then return end
 self.sentDrafts=self.sentDrafts or {}
 table.insert(self.sentDrafts,1,{text=text,route=route})
 if #self.sentDrafts>12 then table.remove(self.sentDrafts) end
end
function P:DraftPhrase(body)
 local m=self.model
 self:EditorInit(m)
 local opt=not self.searchField and self:Studio() or {}
 local a,b=span(m)
 local phrase=body:match('^%s*(.-)%s*$')
 if phrase=='' or phrase:sub(1,1)=='/' then return false end
 if opt.commands then
  local cmd=phrase:lower():gsub('[.!?]+$','')
  local op=({['delete last word']='delWord',['start again']='clear',['undo edit']='undo',['redo edit']='redo',['select all']='all'})[cmd]
  if op then
   self:Edit(op)
   self:VoiceChannelNotice('Edited draft only. Use Undo to reverse changes.')
   return true
  end
 end
 if opt.punctuation=='plain' then phrase=phrase:gsub('[.,!?;:]+$','')
 elseif opt.punctuation=='sentence' and a==b and b==#m.text and not phrase:match('[.!?]$') then phrase=phrase..'.' end
 if a~=b and word(m.text:sub(a+1,b)) then phrase=phrase:gsub('[.!?]+$','') end
 if opt.dictionary then
  phrase=phrase:gsub("[%a\128-\255][%a\128-\255'%-]*",function(w)
   local v=opt.dictionary[w:lower()]
   if word(v) then return v end
  end)
 end
 if phrase=='' then return false end
 local before=m.text
 if a==b and before:sub(1,a):match('%S$') and not phrase:match('^[.,!?]') then phrase=' '..phrase end
 if a==b and before:sub(b+1):match('^[%w\128-\255]') then phrase=phrase..' ' end
 local pos,anchor=m.pos,m.anchor
 if not m:Replace(phrase) then self:VoiceChannelNotice('Draft unchanged. Check the selection and space available.');return false end
 m.voiceUndo={before=before,after=m.text,route=self.draftRoute,pos=pos,anchor=anchor}
 self:Refresh();return true
end
function P:SelectedWord()
 local m=self.model
 local a,b=span(m);local value=m.text:sub(a+1,b)
 if word(value) then return value end
end
function P:WordAlternatives()
 local w=self:SelectedWord()
 local results={}
 if not w then return results end
 w=w:lower()
 local seen={}
 local function add(v)
  if not word(v) or seen[v:lower()] or v:lower()==w or math.abs(#v-#w)>3 then return end
  seen[v:lower()]=true
  local d={[0]=0}
  for j=1,#w do d[j]=j end
  for i=1,#v do
   local last=d;d={[0]=i}
   for j=1,#w do d[j]=math.min(last[j]+1,d[j-1]+1,last[j-1]+(v:lower():byte(i)==w:byte(j) and 0 or 1)) end
  end
  if d[#w]<=3 then results[#results+1]={name=v,score=d[#w]} end
 end
 for v in ('Wailing Caverns Ironforge Orgrimmar Deadmines Hearthstone Stormwind Thunder Bluff potion paladin heal mana raid dungeon auction copper linen trade '..(self.db.voiceOptions.vocabulary or '')):gmatch("[%a\128-\255'%-]+") do add(v) end
 for v in pairs(self.db.words or {}) do add(v) end
 table.sort(results,function(x,y) if x.score==y.score then return x.name<y.name end return x.score<y.score end)
 return results
end
