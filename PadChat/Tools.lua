local _,P=...
local function entry(label,run) return {label=label,run=run} end
local function safe(s)
 return not (issecretvalue and issecretvalue(s)) and type(s)=='string' and #s>0 and #s<=220 and not s:find('[%c|]')
end
local quick={'Invite please','On my way','Need mana','Ready','Thanks for the group','AFK a minute'}
function P:Studio()
 local db=self.db
 if type(db.studio)~='table' then db.studio={} end
 local t=db.studio
 for _,k in ipairs({'quick','dictionary','shortcuts'}) do if type(t[k])~='table' then t[k]={} end end
 return t
end
function P:QuickText(i)
 local s=self:Studio().quick[i]
 return safe(s) and not s:match('^%s*/') and s or quick[i]
end
function P:CloseTools()
 self:HideBagDetail()
 self:HideChannelDial()
 self.tool=nil;self.repeatAction=nil
 if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
 if self.hint then self.hint:SetTextColor(.86,.84,.78) end
 if self.toolButtons then for _,v in ipairs(self.toolButtons) do v:Hide() end end
 if self.open and not InCombatLockdown() then self:Refresh() end
end
function P:Tools(title,entries,wheel,back)
 if not self.open or self.tvActionFailed or self.invitePicking or self.model.numeric or InCombatLockdown() then return end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.searchField then self.searchField.voiceID=nil end
 if #entries==0 then entries[1]=entry('No entries available',function() self:CloseTools() end) end
 self.repeatAction=nil;self.tool={title=title,items=entries,index=1,wheel=wheel,back=back}
 self:Refresh()
end
local function short(s,n)
 if #s<=n then return s end
 while s:byte(n+1)>=128 and s:byte(n+1)<192 do n=n-1 end
 return s:sub(1,n)..'...'
end
local function toolText(f,x,y,w,h,size,align)
 local text=f:CreateFontString(nil,'OVERLAY')
 text:SetFont('Fonts\\FRIZQT__.TTF',size,'OUTLINE')
 text:SetPoint('TOPLEFT',x,-y);text:SetSize(w,h);text:SetJustifyH(align)
 return text
end
-- Eight-way chat selection. Only the artwork moves. Hit regions and routing stay fixed.
local dialTexture='Interface\\AddOns\\PadChat\\ChannelDial'
local function region(parent,layer,sub)
 return parent:CreateTexture(nil,layer,nil,sub)
end
local function art(t,x,y,w,h)
 t:SetTexture(dialTexture)
 t:SetTexCoord(x/1024,(x+w)/1024,y/512,(y+h)/512)
end
local function place(t,x,y)
 t:ClearAllPoints()
 t:SetPoint('CENTER',x,y)
end
local function geometry(r)
 local bg,hot='gamepad-radial-menu-wheelbg','gamepad-radial-menu-selected'
 local info=C_Texture and C_Texture.GetAtlasInfo
 if info and r.ring.SetAtlas then
  local a,b=info(bg),info(hot)
  if a and b and a.width and a.height and a.width>300 and a.height>300 and b.width and b.height then
   local k=378/math.max(a.width,a.height)
   r.ring:SetAtlas(bg);r.hot:SetAtlas(hot);r.last:SetAtlas(hot)
   r.native=true
   return a.width*k,a.height*k,b.width*k,b.height*k,150*k
  end
 end
 art(r.ring,0,0,512,512)
 art(r.hot,528,0,216,200);art(r.last,528,0,216,200)
 return 384,384,162,150,111
end
local function point(t,i,distance)
 local angle=(i-1)*math.pi/4
 place(t,math.sin(angle)*distance,math.cos(angle)*distance)
 t:SetRotation(math.pi-angle)
end
local function animate(r,dt)
 r.elapsed=math.min(.15,r.elapsed+dt)
 r.flash=math.min(.12,r.flash+dt)
 local progress=1-(1-r.elapsed/.15)^3
 local pulse=1-r.flash/.12
 local scale=.84+.16*progress
 if r.scale~=scale then
  r.scale=scale
  r.ring:SetSize(r.w*scale,r.h*scale)
  r.hot:SetSize(r.sw*scale,r.sh*scale)
  r.last:SetSize(r.sw*scale,r.sh*scale)
  point(r.hot,r.index,r.distance*scale)
  if r.previous then point(r.last,r.previous,r.distance*scale) end
  r.ring:SetAlpha(.45+.55*progress)
  for _,b in ipairs(r.buttons) do
   place(b.badge,b.bx-b.dx*17*(1-progress),b.by-b.dy*17*(1-progress))
   b.caption:SetAlpha(.2+.8*progress)
  end
 end
 r.hot:SetAlpha(.87+.13*pulse)
 point(r.pointer,r.index,62+5*math.sin(pulse*math.pi))
 r.last:SetAlpha(.36*pulse*pulse)
 local size=44+6*math.sin(pulse*math.pi)
 r.buttons[r.index].badge:SetSize(size,size)
 if r.flash>=.12 and r.elapsed>=.15 then
  r.last:Hide()
  r:SetScript('OnUpdate',nil)
 end
