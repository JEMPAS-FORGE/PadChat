"""Auction navigation runs only on the keyboard. No automatic chat, query or transaction."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'))
lua.execute("""
function expectedMoney(g,s,c,size)
 local path='|TInterface'..string.char(92)..'MoneyFrame'..string.char(92)..'UI-'
 local tag='Icon:'..(size or 14)..':'..(size or 14)..':0:0|t'
 local gap=size==12 and '' or ' '
 local parts={}
 for i,metal in ipairs({'Gold','Silver','Copper'}) do
  local n=({g,s,c})[i]
  if n~=0 or i==3 and #parts==0 then parts[#parts+1]=n..path..metal..tag end
 end
 return table.concat(parts,gap)
end
local function visit(evt)
 local o=P.openBindingOwner
 o.scripts.OnEvent(o,'AUCTION_HOUSE_'..evt)
end
local function visible() return true end
local attempts=0
local function forbidden() attempts=attempts+1;error('No automatic action') end
local initial=#sent
P:SetText('old draft')
local b=native('')
function b:IsMultiLine() return false end
local a={SearchBar={SearchBox=b,StartSearch=forbidden},IsVisible=visible,BrowseResultsFrame={IsVisible=visible}}
AuctionHouseFrame=a
local rows={}
for i=1,13 do rows[i]={itemKey={id=i},minPrice=(14-i)*10101,totalQuantity=i} end
rows[14]={itemKey={id=14}}
rows[15]={itemKey={}}
rows[16]={itemKey={id=16}}
C_AuctionHouse={GetBrowseResults=function() return rows end,SendBrowseQuery=forbidden,StartCommoditiesPurchase=forbidden,PostItem=forbidden,
 GetItemKeyInfo=function(key)
  if not key.id then return end
  return {itemName=key.id==16 and '|bad' or 'Item '..key.id,iconFileID=123,quality=1}
 end}
local link='|Hitem:123|h[Copper Ore]|h'
C_Container={GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end,GetContainerItemLink=function() return link end}
visit('SHOW')
P:Open();assert(not P.searchField);P:Close()
PadChat_Toggle()
assert(P.searchField and P.model.auction and P.model.rows[1][1].label=='Auction wheel')
local function tap(key)
 local button=P.buttons[key];button.pressed=nil
 button.scripts.OnClick(button,'LeftButton',true)
 button.scripts.OnClick(button,'LeftButton',false)
end
tap('PADRSHOULDER')
assert(P.tool and #P.tool.items==14 and P.tool.items[1].label=='Item 13')
assert(P.tool.items[1].price=='13 listed     '..expectedMoney(1,1,1) and P.tool.items[14].price:find('Unavailable'))
assert(P.hint2.text:find('First/last') and P.hint2.text:find('Sort by name'))
tap('PADRTRIGGER');assert(P.tool.index==14)
tap('PADLTRIGGER');assert(P.tool.index==1)
tap('PADDDOWN');tap('PADRSHOULDER');assert(P.tool.index==9 and P.toolButtons[1].index==8 and P.tool.pageSize==7)
P:ToolStick(0,0);P:ToolStick(0,1);assert(P.tool.index==8)
tap('PAD3');assert(P.tool.index==1 and P.tool.items[1].label=='Item 1')
tap('PADDRIGHT');assert(P.tool.auction=='ahBags' and #P.tool.items==1)
link=nil;tap('PAD1');assert(P.tool.empty and P:GetText()=='')
link='|Hitem:321|h[Silver Ore]|h';tap('PAD4');tap('PAD1')
assert(P:GetText()=='Silver Ore' and b.text=='' and not P.tool)
P:ApplySearchField();assert(b.text=='Silver Ore' and P:GetText()=='old draft')
b.text='';PadChat_Toggle();tap('PADLSHOULDER');tap('PADDRIGHT')
assert(P.tool.auction=='ahMaterials' and P.tool.empty)
tap('PADDRIGHT')
assert(P.tool.auction=='ahRecent' and #P.tool.items==1)
tap('PAD1');assert(P:GetText()=='Silver Ore');tap('PAD2');assert(b.text=='')
P.model.row=5;P.model.col=5;PadChat_Toggle();P.model.col=1;tap('PAD1');P:ToolStick(1,-1);local chatButton=P.tool.items[P.tool.index];tap('PAD1')
if P:ManualAuctionInput() then
 assert(P.open and P.searchField and P.browseKeys and chatButton.label=='Chat help')
 assert(not P.keyboardBindingsActive and P:GetText()=='' and P.searchField.chatModel.text=='old draft')
else
 assert(P.model.row==2);assert(P.open and not P.searchField and P:GetText()=='old draft')
end
P:Close();assert(P:GetText()=='old draft')
PadChat_Toggle();tap('PAD1');visit('CLOSED');visit('SHOW');P:ApplySearchField()
assert(not P.open and not P.tool and b.text=='')
PadChat_Toggle();P:SetText('unapplied');a.BuyDialog={IsVisible=visible};P:Act('suggest');assert(not P.open and b.text=='')
a.BuyDialog=nil;PadChat_Toggle();P:SetText('changed');a.BrowseResultsFrame=nil;P:ApplySearchField()
assert(b.text=='' and not P.open and P:GetText()=='old draft')
assert(attempts==0 and #sent==initial and #deliveries==0)
""")
exec(compile((src.parent/'test-quantity.py').read_text(encoding='utf8').split('def dictate(')[0],str(src),'exec'))
lua.execute("""
local o=P.openBindingOwner;o.scripts.OnEvent(o,'AUCTION_HOUSE_SHOW')
function display:IsVisible() return true end
function AuctionHouseFrame:IsVisible() return true end
focus=nil
local e=events
PadChat_Toggle();assert(P.open and P.model.numeric)
P:Act('symbols');assert(P:GetText()=='15')
P:Act('shift');assert(P:GetText()=='5')
P:Act('symbols');P:ApplySearchField();assert(b.text=='15' and events==e+1)
PadChat_Toggle();P:Act('shift');P:Act('shift');assert(P:GetText()=='1')
P:Act('close');assert(b.text=='15' and events==e+1)
""")
print('PASS browsing, stick, D-pad, prices, paging, bags, refresh, history, focus, cross-visit and quantity')

