-- Shared menus, controller wheels, chat editing and item links.
local _,P=...
local function entry(label,run) return {label=label,run=run} end
local function safe(s)
 return not (issecretvalue and issecretvalue(s)) and type(s)=='string' and #s>0 and #s<=220 and not P.InvalidDraft(s)
end
local quick={'Invite please','On my way','Need mana','Ready','Thanks for the group','AFK a minute'}
function P:Studio()
 local db=self.db
 if type(db.studio)~='table' then db.studio={} end
 local t=db.studio
 for _,k in ipairs({'quick','dictionary','shortcuts','favorites'}) do if type(t[k])~='table' then t[k]={} end end
 return t
end
function P:QuickText(i)
 local s=self:Studio().quick[i]
 return safe(s) and not s:match('^%s*/') and s or quick[i]
end
function P:CloseTools()
 self.flipScan=nil
 self:HideRecipeInfo()
 self:StopRecipePrices()
 if self.tool and self.tool.wheel then self.model.stickBlocked=true;self.model.stickDir=nil end
 if self.marketSummary then self.marketSummary:Hide() end
 if self.quotePanel then self.quotePanel:Hide() end
 if self.order then self:EndOrder() end
 if self.recipePanel then self.recipePanel:Hide() end
 self:HideBagDetail()
 self:HideChannelDial()
 self.topKey=nil;self.tool=nil;self.repeatAction=nil
 if self.panelHeight and self.panelHeight~=540 then self:PlaceKeyboard() end
 if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
 if self.hint then self.hint:SetTextColor(.86,.84,.78) end
 if self.toolButtons then for _,v in ipairs(self.toolButtons) do v:Hide() end end
 if self.open and not InCombatLockdown() then self:Refresh() end
end
-- Channel, Market and AddOns share the same right-stick preference.
function P:WheelReleaseEnabled()
 return not self.db.appearance or self.db.appearance.releaseWheel~=false
end
function P:Tools(title,entries,wheel,back,auction,book,auctionWheel,initialIndex)
 self.wheelHold=nil
 if self.order and auction~='ahOrder' then self:EndOrder() end
 if not self.open or self.tvActionFailed or self.invitePicking or self.model.numeric or InCombatLockdown() then return end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.searchField then self.searchField.voiceID=nil end
 if #entries==0 then entries[1]=entry('No entries available',function() self:CloseTools() end) end
 if self.flipScan then self.flipScan=nil end
 if self.TraceMenuStep then self:TraceMenuStep(auctionWheel and 'ahWheel' or auction) end
 local returnWheel=auction and self.tool and self.tool.returnWheel
 self.topKey=nil;self.repeatAction=nil;self.tool={returnWheel=returnWheel,title=title,items=entries,index=initialIndex or 1,wheel=wheel,back=back,auction=auction,book=book,
  auctionWheel=auctionWheel,addonWheel=entries.addonWheel,releaseWheel=wheel and self:WheelReleaseEnabled(),waitForCenter=wheel and self.rightHeld}
 if wheel then self.model.stickBlocked=true;self.model.stickDir=nil end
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
-- Chat, Market and addon launchers share the dial. Only the artwork moves.
local dialTexture='Interface\\AddOns\\PadChat\\ChannelDial'
local function region(parent,layer,sub)
 return parent:CreateTexture(nil,layer,nil,sub)
end
local function art(t,x,y,w,h)
 if t:SetTexture(dialTexture)==false then return false end
 t:SetTexCoord(x/1024,(x+w)/1024,y/512,(y+h)/512)
 return true
end
local function place(t,x,y)
 t:ClearAllPoints()
 t:SetPoint('CENTER',x,y)
end
local function geometry(r)
 -- Keep the same artwork even when WoW offers its own eight-slot skin.
 if art(r.ring,0,0,512,512) and art(r.hot,528,0,216,200) and art(r.last,528,0,216,200) then
  return 384,384,162,150,111
 end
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
 return 384,384,162,150,111
end
-- The original chat sprites have eight spokes baked in. At other counts
-- the selection is centred on the pivot, with its angle baked into the art.
local function wheelTile(t,count,row)
 if t:SetTexture('Interface\\AddOns\\PadChat\\WheelArt')==false then return false end
 local h=row<2 and 256 or 170
 local y=row<2 and row*256 or 512+(row-2)*170
 t:SetTexCoord((count-1)/8,count/8,y/1024,(y+h)/1024)
 return true
end
local function dialSkin(r,count)
 local modern=P.db.appearance and P.db.appearance.theme=='Modern' and P.ModernArt
 local kind=(modern and 'modern' or r.pcFaction or 'default')..count
 if r.skinKind==kind then return end
 r.skinKind=kind;r.native=nil
 if modern and P:ModernArt(r.ring,'wheel') and P:ModernArt(r.hub,'centre')
  and P:ModernArt(r.hot,'sector') and P:ModernArt(r.last,'sector') then
  r.pcModern=true
  r.w,r.h,r.sw,r.sh,r.distance=380,380,156,152,121
  r.hub:SetSize(120,120)
  r.target:SetTextColor(1,.96,.86)
  r.title:SetTextColor(.94,.79,.51)
 else
  r.pcModern=nil
  r.w,r.h,r.sw,r.sh,r.distance=geometry(r)
  art(r.hub,800,14,176,176);r.hub:SetSize(116,116)
  r.target:SetTextColor(1,.9,.62)
  r.title:SetTextColor(.91,.75,.47)
 end
 if r.pcFaction then
  -- The faction ring includes its own hub. A shorter wedge leaves it clear.
  r.sw,r.sh,r.distance=380,380,0
 elseif count>=1 and count<8 then
  if wheelTile(r.ring,count,r.pcModern and 1 or 0) and wheelTile(r.hot,count,2) and wheelTile(r.last,count,2) then
   r.w,r.h=380,380
   -- Leave the engraved minute marks visible outside the highlight.
   local span=r.pcModern and 380 or 356
   r.sw,r.sh,r.distance=span,span,0
   r.native=nil
  elseif P.ModernArt then
   P:ModernArt(r.ring,'disc')
   P:ModernArt(r.hot,'sector');P:ModernArt(r.last,'sector')
   r.w,r.h,r.sw,r.sh,r.distance=380,380,156,152,121
  end
 end
end
local function point(t,i,distance,count)
 local angle=(i-1)*2*math.pi/(count or 8)
 place(t,math.sin(angle)*distance,math.cos(angle)*distance)
 t:SetRotation(math.pi-angle)