end
local function clickSector(b)
 if P.open and P.tool and P.tool.wheel and not InCombatLockdown() then
  P.tool.index=b.index;P:Act('select')
 end
end
local function enterSector(b)
 if P.open and P.tool and P.tool.wheel and b.index~=P.tool.index and not InCombatLockdown() then
  P.tool.index=b.index;P:DrawTools()
 end
end
local function buildDial(p)
 local r=p.NewFrame('Frame',nil,p.frame)
 r:SetPoint('CENTER',p.frame,'TOPLEFT',390,-248);r:SetSize(380,380)
 r.ring=region(r,'BACKGROUND',0)
 if not r.ring.SetRotation or not r.ring.SetTexCoord then r:Hide();return false end
 r.ring:SetPoint('CENTER')
 r.last=region(r,'BORDER',0);r.hot=region(r,'BORDER',1)
 r.w,r.h,r.sw,r.sh,r.distance=geometry(r)
 r.hot:SetSize(r.sw,r.sh);r.last:SetSize(r.sw,r.sh)
 local hub=region(r,'ARTWORK',0)
 art(hub,800,14,176,176);hub:SetSize(116,116);hub:SetPoint('CENTER')
 r.pointer=region(r,'ARTWORK',1)
 art(r.pointer,832,194,40,32);r.pointer:SetSize(29,23)
 local title=toolText(r,138,158,104,23,12,'CENTER')
 title:SetText('CHANNEL');title:SetTextColor(.91,.75,.47)
 r.target=toolText(r,136,179,108,32,18,'CENTER')
 r.target:SetTextColor(1,.9,.62)
 r.help=toolText(r,-170,389,720,26,16,'CENTER')
 r.help:SetTextColor(1,.91,.67)
 r.buttons={}
 for i=1,8 do
  local b=p.NewFrame('Button',nil,r)
  local theta=(i-1)*math.pi/4
  local dx,dy=math.sin(theta),math.cos(theta)
  b.index=i;b:SetPoint('CENTER',dx*131,dy*131);b:SetSize(90,85)
  local badge=region(b,'ARTWORK',0)
  art(badge,528+((i-1)%4)*80,237+math.floor((i-1)/4)*82,64,64)
  local side=i==3 or i==7
  b.dx,b.dy=dx,dy
  b.bx,b.by=side and -dx*5 or -dx*27,side and 14 or -dy*27
  b.badge=badge
  b.caption=b:CreateFontString(nil,'OVERLAY')
  b.caption:SetFont('Fonts\\FRIZQT__.TTF',16,'OUTLINE')
  b.caption:SetJustifyH('CENTER');b.caption:SetSize(98,24)
  local offset=i%2==0 and 11 or 21
  b.caption:SetPoint('CENTER',side and -dx*5 or dx*offset,side and -17 or dy*offset)
  b:SetScript('OnEnter',enterSector);b:SetScript('OnClick',clickSector)
  r.buttons[i]=b
 end
 r:Hide()
 return r
end
function P:HideChannelDial()
 local r=self.channelDial
 if not r or not r.session then return end
 r:SetScript('OnUpdate',nil);r:Hide()
 r.index=nil;r.session=nil
 for _,obj in ipairs(r.hidden) do obj:Show() end
 self.frame:EnableMouse(true)
 r.hidden=nil
 if self.keyboardBattery and self.UpdateBattery then
  self.batteryState=nil;self:UpdateBattery()
 end
