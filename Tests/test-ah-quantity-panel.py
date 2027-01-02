"""Focus a commodity quantity with the native mouse and edit in the private controller panel."""
from pathlib import Path
src=Path(__file__).with_name('test-quantity.py')
exec(compile(src.read_text(encoding='utf8').split('def dictate(')[0],str(src),'exec'))
lua.execute("""
P:Close();focus=nil;combat=false
local o=P.openBindingOwner
function display:IsVisible() return true end
function AuctionHouseFrame:IsVisible() return true end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
P.nativeIsolation=true
local function event(evt) o.scripts.OnEvent(o,evt) end
event('AUCTION_HOUSE_SHOW')
b:SetFocus()
function b:ClearFocus() error('forced focus loss') end
local count=events
-- Controller searches leave mouse-focused Buy fields under WoW's control.
-- Starting a fresh visit directly in WoW preserves the original editor.
P.marketSearchActive=true
PadChat_Toggle()
assert(not P.open and not P:NumberField(b) and focus==b and events==count)
P.nativeIsolation=false
InputUtil={IsGamepadUIEnabled=function() return true end}
PadChat_Toggle()
assert(not P.open and not P:NumberField(b) and focus==b and events==count)
P.nativeIsolation=true
event('AUCTION_HOUSE_CLOSED');event('AUCTION_HOUSE_SHOW')
assert(not P.marketSearchActive)
b:SetFocus()
PadChat_Toggle()
assert(P.searchField and P.searchField.number.buy and P.browseKeys and focus==b)
local function hit(k)
 local s=P.browseInput
 s.scripts.OnGamePadButtonDown(s,k);s.scripts.OnGamePadButtonUp(s,k)
end
hit('PADRSHOULDER');assert(P:GetText()=='6' and events==count)
hit('PADFORWARD')
assert(b.text=='6' and events==count+1 and not P.open and focus==b)
PadChat_Toggle();hit('PADLSHOULDER')
AuctionHouseFrame.BuyDialog={IsVisible=function()return true end}
hit('PADFORWARD');assert(b.text=='6' and events==count+1)
AuctionHouseFrame.BuyDialog=nil;P:Close()
local controls={isUIFocused=true,focusedFrame=AuctionHouseFrame}
GamepadMode={FrameControlsManager=controls}
function b:GetParent()return AuctionHouseFrame end
PadChat_Toggle();assert(P.searchField.number.panel==AuctionHouseFrame)
hit('PADRSHOULDER')
local close=P.Close
P.Close=function(self)close(self);controls.isUIFocused=false end
hit('PADFORWARD');P.Close=close
assert(not P.open and events==count+1 and b.text=='6')
controls.isUIFocused=true;controls.focusedFrame={}
PadChat_Toggle();assert(not P.open and focus==b and b.text=='6')
controls.focusedFrame=AuctionHouseFrame
PadChat_Toggle();assert(P.searchField.number);hit('PADRSHOULDER')
controls.focusedFrame={};hit('PADFORWARD')
assert(not P.open and events==count+1 and b.text=='6')
controls.focusedFrame=AuctionHouseFrame
PadChat_Toggle();hit('PADRSHOULDER');event('AUCTION_HOUSE_CLOSED')
assert(not P.open and not P.browseKeys and b.text=='6' and events==count+1 and #sent==sentBefore)
""")
print('PASS focused Buy quantity, isolated controls, native prices, confirmation and exit')
