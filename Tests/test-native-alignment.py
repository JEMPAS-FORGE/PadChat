"""Compare actual pinned Forever directional picks before/after a simulated PadChat update."""
from pathlib import Path
base=Path(__file__).with_name("test-native-nav.py")
scope=dict(__file__=str(base))
exec(base.read_text().split('lua.execute("""\nlocal function button')[0],scope)
lua=scope['lua']
s=scope['game'].read_text()
for start,end in [('GetActiveGroup','HandlePanelClose'),('GetButtonInfoInDirection','UpdateGrid')]:
 lua.execute(s[s.index('function SmartNavigationMixin:'+start+'('):s.index('function SmartNavigationMixin:'+end+'(')])
fixture=base.read_text().split('lua.execute("""\nlocal function button')[1].split('local function panel')[0]
lua.execute("local function button"+fixture+"""
DEFAULT_DIRECTION_BUFFER=math.rad(45)
function CreateVector2D(x,y)
 return {x=x,y=y,Normalize=function(self)return self end,GetLength=function()return math.sqrt(x*x+y*y) end}
end
function Vector2D_CalculateAngleBetween(x,y,u,v)
 return math.acos((x*u+y*v)/math.sqrt(x*x+y*y))
end
P.nativeIsolation=true
SmartNavigation=SmartNavigationMixin
local nav=SmartNavigation
local function tick() step(.12);assert(not P.navFault) end
local function expect(from,key,target)
 nav.currentButton=from
 nav:Navigate(SMART_NAV_INPUT_DIRECTION[key])
 assert(nav.currentButton==target,key)
end
local function list(items)
 local g={buttons=items,scrollFrames={}}
 nav.activeInfo={buttonGroups={mainGroup=g}}
 nav.currentButton=items[1];return g
end
local function clean(b)
 for _,d in pairs(SMART_NAV_INPUT_DIRECTION) do assert(not b['smartNavigationOverride-'..d.dirKey]) end
end
for key,d in pairs(SMART_NAV_INPUT_DIRECTION) do
 local a=button(100,100)
 local straight=button(100+60*d.x,100+60*d.y)
 local diagonal=button(100+34*d.x+29*d.y,100+34*d.y+29*d.x)
 local g=list({a,straight,diagonal})
 expect(a,key,diagonal)
 local oldWrites=writes
 nav.currentButton=a;P.auctionOpen=true;tick();clean(a)
 P.auctionOpen=nil;AuctionHouseFrame=button(0,0);tick();clean(a)
 AuctionHouseFrame.hidden=true
 function GetTime() return 10 end
 P.auctionClosedAt=9.9;tick();clean(a);assert(writes==oldWrites)
 P.auctionClosedAt=9
 nav.currentButton=a;tick();expect(a,key,straight)
 local field='smartNavigationOverride-'..d.dirKey
 assert(a[field]==straight)
 step(.001);clean(a)
 nav.currentButton=a;step(.001);assert(a[field]==straight)
 local old=writes;tick();assert(writes==old)
 straight.hidden=true;tick();clean(a);straight.hidden=false
 straight.disabled=true;tick();clean(a);straight.disabled=false
 straight.protected=true;tick();clean(a);straight.protected=false
 straight.forbidden=true;tick();clean(a);straight.forbidden=false
 nav.activeInfo.useGrid=true;tick();clean(a);nav.activeInfo.useGrid=false
 nav.activeInfo.buttonGroups.focusedGroup={buttons={a,diagonal}};tick();clean(a)
 nav.activeInfo.buttonGroups.focusedGroup=nil
 a[field]=function() error('foreign callback executed') end;tick();assert(type(a[field])=='function');a[field]=nil
 P.padInactive=true;tick();clean(a);P.padInactive=false
 P.open=true;tick();clean(a);P.open=false
 P.db.nativeNavOff=true;tick();clean(a);P.db.nativeNavOff=false
 nav.bindingActive=false;tick();clean(a);nav.bindingActive=true
 combat=true;tick();clean(a);combat=false
 restricted=true;tick();clean(a);restricted=false
 trade=true;tick();clean(a);trade=false
 modal=true;tick();clean(a);modal=false
 tick();assert(a[field]==straight)
 GamepadMode.FrameControlsManager.isUIFocused=false;tick();clean(a)
 GamepadMode.FrameControlsManager.isUIFocused=true
end
-- A disabled row is not a destination and cannot obscure a valid one.
do
 local a,blocked,diag,straight=button(0,100),button(0,76),button(27,65),button(0,42)
 blocked.disabled=true
 list({a,blocked,diag,straight});tick();expect(a,'DOWN',straight)
 blocked.disabled=false;nav.currentButton=a;tick();clean(a)
end
-- A broad list row must not pull the D-pad into its adjacent column.
do
 local wide,side,below=button(0,120),button(32,60),button(0,40)
 local function rect(self)return self.x,self.y,200,30 end
 wide.GetScaledRect=rect;side.GetScaledRect=rect;below.GetScaledRect=rect
 list({wide,side,below});tick();expect(wide,'DOWN',below)
 nav.currentButton=wide;P.voiceField={};tick();clean(wide);P.voiceField=nil
 nav.currentButton=wide;P.numberInputSuspended=true;tick();clean(wide);P.numberInputSuspended=nil
end
local a,diag,aligned=button(100,100),button(65,58),button(100,29)
local g=list({a,diag})
local sc=button(100,29)
g.scrollFrames={{scrollFrame=sc,buttons={aligned}}}
tick();expect(a,'DOWN',aligned)
nav.currentButton=a;sc.y=80;tick();clean(a)
sc.y=29;tick();assert(a['smartNavigationOverride-down']==aligned)
aligned.x=330;tick();clean(a)
-- Already straight and unavailable destinations must not introduce overrides.
list({a,button(100,70),diag});tick();clean(a)
list({a,diag});tick();clean(a)
list({a,diag,button(100,20),button(100,20)});tick();clean(a)
list({a,diag,button(100,20)})
function issecurevariable()return false end
step(.2);assert(P.navFault);clean(a)
""")
print("PASS pinned Forever four-way before and after, no grid overrides, focus isolation, recycled and hidden rows, protected controls, foreign callbacks and release on error")

# Replay the exact blocked event that caused recovery, then try the Help toggle.
def inject(name,marker,insert):
 path=base.with_name(name)
 script=path.read_text(encoding="utf-8-sig")
 if insert.startswith("P.navUsed"): script=script.replace("assert(P.db.controllerBlockSeen","assert(P.db.navPausedAfterBlock and not P.db.nativeNavOff);assert(P.db.controllerBlockSeen")
 assert script.count(marker)==1
 exec(compile(script.replace(marker,insert+marker),str(path),"exec"),{"__file__":str(path)})
inject('test-auction-auto.py',"event('ADDON_ACTION_BLOCKED','PadChat'",'P.navUsed=true\n')
inject('test-auction-auto.py',"assert(P.db.controllerBlockSeen", "assert(not P.db.navPausedAfterBlock)\n")
inject('test-dpad-layout.py',"P.nativeNav.scripts.OnClick();assert(P.db.nativeNavOff", """P.nativeIsolation=true;P.db.navPausedAfterBlock=true;P:UXRefresh()
assert(P.nativeNav.text:GetText():find('Paused'))
P.nativeNav.scripts.OnClick();assert(not P.db.navPausedAfterBlock and not P.db.nativeNavOff and P.nativeIsolation)
""")

