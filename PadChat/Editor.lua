local _,P=...
-- Byte offsets always sit between complete UTF-8 code points. Undo state,
-- clipboard and recall live only for this session, never in SavedVariables.
local function boundary(s,i)
 i=math.max(0,math.min(#s,i))
 while i>0 and (s:byte(i+1) or 0)>=128 and s:byte(i+1)<192 do i=i-1 end
 return i
end
-- Keep ordinary accents, Japanese voicing marks and decomposed Korean
-- syllables together for controller movement and backspace. Lua 5.1
-- offsets are bytes, including for undo, preview and voice insertion.
local function point(s,i)
 local a,b,c=s:byte(i+1,i+3)
 if not a or a<192 then return a,i+1 end
 if a<224 then return (a-192)*64+((b or 128)-128),i+2 end
 if a<240 then return (a-224)*4096+((b or 128)-128)*64+((c or 128)-128),i+3 end
 return a,i+4
end
local function nextChar(s,i)
 local cp,n=point(s,i)
 local lead=cp>=0x1100 and cp<=0x1112
 local vowel=cp>=0xAC00 and cp<=0xD7A3 and (cp-0xAC00)%28==0
 while n<#s do
  local mark,after=point(s,n)
  if lead and mark>=0x1161 and mark<=0x1175 then lead,vowel=false,true
  elseif vowel and mark>=0x11A8 and mark<=0x11C2 then vowel=false
  elseif (mark>=0x300 and mark<=0x36F) or mark==0x3099 or mark==0x309A or (mark>=0xFE00 and mark<=0xFE0F) then
   lead,vowel=false,false
  else break end
  n=after
 end
 return math.min(n,#s)
end
local function push(t,v)
 t[#t+1]=v;if #t>24 then table.remove(t,1) end
end
local function snapshot(m)
 local pos,anchor=m.pos,m.anchor
 if m.fix then pos,anchor=m.fix.pos,m.fix.anchor end
 return {text=m.text,pos=pos,anchor=anchor,route=P.model==m and not P.searchField and P.draftRoute}
end
local function span(m)
 local i=boundary(m.text,m.pos or #m.text)
 local j=boundary(m.text,m.anchor or i)
 return math.min(i,j),math.max(i,j)
end
local function word(s)
 return type(s)=='string' and #s>0 and #s<=36 and not P.InvalidDraft(s) and s:match("^[%a\128-\255][%a\128-\255'%-]*$")~=nil
end
local function corrected(self,old,value)
  if P.model==self and P:CanFixWords() and #old>=3 and #value>=3
   and P.Normalize(old)~=P.Normalize(value) and not P:Studio().dictionary[P.Normalize(old)] then
   local seen=P.recentFixes or {}
   local key=P.Normalize(old)..' '..value
   for i,v in ipairs(seen) do
    if key==v then self.rememberPair=self.pair;table.remove(seen,i);break end
   end
   table.insert(seen,1,key);seen[25]=nil;P.recentFixes=seen
  end
end
function P:EditorInit(m)
 if m.editor then return end
 m.editor=true;m.back={};m.forward={}
 function m:Replace(value,first,last)
  if self.numeric then return end
  local a,b=span(self)
  a,b=first or a,last or b
  if P.InvalidDraft(value,self.multiline) then return false end
  local result=self.text:sub(1,a)..value..self.text:sub(b+1)
  if self.fix and result:match('^%s*/') then return false end
  if result==self.text then
   if self.fix and a~=b then self.anchor=nil;self.pos=b;self.fix=nil end
   return false
  end
  if not self:Accepts(result) then return false end
  local old=self.text:sub(a+1,b)
  self.pair=nil;self.rememberPair=nil
  if word(old) and word(value) and old~=value then self.pair={P.Normalize(old),value} end
  local typing=self.typingFix
  self.typingFix=nil
  if self.fix and self.pair and #value==1 then
   self.typingFix={original=old,first=a,next=a+1}
   self.pair=nil
  elseif self.fix and self.pair then
   corrected(self,old,value)
  elseif typing and a==b and a==typing.next and #value==1 then
   local typed=self.text:sub(typing.first+1,a)
   if word(typed..value) then
    typing.next=a+1;self.typingFix=typing
   elseif value:match('^[ .,!?;:]$') and word(typed) and word(typing.original) then
    self.pair={P.Normalize(typing.original),typed}
    corrected(self,typing.original,typed)
   end
  end
  push(self.back,snapshot(self));self.forward={}
  self.pos=a+#value;self.anchor=nil;self.text=result;self.voiceUndo=nil;self.fix=nil
  return true
 end
 function m:Insert(value)
  if self.smartTyping and not self.fix and not self.text:match('^%s*/') then
   local a,b=span(self)
   if a==b then
    local before=self.text:sub(1,a)
    if value==' ' then
     if self.text:sub(a+1,a+1)==' ' then
      -- Step across an existing gap without adding an undo entry.
      self.pos=a+1;self.anchor=nil;return true
     end
     if before:sub(-1)==' ' then return false end
    end
    if value:match('^[.,!?:;]$') and before:match('[^ \n] +$') then
     return self:Replace(value,#before:gsub(' +$',''),a)
    end
   end
  end
  return self:Replace(value)
 end
 function m:Delete()
  local a,b=span(self)
  self:Replace('',a==b and self:StepCaret(a,false) or a,b)
 end
 function m:Travel(redo)
  local src,dst=self.back,self.forward
  if redo then src,dst=dst,src end
  local entry=table.remove(src)
  if entry then
   push(dst,snapshot(self))
   self.text,self.pos,self.anchor=entry.text,entry.pos,entry.anchor
   if entry.route and P.model==self and not P.searchField then P.draftRoute=entry.route;P.routeConfirm=nil end
   self.voiceUndo=nil;self.pair=nil;self.fix=nil;self.typingFix=nil;self.rememberPair=nil
  end
 end
 function m:StepCaret(pos,right)
  local s=self.text
  if right then return pos<#s and nextChar(s,pos) or #s end
  if pos<=0 then return 0 end
  if s:byte(pos)<128 then return pos-1 end
  local i=0
  while i<pos do
   local n=nextChar(s,i)
   if n>=pos then return i end
   i=n
  end
  return i
 end
 function m:StepWord(pos,right)
  local prev=0
  for start in self.text:gmatch("()[%w\128-\255][%w\128-\255'%-]*") do
   local i=start-1
   if right and i>pos then return i end
   if i<pos then prev=i end
  end
  return right and #self.text or prev
 end
 function m:Preview(range)
  local a,b=span(self)
  if range then a,b=range.first,range.last end
  if not range and a==b and b==#self.text and b<=160 and not self.multiline then return self.text end
  local start=boundary(self.text,math.max(0,a-66))
  local stop=boundary(self.text,math.min(#self.text,a+94))
  local bar='|TInterface\\Buttons\\WHITE8X8:20:3:0:0:8:8:0:8:0:8:255:211:85|t'
  local mark=a==b and ((range or b<#self.text) and bar or '') or '|cffffcc47['..self.text:sub(a+1,boundary(self.text,math.min(b,stop)))..']|r'
  local out=(start>0 and '... ' or '')..self.text:sub(start+1,a)..mark..self.text:sub(b+1,stop)..(stop<#self.text and ' ...' or '')
  return (out:gsub('\n','  /  '))
 end
end
function P:Edit(action,arg)
 self:StopRepeat()
 local m=self.model
 if not self.open or not m or m.fix or m.numeric or self.invitePicking or self.tvActionFailed or InCombatLockdown() then return end
 if self.searchField and not self:SearchFieldReady() then self:Close();return end
 self:EditorInit(m)
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.searchField then self.searchField.voiceID=nil end
 local s=m.text;local a,b=span(m);local caret=m.pos or #s
 local function move(i) m.pos=boundary(s,i);m.anchor=nil end
 if action=='prev' then move(a==b and m:StepCaret(a,false) or a)
 elseif action=='next' then move(a==b and m:StepCaret(b,true) or b)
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
   a=(before:find('[^ \n]+[ \n]*$') or 1)-1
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
 if not self.open or self.searchField or self.invitePicking or not text:match('%S') or text:match('^%s*/') or P.InvalidDraft(text) then return end
 local route=self.draftRoute
 if not route then return end
 self.sentDrafts=self.sentDrafts or {}
 table.insert(self.sentDrafts,1,{text=text,route=route})
 if #self.sentDrafts>12 then table.remove(self.sentDrafts) end
end
-- A suggestion belongs only to the just-dictated span. Never replace a
-- name in a field, previous message or outgoing chat without a selection.
local names={
 {'whaling caverns','Wailing Caverns'}, {'sun grass','Sungrass'},
 {'kings blood','Kingsblood'}, {'peace bloom','Peacebloom'},
 {'silver leaf','Silverleaf'}, {'iron forge','Ironforge'},
 {'storm wind','Stormwind'}, {'hearth stone','Hearthstone'},
}
local function suggestedName(m,first,phrase)
 if P.WarcraftSuggestion then return P:WarcraftSuggestion(m,first,phrase) end
 local value=P.Normalize(phrase)
 local best
 for _,pair in ipairs(names) do
  local a,b=value:find("%f[%w\128-\255'%-]"..pair[1].."%f[^%w\128-\255'%-]")
  if a and (not best or first+a-1<best.first) then
   local i,j=first+a-1,first+b
   if not m.text:sub(1,i):match("[%w\128-\255'%-]$") and not m.text:sub(j+1):match("^[%w\128-\255'%-]")
    and m:Accepts(m.text:sub(1,i)..pair[2]..m.text:sub(j+1)) then
    best={first=i,last=j,name=pair[2]}
   end
  end
 end
 return best
end
function P:AcceptNameFix()
 local m=self.model
 local u=m.voiceUndo
 local fix=u and u.nameFix
 if not fix or u.after~=m.text or (u.route and u.route~=self.draftRoute) or not self:CanFixWords()
  or self.voiceCapture or self.voiceDraft or self.tool or m.fix or InCombatLockdown() then return end
 if not m:Replace(fix.name,fix.first,fix.last) then return end
 m.voiceUndo={before=u.after,after=m.text,route=self.draftRoute,corrected=fix.first}
 if fix.finish and fix.finish>fix.last then
  local start=fix.first+#fix.name
  m.voiceUndo.nameFix=suggestedName(m,start,u.after:sub(fix.last+1,fix.finish))
 end
 m.pos=nil;m.row=1;m.col=1;m.navX=nil
 self:Refresh()
end
-- Share formatting and byte accounting between initial dictation and a
-- deliberate retry. Recovered speech is text only, never an edit command.
local function voiceWords(self,m,phrase,a,b,opt)
 if opt.punctuation=='plain' then phrase=phrase:gsub('[.,!?;:]+$','')
 elseif opt.punctuation=='sentence' and a==b and b==#m.text and not phrase:match('[.!?]$') then phrase=phrase..'.' end
 if m.fix then phrase=phrase:gsub('[.,!?;:]+$','')
 elseif a~=b and word(m.text:sub(a+1,b)) then phrase=phrase:gsub('[.!?]+$','') end
 if opt.dictionary then
  phrase=phrase:gsub("[%a\128-\255][%a\128-\255'%-]*",function(w)
   local v=opt.dictionary[P.Normalize(w)]
   if word(v) then return v end
  end)
 end
 if phrase=='' then return end
 local before=m.text
 if a==b and before:sub(1,a):match('[^ \n]$') and not phrase:match('^[.,!?:;]') then phrase=' '..phrase end
 local trimSpace=a==b and not self.searchField and not before:match('^%s*/') and phrase:match('^[.,!?:;]')
  and before:sub(1,a):match('[^ \n] +$') and #before:sub(1,a):gsub(' +$','') or nil
 if a==b and before:sub(b+1):match('^[%w\128-\255]') then phrase=phrase..' ' end
 if self.WarcraftPhrase then phrase=self:WarcraftPhrase(m,trimSpace or a,b,phrase,opt.dictionary) end
 return phrase,trimSpace or a
end
function P:RetryVoiceHint(body)
 local m=self.model
 local phrase,first=voiceWords(self,m,body:match('^ *(.-) *$'),#m.text,#m.text,self:Studio())
 if not phrase then return 'No words to add. Hold push-to-talk to dictate again.' end
 local extra=first+#phrase-(m.maxBytes or 220)
 if extra>0 then return 'Shorten by '..extra..(extra==1 and ' byte' or ' bytes')..', then choose Retry voice.' end
 return 'Retry voice adds the missed words to this draft. Nothing is sent.'
end
function P:DraftPhrase(body,retry)
 self:StopRepeat()
 local m=self.model
 self:EditorInit(m)
 local opt=not self.searchField and self:Studio() or {}
 local a,b=span(m)
 local phrase=body:match('^ *(.-) *$')
 if phrase=='' or phrase:sub(1,1)=='/' then return false end
 if retry then a,b=#m.text,#m.text end
 if not retry and opt.commands and not m.fix then
  local cmd=P.Normalize(phrase):gsub('[.!?]+$','')
  if cmd=='new sentence' and not m.text:match('^%s*/') then
   if a~=b or a~=#m.text then self:VoiceChannelNotice('Move to the end to start a new sentence.');return true end
   local last=m.text:gsub(' +$','')
   if last~='' then
    local suffix=last:match('[.!?]$') and ' ' or '. '
    if not m:Replace(suffix,#last,#m.text) and m.text~=last..suffix then return false end
    m.shift=false;self:Refresh()
   end
   return true
  end
  local op=({['delete last word']='delWord',['start again']='clear',['undo edit']='undo',['redo edit']='redo',['select all']='all'})[cmd]
  if op then
   self:Edit(op)
   self:VoiceChannelNotice('Edited draft only. Use Undo to reverse changes.')
   return true
  end
 end
 local first
 phrase,first=voiceWords(self,m,phrase,a,b,opt)
 if not phrase then return false end
 local before=m.text
 local pos,anchor=m.pos,m.anchor
 local fixing=m.fix
 if fixing and phrase==before:sub(a+1,b) then self:CancelWordFix();return true end
 if not m:Replace(phrase,first,b) then self:VoiceChannelNotice('Draft unchanged. Check the selection and space available.');return false end
 if retry then m.retryVoice=nil;m.row=2;m.col=5;m.navX=nil end
 if fixing then m.pos=nil;m.row=1;m.col=1 end
 m.voiceUndo={before=before,after=m.text,route=self.draftRoute,pos=pos,anchor=anchor,corrected=fixing and a}
 if not fixing and self:CanFixWords() then m.voiceUndo.nameFix=suggestedName(m,first,phrase) end
 self:Refresh();return true
end
function P:SelectedWord()
 local m=self.model
 local a,b=span(m);local value=m.text:sub(a+1,b)
 if word(value) then return value end
end
function P:ReviewCorrection()
 local m=self.model
 local pair=m.rememberPair
 if not pair or pair~=m.pair or not self:CanFixWords() then return end
 local function finish(save,hint)
  if self.model~=m or m.pair~=pair or not self:CanFixWords() or InCombatLockdown() then return end
  if save then
   local dictionary=self:Studio().dictionary
   local n=0;for _ in pairs(dictionary) do n=n+1 end
   if n>=60 or dictionary[pair[1]] then self:VoiceChannelNotice('Check saved corrections first.');return end
   if hint and not self:AddApprovedHint(pair[2]) then
    self:VoiceChannelNotice('Voice hints full or unavailable. Choose correction only.');return
   end
   dictionary[pair[1]]=pair[2]
   self:WriteChatWords()
  end
  m.rememberPair=nil
  self:CloseTools()
 end
 local scope=self.db.voiceOptions.correctChat and 'Drafts and direct chat' or 'Dictated drafts'
 self:Tools('Remember correction?',{
  {label='Keep this change only',run=function() finish(false) end},
  {label=pair[1]..'  >  '..pair[2]..'   ('..scope..')',run=function() finish(true) end},
  {label='Save correction + speech hint',run=function() finish(true,true) end},
 })
end
-- Only when explicitly fixing a word. Never query the server, open a
-- profession or include roster names in the helper's recognition prompt.
local function localWords(p,add)
 if InCombatLockdown() then return end
 local function read(fn,...)
  if type(fn)~='function' then return end
  local ok,v=pcall(fn,...)
  if ok and not (issecretvalue and issecretvalue(v)) then return v end
 end
 local function tokens(v,person)
  if issecretvalue and issecretvalue(v) or type(v)~='string' or #v>120 then return end
  if person then v=v:match('^[^%-]+') or '' end
  for term in v:gmatch("[%a\128-\255][%a\128-\255'%-]+") do add(term) end
 end
 local function count(fn,limit,...)
  local n=read(fn,...)
  return type(n)=='number' and math.min(n,limit) or 0
 end
 local friends=C_FriendList or {}
 for i=1,count(friends.GetNumFriends,200) do
  local v=read(friends.GetFriendInfoByIndex,i)
  if type(v)=='table' then tokens(v.name,true) end
 end
 for i=1,count(GetNumGuildMembers,250) do tokens(read(GetGuildRosterInfo,i),true) end
 local bags=C_Container or {}
 for bag=0,math.min(NUM_BAG_SLOTS or 4,5) do
  for slot=1,count(bags.GetContainerNumSlots,100,bag) do
   local v=read(bags.GetContainerItemInfo,bag,slot)
   if type(v)=='table' then
    tokens(v.itemName)
    local link=v.hyperlink
    if not (issecretvalue and issecretvalue(link)) and type(link)=='string' then tokens(link:match('%[([^%]]+)%]')) end
   end
  end
 end
 local guid=read(UnitGUID,'player')
 local books=guid and p.db.recipeBooks and p.db.recipeBooks[guid]
 local visited,items=0,{}
 for _,book in pairs(books or {}) do
  for _,recipe in ipairs(book) do
   visited=visited+1;if visited>600 then return end
   tokens(recipe.name)
   for _,part in ipairs(recipe.parts or {}) do
    if part.item and not items[part.item] then
     items[part.item]=true;tokens(read(C_Item and C_Item.GetItemNameByID,part.item))
    end
   end
  end
 end
end
function P:WordAlternatives()
 local w=self:SelectedWord()
 local results={}
 if not w then return results end
 w=P.Normalize(w)
 local seen={}
 local function add(v,alias)
  if not word(v) or P.Normalize(v)==w or not alias and math.abs(#v-#w)>3 then return end
  if seen[P.Normalize(v)] then
   if not alias then return end
   for _,r in ipairs(results) do
    if P.Normalize(r.name)==P.Normalize(v) then r.score=0;r.name=v;return end
   end
  end
  if alias then seen[P.Normalize(v)]=true;results[#results+1]={name=v,score=0};return end
  seen[P.Normalize(v)]=true
  local lower=P.Normalize(v)
  local d={[0]=0}
  for j=1,#w do d[j]=j end
  for i=1,#v do
   local last=d;d={[0]=i}
   for j=1,#w do d[j]=math.min(last[j]+1,d[j-1]+1,last[j-1]+(lower:byte(i)==w:byte(j) and 0 or 1)) end
  end
  if d[#w]<=3 then results[#results+1]={name=v,score=d[#w]} end
 end
 for v in ('Wailing Caverns Ironforge Orgrimmar Hearthstone Thunder Bluff potion paladin heal mana raid auction copper linen trade '..(self.db.voiceOptions and self.db.voiceOptions.vocabulary or '')):gmatch("[%a\128-\255'%-]+") do add(v) end
 for v in pairs(self.db.words or {}) do add(v) end
 pcall(localWords,self,add)
 for v in ('Sungrass Deadmines Stratholme Stormwind Azeroth Durotar Blackrock tank healer healing party guild group quest vendor whisper invite ready summon portal dungeon damage crafting leather silver gold ore herbs spells'):gmatch('%a+') do add(v) end
 if self.WarcraftAlternatives and (self.db.voiceOptions or {}).wowWords~='off' then self:WarcraftAlternatives(w,add) end
 table.sort(results,function(x,y) if x.score==y.score then return x.name<y.name end return x.score<y.score end)
 return results
end

-- Word selection is local to the open chat editor. Never store draft tokens
-- in saved variables, and never select a word from a field or slash command.
function P:CanFixWords()
 local m=self.model
 return self.open and m and m.editor and not m.numeric and not self.searchField
  and not self.invitePicking and not self.inviteReady and not self.inviteBattleNet and not self.tvActionFailed
  and not m.text:match('^%s*/') and not m.text:find('|',1,true)
  and m.text:find('[A-Za-z0-9\128-\255]')~=nil
end
function P:CancelWordFix()
 local m=self.model
 local f=m and m.fix
 if not f then return end
 m.pos,m.anchor=f.pos,f.anchor
 m.row,m.col=f.row,f.col
 m.numbers,m.shift=f.numbers,f.shift
 m.fix=nil;m.navX=nil;m.stickBlocked=true
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 self:Refresh()
end
function P:FocusFixWord(f,index)
 local m=self.model
 if not self:CanFixWords() or m~=f.model or m.text~=f.text or self.voiceCapture or self.voiceDraft
  or InCombatLockdown() or not f.words[index] then return end
 local token=f.words[index]
 m.fix=f;f.index=index
 m.numbers=false;m.shift=false
 m.anchor=token.first;m.pos=token.last
 m.row=1;m.col=1;m.navX=nil;m.stickBlocked=true
 local choices={}
 f.choices=choices
 local function add(name)
  if not word(name) or P.Normalize(name)==P.Normalize(token.label) or #name>13 then return end
  if not m:Accepts(f.text:sub(1,token.first)..name..f.text:sub(token.last+1)) then return end
  for _,choice in ipairs(choices) do if choice.replacement==name then return end end
  choices[#choices+1]={label=name,action='replaceWord',replacement=name}
 end
 add(self:Studio().dictionary[P.Normalize(token.label)])
 for _,alt in ipairs(self:WordAlternatives()) do
  if alt.score<=math.min(2,math.floor(#token.label/3)) then add(alt.name) end
  if #choices>=4 then break end
 end
 if #choices==0 then m.row=2;m.col=5 end
 choices[#choices+1]={label='Cancel',action='keepWord'}
 if self.tool then self:CloseTools() else self:Refresh() end
end
local fixTokenPattern="()([A-Za-z0-9\128-\255][A-Za-z0-9\128-\255'%-]*)()"
function P:CursorToken(at)
 local best,gap,index,count=nil,nil,nil,0
 for first,label,last in self.model.text:gmatch(fixTokenPattern) do
  count=count+1
  local distance=math.max(0,first-1-at,at-last+1)
  if not gap or distance<gap then best,gap,index=label,distance,count end
 end
 return best,index
end
function P:FixWords(back,at)
 if not self:CanFixWords() or self.model.fix or self.voiceCapture or self.voiceDraft or InCombatLockdown() then return end
 local m=self.model
 local entries={}
 local f={model=m,text=m.text,pos=m.pos,anchor=m.anchor,row=m.row,col=m.col,numbers=m.numbers,shift=m.shift,words=entries}
 local start=m.anchor or m.pos or #m.text
 local u=m.voiceUndo
 if u and u.corrected then start=u.corrected
 elseif u and m.text:sub(1,#u.before)==u.before then start=#u.before end
 local first
 for i,label,j in m.text:gmatch(fixTokenPattern) do
  local index=#entries+1
  if not first and j-1>start then first=index end
  entries[index]={label=label,first=i-1,last=j-1,fixToken=true,run=function()
   if self.tool and self.tool.items==entries then self:FocusFixWord(f,index) end
  end}
 end
 if #entries==0 then return end
 if at then
  local _,nearest=self:CursorToken(at)
  self.topKey=nil;self.caret=nil;self.repeatAction=nil
  self:FocusFixWord(f,nearest)
  return
 end
 self:Tools('Fix a word',entries,false,back,nil,nil,nil,first or #entries)
end
function P:WordFixAction(action)
 local m=self.model
 local f=m.fix
 if not f then return end
 if action=='close' then self:CancelWordFix();return true end
 if action=='channel' or action=='suggest' then
  self:FocusFixWord(f,f.index+(action=='channel' and -1 or 1));return true
 end
 local function apply(value,a,b)
  local start=span(m)
  if not m:Replace(value,a,b) then return end
  m.voiceUndo={before=f.text,after=m.text,route=self.draftRoute,corrected=start}
  m.pos=nil;m.row=1;m.col=1
  self:Refresh()
 end
 local key=action=='select' and m.rows[m.row][m.col]
 if action=='delete' or key and key.action=='removeWord' then
  local a,b=span(m)
  if m.text:sub(b+1,b+1)==' ' then b=b+1
  elseif m.text:sub(a,a)==' ' then a=a-1 end
  apply('',a,b)
  return true
 end
 if key then
  if key.action=='keepWord' then self:CancelWordFix();return true end
  if key.replacement then
   apply(key.replacement)
   return true
  end
 end
end
