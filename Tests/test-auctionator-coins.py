"""Run the Auctionator sale fixture with separate real-world money box paths."""
from pathlib import Path
src=Path(__file__).with_name('test-auctionator-selling.py')
old=src.read_text(encoding='utf-8')
marker="o.scripts.OnEvent(o,'AUCTION_HOUSE_CLOSED')"
assert old.count(marker)==1
extra="""
local gold,silver,copper=qty('0'),qty('1'),qty('80')
local money={GoldBox=gold,SilverBox=silver,CopperBox=copper,IsVisible=show}
sale.Price={MoneyInput=money,IsVisible=show}
sale.itemInfo.isCommodity=true
P.nativeIsolation=true
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={bindingActive=true}
local function choose(box,unit,value)
 SmartNavigation.currentButton=box
 PadChat_Toggle()
 assert(P.open and P.model.numeric and P.searchField.box==box and P.searchField.number.money==unit,unit)
 assert(P.searchField.number.max==(unit=='Gold' and 9999999 or 99))
 P:SetText(value);P:Refresh()
 if unit=='Copper' then
  local msg=P.preview.text:gsub('|T.-UI%-(%a+)Icon:.-|t','%1')
  assert(msg:find('Each  1Silver 25Copper',1,true) and msg:find('Total before fees  17Silver 50Copper',1,true),msg)
 end
 P:ApplySearchField()
 assert(not P.open and box.text==value and b.text=='14' and posts==0,unit)
end
local preview=P:SaleTotalPreview(P:NumberField(b),'10')
assert(preview and preview:gsub('|T.-UI%-(%a+)Icon:.-|t','%1'):find('Total before fees  18Silver',1,true),tostring(preview))
assert(not P:SaleTotalPreview(P:NumberField(b),'90'))
choose(copper,'Copper','25')
choose(silver,'Silver','99')
choose(gold,'Gold','2')
assert(gold.text=='2' and silver.text=='99' and copper.text=='25')
local n=P:NumberField(copper)
assert(not P:WriteNumber(n,'100') and copper.text=='25')
silver.text='92'
assert(not P:WriteNumber(n,'8') and copper.text=='25')
n=P:NumberField(copper);b.text='12';assert(not P:WriteNumber(n,'5'))
money.hideCopper=true;SmartNavigation.currentButton=copper
assert(not P:NumberField(copper) and not P:AuctionShortcut())
money.hideCopper=nil
sale.BidPrice={MoneyInput={SilverBox=qty('3'),IsVisible=show},IsVisible=show}
assert(not P:NumberField(sale.BidPrice.MoneyInput.SilverBox))
sale.itemInfo.isCommodity=false;assert(P:NumberField(sale.BidPrice.MoneyInput.SilverBox))
n=P:NumberField(gold);sale.itemInfo={count=25,itemID=8,location={}}
assert(not P:WriteNumber(n,'8') and gold.text=='2')
"""
exec(compile(old.replace(marker,extra+marker),str(src),'exec'),{'__file__':str(src)})
print('PASS active Buyout box, bounds, other coins, quantity and item swap guards')


