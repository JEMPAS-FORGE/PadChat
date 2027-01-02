"""Verify all class atlases, effect modes and the actual settings picker offline."""
from pathlib import Path
from PIL import Image
source=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(source)}
exec(source.read_text(encoding='utf8').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
names=l.eval("table.concat(P.classOrder,',')").split(',')
assert len(set(names))==13
for key in names:
    with Image.open(source.parents[1]/'PadChat'/('Class'+key+'.tga')) as atlas:
        assert atlas.size==(2048,1024) and atlas.mode=='RGBA'
        poses=set()
        for n in range(72):
            x,y=n%8*192,n//8*112
            tile=atlas.crop((x+1,y+1,x+191,y+111))
            assert tile.getchannel('A').getextrema()==(0,255), (key,n)
            poses.add(tile.tobytes())
        assert len(poses)>25, (key,len(poses))
        assert atlas.getpixel((1540,4))[3]==0 and atlas.getpixel((1748,212))[3]>100
        if key=='Paladin':
            # Check the real atlas alongside the Lua palette. The crest and
            # thin gilded rim stay warm, but never put brass behind the text.
            skin=l.globals().P.classStyles[key]
            def luminance(rgb):
                c=[v/255 for v in rgb]
                return sum(m*(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4)
                           for v,m in zip(c,(.2126,.7152,.0722)))
            light=luminance([255*skin.ink[i] for i in range(1,4)])
            dark=luminance([14,33,61])
            assert skin.color[1]>skin.color[2]>skin.color[3]
            for tint in (skin.ink,skin.palette[1],skin.palette[2],skin.palette[3]):
                assert tint[1]<tint[2]<tint[3]
            for x,y in [(1748,122),(1748,212),(1700,739),(1750,860),(1750,923),
                        (2002,290),(1993,31),(1993,85)]:
                r,g,b,a=atlas.getpixel((x,y))
                assert r<g<b and a==255, (x,y,r,g,b,a)
                assert (light+.05)/(luminance((r,g,b))+.05)>=4.5
            for width in (60,100,160,242):
                tile=l.globals().P.classTiles['k'+str(width)+'Gold']
                for row in range(11,40):
                    r,g,b,a=atlas.getpixel((tile[1]+width//2,tile[2]+row))
                    assert a==255 and r>165 and r>2*g and g>b
                    assert (light+.05)/(luminance((r,g,b))+.05)>=4.5
            assert len(list(skin.tiles.keys()))==8
            for name,tile in skin.tiles.items():
                x,y,w,h=(tile[i] for i in range(1,5))
                assert x>=1536 and x+w<=2048 and y+h<=1024
                for u in (w//4,w//2,3*w//4):
                    for v in range(h//4,3*h//4):
                        r,g,b,a=atlas.getpixel((x+u,y+v))
                        assert a==255 and min(r,g,b)>205, (name,u,v)
                        assert (luminance([r,g,b])+.05)/(dark+.05)>9, name
        for name,tile in l.globals().P.classTiles.items():
            x,y,w,h=(tile[i] for i in range(1,5))
            assert x>=1536 and x+w<=2048 and y>=0 and y+h<=1024, name
            assert atlas.crop((x,y,x+w,y+h)).getbbox(), (key,name)
l.execute(r"""
local F=getmetatable(CreateFrame('Frame')).__index
function F:SetTexCoord(u,v,y,z)
 assert(u>=0 and v<=1 and u<v and y>=0 and y<z and z<=1)
 self.uv={u,v,y,z}
end
function F:GetFont() return 'test-font',16,self.flags or 'OUTLINE' end
function F:SetFont(file,size,flags) self.flags=flags end
function F:SetTextColor(r,g,b) self.ink={r,g,b} end
function F:SetShadowOffset(x,y) self.shadow=x end
function F:SetShadowColor() end
function F:SetVertexColor(r,g,b) self.tint={r,g,b} end
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('keep draft')
local notice=CreateFrame('Frame')
local existing=P.db.bindings
for i,name in ipairs(P.classOrder) do
 local s=P.classStyles[name]
 local before=P.db.appearance.theme
 P:ShowOptions();P:UXSetPage('Appearance');P.themeChoice.scripts.OnClick()
 P:OptionsAction(i==1 and 'right' or 'down')
 assert(P.uxPicker.selected==i+6 and P.uxPicker.entries[i+6].label==s.label)
 assert(P.uxModalFrame.pcTrim.texture==s.file and P.db.appearance.theme==before)
 P:OptionsAction('activate')
 assert(P.pendingAppearance.theme==name and P.db.appearance.theme==before)
 P.voiceSave.scripts.OnClick();P:UXClose()
 assert(P.db.voiceStyleWire=='PCS1;'..name..';Full' and P.db.appearance.theme==name)
 assert(P:GetText()=='keep draft' and reloads==0 and P.db.bindings==existing)
 P:Open()
 assert(P.frame.pcTrim.texture==s.file and P.keys[2][1].pcTrim.texture==s.file)
 for _,tile in ipairs(P.frame.pcBorderTiles) do assert(tile.texture==s.file and tile:IsShown()) end
 P:NoticeSkin(notice,'whisper',16)
 for _,tile in ipairs(notice.noticeSkin.parts) do assert(tile.texture==s.file) end
 assert(notice.pcNotice.texture==s.file)
 if name=='Paladin' then
  P:ShowOptions();P:UXSetPage('Basics');P:UXFocus(P.uxTabBasics)
  assert(P.quickBind.pcPearl and P.quickSetup.pcPearl and P.quickSize.pcPearl)
  assert(P.uxTabBasics.pcTrim.pcDesign=='k160Gold')
  P:UXFocus(P.quickSize)
  assert(not P.quickSize.pcPearl and P.quickSize.pcCapL.pcDesign=='capLGold')
  P:UXClose();P:Open()
  local options={theme=name}
  for _,button in ipairs({P.quickBind,P.keys[2][1],P.quickGuide,P.voiceSave}) do
   P:PaintKey(button,false,false,options)
   assert(button.pcTrim.pcDesign:find('Pearl') and button.text.flags=='' and button.text.ink[1]<.1)
   if button==P.quickBind then
    assert(button.pcCapL.pcDesign=='capLPearl' and button.pcCapR.pcDesign=='capRPearl')
    assert(button.pcIcon.tint[1]<.3)
   end
   P:PaintKey(button,true,false,options)
   assert(button.pcTrim.pcDesign:find('Gold') and button.text.flags=='OUTLINE' and button.text.shadow==1)
   assert(button.text.ink[1]==1)
   P:PaintKey(button,false,false,options)
   assert(button.text.flags=='' and button.text.shadow==0)
   P:PaintKey(button,false,false,{theme='Warcraft'})
   assert(button.text.flags=='OUTLINE' and button.text.ink[1]>.8 and not button.pcPearl)
   if button==P.quickBind then assert(button.pcIcon.tint[1]==1) end
   P:PaintKey(button,false,false,options)
  end
  local space=P.keys[5][3]
  P:PaintKey(space,false,false,options);assert(not space.pcPearl)
  P:PaintKey(P.quickBind,false,true,options);assert(not P.quickBind.pcPearl)
 end
 local crest=P.frame.pcClassCrest
 assert(crest.style==s and crest.art.texture==s.file and crest:IsShown())
 assert(crest.span==182 and not crest.join)
 P:ClassCrest(P.frame,name,'Full',true)
 assert(crest.span==232 and not crest.join and crest.art.texture==s.file)
 P:ClassCrest(P.frame,name,'Full')
 assert(crest.span==182 and not crest.join and crest.art.texture==s.file)
 crest.scripts.OnShow(crest)
 for n=0,70 do
  if n>0 then crest.scripts.OnUpdate(crest,s.seconds/71) else crest.scripts.OnUpdate(crest,s.seconds/142) end
  assert(crest.cell==n and crest.art.uv[1]==(192*(n%8)+1)/2048)
 end
 crest.scripts.OnUpdate(crest,s.seconds/71);assert(crest.cell==0)
 P:ClassCrest(P.frame,name,'Subtle')
 crest.scripts.OnUpdate(crest,s.seconds+.1)
 assert(crest.cell==71 and not crest.scripts.OnUpdate)
 P:ClassCrest(P.frame,name,'Off')
 assert(crest.cell==71 and not crest.scripts.OnUpdate)
 P:ClassCrest(P.frame,name,'Full')
 assert(crest.cell==0 and crest.scripts.OnUpdate)
end
P.db.appearance.theme='Warcraft';P:SyncTheme();P:PlaceKeyboard()
assert(not P.frame.pcClassCrest:IsShown())
P:NoticeSkin(notice,'whisper',16)
assert(not notice.pcNotice:IsShown() and notice.noticeSkin.parts[1].texture:find('NoticeArt'))
P:ShowOptions();P:UXSetPage('Appearance');P.themeChoice.scripts.OnClick()
P.uxNextPage.scripts.OnClick()
assert(P.uxPicker.selected==7 and P.uxModalFrame.pcClassCrest:IsShown())
P:OptionsAction('close')
assert(not P:UXDirty() and not P.optionsFrame.pcClassCrest:IsShown())
""")
print('13 class themes, atlas cells, picker, effects, restoration and draft preservation passed')
