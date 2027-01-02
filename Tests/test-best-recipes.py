"""Offline player level, profile, category and auction isolation tests."""
from pathlib import Path
base=Path(__file__).with_name('test-recipe-profit.py')
env={'__file__':str(base)}
exec(base.read_text(encoding='utf8').split('\ncases={')[0],env)
src=env['src']
setup=env['setup']+"""
local lvl,cls=30,'WARRIOR'
local minimum={[2454]=1,[3391]=20,[9206]=40,[5997]=1,[13445]=25,[3385]=10,[250354]=20}
local blocked={}
local requested={}
function UnitLevel(unit) assert(unit=='player');return lvl end
function UnitClass(unit) return 'Example',cls end
function GetNumTalentTabs()return 3 end
function GetTalentTabInfo(i) return ({'Arms','Fury','Protection'})[i],nil,({3,0,18})[i] end
function C_Item.GetItemInfo(id) if minimum[id] then return 'Item '..id,nil,1,99,minimum[id] end end
function C_Item.IsUsableItem(id) return not blocked[id] end
function C_Item.RequestLoadItemDataByID(id) requested[id]=true end
local t=openRecipes()
local b,p=t.book,P.recipePanel
local original=b.items
for i,id in ipairs({2454,3391,9206,5997,13445,3385,250354}) do
 b.items[i].output=id
 if i<=3 then b.items[i].name='Elixir of '..({'Minor','Ogre','Greater'})[i]..' Strength' end
end
P:DrawTools()
local function cook()
 local group=b.groups[b.group]
 group.name='Cooking'
 local ids={5525,250081,12218,3726,13934,13935,250067}
 local categories={'Stamina','Stamina','Stamina','Strength','Attack Power','Spell Damage','Intellect'}
 local bonus={2,20,14,10,40,28,12}
 local lines={}
 for i,r in ipairs(b.items) do
  local id=ids[i];r.skill=185;r.profession='Cooking';r.output=id;r.category=categories[i]..' Food'
  group.categories[r.id]=r.category;minimum[id]=({1,35,40,15,45,45,20})[i]
  lines[id]='Use: Restores 500 health. If you spend at least 10 sec eating, you will become well fed and gain '..bonus[i]..' '..categories[i]..' for 15 min.'
 end
 C_TooltipInfo={GetItemByID=function(id) return {lines={{leftText='Food'},{leftText=lines[id]}}} end}
 lvl=47;cls='PALADIN'
 P:DrawTools()
 return lines
end
local function best()
 assert(p.best:IsShown())
 p.best.scripts.OnMouseDown(p.best,'LeftButton');p.best.scripts.OnClick(p.best,'LeftButton')
 assert(P.topKey=='bestMenu' and b.bestMenu)
end
local function pick(i)
 local btn=p.bestButtons[i]
 assert(btn:IsShown())
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
end
local function results(...)
 assert(#b.items==select('#',...),#b.items)
 for i=1,#b.items do assert(b.items[i].output==select(i,...),b.items[i].output) end
end
"""
cases={
 'verified food stays visible beside a level estimate':"""local lines=cook()
 lines[12218]='Bonus unavailable'
 best();pick(1);results(250081,12218,3726,13934,13935,250067)
 assert(b.best.bonuses[b.items[1]]=='+20 Stamina')
 assert(b.best.bonuses[b.items[2]]=='Stamina by level')""",
 'food tooltip shared amount':"""local lines=cook()
 lines[5525]='Well Fed and gain 32 Stamina and Spirit for 15 min.'
 best();pick(3);pick(5);results(5525,250067)
 assert(b.best.bonuses[b.items[1]]=='+32 Spirit / +32 Stamina')""",
 'spell crit never counts as melee':"""local lines=cook()
 lines[5525]='Well Fed and increase your Spell Critical Strike chance by 3% for 15 min.'
 best();pick(3);pick(1);results(250081,3726,13934)
 best();pick(3);pick(4);results(5525,250081,13935,250067)
 assert(b.best.bonuses[b.items[1]]=='+3% Spell Critical Strike')""",
 'stat by amount and unit stay distinct':"""local lines=cook()
 lines[5525]='Well Fed and increase your Stamina by 28 for 15 min.'
 lines[12218]='Well Fed and gain 4% Stamina for 15 min.'
 best();pick(1);results(5525,12218,3726,13934,13935,250067)
 assert(b.best.bonuses[b.items[1]]=='+28 Stamina' and b.best.bonuses[b.items[2]]=='+4% Stamina')""",
 'spec metadata missing primary stat':"""cook();GetTalentTabInfo=nil
 C_SpecializationInfo={GetSpecialization=function()return 3 end,
 GetSpecializationInfo=function(i)return 70,'Retribution',nil,nil,'DAMAGER',nil end}
 best();pick(2);results(250081,3726,13934)
 assert(b.best.profile=='Retribution')""",
 'talent tab vanishes during read':"""local reads=0
 function GetTalentTabInfo(i)
  if i==3 then reads=reads+1;if reads>1 then return end end
  return ({'Arms','Fury','Protection'})[i],nil,({3,0,18})[i]
 end
 best();assert(b.bestMenu.detected=='Protection / Tank' and reads==1)""",
 'feral tank from assigned role':"""cook();cls='DRUID'
 function UnitGroupRolesAssigned()return 'TANK' end
 function GetTalentTabInfo(i)return ({'Balance','Feral','Restoration'})[i],nil,({2,18,4})[i] end
 best();assert(b.bestMenu.detected=='Feral / Tank');pick(2);results(250081,3726,13934)""",
 'cooking ret gamepad':"""cook()
 function GetTalentTabInfo(i) return ({'Holy','Protection','Retribution'})[i],nil,({0,0,38})[i] end
 hit('PADDUP');hit('PADDRIGHT');assert(P.topKey=='best')
 hit('PAD1');hit('PADDRIGHT');assert(P.keyboardHint.text:find('Retribution'))
 hit('PAD1');results(250081,3726,13934)
 assert(P.channel.text:find('Retribution') and p.priced.text=='+20 Stamina')
 hit('PADDDOWN');assert(p.priced.text=='+10 Strength')
 hit('PAD2');assert(b.items==original and not b.best)""",
 'cooking holy via current points':"""cook();GetTalentTabInfo=nil
 C_SpecializationInfo={GetSpecialization=function() return 0 end, GetActiveSpecGroup=function() return 2 end,
 GetSpecializationInfo=function(i,_,_,_,_,g) assert(g==2);return i,({'Holy','Protection','Retribution'})[i],nil,nil,nil,nil,i==1 and 25 or 1 end}
 best();pick(2);results(250081,250067);assert(b.best.profile=='Holy')
 best();pick(4);assert(b.items==original)""",
 'cooking levels and ties':"""local lines=cook()
 lines[12218]=lines[250081];best();pick(1);results(250081,12218,3726,13934,13935,250067)
 hit('PAD2');lvl=31;best();pick(1);results(5525,3726,250067)
 best();pick(3);pick(4);results(5525,250067)""",
 'food category fallback':"""cook();C_TooltipInfo=nil
 best();pick(1);results(12218,3726,13934,13935,250067)
 assert(p.priced.text=='Stamina by level')""",
 'food no misleading utility':"""local lines=cook()
 b.items[1].category='Everyday Meals';b.groups[1].categories[b.items[1].id]=nil
 lines[5525]='Restores 500 health over 10 sec.';blocked[250081]=true;blocked[12218]=true
 best();pick(2);results(3726,13934)""",
 'cooking class ambiguous':"""cook();GetTalentTabInfo=nil
 best();pick(2);assert(b.bestMenu.manual);pick(4);results(250081,13935,250067)""",
 'cooking shared food':"""local lines=cook();lines[5525]='Well Fed and gain 25 Strength and 10 Stamina for 15 min.'
 best();pick(3);pick(1);results(5525,250081,13934)
 assert(p.priced.text=='+25 Strength')""",
 'tailoring stays unchanged':"""local g=b.groups[b.group];g.items[1].skill=197;g.name='Tailoring';P:DrawTools()
 assert(not p.best:IsShown() and p.actions:IsShown());P:BookAction(t,'actions');local choices=b.dropdown.entries
 assert(p.ranking:IsShown() and #choices==4 and choices[1].action=='prices' and choices[2].action=='pin')
 assert(choices[3].action=='details' and choices[4].action=='tips')""",
 'pad and return':"""hit('PADDUP');hit('PADDRIGHT')
 assert(P.topKey=='best');hit('PAD1');assert(P.topKey=='bestMenu')
 hit('PAD1');results(3391,13445)
 assert(not P.topKey and b.best and b.row==1 and p.product.output==3391)
 hit('PAD1');assert(b.right);hit('PAD2');assert(not b.right and b.best)
 hit('PAD2');assert(not b.best and b.items==original and b.row==1)""",
 'defensive spec':"""best();hit('PADDRIGHT');assert(P.keyboardHint.text:find('Protection'))
 hit('PAD1');results(3391,13445)
 assert(b.best.profile=='Protection' and P.channel.text:find('Protection'))
 assert(P.recipePanel.left.text:find('^Recipes') and P.recipePanel.right.text:find('^Ingredients') and P.recipePanel.divider:IsShown())
 best();pick(4);assert(b.items==original and not b.best)""",
 'caster spec':"""cls='MAGE'
 C_SpecializationInfo={GetSpecialization=function()return 2 end,
 GetSpecializationInfo=function(i)return 63,'Fire',nil,nil,'DAMAGER',4 end}
 best();pick(2);results(3385,250354);assert(b.best.profile=='Fire')""",
 'manual fallback':"""function GetTalentTabInfo(i) return i,'Tree '..i,nil,nil,5 end
 best();pick(2);assert(b.bestMenu.manual)
 pick(1);results(3391);assert(b.best.label=='Strength')""",
 'manual and cancel':"""best();pick(3);assert(b.bestMenu.manual)
 hit('PAD2');assert(not b.bestMenu.manual);hit('PAD2')
 assert(not b.best and b.items==original and not P.topKey)
 best();pick(3);pick(3);results(3391,13445)""",
 'level change':"""lvl=40;best();pick(1);results(9206,13445)
 blocked[9206]=true;best();pick(1);results(3391,13445)
 lvl=4;best();pick(1);results(2454,5997)""",
 'filtered results':"""P:TypeRecipeFilter('strengt');assert(#b.items==3)
 best();pick(1);results(3391);assert(b.filter)
 best();pick(4);assert(#b.items==3 and b.filter)
 hit('PAD2');assert(not b.filter and not b.best and b.items==original)""",
 'no match':"""lvl=1;blocked[2454]=true;blocked[5997]=true
 best();pick(1);assert(b.items==original and b.bestMenu.notice:find('No usable'))
 pick(5);assert(not b.bestMenu and not b.best)""",
 'missing player':"""lvl=nil;best();pick(1)
 assert(b.items==original and b.bestMenu.notice:find('unavailable'))""",
 'pending levels':"""minimum[3391]=nil;best();pick(1)
 assert(requested[3391] and b.items==original)
 minimum[3391]=20;event('ITEM_DATA_LOAD_RESULT',3391,true);P:PollMarket(.01);results(3391,13445)""",
 'stale response':"""minimum[3391]=nil;best();pick(1)
 assert(requested[3391]);hit('PAD2');minimum[3391]=20
 event('ITEM_DATA_LOAD_RESULT',3391,true);P:PollMarket(.01)
 assert(not b.best and b.items==original and not P.topKey)""",
 'data timeout':"""minimum[3391]=nil;best();pick(1)
 clock=clock+4;P:PollMarket(.01);assert(b.bestMenu.notice:find('unavailable'))
 hit('PAD2');assert(not b.best and b.items==original)""",
 'moved while held':"""best();local f=P.browseInput
 f.scripts.OnGamePadButtonDown(f,'PAD1');hit('PADDRIGHT');f.scripts.OnGamePadButtonUp(f,'PAD1')
 assert(not b.best and b.bestMenu.index==2);hit('PAD1');assert(b.best.profile=='Protection')""",
 'classic id talent tabs':"""function GetTalentTabInfo(i) return 99,'Tree '..i,nil,nil,i==2 and 20 or 5 end
 best();pick(2);results(3391);assert(b.best.profile=='Tree 2')""",
 'mana and utility':"""cls='PRIEST';b.items[1].output=2459;minimum[2459]=5
 best();pick(1);results(2459,3391,13445,3385,250354)
 best();pick(3);pick(5);results(3385,250354)""",
 'layout and stale click':"""local edge=0
 for _,x in ipairs({p.category,p.best,p.quantity,p.actions}) do
  assert(x:IsShown() and x.point[2]>=edge);edge=x.point[2]+x.w
 end
 assert(edge<=740)
 best();local old=p.bestButtons[1];old.scripts.OnMouseDown(old,'LeftButton')
 hit('PAD2');best();old.scripts.OnClick(old,'LeftButton')
 assert(b.items==original and not b.best and P.topKey=='bestMenu')
 hit('PADFORWARD');assert(not b.edit)
 hit('PAD2');hit('PADFORWARD');assert(b.edit and not p.best:IsShown())""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(#queries==0 and not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed best filter',name)
  raise
print('PASS',len(cases),'character filter scenarios')
