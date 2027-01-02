"""Player purse only, simulated user input and trade lifecycle."""
from pathlib import Path
src=Path(__file__).with_name('test-review.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for source in (local,):')[0],env)
lua=env['load_addon'](env['local'])
lua.execute("""
local o=P.openBindingOwner
local function fire(ev,...)o.scripts.OnEvent(o,ev,...)end
local function tick()clock=clock+.1;o.scripts.OnUpdate(o,.1)end
local guid,offer,cursor,funds,shown='trade1',0,0,200000,true
function UnitGUID(unit)if unit=='NPC' then return guid end end
function GetMoney()return funds end
function GetCursorInfo()if cursor>0 then return 'money',cursor end end
function GetCursorMoney()return cursor end
function GetPlayerTradeMoney()return offer end
local calls=0
function PickupPlayerMoney(n)assert(not combat and cursor==0 and offer==0 and n>0 and n<=funds);cursor=n;calls=calls+1 end
local function forbidden()error('forbidden')end
TradePlayerInputMoneyFrame=setmetatable({},{__index=forbidden})
C_TradeInfo={SetTradeMoney=forbidden,AddTradeMoney=forbidden}
AcceptTrade=forbidden;ClickTradeButton=forbidden
TradeFrame={IsVisible=function()return shown end,IsShown=function()return shown end}
local function enter()
 fire('TRADE_CLOSED');cursor=0;offer=0;funds=200000;shown=true;combat=false
 fire('TRADE_SHOW');tick()
 assert(P.coinBatch and P.coinBatch.unit==2 and not P.coinBatch.pad and not P.open)
end
enter()
local f=P.coinPanel
local function pad(k) f.scripts.OnGamePadButtonDown(f,k);f.scripts.OnGamePadButtonUp(f,k) end
local function mouse(i) local b=f.keys[i];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')end
local function key(k)f.scripts.OnKeyDown(f,k);f.scripts.OnKeyUp(f,k) end
P:NoteInput(true);PadChat_Toggle();assert(P.coinBatch.pad and f:IsGamePadButtonEnabled())
pad('PADRSHOULDER');pad('PADDUP');pad('PAD1')
assert(calls==0 and P.coinBatch.review==1100)
assert(f.title.text:find(P.Coins(1100),1,true))
for i,metal in ipairs({'Gold','Silver','Copper'}) do assert(f.keys[i].text.text:find('UI-'..metal..'Icon:',1,true)) end
pad('PAD1');assert(cursor==1100 and calls==1 and not f:IsShown() and not f:IsGamePadButtonEnabled())
pad('PAD1');assert(calls==1)
enter();mouse(7);mouse(7);mouse(6);mouse(8);assert(cursor==0);mouse(8);assert(cursor==2100)
enter();P:NoteInput(false);PadChat_Toggle();assert(P.coinBatch.keyboard)
key('5');key('0');key('ENTER');key('ENTER');assert(cursor==5000)
enter();mouse(1);mouse(6);mouse(3);mouse(6);mouse(8);mouse(8);assert(cursor==10001)
enter();mouse(6);mouse(8);mouse(9);assert(cursor==0 and not f:IsShown())
enter();mouse(6);mouse(8);guid='trade2';mouse(8);assert(cursor==0);tick();assert(not f:IsShown())
enter();mouse(6);mouse(8);offer=1;mouse(8);assert(cursor==0);tick();assert(not f:IsShown())
enter();mouse(6);mouse(8);funds=1;mouse(8);assert(cursor==0 and not P.coinBatch.review)
enter();mouse(6);mouse(8);shown=false;tick();assert(not f:IsShown() and cursor==0)
enter();mouse(6);mouse(8);fire('TRADE_TARGET_ITEM_CHANGED',1);mouse(8);assert(cursor==0)
enter();mouse(6);mouse(8);cursor=10;mouse(8);assert(cursor==10)
enter();mouse(6);mouse(8);fire('TRADE_CLOSED');mouse(8);assert(cursor==0 and not f:IsShown())
enter();mouse(6);mouse(8);combat=true;fire('PLAYER_REGEN_DISABLED');assert(not f:IsShown() and cursor==0)
enter();mouse(6);mouse(8);fire('GAME_PAD_DISCONNECTED');assert(not f:IsShown())
enter();P:NoteInput(true);PadChat_Toggle();pad('PAD2');assert(not f:IsShown())
enter();SecureTransferDialog={IsVisible=function()return true end};tick();assert(not f:IsShown());SecureTransferDialog=nil
assert(calls==4 and #sent==0)
-- A normal rollover keeps press order even when the releases are reversed.
local function kd(k) f.scripts.OnKeyDown(f,k) end
local function ku(k) f.scripts.OnKeyUp(f,k) end
enter();mouse(2)
kd('5');kd('5');kd('6');ku('6');ku('5')
assert(P.coinBatch[2]==56)
key('BACKSPACE');key('3');assert(P.coinBatch[2]==53)
key('TAB');key('NUMPAD8')
assert(f.balance.text:find(P.Coins(funds-5308),1,true))
key('ENTER');kd('ENTER');fire('PLAYER_MONEY');ku('ENTER')
assert(calls==4 and not P.coinBatch.review)
key('ENTER');mouse(8);assert(calls==4 and P.coinBatch.review==5308)
mouse(8);assert(calls==5 and cursor==5308)
-- Typing beyond the denomination limit cannot silently submit a prefix.
enter();mouse(2);key('9');key('9');key('9');key('9');key('TAB');key('ENTER');key('ENTER')
assert(calls==5 and P.coinBatch.unit==2 and not P.coinBatch.review)
key('2');key('ENTER');assert(P.coinBatch.review==200)
kd('ENTER');key('ESCAPE');ku('ENTER')
assert(calls==5 and P.coinBatch and not P.coinBatch.review)
for _,event in ipairs({'UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED','TRADE_TARGET_ITEM_CHANGED','TRADE_ACCEPT_UPDATE','GLOBAL_MOUSE_DOWN'}) do
 enter();P:NoteInput(true);PadChat_Toggle();pad('PADDUP');pad('PAD1')
 f.scripts.OnGamePadButtonDown(f,'PAD1')
 fire(event)
 f.scripts.OnGamePadButtonUp(f,'PAD1')
 assert(calls==5 and P.coinBatch and not P.coinBatch.review,event)
end
enter();mouse(6);mouse(8);clock=clock+45;mouse(8)
assert(calls==5 and not P.coinBatch)
enter();mouse(6);mouse(8);f:Hide();mouse(8)
assert(calls==5 and not P.coinBatch)
enter();mouse(6);mouse(8);fire('TRADE_ACCEPT_UPDATE',0,1);fire('TRADE_ACCEPT_UPDATE')
assert(not P:OpenTradeCoins(true) and calls==5)
fire('TRADE_ACCEPT_UPDATE',0,0)
assert(P:OpenTradeCoins(true) and not P.coinBatch.review and not P.coinBatch.press)
fire('TRADE_CLOSED')
assert(calls==5 and #sent==0)
""")
print('PASS trade purse editing, confirm, handoff and interruption checks')
