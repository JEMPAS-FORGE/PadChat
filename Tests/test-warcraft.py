from pathlib import Path
from PIL import Image
test=Path(__file__).with_name('test-options-experience.py')
art=test.parent.parent/'PadChat'/'WarcraftTrim.tga'
with Image.open(art) as image:
 assert image.size==(1024,1024) and image.mode=='RGBA'
 assert image.getpixel((36,114))[3]<100
 image.load()
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute(r"""
local F=getmetatable(CreateFrame('Frame')).__index
local count=0
function F:SetTexCoord(l,r,t,b)
 assert(self.texture=='Interface\\AddOns\\PadChat\\WarcraftTrim')
 assert(l>=0 and r<=1 and l<r and t>=0 and b<=1 and t<b)
 count=count+1
end
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
assert(P:AppearanceSettings().theme=='Warcraft')
P:Open();P:SetText('Stay here')
assert(P.frame.pcTrim.pcDesign=='frame' and P.frame.pcPaper.pcDesign=='paper')
local b=P.keys[2][1]
P.model.row=2;P.model.col=1;P:Refresh()
assert(b.pcTrim.pcDesign=='k60Gold' and P.keys[5][5].pcTrim.pcDesign=='k160Red')
assert(P.keys[5][3].pcTrim.pcDesign=='k242Idle' and not P.keys[5][6]:IsShown())
local tex=b.pcTrim
local n=count
for i=1,20 do P:Refresh() end
assert(count==n and b.pcTrim==tex)
P:Act('right')
assert(b.pcTrim.pcDesign=='k60Idle' and P.keys[2][2].pcTrim.pcDesign=='k60Gold')
P:Wheel();assert(P.toolHub.pcTrim:IsShown() and P.toolButtons[1].pcTrim.pcDesign=='k160Gold')
P:QuickMenu();assert(P.toolButtons[1].pcTrim.pcDesign=='k364Gold')
P:CloseTools()
function P:InviteRoster() return {{key='a',name='Amber'},{key='b',name='River'}} end
P:ChooseInvite()
local f=P.partyPicker
assert(f.pcBanner:IsShown() and f.rows[1].pcTrim.pcDesign=='k736Gold')
P:Act('down');assert(f.rows[2].pcTrim.pcDesign=='k736Gold' and f.rows[1].pcTrim.pcDesign=='k736Idle')
P:Act('close');P:ShowOptions()
assert(not P:UXDirty())
local frame=P.optionsFrame.pcTrim
for _,theme in ipairs({'Dark','Classic','Contrast','Warcraft'}) do
 P.pendingAppearance.theme=theme;P:UXRefresh()
 local on=theme=='Warcraft'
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
P:OptionsAction('down');P:OptionsAction('activate');assert(P.pendingAppearance.theme=='Classic' and not frame:IsShown())
P.themeChoice.scripts.OnClick();P:OptionsAction('up');P:OptionsAction('activate')
assert(not P:UXDirty() and frame:IsShown())
P:UXClose()
for _,theme in ipairs({'Classic','Dark','Contrast','Warcraft'}) do
 P:Close();P.db.appearance={theme=theme};P:Open()
 assert(P:AppearanceSettings().theme==theme and P.frame.pcTrim:IsShown()==(theme=='Warcraft'))
 assert(tex:IsShown()==(theme=='Warcraft'))
end
assert(P:GetText()=='Stay here' and reloads==0 and #sent==0)
""")
print('Warcraft trim, atlas bounds, control focus, picker, wheel, dialog, reuse, saved themes and draft passed.')
