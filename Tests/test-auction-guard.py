"""Reproduce old quantity overrides on top of native modals and synchronous blocks."""
from pathlib import Path
import runpy
t=Path(__file__).resolve().parent
lua=runpy.run_path(str(t/'test-quantity.py'))['lua']
fixture=(t/'test-quantity-step.py').read_text(encoding='utf8').split('lua.execute("""',1)[1].split('nav.currentButton=other;frame()')[0]
lua.execute(fixture+"""
nav.currentButton=b
function showPanel() return {IsShown=function() return true end,IsVisible=function() return true end} end
function keysClear()
 return not bindings.PAD1 and not bindings.PAD2 and not bindings.PADDUP and not bindings.PADDDOWN
end
function testPanel(parent,key)
 frame();cross();assert(P:AdjustingNumber()==b)
 local before=b.text
 parent[key]=showPanel()
 tap('PADDUP');frame(.7)
 local ok=keysClear() and b.text==before
 parent[key]=nil
 P:EndNumberAdjust()
 return ok
end
problems={}
function expect(label,ok) if not ok then table.insert(problems,label) end end
frame();cross();local pre=b.text
o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',false)
frame();frame()
expect('mouse releases numeric controls',keysClear() and b.text==pre)
o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',true)
frame();expect('pad reacquires only entry',bindings.PAD1 and not bindings.PADDUP)
P:EndNumberAdjust()
expect('buy confirmation',testPanel(AuctionHouseFrame,'BuyDialog'))
expect('posting overlay',testPanel(AuctionHouseFrame,'DialogOverlay'))
expect('game menu',testPanel(_G,'GameMenuFrame'))
expect('static popup',testPanel(_G,'StaticPopup1'))
frame();cross()
local before=b.text;user.PADDUP='CLICK OtherAddon:LeftButton';frame()
expect('new collision releases adjuster',keysClear() and b.text==before)
user.PADDUP=nil;P:EndNumberAdjust()
frame();cross();local previous=P:NumberField(b);event('AUCTION_HOUSE_CLOSED')
expect('close releases keys',keysClear())
frame();expect('old selection after close',keysClear())
event('AUCTION_HOUSE_SHOW');P:EndNumberAdjust()
expect('no replay across auction visits',not P:CurrentNumberField(previous))
AuctionHouseFrame.IsShown=function() return true end
AuctionHouseFrame.IsVisible=AuctionHouseFrame.IsShown
nav.currentButton=qty('10')
frame();expect('unrelated numeric field left alone',keysClear())
P:EndNumberAdjust();nav.currentButton=b;frame()
local assign=SetOverrideBindingClick
local failures=0
function SetOverrideBindingClick(owner,priority,key,name,button)
 if key=='PAD2' and name=='PadChatNumberPAD2' then
  failures=failures+1
  o.scripts.OnEvent(o,'ADDON_ACTION_BLOCKED','PadChat','SetOverrideBindingClick()')
  return
 end
 assign(owner,priority,key,name,button)
end
local ok=pcall(cross);frame()
expect('no crash or bindings after block',ok and failures==1 and keysClear() and not P:AdjustingNumber())
expect('blocked function survives UI reload',P.db.lastBlockedAction=='SetOverrideBindingClick()')
P:InitDB()
expect('diagnostic persisted',P.db.lastBlockedAction=='SetOverrideBindingClick()')
P.db.lastBlockedAction='|Hplayer:example|h'
P:InitDB();expect('invalid saved text discarded',not P.db.lastBlockedAction)
""")
errors=lua.eval("table.concat(problems,', ')")
assert not errors,errors
print('PASS native panels, unrelated fields, close, rejected overrides and saved action name')
