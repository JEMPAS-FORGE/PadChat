-- Character recipe library, recommendation profiles, filters and planning.
local _,P=...
local auctionBrowseModule=P.toolModules.auctionBrowse
local validAmount,auctionText,auctionVisible,rememberNames=auctionBrowseModule.validAmount,auctionBrowseModule.auctionText,auctionBrowseModule.auctionVisible,auctionBrowseModule.rememberNames
local toolsModule=P.toolModules.tools
local near=toolsModule.near
local secretItem,entry=toolsModule.secretItem,toolsModule.entry

-- Read just the recipe the player is looking at. Store plain IDs and
-- quantities, never a Blizzard frame, callback or stale inventory count.
local function positive(n) return validAmount(n) and n>0 and n<2147483648 end
local function read(fn,...)
 if type(fn)~='function' then return end
 local ok,value=pcall(fn,...)
 if ok and not secretItem(value) then return value end
end
do
 -- Compare ranks of one effect only. These are output item IDs from the
 -- learned Forever book, in ascending rank. A different buff stays separate.
 local effects={}
 local function family(roles,...)
  local key=select(1,...)
  for i=1,select('#',...) do effects[select(i,...)]={key=key,rank=i,roles=roles} end
 end
 -- Strength, agility, tank, caster and healer are recommendations only.
 -- Keep utility items available to every profile in Strongest.
 family('sat',2454,3391,9206) -- Strength, including Ogre
 family('ast',2457,3390,8949)
 family('ast',13452) -- Mongoose also grants crit
 family('t',5997,3389,8951,13445)
 family('t',13455) -- short armour potion
 family('t',2458,3825)
 family('t',3382,3388,3826)
 family('ch',3383,250354)
 family('ch',250344,250346)
 family('ch',13447)
 family('h',250330)
 family('c',247754)
 family('sat',247755)
 family('fire',6373)
 family('holy',21546)
 family('mana',2455,3385,3827,6149,13443)
 family('mana',2456)
 family('all',4596,247239,247240,247241)
 family('sa',250938,250939,250940)
 family('h',250945)
 family('utility',5996,18294)
 for _,id in ipairs({2459,3387,3823,5634,6052,6372,6662,8827,8956,9144,10592,13457}) do family('utility',id) end
 local roles={s='Strength',a='Agility',t='Tank',c='Caster',h='Healer'}
 local classic={WARRIOR='sst',PALADIN='hts',HUNTER='aaa',ROGUE='aaa',PRIEST='hhc',
  SHAMAN='cah',MAGE='ccc',WARLOCK='ccc',DRUID='cah'}
 -- Only infer a missing damage stat when the class has a single
 -- damage profile. Hybrid damage trees still need a clear selection.
 local damage={WARRIOR='s',PALADIN='s',HUNTER='a',ROGUE='a',PRIEST='c',MAGE='c',WARLOCK='c'}
 local function talent(i,group)
  local api=C_SpecializationInfo
  if api and api.GetSpecializationInfo then
   local ok,_,name,_,_,_,_,spent=pcall(api.GetSpecializationInfo,i,false,false,nil,nil,group)
   if ok and auctionText(name) and validAmount(spent) then return name,spent end
  end
  if not GetTalentTabInfo then return end
  local ok,a,b,c,_,e=pcall(GetTalentTabInfo,i,false,false,group)
  if not ok or not secretItem(a) and a==nil then ok,a,b,c,_,e=pcall(GetTalentTabInfo,i) end
  if not ok or secretItem(a) or secretItem(b) or secretItem(c) or secretItem(e) then return end
  if type(a)=='string' then return a,c end
  return b,e
 end
 local function specForPlayer(class)
  local api=C_SpecializationInfo or {}
  local index=read(api.GetSpecialization or GetSpecialization)
  if positive(index) then
   local ok,_,name,_,_,role,stat=pcall(api.GetSpecializationInfo or GetSpecializationInfo,index)
   if ok and not secretItem(name) and not secretItem(role) and not secretItem(stat) and auctionText(name) then
    local key=role=='TANK' and 't' or role=='HEALER' and 'h' or ({[1]='s',[2]='a',[4]='c'})[stat]
    if not key and role=='DAMAGER' then key=damage[class] end
    if key then return key,name end
   end
  end
  local group=read(api.GetActiveSpecGroup) or read(GetActiveTalentGroup)
  local primary=read(GetPrimaryTalentTree,group) or read(GetPrimaryTalentTree)
  local top,points,tie,selected=nil,0,false,nil
  for i=1,3 do
   local name,n=talent(i,group)
   if auctionText(name) then
    if primary==i then top,selected,tie=i,name,false;break end
    if positive(n) and n>points then top,points,tie,selected=i,n,false,name
    elseif positive(n) and n==points then tie=true end
   end
  end
  if top and not tie and classic[class] then
   local name=selected
   local key=classic[class]:sub(top,top)
   if class=='DRUID' and top==2 and read(UnitGroupRolesAssigned,'player')=='TANK' then key='t' end
   return key,name
  end
 end
 local function player()
  local level=read(UnitLevel,'player')
  if not positive(level) then return end
  local ok,_,class=pcall(UnitClass,'player')
  if not ok or secretItem(class) or not auctionText(class) then class=nil end
  local role,spec=specForPlayer(class)
  local mana=read(UnitPowerMax,'player',0)
  return {level=level,class=class,role=role,spec=spec,mana=class~='WARRIOR' and class~='ROGUE' and mana~=0}
 end
 local function fits(e,who,role)
  if e.roles=='mana' then return who.mana end
  if not who.mana and (e.roles=='ch' or e.roles=='c' or e.roles=='h' or e.roles=='fire' or e.roles=='holy') then return false end
  if not role or e.roles=='all' then return true end
  if e.roles=='utility' then return false end
  if e.roles=='holy' then return who.class=='PRIEST' and role=='h' or who.class=='PALADIN' end
  if e.roles=='fire' then return role=='c' and (who.class=='MAGE' and who.spec=='Fire' or who.class=='WARLOCK' or who.class=='SHAMAN') end
  return e.roles:find(role,1,true)~=nil
 end
 local function eligible(id,level,waiting)
  local api=C_Item or {}
  local ok,name,_,_,itemLevel,required=pcall(api.GetItemInfo or GetItemInfo,id)
  if not ok or secretItem(name) or secretItem(required) then return end
  if not name then waiting[id]=true;return end
  if not validAmount(required) or required>level then return end
  local usable=api.IsUsableItem or IsUsableItem
  if not usable or read(usable,id)==true then return required,validAmount(itemLevel) and itemLevel or 0 end
 end
 -- Read the finished food's Well Fed line once on selection, never on redraw.
 -- A category alone doesn't tell us a food's bonus. Keep any level-based
 -- choices visibly distinct, and never compare a level with a stat amount.
 local foodStats={
  {'Strength','st'},{'Agility','at'},{'Stamina','all'},{'Intellect','ch'},
  {'Attack Power','sat'},{'Spell Damage','c'},{'Healing Power','h'},
  {'Spirit','ch'},{'Armor','t'},{'Defense','t'},{'Mana per 5','mana'},
  {'Spell Critical Strike','ch'},{'Critical Strike','all'},{'Spell Hit','c'},
  {'Hit','sat'},{'Dodge','t'},{'Parry','t'},{'Haste','all'},
 }
 local function foodBonuses(id)
  local data=read(C_TooltipInfo and C_TooltipInfo.GetItemByID,id)
  if type(data)~='table' or secretItem(data.lines) or type(data.lines)~='table' then return end
  local parts={}
  for _,line in ipairs(data.lines) do
   if not secretItem(line) and type(line)=='table' and not secretItem(line.leftText) and type(line.leftText)=='string' then
    parts[#parts+1]=line.leftText
   end
  end
  local text=table.concat(parts,' '):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):lower():gsub('%s+',' ')
  local fed=text:match('%f[%a]well fed%f[%A](.+)')
  if not fed then return end
  -- Convert "increases your Stamina by 10" to the amount-first form.
  -- Longer spell stats come first so Spell Hit never becomes melee Hit.
  local value='(%d+%.?%d*)(%%?)'
  if fed:find(' by ',1,true) then
   for _,stat in ipairs(foodStats) do
    local key=stat[1]:lower()
    if fed:find(key,1,true) then
     fed=fed:gsub('%f[%a]'..key..' chance by '..value,'%1%2 '..key)
       :gsub('%f[%a]'..key..' by '..value,'%1%2 '..key)
    end
   end
  end
  local stats,shared={},{}
  for _,stat in ipairs(foodStats) do
   local key=stat[1]:lower()
   local amount,pct=fed:match(value..' '..key..'%f[%A]')
   local n=tonumber(amount)
   if n and n>0 and n<1000000 then
    stats[#stats+1]={key=stat[1],roles=stat[2],rank=n,unit=pct}
    -- "12 Stamina and Spirit" gives both stats the same amount.
    local other=fed:match('%d+%.?%d*%%? '..key..' and ([%a ]+)')
    if other then shared[#shared+1]={text=other,rank=n,unit=pct} end
   end
  end
  for _,pair in ipairs(shared) do
   for _,stat in ipairs(foodStats) do
    local key=stat[1]:lower()
    if pair.text:match('^'..key..'%f[%A]') and not fed:find(value..' '..key..'%f[%A]') then
     stats[#stats+1]={key=stat[1],roles=stat[2],rank=pair.rank,unit=pair.unit}
     break
    end
   end
  end
  if stats[1] then return stats end
 end
 local function bestFood(rows,group,who,role)
  local choices,waiting,result,labels={},{},{},{}
  for _,r in ipairs(rows) do
   local id=r.output
   local needed,level
   if positive(id) then needed,level=eligible(id,who.level,waiting) end
   if needed then
    local found=read(foodBonuses,id)
    if not found then
     local category=group.categories[r.id] or r.category
     for _,stat in ipairs(foodStats) do
      if category==stat[1]..' Food' then
       found={{key=stat[1],roles=stat[2]}}
       break
      end
     end
    end
    for _,e in ipairs(found or {}) do
     if fits(e,who,role) then
      -- Keep verified bonus amounts and level-only estimates in
      -- separate groups. One missing tooltip must not hide a winner.
      local key=e.key..(e.rank and (e.unit or '') or ' by level')
      local bucket=choices[key] or {}
      choices[key]=bucket
      bucket[#bucket+1]={recipe=r,effect=e,required=needed,level=level}
      if not e.rank then bucket.byLevel=true end
      if not bucket.amount or e.rank and e.rank>bucket.amount then bucket.amount=e.rank end
      if not bucket.required or needed>bucket.required or needed==bucket.required and level>bucket.level then
       bucket.required,bucket.level=needed,level
      end
     end
    end
   end
  end
  for _,bucket in pairs(choices) do
   for _,candidate in ipairs(bucket) do
    local r,e=candidate.recipe,candidate.effect
    local wins
    if bucket.byLevel then
     wins=candidate.required==bucket.required and candidate.level==bucket.level
    else wins=e.rank==bucket.amount end
    if wins then
     local label=bucket.byLevel and e.key..' by level' or '+'..e.rank..e.unit..' '..e.key
     labels[r]=labels[r] or {}
     labels[r][#labels[r]+1]=label
    end
   end
  end
  for _,r in ipairs(rows) do
   if labels[r] then
    table.sort(labels[r])
    labels[r]=table.concat(labels[r],' / ')
    result[#result+1]=r
   end
  end
  return result,waiting,labels
 end
 local function strongest(rows,who,role)
  local chosen,waiting,result={},{},{}
  for _,r in ipairs(rows) do
   local id=r.output
   local e=positive(id) and effects[id]
   if e and fits(e,who,role) and eligible(id,who.level,waiting) then
    local old=chosen[e.key]
    if not old or effects[old.output].rank<e.rank then chosen[e.key]=r end
   end
  end
  for _,r in ipairs(rows) do
   local e=positive(r.output) and effects[r.output]
   if e and chosen[e.key]==r then result[#result+1]=r end
  end
  return result,waiting
 end
 function P:BestChoices(b,manual)
  local who=player()
  local group=b.groups[b.group]
  local cooking=group.items[1].skill==185 or group.name=='Cooking'
  local entries={{label='Strongest',mode='strong',hint='Highest usable rank per effect in this list.'},
   {label='My spec',mode='spec',hint='Use the strongest ranks suited to your specialisation.'},
   {label='Choose role',mode='role',hint='Choose a play style yourself, including a hybrid or off-spec.'},
   {label='All versions',mode='all',hint='Restore the complete list for this category or search.'},
   {label='Cancel',mode='cancel',hint='Leave the current list unchanged.'}}
  if cooking then entries[1].hint='Highest usable food bonus per stat. Tied foods stay together.' end
  if manual then
   entries={}
   for i,key in ipairs({'s','a','t','c','h'}) do
    entries[i]={label=roles[key],mode=key,hint='Show the strongest ranks for '..roles[key]..'.'}
   end
   entries[6]={label='Back',mode='cancel',hint='Return to the filter choices.'}
  elseif who and who.role then
   entries[2].hint=who.spec..'  /  '..roles[who.role]..'     Best ranks for your spec.'
  else entries[2].hint='No clear spec detected. Choose a role manually.' end
  b.bestMenu={entries=entries,index=1,manual=manual,cooking=cooking,field=self.searchField,list=b.items,
   detected=who and who.role and who.spec..' / '..roles[who.role] or 'Choose a role'}
  self.topKey='bestMenu';self.repeatAction=nil;self:DrawTools()
 end
 function P:BestAction(t,action,index,retry)
  local b=t.book
  local menu=b.bestMenu
  if not menu or self.tool~=t or self.topKey~='bestMenu' or b.edit or b.miss or b.ranked
   or not self.open or self.tvActionFailed or self.auctionPaused or self.voiceCapture or self.order
   or not self:SearchFieldReady() or self:StudioModal() or menu.field~=self.searchField or menu.list~=b.items then return end
  if action=='left' or action=='right' or action=='up' or action=='down' then
   menu.waiting=nil
   menu.index=(menu.index-1+((action=='left' or action=='up') and -1 or 1))%#menu.entries+1
   menu.notice=nil;self:DrawTools();return
  end
  if action~='select' and action~='close' then return end
  local choice=menu.entries[index or menu.index]
  if not choice then return end
  if menu.waiting and action=='select' and (index or menu.index)==menu.index then return end
  menu.waiting=nil;menu.index=index or menu.index
  local mode=action=='close' and 'cancel' or choice.mode
  if mode=='cancel' then
   if menu.manual then return self:BestChoices(b) end
   self.topKey=nil;b.bestMenu=nil;self:DrawTools();return
  end
  local who=player()
  local function notice(text) menu.notice=text;self:DrawTools() end
  if mode~='all' and not who then return notice('Character level unavailable. Try again or choose All versions.') end
  if mode=='role' or mode=='spec' and not who.role then return self:BestChoices(b,true) end
  local source=b.best and b.best.source or b.items
  local previous=b.best and b.best.previous or b.items[b.row]
  local target=previous
  local rows=source
  if mode~='all' then
   local role=mode=='spec' and who.role or roles[mode] and mode or nil
   local waiting,bonuses
   if menu.cooking then rows,waiting,bonuses=bestFood(source,b.groups[b.group],who,role)
   else rows,waiting=strongest(source,who,role) end
   if next(waiting) then
    if retry then return notice('Some item levels are unavailable. Try again or choose All versions.') end
    menu.waiting=waiting;menu.deadline=GetTime()+3
    for id in pairs(waiting) do read(C_Item and C_Item.RequestLoadItemDataByID,id) end
    return notice('Checking item levels...')
   end
   if #rows==0 then return notice('No usable matches here. Try All versions or another category.') end
   b.best={source=source,previous=previous,level=who.level,label=choice.label,bonuses=bonuses,
    profile=mode=='spec' and who.spec or role and roles[role] or 'Strongest'}
   local e=effects[b.items[b.row].output]
   if e and not menu.cooking then for _,r in ipairs(rows) do if effects[r.output].key==e.key then target=r;break end end end
  else b.best=nil end
  b.items=rows;b.row=1;b.slot=nil;b.right=false;b.bestMenu=nil;b.rankCursor=nil
  for i,r in ipairs(rows) do if r==target then b.row=i;break end end
  self.topKey=nil;self.repeatAction=nil;self.model.stickBlocked=true
  self:LoadBookSelection(t)
 end
end
local function history(p)
 local id=read(UnitGUID,'player')
 if not auctionText(id) then
  p.sessionRecipes=p.sessionRecipes or {}
  return p.sessionRecipes
 end
 local db=p.db
 if type(db.recipeHistory)~='table' then db.recipeHistory={} end
 local all=db.recipeHistory
 if type(all[id])~='table' then all[id]={} end
 return all[id]
end
local function snapshot(id,level,plan)
 if not positive(id) or not plan or secretItem(plan) or type(plan)~='table' or plan.isRecraft
  or plan.recipeID~=id or not auctionText(plan.name) or type(plan.reagentSlotSchematics)~='table' then return end
 local recipe={id=id,name=plan.name,level=level,parts={}}
 if positive(plan.icon) then recipe.icon=plan.icon end
 if positive(plan.quantityMin) and positive(plan.quantityMax) and plan.quantityMax>=plan.quantityMin then
  recipe.yieldMin=plan.quantityMin;recipe.yieldMax=plan.quantityMax
 end
 if positive(plan.outputItemID) then recipe.output=plan.outputItemID end
 for _,slot in ipairs(plan.reagentSlotSchematics) do
  if slot.required and (slot.hiddenInCraftingForm or not positive(slot.quantityRequired) or type(slot.reagents)~='table' or not slot.reagents[1]) then recipe.incomplete=true end
  if slot.required and not slot.hiddenInCraftingForm and positive(slot.quantityRequired)
   and type(slot.reagents)=='table' then
   for _,v in ipairs(slot.reagents) do
    if not positive(v.itemID) or #recipe.parts>=48 then recipe.incomplete=true end
    if positive(v.itemID) and #recipe.parts<48 then
     table.insert(recipe.parts,{item=v.itemID,qty=slot.quantityRequired,alternative=#slot.reagents>1 or nil})
    end
   end
  end
 end
 if #recipe.parts>0 then return recipe end
end
local function recipeFor(id,level)
 local api=C_TradeSkillUI
 if not api or not positive(id) then return end
 local plan=read(api.GetRecipeSchematic,id,false,level)
 return snapshot(id,level,plan)
end
local function capture(p,form)
 local api=C_TradeSkillUI
 if not api or not auctionVisible(form) or read(api.IsTradeSkillLinked) or read(api.IsTradeSkillGuild)
  or read(api.IsNPCCrafting) then return end
 local info=read(form.GetRecipeInfo,form)
 if not info or not positive(info.recipeID) or info.learned==false then return end
 local id=info.recipeID
 local level=read(form.GetCurrentRecipeLevel,form)
 if not positive(level) then level=nil end
 if p.viewedRecipe==id and p.viewedLevel==level then return end
 local r=snapshot(id,level,form.recipeSchematic) or recipeFor(id,level)
 if not r then return end
 if positive(info.icon) then r.icon=info.icon end
 local list=history(p)
 for i=math.min(#list,12),1,-1 do
  if type(list[i])~='table' or list[i].id==id then table.remove(list,i) end
 end
 table.insert(list,1,r);list[13]=nil
 p.viewedRecipe=id;p.viewedLevel=level
end
function P:PollProfession(dt)
 if self.tvActionFailed or InCombatLockdown() then return end
 if self.bookDue and GetTime()>=self.bookDue then
  self.bookDue=nil
  if auctionVisible(ProfessionsFrame) then pcall(self.ReadRecipeBook,self) end
 end
 if not ProfessionsFrame then return end
 self.professionTick=(self.professionTick or 0)+dt
 if self.professionTick<.15 then return end
 self.professionTick=0
 if ProfessionsFrame.IsForbidden and ProfessionsFrame:IsForbidden() then return end
 local page=ProfessionsFrame.CraftingPage
 if page and page.SchematicForm then pcall(capture,self,page.SchematicForm) end
end
local function recipes(p)
 local list,known={},{}
 local function add(r)
  if type(r)~='table' or not positive(r.id) or known[r.id] or not auctionText(r.name) or type(r.parts)~='table' then return end
  known[r.id]=true;list[#list+1]=r
 end
 for i,r in ipairs(history(p)) do
  if i>12 then break end
  add(r)
 end
 local tracked=read(C_TradeSkillUI and C_TradeSkillUI.GetRecipesTracked,false)
 if type(tracked)=='table' then
  for _,id in ipairs(tracked) do
   if positive(id) and not known[id] then add(read(recipeFor,id)) end
  end
 end
 return list
end
local function itemName(id)
 local api=C_Item or {}
 local name=read(api.GetItemNameByID,id) or read(api.GetItemInfo or GetItemInfo,id)
 if auctionText(name) and name:find('%S') then return name end
end
local function counts(row,p)
 local count=read(C_Item and C_Item.GetItemCount or GetItemCount,row.item,false,false,false,false)
 local qty=row.qty
 row.bags=count
 row.ordered,row.bank,row.mail,row.collect,row.bankAge,row.staleBank,row.due=nil,nil,nil,nil,nil,nil,nil
 if p and validAmount(count) then
  -- Recipes preview one batch. Only the combined list and bank allocate
  -- stock across saved plans. Carried items take priority over mail.
  if row.recipeStock and count>=qty then
   row.bank,row.mail,row.collect=0,0,0
  else
   row.ordered=row.recipeStock and p.ordered and p.ordered[row.item] or nil
   count,row.bank,row.mail,row.collect,row.bankAge,row.staleBank,row.due=p:Supply(row.item,count,qty,0,row.recipeStock)
  end
 end
 row.missing=validAmount(count) and math.max(0,qty-count) or nil
 row.checkBank=row.staleBank and positive(row.missing) and not row.alternative and row.staleBank or nil
 local status=row.alternative and 'Option' or row.missing and (row.missing>0 and 'Need '..row.missing or 'Enough') or 'In bags'
 row.price=(row.checkBank and 'Check bank' or status)..'     '..(not row.checkBank and validAmount(count) and count or '?')..' / '..qty
end
function P:RefreshMaterialCounts()
 local t=self.tool
 if t and t.auction=='ahList' then return self:ShoppingList() end
 if not t or t.auction~='ahMaterials' or not self:SearchFieldReady() then return end
 for _,row in ipairs(t.items) do if row.item then counts(row,self) end end
 self:DrawTools()
end
-- Candidate spell IDs only. Verify every recipe with this character in WoW.
local candidates={
[171]={
 2329,2331,2332,2333,2334,2335,2365,3170,3171,3172,3173,3174,3175,3176,3177,3188,
 3230,3448,3449,3450,3451,3452,3453,3454,4508,4942,6617,6618,6624,7179,7183,7255,
 7256,7257,7258,7259,7836,7837,7841,7845,8240,11447,11448,11449,11450,11451,11452,11453,
 11456,11458,11459,11460,11461,11464,11465,11466,11467,11468,11472,11473,11476,11477,11478,11479,
 11480,12609,15833,17187,17551,17552,17553,17554,17555,17557,17559,17560,17561,17562,17563,17564,
 17565,17566,17570,17571,17572,17573,17574,17575,17576,17577,17578,17579,17580,17632,17634,17635,
 17636,17637,17638,21923,22430,22732,22808,24266,24365,24366,24367,24368,25146,26277,426607,435969,
 435971,439960,446226,446851,448085,1213544,1213546,1213548,1213552,1213559,1213563,1213565,1213571,1230564,1231583,1244421,
 1244645,1244646,1244647,1244648,1245246,1245250,1249630,1249631,1249632,1249633,1250775,1250776,1250777,1250778,1250779,1250780,
 1250781,1250782,1250783,1250784,1250785,1250786,1250787,1250788,1250789,1250790,1250791,1250792,1250793,1250794,1250795,1250796,
 1250797,1250798,1250799,1250800,1250801,1250802,1251729,1251730,1251731,1251732,1251733,1251734,1251735,1251736,1251737,1251738,
 1251739,1251740,1251741,1251742,1251743,1251744,1251745,1251747,1251748,1251749,1251751,1251752,1251753,1263005,1263078,1293559,
 1293560,1293561,1293562,1317279,
},
[185]={
 818,2538,2539,2540,2541,2542,2543,2544,2545,2546,2547,2548,2549,2795,3370,3371,
 3372,3373,3376,3377,3397,3398,3399,3400,4094,6412,6413,6414,6415,6416,6417,6418,
 6419,6499,6500,6501,7213,7751,7752,7753,7754,7755,7827,7828,8238,8604,8607,9513,
 13028,15853,15855,15856,15861,15863,15865,15906,15910,15915,15933,15935,18238,18239,18240,18241,
 18242,18243,18244,18245,18246,18247,20626,20916,21143,21144,21175,22480,22761,24418,24801,25659,
 25704,25954,470359,470370,1225758,1225759,1225760,1225762,1225763,1229737,1247741,1249957,1249958,1249959,1249960,1249961,
 1249962,1249963,1249964,1249965,1249966,1249967,1249968,1250142,1250143,1250144,1250145,1250146,1250147,1250148,1250149,1250150,
 1250151,1250152,1250153,1250154,1250155,1250156,1250157,1250158,1252566,1255241,1262978,1263067,1270632,1270633,1270635,1283400,
 1291341,1294014,1295805,1295834,1319313,
},
[197]={
 2385,2386,2387,2389,2392,2393,2394,2395,2396,2397,2399,2401,2402,2403,2406,2963,
 2964,3755,3757,3758,3813,3839,3840,3841,3842,3843,3844,3845,3847,3848,3849,3850,
 3851,3852,3854,3855,3856,3857,3858,3859,3860,3861,3862,3863,3864,3865,3866,3868,
 3869,3870,3871,3872,3873,3914,3915,6521,6686,6688,6690,6692,6693,6695,7623,7624,
 7629,7630,7633,7636,7639,7643,7892,7893,8465,8467,8483,8489,8758,8760,8762,8764,
 8766,8770,8772,8774,8776,8778,8780,8782,8784,8786,8789,8791,8793,8795,8797,8799,
 8802,8804,12044,12045,12046,12047,12048,12049,12050,12052,12053,12055,12056,12059,12060,12061,
 12062,12063,12064,12065,12066,12067,12068,12069,12070,12071,12072,12073,12074,12075,12076,12077,
 12078,12079,12080,12081,12082,12083,12084,12085,12086,12087,12088,12089,12090,12091,12092,12093,
 18401,18402,18403,18404,18405,18406,18407,18408,18409,18410,18411,18412,18413,18414,18415,18416,
 18417,18418,18419,18420,18421,18422,18423,18424,18434,18436,18437,18438,18439,18440,18441,18442,
 18444,18445,18446,18447,18448,18449,18450,18451,18452,18453,18454,18455,18456,18457,18458,18560,
 19435,20848,20849,21945,22759,22813,22866,22867,22868,22869,22870,22902,23662,23663,23664,23665,
 23666,23667,24091,24092,24093,24901,24902,24903,26085,26086,26087,26403,26407,27658,27659,27660,
 27724,27725,28205,28207,28208,28209,28210,28480,28481,28482,44950,44958,428424,429351,435610,435827,
 435841,435848,439085,439086,439088,439091,439093,439094,439097,439098,439100,439102,446193,446194,446195,461692,
 461708,461727,461747,461750,461752,462282,463972,1213527,1213530,1213532,1213534,1213536,1213538,1213540,1213740,1213742,
 1213744,1214173,1214306,1214307,1223760,1223762,1223764,1223766,1223768,1223770,1223772,1224607,1224608,1224609,1224610,1224611,
 1224612,1224613,1224614,1227723,1227724,1229504,1257013,1257017,1257368,1257369,1257370,1257371,1257372,1257373,1257374,1257375,
 1257376,1257377,1257378,1257379,1257380,1257381,1257382,1257383,1257384,1257385,1257386,1257387,1257388,1257389,1257390,1257391,
 1257392,1257393,1257394,1257395,1257396,1257397,1257398,1257399,1257400,1257401,1257402,1257403,1257404,1257405,1257406,1257407,
 1257408,1257409,1257410,1257411,1257412,1257413,1257414,1257415,1257416,1257417,1257418,1257419,1257420,1257421,1257422,1257423,
 1257424,1257425,1257426,1257427,1257428,1257429,1257430,1257431,1257432,1257433,1257434,1257435,1257436,1257437,1257438,1257439,
 1257440,1257441,1257442,1257443,1257444,1257445,1257446,1257447,1257448,1257449,1257450,1257451,1257452,1257453,1257454,1257455,
 1257456,1257457,1257458,1257459,1257460,1257461,1257462,1257463,1257464,1257465,1257466,1257467,1257468,1257469,1257470,1257471,
 1257472,1257473,1257474,1257475,1257476,1257477,1257478,1257479,1257480,1257481,1257482,1257483,1257484,1257485,1257486,1257487,
 1257488,1257489,1257490,1257491,1257492,1257493,1257494,1257495,1263032,1263080,1263425,1292941,1292942,1292943,1292944,1292957,
 1292958,1292959,1292960,1292961,1292962,1292963,1292964,1292977,1292978,1292979,1292980,1297120,1297121,1297122,1297123,1297124,
 1297125,1301439,1301440,1301441,1301442,1301443,1301444,1301463,1301464,1301465,1301466,1301468,1301469,1301532,1301533,1301540,
 1301541,1306540,1306541,1306542,1306543,1306544,1306545,
},
}
-- Keep this character's complete learned books across visits, without
-- opening a native window, changing a filter or retaining any frames.
local function owned(api)
 return api and not read(api.IsTradeSkillLinked) and not read(api.IsTradeSkillGuild) and not read(api.IsNPCCrafting)
end
local function library(p)
 local guid=read(UnitGUID,'player')
 if not auctionText(guid) then return {} end
 local db=p.db
 if type(db.recipeBooks)~='table' then db.recipeBooks={} end
 if type(db.recipeBooks[guid])~='table' then db.recipeBooks[guid]={} end
 return db.recipeBooks[guid]
end
local function art(r,info)
 local function icon(n) if positive(n) and n~=134400 then return n end end
 local item=positive(r.output) and icon(read(C_Item and C_Item.GetItemIconByID,r.output))
 return item or icon(info and info.icon) or icon(r.icon)
  or icon(read(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,r.id))
end
local function categoryName(info)
 if not info or not positive(info.categoryID) then return end
 local v=read(C_TradeSkillUI.GetCategoryInfo,info.categoryID)
 local name=type(v)=='table' and v.name or v
 if auctionText(name) then return name end
end
local function describe(r,info,skill,title)
 r.category=categoryName(info) or r.category
 local prof=not skill and read(C_TradeSkillUI.GetProfessionInfoByRecipeID,r.id)
 r.skill=skill or r.skill or prof and prof.professionID
 r.profession=title or r.profession or prof and prof.professionName
 r.icon=art(r,info)
 return r
end
local function learned(id,skill,title,fromBook)
 local api=C_TradeSkillUI
 local info=read(api.GetRecipeInfo,id)
 if info and (info.recipeID~=id or info.disabled) then return end
 if fromBook then
  if not info or info.learned~=true then return end
 elseif read(IsPlayerSpell,id)~=true and not (info and info.learned==true) then return end
 local r=recipeFor(id)
 if r then return describe(r,info,skill,title) end
end
function P:ReadRecipeBook()
 local api=C_TradeSkillUI
 if not owned(api) or not api.GetRecipeInfo or read(api.IsDataSourceChanging) then return end
 local base=read(api.GetBaseProfessionInfo)
 if not base or not positive(base.professionID) or not auctionText(base.professionName) then return end
 local ids=read(api.GetAllRecipeIDs)
 if type(ids)~='table' or #ids==0 or #ids>5000 then return end
 local result={}
 for _,id in ipairs(ids) do
  if positive(id) then
   local r=read(learned,id,base.professionID,base.professionName,true)
   if r then result[#result+1]=r end
  end
 end
 local books=library(self)
 local old=books[base.professionID]
 if #result>0 and (not old or #result>=#old or read(api.IsTradeSkillReady)==true) then
  books[base.professionID]=result;self.craftSpells=nil
 end
end
local function index(p)
 local api=C_TradeSkillUI
 local result,seen,skills={}, {}, {}
 local function add(r)
  if type(r)~='table' or not positive(r.id) or seen[r.id] or not auctionText(r.name) or type(r.parts)~='table' or #r.parts==0 then return end
  seen[r.id]=true
  result[#result+1]=r
 end
 local function profession(skill,name)
  if positive(skill) and auctionText(name) then skills[skill]=name end
 end
 if GetProfessions and GetProfessionInfo then
  local function ranks(...)
   for i=1,select('#',...) do
    local pos=select(i,...)
    if pos then
     local ok,name,_,_,_,_,_,skill=pcall(GetProfessionInfo,pos)
     if ok then profession(skill,name) end
    end
   end
  end
  pcall(function() ranks(GetProfessions()) end)
 end
 for _,skill in ipairs(read(api.GetAllProfessionTradeSkillLines) or {}) do
  local info=read(api.GetProfessionInfoBySkillLineID,skill)
  if info and positive(info.skillLevel) then profession(skill,info.professionName) end
 end
 local books=library(p)
 for skill,book in pairs(books) do
  if positive(skill) and type(book)=='table' and (not next(skills) or skills[skill]) then
   for _,r in ipairs(book) do
    -- Older saved books may lack output or yield. Only upgrade a recipe
    -- when the player's own current schematic supplies that information.
    if type(r)=='table' and positive(r.id) and owned(api) and (not r.output or not r.yieldMin or not r.yieldMax) then
     local live=read(learned,r.id,skill,skills[skill] or r.profession)
     if live and live.output and live.yieldMin and live.yieldMax then add(live) end
    end
    add(r)
   end
  end
 end
 if owned(api) then
  for _,r in ipairs(recipes(p)) do
   local info=read(api.GetRecipeInfo,r.id)
   if not info or info.learned~=false or read(IsPlayerSpell,r.id) then
    read(describe,r,info)
    if not r.skill then
     for skill,ids in pairs(candidates) do
      for _,id in ipairs(ids) do if id==r.id then r.skill=skill;break end end
     end
    end
    if r.skill then
     r.profession=r.profession or skills[r.skill] or ({[171]='Alchemy',[185]='Cooking',[197]='Tailoring'})[r.skill]
     profession(r.skill,r.profession)
    end
    add(r)
   end
  end
  -- Discover each book independently, even with a different profession open.
  for skill,spell in pairs({[171]=2259,[185]=2550,[197]=3908}) do
   if not skills[skill] and read(IsPlayerSpell,spell) then
    profession(skill,({[171]='Alchemy',[185]='Cooking',[197]='Tailoring'})[skill])
   end
  end
  local tried={}
  for skill,name in pairs(skills) do
   local function check(id)
    if not positive(id) or tried[id] or seen[id] then return end
    tried[id]=true
    add(read(learned,id,skill,name))
   end
   for _,id in ipairs(read(api.GetProfessionSpells,skill) or {}) do check(id) end
   for _,id in ipairs(candidates[skill] or {}) do
    if not IsPlayerSpell or read(IsPlayerSpell,id) then check(id) end
   end
  end
 end
 local groups,byName={},{}
 for _,r in ipairs(result) do
  local name=auctionText(r.profession) and r.profession or 'Recipes'
  local group=byName[name]
  if not group then
   group={name=name,items={},categories={}}
   byName[name]=group;groups[#groups+1]=group
  end
  group.items[#group.items+1]=r
  if auctionText(r.category) then group.categories[r.id]=r.category
  elseif owned(api) then group.categories[r.id]=read(categoryName,read(api.GetRecipeInfo,r.id)) end
 end
 table.sort(groups,function(a,b) return a.name<b.name end)
 for _,g in ipairs(groups) do
  table.sort(g.items,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end)
 end
 return groups
end
-- Use the game's localized labels where present. Closed books may only
-- supply a name and a schematic, so keep every recipe reachable by name.
local kinds={
 {'Transmutes','transmut'}, {'Elixirs','elixir'}, {'Potions','potion'},
 {'Flasks','flask'}, {'Oils','oil'}, {'Draughts','draught'},
 {'Bags','bag','pouch','satchel'}, {'Cloth','bolt of','cloth roll'},
 {'Bandages','bandage'}, {'Armour','robe','boots','gloves','vest','belt','pants','cape','cloak'},
 {'Fish','fish','salmon','snapper','trout','cod','stewed eel'},
 {'Soups','soup','stew','broth','chowder'}, {'Drinks','tea','juice','brew'}
}
local function category(g,r)
 if g.categories[r.id] then return g.categories[r.id] end
 local name=r.name:lower()
 for _,kind in ipairs(kinds) do
  for i=2,#kind do if name:find(kind[i],1,true) then return kind[1] end end
 end
 if r.skill~=171 and #g.items>15 and name:find('^[a-z]') then
  local first=name:sub(1,1)
  return first<'g' and 'A - F' or first<'n' and 'G - M' or first<'t' and 'N - S' or 'T - Z'
 end
 return 'Other'
end
local function preferences(p)
 local guid=read(UnitGUID,'player')
 local db=p.db
 if type(db.materialPrefs)~='table' then db.materialPrefs={} end
 local store,key=db.materialPrefs,guid
 if not auctionText(guid) then store,key=p,'sessionMaterialPrefs' end
 if type(store[key])~='table' then store[key]={} end
 local v=store[key]
 for _,k in ipairs({'pins','recent','tabs','rows','plan'}) do if type(v[k])~='table' then v[k]={} end end
 return v
end

-- Only explicitly pinned search terms are saved, separately per character.
function P:SearchPins()
 local state=preferences(self)
 if type(state.searchPins)~='table' then state.searchPins={} end
 return state.searchPins
end
function P:ToggleSearchPin(t)
 local f=self.searchField
 if self.tool~=t or t.empty or not f or not self:SearchFieldReady() or self:StudioModal() then return end
 local label=t.items[t.index].label
 if not auctionText(label) or self:HasVoiceRecord(label) then return end
 local pins=self:SearchPins()
 local remove=false
 for i=#pins,1,-1 do
  if pins[i]==label then table.remove(pins,i);remove=true end
 end
 if not remove then
  if #pins>=24 then t.notice='24 pinned searches. Unpin one first.';self:DrawTools();return end
  table.insert(pins,1,label)
 end
 f.matchCache=nil
 self:AuctionList('ahRecent')
 local nextTool=self.tool
 if not nextTool or nextTool.auction~='ahRecent' then return end
 for i,row in ipairs(nextTool.items) do
  if row.label==label then nextTool.index=i;f.positions.ahRecent=i;break end
 end
 self:DrawTools()
end
-- Material totals are derived from this character's craft quantities.
-- Keep the saved recipe book, searches, pins and order safeguards intact.
-- Save a single request without discarding other confirmed recipes.
local function queuePickup(state,id,n)
 if not positive(id) then return end
 if type(state.bankQueue)~='table' then state.bankQueue={} end
 state.bankQueue[id]=positive(n) and n<=999 and {qty=n,at=read(time)} or nil
end
local function pickupReady(v,now)
 return type(v)=='table' and positive(v.qty) and v.qty<=999
  and validAmount(now) and validAmount(v.at) and now>=v.at and now-v.at<86400
end
local function fixedParts(r)
 if r.incomplete or not r.parts or #r.parts==0 then return false end
 for _,part in ipairs(r.parts) do
  if part.alternative or not positive(part.item) or not positive(part.qty) then return false end
 end
 return true
end
-- An ingredient order must use the same eligibility rule as Save plan.
function P:CanQueueRecipe(r)
 return fixedParts(r)
end
-- Pickup quantities can change independently of saved plans, for example
-- when a craft finishes. Review exactly what the shopping list displayed.
local function snapshotPlans(state)
 local saved={plan={},queue={},count=0}
 for id,n in pairs(state.plan) do saved.plan[id]=n;saved.count=saved.count+1 end
 if type(state.bankQueue)=='table' then
  for id,v in pairs(state.bankQueue) do
   if type(v)=='table' then saved.queue[id]={qty=v.qty,at=v.at} end
  end
 end
 return saved
end
local function samePlans(saved,state)
 for id,n in pairs(saved.plan) do if state.plan[id]~=n then return false end end
 for id,n in pairs(state.plan) do if saved.plan[id]~=n then return false end end
 local queue=type(state.bankQueue)=='table' and state.bankQueue or {}
 for id,v in pairs(saved.queue) do
  local entry=queue[id]
  if type(entry)~='table' or v.qty~=entry.qty or v.at~=entry.at then return false end
 end
 for id,v in pairs(queue) do if type(v)=='table' and not saved.queue[id] then return false end end
 return true
end
function P:ReviewShoppingList(queue)
 local f,t=self.searchField,self.tool
 if not self.open or not f or not t or t.auction~='ahList' or not t.canClear or self.order
  or self.voiceCapture or not self:SearchFieldReady() or self:StudioModal() or InCombatLockdown() then return end
 local state=preferences(self)
 if state~=t.prefs or queue and not t.canQueue then return end
 local saved,plan=t.savedPlans,state.plan
 local function changed()
  self:ShoppingList(false)
  self:VoiceChannelNotice('Plans or pickups changed. Review the list again.')
 end
 if not saved or not samePlans(saved,state) then changed();return end
 local count=saved.count
 if count==0 then return end
 local entries={}
 local function finish(confirm)
  if not self.open or not self.tool or self.tool.items~=entries or self.searchField~=f or self.order
   or self.voiceCapture or InCombatLockdown() or self:StudioModal() or not self:SearchFieldReady() then return end
  if confirm then
   if preferences(self)~=state or state.plan~=plan or not samePlans(saved,state) then changed();return end
   if queue then
    if not validAmount(read(time)) then self:ShoppingList(false);return end
    for id in pairs(saved.plan) do queuePickup(state,id,t.queuePlans[id]) end
    self:ShoppingList(false)
    return
   end
   state.plan={};state.resumeItem=nil;state.bankQueue=nil
   f.lastCraft=nil;f.lastMaterial=nil;f.lastPickup=nil;f.buyOnly=nil;f.matchCache=nil
   f.job=nil;f.materialIDs=nil
   self:ShoppingList(false)
  else
   self:ShoppingList()
  end
 end
 entries[1]=entry(queue and 'Cancel' or 'Keep list',function() finish(false) end)
 entries[2]=entry(queue and 'Queue all' or 'Clear list',function() finish(true) end)
 entries[2].plans=count;entries[2].queueCount=queue and t.queueCount
 if queue then
  local total=0
  for _,qty in pairs(t.queuePlans) do total=total+qty end
  entries[2].craftTotal=total
 end
 self:Tools(queue and 'Bank pickup' or 'Clear shopping list?',entries,false,function() finish(false) end,'ahClear')
end
local function planned(state,id)
 local n=state.plan[id]
 if positive(n) and n<=999 then return n end
end
function P:TogglePlanPickup(t)
 local f=self.searchField
 if not self.open or not t or self.tool~=t or t.auction~='ahList' or self.topKey or t.review
  or not f or not f.planRecipes or not self:SearchFieldReady() or self.order or self.voiceCapture
  or self.tvActionFailed or InCombatLockdown() or self:StudioModal() then return end
 local row=t.items[t.index]
 if not row or not row.pickupAction then return end
 local state,id,now=preferences(self),row.recipeID,read(time)
 if not validAmount(now) or state~=t.prefs then return end
 local previous=type(state.bankQueue)=='table' and state.bankQueue[id]
 -- Refresh a stale row without reversing a newer pickup decision.
 if planned(state,id)~=row.crafts or t.queuePlans[id]~=row.crafts
  or (pickupReady(previous,now)==true)~=row.queued or previous~=row.queueEntry
  or row.queued and (previous.qty~=row.pickupQty or previous.at~=row.pickupAt) then
  self:ShoppingList();return
 end
 queuePickup(state,id,not row.queued and row.crafts or nil)
 self:ShoppingList()
end
-- The field planner and the auction desk share one allocation pass. Only
-- the desk supplies a search field and builds actionable auction rows.
local function combinedPlans(self,state,groups,f)
 local totals,uses,seen,list={},{},{},{}
 local count,alternatives=0,false
 local queuePlans,queueCount,queued,now={},0,0,read(time)
 for _,group in ipairs(groups) do
  for _,r in ipairs(group.items) do
   local id=r.id
   local n=planned(state,id)
   if n and not seen[id] then
    count=count+1;seen[id]=true
    if fixedParts(r) then
     queuePlans[id]=n;queueCount=queueCount+1
     if type(state.bankQueue)=='table' and pickupReady(state.bankQueue[id],now) then queued=queued+1 end
    end
    if f and f.planRecipes then
     local previous=type(state.bankQueue)=='table' and state.bankQueue[id]
     local ready=pickupReady(previous,now)==true
     local action=queuePlans[id] and (ready and 'Unqueue' or 'Queue')
     list[#list+1]={recipeID=id,label=r.name,profession=group.name,crafts=n,
      queued=ready,queueEntry=previous,pickupAction=action,pickupQty=ready and previous.qty,pickupAt=ready and previous.at,
      orderLabel=action and ((ready and '|cff7debb0Queued|r' or 'Saved')..'   x'..(ready and previous.qty or n)) or ('Check   x'..n),
      price=group.name..'     x '..n,result={browse=true,icon=art(r)},run=function()
      if self.searchField==f and self:SearchFieldReady() then self:OpenRecipeBook(id) end
     end}
    end
    for _,v in ipairs(r.parts) do
     if v.alternative then alternatives=true
     elseif positive(v.item) and positive(v.qty) then
      totals[v.item]=(totals[v.item] or 0)+v.qty*n
      local parts=uses[v.item] or {};uses[v.item]=parts
      local part=parts[#parts]
      if not part or part.id~=id then
       part={id=id,name=r.name,crafts=n,each=0,icon=art(r)}
       parts[#parts+1]=part
      end
      part.each=part.each+v.qty
     end
    end
   end
  end
 end
 local unavailable=false
 for id in pairs(state.plan) do if planned(state,id) and not seen[id] then unavailable=true end end
 local supply={total=0,bags=0,bank=0,bought=0,mail=0,due=0,buy=0,check=0}
 return {totals=totals,uses=uses,plans=list,count=count,alternatives=alternatives,unavailable=unavailable,
  queuePlans=queuePlans,queueCount=queueCount,queued=queued,supply=supply}
end
local function allocateMaterial(self,row,supply)
  local id,qty=row.item,row.qty
  local before,check=supply.buy,supply.check
  counts(row,self)
  -- Count only the portion of each source allocated to the combined plan.
  -- Mail includes purchases awaiting delivery. A stale bank scan never
  -- contributes to collection quantities.
  local fromMail=row.missing and math.min(row.mail or 0,math.max(0,qty-row.bags)) or 0
  local fromBank=row.collect or 0
  supply.total=supply.total+qty
  local order=self.ordered and self.ordered[id]
  if row.missing then
   local waiting,allocated=fromMail,fromBank
   -- A confirmed order can be newer than the saved inbox. Supply already
   -- counts waiting receipts, so never add the same payment a second time.
   if order and order.confirmed and positive(order.qty) then
    waiting=math.min(qty-math.min(qty,row.bags),math.max(waiting,order.qty))
    allocated=math.min(fromBank,qty-math.min(qty,row.bags)-waiting)
   end
   supply.bags=supply.bags+math.min(qty,row.bags)
   supply.bank=supply.bank+allocated
   local arrived=self:AllocateMail(row.mail,row.due,fromMail)
   supply.bought=supply.bought+waiting
   supply.mail=supply.mail+arrived
   supply.due=supply.due+waiting-arrived
   local left=math.max(0,qty-row.bags-allocated-waiting)
   if row.checkBank or order and not order.confirmed then supply.check=supply.check+left
   else supply.buy=supply.buy+left end
  else supply.check=supply.check+qty end
  return fromBank,fromMail,supply.buy-before,supply.check-check
end
function P:ShoppingList(recipesView,returnFrom)
 local f=self.searchField
 if not self.open or not f or not f.auction or not self:SearchFieldReady() or self:StudioModal() then return end
 f.positions=f.positions or {}
 -- A refresh is distinct from deliberately switching between the list
 -- and its recipes. Inventory and late item names can reorder either view.
 local prev=returnFrom or recipesView==nil and self.tool and self.tool.auction=='ahList' and self.tool
 local pickups=recipesView=='pickups' or recipesView==nil and prev and prev.pickups or false
 if returnFrom then f.planRecipes=false end
 local selected=prev and prev.items[prev.index]
 local header=not returnFrom and prev and self.topKey or nil
 local restore
 if recipesView~=nil then
  if pickups then restore=f.lastPickup elseif recipesView then restore=f.lastCraft else restore=f.lastMaterial end
  f.planRecipes=recipesView==true;f.positions.ahList=1
 end
 local state=preferences(self)
 local groups=f.groups or read(index,self) or {}
 if groups[1] then f.groups=groups end
 local data=combinedPlans(self,state,groups,f)
 local totals,uses,list,loading=data.totals,data.uses,data.plans,{}
 local count,alternatives,unavailable=data.count,data.alternatives,data.unavailable
 local queuePlans,queueCount,queued=data.queuePlans,data.queueCount,data.queued
 local stocked,kinds,submitted,collect,mail,due=0,0,0,0,0,0
 -- Allocate each required unit once across all plans, before filtering the list.
 local supply=data.supply
 if not f.planRecipes and not pickups and not restore and not prev then restore=state.resumeItem end
 for id,qty in pairs(totals) do
  kinds=kinds+1
  local row={item=id,qty=qty,uses=uses[id],result={browse=true,icon=read(C_Item and C_Item.GetItemIconByID,id)}}
  local fromBank,fromMail=allocateMaterial(self,row,supply)
  if fromBank>0 then collect=collect+1 end
  if fromMail>0 then
   local arrived,waiting=self:AllocateMail(row.mail,row.due,fromMail)
   if arrived>0 then mail=mail+1 end
   if waiting>0 then due=due+1 end
  end
  if row.missing==0 then stocked=stocked+1 end
  if not f.planRecipes and (pickups and (fromBank>0 or fromMail>0) or not pickups and row.missing~=0) then
   row.label=itemName(id)
   if not row.label then
    loading[id]=true;row.label='Loading item...'
    f.requestedItems=f.requestedItems or {}
    if not f.requestedItems[id] then f.requestedItems[id]=true;read(C_Item and C_Item.RequestLoadItemDataByID,id) end
   end
   if pickups then
    row.pickup=true;row.fromMail=fromMail;row.fromBank=fromBank
    -- This view has no price lookup or purchase action, even for rows
    -- also present on the missing materials tab.
    row.run=function()
     local t=self.tool
     if t and t.items[t.index]==row and self.searchField==f then self:ShoppingUses(t) end
    end
   else
    row.orderRecord=self.ordered and self.ordered[id]
    if row.orderRecord then submitted=submitted+1;row.orderLabel=row.orderRecord.confirmed and 'Check mail' or 'Check order' end
    row.run=function()
     if self.searchField~=f or not self:SearchFieldReady() then return end
     if self.ordered and self.ordered[id] then return self:ShoppingUses(self.tool) end
     local before=row.missing
     counts(row,self)
     if before~=row.missing or itemName(row.item)~=row.label or not self.model:Accepts(row.label) then
      self:ShoppingList();return
     end
     if f.market then return self:RequestMarket(row.label,row.item,not row.alternative and row.qty or nil,true) end
     self.model.stickBlocked=true;self:CloseTools();self:SetText(row.label)
     if self.searchField==f and self:GetText()==row.label then self:ApplySearchField() end
    end
   end
   list[#list+1]=row
  end
 end
 table.sort(list,function(a,b) return a.label<b.label end)
 if not f.planRecipes and not pickups then
  if submitted==0 then f.buyOnly=nil end
  if f.buyOnly then
   for i=#list,1,-1 do if list[i].orderRecord then table.remove(list,i) end end
  end
  rememberNames(f,list,'Shopping List')
 end
 if pickups and #list==0 then
  list[1]=entry('Back to materials',function() self:ShoppingList(false) end)
 elseif #list==0 or f.planRecipes then
  list[#list+1]=entry('Add a recipe',function() self:AuctionList('ahMaterials') end)
 end
 self:HideBagDetail()
 local pos=math.min(#list,f.positions.ahList or 1)
 local review=prev and prev.review
 if restore then
  for j,row in ipairs(list) do
   if (row.recipeID or row.item)==restore then pos=j;break end
  end
 end
 if selected then
  local found
  for j,row in ipairs(list) do
   -- Ingredients use item IDs, plans use spell IDs. Only the Add a recipe
   -- row lacks both, so its position can also change without losing focus.
   if row.item==selected.item and row.recipeID==selected.recipeID then found=j;break end
  end
  if found then pos=found else review=true end
 end
 -- Replace the tool so that a button held through this refresh cannot
 -- activate a different item on release. Preserve the header independently.
 self:Tools('Shopping List',list,false,pickups and function() self:ShoppingList(false) end or nil,'ahList')
 local t=self.tool
 if not t or t==prev or t.auction~='ahList' then return end
 self.topKey=header
 if returnFrom then t.returnWheel=returnFrom.returnWheel end
 t.lastListTab=prev and prev.lastListTab
 t.index=pos;f.positions.ahList=pos
 t.review=review
 t.loadingItems=loading
 t.prefs=state;t.submitted=submitted;t.hiddenOrders=f.buyOnly and submitted or 0
 t.incomplete=alternatives or unavailable or submitted>0
 t.supply=supply
 t.planCount=count;t.stocked=stocked;t.kinds=kinds;t.collect=collect;t.mail=mail;t.due=due
 t.pickups=pickups;t.hasPickups=pickups or collect>0 or mail>0 or due>0
 if not t.hasPickups and self.topKey=='pickups' then self.topKey='missing' end
 if not t.hasPickups and t.lastListTab=='pickups' then t.lastListTab='missing' end
 t.canQueue=count>1 and queueCount>0
 t.queuePlans=queuePlans;t.queueCount=queueCount;t.queuedCount=queued
 if not t.canQueue and self.topKey=='queueAll' then self.topKey='missing' end
 if not t.canQueue and t.lastListTab=='queueAll' then t.lastListTab='missing' end
 t.canClear=next(state.plan)~=nil
 if t.canClear then t.savedPlans=snapshotPlans(state) end
 if not t.canClear and self.topKey=='clearList' then self.topKey='missing' end
 t.notice=unavailable and 'Some recipes unavailable. Check your professions.' or alternatives and 'Alternative ingredients excluded. Check Recipes.'
 self:DrawTools()
end
local function current(b)
 return b.items[b.row],b.groups[b.group]
end
local function selectTab(b,i,id)
 b.best=nil;b.bestMenu=nil
 local tab=b.tabs[i]
 local rows=b.state.rows[b.groups[b.group].name]
 local target=id or type(rows)=='table' and rows[tab.key]
 b.ranked=nil;b.rankedSales=nil;b.previousTop=nil;b.items=tab.items;b.tab=i;b.row=1;b.slot=nil;b.lastTab=nil
 for j,r in ipairs(b.items) do if r.id==target then b.row=j;break end end
end
local function filterText(value)
 local lower=read(strlower,value) or value:lower()
 return lower:gsub('[%s%p]+',' '):match('^%s*(.-)%s*$')
end
local function matchScore(name,query)
 if name==query then return 0 end
 if name:find(query,1,true)==1 then return 1 end
 if (' '..name):find(' '..query,1,true) then return 2 end
 if name:find(query,1,true) then return 3 end
 local score=4
 for part in query:gmatch('%S+') do
  if not name:find(part,1,true) then
   local found=false
   for word in name:gmatch('%S+') do
    if near(part,word) then found=true;break end
   end
   if not found then return end
   score=score+1
  end
 end
 return score
end
local function matchesFor(e,text)
 if text==e.text then return e.matches end
 local q=filterText(text)
 local matches,scores={},{}
 for _,r in ipairs(e.group.items) do
  local score
  if q~='' then score=matchScore(filterText(r.name),q)
  elseif not text:match('%S') then score=0 end
  if score then matches[#matches+1]=r;scores[r]=score end
 end
 if q~='' then
  table.sort(matches,function(a,b)
   if scores[a]~=scores[b] then return scores[a]<scores[b] end
   if #a.name~=#b.name then return #a.name<#b.name end
   if a.name~=b.name then return a.name<b.name end
   return a.id<b.id
  end)
 end
 e.text,e.matches=text,matches
 return matches
end
function P:RecipeMatches()
 return matchesFor(self.searchField.recipeEdit,self:GetText())
end
local function buildTabs(b,id)
 local g=b.groups[b.group]
 local state=b.state
 local tabs={{key='all',label='All',items=g.items}}
 local cats,byID,pins,recent={},{},{},{}
 for _,r in ipairs(g.items) do
  byID[r.id]=r
  if state.pins[r.id] then pins[#pins+1]=r end
  local label=category(g,r)
  if not cats[label] then
   cats[label]={key='cat:'..label,label=label,items={}}
   tabs[#tabs+1]=cats[label]
  end
  local a=cats[label].items;a[#a+1]=r
 end
 if #tabs==2 then tabs[2]=nil end
 table.sort(tabs,function(a,c)
  if a.key=='all' or c.key=='all' then return c.key~='all' end
  if #a.items~=#c.items then return #a.items>#c.items end
  return a.label<c.label
 end)
 if #pins>0 then table.insert(tabs,2,{key='pins',label='Pinned',items=pins}) end
 for _,key in ipairs(state.recent) do
  if byID[key] then recent[#recent+1]=byID[key] end
  if #recent==10 then break end
 end
 if #recent>0 then tabs[#tabs+1]={key='recent',label='Recent',items=recent} end
 if b.filter then table.insert(tabs,1,b.filter) end
 b.tabs=tabs
 local pos=1
 for i,tab in ipairs(tabs) do if tab.key==state.tabs[g.name] then pos=i end end
 selectTab(b,b.filter and 1 or pos,id)
end

local function planPriority(book)
 local state=book.state
 local priority,seen={},{}
 for _,group in ipairs(book.groups) do
  for _,r in ipairs(group.items) do
   if planned(state,r.id) and not seen[r.id] then
    priority[#priority+1]=r;seen[r.id]=true
   end
  end
 end
 local order=type(state.planOrder)=='table' and state.planOrder or {}
 table.sort(priority,function(x,y)
  local a,b=tonumber(order[x.id]) or 0,tonumber(order[y.id]) or 0
  return a<b or a==b and x.id<y.id
 end)
 return priority
end

local function storePlan(state,r,n,planOnly)
 local id=r.id
 if type(state.planOrder)~='table' then state.planOrder={} end
 if n==0 then state.planOrder[id]=nil
 elseif not planned(state,id) then
  state.planSeq=(tonumber(state.planSeq) or 0)+1
  state.planOrder[id]=state.planSeq
 end
 state.plan[id]=n>0 and n or nil
 -- Keep plans with unresolved alternatives out of automatic pickup.
 -- One invalid request would prevent a safe pickup of the other plans.
 queuePickup(state,id,not planOnly and fixedParts(r) and n or nil)
end
local function savePlan(b,id,n)
 local recipe=current(b)
 if recipe.id==id then storePlan(b.state,recipe,n) end
end
-- Plan in an ordinary PadChat menu. No auction visit, focus transfer,
-- search job, text mutation or order is created by these pages.
function P:WorldShoppingList(back)
 local model=self.model
 local function ready()
  return self.open and model==self.model and not model.numeric and not model.fix
   and not (self.searchField or self.auctionOpen or self.bankOpen or self.invitePicking
    or self.voiceDraft or self.voiceCapture or self.order or self.tvActionFailed or self.controllerHandoff
    or self.uxModal or self:StudioModal() or self:TradeActive() or InCombatLockdown() or GetCurrentKeyBoardFocus())
 end
 if not ready() then return end
 local state,groups=preferences(self),read(index,self) or {}
 local home,professions,recipes,adjust,materials
 local function add(rows,label,preview,hint,run,icon)
  local item={label=label,planPreview=preview,editHint=hint,result=icon and {browse=true,icon=icon}}
  item.run=function()
   local t=self.tool
   if ready() and t and t.items==rows and t.items[t.index]==item and preferences(self)==state then run() end
  end
  rows[#rows+1]=item
 end
 local function page(title,rows,previous,pos)
  rows.planTitle='Shopping List'
  self:Tools(title,rows,false,previous,nil,nil,nil,math.min(pos or 1,#rows))
 end
 local function costText(cost,age)
  if not cost then return 'Check prices at the Auction House' end
  local ago=age>=86400 and math.floor(age/86400)..'d' or age>=3600 and math.floor(age/3600)..'h' or math.floor(age/60)..'m'
  return (self.recipeRate==15 and 'Neutral' or 'Faction')..' AH estimate    '..self.Coins(cost,' ')..'    •    Saved '..ago..' ago'
 end
 local function summary()
  local d=combinedPlans(self,state,groups)
  local parts,total,age,unpriced={},0,0,false
  for id,qty in pairs(d.totals) do
   local row={item=id,qty=qty}
   local _,_,buy,check=allocateMaterial(self,row,d.supply)
   row.name=itemName(id) or 'Item '..id
   row.buy=buy
   row.status=check>0 and 'Verify stock' or buy>0 and 'Buy '..buy or 'Covered'
   row.detail='Bags '..(row.bags or '?')..'    Bank '..(row.staleBank and 'check' or row.bank or 0)..'    Mail '..(row.mail or 0)
   if buy>0 then
    local cost,seconds=self:SavedMaterialCost(state,id,buy)
    if cost then total=total+cost;age=math.max(age,seconds) else unpriced=true end
    row.detail=row.detail..'\n'..costText(cost,seconds)
   end
   parts[#parts+1]=row
  end
  table.sort(parts,function(a,b)
   if (a.buy>0)~=(b.buy>0) then return a.buy>0 end
   return a.name<b.name or a.name==b.name and a.item<b.item
  end)
  local s=d.supply
  local detail=(d.unavailable or d.alternatives or d.queueCount<d.count) and 'Some recipes need review. Totals are partial.'
   or s.check>0 and 'Check stock or pending orders before buying.'
   or s.buy==0 and 'No further purchases needed.' or costText(not unpriced and validAmount(total) and total or nil,age)
  return parts,d.count..' plans    •    Buy '..s.buy..'    •    Bank '..s.bank..'    •    Mail '..s.bought..'\n'..detail
 end
 materials=function()
  local parts,info=summary()
  local rows={}
  local function done() home(2) end
  for _,part in ipairs(parts) do
   add(rows,part.status..'   '..part.name,part.name..'    /    Need '..part.qty..'\n'..part.detail,
    'Review saved stock here. Check live prices and buy at the Auction House.',done,read(C_Item and C_Item.GetItemIconByID,part.item))
  end
  if #rows==0 then add(rows,'Back to plans',info,'Add a recipe with known ingredients.',done) end
  page('Ingredients   /   '..#parts,rows,done)
 end
 adjust=function(r,previous)
  local id=r.id
  local old=planned(state,id)
  local queued=type(state.bankQueue)=='table' and state.bankQueue[id]
  local n=old or 1
  local function draw(pos)
   local rows={}
   local function save(q,only)
    if planned(state,id)~=old or (type(state.bankQueue)=='table' and state.bankQueue[id])~=queued then return home() end
    storePlan(state,r,q,only)
    home(nil,q==0 and 'Removed '..r.name or r.name..'   × '..q..(only and '   •   Saved' or '   •   Bank pickup queued'))
   end
   local active=pickupReady(queued,read(time))
   local line=r.name..'    /    '..n..' craft'..(n==1 and '' or 's')..'\n'..
    (active and 'Bank pickup queued for '..queued.qty..' crafts.' or 'Planning only. Nothing will be purchased.')
   add(rows,'Save plan   × '..n,line,active and 'Save without bank pickup. This removes the current pickup.' or 'Save to your Auction House list without bank pickup.',function() save(n,true) end)
   add(rows,'Cancel',line,'Keep the previous plan.',previous)
   for _,delta in ipairs({-1,1,-10,10,-100,100}) do
    local step,slot=delta,#rows+1
    add(rows,(step>0 and '+ ' or '- ')..math.abs(step)..(math.abs(step)==1 and ' craft' or ' crafts'),line,'Choose a quantity, then Save plan.',function()
     n=math.min(999,math.max(1,n+step));draw(slot)
    end)
   end
   if fixedParts(r) then
    add(rows,'Save + queue at bank',line,'Collect available ingredients at your next bank visit within 24 hours.',function() save(n,false) end)
   end
   if old then
    add(rows,'Remove plan',line,'Review before removing this recipe.',function()
     local confirm={}
     local function cancel() draw(#rows) end
     add(confirm,'Keep plan',r.name,'Leave your list unchanged.',cancel)
     add(confirm,'Remove',r.name,'Remove this plan and its bank pickup.',function() save(0,true) end)
     page('Remove this plan?',confirm,cancel)
    end)
   end
   page('Craft quantity   /   '..n,rows,previous,pos)
  end
  draw()
 end
 recipes=function(group,previous,pos)
  local rows={}
  for i,r in ipairs(group.items) do
   local recipe,slot=r,i
   local n=planned(state,r.id)
   add(rows,(n and '× '..n..'    ' or '')..r.name,r.name..'\n'..group.name..'    /    '..#r.parts..' ingredients',
    fixedParts(r) and 'Choose the number of crafts.' or 'Ingredient choices need review. Bank pickup unavailable.',
    function() adjust(recipe,function() recipes(group,previous,slot) end) end,art(r))
  end
  page(group.name,rows,previous,pos)
 end
 professions=function(pos)
  local rows={}
  for i,g in ipairs(groups) do
   local group,slot=g,i
   add(rows,g.name,g.name..'    /    '..#g.items..' recipes','Choose a profession.',function()
    recipes(group,function() professions(slot) end)
   end)
  end
  if #rows==1 then return recipes(groups[1],home) end
  if #rows==0 then add(rows,'Back to plans','Open your profession once so PadChat can learn your recipes.','No recipes saved yet.',home) end
  page('Add a recipe',rows,home,pos)
 end
 home=function(pos,notice)
  local rows={}
  local parts,info=summary()
  add(rows,'Add a recipe',notice and notice..'\n'..info or info,'Plan anywhere. Check prices and buy at the Auction House.',professions)
  add(rows,'Ingredients   ('..#parts..')',info,'Shared ingredients are counted once across your plans.',materials)
  for _,g in ipairs(groups) do
   for _,r in ipairs(g.items) do
    local n=planned(state,r.id)
    if n then
     local recipe,slot=r,#rows+1
     local q=type(state.bankQueue)=='table' and state.bankQueue[r.id]
     local status=pickupReady(q,read(time)) and '    •    Bank pickup × '..q.qty or ''
     add(rows,'× '..n..'   '..r.name,r.name..'    /    '..g.name..status..'\n'..info,'Adjust quantity, queue bank pickup or remove this plan.',
      function() adjust(recipe,function() home(slot) end) end,art(r))
    end
   end
  end
  page('Recipe Plans   /   '..(#rows-2)..' saved',rows,back,pos)
 end
 home()
end
local function loadParts(p,book,field)
 local r=current(book)
 field.recipeID=r.id
 p.lastBookRecipe=r.id
 local state=book.state
 local name=book.groups[book.group].name
 local tab=book.tabs[book.tab]
 if not book.ranked and not book.filter and not book.best then
  state.last=name
  state.tabs[name]=tab.key
  state.rows[name]=state.rows[name] or {}
  state.rows[name][tab.key]=r.id
 end
 local items={}
 local _,loading=p:MaterialRows(field,items,function(row) items[#items+1]=row end,r,book.edit or planned(state,r.id))
 if field.market then
  for _,row in ipairs(items) do
   row.recipeStock=true
   counts(row,p)
  end
  table.sort(items,function(a,b)
   local x,y=(a.missing or 0)>0,(b.missing or 0)>0
   if x~=y then return x end
   return a.order<b.order
  end)
 end
 return items,loading
end
-- Local recipe search shares the Market editor. No native edit box,
-- recipe selection or auction request is needed to build the matches.
function P:FindRecipes(preferred)
 local f=self.searchField
 if not self.open or not f or not f.auction or self.order or self.voiceCapture
  or self:StudioModal() or not self:SearchFieldReady() then return end
 local text=self:GetText()
 if not auctionText(text) or self:HasVoiceRecord(text) then return end
 local query=text:lower():match('^%s*(.-)%s*$')
 if query=='' then return end
 local groups=f.groups or read(index,self) or {}
 if groups[1] then f.groups=groups end
 local entries,seen={},{}
 for _,g in ipairs(groups) do
  for _,r in ipairs(g.items) do
   local id,name=r.id,r.name
   local match=name:lower():find(query,1,true)
   if match and not seen[id] then
    seen[id]=true
    entries[#entries+1]={label=name,price=g.name,match=match,spell=id,result={browse=true,icon=art(r)},run=function()
     if self.searchField~=f or self:GetText()~=text or self.order or self:StudioModal() or not self:SearchFieldReady() then return end
     if not self:OpenRecipeBook(nil,id) then self:VoiceChannelNotice('Recipe unavailable. Refresh Recipes.') end
    end}
   end
  end
 end
 table.sort(entries,function(a,b)
  if a.match~=b.match then return a.match<b.match end
  if a.label~=b.label then return a.label<b.label end
  return a.spell<b.spell
 end)
 local selected=1
 for i,row in ipairs(entries) do if row.spell==preferred then selected=i end end
 if not entries[1] then entries[1]=entry('Edit search',function() self:CloseTools() end) end
 f.positions=f.positions or {}
 self:Tools('Recipe matches',entries,false,nil,'ahFind',nil,nil,selected)
end
function P:OpenRecipeBook(planID,findID)
 local field=self.searchField
 if not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeInfo then return end
 local old=self.tool and self.tool.book
 local groups=field.groups
 if not groups then
  groups=read(index,self)
  if not groups or not groups[1] then return end
  field.groups=groups
 end
 local state=preferences(self)
 local book={groups=groups,group=1,row=1,right=old and old.right,state=state}
 book.rate,book.assumed=self.recipeRate,self.recipeRateAssumed
 if not book.rate or book.assumed then book.rate,book.assumed=self:RecipeHouse() end
 local recent=history(self)[1]
 local preferred=findID or planID or field.recipeID or self.lastBookRecipe or type(recent)=='table' and recent.id
 for i,g in ipairs(groups) do if g.name==state.last then book.group=i end end
 if findID or planID or field.recipeID or not state.last then
  for i,g in ipairs(groups) do
   for _,r in ipairs(g.items) do if r.id==preferred then book.group=i end end
  end
 else preferred=nil end
 buildTabs(book,preferred)
 if findID then
  selectTab(book,1,findID)
  if current(book).id~=findID then return end
  book.fromSearch=findID;book.right=false
 elseif planID then
  selectTab(book,1,planID)
  if current(book).id~=planID then return end
  book.edit=planned(state,planID) or 1;book.fromList=true
 elseif old and current(old).id==current(book).id then
  book.edit=old.edit;book.fromList=old.fromList
 end
 local items,loading=loadParts(self,book,field)
 if not items[1] then return end
 local target=old and self.tool.items[self.tool.index].item
 local pos=1
 for j,v in ipairs(items) do if v.item==target then pos=j end end
 self:HideBagDetail()
 self:Tools('Materials',items,false,nil,'ahMaterials',book)
 if self.tool and self.tool.book==book then
  self.tool.index=pos;self.tool.loadingItems=loading
  self:DrawTools()
 end
 return true
end
local function partCount(book,market)
 return market and (book.lines or 5)-2 or 5
end

P.toolModules.recipeBook={
 preferences=preferences,read=read,positive=positive,index=index,
 planPriority=planPriority,fixedParts=fixedParts,itemName=itemName,pickupReady=pickupReady,
 current=current,planned=planned,library=library,history=history,
 queuePickup=queuePickup,selectTab=selectTab,partCount=partCount,art=art,
 loadParts=loadParts,buildTabs=buildTabs,matchesFor=matchesFor,savePlan=savePlan,
 counts=counts,recipes=recipes,
}
