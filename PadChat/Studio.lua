local _,P=...
local palettes={
 Warcraft={{.063,.057,.053},{.18,.19,.21},{.42,.075,.05},{.49,.19,.04},{.08,.08,.09}},
 Dark={{.035,.054,.082},{.115,.165,.235},{.035,.31,.30},{1,.78,.32},{.085,.125,.175}},
 Classic={{.105,.065,.035},{.30,.22,.12},{.43,.21,.06},{1,.79,.29},{.18,.115,.065}},
 Contrast={{0,0,0},{.14,.14,.15},{.05,.24,.50},{1,1,.15},{.04,.04,.04}}
}
local trimCoords={
 picker={9,9,768,528},
 banner={11,11,764,44},
 hub={3,548,744,106},
 frame={3,3,780,540},
 paper={3,548,744,106},
 rule={3,660,740,14},
 k60Idle={3,681,60,50},
 k100Idle={69,681,100,50},
 k160Idle={175,681,160,50},
 k242Idle={341,681,242,50},
 k364Idle={589,681,364,50},
 k736Idle={3,850,736,50},
 k60Red={3,737,60,50},
 k100Red={69,737,100,50},
 k160Red={175,737,160,50},
 k242Red={341,737,242,50},
 k364Red={589,737,364,50},
 k736Red={3,906,736,50},
 k60Gold={3,793,60,50},
 k100Gold={69,793,100,50},
 k160Gold={175,793,160,50},
 k242Gold={341,793,242,50},
 k364Gold={589,793,364,50},
 k736Gold={3,962,736,50},
}
-- One cached, non-interactive region per surface. Reuse it across redraws and themes.
local function trim(parent,slot,name,layer,x,y,w,h)
 if not parent then return end
 local t=parent[slot]
 if not name then
  if t and t.pcDesign then t:Hide();t.pcDesign=nil end
  return
 end
 if not t then
  t=parent:CreateTexture(nil,layer or 'ARTWORK',nil,3)
  parent[slot]=t
  if not t.SetTexCoord then return end
  if x then t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h) else t:SetAllPoints() end
  t:SetTexture('Interface\\AddOns\\PadChat\\WarcraftTrim')
 end
 if not t.SetTexCoord then return end
 if t.pcDesign~=name then
  local box=trimCoords[name]
  local u,v=box[1],box[2]
  t:SetTexCoord(u/1024,(u+box[3])/1024,v/1024,(v+box[4])/1024)
  t.pcDesign=name;t:Show()
 end
end
function P:WarcraftTheme(a)
 a=a or self.db and self.db.appearance
 return not a or not palettes[a.theme] or a.theme=='Warcraft'
end
local function buttonSkin(b,on,focused,accent,w,layer)
 if not b then return end
 if not on then trim(b,'pcTrim');return end
 w=w or b.optionRect and b.optionRect.w or b:GetSize()
 local size=w<77 and 60 or w<126 and 100 or w<202 and 160 or w<302 and 242 or w<520 and 364 or 736
 trim(b,'pcTrim','k'..size..(focused and 'Gold' or accent and 'Red' or 'Idle'),layer)
end
function P:TrimPicker(f,on)
 trim(f,'pcTrim',on and 'picker','BORDER')
 trim(f,'pcBanner',on and 'banner','BORDER',0,0,768,74)
 trim(f,'pcRule',on and 'rule',nil,14,441,740,14)
 for _,b in ipairs({f.filter,f.back,f.prev,f.next}) do buttonSkin(b,on,false,true) end
 for _,row in ipairs(f.rows) do
  if row.index then buttonSkin(row,on,row.index==self.inviteIndex,false,736,'BORDER') end
 end
end
function P:TrimHub()
 trim(self.toolHub,'pcTrim',self:WarcraftTheme() and 'hub','BORDER')
