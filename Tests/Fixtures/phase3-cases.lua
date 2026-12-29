-- Synthetic edit boxes. Never press a native action button.
local o=P.openBindingOwner
local function event(e) o.scripts.OnEvent(o,e) end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
P:Close();P.nativeIsolation=true;focus=nil
local start=#sent
local calls=0
local function forbidden() calls=calls+1;error('unexpected request') end
local function box(text,numeric)
 local x=native(text);x.numeric=numeric
 function x:IsMultiLine()return false end
 function x:ClearFocus()focus=nil end
 function x:IsSecurityDisableSetText()return self.disabledText end
 function x:GetParent() return self.parent end
 function x:GetNumber()return tonumber(self.text) end
 function x:SetNumber(v)self.text=tostring(v) end
 return x
end
local function visible()return true end
local function reset()
 P:Close();focus=nil
end
local b=box('',false)
local ah={SearchBar={SearchBox=b,StartSearch=forbidden},BrowseResultsFrame={IsVisible=visible},IsVisible=visible,displayMode={}}
AuctionHouseFrame=ah
C_AuctionHouse={SendBrowseQuery=forbidden,StartCommoditiesPurchase=forbidden,PostItem=forbidden,PostCommodity=forbidden}
event('AUCTION_HOUSE_SHOW')
P:SetText('keep')
local result={}
local function edit(tag,field,draft,mutate)
 reset()
 local old=field.text
 P:Open(field,true)
 if P.searchField then
  P:SetText(draft)
  if mutate then mutate() end
  P:ApplySearchField()
 end
 result[tag]=field.text~=old
 reset()
 field.text=old
end
edit('ordinarySearch',b,'ore')
local filter=box('1',true)
filter.parent=ah.SearchBar
ah.SearchBar.FilterButton={MinLevel=filter,IsVisible=visible}
focus=filter
P:Open(nil,true)
result.filterHijack=not not P.open
reset()
edit('filterFocus',b,'ore',function() focus=filter end)
local mgr,nav=GamepadMode,SmartNavigation
GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=ah}}
SmartNavigation={bindingActive=true,activeInfo={frame=ah}}
b.parent=ah
edit('otherPanel',b,'ore',function() GamepadMode.FrameControlsManager.focusedFrame={} end)
b.parent=nil
GamepadMode,SmartNavigation=mgr,nav
edit('focusTransfer',b,'ore',function() focus=box('new',false) end)
local close=P.Close
local function duringClose(fun)
 P.Close=function(self,...)
  P.Close=close
  close(self,...)
  fun()
 end
end
edit('closeLock',b,'ore',function() duringClose(function() b.disabledText=true end) end)
b.disabledText=false
edit('closeSwap',b,'ore',function() duringClose(function() ah.displayMode={} end) end)
P:Open(b,true)
assert(P.searchField)
P:SetText('ore')
reset()
result.cancel=b.text~=''
b.disabledText=true
edit('lockedAtOpen',b,'ore')
b.disabledText=false
b.parent={EditBox=b,secureReferenceStr='restricted'}
edit('secureParent',b,'ore')
b.parent=nil
edit('lockAfterOpen',b,'ore',function() b.disabledText=true end)
b.disabledText=false
edit('protectAfterOpen',b,'ore',function() b.protected=true end)
b.protected=false
edit('modalOnApply',b,'ore',function() ah.BuyDialog={IsVisible=visible} end)
ah.BuyDialog=nil
edit('visitReuse',b,'ore',function()event('AUCTION_HOUSE_CLOSED');event('AUCTION_HOUSE_SHOW') end)
edit('sameBoxDifferentMode',b,'ore',function() ah.displayMode={} end)
ah.BrowseResultsFrame.IsVisible=function()return false end
edit('detailSearch',b,'ore')
local clear=b.ClearFocus
result.forcedDetailBlur=false
b.ClearFocus=function(self)result.forcedDetailBlur=true;clear(self) end
focus=b
P:Open(b,true)
assert(P.searchField)
P:SetText('ore')
P:ApplySearchField()
assert(b.text=='ore')
reset()
b.ClearFocus=clear;b.text=''
edit('detailLock',b,'ore',function() b.disabledText=true end)
b.disabledText=false
local location={slot=1}
local itemID,guid=7,'first'
C_Item={DoesItemExist=visible,GetItemID=function()return itemID end,GetItemGUID=function()return guid end}
local price=box('3',true)
local qty=box('1',true)
local callbacks=0
local function changed()callbacks=callbacks+1 end
function qty:GetInputChangedCallback()return changed end
local quantity={InputBox=qty,SetQuantity=function(_,v) qty:SetNumber(v) end}
local sale={QuantityInput=quantity,IsVisible=visible,GetItem=function()return location end,GetMaxQuantity=function()return 10 end,
 PriceInput={MoneyInputFrame={IsVisible=visible,SilverBox=price}}}
ah.ItemSellFrame=sale
edit('normalPrice',price,'12')
edit('closePriceSwap',price,'12',function() duringClose(function() guid='replacement' end) end)
edit('priceMode',price,'12',function() ah.displayMode={} end)
edit('priceSwap',price,'12',function() itemID=itemID+1;guid='second' end)
edit('priceSameIDNewStack',price,'12',function() guid='third' end)
edit('normalQuantity',qty,'2')
assert(callbacks==1)
edit('quantityMode',qty,'2',function() ah.displayMode={} end)
edit('quantitySameIDNewStack',qty,'2',function() guid='another' end)
edit('quantitySwap',qty,'2',function() itemID=itemID+1;guid='fourth' end)
edit('loweredLimit',qty,'8',function() sale.GetMaxQuantity=function()return 5 end end)
local oldCount=callbacks
quantity.SetQuantity=function(_,n)qty:SetNumber(n);location={slot=2} end
edit('synchronousWrite',qty,'2')
result.staleCallback=callbacks~=oldCount
oldCount=callbacks
quantity.SetQuantity=function(_,n)qty:SetNumber(n);focus=b end
edit('synchronousFocusWrite',qty,'2')
result.movedFocusCallback=callbacks~=oldCount
event('AUCTION_HOUSE_CLOSED');AuctionHouseFrame=nil;clock=clock+1
P:AbortDirectVoice()
local generic=box('',false)
generic:SetFocus()
assert(P:BeginVoiceField(generic))
generic.disabledText=true
local attempted=P:CommitVoiceField('ore')
result.lockDuringVoice=generic.text~=''
P:EndVoiceField()
assert(calls==0 and #sent==start and #deliveries==0 and P:GetText()=='keep')
report=result
