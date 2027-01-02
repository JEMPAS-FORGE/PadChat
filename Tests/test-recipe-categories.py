"""Run the recipe fixture with mixed categories and a second closed book."""
from pathlib import Path
src=Path(__file__).with_name('test-recipe-book.py')
body=src.read_text(encoding='utf8').split("local t=P.tool")[0]
body=body.replace('1,nil,3','1,nil,nil').replace('local known={','local known={[2550]=true,[2538]=true,')
body=body.replace('GetRecipeInfo=function(i)',"""GetCategoryInfo=function(n) if n==42 then return {name='Brews'} end end,
 GetRecipeInfo=function(i)""").replace('learned=true,icon','categoryID=i==2332 and 42 or nil,learned=true,icon')
body=body.replace("'Potion '..i","i==2331 and 'Strength Elixir' or 'Potion '..i")
body+=r"""
local t=P.tool
local book=t.book
assert(#book.groups==2 and book.groups[2].name=='Cooking')
assert(#book.items==7 and #book.tabs==5)
local function tab(label)
 for i,v in ipairs(book.tabs) do if v.label==label then return i end end
 error('missing '..label)
end
local function press(btn)
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
end
assert(#book.tabs[tab('Brews')].items==1)
tap('PADDUP');assert(P.topKey=='tab1' and book.row==1);tap('PADDDOWN');assert(not P.topKey and book.row==1)
tap('PADDUP')
for i=2,5 do tap('PADDRIGHT');assert(P.topKey=='tab'..i and book.tab==1) end
local far=P.recipePanel.tabs[4]
assert(far.action=='tab5')
local old=book.tabs[5].label
book.tabs[5].label='Extra long recovery potions'
function far.text:GetStringWidth() return #self.text*10 end
P:DrawTools()
assert(far.text.text:sub(-1)==tostring(#book.tabs[5].items) and far.text:GetStringWidth()<=135,far.text.text)
book.tabs[5].label=old
tap('PAD2');assert(book.tab==1 and not P.topKey)
tap('PADLSHOULDER');assert(book.row==6);tap('PADDDOWN');assert(book.row==7);tap('PADDDOWN');assert(book.row==1)
for i=1,3 do tap('PADDDOWN') end
tap('PADRSHOULDER');assert(book.row==7)
tap('PADLSHOULDER');assert(book.row==4)
tap('PADRTRIGGER');assert(#book.items==4)
tap('PADDDOWN');local wanted=book.items[book.row].id
tap('PAD4');assert(book.state.pins[wanted] and book.items[book.row].id==wanted)
tap('PADLTRIGGER');assert(book.tab==tab('Pinned') and #book.items==1)
tap('PAD3');assert(book.group==2 and #book.items==1)
press(P.recipePanel.prof);assert(book.group==1 and book.tab==tab('Pinned'))
tap('PAD4');assert(book.tab==1 and #book.items==7 and not book.state.pins[wanted])
press(P.recipePanel.tabs[2]);assert(book.row==2 and book.items[2].id==wanted)
P:Act('tab'..tab('Elixirs'));assert(book.items[1].name=='Strength Elixir')
tap('PAD4');tap('PAD1');tap('PAD1');assert(b.text=='Sungrass')
b.text='';PadChat_Toggle();P:AuctionList('ahMaterials')
book=P.tool.book;assert(book.tab==tab('Elixirs'))
P:Act('tab1');tap('PADLTRIGGER')
assert(book.tab==tab('Recent') and book.items[1].id==2331 and #book.items==1)
tap('PADRTRIGGER');tap('PADRTRIGGER');assert(book.tab==tab('Pinned'))
P:Close();guid='B';PadChat_Toggle();P:AuctionList('ahMaterials')
book=P.tool.book;assert(book.tab==1 and not next(book.state.pins) and not next(book.state.recent))
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
body+='"""\nexec(compile(body,str(src),"exec"),{"__file__":str(src)})\n'
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS native and fallback labels, independent Cooking, pins, recent fills, paging, mouse, character isolation')
