"""Native directional routes using pinned Forever Lua and mock widgets. No in-game calls."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
root=Path(__file__).resolve().parent.parent
src=root/'API/Forever-Utility.lua'
game=root/'API/Forever-SmartNavigation.lua'
lua=LuaRuntime()
lua.execute("""
writes=0
function import()
 return {RegisterKey=function() end,SetSecureValue=function(_,f,key,v)
  assert(not combat and not restricted and not f.protected and not f.forbidden)
  assert(type(v)~='function' and key:match('^smartNavigationOverride%-'))
  f[key]=v;writes=writes+1
 end}
end
function InCombatLockdown() return combat end
C_RestrictedActions={IsAddOnRestrictionActive=function() return restricted end}
Enum={AddOnRestrictionType={Combat=4}}
GamepadMode={FrameControlsManager={isUIFocused=true}}
P={db={},StudioModal=function() return modal end,TradeActive=function() return trade end}
SmartNavigationMixin={activeInfo={}}
function EnsureIsSecure() return true end
function issecure() return true end
function securecallfunction(fn) return fn() end
function CreateVector2D(x,y) return {x=x,y=y,Normalize=function(self)return self end,GetLength=function()return 1 end} end
function SmartNavigationMixin:SelectButton(b) self.currentButton=b end
function SmartNavigationMixin:GetButtonInfoInDirection() error('Unexpected geometric fallback') end
""")
lua.execute(src.read_text(encoding='utf8'))
s=game.read_text(encoding='utf8')
for start,end in [('IsButtonValid','GetButtonInfoInDirection'),('Navigate','ClearNavigationInput')]:
 lua.execute(s[s.index('function SmartNavigationMixin:'+start+'('):s.index('function SmartNavigationMixin:'+end+'(')])
s=(root/'PadChat/Events.lua').read_text(encoding='utf8')
lua.execute(s[s.index('local updateNavigation'):s.index('P.openBindingOwner=owner')]+'\nstep=updateNavigation')
lua.execute("""
local function button(x,y)
 return {x=x,y=y,GetParent=function() end, IsRectValid=function()return true end,
 IsEnabled=function(self)return not self.disabled end,IsVisible=function(self)return not self.hidden end,
 IsForbidden=function(self)return self.forbidden end,IsProtected=function(self)return self.protected end,
 IsObjectType=function() return true end,GetSize=function()return 20,20 end,
 GetCenter=function(self)return self.x+10,self.y+10 end,GetScaledRect=function(self)return self.x,self.y,20,20 end}
end
local function panel(x)
 local box=button(x,5)
 box.GetFrames=function(self)return self.rows end
 box.GetScaledRect=function(self)return self.x,self.y,160,101 end
 box.rows={button(x,40),button(x,80),button(x,60),button(x,120)}
 local p=button(x,5);p.ScrollBox=box;return p,box.rows
end
local a=button(0,0)
AuctionHouseFrame=a
a.SearchBar=button(0,0)
local bar=a.SearchBar
bar.FavoritesSearchButton=button(0,120);bar.SearchBox=button(200,120);bar.FilterButton=button(400,120);bar.SearchButton=button(460,120)
a.BuyTab=button(0,0);a.SellTab=button(60,0);a.AuctionsTab=button(120,0)
local cat,cs=panel(0);a.CategoriesList=cat
local items,rs=panel(200);a.BrowseResultsFrame=button(0,0);a.BrowseResultsFrame.ItemList=items
local function tick() step(.2);assert(not P.navFault) end
local function expect(f,d,b)
 local sn=SmartNavigationMixin;sn.currentButton=f;sn:Navigate(SMART_NAV_INPUT_DIRECTION[d]);assert(sn.currentButton==b)
end
local left='smartNavigationOverride-left'
local right='smartNavigationOverride-right'
local down='smartNavigationOverride-down'
local external=function() error('Foreign callback executed') end
bar.FilterButton[left]=external
combat=true;tick();combat=false;restricted=true;tick();restricted=false
assert(writes==0)
tick();assert(writes==0)
rs[2].y=120;rs[4].y=80;tick()
rs[3].hidden=true;tick()
rs[3].hidden=false;rs[3].protected=true;tick()
bar.SearchBox[right]=external
modal=true;tick();modal=false;tick()
trade=true;tick();trade=false;tick()
assert(writes==0 and bar.FilterButton[left]==external and bar.SearchBox[right]==external)
P.auctionOpen=true
a.hidden=true;tick()
assert(writes==0)
P.auctionOpen=nil
MailFrame=button(0,0);SendMailNameEditBox=button(0,100);SendMailSubjectEditBox=button(0,60)
MerchantFrame=button(0,0);MerchantItem1ItemButton=button(0,60);MerchantItem2ItemButton=button(60,60)
ContainerFrameCombinedBags=button(0,0)
local slots={button(0,20),button(40,60),button(0,60),button(40,20)}
ContainerFrameCombinedBags.Items=slots
tick()
expect(slots[3],'RIGHT',slots[2]);expect(slots[3],'DOWN',slots[1])
expect(SendMailNameEditBox,'DOWN',SendMailSubjectEditBox)
expect(MerchantItem1ItemButton,'RIGHT',MerchantItem2ItemButton)
P.db.nativeNavOff=true;tick();assert(not slots[3][right] and not MerchantItem1ItemButton[right])
P.db.nativeNavOff=false;tick();GamepadMode.FrameControlsManager.isUIFocused=false;tick();assert(not SendMailNameEditBox[down])
""")
print('PASS pinned Forever direction resolution with mock security, scroll reuse, existing routes, combat, popups, mail, merchant, bags and opt-out')