end
function P:ShowChannelDial(t)
 if self.channelDial==nil then self.channelDial=buildDial(self) end
 local r=self.channelDial
 if not r then return false end
 local opening=r.session~=t
 if opening then
  self:HideChannelDial()
  r.hidden={}
  -- Hide only the keyboard's own artwork and header. The dial is a
  -- separate child, so all its sectors remain visible and clickable.
  local function mask(obj)
   if obj:IsShown()~=false then obj:Hide();r.hidden[#r.hidden+1]=obj end
  end
  if self.frame.GetRegions then
   for _,obj in ipairs({self.frame:GetRegions()}) do mask(obj) end
  else
   for _,obj in pairs({self.preview,self.studioPaper,self.studioRail,self.frame.pcPaper,self.studioBackground,self.frame.pcTrim,self.frame.pcRule,self.title,self.channel,self.hint,self.hint2,self.keyboardHint}) do mask(obj) end
  end
  mask(self.optionsButton);mask(self.closeButton)
  if self.keyboardBattery then self.keyboardBattery:Hide() end
  self.frame:EnableMouse(false)
  if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
  for _,b in ipairs(self.toolButtons or {}) do b:Hide() end
  r.session=t;r.elapsed=0;r.scale=nil
  r.contrast=self.db.appearance and self.db.appearance.theme=='Contrast'
  local read=C_CVar and C_CVar.GetCVarBool or GetCVarBool
  r.reduced=false
  if read then
   local ok,value=pcall(read,'reducedMotion')
   r.reduced=ok and value
  end
  for i,b in ipairs(r.buttons) do b.caption:SetText(t.items[i].label) end
 end
 if r.index==t.index then return true end
 local old=r.index
 r.previous=old
 if old then point(r.last,old,r.distance*r.scale);r.last:Show() else r.last:Hide() end
 r.index=t.index;r.flash=0
 point(r.hot,t.index,r.distance*(r.scale or 1))
 r.target:SetText(t.items[t.index].label)
 for i,b in ipairs(r.buttons) do
  local on=i==t.index
  b.badge:SetAlpha((on or r.contrast) and 1 or .82)
  b.badge:SetSize(on and 44 or 37,on and 44 or 37)
  if on then b.caption:SetTextColor(1,1,.76)
  elseif r.contrast then b.caption:SetTextColor(1,1,1)
  else b.caption:SetTextColor(1,.83,.5) end
 end
 if r.reduced then animate(r,1) else animate(r,0);r:SetScript('OnUpdate',animate) end
 r:Show()
 return true
end

function P:ToolChrome(t)
 if not self.toolHeader then
  local top=self.NewFrame('Frame',nil,self.frame);self.toolHeader=top
  top:SetSize(740,38);top:SetPoint('TOPLEFT',20,-163)
  self.toolHeading=toolText(top,0,0,535,38,19,'LEFT');self.toolHeading:SetTextColor(1,.84,.43)
  self.toolPage=toolText(top,535,0,205,38,15,'RIGHT');self.toolPage:SetTextColor(.72,.82,.92)
  local hub=self.NewFrame('Frame',nil,self.frame);self.toolHub=hub
  hub:SetSize(224,80);hub:SetPoint('TOPLEFT',278,-278)
  self.toolHubFill=hub:CreateTexture(nil,'BACKGROUND');self.toolHubFill:SetAllPoints()
  self.toolHubFill:SetColorTexture(.085,.125,.175,1)
  local line=toolText(hub,2,6,220,23,14,'CENTER')
  line:SetText('PREVIEW');line:SetTextColor(.65,.90,.88)
  self.toolTarget=toolText(hub,2,30,220,42,24,'CENTER');self.toolTarget:SetTextColor(1,.86,.49)
 end
 self.toolHeader:Show()
 self.toolHeading:SetText(t.title)
 self.toolPage:SetText(#t.items>10 and ('Page '..math.ceil(t.index/10)..' of '..math.ceil(#t.items/10)) or (t.index..' / '..#t.items))
 if t.wheel then
  if self.TrimHub then self:TrimHub() end
  self.toolHub:Show();self.toolTarget:SetText(t.items[t.index].label)
 else self.toolHub:Hide() end
end
function P:DrawTools()
 local t=self.tool
 if not t.items[t.index].bagItem then self:HideBagDetail() end
 for _,row in ipairs(self.keys) do for _,button in ipairs(row) do button:Hide() end end
 self.sendButton:Hide()
 if not t.wheel then self:HideChannelDial() end
 if not (t.wheel and self:ShowChannelDial(t)) then
  self:DrawToolRows(t)
 end
 self:ToolHints(t)
end
function P:DrawToolRows(t)
 self:ToolChrome(t)
 self.toolButtons=self.toolButtons or {}
 local first=math.floor((t.index-1)/10)*10+1
 for i=1,10 do
  local button=self.toolButtons[i]
  if not button then
   button=self.NewFrame('Button',nil,self.frame)
   button.fill=button:CreateTexture(nil,'BACKGROUND');button.fill:SetAllPoints()
   button.text=button:CreateFontString(nil,'OVERLAY');button.text:SetFont('Fonts\\FRIZQT__.TTF',17,'OUTLINE')
   if self.MenuRow then self:MenuRow(button) end
   button.text:SetPoint('CENTER')
   button:SetScript('OnEnter',function(b)
    if P.tool and b:IsShown() and P.tool.index~=b.index and P.tool.items[b.index] and not InCombatLockdown() then
     P.tool.index=b.index;P:DrawTools()
    end
   end)
   button:SetScript('OnClick',function(b)
    if P.tool and P.tool.items[b.index] then P.tool.index=b.index;P:Act('select') end
   end)
   if button.EnableMouseWheel then
    button:EnableMouseWheel(true)
    button:SetScript('OnMouseWheel',function(_,delta)
     if P.tool and not P.tool.wheel and #P.tool.items>10 then P:Act(delta>0 and 'channel' or 'suggest') end
    end)
   end
   self.toolButtons[i]=button
  end
  local j=first+i-1;button.index=j
  local item=t.items[j]
  if button.itemArt then button.itemArt:Hide() end
  if not item then button:Hide() else
   local w,h,x,y=364,43,202+376*((i-1)%2),223+48*math.floor((i-1)/2)
   if t.wheel then
    local angle=(i-1)*math.pi/4
    x,y=390+268*math.sin(angle),318-96*math.cos(angle)
    w,h=160,44
   end
   button:ClearAllPoints();button:SetPoint('CENTER',self.frame,'TOPLEFT',x,-y)
   button:SetSize(w,h);button.text:ClearAllPoints()
   button.text:SetPoint('CENTER',item.bagItem and 19 or 0,0)
   button.text:SetSize(w-(item.bagItem and 62 or 24),h-2);button.text:SetJustifyH(t.wheel and 'CENTER' or 'LEFT')
   button.text:SetText(short(item.label,t.wheel and 15 or 52))
   self:PaintKey(button,t.index==j,false)
   if item.bagItem then self:DrawBagIcon(button,item.bagItem) end
   button:Show()
  end
 end
end
function P:ToolHints(t)
 local item=t.items[t.index].bagItem
 if item then self:ShowBagDetail(item,t.index) end
 self.hint:SetTextColor(1,.9,.64)
 local wheelHint=({Whisper='Choose a character to whisper.', ['Battle.net']='Choose a Battle.net friend.',Recent='Pick a recent conversation.'})[t.items[t.index].label]
 self.hint:SetText(t.wheel and (wheelHint or 'Switch your draft to '..t.items[t.index].label..'.') or short(t.items[t.index].label,78))
 local ps=self:ControllerBindingMode()=='sony'
 local controls=self:PadGlyph('PAD1',ps and 'Cross' or 'A')..' choose     '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..' back'
 local pages=#t.items>10 and (ps and 'L1 / R1 page     ' or 'LB / RB page     ') or ''
 if t.wheel and self.channelDial and self.channelDial.session==t then
  self.channelDial.help:SetText('Right stick     '..controls)
 end
 self.hint2:SetText((t.wheel and 'Right stick to point     D-pad to rotate     ' or 'D-pad to move     '..pages)..controls)
 local help
 if t.title=='Whisper a friend' or t.title=='Battle.net whispers' then
  help=self:GetText():match('^%s*/') and 'Clear the slash command before typing a private message.' or 'Choose a recipient, then type or hold PTT. Only Send posts the whisper.'
 elseif t.title=='Link a bag item' then
  if item and self.bagChanged then help='Item moved. Reopen Items to refresh the list.'
  elseif self:BagRouteBlocked() then help='Battle.net selected. Choose a WoW chat or character whisper to send item links.'
  else help='Highlight to inspect. Choose to link in your draft. Items stay in your bags.' end
 elseif t.title=='Mail to a friend' then
  local row=t.items[t.index]
  help=row.unavailable and 'Select to refresh. Mail needs a WoW character on this version and region.'
   or row.review and 'Choose to review this character. Check the realm before setting To.'
   or 'Choose a character to fill To. Only WoW sends the mail.'
 elseif t.title=='Mail to a character' then help='Choose the name, then confirm with Set To.'
 elseif t.wheel then help='Selecting a destination does not send your message.'
 elseif t.title=='Quick messages' then
  help=t.index<=6 and 'Insert into your draft, then review before sending.' or t.index==7 and 'Choose a slot to replace with your draft.' or 'Review before restoring all six phrases.'
 elseif t.back then help='Go back to the previous menu.'
 else help='Go back to your draft.' end
 self.keyboardHint:SetText(help)
 if self.WarcraftTheme and self:WarcraftTheme() then self.keyboardHint:SetTextColor(1,.82,.43) else self.keyboardHint:SetTextColor(.47,.94,.86) end
end
function P:ToolAction(action)
 local t=self.tool
 if not t then return end
 if action=='close' then
  if t.back then t.back() else self:CloseTools() end
 elseif action=='select' then
  local choice=t.items[t.index]
  if choice then choice.run() end
 else
  local step=({up=-2,down=2,left=-1,right=1,channel=-10,suggest=10})[action]
  if not step then return end
  if t.wheel then
   t.index=(t.index-1+(step<0 and -1 or 1))%#t.items+1
  else t.index=math.min(#t.items,math.max(1,t.index+step)) end
  self:DrawTools()
 end
end
function P:ToolStick(x,y)
 local t=self.tool
 if not t then return false end
 if not t.wheel or x*x+y*y<.36 then return true end
 local index,best=1,-2
 for i=1,8 do
  local angle=(i-1)*math.pi/4
  local score=x*math.sin(angle)+y*math.cos(angle)
  if score>best then index=i;best=score end
 end
 if t.index~=index then t.index=index;self:DrawTools() end
 return true
end
function P:ChooseRoute(kind,target,reply)
 if not self.open or self.searchField or self.tvActionFailed or InCombatLockdown() then return end
 local previous=self.voiceLastChannel
 self:RememberVoiceChannel(kind,target,reply)
 local command,label=self:VoiceDestination()
 local chosen=self.voiceLastChannel
 if not command or not chosen or chosen.target~=target or chosen.chatType~=kind and not (chosen.chatType=='REPLY' and chosen.replyType==kind) then
  self.voiceLastChannel=previous;self:RefreshDestination();self:VoiceChannelNotice(label or 'Destination unavailable.');return
 end
 self.routeConfirm=nil;self:CloseTools();self:VoiceChannelNotice(label);return true
end
-- A snapshot keeps selection stable while WoW reorders the friends list.
-- Recheck the selected identity at confirmation, never whisper by list index.
local function friendCount(fn)
 if type(fn)~='function' then return 0 end
 local ok,n=pcall(fn)
 if not ok or issecretvalue and issecretvalue(n) or type(n)~='number' or n<1 then return 0 end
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
function P:FriendWhispers(accountsOnly,back)
 if not self.open or self.searchField or self.inviteReady or self.invitePicking or self.tvActionFailed or InCombatLockdown() then return end
 local list,seen={},{}
 local function add(key,name,label,rank,run)
  if seen[key] then return end
  seen[key]=true
  list[#list+1]={label=label,sort=name:lower(),rank=rank,run=run}
 end
 local function retry(message)
  self:FriendWhispers(accountsOnly,back)
  if self.tool then self.keyboardHint:SetText(message) end
 end
 local wowCount=not accountsOnly and friendCount(C_FriendList and C_FriendList.GetNumFriends) or 0
 for i=1,wowCount do
  local ok,name=pcall(characterAt,i)
  if ok and name then
   add('w'..name:lower(),name,'WoW  -  '..name,1,function()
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
    self:ChooseRoute('BN_WHISPER',id)
   end)
  end
 end
 table.sort(list,function(a,b)
  if a.rank~=b.rank then return a.rank<b.rank end
  if a.sort~=b.sort then return a.sort<b.sort end
  return a.label<b.label
 end)
 if #list==0 then
  local label=accountsOnly and 'No BattleTags available  -  Refresh' or 'No friends available  -  Refresh'
  list[1]=entry(label,function() self:FriendWhispers(accountsOnly,back) end)
 end
 self:Tools(accountsOnly and 'Battle.net whispers' or 'Whisper a friend',list,false,back)
end

local function leader()
 local panel=LFGListFrame and LFGListFrame.SearchPanel
 if not panel or not panel.IsVisible or not panel:IsVisible() or not C_LFGList or not C_LFGList.GetSearchResultInfo then return end
 local id=panel.selectedResult
 if not id or issecretvalue and issecretvalue(id) then return end
 local result=C_LFGList.GetSearchResultInfo(id)
 if result and not result.isDelisted and safe(result.leaderName) then return result.leaderName,id end
end
function P:Recipients(kind)
 local list,seen={},{}
 local function add(label,name,reply,valid)
  if not safe(label) or not name then return end
  local tag=reply..tostring(name)
  if seen[tag] then return end
  seen[tag]=true
  list[#list+1]=entry(label,function()
   if valid and not valid() then self:VoiceChannelNotice('Selection changed. Choose again.');self:CloseTools();return end
   self:ChooseRoute('REPLY',name,reply)
  end)
 end
 if kind=='Whisper' then
  local ok,name,id=pcall(leader)
  if ok and name then add('Group leader - '..name,name,'WHISPER',function() local valid,n,k=pcall(leader);return valid and n==name and id==k end) end
  if UnitIsPlayer and UnitIsPlayer('target') and UnitFullName then
   local n,r=UnitFullName('target')
   if safe(n) then
    local key=n..(safe(r) and '-'..r or '')
    add('Target - '..key,key,'WHISPER',function()
     local a,b=UnitFullName('target')
     return UnitIsPlayer('target') and safe(a) and a..(safe(b) and '-'..b or '')==key
    end)
   end
  end
  local valid,roster=pcall(self.InviteRoster,self)
  if valid and type(roster)=='table' then for _,v in ipairs(roster) do if not v.accountID and not v.reason and safe(v.name) then add(v.name,v.name,'WHISPER') end end end
  local draft=self:GetText()
  if draft:match('^[%a\128-\255]+%-?[%a\128-\255]*$') and #draft<=64 then
   list[#list+1]=entry('Use typed name - '..draft,function()
    if self:GetText()==draft and self:ChooseRoute('WHISPER',draft) then self:SetText('') end
   end)
  end
 elseif kind=='Battle.net' then
  return self:FriendWhispers(true,function() self:Wheel() end)
 end
 if kind=='Recent' then
  for _,r in ipairs(self:VoiceReplyChoices()) do
   local check
   if r.replyType=='BN_WHISPER' then
    local who=self:FindBNetRecipient(r.target)
    if who then local id,g=who.id,who.generation;check=function() return self:BNetVoiceRoute(id,g) end end
   end
   if r.replyType~='BN_WHISPER' or check then add(r.label,r.target,r.replyType,check) end
  end
 end
 self:Tools(kind,list,false,function() self:Wheel() end)
end
function P:Wheel()
 if self.searchField then return end
 local list={}
 for _,v in ipairs({{'Say','SAY'},{'Party','PARTY'},{'Guild','GUILD'},{'Raid','RAID'},{'Trade','CHANNEL'},{'Whisper'},{'Battle.net'},{'Recent'}}) do
  local label,kind=v[1],v[2]
  list[#list+1]=entry(label,function()
   if not kind then self:Recipients(label)
   elseif kind=='CHANNEL' then
    local id=self:QuickTradeChannel()
    if not id then self:VoiceChannelNotice('Trade is unavailable here.');return end
    self:ChooseRoute(kind,id)
   else self:ChooseRoute(kind) end
  end)
 end
 self:Tools('Choose a destination',list,true)
end
function P:QuickMenu(save)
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
  entries[7]=entry('Save draft to a slot',function() self:QuickMenu(true) end)
  entries[8]=entry('Restore defaults...',function()
   self:Tools('Replace all six saved phrases?',{entry('Keep phrases',function() self:QuickMenu() end),entry('Restore defaults',function() self:Studio().quick={};self:QuickMenu() end)})
  end)
 end
 self:Tools(save and 'Replace a slot with your current draft' or 'Quick messages',entries,false,save and function() self:QuickMenu() end)
end
function P:EditMenu()
 local list={}
 local function add(label,fn) list[#list+1]=entry(label,fn) end
 for _,v in ipairs({{'Previous word','backWord'},{'Next word','nextWord'},{'Cursor left','prev'},{'Cursor right','next'},
  {'Select word','word'},{'Select all','all'},{'Delete word','delWord'},{'Copy','copy'},{'Undo','undo'},{'Redo','redo'},
  {'Cut','cut'},{'Paste','paste'},{'Start of text','start'},{'End of text','end'},{'Clear','clear'}}) do
  local action=v[2]
  add(v[1],function()
   self:Edit(action)
   if action=='all' or action=='word' then self:CloseTools() end
  end)
 end
 if self.model.multiline then add('New line',function() self:Edit('insert','\n') end) end
 add('Done editing',function() self:CloseTools() end)
 if not self.searchField then
  add('Suggestions',function() self:Corrections() end)
  add('Recall sent drafts',function() self:HistoryMenu() end)
  add('Voice editing & dictionary',function() self:CorrectionOptions() end)
  add('Shortcuts & layout',function() self:ShortcutMenu() end)
 end
 self:Tools('Edit draft',list)
end
function P:Corrections()
 local list={}
 for i,r in ipairs(self:WordAlternatives()) do
  if i>8 then break end
  local word=r.name
  list[#list+1]=entry(word,function() self:CloseTools();self:Edit('insert',word) end)
 end
 self:Tools('Select a word first, or speak to replace it',list,false,function() self:EditMenu() end)
end
function P:CorrectionOptions()
 local opt=self:Studio();local list={}
 local function option(name,fn) list[#list+1]=entry(name,function() fn();if self.WriteChatWords then self:WriteChatWords() end;self:CorrectionOptions() end) end
 option('Draft commands  '..(opt.commands and 'On' or 'Off'),function() opt.commands=not opt.commands end)
 option('Punctuation  '..(opt.punctuation or 'model'),function()
  opt.punctuation=({model='sentence',sentence='plain',plain='model'})[opt.punctuation or 'model'] or 'model'
 end)
 local pair=not self.searchField and self.model.pair
 if pair then
  option('Remember '..pair[1]..' > '..pair[2],function()
   local n=0;for _ in pairs(opt.dictionary) do n=n+1 end
   if n<60 or opt.dictionary[pair[1]] then opt.dictionary[pair[1]]=pair[2];self.model.pair=nil
   else self:VoiceChannelNotice('Remove a correction first.') end
  end)
 end
 local keys={}
 for k,v in pairs(opt.dictionary) do if safe(k) and safe(v) then keys[#keys+1]=k end end
 table.sort(keys)
 for _,k in ipairs(keys) do local key=k;option('Forget '..key..' > '..opt.dictionary[key],function() opt.dictionary[key]=nil end) end
 self:Tools('Draft speech only - changes save immediately',list,false,function() self:EditMenu() end)
end

function P:HistoryMenu()
 if not self.open or self.searchField then return end
 self:RefreshDestination()
   local history={}
   for _,h in ipairs(self.sentDrafts or {}) do
    local text=h.text
    local route=h.route
    if route==self.displayRoute then history[#history+1]=entry(text,function()
     self:CloseTools()
     if route==self.displayRoute then self:Edit('insert',text) else self:VoiceChannelNotice('Destination changed. Open history again.') end
    end) end
   end
   self:Tools('Sent here this session',history,false,function() self:EditMenu() end)
end

-- Bag links are temporary attachments. Keep Blizzard markup out of editable text,
-- saved drafts, the speech transport, history and user-defined phrases.
local function secretItem(v) return issecretvalue and issecretvalue(v) end
local function bagSlot(bag,slot)
 if not C_Container or not C_Container.GetContainerItemLink or not C_Container.GetContainerNumSlots
  or secretItem(bag) or secretItem(slot) or type(bag)~='number' or type(slot)~='number'
  or bag<0 or bag>(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) or bag%1~=0 or slot<1 or slot%1~=0 then return end
 local slots=C_Container.GetContainerNumSlots(bag)
 if secretItem(slots) or type(slots)~='number' or slot>slots then return end
 local link=C_Container.GetContainerItemLink(bag,slot)
 if secretItem(link) or type(link)~='string' or #link>255 or link:find('[%c]') then return end
 local body=link:match('^|c%x%x%x%x%x%x%x%x(.-)|r$') or link:match('^|cn[%w_]+:(.-)|r$') or link
 local label=body:match('^|Hitem:%d+[^|]*|h(%[[^|]+%])|h$')
 if label then return {label=label,link=link,bag=bag,slot=slot} end
end
local function sameSlot(v)
 local now=bagSlot(v.bag,v.slot)
 return now and now.link==v.link
end
function P:BagRouteBlocked()
 local v=self.voiceLastChannel
 return v and (v.chatType=='BN_WHISPER' or v.chatType=='REPLY' and v.replyType=='BN_WHISPER')
end
-- Rows are shared with Friends, Edit, and other menus. Reuse one small
-- icon frame per visible row, with its own count and quality border.
local function bagArtwork(v)
 if not sameSlot(v) then return end
 local info=C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(v.bag,v.slot)
 if secretItem(info) or type(info)~='table' then info={} end
 local icon,count,q=info.iconFileID,info.stackCount,info.quality
 if secretItem(icon) or not icon then
  icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(tonumber(v.link:match('item:(%d+)')))
 end
 local color=not secretItem(q) and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
 return not secretItem(icon) and icon,not secretItem(count) and type(count)=='number' and count,color
end
function P:DrawBagIcon(button,v)
 local f=button.itemArt
 if not f then
  f=self.NewFrame('Frame',nil,button);button.itemArt=f
  f:SetSize(34,34);f:SetPoint('LEFT',10,0)
  f.rim=f:CreateTexture(nil,'BACKGROUND');f.rim:SetAllPoints()
  f.icon=f:CreateTexture(nil,'ARTWORK');f.icon:SetPoint('CENTER');f.icon:SetSize(30,30)
  if f.icon.SetTexCoord then f.icon:SetTexCoord(.07,.93,.07,.93) end
  f.count=f:CreateFontString(nil,'OVERLAY');f.count:SetFont('Fonts\\FRIZQT__.TTF',13,'THICKOUTLINE')
  f.count:SetPoint('BOTTOMRIGHT',1,0);f.count:SetTextColor(1,1,1)
 end
 local ok,icon,count,c=pcall(bagArtwork,v)
 f.icon:SetTexture(ok and icon or 134400)
 f.count:SetText(ok and count and count>1 and tostring(count) or '')
 if ok and c then f.rim:SetColorTexture(c.r,c.g,c.b,1)
 else f.rim:SetColorTexture(.65,.55,.37,1) end
 f:Show()
end
function P:HideBagDetail()
 if self.bagTooltip then self.bagTooltip:Hide() end
 self.bagDetail=nil;self.bagChanged=nil
end
local function renderDetail(p,v,index)
 local tip=p.bagTooltip
 if not tip then
  tip=p.NewFrame('GameTooltip','PadChatBagTooltip',UIParent,'GameTooltipTemplate')
  p.bagTooltip=tip
  tip:SetFrameStrata('TOOLTIP');tip:SetClampedToScreen(true)
 end
 local f=p.frame
 tip:SetOwner(f,'ANCHOR_NONE');tip:ClearLines()
 -- Use the exact slot so enchantments, binding and other per-item details
 -- come from the same game tooltip method as the native bag.
 if tip.SetBagItem then tip:SetBagItem(v.bag,v.slot)
 else tip:SetHyperlink(v.link) end
 tip:Show()
 local scale=f:GetEffectiveScale()/tip:GetEffectiveScale()
 local left=f:GetLeft()*scale
 local right=UIParent:GetWidth()*UIParent:GetEffectiveScale()/tip:GetEffectiveScale()-f:GetRight()*scale
 local w=tip:GetWidth()+12
 tip:ClearAllPoints()
 if right>=w or left>=w then
  if right>=left then tip:SetPoint('LEFT',f,'RIGHT',10,0)
  else tip:SetPoint('RIGHT',f,'LEFT',-10,0) end
 -- Narrow viewports: cover only the opposite column, never the selection.
 elseif index%2==1 then tip:SetPoint('LEFT',f,'CENTER',6,0)
 else tip:SetPoint('RIGHT',f,'CENTER',-6,0) end
end
function P:ShowBagDetail(v,index)
 if self.bagDetail==v and self.bagTooltip and self.bagTooltip:IsShown() then return end
 self:HideBagDetail()
 if not self.open or self.tvActionFailed or InCombatLockdown() then return end
 if not sameSlot(v) then self.bagChanged=true;return end
 if pcall(renderDetail,self,v,index) then self.bagDetail=v else self:HideBagDetail() end
end
function P:RefreshBagDetails()
 local t=self.tool
 if not t or not self.open or t.title~='Link a bag item' or InCombatLockdown() then return end
 self:HideBagDetail()
 -- Do not reorder a live selection as inventory changes.
 self:DrawTools()
end
function P:CanAddItem()
 return self.open and not (CursorHasItem and CursorHasItem()) and not self.invitePicking and not self.searchField and not self.inviteReady and not self.tool
  and not self.tvActionFailed and not InCombatLockdown() and not self:StudioModal() and not GetCurrentKeyBoardFocus()
end
function P:AttachItem(v)
 if not self:CanAddItem() then return end
 if not sameSlot(v) then self:VoiceChannelNotice('Bag item changed. Choose it again.');return end
 if self:GetText():match('^%s*/') then self:VoiceChannelNotice('Clear the slash command before linking items.');return end
 self.bagLinks=self.bagLinks or {}
 local size=#self:GetText()+#v.link+1
 for _,old in ipairs(self.bagLinks) do size=size+#old.link+1 end
 if size>255 or #self.bagLinks>=3 then self:VoiceChannelNotice('Shorten your draft or remove an item first.');return end
 self.bagLinks[#self.bagLinks+1]=v
 self.routeConfirm=nil
 self:Refresh()
end
function P:BagItemMenu()
 if not self:CanAddItem() then return end
 local list,seen={},{}
 if self.bagLinks then
  list[1]=entry('Remove last item',function()
   table.remove(self.bagLinks)
   if #self.bagLinks==0 then self.bagLinks=nil end
   self:CloseTools()
  end)
 end
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  local slots=C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)
  if not secretItem(slots) and type(slots)=='number' then
   for slot=1,slots do
    local v=bagSlot(bag,slot)
    if v and not seen[v.link] then
     seen[v.link]=true
     local row=entry(v.label:sub(2,-2),function() self:CloseTools();self:AttachItem(v) end)
     row.bagItem=v;list[#list+1]=row
    end
   end
  end
 end
 self:Tools('Link a bag item',list)
end
-- Keep item linking entirely within PadChat. The native More Actions
-- menu also owns destructive bag actions and controller focus.
function P:ItemMacro(prefix,text)
 if not prefix or prefix:match('^/bnw ') or text:match('^%s*/') then
  self:VoiceChannelNotice('Choose a WoW chat channel and clear any slash command first.');return
 end
 local msg=prefix..(text:match('%S') and ' '..text or '')
 for _,v in ipairs(self.bagLinks) do
  if not sameSlot(v) then self:VoiceChannelNotice('Bag changed. Remove the link in Items and select it again.');return end
  msg=msg..' '..v.link
 end
 if #msg>255 then self:VoiceChannelNotice('Message with links is too long. Shorten it before sending.');return end
 return msg
end

-- A post-hook on HandleModifiedItemClick cannot prevent a stack split. Offer a
-- dedicated click target over the hovered native slot only during Shift.
local function linkMode(p)
 return IsShiftKeyDown and IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown()
  and not (IsKeyDown and (IsKeyDown('PADLTRIGGER') or IsKeyDown('PADRTRIGGER')))
  and p:CanAddItem()
end
local function hoveredItem(b)
 if not b or secretItem(b) or b.IsForbidden and b:IsForbidden() or not b.GetBagID or not b.GetID or not b.IsMouseOver or not b.GetRect or not b.GetEffectiveScale
  or not b.IsVisible or not b:IsVisible() or not b:IsMouseOver() then return end
 local bag,slot=b:GetBagID(),b:GetID()
 return bagSlot(bag,slot)
end
function P:PollBagLink()
 local cover=self.bagCover
 if not GetMouseFoci or not linkMode(self) then if cover and cover.slot then cover:Hide() end;return end
 local foci=GetMouseFoci()
 local under=foci and foci[1]
 if not under or secretItem(under) then if cover then cover:Hide() end;return end
 if under==cover then
  if not cover.slot or not cover.owner:IsVisible() or not cover.owner:IsMouseOver() then cover:Hide() end
  return
 end
 local v=hoveredItem(under)
 if not v then if cover and cover.slot then cover:Hide() end;return end
 if not cover then
  cover=self.NewFrame('Button',nil,UIParent);cover:Hide();self.bagCover=cover
  cover:SetFrameStrata('DIALOG');cover:RegisterForClicks('LeftButtonUp')
  if cover.SetPassThroughButtons then cover:SetPassThroughButtons('RightButton','MiddleButton','Button4','Button5') end
  local bg=cover:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.02,.22,.21,.72)
  local text=cover:CreateFontString(nil,'OVERLAY');text:SetFont('Fonts\\FRIZQT__.TTF',12,'OUTLINE')
  text:SetPoint('CENTER');text:SetText('Link');text:SetTextColor(1,.9,.6)
  cover:SetScript('OnHide',function(b) b.owner=nil;b.slot=nil end)
  cover:SetScript('OnClick',function(b)
   if not b.slot or not linkMode(self) then b:Hide();return end
   local item=hoveredItem(b.owner)
   if item and item.bag==b.slot.bag and item.slot==b.slot.slot and item.link==b.slot.link then self:AttachItem(item)
   else b:Hide() end
  end)
 end
 local left,bottom,w,h=under:GetRect()
 if secretItem(left) or not left or secretItem(bottom) or secretItem(w) or secretItem(h) then cover:Hide();return end
 local scale=under:GetEffectiveScale()/UIParent:GetEffectiveScale()
 cover.owner=under;cover.slot=v
 cover:ClearAllPoints();cover:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',left*scale,bottom*scale)
 cover:SetSize(w*scale,h*scale);cover:Show()
end

