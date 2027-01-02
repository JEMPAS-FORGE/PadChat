local _,P=...
P.defaultTheme='Warcraft'
P.themeChoices={P.defaultTheme,'Modern','Horde','Alliance','Dark','Contrast'}
local palettes={
 Horde={{.086,.049,.044},{.19,.127,.12},{.50,.068,.047},{.58,.23,.043},{.108,.061,.051}},
 Alliance={{.033,.063,.125},{.095,.175,.304},{.057,.205,.48},{.53,.24,.057},{.048,.094,.172}},
 Modern={{.065,.102,.172},{.13,.19,.28},{.075,.27,.32},{.42,.20,.055},{.035,.067,.125}},
 Warcraft={{.063,.057,.053},{.18,.19,.21},{.42,.075,.05},{.49,.19,.04},{.08,.08,.09}},
 Dark={{.035,.054,.082},{.115,.165,.235},{.035,.31,.30},{1,.78,.32},{.085,.125,.175}},
 Contrast={{0,0,0},{.14,.14,.15},{.05,.24,.50},{1,1,.15},{.04,.04,.04}}
}
local classes=P.classStyles or {}
for _,id in ipairs(P.classOrder or {}) do
 P.themeChoices[#P.themeChoices+1]=id
 palettes[id]=classes[id].palette
end
local trimCoords={
 picker={9,9,768,528},
 banner={11,11,764,44},
 rankBanner={306,11,242,44},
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
-- Themes share the same dimensions and hit targets. Keep the original
-- Warcraft artwork intact and draw the new details from the second atlas.
local wowArt='Interface\\AddOns\\PadChat\\WarcraftTrim'
local modernArt='Interface\\AddOns\\PadChat\\ModernTrim'
local modernCoords={
 frame={3,3,390,270},picker={3,3,390,270},base={3,276,390,270},
 banner={788,3,230,48},rankBanner={788,3,230,48},
 wheel={400,3,380,380},sector={400,388,156,152},centre={563,393,140,140},
 glimmer={710,396,64,64},shortcut={710,470,64,64},
 disc={750,858,132,132},notice={888,858,128,64},
 inboxSeal={958,510,62,62},recentSeal={958,574,62,62},
 unread={958,640,30,30},history={990,640,30,30},
 goldHover={960,748,60,48},rubyRim={792,510,160,160},star={960,680,60,60},
 hover={790,142,224,48},gleam={790,198,180,24},chip={790,228,224,36},
 dialRim={790,274,224,224},panel={888,930,128,76}
}
for i=0,11 do modernCoords['icon'..i]={790+i%6*38,61+math.floor(i/6)*38,32,32} end
-- The background, wheel and notification slices share the same 2x atlas.
function P:ModernArt(t,name,x,y,w,h)
 if not t or not t.SetTexCoord then return false end
 local box=modernCoords[name]
 if t:SetTexture(modernArt)==false then return false end
 local u,v=box[1]+(x or 0),box[2]+(y or 0)
 t:SetTexCoord(u/1024,(u+(w or box[3]))/1024,v/1024,(v+(h or box[4]))/1024)
 return true
end
local keyboardArt='Interface\\AddOns\\PadChat\\KeyboardArt'
local quadrants={Horde={0,0},Alliance={1024,0},Warcraft={0,1024},Modern={1024,1024}}
local dialParts={bez={4,4,112,112},sun={120,4,112,112},ice={236,4,112,112},
 hintLeft={4,128,112,88},hintShade={116,128,416,88},hintRight={532,128,112,88},
 captionShade={4,224,208,52}}
-- Coordinates in each faction quadrant of KeyboardArt. The wide rows
-- share end caps so the bevel stays the same width on a list and a key.
local factionParts={
 arms={426,790,66,66},wing={504,790,120,60},
 banner={764,792,252,44},rankBanner={764,792,252,44},rule={820,845,196,14},
 hub={425,950,380,70},paper={425,950,380,70},picker={425,950,380,70},
 orbit={1,602,420,420},aura={823,865,190,154}
}
for i,state in ipairs({'Idle','Red','Gold'}) do
 local y=606+(i-1)*60
 for _,key in ipairs({{425,60},{491,100},{597,160},{763,242}}) do
  factionParts['k'..key[2]..state]={key[1],y,key[2],50}
 end
 factionParts['capL'..state]={763,y,30,50}
 factionParts['capR'..state]={975,y,30,50}
 factionParts['k364'..state]={793,y,182,50}
 factionParts['k736'..state]=factionParts['k364'..state]
end
-- Only the plain rails may grow. Keep the flags and tusks at 35% of their
-- source dimensions. The top crest has its own, slightly heavier scale.
factionParts.frame={148,181,728,333}
factionParts.lion={440,790,38,66}
local function borderLayout(skin)
 local tiles={}
 local function tile(u,v,w,h,anchor,x,y,other,right,bottom)
  local id=#tiles+1
  local name=skin..'Border'..id
  factionParts[name]={u,v,w,h}
  tiles[id]={slot='pcBorder'..id,name=name,anchor=anchor,x=x,y=y,other=other,right=right,bottom=bottom}
 end
 local function band(anchor,v,h,y,height,a,b)
  local corner=math.floor((a-2)*.35+.5)-28
  local half=math.floor((512-b)*height/h+.5)
  local cuts={2,a,b,1024-b,1024-a,1022}
  local offsets={-28,corner,-half,half,-corner,28}
  local points={anchor..'LEFT',anchor..'LEFT',anchor,anchor,anchor..'RIGHT',anchor..'RIGHT'}
  for i=1,5 do
   tile(cuts[i],v,cuts[i+1]-cuts[i],h,points[i],offsets[i],y,points[i+1],offsets[i+1],y-height)
  end
 end
 local orc=skin=='Horde'
 band('TOP',1,180,62,76,orc and 229 or 154,orc and 236 or 160)
 band('BOTTOM',514,85,15,30,orc and 280 or 268,orc and 300 or 274)
 for _,left in ipairs({true,false}) do
  local top=left and 'TOPLEFT' or 'TOPRIGHT'
  local base=left and 'BOTTOMLEFT' or 'BOTTOMRIGHT'
  local u,x,x2=left and 2 or 876,left and -28 or -23,left and 23 or 28
  tile(u,181,146,175,top,x,-14,top,x2,-75)
  -- The cloth ends above this uninterrupted strip of wood or silver.
  tile(left and 62 or 876,orc and 352 or 388,86,orc and 5 or 40,
    top,left and -7 or -23,-75,base,left and 23 or 7,70)
  tile(u,356,146,158,base,x,70,base,x2,15)
 end
 return tiles
end
local borders={Horde=borderLayout('Horde'),Alliance=borderLayout('Alliance')}
-- Both recipe windows use fixed-size corners and a 50px title bar.
-- Stretch only the plain strips between them, even on the narrow ranking.
local function bookBorder(coords,scale,frame)
 local tiles={}
 local u={0,48,732,780}
 local v={0,56,492,540}
 -- Keep the whole crest-side ornament in a fixed-size corner.
 if frame then u={0,96,404,500};v={0,110,176,232} end
 local left,top=frame and frame[1] or 3,frame and frame[2] or 3
 local x,y={0,u[2],u[3]-u[4],0},{0,-v[2],v[4]-v[3],0}
 tiles.inset={x[2],y[2],x[3],y[3]}
 local function edge(i,j)
  return (j<=2 and 'TOP' or 'BOTTOM')..(i<=2 and 'LEFT' or 'RIGHT')
 end
 for j=1,3 do
  for i=1,3 do
   local center=i==2 and j==2
   local id=#tiles+1
   local name=center and 'bookInset' or 'bookEdge'..id
   coords[name]={left+u[i]/scale,top+v[j]/scale,(u[i+1]-u[i])/scale,(v[j+1]-v[j])/scale}
   if not center then
    tiles[id]={slot='pcBorder'..id,name=name,anchor=edge(i,j),x=x[i],y=y[j],
     other=edge(i+1,j+1),right=x[i+1],bottom=y[j+1]}
   end
  end
 end
 return tiles
end
local bookBorders={Warcraft=bookBorder(trimCoords,1),Modern=bookBorder(modernCoords,2)}
for id in pairs(classes) do bookBorders[id]=bookBorder(P.classTiles,1,P.classTiles.frame) end
local function faction(skin) return skin=='Horde' or skin=='Alliance' end
function P:ThemeName(value)
 return palettes[value] and value or self.defaultTheme
end
local function style(a)
 a=a or P.db and P.db.appearance
 local theme=P:ThemeName(a and a.theme)
 if quadrants[theme] or classes[theme] then return theme end
end
function P:WarcraftTheme(a) local s=style(a);return s=='Warcraft' or faction(s) or classes[s]~=nil end
function P:Motion(a)
 a=a or self.db and self.db.appearance
 local m=a and a.effects
 return (m=='Off' or m=='Subtle') and m or 'Full'
end
-- Resolve retired themes before any UI reads the saved profile. Keep the
-- voice overlay in step with both the Appearance page and the quick menu.
function P:SyncTheme()
 local a=self.db.appearance
 if type(a)~='table' then a={};self.db.appearance=a end
 a.theme=self:ThemeName(a.theme)
 self.db.voiceStyleWire=table.concat({'PCS1',a.theme,self:Motion(a)},';')
end
-- Cache by atlas as well as sprite. Switching themes reuses live regions.
local function trim(parent,slot,name,layer,skin,x,y,w,h,level)
 if not parent then return end
 local t=parent[slot]
 if not name or not skin then
  if t and t.pcDesign then t:Hide();t.pcDesign=nil end
  return
 end
 if not t then
  t=parent:CreateTexture(nil,layer or 'ARTWORK',nil,level or 3)
  parent[slot]=t
  if not t.SetTexCoord then return end
  if x then t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h) else t:SetAllPoints() end
 end
 if not t.SetTexCoord then return end
 local modern=skin=='Modern'
 local keyboardPart=not modern and parent.pcKeyboard and slot=='pcTrim'
 local origin=dialParts[name] and quadrants.Warcraft or (faction(skin) or keyboardPart) and quadrants[skin]
 local class=classes[skin]
 local file=class and class.file or origin and keyboardArt or modern and modernArt or wowArt
 if t.pcDesign~=name or t.pcFile~=file or t.pcOrigin~=origin then
  local box=class and (class.tiles and class.tiles[name] or P.classTiles[name]) or dialParts[name] or faction(skin) and factionParts[name] or modern and modernCoords[name] or trimCoords[name]
  if t.pcFile~=file then t:SetTexture(file);t.pcFile=file end
  local u,v=box[1],box[2]
  local size=(class or origin) and 2048 or 1024
  local texH=class and 1024 or size
  if origin then u=u+origin[1];v=v+origin[2] end
  t.pcOrigin=origin
  t:SetTexCoord(u/size,(u+box[3])/size,v/texH,(v+box[4])/texH)
  t.pcDesign=name;t:Show()
 end
 return t
end
-- Bind the pieces once per theme. Relative anchors follow the main panel
-- when it changes height, without resizing the controls or the drag area.
local function decorate(f,skin,book)
 local slice=(book or classes[skin]) and bookBorders[skin]
 local t=trim(f,'pcTrim',slice and 'bookInset' or 'frame','BORDER',skin)
 local layout=t and t.ClearAllPoints and (slice or borders[skin]) or nil
 if f.pcFramed==layout then return t end
 if layout then
  t:ClearAllPoints()
  if slice then
   local box=slice.inset
   t:SetPoint('TOPLEFT',box[1],box[2]);t:SetPoint('BOTTOMRIGHT',box[3],box[4])
  else t:SetPoint('TOPLEFT',23,-14);t:SetPoint('BOTTOMRIGHT',-23,15) end
  f.pcBorderTiles=f.pcBorderTiles or {}
  for i=#layout+1,#f.pcBorderTiles do trim(f,'pcBorder'..i);f.pcBorderTiles[i]=nil end
  for i,piece in ipairs(layout) do
   local tile=trim(f,piece.slot,piece.name,'BORDER',skin)
   tile:ClearAllPoints()
   tile:SetPoint('TOPLEFT',f,piece.anchor,piece.x,piece.y)
   tile:SetPoint('BOTTOMRIGHT',f,piece.other,piece.right,piece.bottom)
   f.pcBorderTiles[i]=tile
  end
 elseif f.pcFramed then
  f.pcTrim:ClearAllPoints();f.pcTrim:SetAllPoints()
  for _,piece in ipairs(f.pcFramed) do trim(f,piece.slot) end
 end
 f.pcFramed=layout
 return t
end
local function caps(b,t,wide,state,layer,skin)
 if not wide and not b.pcWide then return end
 for _,side in ipairs({'L','R'}) do
  local edge=trim(b,'pcCap'..side,wide and 'cap'..side..state,layer,skin)
  if edge and not edge.pcFixed then
   local pt=side=='L' and 'LEFT' or 'RIGHT'
   edge:ClearAllPoints();edge:SetPoint('TOP'..pt);edge:SetPoint('BOTTOM'..pt);edge:SetWidth(27)
   edge.pcFixed=true
  end
 end
 if b.pcWide~=wide and t and t.ClearAllPoints then
  t:ClearAllPoints()
  if wide then t:SetPoint('TOPLEFT',27,0);t:SetPoint('BOTTOMRIGHT',-27,0)
  else t:SetAllPoints() end
 end
 b.pcWide=wide
end
function P:NoticeCrest(f,s,theme)
 if not s.jewel then return end
 local t=trim(f,'pcNotice',classes[theme] and 'emblem' or theme=='Alliance' and 'lion' or theme=='Horde' and 'arms','ARTWORK',theme)
 if t then
  t:ClearAllPoints();t:SetPoint('CENTER',s.jewel,'CENTER')
  if classes[theme] then t:SetSize(46,32) else t:SetSize(28,28) end
  s.jewel:Hide()
 else s.jewel:Show() end
end
local function edges(b,visible)
 if not b.pcEdges or b.pcEdgesShown==visible then return end
 b.pcEdgesShown=visible
 for _,edge in ipairs(b.pcEdges) do if visible then edge:Show() else edge:Hide() end end
end
-- One short sweep per focus change. Never animate or move a button itself.
local function glint(b,focus,w,motion)
 local on=focus and motion=='Full' or false
 if b.pcLit==on and (not on or b.pcLitWidth==w) then return end
 local resize=b.pcLit and on
 b.pcLit=on
 b.pcLitWidth=on and w or nil
 local group=b.pcSweep
 if group then group:Stop();b.pcLight:Hide() end
 -- A suggestion can become a narrower key while the streak is moving.
 -- Retire the old sweep without replaying it on every layout change.
 if resize or not on or not b.CreateAnimationGroup or w<32 then return end
 local length=math.min(112,math.floor(w*.64))
 if not group then
  local t=trim(b,'pcLight','gleam','OVERLAY','Modern',2,-3,length,9,6)
  if not t then return end
  t:Hide()
  if not t.CreateAnimationGroup then return end
  group=t:CreateAnimationGroup();b.pcSweep=group
  local slide=group:CreateAnimation('Translation')
  slide:SetDuration(.34);slide:SetOrder(1);b.pcSlide=slide
  local fade=group:CreateAnimation('Alpha')
  fade:SetFromAlpha(1);fade:SetToAlpha(0);fade:SetDuration(.34);fade:SetOrder(1)
  group:SetScript('OnFinished',function() t:Hide() end)
  group:SetScript('OnStop',function() t:Hide() end)
 end
 b.pcLight:SetSize(length,9);b.pcSlide:SetOffset(w-length-4,0)
 b.pcLight:Show();group:Play()
end
-- Shared treatment for recipe menus, shopping tabs and the sales ledger.
-- Active means selected tab. Focus is the controller's current target.
function P:MarketFace(b,w,focus,active)
 local theme=self:ThemeName(self.db.appearance and self.db.appearance.theme)
 local pal=palettes[theme]
 local contrast=theme=='Contrast'
 local bg=pal[active and 2 or 5]
 if focus then
  b.fill:SetColorTexture(.49,.22,.045,1);b.text:SetTextColor(1,.98,.89)
 else
  b.fill:SetColorTexture(bg[1],bg[2],bg[3],1)
  if active then
   if contrast then b.text:SetTextColor(1,1,.25)
   elseif theme=='Modern' or theme=='Dark' then b.text:SetTextColor(.67,1,.95)
   else b.text:SetTextColor(1,.9,.63) end
  else b.text:SetTextColor(.91,.94,.99) end
 end
 local line=b.mark or b.stripe
 if not line then
  line=b:CreateTexture(nil,'OVERLAY');b.mark=line
  line:SetPoint('BOTTOMLEFT',5,0);line:SetPoint('BOTTOMRIGHT',-5,0);line:SetHeight(2)
 end
 if focus then line:SetColorTexture(1,.72,.29,1)
 elseif active and (theme=='Modern' or theme=='Dark') then line:SetColorTexture(.36,.94,.84,1)
 elseif active and contrast then line:SetColorTexture(1,1,.25,1)
 else line:SetColorTexture(1,.76,.38,active and .78 or 0) end
 glint(b,focus,w,theme=='Warlock' and 'Off' or self:Motion())
end
function P:RevealMarketMenu(pop)
 if pop:IsShown() or not pop.CreateAnimationGroup or self:Motion()=='Off' then return end
 if not pop.pcFade then
  local group=pop:CreateAnimationGroup()
  local fade=group:CreateAnimation('Alpha')
  fade:SetFromAlpha(.45);fade:SetToAlpha(1);fade:SetDuration(.12)
  pop.pcFade=group
 end
 pop:Show();pop.pcFade:Stop();pop.pcFade:Play()
end
-- The original keyboard has a bright bevel right under its two-line
-- legends. Shade just the face, leaving the outer edge and glyphs lit.
local function keyFace(b,skin,state)
 if not b.pcKeyboard then return end
 local shade=state=='Gold' and skin=='Warcraft' and .43
 local face=b.pcKeyFace
 if not shade then
  if face and face.shade then face:Hide();face.shade=nil end
  return
 end
 if not face then
  face=b:CreateTexture(nil,'ARTWORK',nil,4);b.pcKeyFace=face
  face:SetPoint('TOPLEFT',6,-5);face:SetPoint('BOTTOMRIGHT',-6,5)
 end
 if face.shade~=shade then
  face:SetColorTexture(.06,.023,.015,shade)
  face.shade=shade;face:Show()
 end
end
local function buttonSkin(b,skin,focused,accent,w,layer,a,pearl)
 if not b then return end
 local modern=skin=='Modern'
 if b.pcKeyboard and (modern or b.pcGlint) then
  local lit=modern and focused and P:Motion(a)~='Off'
  local spark=trim(b,'pcGlint',lit and 'glimmer','OVERLAY','Modern',0,0,24,24,7)
  if spark and not spark.pcAnchored then
   spark:ClearAllPoints();spark:SetPoint('CENTER',b,'TOPRIGHT',-16,-1);spark.pcAnchored=true
  end
  if modern and b.keyMark then b.keyMark:Hide() end
 end
 if not skin then
  keyFace(b);caps(b,b.pcTrim,false);trim(b,'pcTrim');trim(b,'pcHover');edges(b,true);glint(b,false)
  return
 end
 w=w or b.optionRect and b.optionRect.w or b:GetSize()
 local size=w<77 and 60 or w<126 and 100 or w<202 and 160 or w<302 and 242 or w<520 and 364 or 736
 local state=focused and 'Gold' or accent and 'Red' or pearl and 'Pearl' or 'Idle'
 local quick=modern and b.pcQuick and not focused
 local art=trim(b,'pcTrim',quick and 'shortcut' or 'k'..size..state,layer,skin)
 caps(b,art,(faction(skin) or classes[skin]) and size>=364 and art~=nil,state,layer,skin)
 edges(b,not art)
 keyFace(b,art and skin,state)
 if art then
  local hover=trim(b,'pcHover',skin~='Modern' and 'goldHover' or 'hover','HIGHLIGHT','Modern')
  local strength=b.pcKeyboard and not faction(skin) and .30 or .67
  if hover and hover.pcTint~=strength and hover.SetVertexColor then
   hover:SetVertexColor(1,1,1,strength);hover.pcTint=strength
  end
  glint(b,focused,w,skin=='Warlock' and 'Off' or P:Motion(a))
 end
 return art
end
function P:TrimVendor(f,rule)
 if not style() or not rule.SetTexCoord then return end
 trim(f,'pcVendorRule','rule','ARTWORK',style(),9,21,314,7)
 rule:Hide()
end
-- Keep the fold tab, the filter and the seller heading in the same
-- palette. Contrast uses yellow only for lettering and fine rules.
local function rankingPalette(p)
 local skin=p:ThemeName(p.db.appearance and p.db.appearance.theme)
 local class=classes[skin]
 local accent=class and class.ink or skin=='Alliance' and {.73,.87,1}
  or skin=='Horde' and {1,.77,.54} or skin=='Contrast' and {1,1,.3}
  or (skin=='Modern' or skin=='Dark') and {.63,.96,.91} or {1,.86,.56}
 return palettes[skin],accent,skin
end
function P:TrimTopTab(b,focused)
 local pal,accent=rankingPalette(self)
 local face=focused and {.69,.31,.055} or pal[2]
 local ink=focused and {1,.96,.79} or accent
 if b.plate.SetVertexColor then
  b.plate:SetVertexColor(face[1],face[2],face[3],1)
  b.rim:SetVertexColor(ink[1],ink[2],ink[3],1)
 end
 b.text:SetTextColor(unpack(ink));b.count:SetTextColor(1,.98,.91)
end
function P:TrimTopTen(f)
 local a=self.db.appearance or {}
 local skin=style(a)
 local pal,accent=rankingPalette(self)
 -- A second full faction crest would crowd the first one. Use the same
 -- gold corners with the faction title strip and emblem in the smaller frame.
 local art=decorate(f,faction(skin) and 'Warcraft' or skin,true)
 edges(f,not art)
 local bg=pal[1]
 local inset=classes[skin] and 9 or 2
 f.base:ClearAllPoints()
 f.base:SetPoint('TOPLEFT',inset,-inset);f.base:SetPoint('BOTTOMRIGHT',-inset,inset)
 f.base:SetColorTexture(bg[1],bg[2],bg[3],.99)
 trim(f,'pcBanner',(skin=='Modern' or faction(skin) or classes[skin]) and 'banner','BORDER',skin,8,7,262,44,4)
 f.title:SetTextColor(unpack(accent))
 local emblem=trim(f,'pcArms',skin=='Alliance' and 'lion' or skin=='Horde' and 'arms','ARTWORK',skin,24,11,32,32)
 f.title:ClearAllPoints();f.title:SetPoint('TOPLEFT',emblem and 62 or 30,-9)
end
function P:TrimRanking(side)
 local pal,accent=rankingPalette(self)
 -- Leave the separate window's border and title fully visible.
 local bg=pal[1]
 side.bed:SetColorTexture(bg[1]*.72,bg[2]*.72,bg[3]*.72,.84)
 local r,g,b=unpack(accent)
 side.header:SetColorTexture(pal[5][1],pal[5][2],pal[5][3],1)
 side.rule:SetColorTexture(r,g,b,.4)
 side.title:SetTextColor(r,g,b)
 side.sellerBand:SetColorTexture(r,g,b,.10)
 side.seller:SetTextColor(r,g,b)
 for _,row in ipairs(side.sellers) do row.units:SetTextColor(r,g,b) end
end
function P:TrimPicker(f)
 local skin=style()
 trim(f,'pcTrim','picker','BORDER',skin)
 trim(f,'pcBanner','banner','BORDER',skin,8,7,752,65,4)
 trim(f,'pcRule','rule',nil,skin,14,441,740,14)
 for _,b in ipairs({f.filter,f.back,f.prev,f.next}) do buttonSkin(b,skin,false,true) end
 for _,row in ipairs(f.rows) do
  if row.index then buttonSkin(row,skin,row.index==self.inviteIndex,false,736,'BORDER') end
 end
end
function P:TrimHub()
 trim(self.toolHub,'pcTrim','hub','BORDER',style())
end
function P:TradeSkin(f)
 local skin=style()
 trim(f,'pcTrade',skin=='Modern' and 'panel' or faction(skin) and 'paper' or 'frame','BORDER',skin)
 trim(f,'pcTitle','banner','BORDER',skin,6,4,404,30,4)
end
function P:DialPortraitSkin(r,b,on)
 local name=on and (r.pcFaction=='Alliance' and 'ice' or 'sun') or 'bez'
 local rim=trim(b,'pcBezel',b.clipped and name,'ARTWORK','Warcraft',0,0,44,44,2)
 if rim and not rim.pcAnchored then
  rim:ClearAllPoints()
  rim:SetPoint('TOPLEFT',b.badge,'TOPLEFT',-4,4)
  rim:SetPoint('BOTTOMRIGHT',b.badge,'BOTTOMRIGHT',4,-4)
  rim.pcAnchored=true
 end
 local shade=trim(b,'pcCaptionShade',r.pcFaction and 'captionShade','BORDER','Warcraft',0,0,128,36)
 if shade and shade.SetAlpha then shade:SetAlpha(on and .44 or 1) end
 if shade and not shade.pcAnchored then
  shade:ClearAllPoints();shade:SetPoint('CENTER',b.caption,'CENTER',0,0);shade.pcAnchored=true
 end
end
function P:DialFinish(r)
 local skin=style()
 r.pcClass=classes[skin]
 r.pcFaction=(faction(skin) or r.pcClass) and skin or nil
 if self.ClassCrest then self:ClassCrest(r,skin,self:Motion(),true) end
 -- A narrow fade keeps the first and last words readable over bright scenery.
 -- Keep all three pieces fixed while the player moves between destinations.
 local height=(r.session.addonWheel or r.session.auctionWheel) and 70 or 53
 local shade=trim(r,'pcHintShade','hintShade','BACKGROUND','Warcraft',0,0,448,height)
 if shade then
  local left=trim(r,'pcHintLeft','hintLeft','BACKGROUND','Warcraft',0,0,22,height)
  local right=trim(r,'pcHintRight','hintRight','BACKGROUND','Warcraft',0,0,22,height)
  if not shade.pcAnchored then
   shade:ClearAllPoints();shade:SetPoint('CENTER',r.help,'CENTER',0,0)
   left:ClearAllPoints();left:SetPoint('RIGHT',shade,'LEFT',0,0)
   right:ClearAllPoints();right:SetPoint('LEFT',shade,'RIGHT',0,0)
   shade.pcAnchored=true
  end
  shade:SetSize(448,height);left:SetSize(22,height);right:SetSize(22,height)
 end
 -- The warm glow keeps the orange selector legible across the plain
 -- themes. Alliance keeps its blue halo over the same orange wedge.
 trim(r,'pcAura','aura','BORDER',skin=='Alliance' and 'Alliance' or 'Horde',0,0,108,98,3)
 local rim=trim(r,'pcOrbit',r.pcFaction and 'orbit' or skin=='Warcraft' and 'rubyRim','BACKGROUND',r.pcFaction or 'Modern',0,0,416,416,-3)
 if rim then rim:ClearAllPoints();rim:SetPoint('CENTER') end
 trim(r,'pcSpark',skin=='Modern' and 'glimmer' or not r.pcClass and self:WarcraftTheme() and 'star','OVERLAY','Modern',0,0,34,34,4)
end
function P:DialListSkin(b)
 local skin=style()
 local t
 if b.lowerShortcut then t=trim(b,'pcListTrim',faction(skin) and 'wing','BACKGROUND',skin,21,1,88,44)
 else t=trim(b,'pcListTrim',faction(skin) and 'wing','BACKGROUND',skin,16,30,112,56) end
 if t and t.SetAlpha then t:SetAlpha(.84) end
 if b.pcSeal and b.pcSeal.SetVertexColor then
  if skin=='Horde' then b.pcSeal:SetVertexColor(1,.69,.53)
  elseif skin=='Alliance' then b.pcSeal:SetVertexColor(.68,.86,1)
  else b.pcSeal:SetVertexColor(1,1,1) end
 end
end
function P:DialShortcut(b,i)
 if i>2 then
  -- The quill and bag are the same round medallions used by notices.
  local icon=b:CreateTexture(nil,'ARTWORK')
  b.pcSeal=icon
  icon:SetSize(46,46);icon:SetPoint('TOPLEFT',42,0)
  icon:SetTexture('Interface\\AddOns\\PadChat\\NoticeArt')
  if i==3 then icon:SetTexCoord(.25,.5,.75,1) else icon:SetTexCoord(.5,.75,.5,.75) end
  trim(b,'pcFlare','star','HIGHLIGHT','Modern',49,-10,32,32)
  return
 end
 local x=i==1 and 39 or 45
 local seal=trim(b,'pcSeal',i==1 and 'inboxSeal' or 'recentSeal','ARTWORK','Modern',x,24,62,62)
 local light=trim(b,'pcFlare','star','HIGHLIGHT','Modern',x+10,5,42,42)
 local badge=trim(b,'pcBadge',i==1 and 'unread' or 'history','ARTWORK','Modern',i==1 and 34 or 88,24,28,28,5)
 if not seal or not badge then return end
 if light and light.SetAlpha then light:SetAlpha(.9) end
 -- The number sits above the backing, never across the icon or the label.
 b.count=b:CreateFontString(nil,'OVERLAY')
 b.count:SetFont('Fonts\\FRIZQT__.TTF',13,'OUTLINE')
 b.count:SetPoint('CENTER',badge,'CENTER');b.count:SetSize(25,20)
 b.count:SetTextColor(1,1,.92);b.count:Hide();badge:Hide()
end
local function shell(f,skin,height,book)
 if not f then return end
 local art=decorate(f,skin,book)
 if f.pcLogo then
  local mark=trim(f,'pcArms',skin=='Alliance' and 'lion' or skin=='Horde' and 'arms','ARTWORK',skin,f.pcLogoX,-f.pcLogoY,f.pcLogoSize,f.pcLogoSize)
  if mark then f.pcLogo:Hide() else f.pcLogo:Show() end
 end
 edges(f,not art)
 local band=trim(f,'pcBanner',(skin=='Modern' or faction(skin) or classes[skin]) and 'banner','BORDER',skin,9,8,762,height,4)
 if band then
  if band.SetAlpha then band:SetAlpha(faction(skin) and .84 or 1) end
  if band.SetSize then band:SetSize((f.pcBookWidth or 780)-18,height) end
 end
end
local function paintTrim(p,skin,a)
 if p.ClassCrest then
  local mode=p:Motion(a)
  if not (p.channelDial and p.channelDial.session) then p:ClassCrest(p.frame,skin,mode) end
  local settingsSkin=skin
  if p.uxModalFrame and p.uxModalFrame:IsShown() then settingsSkin=nil end
  p:ClassCrest(p.optionsFrame,settingsSkin,mode)
  p:ClassCrest(p.uxModalFrame,skin,mode)
  p:ClassCrest(p.voiceCaptureFrame,skin,mode)
 end
 shell(p.frame,skin,44,p.tool and p.tool.book and p.searchField and p.searchField.market)
 trim(p.frame,'pcPaper','paper',nil,skin,18,54,744,106)
 trim(p.frame,'pcRule','rule',nil,skin,20,439,740,14)
 if skin and p.frame and p.frame.pcRule and p.frame.pcRule.ClearAllPoints then
  p.frame.pcRule:ClearAllPoints();p.frame.pcRule:SetPoint('BOTTOMLEFT',20,87)
 end
 local b=p.destinationButton
 if b and b.plate and b.plate.SetTexCoord and b.pcSkin~=skin then
  local t=b.plate
  if skin=='Modern' then
   t:SetTexture(modernArt);t:SetTexCoord(790/1024,1014/1024,228/1024,264/1024)
  elseif b.pcSkin=='Modern' then t:SetColorTexture(.025,.04,.065,.85) end
  b.pcSkin=skin
 end
 shell(p.optionsFrame,skin,51)
 trim(p.optionsFrame,'pcPaper','paper',nil,skin,20,379,740,78)
 trim(p.optionsFrame,'pcRule','rule',nil,skin,20,455,740,14)
 shell(p.uxModalFrame,skin,52)
 shell(p.voiceCaptureFrame,skin,52)
 if p.channel then
  if classes[skin] then p.channel:SetTextColor(unpack(classes[skin].ink))
  elseif skin=='Alliance' then p.channel:SetTextColor(.73,.89,1)
  elseif skin=='Horde' or skin=='Warcraft' or skin=='Modern' then p.channel:SetTextColor(1,.88,.55) else p.channel:SetTextColor(.47,.94,.86) end
 end
end

-- These textures live on existing controls and never receive input.
function P:MenuCrest(parent,x,y,size)
 local t=parent:CreateTexture(nil,'ARTWORK')
 t:SetTexture('Interface\\AddOns\\PadChat\\PadChatIconWarcraft')
 t:SetPoint('TOPLEFT',x,y);t:SetSize(size,size)
 parent.pcLogo=t;parent.pcLogoX=x;parent.pcLogoY=y;parent.pcLogoSize=size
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
 b.menuMark=b:CreateTexture(nil,'OVERLAY')
 b.menuMark:SetPoint('TOPLEFT',3,-6);b.menuMark:SetPoint('BOTTOMLEFT',3,6);b.menuMark:SetWidth(3)
end
-- Font strings and icons are reused when focus moves or a theme is
-- previewed. Change the outline only on entry/exit from a white face.
local function pearlInk(b,on)
 if on==b.pcPearl then return end
 b.pcPearl=on
 local t=b.text
 if on and t.GetFont then
  local file,size,flags=t:GetFont()
  if file and flags and flags~='' then
   b.pcOutline=flags;t:SetFont(file,size,'')
  end
 elseif b.pcOutline then
  local file,size=t:GetFont()
  t:SetFont(file,size,b.pcOutline);b.pcOutline=nil
 end
 if on and b.pcShadow then t:SetShadowOffset(0,0);b.pcShadow=nil end
 if b.pcIcon and b.pcIcon.SetVertexColor then
  if on then b.pcIcon:SetVertexColor(.24,.36,.51) else b.pcIcon:SetVertexColor(1,1,1) end
 end
end
function P:PaintKey(b,focus,accent,a)
 local opt=a or self.db and self.db.appearance or {}
 local skin=style(opt)
 accent=accent or self:WarcraftTheme(opt) and b==self.optionClose
 local pearl=skin=='Paladin' and not focus and not accent and
  (b.pcLetter or b.optionRect and not b.reading and not b.uxPickIndex and not (b.text:GetText() or ''):find('|c',1,true))
 local art=buttonSkin(b,skin,focus,accent,nil,nil,opt,pearl)
 if b.pcSymbol or b.pcIcon then
  trim(b,'pcIcon',b.pcSymbol and 'icon'..b.pcSymbol,'OVERLAY','Modern',11,b.optionRect and 9 or 14,20,20)
 end
 local pal=palettes[opt.theme] or palettes.Warcraft
 if pearl or b.pcPearl then pearlInk(b,pearl and art~=nil or nil) end
 if not skin and b.pcShadow then b.text:SetShadowOffset(0,0);b.pcShadow=nil end
 if skin then
  local c=pal[focus and 4 or accent and 3 or 2]
  local opacity=art and (skin=='Modern' or faction(skin) or classes[skin] or b.pcKeyboard) and 0 or 1
  if b.fill then b.fill:SetColorTexture(c[1],c[2],c[3],opacity) end
  if b.menuRim then
   b.menuRim:SetColorTexture(.77,.56,.25,opacity)
   b.menuInset:SetColorTexture(c[1],c[2],c[3],opacity)
   b.menuMark:SetColorTexture(1,.8,.24,focus and 1 or 0)
  end
  if b.pcPearl then b.text:SetTextColor(.055,.13,.24);return end
  if not b.pcShadow and b.text.SetShadowOffset and b.text.SetShadowColor then
   b.text:SetShadowOffset(1,-1);b.text:SetShadowColor(0,0,0,1);b.pcShadow=true
  end
  if focus then b.text:SetTextColor(1,1,.96)
  elseif classes[skin] then b.text:SetTextColor(unpack(classes[skin].ink))
  elseif skin=='Modern' and b.pcQuick then b.text:SetTextColor(1,.9,.69)
  elseif skin=='Modern' and accent then b.text:SetTextColor(.86,1,1)
  elseif skin=='Modern' then b.text:SetTextColor(.93,.96,1)
  elseif skin=='Alliance' then b.text:SetTextColor(.91,.96,1)
  elseif accent then b.text:SetTextColor(1,.87,.48)
  elseif b.emptyChoice then b.text:SetTextColor(.78,.75,.7)
  else b.text:SetTextColor(1,.95,.82) end
  return
 end
 if b.menuRim then
  local contrast=opt.theme=='Contrast'
  local c=focus and (contrast and pal[4] or {.31,.21,.085}) or pal[accent and 3 or 2]
  local edge=focus and pal[4] or accent and {.38,.91,.81} or {.24,.33,.43}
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
 else b.text:SetTextColor(1,1,1) end
end
-- The light is a passive texture on the existing header. A native animation
-- runs only while the keyboard is visible. Refreshes never restart the sweep.
local function headerGlint(p,modern,a)
 local f=p.frame
 if not f or not f.CreateTexture then return end
 local full=modern and p:Motion(a)=='Full'
 if not full and not f.pcShimmer then return end
 local shine=trim(f,'pcShimmer',full and 'gleam','OVERLAY','Modern',76,-7,150,16,6)
 if not shine then
  if f.pcDrift and f.pcDrift:IsPlaying() then f.pcDrift:Stop() end
  return
 end
 if not shine.CreateAnimationGroup or not f.HookScript then return end
 if not f.pcDrift then
  local group=shine:CreateAnimationGroup()
  if not group.SetLooping or not group.IsPlaying then return end
  local slide=group:CreateAnimation('Translation')
  slide:SetOrder(1);slide:SetOffset(442,0);slide:SetDuration(2.5)
  local fade=group:CreateAnimation('Alpha')
  fade:SetOrder(1);fade:SetFromAlpha(1);fade:SetToAlpha(0);fade:SetDuration(2.5)
  local pause=group:CreateAnimation('Alpha')
  pause:SetOrder(2);pause:SetFromAlpha(0);pause:SetToAlpha(0);pause:SetDuration(6.5)
  group:SetLooping('REPEAT')
  f.pcDrift=group
  f:HookScript('OnShow',function()
   if shine.pcDesign and not group:IsPlaying() then group:Play() end
  end)
  f:HookScript('OnHide',function() group:Stop() end)
 end
 if f:IsShown() and not f.pcDrift:IsPlaying() then f.pcDrift:Play() end
end
local function panel(texture,c,alpha,modern)
 if not texture then return end
 if modern and texture.SetAlpha and (texture.pcModernBase or P:ModernArt(texture,'base')) then
  texture.pcModernBase=true
  texture:SetAlpha(alpha or 1)
  return
 end
 if texture.pcModernBase then
  texture.pcModernBase=nil;texture:SetAlpha(1)
  texture:SetTexCoord(0,1,0,1)
 end
 texture:SetColorTexture(c[1],c[2],c[3],alpha or 1)
end
function P:PaintStudio(a)
 local pal=palettes[a.theme] or palettes.Warcraft
 local modern=a.theme=='Modern'
 paintTrim(self,style(a),a)
 headerGlint(self,modern,a)
 panel(self.studioBackground,pal[1],a.opacity or .98,modern)
 panel(self.studioPaper,pal[5],modern and 0 or 1)
 panel(self.studioFooter,pal[1],modern and 0 or .95)
 panel(self.settingsBackground,pal[1],.99,modern)
 panel(self.settingsNotice,pal[5],modern and 0 or 1)
 panel(self.settingsDialog,pal[1],1,modern)
 panel(self.toolHubFill,pal[5])
end
-- Use the same row budget for list views. Keyboard, wheels, fixed-size
-- amount dialogs and purchase confirmations keep their own geometry.
function P:ListLines(t,capacity)
 if not t or t.wheel or t.order or t.auction=='ahOrder' or t.auction=='ahClear' then return 5 end
 -- The six reports share one window. Reserve a full page even for an
 -- empty tab so the frame, tab targets and footer stay in place.
 if P.IsReportView(t.auction) then return capacity end
 if t.book then return self.searchField and self.searchField.market and capacity or 5 end
 if t.items[1] and t.items[1].editHint and #t.items<=8 then return 5 end
 local available=math.ceil(#t.items/(t.auction and 1 or 2))
 return math.min(capacity,math.max(5,available))
end
-- The recipe summary has its own space. Keep the same number of rows,
-- including on TV layouts, and scale the whole book to fit short displays.
P.recipeStripHeight=56
P.recipeHeaderSaving=32
function P:ListHeight(t,rows)
 local recipes=t and t.book and self.searchField and self.searchField.market
 return 300+48*rows+(recipes and self.recipeStripHeight-self.recipeHeaderSaving or 0)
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
 local height=self:ListHeight(self.tool,rows)
 local key=self:MainWindowKey()
 local width,scale=780,self:WindowFit(key,780,height,w,h,a.keyboardSize,a.theme)
 if key=='market' then
  width,scale,f.pcRankFits,f.pcRankOpen,f.pcBookLeft=self:MarketSize(book and self.searchField.market,w,h,height,a.keyboardSize or 1,a.theme)
 else f.pcRankFits=nil;f.pcRankOpen=nil;f.pcBookLeft=0 end
 -- The extra space belongs to the docking calculation, never the main
 -- title bar, frame texture, controls or mouse hit area.
 f.pcBookSpan=width
 if self.panelHeight~=height or not f.pcBookWidth then
  self.panelHeight=height;f.pcBookWidth=780;f:SetSize(780,height)
  if f.pcGrip then f.pcGrip:SetSize(774,48) end
  for i,label in ipairs({self.hint,self.hint2,self.keyboardHint}) do
   label:ClearAllPoints();label:SetPoint('TOP',0,84-height-(i-1)*24)
  end
 end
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
 if self:PositionWindow(f,key,width,height,scale) then return end
 f:ClearAllPoints()
 local pos=a.anchor or 'LOW'
 local recipe=key=='market' and book and self.searchField.market
 if (recipe or faction(a.theme) or classes[a.theme]) and UIParent.GetWidth and UIParent.GetHeight then
  local room=h-24-(height+(classes[a.theme] and 84 or faction(a.theme) and 77 or 0))*scale
  local low=room>0 and math.max(0,math.min(1,(h-12-(height+(classes[a.theme] and 84 or faction(a.theme) and 62 or 0))*scale-125)/room)) or .5
  local x=pos=='LEFT' and 0 or pos=='RIGHT' and 1 or .5
  if recipe and x==.5 then
   -- Keep the body centred, allowing space for the attached ranking.
   local rail=faction(a.theme) and 28 or 0
   local travel=w-24-(width+rail+self.recipeHandle)*scale
   if travel>0 then x=math.min(1,math.max(0,(w-780*scale)/2-12-(rail+(f.pcBookLeft or 0))*scale)/travel) end
  end
  local y=pos=='TOP' and 0 or pos=='LOW' and low or .5
  self:PositionWindow(f,key,width,height,scale,{x=x,y=y});return
 end
 if pos=='LOW' and height*scale+125<=h-12 then f:SetPoint('BOTTOM',UIParent,'BOTTOM',0,125/scale)
 elseif pos=='TOP' then f:SetPoint('TOP',UIParent,'TOP',0,-math.max(0,math.min(16,h-12-height*scale))/scale)
 elseif pos=='LEFT' or pos=='RIGHT' then
  local inset=math.max(0,math.min(16,w-12-width*scale))
  f:SetPoint(pos,UIParent,pos,(pos=='LEFT' and inset or -inset)/scale,0)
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
  local class=k=='theme' and classes[a[k]]
  entries[#entries+1]=button(label..'    '..(class and class.name or tostring(a[k])),function()
   if k=='anchor' then self:SavePosition(self:MainWindowKey(),nil) end
   change(a,k,values);self.db.appearance=a;self:SyncTheme();self:PlaceKeyboard();self:LayoutMenu(back,self.tool.index)
  end)
 end
 add('Theme','theme',self.themeChoices)
 add('PadChat UI size','keyboardSize',self.uiSizes)
 add('Background opacity','opacity',{.98,.90,.80,.70})
 add('Keyboard position','anchor',{'LOW','CENTER','TOP','LEFT','RIGHT'})
 entries[#entries+1]=button('Compact keypad    '..(a.compact and 'On' or 'Off'),function()
  a.compact=not a.compact;self.db.appearance=a;self:LayoutMenu(back,5)
 end)
 add('Effects','effects',{'Full','Subtle','Off'})
 entries[#entries+1]=button('Done',back or function() self:CloseTools() end)
 self:Tools('Keyboard layout - saved immediately',entries,false,back,nil,nil,nil,index)
end

-- Chat keyboard only. Keep these separate from WoW's six named bindings.
-- Only menu openers are allowed here. No sends, edits or channel changes.
local comboKeys={'PADDUP','PADDLEFT','PADDRIGHT','PADDDOWN','PAD3','PAD4'}
local comboLabels={'Up','Left','Right','Down','Square','Triangle'}
local comboDefaults={'Items','Friends','Battle.net','Quick messages','Edit','Recent'}
local comboMenus={'Wheel','Friends','Battle.net','Quick messages','Items','Edit','Whisper','Recent','History','Corrections','Layout','Shortcuts','Inbox','Quick replies','Bank items','Shopping List'}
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
local actions={'None','Wheel','Quick messages','Edit','Reply','Next channel','Shortcuts','Layout','Undo','Redo','Select word','Delete word','Copy','Paste','History','Corrections','Invite','Keyboard','Select all','Clear','Start','End','Friends','Battle.net','Inbox','Quick replies','Bank items','Shopping List'}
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
 if action=='Shopping List' then
  if self.auctionOpen or self.bankOpen or self:TradeActive() or self.controllerHandoff or self.order then return end
  if not self.open then self:Open(nil,nil,nil,nil,true) end
  if self.open then self:WorldShoppingList() end
  return
 end
 if not self.open then self:Open() end
 if not self.open or self.searchField or self.invitePicking then return end
 local i=tonumber(action:match('^Phrase ([1-6])$'))
 if i then self:Edit('insert',self:QuickText(i))
 elseif action=='Battle.net' then self:FriendWhispers(true)
 elseif action=='Friends' then self:FriendWhispers()
 elseif action=='Wheel' then self:Wheel()
 elseif action=='Reply' then self:Recipients('Recent')
 elseif action=='Quick messages' then self:QuickMenu()
 elseif action=='Inbox' then self:InboxMenu()
 elseif action=='Quick replies' then self:PhraseGroups()
 elseif action=='Bank items' then self:StockMenu()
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