end
local function paintTrim(p,on)
 trim(p.frame,'pcTrim',on and 'frame','BORDER')
 trim(p.frame,'pcPaper',on and 'paper',nil,18,54,744,106)
 trim(p.frame,'pcRule',on and 'rule',nil,20,439,740,14)
 if on and p.frame and p.frame.pcRule and p.frame.pcRule.ClearAllPoints then
  p.frame.pcRule:ClearAllPoints();p.frame.pcRule:SetPoint('BOTTOMLEFT',20,87)
 end
 buttonSkin(p.optionsButton,on,false,true,100)
 buttonSkin(p.closeButton,on,false,true,100)
 trim(p.optionsFrame,'pcTrim',on and 'frame','BORDER')
 trim(p.optionsFrame,'pcPaper',on and 'paper',nil,20,379,740,78)
 trim(p.optionsFrame,'pcRule',on and 'rule',nil,20,455,740,14)
 trim(p.uxModalFrame,'pcTrim',on and 'frame','BORDER')
 trim(p.voiceCaptureFrame,'pcTrim',on and 'frame','BORDER')
 if p.channel then
  if on then p.channel:SetTextColor(1,.88,.55) else p.channel:SetTextColor(.47,.94,.86) end
 end
end

-- These textures live on existing controls and never receive input.
function P:MenuCrest(parent,x,y,size)
 local t=parent:CreateTexture(nil,'ARTWORK')
 t:SetTexture('Interface\\AddOns\\PadChat\\PadChatIconWarcraft')
 t:SetPoint('TOPLEFT',x,y);t:SetSize(size,size)
end
function P:MenuEdge(parent)
 local rim=parent:CreateTexture(nil,'BORDER')
 rim:SetPoint('TOPLEFT',0,0);rim:SetPoint('TOPRIGHT',0,0);rim:SetHeight(2)
 rim:SetColorTexture(.77,.61,.29,1)
end
function P:MenuRow(b)
 b.menuRim=b:CreateTexture(nil,'BORDER')
 b.menuRim:SetAllPoints()
 b.menuInset=b:CreateTexture(nil,'ARTWORK')
 b.menuInset:SetPoint('TOPLEFT',1,-1);b.menuInset:SetPoint('BOTTOMRIGHT',-1,1)
 b.menuMark=b:CreateTexture(nil,'ARTWORK',nil,1)
 b.menuMark:SetPoint('TOPLEFT',0,0);b.menuMark:SetPoint('BOTTOMLEFT',0,0);b.menuMark:SetWidth(8)
end
function P:PaintKey(b,focus,accent,a)
 local opt=a or self.db and self.db.appearance or {}
 local wow=self:WarcraftTheme(opt)
 buttonSkin(b,wow,focus,accent or b==self.optionClose)
 local pal=palettes[opt.theme] or palettes.Warcraft
 if wow then
  local c=pal[focus and 4 or accent and 3 or 2]
  if b.fill then b.fill:SetColorTexture(c[1],c[2],c[3],1) end
  if b.menuRim then
   b.menuRim:SetColorTexture(.77,.56,.25,1)
   b.menuInset:SetColorTexture(c[1],c[2],c[3],1)
   b.menuMark:SetColorTexture(1,.8,.24,focus and 1 or 0)
  end
  if focus then b.text:SetTextColor(1,1,.87)
  elseif accent or b==self.optionClose then b.text:SetTextColor(1,.87,.48)
  elseif b.emptyChoice then b.text:SetTextColor(.78,.75,.7)
  else b.text:SetTextColor(1,.95,.82) end
  return
 end
 if b.menuRim then
  local contrast=opt.theme=='Contrast'
  local c=focus and (contrast and pal[4] or {.31,.21,.085}) or pal[accent and 3 or 2]
  local edge=focus and pal[4] or accent and {.38,.91,.81} or opt.theme=='Classic' and {.49,.37,.23} or {.24,.33,.43}
  b.menuRim:SetColorTexture(edge[1],edge[2],edge[3],1)
  b.menuInset:SetColorTexture(c[1],c[2],c[3],1)
  b.menuMark:SetColorTexture(edge[1],edge[2],edge[3],focus and 1 or 0)
  if focus and contrast then b.text:SetTextColor(.04,.04,.04)
  elseif focus then b.text:SetTextColor(1,.91,.64)
  elseif accent then b.text:SetTextColor(.81,1,.96)
  elseif b.emptyChoice then b.text:SetTextColor(.74,.81,.87)
  else b.text:SetTextColor(.97,.97,.95) end
  return
 end
 local c=pal[focus and 4 or accent and 3 or 2]
 b.fill:SetColorTexture(c[1],c[2],c[3],1)
 if focus then b.text:SetTextColor(.06,.04,.01)
 elseif opt.theme=='Classic' then b.text:SetTextColor(1,.92,.72)
 else b.text:SetTextColor(1,1,1) end
end
local function panel(texture,c,alpha)
 if texture then texture:SetColorTexture(c[1],c[2],c[3],alpha or 1) end
