"""Exercise both branches of the new dial using the extracted release addon."""
from pathlib import Path
from PIL import Image
test=Path(__file__).with_name('test-options-experience.py')
base=test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
with Image.open(test.parents[1]/'PadChat'/'ChannelDial.tga') as im:
 assert im.size==(1024,512) and im.mode=='RGBA'
 im.verify()
for mode in ('atlas','fallback','missing','reduced'):
 env={'__file__':str(test)}
 exec(base,env)
 l=env['l']
 l.globals().mode=mode
 l.execute(r"""
 local F=getmetatable(CreateFrame('Frame')).__index
 function F:SetTexCoord(u,v,t,b) assert(u>=0 and v<=1 and t>=0 and b<=1 and u<v and t<b) end
 function F:SetRotation(a) self.angle=a end
 function F:SetAlpha(a) self.alpha=a end
 function F:SetAtlas(n) self.atlas=n end
 if mode~='fallback' then
  C_Texture={GetAtlasInfo=function(n)
   if n=='gamepad-radial-menu-wheelbg' then return {width=450,height=450} end
   if mode~='missing' and n=='gamepad-radial-menu-selected' then return {width=180,height=130} end
  end}
 end
 function GetCVarBool(n) return mode=='reduced' end
 P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
 P:Open();P:SetText('saved draft');P:Wheel()
 local r=P.channelDial
 local function tick(n) if r.scripts.OnUpdate then r.scripts.OnUpdate(r,n) end end
 assert(r and r:IsShown() and r.index==1 and not P.preview:IsShown() and not P.sendButton:IsShown())
 assert((r.native or false)==(mode=='atlas' or mode=='reduced'))
 if r.native then assert(r.ring.atlas=='gamepad-radial-menu-wheelbg' and r.hot.atlas=='gamepad-radial-menu-selected')
 else assert(r.ring.texture=='Interface\\AddOns\\PadChat\\ChannelDial') end
 if mode=='reduced' then assert(not r.scripts.OnUpdate and r.scale==1)
 else
  assert(r.scale<1 and r.scripts.OnUpdate)
  tick(.05);assert(r.scale>.92 and r.scale<1 and r.buttons[1].badge.w>44)
 end
 local hit=r.buttons[1].point
 P:ToolStick(1,1);assert(r.index==2 and r.target:GetText()=='Party')
 P:ToolStick(0,0);assert(r.index==2 and P.tool.wheel and P:GetText()=='saved draft')
 P:ToolStick(1,0);assert(r.index==3 and r.buttons[2].badge.w==37)
 tick(.5);assert(r.scale==1 and not r.last:IsShown() and not r.scripts.OnUpdate and hit==r.buttons[1].point)
 local names={'Say','Party','Guild','Raid','Trade','Whisper','Battle.net','Recent'}
 for i=1,8 do
  local z=(i-1)*math.pi/4
  P:ToolStick(math.sin(z),math.cos(z))
  assert(r.index==i and r.target:GetText()==names[i] and r.buttons[i].caption:GetText()==names[i])
  assert(math.abs(r.hot.angle-(math.pi-z))<.0001)
  assert(math.abs(r.hot.point[2]-r.distance*math.sin(z))<.01 and math.abs(r.hot.point[3]-r.distance*math.cos(z))<.01)
  tick(.2);assert(not r.scripts.OnUpdate)
  P:DrawTools();assert(not r.scripts.OnUpdate)
 end
 P:Act('right');assert(r.index==1);P:Act('left');assert(r.index==8)
 r.buttons[7].scripts.OnEnter(r.buttons[7]);assert(r.index==7)
 P:Act('close');assert(not r:IsShown() and not r.scripts.OnUpdate and P.preview:IsShown() and P.frame.pcPaper:IsShown())
 P:QuickMenu();P:Wheel();assert(not P.toolHeader:IsShown() and not P.toolButtons[1]:IsShown())
 P:QuickMenu();assert(not r:IsShown() and P.preview:IsShown() and P.toolButtons[1]:IsShown())
 P:CloseTools();P:Wheel()
 r.buttons[1].scripts.OnClick(r.buttons[1]);assert(not P.tool and not r:IsShown() and P:GetText()=='saved draft')
 local n=#widgets
 for i=1,15 do P:Wheel();P:Act('right');P:Act('close') end
 assert(n==#widgets and not r.scripts.OnUpdate)
 P:Wheel();P:Close();assert(not r.session and not r.scripts.OnUpdate)
 P:Open();assert(P.preview:IsShown() and P:GetText()=='saved draft' and #sent==0 and reloads==0)
 """)
 print(mode, 'PASS directions, snap, stop, reuse, mouse, D-pad, draft and explicit confirm')
