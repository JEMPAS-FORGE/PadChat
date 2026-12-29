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
 for _,k in ipairs({'quick','dictionary','shortcuts','favorites'}) do if type(t[k])~='table' then t[k]={} end end
 return t
end
function P:QuickText(i)
 local s=self:Studio().quick[i]
 return safe(s) and not s:match('^%s*/') and s or quick[i]
end
function P:CloseTools()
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
function P:Tools(title,entries,wheel,back,auction,book,auctionWheel,initialIndex)
 if self.order and auction~='ahOrder' then self:EndOrder() end
 if not self.open or self.tvActionFailed or self.invitePicking or self.model.numeric or InCombatLockdown() then return end
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 if self.searchField then self.searchField.voiceID=nil end
 if #entries==0 then entries[1]=entry('No entries available',function() self:CloseTools() end) end
 if self.TraceMenuStep then self:TraceMenuStep(auctionWheel and 'ahWheel' or auction) end
 local returnWheel=auction and self.tool and self.tool.returnWheel
 self.topKey=nil;self.repeatAction=nil;self.tool={returnWheel=returnWheel,title=title,items=entries,index=initialIndex or 1,wheel=wheel,back=back,auction=auction,book=book,
  auctionWheel=auctionWheel,addonWheel=entries.addonWheel,waitForCenter=wheel and self.rightHeld}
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
local function point(t,i,distance,count)
 local angle=(i-1)*2*math.pi/(count or 8)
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
 point(r.pointer,r.index,62+5*math.sin(pulse*math.pi),#r.session.items)
 r.last:SetAlpha(.36*pulse*pulse)
 local size=44+6*math.sin(pulse*math.pi)
 r.buttons[r.index].badge:SetSize(size,size)
 if r.flash>=.12 and r.elapsed>=.15 then
  r.last:Hide()
  r:SetScript('OnUpdate',nil)
 end
end
local function clickSector(b)
 if P.open and P.tool and P.tool.wheel and P.tool.items[b.index] and not InCombatLockdown() then
  P.tool.index=b.index;P:Act('select')
 end
end
local function enterSector(b)
 if P.open and P.tool and P.tool.wheel and P.tool.items[b.index] and b.index~=P.tool.index and not InCombatLockdown() then
  if (P.tool.auctionWheel or P.tool.addonWheel) and P.tool.aimed then return end
  P.tool.index=b.index;P:DrawTools()
 end
end
-- Space the available destinations evenly. A continuous ring avoids the unused
-- wedges of the eight-way chat artwork. Use only PadChat-owned regions.
local function disc(parent,size,layer,sub)
 local t=region(parent,layer,sub)
 t:SetSize(size,size);t:SetPoint('CENTER')
 if parent.CreateMaskTexture and t.AddMaskTexture then
  local m=parent:CreateMaskTexture()
  m:SetTexture('Interface\\CHARACTERFRAME\\TempPortraitAlphaMask')
  m:SetAllPoints(t);t:AddMaskTexture(m)
 end
 return t
end
local function auctionLayout(r,enabled,count)
 if enabled then
  if not r.gold then
   r.gold=disc(r,380,'BACKGROUND',-2);r.gold:SetColorTexture(.76,.57,.25,.96)
   r.face=disc(r,374,'BACKGROUND',-1);r.face:SetColorTexture(.03,.055,.095,.98)
  end
  r.ring:Hide();r.gold:Show();r.face:Show();r.hot:Hide()
 else
  r.ring:Show();r.hot:Show()
  if r.gold then r.gold:Hide();r.face:Hide() end
 end
 for i,b in ipairs(r.buttons) do
  if i>count then b:Hide()
  else
   local theta=(i-1)*2*math.pi/count
   local dx,dy=math.sin(theta),math.cos(theta)
   b.dx,b.dy=dx,dy
   place(b,dx*131,dy*131);b:Show()
   if enabled then
    b:SetSize(112,90);b.bx,b.by=0,11
    place(b.caption,0,-24);b.caption:SetSize(112,24)
    if not b.edge then
     b.edge=disc(b,64,'BACKGROUND',0);place(b.edge,0,11)
     b.well=disc(b,60,'BORDER',0);place(b.well,0,11);b.well:SetColorTexture(.08,.07,.06,1)
    end
    b.edge:Show();b.well:Show()
   else
    if b.edge then b.edge:Hide();b.well:Hide() end
    b:SetSize(90,85)
    local side=i==3 or i==7
    b.bx,b.by=side and -dx*5 or -dx*27,side and 14 or -dy*27
    local offset=i%2==0 and 11 or 21
    place(b.caption,side and -dx*5 or dx*offset,side and -17 or dy*offset);b.caption:SetSize(98,24)
   end
  end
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
 r.title=title;title:SetTextColor(.91,.75,.47)
 r.target=toolText(r,135,179,110,32,16,'CENTER')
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
  -- Leave chat at the keyboard anchor. Lift the auction dial and its
  -- captions together, without clipping the ring at the top of the UI.
  local lift=0
  if t.auctionWheel or t.addonWheel then
   local top=self.frame.GetTop and self.frame:GetTop()
   local height=UIParent.GetHeight and UIParent:GetHeight()
   local scale=self.frame.GetScale and self.frame:GetScale() or 1
   lift=top and height and math.min(158,math.max(0,height/scale-top+40)) or 158
  end
  r:ClearAllPoints();r:SetPoint('CENTER',self.frame,'TOPLEFT',390,-248+lift)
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
  r.help:SetSize(720,26)
  auctionLayout(r,t.auctionWheel or t.addonWheel,#t.items)
  if r.EnableMouseWheel then
   r:EnableMouseWheel(t.addonWheel and t.addonWheel.pages>1 or false)
   r:SetScript('OnMouseWheel',function(_,delta)
    if P.tool==t and t.addonWheel then P:Act(delta>0 and 'channel' or 'suggest') end
   end)
  end
  for i,item in ipairs(t.items) do
   local b=r.buttons[i]
   b.caption:SetText(item.wheelCaption or item.label)
   if item.addonIcon then
    b.badge:SetTexture(item.addonIcon)
    b.badge:SetTexCoord(.04,.96,.04,.96)
   elseif item.icon then
    b.badge:SetTexture('Interface\\Icons\\'..item.icon)
    b.badge:SetTexCoord(.06,.94,.06,.94)
   else
    art(b.badge,528+((i-1)%4)*80,237+math.floor((i-1)/4)*82,64,64)
   end
  end
 end
 if r.index==t.index then return true end
 local old=r.index
 r.previous=old
 if old and not t.auctionWheel and not t.addonWheel then point(r.last,old,r.distance*r.scale);r.last:Show() else r.last:Hide() end
 r.index=t.index;r.flash=0
 point(r.hot,t.index,r.distance*(r.scale or 1))
 local count=t.items[t.index].draftCount
 r.title:SetText(count and (count==1 and '1 DRAFT' or count..' DRAFTS') or t.addonWheel and ('ADDONS  '..t.addonWheel.page..'/'..t.addonWheel.pages) or t.auctionWheel and 'AUCTIONS' or 'CHANNEL')
 r.target:SetSize(110,32)
 r.target:SetText(t.items[t.index].wheelCaption and t.addonWheel and t.items[t.index].wheelCaption or t.items[t.index].label)
 for i,b in ipairs(r.buttons) do
  local on=i==t.index
  if b.edge and (t.auctionWheel or t.addonWheel) then
   if on then b.edge:SetColorTexture(1,.84,.22,1) else b.edge:SetColorTexture(.51,.41,.25,1) end
  end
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

local tabs={'ahResults','ahBags','ahMaterials','ahRecent'}
local tabNames={'Results','Bags','Recipes','Recent'}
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
  for _,button in ipairs(self.toolHeader.reportTabs) do button:Hide() end
  if self.toolHeader.period then self.toolHeader.period:Hide() end
 end
 if self.toolHeader.shopping then
  for _,button in ipairs(self.toolHeader.shopping) do button:Hide() end
 end
 self.toolHeading:Show()
 if self.toolHeader.middle then self.toolHeader.middle:Hide() end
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
function P:DrawTools()
 if not self.tool then return end
 if self.marketSummary then self.marketSummary:Hide() end
 if self.quotePanel then self.quotePanel:Hide() end
 local t=self.tool
 local lines=self:ListLines(t,self.listCapacity or 5)
 if not t.pageSize or self.panelHeight~=300+48*lines or t.book and t.book.lines~=lines then
  self:PlaceKeyboard()
 end
 if t.title=='Quick messages' and t.index<=6 then self.quickIndex=t.index end
 if not t.items[t.index].bagItem then self:HideBagDetail() end
 for _,row in ipairs(self.keys) do for _,button in ipairs(row) do button:Hide() end end
 if not InCombatLockdown() and self.sendButton:IsShown() then self.sendButton:Hide() end
 if not t.wheel then self:HideChannelDial() end
 if t.book then self:DrawBook(t);self:DrawTopFocus();return end
 if self.recipePanel then self.recipePanel:Hide() end
 if not (t.wheel and self:ShowChannelDial(t)) then
  self:DrawToolRows(t)
 end
 self:ToolHints(t)
 if not t.wheel then self:DrawTopFocus() end
 if not self:PadHints() and not t.order then
  local choice=t.items[t.index]
  if t.wheel then
   local dial=self.channelDial
   local guide=t.addonWheel and 'Click an addon to open it.' or t.auctionWheel and 'Click a section to open it.' or 'Click a channel to select it.'
   if t.addonWheel and t.addonWheel.pages>1 then guide=guide..'   Scroll to change pages.' end
   self.hint2:SetText(guide)
   if dial and dial.session==t then
    dial.help:SetText(t.addonWheel and self.hint:GetText()..'\n'..guide or t.auctionWheel and guide..'   '..choice.hint or guide)
   end
  elseif not t.auction then
   self.hint2:SetText(#t.items>(t.pageSize or 10) and 'Click to select     Scroll to change pages' or 'Click to select')
   if t.title=='Edit draft' then self.keyboardHint:SetText('Click the message area on the keyboard to edit your draft.') end
  elseif t.auction=='ahClear' then
   self.hint:SetText('Click Keep list to go back or Clear list to remove your plans.')
  elseif t.auction=='ahList' or t.auction=='ahResults' or t.auction=='ahMatches' or t.auction=='ahFind' or t.auction=='ahGuide' or t.auction=='ahRecent' or t.auction=='ahBags' then
   self.hint:SetText(t.empty and 'No items available.' or 'Click a row to select it.')
   self.hint2:SetText(#t.items>(t.pageSize or 5) and 'Use the mouse wheel to change pages.' or '')
  end
 end
end
-- Use the same artwork as the backpack. Keep every denomination visible
-- and keep all calculations, comparisons and order checks in integer copper.
local coinFormats={}
local function coins(n,space,size)
 if not n then return 'Unavailable' end
 size=size or (space=='' and 12 or 14)
 local format=coinFormats[size]
 if not format then
  local function icon(metal)
   return '|TInterface\\MoneyFrame\\UI-'..metal..'Icon:'..size..':'..size..':0:0|t'
  end
  format='%.0f'..icon('Gold')..'%s%d'..icon('Silver')..'%s%d'..icon('Copper')
  coinFormats[size]=format
 end
 space=space=='' and '' or ' '
 return format:format(math.floor(n/10000),space,math.floor(n/100)%100,space,n%100)
end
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
local function clipped(line,width)
 return (line.IsTruncated and line:IsTruncated()) or (line.GetStringWidth and line:GetStringWidth()>width)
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
local function marketSummary(p,art,name,detail,caption,value)
 local h=p.marketSummary
 if not h then
  h=p.NewFrame('Frame',nil,p.frame);p.marketSummary=h
  h:SetPoint('TOPLEFT',30,-60);h:SetSize(720,94)
  h.name=singleLine(toolText(h,88,9,410,40,23,'LEFT'))
  h.name:SetTextColor(1,.86,.5)
  h.detail=singleLine(toolText(h,88,51,410,30,17,'LEFT'))
  h.detail:SetTextColor(.88,.92,1)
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
 fit(h.name,name,410);fitMoney(h.detail,detail,410,17)
 h.caption:SetText(caption);fitMoney(h.value,value,190,22)
 h:Show()
end
local function marketColumns(p,heading,middle,last)
 local h=p.toolHeader
 if not h.middle then
  h.middle=toolText(h,408,0,150,38,16,'RIGHT')
  h.middle:SetTextColor(.83,.88,.96)
 end
 p.toolHeading:SetSize(405,38);p.toolHeading:SetText(heading)
 h.middle:SetText(middle);h.middle:Show()
 p.toolPage:SetSize(188,38);p.toolPage:SetText(last)
end
local function pageLabel(t)
 return #t.items>(t.pageSize or 5) and ('     '..math.ceil(t.index/(t.pageSize or 5))..' / '..math.ceil(#t.items/(t.pageSize or 5))) or ''
end
-- Tabs belong to PadChat's own list header. The game keeps control of
-- native auction tabs and the list never submits a search on a tab switch.
function P:ChooseListTab(crafts)
 local f,t=self.searchField,self.tool
 if not crafts and not f.planRecipes and t.submitted and t.submitted>0 then
  f.buyOnly=not f.buyOnly
 end
 self:ShoppingList(crafts)
end
local function shoppingTabs(p,edit)
 local h=p.toolHeader
 if not h.shopping then
  h.shopping={}
  local x=0
  for i,label in ipairs({'Missing Materials','Planned Crafts','Clear list'}) do
   local b=p.NewFrame('Button',nil,h)
   local width=({154,141,94})[i]
   b:SetSize(width,36);b:SetPoint('TOPLEFT',x,-1);x=x+width+6
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   b.text=toolText(b,3,0,width-6,36,15,'CENTER');b.text:SetText(label)
   b.clearList=i==3
   b.crafts=i==2
   b:SetScript('OnClick',function(button)
    if p.open and p.tool and p.tool.auction=='ahList' and not InCombatLockdown()
     and p.searchField and p:SearchFieldReady() and not p:StudioModal() then
     if button.clearList then p:ReviewClearList() else p:ChooseListTab(button.crafts) end
    end
   end)
   h.shopping[i]=b
  end
 end
 p.toolHeading:Hide()
 for i,b in ipairs(h.shopping) do
  if i==1 then b.text:SetText(p.searchField.buyOnly and 'Still to buy' or 'Missing Materials') end
  p:PaintKey(b,p.topKey==(b.clearList and 'clearList' or i==2 and 'crafts' or 'missing'),not b.clearList and b.crafts==edit)
  if b.clearList and not p.tool.canClear then b:Hide() else b:Show() end
 end
end
function P:DrawToolRows(t)
 self:ToolChrome(t)
 self.toolButtons=self.toolButtons or {}
 local size=t.pageSize or (t.auction and 5 or 10)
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
   button:SetScript('OnMouseDown',function(b,key)
    -- An incoming search can replace a row underneath the pointer.
    b.auctionPress=key=='LeftButton' and P.tool and P.tool.auction and P.tool.items[b.index] or nil
   end)
   button:SetScript('OnClick',function(b,key)
    local press=b.auctionPress;b.auctionPress=nil
    if press and (not P.tool or press~=P.tool.items[b.index]) then return end
    if P.tool and P.tool.auction=='ahClear' and (key~='LeftButton' or not press) then return end
    if P.tool and P.tool.order then
     if key=='LeftButton' and press and press==P.tool.items[b.index] then P.tool.index=b.index;P:OrderPress(b.index,press) end
     return
    end
    if P.tool and P.tool.items[b.index] then P.topKey=nil;P.tool.index=b.index;P:Act('select') end
   end)
   if button.EnableMouseWheel then
    button:EnableMouseWheel(true)
    button:SetScript('OnMouseWheel',function(_,delta)
     if P.tool and P.tool.auction then P:AuctionScroll(delta);return end
     if P.tool and not P.tool.wheel and #P.tool.items>(P.tool.pageSize or 10) then P:Act(delta>0 and 'channel' or 'suggest') end
    end)
   end
   self.toolButtons[i]=button
  end
  local j=first+i-1;button.index=j
  local item=i<=size and t.items[j]
  if button.itemArt then button.itemArt:Hide() end
  if not item then button.index=nil;button.auctionPress=nil;button:Hide() else
   local w,h,x,y=364,43,202+376*((i-1)%2),223+48*math.floor((i-1)/2)
   if item.editHint and #t.items<=8 then
    h=51;y=227+57*math.floor((i-1)/2)
   elseif t.auction=='ahOrder' then
    w,h,x,y=640,52,390,339+62*(i-1)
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
    button.text:SetText(j==2 and ('Buy '..self.order.qty..' for '..item.price) or item.label)
   elseif shopping or prices or t.auction=='ahMatches' or item.summary or t.auction=='ahRecent' or item.fixToken then
    fit(button.text,item.label,w-(art and 62 or 24)-extra)
   elseif item.person then fit(button.text,item.label,w-28,item.role and ('    '..item.role) or item.subgroup and ('    '..item.subgroup) or '')
   else button.text:SetText(short(item.wheelCaption or item.label,t.wheel and 15 or item.price and 36 or 52)) end
   self:PaintKey(button,not self.topKey and t.index==j,false)
   if item.editHint and item.blocked and item.blocked() and t.index~=j then button.text:SetTextColor(.63,.64,.68) end
   if button.available then button.available:Hide() end
   if item.price and not order then
    if not button.price then button.price=singleLine(toolText(button,445,0,278,43,16,'RIGHT')) end
    button.price:ClearAllPoints()
    local priceWidth=(t.auction=='ahResults' or shopping) and 154 or 278
    button.price:SetPoint('TOPRIGHT',-17,0);button.price:SetSize(priceWidth,43)
    if t.auction=='ahResults' or shopping then
     if not button.available then button.available=toolText(button,426,0,132,43,16,'RIGHT') end
     if item.recipeID and shopping then fit(button.available,item.profession,132)
     else button.available:SetText(shopping and (item.price:match('     (.+)$') or '?') or (item.quantity or '?')..(prices and '' or ' listed')) end
     if button.text.GetTextColor then
      button.available:SetTextColor(button.text:GetTextColor())
      button.price:SetTextColor(button.text:GetTextColor())
     end
     button.available:Show()
     fitMoney(button.price,shopping and (item.orderLabel or item.crafts or item.missing or '?') or auctionPrice(item),priceWidth,16)
    else
     if button.text.GetTextColor then button.price:SetTextColor(button.text:GetTextColor())
     else button.price:SetTextColor(1,1,1) end
     fitMoney(button.price,item.price,priceWidth,16)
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
 if not source or source.auction~='ahList' or not job.id or job.waiting or #t.items~=1 then return end
 for offset=1,#source.items-1 do
  local row=source.items[(source.index-1+offset)%#source.items+1]
  if row.item and row.item~=job.id and row.missing and row.missing>0
   and not (p.ordered and p.ordered[row.item]) then return row end
 end
end
function P:ToolHints(t)
 local item=t.items[t.index].bagItem
 if item then self:ShowBagDetail(item,t.index) end
 self.hint:SetTextColor(1,.9,.64)
 local wheelHint=({Group='Choose your instance group, party or a player.',Whisper='Choose a character to whisper.', ['Battle.net']='Choose a Battle.net friend.',Recent='Pick a recent conversation.'})[t.items[t.index].label]
 self.hint:SetText(t.wheel and (wheelHint or 'Switch your draft to '..t.items[t.index].label..'.') or short(t.items[t.index].label,78))
 local ps=self:ControllerBindingMode()=='sony'
 local choice=t.items[t.index]
 if t.auction=='ahSales' or t.auction=='ahBought' or t.auction=='ahSummary' or t.auction=='ahActive' or t.auction=='ahSell' or t.auction=='ahCost' then return self:ReportHints(t,choice,ps) end
 local verb=choice.resume and ' resume' or ' choose'
 local controls=self:PadGlyph('PAD1',ps and 'Cross' or 'A')..verb..'     '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..' back'
 if choice.editHint then
  if choice.incoming then self.preview:SetText(short(choice.incoming,125)) end
  local why=choice.blocked and choice.blocked()
  self.toolPage:SetText('')
  self.hint:SetText(why or (type(choice.editHint)=='function' and choice.editHint() or choice.editHint))
  self.hint2:SetText('D-pad   move      '..controls)
  self.keyboardHint:SetText(t.title=='Edit draft' and self:GetText()~='' and 'To move the cursor, go up to your text on the keyboard.' or '')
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
  local guide='Right stick  Aim and release'..(page.pages>1 and (ps and '    L1/R1  Page' or '    LB/RB  Page') or '')..'    '..controls
  local label=choice.label..'   /   '..choice.tip
  if self.channelDial and self.channelDial.session==t then
   self.channelDial.help:SetSize(720,50)
   self.channelDial.help:SetText(label..'\n'..guide)
  end
  self.hint:SetText(label);self.hint2:SetText(guide);self.keyboardHint:SetText('AddOns   '..page.page..' / '..page.pages)
  return
 end
 if t.auctionWheel then
  local choice=t.items[t.index]
  local guide='Right stick  Aim and release    '..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..' Help    '..controls
  if self.channelDial and self.channelDial.session==t then
   self.channelDial.help:SetText(guide..'     /     '..choice.hint)
  end
  self.hint:SetText(choice.hint);self.hint2:SetText(guide)
  self.keyboardHint:SetText('Choose a destination. Nothing is bought or posted.')
  return
 end
 if t.auction=='ahClear' then
  local count=t.items[2].plans
  self.channel:SetText('Shopping List')
  self.toolHeading:SetText(t.title);self.toolPage:SetText('')
  self.preview:SetText('Remove '..count..(count==1 and ' planned recipe' or ' planned recipes')..' and all missing materials?\nYour learned recipes, pins and orders stay unchanged.')
  self.hint:SetText('Up / Down  Choose      '..self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  '..choice.label..'      '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..'  Back')
  self.hint2:SetText('');self.keyboardHint:SetText('Only this character’s shopping list will change.')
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
  -- Ignore the initial draw before the list builder assigns its final row.
  if t.planCount and not t.review then
   if edit then self.searchField.lastCraft=row.recipeID else self.searchField.lastMaterial=row.item end
   if t.prefs and row.item and not row.orderRecord then t.prefs.resumeItem=row.item end
  end
  self.channel:SetText('Auction House  /  Shopping List')
  marketColumns(self,'',edit and 'Profession' or 'Have / Need',edit and 'Crafts' or 'Missing')
  shoppingTabs(self,edit)
  local progress=not edit and self:ShoppingProgress(t)
  if row.item then
   local detail=row.missing and ((row.qty-row.missing)..' in bags     /     '..row.qty..' needed for your crafts') or 'Bag count unavailable'
   if row.bank and (row.bank>0 or row.mail>0) then detail=self:SupplyDetail(row)
   elseif t.budget and row.missing then detail=t.budget..'     '..(row.qty-row.missing)..' / '..row.qty..' in bags' end
   if row.orderRecord then
    detail=row.orderRecord.confirmed and 'Purchase reported. Check your mailbox.' or 'Status unknown. Check mail and gold first.'
   end
   marketSummary(self,row.result,row.label,detail,row.orderRecord and 'Submitted' or 'Still needed',tostring(row.orderRecord and row.orderRecord.qty or row.missing or '?'))
  elseif row.recipeID then
   marketSummary(self,row.result,row.label,'Change how many times to craft this recipe.','Planned crafts',tostring(row.crafts))
  else
   local title=count==0 and 'No crafts planned yet' or edit and 'Plan another craft' or 'You have all the materials in your bags'
   if not edit and ((t.collect or 0)>0 or (t.mail or 0)>0) then
    title=t.collect>0 and (t.mail>0 and 'Collect from the bank and mailbox' or 'Collect from the bank') or 'Collect your mail'
   end
   if not edit and t.hiddenOrders and t.hiddenOrders>0 then
    title='No other materials to buy'
   end
   if t.notice and (count==0 or not edit) then title='Check your recipe details' end
   local tip='Choose Add a recipe, then press '..(ps and 'Options' or 'Start')..' to set how many to craft.'
   if count>0 and not edit then tip='Open Planned Crafts to change quantities or add another recipe.' end
   self.preview:SetText('|cffffd46a'..title..'|r\n'..tip)
  end
  local back=t.returnWheel and '  Wheel' or '  Keyboard'
  local selectAction=row.orderRecord and 'View recipes' or row.item and (self.searchField.market and 'Search prices' or 'Fill Search') or row.recipeID and 'Edit quantity' or 'Add a recipe'
  self.hint:SetText(self:PadGlyph('PAD1',ps and 'Cross' or 'A')..'  '..selectAction..'       '..self:PadGlyph('PAD3',ps and 'Square' or 'X')..(edit and '  Missing Materials' or '  Planned Crafts')..'       '..self:PadGlyph('PAD2',ps and 'Circle' or 'B')..back)
  self.hint2:SetText((#t.items>1 and 'Up / Down  Move       ' or '')..(#t.items>(t.pageSize or 5) and ((ps and 'L1 / R1  Page' or 'LB / RB  Page')..pageLabel(t)..'       ') or '')..self:PadGlyph('PAD4',ps and 'Triangle' or 'Y')..'  Refresh')
  if row.item and not row.orderRecord then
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
  self.keyboardHint:SetText(t.notice or (row.recipeID and 'Set the quantity to zero to remove this recipe.' or row.item and progress or 'Plan a recipe to calculate what you need.'))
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
     marketSummary(self,choice.result,choice.label,job.comparison.caption..'   '..job.comparison.price,'Lowest listed',auctionPrice(choice))
     marketColumns(self,'Compare listings'..pageLabel(t),'Listed','From')
     self.hint:SetText((ps and 'Cross / Circle  Back       Triangle  Refresh' or 'A / B  Back       Y  Refresh'))
     self.hint2:SetText(resultHelp)
     self.keyboardHint:SetText('After '..(assumed and 'assumed ' or '')..rate..'% fee   '..auctionPrice({minimum=net})..outlook)
     return
    end
    local need=t.viewListing and self:OrderQuantity(job,choice)
    t.need=need
    local submitted=job and job.id and self.ordered and self.ordered[job.id]
    local how=submitted and '  Check status' or need and ('  Check total x '..need) or t.viewListing and '  View prices' or '  Edit name'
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
     self.keyboardHint:SetText(t.notice or submitted and 'Already submitted this visit. Check mail and gold first.' or need and history or estimate or need and 'Check the full price before you buy.' or (t.viewListing and 'Open the listing in WoW to buy.' or 'Choose a name to edit your search.'))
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
 if t.wheel and self.channelDial and self.channelDial.session==t then
  self.channelDial.help:SetText('Right stick     '..controls)
 end
 self.hint2:SetText((t.wheel and 'Right stick to point     D-pad to rotate     ' or 'D-pad to move     '..pages)..controls)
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
 elseif t.title=='Confirm whisper' then
  self.channel:SetText('Chat  /  Whisper')
  self.preview:SetText('Continue the whisper you opened in WoW?')
  help='Choose the name to start typing. Back closes PadChat.'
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
 elseif t.title=='Equipped gear' then
  help=self.bagChanged and 'Gear changed. Go back and open Equipped gear again.' or 'Choose to link your equipped item. It stays equipped.'
 elseif t.title=='Link a bag item' then
  if item and self.bagChanged then help='Item moved. Reopen Items to refresh the list.'
  elseif self:BagRouteBlocked() then help='Battle.net selected. Choose a WoW chat or character whisper to send item links.'
  else help='Highlight to inspect. Choose to link in your draft. Items stay in your bags.' end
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
 elseif t.wheel then help='Selecting a destination does not send your message.'
 elseif t.title=='Quick messages' then
  help=t.index==9 and 'Reuse a message sent here this session.' or t.index==10 and 'Choose a recent friend to whisper.' or t.index<=6 and 'Insert into your draft, then review before sending.' or t.index==7 and 'Choose a slot to replace with your draft.' or 'Review before restoring all six phrases.'
 elseif t.title=='Sent here this session' then help='Choose a message to add to this draft.'
 elseif t.back then help='Go back to the previous menu.'
 else help='Go back to your draft.' end
 self.keyboardHint:SetText(help)
 if self.WarcraftTheme and self:WarcraftTheme() then self.keyboardHint:SetTextColor(1,.82,.43) else self.keyboardHint:SetTextColor(.47,.94,.86) end
end
function P:BackToAuctionWheel(landing)
 local f,t=self.searchField,self.tool
 if not self.open or not self.browseKeys or not f or not f.auction or self.order or self.voiceCapture
  or self.tvActionFailed or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady()
  or t and (t.wheel or t.order or t.book and t.book.edit) then return end
 self:CloseTools()
 if self.searchField==f then
  local section=t and t.auction
  local parent=({ahSales='report',ahBought='report',ahSummary='report',ahActive='report',ahSell='report',ahList='ahMaterials',ahUses='ahMaterials'})[section]
  self:AuctionWheel(landing,parent or section)
 end
end
function P:ToolAction(action)
 local t=self.tool
 if not t then return end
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
  else self:CloseTools() end
 elseif action=='select' then
  if t.empty and t.auction=='ahResults' and self.searchField.market then return end
  if t.order then return end
  if t.review then
   t.review=nil;self:DrawTools();return
  end
  if t.auction=='ahResults' and t.job and t.job.comparison then return self:MarketBack(self.searchField,t.job) end
  if t.viewListing then
   if t.job and t.job.required and self:CheckPlanPrice(t) then return end
   return self:ViewAuctionListing(t)
  end
  local choice=t.items[t.index]
  if choice then choice.run() end
 else
  local step=({up=-2,down=2,left=-1,right=1,channel=-10,suggest=10})[action]
  if not step then return end
  if t.wheel then
   if (t.auctionWheel or t.addonWheel) and t.aimed then t.aimed=nil;t.waitForCenter=true end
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
 if t.auction then
  if math.abs(y)<.32 then t.armed=true;t.dir=nil
  elseif t.armed and math.abs(y)>.6 and math.abs(y)>math.abs(x) then
   local dir=y>0 and 'up' or 'down'
   local now=GetTime()
   if t.dir~=dir or now>=t.again then
    t.again=now+(t.dir==dir and .15 or .4);t.dir=dir;self:Act(dir)
   end
  end
  return true
 end
 if not t.wheel then return true end
 local distance=x*x+y*y
 if distance<((t.auctionWheel or t.addonWheel) and .0625 or .12) then
  local chosen=t.aimed
  t.waitForCenter=nil;t.aimed=nil
  if t.addonWheel and chosen and chosen==t.index and self.open and not self.padInactive
   and not self.topKey and not self.voiceCapture and not self.tvActionFailed and not InCombatLockdown() then
   self:Act('select');return true
  end
  -- Only the same live auction wheel can consume this release. Clear it
  -- first, since selecting can open another tool synchronously.
  if t.auctionWheel and chosen and chosen==t.index and self.browseKeys and self.open
   and not self.browseKeys.PAD1 and not self.browseKeys.PAD2 and not self.padInactive
   and not self.voiceCapture and not self.order and not self.tvActionFailed and not InCombatLockdown() then
   self:Act('select')
  end
  return true
 end
 if t.waitForCenter or distance<.36 then return true end
 local index,best=1,-2
 for i=1,#t.items do
  local angle=(i-1)*2*math.pi/#t.items
  local score=x*math.sin(angle)+y*math.cos(angle)
  if score>best+((t.auctionWheel or t.addonWheel) and .00001 or 0) then index=i;best=score end
 end
 if t.addonWheel and not self.topKey and not self.padInactive then t.aimed=index end
 if t.auctionWheel and self.browseKeys and not self.browseKeys.PAD1 and not self.browseKeys.PAD2 then t.aimed=index end
 if t.index~=index then t.index=index;self:DrawTools() end
 return true
end
function P:ChooseRoute(kind,target,reply,consume)
 if not self.open or self.searchField or self.tvActionFailed or InCombatLockdown() then return end
 local previous,old=self.voiceLastChannel,self.displayRoute
 local pending=self.pendingNativeWhisper
 self:RememberVoiceChannel(kind,target,reply)
 local command,label=self:VoiceDestination()
 local chosen=self.voiceLastChannel
 if not command or not chosen or chosen.target~=target or chosen.chatType~=kind and not (chosen.chatType=='REPLY' and chosen.replyType==kind) then
  self.pendingNativeWhisper=pending
  self.voiceLastChannel=previous;self:RefreshDestination();self:VoiceChannelNotice(label or 'Destination unavailable.');return
 end
 local mode=chosen.chatType=='REPLY' and chosen.replyType or chosen.chatType
 if mode=='WHISPER' or mode=='BN_WHISPER' then
  local key=mode=='WHISPER' and 'w'..target:lower() or 'b'..target
  local recent=self.friendHistory or {}
  for i=#recent,1,-1 do if recent[i].key==key then table.remove(recent,i) end end
  table.insert(recent,1,{key=key,generation=chosen.bnGeneration});recent[11]=nil
  self.friendHistory=recent
 end
 if self:SwitchDraft(old,previous,consume)==false then self.pendingNativeWhisper=pending;return end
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
 if character and safe(g.realmName) then character=character..' - '..g.realmName end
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
function P:FriendWhispers(accountsOnly,back,recentOnly)
 if not self.open or self.searchField or self.inviteReady or self.invitePicking or self.tvActionFailed or InCombatLockdown() then return end
 local list,seen={},{}
 local favorites=self:Studio().favorites or {}
 local title=recentOnly and 'Recent friends' or accountsOnly and 'Battle.net whispers' or 'Whisper a friend'
 local function add(key,name,label,rank,run,generation)
  if seen[key] then return end
  if recentOnly then
   local position
   for i,v in ipairs(self.friendHistory or {}) do
    if v.key==key and v.generation==generation then position=i;break end
   end
   if not position then
    for i,v in ipairs(self.voiceRecentWhispers or {}) do
     if generation and v.id and v.generation==generation and v.name==name and key=='b'..v.id
       or not generation and v.kind=='WHISPER' and key=='w'..v.name:lower() then position=i+10;break end
    end
   end
   if not position then return end
   rank=position
  end
  seen[key]=true
  -- Never persist session-scoped Battle.net IDs. Resolve tag and ID again at whisper time.
  local pinKey=generation and 'tag:'..name:lower() or 'wow:'..name:lower()
  local pinned=favorites[pinKey]==true
  local row={label=(pinned and '*  ' or '')..label,sort=name:lower(),rank=rank,run=run,
   friendKey=pinKey,pinned=pinned}
  row.pinFriend=function()
   if not pinned then
    local n=0;for _ in pairs(favorites) do n=n+1 end
    if n>=20 then self:VoiceChannelNotice('20 favourites saved. Unpin one first.');return end
   end
   favorites[pinKey]=not pinned or nil
   self:Studio().favorites=favorites
   self.lastFriend=self.lastFriend or {};self.lastFriend[title]=pinKey
   self:FriendWhispers(accountsOnly,back,recentOnly)
  end
  row.friendInfo=generation and ('Battle.net   /   '..label:gsub('^B%.net  %-  ','')) or ('WoW character   /   '..name)
  list[#list+1]=row
 end
 local function retry(message)
  self:FriendWhispers(accountsOnly,back,recentOnly)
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
   end,g)
  end
 end
 table.sort(list,function(a,b)
  if not recentOnly and a.pinned~=b.pinned then return a.pinned end
  if a.rank~=b.rank then return a.rank<b.rank end
  if a.sort~=b.sort then return a.sort<b.sort end
  return a.label<b.label
 end)
 if #list==0 and not recentOnly then
  local label=accountsOnly and 'No BattleTags available  -  Refresh' or 'No friends available  -  Refresh'
  list[1]=entry(label,function() self:FriendWhispers(accountsOnly,back) end)
 end
 if recentOnly then
  list[#list+1]=entry('All friends',function() self:FriendWhispers(false,back) end)
 end
 local initial
 for i,row in ipairs(list) do
  if row.friendKey and self.lastFriend and row.friendKey==self.lastFriend[title] then initial=i;break end
 end
 self:Tools(title,list,false,back,nil,nil,nil,initial)
end

-- Forever's Browse list stores selection in a tree node. Read the native
-- selection without moving the cursor, opening a menu or requesting a search.
local function finderPanel()
 local function visible(panel)
  return panel and panel.IsVisible and not (panel.IsForbidden and panel:IsForbidden()) and panel:IsVisible()
 end
 if visible(LFGBrowseFrame) then return LFGBrowseFrame end
 local panel=LFGListFrame and LFGListFrame.SearchPanel
 if visible(panel) then return panel end
end
function P:FinderVisible()
 local ok,panel=pcall(finderPanel)
 return ok and panel~=nil
end
local function selectedListing(panel)
 if panel.searching or panel.searchFailed then return end
 if panel~=LFGBrowseFrame then return panel.selectedResult end
 local selection=panel.selectionBehavior
 if not selection or not selection:HasSelection() then return end
 local node=selection:GetSelectedElementData()[1]
 return node and node.data and node.data.resultID
end
local function listingName(id)
 if issecretvalue and issecretvalue(id) or type(id)~='number' or id<=0 then return end
 local result=C_LFGList.GetSearchResultInfo(id)
 if not result or result.isDelisted or result.hasSelf or result.searchResultID and result.searchResultID~=id then return end
 local name=result.leaderName
 if safe(name) and #name<=100 and not name:find('[/;]') then return name end
end
local function selectedLeader()
 local panel=finderPanel()
 if not panel then return end
 local id=selectedListing(panel)
 if id then return listingName(id),id,panel end
end
local function stillListed(panel,id,name,selected)
 if finderPanel()~=panel or panel.searching or panel.searchFailed or listingName(id)~=name then return false end
 local current=selectedListing(panel)
 if selected or current then return current==id end
 for _,result in ipairs(panel.results or {}) do if result==id then return true end end
 return false
end
function P:FinderTarget()
 local ok,name=pcall(selectedLeader)
 if ok and name then return short(name,32) end
end
function P:LeaderWhisper()
 if not self.open or self.searchField or self.inviteReady or self.auctionOpen then return end
 local list,seen={},{}
 local function read()
  local panel=finderPanel()
  if not panel or panel.searching or panel.searchFailed then return end
  local selected=selectedListing(panel)
  local function add(id)
   local ok,name=pcall(listingName,id)
   if not ok or not name or seen[name] then return end
   seen[name]=true
   list[#list+1]=entry(name,function()
    local checked,valid=pcall(stillListed,panel,id,name,selected)
    if not checked or not valid then
     self:LeaderWhisper()
     self.keyboardHint:SetText('Listing changed. Check the leader and choose again.')
     return
    end
    if self:GetText():match('^%s*/') then
     self.keyboardHint:SetText('Clear the slash command before choosing a leader.')
     return
    end
    self:ChooseRoute('WHISPER',name)
   end)
  end
  -- Never substitute a different listing for a selected but hidden leader.
  if selected then add(selected);return true end
  for _,id in ipairs(panel.results or {}) do add(id) end
 end
 local ok,selected=pcall(read)
 if not ok or #list==0 then
  list={entry('Refresh leaders',function() self:LeaderWhisper() end)}
  list[1].hint=selected and 'Leader name unavailable. Check the listing and refresh.'
   or 'Select a group in Group Finder, then refresh here.'
 end
 self:Tools('Whisper group leader',list)
end
-- Keep unfinished conversations first, newest first within each group.
-- The wheel count and list share availability and channel identity checks.
local function conversationRows(self,seen)
 local rows,count={},0
 for _,record in ipairs(self.conversations or {}) do
  local v=record.channel
  local mode=v.chatType=='REPLY' and v.replyType or v.chatType
  local tag=mode..tostring(v.target)
  local function valid()
   if mode=='BN_WHISPER' then return self:BNetVoiceRoute(v.target,v.bnGeneration) end
   if mode=='CHANNEL' then
    local e=self:VoiceChannelEntry(v.target)
    return e and not e.disabled and e.name==v.channelName
   end
   return true
  end
  if not seen[tag] and safe(record.label) and valid() then
   seen[tag]=true
   local row=entry((record.model and 'Draft   -   ' or '')..record.label,function()
    if not valid() then self:VoiceChannelNotice('Conversation changed. Choose again.');self:CloseTools();return end
    self:ChooseRoute(v.chatType,v.target,v.replyType)
   end)
   if record.model then
    count=count+1;row.resume=true;row.recipient=record.label;table.insert(rows,count,row)
   else rows[#rows+1]=row end
  end
 end
 return rows,count
end
function P:ConfirmChatRecipient(name)
 local function cancel() self:Close() end
 self:Tools('Confirm whisper',{entry('Whisper '..name,function()
  if self:RecentTell(60)~=name or GetCurrentKeyBoardFocus() or self:TradeActive() or self.auctionOpen then
   cancel();self:VoiceChannelNotice('Choose the player in chat again. Nothing sent.');return
  end
  if self:ChooseRoute('WHISPER',name) then self.recentTell=nil end
 end),entry('Cancel',cancel)},false,cancel)
end
-- Never use a moving unit token as a whisper destination. Resolve the
-- name, then require the same character when a roster row is selected.
local function person(unit)
 if not UnitFullName or not UnitGUID or not UnitIsPlayer or not UnitIsPlayer(unit)
  or UnitIsUnit and UnitIsUnit(unit,'player') then return end
 local name,realm=UnitFullName(unit)
 local guid=UnitGUID(unit)
 if not safe(name) or not safe(guid) or issecretvalue and issecretvalue(realm) then return end
 if realm and realm~='' then
  if not safe(realm) then return end
  name=name..'-'..realm:gsub('%s','')
 end
 if name:find('[/;]') or #name>100 then return end
 return name,guid
end
function P:PlayerTarget()
 if InCombatLockdown() or not UnitIsUnit then return end
 local ok,name,guid=pcall(person,'target')
 if ok and name then return {name=name,guid=guid} end
end
function P:TargetActions()
 local who=self.targetAtOpen
 local rows={}
 local function valid()
  local now=self:PlayerTarget()
  return who and now and now.guid==who.guid and now.name==who.name and self.open
   and not self:TradeActive() and not self.searchField and not self.bagLinks and self:GetText()=='' and not self.inviteReady
 end
 local function changed()
  self.targetAtOpen=nil;self:CloseTools()
  self:VoiceChannelNotice('Target changed. Reopen PadChat to check the name.')
 end
 if not valid() then return changed() end
 local function action(label,hint,run)
  local row=entry(label,function()
   if not self.tool or self.tool.items~=rows then return end
   if not valid() then return changed() end
   self:CloseTools();run()
  end)
  row.editHint=hint;rows[#rows+1]=row
 end
 action('Whisper','Write a private message to '..who.name..'.',function() self:ChooseRoute('WHISPER',who.name) end)
 action('Invite to group','Review the invite, then use Send.',function()
  if not self:ConfirmInviteTarget(who.name) then self:VoiceChannelNotice('Invite unavailable. Check your target.') end
 end)
 action('Link an item','Choose gear or a bag item for a whisper to '..who.name..'.',function()
  if self:ChooseRoute('WHISPER',who.name) then self:BagItemMenu() end
 end)
 action('Quick messages','Choose a saved phrase for a whisper to '..who.name..'.',function()
  if self:ChooseRoute('WHISPER',who.name) then self:QuickMenu(false) end
 end)
 self:Tools(who.name,rows)
end
function P:ReadWhispers(back)
 local route=self.displayRoute
 local lines=self.IncomingLines and self:IncomingLines(route)
 if not lines then self:VoiceChannelNotice('No recent whispers here.');return end
 local list={}
 for i,line in ipairs(lines) do
  local row=entry(i==1 and 'Latest' or i==2 and 'Previous' or 'Earlier',function() self:CloseTools() end)
  row.incoming=line
  row.editHint='Choose to return to your draft. Nothing is sent.'
  list[i]=row
 end
 self:Tools('Received this session',list,false,back)
end
function P:RememberTrader()
 self.lastTrader=nil
 local ok,name=pcall(person,'NPC')
 if ok and name then self.lastTrader={name=name} end
end
function P:LastTrader()
 local t=self.lastTrader
 if t and t.untilTime and t.untilTime>GetTime() and not self:TradeActive() then return t end
end
-- Native role and subgroup data are optional. Never drop a valid player
-- just because this client has no role information.
local function groupDetails(row,unit,index)
 if index and GetRaidRosterInfo then
  local _,_,group=GetRaidRosterInfo(index)
  if not (issecretvalue and issecretvalue(group)) and type(group)=='number' and group>=1 and group<=8 then
   row.subgroup='Group '..group
  end
 end
 if UnitGroupRolesAssigned then
  local role=UnitGroupRolesAssigned(unit)
  if not (issecretvalue and issecretvalue(role)) then
   row.role=({TANK='Tank',HEALER='Healer',DAMAGER='Damage'})[role]
  end
 end
end
function P:GroupChat(back)
 if not self.open or self.searchField or self:TradeActive() then return end
 if not IsInGroup() then self:CloseTools();self:VoiceChannelNotice('You have left the group.');return end
 local raid=IsInRaid()
 local list={}
 local function channel(label,kind)
  list[#list+1]=entry(label,function() self:ChooseRoute(kind) end)
 end
 if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then channel('Instance group','INSTANCE_CHAT') end
 if raid then channel('Raid','RAID') end
 channel(raid and 'Party (your subgroup)' or 'Party','PARTY')
 local first=#list+1
 local function member(unit,index)
  local name,guid=person(unit)
  if not name then return end
  local leader=UnitIsGroupLeader and UnitIsGroupLeader(unit)
  local row=entry((leader and 'Leader - ' or '')..name,function()
   local ok,now,id=pcall(person,unit)
   if not ok or now~=name or id~=guid or not IsInGroup() or (leader and not UnitIsGroupLeader(unit)) then
    self:VoiceChannelNotice('Group changed. Choose a player again.')
    return self:GroupChat(back)
   end
   self:ChooseRoute('WHISPER',name)
  end)
  row.person=true
  pcall(groupDetails,row,unit,raid and index)
  row.detail=table.concat({row.subgroup or row.role,row.subgroup and row.role or nil},'  /  ')
  table.insert(list,leader and first or #list+1,row)
 end
 local total=GetNumGroupMembers and GetNumGroupMembers() or 0
 for i=1,math.min(raid and 40 or 4,total-(raid and 0 or 1)) do pcall(member,(raid and 'raid' or 'party')..i,i) end
 self:Tools('Group chat',list,false,back)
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
  local clicked=self:RecentTell(60)
  if clicked then add('From chat - '..clicked,clicked,'WHISPER',function() return self:RecentTell(60)==clicked end) end
  local trader=self:LastTrader()
  if trader then add('Last trade - '..trader.name,trader.name,'WHISPER',function() return self:LastTrader()==trader end) end
  local ok,name,id,panel=pcall(selectedLeader)
  if ok and name then
   add('Group leader - '..name,name,'WHISPER',function()
    local valid,match=pcall(stillListed,panel,id,name,true)
    return valid and match
   end)
  elseif self:FinderVisible() then
   list[#list+1]=entry('Group leaders',function() self:LeaderWhisper() end)
  end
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
  local fullName=RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() and draft:match('^[%a\128-\255]+ [%a\128-\255]+$')
  if #draft<=64 and (fullName or draft:match('^[%a\128-\255]+%-?[%a\128-\255]*$')) then
   list[#list+1]=entry('Use typed name - '..draft,function()
    if self:GetText()==draft then self:ChooseRoute('WHISPER',draft,nil,true) end
   end)
  end
 elseif kind=='Battle.net' then
  return self:FriendWhispers(true,function() self:Wheel() end)
 end
 if kind=='Recent' then
  local saved=conversationRows(self,seen)
  for _,row in ipairs(saved) do list[#list+1]=row end
  for _,r in ipairs(self:VoiceReplyChoices()) do
   local check
   if r.replyType=='BN_WHISPER' then
    local who=self:FindBNetRecipient(r.target)
    if who then local id,g=who.id,who.generation;check=function() return self:BNetVoiceRoute(id,g) end end
   end
   if r.replyType~='BN_WHISPER' or check then add(r.label,r.target,r.replyType,check) end
  end
 end
 if kind=='Recent' and #list==0 then
  list[1]=entry('Choose a channel',function() self:Wheel() end)
  list[1].firstChat=true
 end
 self:Tools(kind,list,false,function() self:Wheel() end)
end
function P:Wheel(back)
 if self.searchField then return end
 local list={}
 for _,v in ipairs({{'Say','SAY'},{'Party','PARTY'},{'Guild','GUILD'},{'Raid','RAID'},{'Trade','CHANNEL'},{'Whisper'},{'Battle.net'},{'Recent'}}) do
  local label,kind=v[1],v[2]
  if kind=='PARTY' and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then label='Group' end
  list[#list+1]=entry(label,function()
   if label=='Group' then self:GroupChat(function() self:Wheel(back) end)
   elseif not kind then self:Recipients(label)
   elseif kind=='CHANNEL' then
    local id=self:QuickTradeChannel()
    if not id then self:VoiceChannelNotice('Trade is unavailable here.');return end
    self:ChooseRoute(kind,id)
   else self:ChooseRoute(kind) end
  end)
 end
 local _,count=conversationRows(self,{})
 if count>0 then
  list[#list].draftCount=count
  list[#list].wheelCaption='Recent ('..count..')'
 end
 self:Tools('Choose a destination',list,true,back)
end
function P:QuickMenu(save,parent)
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
  local function back() self:QuickMenu(false,parent) end
  entries[9]=entry('Recent messages',function() self:HistoryMenu(back) end)
  entries[10]=entry('Recent friends',function() self:FriendWhispers(false,back,true) end)
  entries[7]=entry('Save draft to a slot',function() self:QuickMenu(true,parent) end)
  entries[8]=entry('Restore defaults...',function()
   self:Tools('Replace all six saved phrases?',{entry('Keep phrases',function() self:QuickMenu(false,parent) end),entry('Restore defaults',function() self:Studio().quick={};self:QuickMenu(false,parent) end)})
  end)
 end
 self:Tools(save and 'Replace a slot with your current draft' or 'Quick messages',entries,false,save and function() self:QuickMenu(false,parent) end or parent,nil,nil,nil,not save and self.quickIndex or 1)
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
 elseif page=='clear' then
  title='Clear this draft?';back=open('more',8)
  local original=m.text
  add('Keep draft','Return without making changes.',back)
  add('Clear draft','Remove the text. You can still use Undo.',function()
   if m.text~=original then back();return end
   self:Edit('clear')
   if self.tool and self.tool.items==rows then self:ChatEditMenu(nil,3) end
  end,empty)
 else
  add('Fix word','Choose one word to replace.',function() self:FixWords(open(nil,1)) end,
   function() if not self:CanFixWords() then return empty() or 'Choose an ordinary chat message with words to correct.' end end)
  add('Done','Return to typing without sending.',function() self:CloseTools() end)
  command('Undo','undo','Take back your last edit.',function() if #m.back==0 then return 'No edits to undo.' end end)
  command('Redo','redo','Restore the edit you just undid.',function() if #m.forward==0 then return 'No edits to redo.' end end)
  add('Select & copy','Select text, copy, paste or jump to either end.',open('select'))
  add('More tools','Messages, channels, invites and settings.',open('more'))
  if self.IncomingLines and self:IncomingLines(self.displayRoute) then
   add('Messages','Review the last three incoming whispers here.',function() self:ReadWhispers(open(nil,7)) end)
  end
  if self:AddonShortcut() then
   add('Navigate','Use the D-pad to move. Circle / B goes back or closes supported windows.',function() self:StartAddonNavigation('Navigate') end)
  end
  if self:CanLaunchAddons() then
   local slot=#rows+1
   add('AddOns','Open an addon with the right stick.',function() self:AddonWheel(nil,1,open(nil,slot)) end)
  end
  if not index and not self:CanFixWords() then index=2 end
 end
 self:Tools(title,rows,false,back,nil,nil,nil,index)
end
function P:EditMenu()
 if not self.searchField then self:ChatEditMenu();return end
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
local function worn(slot)
 if not GetInventoryItemLink or type(slot)~='number' or slot<1 or slot>19 then return end
 local ok,link=pcall(GetInventoryItemLink,'player',slot)
 if not ok or secretItem(link) or type(link)~='string' or #link>255 or link:find('[%c]') then return end
 local body=link:match('^|c%x%x%x%x%x%x%x%x(.-)|r$') or link:match('^|cn[%w_]+:(.-)|r$') or link
 local label=body:match('^|Hitem:%d+[^|]*|h(%[[^|]+%])|h$')
 if label then return {label=label,link=link,equipped=slot} end
end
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
 local now=v.equipped and worn(v.equipped) or not v.equipped and bagSlot(v.bag,v.slot)
 return now and now.link==v.link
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
function P:RefreshBagDetails()
 local t=self.tool
 if not t or not self.open or t.title~='Link a bag item' and t.title~='Equipped gear' or InCombatLockdown() then return end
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
 local gear={}
 for _,slot in ipairs({16,17,18,1,2,3,5,6,7,8,9,10,11,12,13,14,15,4,19}) do
  local v=worn(slot)
  if v then
   local row=entry(v.label:sub(2,-2),function() self:CloseTools();self:AttachItem(v) end)
   row.bagItem=v;gear[#gear+1]=row
  end
 end
 if #gear>0 then
  table.insert(list,self.bagLinks and 2 or 1,entry('Equipped gear',function()
   self:Tools('Equipped gear',gear,false,function() self:CloseTools();self:BagItemMenu() end)
  end))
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


-- Auction shortcuts live on the PadChat keyboard. Read a snapshot only when
-- opening or refreshing a list. Never navigate or click Blizzard's widgets.
local function auctionVisible(frame)
 return frame and (not frame.IsForbidden or not frame:IsForbidden()) and frame.IsVisible and frame:IsVisible()
end
function P:AuctionBrowseBox()
 local a=AuctionHouseFrame
 if not self.auctionOpen or self.tvActionFailed or InCombatLockdown() or self:StudioModal()
  or not auctionVisible(a) or not auctionVisible(a.BrowseResultsFrame) then return end
 local b=a.SearchBar and a.SearchBar.SearchBox
 if b and not self:RestrictedField(b) and self:FindSearchField(b)==b then return b end
end
-- A deliberate shortcut from a visible sort heading goes straight to
-- the matching list. Leave native focus, sort order and search untouched.
local function headerResults(p,target,a,box)
 -- The fallback editor already jumps to its price-sorted results.
 if not target or not p:MarketAvailable() or p.padInactive or p.numberInputSuspended or p.auctionPaused
  or target.owner~=a.BrowseResultsFrame or target.sortOrder==nil
  or not target:IsVisible() or not target:IsEnabled() then return end
 local mark=p:RecoverBuyResults()
 if mark and p:ResultHeaderBox(mark)==box then return mark end
end
function P:AuctionShortcut()
 local a=AuctionHouseFrame
 if not self.auctionOpen or not auctionVisible(a) or self:StudioModal() or self:TradeActive() then return end
 -- A second panel can be selected while Buy is still visible. Respect a
 -- highlighted search box there, subject to the normal field checks.
 local target=self:AuctionArrow()
 if target then
  local seller=AuctionatorSellingFrame and AuctionatorSellingFrame.SaleItemFrame
  if auctionVisible(seller) then
   local n=self:NumberField(target)
   if n and n.saleID and n.owner==seller then return target end
   -- A disabled, hidden or stale price must never silently edit quantity.
   for _,key in ipairs({'Price','BidPrice'}) do
    local money=seller[key] and seller[key].MoneyInput
    if money and (target==money.GoldBox or target==money.SilverBox or target==money.CopperBox) then return end
   end
  end
  local page=ProfessionsFrame and ProfessionsFrame.CraftingPage
  local recipe=page and (target==page.MinimizedSearchBox or page.RecipeList and target==page.RecipeList.SearchBox)
  if (target==BagItemSearchBox or recipe) and not self:RestrictedField(target)
   and self:FindSearchField(target)==target then return target end
 end
 local box=self:AuctionBrowseBox()
 if box then
  local ok,mark=pcall(headerResults,self,target,a,box)
  return box,ok and mark or nil
 end
 -- Only the item's own quantity, never gold, bid or deposit fields.
 local buy=a.CommoditiesBuyFrame and a.CommoditiesBuyFrame.BuyDisplay
 local found
 local sale=AuctionatorSellingFrame and AuctionatorSellingFrame.SaleItemFrame
 if auctionVisible(sale) and sale.Quantity then
  local input=sale.Quantity.InputBox
  local n=input and self:NumberField(input)
  if n and n.saleID and n.owner==sale then found=input end
 end
 for _,owner in ipairs({buy or false,a.CommoditiesSellFrame or false,a.ItemSellFrame or false}) do
  if auctionVisible(owner) and owner.QuantityInput then
   local input=owner.QuantityInput.InputBox
   local n=input and self:NumberField(input)
   if n and n.owner==owner then
    if found then return end
    found=input
   end
  end
 end
 return found
end
-- Observe the current Buy search without touching Blizzard's cursor,
-- button groups, scripts or bindings. Expire across searches and visits.
-- Forever's Buy rows have their own lifetime. OnBrowseSearchStarted clears
-- this table, and UpdateBrowseResults fills it independently of our listener.
local function visibleRows(a)
 local browse=a and a.BrowseResultsFrame
 if not browse or not browse.searchStarted then return end
 local rows=browse.browseResults
 if not secretItem(rows) and type(rows)=='table' and not secretItem(rows[1]) and rows[1] then return rows end
end
local function auctionText(value)
 return not secretItem(value) and type(value)=='string' and #value>0 and #value<=220 and not P.InvalidDraft(value)
end
local function resultQuery(p)
 local a=AuctionHouseFrame
 local box=p:AuctionBrowseBox()
 if not box or a.isDisplayingFavorites then return end
 local text=box:GetText()
 if not auctionText(text) or not text:find('%S') or p:HasVoiceRecord(text) then return end
 local shown=visibleRows(a)
 if shown and shown==p.expiredResults then return end
 local ok,context=pcall(function() return a:GetBrowseSearchContext() end)
 if ok and not secretItem(context) and a.activeSearches then
  local query=a.activeSearches[context]
  if not secretItem(query) and type(query)=='table' and type(query[2])=='string' then
   if query==p.marketReplaced or not auctionText(query[2]) or query[2]:lower()~=text:lower() then return end
   return query,shown
  end
 end
 -- Some sessions expose the populated list but not the private query table.
 -- Use the actual row table as an identity, never the item name as an ID.
 return shown,shown
end
function P:RecoverBuyResults()
 local ok,query,shown=pcall(resultQuery,self)
 if not ok or not shown or not query then return end
 local mark=self.resultArrival
 if mark and mark.visit==self.auctionVisit and mark.query==query and mark.shown==shown then return mark end
 self.resultArrival={visit=self.auctionVisit,query=query,shown=shown}
 return self.resultArrival
end
function P:ResultHeaderBox(mark)
 if mark~=self.resultArrival or mark.visit~=self.auctionVisit or resultQuery(self)~=mark.query then return end
 local a=AuctionHouseFrame
 local b=self:AuctionBrowseBox()
 local focus=GetCurrentKeyBoardFocus()
 if not b or focus and focus~=b or not self:AuctionPanelMatches(b) then return end
 local shown=a.BrowseResultsFrame.browseResults
 if secretItem(shown) or type(shown)~='table' or not shown[1] then return end
 return b
end
function P:NoteAuctionResults()
 local query=resultQuery(self)
 if query then self.resultArrival={visit=self.auctionVisit,query=query} end
end
function P:HasAuctionResults()
 local f=self.searchField
 if not f or not f.auction or f.house~=AuctionHouseFrame or self:GetText()~=f.original or not self:SearchFieldReady() then return false end
 local mark=self:RecoverBuyResults() or self.resultArrival
 if not mark or mark.visit~=self.auctionVisit then return false end
 if mark.shown and visibleRows(f.house)~=mark.shown then return false end
 local ok,query=pcall(resultQuery,self)
 return ok and query~=nil and query==mark.query
end
local recentSearches={}
local materials={}
-- Offer names already seen by this character or in the current window.
-- Never query the auction service, inspect bags or change a field while typing.
local function itemKey(text)
 -- Fold ASCII only. Locale-sensitive punctuation can split UTF-8.
 return (text:gsub('[A-Z]',string.lower):gsub('[%z\1-\47\58-\64\91-\96\123-\127]',''))
end
local function nearby(a,b)
 -- Conservative Latin spelling hints. Never split a UTF-8 character.
 if #a<5 or #b<5 or math.abs(#a-#b)>1 or a:byte(1)~=b:byte(1)
  or a:find('[^a-z]') or b:find('[^a-z]') then return false end
 if #a>#b then a,b=b,a end
 local i=1
 while i<=#a and a:byte(i)==b:byte(i) do i=i+1 end
 if #a<#b then return a:sub(i)==b:sub(i+1) end
 return a:sub(i+1)==b:sub(i+1) or
  (a:byte(i)==b:byte(i+1) and b:byte(i)==a:byte(i+1) and a:sub(i+2)==b:sub(i+2))
end
local function rememberNames(f,rows,source)
 local names={}
 if source=='Shopping List' then f.materialIDs={} end
 for _,row in ipairs(rows) do
  if #names>=64 then break end
  if (source~='Shopping List' or row.item and not row.orderRecord)
   and auctionText(row.label) and row.label~='Loading item...' then
   names[#names+1]=row.label
   if source=='Shopping List' then
    -- Ambiguous names can still be edited. Do not infer an item ID.
    if f.materialIDs[row.label]~=nil then f.materialIDs[row.label]=false
    else f.materialIDs[row.label]=row.item end
   end
  end
 end
 f.knownNames=f.knownNames or {}
 f.knownNames[source]=names
 f.matchCache=nil
end
function P:AuctionMatches(text)
 local f=self.searchField
 if not f or not f.auction or not auctionText(text) or text:match('^%s*/') or self:HasVoiceRecord(text) then return {} end
 local q=itemKey(text)
 if #q<2 then return {} end
 local cache=f.matchCache
 if cache and cache.text==text then return cache.rows end
 local rows,seen={},{}
 local known=f.knownNames or {}
 local function collect(names,source)
  for i,name in ipairs(names or {}) do
   if i>64 then break end
   if auctionText(name) and not name:match('^%s*/') and not self:HasVoiceRecord(name) and self.model:Accepts(name) then
    local raw=name:lower()
    if not seen[raw] and raw~=text:lower() then
     seen[raw]=true
     local k=itemKey(name)
     local score=k==q and 1 or k:sub(1,#q)==q and 2 or nearby(q,k) and 3
     if score then rows[#rows+1]={label=name,source=source,rank=score,index=#rows+1} end
    end
   end
  end
 end
 collect(known['Shopping List'],'Shopping List')
 collect(self:SearchPins(),'Pinned')
 collect(materials,'Recipes')
 collect(known.Bags,'Bags')
 collect(known.Results,'Results')
 collect(recentSearches,'Recent')
 table.sort(rows,function(a,b) return a.rank<b.rank or a.rank==b.rank and a.index<b.index end)
 for i=#rows,6,-1 do rows[i]=nil end
 f.matchCache={text=text,rows=rows}
 return rows
end
function P:AuctionPrediction(text)
 local rows=self:AuctionMatches(text)
 return rows[1] and rows[1].label,#rows
end
function P:ChooseAuctionName(field,original,name)
 if not self.open or not field or self.searchField~=field or not field.auction or self.voiceCapture or self.order
  or self.tvActionFailed or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady()
  or self:GetText()~=original then return end
 for _,v in ipairs(self:AuctionMatches(original)) do
  if v.label==name then
   local m=self.model
   if not m:Replace(name,0,#original) then return end
   m.pair=nil;m.stickBlocked=true;m.navX=nil
   -- Finish may disappear. Keep focus away from the adjacent Chat action.
   m.row=1;m.col=1
   if self.tool then self:CloseTools() else self:Refresh() end
   return true
  end
 end
end
function P:ShowAuctionMatches()
 local f,original=self.searchField,self:GetText()
 if not f or not f.auction or not self.open or self.tool or self.voiceCapture or self.order
  or self.tvActionFailed or InCombatLockdown() or not self:SearchFieldReady() or self:StudioModal() then return end
 local entries={}
 for _,v in ipairs(self:AuctionMatches(original)) do
  local name=v.label
  local material=v.source=='Shopping List' and f.materialIDs and f.materialIDs[name]
  entries[#entries+1]={label=name,price=v.source,material=material,run=function()
   if self.tool and self.tool.items==entries then self:ChooseAuctionName(f,original,name) end
  end}
  self:DecorateSearch(entries[#entries])
 end
 if not entries[1] then return end
 f.positions=f.positions or {}
 self:Tools('Item matches',entries,false,nil,'ahMatches')
end
function P:RememberAuctionSearch(text)
 if self.searchField then self.searchField.matchCache=nil end
 if not auctionText(text) or not text:find('%S') then return end
 for i,v in ipairs(recentSearches) do if v==text then table.remove(recentSearches,i);break end end
 table.insert(recentSearches,1,text);recentSearches[13]=nil
end
local function validAmount(v)
 return not secretItem(v) and type(v)=='number' and v>=0 and v<1e15 and v%1==0
end
local function priceText(n)
 return coins(n,' ')
end
-- Only on an explicit result selection, resolve a fresh copy of the exact
-- browse row. Never simulate a widget click or enter a quantity or price.
local function keyStamp(key)
 if type(key)~='table' or not validAmount(key.itemID) or key.itemID==0 then return end
 local parts={}
 for _,k in ipairs({'itemID','itemLevel','itemSuffix','battlePetSpeciesID'}) do
  local v=key[k]
  if secretItem(v) or v~=nil and not validAmount(v) then return end
  parts[#parts+1]=tostring(v or 0)
 end
 return table.concat(parts,':')
end
local function freshListing(choice)
 local rows=C_AuctionHouse.GetBrowseResults()
 if secretItem(rows) or type(rows)~='table' then return end
 local current=rows[choice.order]
 if secretItem(current) or type(current)~='table' or secretItem(current.itemKey)
  or keyStamp(current.itemKey)~=choice.stamp or not validAmount(current.minPrice)
  or current.minPrice~=choice.minimum or not validAmount(current.totalQuantity)
  or current.totalQuantity<1 or current.totalQuantity~=choice.quantity then return end
 local info=C_AuctionHouse.GetItemKeyInfo(current.itemKey)
 if not secretItem(info) and info and auctionText(info.itemName) and info.itemName==choice.label then return current end
end
-- Own the tab, keyboard and result selection. Never append to Blizzard's
-- Tabs array, redirect a native handler or submit the game's SearchBox.
function P:MarketSupported()
 return self.auctionOpen and not self.auctionPaused and not self.tvActionFailed
  and C_AuctionHouse and type(C_AuctionHouse.SendBrowseQuery)=='function'
  and type(C_AuctionHouse.GetBrowseResults)=='function' and type(C_AuctionHouse.GetItemKeyInfo)=='function'
  and Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price~=nil
  and AuctionHouseFrameDisplayMode and AuctionHouseFrame
  and AuctionHouseFrameDisplayMode.Buy~=nil
end
function P:MarketAvailable()
 return self:MarketSupported() and AuctionHouseFrame.displayMode==AuctionHouseFrameDisplayMode.Buy
end
function P:OpenMarketSearch(box)
 if not box or self.open or not self:MarketAvailable() or self:AuctionBrowseBox()~=box
  or self:AuctionReturning() or not self:AuctionPanelMatches(box) then return end
 self:Open(box,true)
 if self.open and self.searchField and self.searchField.box==box and self.searchField.auction
  and not self.searchField.market then self:ToggleMarket() end
end
function P:ToggleMarket()
 local f=self.searchField
 if not self.open or not f or not f.auction or not self.browseKeys or not self:SearchFieldReady()
  or not self:MarketAvailable() or self.voiceCapture or self:StudioModal() then return end
 f.market=not f.market
 f.fromHeading=nil;f.job=nil;f.resultJump=nil;f.resultRows=nil
 self.model.row=1;self.model.col=1;self.model.navX=nil
 self:CloseTools()
end
local function marketOK(p,f)
 return f and f.market and f.auction and p.open and p.browseKeys and p:MarketAvailable()
  and p:SearchFieldReady() and not p:StudioModal() and not p.voiceCapture
  and f.house==AuctionHouseFrame and f.pageMode==AuctionHouseFrameDisplayMode.Buy
end
-- Queries share one result stream with other addons. Only show a row that
-- matches the requested item ID or text. Revalidate again on selection.
local function matches(job,key,name)
 if not job or not job.received or not auctionText(name) or not key or secretItem(key) then return false end
 if job.id then return not secretItem(key.itemID) and key.itemID==job.id end
 return name:lower():find(job.text:lower(),1,true)~=nil
end
function P:RequestMarket(text,id,required)
 local f=self.searchField
 if f and f.recipeEdit then return end
 if not marketOK(self,f) then return end
 if not auctionText(text) or not text:find('%S') or self:HasVoiceRecord(text) or not self.model:Accepts(text)
  or id and (not validAmount(id) or id==0) then
  self:VoiceChannelNotice('Choose an ingredient or enter an item name.');return
 end
 local now=GetTime()
 local api=C_AuctionHouse
 local ok,ready=true,true
 if api.IsThrottledMessageSystemReady then ok,ready=pcall(api.IsThrottledMessageSystemReady) end
 if not ok or not ready or now<(self.marketCooldown or 0) or f.job and f.job.waiting and now<f.job.deadline then
  self:VoiceChannelNotice('Auction House busy. Wait a moment and try again.');return
 end
 text=text:match('^%s*(.-)%s*$')
 local source=self.tool
 local restore
 if source and source.auction=='ahResults' then
  if not source.empty and source.job==f.job and f.job and f.job.text==text and f.job.id==id then
   restore=source.items[source.index].stamp
  end
  source=f.job and f.job.source
 end
 local job={text=text,id=id,required=required,waiting=true,deadline=now+8,source=source,restoreStamp=restore}
 if source and (source.auction=='ahSell' or source.auction=='ahActive') then
  job.comparison=source.items[source.index]
 end
 if source and source.book and required and id then
  local row=source.items[source.index]
  if not row or row.item~=id or row.qty~=required or not validAmount(row.bags) then return end
  job.recipeName=source.book.items[source.book.row].name
 end
 if id and f.estimates then f.estimates[id]=nil end
 self.marketCooldown=now+.7
 f.job=job;f.positions=f.positions or {};f.positions.ahResults=1
 self:CloseTools();self:SetText(text)
 if self.searchField~=f or not marketOK(self,f) or f.job~=job then return end
 -- One query per confirmation. Never retry on a timer or a throttle event.
 local issued,value=pcall(api.SendBrowseQuery,{searchString=text,filters={},itemClassFilters={},
  sorts={{sortOrder=Enum.AuctionHouseSortOrder.Price,reverseSort=false}}})
 if self.searchField~=f or not marketOK(self,f) or f.job~=job then return end
 if not issued or value==false then
  f.job=nil;self:VoiceChannelNotice('Search unavailable. Try again or choose WoW.');return
 end
 -- The shared result stream may replace rows without replacing WoW's
 -- previous search descriptor. Do not pair those rows with its old text.
 self.resultArrival=nil
 local a=f.house
 local had,old=pcall(function() return a.activeSearches[a:GetBrowseSearchContext()] end)
 if had and not secretItem(old) then self.marketReplaced=old end
 self:RememberAuctionSearch(text)
 self:AuctionList('ahResults')
 return true
end
function P:ShoppingProgress(t)
 local f=self.searchField
 local priced,total,missing,ordered=0,0,0,0
 local now=GetTime()
 t.nextExpiry=nil;t.budget=nil
 for _,row in ipairs(t.items) do
  if row.orderRecord then ordered=ordered+1
  elseif row.item then
   missing=missing+1
   local p=f.estimates and f.estimates[row.item]
   if p and p.expires>now and row.missing and row.missing<=p.available and validAmount(total+row.missing*p.unit) then
    priced=priced+1;total=total+row.missing*p.unit
    t.nextExpiry=math.min(t.nextExpiry or p.expires,p.expires)
   end
  end
 end
 local progress=(t.stocked or 0)..' / '..(t.kinds or 0)..' materials stocked'
 if ordered>0 then
  progress=progress..'     '..ordered..' submitted'
  if missing==0 then return progress..'     Check mail and order status.' end
 end
 if priced>0 then
  local ok,money=pcall(GetMoney)
  if ok and validAmount(money) then
   local balance=money-total
   if balance<0 then t.budget='Short by at least '..priceText(-balance)
   elseif priced==missing and not t.notice and not t.incomplete then
    t.budget='Up to '..priceText(balance)..' left'
   else t.budget='Wallet '..priceText(money) end
  end
  local label=priced<missing and 'Partial estimate from ' or 'Estimate from '
  return progress..'     '..label..priceText(total)..'  ('..priced..'/'..missing..' priced)'
 end
 return progress..(f.market and missing>0 and '     Search prices to build an estimate.' or '')
end
function P:HighlightMissing(f,id)
 local list=self.tool
 if self.searchField~=f or not list or list.auction~='ahList' then return end
 for i,row in ipairs(list.items) do
  if row.item==id and row.missing and row.missing>0 and not row.orderRecord then
   list.index=i;list.review=nil;f.positions.ahList=i;self:DrawTools();return
  end
 end
 list.notice='Your list changed. Check what you still need.'
 list.review=true
 self:DrawTools()
end
function P:MarketBack(f,job,nextID)
 self:CloseTools()
 if self.searchField~=f or not marketOK(self,f) or not job or not job.source then return end
 local t=job.source
 if t.auction=='ahActive' or t.auction=='ahSell' then
  self:AuctionReport(t.auction,t.index,job.comparison)
 elseif t.book then
  self.tool=t;self:LoadBookSelection(t,true)
 elseif t.auction=='ahList' then
  self:ShoppingList(nil,t)
  if nextID then self:HighlightMissing(f,nextID) end
 elseif t.auction then
  self:AuctionList(t.auction,t)
 end
end
-- Read geometry and artwork only. No controller-discovery parent, template,
-- binding group or anchor relationship with a Blizzard window.
local function marketAnchor(a)
 local last,right
 local function consider(b)
  if not b or b==P.marketTab or not b.GetRight or b.IsForbidden and b:IsForbidden() or not b:IsShown() then return end
  local x=b:GetRight()
  if x and (not right or x>right) then last,right=b,x end
 end
 for _,b in ipairs(a.Tabs or {}) do consider(b) end
 consider(a.AuctionsTab)
 consider(WaylaidHelperAHTab)
 consider(OneForAllAHTab)
 local lib=LibStub and LibStub('LibAHTab-1-0',true)
 local state=lib and lib.internalState
 for _,b in ipairs(state and state.Tabs or {}) do consider(b) end
 return last
end
local function tabPosition(p)
 local a=AuctionHouseFrame
 if not p:MarketAvailable() or not auctionVisible(a) or InCombatLockdown() or p.open
  or p:AuctionReturning() or p:TradeActive() or p:StudioModal() or p.options and p.options:IsShown() then return end
 local last=marketAnchor(a)
 if not last or not last.GetTop or not last:GetTop() then return end
 local scale=last:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local native=a.SellTab or a.AuctionsTab or a.Tabs and a.Tabs[2]
 if native and native.IsForbidden and native:IsForbidden() then native=nil end
 local s=native and native.GetEffectiveScale and native:GetEffectiveScale()/UIParent:GetEffectiveScale() or scale
 local h=native and native.GetHeight and native:GetHeight()
 local height=math.floor((h and h>=24 and h<=56 and h or 31)*s+.5)
 local width=math.floor(94*s+.5)
 local x,y=last:GetRight()*scale+3,last:GetTop()*scale
 if x+width+1>UIParent:GetWidth() then x,y=a:GetLeft()*a:GetEffectiveScale()/UIParent:GetEffectiveScale()+8,y-height-5 end
 if y>=height+1 and x>=0 and x+width<=UIParent:GetWidth() then return math.floor(x),math.floor(y),width,height,native end
end
-- Reuse the Buy page's idle Sell tab art when exposed by the client.
-- The three textures are ours. Never reparent or rescript an AH control.
local function tabArt(tab,native,w,h)
 if not native then return false end
 local parts={native.Left or native.LeftActive,native.Middle or native.MiddleActive,native.Right or native.RightActive}
 local cap=math.floor(w*.23)
 for i=1,3 do
  local src=parts[i]
  if not src or src.IsShown and not src:IsShown() then return false end
  local dst=tab.slices[i]
  local atlas=src.GetAtlas and src:GetAtlas()
  if atlas and dst.SetAtlas then dst:SetAtlas(atlas,false)
  elseif src.GetTexture and src:GetTexture() and src.GetTexCoord and dst.SetTexCoord then
   dst:SetTexture(src:GetTexture());dst:SetTexCoord(src:GetTexCoord())
  else return false end
  dst:ClearAllPoints()
  dst:SetPoint('TOPLEFT',i==1 and 0 or i==2 and cap or w-cap,0)
  dst:SetSize(i==2 and w-2*cap or cap,h)
 end
 return true
end
local function sizeMarketTab(tab,w,h,native)
 tab:SetSize(w,h)
 local ok,matched=pcall(tabArt,tab,native,w,h)
 local styled=ok and matched
 for _,slice in ipairs(tab.slices) do if styled then slice:Show() else slice:Hide() end end
 for _,part in ipairs(tab.trim) do if styled then part:Hide() else part:Show() end end
 tab.caption:SetSize(w,h)
 tab.caption:SetFont('Fonts\\FRIZQT__.TTF',math.max(10,math.floor(w*14/94+.5)),'OUTLINE')
 tab.native,tab.tabWidth,tab.tabHeight,tab.matched=native,w,h,styled
end
function P:UpdateMarketTab()
 local x,y,w,h,native=tabPosition(self)
 local tab=self.marketTab
 if not x then if tab and tab:IsShown() then tab:Hide() end;return end
 if not tab then
  tab=self.NewFrame('Button',nil,UIParent);tab:Hide()
  tab:SetFrameStrata('HIGH')
  tab.slices={};tab.trim={}
  for i=1,3 do tab.slices[i]=tab:CreateTexture(nil,'BACKGROUND') end
  local function layer(x,y,r,g,b)
   local part=tab:CreateTexture(nil,'BACKGROUND',nil,#tab.trim)
   part:SetPoint('TOPLEFT',x,0);part:SetPoint('BOTTOMRIGHT',-x,y)
   part:SetColorTexture(r,g,b,1);tab.trim[#tab.trim+1]=part
  end
  layer(4,0,.13,.08,.04);layer(1,3,.13,.08,.04)
  layer(5,1,.63,.46,.24);layer(2,4,.63,.46,.24)
  layer(6,3,.19,.12,.08);layer(4,5,.19,.12,.08)
  local label=toolText(tab,0,0,w,h,14,'CENTER');label:SetText('Market');label:SetTextColor(1,.82,0)
  tab.caption=label
  tab:SetHighlightTexture('Interface\\Buttons\\UI-Panel-Button-Highlight')
  tab:SetScript('OnClick',function()
   if not tabPosition(self) then return end
   self:NoteInput(false)
   local box=self:AuctionBrowseBox()
   local focus=GetCurrentKeyBoardFocus()
   if not box or focus and focus~=box or not self:AuctionPanelMatches(box) then return end
   self:OpenMarketSearch(box)
  end)
  self.marketTab=tab
 end
 if tab.tabWidth~=w or tab.tabHeight~=h or tab.native~=native or not tab:IsShown() then sizeMarketTab(tab,w,h,native) end
 if x~=tab.x or y~=tab.y then
  tab:ClearAllPoints();tab:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',x,y);tab.x=x;tab.y=y
 end
 if not tab:IsShown() then tab:Show() end
end
function P:PollMarket(dt)
 self:PollRecipeRank()
 self:PollRecipePrices()
 if self.order then self:PollOrder() end
 local f=self.searchField
 local job=f and f.market and f.job
 if job and job.waiting and (job.updated or job.failed or GetTime()>=job.deadline) then
  job.waiting=false;job.received=job.updated and not job.failed
  if self.tool and self.tool.auction=='ahResults' and marketOK(self,f) then self:AuctionList('ahResults') end
 end
 self.marketElapsed=(self.marketElapsed or 0)+dt
 if self.marketElapsed<.2 then return end
 self.marketElapsed=0
 local t=self.tool
 if t and t.auction=='ahList' and t.nextExpiry and GetTime()>=t.nextExpiry then
  t.nextExpiry=nil
  if f and self:SearchFieldReady() and not InCombatLockdown() then self:DrawTools() end
 end
 if job and job.names then
  job.names=nil
  -- Never reorder populated rows under a held button.
  if self.tool and self.tool.auction=='ahResults' and self.tool.empty and marketOK(self,f) then self:AuctionList('ahResults') end
 end
 if self.auctionOpen or self.marketTab and self.marketTab:IsShown() then
  local ok,err=pcall(self.UpdateMarketTab,self)
  if not ok then
   if self.marketTab then self.marketTab:Hide() end
   if not self.marketTabWarning then
    self.marketTabWarning=true
    self:Print('Market tab unavailable. Use Market on the Buy keyboard. '..tostring(err):sub(1,140))
   end
  end
 end
end
-- Only a completed Buy search offers the item detail view.
-- Never move the native cursor, invoke button scripts or accept a transaction.
local function listingPanel(p,f)
 local a=f.house
 if not a or a~=AuctionHouseFrame or not f.resultJump or not p.auctionOpen or p.auctionPaused
  or f.auctionVisit~=p.auctionVisit or p:TradeActive() or p.tvActionFailed or InCombatLockdown()
  or f.market and (f.job~=f.resultJump or not f.job.received)
  or not f.market and (not p.resultArrival or p.resultArrival.query~=f.resultJump or resultQuery(p)~=f.resultJump)
  or f.resultRows and (p.resultArrival.shown~=f.resultRows or visibleRows(a)~=f.resultRows)
  or not p:AuctionPanelMatches(f.box,f.panel) or not AuctionHouseFrameDisplayMode
  or a.displayMode~=AuctionHouseFrameDisplayMode.Buy or a.displayMode~=f.pageMode
  or a.IsProtected and a:IsProtected() or not AuctionHouseFrameMixin
  or type(a.SelectBrowseResult)~='function' or a.SelectBrowseResult~=AuctionHouseFrameMixin.SelectBrowseResult
  or not issecurevariable or not issecurevariable(AuctionHouseFrameMixin,'SelectBrowseResult') then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and focus~=f.box then return end
 return a
end
local function viewRow(p,f,choice)
 local a=listingPanel(p,f)
 if not a or not choice.stamp then return end
 local row=freshListing(choice)
 if not row or f.market and not matches(f.job,row.itemKey,choice.label) then return end
 local info=C_AuctionHouse.GetItemKeyInfo(row.itemKey)
 if secretItem(info) or not info or secretItem(info.isCommodity) or type(info.isCommodity)~='boolean' then return end
 return a,row
end
function P:ViewAuctionListing(t)
 local f=self.searchField
 if self.tool~=t or not self.browseKeys or not f then return end
 if not (f.market and marketOK(self,f) and t.job==f.job or not f.market and self:HasAuctionResults()) then
  self:CloseTools();self:VoiceChannelNotice('Search changed. Reopen Results before choosing.');return
 end
 local choice=t.items[t.index]
 local ok,a,row=pcall(viewRow,self,f,choice)
 if not ok or not row then
  t.notice='Listing changed or unavailable. Refresh before choosing.';self:DrawTools();return
 end
 self:Close()
 -- Hide callbacks can swap the item, close the auction or start a new visit.
 if self.open or self.browseKeys or self.searchField then return end
 local valid,panel,current=pcall(viewRow,self,f,choice)
 if not valid or panel~=a or not current or self.open or self.browseKeys or self.searchField then return end
 self:TraceAuctionField('view-native')
 local shown=pcall(panel.SelectBrowseResult,panel,current)
 if not shown then self:VoiceChannelNotice('Item view unavailable. Refresh Results and try again.') end
end
-- The commodity quote belongs to the whole client. Never reuse a quote
-- after another buyer starts one, after a UI handoff, or after a timeout.
do
 local ours,watching
 local function needed(job)
  if not job or not validAmount(job.id) or job.id<1 or not validAmount(job.required) or job.required<1 then return end
  local ok,n=pcall(C_Item and C_Item.GetItemCount or GetItemCount,job.id,false,false,false,false)
  if ok and validAmount(n) then
   local available,bank,mail,_,age=P:Supply(job.id,n,job.required,0,false)
   job.stock=(bank>0 or mail>0) and ('Bags '..n..'    Bank '..bank..(age and ' ('..age..')' or '')..'    Mail '..mail) or nil
   return math.max(0,job.required-available)
  end
 end
 function P:OrderQuantity(job,row)
  local api=C_AuctionHouse
  if not row or not row.commodity or not job or not job.required or not api or not hooksecurefunc
   or not api.StartCommoditiesPurchase or not api.ConfirmCommoditiesPurchase or not api.CancelCommoditiesPurchase
   or not GetMoney or self.orderDisabled or self.ordered and self.ordered[job.id] then return end
  local q=needed(job)
  if q and q>0 and q<=row.quantity and q<2147483648 then return q end
 end
 local function valid(p,o)
  local f=p.searchField
  return p.order==o and p.tool and p.tool.order==o and f==o.field and marketOK(p,f)
   and (not GetCurrentKeyBoardFocus() or GetCurrentKeyBoardFocus()==f.box) and f.job==o.job and f.auctionVisit==p.auctionVisit
   and not o.foreign and not p.orderDisabled and needed(o.job)==o.qty
 end
 local function release(o)
  if not o.owns or o.foreign then return end
  o.owns=false
  pcall(C_AuctionHouse.CancelCommoditiesPurchase)
 end
 function P:EndOrder()
  local o=self.order
  self.order=nil
  if o then release(o) end
 end
 local function display(p,o,state,message)
  if p.order~=o or not p.tool or p.tool.order~=o then return end
  o.state=state;o.message=message
  local t=p.tool
  t.index=1;t.items={{label=state=='pending' and 'Waiting for purchase...' or o.job.recipeName and 'Back to ingredients' or 'Back to results'}}
  if state=='ready' then
   t.items[2]={label='Buy '..o.qty..' x '..o.name,price=priceText(o.total)}
  end
  p.repeatAction=nil;p:DrawTools()
 end
 local function fail(p,o,message)
  release(o);display(p,o,'stop',message)
 end
 local function canPay(total)
  local ok,gold=pcall(GetMoney)
  return ok and validAmount(gold) and validAmount(total) and total>0 and gold>=total
 end
 local function timeLeft(o)
  local left=o.deadline-GetTime()
  if (o.state=='ready' or o.checking) and C_AuctionHouse.GetQuoteDurationRemaining then
   local ok,v=pcall(C_AuctionHouse.GetQuoteDurationRemaining)
   if not ok or secretItem(v) or type(v)~='number' or not (v>.25) then return 0 end
   left=math.min(left,v-.25)
  end
  return left
 end
 local function quoteClock(panel,seconds)
  local n=math.ceil(seconds)
  if panel.seconds==n then return end
  panel.seconds=n
  panel.timer:SetText('Price valid for '..n..'s')
  if n<=3 then panel.timer:SetTextColor(1,.64,.41) else panel.timer:SetTextColor(.82,.89,1) end
 end
 function P:OrderHints(t,ps)
  local o=self.order
  if not o then return end
  local ready=o.state=='ready'
  local pending=o.state=='pending'
  self.toolHeader:Hide()
  self.channel:SetText(ready and 'Auction House  /  Review' or 'Auction House  /  Order')
  marketSummary(self,o.art,o.name,o.job.stock or 'Required  '..o.job.required..'       In bags  '..(o.job.required-o.qty),
   ready and 'To buy' or 'Quantity',tostring(o.qty))
  local panel=self.quotePanel
  if not panel then
   panel=self.NewFrame('Frame',nil,self.frame);self.quotePanel=panel
   panel:SetPoint('TOPLEFT',70,-170);panel:SetSize(640,133)
   panel.title=toolText(panel,0,0,640,26,17,'CENTER')
   panel.title:SetTextColor(.89,.92,1)
   panel.total=toolText(panel,0,27,640,48,32,'CENTER')
   panel.total:SetTextColor(1,.84,.41)
   panel.note=toolText(panel,0,76,640,29,17,'CENTER')
   panel.note:SetTextColor(1,.70,.45)
   panel.timer=toolText(panel,0,106,640,26,16,'CENTER')
   panel.message=toolText(panel,0,28,640,94,20,'CENTER')
   panel.message:SetTextColor(1,.89,.65)
  end
  panel:Show()
  panel.title:SetText(ready and 'Order total' or pending and 'Purchase pending' or o.state=='done' and 'Order complete' or o.state=='pricing' and 'Price check' or 'Check your order')
  panel.total:SetText(ready and coins(o.total,' ',22) or '')
  local extra=ready and o.total-o.minimum*o.qty
  panel.note:SetText(extra and extra>0 and (priceText(extra)..' above the lowest price × '..o.qty)
   or ready and self:PriceContext(o.job.id,math.floor(o.total/o.qty+.5)) or '')
  panel.message:SetText(ready and '' or o.message)
  if ready then quoteClock(panel,math.max(0,timeLeft(o)))
  else panel.seconds=nil;panel.timer:SetText('') end
  local select=self:PadGlyph('PAD1',ps and 'Cross' or 'A')
  local back=self:PadGlyph('PAD2',ps and 'Circle' or 'B')
  self.hint:SetText(ready and (t.index==2 and t.armBuy and select..'   Confirm purchase' or 'D-pad Down   Select Buy') or '')
  if o.job.recipeName then
   self.channel:SetText('Market  /  '..short(o.job.recipeName,30))
  end
  if o.state=='done' and o.job.source and o.job.source.auction=='ahList' and not o.foreign then
   local row=nextMaterial(self,t)
   self.hint:SetText((ps and 'R1' or 'RB')..(row and '   Next material    '..short(row.label,32) or '   Shopping List'))
  end
  self.hint2:SetText(pending and 'Wait for WoW before trying again.' or back..(o.job.recipeName and '   Back to ingredients' or '   Back to results'))
  self.keyboardHint:SetText(ready and 'Confirming spends gold. Collect your items from the mailbox.' or '')
 end
 function P:CheckPlanPrice(t)
  local f=self.searchField
  local row=t.items[t.index]
  local job=t.job
  if not job or not job.required or not row.commodity then return end
  if self.ordered and self.ordered[job.id] then
   t.notice='Already submitted this visit. Check your mail before buying more.';self:DrawTools();return true
  end
  local qty=self:OrderQuantity(job,row)
  if not qty then
   if needed(job)==0 then t.notice='Already covered. Check bags, bank and mail.';self:DrawTools();return true end
   -- Never turn a press labelled Check total into a native UI handoff
   -- if the bag count changed or the quote system became unavailable.
   if t.need then t.notice='Quantity unavailable. Refresh before choosing.';self:DrawTools();return true end
   return
  end
  if not marketOK(self,f) or f.job~=job or self.order then return true end
  if GetCurrentKeyBoardFocus() and GetCurrentKeyBoardFocus()~=f.box then return true end
  local ok,item=pcall(freshListing,row)
  local infoOK,info=pcall(function() return C_AuctionHouse.GetItemKeyInfo(item.itemKey) end)
  if not ok or not item or not infoOK or secretItem(info) or not info or secretItem(info.isCommodity)
   or info.isCommodity~=true or item.itemKey.itemID~=job.id or t.need~=qty then
   t.notice='Price or quantity changed. Refresh before choosing.';self:DrawTools();return true
  end
  local api=C_AuctionHouse
  if api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then
   t.notice='Auction House busy. Try again shortly.';self:DrawTools();return true
  end
  if not watching then
   watching=pcall(hooksecurefunc,api,'StartCommoditiesPurchase',function()
    local active=P.order
    if active and active~=ours then active.foreign=true;active.owns=false end
   end)
   if not watching then self.orderDisabled=true;return end
  end
  local o={job=job,field=f,name=row.label,art=row.result,qty=qty,minimum=row.minimum,state='pricing',deadline=GetTime()+6,
   message='Checking the total for your missing materials...'}
  self.order=o
  self:Tools('Planned materials',{{label='Cancel price check'}},false,nil,'ahOrder')
  if not self.tool or self.tool.auction~='ahOrder' then self:EndOrder();return true end
  self.tool.order=o
  if not valid(self,o) then self:EndOrder();self:CloseTools();return true end
  self:TraceAuctionField('plan-quote')
  ours=o;o.owns=true
  local sent,value=pcall(api.StartCommoditiesPurchase,job.id,qty)
  ours=nil
  if not sent or value==false then o.owns=false;fail(self,o,'Could not request a price. Try again later.') end
  return true
 end
 function P:OrderEvent(event,unit,total)
  local o=self.order
  if not o then return end
  if event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='GAME_PAD_DISCONNECTED'
   or event=='PLAYER_REGEN_DISABLED' or event=='TRADE_SHOW' or event=='AUCTION_HOUSE_CLOSED' then
   if (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and not secretItem(unit) and unit==self.name then self.orderDisabled=true end
   o.foreign=true;return
  end
  if o.checking and (event=='COMMODITY_PRICE_UPDATED' or event=='COMMODITY_PRICE_UNAVAILABLE'
   or event=='COMMODITY_PURCHASE_SUCCEEDED' or event=='COMMODITY_PURCHASE_FAILED') then
   o.foreign=true;return
  end
  if o.state=='pending' then
   if event=='COMMODITY_PURCHASE_SUCCEEDED' then
    if o.foreign then display(self,o,'stop','Purchase status unknown. Check your mail.');return end
    if self.ordered and self.ordered[o.job.id] then self.ordered[o.job.id].confirmed=true end
    pcall(self.SaveOrderReceipt,self,o)
    display(self,o,'done','Purchase reported. Check your mail.')
   elseif event=='COMMODITY_PURCHASE_FAILED' then
    if o.foreign then display(self,o,'stop','Purchase status unknown. Check your mail.');return end
    if self.ordered then self.ordered[o.job.id]=nil end
    display(self,o,'stop','Purchase failed. Refresh prices before trying again.')
   end
   return
  end
  if o.state~='pricing' and o.state~='ready' then return end
  if event=='COMMODITY_PRICE_UPDATED' then
   if not valid(self,o) or o.state~='pricing' or timeLeft(o)<=0
    or not validAmount(unit) or unit==0 or not validAmount(total) or total==0 then
    fail(self,o,'Quote changed. Check the price again.');return
   end
   if not canPay(total) then fail(self,o,'Check your gold. Total  '..priceText(total));return end
   o.total=total;o.deadline=GetTime()+12
   local higher=total>o.minimum*o.qty
   display(self,o,'ready',(higher and '|cffff9944Above listed minimum|r     ' or '')..'Total  '..priceText(total))
  elseif event=='COMMODITY_PRICE_UNAVAILABLE' then fail(self,o,'Price unavailable. Refresh listings.')
  elseif event=='COMMODITY_PURCHASE_SUCCEEDED' or event=='COMMODITY_PURCHASE_FAILED' then o.foreign=true end
 end
 function P:PollOrder()
  local o=self.order
  if o.state=='pending' then
   if GetTime()>=o.deadline then display(self,o,'stop','Purchase status unknown. Check your mail before retrying.') end
  elseif o.state=='pricing' or o.state=='ready' then
   if not valid(self,o) then fail(self,o,'Selection changed. Check the price again.')
   else
    local remaining=timeLeft(o)
    if remaining<=0 then fail(self,o,'Quote expired. Check the price again.')
    elseif o.state=='ready' and self.quotePanel then quoteClock(self.quotePanel,remaining) end
   end
  end
 end
 -- After a reported purchase only. Rebuild the list before highlighting
 -- another row. Never fetch prices or request a quote from this shortcut.
 function P:ReturnToMaterials()
  local o,t=self.order,self.tool
  if not o or not t or t.order~=o or o.state~='done' or o.foreign or self.orderDisabled
   or o.field~=self.searchField or o.field.job~=o.job or not marketOK(self,o.field)
   or not o.job.source or o.job.source.auction~='ahList' or not self.ordered
   or not self.ordered[o.job.id] or not self.ordered[o.job.id].confirmed then return end
  local nextRow=nextMaterial(self,t)
  self:MarketBack(o.field,o.job,nextRow and nextRow.item)
 end
 function P:OrderBack()
  local o=self.order
  if not o or o.state=='pending' then return end
  self:EndOrder()
  if o.job.recipeName and self.searchField==o.field and marketOK(self,o.field) then self:MarketBack(o.field,o.job)
  elseif self.searchField==o.field and marketOK(self,o.field) then self:AuctionList('ahResults')
  else self:Close() end
 end
 -- Called only by a paired button press/release on the same visible row.
 function P:OrderPress(index,pressed)
  local o,t=self.order,self.tool
  if not o or not t or t.order~=o or not pressed or pressed~=t.items[index] then return end
  if index==1 then self:OrderBack();return end
  if index~=2 or t.index~=2 or o.state~='ready' or not o.owns or not self.frame:IsVisible() then return end
  if not valid(self,o) or timeLeft(o)<=0 or not canPay(o.total) then
   fail(self,o,'Quote no longer valid. Check the price again.');return
  end
  self.ordered=self.ordered or {}
  if self.ordered[o.job.id] then return end
  -- A redraw can run other callbacks. Keep the original quote clock and
  -- ownership until the screen, amount and quote have all been rechecked.
  local id,qty,total,visit=o.job.id,o.qty,o.total,self.auctionVisit
  o.checking=true
  display(self,o,'pending','Submitting this purchase once...')
  if self.order~=o or self.tool~=t then return end
  if o.state~='pending' or not self.frame:IsVisible() or self.auctionVisit~=visit
   or o.job.id~=id or o.qty~=qty or o.total~=total or not valid(self,o)
   or not canPay(total) or timeLeft(o)<=0 or o.foreign or not o.owns or self.ordered[id] then
   o.checking=nil
   fail(self,o,'Quote no longer valid. Check the price again.');return
  end
  self.ordered[id]={qty=qty}
  o.checking=nil;o.owns=false;o.deadline=GetTime()+10
  local ok,value=pcall(C_AuctionHouse.ConfirmCommoditiesPurchase,id,qty)
  self:TraceAuctionField('plan-confirm')
  if not ok or value==false then display(self,o,'stop','Purchase not confirmed. Check mail and gold before retrying.') end
 end
end
local function readResult(row)
 if secretItem(row) or type(row)~='table' or secretItem(row.itemKey) or not row.itemKey then return end
 local info=C_AuctionHouse.GetItemKeyInfo(row.itemKey)
 if secretItem(info) or type(info)~='table' or not auctionText(info.itemName) then return end
 local n=validAmount(row.minPrice) and row.minPrice>0 and row.minPrice or nil
 local count=validAmount(row.totalQuantity) and tostring(row.totalQuantity) or '?'
 return {label=info.itemName,historyID=validAmount(row.itemKey.itemID) and row.itemKey.itemID or nil,commodity=not secretItem(info.isCommodity) and info.isCommodity==true,stamp=keyStamp(row.itemKey),quantity=validAmount(row.totalQuantity) and row.totalQuantity or nil,minimum=n,price=count..' listed     '..priceText(n),
  result={browse=true,icon=validAmount(info.iconFileID) and info.iconFileID or nil,quality=validAmount(info.quality) and info.quality or nil}}
end
-- Read just the recipe the player is looking at. Store plain IDs and
-- quantities, never a Blizzard frame, callback or stale inventory count.
do
 local function positive(n) return validAmount(n) and n>0 and n<2147483648 end
 local function read(fn,...)
  if type(fn)~='function' then return end
  local ok,value=pcall(fn,...)
  if ok and not secretItem(value) then return value end
 end
 local function history(p)
  local id=read(UnitGUID,'player')
  if not auctionText(id) then
   p.sessionRecipes=p.sessionRecipes or {}
   return p.sessionRecipes
  end
  local db=p.db
  if type(db.recipeHistory)~='table' then db.recipeHistory={} end
  local all=db.recipeHistory
  if type(all[id])~='table' then all[id]={} end
  return all[id]
 end
 local function snapshot(id,level,plan)
  if not positive(id) or not plan or secretItem(plan) or type(plan)~='table' or plan.isRecraft
   or plan.recipeID~=id or not auctionText(plan.name) or type(plan.reagentSlotSchematics)~='table' then return end
  local recipe={id=id,name=plan.name,level=level,parts={}}
  if positive(plan.icon) then recipe.icon=plan.icon end
  if positive(plan.quantityMin) and positive(plan.quantityMax) and plan.quantityMax>=plan.quantityMin then
   recipe.yieldMin=plan.quantityMin;recipe.yieldMax=plan.quantityMax
  end
  if positive(plan.outputItemID) then recipe.output=plan.outputItemID end
  for _,slot in ipairs(plan.reagentSlotSchematics) do
   if slot.required and (slot.hiddenInCraftingForm or not positive(slot.quantityRequired) or type(slot.reagents)~='table' or not slot.reagents[1]) then recipe.incomplete=true end
   if slot.required and not slot.hiddenInCraftingForm and positive(slot.quantityRequired)
    and type(slot.reagents)=='table' then
    for _,v in ipairs(slot.reagents) do
     if not positive(v.itemID) or #recipe.parts>=48 then recipe.incomplete=true end
     if positive(v.itemID) and #recipe.parts<48 then
      table.insert(recipe.parts,{item=v.itemID,qty=slot.quantityRequired,alternative=#slot.reagents>1 or nil})
     end
    end
   end
  end
  if #recipe.parts>0 then return recipe end
 end
 local function recipeFor(id,level)
  local api=C_TradeSkillUI
  if not api or not positive(id) then return end
  local plan=read(api.GetRecipeSchematic,id,false,level)
  return snapshot(id,level,plan)
 end
 local function capture(p,form)
  local api=C_TradeSkillUI
  if not api or not auctionVisible(form) or read(api.IsTradeSkillLinked) or read(api.IsTradeSkillGuild)
   or read(api.IsNPCCrafting) then return end
  local info=read(form.GetRecipeInfo,form)
  if not info or not positive(info.recipeID) or info.learned==false then return end
  local id=info.recipeID
  local level=read(form.GetCurrentRecipeLevel,form)
  if not positive(level) then level=nil end
  if p.viewedRecipe==id and p.viewedLevel==level then return end
  local r=snapshot(id,level,form.recipeSchematic) or recipeFor(id,level)
  if not r then return end
  if positive(info.icon) then r.icon=info.icon end
  local list=history(p)
  for i=math.min(#list,12),1,-1 do
   if type(list[i])~='table' or list[i].id==id then table.remove(list,i) end
  end
  table.insert(list,1,r);list[13]=nil
  p.viewedRecipe=id;p.viewedLevel=level
 end
 function P:PollProfession(dt)
  if self.tvActionFailed or InCombatLockdown() then return end
  if self.bookDue and GetTime()>=self.bookDue then
   self.bookDue=nil
   if auctionVisible(ProfessionsFrame) then pcall(self.ReadRecipeBook,self) end
  end
  if not ProfessionsFrame then return end
  self.professionTick=(self.professionTick or 0)+dt
  if self.professionTick<.15 then return end
  self.professionTick=0
  if ProfessionsFrame.IsForbidden and ProfessionsFrame:IsForbidden() then return end
  local page=ProfessionsFrame.CraftingPage
  if page and page.SchematicForm then pcall(capture,self,page.SchematicForm) end
 end
 local function recipes(p)
  local list,known={},{}
  local function add(r)
   if type(r)~='table' or not positive(r.id) or known[r.id] or not auctionText(r.name) or type(r.parts)~='table' then return end
   known[r.id]=true;list[#list+1]=r
  end
  for i,r in ipairs(history(p)) do
   if i>12 then break end
   add(r)
  end
  local tracked=read(C_TradeSkillUI and C_TradeSkillUI.GetRecipesTracked,false)
  if type(tracked)=='table' then
   for _,id in ipairs(tracked) do
    if positive(id) and not known[id] then add(read(recipeFor,id)) end
   end
  end
  return list
 end
 local function itemName(id)
  local api=C_Item or {}
  local name=read(api.GetItemNameByID,id) or read(api.GetItemInfo or GetItemInfo,id)
  if auctionText(name) and name:find('%S') then return name end
 end
 local function counts(row,p)
  local count=read(C_Item and C_Item.GetItemCount or GetItemCount,row.item,false,false,false,false)
  local qty=row.qty
  row.bags=count
  row.ordered,row.bank,row.mail,row.collect,row.bankAge,row.staleBank=nil,nil,nil,nil,nil,nil
  if p and validAmount(count) then
   -- Recipes preview one batch. Only the combined list and bank allocate
   -- stock across saved plans. Carried items take priority over mail.
   if row.recipeStock and count>=qty then
    row.bank,row.mail,row.collect=0,0,0
   else
    row.ordered=row.recipeStock and p.ordered and p.ordered[row.item] or nil
    count,row.bank,row.mail,row.collect,row.bankAge,row.staleBank=p:Supply(row.item,count,qty,0,row.recipeStock)
   end
  end
  row.missing=validAmount(count) and math.max(0,qty-count) or nil
  local status=row.alternative and 'Option' or row.missing and (row.missing>0 and 'Need '..row.missing or 'Enough') or 'In bags'
  row.price=status..'     '..(validAmount(count) and count or '?')..' / '..qty
 end
 function P:RefreshMaterialCounts()
  local t=self.tool
  if t and t.auction=='ahList' then return self:ShoppingList() end
  if not t or t.auction~='ahMaterials' or not self:SearchFieldReady() then return end
  for _,row in ipairs(t.items) do if row.item then counts(row,self) end end
  self:DrawTools()
 end
-- Candidate spell IDs only. Verify every recipe with this character in WoW.
local candidates={
 [171]={
  2329,2331,2332,2333,2334,2335,2365,3170,3171,3172,3173,3174,3175,3176,3177,3188,
  3230,3448,3449,3450,3451,3452,3453,3454,4508,4942,6617,6618,6624,7179,7183,7255,
  7256,7257,7258,7259,7836,7837,7841,7845,8240,11447,11448,11449,11450,11451,11452,11453,
  11456,11458,11459,11460,11461,11464,11465,11466,11467,11468,11472,11473,11476,11477,11478,11479,
  11480,12609,15833,17187,17551,17552,17553,17554,17555,17557,17559,17560,17561,17562,17563,17564,
  17565,17566,17570,17571,17572,17573,17574,17575,17576,17577,17578,17579,17580,17632,17634,17635,
  17636,17637,17638,21923,22430,22732,22808,24266,24365,24366,24367,24368,25146,26277,426607,435969,
  435971,439960,446226,446851,448085,1213544,1213546,1213548,1213552,1213559,1213563,1213565,1213571,1230564,1231583,1244421,
  1244645,1244646,1244647,1244648,1245246,1245250,1249630,1249631,1249632,1249633,1250775,1250776,1250777,1250778,1250779,1250780,
  1250781,1250782,1250783,1250784,1250785,1250786,1250787,1250788,1250789,1250790,1250791,1250792,1250793,1250794,1250795,1250796,
  1250797,1250798,1250799,1250800,1250801,1250802,1251729,1251730,1251731,1251732,1251733,1251734,1251735,1251736,1251737,1251738,
  1251739,1251740,1251741,1251742,1251743,1251744,1251745,1251747,1251748,1251749,1251751,1251752,1251753,1263005,1263078,1293559,
  1293560,1293561,1293562,1317279,
 },
 [185]={
  818,2538,2539,2540,2541,2542,2543,2544,2545,2546,2547,2548,2549,2795,3370,3371,
  3372,3373,3376,3377,3397,3398,3399,3400,4094,6412,6413,6414,6415,6416,6417,6418,
  6419,6499,6500,6501,7213,7751,7752,7753,7754,7755,7827,7828,8238,8604,8607,9513,
  13028,15853,15855,15856,15861,15863,15865,15906,15910,15915,15933,15935,18238,18239,18240,18241,
  18242,18243,18244,18245,18246,18247,20626,20916,21143,21144,21175,22480,22761,24418,24801,25659,
  25704,25954,470359,470370,1225758,1225759,1225760,1225762,1225763,1229737,1247741,1249957,1249958,1249959,1249960,1249961,
  1249962,1249963,1249964,1249965,1249966,1249967,1249968,1250142,1250143,1250144,1250145,1250146,1250147,1250148,1250149,1250150,
  1250151,1250152,1250153,1250154,1250155,1250156,1250157,1250158,1252566,1255241,1262978,1263067,1270632,1270633,1270635,1283400,
  1291341,1294014,1295805,1295834,1319313,
 },
 [197]={
  2385,2386,2387,2389,2392,2393,2394,2395,2396,2397,2399,2401,2402,2403,2406,2963,
  2964,3755,3757,3758,3813,3839,3840,3841,3842,3843,3844,3845,3847,3848,3849,3850,
  3851,3852,3854,3855,3856,3857,3858,3859,3860,3861,3862,3863,3864,3865,3866,3868,
  3869,3870,3871,3872,3873,3914,3915,6521,6686,6688,6690,6692,6693,6695,7623,7624,
  7629,7630,7633,7636,7639,7643,7892,7893,8465,8467,8483,8489,8758,8760,8762,8764,
  8766,8770,8772,8774,8776,8778,8780,8782,8784,8786,8789,8791,8793,8795,8797,8799,
  8802,8804,12044,12045,12046,12047,12048,12049,12050,12052,12053,12055,12056,12059,12060,12061,
  12062,12063,12064,12065,12066,12067,12068,12069,12070,12071,12072,12073,12074,12075,12076,12077,
  12078,12079,12080,12081,12082,12083,12084,12085,12086,12087,12088,12089,12090,12091,12092,12093,
  18401,18402,18403,18404,18405,18406,18407,18408,18409,18410,18411,18412,18413,18414,18415,18416,
  18417,18418,18419,18420,18421,18422,18423,18424,18434,18436,18437,18438,18439,18440,18441,18442,
  18444,18445,18446,18447,18448,18449,18450,18451,18452,18453,18454,18455,18456,18457,18458,18560,
  19435,20848,20849,21945,22759,22813,22866,22867,22868,22869,22870,22902,23662,23663,23664,23665,
  23666,23667,24091,24092,24093,24901,24902,24903,26085,26086,26087,26403,26407,27658,27659,27660,
  27724,27725,28205,28207,28208,28209,28210,28480,28481,28482,44950,44958,428424,429351,435610,435827,
  435841,435848,439085,439086,439088,439091,439093,439094,439097,439098,439100,439102,446193,446194,446195,461692,
  461708,461727,461747,461750,461752,462282,463972,1213527,1213530,1213532,1213534,1213536,1213538,1213540,1213740,1213742,
  1213744,1214173,1214306,1214307,1223760,1223762,1223764,1223766,1223768,1223770,1223772,1224607,1224608,1224609,1224610,1224611,
  1224612,1224613,1224614,1227723,1227724,1229504,1257013,1257017,1257368,1257369,1257370,1257371,1257372,1257373,1257374,1257375,
  1257376,1257377,1257378,1257379,1257380,1257381,1257382,1257383,1257384,1257385,1257386,1257387,1257388,1257389,1257390,1257391,
  1257392,1257393,1257394,1257395,1257396,1257397,1257398,1257399,1257400,1257401,1257402,1257403,1257404,1257405,1257406,1257407,
  1257408,1257409,1257410,1257411,1257412,1257413,1257414,1257415,1257416,1257417,1257418,1257419,1257420,1257421,1257422,1257423,
  1257424,1257425,1257426,1257427,1257428,1257429,1257430,1257431,1257432,1257433,1257434,1257435,1257436,1257437,1257438,1257439,
  1257440,1257441,1257442,1257443,1257444,1257445,1257446,1257447,1257448,1257449,1257450,1257451,1257452,1257453,1257454,1257455,
  1257456,1257457,1257458,1257459,1257460,1257461,1257462,1257463,1257464,1257465,1257466,1257467,1257468,1257469,1257470,1257471,
  1257472,1257473,1257474,1257475,1257476,1257477,1257478,1257479,1257480,1257481,1257482,1257483,1257484,1257485,1257486,1257487,
  1257488,1257489,1257490,1257491,1257492,1257493,1257494,1257495,1263032,1263080,1263425,1292941,1292942,1292943,1292944,1292957,
  1292958,1292959,1292960,1292961,1292962,1292963,1292964,1292977,1292978,1292979,1292980,1297120,1297121,1297122,1297123,1297124,
  1297125,1301439,1301440,1301441,1301442,1301443,1301444,1301463,1301464,1301465,1301466,1301468,1301469,1301532,1301533,1301540,
  1301541,1306540,1306541,1306542,1306543,1306544,1306545,
 },
}
 -- Keep this character's complete learned books across visits, without
 -- opening a native window, changing a filter or retaining any frames.
 local function owned(api)
  return api and not read(api.IsTradeSkillLinked) and not read(api.IsTradeSkillGuild) and not read(api.IsNPCCrafting)
 end
 local function library(p)
  local guid=read(UnitGUID,'player')
  if not auctionText(guid) then return {} end
  local db=p.db
  if type(db.recipeBooks)~='table' then db.recipeBooks={} end
  if type(db.recipeBooks[guid])~='table' then db.recipeBooks[guid]={} end
  return db.recipeBooks[guid]
 end
 local function art(r,info)
  local function icon(n) if positive(n) and n~=134400 then return n end end
  local item=positive(r.output) and icon(read(C_Item and C_Item.GetItemIconByID,r.output))
  return item or icon(info and info.icon) or icon(r.icon)
   or icon(read(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,r.id))
 end
 local function categoryName(info)
  if not info or not positive(info.categoryID) then return end
  local v=read(C_TradeSkillUI.GetCategoryInfo,info.categoryID)
  local name=type(v)=='table' and v.name or v
  if auctionText(name) then return name end
 end
 local function describe(r,info,skill,title)
  r.category=categoryName(info) or r.category
  local prof=not skill and read(C_TradeSkillUI.GetProfessionInfoByRecipeID,r.id)
  r.skill=skill or r.skill or prof and prof.professionID
  r.profession=title or r.profession or prof and prof.professionName
  r.icon=art(r,info)
  return r
 end
 local function learned(id,skill,title,fromBook)
  local api=C_TradeSkillUI
  local info=read(api.GetRecipeInfo,id)
  if info and (info.recipeID~=id or info.disabled) then return end
  if fromBook then
   if not info or info.learned~=true then return end
  elseif read(IsPlayerSpell,id)~=true and not (info and info.learned==true) then return end
  local r=recipeFor(id)
  if r then return describe(r,info,skill,title) end
 end
 function P:ReadRecipeBook()
  local api=C_TradeSkillUI
  if not owned(api) or not api.GetRecipeInfo or read(api.IsDataSourceChanging) then return end
  local base=read(api.GetBaseProfessionInfo)
  if not base or not positive(base.professionID) or not auctionText(base.professionName) then return end
  local ids=read(api.GetAllRecipeIDs)
  if type(ids)~='table' or #ids==0 or #ids>5000 then return end
  local result={}
  for _,id in ipairs(ids) do
   if positive(id) then
    local r=read(learned,id,base.professionID,base.professionName,true)
    if r then result[#result+1]=r end
   end
  end
  local books=library(self)
  local old=books[base.professionID]
  if #result>0 and (not old or #result>=#old or read(api.IsTradeSkillReady)==true) then
   books[base.professionID]=result;self.craftSpells=nil
  end
 end
 local function index(p)
  local api=C_TradeSkillUI
  local result,seen,skills={}, {}, {}
  local function add(r)
   if type(r)~='table' or not positive(r.id) or seen[r.id] or not auctionText(r.name) or type(r.parts)~='table' or #r.parts==0 then return end
   seen[r.id]=true
   result[#result+1]=r
  end
  local function profession(skill,name)
   if positive(skill) and auctionText(name) then skills[skill]=name end
  end
  if GetProfessions and GetProfessionInfo then
   local function ranks(...)
    for i=1,select('#',...) do
     local pos=select(i,...)
     if pos then
      local ok,name,_,_,_,_,_,skill=pcall(GetProfessionInfo,pos)
      if ok then profession(skill,name) end
     end
    end
   end
   pcall(function() ranks(GetProfessions()) end)
  end
  for _,skill in ipairs(read(api.GetAllProfessionTradeSkillLines) or {}) do
   local info=read(api.GetProfessionInfoBySkillLineID,skill)
   if info and positive(info.skillLevel) then profession(skill,info.professionName) end
  end
  local books=library(p)
  for skill,book in pairs(books) do
   if positive(skill) and type(book)=='table' and (not next(skills) or skills[skill]) then
    for _,r in ipairs(book) do
     -- Older saved books may lack output or yield. Only upgrade a recipe
     -- when the player's own current schematic supplies that information.
     if type(r)=='table' and positive(r.id) and owned(api) and (not r.output or not r.yieldMin or not r.yieldMax) then
      local live=read(learned,r.id,skill,skills[skill] or r.profession)
      if live and live.output and live.yieldMin and live.yieldMax then add(live) end
     end
     add(r)
    end
   end
  end
  if owned(api) then
   for _,r in ipairs(recipes(p)) do
    local info=read(api.GetRecipeInfo,r.id)
    if not info or info.learned~=false or read(IsPlayerSpell,r.id) then
     read(describe,r,info)
     if not r.skill then
      for skill,ids in pairs(candidates) do
       for _,id in ipairs(ids) do if id==r.id then r.skill=skill;break end end
      end
     end
     if r.skill then
      r.profession=r.profession or skills[r.skill] or ({[171]='Alchemy',[185]='Cooking',[197]='Tailoring'})[r.skill]
      profession(r.skill,r.profession)
     end
     add(r)
    end
   end
   -- Discover each book independently, even with a different profession open.
   for skill,spell in pairs({[171]=2259,[185]=2550,[197]=3908}) do
    if not skills[skill] and read(IsPlayerSpell,spell) then
     profession(skill,({[171]='Alchemy',[185]='Cooking',[197]='Tailoring'})[skill])
    end
   end
   local tried={}
   for skill,name in pairs(skills) do
    local function check(id)
     if not positive(id) or tried[id] or seen[id] then return end
     tried[id]=true
     add(read(learned,id,skill,name))
    end
    for _,id in ipairs(read(api.GetProfessionSpells,skill) or {}) do check(id) end
    for _,id in ipairs(candidates[skill] or {}) do
     if not IsPlayerSpell or read(IsPlayerSpell,id) then check(id) end
    end
   end
  end
  local groups,byName={},{}
  for _,r in ipairs(result) do
   local name=auctionText(r.profession) and r.profession or 'Recipes'
   local group=byName[name]
   if not group then
    group={name=name,items={},categories={}}
    byName[name]=group;groups[#groups+1]=group
   end
   group.items[#group.items+1]=r
   if auctionText(r.category) then group.categories[r.id]=r.category
   elseif owned(api) then group.categories[r.id]=read(categoryName,read(api.GetRecipeInfo,r.id)) end
  end
  table.sort(groups,function(a,b) return a.name<b.name end)
  for _,g in ipairs(groups) do
   table.sort(g.items,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end)
  end
  return groups
 end
 -- Use the game's localized labels where present. Closed books may only
 -- supply a name and a schematic, so keep every recipe reachable by name.
 local kinds={
  {'Transmutes','transmut'}, {'Elixirs','elixir'}, {'Potions','potion'},
  {'Flasks','flask'}, {'Oils','oil'}, {'Draughts','draught'},
  {'Bags','bag','pouch','satchel'}, {'Cloth','bolt of','cloth roll'},
  {'Bandages','bandage'}, {'Armour','robe','boots','gloves','vest','belt','pants','cape','cloak'},
  {'Fish','fish','salmon','snapper','trout','cod','stewed eel'},
  {'Soups','soup','stew','broth','chowder'}, {'Drinks','tea','juice','brew'}
 }
 local function category(g,r)
  if g.categories[r.id] then return g.categories[r.id] end
  local name=r.name:lower()
  for _,kind in ipairs(kinds) do
   for i=2,#kind do if name:find(kind[i],1,true) then return kind[1] end end
  end
  if r.skill~=171 and #g.items>15 and name:find('^[a-z]') then
   local first=name:sub(1,1)
   return first<'g' and 'A - F' or first<'n' and 'G - M' or first<'t' and 'N - S' or 'T - Z'
  end
  return 'Other'
 end
 local function preferences(p)
  local guid=read(UnitGUID,'player')
  local db=p.db
  if type(db.materialPrefs)~='table' then db.materialPrefs={} end
  local store,key=db.materialPrefs,guid
  if not auctionText(guid) then store,key=p,'sessionMaterialPrefs' end
  if type(store[key])~='table' then store[key]={} end
  local v=store[key]
  for _,k in ipairs({'pins','recent','tabs','rows','plan'}) do if type(v[k])~='table' then v[k]={} end end
  return v
 end
 -- Private character inventory. No inspection of guild or account tabs.
 do
  local function recent(snapshot,now)
   return type(snapshot)=='table' and validAmount(snapshot.at) and validAmount(now)
    and now>=snapshot.at and now-snapshot.at<86400 and type(snapshot.items)=='table'
  end
  local function age(seconds)
   if seconds<60 then return 'now' end
   if seconds<3600 then return math.floor(seconds/60)..'m ago' end
   if seconds<86400 then return math.floor(seconds/3600)..'h ago' end
   return math.floor(seconds/86400)..'d ago'
  end
  function P:Supply(id,bags,required,reserved,includeOrder)
   if not validAmount(bags) then return end
   local state=preferences(self)
   local now=read(time)
   local bank,inbox=state.bank,state.inbox
   local stored=recent(bank,now) and not bank.partial and bank.items[id] or 0
   local mail=recent(inbox,now) and not inbox.partial and inbox.items[id] or 0
   local order=includeOrder and self.ordered and self.ordered[id]
   local paid=type(state.waitingMail)=='table' and state.waitingMail[id]
   local pending=paid and validAmount(paid.at) and validAmount(now) and now>=paid.at and now-paid.at<86400
    and positive(paid.qty) and paid.qty or 0
   if order and order.confirmed then pending=math.max(pending,order.qty) end
   if not validAmount(stored) then stored=0 end
   if not validAmount(mail) then mail=0 end
   local available=math.max(0,bags+mail+pending+stored-(reserved or 0))
   local prior=math.max(0,(reserved or 0)-bags-mail-pending)
   local take=math.min(math.max(0,stored-prior),required,math.max(0,required+(reserved or 0)-bags-mail-pending))
   local stamp=stored>0 and age(now-bank.at) or nil
   local stale=type(bank)=='table' and type(bank.items)=='table' and positive(bank.items[id]) and stored==0 and bank.items[id] or nil
   return available,stored,mail+pending,take,stamp,stale
  end
  function P:SupplyDetail(row)
   if not row or not validAmount(row.bags) then return end
   local parts={'Bags '..row.bags}
   if row.bank and row.bank>0 then
    local b=preferences(self).bank
    local loc=b and type(b.locations)=='table' and b.locations[row.item]
    local spot=type(loc)=='table' and safe(loc.where) and positive(loc.slot) and (loc.where..' #'..loc.slot..(loc.more and '+' or ''))
    parts[#parts+1]='Bank '..row.bank..' ('..(spot or row.bankAge)..')'
   elseif row.staleBank then parts[#parts+1]='Recheck bank ('..row.staleBank..')' end
   if row.mail and row.mail>0 then parts[#parts+1]='Mail '..row.mail end
   if positive(row.collect) then parts[#parts+1]='Collect '..row.collect end
   if positive(row.missing) then parts[#parts+1]='Buy '..row.missing end
   return table.concat(parts,'   /   ')
  end
  function P:ReadInboxStock()
   if not self.db or not auctionText(read(UnitGUID,'player')) then return end
   local now=read(time)
   if not validAmount(now) or not GetInboxItem or not GetInboxNumItems then return end
   local state=preferences(self)
   if type(state.inbox)=='table' then state.inbox.partial=true end
   local n,total=GetInboxNumItems()
   if not validAmount(n) or n>100 or secretItem(total) or validAmount(total) and total>n then return end
   local items={}
   for i=1,n do
    local kind=GetInboxInvoiceInfo(i)
    if secretItem(kind) then return end
    if kind=='buyer' then
     for slot=1,math.min(ATTACHMENTS_MAX_RECEIVE or 16,32) do
      local name,id,_,count=GetInboxItem(i,slot)
      if secretItem(name) or secretItem(id) or secretItem(count) then return end
      if positive(id) and positive(count) then items[id]=(items[id] or 0)+count
      elseif name then return end
     end
    end
   end
   state.inbox={items=items,at=now}
   state.waitingMail=nil
  end
  local function addContainer(items,bag,required,locations,section)
   local api=C_Container
   local slots=read(api.GetContainerNumSlots,bag)
   if not validAmount(slots) or slots>512 or required and slots==0 then return false end
   for i=1,slots do
    local v=api.GetContainerItemInfo(bag,i)
    if secretItem(v) then return false end
    if v then
     if not positive(v.itemID) or not positive(v.stackCount) or secretItem(v.isLocked) or v.isLocked then return false end
     local first=locations[v.itemID]
     if first then first.more=true else locations[v.itemID]={where=section,slot=i} end
     items[v.itemID]=(items[v.itemID] or 0)+v.stackCount
    end
   end
   return true
  end
  function P:ReadPersonalBank()
   local now=read(time)
   if not self.bankOpen or not auctionVisible(BankFrame) or not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player'))
    or InCombatLockdown() or self.tvActionFailed or not C_Container or not C_Container.GetContainerItemInfo then return end
   local items,locations={},{}
   local character=Enum and Enum.BankType and Enum.BankType.Character
   local tabs=character and read(C_Bank and C_Bank.FetchPurchasedBankTabIDs,character)
   if type(tabs)=='table' and #tabs>0 then
    local seen={}
    for index,bag in ipairs(tabs) do
     if not (positive(bag) or bag==(BANK_CONTAINER or -1)) or seen[bag] or not addContainer(items,bag,true,locations,'Tab '..index) then return end
     seen[bag]=true
    end
   else
    if not addContainer(items,BANK_CONTAINER or -1,true,locations,'Main') then return end
    local first=Enum and Enum.BagIndex and Enum.BagIndex.BankBag_1 or (NUM_BAG_SLOTS or 4)+1
    for i=0,math.min(NUM_BANKBAGSLOTS or 7,14)-1 do
     if not addContainer(items,first+i,false,locations,'Bag '..(i+1)) then return end
    end
   end
   local count=C_Item and C_Item.GetItemCount or GetItemCount
   for id,qty in pairs(items) do
    local bags=read(count,id,false,false,false,false)
    local all=read(count,id,true,false,false,false)
    if validAmount(bags) and validAmount(all) and all-bags~=qty then return end
   end
   preferences(self).bank={at=now,items=items,locations=locations}
   return true
  end
  function P:BankBox()
   if not self.bankOpen or self.auctionOpen or self:TradeActive() or InCombatLockdown() or not auctionVisible(BankFrame) then return end
   local panel=BankFrame.BankPanel
   local function check(b)
    if b and auctionVisible(b) and self:FindSearchField(b)==b then return b end
   end
   return check(BankFrame.SearchBox) or check(BankItemSearchBox) or check(panel and panel.SearchBox)
    or check(panel and panel.SearchBar and panel.SearchBar.SearchBox) or check(BankFrame.SearchBar and BankFrame.SearchBar.SearchBox)
  end
  function P:BankEvent(event)
   if event=='BANKFRAME_CLOSED' or event=='PLAYER_LEAVING_WORLD' then
    self.bankOpen=nil;self.bankDelay=nil;self.bankCrafts=nil;self.bankGroups=nil;self.bankPrompt=nil
    self:EndBankAssist()
    if self.bankHint then self.bankHint:Hide() end
    if self.searchField and self.searchField.label=='Bank search' then self:Close() end
    return
   end
   if event=='BANKFRAME_OPENED' then
    self:EndBankAssist();self.bankGroups=nil;self.bankOpen=true;self.bankPrompt=true;self.bankAssistFailed=nil;self.bankFaultCount=0;self.bankRetry=nil
   end
   if not self.bankOpen or not self.db or not auctionText(read(UnitGUID,'player')) then return end
   local state=preferences(self)
   if state.bank then state.bank.partial=true end
   self.bankCrafts=nil;self.bankPressed=nil;self.bankFocus=nil
   self.bankDelay=.12;self.bankRetries=3
  end
  function P:TickBank(dt)
   self.bankDelay=self.bankDelay-dt
   if self.bankDelay>0 then return end
   self.bankDelay=nil
   local ok,done=pcall(self.ReadPersonalBank,self)
   if not (ok and done) and self.bankRetries>0 then
    self.bankRetries=self.bankRetries-1;self.bankDelay=.25;return
   end
   if ok and done then self.bankCrafts=read(self.BankCraftList,self) end
   if self.bankPrompt then
    self.bankPrompt=nil
    if self.ShowBankHint then self:ShowBankHint(ok and done) end
   end
  end
 end
 -- Last observed asking prices, per character and auction market.
 do
  local function house(p) return p.recipeRate==15 and 'neutral' or 'local' end
  local function prices(p,create)
   local s=preferences(p)
   if type(s.askHistory)~='table' then
    if not create then return end
    s.askHistory={}
   end
   local key=house(p)
   if type(s.askHistory[key])~='table' then
    if not create then return end
    s.askHistory[key]={}
   end
   return s.askHistory[key]
  end
  function P:RecordAsk(id,amount)
   local now=read(time)
   if not positive(id) or not validAmount(amount) or amount<1 or not validAmount(now)
    or not self.db or not auctionText(read(UnitGUID,'player')) then return end
   local book=prices(self,true)
   local list=book[id]
   if type(list)~='table' then
    if not self.askCounts or self.askCounts.book~=book then
     local n=0
     for _ in pairs(book) do n=n+1 end
     self.askCounts={book=book,n=n}
    end
    if self.askCounts.n>=600 then
     local oldest,stamp
     for key,v in pairs(book) do
      local t=type(v)=='table' and type(v[1])=='table' and tonumber(v[1].at) or 0
      if not stamp or stamp>t then oldest,stamp=key,t end
     end
     book[oldest]=nil
    else self.askCounts.n=self.askCounts.n+1 end
    list={};book[id]=list
   end
   local day=math.floor(now/86400)
   if type(list[1])=='table' and list[1].day==day and validAmount(list[1].at)
    and now-list[1].at>=900 then list.earlier={at=list[1].at,price=list[1].price} end
   if type(list[1])=='table' and list[1].at==now and list[1].price==amount then return end
   if type(list[1])~='table' or list[1].day~=day then table.insert(list,1,{}) end
   list[1]={day=day,at=now,price=amount}
   list[9]=nil
  end
  function P:PriceContext(id,amount)
   local book=prices(self)
   local now=read(time)
   local list=book and book[id]
   if type(list)~='table' or not validAmount(now) or not validAmount(amount) or amount<1 then return end
   local points,day={},math.floor(now/86400)
   for _,v in ipairs(list) do
    if type(v)=='table' and validAmount(v.day) and v.day<day and day-v.day<=7
     and validAmount(v.price) and v.price>0 then points[#points+1]=v.price end
   end
   local earlier=list.earlier
   local today=#points==0 and type(earlier)=='table' and validAmount(earlier.at)
    and math.floor(earlier.at/86400)==day and validAmount(earlier.price) and earlier.price>0
   if today then points[1]=earlier.price end
   if #points==0 then return end
   table.sort(points)
   local mid=math.floor((#points+1)/2)
   local base=math.floor((points[mid]+points[#points-mid+1])/2+.5)
   local change=math.floor(math.abs(amount/base-1)*100+.5)
   local note=change<1 and 'Similar price' or change..'% '..(amount>base and 'above' or 'below')
   return note..'  /  '..(today and 'Earlier today' or #points==1 and 'Previous day seen' or #points..'-day median')..'  '..coins(base,' ')
  end
  function P:BankValue()
   local s=preferences(self)
   local now=read(time)
   local bank=s.bank
   if not validAmount(now) or not bank or bank.partial or type(bank.items)~='table' then return end
   local total,priced,kinds=0,0,0
   for id,qty in pairs(bank.items) do
    kinds=kinds+1
    local best
    for _,book in pairs(s.askHistory or {}) do
     local entry=type(book)=='table' and type(book[id])=='table' and book[id][1]
     if type(entry)=='table' and validAmount(entry.at) and entry.at<=now and now-entry.at<7*86400
      and validAmount(entry.price) and (not best or entry.at>best.at) then best=entry end
    end
    if best and positive(qty) and validAmount(total+best.price*qty) then
     priced=priced+1;total=total+best.price*qty
    end
   end
   if kinds==0 then return 'Bank empty' end
   if priced==0 then return 'Bank saved. Check prices at the Auction House.' end
   return 'Listed value  '..coins(total,' ')..'    /    '..priced..' of '..kinds..' items priced in 7 days'
  end
 end
 -- Only explicitly pinned search terms are saved, separately per character.
 function P:SearchPins()
  local state=preferences(self)
  if type(state.searchPins)~='table' then state.searchPins={} end
  return state.searchPins
 end
 function P:ToggleSearchPin(t)
  local f=self.searchField
  if self.tool~=t or t.empty or not f or not self:SearchFieldReady() or self:StudioModal() then return end
  local label=t.items[t.index].label
  if not auctionText(label) or self:HasVoiceRecord(label) then return end
  local pins=self:SearchPins()
  local remove=false
  for i=#pins,1,-1 do
   if pins[i]==label then table.remove(pins,i);remove=true end
  end
  if not remove then
   if #pins>=24 then t.notice='24 pinned searches. Unpin one first.';self:DrawTools();return end
   table.insert(pins,1,label)
  end
  f.matchCache=nil
  self:AuctionList('ahRecent')
  local nextTool=self.tool
  if not nextTool or nextTool.auction~='ahRecent' then return end
  for i,row in ipairs(nextTool.items) do
   if row.label==label then nextTool.index=i;f.positions.ahRecent=i;break end
  end
  self:DrawTools()
 end
 -- Material totals are derived from this character's craft quantities.
 -- Keep the saved recipe book, searches, pins and order safeguards intact.
 function P:ReviewClearList()
  local f,t=self.searchField,self.tool
  if not self.open or not f or not t or t.auction~='ahList' or not t.canClear or self.order
   or self.voiceCapture or not self:SearchFieldReady() or self:StudioModal() or InCombatLockdown() then return end
  local state=preferences(self)
  if state~=t.prefs then return end
  local plan,copy,count=state.plan,{},0
  for id,n in pairs(plan) do copy[id]=n;count=count+1 end
  if count==0 then return end
  local entries={}
  local function finish(clear)
   if not self.open or not self.tool or self.tool.items~=entries or self.searchField~=f or self.order
    or self.voiceCapture or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady() then return end
   if clear then
    local same=preferences(self)==state and state.plan==plan
    for id,n in pairs(copy) do if plan[id]~=n then same=false;break end end
    for id,n in pairs(plan) do if copy[id]~=n then same=false;break end end
    if not same then
     self:ShoppingList(false);self:VoiceChannelNotice('Shopping list changed. Review it first.');return
    end
    state.plan={};state.resumeItem=nil
    f.lastCraft=nil;f.lastMaterial=nil;f.buyOnly=nil;f.matchCache=nil
    f.job=nil;f.materialIDs=nil
    self:ShoppingList(false)
   else
    self:ShoppingList()
   end
  end
  entries[1]=entry('Keep list',function() finish(false) end)
  entries[2]=entry('Clear list',function() finish(true) end)
  entries[2].plans=count
  self:Tools('Clear shopping list?',entries,false,function() finish(false) end,'ahClear')
 end
 local function planned(state,id)
  local n=state.plan[id]
  if positive(n) and n<=999 then return n end
 end
 function P:ShoppingList(recipesView,returnFrom)
  local f=self.searchField
  if not self.open or not f or not f.auction or not self:SearchFieldReady() or self:StudioModal() then return end
  f.positions=f.positions or {}
  -- A refresh is distinct from deliberately switching between the list
  -- and its recipes. Inventory and late item names can reorder either view.
  local prev=returnFrom or recipesView==nil and self.tool and self.tool.auction=='ahList' and self.tool
  if returnFrom then f.planRecipes=false end
  local selected=prev and prev.items[prev.index]
  local header=not returnFrom and prev and self.topKey or nil
  local restore
  if recipesView~=nil then
   if recipesView then restore=f.lastCraft else restore=f.lastMaterial end
   f.planRecipes=recipesView;f.positions.ahList=1
  end
  local state=preferences(self)
  local groups=f.groups or read(index,self) or {}
  if groups[1] then f.groups=groups end
  local totals,uses,seen,list,loading={},{},{},{},{}
  local count,alternatives=0,false
  for _,group in ipairs(groups) do
   for _,r in ipairs(group.items) do
    local id=r.id
    local n=planned(state,id)
    if n and not seen[id] then
     count=count+1;seen[id]=true
     if f.planRecipes then
      list[#list+1]={recipeID=id,label=r.name,profession=group.name,crafts=n,price=group.name..'     x '..n,result={browse=true,icon=art(r)},run=function()
       if self.searchField==f and self:SearchFieldReady() then self:OpenRecipeBook(id) end
      end}
     else
      for _,v in ipairs(r.parts) do
       if v.alternative then alternatives=true
       elseif positive(v.item) and positive(v.qty) then
        totals[v.item]=(totals[v.item] or 0)+v.qty*n
        local parts=uses[v.item] or {};uses[v.item]=parts
        local part=parts[#parts]
        if not part or part.id~=id then
         part={id=id,name=r.name,crafts=n,each=0,icon=art(r)}
         parts[#parts+1]=part
        end
        part.each=part.each+v.qty
       end
      end
     end
    end
   end
  end
  local unavailable=false
  for id in pairs(state.plan) do if planned(state,id) and not seen[id] then unavailable=true end end
  local stocked,kinds,submitted,collect,mail=0,0,0,0,0
  if not f.planRecipes and not restore and not prev then restore=state.resumeItem end
  for id,qty in pairs(totals) do
   kinds=kinds+1
   local row={item=id,qty=qty,uses=uses[id],result={browse=true,icon=read(C_Item and C_Item.GetItemIconByID,id)}}
   counts(row,self)
   if positive(row.collect) then collect=collect+1 end
   if positive(row.mail) then mail=mail+1 end
   if row.missing==0 then stocked=stocked+1 else
    row.orderRecord=self.ordered and self.ordered[id]
    if row.orderRecord then submitted=submitted+1;row.orderLabel=row.orderRecord.confirmed and 'Check mail' or 'Check order' end
    row.label=itemName(id)
    if not row.label then
     loading[id]=true;row.label='Loading item...'
     f.requestedItems=f.requestedItems or {}
     if not f.requestedItems[id] then f.requestedItems[id]=true;read(C_Item and C_Item.RequestLoadItemDataByID,id) end
    end
    row.run=function()
     if self.searchField~=f or not self:SearchFieldReady() then return end
     if self.ordered and self.ordered[id] then return self:ShoppingUses(self.tool) end
     local before=row.missing
     counts(row,self)
     if before~=row.missing or itemName(row.item)~=row.label or not self.model:Accepts(row.label) then
      self:ShoppingList();return
     end
     if f.market then return self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil) end
     self.model.stickBlocked=true;self:CloseTools();self:SetText(row.label)
     if self.searchField==f and self:GetText()==row.label then self:ApplySearchField() end
    end
    list[#list+1]=row
   end
  end
  table.sort(list,function(a,b) return a.label<b.label end)
  if not f.planRecipes then
   if submitted==0 then f.buyOnly=nil end
   if f.buyOnly then
    for i=#list,1,-1 do if list[i].orderRecord then table.remove(list,i) end end
   end
   rememberNames(f,list,'Shopping List')
  end
  if #list==0 or f.planRecipes then
   list[#list+1]=entry('Add a recipe',function() self:AuctionList('ahMaterials') end)
  end
  self:HideBagDetail()
  local pos=math.min(#list,f.positions.ahList or 1)
  local review=prev and prev.review
  if restore then
   for j,row in ipairs(list) do
    if (row.recipeID or row.item)==restore then pos=j;break end
   end
  end
  if selected then
   local found
   for j,row in ipairs(list) do
    -- Ingredients use item IDs, plans use spell IDs. Only the Add a recipe
    -- row lacks both, so its position can also change without losing focus.
    if row.item==selected.item and row.recipeID==selected.recipeID then found=j;break end
   end
   if found then pos=found else review=true end
  end
  -- Replace the tool so that a button held through this refresh cannot
  -- activate a different item on release. Preserve the header independently.
  self:Tools('Shopping List',list,false,nil,'ahList')
  local t=self.tool
  if not t or t==prev or t.auction~='ahList' then return end
  self.topKey=header
  if returnFrom then t.returnWheel=returnFrom.returnWheel end
  t.lastListTab=prev and prev.lastListTab
  t.index=pos;f.positions.ahList=pos
  t.review=review
  t.loadingItems=loading
  t.prefs=state;t.submitted=submitted;t.hiddenOrders=f.buyOnly and submitted or 0
  t.incomplete=alternatives or unavailable or submitted>0
  t.planCount=count;t.stocked=stocked;t.kinds=kinds;t.collect=collect;t.mail=mail
  t.canClear=next(state.plan)~=nil
  if not t.canClear and self.topKey=='clearList' then self.topKey='missing' end
  t.notice=unavailable and 'Some recipes unavailable. Check your professions.' or alternatives and 'Alternative ingredients excluded. Check Recipes.'
  self:DrawTools()
 end
 local function current(b)
  return b.items[b.row],b.groups[b.group]
 end
 local function selectTab(b,i,id)
  local tab=b.tabs[i]
  local rows=b.state.rows[b.groups[b.group].name]
  local target=id or type(rows)=='table' and rows[tab.key]
  b.ranked=nil;b.previousTop=nil;b.items=tab.items;b.tab=i;b.row=1;b.slot=nil;b.lastTab=nil
  for j,r in ipairs(b.items) do if r.id==target then b.row=j;break end end
 end
 local function filterText(value)
  local lower=read(strlower,value) or value:lower()
  return lower:gsub('[%s%p]+',' '):match('^%s*(.-)%s*$')
 end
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
 local function matchScore(name,query)
  if name==query then return 0 end
  if name:find(query,1,true)==1 then return 1 end
  if (' '..name):find(' '..query,1,true) then return 2 end
  if name:find(query,1,true) then return 3 end
  local score=4
  for part in query:gmatch('%S+') do
   if not name:find(part,1,true) then
    local found=false
    for word in name:gmatch('%S+') do
     if near(part,word) then found=true;break end
    end
    if not found then return end
    score=score+1
   end
  end
  return score
 end
 local function matchesFor(e,text)
  if text==e.text then return e.matches end
  local q=filterText(text)
  local matches,scores={},{}
  for _,r in ipairs(e.group.items) do
   local score
   if q~='' then score=matchScore(filterText(r.name),q)
   elseif not text:match('%S') then score=0 end
   if score then matches[#matches+1]=r;scores[r]=score end
  end
  if q~='' then
   table.sort(matches,function(a,b)
    if scores[a]~=scores[b] then return scores[a]<scores[b] end
    if #a.name~=#b.name then return #a.name<#b.name end
    if a.name~=b.name then return a.name<b.name end
    return a.id<b.id
   end)
  end
  e.text,e.matches=text,matches
  return matches
 end
 function P:RecipeMatches()
  return matchesFor(self.searchField.recipeEdit,self:GetText())
 end
 local function buildTabs(b,id)
  local g=b.groups[b.group]
  local state=b.state
  local tabs={{key='all',label='All',items=g.items}}
  local cats,byID,pins,recent={},{},{},{}
  for _,r in ipairs(g.items) do
   byID[r.id]=r
   if state.pins[r.id] then pins[#pins+1]=r end
   local label=category(g,r)
   if not cats[label] then
    cats[label]={key='cat:'..label,label=label,items={}}
    tabs[#tabs+1]=cats[label]
   end
   local a=cats[label].items;a[#a+1]=r
  end
  if #tabs==2 then tabs[2]=nil end
  table.sort(tabs,function(a,c)
   if a.key=='all' or c.key=='all' then return c.key~='all' end
   if #a.items~=#c.items then return #a.items>#c.items end
   return a.label<c.label
  end)
  if #pins>0 then table.insert(tabs,2,{key='pins',label='Pinned',items=pins}) end
  for _,key in ipairs(state.recent) do
   if byID[key] then recent[#recent+1]=byID[key] end
   if #recent==10 then break end
  end
  if #recent>0 then tabs[#tabs+1]={key='recent',label='Recent',items=recent} end
  if b.filter then table.insert(tabs,1,b.filter) end
  b.tabs=tabs
  local pos=1
  for i,tab in ipairs(tabs) do if tab.key==state.tabs[g.name] then pos=i end end
  selectTab(b,b.filter and 1 or pos,id)
 end
 -- Price recipes from the open profession. Keep the sample separate from actual
 -- commodity quotes. No events or timers here can confirm an order.
 local function ingredients(r)
  local req={}
  if r.incomplete or not positive(r.output) or not positive(r.yieldMin) or r.yieldMin~=r.yieldMax then return end
  for _,v in ipairs(r.parts) do
   if v.alternative or not positive(v.item) or not positive(v.qty) then return end
   req[v.item]=(req[v.item] or 0)+v.qty
  end
  return next(req) and req
 end
 local function depth(id,key,commodity)
  local api=C_AuctionHouse
  local token=commodity and id or key
  local full=commodity and api.HasFullCommoditySearchResults or api.HasFullItemSearchResults
  local count=commodity and api.GetNumCommoditySearchResults or api.GetNumItemSearchResults
  local get=commodity and api.GetCommoditySearchResultInfo or api.GetItemSearchResultInfo
  if read(full,token)~=true then return nil,'Partial data' end
  local n=read(count,token)
  if not validAmount(n) or n>5000 then return nil,'No data' end
  local rows,seen={},{}
  for i=1,n do
   local v=read(get,token,i)
   if type(v)~='table' or not positive(v.quantity) or not validAmount(v.auctionID) or seen[v.auctionID]
    or secretItem(v.containsOwnerItem) or secretItem(v.containsAccountItem) then return nil,'Check price' end
   seen[v.auctionID]=true
   local q,price=v.quantity
   if commodity then
    if secretItem(v.itemID) or v.itemID~=id or not validAmount(v.unitPrice) or v.unitPrice==0 then return nil,'Check price' end
    price=v.unitPrice
    if v.containsAccountItem or v.containsOwnerItem then
     if not validAmount(v.numOwnerItems) or v.numOwnerItems>q or v.containsAccountItem and not v.containsOwnerItem then
      return nil,'Own listings'
     end
     q=q-v.numOwnerItems
    end
   else
    if secretItem(v.itemKey) or keyStamp(v.itemKey)~=keyStamp(key) or q~=1 then return nil,'Variants' end
    if secretItem(v.buyoutAmount) then return nil,'Check price' end
    if not v.containsOwnerItem and not v.containsAccountItem and validAmount(v.buyoutAmount) and v.buyoutAmount>0 then price=v.buyoutAmount end
   end
   if price and q>0 then rows[#rows+1]={q=q,price=price} end
  end
  table.sort(rows,function(a,b) return a.price<b.price end)
  if not rows[1] then return nil,'No listings' end
  return rows
 end
 local function marginLabel(percent)
  if percent~=0 and math.abs(percent)<.1 then return percent<0 and '-<0.1%' or '<0.1%' end
  return (string.format('%.1f',percent):gsub('%.0$',''))..'%'
 end
 -- Capture once per visit. A player's combat target can change independently
 -- of the auctioneer. Prefer the interacting NPC, then localized zone names.
 local neutralNPC={[9858]=true,[15681]=true,[15677]=true,[8661]=true,[9857]=true}
 local factionNPC={}
 for _,id in ipairs({8670,8719,15659,9859,8720,8669,8724,8673,9856,8674,8722,8672,8721,15675,15686,15676,15684,15682,15683}) do factionNPC[id]=true end
 local areas={[33]='Stranglethorn Vale',[440]='Tanaris',[618]='Winterspring',
  [1519]='Stormwind City',[1537]='Ironforge',[1657]='Darnassus',[1637]='Orgrimmar',[1638]='Thunder Bluff',[1497]='Undercity'}
 function P:RecipeHouse()
  local guid=read(UnitGUID,'npc')
  local id=type(guid)=='string' and tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))
  if neutralNPC[id] then return 15 end
  if factionNPC[id] then return 5 end
  local zone=read(GetRealZoneText) or read(GetZoneText)
  local town=read(GetSubZoneText)
  if town=='Booty Bay' or town=='Gadgetzan' or town=='Everlook' then return 15 end
  if type(zone)=='string' and zone~='' then
   for area,name in pairs(areas) do
    if zone==name or zone==read(C_Map and C_Map.GetAreaInfo,area) then
     return area<1000 and 15 or 5
    end
   end
  end
  return 5,true
 end
 -- Persist only price levels for planning. No auction keys, owners, UI
 -- references or order state. Use wall time across client restarts.
 do
  local function ledger(p,profession)
   local pref=preferences(p)
   local k=p.recipeRate==15 and 'neutral' or 'local'
   if type(pref.recipeQuotes)~='table' then pref.recipeQuotes={} end
   local markets=pref.recipeQuotes
   if type(markets[k])~='table' then markets[k]={} end
   local books=markets[k]
   if type(books[profession])~='table' then books[profession]={} end
   return books[profession]
  end
  function P:SaveRecipeQuote(s,id,v)
   local wall=read(time)
   if not positive(id) or not validAmount(wall) or wall==0 or not v.at then return end
   local levels={}
   if v.rows and v.rows[1] then
    for _,row in ipairs(v.rows) do
     if not positive(row.q) or not validAmount(row.price) or row.price==0 then return end
     if levels[#levels-1]==row.price then
      levels[#levels]=levels[#levels]+row.q
     elseif #levels>=128 then
      levels.more=true;break
     else
      levels[#levels+1]=row.price;levels[#levels+1]=row.q
     end
    end
   elseif v.reason=='No listings' then levels.empty=true
   else return end
   local quotes=ledger(self,s.profession)
   levels.at=wall-math.max(0,math.floor(GetTime()-v.at))
   if not quotes[id] then
    local n,oldest,key=0,math.huge
    for item,sample in pairs(quotes) do
     local stamp=type(sample)=='table' and validAmount(sample.at) and sample.at or 0
     if stamp<oldest then oldest,key=stamp,item end
     n=n+1
    end
    if n>=1024 and key then quotes[key]=nil end
   end
   quotes[id]=levels
  end
  local function unpackQuote(q,wall,now)
   if type(q)~='table' or not validAmount(q.at) or q.at<=0 or q.at>wall then return end
   local at=now-(wall-q.at)
   if q.empty==true and #q==0 then return {at=at,reason='No listings'} end
   if #q<2 or #q>128 or #q%2~=0 then return end
   local rows,prev={},0
   for i=1,#q,2 do
    if not validAmount(q[i]) or q[i]<=prev or not validAmount(q[i+1]) or q[i+1]==0 then return end
    rows[#rows+1]={price=q[i],q=q[i+1]};prev=q[i]
   end
   rows.more=q.more==true
   return {at=at,rows=rows}
  end
  function P:RestoreRecipeQuotes(s)
   local wall,now=read(time),GetTime()
   if not validAmount(wall) then return end
   local quotes=ledger(self,s.profession)
   for id in pairs(s.wanted) do
    local v=unpackQuote(quotes[id],wall,now)
    if v then
     s.data[id]=v;s.at=math.min(s.at or now,v.at)
    end
   end
   if not s.at then return end
   s.complete=true;s.running=false;s.restored=true;s.house=s.field.house
   s.field=nil;s.wanted=nil
   self.recipeVisit.completed[s.profession]=s
   return true
  end
 end
 local function quoteAge(age)
  if age<60 then return age..'s' end
  if age<3600 then return math.floor(age/60)..'m' end
  if age<86400 then return math.floor(age/3600)..'h' end
  return math.floor(age/86400)..'d'
 end
 local function profit(t,r,snapshot,cash)
  local req=ingredients(r)
  if not req then
   if r.incomplete then return nil,'Recipe incomplete' end
   if not positive(r.output) or not positive(r.yieldMin) then return nil,'Output unknown' end
   if r.yieldMin~=r.yieldMax then return nil,'Variable yield' end
   for _,part in ipairs(r.parts) do if part.alternative then return nil,'Choice of materials' end end
   return nil,'Missing recipe data'
  end
  local n=planned(t.book.state,r.id) or 1
  if current(t.book)==r and t.book.edit then n=math.max(1,t.book.edit) end
  if snapshot then n=1 end
  -- Only use a single source for a recipe. Keep a previously priced
  -- recipe visible until the new pass has all its inputs.
  local book=t.book
  local function ready(pass)
   if not pass then return false end
   local function available(id)
    local v=pass.data[id]
    return v and (v.rows or v.reason=='No listings')
   end
   if not available(r.output) then return false end
   for id,num in pairs(req) do if (not cash or cash[id].covered<num*n) and not available(id) then return false end end
   return true
  end
  local scan=snapshot
  if not scan then
   local rank=book.marketRank
   if ready(book.prices) then scan=book.prices
   elseif ready(book.quick) then scan=book.quick
   elseif rank and rank.complete and ready(rank) then scan=rank
   else scan=book.prices or book.quick and book.quick.data[r.output] and book.quick or rank end
  end
  if not scan then return nil,'Waiting for prices' end
  local function prices(id)
   if not scan.complete and not (scan.manual and scan.running or scan.quick) then return nil,book.checkNote and 'No price' or scan.running and 'Checking...' or 'Check all' end
   local v=scan.data[id]
   if not v then return nil,scan.running and 'Checking...' or (scan.section or scan.restored) and 'Not checked' or 'No listings' end
   return v.rows,v.reason,v.at
  end
  local sale,msg,at=prices(r.output)
  if not sale then return nil,msg end
  local cost=0
  for id,num in pairs(req) do
   local left=num*n
   if cash then
    left=left-cash[id].covered
    cost=cost+cash[id].paid
   end
   if left>0 then
    local rows,why,stamp=prices(id)
    if not rows then return nil,why end
    at=math.min(at,stamp)
    for _,v in ipairs(rows) do
     local take=math.min(left,v.q)
     cost=cost+take*v.price;left=left-take
     if left==0 then break end
    end
    if left>0 then return nil,rows.more and 'Refresh for this quantity' or 'Low supply' end
   end
  end
  local units=r.yieldMin*n
  local sales=sale[1].price*units
  if not validAmount(cost) or (cost==0 and not cash) or not validAmount(sales) or sales==0 then return nil,'Check values' end
  local rate=t.book.rate==15 and 15 or 5
  local fee=math.floor(sales/100)*rate+math.floor((sales%100)*rate/100)
  local net=sales-fee-cost
  local label=(net<0 and '-' or '+')..coins(math.abs(net),' ')
  return {net=net,margin=net/sales*100,roi=cost>0 and net/cost*100 or nil,cash=cash~=nil,units=units,each=sale[1].price,cost=cost,sales=sales,cut=fee,rate=rate,age=math.floor(GetTime()-at)},label
 end
 function P:RecipeMargin(t,r) return profit(t,r) end
 local function canPrice(p,s)
  return s and (p.tool==s.tool or not p.tool and s.field.recipeEdit and s.field.recipeEdit.tool==s.tool) and s.tool.book.prices==s and p.searchField==s.field and
   p.auctionOpen and not p.auctionPaused and not p.order and not p.tvActionFailed and not InCombatLockdown()
   and not p:TradeActive() and s.field.auctionVisit==p.auctionVisit and marketOK(p,s.field)
   and not (s.field.job and s.field.job.waiting)
 end
 -- Build a queue from the current view, retaining completed items when
 -- the player changes category or moves from a quick check to Check all.
 local function priceQueue(s,b)
  local seen,recipes={},{}
  s.ids={};s.pos=1;s.recipes={};s.pending={};s.checked=0
  s.view=b.items;s.lines=b.lines or 5;s.page=math.ceil(b.row/s.lines);s.loading=nil;s.wait=nil
  local function add(id)
   if s.data[id] then return 0 end
   if not seen[id] then s.ids[#s.ids+1]=id;seen[id]=#s.ids end
   return seen[id]
  end
  local function include(r)
   if not r or recipes[r.id] then return end
   recipes[r.id]=true
   local req=ingredients(r)
   if not req then return end
   s.recipes[#s.recipes+1]=r
   local pending={count=0}
   local function requirePrice(id)
    if add(id)==0 then return end
    pending.count=pending.count+1
    local list=s.pending[id] or {}
    list[#list+1]=pending;s.pending[id]=list
   end
   requirePrice(r.output)
   for id in pairs(req) do if id~=r.output then requirePrice(id) end end
   if pending.count==0 then s.checked=s.checked+1 end
  end
  include(current(b))
  for i=(s.page-1)*s.lines+1,s.page*s.lines do include(b.items[i]) end
  for _,r in ipairs(b.items) do include(r) end
  if not s.section then
   for _,r in ipairs(b.groups[b.group].items) do include(r) end
  end
 end
 local function publishPrices(p,s)
  local t=s.tool
  p.priceScan=nil;t.book.prices=nil;s.running=false
  -- If an item failed twice, keep the last valid sample and its age.
  -- An actual empty listing result always supersedes an old price.
  local previous=s.field.rank
  local missing=0
  for id,v in pairs(s.data) do
   if v.failed then
    missing=missing+1
    local old=previous and previous.complete and previous.data[id]
    if old and (old.rows or old.reason=='No listings') then
     s.data[id]=old;s.at=math.min(s.at,old.at)
    end
   end
  end
  if missing>0 then t.book.checkNote=missing==1 and '1 price unavailable' or missing..' prices unavailable' end
  if s.at and not s.section then
   if p.rankScan then p.rankScan.running=false;p.rankScan=nil end
   s.complete=true;s.finished=GetTime();s.house=s.field.house
   s.field.rank=s;p.recipeSnapshot=s
   s.field.ranks[s.profession]=s
   if missing>0 and s.field.quick then
    s.field.quick.resume=true
   else
    s.field.quick=nil;s.field.quickByProfession[s.profession]=nil;t.book.quick=nil
   end
   p.recipeVisit.completed[s.profession]=s
   if t.book.ranked then t.book.previousTop=true end
  elseif s.at and s.section then
   local f=s.field
   local old=f.rank
   local data,recipes={},{}
   local oldest=GetTime()
   -- Keep an item sample together with its original timestamp.
   for _,r in ipairs(t.book.groups[t.book.group].items) do
    if ingredients(r) then recipes[#recipes+1]=r end
   end
   if old and old.complete then
    for id,v in pairs(old.data) do
     data[id]=v;oldest=math.min(oldest,v.at)
    end
   end
   for id,v in pairs(s.data) do
    data[id]=v;oldest=math.min(oldest,v.at)
   end
   local incomplete=false
   local function checked(id)
    local v=data[id]
    return v and (v.rows or v.reason=='No listings')
   end
   for _,r in ipairs(recipes) do
    if not checked(r.output) then incomplete=true;break end
    for id in pairs(ingredients(r)) do
     if not checked(id) then incomplete=true;break end
    end
    if incomplete then break end
   end
   local rank={complete=true,section=incomplete,recipes=recipes,at=oldest,data=data,house=f.house,
    profession=s.profession,visit=s.visit}
   f.rank=rank;f.ranks[s.profession]=rank;p.recipeSnapshot=rank
   p.recipeVisit.completed[s.profession]=rank
   p.rankScan=nil
  end
  s.field=nil;s.tool=nil;s.ids=nil;s.pending=nil;s.key=nil;s.view=nil;s.retried=nil;s.borrowed=nil
  if p.tool==t then p:DrawTools() end
 end
 function P:PriceRecipes(t,section)
  if self.tool~=t or not t.book or t.book.edit then return end
  local b,f,api=t.book,self.searchField,C_AuctionHouse
  if not f or not f.market then return end
  if self.priceScan then
   local active=self.priceScan
   if active.tool~=t or section then return end
   if active.section then
    -- Promoting an automatic category check must refresh old quotes too.
    if active.borrowed then
     for id in pairs(active.borrowed) do active.data[id]=nil end
     active.borrowed=nil;active.at=nil
     for _,v in pairs(active.data) do active.at=math.min(active.at or v.at,v.at) end
    end
    active.section=false;active.reorder=true;b.quickDue=nil;b.checkNote=nil
   end
   self:DrawTools();return
  end
  if not api or not api.SendSearchQuery or not api.MakeItemKey or not api.IsThrottledMessageSystemReady then
   if not section then self:VoiceChannelNotice('Price checks are unavailable here.') end
   return
  end
  local now=GetTime()
  local scan={field=f,tool=t,visit=self.auctionVisit,data={},running=true,manual=true,
   profession=b.groups[b.group].name,section=section,retried={},deadline=now+120}
  -- Automatic checks fill holes in the selected category. Never use
  -- prior visits to seed an explicit full refresh.
  local rank=f.rank
  if section and rank and rank.complete then
   scan.borrowed={}
   for id,v in pairs(rank.data) do
    if v.rows or v.reason=='No listings' then
     scan.borrowed[id]=true;scan.data[id]=v
    end
   end
  end
  if f.quick and (section or f.quick.resume or b.checkNote or not rank or not rank.complete or rank.section) then
   for id,v in pairs(f.quick.data) do
    if (v.rows or v.reason=='No listings') and (section or now-v.at<900) then
     if scan.borrowed then scan.borrowed[id]=true end
     scan.data[id]=v;scan.at=math.min(scan.at or v.at,v.at)
    end
   end
  end
  priceQueue(scan,b)
  if section and not scan.ids[1] then return end
  if #scan.recipes==0 then
   if not section then self:VoiceChannelNotice('No recipes with fixed outputs and ingredients.') end
   return
  end
  b.prices=scan
  if not canPrice(self,scan) then
   b.prices=nil;b.checkNote='Auction House unavailable'
   self:DrawTools();return
  end
  if not section then b.showTop=nil end;b.pausedAt=nil;b.checkNote=nil;b.quickDue=nil
  self.priceScan=scan
  if not scan.ids[1] then publishPrices(self,scan);return end
  self:PollRecipePrices()
  if self.tool==t then self:DrawTools() end
 end
 function P:StopRecipePrices(reason)
  local s=self.priceScan
  if not s then return end
  s.running=false;self.priceScan=nil
  if reason and self.db then
   -- One small local diagnostic, no character names or draft contents.
   self.db.lastRecipePause={at=read(time),reason=reason,checked=s.checked,total=#s.recipes,
    category=s.section==true,item=s.id or s.ids[s.pos],misses=s.noReply or 0}
  end
  if s.tool.book.prices==s then
   local b=s.tool.book
   b.pausedAt=s.checked..' / '..#s.recipes
   b.prices=nil;b.checkNote=reason or 'Check stopped';b.quickDue=nil
   if s.field.quick and not s.section then s.field.quick.resume=true end
  end
 end
 local function storePrice(p,s,rows,reason)
  local now=GetTime()
  local failed=not rows and (reason=='No response' or reason=='Unavailable' or reason=='No item key' or reason=='Item loading')
  local id=s.id
  local t=s.tool
  if failed and not s.retried[id] then
   -- Give slow items a second chance at the back, never in a tight loop.
   s.retried[id]=true
   s.ids[#s.ids+1]=id
  else
   s.at=s.at or now
   -- A malformed or incomplete reply is not evidence a listing disappeared.
   local previous=s.field.rank
   local keep=not rows and reason~='No listings' and previous and previous.complete and previous.data[id]
   local entry={rows=rows,reason=not rows and reason or nil,at=now,failed=failed or not not keep}
   s.data[id]=entry
   if rows and rows[1] then pcall(p.RecordAsk,p,id,rows[1].price) end
   for _,pending in ipairs(s.pending[id] or {}) do
    pending.count=pending.count-1
    if pending.count==0 then s.checked=s.checked+1 end
   end
   s.pending[id]=nil
   if not entry.failed then
    p:SaveRecipeQuote(s,id,entry)
    local q=s.field.quick or {quick=true,data={}}
    s.field.quick=q;s.field.quickByProfession[s.profession]=q;t.book.quick=q;q.data[id]=entry
   end
  end
  s.noReply=failed and (s.noReply or 0)+1 or 0
  s.pos=s.pos+1;s.id=nil;s.key=nil;s.deadline=now+120;s.wait=nil
  if not s.received and (s.noReply>=8 or not s.ids[s.pos] and s.noReply>0 and not s.reorder and s.view==t.book.items) then
   p:StopRecipePrices(reason=='Item loading' and 'Item info unavailable' or 'No response from the Auction House')
   if p.tool==t then p:DrawTools() end
   return
  end
  if not failed then s.received=true end
  if not s.ids[s.pos] and not s.reorder and s.view==t.book.items then publishPrices(p,s);return end
  if p.tool==t then p:DrawTools() end
 end
 function P:RecipePriceEvent(event,arg)
  local s=self.priceScan
  if not s then return end
  if event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='AUCTION_HOUSE_CLOSED' or event=='PLAYER_LEAVING_WORLD'
    or event=='TRADE_SHOW' or event=='PLAYER_REGEN_DISABLED' then
   local message=({ADDON_ACTION_BLOCKED='WoW blocked PadChat',ADDON_ACTION_FORBIDDEN='WoW blocked PadChat',
    TRADE_SHOW='Trade opened',PLAYER_REGEN_DISABLED='Combat started'})[event]
   self:StopRecipePrices(message or 'Auction House closed');return
  end
  if not s.id or secretItem(arg) then return end
  local commodity=event=='COMMODITY_SEARCH_RESULTS_UPDATED'
  if not commodity and event~='ITEM_SEARCH_RESULTS_UPDATED' then return end
  if commodity and arg~=s.id or not commodity and keyStamp(arg)~=keyStamp(s.key) then return end
  if not canPrice(self,s) then self:StopRecipePrices('Auction view changed');return end
  local ok,rows,why=pcall(depth,s.id,s.key,commodity)
  if self.priceScan==s then storePrice(self,s,ok and rows or nil,ok and why or 'Unavailable') end
 end
 function P:PollRecipePrices()
  local s=self.priceScan
  local now=GetTime()
  if not s then
   local t=self.tool
   if not t or not t.book or InCombatLockdown() then return end
   local b=t.book
   if b.quickDue and now>=b.quickDue and not b.miss and not b.edit and not b.ranked and not self.topKey then
    b.quickDue=nil
    local snapshot=self.searchField and self.searchField.rank
    -- Reopening All with a partial snapshot must not start a whole scan.
    if not (snapshot and snapshot.complete and b.tab==1 and not b.filter) then
     self:PriceRecipes(t,true)
     return
    end
   end
   if (b.checkNote or b.quick or self.searchField and self.searchField.rank) and now>=(t.priceTick or 0) then
    t.priceTick=now+1;self:DrawTools()
   end
   return
  end
  if not canPrice(self,s) then self:StopRecipePrices('Auction view changed');return end
  if now>=s.deadline then self:StopRecipePrices('Auction House busy');self:DrawTools();return end
  local b=s.tool.book
  if s.id then
   if now>=s.timeout then storePrice(self,s,nil,'No response') end
   return
  end
  if s.reorder or b.items~=s.view or s.lines~=(b.lines or 5) or math.ceil(b.row/s.lines)~=s.page then
   if s.section and (b.edit or b.ranked or b.quickDue and now<b.quickDue) then
    if b.ranked then self:StopRecipePrices();b.checkNote=nil end
    return
   end
   b.quickDue=nil;s.reorder=nil
   priceQueue(s,b)
   if not s.ids[1] then publishPrices(self,s);return end
  end
  if now<(self.nextRecipePrice or 0) then return end
  local api=C_AuctionHouse
  local function waiting(label)
   if s.wait~=label then s.wait=label;self:DrawTools() end
  end
  if read(api.IsThrottledMessageSystemReady)~=true then waiting('Waiting for the Auction House');return end
  local id=s.ids[s.pos]
  local key=read(api.MakeItemKey,id)
  if not keyStamp(key) or key.itemID~=id then
   self.nextRecipePrice=now+.8;s.id=id;storePrice(self,s,nil,'No item key');return
  end
  -- Forever can ignore requests until it has the item's auction metadata.
  -- GetItemKeyInfo primes that cache. Give it time without spending queries.
  if api.GetItemKeyInfo and not read(api.GetItemKeyInfo,key) then
   if not s.loading then
    s.loading=now
    read(C_Item and C_Item.RequestLoadItemDataByID,id)
   end
   if now-s.loading<2 then
    self.nextRecipePrice=now+.15;waiting('Loading item information');return
   end
   s.loading=nil;s.id=id;storePrice(self,s,nil,'Item loading');return
  end
  self.nextRecipePrice=now+.8
  s.id=id;s.key=key;s.timeout=now+4;s.loading=nil
  if s.wait then s.wait=nil;self:DrawTools() end
  local ok,value=pcall(api.SendSearchQuery,key,{},true)
  if self.priceScan==s and s.id==id and (not ok or secretItem(value) or value==false) then storePrice(self,s,nil,'Unavailable') end
 end
 -- One shared AH snapshot per cooldown, processed in bounded slices. No
 -- full-house loops of SendSearchQuery, no trade or purchase calls.
 local function rankAllowed(p,s)
  return s and s.field==p.searchField and p.auctionOpen and p.auctionVisit==s.visit
   and not p.order and not p.tvActionFailed and not p.auctionPaused and not InCombatLockdown()
   and not p:TradeActive() and (p.tool and p.tool.book or s.field.recipeEdit) and marketOK(p,s.field)
   and not (s.field.job and s.field.job.waiting)
 end
 -- Rank one craft, independent of the quantity planned for shopping.
 local rankings={
  roi={label='Best investment',next='net',hint='Profit after fees divided by the cost of ingredients.'},
  net={label='Profit per craft',next='margin',hint='Coins left after ingredients and the auction fee.'},
  margin={label='Highest margin',next='roi',hint='Profit after fees divided by the selling price.'},
 }
 local function rankMode(b)
  local key=b.state.recipeRanking
  return rankings[key] and key or 'roi'
 end
 local function rankRows(t,s)
  local results={}
  if not s.complete then return results,0 end
  local priced=0
  for _,r in ipairs(s.recipes) do
   local info,label=profit(t,r,s)
   if info then
    priced=priced+1
    if info.net>0 then results[#results+1]={r=r,label=label,net=info.net,margin=info.margin,roi=info.roi} end
   end
  end
  local mode=rankMode(t.book)
  table.sort(results,function(x,y)
   if x[mode]~=y[mode] then return x[mode]>y[mode] end
   if x.net~=y.net then return x.net>y.net end
   return x.r.id<y.r.id
  end)
  while #results>5 do table.remove(results) end
  return results,priced
 end
 function P:StartRecipeRank(t)
  local f=self.searchField
  local api=C_AuctionHouse
  if not f or not f.market or not api or self.tool~=t or not t.book then return end
  local profession=t.book.groups[t.book.group].name
  f.ranks=f.ranks or {}
  local old=f.ranks[profession]
  f.rank=old
  if old and (old.running or old.complete) then return end
  local cache=self.recipeVisit.completed[profession] or self.recipeSnapshot
  if cache and cache.profession==profession and cache.visit==self.auctionVisit and cache.house==f.house then
   f.rank=cache;f.ranks[profession]=cache;return
  end
  self.recipeSnapshot=nil
  local s={field=f,visit=self.auctionVisit,profession=profession,recipes={},data={},wanted={},running=true,deadline=GetTime()+90}
  if not rankAllowed(self,s) then return end
  f.rank=s;f.ranks[profession]=s
  for _,r in ipairs(t.book.groups[t.book.group].items) do
    local req=ingredients(r)
    if req then
     s.recipes[#s.recipes+1]=r;s.wanted[r.output]=true
     for item in pairs(req) do s.wanted[item]=true end
    end
  end
  if #s.recipes==0 then s.running=false;s.note='No fixed yields';return end
  if self:RestoreRecipeQuotes(s) then return end
  -- Never request a full-house scan. A snapshot delivered by another
  -- scanner can also supply listings for this profession while we wait.
  self.rankScan=s;s.note='Checking recipes'
 end
 function P:RankEvent(event)
  local s=self.rankScan
  if not s then return end
  if event=='REPLICATE_ITEM_LIST_UPDATE' and not s.at and C_AuctionHouse.GetReplicateItemInfo then
   local n=read(C_AuctionHouse.GetNumReplicateItems)
   if validAmount(n) and n<=2000000 then
    s.n=n;s.at=GetTime();s.cursor=0;s.deadline=s.at+55
   end
  elseif event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' or event=='TRADE_SHOW'
   or event=='PLAYER_REGEN_DISABLED' or event=='AUCTION_HOUSE_CLOSED'
   or event=='REPLICATE_ITEM_LIST_UPDATE' and s.at then
   s.note='Scan interrupted';s.running=false;self.rankScan=nil
  end
 end
 local function readLot(s,i)
  local _,_,q,_,_,_,_,_,_,total,_,_,_,_,_,status,id,loaded=C_AuctionHouse.GetReplicateItemInfo(i)
  if not positive(id) or not s.wanted[id] then return end
  if not secretItem(status) and (status==1 or status==0 and validAmount(total) and total==0) then return end
  local v=s.data[id]
  if not v then v={at=s.at,levels={}};s.data[id]=v end
  if secretItem(status) or status~=0 or not validAmount(total) or not positive(q) or total%q~=0 or secretItem(loaded) or loaded~=true then v.reason='Incomplete';return end
  local unit=total/q
  v.levels[unit]=(v.levels[unit] or 0)+q
 end
 function P:PollRecipeRank()
  local s=self.rankScan
  if not s then return end
  local api=C_AuctionHouse
  local function stop(reason)
   self.rankScan=nil;s.running=false;s.note=reason
   if reason then s.data={} end
  end
  if not rankAllowed(self,s) or GetTime()>=s.deadline then stop('Choose Check all');return end
  if not s.at then return end
  if read(api.GetNumReplicateItems)~=s.n then stop('Listings changed');return end
  for i=s.cursor,math.min(s.cursor+159,s.n-1) do
   if not pcall(readLot,s,i) then stop('Scan interrupted');return end
   s.cursor=i+1
  end
  if s.cursor<s.n then s.note='Checking '..math.floor(s.cursor*100/s.n)..'%';return end
  for id,v in pairs(s.data) do
   if not v.reason then
    v.rows={}
    for price,q in pairs(v.levels) do v.rows[#v.rows+1]={price=price,q=q} end
    table.sort(v.rows,function(a,b)return a.price<b.price end)
    if v.rows[1] then
     pcall(self.RecordAsk,self,id,v.rows[1].price)
     self:SaveRecipeQuote(s,id,v)
    end
   end
   v.levels=nil
  end
  stop();s.complete=true
  -- Reuse the finished snapshot on re-opening PadChat at this same auction
  -- house. Never retain a field, the draft, or any pending request.
  s.house=s.field.house;s.field=nil;s.wanted=nil;self.recipeSnapshot=s
  self.recipeVisit.completed[s.profession]=s
  self:DrawTools()
 end
 -- Passive observations only. An open listing disappearing is not a sale.
 local function recentSale(v,now)
  return type(v)=='table' and positive(v.id) and positive(v.qty) and validAmount(v.at)
   and v.at<=now and now-v.at<30*86400
 end
 -- All history belongs to the current character. Never infer a paid price
 -- from a listing, an expired auction or a quote without a success event.
 do
  -- A PO belongs to one character. It is local to PadChat and never sent.
  local function numberOrder(state,r)
   if not positive(r.po) then
    state.nextPO=(positive(state.nextPO) and state.nextPO or 0)+1
    r.po=state.nextPO
   end
  end
  local function orderName(n) return string.format('PO-%04d',n) end
  local function references(ids)
   local labels={}
   for i,n in ipairs(ids or {}) do
    if i>3 then labels[i]='+'..(#ids-3)..' more';break end
    labels[i]=orderName(n)
   end
   return table.concat(labels,'  ')
  end
  -- Keep unspent lots separate from the receipts. Split costs by cumulative
  -- copper, so portions always add back to the original amount paid.
  local function stockFor(state,now)
   local lots=type(state.costLots)=='table' and state.costLots or {}
   for i=#lots,1,-1 do
    local v=lots[i]
    if type(v)~='table' or not positive(v.id) or not positive(v.qty)
     or not validAmount(v.used) or v.used>=v.qty or not validAmount(v.at)
     or v.at>now or now-v.at>30*86400 or type(v.orders)~='table'
     or v.total~=nil and not validAmount(v.total) then table.remove(lots,i) end
   end
   state.costLots=lots
   return lots
  end
  local function addLot(lots,id,name,qty,total,at,ids,craft)
   lots[#lots+1]={id=id,name=name,qty=qty,total=total,used=0,at=at,orders=ids,craft=craft}
   if #lots>1000 then table.remove(lots,1) end
  end
  local function allocate(lots,needs,untilTime,requireFull)
   local sum,complete,seen,ids,changes=0,true,{},{},{}
   local crafted=false
   for id,qty in pairs(needs) do
    for _,v in ipairs(lots) do
     if v.id==id and v.at<=untilTime and v.used<v.qty then
      local take=math.min(qty,v.qty-v.used)
      local function share(n) return math.floor(v.total*n/v.qty+.5) end
      if v.total then sum=sum+share(v.used+take)-share(v.used) else complete=false end
      if v.craft=='recipe' then crafted='recipe' elseif v.craft and not crafted then crafted=true end
      for _,po in ipairs(v.orders) do
       if positive(po) and not seen[po] then seen[po]=true;ids[#ids+1]=po end
      end
      changes[v]=take
      qty=qty-take
      if qty==0 then break end
     end
    end
    if qty>0 then complete=false end
   end
   if requireFull and not complete then return end
   for v,take in pairs(changes) do v.used=v.used+take end
   table.sort(ids)
   return complete and sum or nil,ids,crafted
  end
  local function knownRecipe(p,spell,id,name)
   local found
   for _,book in pairs(library(p)) do
    if type(book)=='table' then for _,r in ipairs(book) do
     if type(r)=='table' and (spell and r.id==spell or not spell and
       (id and r.output==id or not id and r.name==name)) then
      if found or type(r.parts)~='table' or not ingredients(r) then return end
      found=r
     end
    end end
   end
   if not found and spell then
    for _,r in ipairs(history(p)) do
     if type(r)=='table' and r.id==spell and type(r.parts)=='table' and ingredients(r) then return r end
    end
   end
   return found
  end
  -- Only a successful player cast with a learned, fixed recipe can make
  -- a batch. Recipes with unknown input prices keep an unpriced lot.
  function P:RecordCraft(unit,cast,spell)
   if not self.db or secretItem(unit) or unit~='player' or not positive(spell)
    or not auctionText(cast) or not auctionText(read(UnitGUID,'player')) or InCombatLockdown() then return end
   -- Skip unrelated casts without scanning large profession books.
   local cache=self.craftSpells
   local books=library(self)
   if not cache or cache.books~=books then
    cache={books=books};self.craftSpells=cache
    for _,book in pairs(books) do
     if type(book)=='table' then for _,known in ipairs(book) do
      if type(known)=='table' and positive(known.id) then cache[known.id]=true end
     end end
    end
   end
   if not cache[spell] and self.viewedRecipe~=spell then return end
   local r=knownRecipe(self,spell)
   if not r then return end
   local state,now=preferences(self),read(time)
   if not validAmount(now) or state.lastCraftCast==cast then return end
   local lots=stockFor(state,now)
   local total,ids=allocate(lots,ingredients(r),now)
   state.lastCraftCast=cast
   addLot(lots,r.output,itemName(r.output) or r.name,r.yieldMin,total,now,ids,true)
  end
  local function costSale(p,lots,sale)
   -- The expiry date excludes older mail discovered after new purchases.
   local cutoff=math.min(sale.at,sale.expiry-30*86400+90)
   local id=sale.id
   local available=false
   for _,v in ipairs(lots) do
    if v.used<v.qty and v.at<=cutoff and (sale.id and sale.id==v.id or not sale.id and v.name==sale.name) then
     if id and id~=v.id then return end
     id=v.id;available=true
    end
   end
   if available then
    local sum,ids,crafted=allocate(lots,{[id]=sale.qty},cutoff)
    sale.id=id;sale.cost=sum;sale.orders=ids
    if sum then sale.basis=crafted=='recipe' and 'Recipe' or crafted and 'Craft' or 'Purchase' end
    return
   end
   -- A missed craft may be inferred only from a unique recipe and fully
   -- covered paid inputs. Keep this distinct from observed batches.
   local r=knownRecipe(p,nil,id,sale.name)
   if not r then return end
   local n=math.ceil(sale.qty/r.yieldMin)
   local needs=ingredients(r)
   for item,num in pairs(needs) do needs[item]=num*n end
   local cost,ids=allocate(lots,needs,cutoff,true)
   if not cost then return end
   local qty=n*r.yieldMin
   sale.cost=math.floor(cost*sale.qty/qty+.5);sale.orders=ids;sale.basis='Recipe'
   if qty>sale.qty then addLot(lots,r.output,sale.name,qty-sale.qty,cost-sale.cost,cutoff,ids,'recipe') end
  end
  local function ledger(p,now)
   local state=preferences(p)
   local rows=type(state.receipts)=='table' and state.receipts or {}
   for i=#rows,1,-1 do
    local r=rows[i]
    if type(r)~='table' or not validAmount(r.at) or r.at>now or now-r.at>30*86400
      or not positive(r.qty) or not validAmount(r.total) or not validAmount(r.cut)
      or r.cut>r.total or not auctionText(r.name) or not (r.kind=='sold' or r.kind=='buy') then table.remove(rows,i)
    elseif not validAmount(r.cost) then r.cost=nil end
   end
   while #rows>500 do table.remove(rows) end
   for i=#rows,1,-1 do
    if rows[i].kind=='buy' then numberOrder(state,rows[i]) end
   end
   state.receipts=rows
   return rows
  end
  local function namedItem(name)
   local api=C_Item or {}
   local id=read(api.GetItemInfoInstant or GetItemInfoInstant,name)
   if positive(id) and (itemName(id) or ''):lower()==name:lower() then return id end
  end
  local function image(id,fallback)
   local icon=positive(id) and read(C_Item and C_Item.GetItemIconByID,id)
   return {browse=true,icon=positive(icon) and icon~=134400 and icon or fallback or 134939}
  end
  -- Seller mail may have only a name. Resolve artwork from finished items
  -- in this character's books without assigning inferred IDs to receipts.
  local function productIcon(id)
   local api=C_Item or {}
   local icon=read(api.GetItemIconByID,id)
   if positive(icon) and icon~=134400 then return icon end
   local instant=api.GetItemInfoInstant or GetItemInfoInstant
   if instant then
    local ok,item,_,_,_,texture=pcall(instant,id)
    if ok and positive(item) and item==id and positive(texture) and texture~=134400 then return texture end
   end
  end
  local function reportImages(p)
   local names,icons={},{}
   for _,book in pairs(library(p)) do
    if type(book)=='table' then for _,recipe in ipairs(book) do
     if type(recipe)=='table' and positive(recipe.output) and auctionText(recipe.name) then
      local key,id=recipe.name:lower(),recipe.output
      if names[key]==nil then names[key]=id elseif names[key]~=id then names[key]=false end
      if positive(recipe.icon) and recipe.icon~=134400 then icons[id]=recipe.icon end
     end
    end end
   end
   return function(id,name)
    if not positive(id) and auctionText(name) then id=names[name:lower()] end
    if not positive(id) then return image(nil) end
    local icon=productIcon(id) or icons[id]
    return {browse=true,icon=icon or 134939,reportID=id,missingIcon=not icon}
   end
  end
  function P:DecorateSearch(row)
   local name=row.label
   local seen=self.itemHistory and self.itemHistory[name:lower()]
   local id=seen and seen.id or namedItem(name)
   local art=seen and seen.art or image(id)
   if not id and row.material then id=row.material;art=image(id) end
   local n=id and read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
   row.result=art
   row.detail=(row.pinned and 'Pinned' or 'Recent')..(validAmount(n) and '    In bags  '..n or '')
   if seen and seen.at and seen.minimum then
    local mins=math.floor(math.max(0,GetTime()-seen.at)/60)
    row.detail=row.detail..'    '..(mins==0 and 'Just seen' or mins..'m ago')
    row.seen=coins(seen.minimum,' ')
    if seen.qty then row.detail=row.detail..'    '..seen.qty..' listed' end
   elseif not id then row.detail=row.detail..'    Search term' end
  end
  function P:NoteMarketItems(rows)
   self.itemHistory=self.itemHistory or {}
   local stored=self.itemHistory
   local keep={}
   for _,name in ipairs(recentSearches) do keep[name:lower()]=true end
   for _,name in ipairs(self:SearchPins()) do if auctionText(name) then keep[name:lower()]=true end end
   for name in pairs(stored) do if not keep[name] then stored[name]=nil end end
   local seen={}
   for _,r in ipairs(rows) do
    if r.commodity and r.historyID and r.minimum then self:RecordAsk(r.historyID,r.minimum) end
    local name=r.label:lower()
    if keep[name] and r.result and r.result.browse then
     if seen[name] then stored[name]=nil
     else
      local art=r.result
      if not art.icon or art.icon==134400 then art=image(r.historyID) end
      stored[name]={id=r.historyID,art=art,minimum=r.minimum,qty=r.quantity,at=GetTime()}
      seen[name]=true
     end
    end
   end
  end
  function P:SaveOrderReceipt(o)
   local now=read(time)
   if o.receipted or not validAmount(now) or not auctionText(read(UnitGUID,'player')) or not positive(o.job.id)
    or not positive(o.qty) or not validAmount(o.total) or o.total==0 then return end
   local rows=ledger(self,now)
   o.receipted=true
   table.insert(rows,1,{kind='buy',id=o.job.id,name=itemName(o.job.id) or o.name or o.job.text,
    qty=o.qty,total=o.total,cut=0,at=now})
   local state=preferences(self)
   numberOrder(state,rows[1])
   -- Cover repeat AH visits before the mailbox has been opened. Replace
   -- pending orders with actual remaining attachments on an inbox refresh.
   if type(state.waitingMail)~='table' then state.waitingMail={} end
   local previous=state.waitingMail[o.job.id]
   local before=previous and positive(previous.qty) and validAmount(previous.at) and now-previous.at<86400 and previous.qty or 0
   local total
   if before==0 then total=o.total
   elseif validAmount(previous.total) then total=previous.total+o.total end
   state.waitingMail[o.job.id]={qty=before+o.qty,at=now,total=total}
   rows[501]=nil
  end
  -- Use the buyer's amount paid, never the asking price. Match distinct
  -- identical messages by multiplicity, including after an inbox refresh.
  local function readInvoice(i,now)
   local kind,name,_,bid,_,deposit,cut,_,_,_,qty=GetInboxInvoiceInfo(i)
   if secretItem(kind) or kind~='buyer' and kind~='seller' or not auctionText(name)
    or not validAmount(bid) or bid==0 or secretItem(qty) or qty~=nil and not positive(qty) then return end
   local _,_,_,_,_,_,days=GetInboxHeaderInfo(i)
   if secretItem(days) or type(days)~='number' or not (days>=0 and days<=31) then return end
   local expiry=now+math.floor(days*86400+.5)
   if kind=='buyer' then
    local id
    if GetInboxItem then
     local item,attached,_,count=GetInboxItem(i,1)
     if positive(attached) and auctionText(item) and item==name then
      id=attached
      if qty==nil and positive(count) then qty=count end
     end
    end
    id=id or namedItem(name)
    if not id or not positive(qty) then return end
    return {kind='buy',name=name,id=id,qty=qty,total=bid,at=now,expiry=expiry,cut=0}
   end
   if validAmount(cut) and cut<=bid and validAmount(deposit) then
    return {kind='sold',name=name,id=namedItem(name),at=now,expiry=expiry,qty=qty or 1,total=bid,cut=cut,deposit=deposit}
   end
  end
  local function sameMail(r,v)
   return r.kind==v.kind and r.qty==v.qty and r.total==v.total and r.cut==v.cut
    and (v.kind=='buy' and r.id==v.id or v.kind=='sold' and r.name==v.name and r.deposit==v.deposit)
    and validAmount(r.expiry) and math.abs(r.expiry-v.expiry)<=10
  end
  local function orderWindow(r,v)
   return r.kind=='buy' and not r.expiry and not r.parts and r.id==v.id
    and math.abs(v.expiry-30*86400-r.at)<=120
  end
  local function receiveOrder(state,rows,lots,v)
   for i=#rows,1,-1 do
    local r=rows[i]
    if orderWindow(r,v) and r.qty==v.qty and r.total==v.total then
     r.expiry=v.expiry
     addLot(lots,r.id,v.name,v.qty,v.total,v.at,{r.po})
     return r
    end
   end
   numberOrder(state,v)
   v.mailOnly=true
   table.insert(rows,1,v)
   addLot(lots,v.id,v.name,v.qty,v.total,v.at,{v.po})
   return v
  end
  -- A short delivery alone proves nothing. Reconcile only if all unspent
  -- pieces add back to BOTH the quantity and amount of one confirmed order.
  local function joinDeliveries(rows,lots)
   local fresh={}
   for _,v in ipairs(lots) do
    if not v.craft and v.used==0 and #v.orders==1 then fresh[v.orders[1]]=v end
   end
   local joined={}
   for i=#rows,1,-1 do
    local r=rows[i]
    if r.kind=='buy' and not r.expiry and not r.parts then
     local pieces,qty,paid={},0,0
     for j=#rows,1,-1 do
      local v=rows[j]
      if v.mailOnly and not joined[v] and fresh[v.po] and orderWindow(r,v)
       and v.qty<r.qty and v.total<r.total then
       pieces[#pieces+1]=v;qty=qty+v.qty;paid=paid+v.total
       if qty>=r.qty or paid>=r.total then break end
      end
     end
     if qty==r.qty and paid==r.total then
      r.parts=pieces
      for _,v in ipairs(pieces) do
       fresh[v.po].orders={r.po};joined[v]=true;v.po=nil;v.mailOnly=nil
      end
     end
    end
   end
   if next(joined) then
    for i=#rows,1,-1 do if joined[rows[i]] then table.remove(rows,i) end end
   end
  end
  -- No mail is opened, changed or collected. No sender or subject is saved.
  function P:ReadSaleMail()
   local now=read(time)
   local n=read(GetInboxNumItems)
   if not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player')) or not positive(n)
    or not GetInboxInvoiceInfo or not GetInboxHeaderInfo then return end
   local rows,state=ledger(self,now),preferences(self)
   local lots=stockFor(state,now)
   local used,inbox,newBuy={},{},false
   for i=1,math.min(100,n) do
    local v=read(readInvoice,i,now)
    if v then inbox[#inbox+1]=v end
   end
   table.sort(inbox,function(a,b) return a.expiry<b.expiry end)
   for _,v in ipairs(inbox) do
    local found
    for _,r in ipairs(rows) do
     if not used[r] and sameMail(r,v) then found=r;break end
     if v.kind=='buy' and r.parts then
      for _,piece in ipairs(r.parts) do
       if not used[piece] and sameMail(piece,v) then found=piece;break end
      end
      if found then break end
     end
    end
    if not found then
     if v.kind=='buy' then found=receiveOrder(state,rows,lots,v);newBuy=true
     else
      costSale(self,lots,v)
      table.insert(rows,1,v)
     end
    end
    used[found or v]=true
   end
   if newBuy then joinDeliveries(rows,lots) end
   while #rows>500 do table.remove(rows) end
  end
  -- Auctionator's optional account history is for context only. It has
  -- no receipt or character identity and never contributes to profit.
  local function askingPrices(id)
   if not positive(id) or type(AUCTIONATOR_POSTING_HISTORY)~='table' then return end
   local rows=AUCTIONATOR_POSTING_HISTORY[tostring(id)]
   if type(rows)~='table' or secretItem(rows) then return end
   local last
   for i=#rows,math.max(1,#rows-30),-1 do
    local v=rows[i]
    if not secretItem(v) and type(v)=='table' and validAmount(v.price) and v.price>0 then
     if last and last~=v.price then return 'Auctionator asking prices    '..coins(v.price,' ')..'  >  '..coins(last,' ') end
     last=v.price
    end
   end
   if last then return 'Auctionator asking price    '..coins(last,' ') end
  end
  local function signed(n)
   return (n<0 and '|cffff8c79-' or '|cff7fffa0+')..coins(math.abs(n),' ')..'|r'
  end
  local function canView(p)
   return p.open and p.searchField and p.searchField.auction and p:SearchFieldReady() and not p:StudioModal()
    and not p.order and not p.voiceCapture and not p.tvActionFailed
  end
  -- Never book an estimate as a payment. Use a unique, fixed recipe
  -- and keep the first complete comparison separate from the ledger cost.
  local function comparison(p,rows,sale)
   if sale.cost then return end
   if validAmount(sale.estimate) and (sale.estimateSource=='Paid average' or sale.estimateSource=='AH prices') then
    return sale.estimate
   end
   local r=knownRecipe(p,nil,sale.id or namedItem(sale.name),sale.name)
   if not r then return end
   local history=preferences(p).askHistory
   local market=sale.cut==math.floor(sale.total*15/100) and sale.cut~=math.floor(sale.total*5/100) and 'neutral' or 'local'
   local book=type(history)=='table' and history[market]
   local sum,source=0,'Paid average'
   for item,num in pairs(ingredients(r)) do
    local qty,paid=0,0
    for _,v in ipairs(rows) do
     if v.kind=='buy' and v.id==item and v.at<=sale.at then qty=qty+v.qty;paid=paid+v.total end
    end
    local need=num*sale.qty/r.yieldMin
    if qty>=need then
     sum=sum+paid/qty*need
    else
     local points=book and book[item]
     if type(points)~='table' then return end
     local price,distance=nil,86401
     for _,pt in pairs(points) do
      if type(pt)=='table' and validAmount(pt.at) and validAmount(pt.price) and pt.price>0 then
       local diff=math.abs(pt.at-sale.at)
       if diff<distance then price,distance=pt.price,diff end
      end
     end
     if not price then return end
     sum=sum+price*need;source='AH prices'
    end
   end
   sum=math.floor(sum+.5)
   if not validAmount(sum) then return end
   sale.estimate=sum;sale.estimateSource=source
   return sum
  end
  local amounts={10000,100,1}
  function P:ReceiptCost(row,position)
   if not canView(self) or not row.receipt then return end
   local r=row.receipt
   local s={amount=r.cost or row.suggested or 0,receipt=r,art=row.result,position=position,suggested=not r.cost and row.suggested,source=r.estimateSource}
   local buttons={}
   local function back() self:AuctionReport('ahSales',position) end
   for i,name in ipairs({'Gold','Silver','Copper','Save total cost'}) do
    local j=i
    buttons[i]={label=name,price='',run=function()
     if not canView(self) or not self.tool or self.tool.items~=buttons then return end
     if j==4 then r.cost=s.amount;r.basis='Manual';back() else self:AuctionMove(self.tool,'right') end
    end}
   end
   for _,v in ipairs(buttons) do v.cost=s end
   self:Tools('Total cost for this sale',buttons,false,back,'ahCost')
  end
  local reportNames={ahSales='Sales',ahBought='Purchases',ahSummary='Overview',ahActive='Listed',ahSell='Sell check'}
  local reportOrder={'ahSales','ahBought','ahSummary','ahActive','ahSell'}
  -- Cash flow books purchases once, when their invoice is seen. Profit
  -- matches costs only to sold units, even when bought in another period.
  local function overview(p,rows,now)
   local field=p.searchField
   local span=field.reportDays or 30
   local o={sales=0,buys=0,gross=0,fees=0,spent=0,known=0,paid=0,cost=0}
   for _,r in ipairs(rows) do
    if now-r.at<span*86400 then
     if r.kind=='buy' then
      o.buys=o.buys+1;o.spent=o.spent+r.total
     else
      o.sales=o.sales+1;o.gross=o.gross+r.total;o.fees=o.fees+r.cut
      if r.cost and (r.basis=='Craft' or r.basis=='Purchase' or r.basis=='Manual') then
       o.known=o.known+1;o.paid=o.paid+r.total-r.cut;o.cost=o.cost+r.cost
      end
     end
    end
   end
   o.received=o.gross-o.fees
   local function change(n) return n==0 and coins(0,' ') or signed(n) end
   o.balance=change(o.received-o.spent)
   o.period=span==1 and 'Last 24 hours' or 'Last '..span..' days'
   o.detail=o.sales..(o.sales==1 and ' sale' or ' sales')..'    /    '..o.buys..(o.buys==1 and ' purchase' or ' purchases')
   local list={}
   local function period(back)
    if canView(p) and p.searchField==field and p.tool and p.tool.items==list and not InCombatLockdown() then
     field.reportDays=(back and {[30]=1,[1]=7,[7]=30} or {[30]=7,[7]=1,[1]=30})[span]
     p:AuctionReport('ahSummary',p.tool.index)
    end
   end
   local function nextPeriod() period(false) end
   local function line(label,price,note)
    list[#list+1]={label=label,price=price,note=note,overview=o,run=nextPeriod}
   end
   o.periodStep=period
   line('Gross sales',coins(o.gross,' '),'Sales before fees. Dates use the first time PadChat saw each receipt.')
   line('Auction fees',change(-o.fees),'Fees from sale receipts. Returned deposits are excluded.')
   line('Received after fees',coins(o.received,' '),'Gross sales minus auction fees, before subtracting purchases.')
   line('Spent on purchases',change(-o.spent),'All recorded purchases, including items you still own.')
   local label=o.sales==o.known and 'Profit on sold items' or 'Profit on '..o.known..' of '..o.sales..' sales'
   line(label,o.known>0 and change(o.paid-o.cost) or o.sales>0 and 'Cost unknown' or 'No sales',
    o.known>0 and ('After fees  '..coins(o.paid,' ')..'     Minus known costs  '..coins(o.cost,' '))
     or o.sales>0 and 'No confirmed costs. Select a sale in Sales to enter its cost.' or 'Open your mailbox to record new auction receipts.')
   return list
  end
  -- Comparisons only. Never select a buy row or populate a post from here.
  local function compare(p,row)
   local t=p.tool
   if not canView(p) or not t or t.items[t.index]~=row or not p.searchField.market then return end
   if row.slot and not sameSlot(row.slot) then
    p:AuctionReport('ahSell',t.index)
    p:VoiceChannelNotice('Bag changed. Check your selection again.');return
   end
   p:RequestMarket(row.query,row.compareID)
  end
  local function sellReport(p,rows,now)
   local list,seen,paid={},{},{}
   -- Preview one unit from the oldest unspent lot. Never consume a lot
   -- until a craft or sale is recorded. Item ID alone cannot price gear.
   local nextLot={}
   if validAmount(now) then
    for _,lot in ipairs(stockFor(preferences(p),now)) do
     if not nextLot[lot.id] then nextLot[lot.id]=lot end
    end
   end
   for _,r in ipairs(rows) do
    if r.kind=='buy' and positive(r.id) and positive(r.qty) and positive(r.total) then
     local old=paid[r.id]
     if not old or old.at<r.at then paid[r.id]=r end
    end
   end
   local api=C_Container or {}
   for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
    local n=read(api.GetContainerNumSlots,bag)
    for i=1,validAmount(n) and math.min(n,512) or 0 do
     local v=read(bagSlot,bag,i)
     local info=v and read(api.GetContainerItemInfo,bag,i)
     if type(info)=='table' and not secretItem(info) and not secretItem(info.isBound) and not info.isBound
      and not secretItem(info.isLocked) and not info.isLocked and not seen[v.link] then
      local id=tonumber(v.link:match('item:(%d+)'))
      local name=v.label:sub(2,-2)
      if positive(id) and auctionText(name) then
       seen[v.link]=true
       local last=paid[id]
       local row={label=name,query=name,compareID=id,result=image(id),slot=v,caption='Last paid per unit',
        detail='Check listings before posting in WoW.',note='WoW checks if this item can be sold.',
        price=last and coins(math.floor(last.total/last.qty+.5),' ') or 'Unknown'}
       if last then row.detail='Last purchase by item ID   /   '..math.floor(math.max(0,now-last.at)/86400)..'d ago' end
       local lot=nextLot[id]
       if lot and lot.total then
        row.unitCost=math.floor(lot.total*(lot.used+1)/lot.qty+.5)-math.floor(lot.total*lot.used/lot.qty+.5)
        row.caption=lot.craft=='recipe' and 'Inferred cost' or lot.craft and 'Craft cost' or 'Paid per unit'
        row.price=coins(row.unitCost,' ')
        row.detail='Next tracked unit by item ID   /   Compare to check profit'
       end
       row.run=function() compare(p,row) end
       list[#list+1]=row
      end
     end
    end
   end
   table.sort(list,function(a,b)return a.label<b.label end)
   if #list==0 then list[1]={label='No bag items to compare',caption='Bags',price='—',detail='Check your bags and reopen this tab.',note='Bound items are excluded when known.',run=function()end} end
   return list
  end
  local function activeReport(p,picture)
   local list={}
   for _,row in ipairs(p.activeListings or {}) do
    local label=itemName(row.id) or row.name or 'Item '..row.id
    list[#list+1]={label=label..'   x'..row.qty,price=row.price and coins(row.price,' ') or 'Bid only',result=picture(row.id,row.name),
     detail='Active at last check this visit',caption='Buyout',note='Listed prices do not count as sales.',run=function()end}
   end
   for i,row in ipairs(list) do
    local own=p.activeListings[i]
    row.query=itemName(own.id) or own.name
    if row.query then
     row.compareID=own.id
     row.run=function() compare(p,row) end
    end
   end
   table.sort(list,function(a,b)return a.label<b.label end)
   if #list==0 then
    list[1]={label=p.activeListings and 'No active auctions seen' or 'Open Auctions in WoW to load listings',price='—',
     detail='No sale is inferred from a missing listing.',caption='Listed',note='Only mailbox receipts count towards income.',run=function()end}
   end
   return list
  end
  function P:AuctionReport(tab,position,prior)
   if not canView(self) then return end
   local f=self.searchField
   f.positions=f.positions or {}
   local now=read(time) or 0
   local list,rows={},ledger(self,now)
   local picture=tab~='ahSell' and tab~='ahSummary' and reportImages(self)
   if tab=='ahSummary' or tab=='ahActive' or tab=='ahSell' then
    list=tab=='ahSummary' and overview(self,rows,now) or tab=='ahSell' and sellReport(self,rows,now) or activeReport(self,picture)
    if prior then
     for i,v in ipairs(list) do
      if v.compareID==prior.compareID and v.query==prior.query and
       (not prior.slot or v.slot and prior.slot.link==v.slot.link) then position=i;break end
     end
    end
    self:Tools(reportNames[tab],list,false,nil,tab,nil,nil,math.min(position or 1,#list))
    return
   end
   local sum,count,inferred=0,0,0
   local gross,fees,estimates,extra=0,0,0,0
   for _,r in ipairs(rows) do
    if tab=='ahSales' and r.kind=='sold' or tab=='ahBought' and r.kind=='buy' then
     local paid=r.total-r.cut
     if not r.id then r.id=namedItem(r.name) end
     local v={label=(r.po and orderName(r.po)..'   ' or '')..r.name..'   x'..r.qty,receipt=r,result=picture(r.id,r.name),price=coins(paid,' ')}
     if r.kind=='sold' then
      gross=gross+r.total;fees=fees+r.cut
      if r.cost then
       if r.basis=='Recipe' then inferred=inferred+1 end
       v.price=(r.basis=='Recipe' and 'Est. ' or '')..signed(paid-r.cost)
       count=count+1;sum=sum+paid-r.cost
      else
       v.suggested=read(comparison,self,rows,r)
       if v.suggested then
        extra=extra+paid-v.suggested;estimates=estimates+1
        v.price='Est. '..signed(paid-v.suggested)
       else v.price='Received  '..coins(paid,' ') end
      end
     else sum=sum+paid end
     v.run=function()
      if self.tool and self.tool.items==list and r.kind=='sold' then
       self:ReceiptCost(v,self.tool.index)
      end
     end
     list[#list+1]=v
    end
   end
   local receipts=#list
   if tab=='ahSales' then
    -- Historical quantities have no invoice ID. Never sum them with receipts.
    local counts,covered,older={},{},{}
    for _,v in ipairs(list) do
     local r=v.receipt
     covered[r.name]=true
     if v.result.reportID then covered[v.result.reportID]=true end
    end
    for _,v in pairs(preferences(self).observedSales or {}) do
     if recentSale(v,now) then counts[v.id]=(counts[v.id] or 0)+v.qty end
    end
    for id,qty in pairs(counts) do
     local name=itemName(id)
     if not name then
      for _,book in pairs(library(self)) do
       for _,recipe in ipairs(book) do if recipe.output==id then name=recipe.name;break end end
      end
     end
     if not covered[id] and not covered[name] then
      older[#older+1]={historyID=id,missingName=not name,historyQty=qty,
       label=(name or 'Item '..id)..'   x'..qty,result=picture(id,name),price='No receipt',run=function() end}
     end
    end
    table.sort(older,function(a,b) return a.label<b.label end)
    for _,v in ipairs(older) do list[#list+1]=v end
   end
   local total=#list
   if total==0 then list[1]={label=tab=='ahSales' and 'Visit the mailbox to record completed sales.' or 'Visit your mailbox to record auction purchases.',run=function() end} end
   local summary={sum=sum,count=count,total=total,receipts=receipts,inferred=inferred,
    gross=gross,fees=fees,received=gross-fees,estimates=estimates,projected=sum+extra}
   for _,v in ipairs(list) do v.summary=summary end
   self:Tools(tab=='ahSales' and 'Sales' or 'Purchases',list,false,nil,tab,nil,nil,math.min(position or 1,#list))
  end
  function P:ReportMove(t,action)
   if t.auction=='ahSummary' and (action=='channel' or action=='suggest') then
    return t.items[1].overview.periodStep(action=='channel')
   elseif t.auction=='ahCost' then
    local s=t.items[1].cost
    local unit=amounts[t.index]
    if unit and (action=='left' or action=='right' or action=='channel' or action=='suggest' or action=='delete') then
     local delta=({left=-1,right=1,channel=-10,suggest=10})[action]
     s.amount=math.max(0,math.min(99999999999,delta and s.amount+delta*unit or 0))
     s.suggested=nil;self:DrawTools()
    end
   elseif action=='left' or action=='right' then
    for i,tab in ipairs(reportOrder) do
     if tab==t.auction then
      return self:AuctionReport(reportOrder[(i-1+(action=='left' and -1 or 1))%#reportOrder+1])
     end
    end
   end
  end
  local function reportTabs(p,t)
   local h=p.toolHeader
   if not h.reportTabs then
    h.reportTabs={}
    for i,tab in ipairs(reportOrder) do
     local title=reportNames[tab]
     local b=p.NewFrame('Button',nil,h)
     b:SetSize(102,36);b:SetPoint('TOPLEFT',(i-1)*107,-1)
     b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
     b.text=toolText(b,3,0,96,36,15,'CENTER');b.text:SetText(title)
     b.tab=tab
     b:SetScript('OnClick',function(btn)
      if canView(p) and p.tool and reportNames[p.tool.auction] and p.tool.auction~=btn.tab then
       p:AuctionReport(btn.tab)
      end
     end)
     h.reportTabs[i]=b
    end
   end
   p.toolHeading:Hide()
   for _,b in ipairs(h.reportTabs) do p:PaintKey(b,false,t.auction==b.tab);b:Show() end
   if t.auction=='ahSummary' then
    p.toolPage:SetText('')
    if not h.period then
     local b=p.NewFrame('Button',nil,h)
     b:SetSize(195,36);b:SetPoint('TOPLEFT',545,-1)
     b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
     b.text=toolText(b,3,0,189,36,15,'CENTER')
     b:SetScript('OnClick',function()
      if p.tool and p.tool.auction=='ahSummary' then p.tool.items[1].run() end
     end)
     h.period=b
    end
    h.period.text:SetText(t.items[1].overview.period..'   >')
    p:PaintKey(h.period,false,false);h.period:Show()
    return
   elseif t.auction=='ahActive' or t.auction=='ahSell' then
    p.toolPage:SetText(t.index..' / '..#t.items);return
   end
   p.toolPage:SetText('30 days     '..(t.items[1].summary.total>0 and t.index..' / '..#t.items or ''))
  end
  -- Load only visible missing data. Keep the selection and receipt intact.
  local function requestArt(p,t)
   for _,button in ipairs(p.toolButtons) do
    local row=button:IsShown() and t.items[button.index]
    local art=row and row.result
    local id=art and art.reportID
    if id and (art.missingIcon or row.missingName) then
     t.reportLoads=t.reportLoads or {}
     if t.reportLoads[id]==nil then
      t.reportLoads[id]=true
      read(C_Item and C_Item.RequestLoadItemDataByID,id)
     end
    end
   end
  end
  function P:ReportItemLoaded(id,success)
   local t=self.tool
   if not positive(id) or not t or not t.reportLoads or not t.reportLoads[id] then return end
   t.reportLoads[id]=false
   if secretItem(success) or not success or not canView(self) then return end
   local icon,name=productIcon(id),itemName(id)
   local changed=false
   for _,row in ipairs(t.items) do
    local art=row.result
    if art and art.reportID==id then
     if icon and art.missingIcon then art.icon=icon;art.missingIcon=nil;changed=true end
     if name and row.missingName then
      row.label=name..'   x'..row.historyQty;row.missingName=nil;changed=true
     end
    end
   end
   if changed and self.tool==t and not InCombatLockdown() then self:DrawTools() end
  end
  function P:ReportHints(t,row,ps)
   requestArt(self,t)
   local pick=self:PadGlyph('PAD1',ps and 'Cross' or 'A')
   local back=self:PadGlyph('PAD2',ps and 'Circle' or 'B')
   local s=row.cost
   if s then
    local r=s.receipt
    self.channel:SetText('Sales  /  Cost')
    self.toolHeading:SetText('Total cost for '..r.qty..' sold');self.toolPage:SetText('')
    marketSummary(self,s.art,r.name,'After fee   '..coins(r.total-r.cut,' ')..'    /    Cost   '..coins(s.amount,' '),'Profit if saved',signed(r.total-r.cut-s.amount))
    local nums={math.floor(s.amount/10000),math.floor(s.amount/100)%100,s.amount%100}
    for i=1,4 do
     local line=self.toolButtons[i] and self.toolButtons[i].price
     if line then line:SetText(i==4 and coins(s.amount,' ') or '<    '..nums[i]..'    >') end
    end
    self.hint:SetText('Up / Down  Choose      Left / Right  Adjust      '..pick..(t.index==4 and ' Save' or ' +1')..'     '..back..' Cancel')
    self.hint2:SetText((ps and 'L1 / R1' or 'LB / RB')..'  Adjust by 10       '..(ps and 'Square' or 'X')..'  Reset')
    self.keyboardHint:SetText(s.suggested and (s.source=='AH prices' and 'Includes saved AH prices near the receipt date. Save only if you know the cost.' or 'Estimated from average purchase prices. Verify before saving.') or s.receipt.orders and #s.receipt.orders>0 and ('Orders    '..references(s.receipt.orders)) or 'Include materials and any lost deposits. Save only the cost of the units sold.')
    return
   end
   if t.auction=='ahSummary' then
    local o=row.overview
    self.channel:SetText('Auction House  /  Overview')
    reportTabs(self,t)
    marketSummary(self,image(nil,133784),'Sales and purchases',o.detail,'Net gold change',o.balance)
    self.hint:SetText((ps and 'L1 / R1' or 'LB / RB')..' or '..pick..'  Period      Left / Right  Tabs      '..back..'  Back')
    self.hint2:SetText(t.index==5 and 'Profit uses only matched or manually entered costs. Estimates are excluded.'
     or 'Net gold change = received after fees minus all purchases.')
    fitMoney(self.keyboardHint,row.note,728,16)
    return
   end
   if t.auction=='ahActive' or t.auction=='ahSell' then
    self.channel:SetText('Auction House  /  '..reportNames[t.auction])
    reportTabs(self,t)
    marketSummary(self,row.result,row.label,row.detail,row.caption,row.price)
    self.hint:SetText((row.query and self.searchField.market and pick..'  Compare     ' or '')..'Left / Right  Tabs      '..back..'  Back')
    self.hint2:SetText(#t.items>5 and (ps and 'L1 / R1  Page     ' or 'LB / RB  Page     ')..row.note or row.note)
    self.keyboardHint:SetText(row.query and not self.searchField.market and 'Open Market from the Buy tab to compare prices.'
     or t.auction=='ahSell' and 'Use Sell in WoW to post. Item variants may differ.'
     or 'Open Auctions in WoW to refresh. Expired and cancelled items can disappear.')
    return
   end
   local sales=t.auction=='ahSales'
   local totals=row.summary
   local r=row.receipt
   if sales and totals.receipts>0 then
    fitMoney(self.channel,'30d received   '..coins(totals.received,' '),342)
    if clipped(self.channel,342) then self.channel:SetText('30d  '..coins(totals.received,'')) end
   else self.channel:SetText('Auction House  /  '..(sales and 'Sales' or 'Purchases')) end
   reportTabs(self,t)
   self.hint:SetText((r and sales and pick..(r.cost and '  Review cost      ' or '  Set cost      ') or '')..'Left / Right  Tabs      '..back..'  Back')
   self.hint2:SetText(sales and 'Open your mailbox before collecting auction gold.' or 'Purchases from PadChat and auction mail.')
   self.keyboardHint:SetText('Up / Down  Move     '..(ps and 'L1 / R1' or 'LB / RB')..'  Page')
   if sales and totals.receipts>0 then
    local covered=totals.count+totals.estimates
    local profit=covered==0 and 'No costs matched' or
     ((totals.inferred+totals.estimates>0 and 'Est. profit ' or 'Profit ')..covered..'/'..totals.receipts..'  '..signed(totals.projected))
    fitMoney(self.keyboardHint,'30d sold  '..coins(totals.gross,' ')..'    Fees  '..coins(totals.fees,' ')..'    '..profit,732)
    if clipped(self.keyboardHint,732) then self.keyboardHint:SetText('30d sold  '..coins(totals.gross,'')..'    '..profit) end
   end
   if not r then
    if row.result then
     marketSummary(self,row.result,row.label,'Sold count only. Sale price unknown.','Profit','Unknown')
     local context=read(askingPrices,row.historyID)
     if context then (totals.receipts>0 and self.hint2 or self.keyboardHint):SetText(context) end
    else self.preview:SetText(row.label) end
    return
   end
   local age=math.floor(((read(time) or r.at)-r.at)/86400)
   local when=age==0 and 'Seen today' or 'Seen '..age..'d ago'
   local net=r.total-r.cut
   if sales then
    marketSummary(self,row.result,row.label,'Sold  '..coins(r.total,' ')..'     Fee  '..coins(r.cut,' '),'After fee',coins(net,' '))
    local cost=r.cost or row.suggested
    if cost then
     local basis=({Craft='Crafted',Recipe='Inferred',Purchase='Resale',Manual='Manual'})[r.basis] or r.estimateSource or when
     local approx=not r.cost or r.basis=='Recipe'
     local line=(approx and 'Est. cost  ' or 'Cost  ')..coins(cost,' ')..(approx and '    Est. profit  ' or '    Profit  ')..signed(net-cost)
     local refs=references(r.orders)
     fitMoney(self.hint2,basis..'   '..line..(refs~='' and '    '..refs or ''),732)
     if clipped(self.hint2,732) then self.hint2:SetText(basis..'   '..line) end
    else
     self.hint2:SetText(when..'    No matching costs. Proceeds counted, profit excluded.')
    end
   else
    marketSummary(self,row.result,row.label,when..'    /    Average each  '..coins(math.floor(r.total/r.qty+.5),' '),'Paid',coins(r.total,' '))
    self.hint2:SetText('Total paid     '..coins(totals.sum,' '))
   end
  end
 end
 function P:ObserveRecipeSales()
  local now=read(time)
  if not self.db or not validAmount(now) or not auctionText(read(UnitGUID,'player')) then return end
  local api=C_AuctionHouse
  local rows=read(api and api.GetOwnedAuctions)
  if type(rows)~='table' or secretItem(rows) then return end
  local state=preferences(self)
  local sold=type(state.observedSales)=='table' and state.observedSales or {}
  local status=Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
  local active=Enum and Enum.AuctionStatus and Enum.AuctionStatus.Active or 0
  local listed={}
  for _,v in ipairs(rows) do
   if not secretItem(v) and type(v)=='table' and not secretItem(v.status) and v.status==active
    and positive(v.quantity) and not secretItem(v.itemKey) and type(v.itemKey)=='table' and positive(v.itemKey.itemID) then
    listed[#listed+1]={id=v.itemKey.itemID,qty=v.quantity,price=validAmount(v.buyoutAmount) and v.buyoutAmount>0 and v.buyoutAmount or nil}
   end
  end
  if self.auctionOpen then self.activeListings=listed end
  for _,row in ipairs(rows) do
   if not secretItem(row) and type(row)=='table' and not secretItem(row.status) and row.status==status
     and validAmount(row.auctionID) and row.auctionID>0 and positive(row.quantity)
     and not secretItem(row.itemKey) and type(row.itemKey)=='table' and positive(row.itemKey.itemID)
     and not sold[row.auctionID] then
    sold[row.auctionID]={id=row.itemKey.itemID,qty=row.quantity,at=now}
   end
  end
  local ids={}
  for id,v in pairs(sold) do
   if validAmount(id) and recentSale(v,now) then ids[#ids+1]=id else sold[id]=nil end
  end
  if #ids>1000 then
   table.sort(ids,function(a,b) return sold[a].at>sold[b].at or sold[a].at==sold[b].at and a>b end)
   for i=1001,#ids do sold[ids[i]]=nil end
  end
  state.observedSales=sold
  if self.tool and self.tool.book then self.tool.book.seller=nil end
 end
 -- Optional local Wowfah Sync data. Only accept a fresh, matching market.
 local function demandFeed(feed,now,rate)
  if type(feed)~='table' or type(feed.p)~='table' or not validAmount(feed.at)
    or now<feed.at or now-feed.at>36*3600 then return end
  local region=({'US','KR','EU','TW','CN'})[read(GetCurrentRegion) or 0]
  local faction=read(UnitFactionGroup,'player')
  local rules=Enum and Enum.GameRule
  local active=C_GameRules and C_GameRules.IsGameRuleActive
  if not region or not rules or not active or not rules.PvPRuleset or not rules.RPRuleset then return end
  local pvp,rp=read(active,rules.PvPRuleset),read(active,rules.RPRuleset)
  if type(pvp)~='boolean' or type(rp)~='boolean' then return end
  if rate==15 then faction='Blackwater' elseif faction~='Alliance' and faction~='Horde' then return end
  local mode=pvp and (rp and 'RP-PvP' or 'PvP') or (rp and 'RP' or 'Normal')
  if feed.house==region..' '..mode..' '..faction then return feed.p end
 end
 local function topSeller(b)
  local now=read(time)
  if not validAmount(now) then return end
  local g,rate=b.groups[b.group],b.rate
  local cache=b.seller
  if cache and cache.group==g and cache.rate==rate and cache.source==WowfahPrices and now-cache.at<30 then return cache end
  local ok,feed=pcall(demandFeed,WowfahPrices,now,rate)
  if not ok then feed=nil end
  local sold,totals=b.state.observedSales,{}
  if type(sold)=='table' then
   for _,v in pairs(sold) do
    if recentSale(v,now) then totals[v.id]=(totals[v.id] or 0)+v.qty end
   end
  end
  local best={group=g,rate=rate,source=WowfahPrices,at=now,qty=0}
  for _,r in ipairs(g.items) do
   local id=r.output
   if positive(id) then
    local v=feed and feed[id]
    local daily=type(v)=='table' and type(v[1])=='number' and v[1]>0 and v[3]
    local estimated=type(daily)=='number' and daily>0 and daily<1e9
    local qty=estimated and daily or totals[id] or 0
    if qty>0 and (estimated and not best.estimated or estimated==best.estimated and qty>best.qty or not best.id) then
     best.id,best.name,best.qty,best.estimated=id,r.name,qty,estimated
    end
   end
  end
  b.seller=best
  return best
 end
 -- Rankings can be redrawn while the mouse is down. Follow a recipe, never
 -- a screen position or a translated name. Restored price rows can belong
 -- to a previous copy of the book, so resolve the ID in the current one.
 local function rankPick(p,btn)
  local t,f=p.tool,p.searchField
  local b,s=t and t.book,f and f.rank
  if not b or b.edit or b.miss or not s or not s.complete or not s.best
   or not btn.pick or s.best[btn.slot]~=btn.pick or not btn:IsShown()
   or not p.recipePanel:IsShown() or not p.recipePanel.rank:IsShown()
   or s.visit~=p.auctionVisit or s.house~=f.house or s.profession~=b.groups[b.group].name
   or s.mode~=rankMode(b) or s.rate~=b.rate or p.tvActionFailed or p.auctionPaused
   or p.order or f.recipeEdit or f.job and f.job.waiting or not marketOK(p,f) then return end
  return btn.pick
 end
 local function jumpToPick(p,btn,press)
  if not press or press.tool~=p.tool or press.field~=p.searchField or rankPick(p,btn)~=press.pick then return end
  local box=p.recipePanel.recipeInput
  if GetCurrentKeyBoardFocus()==box then
   box:ClearFocus()
   if GetCurrentKeyBoardFocus() or p.tool~=press.tool or p.searchField~=press.field or rankPick(p,btn)~=press.pick then return end
  end
  local b=press.tool.book
  local function find(items)
   for i,r in ipairs(items) do
    if r.id==press.id and r.output==press.output then return i end
   end
  end
  local all=find(b.groups[b.group].items)
  if not all then return end
  local pos=not b.previousTop and find(b.items)
  if not pos then
   if b.filter then b.filter=nil;table.remove(b.tabs,1) end
   selectTab(b,1,press.id)
   pos=all
  end
  p.topKey=nil;p.repeatAction=nil;p.model.stickBlocked=true
  b.showTop=nil;b.slot=nil;b.row=pos;b.right=true
  p:LoadBookSelection(press.tool)
 end
 local function rankButton(p,side,i)
  local btn=p.NewFrame('Button',nil,side)
  btn.slot=i;btn:SetPoint('TOPLEFT',4,-62-(i-1)*52);btn:SetSize(238,48)
  local hover=btn:CreateTexture(nil,'HIGHLIGHT')
  hover:SetAllPoints();hover:SetColorTexture(.42,.8,1,.16)
  btn.mark=btn:CreateTexture(nil,'OVERLAY')
  btn.mark:SetPoint('LEFT');btn.mark:SetSize(3,40);btn.mark:SetColorTexture(1,.8,.3,1)
  btn:SetScript('OnEnter',function(b)
   side.hover=b;side.note:SetText('Click to view ingredients')
  end)
  local function leave(b)
   if side.hover==b then side.hover=nil;side.note:SetText(side.info or '') end
   b.press=nil
  end
  btn:SetScript('OnLeave',leave);btn:SetScript('OnHide',leave)
  btn:SetScript('OnMouseDown',function(b,key)
   p:NoteInput(false)
   local v=key=='LeftButton' and rankPick(p,b)
   b.press=v and {pick=v,tool=p.tool,field=p.searchField,id=v.r.id,output=v.r.output} or nil
  end)
  btn:SetScript('OnClick',function(b,key)
   local press=b.press;b.press=nil
   if key=='LeftButton' then jumpToPick(p,b,press) end
  end)
  return btn
 end
 local function rankPanel(p,t,panel)
  local s=p.searchField.rank
  if not p.searchField.market or not s then if panel.rank then panel.rank:Hide() end;return end
  local mode=rankMode(t.book)
  if s.complete and (not s.best or s.mode~=mode or s.rate~=t.book.rate) then
   s.mode=mode
   s.best,s.priced=rankRows(t,s);s.rate=t.book.rate
  end
  local results=s.best or {}
  local age=s.at and math.floor(GetTime()-s.at) or 0
  local info=s.note or ((s.priced or 0)..' / '..#s.recipes..' priced   '..quoteAge(age)..' ago')
  if t.book.prices then
   local scan=t.book.prices
   info=(scan.section and 'Category  ' or 'Profession  ')..scan.checked..' / '..#scan.recipes
  elseif t.book.checkNote then info=t.book.quick and 'Partial check  /  Resume' or 'Partial check  /  Check again' end
  if t.book.showTop then
   if s.best and #results>0 and not t.book.prices and not p.topKey and not t.book.edit and not (p.browseKeys and p.browseKeys.PAD1) then
    local top={}
    for i,v in ipairs(results) do top[i]=v.r end
    t.book.showTop=nil;t.book.previousTop=nil;t.book.ranked=true;t.book.items=top;t.book.row=1;t.book.right=false
    p:LoadBookSelection(t);return true
   end
   if not t.book.prices then p.keyboardHint:SetText(s.note or 'No positive margins in the priced recipes.') end
  end
  local left,right=p.frame.GetLeft and p.frame:GetLeft(),p.frame.GetRight and p.frame:GetRight()
  local w=UIParent.GetWidth and UIParent:GetWidth() or 0
  local scale=p.frame.GetScale and p.frame:GetScale() or 1
  local onRight=right and w/scale-right>262
  if not onRight and (not left or left<262) then
   if panel.rank then panel.rank:Hide() end
   if t.book.showTop and s.note and not t.book.prices then p.keyboardHint:SetText(info) end
   return
  end
  local side=panel.rank
  if not side then
   side=p.NewFrame('Frame',nil,panel);side:SetSize(246,416);panel.rank=side
   local bg=side:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.035,.05,.085,.97)
   local strip=side:CreateTexture(nil,'ARTWORK');strip:SetPoint('TOPLEFT');strip:SetSize(246,3);strip:SetColorTexture(.92,.7,.36,1)
   side.title=toolText(side,10,10,226,24,17,'CENTER');side.title:SetTextColor(1,.83,.41)
   side.sub=toolText(side,8,36,230,22,14,'CENTER')
   side.note=toolText(side,8,328,230,22,14,'CENTER')
   side.seller=toolText(side,8,355,230,22,15,'CENTER')
   side.seller:SetTextColor(1,.83,.41)
   side.product=toolText(side,10,381,164,23,15,'LEFT')
   side.units=toolText(side,173,381,63,23,15,'RIGHT')
   side.units:SetTextColor(.53,1,.67)
   side.lines={}
   for i=1,5 do
    local name=toolText(side,10,64+(i-1)*52,164,22,15,'LEFT')
    local percent=toolText(side,177,64+(i-1)*52,58,22,15,'RIGHT')
    percent:SetTextColor(1,.83,.41)
    local skill=toolText(side,10,86+(i-1)*52,95,21,14,'LEFT')
    skill:SetTextColor(.76,.84,.96)
    local value=toolText(side,10,86+(i-1)*52,225,21,15,'RIGHT')
    value:SetTextColor(.53,1,.67);side.lines[i]={name,value,skill,percent,button=rankButton(p,side,i)}
   end
  end
  side:ClearAllPoints();side:SetPoint(onRight and 'LEFT' or 'RIGHT',p.frame,onRight and 'RIGHT' or 'LEFT',onRight and 10 or -10,0)
  fit(side.title,'Top 5 / '..rankings[mode].label,226)
  side.sub:SetText((mode=='roi' and 'Return on cost' or 'Sale margin')..'  •  '..t.book.rate..(t.book.assumed and '% assumed' or '% fee'))
  side.info=info
  side.note:SetText(side.hover and not p:PadHints() and 'Click to view ingredients' or info)
  local ok,best=pcall(topSeller,t.book)
  if not ok then best=nil end
  side.seller:SetText(best and best.estimated and 'Top seller  /  Est. per day' or 'Your top seller  /  30 days')
  local product=best and best.id and (itemName(best.id) or best.name)
  local qty=product and best.qty
  side.product:SetSize(qty and 164 or 226,23)
  fit(side.product,product or 'No sales seen yet',qty and 164 or 226)
  side.units:SetText(qty and (qty<.1 and '<0.1' or qty<10 and string.format('%.1f',qty):gsub('%.0$','') or tostring(math.floor(qty+.5))) or '')
  for i,line in ipairs(side.lines) do
   local v=results[i]
   local btn=line.button
   if btn.pick~=v then btn.press=nil end
   btn.pick=v
   if v and not t.book.edit then
    if v.r.id==current(t.book).id then btn.mark:Show() else btn.mark:Hide() end
    btn:Show()
   else btn.press=nil;btn:Hide() end
   local percentage=v and marginLabel(mode=='roi' and v.roi or v.margin) or ''
   if v and mode=='roi' and v.roi>=100000 then percentage='>99k%' end
   local w=mode=='roi' and 82 or 58
   line[4]:ClearAllPoints();line[4]:SetPoint('TOPLEFT',235-w,-64-(i-1)*52)
   line[4]:SetSize(w,22);line[4]:SetText(percentage)
   local space=v and 222-w or 225
   line[1]:SetSize(space,22)
   fit(line[1],v and i..'. '..v.r.name or i==1 and (s.note or 'No profitable recipes') or '',space)
   local value=v and v.label or ''
   fitMoney(line[2],value,225,15)
   local width=line[2].GetStringWidth and line[2]:GetStringWidth()+5 or 126
   fit(line[3],v and width<188 and short(v.r.profession or '',13) or '',math.max(0,math.min(95,225-width)))
  end
  side:Show()
 end
 local function planPriority(book)
  local state=book.state
  local priority,seen={},{}
  for _,group in ipairs(book.groups) do
   for _,r in ipairs(group.items) do
    if planned(state,r.id) and not seen[r.id] then
     priority[#priority+1]=r;seen[r.id]=true
    end
   end
  end
  local order=type(state.planOrder)=='table' and state.planOrder or {}
  table.sort(priority,function(x,y)
   local a,b=tonumber(order[x.id]) or 0,tonumber(order[y.id]) or 0
   return a<b or a==b and x.id<y.id
  end)
  return priority
 end
 -- Preview only. Never spend a receipt or change realized sales by browsing.
 -- Stock order matches Supply: bags, inbox, pending purchases, personal bank.
 function P:RecipeCash(t,r)
  local book=t.book
  if book.ranked or book.edit then return end
  local state,req,now=book.state,ingredients(r),read(time)
  if not req or not validAmount(now) then return end
  local crafts=planned(state,r.id) or 1
  local cash,any={},false
  for id,num in pairs(req) do
   local need=num*crafts
   local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
   local have,_,mail,bank=self:Supply(id,bags,need,0,false)
   if not have then return end
   local receipt=type(state.waitingMail)=='table' and state.waitingMail[id]
   local pending=receipt and validAmount(receipt.at) and now>=receipt.at and now-receipt.at<86400
    and positive(receipt.qty) and receipt.qty or 0
   local inbox=mail-pending
   local row={covered=0,paid=0}
   cash[id]=row
   local function charge(v,start,n)
    if n>0 and v and validAmount(v.total) then
     local function part(k) return math.floor(v.total*k/v.qty+.5) end
     row.paid=row.paid+part(start+n)-part(start)
     row.covered=row.covered+n
    end
   end
   local fromFirst=math.min(need,bags+inbox)
   charge(receipt,0,math.min(need-fromFirst,pending))
   -- Preview the selected recipe against the current FIFO lots. Browsing
   -- other saved batches never spends the carried stock or its cost basis.
   local left=fromFirst+bank
   local mailUnknown=math.max(0,fromFirst-bags)
   if left>0 and type(state.costLots)=='table' then
    for _,v in ipairs(state.costLots) do
     if type(v)=='table' and v.id==id and positive(v.qty) and validAmount(v.used) and v.qty>v.used
      and validAmount(v.at) and v.at<=now and now-v.at<=30*86400 then
      local n=math.min(left,v.qty-v.used)
      charge(v,v.used,n)
      left=left-n;mailUnknown=math.max(0,mailUnknown-n)
      if left==0 then break end
     end
    end
   end
   row.covered=row.covered+math.max(0,left-mailUnknown)
   if row.covered>0 then any=true end
  end
  if any then return profit(t,r,nil,cash) end
 end
 -- At the bank, allocate shared stock once across all plans. A confirmed
 -- receipt is already represented in waitingMail until the inbox is read.
 function P:BankCraftList()
  local state=preferences(self)
  local list={byID={}}
  if not next(state.plan) then return list end
  if not self.bankGroups then self.bankGroups=index(self) end
  local recipes=planPriority({groups=self.bankGroups,state=state})
  for _,r in ipairs(recipes) do
   local used={}
   for _,part in ipairs(r.parts) do
    if not part.alternative and positive(part.item) and positive(part.qty) then
     used[part.item]=(used[part.item] or 0)+part.qty*state.plan[r.id]
    end
   end
   for id,qty in pairs(used) do
    local row=list.byID[id]
    if not row then
     local bags=read(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)
     row={id=id,name=itemName(id) or ('Item '..id),bags=bags,need=0,take=0,uses={}}
     list.byID[id]=row
    end
    local _,stored,mail,take=self:Supply(id,row.bags,qty,row.need,false)
    if take and take>0 then
     if row.take==0 then list[#list+1]=row end
     row.uses[#row.uses+1]={name=r.name,qty=take}
     row.take=row.take+take
    end
    row.bank=stored;row.mail=mail;row.need=row.need+qty
   end
  end
  table.sort(list,function(a,b)return a.name<b.name or a.name==b.name and a.id<b.id end)
  return list
 end
 -- The bank grid uses recycled item buttons. Only read their live identity,
 -- never modify the native buttons, their scripts or the focus manager.
 do
  local function personal(p)
   if not p.bankOpen or not p.db or p.open or p.padInactive or p.tvActionFailed or p.conflictingAddon
    or InCombatLockdown() or p.auctionOpen or p.order or p.addonNav or p.voiceCapture or p.voiceField
    or p:StudioModal() or p:TradeActive() or GetCurrentKeyBoardFocus() or p:HasNumberOverride()
    or auctionVisible(p.optionsFrame) or auctionVisible(p.voiceOptionsFrame) or auctionVisible(p.reloadPrompt)
    or auctionVisible(StackSplitFrame) or auctionVisible(GuildBankFrame) or auctionVisible(MerchantFrame)
    or auctionVisible(MailFrame) or auctionVisible(TradeFrame) or auctionVisible(AuctionHouseFrame)
    or not auctionVisible(BankFrame)
    or not auctionVisible(BankFrame.BankPanel) then return end
   local kind=Enum and Enum.BankType and Enum.BankType.Character
   if kind and BankFrame:GetActiveBankType()==kind and
    (not C_Bank or not C_Bank.CanUseBank or C_Bank.CanUseBank(kind)) then return kind end
  end
  local function carried(b,parent)
   if not parent or b.containerFrame~=parent or not auctionVisible(parent) or not b.GetBagID or not b.GetID then return end
   if parent==ContainerFrameCombinedBags then return true end
   for n=1,(NUM_CONTAINER_FRAMES or 13) do
    if parent==_G['ContainerFrame'..n] then return true end
   end
  end
  local function ownedTab(panel,kind,bag)
   if secretItem(bag) or not (bag==(BANK_CONTAINER or -1) or positive(bag) and bag>(NUM_BAG_SLOTS or 4)) then return end
   local ids=read(C_Bank and C_Bank.FetchPurchasedBankTabIDs,kind)
   if type(ids)=='table' and #ids>0 then
    for _,id in ipairs(ids) do if id==bag then return true end end
    return
   end
   for _,tab in ipairs(panel.purchasedBankTabData or {}) do if tab.ID==bag then return true end end
  end
  local function slot(p,kind)
   kind=kind or personal(p)
   local mgr=GamepadMode and GamepadMode.FrameControlsManager
   local nav=SmartNavigation
   if not kind or not mgr or not mgr.isUIFocused or not nav or nav.bindingActive==false or nav.isCursorSuspended
    or nav.IsCursorHidden and nav:IsCursorHidden() or nav.GetAlpha and nav:GetAlpha()==0
    or not C_Container or not C_Container.UseContainerItem then return nil,'focus' end
   if CursorHasItem and CursorHasItem() or GetCursorInfo and GetCursorInfo() or SpellIsTargeting and SpellIsTargeting()
    or IsShiftKeyDown and IsShiftKeyDown() or IsControlKeyDown and IsControlKeyDown() or IsAltKeyDown and IsAltKeyDown()
    or IsKeyDown and (IsKeyDown('PADLTRIGGER') or IsKeyDown('PADRTRIGGER')) then return nil,'busy' end
   local b
   if nav.GetCurrentButton then b=nav:GetCurrentButton() else b=nav.currentButton end
   if secretItem(b) or not auctionVisible(b) or b.blockSmartNavClick or not b.GetParent
    or b.IsEnabled and not b:IsEnabled() then return nil,'button' end
   local panel,parent=BankFrame.BankPanel,b:GetParent()
   local bag,i,deposit
   if parent==panel and b.GetBankTabID and b.GetContainerSlotID and b.GetBankType then
    if not b.isInitialized or b:GetBankType()~=kind then return nil,'panel' end
    bag,i=b:GetBankTabID(),b:GetContainerSlotID()
    if not ownedTab(panel,kind,bag) then return nil,'tab' end
   elseif carried(b,parent) then
    -- Restrict the deposit path to live backpack/bag buttons at an accessible personal bank.
    if not C_Bank or not C_Bank.CanUseBank then return nil,'access' end
    bag,i,deposit=b:GetBagID(),b:GetID(),true
    if not validAmount(bag) or bag>(NUM_BAG_SLOTS or 4) then return nil,'bag' end
   else return nil,'other' end
   local size=read(C_Container.GetContainerNumSlots,bag)
   if not positive(i) or not positive(size) or i>size then return nil,'slot' end
   local info=C_Container.GetContainerItemInfo(bag,i)
   if secretItem(info) or not info or not positive(info.itemID) or not positive(info.stackCount)
    or secretItem(info.isLocked) or info.isLocked or secretItem(info.isFiltered) or info.isFiltered then return nil,'empty-or-locked' end
   if not deposit and (secretItem(b.itemInfo) or not b.itemInfo or secretItem(b.itemInfo.itemID) or secretItem(b.itemInfo.stackCount)
    or b.itemInfo.itemID~=info.itemID or b.itemInfo.stackCount~=info.stackCount) then return nil,'updating' end
   return {button=b,bag=bag,slot=i,id=info.itemID,count=info.stackCount,deposit=deposit,kind=kind}
  end
  local function matches(a,b)
   return a and b and a.button==b.button and a.bag==b.bag and a.slot==b.slot and a.id==b.id and a.count==b.count
    and a.deposit==b.deposit and a.kind==b.kind
  end
  local function free(p)
   local v=p.db.voiceOptions
   if p:ControllerOpenBinding()=='PAD3' or v and v.enabled and p:VoicePadButton(v.pad)=='PAD3' then return false end
   local action=GetBindingAction('PAD3',true)
   -- Forever's UI fallthrough catcher can bind the face buttons to an empty click.
   if action=='CLICK :LeftButton' or action=='CLICK :' or action=='CLICK ' then return true end
   return not action or action=='' or action=='CLICK PadChatBankToBags:LeftButton' or action=='PadChatBankToBags'
    or action=='CLICK InputFunctionBindingButton_PAD3:LeftButton' or action=='CLICK InputFunctionBindingButton_PAD3:'
    or action=='CLICK InputFunctionBindingButton_PAD3'
    or action==GetBindingAction('PAD3',false) and not action:match('^CLICK ') and not action:match('^PADCHAT_')
  end
  function P:EndBankAssist()
   self.bankPressed=nil;self.bankFocus=nil;self.bankNext=nil;self.bankDrawn=nil;self.bankDrawnSlot=nil
   if self.bankCard then self.bankCard:Hide() end
   if self.bankBound and not InCombatLockdown() then
    self.bankBound=nil
    if not pcall(ClearOverrideBindings,self.bankOwner) then self.bankBound=true end
   end
  end
  local function click(_,mouse,down)
   if mouse~='LeftButton' or not P.bankBound then return end
   local before=P.bankPressed
   local current=read(slot,P)
   P.bankPressed=nil
   if not matches(P.bankFocus,current) or not read(free,P) then return end
   if down then P.bankPressed=before or current;return end
   if not matches(before,current) then return end
   P.bankFocus=nil;P.bankWait=GetTime()+.35
   -- One explicit click, one normal bank transfer. Never pick up, split,
   -- choose a destination or retry from a timer.
   local ok,result
   if current.deposit then
    ok,result=pcall(C_Container.UseContainerItem,current.bag,current.slot,nil,current.kind,false)
   else
    ok,result=pcall(C_Container.UseContainerItem,current.bag,current.slot)
   end
   if not ok or result==false then P:VoiceChannelNotice('Could not move that stack. Check space and bank access.') end
  end
  local function bind(p)
   if not p.bankOwner then
    local owner=p.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
    owner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
    RegisterStateDriver(owner,'combat','[combat] active; inactive')
    p.bankOwner=owner
    local button=p.NewFrame('Button','PadChatBankToBags')
    button:RegisterForClicks('AnyDown','AnyUp')
    button:SetScript('OnClick',click)
    p.bankMoveButton=button
   end
   p.bankBound=true
   SetOverrideBindingClick(p.bankOwner,true,'PAD3','PadChatBankToBags','LeftButton')
  end
  local function drawCard(p,target)
   local plan=p.bankCrafts
   local count=plan and #plan or 0
   if not target and count==0 then
    if p.bankCard then p.bankCard:Hide() end
    return
   end
   local f=p.bankCard
   if not f then
    f=p.NewFrame('Frame',nil,UIParent);p.bankCard=f
    f:Hide();f:EnableMouse(false);f:SetFrameStrata('DIALOG')
    local edge=f:CreateTexture(nil,'BACKGROUND')
    edge:SetAllPoints();edge:SetColorTexture(.74,.54,.24,.97)
    local bg=f:CreateTexture(nil,'BORDER')
    bg:SetPoint('TOPLEFT',1,-1);bg:SetPoint('BOTTOMRIGHT',-1,1);bg:SetColorTexture(.025,.045,.08,.98)
    f.rows={}
   end
   local n=0
   local function line(text,r,g,b)
    n=n+1
    if not f.rows[n] then f.rows[n]=singleLine(toolText(f,14,8+24*(n-1),322,24,16,'LEFT')) end
    local row=f.rows[n]
    row:SetTextColor(r or 1,g or .85,b or .46);fit(row,text,322);row:Show()
   end
   local selected=target and plan and plan.byID[target.id]
   if target then
    local label=p:PadGlyph('PAD3',p:ControllerBindingMode()=='sony' and 'Square' or 'X')
    if p.bankBound then line(label..'   Move stack to '..(target.deposit and 'bank' or 'bags')..'    x'..target.count)
    else line(label..'   Assigned elsewhere') end
    line(itemName(target.id) or ('Item '..target.id),1,1,1)
    if selected and selected.mail then
     line('Plan '..selected.need..'     Bags '..selected.bags..'     Mail '..selected.mail,.8,.87,1)
     if target.deposit and selected.need>selected.mail then
      local keep=math.min(selected.bags,selected.need-selected.mail)
      line('Keep '..keep..' in bags for crafting',.5,1,.65)
      local spare=selected.bags-keep
      if target.count>spare then
       line(spare>0 and ('Split off '..spare..' to bank only spare items') or 'Moving this stack leaves a shortage',1,.69,.32)
      else line('Spare in bags   '..spare,.65,1,.75) end
     end
     if selected.take>0 then
      local shortfall=selected.need-selected.bags-selected.mail-selected.take
      line('Take '..selected.take..' from bank'..(shortfall>0 and '    Still need '..shortfall or ''),.5,1,.65)
      if not target.deposit and p.bankBound then
       if target.count>selected.take then
        line('Whole stack adds '..(target.count-selected.take)..' extra. Split for exact.',1,.78,.36)
       elseif target.count<selected.take then
        line('After this stack, take '..(selected.take-target.count)..' more',.8,.87,1)
       end
      end
      for i,use in ipairs(selected.uses) do
       if i>3 then line('+'..(#selected.uses-3)..' more recipes');break end
       line(use.qty..'   '..use.name,1,1,1)
      end
     elseif selected.bags+selected.mail>=selected.need then line('Covered by bags and mail',.5,1,.65) end
    elseif plan and not selected then line('Not on your craft list',.8,.87,1) end
   end
   local remaining=count-(selected and selected.take>0 and 1 or 0)
   if remaining>0 then
    line('Craft list   /   Collect from bank')
    local shown=0
    for _,v in ipairs(plan) do
     if v~=selected then
      if shown>=5 then line('+'..(remaining-shown)..' more materials');break end
      local bank=preferences(p).bank
      local loc=bank and type(bank.locations)=='table' and bank.locations[v.id]
      local place=type(loc)=='table' and safe(loc.where) and positive(loc.slot) and (loc.where..' #'..loc.slot..(loc.more and '+' or ''))
      line(v.take..'   '..v.name..(place and ('   '..place) or ''),1,1,1);shown=shown+1
     end
    end
   end
   for i=n+1,#f.rows do f.rows[i]:Hide() end
   f:SetSize(350,16+n*24)
   local right=BankFrame.GetRight and BankFrame:GetRight()
   local scale=right and BankFrame:GetEffectiveScale()/UIParent:GetEffectiveScale()
   f:ClearAllPoints()
   if right and right*scale+416<=UIParent:GetWidth() then
    f:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',right*scale+56,math.min(UIParent:GetHeight()-8,BankFrame:GetTop()*scale))
   else f:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-12,-80) end
   f:Show()
  end
  function P:BankAssist()
   local now=GetTime()
   if self.bankNext and now<self.bankNext then return end
   self.bankStep='context'
   local kind=personal(self)
   if not kind then
    self:EndBankAssist();self.bankNext=now+.1;return
   end
   self.bankStep='selection'
   local target,reason=slot(self,kind)
   local available=target and free(self)
   self.db.bankAssistStatus=reason or (not available and 'binding') or (target.deposit and 'deposit' or 'withdraw')
   if not available then
    if self.bankBound or self.bankFocus then self:EndBankAssist() end
   else
    if not matches(self.bankFocus,target) then self.bankPressed=nil end
    self.bankFocus=target
    self.bankStep='binding'
    if not self.bankBound and not (IsKeyDown and IsKeyDown('PAD3')) then bind(self) end
    if not self.bankBound or self.tvActionFailed then return self:EndBankAssist() end
    if self.bankWait and now<self.bankWait then self.bankFocus=nil end
   end
   self.bankNext=now+.04
   self.bankStep='prompt'
   if self.bankDrawnBound~=self.bankBound or self.bankDrawn~=self.bankCrafts or not (matches(self.bankDrawnSlot,target) or not self.bankDrawnSlot and not target) then
    drawCard(self,target)
    self.bankDrawn,self.bankDrawnSlot,self.bankDrawnBound=self.bankCrafts,target,self.bankBound
   end
   self.bankFaultCount=0
   if target then self.db.bankAssistLastStack=self.db.bankAssistStatus end
  end
 end
 local function savePlan(b,id,n)
  local state=b.state
  if type(state.planOrder)~='table' then state.planOrder={} end
  if n==0 then state.planOrder[id]=nil
  elseif not planned(state,id) then
   state.planSeq=(tonumber(state.planSeq) or 0)+1
   state.planOrder[id]=state.planSeq
  end
  state.plan[id]=n>0 and n or nil
 end
 local function loadParts(p,book,field)
  local r=current(book)
  field.recipeID=r.id
  p.lastBookRecipe=r.id
  local state=book.state
  local name=book.groups[book.group].name
  local tab=book.tabs[book.tab]
  if not book.ranked and not book.filter then
   state.last=name
   state.tabs[name]=tab.key
   state.rows[name]=state.rows[name] or {}
   state.rows[name][tab.key]=r.id
  end
  local items={}
  local _,loading=p:MaterialRows(field,items,function(row) items[#items+1]=row end,r,book.edit or planned(state,r.id))
  if field.market then
   for _,row in ipairs(items) do
    row.recipeStock=true
    counts(row,p)
   end
   table.sort(items,function(a,b)
    local x,y=(a.missing or 0)>0,(b.missing or 0)>0
    if x~=y then return x end
    return a.order<b.order
   end)
  end
  return items,loading
 end
 -- Local recipe search shares the Market editor. No native edit box,
 -- recipe selection or auction request is needed to build the matches.
 function P:FindRecipes(preferred)
  local f=self.searchField
  if not self.open or not f or not f.auction or self.order or self.voiceCapture
   or self:StudioModal() or not self:SearchFieldReady() then return end
  local text=self:GetText()
  if not auctionText(text) or self:HasVoiceRecord(text) then return end
  local query=text:lower():match('^%s*(.-)%s*$')
  if query=='' then return end
  local groups=f.groups or read(index,self) or {}
  if groups[1] then f.groups=groups end
  local entries,seen={},{}
  for _,g in ipairs(groups) do
   for _,r in ipairs(g.items) do
    local id,name=r.id,r.name
    local match=name:lower():find(query,1,true)
    if match and not seen[id] then
     seen[id]=true
     entries[#entries+1]={label=name,price=g.name,match=match,spell=id,result={browse=true,icon=art(r)},run=function()
      if self.searchField~=f or self:GetText()~=text or self.order or self:StudioModal() or not self:SearchFieldReady() then return end
      if not self:OpenRecipeBook(nil,id) then self:VoiceChannelNotice('Recipe unavailable. Refresh Recipes.') end
     end}
    end
   end
  end
  table.sort(entries,function(a,b)
   if a.match~=b.match then return a.match<b.match end
   if a.label~=b.label then return a.label<b.label end
   return a.spell<b.spell
  end)
  local selected=1
  for i,row in ipairs(entries) do if row.spell==preferred then selected=i end end
  if not entries[1] then entries[1]=entry('Edit search',function() self:CloseTools() end) end
  f.positions=f.positions or {}
  self:Tools('Recipe matches',entries,false,nil,'ahFind',nil,nil,selected)
 end
 function P:OpenRecipeBook(planID,findID)
  local field=self.searchField
  if not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeInfo then return end
  local old=self.tool and self.tool.book
  local groups=field.groups
  if not groups then
   groups=read(index,self)
   if not groups or not groups[1] then return end
   field.groups=groups
  end
  local state=preferences(self)
  local book={groups=groups,group=1,row=1,right=old and old.right,state=state}
  book.rate,book.assumed=self.recipeRate,self.recipeRateAssumed
  if not book.rate or book.assumed then book.rate,book.assumed=self:RecipeHouse() end
  local recent=history(self)[1]
  local preferred=findID or planID or field.recipeID or self.lastBookRecipe or type(recent)=='table' and recent.id
  for i,g in ipairs(groups) do if g.name==state.last then book.group=i end end
  if findID or planID or field.recipeID or not state.last then
   for i,g in ipairs(groups) do
    for _,r in ipairs(g.items) do if r.id==preferred then book.group=i end end
   end
  else preferred=nil end
  buildTabs(book,preferred)
  if findID then
   selectTab(book,1,findID)
   if current(book).id~=findID then return end
   book.fromSearch=findID;book.right=false
  elseif planID then
   selectTab(book,1,planID)
   if current(book).id~=planID then return end
   book.edit=planned(state,planID) or 1;book.fromList=true
  elseif old and current(old).id==current(book).id then
   book.edit=old.edit;book.fromList=old.fromList
  end
  local items,loading=loadParts(self,book,field)
  if not items[1] then return end
  local target=old and self.tool.items[self.tool.index].item
  local pos=1
  for j,v in ipairs(items) do if v.item==target then pos=j end end
  self:HideBagDetail()
  self:Tools('Materials',items,false,nil,'ahMaterials',book)
  if self.tool and self.tool.book==book then
   self.tool.index=pos;self.tool.loadingItems=loading
   self:DrawTools()
  end
  return true
 end
 local function partCount(book,market)
  return market and (book.lines or 5)-2 or 5
 end
 local function createPanel(p)
  local panel=p.NewFrame('Frame',nil,p.frame)
  panel:SetPoint('TOPLEFT',20,-163);panel:SetSize(740,278)
  local function button(x,y,w,action)
   local b=p.NewFrame('Button',nil,panel)
   b.action=action
   b:SetPoint('TOPLEFT',x,y);b:SetSize(w,40)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   b.text=toolText(b,4,0,w-8,40,16,'CENTER')
   if b.text.SetWordWrap then b.text:SetWordWrap(false) end
   if p.MenuRow then p:MenuRow(b) end
   b:SetScript('OnClick',function(btn,mouse)
    if p.tool and p.tool.book then
     if p.topKey then p.topKey=nil;p:DrawTools() end
     p:Act(btn.action=='ranking' and mouse=='RightButton' and 'topFive' or btn.action)
    end
   end)
   return b
  end
  panel.prof=button(6,102,240,'delete')
  panel.next=toolText(panel,253,-102,309,40,16,'CENTER')
  panel.next:SetTextColor(.9,.86,.74)
  panel.editRecipe=singleLine(toolText(panel,12,-102,345,40,19,'LEFT'))
  panel.editRecipe:SetTextColor(1,.89,.62)
  panel.editCount=toolText(panel,365,-102,150,40,21,'CENTER')
  panel.editCount:SetTextColor(1,.84,.4)
  panel.plan=button(462,102,96,'plan')
  panel.prices=button(348,102,154,'prices')
  panel.filter=button(278,105,456,'recipeSearch')
  panel.clearFilter=button(644,105,90,'clearFilter')
  -- This is PadChat's own input. No hooks or writes to Blizzard's search.
  local box=p.NewFrame('EditBox',nil,panel.filter)
  panel.recipeInput=box
  box:SetAutoFocus(false);box:SetMaxLetters(80);box:EnableMouse(true)
  box:SetFont('Fonts\\FRIZQT__.TTF',17,'OUTLINE')
  box:SetPoint('TOPLEFT',38,-2);box:SetSize(406,36)
  local inset=panel.filter:CreateTexture(nil,'OVERLAY')
  inset:SetPoint('TOPLEFT',5,-5);inset:SetPoint('BOTTOMRIGHT',-5,5);inset:SetColorTexture(.035,.055,.09,.97)
  local lens=box:CreateTexture(nil,'ARTWORK')
  lens:SetPoint('LEFT',-26,0);lens:SetSize(20,20)
  if lens.SetAtlas then lens:SetAtlas('common-search-magnifyingglass') end
  panel.prompt=toolText(box,0,0,130,36,16,'LEFT')
  panel.hold=singleLine(toolText(box,0,0,294,36,15,'RIGHT'))
  panel.hold:ClearAllPoints();panel.hold:SetPoint('RIGHT',-4,0)
  panel.hold:SetTextColor(.82,.87,.95)
  panel.prompt:SetText('Filter recipes...');panel.prompt:SetTextColor(.8,.85,.94)
  box:SetTextColor(1,.97,.87)
  box:SetScript('OnTextChanged',function(input,user)
   if user and GetCurrentKeyBoardFocus()==input and p:RecipeInputActive() then
    p:TypeRecipeFilter(input:GetText())
   end
  end)
  box:SetScript('OnEditFocusGained',function(input)
   if not p:RecipeInputActive() or not p:SearchFieldReady() or p:StudioModal() then input:ClearFocus();return end
   p:NoteInput(false)
   p.topKey=nil;p.repeatAction=nil;p:DrawTools()
  end)
  box:SetScript('OnEditFocusLost',function()
   if p:RecipeInputActive() and not InCombatLockdown() then p:DrawTools() end
  end)
  box:SetScript('OnEnterPressed',function(input) input:ClearFocus() end)
  box:SetScript('OnEscapePressed',function(input)
   if p:RecipeInputActive() then p:TypeRecipeFilter('') end
   input:ClearFocus()
  end)
  panel.noMatch=toolText(panel,5,68,730,42,18,'CENTER')
  panel.noMatch:SetText('No matching recipes. Try a shorter name or choose Clear.')
  panel.noMatch:SetTextColor(1,.85,.52)
  panel.pin=button(565,102,169,'pin')
  panel.ranking=button(570,102,164,'ranking')
  if panel.ranking.RegisterForClicks then panel.ranking:RegisterForClicks('LeftButtonUp','RightButtonUp') end
  -- One action beside the selected recipe. Leave the other rows full width.
  local productWidth=70
  panel.product=button(0,-38,productWidth,'product')
  panel.product:SetSize(productWidth,44);panel.product.text:SetSize(productWidth-8,44)
  panel.product.text:SetFont('Fonts\\FRIZQT__.TTF',15,'OUTLINE')
  panel.product.inset=productWidth+6
  panel.product:SetScript('OnClick',function(btn)
   local t=p.tool
   if not t or not t.book or t.book.edit or not btn:IsShown() or InCombatLockdown()
    or not p.searchField or not p.searchField.market or not p:SearchFieldReady() or p:StudioModal() then return end
   local row=current(t.book)
   if not row or not positive(row.output) or row~=btn.recipe or row.output~=btn.output then return end
   p.topKey=nil;t.book.right=false
   p:Act('product')
   if p.tool==t then p:DrawTools() end
  end)
  panel.prev=button(6,55,63,'shift');panel.forward=button(671,55,63,'symbols')
  panel.tabs={}
  for i=1,4 do panel.tabs[i]=button(75+149*(i-1),55,143) end
  panel.left=toolText(panel,5,0,349,35,17,'LEFT')
  panel.left:SetTextColor(1,.82,.32)
  panel.right=toolText(panel,372,0,222,35,17,'LEFT')
  panel.amount=toolText(panel,596,0,134,35,15,'RIGHT')
  panel.amount:SetTextColor(.89,.85,.74)
  panel.amount:SetText('Have / Need')
  panel.right:SetTextColor(1,.82,.32)
  panel.priced=singleLine(toolText(panel,165,13,210,24,15,'RIGHT'))
  panel.priced:SetTextColor(.8,.85,.93)
  local totals=p.NewFrame('Frame',nil,panel)
  panel.totals=totals
  totals:SetSize(344,112)
  local rule=totals:CreateTexture(nil,'ARTWORK')
  rule:SetPoint('TOPLEFT',6,0);rule:SetSize(332,1);rule:SetColorTexture(.67,.48,.24,.8)
  totals.lines={}
  for i=1,4 do
   local label=singleLine(toolText(totals,10,0,158,21,16,'LEFT'))
   local value=singleLine(toolText(totals,171,0,163,21,16,'RIGHT'))
   label:SetTextColor(.8,.85,.93);value:SetTextColor(1,.96,.86)
   totals.lines[i]={label,value}
  end
  totals.margin=singleLine(toolText(totals,110,0,108,21,15,'CENTER'))
  panel.track=panel:CreateTexture(nil,'ARTWORK')
  panel.thumb=panel:CreateTexture(nil,'OVERLAY')
  panel.track:SetColorTexture(.06,.08,.12,1);panel.thumb:SetColorTexture(.95,.72,.3,1)
  panel.rows={};panel.parts={};panel.cells={}
  for i=1,18 do
   local right=i>10
   local column=right and panel.parts or panel.rows
   local b=p.NewFrame('Button',nil,panel)
   b.slot=#column;b.part=right;column[#column+1]=b
   b:SetPoint('TOPLEFT',right and 368 or 0,-38-48*b.slot)
   b:SetSize(right and 372 or 356,44)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints()
   b.text=toolText(b,51,right and 1 or 0,right and 214 or 297,right and 23 or 44,17,'LEFT')
   if not right then
    b.margin=singleLine(toolText(b,51,22,297,20,15,'LEFT'))
    b.percent=singleLine(toolText(b,51,22,297,20,15,'RIGHT'))
    singleLine(b.text)
   end
   if right then
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    b.status=singleLine(toolText(b,51,22,214,20,15,'LEFT'))
    b.stock=toolText(b,268,0,94,44,17,'RIGHT')
   end
   if p.MenuRow then p:MenuRow(b) end
   b:SetScript('OnClick',function(btn)
    local t=p.tool
    if not t or not t.book or t.book.edit or not btn.pos or not p:SearchFieldReady() or p:StudioModal() then return end
    p.topKey=nil
    if right then
     t.book.right=true;t.index=btn.pos;p:Act('select')
    else
     t.book.row=btn.pos;t.book.right=true;p:LoadBookSelection(t)
    end
   end)
   if b.EnableMouseWheel then
    local function scroll(_,delta)
     local t=p.tool
     if not t or not t.book or t.book.edit then return end
     t.book.right=right;p.topKey=nil
     p:Act(delta>0 and 'channel' or 'suggest')
    end
    b:EnableMouseWheel(true);b:SetScript('OnMouseWheel',scroll)
    if i==1 then panel.product:EnableMouseWheel(true);panel.product:SetScript('OnMouseWheel',scroll) end
   end
   panel.cells[i]=b
  end
  return panel
 end
 -- Two rows remain fixed below the scrolling ingredients.
 local function drawTotals(panel,book,info)
  local totals=panel.totals
  local step,h=21,92
  totals:ClearAllPoints();totals:SetPoint('TOPLEFT',394,h-34-48*(book.lines or 5));totals:SetSize(344,h)
  local negative=info.net<0
  local quantity=book.ranked and 1 or planned(book.state,current(book).id) or 1
  local netLabel=negative and 'Net loss' or 'Net profit'
  if quantity>1 then netLabel=(negative and 'Loss for ' or 'Profit for ')..quantity end
  if info.cash then netLabel=negative and 'Cash loss' or 'Cash profit' end
  local labels={info.cash and 'Cash cost' or 'Material cost',info.units==1 and 'AH sell price' or 'Sell '..info.units,book.assumed and 'Fee (5% assumed)' or 'Auction fee ('..info.rate..'%)',
    netLabel}
  totals.margin:Hide()
  local values={info.cost,info.sales,info.cut,math.abs(info.net)}
  for i,pair in ipairs(totals.lines) do
   local label,value=pair[1],pair[2]
   local y=-6-(i-1)*step
   label:ClearAllPoints();label:SetPoint('TOPLEFT',10,y)
   value:ClearAllPoints();value:SetPoint('TOPLEFT',171,y)
   label:SetText(labels[i])
   local sign=i==4 and (negative and '-' or '+') or ''
   fitMoney(value,sign..coins(values[i],' '),162,16)
   if clipped(label,157) then
    label:SetText(({ 'Cost','Sell '..info.units,book.assumed and 'Fee (est. 5%)' or 'Fee '..info.rate..'%',negative and 'Loss' or 'Profit' })[i])
   end
   if clipped(value,162) or clipped(label,157) then return false end
   if i==4 then
    local margin=totals.margin
    margin:ClearAllPoints();margin:SetPoint('TOPLEFT',100,y)
    margin:SetText(marginLabel(info.margin)..' margin')
    if clipped(margin,108) then margin:SetText(marginLabel(info.margin)) end
    if not clipped(margin,108) and not clipped(value,123) and not clipped(label,88) then margin:Show() end
    for _,line in ipairs({label,value,margin}) do
     if negative then line:SetTextColor(1,.58,.48) else line:SetTextColor(.55,.98,.68) end
    end
   end
  end
  totals:Show()
  return true
 end
 function P:DrawBook(t)
  local book=t.book
  local r,g=current(book)
  local market=self.searchField.market
  if market then
   local field=self.searchField
   if book.activeProfession~=g.name then
    if self.priceScan and self.priceScan.profession~=g.name then self:StopRecipePrices() end
    if self.rankScan and self.rankScan.profession~=g.name then
     self.rankScan.running=false;self.rankScan=nil
    end
    book.activeProfession=g.name;book.checkNote=nil
    -- Pending work belongs to this visit. Saved prices are restored separately.
    if not self.recipeVisit or self.recipeVisit.visit~=self.auctionVisit or self.recipeVisit.house~=field.house then
     self.recipeVisit={visit=self.auctionVisit,house=field.house,quick={},completed={}}
    end
    field.quickByProfession=self.recipeVisit.quick
    field.quick=field.quickByProfession[g.name]
    if not field.rank or field.rank.profession~=g.name then self:StartRecipeRank(t) end
   end
   book.quick=field.quick
   if book.sectionItems~=book.items then
    book.sectionItems=book.items
    book.quickDue=not book.ranked and GetTime()+.35 or nil
   end
  end
  if self.toolHeader then self.toolHeader:Hide();self.toolHub:Hide() end
  for _,b in ipairs(self.toolButtons or {}) do b:Hide() end
  self.recipePanel=self.recipePanel or createPanel(self)
  local panel=self.recipePanel
  local lines=book.lines or 5
  local parts=partCount(book,market)
  panel:SetSize(740,38+48*lines)
  panel.track:Hide();panel.thumb:Hide()
  panel:Show()
  local mode=self:ControllerBindingMode()
  local ps=mode=='sony'
  local pad=self:PadHints()
  local function paint(btn,text,on,accent)
   self:PaintKey(btn,on or (self.topKey and self.topKey==btn.action),accent);btn.text:SetText(text);btn:Show()
  end
  self.channel:SetText(book.edit and 'Plan recipe' or self.searchField.market and 'Auction House  /  Recipes' or 'Auction House  /  Materials')
  self.preview:SetText('')
  book.marketRank=self.searchField.rank
  local many=#book.groups>1
  local function glyph(key,sony,xbox) return self:PadGlyph(key,ps and sony or xbox) end
  paint(panel.prof,short(g.name,20)..(many and '   >' or ''),false,true)
  local other=book.groups[book.group%#book.groups+1]
  local missing,unknown,bank,mail,ready=0,false,0,0,nil
  for _,item in ipairs(t.items) do
   if positive(item.collect) then bank=bank+1 end
   if positive(item.mail) then mail=mail+1 end
   if validAmount(item.bags) and positive(item.qty) then
    local n=math.max(1,book.edit or planned(book.state,r.id) or 1)
    ready=math.min(ready or n,math.floor(item.bags*n/item.qty))
   end
   if item.alternative or not item.missing or r.incomplete then unknown=true
   elseif item.missing>0 then missing=missing+1 end
  end
  local summary=unknown and 'Check quantities' or missing>0 and
   ((#t.items-missing)..' of '..#t.items..' stocked') or bank>0 and 'Collect from bank' or mail>0 and 'Check mailbox' or 'All materials in bags'
  panel.next:ClearAllPoints();panel.next:SetPoint('TOPLEFT',book.edit and 525 or 253,102)
  panel.next:SetSize(204,40)
  panel.editRecipe:Hide();panel.editCount:Hide()
  if book.edit then panel.plan:Hide() else paint(panel.plan,planned(book.state,r.id) and 'Edit plan' or 'Plan',false,true) end
  panel.next:SetText(summary)
  if missing>0 then panel.next:SetTextColor(1,.77,.42)
  elseif unknown then panel.next:SetTextColor(.87,.85,.76)
  else panel.next:SetTextColor(.65,1,.69) end
  local pinned=book.state.pins[r.id]
  paint(panel.pin,(pad and glyph('PAD4','Triangle','Y')..'  ' or '')..(pinned and 'Unpin' or 'Pin'),false,pinned)
  local header=market and not book.edit
  local function topSlot(btn,x,w,y,h)
   y=y or (header and 61 or 102);h=h or (header and 34 or 40)
   btn:ClearAllPoints();btn:SetPoint('TOPLEFT',x,y)
   btn:SetSize(w,h);btn.text:SetSize(w-8,h)
  end
  panel.prof.text:SetFont('Fonts\\FRIZQT__.TTF',header and 20 or 16,'OUTLINE')
  local checkLabel=book.quick and (book.quick.resume or book.checkNote) and 'Resume' or book.checkNote and 'Check again' or book.marketRank and book.marketRank.complete and not book.marketRank.section and 'Refresh all' or 'Check all'
  panel.prices:Hide();panel.clearFilter:Hide();panel.ranking:Hide()
  panel.noMatch:Hide();panel.totals:Hide();panel.priced:Hide()
  if not header then panel.filter:Hide() end
  if market and not book.edit then
   panel.next:SetText('')
   local square=glyph('PAD3','Square','X')
   topSlot(panel.prof,6,238,105,40)
   local prefix=many and pad and (square..'   ') or ''
   panel.prof.text:SetText(prefix..g.name..(many and '   >' or ''))
   if clipped(panel.prof.text,230) then fit(panel.prof.text,g.name,230,many and '   >' or '') end
   local keyboard=glyph('PAD1','Cross','A')..'  Type'
   local v=self.db.voiceOptions
   local speak=v and v.enabled and v.pad~='NONE'
   panel.hold:SetText(keyboard..(speak and '       Hold  '..square..'  Dictate' or ''))
   if not pad then panel.hold:SetText('Click to type') end
   local query=book.miss or book.filter and book.filter.query or ''
   local box=panel.recipeInput
   local typing=GetCurrentKeyBoardFocus()==box
   local w=query~='' and 384 or 482
   topSlot(panel.filter,252,w,105,40)
   box:SetSize(w-50,36)
   paint(panel.filter,'',typing,false)
   if box:GetText()~=query then box:SetText(query) end
   if query=='' and not typing then panel.prompt:Show();panel.hold:Show()
   else panel.prompt:Hide();panel.hold:Hide() end
   if query~='' then paint(panel.clearFilter,'Clear',false,false) end
   topSlot(panel.plan,6,154);topSlot(panel.prices,168,178)
   topSlot(panel.pin,354,128);topSlot(panel.ranking,490,244)
   paint(panel.ranking,rankings[rankMode(book)].label..' >',false,false)
   fit(panel.ranking.text,panel.ranking.text:GetText(),236)
   local count=planned(book.state,r.id) or 1
   paint(panel.plan,'Crafts   '..count,false,false)
   local scan=book.prices
   local checking=scan and not scan.section
   paint(panel.prices,checking and ('All  '..scan.checked..' / '..#scan.recipes) or checkLabel,false,false)
   fit(panel.prices.text,panel.prices.text:GetText(),170)
   fit(panel.pin.text,pinned and 'Unpin' or 'Pin',60)
  else
   topSlot(panel.prof,6,240);topSlot(panel.plan,462,96);topSlot(panel.pin,565,169)
  end
  local n=#book.tabs
  local visibleTab=tonumber((self.topKey or ''):match('^tab(%d+)$')) or book.tab
  local start=math.max(1,math.min(visibleTab-1,n-3))
  -- In edit mode keep all four quantity controls together, with a
  -- visible break before Cancel and Save. Restore the tabs on return.
  local function place(btn,x,width)
   topSlot(btn,x,width,header and 22 or 55,header and 34 or 40)
  end
  place(panel.prev,6,book.edit and 86 or 63)
  place(panel.forward,book.edit and 288 or 671,book.edit and 86 or 63)
  local offsets={100,574,408,194}
  for i,btn in ipairs(panel.tabs) do
   place(btn,book.edit and offsets[i] or 75+149*(i-1),book.edit and ((i==2 or i==3) and 160 or 86) or 143)
  end
  for j,btn in ipairs(panel.tabs) do
   local i=start+j-1
   local tab=book.tabs[i]
   if tab then
    btn.action='tab'..i
    paint(btn,tab.label,false,i==book.tab)
    fit(btn.text,tab.label,135,'  '..#tab.items)
   else btn:Hide() end
  end
  if n>1 then
   paint(panel.prev,not pad and '<' or ps and '< L2' or '< LT',false,not header)
   paint(panel.forward,not pad and '>' or ps and 'R2 >' or 'RT >',false,not header)
  else panel.prev:Hide();panel.forward:Hide() end
  if book.edit then
   panel.pin:Hide();panel.prof:Hide()
   fit(panel.editRecipe,r.name,345);panel.editRecipe:Show()
   panel.editCount:SetText(book.edit..(book.edit==1 and ' craft' or ' crafts'));panel.editCount:Show()
   if book.edit==0 then panel.next:SetText(market and 'Clear saved count?' or 'Remove from list?');panel.next:SetTextColor(1,.7,.42) end
   paint(panel.prev,'-10',false,true);paint(panel.forward,'+10',false,true)
   for i,btn in ipairs(panel.tabs) do
    btn.action=({'left','select','close','right'})[i]
    paint(btn,({'-1',book.edit==0 and 'Remove' or market and 'Ingredients' or 'Save','Cancel','+1'})[i],i==2,false)
   end
  end
  panel.amount:SetText('Have / Need')
  local leftWidth=market and 380 or 356
  local headingWidth=leftWidth-10
  local searching=market and not book.edit and not book.miss and positive(r.output)
  local find=panel.product
  if searching then
   find.recipe=r;find.output=r.output
   local slot=(book.row-1)%lines
   if find.slot~=slot then
    find.slot=slot;find:ClearAllPoints();find:SetPoint('TOPLEFT',0,-38-48*slot)
   end
   paint(find,'Search\nAH',false,false)
  else
   find:Hide();find.recipe=nil;find.output=nil
   if self.topKey=='product' then self.topKey=nil end
  end
  local function heading(label,x,w)
   label:ClearAllPoints();label:SetPoint('TOPLEFT',x,header and -13 or 0)
   label:SetSize(w,header and 24 or 35)
  end
  heading(panel.left,5,headingWidth);heading(panel.right,leftWidth+16,578-leftWidth);heading(panel.amount,596,134)
  panel.left:SetText('Recipes     '..book.row..' / '..#book.items)
  panel.left:SetTextColor(1,book.right and .86 or .83,book.right and .74 or .32)
  panel.right:SetTextColor(1,book.right and .83 or .86,book.right and .32 or .74)
  local overflow=#t.items>parts
  panel.right:SetText('Ingredients'..(overflow and '   '..t.index..' / '..#t.items or ''))
  if overflow and clipped(panel.right,578-leftWidth) then panel.right:SetText('Items   '..t.index..' / '..#t.items) end
  -- Keep neighbouring ingredients visible even on the last partial page.
  local first=math.max(1,math.min(book.firstPart or 1,#t.items-parts+1))
  first=math.max(t.index-parts+1,math.min(t.index,first))
  book.firstPart=first
  if overflow and not book.miss then
   local height=48*parts-4
   local thumb=math.max(12,math.floor(height*parts/#t.items))
   local offset=math.floor((height-thumb)*(first-1)/(#t.items-parts))
   for _,line in ipairs({panel.track,panel.thumb}) do
    line:ClearAllPoints();line:SetPoint('TOPLEFT',736,-38-(line==panel.track and 0 or offset))
    line:SetSize(4,line==panel.track and height or thumb);line:Show()
   end
  end
  if book.miss then
   for _,btn in ipairs(panel.cells) do btn.pos=nil;btn:Hide() end
   panel.plan:Hide();panel.pin:Hide();panel.prices:Hide();panel.ranking:Hide()
   panel.prev:Hide();panel.forward:Hide()
   for _,btn in ipairs(panel.tabs) do btn:Hide() end
   panel.left:SetText('');panel.right:SetText('');panel.amount:SetText('')
   if panel.rank then panel.rank:Hide() end
   panel.noMatch:Show()
   self.hint:SetText(glyph('PAD1','Cross','A')..'  Edit filter      '..glyph('PAD2','Circle','B')..'  Clear')
   if not pad then self.hint:SetText('Click the filter to change it, or click Clear to show recipes.') end
   self.hint2:SetText('');self.keyboardHint:SetText('Filtering '..g.name)
   return
  end
  local expandedName,selectedInfo,selectedReason,cash
  local function selectedInk(line,button)
   if button.text.GetTextColor then line:SetTextColor(button.text:GetTextColor())
   else line:SetTextColor(1,1,1) end
  end
  for _,b in ipairs(panel.cells) do
   local right=b.part
   local at=right and t.index or book.row
   local n=(right and first or at-(at-1)%lines)+b.slot
   local v=b.slot<(right and parts or lines) and (right and t.items or book.items)[n] or nil
   b.pos=v and n
   if not right then
    local inset=v and searching and n==at and find.inset or 0
    if b.inset~=inset or b.leftWidth~=leftWidth then
     b.inset=inset;b.leftWidth=leftWidth
     b:ClearAllPoints();b:SetPoint('TOPLEFT',inset,-38-48*b.slot)
     b:SetSize(leftWidth-inset,44)
     b.margin:SetSize(leftWidth-59-inset,20);b.percent:SetSize(leftWidth-59-inset,20)
    end
   elseif b.leftWidth~=leftWidth then
    b.leftWidth=leftWidth
    b:ClearAllPoints();b:SetPoint('TOPLEFT',leftWidth+12,-38-48*b.slot)
    b:SetSize(722-leftWidth,44)
    b.text:SetSize(570-leftWidth,23);b.status:SetSize(570-leftWidth,20)
    b.stock:ClearAllPoints();b.stock:SetPoint('TOPLEFT',620-leftWidth,0)
   end
   if not v then b:Hide() else
    local active=not self.topKey and not book.edit and right==(book.right==true) and n==at
    self:PaintKey(b,active,not right and n==at)
    if right then
     if fit(b.text,v.label,570-leftWidth) and active then expandedName=v.label end
    else
     local width=leftWidth-59-b.inset
     b.text:SetSize(width,market and 23 or 44)
     if market then
      if fit(b.text,v.name,width-4) and n==at then expandedName=v.name end
      local info,label=profit(t,v,book.ranked and book.marketRank or nil)
      local amount=book.ranked and 1 or book.edit and v==r and math.max(1,book.edit) or planned(book.state,v.id) or 1
      if n==at then selectedInfo,selectedReason=info,label end
      local prefix=amount>1 and 'x'..amount..'   ' or ''
      b.percent:SetText('')
      if info then
       local roi=book.ranked and rankMode(book)=='roi'
       local rate=marginLabel(roi and info.roi or info.margin)
       b.margin:SetText(prefix..label)
       b.percent:SetText(rate..(roi and ' return' or ' margin'))
       -- Keep both columns aligned and only abbreviate when the pair collides.
       local function crowded()
        local left=b.margin.GetStringWidth and b.margin:GetStringWidth() or #(b.margin:GetText():gsub('|T.-|t',''))*8+42
        local right=b.percent.GetStringWidth and b.percent:GetStringWidth() or #b.percent:GetText()*8
        return left+right+10>width or clipped(b.margin,width) or clipped(b.percent,width)
       end
       if crowded() then
        local compact=(info.net<0 and '-' or '+')..coins(math.abs(info.net),'')
        b.margin:SetText(prefix..compact)
        if crowded() then b.percent:SetText(rate..(roi and ' ROI' or '')) end
        if crowded() then b.percent:SetText('') end
        if clipped(b.margin,width-3) then b.margin:SetText(compact) end
        if clipped(b.margin,width-3) then b.margin:SetText('See details') end
       end
      else fit(b.margin,prefix..label,width-3) end
      for _,line in ipairs({b.margin,b.percent}) do
       if active then selectedInk(line,b)
       elseif not info then line:SetTextColor(.78,.85,.92)
       elseif info.net<0 then line:SetTextColor(1,.55,.4)
       else line:SetTextColor(.56,1,.68) end
       line:Show()
      end
     else b.text:SetText(short(v.name,54));b.margin:Hide();b.percent:Hide() end
    end
    if right then
     b.stock:SetText(v.price:match('     (.+)$') or '')
     b.status:SetText(v.alternative and 'Alternative' or not v.missing and 'Count unavailable'
      or v.ordered and (v.ordered.confirmed and 'Ordered - check mail' or 'Check order status')
      or positive(v.collect) and ('Bank '..v.collect..(v.missing>0 and '   Buy '..v.missing or '   Collect'))
      or positive(v.mail) and ('Mail '..v.mail..(v.missing>0 and '   Buy '..v.missing or ''))
      or v.missing==0 and 'In bags'
      or market and positive(v.bags) and ('Bags '..v.bags..'   Buy '..v.missing)
      or (market and 'Buy ' or 'Missing ')..v.missing)
     for _,line in ipairs({b.status,b.stock}) do
      if v.ordered and v.ordered.confirmed and (line==b.status or v.missing==0) then
       if active and self.db.appearance and self.db.appearance.theme=='Contrast' then line:SetTextColor(.01,.23,.06)
       else line:SetTextColor(.53,1,.65) end
      elseif active then selectedInk(line,b)
      elseif v.alternative or not v.missing then line:SetTextColor(.8,.87,.96)
      elseif v.missing==0 then line:SetTextColor(.63,1,.67)
      else line:SetTextColor(1,.77,.42) end
     end
     self:DrawBagIcon(b,v.result)
    else
     local icon=art(v)
     if icon then v.icon=icon end
     self:DrawBagIcon(b,{browse=true,icon=icon or 134712})
    end
    b:Show()
   end
  end
  self.hint:SetTextColor(1,.93,.75)
  local pages=(book.right and #t.items or #book.items)>(book.right and parts or lines)
  self.hint:SetText(glyph('PAD1','Cross','A')..(book.right and (self.searchField.market and '  Search prices' or '  Fill Search') or '  Choose ingredient')..
   '        '..glyph('PAD2','Circle','B')..(book.right and '  Recipes' or '  Keyboard'))
  local pageKeys=pages and (ps and '    L1/R1  Page' or '    LB/RB  Page') or ''
  local categoryKeys=n>1 and (ps and '    L2/R2  Category' or '    LT/RT  Category') or ''
  local switchKey=many and '    '..glyph('PAD3','Square','X')..'  Switch to '..short(other.name,13) or ''
  local move=(book.right and t.index or book.row)==1 and 'Up  Categories' or 'D-pad  Move'
  self.hint2:SetText(move..pageKeys..categoryKeys..switchKey)
  local focus=t.items[t.index]
  local detail=book.right and (short(focus.label,38)..'    /    '..short(r.name,36)) or
   (pinned and 'Pinned    ' or '')..short(r.name,48)..'    /    '..(planned(book.state,r.id) and ('Planned x '..planned(book.state,r.id)) or 'One craft')
  if book.edit then
   self.hint:SetText(glyph('PAD1','Cross','A')..(book.edit==0 and '  Remove' or market and '  Ingredients' or '  Save to list')..'        '..glyph('PAD2','Circle','B')..'  Cancel')
   self.hint2:SetText('Left / Right   -1 / +1       '..(ps and 'L2 / R2' or 'LT / RT')..'   -10 / +10       Set to 0 to remove')
   detail=book.edit==0 and (market and 'Clear the saved count. You can still browse this recipe.' or 'Remove takes this recipe off your list.') or 'Ingredient counts update as you adjust the number of crafts.'
   if positive(r.yieldMin) and positive(r.yieldMax) and r.yieldMax>1 and book.edit>0 then
    detail='Expected yield     '..(book.edit*r.yieldMin)..(r.yieldMax~=r.yieldMin and (' - '..book.edit*r.yieldMax) or '')..' items'
   end
  elseif not book.right then
   self.hint:SetText(self.hint:GetText()..(ps and '        Options  Plan' or '        Start  Plan'))
  end
  if self.topKey then
   self.hint:SetText('Left / Right    Move       '..glyph('PAD1','Cross','A')..'    Choose       '..glyph('PAD2','Circle','B')..'    Back')
   self.hint2:SetText('Up / Down    Change row       '..(ps and 'Options' or 'Start')..(market and '    Crafts' or '    Plan recipe'))
  elseif not book.edit and (book.right and t.index or book.row)==1 then
   self.hint:SetText(self.hint:GetText()..'       Up  Categories')
  end
  if market and not book.edit then
   local info,why=selectedInfo,selectedReason
   cash=self:RecipeCash(t,r)
   if cash then
    info=cash
    panel.left:SetText('Buy all    '..book.row..' / '..#book.items)
   end
   if info then
    local age=quoteAge(info.age)
    detail='Cost '..coins(info.cost,' ')..'  /  Sell '..info.units..' for '..coins(info.sales,' ')..'  /  '..(book.assumed and 'Assume 5% ' or 'Fee ')..coins(info.cut,' ')..'  /  '..age..' ago'
    self.keyboardHint:SetText(detail)
    if clipped(self.keyboardHint,735) then
     detail='Cost '..coins(info.cost,'')..'   Sell '..info.units..' for '..coins(info.sales,'')..(book.assumed and '   Assume 5% ' or '   Fee ')..coins(info.cut,'')..'   '..age..' ago'
    end
    if drawTotals(panel,book,info) then
     detail=''
     panel.priced:SetText('Saved '..age..' ago');panel.priced:Show()
    end
   elseif book.prices then detail='Checking prices. Keep Recipes open.'
   elseif why=='Variable yield' then detail='Profit varies because the number of items made can change.'
   elseif why=='Choice of materials' then detail='Profit depends on which ingredients you use.'
   elseif why=='Output unknown' then detail='Profit needs a known finished item and quantity.'
   elseif why=='Recipe incomplete' or why=='Missing recipe data' then detail='Missing recipe details. Open '..short(g.name,24)..' once to refresh.'
   elseif why=='Not checked' then detail='Choose '..checkLabel..' to check this recipe.'
   elseif why=='Low supply' then detail='Not enough listed for this many crafts. Try a smaller count.'
   elseif why=='No listings' then detail='A price is missing for the finished item or an ingredient.'
   else detail=why..'    /    Profit includes ingredients already in your bags.' end
   if not self.topKey then
    local primary=glyph('PAD1','Cross','A')..(book.right and '  View prices' or '  Ingredients')
    if book.right and focus.item and not focus.alternative then
     if focus.ordered then primary=focus.ordered.confirmed and 'Ordered - check mail' or 'Check order status'
     elseif not focus.missing then primary='Check bags'
     elseif focus.missing==0 then primary=positive(focus.collect) and 'Collect from bank' or positive(focus.mail) and 'Check mailbox' or 'In bags' end
    end
    self.hint:SetText(primary..'        '..
     ((not book.prices or book.prices.section) and glyph('PAD4','Triangle','Y')..'  '..checkLabel..'        ' or '')..
     glyph('PAD2','Circle','B')..(book.right and '  Recipes' or book.filter and '  Clear' or '  Back'))
    local left=not book.right and positive(r.output) and 'Left  Search AH' or (book.right and 'Left  Recipes' or 'Left  Bags')
    self.hint2:SetText(left..pageKeys..'      '..(ps and 'Options' or 'Start')..'  Crafts')
   elseif self.topKey=='recipeSearch' then
    local v=self.db.voiceOptions
    detail=glyph('PAD1','Cross','A')..'  Open keyboard'..(v and v.enabled and v.pad~='NONE' and '       Hold  '..glyph('PAD3','Square','X')..'  Dictate a recipe' or '')
   elseif self.topKey=='clearFilter' then detail='Return to your previous category.'
   elseif self.topKey=='delete' then detail=many and 'Switch crafting profession.' or 'Open another profession in WoW once to add its recipes.'
   elseif self.topKey=='prices' then detail=checkLabel=='Resume' and 'Continue this profession using recent prices from this visit.' or 'Get fresh prices for this profession. Saved prices stay visible.' end
   if self.topKey and self.topKey:match('^tab%d+$') then
    local tab=book.tabs[visibleTab]
    if tab then detail=tab.label..'    /    '..#tab.items..(#tab.items==1 and ' recipe' or ' recipes') end
   elseif self.topKey=='ranking' then
    local choice=rankings[rankMode(book)]
    detail=choice.hint
    self.hint:SetText(glyph('PAD1','Cross','A')..'  Switch to '..rankings[choice.next].label..'      '..glyph('PAD4','Triangle','Y')..'  Top 5      '..glyph('PAD2','Circle','B')..'  Back')
   elseif self.topKey=='product' then
    detail='View Auction House prices for the finished item.'
    local searchLabel=glyph('PAD1','Cross','A')..'  Search AH'
    local backLabel='       '..glyph('PAD2','Circle','B')..'  Back'
    self.hint:SetText(searchLabel..' for '..short(itemName(r.output) or r.name,40)..backLabel)
    if clipped(self.hint,735) then
     self.hint:SetText(searchLabel..' for finished item'..backLabel)
     detail=itemName(r.output) or r.name
    end
    self.hint2:SetText('Up / Down  Move       Right  Recipes       Left  Bags')
   elseif book.prices and not self.topKey then
    local scan=book.prices
    local label=scan.section and short(book.tabs[book.tab].label,16) or short(g.name,16)
    local status=scan.wait or (scan.id and scan.retried[scan.id] and 'Retrying' or 'Checking')
    local id=scan.id or scan.ids[scan.pos]
    local name=id and itemName(id)
    detail=label..'   '..scan.checked..' / '..#scan.recipes..'     '..status..(name and '  '..short(name,24) or '')
   end
  end
  if market and not book.edit and not self.topKey and not book.prices and not expandedName
   and (detail=='' or selectedReason=='Check all' or selectedReason=='Waiting for prices' or selectedReason=='No listings') then
   if book.right and focus.item and not focus.alternative and (positive(focus.bags) or positive(focus.bank) or positive(focus.mail) or focus.staleBank) then
    detail=self:SupplyDetail(focus) or detail
   elseif not book.right and ready and not unknown then
    local todo={}
    if bank>0 then todo[#todo+1]='Collect from bank' end
    if mail>0 then todo[#todo+1]='Check mail' end
    if missing>0 then todo[#todo+1]='Buy '..missing..(missing==1 and ' ingredient' or ' ingredients') end
    if #todo==0 then todo[1]='Ready to craft in '..short(g.name,22) end
    if not book.checkNote and not book.notice then
     detail='Bags cover  '..ready..' / '..(planned(book.state,r.id) or 1)..'     '..table.concat(todo,'   ·   ')
    end
   end
  end
  fit(self.keyboardHint,detail,732)
  -- Use the full-width strip only when focus actually shortened the name.
  -- Preserve the action row, price breakdown, scan progress and alert text.
  if expandedName and not book.edit and not self.topKey then
   if market and detail=='' then fit(self.keyboardHint,expandedName,732)
   else
    self.hint2:SetText(expandedName..pageKeys..categoryKeys)
    if clipped(self.hint2,732) then fit(self.hint2,expandedName,732) end
   end
  end
  if rankPanel(self,t,panel) then return end
  if market and not book.edit and not book.prices and not self.topKey then
   local s=book.marketRank
   if book.checkNote then
    local progress=book.pausedAt and book.pausedAt..'   ' or ''
    self.keyboardHint:SetText(progress..book.checkNote..'. '..(book.quick and 'Prices kept. ' or '')..'Choose '..checkLabel..'.')
   elseif s and s.complete and s.priced then
    if book.filter then panel.left:SetText((cash and 'Buy all    ' or 'Matches    ')..book.row..' / '..#book.items)
    elseif not book.ranked then
     local count=s.priced..' / '..#s.recipes..' priced'
     local age=panel.priced:IsShown() and panel.priced:GetText()
     panel.priced:SetText(count..(age and '   '..age or ''))
     if clipped(panel.priced,208) then panel.priced:SetText(age or count) end
     panel.priced:Show()
    end
   end
  end
  if book.ranked then
   panel.priced:Hide()
   if r.profession and not book.edit then self.channel:SetText('Top 5  /  '..short(r.profession,19)) end
   fit(panel.left,book.previousTop and 'Previous picks' or 'Top 5 / '..rankings[rankMode(book)].label,headingWidth)
  end
  if not pad then
   local top=panel.rank and panel.rank:IsShown() and panel.rank.lines[1].button:IsShown()
   if book.edit then
    self.hint:SetText('Click the quantity buttons to adjust crafts. Set 0 to remove the plan.')
    self.hint2:SetText('Click Cancel to keep the previous quantity.')
   else
    self.hint:SetText(top and 'Click a recipe or a Top 5 item to view its ingredients.' or 'Click a recipe to view its ingredients.')
    self.hint2:SetText(market and 'Click Search AH for listings. Right-click the ranking button for Top 5.' or 'Click an ingredient to fill Search.')
    if pages then self.hint:SetText(self.hint:GetText()..'   Scroll to change pages.') end
    if self.topKey=='recipeSearch' then self.keyboardHint:SetText('Click the filter and type a recipe name.') end
   end
  end
 end
 -- The highlighted category and the category currently being browsed
 -- are independent until the player confirms. Never click a native frame.
 function P:BookTopAction(t,action)
  local b,k=t.book,self.topKey
  if k=='ranking' and action=='space' then self.topKey=nil;self:BookAction(t,'topFive');return true end
  if b.miss then
   if action=='select' then self:BookAction(t,'recipeSearch')
   elseif action=='close' then self:BookAction(t,'clearFilter')
   else return end
   return true
  end
  local market=self.searchField.market
  local header=market and (k=='delete' or k=='recipeSearch' or k=='clearFilter')
  local upper=k=='delete' or k=='plan' or k=='pin' or k=='prices' or k=='ranking'
  if k=='product' then
   if action=='up' and b.row==1 then
    self.topKey='tab'..b.tab;self.repeatAction=nil;self:DrawTools()
   elseif action=='up' or action=='down' or action=='channel' or action=='suggest' then
    self:BookAction(t,action)
   else
    self.topKey=nil
    if action=='select' then self:BookAction(t,'product')
    elseif action=='left' then self:BookAction(t,'left')
    else self:DrawTools();return true end
    if self.tool==t then self:DrawTools() end
   end
   return true
  end
  if not k and action=='left' and self.searchField.market and not b.right and positive(current(b).output) then
   self.topKey='product';self.repeatAction=nil;self:DrawTools();return true
  end
  if not k then
   if action~='up' or (b.right and t.index or b.row)~=1 then return end
   self.topKey='tab'..b.tab
  elseif action=='select' then
   self.topKey=nil
   if k=='delete' and not b.ranked and #b.groups<2 then
    self:DrawTools()
    self.keyboardHint:SetText('Open another crafting profession once to add its learned recipes.')
    return true
   end
   self:BookAction(t,k)
   if self.tool==t then
    if k=='ranking' then self.topKey=k end
    self:DrawTools()
   end
   return true
  elseif action=='close' then self.topKey=nil
  elseif action=='up' then
   if header or upper and not market then b.lastTop=k;self.topKey='options'
   elseif upper then b.lastControl=k;self.topKey=k=='plan' and 'delete' or 'recipeSearch'
   else b.lastTab=k;self.topKey='plan' end
  elseif action=='down' then
   if header then self.topKey=k=='delete' and 'plan' or k=='clearFilter' and 'ranking' or (b.lastControl~='plan' and b.lastControl or 'pin')
   else self.topKey=upper and (b.lastTab or 'tab'..b.tab) or nil end
  elseif action=='left' or action=='right' then
   local keys
   if header then keys={'delete','recipeSearch',b.filter and 'clearFilter' or nil}
   elseif upper then keys=market and {'plan','prices','pin','ranking'} or {'delete','plan','pin'}
   else
    local n=#b.tabs
    keys=n>1 and {'shift'} or {}
    for i=1,n do keys[#keys+1]='tab'..i end
    if n>1 then keys[#keys+1]='symbols' end
   end
   for i,key in ipairs(keys) do
    if key==k then self.topKey=keys[(i-1+(action=='left' and -1 or 1))%#keys+1];break end
   end
  else self.topKey=nil;return end
  self.repeatAction=nil
  self:DrawTools()
  return true
 end
 function P:LoadBookSelection(t,refresh)
  local target=refresh and t.items[t.index] and t.items[t.index].item
  local items,loading=loadParts(self,t.book,self.searchField)
  if not items[1] then self:CloseTools();return end
  local pos=1
  if target then
   for j,row in ipairs(items) do if row.item==target then pos=j;break end end
   if items[pos].item~=target then t.book.right=false end
  end
  if not refresh then t.book.firstPart=nil;t.book.partSlot=nil end
  t.items=items;t.index=pos;t.loadingItems=loading
  self:DrawTools()
 end
 -- Park the Market editor and preserve its text, undo stack and price scan.
 -- Invalidate any voice reply whenever the active destination changes.
 function P:RecipeInputActive()
  return self.open and self.tool and self.tool.book and not self.tool.book.edit
   and self.searchField and self.searchField.market and self.recipePanel
   and self.recipePanel:IsShown() and self.recipePanel.filter:IsShown()
 end
 local function applyMatches(b,query,matches)
  b.miss=nil;b.right=false;b.showTop=nil;b.fromSearch=nil
  if query:match('%S') then
   b.filter={key='filter',label='Matches',items=matches,query=query}
   buildTabs(b,matches[1].id)
  else
   b.filter=nil;buildTabs(b)
  end
 end
 function P:TypeRecipeFilter(text)
  if not self:RecipeInputActive() or not self:SearchFieldReady() or self:StudioModal() or secretItem(text)
   or type(text)~='string' or self:HasVoiceRecord(text) then return end
  local t=self.tool
  local b=t.book
  self.topKey=nil;b.right=false;b.showTop=nil
  local matches=matchesFor({group=b.groups[b.group]},text)
  if not matches[1] then b.miss=text;self:DrawTools();return end
  applyMatches(b,text,matches)
  self:LoadBookSelection(t)
 end
 function P:EditRecipeFilter(t)
  local f,b=self.searchField,t.book
  local function ready()
   return self.tool==t and self.searchField==f and self:RecipeInputActive() and not f.recipeEdit
    and not self.tvActionFailed and not self.voiceCapture and not self.order and self:SearchFieldReady() and not self:StudioModal()
  end
  if not ready() then return end
  local box=self.recipePanel.recipeInput
  if GetCurrentKeyBoardFocus()==box then
   box:ClearFocus()
   if not ready() or GetCurrentKeyBoardFocus()==box then return end
  end
  f.recipeEdit={tool=t,model=self.model,group=b.groups[b.group]}
  self.model=self:NewModel(b.miss or b.filter and b.filter.query or '')
  self.model.search=true;self.model.stickBlocked=true
  self.tool=nil;self.topKey=nil;self.repeatAction=nil;f.voiceID=nil
  self.recipePanel:Hide();self:HideBagDetail();self:PlaceKeyboard();self:Refresh()
 end
 function P:FinishRecipeFilter(apply)
  local f=self.searchField
  local e=f and f.recipeEdit
  if not e or self.voiceCapture or self.tool or not self:SearchFieldReady() or self:StudioModal() then return end
  local b=e.tool.book
  local query=self:GetText():match('^%s*(.-)%s*$')
  if apply and query~='' then
   local matches=self:RecipeMatches()
   if not matches[1] then self:VoiceChannelNotice('No recipe matches. Try a shorter name.');return end
   applyMatches(b,query,matches)
  elseif apply then
   applyMatches(b,'')
  end
  f.voiceID=nil;f.recipeEdit=nil;self.tool=e.tool;self.model=e.model
  self.model.stickBlocked=true;self.topKey=nil;self.caret=nil;self.repeatAction=nil
  if apply then self:LoadBookSelection(e.tool) end
  self:Refresh()
 end
 function P:BookAction(t,action)
  local b=t.book
  local f=self.searchField
  if not f or not self:SearchFieldReady() or self:StudioModal() then return end
  b.showTop=nil
  local id=current(b).id
  if not b.edit and f.market and action=='topFive' then
   if not b.prices and (not f.rank or not f.rank.complete) and C_AuctionHouse.MakeItemKey then self:PriceRecipes(t) end
   if self.tool==t and f.rank and (f.rank.running or f.rank.complete or b.prices) then b.showTop=true;self:DrawTools()
   else self.keyboardHint:SetText('Choose Check all to compare this profession.') end
   return
  end
  if not b.edit and f.market and action=='recipeSearch' then return self:EditRecipeFilter(t) end
  if b.miss then
   if action=='delete' and #b.groups>1 then b.miss=nil
   elseif action=='clearFilter' or action=='close' then b.miss=nil;b.filter=nil;b.right=false;buildTabs(b);return self:LoadBookSelection(t)
   else return end
  end
  if not b.edit and b.filter and (action=='clearFilter' or action=='close' and not b.right) then
   b.filter=nil;b.right=false;buildTabs(b);return self:LoadBookSelection(t)
  end
  if b.ranked and not b.edit and action=='close' and not b.right then
   b.right=false;selectTab(b,1);return self:LoadBookSelection(t)
  end
  if b.edit then
   local delta=({up=1,down=-1,right=1,left=-1,shift=-10,symbols=10,channel=-10,suggest=10})[action]
   if delta then b.edit=math.max(0,math.min(999,b.edit+delta))
   elseif action=='select' or action=='plan' then
    savePlan(b,id,b.edit)
    if not f.market or b.fromList then return self:ShoppingList(false) end
    b.right=b.edit>0;b.edit=nil
    return self:LoadBookSelection(t)
   elseif action=='close' then
    if b.fromList then return self:ShoppingList(true) end
    b.edit=nil
   else return end
   return self:LoadBookSelection(t)
  elseif action=='plan' then
   b.edit=planned(b.state,id) or 1;b.right=false
   return self:LoadBookSelection(t)
  elseif action=='product' and f.market then
   local output=current(b).output
   if not positive(output) or not marketOK(self,f) then return end
   local name=itemName(output)
   if not name then
    local api=C_AuctionHouse
    local key=read(api.MakeItemKey,output)
    local info=key and read(api.GetItemKeyInfo,key)
    if type(info)=='table' and auctionText(info.itemName) then name=info.itemName end
   end
   if not name then
    read(C_Item and C_Item.RequestLoadItemDataByID,output)
    self:VoiceChannelNotice('Loading the finished item. Try Search AH again.');return
   end
   -- Search by output ID. Do not carry the plan quantity into a purchase.
   self:RequestMarket(name,output)
   return
  elseif action=='ranking' and f.market then
   local mode=rankings[rankMode(b)].next
   b.state.recipeRanking=mode
   local s=b.marketRank
   if b.ranked and s and s.complete then
    s.best,s.priced=rankRows(t,s);s.mode=mode;s.rate=b.rate
    if #s.best>0 then
     b.items={};b.row=1;b.right=false;b.previousTop=nil
     for i,v in ipairs(s.best) do b.items[i]=v.r end
    else selectTab(b,1);b.right=false end
    return self:LoadBookSelection(t)
   end
   self:DrawTools();return
  elseif action=='prices' or action=='space' and f.market then
   return self:PriceRecipes(t)
  elseif action=='select' and b.right then
   local row=t.items[t.index]
   if f.market and row.item and not row.alternative then
    counts(row,self)
    if row.ordered or not row.missing or row.missing==0 then
     self:DrawTools()
     self.keyboardHint:SetText(row.ordered and (row.ordered.confirmed and 'Order already submitted this visit. Check mail before buying more.' or 'Order unconfirmed. Check its status before buying more.') or (positive(row.collect) or positive(row.mail)) and self:SupplyDetail(row) or row.missing and 'Already stocked. Choose a missing ingredient.' or 'Bag count unavailable. Check bags first.')
     return
    end
   end
   if not row.item or itemName(row.item)~=row.label or not self.model:Accepts(row.label) then
    f.requestedItems=nil;self:AuctionList('ahMaterials');return
   end
   self.model.stickBlocked=true
   local applied
   if f.market then applied=self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil)
   else
    self:CloseTools();self:SetText(row.label)
    applied=self.searchField==f and self:GetText()==row.label and self:ApplySearchField()
   end
   if applied then
    local id=current(b).id
    local recent=b.state.recent
    for i=#recent,1,-1 do if recent[i]==id then table.remove(recent,i) end end
    table.insert(recent,1,id);recent[31]=nil
   end
   return
  elseif action=='right' and b.right then
   -- The Market wheel already has Recent. Keep the ingredient and any active scan.
   if not f.market then self:AuctionList('ahRecent') end
   return
  elseif action=='select' or action=='right' then b.right=true
  elseif action=='close' or action=='left' then
   if b.right then b.right=false
   elseif action=='close' then
    self.model.stickBlocked=true
    if b.fromSearch then self:FindRecipes(b.fromSearch)
    elseif t.returnWheel then self:BackToAuctionWheel(true) else self:CloseTools() end
    return
   else self:AuctionList('ahBags');return end
  elseif action=='delete' then
   if #b.groups<2 then
    self.keyboardHint:SetText('Open another crafting profession once to add its learned recipes.');return
   end
   b.filter=nil;b.fromSearch=nil;b.group=b.group%#b.groups+1;b.right=false
   buildTabs(b);self:LoadBookSelection(t);return
  elseif action=='space' or action=='pin' then
   if action=='space' and b.right and not itemName(t.items[t.index].item) then
    f.groups=nil;f.requestedItems=nil;self:AuctionList('ahMaterials');return
   end
   local id=current(b).id
   local pins=b.state.pins
   pins[id]=not pins[id] or nil
   local removing=b.tabs[b.tab].key=='pins'
   local row=b.row
   buildTabs(b,id)
   if removing then
    b.right=false
    if b.tabs[b.tab].key=='pins' then b.row=math.min(row,#b.items) end
   end
   if current(b).id~=id or removing then self:LoadBookSelection(t);return end
  elseif action=='shift' or action=='symbols' or action:match('^tab%d+$') then
   local i=tonumber(action:match('^tab(%d+)$')) or (b.tab-1+(action=='shift' and -1 or 1))%#b.tabs+1
   if not b.tabs[i] or i==b.tab and not b.ranked then return end
   if b.filter then
    b.filter=nil;table.remove(b.tabs,1);i=i-1
   end
   selectTab(b,i);b.right=false;self:LoadBookSelection(t);return
  else
   local pos=b.right and t.index or b.row
   local total=b.right and #t.items or #b.items
   local nextPos
   if action=='channel' or action=='suggest' then
    local key=b.right and 'partSlot' or 'slot'
    local size=b.right and partCount(b,f.market) or (b.lines or 5)
    if total<=size then return end
    b[key]=b[key] or (pos-1)%size
    local nextPage=(math.floor((pos-1)/size)+(action=='channel' and -1 or 1))%math.ceil(total/size)
    nextPos=math.min(total,nextPage*size+b[key]+1)
    if b.right then b.firstPart=nextPage*size+1 end
   elseif action=='up' or action=='down' then
    b.slot=nil;b.partSlot=nil
    nextPos=(pos-1+(action=='up' and -1 or 1))%total+1
   else return end
   if b.right then t.index=nextPos
   elseif nextPos~=pos then b.row=nextPos;self:LoadBookSelection(t);return end
  end
  self:DrawTools()
 end
 function P:MaterialRows(field,list,add,selected,multiplier)
  local choices=selected and {selected} or recipes(self)
  if #choices==0 then return end
  local r=choices[1]
  for _,v in ipairs(choices) do if v.id==field.recipeID then r=v;break end end
  field.recipeID=r.id
  if not selected and field.chooseRecipe then
   for _,v in ipairs(choices) do
    local choice=v
    list[#list+1]={label=choice.name,result={browse=true,icon=choice.icon},price=choice==r and 'Selected' or 'View materials',
     run=function()
      field.chooseRecipe=nil;field.recipeID=choice.id;field.positions.ahMaterials=1
      self:AuctionList('ahMaterials')
     end}
   end
   return
  end
  local rows,byID,loading={},{},{}
  for i,part in ipairs(r.parts) do
   if i>48 then break end
   if type(part)=='table' and positive(part.item) and positive(part.qty) then
    local id=part.item
    local row=byID[id]
    if not row then
     row={item=id,qty=part.qty,alternative=part.alternative,order=i,result={browse=true,icon=read(C_Item and C_Item.GetItemIconByID,id)}}
     rows[#rows+1]=row;byID[id]=row
    elseif not row.alternative and not part.alternative then row.qty=row.qty+part.qty end
   end
  end
  for _,row in ipairs(rows) do row.qty=row.qty*(multiplier or 1);counts(row) end
  table.sort(rows,function(a,b)
   local x,y=(a.missing or 0)>0,(b.missing or 0)>0
   if x~=y then return x end
   return a.order<b.order
  end)
  for _,row in ipairs(rows) do
   row.label=itemName(row.item)
   if row.label then
    for i,name in ipairs(materials) do if name==row.label then table.remove(materials,i);break end end
    table.insert(materials,1,row.label);materials[49]=nil;field.matchCache=nil
    add(row)
   else
    loading[row.item]=true
    if not field.requestedItems then field.requestedItems={} end
    if not field.requestedItems[row.item] then
     field.requestedItems[row.item]=true
     read(C_Item and C_Item.RequestLoadItemDataByID,row.item)
    end
    row.label='Loading item...';row.run=function() self:AuctionList('ahMaterials') end
    list[#list+1]=row
   end
  end
  if #choices>1 then
   list[#list+1]=entry('Choose another recipe',function() self:ToggleRecipes() end)
  end
  return r.name,loading
 end
 function P:ToggleRecipes()
  local f=self.searchField
  if not f or not self:SearchFieldReady() then return end
  f.chooseRecipe=not f.chooseRecipe;f.positions.ahMaterials=1
  self:AuctionList('ahMaterials')
 end
end

local titles={ahMaterials='Materials',ahResults='Results   /   Lowest listed price',ahBags='Bags   /   Item names',ahRecent='Recent   /   This session'}
local blank={ahMaterials='Select a recipe in Professions first, then return here.',ahResults='Use Search in WoW first, then refresh here.',ahBags='No bag items available.',ahRecent='Applied searches will appear here.'}
-- Only open on the player's own shortcut or a PadChat control. No Blizzard
-- frame hooks, focus changes, query, quote or purchase on choosing a spoke.
function P:ShoppingUses(t)
 local f=self.searchField
 if not t or self.tool~=t or t.auction~='ahList' or t.review or not f or not self:SearchFieldReady() or self:StudioModal() then return end
 local source=t.items[t.index]
 if not source or not source.uses then return end
 local function back()
  if self.searchField==f then self:ShoppingList(nil,t) end
 end
 local items={}
 for _,v in ipairs(source.uses) do
  items[#items+1]={label=v.name,each=v.each,crafts=v.crafts,material=source,
   price=tostring(v.each*v.crafts),result={browse=true,icon=v.icon},run=back}
 end
 self:Tools('Recipes',items,false,back,'ahUses')
end
function P:ShoppingGuide(landing)
 local f=self.searchField
 f.positions=f.positions or {}
 local function step(label,hint,fn)
  return {label=label,hint=hint,run=function()
   if self.searchField==f and self:SearchFieldReady() and not self:StudioModal() then fn() end
  end}
 end
 local plan=self:ControllerBindingMode()=='sony' and 'Options' or 'Start'
 local items={
  step('1. Set your craft quantity','Choose Recipes. Press '..plan..', adjust the count, then confirm. Zero removes a plan.',function() self:AuctionList('ahMaterials') end),
  step('2. Check profit','Saved prices appear right away. Refresh all updates the open profession.',function() self:AuctionList('ahMaterials') end),
  step('3. Choose an ingredient','Choose a missing item. Check its total before confirming. Collect purchases in your mail.',function() self:AuctionList('ahMaterials') end)
 }
 self:Tools('Recipes',items,false,function()
  self:CloseTools()
  if self.searchField==f then self:AuctionWheel(landing) end
 end,'ahGuide')
end
function P:AuctionWheel(landing,returnAction)
 if self.searchField and self.searchField.recipeEdit then return end
 local f=self.searchField
 if not self.open or not f or not f.auction or not self.browseKeys or self.tool
  or self.voiceCapture or self.order or self:StudioModal() or not self:SearchFieldReady() then return end
 local supported=self:MarketAvailable()
 local entries,index={},1
 local function choice(label,icon,hint,action)
  if returnAction==action then index=#entries+1 end
  local row={label=label,icon=icon,hint=hint}
  row.run=function()
   if self.searchField~=f or not self.browseKeys or not self.tool or self.tool.items~=entries
    or self.order or self.voiceCapture or self:StudioModal() or not self:SearchFieldReady() then return end
   local market=action=='market' or supported and (action=='ahMaterials' or action=='report') or action~='native' and action~='chat' and (f.market or landing and supported)
   if market and not self:MarketAvailable() then return end
   if (not not market)~=(not not f.market) then self:ToggleMarket() else self:CloseTools() end
   if not self.open or self.searchField~=f or self.tool or not self:SearchFieldReady() then return end
   if action=='report' then self:AuctionReport('ahSales')
   elseif action=='chat' then self:AuctionChat()
   elseif action~='market' and action~='native' then self:AuctionList(action) end
   if landing and self.searchField==f and self.tool and self.tool.auction then
    self.tool.returnWheel=true;self:DrawTools()
   end
  end
  entries[#entries+1]=row
 end
 if supported then choice('Market','INV_Misc_Coin_01','Search prices in PadChat','market')
 else choice('Search','INV_Misc_Spyglass_03','Type a WoW search','native') end
 choice('Sales','INV_Misc_Coin_02','Sell check, sales and purchases','report')
 if not supported then choice(self:ManualAuctionInput() and 'Chat help' or 'Chat','INV_Letter_15','Return to chat','chat') end
 choice('Recent','INV_Misc_PocketWatch_01','Pinned and recent searches','ahRecent')
 choice('Recipes','Trade_Alchemy','Browse your professions','ahMaterials')
 choice('Bags','INV_Misc_Bag_08','Find a bag item','ahBags')
 self:Tools('Auction House',entries,true,landing and function() self:Close() end or nil,nil,nil,true,index)
end
-- Restore the item, never the previous price, quantity or callback.
-- A new search or deliberate change of sort order still starts at the top.
local function restoreAuctionRow(t,previous)
 local row=previous and not previous.empty and previous.items[previous.index]
 local key=t.auction=='ahResults' and 'stamp' or 'label'
 local wanted=row and row[key] or t.job and t.job.restoreStamp
 if t.empty or not wanted then return end
 if t.job then t.job.restoreStamp=nil end
 local found
 for i,candidate in ipairs(t.items) do
  if candidate[key]==wanted then
   if found then t.review=true;return end
   found=i
  end
 end
 if found then t.index=found else t.review=true end
end
function P:AuctionList(tab,previous)
 if not titles[tab] or not self.open or not self.searchField or not self.searchField.auction or not self:SearchFieldReady() then return end
 local field=self.searchField
 field.positions=field.positions or {}
 local list,seen={},{}
 local title=titles[tab]
 local recipe,loading
 if tab~='ahMaterials' then field.chooseRecipe=nil end
 local function add(row)
  if not auctionText(row.label) or not self.model:Accepts(row.label) then return end
  if tab=='ahRecent' then
   self:DecorateSearch(row)
   if row.seen then row.price=(row.pinned and 'Pinned   ' or '')..row.seen end
  end
  row.run=function()
   if self.searchField~=field or not self:SearchFieldReady() then self:Close();return end
   -- Copying a name also requires a fresh result after a list resort.
   if tab=='ahResults' and row.stamp then
    local ok,current=pcall(freshListing,row)
    if not ok or not current then
     self.tool.notice='Listings changed. Refresh and choose again.';self:DrawTools();return
    end
   end
   if row.bagItem and not sameSlot(row.bagItem) then
    self:AuctionList(tab,self.tool);self.tool.notice='Bag contents changed. Choose again.';self:DrawTools();return
   end
   self.model.stickBlocked=true
   if field.market and tab~='ahResults' then return self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil) end
   self:CloseTools();self:SetText(row.label)
  end
  list[#list+1]=row
 end
 local returnToMarket
 if tab=='ahResults' then
  -- With no Market request, reuse the native viewer for an unchanged
  -- search from this visit. Never infer a recipe quantity from native rows.
  if field.market and not field.job and marketOK(self,field) and self:HasAuctionResults() then
   self:ToggleMarket()
   if field.market or self.searchField~=field or not self.open then return end
   returnToMarket=true
  elseif not field.market and self.tool and self.tool.auction==tab then
   returnToMarket=self.tool.returnToMarket
  end
  -- R1 also works if the user reopened the editor before results arrived.
  if field.market then
   field.resultJump=field.job and field.job.received and field.job or nil
   field.resultRows=nil
  else
   field.resultJump=self.browseKeys and self:HasAuctionResults() and self.resultArrival.query or nil
   field.resultRows=field.resultJump and self.resultArrival.shown or nil
  end
  local ok,results=pcall(function()
   if field.market and not field.resultJump then return end
   return field.resultRows or C_AuctionHouse.GetBrowseResults()
  end)
  if ok and not secretItem(results) and type(results)=='table' then
   for i,v in ipairs(results) do
    local loaded,row=pcall(readResult,v)
    if loaded and row and (not field.market or matches(field.job,v.itemKey,row.label) and row.stamp and row.quantity and row.quantity>0 and row.minimum) then
     row.order=i;add(row)
    end
   end
  end
  -- Estimates are informational only. Cache a single unambiguous matching
  -- commodity from the player's own completed search, never a quote.
  local job=field.market and field.job
  if job and job.received and not job.seenPrices and #list>0 then
   field.prices=field.prices or {}
   job.seenPrices={}
   for _,row in ipairs(list) do
    if row.stamp and validAmount(row.minimum) and row.minimum>0 then
     local last=field.prices[row.stamp]
     if last then job.seenPrices[row.stamp]=row.minimum-last end
     field.prices[row.stamp]=row.minimum
    end
   end
  end
  for _,row in ipairs(list) do
   local delta=job and job.seenPrices and job.seenPrices[row.stamp]
   if delta and delta~=0 then row.change=(delta>0 and 'Up ' or 'Down ')..priceText(math.abs(delta)) end
  end
  if job and job.id and job.required and job.received and not job.estimatedAt then
   if #list==1 and list[1].commodity then
    job.estimatedAt=GetTime()
    field.estimates=field.estimates or {}
    field.estimates[job.id]={unit=list[1].minimum,available=list[1].quantity,expires=job.estimatedAt+60}
   end
  end
  if field.sortByName then title='Results   /   Name' end
  table.sort(list,function(a,b)
   if field.fromHeading and not field.sortByName then return a.order<b.order end
   if not field.sortByName and a.minimum~=b.minimum then return (a.minimum or math.huge)<(b.minimum or math.huge) end
   if a.label~=b.label then return a.label<b.label end
   return a.order<b.order
  end)
 elseif tab=='ahMaterials' then
  if self:OpenRecipeBook() then return end
  recipe,loading=self:MaterialRows(field,list,add)
 elseif tab=='ahBags' then
  for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
   local ok,n=pcall(function() return C_Container.GetContainerNumSlots(bag) end)
   if ok and validAmount(n) then
    for slot=1,n do
     local loaded,v=pcall(bagSlot,bag,slot)
     if loaded and v and not seen[v.label] then
      seen[v.label]=true;add({label=v.label:sub(2,-2),bagItem=v})
     end
    end
   end
  end
  table.sort(list,function(a,b) return a.label<b.label end)
 else
  for _,text in ipairs(self:SearchPins()) do
   if auctionText(text) and not self:HasVoiceRecord(text) and not seen[text] then
    add({label=text,pinned=true,price='Pinned'});seen[text]=true
   end
  end
  for _,text in ipairs(recentSearches) do if not seen[text] then add({label=text}) end end
 end
 if #list>0 and (tab=='ahBags' or tab=='ahResults') then
  if tab=='ahResults' then pcall(self.NoteMarketItems,self,list) end
  rememberNames(field,list,tab=='ahBags' and 'Bags' or 'Results')
 end
 local empty=#list==0
 if tab=='ahResults' and field.market and field.job then field.job.hasListings=not empty end
 if empty then
  local label=blank[tab]
  if field.market and tab=='ahResults' then
   local job=field.job
   label=not job and 'Type an item and choose Search, or open Recipes.' or job.waiting and 'Checking prices...'
    or job.failed and 'Search failed. Try again.' or not job.received and 'Search timed out. Try again.' or 'No matching listings. Try another search.'
  end
  list[1]=entry(label,function() self:AuctionList(tab) end)
 end
 self:HideBagDetail()
 self:Tools(title,list,false,nil,tab)
 if self.tool and self.tool.auction==tab then
  self.tool.empty=empty
  if field.market and tab=='ahResults' then
   local job=field.job
   self.tool.job=job
   local viewer=self.tool
   self.tool.back=function()
    if viewer.returnWheel and not job then self:BackToAuctionWheel(true) else self:MarketBack(field,job) end
   end
  end
  if tab=='ahResults' and not empty and field.resultJump and self.browseKeys then
   local ok,house=pcall(listingPanel,self,field)
   self.tool.viewListing=ok and house~=nil and not (self.tool.job and self.tool.job.comparison)
  end
  if tab=='ahResults' and self.TraceAuctionField then
   self:TraceAuctionField(empty and 'results-empty' or self.tool.viewListing and 'results-view' or 'results-edit')
  end
  self.tool.recipe=recipe;self.tool.loadingItems=loading
  if returnToMarket then
   self.tool.returnToMarket=true
   self.tool.back=function()
    self:CloseTools()
    if self.searchField==field and not field.market then self:ToggleMarket() end
   end
  end
  if field.fromHeading and tab=='ahResults' then self.tool.back=function() self:Close() end end
  if field.chooseRecipe then self.tool.back=function() self:ToggleRecipes() end end
  self.tool.index=math.min(#list,field.positions[tab] or 1)
  if previous then self.tool.returnWheel=previous.returnWheel end
  restoreAuctionRow(self.tool,previous)
  if not empty then field.positions[tab]=self.tool.index end
  self:DrawTools()
 end
end
function P:AuctionScroll(delta)
 if type(delta)~='number' or delta==0 or not self.tool or not self.tool.auction then return end
 if self.tool.book or #self.tool.items>(self.tool.pageSize or 5) then self:Act(delta>0 and 'channel' or 'suggest') end
end
function P:AuctionMove(t,action)
 local field=self.searchField
 local tab=t.auction
 if (tab=='ahSales' or tab=='ahBought' or tab=='ahSummary' or tab=='ahActive' or tab=='ahSell' or tab=='ahCost') and action~='up' and action~='down' then
  if tab=='ahCost' or tab=='ahSummary' or action~='channel' and action~='suggest' then return self:ReportMove(t,action) end
 end
 if tab=='ahResults' then
  if action=='suggest' and not t.review and t.job and t.job==field.job and marketOK(self,field) then
   local row=nextMaterial(self,t)
   if row then return self:MarketBack(field,t.job,row.item) end
  end
  if not field.market and action=='left' and self:MarketAvailable() then return self:ToggleMarket() end
  if field.market and action=='space' and field.job then return self:RequestMarket(field.job.text,field.job.id,field.job.required) end
 end
 if tab=='ahFind' and (action=='space' or action=='delete') then return end
 if tab=='ahMatches' and action=='delete' then
  local id=t.items[t.index].material
  if id and not self.order and not self.voiceCapture and self:SearchFieldReady() then
   self:ShoppingList(false)
   self:HighlightMissing(field,id)
  end
  return
 end
 if tab=='ahRecent' and action=='delete' then return self:ToggleSearchPin(t) end
 if tab=='ahList' then
  if action=='left' then return self:AuctionList('ahResults') end
  if action=='right' then return self:AuctionList('ahBags') end
  if action=='delete' then return self:ShoppingList(not field.planRecipes) end
  if action=='space' then field.groups=nil;field.requestedItems=nil;return self:ShoppingList() end
 end
 if tab=='ahMaterials' then
  if action=='delete' and not t.empty then return self:ToggleRecipes() end
  if action=='space' then field.requestedItems=nil end
 end
 if (tab=='ahGuide' or tab=='ahUses' or tab=='ahMatches') and action=='space' then return end
 if action=='space' or action=='delete' and tab=='ahResults' then
  if action=='delete' then field.sortByName=not field.sortByName;field.positions[tab]=1 end
  local retain=action=='space' and (tab=='ahResults' or tab=='ahBags' or tab=='ahRecent')
  self:AuctionList(tab,retain and t or nil)
 elseif action=='left' or action=='right' then
  for i,key in ipairs(tabs) do
   if key==tab then
    local other=tabs[i+(action=='right' and 1 or -1)]
    if other=='ahBags' then
     -- Results can borrow the native list. Leave it before planning so
     -- ingredients still search prices in the mode the player chose.
     if t.returnToMarket then
      self:ToggleMarket()
      if self.searchField~=field or not field.market then return end
     end
     self:AuctionList('ahBags')
    elseif other then self:AuctionList(other) end
    return
   end
  end
 else
  local size=t.pageSize or 5
  local step=({up=-1,down=1,channel=-size,suggest=size,shift=1-t.index,symbols=#t.items-t.index})[action]
  if not step then return end
  local oldIndex=t.index
  if action=='channel' or action=='suggest' then
   -- A partial last page must not change the row on the return trip.
   local row=t.pageRow or (t.index-1)%size
   local page=math.floor((t.index-1)/size)+step/size
   if page<0 or page>=math.ceil(#t.items/(t.pageSize or 5)) then return end
   t.pageRow=row;t.index=math.min(#t.items,page*size+row+1)
  else
   t.pageRow=nil;t.index=math.min(#t.items,math.max(1,t.index+step))
  end
  if t.index~=oldIndex then t.review=nil end
  field.positions[tab]=t.index
  if tab~='ahList' then t.notice=nil end
  self:DrawTools()
 end
end

-- Direct navigation. Only PadChat's own input frame and outline are created.
-- Leave the original controls, scripts, binding stack and arrow manager alone.
do
 local windows={
  {'OddJobsFrame','Odd Jobs'},{'CraftServicesFrame','Craft Services'},
  {'DetailsOptionsWindow','Details'},{'GearGuideFrame','Gear Guide'},{'GearQuestLogFrame','GearQuest'},{'OneForAllFrame','OneForAll'},
  {'CoinwardenMain','Coinwarden'},{'ForeverProfitFrame','Forever Profit'},{'FishingCoachMainFrame','Fishing Coach'},
  {'WaylaidHelperFrame','Waylaid Helper'},{'KeepOrTossFrame','Keep or Toss'},{'HerbsenseGuide','Herbsense'},
  {'DungeonNavFrame','Dungeon Nav'},{'RSExplorerFrame','RareScanner'},
  {'GearFinderClassicFrame','Gear Finder'},{'HeadHunterMainFrame','HeadHunter'},
  {'GrudgekeeperFrame','Grudgekeeper'},{'ForeverDungeonJournalFrame','Dungeon Journal'},
  {'AtlasLoot_GUI-Frame','AtlasLoot'},{'AtlasLoot_GUI-FavouritesFrame','AtlasLoot favourites'},
  {'AtlasFavListMainFrame','AtlasLoot favourites'},{'DBM_GUI_OptionsFrame','DBM'},
 }
 local function usable(f)
  return f and not (issecretvalue and issecretvalue(f)) and f.IsForbidden and not f:IsForbidden()
   and f.IsProtected and not f:IsProtected() and f.IsVisible and f:IsVisible()
   and (not f.GetEffectiveAlpha or f:GetEffectiveAlpha()>.05)
 end
 local function shown(f)
  local ok,v=pcall(usable,f)
  return ok and v
 end
 local function page(root)
  if usable(root) then
   for _,p in ipairs({root:GetChildren()}) do
    if usable(p) and (p.list or p.postBtn) then return p end
   end
  end
 end
 local function context(form)
  return table.concat({tostring(form.svc.value),tostring(form.opt.value),tostring((form.offer or form.price).value)},'\031')
 end
 local function noteContext(box)
  if not box or not OddJobsFrame or P.auctionOpen or InCombatLockdown() or P.tvActionFailed or P:TradeActive()
   or not usable(box) or not box.GetParent or box:GetParent()~=page(OddJobsFrame)
   or not box:IsObjectType('EditBox') or box:IsPassword() or box:IsNumeric() or box:IsMultiLine()
   or P:FieldWriteLocked(box) or not box:GetScript('OnTextChanged') then return end
  local p=box:GetParent()
  if p.postBtn and p.note==box then return 'request/'..context(p) end
  for i,slot in ipairs(p.slots or {}) do
   if slot.note==box then return 'offer/'..i..'/'..context(slot) end
  end
 end
 function P:AddonNoteContext(box)
  if not shown(OddJobsFrame) then return end
  local ok,value=pcall(noteContext,box)
  if ok then return value end
 end
 function P:CheckAddonNote(field,text)
  if self:AddonNoteContext(field.box)~=field.context or text:find('[%c|]') or #text:gsub('[\128-\191]','')>60 then
   self:VoiceChannelNotice('Check the service and use up to 60 plain characters.');return false
  end
  return true
 end
 function P:CommitAddonNote(field)
  local b=field.box
  if not field.context or self:AddonNoteContext(b)~=field.context then return end
  -- Odd Jobs ignores SetText changes when updating its local form model.
  local ok=pcall(b:GetScript('OnTextChanged'),b,true)
  if ok and field.returnToAddon and self:AddonNoteContext(b)==field.context then
   self:ResumeAddonNavigation(field.returnToAddon,b)
  end
  self:VoiceChannelNotice(ok and 'Note updated. Review it in Odd Jobs.' or 'Check the note in Odd Jobs.')
  return ok
 end
 local function blocked()
  local box=GetCurrentKeyBoardFocus()
  -- Odd Jobs focuses its own numeric edit as soon as its price popup opens.
  -- Keep Back available there without taking input from any other edit box.
  local ownPrice=box and P.addonNav and P.addonNav.root.f==OddJobsFrame
   and shown(OddJobsPriceFrame) and box==OddJobsPriceFrame.edit
  if InCombatLockdown() or P.auctionOpen or P:AuctionReturning() or P:TradeActive() or P.tvActionFailed or P:StudioModal()
   or P.voiceCapture or P.voiceField or P.voiceProbeToken or P.numberInputSuspended or P.padInactive
   or (box and not ownPrice) or CursorHasItem and CursorHasItem()
   or AuctionHouseFrame and AuctionHouseFrame:IsVisible() or GameMenuFrame and GameMenuFrame:IsVisible() then return true end
  for i=1,4 do
   local f=_G['StaticPopup'..i]
   if f and f:IsVisible() then return true end
  end
 end
 local function roots()
  local list={}
  for _,pair in ipairs(windows) do
   local f=_G[pair[1]]
   if shown(f) then list[#list+1]={f=f,label=pair[2],name=pair[1]} end
  end
  return list
 end
 function P:AddonShortcut()
  if self.searchField or self.inviteReady or self.invitePicking or self.bagLinks or self.auctionOpen then return end
  local found=false
  for _,v in ipairs(windows) do if shown(_G[v[1]]) then found=true;break end end
  if not found then return end
  local ok,busy=pcall(blocked)
  if ok and not busy then return 'Navigate' end
 end
 local function rect(f)
  local x,y,w,h=f:GetRect()
  if not x or not y or not w or not h or w<5 or h<5 then return end
  local s=f:GetEffectiveScale()/UIParent:GetEffectiveScale()
  return {b=f,x=(x+w*.5)*s,y=(y+h*.5)*s,w=w*s,h=h*s,scale=s}
 end
 local function layer(state)
  local f=state.root.f
  if _G[state.root.name]~=f or not usable(f) then return end
  if f==OddJobsFrame then
   if shown(OddJobsDropdownPopup) then return OddJobsDropdownPopup end
   if shown(OddJobsPriceFrame) then return OddJobsPriceFrame end
   if shown(OddJobsPlayerMenu) then return OddJobsPlayerMenu end
  end
  return f
 end
 local function identity(f)
  local q=f.req or f:GetParent() and f:GetParent().req
  if type(q)=='table' then return q,q.sender end
  if type(f.item)=='table' and f.item.data and f.item.key then
   return f.item.key,f.item.data.name
  end
  if f:IsObjectType('EditBox') then return P:AddonNoteContext(f),f:GetText() end
  return f:GetScript('OnClick'),f:GetText()
 end
 local function collect(root)
  local result,seen={},0
  local bounds=rect(root)
  if not bounds then return result end
  local function visit(parent,scroll,depth)
   if depth>12 or seen>1200 then return end
   for _,f in ipairs({parent:GetChildren()}) do
    seen=seen+1
    if seen>1200 then return end
    if usable(f) then
     local pane=scroll
     if f:IsObjectType('ScrollFrame') then pane=rect(f) end
     local edit=f:IsObjectType('EditBox')
     local button=(f:IsObjectType('Button') or f:IsObjectType('CheckButton')) and f:GetScript('OnClick') and f.Click
     if (button or edit and P:AddonNoteContext(f)) and f:IsEnabled() and f:IsMouseEnabled()
      and not f:GetAttribute('type') and not f:GetAttribute('type1') and not f:GetAttribute('macrotext') then
      local node=rect(f)
      if node and math.abs(node.x-bounds.x)<bounds.w/2+4
       and (pane or math.abs(node.y-bounds.y)<bounds.h/2+4) then
       node.scroll=pane;node.edit=edit
       node.off=pane and (math.abs(node.y-pane.y)>pane.h/2 or math.abs(node.x-pane.x)>pane.w/2)
       node.a,node.c=identity(f)
       result[#result+1]=node
      end
     end
     if f:GetNumChildren()>0 then visit(f,pane,depth+1) end
    end
   end
  end
  visit(root,nil,0)
  return result
 end
 local directions={PADDLEFT={-1,0},PADDRIGHT={1,0},PADDUP={0,1},PADDDOWN={0,-1}}
 -- Remember a visible control only while it still represents the same
 -- action. Never retain chat text or a request object between visits.
 local remembered=setmetatable({},{__mode='k'})
 local function nextNode(list,from,dir,column)
  local best,score,aligned,alignedScore
  for _,v in ipairs(list) do
   local same=from.scroll and v.scroll and from.scroll.b==v.scroll.b
   if v.b~=from.b and (not v.off or same and dir[2]~=0 and math.abs(v.x-v.scroll.x)<=v.scroll.w/2) then
    local dx,dy=v.x-(column or from.x),v.y-from.y
    local along=dx*dir[1]+dy*dir[2]
    local side=math.abs(dx*dir[2]+dy*dir[1])
    local size=dir[1]==0 and v.w or v.h
    local depth=dir[1]==0 and math.min(from.h,v.h) or math.min(from.w,v.w)
    local drift=math.max(0,side-size*.5)
    local across=dir[1]==0 and from.w or from.h
    local lane=math.min(size,across)
    -- Prefer the next control in the same row/column. A broad list row
    -- underneath several tabs remains reachable from any of those tabs.
    local offset=column and drift or math.max(0,side-math.abs(size-across)*.5)
    if along>depth*.42 and (drift<=along*1.8 or side<=size*.5+6) then
     local cost=along+drift*3+math.min(side,100)*.12+math.min(lane,offset)*1.6
     if not score or cost<score then best,score=v,cost end
     if side<=size*.5+3 and (not alignedScore or cost<alignedScore) then
      aligned,alignedScore=v,cost
     end
    end
   end
  end
  if aligned and alignedScore<=score*2 then return aligned end
  return best
 end
 -- Only dismiss the exact window being navigated. Odd Jobs uses Hide
 -- for its own X. Other recognised roots must opt into Escape dismissal.
 local function closable(state)
  if state.root.f==OddJobsFrame then return true end
  if type(UISpecialFrames)=='table' then
   for _,name in ipairs(UISpecialFrames) do
    if name==state.root.name then return true end
   end
  end
 end
 local function paint(state,v)
  local frame=state.frame
  state.current=v
  local empty=not v
  if empty then
   if state.layer==state.root.f and not closable(state) then return P:StopAddonNavigation() end
   v=rect(state.layer)
   if not v then return P:StopAddonNavigation() end
  elseif state.layer==state.root.f then
   remembered[state.layer]=not v.edit and not v.b.req and type(v.a)~='table'
    and {b=v.b,a=v.a,c=v.c,at=GetTime()} or nil
  end
  frame:ClearAllPoints()
  frame:SetSize(v.w+6,v.h+6)
  frame:SetPoint('CENTER',UIParent,'BOTTOMLEFT',v.x,v.y)
  local title=state.root.label
  local back=state.layer~=state.root.f and 'Back' or closable(state) and 'Close' or 'Exit navigation'
  local sony=P:ControllerBindingMode()=='sony'
  local selectHint=empty and '' or '     D-pad  Move     '..(sony and 'Cross' or 'A')..(v.edit and '  Type' or '  Select')
  frame.caption:SetText(title..selectHint..'     '..(sony and 'Circle' or 'B')..'  '..back
   ..(state.multiple and (sony and '     L1/R1  Window' or '     LB/RB  Window') or ''))
  frame:Show()
 end
 local function focus(state,v)
  local pane=v.scroll
  if pane then
   local s=pane.b
   local top=v.y+v.h/2-pane.y-pane.h/2
   local bottom=v.y-v.h/2-pane.y+pane.h/2
   local delta=top>0 and top or bottom<0 and bottom or 0
   if math.abs(delta)>.25 then
    local before=s:GetVerticalScroll()
    local at=math.max(0,math.min(s:GetVerticalScrollRange(),before-delta/pane.scale))
    s:SetVerticalScroll(at)
    v.y=v.y+(at-before)*pane.scale
   end
   if math.abs(v.y-pane.y)>pane.h/2 or math.abs(v.x-pane.x)>pane.w/2 then
    return P:StopAddonNavigation()
   end
  end
  paint(state,v)
 end
 local function locate(state)
  local root=layer(state)
  if not root then return end
  if state.layer~=root then
   if state.layer then state.recall=nil end
   state.layer=root;state.press=nil;state.current=nil;state.back=nil
   state.repeatKey=nil;state.returnStep=nil;state.column=nil
  end
  local list=collect(root)
  local best,nearest
  local saved=state.saved[root]
  for _,v in ipairs(list) do
   if not v.off then
    if state.current and v.b==state.current.b or not state.current and saved==v.b then return v,list end
    if state.current then
     local old=state.current
     local distance=(v.x-old.x)^2+(v.y-old.y)^2
     if not nearest or distance<nearest then best=v;nearest=distance end
    elseif not saved and state.recall and state.recall.b==v.b and state.recall.a==v.a and state.recall.c==v.c then
     return v,list
    end
    if root==OddJobsFrame and not state.current and not saved and not v.edit
     and (v.b:GetText() or ''):match('^Providers') then best=v;nearest=0 end
    if not nearest and (not best or v.y>best.y+10 or math.abs(v.y-best.y)<=10 and v.x<best.x) then best=v end
   end
  end
  return best,list
 end
 function P:StopAddonNavigation()
  local state=self.addonNav
  if not state then return end
  self.addonNav=nil
  state.frame:Hide()
  if not InCombatLockdown() then pcall(state.frame.EnableGamePadButton,state.frame,false) end
 end
 local function update(state,key,release)
  if P.open or blocked() then return P:StopAddonNavigation() end
  local root=layer(state)
  if not root then return P:StopAddonNavigation() end
  if not key and state.current and root==state.layer and usable(state.current.b) then
   local current=state.current
   local r=rect(current.b)
   if r and current.b:IsEnabled() and current.b:IsMouseEnabled() and r.x==current.x and r.y==current.y and r.w==current.w and r.h==current.h then
    local a,c=identity(current.b)
    if a==current.a and c==current.c then return end
    state.press=nil
   end
  end
  if key=='PAD2' then
   state.press=nil;state.repeatKey=nil
   if not release then
    state.back=root==state.layer and root or nil
    return
   end
   local same=state.back==root and state.layer==root
   state.back=nil
   if not same then
    key=nil
   elseif root==state.root.f then
    local close=closable(state)
    P:StopAddonNavigation()
    if close and not P.open and not P.addonNav and not blocked() and layer(state)==root then
     root:Hide()
    end
    return
   else
    root:Hide();key=nil
    if P.addonNav~=state then return end
    if P.open or blocked() then return P:StopAddonNavigation() end
   end
  elseif (key=='PADLSHOULDER' or key=='PADRSHOULDER') and release and root==state.root.f then
   local choices=roots()
   for i,r in ipairs(choices) do
    if r.f==root then state.root=choices[(i-1+(key=='PADLSHOULDER' and -1 or 1))%#choices+1];break end
   end
   state.multiple=#choices>1
  end
  local v,list=locate(state)
  if not v then
   if not layer(state) then return P:StopAddonNavigation() end
   return paint(state,nil)
  end
  if key=='PAD1' then
   state.returnStep=nil;state.repeatKey=nil
   local pressed=state.press
   state.press=nil
   if not release then
    local old=state.current
    if old and old.b==v.b and old.a==v.a and old.c==v.c
     and math.abs(v.x-old.x)<2 and math.abs(v.y-old.y)<2
     and math.abs(v.w-old.w)<2 and math.abs(v.h-old.h)<2 then state.press=v end
   elseif pressed and pressed.b==v.b and pressed.a==v.a and pressed.c==v.c
    and math.abs(v.x-pressed.x)<2 and math.abs(v.y-pressed.y)<2
    and math.abs(v.w-pressed.w)<2 and math.abs(v.h-pressed.h)<2 then
    if v.edit then
     P:StopAddonNavigation()
     if P:AddonNoteContext(v.b) then
      P:Open(v.b)
      if P.searchField and P.searchField.box==v.b and P.searchField.kind=='addonNote' then
       P.searchField.returnToAddon=state.root
      end
     end
     return
    end
    state.saved[state.layer]=v.b
    v.b:Click('LeftButton')
    if P.addonNav~=state then return end
    if P.open or blocked() then return P:StopAddonNavigation() end
    v=locate(state)
    if not v then
     if not layer(state) then return P:StopAddonNavigation() end
     return paint(state,nil)
    end
   end
  elseif directions[key] and not release then
   state.press=nil
   local dir=directions[key]
   local step=state.returnStep
   local dest
   -- Reverse the last move exactly across uneven rows, even when the
   -- nearest button to the centre of a wide row is a different tab.
   if step and step.to==v.b and step.x==-dir[1] and step.y==-dir[2] then
    for _,candidate in ipairs(list) do
     if not candidate.off and candidate.b==step.b and candidate.a==step.a and candidate.c==step.c
      and (candidate.x-v.x)*dir[1]+(candidate.y-v.y)*dir[2]>0 then dest=candidate;break end
    end
   end
   -- Preserve the original column through multiple full-width rows.
   -- A horizontal move, popup or shifted row starts a new column.
   local column
   if dir[2]~=0 then
    local anchor=state.column
    column=anchor and anchor.layer==state.layer and anchor.b==v.b and anchor.a==v.a and anchor.c==v.c
     and math.abs(v.x-anchor.x)<=v.w*.5 and anchor.x or v.x
   end
   dest=dest or nextNode(list,v,dir,column)
   if dest then
    state.column=column and {x=column,b=dest.b,a=dest.a,c=dest.c,layer=state.layer} or nil
    state.returnStep={x=dir[1],y=dir[2],to=dest.b,b=v.b,a=v.a,c=v.c}
    v=dest
   end
  end
  state.saved[state.layer]=v.b
  focus(state,v)
 end
 local function dispatch(key,up)
  local state=P.addonNav
  if not state then return end
  if not pcall(update,state,key,up) then P:StopAddonNavigation() end
 end
 local function makeFrame()
  local f=P.NewFrame('Frame',nil,UIParent)
  f:Hide();f:SetFrameStrata('TOOLTIP');f:EnableMouse(false)
  for _,edge in ipairs({'TOP','BOTTOM','LEFT','RIGHT'}) do
   local t=f:CreateTexture(nil,'OVERLAY')
   t:SetColorTexture(1,.83,.09,1)
   if edge=='TOP' or edge=='BOTTOM' then
    t:SetHeight(3);t:SetPoint(edge..'LEFT');t:SetPoint(edge..'RIGHT')
   else
    t:SetWidth(3);t:SetPoint('TOP'..edge);t:SetPoint('BOTTOM'..edge)
   end
  end
  local banner=f:CreateTexture(nil,'BACKGROUND')
  banner:SetColorTexture(.025,.02,.055,.93);banner:SetSize(638,30)
  banner:SetPoint('BOTTOM',UIParent,'BOTTOM',0,42)
  f.caption=f:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  f.caption:SetPoint('CENTER',banner,'CENTER')
  f:SetScript('OnGamePadButtonDown',function(_,key)
   local state=P.addonNav
   if not state or state.keys[key] then return end
   state.keys[key]=true
   if directions[key] then state.repeatKey=key;state.delay=.37 end
   if key=='PAD1' or key=='PAD2' or directions[key] then dispatch(key,false) end
  end)
  f:SetScript('OnGamePadButtonUp',function(_,key)
   local state=P.addonNav
   if not state or not state.keys[key] then return end
   state.keys[key]=nil
   if state.repeatKey==key then state.repeatKey=nil end
   if not directions[key] then dispatch(key,true) end
  end)
  f:SetScript('OnUpdate',function(_,dt)
   local state=P.addonNav
   if not state then return end
   if InCombatLockdown() or P.padInactive or P.open or P.auctionOpen or not shown(state.root.f) then return P:StopAddonNavigation() end
   state.elapsed=state.elapsed+dt
   if state.repeatKey then
    state.delay=state.delay-dt
    if state.delay<=0 then state.delay=.115;dispatch(state.repeatKey,false);return end
   end
   if state.elapsed>=.16 then state.elapsed=0;dispatch() end
  end)
  return f
 end
 function P:StartAddonNavigation(label)
  if not self.open or self.addonNav or self:AddonShortcut()~=label then return end
  self:Close()
  if self.open or blocked() then return end
  local list=roots()
  if not list[1] then return end
  self:ResumeAddonNavigation(list[1])
 end
 function P:ResumeAddonNavigation(root,button)
  if self.open or self.addonNav or blocked() or _G[root.name]~=root.f or not usable(root.f) then return end
  if not self.addonOutline then self.addonOutline=makeFrame() end
  local f=self.addonOutline
  local recall=remembered[root.f]
  if recall and (button or GetTime()-recall.at>120) then recall=nil end
  self.addonNav={frame=f,keys={},saved={[root.f]=button},root=root,recall=recall,elapsed=0,multiple=#roots()>1}
  local ok,on=pcall(function()
   f:EnableGamePadButton(true)
   return f:IsGamePadButtonEnabled()
  end)
  if ok and on then dispatch() else self:StopAddonNavigation() end
  if not self.addonNav then self:VoiceChannelNotice('No available controls in this window.') end
 end

 -- Discover real launchers at the time of opening. Never guess slash commands
 -- from folder names, enable modules, or invoke a launch action during discovery.
 local aliases={rarescannerldb='rarescanner',atlaslootclassic='atlasloot',gearquestforever='gearquest',dbmcore='dbm',
  gearfinderclassic='gearfinder',waylaidauctionhelper='waylaidhelper',deadlybossmods='dbm',
  foreverdungeonjournal='dungeonjournal',detailsdamagemeter='details',ninjalooterreport='ninjalooter'}
 local captions={oddjobs='Odd Jobs',craftservices='Craft Services',gearfinder='Gear Finder',gearquest='GearQuest',
  gearguide='Gear Guide',waylaidhelper='Waylaid Helper',dungeonjournal='Dungeon Journal',fishingcoach='Fishing Coach',
  foreverprofit='Forever Profit',foreverfishing='Forever Fishing',keeportoss='Keep or Toss',details='Details',
  dbm='DBM',atlasloot='AtlasLoot',ninjalooter='Ninja Looter',dungeonnav='Dungeon Nav'}
 local function plain(s)
  if type(s)~='string' or issecretvalue and issecretvalue(s) then return '' end
  return (s:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('[%c|]',''):match('^%s*(.-)%s*$'))
 end
 local function key(s)
  local id=plain(s):lower():gsub('[%s%p]','')
  return aliases[id] or id
 end
 local function texture(v)
  if issecretvalue and issecretvalue(v) then return end
  local n=tonumber(v)
  if n and n>0 then return n end
  if type(v)=='string' and v~='' and not n and not v:find('[%c|]') then return v end
 end
 local function library(name)
  if not LibStub then return end
  local ok,lib=pcall(function() return LibStub:GetLibrary(name,true) end)
  if ok then return lib end
 end
 -- Explicit, source-checked alternatives for addons with no general launcher,
 -- or where the minimap button can run a different user-configured command.
 local commands={
  {'HeadHunter','HEADHUNTER','/hh',''},
  {'CraftServices','CRAFTSERVICES','/cs','show','Requests'},
  {'AtlasLootClassic','ATLASLOOT','/atlasloot',''},
  {'OneForAll','ONEFORALL','/oneforall',''},
  {'GearGuide','GEARGUIDE','/gearguide','browse'},
  {'Coinwarden','COINWARDEN','/coinwarden',''},
  {'MapWise','FOREVERATLAS','/mapwise','standalone'},
  {'NinjaLooterReport','NINJALOOTERREPORT','/nlr','config','Settings'},
  {'GTFO','GTFO','/gtfo','options','Settings'},
  {'Auctionator','Auctionator','/auctionator','config','Settings'},
  {'Spoken','SPOKEN','/spoken','settings','Settings'},
  {'GearQuestForever','GEARQUEST','/gearquest',''},
  {'BigWigs','BigWigs','/bw','','Settings'},
 }
 local rightButton={bigwigs=true,waylaidhelper=true}
 local options={craftservices=true,dbm=true,bigwigs=true,details=true}
 local function active(id)
  for _,v in ipairs(windows) do
   if key(v[2])==id and shown(_G[v[1]]) then return {name=v[1],label=v[2],f=_G[v[1]]} end
  end
 end
 local compact={waylaidhelper='Waylaid',craftservices='Crafting',dungeonjournal='Journal',
  foreverfishing='Fishing',foreverprofit='Profit',fishingcoach='Fish Coach',ninjalooter='Ninja Loot'}
 local function catalog()
  local map,list={},{}
  local api=C_AddOns or {}
  local info,count=api.GetAddOnInfo or GetAddOnInfo,api.GetNumAddOns or GetNumAddOns
  local meta,loaded=api.GetAddOnMetadata or GetAddOnMetadata,api.IsAddOnLoaded or IsAddOnLoaded
  local function add(name,label,icon,fn,run,mode)
   local id=key(name)
   if id=='' or id=='padchat' or id=='padchatr3trace' or type(fn)~='function' then return end
   local art=texture(icon)
   if map[id] then
    if not map[id].icon then map[id].icon=art end
    return
   end
   local text=captions[id] or plain(label)
   if text=='' then text=plain(name) end
   if mode=='Launcher' and options[id] then mode='Settings' end
   local item={id=id,label=short(text,48),icon=art,fn=fn,run=run,mode=mode or (options[id] and 'Settings' or 'Open')}
   map[id]=item;list[#list+1]=item
  end
  local function enabled(name) return not loaded or loaded(name) end
  local function metadata(name,field) return meta and meta(name,field) end
  local function fromToc(name,title)
   if not name or not enabled(name) then return end
   local callback=metadata(name,'AddonCompartmentFunc')
   -- Only take an addon-specific export. Never resolve a global WoW command.
   if type(callback)~='string' or not callback:match('^[%w_]+$') then return end
   local id=key(name)
   local prefix=key(name:match('^[^_%-]+'))
   if not (id=='details' and callback=='Details_OpenDefaultOptionsWindow')
    and (#prefix<3 or key(callback):sub(1,#prefix)~=prefix or not callback:lower():find('compartment',1,true)) then return end
   local fn=_G[callback]
   add(name,title,metadata(name,'IconTexture'),fn,function()
    fn(name,rightButton[id] and 'RightButton' or 'LeftButton')
   end)
  end
  if count and info and meta then
   local ok,n=pcall(count)
   if ok and type(n)=='number' then
    for i=1,n do
     local read,name,title=pcall(info,i)
     if read then
      if type(name)=='table' then name,title=name.name,name.title end
      pcall(fromToc,name,title)
     end
    end
   end
  end
  -- Some clients hide the compartment metadata but retain the export.
  for _,name in ipairs({'OddJobs','CraftServices','DungeonNav','ForeverDungeonJournal','GearFinderClassic','Grudgekeeper',
    'Herbsense','KeepOrToss','FishingCoach','WaylaidHelper','RareScanner','ForeverProfit','OpenMap','Details'}) do
   local addon=name
   local fn=_G[addon=='Details' and 'Details_OpenDefaultOptionsWindow' or addon..'_OnAddonCompartmentClick']
   if type(fn)=='function' then
    pcall(function()
     if enabled(addon) then
      add(addon,addon,metadata(addon,'IconTexture'),fn,function()
       fn(addon,rightButton[key(addon)] and 'RightButton' or 'LeftButton')
      end)
     end
    end)
   end
  end
  for _,v in ipairs(commands) do
   local name,token,slash,arg,mode=unpack(v)
   local fn=SlashCmdList and SlashCmdList[token]
   if type(fn)=='function' and plain(_G['SLASH_'..token..'1']):lower()==slash then
    pcall(function()
     if not enabled(name) then return end
     local function openCommand() fn(arg) end
     -- The default compartment entry opens configuration. Prefer the live board.
     if name=='CraftServices' and map.craftservices then
      local item=map.craftservices
      item.fn,item.run,item.mode=fn,openCommand,mode
     else add(name,name,metadata(name,'IconTexture'),fn,openCommand,mode) end
    end)
   end
  end
  local db=library('LibDBIcon-1.0')
  local function broker(name,obj)
   if not obj or obj.type~='launcher' or type(obj.OnClick)~='function' or key(name)=='spoken' then return end
   local button=db and db.GetMinimapButton and db:GetMinimapButton(name)
   local fn=obj.OnClick
   add(name,obj.label or name,obj.icon,fn,function()
    fn(button or P.frame,rightButton[key(name)] and 'RightButton' or 'LeftButton')
   end,'Launcher')
  end
  if db and db.GetButtonList then
   pcall(function()
    for _,name in ipairs(db:GetButtonList()) do
     local b=db:GetMinimapButton(name)
     if b then pcall(broker,name,b.dataObject) end
    end
   end)
  end
  local ldb=library('LibDataBroker-1.1')
  if ldb and ldb.DataObjectIterator then
   pcall(function()
    for name,obj in ldb:DataObjectIterator() do pcall(broker,name,obj) end
   end)
  end
  local entries=AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons
  if type(entries)=='table' then
   for _,data in ipairs(entries) do
    pcall(function()
     local name,fn=plain(data.text),data.func
     if data.disabled or data.isTitle or name=='' or key(name)=='spoken' or data.hasArrow then return end
     add(name,name,data.icon,fn,function()
      fn(P.frame,nil,nil,nil,rightButton[key(name)] and 'RightButton' or 'LeftButton')
     end,'Launcher')
    end)
   end
  end
  for _,r in ipairs(roots()) do
   local root=r
   add(r.label,r.label,nil,P.ResumeAddonNavigation,function() P:ResumeAddonNavigation(root) end,'Navigate')
  end
  for _,item in ipairs(list) do
   if active(item.id) then item.mode='Navigate' end
  end
  table.sort(list,function(a,b)
   if (a.id=='oddjobs')~=(b.id=='oddjobs') then return a.id=='oddjobs' end
   return a.id<b.id
  end)
  return list,map
 end
 local function available()
  return not P.addonNav and not P.searchField and not P.inviteReady and not P.invitePicking
   and not P.bagLinks and not P.order and not P.voiceDraft and not blocked()
 end
 function P:CanLaunchAddons()
  if not self.open or not (OddJobs_OnAddonCompartmentClick or C_AddOns and C_AddOns.GetNumAddOns
   or GetNumAddOns or LibStub or AddonCompartmentFrame) then return end
  local ok,ready=pcall(available)
  return ok and ready
 end
 local function activate(t,item)
  if P.tool~=t or not P:CanLaunchAddons() then return end
  if IsShiftKeyDown and IsShiftKeyDown() or IsAltKeyDown and IsAltKeyDown() or IsControlKeyDown and IsControlKeyDown() then
   P:VoiceChannelNotice('Release modifiers before choosing an addon.');return
  end
  local ok,_,map=pcall(catalog)
  local now=ok and map[item.id]
  if not now or now.fn~=item.fn or now.mode~=item.mode then
   P:CloseTools();P:VoiceChannelNotice('Launchers changed. Open AddOns again.');return
  end
  local root=active(item.id)
  P:Close()
  if P.open or not available() then return end
  if root then return P:ResumeAddonNavigation(root) end
  if not pcall(now.run) then P:VoiceChannelNotice('Could not open '..item.label..'. Check its own shortcut.');return end
  -- Some addons build their frame on first use. Allow layout to settle before
  -- looking for controls and never attach to another window as a fallback.
  local visit=P.addonWheelVisit
  local function resume()
   if visit~=P.addonWheelVisit or P.open or not available() then return end
   local r=active(item.id)
   if r then P:ResumeAddonNavigation(r) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(.1,resume) else resume() end
 end
 function P:AddonWheel(list,pageNumber,back)
  if not self:CanLaunchAddons() then return end
  if not list then
   local ok,result=pcall(catalog)
   if not ok or #result==0 then self:VoiceChannelNotice('No addon launchers available.');return end
   list=result
  end
  self.addonWheelVisit=(self.addonWheelVisit or 0)+1
  local pages=math.ceil(#list/6)
  local pageNo=pageNumber or 1
  -- Distribute evenly so a seventh launcher never ends up alone.
  local extra=#list%pages
  local base=math.floor(#list/pages)
  local size=base+(pageNo<=extra and 1 or 0)
  local first=(pageNo-1)*base+math.min(extra,pageNo-1)+1
  local state={list=list,page=pageNo,pages=pages}
  local rows={addonWheel=state}
  for i=first,math.min(#list,first+size-1) do
   local item=list[i]
   local row=entry(item.label,function()
    local t=P.tool
    if t and t.addonWheel==state then activate(t,item) end
   end)
   row.wheelCaption=compact[item.id] or short(item.label,12)
   row.addonIcon=item.icon or (item.id=='coinwarden' and 'Interface\\Icons\\INV_Misc_Coin_01' or 'Interface\\Icons\\INV_Misc_Book_09')
   row.tip=item.mode
   rows[#rows+1]=row
  end
  self:Tools('AddOns',rows,true,back)
 end
end
