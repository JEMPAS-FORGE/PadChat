local _,P=...
-- Keep both ends of a long plain-text label. Device numbers and realm
-- suffixes can be the only difference between two choices.
function P.TextTooWide(line,width)
 local measure=line.GetUnboundedStringWidth or line.GetStringWidth
 return measure and measure(line)>width-4 or line.IsTruncated and line:IsTruncated()
end
function P.FitMiddle(line,value,width)
 line:SetText(value)
 if not P.TextTooWide(line,width) then return end
 local function shorten(bytes)
  local left=math.floor(bytes*.65)
  local right=#value-(bytes-left)+1
  while left>0 and value:byte(left+1)>=128 and value:byte(left+1)<192 do left=left-1 end
  while right<=#value and value:byte(right)>=128 and value:byte(right)<192 do right=right+1 end
  return value:sub(1,left)..'…'..value:sub(right)
 end
 local lo,hi=0,#value-1
 while lo<hi do
  local mid=math.ceil((lo+hi)/2)
  line:SetText(shorten(mid))
  if P.TextTooWide(line,width) then hi=mid-1 else lo=mid end
 end
 line:SetText(shorten(lo))
end
-- WoW coordinates are logical UI units. Fit without changing the player's UI scale.
function P.PanelFit(width,height,viewWidth,viewHeight)
 local scale=math.min(1,(viewWidth-24)/width,(viewHeight-24)/height)
 return math.max(.15,scale)
end
-- Positions are fractions of the travel available to the window. A window
-- parked at the right stays there when its size or UI scale changes.
local function limit(v) return math.max(0,math.min(1,v)) end
local function coordinate(v) return type(v)=='number' and v==v and v>=0 and v<=1 end
function P:WindowPosition(key)
 local store=self.db and self.db.windowPositions
 local pos=type(store)=='table' and store[key]
 if type(pos)=='table' and coordinate(pos.x) and coordinate(pos.y) then return pos end
end
function P:SavePosition(key,pos)
 if not self.db or InCombatLockdown() then return end
 if type(self.db.windowPositions)~='table' then self.db.windowPositions={} end
 self.db.windowPositions[key]=pos and {x=limit(pos.x),y=limit(pos.y),dock=key=='market' and pos.dock or nil} or nil
end
function P:MainWindowKey()
 return self.searchField and self.searchField.auction and 'market' or 'chat'
end
-- Account for the actual silhouette, including the projecting crest.
local function trimSize(p,key,theme)
 theme=theme or key=='settings' and p.optionsFrame and p.optionsFrame.pcFitTheme or p.db and p.db.appearance and p.db.appearance.theme
 local class=p.classStyles and p.classStyles[theme]
 if key=='wheel' and class then return 0,52,0 end
 if key~='market' and key~='chat' and key~='settings' then return 0,0,0 end
 if class then return 0,84,0 end
 if theme=='Horde' or theme=='Alliance' then return 28,62,15 end
 return 0,0,0
end
function P:WindowFit(key,width,height,w,h,size,theme)
 local rail,crest,base=trimSize(self,key,theme)
 return math.max(.15,math.min(size or 1,(w-24)/(width+2*rail),(h-24)/(height+crest+base)))
end
-- The recipe handle extends from the frame, inside the faction crest's
-- vertical span. Reserve only the part beyond the existing right rail.
P.recipeHandle=28
local function handleExtra(key,rail)
 if key=='market' and P.tool and P.tool.book and P.searchField and P.searchField.market then
  return P.recipeHandle-rail
 end
 return 0
end
local function space(w,h,s,key,theme)
 local rail,top,base=trimSize(P,key,theme)
 return math.max(0,UIParent:GetWidth()-24-(w+2*rail+handleExtra(key,rail))*s),
  math.max(0,UIParent:GetHeight()-24-(h+top+base)*s),12+rail*s,12+top*s
end
-- Keep our frame parented to UIParent. Read the auctioneer's geometry
-- in UIParent units, without anchoring to or altering any Blizzard frame.
local function auctionEdges(p)
 local a=p.searchField and p.searchField.auction and p.searchField.house
 if not a or a~=AuctionHouseFrame or a.IsForbidden and a:IsForbidden() or not a.GetLeft or not a.GetRight
  or not a.GetTop or not a.GetBottom or not a.GetEffectiveScale or not a:IsShown() then return end
 local l,r,t,b=a:GetLeft(),a:GetRight(),a:GetTop(),a:GetBottom()
 local ratio=a:GetEffectiveScale()/UIParent:GetEffectiveScale()
 for _,v in pairs({l,r,t,b,ratio}) do
  if issecretvalue and issecretvalue(v) or type(v)~='number' or v~=v then return end
 end
 if not l or not r or not t or not b or l>=r or t<=b or ratio<=0 then return end
 return l*ratio,r*ratio,t*ratio,b*ratio
end
-- On a narrow screen the existing full-page ranking stays available.
-- Never position a separate column over the AH or outside the screen.
-- Recipes keeps its own width. Only a docked Top 10 reserves space beside it.
P.topTenWidth=278
function P:TopTenGap(theme)
 -- Class tiles already have a six-unit transparent gutter on each side.
 -- Their corner points meet at the frame bounds without crossing.
 theme=theme or self.db and self.db.appearance and self.db.appearance.theme
 if self.classStyles and self.classStyles[theme] then return 0 end
 local rail=trimSize(self,'market',theme)
 return math.max(12,rail+5)
