"""Keyboard edges, recipe snapshots and real Auction House picker actions."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
for _,mode in ipairs({'chat','auction','mail','numeric','symbols','shift'}) do
 local k=P:NewModel('')
 k.auction=mode=='auction';k.numeric=mode=='numeric';k.mailRecipient=mode=='mail'
 k.search=k.auction or k.mailRecipient;k.numbers=mode=='symbols';k.shift=mode=='shift'
 k:Rows({})
 for r,row in ipairs(k.rows) do
  k.row=r;k.col=#row;k:Move(1,0);assert(k.row==r and k.col==1)
  k:Move(-1,0);assert(k.row==r and k.col==#row)
 end
end
P.model.row=2;P.model.col=10;tap('PADDRIGHT');assert(P.model.col==1)
tap('PADDLEFT');assert(P.model.col==10 and P:GetText()=='')
P:Close();visit('CLOSED')
local id='Player-A'
function UnitGUID() return id end
local qty={[1]=3,[2]=0,[3]=1}
local names={'Crystal Vial','Sungrass','Kingsblood'}
local loads=0
C_Item={GetItemNameByID=function(i) return names[i] end,GetItemCount=function(i,bank) assert(not bank);return qty[i] end,
 GetItemIconByID=function(i) return 134000+i end,RequestLoadItemDataByID=function(i) loads=loads+1 end}
local function part(i,n) return {required=true,quantityRequired=n,reagents={{itemID=i}}} end
local selected=81
local plans={
 [81]={recipeID=81,name='Strength sample',icon=1234,reagentSlotSchematics={
   part(1,1),part(2,1),part(2,1),part(3,3),{required=false,quantityRequired=4,reagents={{itemID=4}}},
   {required=true,quantityRequired=2,reagents={{currencyID=5}}}}},
 [82]={recipeID=82,name='Tracked recipe',reagentSlotSchematics={part(1,1)}}
}
local linked=false
local tracked={}
C_TradeSkillUI={GetRecipeSchematic=function(i,recraft) assert(not recraft);return plans[i] end,
 IsTradeSkillLinked=function()return linked end,GetRecipesTracked=function()return tracked end}
ProfessionsFrame={CraftingPage={SchematicForm={IsVisible=visible,GetRecipeInfo=function()return {recipeID=selected,learned=true} end}}}
local owner=P.openBindingOwner
local function poll() owner.scripts.OnUpdate(owner,.2) end
linked=true;poll();assert(not P.db.recipeHistory);linked=false
combat=true;poll();assert(not P.db.recipeHistory);combat=false
poll();poll();assert(#P.db.recipeHistory[id]==1)
ProfessionsFrame=nil;plans[81]=nil;tracked={82}
visit('SHOW');PadChat_Toggle()
tap('PAD1');P:ToolStick(-1,0);assert(P.tool.items[P.tool.index].label=='Recipes')
tap('PAD1')
local t=P.tool
assert(t.auction=='ahMaterials' and t.recipe=='Strength sample' and #t.items==4)
assert(t.items[1].label=='Sungrass' and t.items[1].missing==2 and t.items[1].price:find('0 / 2'))
assert(t.items[1].result.icon==134002 and t.items[2].label=='Kingsblood' and t.items[3].missing==0)
qty[2]=4;owner.scripts.OnEvent(owner,'BAG_UPDATE_DELAYED')
assert(t.items[1].missing==0 and t.items[1].label=='Sungrass')
qty[2]=0;tap('PAD4')
tap('PAD3');assert(P.tool.items[2].label=='Tracked recipe')
tap('PADDDOWN');tap('PAD1');assert(P.tool.recipe=='Tracked recipe' and P.tool.items[1].label=='Crystal Vial')
tap('PAD3');tap('PAD1');assert(P.tool.items[1].label=='Sungrass')
tap('PAD1');assert(not P.tool and P:GetText()=='Sungrass' and b.text=='')
P:ApplySearchField();assert(b.text=='Sungrass' and P:GetText()=='old draft')
b.text='';PadChat_Toggle();tap('PADLSHOULDER');tap('PADDRIGHT')
names[2]=nil;tap('PAD4');assert(P.tool.loadingItems[2] and loads==1)
P.applySearchButton.scripts.OnClick();assert(P.open and P.tool and b.text=='' and loads==1)
names[2]='Sungrass';owner.scripts.OnEvent(owner,'ITEM_DATA_LOAD_RESULT',2,true)
assert(P.tool.items[1].label=='Sungrass')
P.applySearchButton.scripts.OnClick();assert(not P.open and b.text=='Sungrass')
id='Player-B';tracked={};PadChat_Toggle();P:AuctionList('ahMaterials');assert(P.tool.empty)
P:Close();id='Player-A';PadChat_Toggle();P:AuctionList('ahMaterials')
b.text='new';P.applySearchButton.scripts.OnClick();assert(b.text=='new')
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS all keyboard edges, professions, selected and tracked recipes, missing counts, cold items and draft safety')
