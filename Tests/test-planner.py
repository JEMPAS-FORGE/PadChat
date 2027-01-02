from pathlib import Path
src=Path(__file__).with_name('test-recipe-book.py')
body=src.read_text(encoding='utf-8-sig').split('local t=P.tool')[0]
body=body.replace('return {recipeID=i,outputItemID=', 'return {recipeID=i,quantityMin=2,quantityMax=3,outputItemID=')
body+=r"""
P:Close();P.nativeIsolation=true
local frame=getmetatable(P.frame)
function frame:EnableGamePadButton(v) self.enabled=v end
function frame:IsGamePadButtonEnabled() return self.enabled end
PadChat_Toggle();P:AuctionList('ahMaterials')
local function key(key)
 local f=P.browseInput
 f.scripts.OnGamePadButtonDown(f,key)
 f.scripts.OnGamePadButtonUp(f,key)
end
local function save(n)
 key('PADFORWARD');assert(P.tool.book.edit==1)
 for i=2,n do key('PADDUP') end
 assert(P.tool.book.edit==n and P.keyboardHint.text:find((2*n)..' - '..(3*n)..' items',1,true))
 key('PAD1');assert(P.tool.auction=='ahList')
end
local panel=P.recipePanel
assert(panel.plan:IsShown())
panel.plan.scripts.OnMouseDown(panel.plan,'LeftButton');panel.plan.scripts.OnClick(panel.plan,'LeftButton')
assert(not panel.plan:IsShown() and P.tool.book.edit==1)
key('PADRTRIGGER');assert(P.tool.book.edit==11)
key('PADLTRIGGER');assert(P.tool.book.edit==1)
key('PAD2');assert(not P.tool.book.edit and panel.plan:IsShown())
save(2)
assert(#P.tool.items==1 and P.tool.items[1].missing==2)
key('PAD2');P:AuctionList('ahMaterials');key('PADDDOWN');save(3)
local list=P.tool.items
assert(#list==2 and list[1].qty==10 and list[1].missing==6 and list[2].missing==5)
stock[2]=5;event('BAG_UPDATE_DELAYED');assert(#P.tool.items==1)
stock[2]=0;event('BAG_UPDATE_DELAYED');assert(#P.tool.items==2)
key('PAD3');assert(#P.tool.items==3)
key('PAD1');assert(P.tool.book.edit==2)
key('PADDDOWN');key('PAD2');assert(P.tool.auction=='ahList')
key('PAD1');assert(P.tool.book.edit==2)
key('PADDDOWN');key('PADDDOWN');key('PAD1')
assert(#P.tool.items==2 and P.tool.items[1].missing==2)
assert(b.text=='')
key('PADDDOWN');key('PAD1')
assert(b.text=='Sungrass' and not P.open and P:GetText()=='old draft')
b.text='';PadChat_Toggle();P.model.row=1;P.model.col=1;key('PAD1');P:ToolStick(-1,0);key('PAD1');assert(P.tool.book);P:ShoppingList(false)
assert(P.tool.auction=='ahList' and P.tool.planCount==1)
local r=P.searchField.groups[1].items[2]
r.parts[2].alternative=true;P:ShoppingList()
assert(#P.tool.items==1 and P.tool.notice:find('Alternative'))
b.text='changed';key('PAD1');assert(b.text=='changed')
P:Close();guid='B';b.text='';PadChat_Toggle();P:ShoppingList()
assert(P.tool.planCount==0 and not P.tool.items[1].item)
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body+'"""'+chr(10)+src.read_text().splitlines()[-2],str(src),'exec'),{'__file__':str(src)})
print('PASS planner, quantities, aggregation, removal, cancel, isolation, alternatives and live stock')