end
P.recipeWidth=780+12+P.topTenWidth
-- Choose the clearer side on a fresh book. A user's own position always
-- wins, including a deliberately free-floating Recipes window.
local function marketPosition(p,recipes,w)
 local saved=p:WindowPosition('market')
 if saved or not recipes then return saved end
 local ok,l,r=pcall(auctionEdges,p)
 if not ok or not l then return end
 return {x=.5,y=.5,dock=l>w-r and 'left' or 'right',auto=true}
end
function P:MarketSize(recipes,w,h,height,size,theme,preview)
 local rail,top,base=trimSize(self,'market',theme)
 local room=w-24
 local trim=rail+(recipes and self.recipeHandle or rail)
 local pos=not preview and marketPosition(self,recipes,w)
 local preferred=math.min(size,(h-24)/(height+top+base))
 if pos and pos.dock then
  local ok,l,r=pcall(auctionEdges,self)
  if ok and l then
   local free=(pos.dock=='left' and l or w-r)-20
   if free>=(780+trim)*math.min(.75,preferred) then room=math.min(room,free) end
  end
 end
 local span=780+self:TopTenGap(theme)+self.topTenWidth
 local floating=recipes and self:WindowPosition('recipeTopTen')
 local fits=recipes and (floating and w-24 or room)>=(span+trim)*math.min(.79,preferred)
 local open=fits and self.db.showRecipeTopTen or false
 local width=open and not floating and span or 780
 -- A ranking to the left keeps Recipes next to a right-hand auctioneer.
 local left=width>780 and pos and (pos.dock=='left' or not pos.dock and pos.x>.5)
 return width,math.max(.15,math.min(preferred,room/(width+trim))),fits,open,left and width-780 or 0
end
local function dockPoint(p,w,h,s,pos,dragging,rawX)
 local ok,l,r,t,b=pcall(auctionEdges,p)
 if not ok or not l then return end
 local dx,dy,pad,cap=space(w,h,s,'market')
 local x,y=rawX or pad+pos.x*dx,UIParent:GetHeight()-cap-pos.y*dy
 local rail=trimSize(p,'market')
 local extra=handleExtra('market',rail)
 local left,right=l-(w+extra)*s-8-(pad-12),r+8+(pad-12)
 local which=pos.dock
 if dragging then
  if y<=b or y-h*s>=t then return end
  if math.abs(x-left)<=22 then which='left'
  elseif math.abs(x-right)<=22 then which='right' else return end
 end
 local edge=which=='left' and left or which=='right' and right
 if not edge then return end
 if edge<pad-.01 or edge>pad+dx+.01 then
  -- The full-size book may have hit the screen edge before the mouse
  -- reached the auctioneer. Fit the book to this side on release.
  local free=(which=='left' and l or UIParent:GetWidth()-r)-20
  if not dragging or not p.tool or not p.tool.book or free<(780+2*rail+extra)*math.min(.75,s) then return end
 end
 return {x=dx>0 and limit((edge-pad)/dx) or 0,y=dy>0 and limit((UIParent:GetHeight()-12-t)/dy) or 0,dock=which}
end
function P:PositionWindow(f,key,w,h,s,preview,theme)
 if InCombatLockdown() then return false end
 local drag=self.windowDrag
 local pos=preview or drag and drag.f==f and drag.pos or self:WindowPosition(key)
 if not UIParent.GetWidth or not UIParent.GetHeight then return false end
 if key=='market' and not preview then
  pos=pos or marketPosition(self,self.tool and self.tool.book and self.searchField and self.searchField.market,UIParent:GetWidth())
  if pos and pos.dock then
   local dock=dockPoint(self,w,h,s,pos,false)
   if pos.auto and not dock then return false end
   pos=dock or pos
  end
 end
 if not pos then return false end
 local dx,dy,pad,cap=space(w,h,s,key,theme)
 f:ClearAllPoints()
 local offset=f==self.frame and self.frame.pcBookLeft or 0
 local x=pos.x*dx
 -- Store manual locations relative to the body, independent of which
 -- side is open. Only clamp it when the whole assembly would go offscreen.
 if key=='market' and w>780 and not preview and not pos.dock and not drag then
  local travel=space(780,h,s,key,theme)
  x=math.max(0,math.min(dx,pos.x*travel-offset*s))
 end
 f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',(pad+x)/s+offset,-(cap+pos.y*dy)/s)
 return true
end
local function frameScale(f)
 return f:GetEffectiveScale()/UIParent:GetEffectiveScale()
