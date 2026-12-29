"""Only edit Auctionator's single visible Selling quantity, never trigger a transaction."""
from pathlib import Path
src=Path(__file__).with_name('test-quantity.py')
exec(compile(src.read_text(encoding='utf8').split('def dictate(')[0],str(src),'exec'))
lua.execute("""
P:Close();focus=nil;combat=false
local o=P.openBindingOwner
o.scripts.OnEvent(o,'AUCTION_HOUSE_SHOW')
local function show() return true end
AuctionHouseFrame={IsVisible=show}
local b=qty('4')
local item={count=25,itemID=8,location={}}
local available=20
local posts=0
local function deny() posts=posts+1;error('transaction') end
local sale={IsVisible=show,Quantity={InputBox=b},itemInfo=item,PostItem=deny,MultisellProgress={IsVisible=show}}
AuctionatorSellingFrame={IsVisible=show,SaleItemFrame=sale,ConfirmDropDown={IsVisible=show}}
C_Item={GetItemID=function() return 8 end,DoesItemExist=show}
C_AuctionHouse.GetAvailablePostCount=function() return available end
C_AuctionHouse.PostItem=deny;C_AuctionHouse.PostCommodity=deny
PadChat_Toggle();assert(P.model.numeric and P.searchField.number.max==20)
P:Act('symbols');assert(P:GetText()=='14' and b.text=='4')
P:ApplySearchField();assert(b.text=='14')
PadChat_Toggle();P:Act('symbols');assert(P:GetText()=='20')
available=15;P:ApplySearchField();assert(b.text=='14');P:Close()
PadChat_Toggle();P:Act('shift');sale.itemInfo={count=25,itemID=8,location={}}
P:ApplySearchField();assert(b.text=='14' and not P.open)
PadChat_Toggle();P:Act('shift');AuctionatorDialog1={IsVisible=show}
P:Act('select');assert(b.text=='14' and not P.open)
AuctionatorDialog1=nil;AuctionHouseMultisellProgressFrame={IsVisible=show}
assert(not P:NumberField(b));AuctionHouseMultisellProgressFrame=nil
AuctionatorSellingFrame.ConfirmDropDown.commoditiesPurchaseOngoing=true
assert(not P:NumberField(b));AuctionatorSellingFrame.ConfirmDropDown.commoditiesPurchaseOngoing=false
b.protected=true;assert(not P:NumberField(b));b.protected=false
assert(not P:NumberField(qty('10')))
o.scripts.OnEvent(o,'AUCTION_HOUSE_CLOSED')
assert(not P:NumberField(b) and posts==0)
""")
print('PASS Selling quantity guard, availability changes, confirmation, item replacement and closed panel')
