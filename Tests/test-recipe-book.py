"""Simulate a closed profession book, native book learning, and user selection."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
local guid='A'
function UnitGUID()return guid end
local linked=false
local known={[2329]=true,[11459]=true,[2331]=true,[2332]=true,[2333]=true,[2334]=true,[2335]=true}
function IsPlayerSpell(i) return known[i] end
function GetProfessions() return 1,nil,3 end
function GetProfessionInfo(n) return n==1 and 'Alchemy' or 'Cooking',1,200,300,1,0,n==1 and 171 or 185 end
local function part(id,n) return {required=true,quantityRequired=n,reagents={{itemID=id}}} end
local active=false
local function plan(i)
 if not known[i] and not (active and i==99001) then return end
 return {recipeID=i,outputItemID=i==11459 and 77 or nil,name=i==11459 and 'A Stone' or 'Potion '..i,
 reagentSlotSchematics={part(1,2),part(2,1)}}
end
C_TradeSkillUI={GetRecipeInfo=function(i)
 if not plan(i) then return end
 return {recipeID=i,learned=true,icon=i==2329 and 445 or nil} end,
 GetRecipeSchematic=function(i) return plan(i) end,
 GetBaseProfessionInfo=function() return {professionID=185,professionName='Cooking'} end,
 GetAllRecipeIDs=function()return {99001,99002} end, IsTradeSkillLinked=function()return linked end}
C_Spell={GetSpellTexture=function(i) return i+8000 end}
local names={'Crystal Vial','Sungrass'}
local stock={4,0}
C_Item={GetItemIconByID=function(i)return i+2000 end,GetItemCount=function(i)return stock[i] end,
 GetItemNameByID=function(i)return names[i] end}
local o=P.openBindingOwner
local function event(e,...) o.scripts.OnEvent(o,e,...) end
P:AuctionList('ahMaterials')
local t=P.tool
assert(t.book and #t.book.groups==1 and #t.book.groups[1].items==7)
assert(P.recipePanel.rows[1].itemArt.icon.texture==2077)
assert(P.recipePanel.rows[2].itemArt.icon.texture==445)
assert(P.recipePanel.rows[3].itemArt.icon.texture==10331)
assert(t.items[1].label=='Sungrass' and P.recipePanel.parts[1].stock.text=='0 / 1')
tap('PADRSHOULDER');assert(t.book.row==6);tap('PADLSHOULDER');assert(t.book.row==1)
tap('PADDDOWN');assert(t.book.row==2 and not t.book.right)
tap('PAD1');assert(t.book.right and b.text=='')
tap('PADDDOWN');assert(t.index==2);tap('PAD2');assert(not t.book.right and t.book.row==2)
tap('PAD1');tap('PADDUP')
stock[2]=4;event('BAG_UPDATE_DELAYED');assert(t.items[1].label=='Sungrass' and P.recipePanel.parts[1].stock.text=='4 / 1')
tap('PAD1');assert(not P.open and b.text=='Sungrass' and P:GetText()=='old draft' and not P.recipePanel:IsShown())
active=true;linked=true;ProfessionsFrame={IsVisible=visible}
event('TRADE_SKILL_SHOW');clock=clock+1;P:PollProfession(.3);assert(not P.db.recipeBooks[guid][185])
linked=false;event('TRADE_SKILL_LIST_UPDATE');clock=clock+1;P:PollProfession(.3)
assert(#P.db.recipeBooks[guid][185]==1)
ProfessionsFrame=nil;active=false;b.text='';PadChat_Toggle();P:AuctionList('ahMaterials')
t=P.tool;assert(#t.book.groups==2);tap('PAD3');assert(t.book.group==2 and #t.items==2)
local function mouse(i) local btn=P.recipePanel.cells[i];btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton') end
mouse(1);assert(t.book.right);mouse(11);assert(not P.open and b.text=='Crystal Vial')
b.text='';PadChat_Toggle();P:AuctionList('ahMaterials');tap('PAD2')
assert(P.tool.auctionWheel and not P.recipePanel:IsShown());tap('PAD1');assert(P.tool.book)
b.text='new';mouse(11);assert(b.text=='new');P:Close()
guid='B';known={};b.text='';PadChat_Toggle();P:AuctionList('ahMaterials');assert(P.tool.empty)
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS independent closed books, recipe and output art, page, ingredient, counts, direct fill, click, stale input, linked and character isolation')