end
local function animate(r,dt)
 r.elapsed=math.min(.15,r.elapsed+dt)
 r.flash=math.min(.12,r.flash+dt)
 local progress=1-(1-r.elapsed/.15)^3
 local pulse=r.motion=='Subtle' and 0 or 1-r.flash/.12
 local scale=1-(r.motion=='Subtle' and .025 or .16)*(1-progress)
 if r.scale~=scale then
  r.scale=scale
  if r.pcOrbit and r.pcOrbit.pcDesign then
   r.pcOrbit:SetSize(416*scale,416*scale)
   r.pcOrbit:SetAlpha(.25+.75*progress)
   if r.pcOrbit.SetRotation then r.pcOrbit:SetRotation(not r.pcClass and r.motion=='Full' and not (r.pcSpark and r.pcSpark.pcDesign) and .13*(1-progress) or 0) end
   if r.pcClass and r.pcClassCrest then
    local f=r.pcClassCrest
    f:SetAlpha(.25+.75*progress)
    f:ClearAllPoints();f:SetPoint('CENTER',r,'CENTER',0,200*scale)
    f:SetSize(232*scale,232*scale*110/190)
   end
  end
  r.ring:SetSize(r.w*scale,r.h*scale)
  r.hot:SetSize(r.sw*scale,r.sh*scale)
  r.last:SetSize(r.sw*scale,r.sh*scale)
  point(r.hot,r.index,r.distance*scale,#r.session.items)
  if r.previous then point(r.last,r.previous,r.distance*scale,#r.session.items) end
  r.ring:SetAlpha(.45+.55*progress)
  -- Portraits and their bezels stay concentric while the rim opens.
  local offset=(r.motion=='Subtle' or r.pcFaction) and 0 or 10*(1-progress)
  r.badgeOffset=offset
  for i=1,#r.session.items do
   local b=r.buttons[i]
   place(b.badge,b.bx-b.dx*offset,b.by-b.dy*offset)
   b.caption:SetAlpha(.2+.8*progress)
  end
 end
 r.hot:SetAlpha(r.pcModern and 1 or .87+.13*pulse)
 local wave=math.sin(pulse*math.pi)
 -- The caption at twelve o'clock sits only 85 units above the pivot.
 point(r.pointer,r.index,r.pcFaction and (60+wave) or r.pcModern and (72+2*wave) or (62+5*wave),#r.session.items)
 if r.pcSpark and r.pcSpark.pcDesign then
  -- The selected ruby catches the light once, then holds a quiet highlight.
  local b=r.buttons[r.index]
  local distance=r.pcModern and 186 or r.pcFaction and 184 or 195
  place(r.pcSpark,b.dx*distance*scale,b.dy*distance*scale)
  local diameter=r.pcModern and 32+14*wave or 28+28*wave
  r.pcSpark:SetSize(diameter,diameter)
  r.pcSpark:SetAlpha(r.pcModern and (.87+.13*wave) or (.45+.55*wave))
 end
 r.last:SetAlpha(.36*pulse*pulse)
 if r.pcAura and r.pcAura.pcDesign then
  local current=r.buttons[r.index]
  local radius=131-(r.badgeOffset or 0)
  place(r.pcAura,current.dx*radius+current.bx,current.dy*radius+current.by)
  r.pcAura:SetSize((110+10*wave)*scale,(98+12*wave)*scale)
  r.pcAura:SetAlpha(.78+.22*wave)
 end
 local size=44+((r.pcFaction or r.pcModern) and 2 or 6)*wave
 r.buttons[r.index].badge:SetSize(size,size)
 if r.flash>=.12 and r.elapsed>=.15 then
  r.last:Hide()
  r:SetScript('OnUpdate',nil)
 end
end
local function movingWheel()
 return P.windowDrag and P.windowDrag.key=='wheel'
end
-- The same buttons are reused when a page or even the whole wheel changes.
-- A click belongs to the tool and destination visible when the press began.
local function wheelReady(t,b)
 if not P.open or not t or not t.wheel or (b and not b:IsShown()) or movingWheel() or P.topKey or P.uxModal
  or P.controllerHandoff or P.tvActionFailed or P.voiceCapture or P.order
  or InCombatLockdown() or P:StudioModal() then return false end
 if P.searchField then return t.auctionWheel and P:SearchFieldReady() end
 return not GetCurrentKeyBoardFocus()
end
local function canAimWheel(t)
 return not P.padInactive and wheelReady(t) and P:ControllerInputStable() and (not t.auctionWheel or P.browseKeys)
end
local function auctionButtonHeld(t)
 return t.auctionWheel and P.browseKeys and (P.browseKeys.PAD1 or P.browseKeys.PAD2)
end
local function cancelWheelPress(b)
 local t=P.tool
 if t and t.mouseWheelPress and t.mouseWheelPress.button==b then t.mouseWheelPress=nil end
end
local function pressWheel(b,key)
 local t=P.tool
 if not t or not t.wheel then return end
 t.mouseWheelPress=nil
 if key~='LeftButton' or not wheelReady(t,b) then return end
 P:NoteInput(false)
 local item=t.items[b.index or t.index]
 if not item then return end
 t.mouseWheelPress={button=b,item=item,index=t.index,field=P.searchField}
end
local function takeWheelPress(b,key)
 local t=P.tool
 local held=t and t.mouseWheelPress
 if not held then return end
 t.mouseWheelPress=nil
 if key=='LeftButton' and held.button==b and held.field==P.searchField and held.index==t.index
  and held.item==t.items[b.index or t.index] and not t.aimed and wheelReady(t,b) then return t end
end
local function clickSector(b,key)
 local t=takeWheelPress(b,key)
 if t then t.index=b.index;P:Act('select') end
end
local function enterSector(b)
 if P.open and P.tool and P.tool.wheel and P.tool.items[b.index] and b.index~=P.tool.index and not InCombatLockdown() then
  if P.tool.aimed or movingWheel() then return end
  P.tool.index=b.index;P:DrawTools()
 end
end
-- Space the available destinations evenly. A continuous ring avoids the unused
-- wedges of the eight-way chat artwork. Use only PadChat-owned regions.
local function portraitMask(parent,t)
 if parent.CreateMaskTexture and t.AddMaskTexture then
  local m=parent:CreateMaskTexture()
  m:SetTexture('Interface\\CHARACTERFRAME\\TempPortraitAlphaMask','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE')
  m:SetAllPoints(t);t:AddMaskTexture(m)
  return m
 end
end
-- The same eight buttons also host transparent channel glyphs. Only
-- portraits need clipping. Never carry a portrait mask onto Reply.
local function dialPortrait(b,icon)
 if icon then
  if not b.badgeMask then b.badgeMask=portraitMask(b,b.badge)
  elseif not b.clipped then b.badge:AddMaskTexture(b.badgeMask) end
  if not b.badgeMask and SetPortraitToTexture then SetPortraitToTexture(b.badge,icon) end
  b.clipped=true
 elseif b.clipped then
  if b.badgeMask and b.badge.RemoveMaskTexture then b.badge:RemoveMaskTexture(b.badgeMask) end
  b.clipped=nil
 end
end
local function dialLayout(r,count)
 local wide=count<8
 if r.pcFaction then
  r.ring:Hide();r.hub:Hide();r.hot:Show()
 else
  r.ring:Show();r.hub:Show();r.hot:Show()
 end
 r.last:Hide()
 for i,b in ipairs(r.buttons) do
  if i>count then b:Hide()
  else
   local theta=(i-1)*2*math.pi/count
   local dx,dy=math.sin(theta),math.cos(theta)
   b.dx,b.dy=dx,dy
   place(b,dx*131,dy*131);b:Show()
   b:SetSize(wide and 112 or 90,wide and 90 or 85)
   if r.pcFaction then
    -- Keep captions clear of the crest and lower gem.
    b.bx=-dx*7
    b.by=dy>.92 and -10 or dy<-.92 and 17 or 11
    place(b.caption,b.bx,b.by-36);b.caption:SetSize(wide and 110 or 100,26)
   else
    local side=math.abs(dy)<.55
    local diagonal=math.abs(dx)>.1
    if r.pcModern then
     b.bx,b.by=side and 0 or -dx*18,side and 15 or -dy*(diagonal and 23 or 18)
     place(b.caption,side and 0 or dx*(diagonal and 10 or 19),side and -19 or dy*(diagonal and 25 or 19))
    else
     b.bx,b.by=side and -dx*5 or -dx*27,side and 17 or -dy*(diagonal and 31 or 27)
     place(b.caption,side and -dx*5 or dx*(diagonal and 11 or 21),side and -20 or dy*21)
    end
    b.caption:SetSize(wide and 112 or 98,24)
   end
  end
 end
end
local function buildDial(p)
 local carrier=p.NewFrame('Frame',nil,p.frame)
 carrier:SetSize(p.wheelWidth,p.wheelHeight);carrier:Hide()
 local r=p.NewFrame('Frame',nil,carrier)
 r.carrier=carrier
 r:SetPoint('CENTER',carrier,'TOP',0,-216);r:SetSize(380,380)
 r.ring=region(r,'BACKGROUND',0)
 if not r.ring.SetRotation or not r.ring.SetTexCoord then r:Hide();return false end
 r.ring:SetPoint('CENTER')
 r.last=region(r,'BORDER',0);r.hot=region(r,'BORDER',1)
 r.hub=region(r,'ARTWORK',0);r.hub:SetPoint('CENTER')
 r.pointer=region(r,'ARTWORK',1)
 art(r.pointer,832,194,40,32);r.pointer:SetSize(29,23)
 local title=toolText(r,138,158,104,23,12,'CENTER')
 r.title=title;title:SetTextColor(.91,.75,.47)
 r.target=toolText(r,135,179,110,32,16,'CENTER')
 r.target:SetTextColor(1,.9,.62)
 r.help=toolText(r,-40,400,460,26,15,'CENTER')
 r.help:SetTextColor(1,.95,.81)
 for _,line in ipairs({r.title,r.target,r.help}) do
  if line.SetShadowOffset and line.SetShadowColor then line:SetShadowOffset(1,-1);line:SetShadowColor(0,0,0,1) end
 end
 if r.target.SetWordWrap then r.target:SetWordWrap(false) end
 p:WindowGrip(carrier,'wheel',86,86,r)
 local grip=carrier.pcGrip
 if grip then
  -- The header is hidden on a dial. A right-click on the drag handle
  -- gives mouse users a way out without leaving the Auction House.
  grip:SetScript('OnMouseDown',function(g,key)
   local t=P.tool
   if key=='RightButton' and t and r.session==t and wheelReady(t,g) then
    t.aimed=nil;t.waitForCenter=true;t.mouseWheelPress={button=g,exit=true}
   end
  end)
  grip:SetScript('OnMouseUp',function(g,key)
   local t=P.tool
   local held=t and t.mouseWheelPress
   cancelWheelPress(g)
   if key=='RightButton' and held and held.exit and held.button==g and r.session==t
    and (not g.IsMouseOver or g:IsMouseOver()) and wheelReady(t,g) then P:Close() end
  end)
 end
 r.buttons={}
 for i=1,8 do
  local b=p.NewFrame('Button',nil,r)
  b.index=i -- dialLayout positions each button, badge and caption on open.
  local badge=region(b,'ARTWORK',0)
  art(badge,528+((i-1)%4)*80,237+math.floor((i-1)/4)*82,64,64)
  b.badge=badge
  b.caption=b:CreateFontString(nil,'OVERLAY')
  b.caption:SetFont('Fonts\\FRIZQT__.TTF',16,'OUTLINE')
  b.caption:SetJustifyH('CENTER');b.caption:SetSize(98,24)
  if b.caption.SetShadowOffset and b.caption.SetShadowColor then b.caption:SetShadowOffset(1,-1);b.caption:SetShadowColor(0,0,0,1) end
  b:SetScript('OnEnter',enterSector)
  b:SetScript('OnLeave',cancelWheelPress)
  b:SetScript('OnHide',cancelWheelPress)
  b:SetScript('OnMouseDown',pressWheel)
  p:DragButton(b,clickSector,carrier.pcGrip)
  r.buttons[i]=b
 end
 r:Hide()
 return r
end
function P:HideChannelDial()
 local r=self.channelDial
 if not r or not r.session then return end
 r.session.mouseWheelPress=nil
 self:EndWheelDrag(r)
 r:SetScript('OnUpdate',nil);r:Hide();r.carrier:Hide()
 r.index=nil;r.session=nil
 if r.chatLists then for _,b in ipairs(r.chatLists) do b:Hide() end end
 for _,obj in ipairs(r.hidden) do obj:Show() end
 local drift=self.frame.pcDrift
 if drift and self.frame.pcShimmer.pcDesign and self.frame:IsShown() and not drift:IsPlaying() then drift:Play() end
 self.frame:EnableMouse(true)
 r.hidden=nil
 if self.keyboardBattery and self.UpdateBattery then
  self.batteryState=nil;self:UpdateBattery()
 end
end
-- Measure plain display text at its real font size. Preserve both ends of
-- names, including BattleTag digits. Commands keep their full identities.
local function wheelLabel(line,name,width,fallback)
 if line.SetWordWrap then line:SetWordWrap(false) end
 if P.FitMiddle and (line.GetUnboundedStringWidth or line.GetStringWidth or line.IsTruncated) then
  P.FitMiddle(line,name,width)
 else line:SetText(fallback or name) end
end
function P:ShowChannelDial(t)
 if self.channelDial==nil then self.channelDial=buildDial(self) end
 local r=self.channelDial
 if not r then return false end
 local opening=r.session~=t
 if opening then
  self:HideChannelDial()
  self:PlaceWheel(r,t);r.carrier:Show()
  r.hidden={}
  -- Hide only the keyboard's own artwork and header. The dial is a
  -- separate child, so all its sectors remain visible and clickable.
  local function mask(obj)
   if obj:IsShown()~=false then obj:Hide();r.hidden[#r.hidden+1]=obj end
  end
  if self.frame.pcDrift then self.frame.pcDrift:Stop() end
  if self.frame.pcClassCrest then mask(self.frame.pcClassCrest) end
  if self.frame.pcShimmer then mask(self.frame.pcShimmer) end
  if self.frame.GetRegions then
   for _,obj in ipairs({self.frame:GetRegions()}) do mask(obj) end
  else
   for _,obj in pairs({self.preview,self.studioPaper,self.studioRail,self.frame.pcPaper,self.studioBackground,self.frame.pcTrim,self.frame.pcBanner,self.frame.pcRule,self.title,self.channel,self.hint,self.hint2,self.keyboardHint}) do mask(obj) end
  end
  if self.frame.pcFramed then
   for _,tile in ipairs(self.frame.pcBorderTiles) do mask(tile) end
  end
  mask(self.optionsButton);mask(self.closeButton)
  if self.frame.pcGrip then mask(self.frame.pcGrip) end
  if self.keyboardBattery then self.keyboardBattery:Hide() end
  self.frame:EnableMouse(false)
  if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
  for _,b in ipairs(self.toolButtons or {}) do b:Hide() end
  r.session=t;r.elapsed=0;r.scale=nil
  r.contrast=self.db.appearance and self.db.appearance.theme=='Contrast'
  r.motion=self.Motion and self:Motion() or 'Full'
  r.reduced=r.motion=='Off'
  if self.DialFinish then self:DialFinish(r) end
  dialSkin(r,#t.items)
  r.help:SetSize(460,(t.addonWheel or t.auctionWheel) and 58 or 44)
  dialLayout(r,#t.items)
  if r.EnableMouseWheel then
   r:EnableMouseWheel(t.addonWheel and t.addonWheel.pages>1 or false)
   r:SetScript('OnMouseWheel',function(_,delta)
    if P.tool==t and t.addonWheel and delta~=0 and wheelReady(t) then
     P:NoteInput(false)
     P:Act(delta>0 and 'channel' or 'suggest')
    end
   end)
  end
  for i,item in ipairs(t.items) do
   local b=r.buttons[i]
   local width=#t.items<8 and (r.pcFaction and 104 or 108) or 90
   wheelLabel(b.caption,item.wheelName or item.wheelCaption or item.label,width,item.wheelCaption)
   if item.reply then
    b.badge:SetTexture('Interface\\AddOns\\PadChat\\NoticeArt')
    b.badge:SetTexCoord(0,.25,.5,.75)
   elseif item.addonIcon or item.icon then
    local icon=item.addonIcon or 'Interface\\Icons\\'..item.icon
    b.badge:SetTexture(icon)
    b.badge:SetTexCoord(.09,.91,.09,.91)
    dialPortrait(b,icon)
   else
    art(b.badge,528+((i-1)%4)*80,237+math.floor((i-1)/4)*82,64,64)
   end
   if item.reply or not (item.addonIcon or item.icon) then dialPortrait(b,nil) end
  end
 end
 if r.index==t.index then return true end
 local old=r.index
 r.previous=old
 if r.pcFaction then
  if wheelTile(r.hot,#t.items,t.index==1 and 4 or 3) then r.hot:Show() else r.hot:Hide() end
  if old then wheelTile(r.last,#t.items,old==1 and 4 or 3) end
 end
 if old and not r.reduced then
  point(r.last,old,r.distance*r.scale,#t.items);r.last:Show()
 else r.last:Hide() end
 r.index=t.index;r.flash=0
 point(r.hot,t.index,r.distance*(r.scale or 1),#t.items)
 local choice=t.items[t.index]
 r.heading=choice.sender and 'REPLY TO' or t.addonWheel and ('ADDONS  '..t.addonWheel.page..'/'..t.addonWheel.pages) or t.auctionWheel and 'AUCTIONS' or 'CHANNEL'
 r.title:SetText(r.heading)
 r.target:SetSize(110,32)
 wheelLabel(r.target,choice.sender or choice.wheelName or choice.wheelCaption or choice.label,104,
  choice.sender and short(choice.sender,9) or choice.wheelCaption)
 for i=1,#t.items do
  local b=r.buttons[i]
  local on=i==t.index
  b.badge:SetAlpha((on or r.contrast or r.pcFaction) and 1 or .9)
  b.badge:SetSize(on and 44 or 37,on and 44 or 37)
  if self.DialPortraitSkin then self:DialPortraitSkin(r,b,on) end
  if on then b.caption:SetTextColor(1,1,.96)
  elseif r.pcClass then b.caption:SetTextColor(unpack(r.pcClass.ink))
  elseif r.pcFaction=='Alliance' then b.caption:SetTextColor(.85,.94,1)
  elseif r.pcModern then b.caption:SetTextColor(1,.9,.69)
  elseif r.pcFaction=='Horde' then b.caption:SetTextColor(1,.92,.76)
  elseif r.contrast then b.caption:SetTextColor(1,1,1)
  else b.caption:SetTextColor(1,.83,.5) end
 end
 if r.reduced then animate(r,1) else animate(r,0);r:SetScript('OnUpdate',animate) end
 r:Show()
 return true
end

local tabs={'ahResults','ahBags','ahMaterials','ahRecent'}
local tabNames={'Results','Bags','Recipes','Recent'}
-- All column rules are textures on our own frames. They never take
-- mouse input or add a stop to controller navigation.
local function columnRule(parent,name,x,y,height,opacity)
 local rule=parent[name]
 if not rule then
  rule=parent:CreateTexture(nil,'ARTWORK',nil,5);parent[name]=rule
  rule:SetColorTexture(.86,.68,.36,opacity or .74)
 end
 rule:ClearAllPoints();rule:SetPoint('TOPLEFT',x,-y);rule:SetSize(1,height);rule:Show()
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
 if self.toolHeader.reportTabs then
  local h=self.toolHeader
  if not P.IsReportView(t.auction) or t.auction=='ahCost' then
   for _,button in ipairs(h.reportTabs) do button:Hide() end
  end
  if h.period and t.auction~='ahSummary' then h.period:Hide() end
  local first=t.items[1]
  if h.duplicates and not (t.auction=='ahSales' and first and (first.flag or first.summary and first.summary.flags>0)) then h.duplicates:Hide() end
  if h.flipControls and t.auction~='ahFlips' then for _,b in ipairs(h.flipControls) do b:Hide() end end
 end
 if self.toolHeader.supplyMeter then self.toolHeader.supplyMeter:Hide() end
 if self.toolHeader.shopping and t.auction~='ahList' then
  for _,button in ipairs(self.toolHeader.shopping) do button:Hide() end
 end
 self.toolHeading:Show()
 if self.toolHeader.middle then
  self.toolHeader.middle:Hide()
  self.toolHeader.quantityRule:Hide();self.toolHeader.priceRule:Hide()
  self.toolPage:ClearAllPoints();self.toolPage:SetPoint('TOPLEFT',535,0)
 end
 self.toolHeading:SetSize(535,38);self.toolPage:SetSize(205,38)
 self.toolHeading:SetText(t.title)
 if t.auction then
  local labels={}
  for i,id in ipairs(tabs) do
   local name=tabNames[i]
   labels[i]=id==t.auction and ('|cffffd146['..name..']|r') or ('|cffb3c7da'..name..'|r')
  end
  local order=t.auction=='ahResults' and not t.empty and (self.searchField.sortByName and '  /  Name' or self.searchField.fromHeading and '  /  WoW' or '  /  Price') or ''
  self.toolHeading:SetText((t.auction=='ahList' or t.auction=='ahOrder') and t.title or table.concat(labels,'  ')..order)
 end
 if t.auction then
  self.toolPage:SetText(t.empty and 'No items' or (t.index..' / '..#t.items..(#t.items>(t.pageSize or 5) and '     Page '..math.ceil(t.index/(t.pageSize or 5))..' / '..math.ceil(#t.items/(t.pageSize or 5)) or '')))
 else self.toolPage:SetText(#t.items>(t.pageSize or 10) and ('Page '..math.ceil(t.index/(t.pageSize or 10))..' of '..math.ceil(#t.items/(t.pageSize or 10))) or (t.index..' / '..#t.items)) end
 if t.wheel then
  if self.TrimHub then self:TrimHub() end
  self.toolHub:Show();self.toolTarget:SetText(t.items[t.index].label)
 else self.toolHub:Hide() end
end
-- Results, orders, recipes, shopping lists and sales share widgets. A redraw can replace
-- a choice between button down and release.
local function guardedList(t)
 return t and (t.auction=='ahList' or t.auction=='ahClear' or t.auction=='ahResults' or t.order or t.book or P.IsReportView(t.auction))
end
local function pickup(state,id)
 local entry=type(state.bankQueue)=='table' and state.bankQueue[id]
 if type(entry)=='table' then return entry.qty,entry.at end
end
local function displayedRow(t,b)
 if not b.pos then return end
 if b.part then return t.items[b.pos] end
 return t.book.items[b.pos]
end
local function listReady(p)
 return p.open and p.tool and p.order==p.tool.order and not p.voiceCapture and not p.controllerHandoff
  and not p.tvActionFailed and not p.uxModal and not InCombatLockdown() and p.searchField
  and p.yieldAuctionField~=p.searchField and p:SearchFieldReady() and not p:StudioModal()
end
function P:BeginListPress(b,key,pad)
 local t=self.tool
 if not guardedList(t) then return end
 t.listPress=nil
 if not listReady(self) then return end
 if not pad then
  local secondary=key=='RightButton' and (b.index and (t.auction=='ahList' or t.auction=='ahCost' and b.index<=3) or t.book and b.action=='ranking')
  if not b:IsShown() or key~='LeftButton' and not secondary then return end
  self:NoteInput(false)
 end
 local index=not pad and b.index or t.index
 t.listPress={button=b,key=key,pad=pad,field=self.searchField,top=self.topKey,view=t.auction,
  choice=t.index,index=index,row=t.items[index],action=not pad and b.action,order=t.order}
 if P.IsReportView(t.auction) then
  local held=t.listPress
  if not held.row then t.listPress=nil;return end
  held.amount=type(held.row.cost)=='table' and held.row.cost.amount
  held.flips,held.alerts=self.flipScan,self.db.hideVendorAlerts
 end
 local book=t.book
 if book then
  local held=t.listPress
  local recipe=book.items[book.row]
  if not recipe then t.listPress=nil;return end
  held.book,held.recipe,held.edit,held.menu=book,recipe,book.edit,book.bestMenu
  held.dropdown,held.option=book.dropdown,book.dropdown and book.dropdown.index
  held.group,held.tab,held.filter,held.miss=book.group,book.tab,book.filter,book.miss
  held.id,held.product=recipe.id,recipe.output
  held.saved=book.state.plan[recipe.id]
  held.qty,held.at=pickup(book.state,recipe.id)
  if pad then
   held.target=held.row
  else
   held.pos,held.output,held.target=b.pos,b.output,displayedRow(t,b)
   if b.action=='pin' then held.pin=book.state.pins[recipe.id] end
   if b.action=='prices' then held.scan=book.prices end
   if b.action=='ranking' then held.rank=book.state.recipeRanking end
  end
  local target=held.target
  if target then
   held.targetID,held.item,held.need,held.missing=target.id,target.item,target.qty,target.missing
  end
 end
end
function P:EndListPress(b,key)
 local t=self.tool
 if not guardedList(t) then return true end
 local held=t.listPress
 t.listPress=nil
 -- Preserve the normal exit when native Results loses focus to a dialog.
 if t.auction=='ahResults' and self.open and self.searchField and not InCombatLockdown()
  and (self:StudioModal() or not self:SearchFieldReady()) then self:Close();return false end
 if not held or held.button~=b or held.key~=key or held.top~=self.topKey or held.field~=self.searchField
  or held.view~=t.auction or held.order~=t.order or held.choice~=t.index or held.row~=t.items[held.index] or not listReady(self) then return false end
 if P.IsReportView(t.auction) and (held.amount~=(type(held.row.cost)=='table' and held.row.cost.amount)
  or held.flips~=self.flipScan or held.alerts~=self.db.hideVendorAlerts) then return false end
 local book=t.book
 if book then
  if held.book~=book or held.recipe~=book.items[book.row] or held.edit~=book.edit or held.menu~=book.bestMenu
   or held.dropdown~=book.dropdown or book.dropdown and held.option~=book.dropdown.index
   or held.group~=book.group or held.tab~=book.tab or held.filter~=book.filter or held.miss~=book.miss then return false end
  local id=held.recipe.id
  if id~=held.id or held.recipe.output~=held.product then return false end
  local target=held.target
  if target and (held.targetID~=target.id or held.item~=target.item or held.need~=target.qty
   or held.missing~=target.missing) then return false end
  local qty,at=pickup(book.state,id)
  if held.saved~=book.state.plan[id] or held.qty~=qty or held.at~=at then return false end
  if not held.pad then
   if held.pos~=b.pos or held.output~=b.output or held.target~=displayedRow(t,b)
    or b.action=='pin' and held.pin~=book.state.pins[id] or b.action=='prices' and held.scan~=book.prices
    or b.action=='ranking' and held.rank~=book.state.recipeRanking then return false end
  end
 end
 return held.pad or b:IsShown() and held.action==b.action and held.index==(b.index or t.index)
end
function P.CancelListPress(b)
 if b.auctionPress and (b.auctionPress.inboxThread or b.auctionPress.replyThread) then b.auctionPress=nil end
 local t=P.tool
 if t and t.listPress and t.listPress.button==b then t.listPress=nil end
end
-- Reuse existing actions. Never synthesize controller input, select a
-- listing or accept a price from a navigation button.
local function mouseActions(p,t)
 local h=p.toolHeader
 if not h or t.wheel or t.order or t.book or not t.auction or p:PadHints() then return end
 local tab,row=t.auction,t.items[t.index]
 local items={}
 local function add(label,action) items[#items+1]={label,action} end
 if tab=='ahList' then
  add('Recipes','recipes');add('Refresh','space')
  if row.uses and not t.review then add('Used by','uses') end
  if row.pickupAction and not t.review then add(row.pickupAction,'queuePlan') end
  add(t.pickups and 'Materials' or t.returnWheel and 'Market wheel' or 'Keyboard','close')
  p.hint2:SetText(t.review and 'Selection changed. Click once to review.' or
   t.pickups and (row.item and 'Click a material to see which recipes need it.' or 'Click Back to materials to review your list.') or
   row.recipeID and (row.pickupAction and 'Click to edit crafts. Right-click to '..row.pickupAction:lower()..' for the bank.' or 'Click a recipe to change its quantity.') or row.item and
   (row.orderRecord and 'Click for recipes.' or 'Click for prices. Right-click a material to see which recipes use it.') or 'Click Add a recipe to start a plan.')
 elseif tab=='ahUses' then
  add('Shopping List','close');p.hint2:SetText('Click to return to your list.')
 elseif tab=='ahResults' then
  add('Back','close')
  if not t.empty and t.job and not t.job.ingredient and not t.job.comparison and p:LocalListing(t,row) then
   p.hint2:SetText(t.manualLimit and 'Click a stackable item to choose how many to buy.' or 'Click a result for details.')
  elseif not t.empty and t.job and t.job.ingredient then
   p.hint2:SetText(t.need and 'Click the item to check the total. Review the quote before buying.'
    or t.manualLimit and 'Click the item to choose a quantity in PadChat.' or 'Refresh the price or go back to your ingredients.')
  end
  if not t.empty then add(p.searchField.sortByName and 'Sort by price' or 'Sort by name','delete') end
  if not t.job or not t.job.waiting then add('Refresh','space') end
  add('Shopping List','list')
 elseif tab=='ahRecent' or tab=='ahBags' or tab=='ahMatches' or tab=='ahFind' or tab=='ahGuide' then
  add('Back','close')
  if tab=='ahRecent' and not t.empty then add(row.pinned and 'Unpin' or 'Pin','delete') end
  if tab=='ahMatches' and row.material then add('Show in list','delete') end
  if tab=='ahBags' or tab=='ahRecent' then add('Refresh','space') end
 elseif tab=='ahCost' then
  add('Cancel','close');add('Zero amount','reset')
  p.hint2:SetText('Click a coin row for +1 or right-click for -1. Scroll to adjust by 10.')
 elseif tab=='ahFlips' then
  p.hint:SetText(p.flipScan and 'Click Stop to keep completed prices.' or 'Click Refresh to check prices. Click a deal to compare listings.')
  return
 elseif tab=='ahSales' or tab=='ahBought' or tab=='ahSummary' or tab=='ahActive' or tab=='ahSell' then
  if row.flag then p.hint:SetText('Click a row to include or exclude it. Click Back to sales to finish.');return end
  p.hint:SetText((tab=='ahSales' and row.receipt and 'Click a sale to set its cost.   ' or
   tab=='ahSummary' and 'Click a row to change the period.   ' or row.query and 'Click for prices.   ' or '')..
   'Click a tab to switch views.'..(#t.items>(t.pageSize or 5) and '   Scroll for more.' or ''))
  return
 else return end
 p.hint:SetText('')
 h.actions=h.actions or {}
 for i=#items+1,#h.actions do h.actions[i]:Hide() end
 for i,v in ipairs(items) do
  local b=h.actions[i]
  if not b then
   b=p.NewFrame('Button',nil,h);h.actions[i]=b
   b:SetSize(150,28)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   b.text=toolText(b,4,0,142,28,15,'CENTER')
   if p.MenuRow then p:MenuRow(b) end
   b:SetScript('OnMouseDown',function(btn,key)
    p:BeginListPress(btn,key)
    btn.press=key=='LeftButton' and {tool=p.tool,action=btn.action,row=p.tool and p.tool.items[p.tool.index]} or nil
   end)
   b:SetScript('OnClick',function(btn,key)
    local held,tool=btn.press,p.tool;btn.press=nil
    if not p:EndListPress(btn,key) or key~='LeftButton' or not held or not tool or tool~=held.tool or held.action~=btn.action
     or held.row~=tool.items[tool.index] or not btn:IsShown() or not p.open or p.order or p.voiceCapture or p.tvActionFailed
     or InCombatLockdown() or p:StudioModal() or not p.searchField or not p:SearchFieldReady() then return end
    p:NoteInput(false);p.topKey=nil
    if btn.action=='reset' and tool.auction=='ahCost' then tool.index=1;p:Act('delete')
    elseif btn.action=='uses' then p:ShoppingUses(tool)
    elseif btn.action=='queuePlan' then p:TogglePlanPickup(tool)
    elseif btn.action=='recipes' then p:AuctionList('ahMaterials')
    elseif btn.action=='list' then p.searchField.buyOnly=nil;p:ShoppingList(false)
    else p:Act(btn.action) end
   end)
   b:SetScript('OnLeave',P.CancelListPress)
   b:SetScript('OnHide',function(btn) btn.press=nil;P.CancelListPress(btn) end)
  end
  b.action=v[2];b.text:SetText(v[1]);p:PaintKey(b,false,false)
  b:ClearAllPoints();b:SetPoint('BOTTOM',p.frame,'BOTTOM',(i-(#items+1)/2)*158,61);b:Show()
 end
end
-- Keep all eight stick directions for chat. The four corner shortcuts
-- share the same press/drag safeguards as the sectors.
local wheelShortcuts={
 {'delete','PAD3','Square','X','Inbox'},{'space','PAD4','Triangle','Y','Recent'},
 {'channel','PADLSHOULDER','L1','LB','Keyboard'},{'suggest','PADRSHOULDER','R1','RB','Recipe Plans'}
}
local function shortcutCount(b,name,n)
 if not b.count then
  b.text:SetText(b.prefix..name..(n>0 and ' ('..n..')' or ''))
  return
 end
 b.text:SetText(b.prefix..name)
 if n>0 then
  b.count:SetText(n>99 and '99+' or tostring(n));b.pcBadge:Show();b.count:Show()
 else b.pcBadge:Hide();b.count:Hide() end
end
local function wheelLists(p,t)
 local dial=p.channelDial
 local parent=dial and dial.session==t and dial or p.toolHeader
 local buttons=parent.chatLists
 if not buttons then
  buttons={}
  parent.chatLists=buttons
  for i,shortcut in ipairs(wheelShortcuts) do
   local b=p.NewFrame('Button',nil,parent)
   buttons[i]=b
   b.lowerShortcut=i>2
   if parent==dial then
    if b.lowerShortcut then
     b:SetSize(130,68);b:SetPoint('CENTER',parent,'CENTER',i==3 and -168 or 168,-171)
     b.text=toolText(b,0,45,130,22,14,'CENTER')
    else
     b:SetSize(146,86);b:SetPoint('CENTER',parent,'CENTER',i==1 and -158 or 158,173)
     b.text=toolText(b,0,1,146,24,15,'CENTER')
    end
    p:DialShortcut(b,i)
   else
    b:SetSize(149,36);b:SetPoint('RIGHT',parent,'RIGHT',(i-4)*153,0)
    b.text=toolText(b,3,0,143,36,14,'CENTER')
   end
   b:SetScript('OnEnter',function() b.text:SetTextColor(1,1,1) end)
   b:SetScript('OnLeave',function() cancelWheelPress(b);b.text:SetTextColor(unpack(b.accent)) end)
   local action=shortcut[1]
   b:SetScript('OnHide',cancelWheelPress)
   b:SetScript('OnMouseDown',pressWheel)
   p:DragButton(b,function(_,key)
    local t=takeWheelPress(b,key)
    if t and t.items.chatWheel then p:Act(action) end
   end,parent==dial and dial.carrier.pcGrip or nil)
  end
 end
 if parent~=dial then p.toolPage:Hide();p.toolHeading:SetSize(126,38);p.toolHeading:SetText('Channels') end
 local pad,ps=p:PadHints(),p:ControllerBindingMode()=='sony'
 t.inboxButton=buttons[1]
 for i,b in ipairs(buttons) do
  local shortcut=wheelShortcuts[i]
  local key=p:PadGlyph(shortcut[2],ps and shortcut[3] or shortcut[4])
  b.prefix=pad and key..'  ' or ''
  if parent==dial then
   if p.DialListSkin then p:DialListSkin(b) end
   if dial.pcClass then b.accent=dial.pcClass.ink
   elseif dial.pcFaction=='Alliance' then b.accent={.81,.94,1}
   elseif dial.contrast then b.accent={1,1,.6}
   elseif dial.pcModern or p:WarcraftTheme() then b.accent={1,.88,.59}
   else b.accent={.79,.98,1} end
  else b.accent=p:NoticeSkin(b,i==1 and 'whisper' or 'chat') end
  b.text:SetTextColor(unpack(b.accent))
  if i==2 then shortcutCount(b,'Recent',t.items.recentCount)
  elseif b.lowerShortcut then b.text:SetText(b.prefix..shortcut[5]) end
  if b.lowerShortcut and not t.items.planShortcut then b:Hide() else b:Show() end
 end
 p:WheelInboxCount(p:UnreadCount())
end
-- A new whisper can update the count without moving the highlighted
-- sector, rebuilding the wheel or changing the recipient under the stick.
function P:WheelInboxCount(n)
 local b=self.tool and self.tool.inboxButton
 if b and self.open and not InCombatLockdown() then shortcutCount(b,'Inbox',n) end
end
local function clipped(line,width)
 return (line.IsTruncated and line:IsTruncated()) or (line.GetStringWidth and line:GetStringWidth()>width)
end
function P:DrawTools()
 if not self.tool then return end
 if self.toolHeader and self.toolHeader.chatLists and not self.tool.items.chatWheel then
  self.toolPage:Show()
  for _,b in ipairs(self.toolHeader.chatLists) do b:Hide() end
 end
 if self.marketSummary then self.marketSummary:Hide() end
 if self.quotePanel then self.quotePanel:Hide() end
 local t=self.tool
 if self.toolHeader and self.toolHeader.actions and (t.auction~='ahList' and t.auction~='ahCost' or self:PadHints()) then
  for _,btn in ipairs(self.toolHeader.actions) do btn:Hide() end
 end
 local lines=self:ListLines(t,self.listCapacity or 5)
 if not t.pageSize or self.panelHeight~=self:ListHeight(t,lines) or t.book and t.book.lines~=lines then
  self:PlaceKeyboard()
 end
 if t.title=='Quick messages' and t.index<=6 then self.quickIndex=t.index end
 if not t.items[t.index].bagItem then self:HideBagDetail() end
 for _,row in ipairs(self.keys) do for _,button in ipairs(row) do button:Hide() end end
 if not InCombatLockdown() and self.sendButton:IsShown() then self.sendButton:Hide() end
 if not t.wheel then self:HideChannelDial() end
 if t.book then self:DrawBook(t);self:DrawTopFocus();return end
 self:HideRecipeInfo()
 if self.recipePanel then self.recipePanel:Hide() end
 if not (t.wheel and self:ShowChannelDial(t)) then
  self:DrawToolRows(t)
 end
 if t.items.chatWheel then wheelLists(self,t) end
 self:ToolHints(t)
 if not t.wheel then self:DrawTopFocus() end
 if not self:PadHints() and not t.order then
  local choice=t.items[t.index]
  if t.wheel then
   local dial=self.channelDial
   local guide=t.addonWheel and 'Click an addon' or t.auctionWheel and 'Click a section' or 'Click a channel'
   guide=guide..(dial and dial.session==t and dial.carrier.pcGrip and '     Drag to move' or ' to select it.')
   if choice.reply then guide=choice.sender and 'Reply to '..choice.sender or 'No whispers received this session.' end
   if dial and dial.session==t and dial.carrier.pcGrip and not t.addonWheel then
    guide=guide..'     Right-click centre to exit'
   end
   if t.addonWheel and t.addonWheel.pages>1 then guide=guide..'     Scroll for more' end
   self.hint2:SetText(guide)
   if dial and dial.session==t then
    dial.help:SetText(t.addonWheel and self.hint:GetText()..'\n'..guide or t.auctionWheel and guide..'\n'..choice.hint or guide)
   end
  elseif not t.auction and not t.items.inboxTitle then
   self.hint2:SetText(#t.items>(t.pageSize or 10) and 'Click to select     Scroll to change pages' or 'Click to select')
   if t.title=='Edit draft' then self.keyboardHint:SetText('Click the message area on the keyboard to edit your draft.') end
  elseif t.auction=='ahClear' then
   self.hint:SetText(t.items[2].queueCount and 'Click Queue all to confirm, or Cancel to go back.' or 'Click Keep list to go back or Clear list to remove your plans.')
  elseif t.auction=='ahList' or t.auction=='ahResults' or t.auction=='ahMatches' or t.auction=='ahFind' or t.auction=='ahGuide' or t.auction=='ahRecent' or t.auction=='ahBags' then
   self.hint:SetText(t.empty and 'No items available.' or 'Click a row to select it.')
   self.hint2:SetText(#t.items>(t.pageSize or 5) and 'Use the mouse wheel to change pages.' or '')
  end
  mouseActions(self,t)
 end
 if t.auction=='ahList' and not t.review and not t.notice and not self.topKey and t.supply
  and t.supply.total>0 and not t.pickups and not self.searchField.planRecipes
  and not t.items[t.index].orderRecord and (t.submitted or 0)==0 and self:MarketTip(t,'shopping') then
  local old=self.hint2:GetText()
  local tip=t.hasPickups and 'Pickups shows bank and mail.' or 'Totals cover all plans.'
  if not self:PadHints() then self.hint2:SetText((t.items[t.index].item and 'Click for prices. Right-click for recipes.   ' or '')..tip)
  else self.hint2:SetText(old..'     '..tip) end
  if clipped(self.hint2,732) then self.hint2:SetText(old) end
 end
end
-- Only the display drops zero denominations. Calculations, comparisons
-- and order checks stay in integer copper. Zero is distinct from no price.
local coinFormats={}
function P.CoinIcon(metal,size)
 size=size or 14
 return '|TInterface\\MoneyFrame\\UI-'..metal..'Icon:'..size..':'..size..':0:0|t'
end
local function coins(n,space,size)
 if not n then return 'Unavailable' end
 size=size or (space=='' and 12 or 14)
 local icons=coinFormats[size]
 if not icons then
  icons={P.CoinIcon('Gold',size),P.CoinIcon('Silver',size),P.CoinIcon('Copper',size)}
  coinFormats[size]=icons
 end
 local g,s,c=math.floor(n/10000),math.floor(n/100)%100,n%100
 local gap=space=='' and '' or ' '
 local value=g>0 and ('%.0f'):format(g)..icons[1] or ''
 if s>0 then value=value..(g>0 and gap or '')..s..icons[2] end
 if c>0 or value=='' then value=value..(value~='' and gap or '')..c..icons[3] end
 return value
end
-- Shared by trade, vendor, recipe and Auction House displays.
P.Coins=coins
function P:SaleTotalPreview(field,digits)
 if not field or not field.saleID or field.priceKind=='BidPrice' then return end
 local amount=type(digits)=='string' and digits:match('^%d+$') and tonumber(digits)
 if not amount or amount<field.min or amount>field.max then return end
 local live=self:CurrentNumberField(field)
 if not live then return 'Listing changed. Reopen the field.' end
 local sale=live.owner
 local price=sale.Price
 local money=price and price.MoneyInput
 if not money or not price.IsVisible or not price:IsVisible() or not money:IsVisible()
  or money.IsForbidden and money:IsForbidden() or money.IsProtected and money:IsProtected() then return end
 local function number(box,max)
  if not box or box.IsForbidden and box:IsForbidden() or box:IsProtected() or not box:IsVisible() then return end
  if live.box==box then return amount end
  local text=box:GetText()
  if issecretvalue and issecretvalue(text) or type(text)~='string' or not text:match('^%d*$') then return end
  local n=tonumber(text) or 0
  if n<=max then return n end
 end
 local qty=number(sale.Quantity.InputBox,9999999)
 local gold=number(money.GoldBox,9999999)
 local silver=number(money.SilverBox,99)
 local copper=money.hideCopper and 0 or number(money.CopperBox,99)
 if not qty or qty<1 or not gold or not silver or not copper then return end
 local unit=gold*10000+silver*100+copper
 if unit==0 then return 'No buyout price. Review in Auctionator.' end
 if unit*qty>=1e15 then return end
 return 'Each  '..coins(unit,' ')..'     x '..qty..'     Total before fees  '..coins(unit*qty,' ')
end
local function auctionPrice(item)
 return coins(item.minimum,' ')
end
-- Market presentation is read-only. Keep the shared preview and row buttons
-- intact so returning to the keyboard never changes its focus or action.
local function singleLine(line)
 if line.SetWordWrap then line:SetWordWrap(false) end
 return line
end
-- A texture tag cannot be cut at a byte offset. Tighten spacing first,
-- then fit large amounts inside dedicated money columns without rounding.
local function fitMoney(line,value,width,base)
 if base and line.coinFont then
  line:SetFont('Fonts\\FRIZQT__.TTF',base,'OUTLINE');line.coinFont=nil
 end
 line:SetText(value)
 if type(value)~='string' or not value:find('|TInterface\\MoneyFrame\\',1,true) or not clipped(line,width) then return end
 local compact=value:gsub('|t +(%d)','|t%1'):gsub('Icon:%d+:%d+:0:0|t','Icon:12:12:0:0|t')
 line:SetText(compact)
 if not clipped(line,width) then return end
 compact=compact:gsub(' +',' ')
 line:SetText(compact)
 if base then
  for size=base-1,12,-1 do
   if not clipped(line,width) then break end
   line:SetFont('Fonts\\FRIZQT__.TTF',size,'OUTLINE');line.coinFont=true
  end
 end
end
P.FitMoney=fitMoney
local function fit(line,value,width,suffix)
 suffix=suffix or ''
 if value:find('|TInterface\\MoneyFrame\\',1,true) then
  fitMoney(line,value..suffix,width)
  return clipped(line,width)
 end
 line:SetText(value..suffix)
 if not clipped(line,width) then return false end
 local low,high=0,#value-1
 while low<high do
  local mid=math.ceil((low+high)/2)
  line:SetText(short(value,mid)..suffix)
  if clipped(line,width) then high=mid-1 else low=mid end
 end
 line:SetText(short(value,low)..suffix)
 return true
end
local function marketSummary(p,art,name,detail,caption,value,source)
 local h=p.marketSummary
 if not h then
  h=p.NewFrame('Frame',nil,p.frame);p.marketSummary=h
  h:SetPoint('TOPLEFT',30,-60);h:SetSize(720,94)
  h.name=singleLine(toolText(h,88,9,410,40,23,'LEFT'))
  h.name:SetTextColor(1,.86,.5)
  h.detail=singleLine(toolText(h,88,51,410,30,17,'LEFT'))
  h.detail:SetTextColor(.88,.92,1)
  h.source=singleLine(toolText(h,88,65,410,24,15,'LEFT'))
  h.source:SetTextColor(.6,.95,.87)
  h.separator=h:CreateTexture(nil,'ARTWORK')
  h.separator:SetSize(1,64);h.separator:SetPoint('TOPLEFT',510,-15)
  h.separator:SetColorTexture(.83,.68,.39,.65)
  h.caption=toolText(h,520,11,190,28,16,'CENTER');h.caption:SetTextColor(.83,.88,.97)
  h.value=singleLine(toolText(h,520,39,190,42,22,'CENTER'))
  h.value:SetTextColor(1,.85,.46)
 end
 p.preview:SetText('')
 p:DrawBagIcon(h,art or {browse=true})
 h.itemArt:SetSize(62,62);h.itemArt.icon:SetSize(58,58)
 if h.split~=(source~=nil) then
  h.split=source~=nil
  h.name:ClearAllPoints();h.name:SetPoint('TOPLEFT',88,h.split and -1 or -9)
  h.detail:ClearAllPoints();h.detail:SetPoint('TOPLEFT',88,h.split and -37 or -51)
 end
 if source then
  if source:find('|TInterface',1,true) then fitMoney(h.source,source,410,15)
  else
   if h.source.coinFont then h.source:SetFont('Fonts\\FRIZQT__.TTF',15,'OUTLINE');h.source.coinFont=nil end
   fit(h.source,source,410)
  end
  h.source:Show()
 else h.source:Hide() end
 -- Leave room for the outline at either end of the measured string.
 fit(h.name,name,406);fitMoney(h.detail,detail,406,17)
 h.caption:SetText(caption);fitMoney(h.value,value,186,22)
 h:Show()
end
-- A common toolbar height with the original mouse target above and below.
local function marketTab(b,x,w)
 b.pcMarketWidth=w
 b:ClearAllPoints();b:SetPoint('TOPLEFT',x,-5);b:SetSize(w,28)
 if b.SetHitRectInsets then b:SetHitRectInsets(0,0,-4,-4) end
end
local function marketColumns(p,heading,middle,last)
 local h=p.toolHeader
 if not h.middle then
  h.middle=toolText(h,426,0,132,38,16,'RIGHT')
  h.middle:SetTextColor(.83,.88,.96)
 end
 p.toolHeading:SetSize(405,38);p.toolHeading:SetText(heading)
 h.middle:SetText(middle);h.middle:Show()
 p.toolPage:ClearAllPoints();p.toolPage:SetPoint('TOPLEFT',569,0)
 p.toolPage:SetSize(154,38);p.toolPage:SetText(last)
 columnRule(h,'quantityRule',418,6,26);columnRule(h,'priceRule',563,6,26)
end
local function pageLabel(t)
 return #t.items>(t.pageSize or 5) and ('     '..math.ceil(t.index/(t.pageSize or 5))..' / '..math.ceil(#t.items/(t.pageSize or 5))) or ''
end
-- Tabs belong to PadChat's own list header. The game keeps control of
-- native auction tabs and the list never submits a search on a tab switch.
function P:ChooseListTab(crafts)
 local f,t=self.searchField,self.tool
 if not crafts and not f.planRecipes and not t.pickups and t.submitted and t.submitted>0 then
  f.buyOnly=not f.buyOnly
 end
 self:ShoppingList(crafts)
end
local supplyKeys={
 {'bags','Bags','79edb3',.47,.93,.70},{'bank','Bank','85caff',.52,.79,1},
 {'mail','Mail','8de5f4',.55,.90,.96},{'due','Due','d2b5ff',.82,.71,1},{'buy','To buy','ffd283',1,.82,.51},
 {'check','Check','ff9678',1,.59,.47}
}
local function shoppingMeter(p,t)
 local s=t.supply
 if not s or s.total==0 or t.notice then return end
 local h=p.toolHeader
 local meter=h.supplyMeter
 if not meter then
  meter=p.NewFrame('Frame',nil,h);h.supplyMeter=meter
  meter:SetPoint('TOPLEFT',10,9);meter:SetSize(720,4)
  for i,k in ipairs(supplyKeys) do
   local bar=meter:CreateTexture(nil,'ARTWORK')
   bar:SetColorTexture(k[4],k[5],k[6],.94);meter[i]=bar
  end
 end
 local x,sum,parts=0,0,{}
 for i,k in ipairs(supplyKeys) do
  local n=s[k[1]]
  sum=sum+n
  local stop=math.floor(720*sum/s.total+.5)
  local bar=meter[i]
  if stop>x then
   bar:ClearAllPoints();bar:SetPoint('TOPLEFT',x,0);bar:SetSize(math.max(1,stop-x-1),4);bar:Show()
  else bar:Hide() end
  if n>0 or k[1]=='buy' and s.check==0 then
   parts[#parts+1]='|cff'..k[3]..k[2]..' '..n..'|r'
  end
  x=stop
 end
 meter:Show()
 return table.concat(parts,'     ')
end
local function shoppingTabs(p,edit)
 local h=p.toolHeader
 if not h.shopping then
  h.shopping={}
  for i,label in ipairs({'Missing Materials','Planned Crafts','Clear list','Pickups','Queue all'}) do
   local b=p.NewFrame('Button',nil,h)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   b.text=singleLine(toolText(b,3,0,90,36,15,'CENTER'));b.label=label
   b.stripe=b:CreateTexture(nil,'OVERLAY');b.stripe:SetPoint('BOTTOM',0,2)
   b.clearList=i==3
   b.crafts=i==2
   b.pickups=i==4;b.queueAll=i==5
   b:SetScript('OnLeave',P.CancelListPress)
   b:SetScript('OnHide',P.CancelListPress)
   b:SetScript('OnMouseDown',function(button,key) p:BeginListPress(button,key) end)
   b:SetScript('OnClick',function(button,key)
    if p.tool and p.tool.auction=='ahList' and p:EndListPress(button,key) then
     p.topKey=nil
     if button.queueAll or button.clearList then p:ReviewShoppingList(button.queueAll)
     elseif button.pickups then p:ChooseListTab('pickups')
     else p:ChooseListTab(button.crafts) end
    end
   end)
   h.shopping[i]=b
  end
 end
 p.toolHeading:Hide()
 local t=p.tool
 local expanded=t.hasPickups or t.pickups
 local x=0
 for _,i in ipairs({1,2,4,5,3}) do
  local b=h.shopping[i]
  if b.clearList and not t.canClear or b.pickups and not expanded or b.queueAll and not t.canQueue then b:Hide()
  else
   local w=t.canQueue and (expanded and ({78,63,79,76,86})[i] or ({103,79,94,0,104})[i])
    or expanded and ({104,84,90,104})[i] or ({154,141,94})[i]
   local label=(expanded or t.canQueue) and ({'Missing','Crafts','Clear list','Pickups','Queue all'})[i] or b.label
   if i==1 and p.searchField.buyOnly then label='Still to buy' end
   local key=({'missing','crafts','clearList','pickups','queueAll'})[i]
   local active=key==(t.pickups and 'pickups' or edit and 'crafts' or 'missing')
   marketTab(b,x,w)
   b.text:SetSize(w-6,28);b.text:SetText(label)
   if t.canQueue and clipped(b.text,w-6) then b.text:SetFont('Fonts\\FRIZQT__.TTF',13,'OUTLINE');b.small=true
   elseif not t.canQueue and b.small then b.text:SetFont('Fonts\\FRIZQT__.TTF',15,'OUTLINE');b.small=nil end
   b.stripe:SetSize(w-10,2)
   p:MarketFace(b,w,p.topKey==key,active)
   b:Show();x=x+w+6
  end
 end
end
function P:DrawToolRows(t)
 self:ToolChrome(t)
 self.toolButtons=self.toolButtons or {}
 local size=t.pageSize or (t.auction and 5 or 10)
 -- In the shortest report window the optional Undo row must still be
 -- reachable. Scrolling over a coin edits its value.
 local compactCost=t.auction=='ahCost' and size==4 and #t.items==5
 if compactCost then size=5 end
 local first=math.floor((t.index-1)/size)*size+1
 for i=1,math.max(size,#self.toolButtons) do
  local button=self.toolButtons[i]
  if not button then
   button=self.NewFrame('Button',nil,self.frame)
   button.fill=button:CreateTexture(nil,'BACKGROUND');button.fill:SetAllPoints()
   button.text=button:CreateFontString(nil,'OVERLAY');button.text:SetFont('Fonts\\FRIZQT__.TTF',17,'OUTLINE')
   if self.MenuRow then self:MenuRow(button) end
   button.text:SetPoint('CENTER')
   button:SetScript('OnEnter',function(b)
    if P.tool and not P.tool.order and P.tool.auction~='ahClear' and b:IsShown() and P.tool.index~=b.index and P.tool.items[b.index] and not InCombatLockdown() then
     P.tool.index=b.index;P.tool.pageSlot=nil
     if P.tool.auction and P.searchField then P.tool.pageRow=nil;P.searchField.positions[P.tool.auction]=b.index end
     P:DrawTools()
    end
   end)
   button:SetScript('OnLeave',P.CancelListPress)
   button:SetScript('OnHide',P.CancelListPress)
   if button.RegisterForClicks then button:RegisterForClicks('LeftButtonUp','RightButtonUp') end
   button:SetScript('OnMouseDown',function(b,key)
    P:BeginListPress(b,key)
    -- Recipient lists and review buttons can change under the pointer
    -- just like live market rows. Bind the press to the original row.
    b.auctionPress=P.tool and P.tool.items[b.index] or nil
    if P.tool and P.tool.order then P.tool.mouseOrderPress=b.auctionPress end
    b.pressKey=key
   end)
   button:SetScript('OnClick',function(b,key)
    local press=b.auctionPress;b.auctionPress=nil
    if not P:EndListPress(b,key) then return end
    if press and (not P.tool or b.pressKey~=key or press~=P.tool.items[b.index]) then return end
    local row=P.tool and P.tool.items[b.index]
    if row and (row.inboxThread or row.replyThread) then
     if press~=row or not b:IsShown() or InCombatLockdown() or P.tvActionFailed then return end
     P:NoteInput(false);P.topKey=nil
     if not P.tool or P.tool.items[b.index]~=row then return end
     P.tool.index=b.index
     if key=='LeftButton' then P:MouseInboxReply(row)
     elseif key=='RightButton' and row.inboxThread then P:Act('select') end
     return
    end
    if P.tool and P.tool.stockSession and (not press or b.pressKey~='LeftButton' or key~='LeftButton') then return end
    if key=='RightButton' then
     if press and b.pressKey==key and P.tool.auction=='ahList' and press.uses and not P.tool.review
      and P.open and not P.voiceCapture and not P.order and not InCombatLockdown() and not P.tvActionFailed then
      P:NoteInput(false);P.topKey=nil;P.tool.index=b.index;P:ShoppingUses(P.tool)
     elseif press and b.pressKey==key and P.tool.auction=='ahList' and press.pickupAction
      and P.open and not P.order and not P.voiceCapture and not P.tvActionFailed and not InCombatLockdown() then
      P:NoteInput(false);P.topKey=nil;P.tool.index=b.index;P:TogglePlanPickup(P.tool)
     elseif press and b.pressKey==key and P.tool.auction=='ahCost' and b.index<=3 then
      P:NoteInput(false);P.topKey=nil;P.tool.index=b.index;P:Act('left')
     end
     return
    end
    if P.tool and P.tool.auction=='ahClear' and (key~='LeftButton' or not press) then return end
    if P.tool and P.tool.order then
     local held=P.tool.mouseOrderPress;P.tool.mouseOrderPress=nil
     if key=='LeftButton' and b.pressKey==key and press and held==press and press==P.tool.items[b.index] then
      P:NoteInput(false);P.tool.index=b.index;P:OrderPress(b.index,press)
     end
     return
    end
    if P.tool and P.tool.items[b.index] then P.topKey=nil;P.tool.index=b.index;P:Act('select') end
   end)
   if button.EnableMouseWheel then
    button:EnableMouseWheel(true)
    button:SetScript('OnMouseWheel',function(b,delta)
     if P.tool and P.IsReportView(P.tool.auction) then
      if not listReady(P) or not b:IsShown() or not b.index or not P.tool.items[b.index]
       or type(delta)~='number' or delta==0 then return end
      P.tool.listPress=nil
     end
     if P.tool and P.tool.auction=='ahCost' and b.index and b.index<=3 and delta~=0 then
      P:NoteInput(false);P.topKey=nil;P.tool.index=b.index
      P:Act(delta>0 and 'suggest' or 'channel');return
     end
     if P.tool and P.tool.auction then P:AuctionScroll(delta);return end
     if P.tool and not P.tool.wheel and #P.tool.items>(P.tool.pageSize or 10) then P:Act(delta>0 and 'channel' or 'suggest') end
    end)
   end
   self.toolButtons[i]=button
  end
  local j=first+i-1;button.index=j
  local item=i<=size and t.items[j]
  if button.supplyTrack then button.supplyTrack:Hide();button.supplyFill:Hide() end
  if button.itemArt then button.itemArt:Hide() end
  if button.priceRule then button.priceRule:Hide() end
  if button.quantityRule then button.quantityRule:Hide() end
  if not item then button.index=nil;button.auctionPress=nil;button:Hide() else
   local w,h,x,y=364,43,202+376*((i-1)%2),223+48*math.floor((i-1)/2)
   if item.editHint and #t.items<=8 then
    h=51;y=227+57*math.floor((i-1)/2)
   elseif t.auction=='ahOrder' then
    w,h,x,y=640,52,390,339+62*(i-1)
   elseif compactCost then
    w,h,x,y=740,35,390,219+38*(i-1)
   elseif t.auction then
    w,x,y=740,390,223+48*(i-1)
   elseif t.wheel then
    local angle=(i-1)*2*math.pi/#t.items
    x,y=390+268*math.sin(angle),318-96*math.cos(angle)
    w,h=160,44
   end
   button:ClearAllPoints();button:SetPoint('CENTER',self.frame,'TOPLEFT',x,-y)
   button:SetSize(w,h);button.text:ClearAllPoints()
   local art=item.bagItem or item.result
   local order=t.auction=='ahOrder'
   local shopping=t.auction=='ahList' and (item.item or item.recipeID)
   local prices=t.auction=='ahResults' and self.searchField.market
   local extra=order and 0 or item.price and 315 or 0
   button.text:SetPoint('CENTER',(art and 19 or 0)-extra/2,0)
   button.text:SetSize(w-(art and 62 or 24)-extra,h-2);button.text:SetJustifyH((order or t.wheel) and 'CENTER' or 'LEFT')
   if order then
    button.text:SetText(j==2 and item.price and ('Buy '..self.order.qty..' for '..item.price) or item.label)
   elseif item.planPreview or item.unlink or item.bagItem or shopping or prices or t.auction=='ahMatches' or item.summary or item.flag or t.auction=='ahRecent' or item.fixToken then
    fit(button.text,item.label,w-(art and 62 or 24)-extra)
   elseif item.person then fit(button.text,item.label,w-28,item.role and ('    '..item.role) or item.subgroup and ('    '..item.subgroup) or '')
   else button.text:SetText(short(item.wheelCaption or item.label,t.wheel and 15 or item.price and 36 or 52)) end
   self:PaintKey(button,not self.topKey and t.index==j,false)
   if item.editHint and item.blocked and item.blocked() and t.index~=j then button.text:SetTextColor(.63,.64,.68) end
   if button.available then button.available:Hide() end
   if item.price and not order then
    if not button.price then button.price=singleLine(toolText(button,445,0,278,43,16,'RIGHT')) end
    button.price:ClearAllPoints()
    local columns=t.auction=='ahResults' or shopping
    local priceWidth=columns and 154 or 278
    if t.auction then
     columnRule(button,'priceRule',columns and 563 or 429,8,27,.46)
     if columns then columnRule(button,'quantityRule',418,8,27,.46) end
    end
    button.price:SetPoint('TOPRIGHT',-17,0);button.price:SetSize(priceWidth,compactCost and h or 43)
    if t.auction=='ahResults' or shopping then
     if not button.available then button.available=toolText(button,426,0,132,43,16,'RIGHT') end
     if item.pickup then button.available:SetText(item.fromBank>0 and tostring(item.fromBank) or '-')
     elseif item.recipeID and shopping then fit(button.available,item.profession,132)
     else button.available:SetText(shopping and (item.price:match('     (.+)$') or '?') or (item.quantity or '?')..(prices and '' or ' listed')) end
     if button.text.GetTextColor then
      button.available:SetTextColor(button.text:GetTextColor())
      button.price:SetTextColor(button.text:GetTextColor())
     end
     button.available:Show()
     local amount
     if item.pickup then
      local arrived,due=self:AllocateMail(item.mail,item.due,item.fromMail)
      amount=arrived>0 and tostring(arrived) or '-'
      if due>0 then
       amount=(arrived>0 and amount..'   ' or '')..'Due '..due
       button.price:SetText(amount)
       if clipped(button.price,priceWidth-4) then amount=arrived..' / '..due end
      end
     end
     fitMoney(button.price,amount or shopping and (item.orderLabel or item.crafts or item.checkBank and '?' or item.missing or '?') or auctionPrice(item),priceWidth,16)
     if shopping and not item.pickup and item.missing and not item.checkBank and item.qty>0 then
      if not button.supplyTrack then
       button.supplyTrack=button:CreateTexture(nil,'OVERLAY')
       button.supplyTrack:SetPoint('TOPLEFT',426,-33);button.supplyTrack:SetSize(132,4)
       button.supplyTrack:SetColorTexture(.03,.04,.06,.9)
       button.supplyFill=button:CreateTexture(nil,'OVERLAY',nil,1)
       button.supplyFill:SetPoint('TOPLEFT',426,-33);button.supplyFill:SetColorTexture(.36,.94,.84,1)
      end
      button.supplyTrack:Show()
      local bar=math.floor(132*(item.qty-item.missing)/item.qty)
      if bar>0 then button.supplyFill:SetSize(bar,4);button.supplyFill:Show() end
     end
    else
     if button.text.GetTextColor then button.price:SetTextColor(button.text:GetTextColor())
     else button.price:SetTextColor(1,1,1) end
     -- High contrast on the orange selection. Keep the word and sign.
     local price=item.price
     if item.outcome and not self.topKey and t.index==j then
      price=price:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
      button.price:SetTextColor(1,1,1)
     end
     fitMoney(button.price,price,priceWidth,16)
    end
    button.price:Show()
   elseif button.price then button.price:Hide() end
   if art then self:DrawBagIcon(button,art) end
   button:Show()
  end
 end
end
-- Only offer this on a single-page material lookup. The source is a
-- snapshot for the hint. Rebuild the list before moving the highlight.
local function nextMaterial(p,t)
 local job=t.job or t.order and t.order.job
 local source=job and job.source
 local receipt=t.order and t.order.state=='done'
 if not source or not (source.auction=='ahList' or receipt and source.book and job.recipeName)
  or not job.id or job.waiting or not receipt and #t.items~=1 then return end
 for offset=1,#source.items-1 do
  local row=source.items[(source.index-1+offset)%#source.items+1]
  if row.item and row.item~=job.id and row.missing and row.missing>0 and not row.alternative and not row.checkBank
   and not (p.ordered and p.ordered[row.item]) then return row end
 end
end
local function wheelGuide(t)
 return t.releaseWheel and 'Right stick  Aim and release' or 'Right stick  Aim and confirm'
end
-- Keep the tip stable while this view redraws. Only the four flags are saved.
function P:MarketTip(view,key)
 local seen=self.db.marketTipsSeen
 if type(seen)~='table' then seen={};self.db.marketTipsSeen=seen end
 if seen[key] and view.pcTip~=key then return false end
 seen[key]=true;view.pcTip=key
 return true
end
function P:ToolHints(t)
 local item=t.items[t.index].bagItem
 if item then self:ShowBagDetail(item,t.index) end
 self.hint:SetTextColor(1,.9,.64)
 local wheelHint=({Group='Choose your instance group, party or a player.',Whisper='Choose a character to whisper.', ['Battle.net']='Choose a Battle.net friend.',Reply='Reply to the last whisper sender.'})[t.items[t.index].label]
 self.hint:SetText(t.wheel and (wheelHint or 'Switch your draft to '..t.items[t.index].label..'.') or short(t.items[t.index].label,78))
 local ps=self:ControllerBindingMode()=='sony'
 local choice=t.items[t.index]
 if P.IsReportView(t.auction) then return self:ReportHints(t,choice,ps) end
 local verb=choice.resume and ' resume' or ' choose'
 local controls=self:PadGlyph('PAD1',ps and 'Cross' or 'A')..verb..'     '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..' back'
 if choice.editHint then
  if t.items.planTitle then
   self.channel:SetText(t.items.planTitle);self.channel:SetTextColor(1,.87,.56)
  elseif t.items.inboxTitle then
   self.channel:SetText(t.items.inboxTitle);self.channel:SetTextColor(1,.78,.96)
  end
  local mouseInbox=t.items.inboxTitle and not self:PadHints()
  if mouseInbox and choice.inboxThread then
   local last=choice.inboxThread.lines[1]
   self.preview:SetText(short((last.mine and 'You' or choice.inboxThread.name)..'   •   '..last.text,125))
   t.hasPreview=true
  elseif choice.planPreview then
   self.preview:SetText(choice.planPreview)
  elseif choice.incoming or t.items.inboxPreview then
   self.preview:SetText(short(choice.incoming or t.items.inboxPreview,125));t.hasPreview=true
  elseif t.items.inboxTitle then
   self.preview:SetText('Choose a conversation to read or reply.')
  elseif t.hasPreview then
   t.hasPreview=nil;self.preview:SetText(self:GetText()~='' and self.model:Preview() or t.title)
  end
  local why=choice.blocked and choice.blocked()
  local many=#t.items>(t.pageSize or 10)
  if not many then self.toolPage:SetText('') end
  self.hint:SetText(why or (type(choice.editHint)=='function' and choice.editHint() or choice.editHint))
  if mouseInbox then
   if choice.inboxThread or choice.replyThread then
    self.hint:SetText('Click to reply in WoW chat     •     Enter to send')
    self.hint2:SetText(choice.inboxThread and 'Right-click for conversation history' or '')
   else self.hint2:SetText('') end
   self.keyboardHint:SetText(many and 'Scroll for more' or '')
   return
  end
  self.hint2:SetText('D-pad   move      '..(many and (ps and 'L1/R1 page     ' or 'LB/RB page     ') or '')..controls)
  local talk=(choice.inboxThread or t.items.inboxThread) and self:VoiceShortcutLabel(self:ControllerBindingMode())
  self.keyboardHint:SetText(talk and ('Hold '..talk..' to dictate a reply. Review before sending.')
   or t.title=='Edit draft' and self:GetText()~='' and 'To move the cursor, go up to your text on the keyboard.' or '')
  return
 end
 if t.items[t.index].fixToken then
  self.preview:SetText(self.model:Preview(t.items[t.index]))
  self.toolPage:SetText('Word '..t.index..' / '..#t.items)
  self.hint:SetText('Which word needs changing?')
  local page=#t.items>(t.pageSize or 10) and ((ps and 'L1 / R1' or 'LB / RB')..'   page      ') or ''
  self.hint2:SetText('D-pad   move      '..page..controls)
  self.keyboardHint:SetText('')
  return
 end
 if t.addonWheel then
  local page=t.addonWheel
  local guide=wheelGuide(t)..(page.pages>1 and (ps and '    L1/R1  Page' or '    LB/RB  Page') or '')..'    '..controls
  local label=choice.label..'   /   '..choice.tip
  if self.channelDial and self.channelDial.session==t then
   self.channelDial.help:SetText(label..'\n'..guide)
  end
  self.hint:SetText(label);self.hint2:SetText(guide);self.keyboardHint:SetText('AddOns   '..page.page..' / '..page.pages)
  return
 end
 if t.auctionWheel then
  local choice=t.items[t.index]
  local guide=wheelGuide(t)..'    '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..' Help    '..controls
  if self.channelDial and self.channelDial.session==t then
   self.channelDial.help:SetText(guide..'\n'..choice.hint)
  end
  self.hint:SetText(choice.hint);self.hint2:SetText(guide)
  self.keyboardHint:SetText('Choose a destination. Nothing is bought or posted.')
  return
 end
 if t.auction=='ahClear' then
  local count=t.items[2].plans
  self.channel:SetText('Shopping List')
  self.toolHeading:SetText(t.title);self.toolPage:SetText('')
  local queue=t.items[2].queueCount
  if queue then
   local total=t.items[2].craftTotal
   self.preview:SetText('Queue '..queue..' of '..count..' plans for your next personal bank visit?\nUse full saved amounts for '..total..(total==1 and ' craft.' or ' crafts.')..' Replaces prior quantities.')
  else self.preview:SetText('Remove '..count..(count==1 and ' planned recipe' or ' planned recipes')..' and all missing materials?\nYour learned recipes, pins and orders stay unchanged.') end
  self.hint:SetText('Up / Down  Choose      '..self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  '..choice.label..'      '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
  self.hint2:SetText(queue and (queue<count and 'Plans with unavailable or alternative ingredients are skipped.' or 'One pickup within 24 hours. Bags and known mail count toward your plans.') or '')
  self.keyboardHint:SetText(queue and (self:PadHints() and 'For just a few plans, cancel and use Options / Start on each row in Crafts.' or 'For just a few plans, cancel and right-click each recipe in Crafts.') or 'Only this character’s shopping list and pending pickups will be cleared.')
  return
 end
 if t.auction=='ahOrder' then return self:OrderHints(t,ps) end
 if t.auction=='ahFind' then
  self.channel:SetText('Recipes  /  Search')
  self.preview:SetText((choice.spell and 'Matching recipes' or 'No matching recipes. Try a shorter name.')..'\n'..short(self:GetText(),48))
  self.hint:SetText((#t.items>1 and 'Up / Down   Move      ' or '')..self:PadGlyph('PAD1',ps and 'Cross' or 'A')..(choice.spell and '   View recipe' or '   Edit search')..'      '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'   Back')
  self.hint2:SetText(#t.items>(t.pageSize or 5) and (ps and 'L1 / R1    Page' or 'LB / RB    Page') or '')
  self.keyboardHint:SetText('Searches learned recipes across your loaded professions.')
  return
 end
 if t.auction=='ahMatches' then
  self.channel:SetText('Search  /  Item matches')
  marketSummary(self,choice.result,choice.label,'Your search    '..short(self:GetText(),36),'Found in',choice.price or 'Search')
  self.toolHeading:SetText('Choose an item name')
  self.toolPage:SetText('Found in')
  self.hint:SetText((#t.items>1 and 'Up / Down  Move       ' or '')..self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Use name       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Keep original')
  self.hint2:SetText(t.items[t.index].material and (self:PadGlyph('PAD3',ps and 'Square' or 'X')..'  Show quantity in Shopping List') or 'Edit  /  Undo restores the previous search.')
  self.keyboardHint:SetText(self.searchField.market and 'Review it, then choose Search to see prices.' or 'Review it, then choose Apply to fill the WoW search box.')
  return
 end
 if t.auction=='ahUses' then
  local row=t.items[t.index]
  self.channel:SetText('Shopping List  /  Used by')
  marketSummary(self,row.material.result,row.material.label,row.each..' per craft     /     '..row.crafts..' planned','For this recipe',tostring(row.each*row.crafts))
  self.toolHeading:SetText('Recipes'..pageLabel(t));self.toolPage:SetText('Materials needed')
  self.hint:SetText((#t.items>1 and 'Up / Down  Move     ' or '')..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Shopping List')
  self.hint2:SetText((#t.items>(t.pageSize or 5) and (ps and 'L1 / R1  Page       ' or 'LB / RB  Page       ') or '')..'Total required     '..row.material.qty)
  self.keyboardHint:SetText(row.material.orderRecord and 'Check your mailbox before buying more.' or 'These quantities are before subtracting what is in your bags.')
  return
 end
 if t.auction=='ahGuide' then
  local choice=t.items[t.index]
  self.channel:SetText('Recipes  /  Help')
  self.toolHeading:SetText('Shop by recipe')
  self.preview:SetText('|cffffd46a'..choice.label..'|r\n'..choice.hint)
  self.hint:SetText('Up / Down    Choose a step')
  self.hint2:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Open step       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back to wheel')
  self.keyboardHint:SetText('Opening a step does not buy anything.')
  return
 end
 if t.auction=='ahList' then
  local edit=self.searchField.planRecipes==true
  local row=t.items[t.index]
  local count=t.planCount or 0
  local pickups=t.pickups or row.pickup
  -- Ignore the initial draw before the list builder assigns its final row.
  if t.planCount and not t.review then
   if pickups then self.searchField.lastPickup=row.item
   elseif edit then self.searchField.lastCraft=row.recipeID
   else
    self.searchField.lastMaterial=row.item
    if t.prefs and row.item and not row.orderRecord then t.prefs.resumeItem=row.item end
   end
  end
  self.channel:SetText(t.canQueue and ('Shopping List   /   '..t.queuedCount..' of '..count..' queued') or 'Auction House  /  Shopping List')
  marketColumns(self,'',pickups and 'Bank' or edit and 'Profession' or 'Have / Need',pickups and 'Mail / due' or edit and 'Crafts' or 'Missing')
  shoppingTabs(self,edit)
  local progress=not edit and not pickups and self:ShoppingProgress(t)
  local supply=shoppingMeter(self,t)
  if row.pickup then
   local detail='Bags '..row.bags..'     Need '..row.qty
   if row.checkBank then detail=detail..'     Recheck bank'
   elseif row.missing>0 then detail=detail..'     Short '..row.missing end
   local source=row.fromBank>0 and ('Bank '..row.fromBank..' ('..(row.bankAge or 'saved')..')') or ''
   local delivery,due=self:MailBreakdown(row.mail,row.due,row.fromMail)
   if row.fromMail>0 then source=source..(source~='' and '     ' or '')..delivery end
   local ready=row.fromBank+row.fromMail-due
   marketSummary(self,row.result,row.label,detail,ready==0 and 'In transit' or due>0 and 'Ready now' or 'To collect',
    tostring(ready==0 and due or ready),source)
  elseif pickups then
   self.preview:SetText('|cffffd46aNo more pickups on this plan|r\nCheck Missing for anything still needed.')
  elseif row.item then
   local detail=row.missing and ((row.qty-row.missing)..' in bags     /     '..row.qty..' needed for your crafts') or 'Bag count unavailable'
   local source
   if row.bank and (row.bank>0 or row.mail>0 or row.checkBank) then
    detail='Bags '..row.bags..'     Need '..row.qty
    source=self:SupplyDetail(row,true)
   elseif t.budget and row.missing then detail=t.budget..'     '..(row.qty-row.missing)..' / '..row.qty..' in bags' end
   if row.orderRecord then
    detail=row.orderRecord.confirmed and 'Purchase reported. Check your mailbox.' or 'Status unknown. Check mail and gold first.'
   end
   marketSummary(self,row.result,row.label,detail,row.orderRecord and 'Submitted' or row.checkBank and 'Check bank' or 'Still needed',tostring(row.orderRecord and row.orderRecord.qty or row.checkBank and '?' or row.missing or '?'),source)
  elseif row.recipeID then
   local detail=row.queued and ('Bank pickup for '..row.pickupQty..(row.pickupQty==1 and ' craft' or ' crafts')..' on your next visit.') or row.pickupAction and 'Saved plan. Bank pickup is off.' or 'Check the ingredients before bank pickup.'
   marketSummary(self,row.result,row.label,detail,'Planned crafts',tostring(row.crafts),
    'Plans stay after crafting. Save 0 to remove this one.')
  else
   local title=count==0 and 'No crafts planned yet' or edit and 'Plan another craft' or 'You have all the materials in your bags'
   if not edit and ((t.collect or 0)>0 or (t.mail or 0)>0) then
    title=t.collect>0 and (t.mail>0 and 'Collect from the bank and mailbox' or 'Collect from the bank') or 'Collect your mail'
   elseif not edit and (t.due or 0)>0 then title='Waiting for delivery' end
   if not edit and t.hiddenOrders and t.hiddenOrders>0 then
    title='No other materials to buy'
   end
   if t.notice and (count==0 or not edit) then title='Check your recipe details' end
   local tip='Choose Add a recipe, then press '..(ps and 'Options' or 'Start')..' to set how many to craft.'
   if not self:PadHints() then tip='Click Add a recipe, choose Plan purchase, then Save plan.' end
   if count>0 and not edit then
    tip=t.hasPickups and 'Open Pickups to see what is ready and what is due.'
     or 'Planned Crafts keeps your recipes. Set a quantity to 0 to remove one.'
   end
   self.preview:SetText('|cffffd46a'..title..'|r\n'..tip)
  end
  local back=pickups and '  Materials' or t.returnWheel and '  Wheel' or '  Keyboard'
  local selectAction=pickups and (row.item and 'View recipes' or 'Materials') or row.orderRecord and 'View recipes' or row.item and (self.searchField.market and 'Search prices' or 'Fill Search') or row.recipeID and 'Edit quantity' or 'Add a recipe'
  self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  '..selectAction..'       '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..(edit and '  Missing Materials' or '  Planned Crafts')..'       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..back)
  self.hint2:SetText((#t.items>1 and 'Up / Down  Move       ' or '')..(#t.items>(t.pageSize or 5) and ((ps and 'L1 / R1  Page' or 'LB / RB  Page')..pageLabel(t)..'       ') or '')..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh')
  if row.pickupAction then
   self.hint2:SetText((ps and 'Options' or 'Start')..'  '..row.pickupAction..'      '..self.hint2:GetText())
  end
  if row.item and not row.orderRecord and not pickups then
   self.hint2:SetText((ps and 'Options' or 'Start')..'  Used by      '..self.hint2:GetText())
  end
  if t.submitted and t.submitted>0 and not edit and not t.notice then
   self.hint2:SetText(self.hint2:GetText()..(self.searchField.buyOnly and '     Top tab  Show orders' or '     Top tab  Hide orders'))
  end
  if t.review then
   self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Review selection       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..back)
   self.keyboardHint:SetText('Your selection left the list. Check the highlighted row before continuing.')
   return
  end
  if supply and not self.topKey then
   local extra=''
   if progress then
    local amount=progress:match('([Pp]artial estimate from .+)') or progress:match('(Estimate from .+)')
    if amount then extra='     '..amount
    elseif t.submitted and t.submitted>0 then extra='     '..t.submitted..' submitted' end
   end
   self.keyboardHint:SetText(supply..extra)
   if clipped(self.keyboardHint,732) then self.keyboardHint:SetText(supply) end
   if clipped(self.keyboardHint,732) then self.keyboardHint:SetText((supply:gsub('     ','  '))) end
   return
  end
  self.keyboardHint:SetText(t.notice or pickups and 'Mail is in your inbox. Due is still on the way.'
   or row.pickupAction and 'Queue or unqueue bank pickup without changing this saved plan.'
   or row.recipeID and 'Set the quantity to zero to remove this recipe.' or row.item and progress
   or t.hasPickups and 'Pickups shows only what these crafts need.' or count>0 and not edit and 'Check your plan before crafting.' or 'Plan a recipe to calculate what you need.')
  return
 end
 if t.review and not t.empty then
  self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Review selection       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
  self.hint2:SetText('Up / Down  Choose another row')
  self.preview:SetText('|cffffd46a'..short(t.items[t.index].label,48)..'|r')
  self.keyboardHint:SetText('The previous item is unavailable. Check your selection.')
  return
 end
 if t.auction then
  self.hint:SetText((#t.items>1 and 'Up / Down  Move      ' or '')..'Left / Right  Lists'..
    (#t.items>(t.pageSize or 5) and (ps and '      L1 / R1  Page      L2 / R2  First / last' or '      LB / RB  Page      LT / RT  First / last') or ''))
  local sort=t.auction=='ahResults' and (ps and 'Square sort     ' or 'X sort     ') or ''
  if t.auction=='ahMaterials' and not t.empty then
   sort=ps and 'Square recipes     ' or 'X recipes     '
  end
  local resultHelp
  if t.auction=='ahResults' then
   local choice=t.items[t.index]
   -- Keep the jump controls visible even when the results summary
   -- replaces the standard list footer. Only show useful actions.
   local move=#t.items>1 and 'Up / Down  Move     ' or ''
   local jump=#t.items>(t.pageSize or 5) and (ps and 'L1/R1  Page     L2/R2  First/last     ' or 'LB/RB  Page     LT/RT  First/last     ') or ''
   local sortBy=self.searchField.sortByName and (self.searchField.fromHeading and 'WoW order' or 'price') or 'name'
   resultHelp=move..jump..(#t.items>1 and ((ps and 'Square  Sort by ' or 'X  Sort by ')..sortBy..'     ') or '')..'Right  Bags'
   self.channel:SetText('Auction House  /  Results')
   self.preview:SetTextColor(.83,.89,.94)
   if self.searchField.market then
    local job=self.searchField.job
    local query=job and short(job.text,36) or 'Search'
    self.channel:SetText('Auction House  /  Prices')
    if job and job.comparison and not t.empty and choice.minimum then
     self.channel:SetText('Auction House  /  Compare')
     local rate,assumed=self:RecipeHouse()
     local unit=choice.minimum
     local net=unit-(math.floor(unit/100)*rate+math.floor((unit%100)*rate/100))
     local cost=choice.commodity and job.comparison.unitCost
     local difference=cost and net-cost
     local outlook=difference and ('   /   If sold   '..(difference<0 and '-' or '+')..coins(math.abs(difference),' ')) or '    /    Check variant and post in WoW.'
     local vendor=job.comparison.flip
     local detail=vendor and vendor.shop.name..'   /   Vendor price check' or job.comparison.caption..'   '..job.comparison.price
     marketSummary(self,choice.result,choice.label,detail,'Lowest listed',auctionPrice(choice))
     marketColumns(self,'Compare listings'..pageLabel(t),'Listed','From')
     self.hint:SetText((ps and 'Cross / Circle  Back       Triangle  Refresh' or 'A / B  Back       Y  Refresh'))
     self.hint2:SetText(resultHelp)
     self.keyboardHint:SetText(vendor and self:VendorCompare(job.comparison,unit) or 'After '..(assumed and 'assumed ' or '')..rate..'% fee   '..auctionPrice({minimum=net})..outlook)
     return
    end
    local need,limit
    local direct=not t.empty and job and not job.ingredient and self:LocalListing(t,choice)
    if not t.empty and job and (job.ingredient or direct) then need,limit=self:OrderQuantity(job,choice) end
    t.need=need;t.manualLimit=limit
    local itemID=job and (job.id or choice.historyID)
    local submitted=itemID and self.ordered and self.ordered[itemID]
    local how=submitted and '  Check status' or need and ('  Check total x '..need) or limit and '  Choose quantity'
     or direct and '  Details' or job and job.ingredient and '  Check availability' or t.viewListing and '  View prices' or '  Edit name'
    self.hint:SetText((t.empty and '' or self:PadGlyph('PAD1',ps and 'Cross' or 'A')..how..'       ')..
     (job and not job.waiting and self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh       ' or '')..
     self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
    if t.empty then
     self.toolHeading:SetText(job and job.waiting and 'Checking prices' or 'Search results')
     self.toolPage:SetText('')
     self.preview:SetText('|cffffd46a'..query..'|r')
     self.hint2:SetText('')
     self.keyboardHint:SetText(job and job.waiting and 'Waiting for the Auction House' or 'Go back to choose a different item.')
    else
     local detail=need and job.stock or need and ('Required  '..job.required..'       In bags  '..(job.required-need)) or ((choice.quantity or '?')..' listed')
     local history=choice.commodity and self:PriceContext(choice.historyID,choice.minimum)
     if history and not need then detail=history
     elseif choice.change then detail=detail..'    '..choice.change end
     marketSummary(self,choice.result,choice.label,detail,need and 'Missing' or 'Lowest price',need and tostring(need) or auctionPrice(choice))
     marketColumns(self,(self.searchField.sortByName and 'By name' or 'By price')..pageLabel(t),'Listed',need and 'From each' or 'From')
     local estimate
     if need and choice.minimum and need*choice.minimum<1e15 then
      estimate='From '..auctionPrice({minimum=need*choice.minimum})..' for '..need..'. Check the final total before buying.'
     end
     self.keyboardHint:SetText(t.notice or submitted and 'Already submitted this visit. Check mail and gold first.'
      or direct and (limit and 'Choose a quantity in PadChat. Review the total before buying.'
       or choice.commodity and 'Price check unavailable. Refresh before choosing.'
       or 'Single listings are view only. Close PadChat and select the item in WoW.')
      or limit and (job.checkBank and ('Last bank count '..job.checkBank..' is unverified. Choose how many to buy.') or 'Fewer listed than needed. Choose a smaller quantity.')
      or need and history or estimate or need and 'Check the full price before you buy.'
      or job and job.ingredient and 'No verified quantity. Check availability before buying.'
      or (t.viewListing and 'Open the listing in WoW to buy.' or 'Choose a name to edit your search.'))
    end
    local nextRow=nextMaterial(self,t)
    self.hint2:SetText(nextRow and ((ps and 'R1' or 'RB')..'  Next material    '..short(nextRow.label,30)..'     Right  Bags') or resultHelp)
    return
   end
   if t.empty then
    self.preview:SetText('No results yet.\nFill the item name, then choose Search in WoW.')
    self.hint:SetText(self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Keyboard       '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh')
    self.hint2:SetText('Right  Bags')
    self.keyboardHint:SetText('Come back to Results after WoW loads the listings.')
    return
   end
   marketSummary(self,choice.result,choice.label,(choice.quantity or '?')..' available','Lowest listed price',auctionPrice(choice))
  elseif t.auction=='ahBags' or t.auction=='ahRecent' then
   self.channel:SetText('Auction House  /  '..(t.auction=='ahBags' and 'Bags' or 'Recent'))
   if choice.detail and not t.empty and t.auction=='ahRecent' then
    marketSummary(self,choice.result,choice.label,choice.detail,'Last listing',choice.seen or 'Search to check')
   else self.preview:SetText(t.empty and t.items[t.index].label or '|cffffd46a'..short(t.items[t.index].label,54)..(self.searchField.market and '|r' or '|r\nChoose to edit this name or fill Search directly.')) end
  end
  if t.auction=='ahResults' then
   self.hint2:SetText(resultHelp)
   if t.viewListing and self:KeepAuctionLocal() then
    self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..(choice.commodity and '  Search in PadChat' or '  Details')..'      '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
    self.keyboardHint:SetText(t.notice or (choice.commodity and 'Check current prices in PadChat before choosing a quantity.' or 'Single listings are view only. Close PadChat to choose one in WoW.'))
    return
   end
   self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..(t.viewListing and '  View prices       ' or '  Edit name       ')..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..(self.searchField.fromHeading and '  Back to WoW' or t.returnWheel and '  Wheel' or '  Keyboard'))
   self.keyboardHint:SetText(t.notice or self:MarketAvailable() and 'Left  Open Market to search recipes.' or (ps and 'Options' or 'Start')..(t.viewListing and '  Fill Search      Buying stays in WoW.' or '  Fill Search. Open the listing in WoW.'))
   return
  end
  if t.auction=='ahRecent' and not t.empty then
   local pin=t.items[t.index].pinned and '  Unpin' or '  Pin search'
   self.hint2:SetText(self.hint:GetText())
   self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..(self.searchField.market and '  Search prices' or '  Edit name')..'       '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..pin..'       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
   self.keyboardHint:SetText(t.notice or 'Pinned searches stay at the top for this character.')
   return
  end
  self.hint2:SetText(sort..(ps and 'Triangle refresh     ' or 'Y refresh     ')..controls)
  if self.searchField.market and not t.empty and (t.auction~='ahMaterials' or t.recipe) then
   self.hint2:SetText(self.hint:GetText())
   self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  Search prices       '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
   self.keyboardHint:SetText(t.notice or '')
   return
  end
  if t.auction=='ahMaterials' then
   if t.recipe then
    self.preview:SetText('|cffffd146'..short(t.recipe,50)..'|r\nFor one craft    /    In bags vs. required')
   elseif t.empty then
    self.preview:SetText('Open a recipe in Professions, then come back to Recipes.')
   else
    self.preview:SetText('Choose a recent or tracked recipe.')
   end
   self.keyboardHint:SetText(t.empty and 'WoW shows the ingredients when you select a recipe.' or
    t.recipe and ((ps and 'Options' or 'Start')..' fills the search box directly. Choose Search in WoW.') or
    'Choose a recipe to see its ingredients.')
   return
  end
  self.keyboardHint:SetText(t.notice or (t.empty and 'Try another list or refresh.' or
   (ps and 'Options' or 'Start')..' fills the search box directly. Choose Search in WoW.'))
  return
 end
 local pages=#t.items>(t.pageSize or 10) and (ps and 'L1 / R1 page     ' or 'LB / RB page     ') or ''
 if t.wheel then
  local guide=wheelGuide(t)..'     '
  if choice.reply then guide=choice.sender and ('Reply to '..choice.sender..(t.releaseWheel and '     Release stick     ' or '     ')) or 'No whispers yet.     ' end
  if self.channelDial and self.channelDial.session==t then self.channelDial.help:SetText(guide..controls) end
  self.hint2:SetText(guide..'D-pad to rotate     '..controls)
 else self.hint2:SetText('D-pad to move     '..pages..controls) end
 local help
 if t.title=='Punctuation' then
  help='Choose a mark to insert at the cursor.'
 elseif t.title=='Recent' then
  self.channel:SetText('Chat  /  Recent')
  self.channel:SetTextColor(1,.88,.55)
  self.toolHeading:SetText('Recent conversations')
  local name=choice.recipient or choice.label
  self.preview:SetText((choice.resume and 'Resume draft' or 'New message')..'\n'..short(name,70))
  self.hint:SetText(choice.resume and 'Review your message before sending.' or 'Choose a conversation to start typing.')
  help=t.items[1].resume and 'Only the active draft survives a reload.' or 'Use the channel wheel to start another conversation.'
  if choice.firstChat then
   self.preview:SetText('No recent conversations yet.')
   self.hint:SetText('Choose a channel to start writing.')
   help='Change channels while typing to keep a draft here.'
  end
 elseif t.title=='Whisper' then
  self.channel:SetText('Chat  /  Whisper')
  self.preview:SetText(choice.whisperName and ('Whisper '..choice.whisperName) or choice.label)
  self.hint:SetText(choice.label=='Find player' and 'Type part of a character name or enter a full name.' or 'Choose a player to start a private message.')
  help='Recent speakers appear for five minutes. Select Send when your message is ready.'
 elseif t.title=='Check player' then
  self.channel:SetText('Whisper  /  Check player')
  self.preview:SetText(t.items[1].label)
  self.hint:SetText('Check the full name before writing your message.')
  help='Back returns to the name search. Nothing has been sent.'
 elseif t.title=='Confirm whisper' then
  self.channel:SetText('Chat  /  Whisper')
  self.preview:SetText('Continue the whisper you opened in WoW?')
  local talk=t.index==1 and self:VoiceShortcutLabel(self:ControllerBindingMode())
  help=talk and ('Hold '..talk..' to dictate a reply, or choose the name to type.') or 'Choose the name to start typing. Back closes PadChat.'
 elseif t.title=='Whisper group leader' then
  self.channel:SetText('Group Finder  /  Whisper')
  if self:GetText()=='' and not self.bagLinks then
   self.preview:SetText(t.items[t.index].hint or 'Whisper '..t.items[t.index].label..'?')
  end
  help=t.items[t.index].hint or 'Choose a name, then type or hold PTT. Use Send when ready.'
 elseif t.title=='Recent friends' or t.title=='Whisper a friend' or t.title=='Battle.net whispers' then
  if choice.friendKey then
   if choice.friendInfo and self:GetText()=='' and not self.bagLinks then self.preview:SetText(short(choice.friendInfo,62)) end
   self.lastFriend=self.lastFriend or {};self.lastFriend[t.title]=choice.friendKey
   self.hint2:SetText(self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..(choice.pinned and '  Unpin' or '  Favourite')..'     '..pages..controls)
  end
  help=self:GetText():match('^%s*/') and 'Clear the slash command before typing a private message.' or 'Choose a recipient, then type or hold PTT. Only Send posts the whisper.'
 elseif t.title=='Equipped gear' or t.title=='Link a bag item' then
  local prefix=self:VoiceDestination()
  if choice.unlink then help=choice.unlink.changed and 'This item changed. Choose to remove its old link.'
   or 'Removes only this link. Your message and inventory stay unchanged.'
  elseif not item then help=choice.label=='Equipped gear' and 'Browse your equipped items without moving them.' or 'No items to link. Go back to your draft.'
  elseif self.bagChanged then help='Item moved. Reopen Items to refresh the list.'
  elseif not prefix or self:BagRouteBlocked() then help='Choose a WoW channel or character whisper to link items.'
  elseif self:GetText():match('^%s*/') then help='Clear the slash command before linking items.'
  elseif self.bagLinks and #self.bagLinks>=3 then help='Three links attached. Remove one in Items to add another.'
  else
   local used=self:LinkedBytes(prefix,self:GetText(),item)
   help=used>255 and ('Too long by '..(used-255)..(used==256 and ' byte.' or ' bytes.')..' Shorten the draft or remove a link.')
    or ('With this item    '..used..' / 255 bytes     '..(item.equipped and 'It stays equipped.' or 'It stays in your bag.'))
  end
 elseif t.title=='Mail to a friend' then
  local row=t.items[t.index]
  help=row.unavailable and 'Select to refresh. Mail needs a WoW character on this version and region.'
   or row.review and 'Choose to review this character. Check the realm before setting To.'
   or 'Choose a character to fill To. Only WoW sends the mail.'
 elseif t.title=='Group chat' then
  self.preview:SetText(choice.label..(choice.detail and choice.detail~='' and '\n'..choice.detail or ''))
  self.hint:SetText(choice.person and 'Whisper this player privately.' or 'Message this group.')
  help=choice.person and 'Only this player will receive your whisper.' or
   (choice.label=='Raid' and 'Everyone in the raid will see this message.'
    or choice.label=='Instance group' and 'Everyone in the instance group will see this message.'
    or choice.label=='Party' and 'Everyone in your party will see this message.'
    or 'Only your raid subgroup will see this message.')
 elseif t.title=='Mail to a character' then help='Choose the name, then confirm with Set To.'
 elseif choice.reply then help=choice.sender and 'Reply to '..choice.sender or 'No whispers received this session.'
 elseif t.wheel then help='Selecting a destination does not send your message.'
 elseif t.title=='Quick messages' then
  help=t.index==11 and 'Choose phrases for this conversation.' or t.index==12 and 'Read and reply to whispers.' or t.index==9 and 'Reuse a message sent here this session.' or t.index==10 and 'Choose a recent friend to whisper.' or t.index<=6 and 'Insert into your draft, then review before sending.' or t.index==7 and 'Choose a slot to replace with your draft.' or 'Review before restoring all six phrases.'
 elseif t.title=='Sent here this session' then help='Choose a message to add to this draft.'
 elseif t.back then help='Go back to the previous menu.'
 else help='Go back to your draft.' end
 self.keyboardHint:SetText(help)
 if self.WarcraftTheme and self:WarcraftTheme() then self.keyboardHint:SetTextColor(1,.82,.43) else self.keyboardHint:SetTextColor(.47,.94,.86) end
end
function P:BackToAuctionWheel(landing,discardEdit)
 local f,t=self.searchField,self.tool
 if not self.open or not self.browseKeys or not f or not f.auction or self.order or self.voiceCapture
  or self.tvActionFailed or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady()
  or t and (t.wheel or t.order or t.book and t.book.edit and not discardEdit) then return end
 self:CloseTools()
 if self.searchField==f then
  local section=t and t.auction
  local parent=({ahSales='report',ahBought='report',ahSummary='report',ahActive='report',ahSell='report',ahFlips='report',ahList='ahMaterials',ahUses='ahMaterials'})[section]
  self:AuctionWheel(landing,parent or section or f.market and 'market')
 end
end
function P:ToolAction(action)
 local t=self.tool
 if not t then return end
 if t.wheel then
  t.mouseWheelPress=nil
  if movingWheel() and action~='close' then return end
 end
 if t.items.chatWheel and (action=='delete' or action=='space'
  or t.items.planShortcut and (action=='channel' or action=='suggest')) then
  t.aimed=nil;t.waitForCenter=true
  if self.voiceCapture or self.tvActionFailed or self.searchField or self.controllerHandoff or GetCurrentKeyBoardFocus() then return end
  if action=='suggest' then self:WorldShoppingList(function() self:Wheel(t.back) end)
  elseif action=='channel' then self:CloseTools()
  elseif action=='delete' then self:InboxMenu(function() self:Wheel(t.back) end)
  else self:Recipients('Recent',t.back) end
  return
 end
 if action=='select' and t.items[t.index].friendKey and self.lastFriend then self.lastFriend[t.title]=nil end
 if action=='space' and t.items[t.index].pinFriend then return t.items[t.index].pinFriend() end
 if t.addonWheel and (action=='channel' or action=='suggest') then
  local w=t.addonWheel
  t.aimed=nil
  if w.pages>1 then self:AddonWheel(w.list,(w.page-1+(action=='channel' and -1 or 1))%w.pages+1,t.back) end
  return
 end
 if t.auctionWheel and action=='space' then
  local landing=t.back~=nil
  self:CloseTools()
  if self.open and self.searchField and self:SearchFieldReady() and not self.tool then
   if self:MarketAvailable() and not self.searchField.market then self:ToggleMarket() end
   if self.open and self.searchField and self:SearchFieldReady() then self:ShoppingGuide(landing) end
  end
  return
 end
 if t.auctionWheel and (action=='channel' or action=='suggest') then
  -- Keep the same shoulder shortcuts on the wheel and the keyboard.
  if action=='channel' then return t.items[#t.items].run() end
  local f=self.searchField
  if not f or not self:SearchFieldReady() or self:StudioModal() or self.order or self.voiceCapture then return end
  if self:HasAuctionResults() or f.market and f.job and f.job.received and f.job.hasListings then
   local landing=t.back~=nil
   self:CloseTools()
   if self.searchField==f and self.open then
    self:AuctionList('ahResults')
    if landing and self.tool then self.tool.returnWheel=true;self:DrawTools() end
   end
  else self:VoiceChannelNotice('Search in Market first. Results open automatically.') end
  return
 end
 if t.book then return self:BookAction(t,action) end
 if t.auction and action~='close' and action~='select' then return self:AuctionMove(t,action) end
 if action=='close' then
  if t.auction then self.model.stickBlocked=true end
  if t.back then t.back()
  elseif t.returnWheel then self:BackToAuctionWheel(true)
  elseif t.items.planTitle then self:ExitPanel()
  else self:CloseTools() end
 elseif action=='select' then
  if t.empty and t.auction=='ahResults' and self.searchField.market then return end
  if t.order then return end
  if t.review then
   t.review=nil;self:DrawTools();return
  end
  if t.auction=='ahResults' and t.job and t.job.comparison then return self:MarketBack(self.searchField,t.job) end
  if t.job and (t.job.ingredient or self:LocalListing(t,t.items[t.index])) then return self:CheckPlanPrice(t) end
  if t.viewListing then return self:ViewAuctionListing(t) end
  -- A button or click can confirm while the stick is still out. Consume
  -- the gesture even if the chosen channel is currently unavailable.
  if t.releaseWheel and t.aimed then t.aimed=nil;t.waitForCenter=true end
  local choice=t.items[t.index]
  if choice then choice.run() end
 else
  local step=({up=-2,down=2,left=-1,right=1,channel=-10,suggest=10})[action]
  if not step then return end
  if t.wheel then
   if t.aimed then t.aimed=nil;t.waitForCenter=true end
   t.index=(t.index-1+(step<0 and -1 or 1))%#t.items+1
  elseif math.abs(step)==10 then
   t.index=self:PageIndex(t,t.index,#t.items,t.pageSize or 10,step/10)
  else
   -- Two columns. Never turn Right into Down or jump diagonally at a hole.
   if action=='right' and t.index%2==0 or action=='left' and t.index%2==1 then return end
   local nextIndex=t.index+step
   if not t.items[nextIndex] then return end
   t.pageSlot=nil;t.index=nextIndex
  end
  self:DrawTools()
 end
end
function P:ToolStick(x,y)
 local t=self.tool
 if not t then return false end
 if t.wheel and movingWheel() then return true end
 if t.auction then
  if math.abs(y)<.32 then t.armed=true;t.dir=nil
  elseif t.armed and math.abs(y)>.6 and math.abs(y)>math.abs(x) then
   local dir=y>0 and 'up' or 'down'
   local now=GetTime()
   if t.dir~=dir or now>=t.again then
    self:NoteInput(true)
    t.again=now+(t.dir==dir and .15 or .4);t.dir=dir;self:Act(dir)
   end
  end
  return true
 end
 if not t.wheel then return true end
 local distance=x*x+y*y
 local release=t.releaseWheel
 if distance<(release and .0625 or .12) then
  -- Retire the gesture before dispatch. A callback can replace the menu
  -- synchronously or leave an unavailable choice highlighted.
  local chosen,item=t.aimed,t.aimedItem
  t.waitForCenter=nil;t.aimed=nil;t.aimedItem=nil
  if release and chosen and chosen==t.index and item and item==t.items[chosen] and canAimWheel(t) and not auctionButtonHeld(t) then
   self:Act('select')
  end
  return true
 end
 if t.waitForCenter or distance<.36 then return true end
 if release and not t.aimed and not canAimWheel(t) then t.waitForCenter=true;return true end
 self:NoteInput(true)
 local index,best=1,-2
 for i=1,#t.items do
  local angle=(i-1)*2*math.pi/#t.items
  local score=x*math.sin(angle)+y*math.cos(angle)
  if score>best+(release and .00001 or 0) then index=i;best=score end
 end
 -- A held Cross must see the changed highlight and cancel its earlier selection.
 if release and not auctionButtonHeld(t) and t.aimed~=index then t.aimed=index;t.aimedItem=t.items[index] end
 if t.index~=index then t.index=index;self:DrawTools() end
 return true
end
function P:ChooseRoute(kind,target,reply,consume,generation)
 if not self.open or self.searchField or self.tvActionFailed or InCombatLockdown() then return end
 local previous,old=self.voiceLastChannel,self.displayRoute
 local pending=self.pendingNativeWhisper
 if self:RememberVoiceChannel(kind,target,reply,generation)==false then
  self:VoiceChannelNotice('Battle.net contact changed. Choose again.','whisper');return
 end
 local command,label=self:VoiceDestination()
 local chosen=self.voiceLastChannel
 if not command or not chosen or chosen.target~=target or chosen.chatType~=kind and not (chosen.chatType=='REPLY' and chosen.replyType==kind) then
  self.pendingNativeWhisper=pending
  self.voiceLastChannel=previous;self:RefreshDestination();self:VoiceChannelNotice(label or 'Destination unavailable.');return
 end
 local mode=chosen.chatType=='REPLY' and chosen.replyType or chosen.chatType
 if mode=='WHISPER' or mode=='BN_WHISPER' then
  local key=mode=='WHISPER' and 'w'..P.Normalize(target) or 'b'..target
  local recent=self.friendHistory or {}
  for i=#recent,1,-1 do if recent[i].key==key then table.remove(recent,i) end end
  table.insert(recent,1,{key=key,generation=chosen.bnGeneration});recent[11]=nil
  self.friendHistory=recent
 end
 if self:SwitchDraft(old,previous,consume)==false then self.pendingNativeWhisper=pending;return end
 self.routeConfirm=nil;self:CloseTools()
 self:VoiceChannelNotice(label,(mode=='WHISPER' or mode=='BN_WHISPER') and 'whisper' or 'chat')
 return true
end

-- A single, stable grid for chat. Field editors keep their own command order.
function P:ChatEditMenu(page,index)
 if not self.open or self.searchField or self.invitePicking or self.model.fix or self.model.numeric then return end
 local m=self.model
 self:EditorInit(m)
 local rows={}
 local function open(name,slot)
  return function() self:ChatEditMenu(name,slot) end
 end
 local function add(label,hint,fn,blocked)
  local item=entry(label,function()
   if not self.tool or self.tool.items~=rows or self.model~=m or self.searchField or InCombatLockdown() then return end
   if blocked and blocked() then return end
   fn()
  end)
  item.editHint=hint;item.blocked=blocked
  rows[#rows+1]=item
 end
 local function empty()
  if m.text=='' then return 'Your draft is empty.' end
 end
 local function selected()
  return m.anchor and m.anchor~=(m.pos or #m.text)
 end
 local function atStart()
  if empty() then return empty() end
  if not selected() and m.pos==0 then return 'Already at the start of the draft.' end
 end
 local function atEnd()
  if empty() then return empty() end
  if not selected() and (m.pos or #m.text)==#m.text then return 'Already at the end of the draft.' end
 end
 local function command(label,op,hint,blocked)
  add(label,hint,function()
   self:Edit(op)
   if op=='copy' and self.tool and self.tool.items==rows then
    self.hint:SetText('Copied. Choose Paste to use it in PadChat.')
   end
  end,blocked)
 end
 local title,back='Edit draft'
 if page=='select' then
  title='Select & copy';back=open(nil,5)
  command('Previous word','backWord','Highlight the previous word.',atStart)
  command('Next word','nextWord','Highlight the next word.',atEnd)
  command('Start of draft','start','Move before the first letter.',atStart)
  command('End of draft','end','Move after the last letter.',atEnd)
  command('Select word','word','Highlight the word near the cursor.',empty)
  command('Select all','all','Highlight the entire draft.',empty)
  command('Copy','copy',function() return selected() and 'Copy the highlighted text.' or 'Copy the entire draft.' end,empty)
  command('Paste','paste',function() return selected() and 'Replace the highlighted text with your copy.' or 'Insert the text you copied in PadChat.' end,
   function() if not self.localClip or self.localClip=='' then return 'Copy some text in PadChat first.' end end)
  command('Cut','cut',function() return selected() and 'Copy and remove the highlighted text.' or 'Copy and remove the entire draft.' end,empty)
  command('Delete word','delWord',function() return selected() and 'Delete the highlighted text.' or 'Delete the word before the cursor.' end,empty)
 elseif page=='more' then
  title='More tools';back=open(nil,6)
  add('Recent messages','Reuse a message you sent here this session.',function() self:HistoryMenu(open('more',1)) end)
  add('Quick messages','Add a saved phrase to your draft.',function() self:QuickMenu(false,open('more',2)) end)
  add('Channels','Open the channel wheel.',function() self:Wheel(open('more',3)) end)
  add('Invite','Choose someone to invite to your group.',function()
   self:CloseTools();self:ChooseInvite()
  end,function() if self.bagLinks then return 'Remove linked items before inviting.' end end)
  add('Voice & dictionary','Change punctuation, spoken commands and saved corrections.',function() self:CorrectionOptions(open('more',5)) end)
  add('Shortcuts & layout','Customise keyboard shortcuts and appearance.',function() self:ShortcutMenu(open('more',6)) end)
  add('Spelling suggestions','See other spellings for the highlighted word.',function() self:Corrections(open('more',7)) end,
   function() if not self:SelectedWord() then return 'Highlight a word in Select & copy first.' end end)
  add('Clear draft...','Review before removing all the text.',open('clear'),empty)
  add('Recover voice','Open recovery and hold PTT to fetch the last failed message.',function()
   self:ShowSettingsUX('Help')
   if self.optionsFrame and self.optionsFrame:IsShown() and self.uxPage=='Help' then
    self:UXFocus(self.voiceRecover)
    self.voiceRecoveryRequested=true
    self.voiceInfo:SetText('Hold PTT to retrieve the last missed message. Check chat before sending again.')
   end
  end)
 elseif page=='clear' or page=='clearCommand' or page=='fresh' then
  local slash,fresh=page=='clearCommand',page=='fresh'
  title=fresh and 'Start a new draft here?' or slash and 'Clear this command?' or 'Clear this draft?'
  back=(slash or fresh) and open(nil,1) or open('more',8)
  local original,route,source=m.text,self.displayRoute,self.draftRoute
  add(slash and 'Keep command' or 'Keep draft','Return without making changes.',back)
  add(fresh and 'Start fresh' or slash and 'Clear command' or 'Clear draft','Remove the text. You can still use Undo.',function()
   if m.text~=original or slash and not original:match('^%s*/') then back();return end
   if fresh then
    local cmd=self:VoiceDestination()
    if not cmd or self.voiceDraft or self.draftRoute~=source or self.displayRoute~=route
     or route~=cmd..'|'..(self:ChannelIdentity(cmd) or '') or not self:PrivateDraftConflict() then back();return end
   end
   self:Edit('clear')
   if (slash or fresh) and m.text=='' then self:CloseTools();return end
   if self.tool and self.tool.items==rows then self:ChatEditMenu(nil,3) end
  end,empty)
 else
  local slash=m.text:match('^%s*/')
  local fresh=not slash and m.text~='' and self:PrivateDraftConflict()
  if slash then
   add('Clear command...','Start a blank draft for dictation. Keep the same channel.',open('clearCommand'))
  elseif fresh then
   add('Start fresh...','Review before clearing the old text. Nothing is sent.',open('fresh'))
  else
   add('Fix word','Choose one word to replace.',function() self:FixWords(open(nil,1)) end,
    function() if not self:CanFixWords() then return empty() or 'Choose an ordinary chat message with words to correct.' end end)
  end
  add('Done','Return to typing without sending.',function() self:CloseTools() end)
  command('Undo','undo','Take back your last edit.',function() if #m.back==0 then return 'No edits to undo.' end end)
  command('Redo','redo','Restore the edit you just undid.',function() if #m.forward==0 then return 'No edits to redo.' end end)
  add('Select & copy','Select text, copy, paste or jump to either end.',open('select'))
  add('More tools','Messages, channels, invites and settings.',open('more'))
  if self.WorldShoppingList and not self.auctionOpen and not self.bankOpen then
   add('Shopping List','Plan crafts and review ingredients away from the Auction House.',function() self:WorldShoppingList(open(nil,7)) end)
  end
  if self.IncomingLines and self:IncomingLines(self.displayRoute) then
   local at=#rows+1
   add('Messages','Review the last three incoming whispers here.',function() self:ReadWhispers(open(nil,at)) end)
  end
  if self:AddonShortcut() then
   add('Navigate','Use the D-pad to move. Circle / B goes back or closes supported windows.',function() self:StartAddonNavigation('Navigate') end)
  end
  if self:CanLaunchAddons() then
   local slot=#rows+1
   add('AddOns','Open an addon with the right stick.',function() self:AddonWheel(nil,1,open(nil,slot)) end)
  end
  if self.InboxMenu then
   local at=#rows+1
   add('Inbox  ('..self:UnreadCount()..')','Read whispers, reply or favourite a contact.',function() self:InboxMenu(open(nil,at)) end)
   add('Quick replies','Choose a phrase for your group, guild or another conversation.',function() self:PhraseGroups(open(nil,at+1)) end)
   add('Bank items','Find a stack or filter your last bank visit using an unsent draft.',function() self:StockMenu(open(nil,at+2)) end)
  end
  if not index and not slash and not fresh and not self:CanFixWords() then index=2 end
 end
 self:Tools(title,rows,false,back,nil,nil,nil,index)
end
function P:EditMenu()
 if not self.searchField then self:ChatEditMenu();return end
 local list={}
 local function add(label,fn) list[#list+1]=entry(label,fn) end
 local field=self.searchField
 local function back() self:EditMenu() end
 if field.kind=='recipient' and self.AddressBook then
  add('Recent & favourites',function() self:AddressBook(back) end)
 elseif field.mailVisit and self.PhraseList and (field.box==SendMailBodyEditBox or field.box==SendMailSubjectEditBox) then
  add('Mail templates',function() self:PhraseList('Mail',back) end)
 elseif field.label=='Bank search' and self.StockMenu then
  add('Bank items',function() self:StockMenu(back,self:GetText()) end)
 end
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
 self:Tools('Edit draft',list)
end
function P:Corrections(back)
 local list={}
 for i,r in ipairs(self:WordAlternatives()) do
  if i>8 then break end
  local word=r.name
  list[#list+1]=entry(word,function() self:CloseTools();self:Edit('insert',word) end)
 end
 if back and #list==0 then list[1]=entry('No other spellings found',back) end
 self:Tools(back and 'Spelling suggestions' or 'Select a word first, or speak to replace it',list,false,back or function() self:EditMenu() end)
end
function P:CorrectionOptions(back,index)
 local opt=self:Studio();local list={}
 local function option(name,fn)
  local i=#list+1
  list[i]=entry(name,function()
   fn()
   if self.WriteChatWords then self:WriteChatWords() end
   self:CorrectionOptions(back,i<=2 and i or 1)
  end)
 end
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
 self:Tools('Draft speech only - changes save immediately',list,false,back or function() self:EditMenu() end,nil,nil,nil,index)
end

function P:HistoryMenu(back)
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
   if #history==0 and back then history[1]=entry('No messages here this session',back) end
   self:Tools('Sent here this session',history,false,back or function() self:EditMenu() end)
end

-- Bag links are temporary attachments. Keep Blizzard markup out of editable text,
-- saved drafts, the speech transport, history and user-defined phrases.
local function secretItem(v) return issecretvalue and issecretvalue(v) end
local function itemLabel(link)
 if secretItem(link) or type(link)~='string' or #link>255 then return end
 local body=link:match('^|c%x%x%x%x%x%x%x%x(.-)|r$') or link:match('^|cn[%w_]+:(.-)|r$') or link
 local key,label=body:match('^|H(item:%d+[^|]*)|h(%[[^|]+%])|h$')
 if key and not P.InvalidDraft(key) and not P.InvalidDraft(label) then return label end
end
local function worn(slot)
 if not GetInventoryItemLink or secretItem(slot) or type(slot)~='number' or slot<1 or slot>19 or slot%1~=0 then return end
 local ok,link=pcall(GetInventoryItemLink,'player',slot)
 local label=ok and itemLabel(link)
 if label then return {label=label,link=link,equipped=slot} end
end
local function bagSize(bag)
 if C_Container and C_Container.GetContainerNumSlots then
  local ok,n=pcall(C_Container.GetContainerNumSlots,bag)
  if ok and not secretItem(n) and type(n)=='number' and n>0 and n<=255 and n%1==0 then return n end
 end
 return 0
end
local function bagSlot(bag,slot,slots)
 if not C_Container or not C_Container.GetContainerItemLink
  or secretItem(bag) or secretItem(slot) or type(bag)~='number' or type(slot)~='number'
  or bag<0 or bag>(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) or bag%1~=0
  or slot<1 or slot%1~=0 or slot>(slots or bagSize(bag)) then return end
 local ok,link=pcall(C_Container.GetContainerItemLink,bag,slot)
 local label=ok and itemLabel(link)
 if label then return {label=label,link=link,bag=bag,slot=slot} end
end
local function sameSlot(v)
 local now=v.equipped and worn(v.equipped) or not v.equipped and bagSlot(v.bag,v.slot)
 return now and now.link==v.link and now.label==v.label
end
function P:BagRouteBlocked()
 local v=self.voiceLastChannel
 return v and (v.chatType=='BN_WHISPER' or v.chatType=='REPLY' and v.replyType=='BN_WHISPER')
end
-- Rows are shared with Friends, Edit, and other menus. Reuse one small
-- icon frame per visible row, with its own count and quality border.
local function bagArtwork(v)
 if v.browse then return v.icon or 134939,nil,ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[v.quality] end
 if not sameSlot(v) then return end
 if v.equipped then
  local icon=GetInventoryItemTexture and GetInventoryItemTexture('player',v.equipped)
  return not secretItem(icon) and icon
 end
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
 if v.equipped then tip:SetHyperlink(v.link)
 elseif tip.SetBagItem then tip:SetBagItem(v.bag,v.slot)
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
function P:CheckLinkedItems()
 -- Only the attached slots are read. Never substitute an item after a move.
 for _,v in ipairs(self.bagLinks or {}) do
  local changed=not sameSlot(v)
  if changed~=(v.changed==true) then
   v.changed=changed;self.hintsDirty=true;self.routeConfirm=nil
  end
 end
end
function P:RefreshBagDetails()
 local t=self.tool
 if not t or not self.open or t.title~='Link a bag item' and t.title~='Equipped gear' or InCombatLockdown() then return end
 self:HideBagDetail()
 -- Do not reorder a live selection as inventory changes.
 self:DrawTools()
end
function P:CanAddItem()
 return self.open and not (CursorHasItem and CursorHasItem()) and not self.invitePicking and not self.searchField and not self.inviteReady and not self.tool
  and not self.tvActionFailed and not self.physicalTyping and not self.voiceCapture and not self.voiceField
  and not (self.voiceDraft and not self.voiceDraft.cancelled and (not self.voiceDraft.expires or GetTime()<=self.voiceDraft.expires))
  and not InCombatLockdown() and not self:StudioModal() and not GetCurrentKeyBoardFocus()
end
-- Count the final chat line, including the route, separators and hidden
-- item data. No part of the draft is trimmed to make a link fit.
function P:LinkedBytes(prefix,text,extra)
 local size=#(prefix or '')+(text:match('%S') and #text+1 or 0)
 for _,v in ipairs(self.bagLinks or {}) do size=size+1+#(v.link or '') end
 if extra then size=size+1+#extra.link end
 return size
end
function P:LinkedLabels(compact)
 local names={}
 local limit=compact and math.min(32,math.floor(62/#self.bagLinks)) or 32
 for i,v in ipairs(self.bagLinks) do
  local label=v.label
  if #label>limit then label='['..short(label:sub(2,-2),limit-5)..']' end
  names[i]=v.changed and '|cffff947f'..label..'|r' or label
 end
 return table.concat(names,' ')
end
function P:LinkedHint(text)
 local prefix=self:VoiceDestination()
 if not prefix or self:BagRouteBlocked() then return 'Choose a WoW channel or character whisper to send links.' end
 if text:match('^%s*/') then return 'Clear the slash command before sending links.' end
 for i,v in ipairs(self.bagLinks) do
  if v.changed then return 'Item '..i..' changed. Open Items to unlink it.' end
 end
 local used=self:LinkedBytes(prefix,text)
 if used>255 then return 'Shorten by '..(used-255)..(used==256 and ' byte' or ' bytes')..' or remove a link in Items.' end
 local status=self.draftMeter and self.draftMeter:IsShown() and '' or (used..' / 255 bytes     ')
 if #text>=(self.model.maxBytes or 220) then status='Text limit reached     ' end
 return status..#self.bagLinks..' / 3 linked     Items to unlink     Close keeps text only'
end
function P:AttachItem(v)
 if not self:CanAddItem() then return end
 if not sameSlot(v) then self:VoiceChannelNotice('Item changed. Choose it again.');return end
 if self:BagRouteBlocked() then self:VoiceChannelNotice('Choose a WoW channel or character before linking items.');return end
 if self:GetText():match('^%s*/') then self:VoiceChannelNotice('Clear the slash command before linking items.');return end
 if self.bagLinks and #self.bagLinks>=3 then self:VoiceChannelNotice('Three items linked. Remove one in Items to add another.');return end
 local prefix=self:VoiceDestination()
 if not prefix then self:VoiceChannelNotice('Choose an available channel first.');return end
 local over=self:LinkedBytes(prefix,self:GetText(),v)-255
 if over>0 then
  local action=self.bagLinks and ' or remove a link.' or '.'
  self:VoiceChannelNotice('Item did not fit. Shorten by '..over..(over==1 and ' byte' or ' bytes')..action);return
 end
 self:StopRepeat()
 self.bagLinks=self.bagLinks or {}
 self.bagLinks[#self.bagLinks+1]=v
 self.routeConfirm=nil
 self:Refresh()
end
function P:BagItemMenu()
 if not self:CanAddItem() then return end
 local list,seen={},{}
 local links=self.bagLinks or {}
 for i=#links,1,-1 do
  local v=links[i]
  local row=entry('Unlink '..i..'   '..v.label,function()
   if self.bagLinks==links and links[i]==v then
    table.remove(links,i)
    if #links==0 then self.bagLinks=nil end
    self:StopRepeat();self.routeConfirm=nil
   end
   self:CloseTools()
  end)
  row.unlink=v;list[#list+1]=row
 end
 for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
  local slots=bagSize(bag)
  if slots>0 then
   for slot=1,slots do
    local v=bagSlot(bag,slot,slots)
    if v and not seen[v.link] then
     seen[v.link]=true
     local row=entry(v.label:sub(2,-2),function() self:CloseTools();self:AttachItem(v) end)
     row.bagItem=v;list[#list+1]=row
    end
   end
  end
 end
 local gear={}
 for _,slot in ipairs({16,17,18,1,2,3,5,6,7,8,9,10,11,12,13,14,15,4,19}) do
  local v=worn(slot)
  if v then
   local row=entry(v.label:sub(2,-2),function() self:CloseTools();self:AttachItem(v) end)
   row.bagItem=v;gear[#gear+1]=row
  end
 end
 if #gear>0 then
  table.insert(list,#links+1,entry('Equipped gear',function()
   self:Tools('Equipped gear',gear,false,function() self:CloseTools();self:BagItemMenu() end)
  end))
 end
 self:Tools('Link a bag item',list)
end
-- Keep item linking entirely within PadChat. The native More Actions
-- menu also owns destructive bag actions and controller focus.
function P:ItemMacro(prefix,text)
 if not self.bagLinks or #self.bagLinks==0 or not prefix or self:BagRouteBlocked() or prefix:match('^/bnw ') or text:match('^%s*/') then
  self:VoiceChannelNotice('Choose a WoW chat channel and clear any slash command first.');return
 end
 local msg=prefix..(text:match('%S') and ' '..text or '')
 for _,v in ipairs(self.bagLinks) do
  if not sameSlot(v) then
   self:CheckLinkedItems();self:VoiceChannelNotice('Item changed. Remove the link in Items and select it again.');return
  end
  msg=msg..' '..v.link
 end
 if #msg>255 then self:VoiceChannelNotice(self:LinkedHint(text));return end
 return msg
end

-- A post-hook on HandleModifiedItemClick cannot prevent a stack split. Offer a
-- dedicated click target over the hovered native slot only during Shift.
local function linkMode(p)
 return IsShiftKeyDown and IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown()
  and not (IsKeyDown and (IsKeyDown('PADLTRIGGER') or IsKeyDown('PADRTRIGGER')))
  and p:CanAddItem()
end
-- The topmost object can be a third-party bag frame or a recycled button.
-- A disappearing owner must never stop the keyboard update loop.
local function visibleSlot(b)
 return not secretItem(b) and b and not (b.IsForbidden and b:IsForbidden()) and b.GetBagID and b.GetID
  and b.IsMouseOver and b.GetRect and b.GetEffectiveScale and b.IsVisible and b:IsVisible() and b:IsMouseOver()
end
local function hoveredItem(b)
 if not visibleSlot(b) then return end
 local bag,slot=b:GetBagID(),b:GetID()
 local v=bagSlot(bag,slot)
 if not v then return end
 local left,bottom,w,h=b:GetRect()
 return v,left,bottom,w,h,b:GetEffectiveScale()
end
function P:PollBagLink()
 local cover=self.bagCover
 if not GetMouseFoci or not linkMode(self) then if cover and cover.slot then cover:Hide() end;return end
 local read,foci=pcall(GetMouseFoci)
 local under=read and not secretItem(foci) and type(foci)=='table' and foci[1]
 if secretItem(under) or not under then if cover then cover:Hide() end;return end
 if under==cover then
  local ok,over=pcall(visibleSlot,cover.owner)
  if not cover.slot or not ok or secretItem(over) or not over then cover:Hide() end
  return
 end
 local ok,v,left,bottom,w,h,unit=pcall(hoveredItem,under)
 if not ok or not v then if cover and cover.slot then cover:Hide() end;return end
 if not cover then
  cover=self.NewFrame('Button',nil,UIParent);cover:Hide();self.bagCover=cover
  cover:SetFrameStrata('DIALOG');cover:RegisterForClicks('LeftButtonUp')
  if cover.SetPassThroughButtons then cover:SetPassThroughButtons('RightButton','MiddleButton','Button4','Button5') end
  local bg=cover:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.02,.22,.21,.72)
  local text=cover:CreateFontString(nil,'OVERLAY');text:SetFont('Fonts\\FRIZQT__.TTF',12,'OUTLINE')
  text:SetPoint('CENTER');text:SetText('Link');text:SetTextColor(1,.9,.6)
  cover:SetScript('OnHide',function(b) b.owner=nil;b.slot=nil;b.held=nil end)
  cover:SetScript('OnMouseDown',function(b,key)
   b.held=key=='LeftButton' and linkMode(self) and {owner=b.owner,slot=b.slot,model=self.model,text=self:GetText(),route=self:VoiceDestination()}
  end)
  cover:SetScript('OnClick',function(b,key)
   local held=b.held;b.held=nil
   if not b.slot or not linkMode(self) then b:Hide();return end
   if key~='LeftButton' or not held or held.owner~=b.owner or not held.slot or held.slot.bag~=b.slot.bag or held.slot.slot~=b.slot.slot
    or held.slot.link~=b.slot.link or held.model~=self.model or held.text~=self:GetText() or held.route~=self:VoiceDestination() then return end
   local valid,item=pcall(hoveredItem,b.owner)
   if valid and item and item.bag==b.slot.bag and item.slot==b.slot.slot and item.link==b.slot.link then self:AttachItem(item)
   else b:Hide() end
  end)
 end
 local base=UIParent:GetEffectiveScale()
 if secretItem(left) or secretItem(bottom) or secretItem(w) or secretItem(h) or secretItem(unit) or secretItem(base)
  or type(left)~='number' or type(bottom)~='number' or type(w)~='number' or type(h)~='number'
  or type(unit)~='number' or type(base)~='number' or unit<=0 or base<=0 or w<=0 or h<=0 then cover:Hide();return end
 local scale=unit/base
 cover.owner=under;cover.slot=v
 cover:ClearAllPoints();cover:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',left*scale,bottom*scale)
 cover:SetSize(w*scale,h*scale);cover:Show()
end

-- Load-time dependencies stay in the private addon namespace. Each module
-- captures its own references. AddonNav releases these tables before login.
P.toolModules={}

-- Allow one wrong, missing, extra or transposed letter per longer word.
-- Compare complete UTF-8 characters and never treat input as a pattern.
local function near(a,b)
 if #a>80 or #b>80 then return false end
 local function letters(s)
  local t={}
  for c in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do t[#t+1]=c end
  return t
 end
 local x,y=letters(a),letters(b)
 if #x<4 or math.abs(#x-#y)>1 then return false end
 if #x<#y then x,y=y,x end
 local i=1
 while i<=#y and x[i]==y[i] do i=i+1 end
 if #x>#y then return table.concat(x,'',i+1)==table.concat(y,'',i) end
 if x[i]==y[i+1] and x[i+1]==y[i] then i=i+1 end
 return table.concat(x,'',i+1)==table.concat(y,'',i+1)
end

P.toolModules.tools={
 near=near,
 safe=safe,entry=entry,short=short,secretItem=secretItem,
 coins=coins,toolText=toolText,sameSlot=sameSlot,bagSlot=bagSlot,
 tabs=tabs,marketSummary=marketSummary,nextMaterial=nextMaterial,singleLine=singleLine,
 fit=fit,marketTab=marketTab,fitMoney=fitMoney,clipped=clipped,
 columnRule=columnRule,
}
