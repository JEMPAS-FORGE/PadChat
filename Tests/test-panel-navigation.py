"""Exercise deliberate exits, passive clicks and abrupt exits without a game client."""
from pathlib import Path
src=Path(__file__).with_name('test-recipe-profit.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('\ncases={')[0],env)
setup=env['setup']+"""
local target
local bag={GetParent=function() return UIParent end}
local auctionRow={GetParent=function() return a end}
function GetMouseFoci() return {target} end
function b:GetParent() return a end
function IsResting() return false end
local function clickOn(node,key)
 target=node
 event('GLOBAL_MOUSE_DOWN',key or 'LeftButton')
 event('GLOBAL_MOUSE_UP',key or 'LeftButton')
end
local function tick()
 clock=clock+.05
 o.scripts.OnUpdate(o,.05)
 if P.open then P.frame.scripts.OnUpdate(P.frame,.05) end
end
local function closeButton()
 P.closeButton.scripts.OnClick(P.closeButton,'LeftButton')
end
local function verifyWheel(title)
 assert(P.open and P.tool and P.tool.auctionWheel and P.tool.items[P.tool.index].label==title)
 hit('PAD2')
 assert(not P.open and not P.browseKeys and P:GetText()=='old draft')
end
local function world()
 visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2
 P:Open();assert(P.open and not P.searchField)
end
"""
cases={
 'close from selected recipe':"""openRecipes();hit('PADDDOWN');hit('PADDRIGHT');closeButton();verifyWheel('Recipes')""",
 'back from nested wheel':"""openRecipes();hit('PAD2');verifyWheel('Recipes')""",
 'title with controller':"""openRecipes();P.topKey='close';hit('PAD1');verifyWheel('Recipes')""",
 'toggle shortcut':"""openRecipes();PadChat_Toggle();verifyWheel('Recipes')""",
 'shopping list':"""openRecipes();P:ShoppingList(false);assert(P.tool.auction=='ahList');closeButton();verifyWheel('Recipes')""",
 'preserve local plan':"""local t=openRecipes();hit('PADFORWARD');assert(t.book.edit)
 hit('PADDUP');closeButton();verifyWheel('Recipes');assert(not next(t.book.state.plan))""",
 'bag and buy clicks':"""local t=openRecipes();hit('PADDDOWN');local row=t.book.row
 for _,node in ipairs({auctionRow,bag,UIParent}) do
  edge('PAD1','Down');clickOn(node,'RightButton');edge('PAD1','Up');event('BAG_UPDATE_DELAYED');tick()
  assert(P.open and P.tool==t and t.book.row==row and not t.book.right and not P.yieldAuctionField)
 end
 event('PLAYER_STARTED_MOVING');tick();assert(P.tool==t)
 event('PLAYER_REGEN_DISABLED');assert(not P.open and not P.browseKeys)""",
 'focus moves to bags':"""local t=openRecipes();hit('PADDDOWN');local row=t.book.row
 clickOn(bag);local mgr={isUIFocused=true,focusedFrame=bag}
 GamepadMode={FrameControlsManager=mgr}
 tick();assert(t.waitingForBuy and P.tool==t and not P:SearchFieldReady())
 hit('PAD1');hit('PADFORWARD');assert(P.tool==t and not t.book.right and not t.book.edit)
 clickOn(auctionRow);edge('PAD1','Down');mgr.focusedFrame=a;tick();edge('PAD1','Up')
 assert(P.tool==t and t.book.row==row and not t.book.right and not t.waitingForBuy and P:SearchFieldReady())
 hit('PAD2');verifyWheel('Recipes')""",
 'mouse releases controller owner':"""local mgr={isUIFocused=true,focusedFrame=a}
 GamepadMode={FrameControlsManager=mgr}
 local t=openRecipes();assert(P.searchField.panel==a)
 clickOn(bag);mgr.isUIFocused=false;mgr.focusedFrame=nil
 event('GAME_PAD_ACTIVE_CHANGED',false);tick();tick()
 assert(t==P.tool and P:SearchFieldReady() and not t.waitingForBuy)
 closeButton();verifyWheel('Recipes')""",
 'stable panel then unprompted owner change':"""openRecipes();clickOn(bag);tick();clock=clock+2
 GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=bag}}
 tick();assert(not P.open)""",
 'actual lockdown outdoors':"""world();P:Wheel();P:WorldShoppingList()
 combat=true;event('PLAYER_REGEN_DISABLED')
 assert(not P.open and not P.tool and not P.frame:IsShown())
 combat=false;event('PLAYER_REGEN_ENABLED');assert(not P.open)""",
 'rest flag unavailable':"""world();function IsResting() error('Unavailable') end
 event('PLAYER_STARTED_MOVING');assert(not P.open)""",
 'foreign native edit':"""openRecipes();clickOn(bag);focus=native('other');tick()
 assert(not P.open and focus:GetText()=='other')""",
 'real buy change':"""openRecipes();clickOn(auctionRow);a.displayMode=86;tick();assert(not P.open)""",
 'confirmation wins':"""openRecipes();clickOn(auctionRow);StaticPopup1={IsVisible=visible};tick();assert(not P.open)""",
 'departure wins':"""openRecipes();clickOn(bag);visit('CLOSED');assert(not P.open)""",
 'rest area':"""world();function IsResting() return true end
 P:Wheel();clickOn(bag);event('PLAYER_STARTED_MOVING');assert(P.open and P.tool.wheel)
 event('PLAYER_REGEN_DISABLED');assert(not P.open and not P.tool)""",
 'outdoors motion':"""world();P:Wheel();P:WorldShoppingList();assert(P.tool.items.planTitle)
 event('PLAYER_STARTED_MOVING');assert(not P.open and P:GetText()=='old draft')""",
 'outdoors click':"""world();clickOn(P.frame);assert(P.open);P:Wheel()
 clickOn({GetParent=function() return P.frame end});assert(P.tool.wheel)
 WorldFrame={};clickOn(WorldFrame);assert(not P.open and not P.tool)""",
 'world plan exit':"""world();P:WorldShoppingList();closeButton();assert(P.open and P.tool.items.chatWheel)
 P:Act('close');assert(not P.open)""",
}
for service in ('bankOpen','vendorOpen','mailOpen'):
 cases[service]=f"""world();P.{service}=true;clickOn(bag);assert(P.open)
 event('PLAYER_STARTED_MOVING');assert(P.open);event('PLAYER_REGEN_DISABLED');assert(not P.open)"""
for name,case in cases.items():
 script=setup+case+'\nassert(#queries==0 and not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed panel exit',name)
  raise
print('PASS',len(cases),'panel exit and focus scenarios')