end
-- The rankings are parented to Recipes for visibility and scale, but
-- their saved anchor is on UIParent so moving Recipes leaves them alone.
function P:PositionTopTen(f)
 local drag=self.windowDrag
 if drag and drag.f==f then return end
 local saved=self:WindowPosition('recipeTopTen')
 if saved then
  local s=f.GetEffectiveScale and UIParent.GetEffectiveScale and frameScale(f) or self.frame.GetScale and self.frame:GetScale() or 1
  if self:PositionWindow(f,'recipeTopTen',self.topTenWidth,self.panelHeight,s,saved) then return end
 end
 f:ClearAllPoints()
 if (self.frame.pcBookLeft or 0)>0 then f:SetPoint('TOPRIGHT',self.frame,'TOPLEFT',-self:TopTenGap(),0)
 else f:SetPoint('TOPLEFT',self.frame,'TOPRIGHT',self:TopTenGap(),0) end
end
function P:DockTopTen()
 if not self.open or not self.tool or not self.tool.book or not self.frame.pcRankOpen or self.windowDrag
  or self.order or self.voiceCapture or self:StudioModal() or self:NativeMenuOpen() or InCombatLockdown() then return end
 self:SavePosition('recipeTopTen',nil)
 self:PlaceKeyboard();self:DrawTools()
end
function P:RefreshMarketDock()
 local f=self.frame
 local recipes=self.tool and self.tool.book and self.searchField and self.searchField.market
 local pos=marketPosition(self,recipes,UIParent.GetWidth and UIParent:GetWidth() or 0)
 if not pos or not pos.dock or self.windowDrag or self.order or self.voiceCapture or self:StudioModal()
  or self.tvActionFailed or InCombatLockdown() or not f or not f.GetEffectiveScale or not f.GetSize
  or not f:IsShown() or not UIParent.GetEffectiveScale then return end
 local w,h=f:GetSize()
 w=f.pcBookSpan or w
 local s=frameScale(f)
 if self.tool and self.tool.book and self.searchField then
  local width,scale,fits,open,offset=self:MarketSize(self.searchField.market,UIParent:GetWidth(),UIParent:GetHeight(),
   h,(self.db.appearance or {}).keyboardSize or 1)
  if math.abs(width-w)>.5 or math.abs(scale-s)>.001 or fits~=f.pcRankFits or open~=f.pcRankOpen or offset~=f.pcBookLeft then
   self:PlaceKeyboard();self:DrawTools();return
  end
 end
 local target=dockPoint(self,w,h,s,pos,false)
 if not target then return end
 local dx,dy,pad,cap=space(w,h,s,'market')
 local l,t=f:GetLeft(),f:GetTop()
 if not l or not t or math.abs((l-(f.pcBookLeft or 0))*s-pad-dx*target.x)<1 and math.abs(UIParent:GetHeight()-t*s-cap-dy*target.y)<1 then return end
 self:PositionWindow(f,'market',w,h,s,target)
 self:ArrangeNotices()
 if self.tool and self.tool.book then self:DrawTools() end
end
local function endDrag(grip,save)
 local d=P.windowDrag
 if not d or d.grip~=grip then return end
 grip:SetScript('OnUpdate',nil)
 P.windowDrag=nil
 if InCombatLockdown() or not save or P:NativeMenuOpen() then return end
 if d.key=='market' and d.pos and not d.pos.dock and (d.f.pcBookSpan or 0)>780 then
  local s=frameScale(d.f)
  local span=space(d.f.pcBookSpan,P.panelHeight,s,d.key)
  local travel=space(780,P.panelHeight,s,d.key)
  if travel>0 then d.pos.x=limit((d.pos.x*span+(d.f.pcBookLeft or 0)*s)/travel) end
 end
 if d.key=='recipeTopTen' and d.snap then P:SavePosition(d.key,nil)
 else P:SavePosition(d.key,d.pos) end
 P:ArrangeNotices()
 if (d.f==P.frame or d.key=='recipeTopTen') and P.open and P.tool and P.tool.book then
  P:PlaceKeyboard();P:DrawTools()
 end
end
local function dragStep(grip)
 local d=P.windowDrag
 if not d or d.grip~=grip then return end
 if InCombatLockdown() or P:NativeMenuOpen() or P.order or P.voiceCapture or P.uxModal
  or d.f==P.frame and d.key~=P:MainWindowKey() then return endDrag(grip,false) end
 local x,y=GetCursorPosition()
 local scale=UIParent:GetEffectiveScale()
 -- A resize can precede its event by a frame. Never save old cursor offsets in a new viewport.
 if scale~=d.scale or d.width~=UIParent:GetWidth() or d.height~=UIParent:GetHeight() then
  return P:RefitPanels()
 end
 local w,h=d.f:GetSize()
 if d.f==P.frame then w=d.f.pcBookSpan or w end
 local s=frameScale(d.f)
 local dx,dy,pad,cap=space(w,h,s,d.key)
 local rawX=x/scale-d.ox-(d.f==P.frame and d.f.pcBookLeft or 0)*s
 d.pos={x=dx>0 and limit((rawX-pad)/dx) or .5,
  y=dy>0 and limit((UIParent:GetHeight()-y/scale-d.oy-cap)/dy) or .5}
 if d.key=='market' then d.pos=dockPoint(P,w,h,s,d.pos,true,rawX) or d.pos end
 if d.key=='recipeTopTen' then
  local right,top=P.frame:GetRight(),P.frame:GetTop()
  local gap=P:TopTenGap()
  local rawTop=y/scale+d.oy
  local saved=P:WindowPosition('market')
  local left=(saved or marketPosition(P,true,d.width))
  local flip=left and (left.dock=='left' or not left.dock and left.x>.5)
  local edge=flip and P.frame:GetLeft() or right
  local anchor=edge and (flip and edge-gap-w or edge+gap)
  d.snap=anchor and top and math.abs(rawX-anchor*s)<=32 and math.abs(rawTop-top*s)<=56
  if d.snap then
   d.f:ClearAllPoints()
   if flip then d.f:SetPoint('TOPRIGHT',P.frame,'TOPLEFT',-gap,0)
   else d.f:SetPoint('TOPLEFT',P.frame,'TOPRIGHT',gap,0) end
  end
 end
 if not d.snap then P:PositionWindow(d.f,d.key,w,h,s,d.pos) end
 if IsMouseButtonDown and not IsMouseButtonDown('LeftButton') then endDrag(grip,true) end