end
function P:PaintStudio(a)
 local pal=palettes[a.theme] or palettes.Warcraft
 paintTrim(self,self:WarcraftTheme(a))
 panel(self.studioBackground,pal[1],a.opacity or .98)
 panel(self.studioPaper,pal[5])
 panel(self.settingsBackground,pal[1],.99)
 panel(self.settingsNotice,pal[5])
 panel(self.settingsDialog,pal[1])
 panel(self.toolHubFill,pal[5])
end
-- Use the same row budget for list views. Keyboard, wheels, fixed-size
-- amount dialogs and purchase confirmations keep their own geometry.
function P:ListLines(t,capacity)
 if not t or t.wheel or t.order or t.auction=='ahOrder' or t.auction=='ahClear' then return 5 end
 if t.book then return self.searchField and self.searchField.market and capacity or 5 end
 if t.items[1] and t.items[1].editHint and #t.items<=8 then return 5 end
 local available=math.ceil(#t.items/(t.auction and 1 or 2))
 return math.min(capacity,math.max(5,available))
end
function P:PlaceKeyboard()
 if not self.frame or InCombatLockdown() then return end
 local f,a=self.frame,self.AppearanceSettings and self:AppearanceSettings() or self.db.appearance or {}
 local w=UIParent.GetWidth and UIParent:GetWidth() or 1024
 local h=UIParent.GetHeight and UIParent:GetHeight() or 768
 local book=self.tool and self.tool.book
 self.listCapacity=P.RecipeRows(a.keyboardSize,h)
 local rows=self:ListLines(self.tool,self.listCapacity)
 if self.tool then self.tool.pageSize=rows*(self.tool.auction and 1 or 2) end
 if book and book.lines~=rows then
  book.lines=rows;book.slot=nil;book.partSlot=nil;book.firstPart=nil
 end
 local height=300+48*rows
 if self.panelHeight~=height then
  self.panelHeight=height;f:SetSize(780,height)
  for i,label in ipairs({self.hint,self.hint2,self.keyboardHint}) do
   label:ClearAllPoints();label:SetPoint('TOP',0,84-height-(i-1)*24)
  end
 end
 local scale=math.max(.15,math.min(a.keyboardSize or 1,(w-24)/780,(h-24)/height))
 local tv=a.keyboardSize==1.3
 if self.tvMode~=tv then
  self.tvMode=tv
  local function font(line,normal,large)
   if line and line.SetFont then line:SetFont('Fonts\\FRIZQT__.TTF',tv and large or normal,'OUTLINE') end
  end
  font(self.preview,18,20);font(self.hint,15,17);font(self.hint2,14,16);font(self.keyboardHint,14,16)
  for _,line in ipairs({self.hint,self.hint2,self.keyboardHint}) do
   if line.SetWordWrap then line:SetWordWrap(false) end
   line:SetSize(740,tv and 23 or 20)
  end
 end
 if self.model.numeric and not tv and a.compact~=false then scale=math.min(scale,.80) end
 if f.SetScale then f:SetScale(scale) end
 if not self.searchField and self.sendButton and self.sendButton.SetScale then self.sendButton:SetScale(scale) end
 self:PaintStudio(a)
 f:ClearAllPoints()
 local pos=a.anchor or 'LOW'
 if pos=='LOW' and height*scale+125<=h-12 then f:SetPoint('BOTTOM',UIParent,'BOTTOM',0,125/scale)
 elseif pos=='TOP' then f:SetPoint('TOP',UIParent,'TOP',0,-16/scale)
 elseif pos=='LEFT' or pos=='RIGHT' then f:SetPoint(pos,UIParent,pos,(pos=='LEFT' and 16 or -16)/scale,0)
 else f:SetPoint('CENTER',UIParent,'CENTER',0,0) end
end
function P:PadGlyph(key,fallback)
 if type(GetBindingText)=='function' then
  local ok,s=pcall(GetBindingText,key,'KEY_',1)
  if ok and type(s)=='string' and (s:find('|A',1,true) or s:find('|T',1,true)) then
   if self.tvMode then
    s=s:gsub('(|[AT]:?[^:|]+:)%d+:%d+',function(tag) return tag..'20:20' end)
   end
   return s
  end
 end
 return fallback
end
local function button(label,run) return {label=label,run=run} end
local function change(t,k,choices)
 local i=1
 for j,v in ipairs(choices) do if t[k]==v then i=j%#choices+1;break end end
 t[k]=choices[i]
end
function P:LayoutMenu(back,index)
 local entries={}
 local a=self:AppearanceSettings()
 local function add(label,k,values)
  entries[#entries+1]=button(label..'    '..tostring(a[k]),function()
   change(a,k,values);self.db.appearance=a;self:PlaceKeyboard();self:LayoutMenu(back,self.tool.index)
  end)
 end
 add('Theme','theme',{'Warcraft','Classic','Dark','Contrast'})
 add('PadChat UI size','keyboardSize',self.uiSizes)
 add('Background opacity','opacity',{.98,.90,.80,.70})
 add('Keyboard position','anchor',{'LOW','CENTER','TOP','LEFT','RIGHT'})
 entries[#entries+1]=button('Compact keypad    '..(a.compact and 'On' or 'Off'),function()
  a.compact=not a.compact;self.db.appearance=a;self:LayoutMenu(back,5)
 end)
 entries[#entries+1]=button('Done',back or function() self:CloseTools() end)
 self:Tools('Keyboard layout - saved immediately',entries,false,back,nil,nil,nil,index)
end

-- Chat keyboard only. Keep these separate from WoW's six named bindings.
-- Only menu openers are allowed here. No sends, edits or channel changes.
local comboKeys={'PADDUP','PADDLEFT','PADDRIGHT','PADDDOWN','PAD3','PAD4'}
local comboLabels={'Up','Left','Right','Down','Square','Triangle'}
local comboDefaults={'Items','Friends','Battle.net','Quick messages','Edit','Recent'}
local comboMenus={'Wheel','Friends','Battle.net','Quick messages','Items','Edit','Whisper','Recent','History','Corrections','Layout','Shortcuts'}
local function menuFor(s,i)
 local saved=type(s.menus)=='table' and s.menus[i]
 for _,name in ipairs(comboMenus) do if name==saved then return name end end
 return comboDefaults[i]
end
local function comboLabel(i,sony)
 if not sony and i>=5 then return i==5 and 'X' or 'Y' end
 return comboLabels[i]
end
local function reserved(p,key,shoulder)
 shoulder=shoulder or 'PADRSHOULDER'
 local b=p.db.bindings
 local v=p.db.voiceOptions
 local function match(btn,mod)
  return btn==shoulder or btn==key and (not mod or mod=='NONE' or mod==shoulder)
 end
 return match(b.button,b.modifier) or match(b.channelButton,b.channelModifier)
  or v and v.enabled and match(p:VoicePadButton(v.pad),p:VoicePadButton(v.padMod))
end
function P:KeyboardComboMenu(back,index)
 local s=self:Studio()
 local sony=self:ControllerBindingMode()=='sony'
 local prefix=sony and 'R1 + ' or 'RB + '
 local entries={}
 for i,key in ipairs(comboKeys) do
  local label=prefix..comboLabel(i,sony)
  entries[i]=button(label..'    '..(reserved(self,key) and 'Reserved' or menuFor(s,i)),function()
   if reserved(self,key) then self.keyboardHint:SetText('This button is used in Controls. Change it there first.');return end
   local choices={}
   for _,name in ipairs(comboMenus) do
    choices[#choices+1]=button(name,function()
     if type(s.menus)~='table' then s.menus={} end
     s.menus[i]=name
     self:KeyboardComboMenu(back,i)
    end)
   end
   self:Tools(label..'   /   Choose a menu (saves now)',choices,false,function() self:KeyboardComboMenu(back,i) end)
  end)
 end
 entries[7]=button('Shortcuts    '..(s.menusOff and 'Off' or 'On'),function()
  s.menusOff=not s.menusOff;self:KeyboardComboMenu(back,7)
 end)
 entries[8]=button('Restore defaults...',function()
  self:Tools('Reset all six keyboard combos?',{
   button('Keep my choices',function() self:KeyboardComboMenu(back,8) end),
   button('Reset combos',function() s.menus=nil;s.menusOff=nil;self:KeyboardComboMenu(back,8) end)
  },false,function() self:KeyboardComboMenu(back,8) end)
 end)
 self:Tools('Keyboard combos   /   Hold '..(sony and 'R1' or 'RB')..' while typing',entries,false,back or function() self:ShortcutMenu() end,nil,nil,nil,index)
end
function P:CanPunctuate()
 return self.open and not self.tool and not self.menuHold and not self.topKey and not self.searchField
  and self.model.smartTyping and not self.model.fix and not self.inviteReady and not self.bagLinks
  and not self.model.text:match('^%s*/') and not reserved(self,'PAD4','PAD4')
end
function P:PunctuationMenu()
 local keys,m={},self.model
 local original,pos,anchor=m.text,m.pos,m.anchor
 local names={'Full stop','Comma','Question mark','Exclamation mark','Apostrophe','Hyphen','Colon','Semicolon'}
 for i,symbol in ipairs({'.',',','?','!',"'",'-',':',';'}) do
  local mark=symbol
  keys[#keys+1]=button(mark..'      '..names[i],function()
   if self.model==m and m.text==original and m.pos==pos and m.anchor==anchor then m:Insert(mark) end
   self:CloseTools()
  end)
 end
 self:Tools('Punctuation',keys)
end
function P:CanHoldMenus(key)
 if self.topKey=='draft' or self.topKey=='cursor' then return false end
 if self.model and self.model.fix then return false end
 return self.open and not self.searchField and not self.invitePicking and not self.inviteReady and not self.tool
  and not self.model.numeric and not self:Studio().menusOff and not reserved(self,key,key)
end
function P:MenuHints(sony)
 local s=self:Studio()
 local function part(i)
  return self:PadGlyph(comboKeys[i],comboLabel(i,sony))..'   |cffffd36b'..(reserved(self,comboKeys[i]) and 'Reserved' or menuFor(s,i))..'|r'
 end
 self.hint:SetText(part(1)..'        '..part(2)..'        '..part(3))
 self.hint2:SetText(part(4)..'        '..part(5)..'        '..part(6))
 local l=self:PadGlyph('PADLSHOULDER',sony and 'L1' or 'LB')
 self.keyboardHint:SetText('Hold '..l..'   |cffffd36bWindows desktop|r   (PC helper)        Controls > Extra shortcuts')
end
function P:OpenComboMenu(key)
 for i,k in ipairs(comboKeys) do
  if k==key then
   if not self:StudioReady() or reserved(self,key) then return end
   local name=menuFor(self:Studio(),i)
   if name=='Items' then self:BagItemMenu()
   elseif name=='Whisper' or name=='Recent' then self:Recipients(name)
   else self:StudioAction(name) end
   -- A shortcut came straight from typing, even if the same picker is
   -- normally nested inside another menu.
   if self.tool then self.tool.back=nil;self:ToolHints(self.tool) end
   return
  end
 end
end

-- Optional named slots. WoW owns all hardware bindings and dispatches each
-- edge. No keyboard interception or global controller overrides are added.
local defaults={'Wheel','Quick messages','Edit','Reply','Next channel','Shortcuts'}
local actions={'None','Wheel','Quick messages','Edit','Reply','Next channel','Shortcuts','Layout','Undo','Redo','Select word','Delete word','Copy','Paste','History','Corrections','Invite','Keyboard','Select all','Clear','Start','End','Friends','Battle.net'}
for i=1,6 do actions[#actions+1]='Phrase '..i end
local function gesture(s,i,key)
 local saved=s.shortcuts[i]
 if type(saved)=='table' then
  for _,label in ipairs(actions) do if saved[key]==label then return label end end
 end
 return key=='tap' and defaults[i] or 'None'
end
function P:ShortcutMenu(back,index)
 local entries={}
 local function returnTo(slot)
  return function() self:ShortcutMenu(back,slot) end
 end
 local function slot(i,focus)
  local t=self:Studio()
  local options={}
  for n,v in ipairs({'tap','hold','double'}) do
   local key=v
   options[#options+1]=button(key..'    '..gesture(t,i,key),function()
    local choices={}
    for _,item in ipairs(actions) do
     local name=item
     choices[#choices+1]=button(name,function()
      if type(t.shortcuts[i])~='table' then t.shortcuts[i]={} end
      t.shortcuts[i][key]=name;slot(i,n)
     end)
    end
    self:Tools('Slot '..i..' - '..key..' (saves now)',choices,false,function() slot(i,n) end)
   end)
  end
  options[#options+1]=button('Reset this slot',function() t.shortcuts[i]=nil;slot(i) end)
  self:Tools('Shortcut '..i..' - hold 0.45s, double within 0.3s',options,false,returnTo(i+1),nil,nil,nil,focus)
 end
 for i=1,6 do
  local key=GetBindingKey and GetBindingKey('PADCHAT_SLOT'..i)
  local conflict=key and GetBindingAction and GetBindingAction(key,true)~='PADCHAT_SLOT'..i
  entries[i]=button(i..'   '..(key or 'Unbound')..(conflict and ' (busy)' or '')..'   /   '..gesture(self:Studio(),i,'tap'),function() slot(i) end)
 end
 entries[7]=button('Keyboard layout',function() self:LayoutMenu(returnTo(8)) end)
 entries[8]=button('Voice edits & corrections',function() self:CorrectionOptions(returnTo(9)) end)
 table.insert(entries,1,button('Keyboard combos',function() self:KeyboardComboMenu(returnTo(1)) end))
 self:Tools('Keyboard combos and WoW shortcut slots',entries,false,back,nil,nil,nil,index)
end
function P:StudioAction(action)
 if not action or action=='None' or not self:StudioReady() then return end
 if action=='Next channel' then
  if self.open then self:Act('channel') else self:CycleVoiceChannel() end
  return
 end
 if action=='Reply' and not self.open then self:SelectLastVoiceWhisper();return end
 if action=='Keyboard' then PadChat_Toggle();return end
 if not self.open then self:Open() end
 if not self.open or self.searchField or self.invitePicking then return end
 local i=tonumber(action:match('^Phrase ([1-6])$'))
 if i then self:Edit('insert',self:QuickText(i))
 elseif action=='Battle.net' then self:FriendWhispers(true)
 elseif action=='Friends' then self:FriendWhispers()
 elseif action=='Wheel' then self:Wheel()
 elseif action=='Reply' then self:Recipients('Recent')
 elseif action=='Quick messages' then self:QuickMenu()
 elseif action=='Edit' then self:EditMenu()
 elseif action=='Shortcuts' then self:ShortcutMenu()
 elseif action=='Layout' then self:LayoutMenu()
 elseif action=='Corrections' then self:CorrectionOptions()
 elseif action=='History' then self:HistoryMenu()
 elseif action=='Invite' then self:ChooseInvite();self:Refresh()
 else self:Edit(({['Undo']='undo',['Redo']='redo',['Select word']='word',['Delete word']='delWord',
  ['Copy']='copy',['Paste']='paste',['Select all']='all',['Clear']='clear',['Start']='start',['End']='end'})[action]) end
end
function P:StudioReady()
 if self.topKey=='draft' or self.topKey=='cursor' then return false end
 if self.model and self.model.fix then return false end
 if not self.db or not self.frame or self.tvActionFailed or self.conflictingAddon or self.voiceCapture
  or self.tool or self.invitePicking or self.numberInputSuspended or self.voiceDraft or self.voiceField or self.directVoiceToken or self.voiceProbeToken
  or InCombatLockdown() or GetCurrentKeyBoardFocus() or self.searchField
  or self.optionsFrame and self.optionsFrame:IsShown() then return false end
 if self:StudioModal() then return false end
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 return self.open or not (mgr and mgr.isUIFocused)
end
function P:SlotEdge(i,edge)
 if not self:StudioReady() then self.slotPress=nil;return end
 local now=GetTime()
 local states=self.slotPress or {};self.slotPress=states
 local t=self:Studio()
 if edge=='down' then
  if states[i] and states[i].down then return end
  states[i]={down=now,again=states[i] and states[i].expires and now<=states[i].expires,model=self.model,open=self.open}
  return
 end
 local s=states[i]
 if edge~='up' or not s or not s.down then return end
 states[i]=nil
 if s.open~=self.open or s.model~=self.model or now-s.down>4 then return end
 if now-s.down>=.45 and gesture(t,i,'hold')~='None' then self:StudioAction(gesture(t,i,'hold'))
 elseif s.again then self:StudioAction(gesture(t,i,'double'))
 elseif gesture(t,i,'double')=='None' then self:StudioAction(gesture(t,i,'tap'))
 else
  s.down=nil;s.expires=now+.3;states[i]=s
  C_Timer.After(.31,function()
   if self.slotPress==states and states[i]==s then
    states[i]=nil
    if GetTime()<s.expires+.5 and s.model==self.model and s.open==self.open and self:StudioReady() then self:StudioAction(gesture(t,i,'tap')) end
   end
  end)
 end
end
for i=1,6 do _G['BINDING_NAME_PADCHAT_SLOT'..i]='Shortcut '..i..' - '..defaults[i] end
