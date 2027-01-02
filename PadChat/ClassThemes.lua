local _,P=...
-- Explicit choices work on any character, including classes outside this client.
-- The key remains a single word for the existing PCS1 voice preferences.
local styles,order={},{}
P.classStyles,P.classOrder=styles,order
local function rgb(hex)
 return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
end
local function skin(name,label,base,silk,shade,magic,ink,seconds)
 local key=name:gsub(' ','')
 local a,b=rgb(base),rgb(silk)
 order[#order+1]=key
 styles[key]={name=name,label=name..'     '..label,file='Interface\\AddOns\\PadChat\\Class'..key,
  color=rgb(magic),ink=rgb(ink),seconds=seconds or 4.4,
  palette={a,b,rgb(shade),{.49,.20,.04},{a[1]*.76+b[1]*.24,a[2]*.76+b[2]*.24,a[3]*.76+b[3]*.24}}}
end
skin('Death Knight','Runefrost','090e1c','172c48','384057','35cfff','cdeaff')
skin('Demon Hunter','Twin Glaives','15091e','4a1856','542956','baff1d','e5ff99')
skin('Druid','Bear Swipe','091811','294c21','673714','88ea45','d5f7ae',3.7)
skin('Evoker','Dragonflame','09191e','144449','915530','36f2db','acfff4')
skin('Hunter','Forest Ranger','08150f','204621','713e18','a4f337','e6ffba',2/.46)
skin('Mage','Arcane, Fire and Frost','101029','302174','314687','38d5ff','cfe6ff')
skin('Monk','Jade Mist','051c19','0c473a','a3601a','41ffc2','b8ffe4')
skin('Paladin','Holy Light','0f2139','26466e','34557a','ffe39b','f6fbff',3.7)
-- The pearl finish has its own ink. Use the standard dark faces under
-- secondary labels, coloured amounts and controller glyphs.
styles.Paladin.tiles={
 k60Pearl={1960,319,60,46},k100Pearl={1960,370,84,46},
 k160Pearl={1540,990,160,32},k242Pearl={1706,990,242,32},
 k364Pearl={1736,990,182,32},k736Pearl={1736,990,182,32},
 capLPearl={1706,990,30,32},capRPearl={1918,990,30,32}
}
skin('Priest','Light and Shadow','17142d','42285f','976237','d394ff','fff2e2')
skin('Rogue','Nightblade','09090d','252228','45404b','ffd000','ffea86',3)
skin('Shaman','Storm Totem','071725','0f4262','754023','12dfff','b4f6ff',2/.46)
skin('Warlock','Fel Smoke','0a1110','193b18','472745','9cfa15','ddffa3')
skin('Warrior','Bloodrage','1d0c0d','5c1a12','61312c','ff4b30','ffcf9b',3.7)

-- The rightmost 512 pixels hold the still artwork. No full atlas is needed
-- for any other class until its theme is actually displayed.
local tiles={orbit={1540,4,416,416},emblem={1960,190,84,58},frame={1540,592,500,232},
 banner={1540,836,492,48},paper={1540,890,492,76},rule={1540,974,492,14}}
P.classTiles=tiles
tiles.picker=tiles.frame;tiles.hub=tiles.paper
for i,state in ipairs({'Idle','Red','Gold'}) do
 local y=424+(i-1)*54
 tiles['k60'..state]={1963,6+(i-1)*54,60,50}
 tiles['k100'..state]={1538,y,100,50}
 tiles['k160'..state]={1641,y,160,50}
 tiles['k242'..state]={1804,y,242,50}
 tiles['k364'..state]={1834,y,182,50}
 tiles['k736'..state]=tiles['k364'..state]
 tiles['capL'..state]={1804,y,30,50}
 tiles['capR'..state]={2016,y,30,50}
end
local xCuts,yCuts={0,38,46,84},{0,21,25,46}
function P:ClassNoticePart(tex,style,i,j)
 tex:SetTexture(style.file)
 tex:SetTexCoord((1960+xCuts[i])/2048,(1960+xCuts[i+1])/2048,(267+yCuts[j])/1024,(267+yCuts[j+1])/1024)
end

-- The 8 by 9 grid has 71 timed poses and a clean final still. The clock
-- belongs to a passive child so it stops with its parent. No input handlers.
local function pose(f,n)
 if f.cell==n then return end
 f.cell=n
 local x,y=n%8*192,math.floor(n/8)*112
 f.art:SetTexCoord((x+1)/2048,(x+191)/2048,(y+1)/1024,(y+111)/1024)
end
local function advance(f,dt)
 f.age=f.age+dt
 if f.once and f.age>=f.duration then
  pose(f,71);f:SetScript('OnUpdate',nil);return
 end
 f.age=f.age%f.duration
 pose(f,math.floor(71*f.age/f.duration))
end
local function restart(f)
 f.age=0
 if f.mode=='Off' then pose(f,71);f:SetScript('OnUpdate',nil)
 else pose(f,0);f:SetScript('OnUpdate',advance) end
end
function P:ClassCrest(parent,theme,mode,dial)
 if not parent then return end
 local s,f=styles[theme],parent.pcClassCrest
 if not s then if f then f:Hide() end;return end
 if not f then
  f=P.NewFrame('Frame',nil,parent)
  f:Hide()
  f.art=f:CreateTexture(nil,'ARTWORK')
  if not f.art.SetTexCoord then return end
  parent.pcClassCrest=f
  f.art:SetAllPoints()
  f:SetScript('OnShow',restart)
 end
 local width=dial and 232 or 182
 if f.span~=width then
  f.span=width;f:ClearAllPoints()
  f:SetSize(width,width*110/190)
  f:SetPoint('CENTER',parent,'TOP',0,dial and 10 or 30)
 end
 if f.style~=s or f.mode~=mode then
  if f.style~=s then f.art:SetTexture(s.file) end
  f.cell=nil;f.style=s;f.mode=mode;f.once=mode=='Subtle';f.duration=s.seconds
  restart(f)
 end
 if not f:IsShown() then f:Show() end
end
