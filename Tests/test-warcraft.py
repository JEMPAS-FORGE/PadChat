from pathlib import Path
from PIL import Image
test=Path(__file__).with_name('test-options-experience.py')
art=test.parent.parent/'PadChat'/'WarcraftTrim.tga'
with Image.open(art) as image:
 assert image.size==(1024,1024) and image.mode=='RGBA'
 assert image.getpixel((36,114))[3]<100
 image.load()
with Image.open(art.with_name('ModernTrim.tga')) as sheet:
 assert sheet.size==(2048,2048) and sheet.mode=='RGBA'
 assert sheet.getpixel((72,228))[3]<100
 # Single ring with no outboard diamonds. The hub, mask and shine are independent.
 for i in (-1,1):
  for j in range(190,196):
   assert sheet.getpixel((1180+i*j*2,386))[3]==0
   assert sheet.getpixel((1180,386+i*j*2))[3]==0
  assert sheet.getpixel((1180+i*372,386))[0]>130
  assert sheet.getpixel((1180,386+i*372))[0]>130
 assert sheet.getpixel((1180,386))[2]>sheet.getpixel((1180,386))[0]
 assert sheet.getpixel((956,928))[0]>100 and sheet.getpixel((956,928))[2]<55
 assert sheet.getpixel((1484,856))[0]>230 and sheet.getpixel((1904,1780))[3]>240 and sheet.getpixel((1790,1740))[3]<80
 sheet.load()
def check_crest(sheet,source,offset):
 # Compare both weapons separately from the centre. Sampling the source
 # with one scale per faction catches both flattened and elongated details.
 scale,edge,tip,bottom=(1.78,20,39,32) if offset else (1.70,28,61,43)
 pivot=444+(887 if offset else 0)
 for part,columns,height in [('left',range(-tip,-edge),bottom),('shield',range(-18,18),49),('right',range(edge,tip),bottom)]:
  errors=[]
  for x in columns:
   for y in range(4,height):
    # The packer downsamples its 840-pixel work surface two to one.
    observed=sheet.getpixel((offset+211+x,602+y))
    samples=[source.getpixel((round(pivot+(2*x+i+.5)*scale),round((2*y+j-2)*scale)))
             for i in (0,1) for j in (0,1)]
    for k in range(3):
     expected=sum(p[k]*p[3] for p in samples)/(4*255)
     errors.append(abs(observed[k]*observed[3]/255-expected))
  # Allow for bicubic filtering. A squeezed crest differs by over 40.
  assert sum(errors)/len(errors)<12,(offset,part,sum(errors)/len(errors))
 # The crest ends above the north icon's highlighted bezel.
 assert sheet.getpixel((offset+211,602+51))[0]>80
 assert all(max(sheet.getpixel((offset+211,602+dy))[:3])<60 for dy in range(58,62))