end
function P:WindowGrip(f,key,w,h,dial)
 if f.pcGrip or not GetCursorPosition or not f.GetEffectiveScale or not f.GetSize then return end
 local grip=self.NewFrame('Frame',nil,dial or f);f.pcGrip=grip
 grip:SetSize(w,h);grip:EnableMouse(true)
 grip:RegisterForDrag('LeftButton')
 if dial then
  grip:SetPoint('CENTER')
  for i=-1,1 do
   local dot=grip:CreateTexture(nil,'ARTWORK')
   dot:SetPoint('CENTER',i*6,-28);dot:SetSize(3,3);dot:SetColorTexture(.98,.83,.49,.85)
  end
  grip:SetScript('OnEnter',function() dial.title:SetText('DRAG TO MOVE') end)
  grip:SetScript('OnLeave',function() dial.title:SetText(dial.heading or '') end)
 else
  grip:SetPoint('TOPLEFT',3,-3)
  local glow=grip:CreateTexture(nil,'HIGHLIGHT');glow:SetAllPoints();glow:SetColorTexture(1,.8,.36,.14)
  for i=0,5 do
   local dot=grip:CreateTexture(nil,'OVERLAY');dot:SetSize(2,2)
   dot:SetPoint('LEFT',(key=='recipeTopTen' and 11 or 4)+i%2*4,5-math.floor(i/2)*5);dot:SetColorTexture(1,.84,.52,.9)
  end
 end
 grip:SetScript('OnDragStart',function(g)
  if InCombatLockdown() or P:StudioModal() or P.uxModal or P.order or P.voiceCapture or P.windowDrag then return end
  if dial and (not P.open or not dial.session or P.tool~=dial.session or not dial:IsShown()) then return end
  local left,top=f:GetLeft(),f:GetTop()
  if not left or not top then return end
  local x,y=GetCursorPosition()
  local scale,s=UIParent:GetEffectiveScale(),frameScale(f)
  P:NoteInput(false)
  if key=='recipeTopTen' then
   local b=P.tool and P.tool.book
   if not b or b.edit or b.miss or b.dropdown or b.bestMenu or not P.frame.pcRankOpen then return end
   P:HideRecipeInfo()
  end
  if dial then P.tool.mouseWheelPress=nil;P.tool.aimed=nil;P.tool.waitForCenter=true end
  P.windowDrag={grip=g,f=f,key=key or P:MainWindowKey(),ox=x/scale-left*s,oy=top*s-y/scale,
   width=UIParent:GetWidth(),height=UIParent:GetHeight(),scale=scale}
  g:SetScript('OnUpdate',dragStep);dragStep(g)
 end)
 grip:SetScript('OnDragStop',function(g) dragStep(g);endDrag(g,true) end)
 grip:SetScript('OnHide',function(g) endDrag(g,false) end)
end
-- Title buttons still click normally. A drag on one moves the same
-- window as the rest of the header and never invokes its click action.
function P:TitleButton(button,click)
 self:DragButton(button,click,self.frame.pcGrip)
end
function P:DragButton(button,click,grip)
 if not grip or not button.RegisterForDrag or not grip.GetScript then button:SetScript('OnClick',click);return end
 if button.SetFrameLevel and grip.GetFrameLevel then button:SetFrameLevel(grip:GetFrameLevel()+1) end
 button:RegisterForDrag('LeftButton')
 local down=button:GetScript('OnMouseDown')
 button:SetScript('OnMouseDown',function(b,...)
  b.pcDragged=nil
  if down then down(b,...) end
 end)
 button:SetScript('OnDragStart',function(b)
  b.pcDragged=true
  grip:GetScript('OnDragStart')(grip)
 end)
 button:SetScript('OnDragStop',function() grip:GetScript('OnDragStop')(grip) end)
 button:SetScript('OnClick',function(b,...)
  if b and b.pcDragged then b.pcDragged=nil;return end
  click(b,...)
 end)
