"""After a confirmed auction block, keep ordinary focus and buttons native."""
from pathlib import Path

t=Path(__file__).resolve().parent
src=t/'test-quantity.py'
exec(compile(src.read_text(encoding='utf8').split('def dictate(')[0],str(src),'exec'))
fixture=(t/'test-quantity-step.py').read_text(encoding='utf8').split('lua.execute("""',1)[1].split('nav.currentButton=other;frame()')[0]
lua.execute(fixture+"""
local start=#sent
function display:IsVisible() return true end
function AuctionHouseFrame:IsVisible() return true end
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
P.db.lastBlockedContext='other'
event('AUCTION_HOUSE_SHOW');nav.currentButton=b;frame()
assert(bindings.PAD1 and not P:ManualAuctionInput())
event('AUCTION_HOUSE_CLOSED')
P.db.lastBlockedContext='auction exit'
event('AUCTION_HOUSE_SHOW')
assert(P:ManualAuctionInput())
local original=b.text
local calls=0
function nav:GetCurrentButton() calls=calls+1;return b end
for i=1,10 do
 o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',false);focus=b;frame(.04)
 o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',true);frame(.04)
 assert(not bindings.PAD1 and not bindings.PADDUP and not bindings.PADDDOWN and not bindings.PAD2)
 assert(not b.keys.OnKeyDown and not b.keys.OnEditFocusLost)
end
assert(calls==0 and b.text==original)
focus=nil;PadChat_Toggle();assert(P.open and P.model.numeric)
P:Act('suggest');assert(P:GetText()=='2' and b.text=='1')
P:ApplySearchField();assert(b.text=='2' and events==1 and not P.open)
event('AUCTION_HOUSE_CLOSED')
o.scripts.OnEvent(o,'ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
assert(P.db.lastBlockedAuctionMode=='manual editor switched',P.db.lastBlockedAuctionMode)
assert(#sent==start)
""")
src=t/'test-auction-navigation.py'
body=src.read_text(encoding='utf8').split("exec(compile((src.parent/")[0]
body=body.replace("visit('SHOW')\nP:Open();","""P.db.lastBlockedContext='auction open'
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
visit('SHOW')
assert(P:ManualAuctionInput())
b:SetFocus();P:PollOpeningChord(.05)
assert(not b.keys.OnKeyDown and not b.keys.OnEditFocusLost)
focus=nil
P:Open();""")
assert 'assert(P:ManualAuctionInput())' in body
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS passive mouse and pad isolation, explicit editing, navigation, no chat, no transaction')