with Image.open(art.with_name('KeyboardArt.tga')) as sheet, Image.open(art.parents[1]/'Packaging'/'FactionArt'/'Wheels.png') as source:
 assert sheet.size==(2048,2048) and sheet.mode=='RGBA'
 for x in (0,1024):
  assert sheet.getpixel((x+30,1729))[3]>245
  assert sheet.getpixel((x+857,1172))[3]>160
  assert sheet.getpixel((x+211,812))[3]>245 and sheet.getpixel((x+2,605))[3]<10
  assert sheet.getpixel((x+455,631))[3]>245 and sheet.getpixel((x+564,820))[3]>150
  assert len({sheet.getpixel((x+680,631+i*60)) for i in range(3)})==3
  # Only the leather between the hub and the outer metal is translucent.
  for radius in (92,120,150):
   assert 125<sheet.getpixel((x+211+radius,812))[3]<165
  assert sheet.getpixel((x+403,812))[3]>240 and sheet.getpixel((x+417,812))[3]<30
  check_crest(sheet,source,x)
  # Sample text areas in the idle, active and focused button artwork.
  def lum(rgb):
   return sum(k*((c/255+.055)/1.055)**2.4 for k,c in zip((.2126,.7152,.0722),rgb))
  for offset,width in ((425,60),(491,100),(597,160),(763,242)):
   for state in range(3):
    for u in range(12,width-11,4):
     for y in range(618,646,4):
      bg=sheet.getpixel((x+offset+u,y+60*state))
      assert (lum((255,222,122))+.05)/(lum(bg)+.05)>4.5,(x,offset,state,u,y,bg)
    if state==2:
     edge=sheet.getpixel((x+offset+width//2,606+60*state+4))
     assert lum(edge)>.52
 for cx in (60,176,292):
  assert sheet.getpixel((cx,1084))[3]==0 and sheet.getpixel((cx+49,1084))[3]>240
 assert len({sheet.getpixel((x+u,v)) for x in (0,1024) for u,v in ((455,631),(30,1729))})==4
with Image.open(art.with_name('NoticeArt.tga')) as sheet:
 assert sheet.size==(512,512) and sheet.mode=='RGBA'
 for x in (0,256):
  for y in (0,128):
   assert sheet.getpixel((x+3,y+3))[3]==0
   assert sheet.getpixel((x+128,y+64))[3]>235
 for i in range(6):
  x,y=i%4*128,256+i//4*128
  assert sheet.getpixel((x+3,y+3))[3]==0 and sheet.getpixel((x+64,y+64))[3]>240
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute(r"""
assert(P.defaultTheme=='Warcraft')
assert(table.concat(P.themeChoices,',')=='Warcraft,Modern,Horde,Alliance,Dark,Contrast,DeathKnight,DemonHunter,Druid,Evoker,Hunter,Mage,Monk,Paladin,Priest,Rogue,Shaman,Warlock,Warrior')
for _,theme in ipairs({'Classic','Unknown',false,'Warcraft','Modern','Horde','Alliance','Dark','Contrast'}) do
 local expected=(theme=='Classic' or theme=='Unknown' or not theme) and 'Warcraft' or theme
 PadChatDB={appearance={theme=theme,effects='Subtle',opacity=.80,keyboardSize=1.15,anchor='RIGHT'},
  voiceStyleWire='PCS1;Classic;Full',draft='Keep this message'}
 for login=1,2 do
  P:InitDB()
  local a=P.db.appearance
  assert(a.theme==expected and P:AppearanceSettings().theme==expected)
  assert(P.db.voiceStyleWire=='PCS1;'..expected..';Subtle')
  assert(a.opacity==.80 and a.keyboardSize==1.15 and a.anchor=='RIGHT' and P:GetText()=='Keep this message')
 end
end
PadChatDB=nil
""")
l.execute(r"""
local F=getmetatable(CreateFrame('Frame')).__index
local wow,modern='Interface\\AddOns\\PadChat\\WarcraftTrim','Interface\\AddOns\\PadChat\\ModernTrim'
local keyboard='Interface\\AddOns\\PadChat\\KeyboardArt'
local count,notice=0,0
local setPoint=F.SetPoint
function F:SetPoint(where,...)
 if where=='TOPLEFT' then self.topLeft={where,...}
 elseif where=='BOTTOMRIGHT' then self.bottomRight={where,...} end
 return setPoint(self,where,...)
end
local function checkFrame(frame,themed)
 assert((frame.pcFramed~=nil)==themed)
 local tiles=frame.pcBorderTiles
 if not themed then
  for _,tile in ipairs(tiles or {}) do assert(not tile:IsShown()) end
  return
 end
 assert(#tiles==16)
 for _,height in ipairs({540,550,636,692,788}) do
  local function xy(point)
   local anchor=point[3]
   local x=anchor:find('LEFT') and 0 or anchor:find('RIGHT') and 780 or 390
   return x+point[4],(anchor:find('TOP') and 0 or height)-point[5]
  end
  local flags,rails,crests,area=0,0,0,0
  for _,tile in ipairs(tiles) do
   assert(tile:IsShown() and tile.texture==keyboard)
   local l,t=xy(tile.topLeft)
   local r,b=xy(tile.bottomRight)
   assert(l>=-28 and t>=-62 and r<=808 and b<=height+15 and r>l and b>t)
   local w,h=r-l,b-t
   area=area+w*h
   local ratio=(tile.uv[2]-tile.uv[1])/(tile.uv[4]-tile.uv[3])
   if tile.topLeft[3]=='TOP' and tile.bottomRight[3]=='TOP' then
    assert(math.abs(w/h-ratio)<.02 and t==-62 and h==76)
    crests=crests+1
   elseif w==51 and t==14 then
    assert(h==61 and math.abs(w/h-ratio)<.01)
    flags=flags+1
   elseif t==75 then
    assert(w==30 and b==height-70)
    rails=rails+1
   end
  end
  assert(crests==1 and flags==2 and rails==2)
  assert(area==836*(76+30)+102*(61+55)+60*(height-145))
 end
end
function F:CreateAnimationGroup()
 local group={plays=0}
 function group:CreateAnimation(kind)
  local anim={}
  for _,key in ipairs({'SetOffset','SetDuration','SetOrder','SetFromAlpha','SetToAlpha'}) do
   anim[key]=function(a,v) a[key..'Value']=v end
  end
  self[kind]=anim
  return anim
 end
 function group:Play() self.playing=true;self.plays=self.plays+1 end
 function group:IsPlaying() return self.playing end
 function group:SetLooping(mode) self.loop=mode end
 function group:Stop() self.playing=false;if self.OnStop then self.OnStop() end end
 function group:SetScript(key,fn) self[key]=fn end
 return group
end
function F:SetVertexColor(r,g,b,a) self.tintAlpha=a end
function F:SetTexCoord(l,r,t,b)
 assert(l>=0 and r<=1 and l<r and t>=0 and b<=1 and t<b)
 if self.texture=='Interface\\AddOns\\PadChat\\NoticeArt' then
  assert(P.tool and P.tool.items.chatWheel)
  notice=notice+1;return
 end
 assert(self.texture==wow or self.texture==modern or self.texture==keyboard)
  self.uv={l,r,t,b}
 count=count+1
end
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
assert(P:AppearanceSettings().theme=='Warcraft' and P.db.appearance.theme=='Warcraft')
assert(P.db.voiceStyleWire=='PCS1;Warcraft;Full')
P:Open();P:SetText('Stay here')
assert(P.frame.pcTrim.pcDesign=='frame' and P.frame.pcPaper.pcDesign=='paper')
local b=P.keys[2][1]
P.model.row=2;P.model.col=1;P:Refresh()
assert(b.pcTrim.pcDesign=='k60Gold' and P.keys[5][5].pcTrim.pcDesign=='k160Red')
assert(P.keys[5][3].pcTrim.pcDesign=='k242Idle' and not P.keys[5][6]:IsShown())
local tex=b.pcTrim
assert(tex.texture==keyboard and b.pcHover:IsShown() and P:Motion()=='Full')
assert(b.pcSweep and b.pcLight:IsShown() and b.pcSweep.Translation.SetOffsetValue>0)
local face=b.pcKeyFace
assert(face:IsShown() and face.shade>=.4 and b.pcHover.tintAlpha<=.32)
assert(face.topLeft[2]==6 and face.bottomRight[2]==-6)
assert(b.pcLight.h<=10 and b.pcLight.w+b.pcSweep.Translation.SetOffsetValue<=b.w)
local sweeps=b.pcSweep.plays
local n=count
for i=1,20 do P:Refresh() end
assert(count==n and b.pcTrim==tex and b.pcSweep.plays==sweeps)
P:Act('right')
assert(not b.pcLight:IsShown() and not face:IsShown())
-- Recycled suggestion buttons can shrink or change skins mid-glint.
do
 local a={theme='Modern',effects='Full'}
 b:SetSize(210,49);P:PaintKey(b,true,false,a)
 local group=b.pcSweep;local n=group.plays
 assert(b.pcLight:IsShown() and b.pcKeyFace==face and not face:IsShown())
 assert(b.pcGlint:IsShown() and b.pcGlint.texture==modern and b.pcTrim.texture==modern)
 b:SetSize(58,49);P:PaintKey(b,true,false,a)
 assert(not b.pcLight:IsShown() and group.plays==n)
 P:PaintKey(b,false,true,a);assert(not face:IsShown() and not b.pcGlint:IsShown() and b.pcTrim.pcDesign=='k60Red')
 for _,theme in ipairs({'Horde','Alliance','Dark','Contrast'}) do
  P:PaintKey(b,true,false,{theme=theme})
  assert(not face:IsShown())
  if theme=='Horde' or theme=='Alliance' then assert(b.pcHover.tintAlpha==.67) end
 end
 P:Refresh()
 assert(not face:IsShown() and b.pcHover.tintAlpha<=.32)
end
assert(b.pcTrim.pcDesign=='k60Idle' and P.keys[2][2].pcTrim.pcDesign=='k60Gold')
P:Wheel();assert(P.toolHub.pcTrim:IsShown() and P.toolButtons[1].pcTrim.pcDesign=='k160Gold')
local lists=P.toolHeader.chatLists
assert(#lists==4 and notice==4*9 and not P.toolPage:IsShown())
for _,b in ipairs(lists) do assert(b:IsShown()) end
assert(lists[3].text.text:find('Keyboard') and lists[4].text.text:find('Recipe Plans'))
P:Act('left');assert(notice==4*9 and P.toolTarget.text=='Reply')
P:QuickMenu();assert(P.toolButtons[1].pcTrim.pcDesign=='k364Gold')
for _,b in ipairs(lists) do assert(not b:IsShown()) end
assert(P.toolPage:IsShown())
P:CloseTools()
function P:InviteRoster() return {{key='a',name='Amber'},{key='b',name='River'}} end
P:ChooseInvite()
local f=P.partyPicker
assert(f.pcBanner:IsShown() and f.rows[1].pcTrim.pcDesign=='k736Gold')
P:Act('down');assert(f.rows[2].pcTrim.pcDesign=='k736Gold' and f.rows[1].pcTrim.pcDesign=='k736Idle')
P:Act('close');P:ShowOptions()
assert(not P:UXDirty())
local frame=P.optionsFrame.pcTrim
for _,theme in ipairs({'Dark','Contrast','Modern','Warcraft'}) do
 P.pendingAppearance.theme=theme;P:UXRefresh()
 local on=theme=='Warcraft' or theme=='Modern'
 if on then assert(frame.texture==(theme=='Modern' and modern or wow)) end
 assert(P.optionsFrame.pcTrim==frame and frame:IsShown()==on)
 for _,page in ipairs({'Voice','Help','Controls','Appearance'}) do
  P:UXSetPage(page)
  for _,button in ipairs(P.uxControls) do
   P:UXFocus(button)
   if on then assert(button.pcTrim.pcDesign:find('Gold')) else assert(not button.pcTrim or not button.pcTrim:IsShown()) end
  end
 end
end
P.themeChoice.scripts.OnClick()
assert(P.uxModalFrame.pcTrim:IsShown() and P.uxPicker.entries[1].value=='Warcraft')
assert(#P.uxPicker.entries==19 and P.uxPicker.entries[1].label:find('Default'))
assert(P.uxPicker.entries[2].value=='Modern')
P:OptionsAction('down')
assert(P.pendingAppearance.theme=='Warcraft' and P.uxModalFrame.pcTrim.texture==modern and not P:UXDirty())
P:OptionsAction('close');assert(not P:UXDirty() and frame.texture==wow)
P.themeChoice.scripts.OnClick()
local nextTheme=P.uxModal.controls[2]
nextTheme.scripts.OnEnter(nextTheme)
assert(P.uxModalFrame.pcTrim.texture==modern and P.uxModalFrame.pcBanner:IsShown())
P:OptionsAction('activate');assert(P.pendingAppearance.theme=='Modern' and frame:IsShown() and frame.texture==modern)
assert(P:UXDirty() and P:AppearanceSettings().theme=='Warcraft')
for _,theme in ipairs({'Horde','Alliance','Dark','Contrast'}) do
 P.themeChoice.scripts.OnClick();P:OptionsAction('down');P:OptionsAction('activate')
 assert(P.pendingAppearance.theme==theme and frame:IsShown()==(theme=='Horde' or theme=='Alliance'))
end
for i=1,5 do P.themeChoice.scripts.OnClick();P:OptionsAction('up');P:OptionsAction('activate') end
assert(not P:UXDirty() and frame:IsShown())
P.pendingAppearance.theme='Horde';P:UXRefresh();P.appearanceReset.scripts.OnClick()
assert(P.pendingAppearance.theme=='Warcraft' and not P:UXDirty())
local function checkPlainKeys()
 for _,row in ipairs(P.keys) do for _,key in ipairs(row) do
  if key:IsShown() then
   assert(not key.pcLeft and not key.pcRight and not key.pcGlyph and not key.pcIndented)
   local pt=key.text.point
   assert(pt and pt[1]=='CENTER' and (pt[2] or 0)==0 and (pt[3] or 0)==0)
   assert(key.text.w==key.w-6)
  end
 end end
end
local originalWire,oldBindings=P.db.voiceSettingsWire,P.db.bindings
for i,theme in ipairs({'Horde','Alliance','Modern','Warcraft'}) do
 P:UXSetPage('Appearance');P.themeChoice.scripts.OnClick()
 local option=P.uxModal.controls[({3,4,2,1})[i]]
 option.scripts.OnEnter(option);P:OptionsAction('activate')
 assert(P.voiceSave.text:GetText()=='Save')
 if i%2==1 then P.voiceSave.scripts.OnClick();P:UXClose()
 else P:UXClose();P.uxModal.index=1;P:OptionsAction('activate') end
 assert(not P.optionsFrame:IsShown() and not (P.reloadPrompt and P.reloadPrompt:IsShown()))
 assert(P.db.appearance.theme==theme and P.db.voiceStyleWire=='PCS1;'..theme..';Full')
 assert(P.db.voiceSettingsWire==originalWire and P.db.bindings==oldBindings)
 P:Open()
 assert(P.frame.pcTrim.texture==(i<=2 and keyboard or i==3 and modern or wow))
 assert(P.frame.pcArms:IsShown()==(i<=2) and P.frame.pcLogo:IsShown()==(i>2))
 checkFrame(P.frame,i<=2)
 checkFrame(P.optionsFrame,i<=2)
 local function shown(t) return t and t:IsShown() or false end
 checkPlainKeys()
 assert(P.keys[2][1].pcTrim.texture==(i==3 and modern or keyboard))
 assert(shown(P.frame.pcShimmer)==(theme=='Modern'))
 if theme=='Modern' then
  assert(P.frame.pcShimmer.pcDesign=='gleam')
  assert(P.keys[1][1].pcTrim.pcDesign=='shortcut')
  if P.frame.HookScript then
   assert(P.frame.pcDrift and P.frame.pcDrift.loop=='REPEAT')
   P:PlaceKeyboard();local plays=P.frame.pcDrift.plays
   P:PlaceKeyboard();assert(P.frame.pcDrift.plays==plays and P.frame.pcDrift:IsPlaying())
  end
 end
 assert((P.keys[2][1].pcTrim.uv[1]>=.5)==(theme=='Alliance'))
 assert(P:GetText()=='Stay here' and #sent==0 and reloads==0)
 P:Close();P:ShowOptions()
end
P:UXClose()
for _,theme in ipairs({'Dark','Contrast','Modern','Warcraft'}) do
 P:Close();P.db.appearance={theme=theme};P:Open()
 checkPlainKeys()
 local on=theme=='Warcraft' or theme=='Modern'
 assert(P:AppearanceSettings().theme==theme and P.frame.pcTrim:IsShown()==on)
 assert(tex:IsShown()==on)
 if on then
  assert(tex.texture==(theme=='Modern' and modern or keyboard))
  assert(P.frame.pcBanner:IsShown()==(theme=='Modern'))
  local n=b.pcSweep.plays
  for _,motion in ipairs({'Subtle','Off','Full'}) do
   P.db.appearance.effects=motion
   P:PlaceKeyboard()
   assert((P.frame.pcShimmer:IsShown() and true or false)==(motion=='Full' and theme=='Modern'))
   P:PaintKey(b,false,false);P:PaintKey(b,true,false)
   assert(b.pcSweep.plays==n+(motion=='Full' and 1 or 0))
  end
  b.pcSweep.OnFinished();assert(not b.pcLight:IsShown())
 end
end
local f=CreateFrame('Frame');f:Hide()
P:StackNotice(f,'message',245,32)
assert(f.pcEntrance.plays==1)
P:StackNotice(f,'message',245,32);assert(f.pcEntrance.plays==1)
f:Hide();P.db.appearance.effects='Off';P:StackNotice(f,'message',245,32);assert(f.pcEntrance.plays==1)
assert(P:GetText()=='Stay here' and reloads==0 and #sent==0)
""")
print('Warcraft trim, atlas bounds, control focus, picker, wheel, dialog, reuse, saved themes and draft passed.')