end
-- The invisible carrier includes the two shortcuts and the unboxed footer.
-- It inherits the keyboard scale but is positioned independently on UIParent.
P.wheelWidth,P.wheelHeight=466,484
function P:PlaceWheel(r,t)
 local f=r.carrier
 local s=self.frame.GetScale and self.frame:GetScale() or 1
 if self:PositionWindow(f,'wheel',self.wheelWidth,self.wheelHeight,s) then return end
 local top=self.frame.GetTop and self.frame:GetTop()
 local height=UIParent.GetHeight and UIParent:GetHeight()
 local room=top and height and height/s-top
 local lift=room and math.min(96,math.max(0,room-10)) or 0
 if t.auctionWheel or t.addonWheel then
  lift=room and math.min(158,math.max(0,room+24)) or 158
 end
 local _,crest=trimSize(self,'wheel')
 if room and crest>0 then lift=math.min(lift,room+20-crest) end
 f:ClearAllPoints();f:SetPoint('TOP',self.frame,'TOPLEFT',390,-32+lift)
end
function P:EndWheelDrag(r)
 if r and r.carrier and r.carrier.pcGrip then endDrag(r.carrier.pcGrip,false) end
end
function P:FitPanel(frame,width,height,bottom)
 local function fit(previewTheme)
  if InCombatLockdown() then return end
  local w=UIParent.GetWidth and UIParent:GetWidth() or 1024
  local h=UIParent.GetHeight and UIParent:GetHeight() or 768
  local scale=P.PanelFit(width,height,w,h)
  if frame==self.optionsFrame or frame==self.voiceOptionsFrame then
   local a=self.pendingAppearance or self.db and self.db.appearance
   local size=a and type(a.keyboardSize)=='number' and a.keyboardSize or 1
   frame.pcFitTheme=previewTheme or a and a.theme or 'Warcraft'
   scale=self:WindowFit('settings',width,height,w,h,size,frame.pcFitTheme)
  end
  if frame.SetScale then frame:SetScale(scale) end
  if frame==self.optionsFrame then
   if self:PositionWindow(frame,'settings',width,height,scale) then return end
   if trimSize(self,'settings')>0 and self:PositionWindow(frame,'settings',width,height,scale,{x=.5,y=.5}) then return end
  end
  frame:ClearAllPoints()
  if bottom and height*scale+bottom<=h-12 then frame:SetPoint('BOTTOM',UIParent,'BOTTOM',0,bottom/scale)
  else frame:SetPoint('CENTER',UIParent,'CENTER',0,0) end
 end
 frame.padchatFit=fit;fit()
