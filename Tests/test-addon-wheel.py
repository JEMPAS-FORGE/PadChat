"""Synthetic addon compartment + brokers + command paths. Everything remains offline."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
g={'__file__':str(src)}
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'),g)
lua=g["lua"]
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil;focus=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local n=#sent
local mt=getmetatable(P.frame)
function mt:SetRotation(a)self.angle=a end
function mt:SetTexCoord(...)self.uv={...}end
function mt:SetAlpha(a)self.alpha=a end
function IsControlKeyDown()return false end
function IsAltKeyDown()return false end
function IsShiftKeyDown()return false end
local calls={}
local function used(name,k)
 assert(not P.open)
 calls[#calls+1]=name..' '..k
end
local names={'OddJobs','WaylaidHelper','CraftServices','Hidden','Example','SomeData','PadChat'}
C_AddOns={GetNumAddOns=function()return #names end,GetAddOnInfo=function(i)
 if i==5 then return {name='Example',title='Example Addon'} end
 return names[i],names[i]
end,IsAddOnLoaded=function(name)return name~='Hidden' end,GetAddOnMetadata=function(name,k)
 if k=='IconTexture' then return '1234' end
 if k=='AddonCompartmentFunc' then return name..'_OnAddonCompartmentClick' end
end}
OddJobs_OnAddonCompartmentClick=used;CraftServices_OnAddonCompartmentClick=used
Hidden_OnAddonCompartmentClick=used;Example_OnAddonCompartmentClick=used;WaylaidHelper_OnAddonCompartmentClick=used
AddonCompartmentFrame={registeredAddons={
 {text='Extra',icon=34,func=function(frame,_,_,_,k)used('Extra',k)end},
 {text='Odd Jobs',func=function()error('duplicate')end},
 {text='Disabled',disabled=true,func=used},
 {text='Broken',func=function()error('oops')end},
}}
local obj={type='launcher',icon=42,OnClick=function(b,k)used('OneForAll',k)end}
local lib={GetButtonList=function()return {'OneForAll'} end,GetMinimapButton=function(_,k)if k=='OneForAll' then return {dataObject=obj} end end}
local big=function(_,k)used('BigWigs',k)end
LibStub={GetLibrary=function(_,k)
 if k=='LibDBIcon-1.0' then return lib end
 return {DataObjectIterator=function()return pairs({OneForAll=obj,Noise={type='data source',OnClick=used},BigWigs={type='launcher',OnClick=big}})end}
end}
SLASH_HEADHUNTER1='/hh';SlashCmdList.HEADHUNTER=function(arg)used('HeadHunter',arg)end
SLASH_Auctionator1='/auctionator';SlashCmdList.Auctionator=function(arg)used('Auctionator',arg)end
local function start()
 if P.open then P:Close() end
 P:Open();assert(P.model.rows[1][1].label=='AddOns',P.model.rows[1][1].label)
 P.model.row=1;P.model.col=1;P:Act('select')
 assert(P.tool and P.tool.addonWheel and P.channelDial.session==P.tool,'wheel')
end
local function pick(id,go)
 local count=#calls
 for page=1,P.tool.addonWheel.pages do
  for i,r in ipairs(P.tool.items) do
   if r.label==id then P.tool.index=i;if go then P:Act('select') end;return end
  end
  P:Act('suggest')
 end
 error('not found '..id)
end
P.db.appearance={theme='Alliance'}
start()
assert(P.channelDial.pcFaction=='Alliance' and P.channelDial.pcOrbit.pcDesign=='orbit')
assert(not P.channelDial.hub:IsShown() and not P.channelDial.ring:IsShown())
assert(P.channelDial.hot:IsShown() and P.channelDial.pcAura:IsShown() and P.channelDial.hot.texture:find('WheelArt'))
assert(#P.tool.addonWheel.list==10,#P.tool.addonWheel.list)
assert(P.tool.items[1].label=='Odd Jobs' and P.channelDial.buttons[1].badge.texture==1234)
assert(P.tool.addonWheel.pages==2)
local b=P.channelDial.buttons[1]
b.scripts.OnMouseDown(b,'LeftButton');P:Act('suggest');b.scripts.OnClick(b,'LeftButton')
assert(#calls==0 and P.open and P.tool.addonWheel.page==2)
P:Act('channel')
P:ToolStick(0,1);P:Act('suggest');P:ToolStick(0,0)
assert(#calls==0 and P.tool.addonWheel.page==2)
P:Act('channel');P:ToolStick(0,1);P:ToolStick(0,0)
assert(#calls==1 and calls[1]=='OddJobs LeftButton' and not P.open)
P.db.appearance.theme='Warcraft'
start();assert(P.channelDial.ring:IsShown() and P.channelDial.hub:IsShown() and P.channelDial.hot:IsShown())
assert(P.channelDial.pcOrbit.pcDesign=='rubyRim' and P.channelDial.ring.texture:find('WheelArt'))
assert(P.channelDial.pcAura:IsShown() and P.channelDial.hot:IsShown())
pick('Waylaid Helper',true);assert(calls[2]=='WaylaidHelper RightButton')
start();pick('BigWigs',true);assert(calls[3]=='BigWigs RightButton')
start();pick('OneForAll',true);assert(calls[4]=='OneForAll LeftButton')
start();pick('Extra',true);assert(calls[5]=='Extra LeftButton')
start();pick('Auctionator',true);assert(calls[6]=='Auctionator config')
start();pick('HeadHunter',true);assert(calls[7]=='HeadHunter ')
start();pick('Example Addon',true);assert(calls[8]=='Example LeftButton')
start();pick('Broken',true);assert(not P.open)
SLASH_CRAFTSERVICES1='/cs';SlashCmdList.CRAFTSERVICES=function(arg)used('CraftServices',arg)end
start();pick('Craft Services',true);assert(calls[9]=='CraftServices show')
start();P:ToolStick(0,1);P:Act('close');assert(not P.tool and P.open)
P:Wheel();P:ToolStick(0,1);P:ToolStick(0,0);assert(not P.tool and P.open and #calls==9)
start();P:ToolStick(0,1);OddJobs_OnAddonCompartmentClick=nil;P:ToolStick(0,0);assert(not P.tool and P.open)
start();P:ToolStick(0,1);P.padInactive=true;P:ToolStick(0,0);assert(P.open);P.padInactive=nil
P.auctionOpen=true;assert(not P:CanLaunchAddons());P.auctionOpen=nil
P.db.appearance.releaseWheel=false
start();P:ToolStick(1,0);P:ToolStick(0,0)
assert(P.tool.addonWheel and not P.tool.releaseWheel and P.tool.index~=1 and #calls==9)
pick('Waylaid Helper',true);assert(calls[10]=='WaylaidHelper RightButton' and #sent==n)
-- A long caption can shrink in the centre without changing its action or help.
P:Open()
local d=P.channelDial
local label='ÉtoileWWWWWWWWWWWW42'
local function measure(line) return #line.text*9 end
d.buttons[1].caption.GetUnboundedStringWidth=measure
d.target.GetUnboundedStringWidth=measure
P:AddonWheel({{label=label,id='labeltest',mode='Open'}},1)
for _,line in ipairs({d.buttons[1].caption,d.target}) do
 assert(line.text:find('^É') and line.text:find('42$') and #line.text<13)
end
assert(d.help.text:find(label,1,true) and P.tool.items[1].label==label)
P:Close()
""")
print("PASS addon wheel, icon, paging, release, launcher discovery, deduplication, stale actions, cancellation, guards")
