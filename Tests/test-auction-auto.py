"""Exercise real event dispatch and Buy editor in a simulated mixed-input session."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
P:Close()
local o=P.openBindingOwner
local function event(...) o.scripts.OnEvent(o,...) end
local function frame() clock=clock+.04;o.scripts.OnUpdate(o,.04) end
P.db.marketOnClick=true
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
P.db.lastBlockedContext='auction open'
event('ADDON_LOADED','PadChat')
assert(P.nativeIsolation)
P:SetText('old draft')
visit('SHOW')
local over=b
local other=native('other')
function GetMouseFoci() return {over} end
local function down() event('GLOBAL_MOUSE_DOWN','LeftButton') end
local function up() event('GLOBAL_MOUSE_UP','LeftButton') end
local function click() down();up();frame() end
local function cancel() tap('PAD2');frame();assert(not P.open and P:GetText()=='old draft') end
assert(o.events.GLOBAL_MOUSE_DOWN and o.events.GLOBAL_MOUSE_UP)
function b:ClearFocus() error('native focus changed') end
b.text='ore';b:SetFocus();frame();frame();assert(not P.open and not b.keys.OnKeyDown)
down();frame();assert(not P.open);up();assert(not P.open);frame()
assert(P.open and P.searchField.box==b and P:GetText()=='ore');cancel()
click();P:SetText('Sungrass');P:ApplySearchField();frame()
assert(not P.open and b.text=='Sungrass' and focus==b)
over=other;click();assert(not P.open)
over=b;down();over=other;up();frame();assert(not P.open)
over=b;other:SetFocus();click();assert(not P.open and focus==other)
b:SetFocus();down();up();visit('CLOSED');visit('SHOW');frame();assert(not P.open)
P.db.autoSearchOff=true;click();assert(not P.open);P.db.autoSearchOff=nil
P.voiceProbeToken='test';click();assert(not P.open);P.voiceProbeToken=nil
a.BuyDialog={IsVisible=visible};click();assert(not P.open);a.BuyDialog=nil
combat=true;click();combat=false;frame();assert(not P.open)
local cross=false
local id=4
C_GamePad={GetActiveDeviceID=function()return id end}
function IsKeyDown(key) return key=='PAD1' and cross end
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={currentButton=b,GetCurrentButton=function()error('native call')end}
local function x(v) cross=v;frame() end
focus=nil;x(false);x(true);x(true);assert(not P.open)
b:SetFocus();x(false);assert(P.open and P:GetText()=='Sungrass');cancel()
focus=nil;x(false);x(true);x(false);assert(P.open and P.searchField.auction);cancel()
x(false);x(true);id=5;x(false);assert(not P.open)
x(true);SmartNavigation.currentButton=other;x(false);assert(not P.open)
x(true);x(false);assert(not P.open)
SmartNavigation.currentButton=b;x(true);a.BuyDialog={IsVisible=visible};x(false);assert(not P.open);a.BuyDialog=nil
x(true);visit('CLOSED');visit('SHOW');x(false);assert(not P.open)
x(true);event('GAME_PAD_DISCONNECTED');event('GAME_PAD_CONNECTED');x(false);assert(not P.open)
assert(#sent==initial and #deliveries==0 and attempts==0)
function issecurevariable(t,key)
 if key=='activeInfo' then return false,'PadChat' end
 return true
end
event('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
assert(P.db.controllerBlockSeen and P.db.handoffIsolated and P.db.handoffFlags=='activeInfo=self')
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS search click, Cross, no focus mutation, no automatic reopen, transfers, disconnect, isolation, block evidence')