end
-- Only passive PadChat frames use this strip. Keep all anchors on UIParent.
do
 -- Each theme occupies a 128 x 64 panel at double resolution. Keep the
 -- rounded ends, scrollwork and emblems at fixed size when the text wraps.
 local sheet='Interface\\AddOns\\PadChat\\NoticeArt'
 local themes={Warcraft={0,0},Modern={0,0},Dark={128,0},Contrast={128,64}}
 local tones={
  chat={.58,.85,1,1},whisper={1,.73,.94,0},bank={.57,.87,1,2},
  ready={.51,1,.74,2},check={1,.74,.37,2},trade={1,.82,.45,4},
  vendor={.48,.96,.73,4},market={1,.84,.52,3},general={1,.84,.52,5}
 }
 local function sprite(t,x,y,w,h)
  t:SetTexCoord(x/256,(x+w)/256,y/256,(y+h)/256)
 end
 local function art(f,layer)
  local t=f:CreateTexture(nil,layer)
  -- Keep the text readable if the client has not indexed a new texture yet.
  if not t.SetTexCoord or t:SetTexture(sheet)==false then t:Hide();return end
  return t
 end
 local function noticeFrame(f,size)
  local s={parts={}}
  local small=size==20
  local dx,dy=26,14
  if small then dx,dy=34,17 elseif size then dx,dy=49,24 end
  s.dx=dx;s.dy=dy
  for j=1,3 do
   for i=1,3 do
    local part=art(f,'BACKGROUND')
    if not part then
     for _,old in ipairs(s.parts) do old:Hide() end
     s.parts={}
     s.fallback=f:CreateTexture(nil,'BACKGROUND')
     s.fallback:SetAllPoints();s.fallback:SetColorTexture(.035,.05,.085,.98)
     return s
    end
    -- Shared anchor positions avoid hairline gaps at fractional UI scales.
    local left=i==3 and 'RIGHT' or 'LEFT'
    local top=j==3 and 'BOTTOM' or 'TOP'
    local right=i==1 and 'LEFT' or 'RIGHT'
    local bottom=j==1 and 'TOP' or 'BOTTOM'
    part:SetPoint('TOPLEFT',f,top..left,(i==1 and 0 or i==2 and dx or -dx),(j==1 and 0 or j==2 and -dy or dy))
    part:SetPoint('BOTTOMRIGHT',f,bottom..right,(i==1 and dx or i==2 and -dx or 0),(j==1 and -dy or j==2 and dy or 0))
    s.parts[#s.parts+1]=part
   end
  end
  if size then
   s.icon=art(f,'ARTWORK')
   if s.icon then
    local d=small and 32 or size+20
    s.icon:SetSize(d,d);s.icon:SetPoint('LEFT',f,'LEFT',small and 4 or 5,0)
   end
   s.jewel=art(f,'ARTWORK')
   if s.jewel then
    sprite(s.jewel,128,192,64,64)
    local d=small and 17 or 23
    s.jewel:SetSize(d,d)
    s.jewel:SetPoint('CENTER',f,'RIGHT',small and -3 or -5,0)
   end
  end
  return s
 end
 local slicesX={0,58,70,128}
 local slicesY={0,30,34,64}
 function P:NoticeSkin(f,tone,size)
  local s=f.noticeSkin or noticeFrame(f,size)
  f.noticeSkin=s
  local theme=self.db and self.db.appearance and self.db.appearance.theme or 'Warcraft'
  if s.theme~=theme then
   if self.NoticeCrest then self:NoticeCrest(f,s,theme) end
   local offset=themes[theme] or themes.Warcraft
   for index,t in ipairs(s.parts) do
    local i,j=(index-1)%3+1,math.floor((index-1)/3)+1
    if t.SetVertexColor then
     if theme=='Horde' then t:SetVertexColor(1,.68,.51)
     elseif theme=='Alliance' then t:SetVertexColor(.68,.87,1)
     else t:SetVertexColor(1,1,1) end
    end
    local x,y=slicesX[i],slicesY[j]
    local w,h=slicesX[i+1]-x,slicesY[j+1]-y
    -- Swap only the panel. Keep the original medallions and end jewel.
    if self.classStyles and self.classStyles[theme] then
     self:ClassNoticePart(t,self.classStyles[theme],i,j)
    elseif not (theme=='Modern' and self.ModernArt and self:ModernArt(t,'notice',x,y,w,h)) then
     if s.theme=='Modern' or theme=='Modern' or self.classStyles and self.classStyles[s.theme] then t:SetTexture(sheet) end
     sprite(t,offset[1]+x,offset[2]+y,w,h)
    end
   end
  elseif s.tone==tone then return s.accent end
  local c=tones[tone] or tones.general
  if s.icon and s.index~=c[4] then
   s.index=c[4]
   sprite(s.icon,s.index%4*64,128+math.floor(s.index/4)*64,64,64)
  end
  s.tone=tone;s.theme=theme;s.accent=theme=='Contrast' and {1,1,.45} or {c[1],c[2],c[3]}
  return s.accent
 end
 -- Fixed priority keeps repeated updates in the same place. Only the travelling
 -- reminder participates here. At a shop the panel docks by the merchant.
 local order={'inbox','market','bank','vendor','number','message'}
 local stack={}
 function P:ArrangeNotices()
  local w=UIParent.GetWidth and UIParent:GetWidth() or 1024
  local h=UIParent.GetHeight and UIParent:GetHeight() or 768
  local total,widest=0,0
  for _,slot in ipairs(order) do
   local f=stack[slot]
   if f and f:IsShown() then
    f.noticeScale=f.SetScale and math.min(1,math.max(.15,(w-24)/f.noticeWidth)) or 1
    total=total+f.noticeHeight*f.noticeScale+8
    widest=math.max(widest,f.noticeWidth*f.noticeScale)
   end
  end
  if total==0 then return end
  local fit=math.min(1,math.max(.15,(h-28)/total))
  local top,x=24,0
  local split,belowTop,rowLeft
  local settings=self.optionsFrame and self.optionsFrame:IsShown()
  local panel=settings and self.optionsFrame or self.open and self.frame
  if panel and panel.GetTop and panel.GetBottom then
   local upper,lower=panel:GetTop(),panel:GetBottom()
   local ratio=(panel.GetEffectiveScale and panel:GetEffectiveScale() or 1)/(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
   if upper and lower then
    local edge,crest,base=trimSize(self,settings and 'settings' or self:MainWindowKey())
    local above,below=h-(upper+crest)*ratio,(lower-base)*ratio
    -- The rankings window can be docked on either side or moved
    -- independently. Its coordinates may use a different effective scale.
    local drawer=not settings and panel.pcRankOpen and self.recipePanel and self.recipePanel.drawer
    local dl,dr
    if drawer and drawer:IsShown() and drawer.GetLeft and drawer.GetRight and drawer.GetTop and drawer.GetBottom then
     local s=(drawer.GetEffectiveScale and drawer:GetEffectiveScale() or 1)/(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
     local l,r,u,b=drawer:GetLeft(),drawer:GetRight(),drawer:GetTop(),drawer:GetBottom()
     if l and r and u and b then
      dl,dr=(l-edge)*s,(r+edge)*s
      above,below=math.min(above,h-(u+crest)*s),math.min(below,(b-base)*s)
     end
    end
    if above>=total*fit+8 then top=math.min(top,above-total*fit)
    elseif below>=total*fit+16 then top=h-below+8
    else
     -- Prefer one clear side for the whole stack, with room for both
     -- the screen margin and the panel trim. Keep text near normal size.
     local left=panel.GetLeft and panel:GetLeft()
     local right=panel.GetRight and panel:GetRight()
     if left and right and widest>0 then
      local before,after=(left-edge)*ratio,w-(right+edge)*ratio
      if dl then before,after=math.min(before,dl),math.min(after,w-dr) end
      local sideFit=math.min(fit,(math.max(before,after)-24)/widest)
      if sideFit>=fit*.85 then
       fit=sideFit
       x=(before>after and -1 or 1)*(w/2-12-widest*fit/2)
      end
     end
     -- On a short display, one clear gap may fit the inbox and the
     -- other the transient message. Keep priority and a readable size.
     if x==0 then
      local before,best,upperTop=0,0,nil
      for i=0,#order do
       local bar=stack[order[i]]
       if bar and bar:IsShown() then before=before+bar.noticeHeight*bar.noticeScale+8 end
       local after=total-before
       local candidate=math.min(fit,before>0 and (above-8)/before or fit,
        after>.01 and (below-16)/after or fit)
       if candidate+.00001>=fit*.85 and candidate>best then
        candidate=math.max(candidate,fit*.85)
        split,best,upperTop=i,candidate,math.min(24,above-before*candidate)
       end
      end
      if split then
       fit,top,belowTop=best,upperTop,h-below+8
      elseif math.max(above,below)>16 then
       -- A wide, shallow gap can hold the notices next to one another.
       local rowWidth,rowHeight=-8,0
       for _,slot in ipairs(order) do
        local bar=stack[slot]
        if bar and bar:IsShown() then
         rowWidth=rowWidth+bar.noticeWidth*bar.noticeScale+8
         rowHeight=math.max(rowHeight,bar.noticeHeight*bar.noticeScale)
        end
       end
       local ratio=math.min(fit,(w-24)/rowWidth,(math.max(above,below)-16)/rowHeight)
       if ratio>=fit*.85 then
        fit=ratio
        rowLeft=-rowWidth*fit/2
        top=above>=below and math.min(24,above-rowHeight*fit-8) or h-below+8
       end
      end
     end
    end
   end
  end
  for i,slot in ipairs(order) do
   if split and i==split+1 then top=belowTop end
   local f=stack[slot]
   if f and f:IsShown() then
    local scale=f.noticeScale*fit
    if not f.SetScale then scale=1 end
    if rowLeft then x=rowLeft+f.noticeWidth*scale/2 end
    if f.pcStackScale~=scale or f.pcStackX~=x or f.pcStackY~=top then
     if f.SetScale and f.pcStackScale~=scale then f:SetScale(scale) end
     f:ClearAllPoints();f:SetPoint('TOP',UIParent,'TOP',x/scale,-top/scale)
     f.pcStackScale,f.pcStackX,f.pcStackY=scale,x,top
    end
    if rowLeft then rowLeft=rowLeft+f.noticeWidth*scale+8*fit
    else top=top+f.noticeHeight*scale+8*fit end
   end
  end
 end
 function P:StackNotice(f,slot,w,h,replaced)
  if slot=='vendor' or f.noticeWidth~=w or f.noticeHeight~=h then
   f.noticeWidth=w;f.noticeHeight=h;f:SetSize(w,h)
  end
  stack[slot]=f
  local opening=not f:IsShown()
  f:Show();self:ArrangeNotices()
  if (opening or replaced) and slot~='vendor' and f.CreateAnimationGroup and self.Motion and self:Motion()~='Off' then
   if not f.pcEntrance then
    local group=f:CreateAnimationGroup()
    local fade=group:CreateAnimation('Alpha')
    fade:SetFromAlpha(.28);fade:SetToAlpha(1);fade:SetDuration(.14);fade:SetOrder(1)
    f.pcEntrance=group
   end
   f.pcEntrance:Stop();f.pcEntrance:Play()
  end
 end
 function P:RemoveVendorNotice(f)
  if f then f.pcStackScale=nil end
  if stack.vendor==f then stack.vendor=nil;self:ArrangeNotices() end
 end
 function P:NoticeLabel(f)
  local t=f:CreateFontString(nil,'OVERLAY','GameFontHighlightLarge')
  t:SetJustifyH('LEFT')
  if t.SetWordWrap then t:SetWordWrap(true) end
  if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
  if t.SetShadowOffset then t:SetShadowOffset(1,-1);t:SetShadowColor(0,0,0,.95) end
  return t
 end
 function P:InitNotice(f)
  f:Hide();f:EnableMouse(false)
  f.title=self:NoticeLabel(f);f.text=self:NoticeLabel(f)
  f:SetScript('OnHide',function() P:ArrangeNotices() end)
 end
 local function measure(t,msg,size)
  if not msg then t:Hide();return 0 end
  local font=t.GetFont and t:GetFont() or STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF'
  t:SetFont(font,size,'');t:ClearAllPoints();t:SetSize(4096,0);t:SetText(msg);t:Show()
  return math.ceil(t.GetStringWidth and t:GetStringWidth() or #msg*size*.54)+6
 end
 local function row(t,w,size)
  t:SetSize(w,0)
  local _,breaks=(t:GetText() or ''):gsub('\n','')
  local h=math.max((size+4)*(breaks+1),math.ceil(t.GetStringHeight and t:GetStringHeight() or 0)+3)
  t:SetSize(w,h)
  return h
 end
 function P:ShowNotice(f,slot,tone,heading,message,track)
  local trade=tone=='trade'
  local size=slot=='market' and 24 or (trade or slot=='number') and 16 or 18
  local accent=self:NoticeSkin(f,tone,32)
  f.title:SetTextColor(unpack(accent))
  if slot=='market' then f.text:SetTextColor(.64,1,.72) else f.text:SetTextColor(1,.98,.93) end
  local available=math.max(180,(UIParent.GetWidth and UIParent:GetWidth() or 1024)-110)
  local w=math.max(measure(f.title,heading,16),measure(f.text,message,size))
  w=math.min(available,math.max(track and 400 or 172,math.min(w,trade and 728 or 550)))
  local x=62
  local head=heading and row(f.title,w,16)+2 or 0
  local body=row(f.text,w,size)
  local height=math.max(56,head+body+18)+(track and 10 or 0)
  if heading then f.title:SetPoint('TOPLEFT',f,'TOPLEFT',x,-9) end
  f.text:SetPoint('TOPLEFT',f,'TOPLEFT',x,heading and -9-head or -math.floor((height-body)/2))
  local replaced=slot=='message' and f.pcTone~=nil and f.pcTone~=tone
  f.pcTone=tone
  self:StackNotice(f,slot,w+x+24,height,replaced)
  return w+x+24,height
 end
end
function P:RefitPanels()
 if self.windowDrag then endDrag(self.windowDrag.grip,false) end
 if self.bankCard then self.bankDrawn,self.bankDrawnSlot,self.bankDrawnBound=nil,nil,nil end
 for _,frame in pairs({self.frame,self.optionsFrame,self.voiceOptionsFrame~=self.optionsFrame and self.voiceOptionsFrame or nil,self.pttNotice,self.coinPanel}) do
  if frame==self.frame and self.PlaceKeyboard and self.open then
   self:PlaceKeyboard()
   local r=self.channelDial
   if r and r.session and self.tool==r.session and not InCombatLockdown() then
    self:EndWheelDrag(r);self:PlaceWheel(r,self.tool)
   end
   if self.tool and not InCombatLockdown() then self.tool.pageRow=nil;self.tool.pageSlot=nil;self:DrawTools() end
  elseif frame and frame.padchatFit then frame.padchatFit() end
 end
 -- Reapply the temporary theme if a display change refit the saved skin.
 if self.uxPicker and self.uxPicker.themes and not InCombatLockdown() then self:UXHighlight() end
 self:ArrangeNotices()
 if self.uxModal and self.uxModal.kind=='move' then self:DrawMovePreview() end
end
-- Input hints are session-only. The connected device still determines the
-- glyph family, but connecting one never overrides a recent mouse click.
function P:PadHints()
 if self.hintPad~=nil then return self.hintPad end
 return not self.padInactive and self:ControllerBindingMode()~=nil
end
-- Keep a cancelled press distinct from a direct accessibility click.
function P:CancelChoicePress(button)
 local held=self.choicePress
 if held and held.choice and (not button or button==held.key) then self.choicePress={key=held.key} end
end
function P:NoteInput(pad)
 if pad then self:CancelChoicePress() end
 if pad and self.chatInbox then
  self.chatInbox.pressed=nil;self.chatWheelButton.pressed=nil
 end
 if not pad then self:StopRepeat() end
 if self.tool and self.tool.listPress and (pad or self.tool.listPress.pad) then self.tool.listPress=nil end
 if self.tool and self.tool.order then
  if pad then self.tool.mouseOrderPress=nil
  elseif self.tool.armBuy then self.tool.armBuy=nil;self.hintsDirty=true end
 end
 if self.tool and self.tool.wheel then
  if pad then self.tool.mouseWheelPress=nil
  elseif self.tool.aimed then self.tool.aimed=nil;self.tool.waitForCenter=true end
 end
 if not pad and self.topKey=='rankPick' then
  self.topKey=nil
  if self.tool and self.tool.book then self.tool.book.rankCursor=nil end
 end
 if self.hintPad==pad then return end
 self.hintPad=pad
 self.hintsDirty=self.open or self.optionsFrame and self.optionsFrame:IsShown()
end
function P:RefreshInputHints()
 if not self.hintsDirty or InCombatLockdown() then return end
 self.hintsDirty=nil
 if self.tvActionFailed or self.voiceCapture or self.voiceWordsEditing or self:StudioModal() then return end
 if self.uxFooter and self.optionsFrame:IsShown() then
  self:SettingsInputHints()
 elseif self.open and not self.order and (not self.searchField or self:SearchFieldReady()) then
  if self.tool then self:DrawTools() else self:Refresh() end
 end
end
function P:ControllerHelp()
 if self:ControllerBindingMode()=='sony' then return 'X: select   Square: delete   Triangle: space','L1: channel   R1: words   L2: shift   R2: symbols   Options: send   Circle: close','X: activate   Circle: back' end
 return 'A: select   X: delete   Y: space','LB: channel   RB: words   LT: shift   RT: symbols   Start: send   B: close','A: activate   B: back'
end

-- A fixed height budget gives smaller UI sizes more space for full rows.
-- The two rows reserved for prices never scroll with the ingredients.
function P.RecipeRows(size,viewHeight)
 local budget=math.min(648,(viewHeight or 768)-24)
 return math.max(4,math.min(10,math.floor((budget/(size or 1)-300)/48)))
end
