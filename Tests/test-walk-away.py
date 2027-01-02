"""No WoW actions. Simulate panel lifetime and gamepad input loss."""
from pathlib import Path
src=Path(__file__).with_name('test-review.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for source in (local,):')[0],env)
lua=env['load_addon'](env['local'])
lua.execute("""
local o=P.openBindingOwner
local function fire(ev,...)o.scripts.OnEvent(o,ev,...)end
local function tick(n)clock=clock+(n or .1);o.scripts.OnUpdate(o,n or .1)end
local function panel()
 return {shown=true,IsVisible=function(f)return f.shown and not f.invisible end,IsShown=function(f)return f.shown end}
end
local function zero()return 0 end
function PickupPlayerMoney()error('unexpected pickup')end
function UnitGUID(k)return k=='NPC' and 'Trade-1' or 'Self-1'end
function GetCursorInfo()end
GetCursorMoney=zero;GetPlayerTradeMoney=zero
function GetMoney()return 9999 end
TradeFrame=panel()
local mapped={buttons={false,false}}
C_GamePad=C_GamePad or {}
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
C_GamePad.GetActiveDeviceID=function()return 4 end
C_GamePad.GetDeviceMappedState=function()return mapped end
C_GamePad.ButtonBindingToIndex=function(k)return ({PADBACK=0,PADLTRIGGER=1})[k]end
fire('TRADE_SHOW');tick()
assert(P.coinBatch and not P.coinBatch.pad)
mapped.buttons={true,true};tick();assert(P.coinBatch.pad)
local f=P.coinPanel
local function pad(k) f.scripts.OnGamePadButtonDown(f,k);f.scripts.OnGamePadButtonUp(f,k) end
pad('PADDUP');pad('PAD1');assert(P.coinBatch.review==100)
f.scripts.OnGamePadButtonDown(f,'PAD1');fire('PLAYER_STARTED_MOVING');f.scripts.OnGamePadButtonUp(f,'PAD1')
assert(not f:IsShown() and not P.coinBatch and not f:IsGamePadButtonEnabled())
TradeFrame.shown=false;tick();tick(.5);assert(not P.tradeOpen and not P:TradeActive())
fire('PLAYER_STOPPED_MOVING');TradeFrame.shown=true;fire('TRADE_SHOW');tick();assert(P.coinBatch and not P.coinBatch.pad)
TradeFrame.invisible=true;tick();tick(2);assert(P.tradeOpen)
TradeFrame.invisible=nil;TradeFrame.shown=false;tick();TradeFrame.shown=true;tick(1);assert(P.tradeOpen)
fire('TRADE_CLOSED');TradeFrame=nil;tick()
BankFrame=panel();fire('BANKFRAME_OPENED');tick()
P.bankPickup={deadline=clock+2};P.bankPressed={}
fire('PLAYER_STARTED_MOVING');assert(not P.bankPickup and not P.bankPressed)
BankFrame.shown=false;tick();tick(.6);assert(not P.bankOpen and not P.bankBound)
fire('PLAYER_STOPPED_MOVING');BankFrame=nil
MailFrame=panel();fire('MAIL_SHOW');tick();assert(P.mailOpen)
MailFrame.invisible=true;tick(.6);assert(P.mailOpen)
MailFrame.shown=false;tick();tick(.6);assert(not P.mailOpen);MailFrame=nil
ContainerFrameCombinedBags=panel();tick(.3);assert(P.sawPlayerBags)
ContainerFrameCombinedBags.shown=false;tick(.3);assert(not P.sawPlayerBags and P.checkCrossAt)
ContainerFrameCombinedBags=nil;tick(.4)
ProfessionsFrame=panel();fire('TRADE_SKILL_SHOW');tick()
ProfessionsFrame.shown=false;tick();tick(.5);assert(not P.professionOpen and not P.bookDue)
ProfessionsFrame.shown=true;fire('TRADE_SKILL_SHOW');tick()
fire('ADDON_ACTION_BLOCKED','Grudgekeeper','SetPreferredGamepadInteractTarget()')
tick(.05);assert(P.controllerHandoff and not P.tvActionFailed)
fire('TRADE_SKILL_CLOSE');tick(1);assert(not P.professionOpen)
ProfessionsFrame=nil
AuctionHouseFrame=panel();Enum=Enum or {};Enum.PlayerInteractionType={Auctioneer=9}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function(k)assert(k==9);return false end}
fire('AUCTION_HOUSE_SHOW');tick();fire('PLAYER_STARTED_MOVING')
AuctionHouseFrame.shown=false;tick(.3);tick(1);fire('PLAYER_STOPPED_MOVING')
assert(not P.auctionOpen and not P.panelMoving and #sent==0)
""")
print("PASS trade chord, held accept, walk away, re-entry, Alt-Z, personal bank, crafting, controller block, AH")
