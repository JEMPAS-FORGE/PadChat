"""Offline one-visit recipe collection. All containers and inputs are simulated."""
from pathlib import Path
src=Path(__file__).with_name('test-bank-market.py')
source=src.read_text(encoding='utf8')
env={'__file__':str(src)}
exec(source.split('\ncases={')[0],env)
setup=env['setup']+"""
local api=C_Container
Enum.BankType={Character=8,Account=9}
local kind=8
local function stack(id,n)return {itemID=id,stackCount=n,isLocked=false}end
local bags={[0]={},[15]={stack(2,20)},[16]={}}
local cursor,dropFail,ignore,attempt,clears=nil,false,false,0,0
local function count(id,bag)
 local n=0
 for _,v in pairs(bags[bag]) do if v.itemID==id then n=n+v.stackCount end end
 return n
end
function C_Item.GetItemCount(id,bank)
 return count(id,0)+(bank and count(id,15)+count(id,16) or 0)
end
function C_Item.GetItemInfo(id)return 'Item',nil,1,1,1,'','',100 end
C_Bank={FetchPurchasedBankTabIDs=function(k)assert(k==8);return {15,16}end,CanUseBank=function(k)return k==kind end}
function api.GetContainerNumSlots(bag)return bags[bag] and 6 or 0 end
function api.GetContainerItemInfo(bag,i)return bags[bag][i] end
function GetCursorInfo() if cursor then return 'item',cursor.id end end
function CursorHasItem()return cursor~=nil end
function ClearCursor()assert(cursor and cursor.bag);cursor=nil;clears=clears+1 end
local function take(bag,i,n)
 assert(kind==8 and P.bankOpen and not combat and not cursor and bag>=15)
 local v=bags[bag][i]
 assert(not v.isLocked and n>0 and n<=v.stackCount)
 attempt=attempt+1
 cursor={bag=bag,i=i,n=n,id=v.itemID}
end
function api.SplitContainerItem(bag,i,n)
 assert(n<bags[bag][i].stackCount);take(bag,i,n)
end
function api.PickupContainerItem(bag,i)
 if not cursor then return take(bag,i,bags[bag][i].stackCount) end
 assert(bag==0 and not combat and kind==8)
 if dropFail then error('busy') end
 if not ignore then
  local from=bags[cursor.bag][cursor.i]
  local dst=bags[0][i] or stack(cursor.id,0)
  assert(cursor.id==dst.itemID and cursor.n+dst.stackCount<=100 and not dst.isLocked)
  dst.stackCount=dst.stackCount+cursor.n;bags[0][i]=dst
  from.stackCount=from.stackCount-cursor.n
  if from.stackCount==0 then bags[cursor.bag][cursor.i]=nil end
 end
 cursor=nil
end
local function openBank()
 visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2
 BankFrame={IsVisible=visible,SearchBox=box(),BankPanel={IsVisible=visible},GetActiveBankType=function()return kind end}
 event('BANKFRAME_OPENED');P:TickBank(.25)
end
local function refresh()
 clock=clock+.25;event('BAG_UPDATE_DELAYED');P:TickBank(.25)
end
local function status()
 return P.bankHint and P.bankHint.text.text or 'no message'
end
local function complete()
 for i=1,8 do if not P.bankPickup then break end;refresh() end
 assert(not P.bankPickup and not cursor,status())
end
local function one()
 openRecipes();hit('PADFORWARD');hit('PAD1')
end
bags[0][1]=stack(1,20);bags[0][2]=stack(2,2)
"""
two_plans="""one();hit('PAD2');hit('PADDDOWN');hit('PADFORWARD');hit('PADDUP');hit('PAD1')
local state=P.tool.book.state
state.bankQueue=nil
P:ShoppingList(false)
local function queueReview()
 for i=1,P.tool.index do hit('PADDUP') end
 for i=1,4 do if P.topKey=='queueAll' then break end;hit('PADDRIGHT')end
 assert(P.topKey=='queueAll',tostring(P.topKey));hit('PAD1')
 assert(P.tool.auction=='ahClear' and P.tool.index==1 and P.preview.text:find('2 of 2'))
end
local function queue()
 queueReview()
 hit('PADDDOWN');hit('PAD1')
 assert(P.tool.auction=='ahList' and P.tool.queuedCount==2 and P.channel.text:find('2 of 2'))
end
bags[0]={};bags[16]={stack(1,30)}
"""
many_plans="""local t=openRecipes()
local state=t.book.state
local simulated={[171]={},[185]={}}
P.db.recipeBooks={A=simulated}
function GetProfessions()return 1,2 end
function GetProfessionInfo(i)return i==1 and 'Alchemy' or 'Cooking',nil,nil,nil,nil,nil,i==1 and 171 or 185 end
state.plan={};state.bankQueue={};state.planOrder={}
for i=1,18 do
 local id=80000+i;local skill=i<=9 and 171 or 185
 local tab=simulated[skill]
 tab[#tab+1]={id=id,name='Test recipe '..i,output=90000+i,yieldMin=1,yieldMax=1,skill=skill,profession=GetProfessionInfo(i<=9 and 1 or 2),parts={{item=1,qty=2},{item=2+(i-1)%3,qty=1}}}
 state.plan[id]=1;state.planOrder[id]=i
 if i==2 then state.bankQueue[id]={qty=1,at=time()} end
end
titles[3]='Goldthorn';titles[4]='Earthroot'
bags[0]={stack(1,3),stack(4,1)}
bags[15]={stack(1,7),stack(2,9),stack(4,20)}
bags[16]={stack(1,31),stack(3,7)}
P.searchField.groups=nil;P:ShoppingList(false)
assert(P.tool.planCount==18 and P.tool.queuedCount==1,P.channel.text)
"""
cases={
 'save requires the same plan and pickup on release':"""local t=openRecipes();local id=11459
 local state=t.book.state;state.plan[id]=6;state.bankQueue={[id]={qty=5,at=time()}}
 assert(P:OpenRecipeBook(id));t=P.tool;local p=P.recipePanel;local b=p.tabs[2]
 assert(t.book.edit==6 and b.text.text=='Save plan' and p.next.text=='Saved 6   Queued 5',p.next.text)
 assert(P.keyboardHint.text:find('from 5 to 6'),P.keyboardHint.text)
 b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnLeave(b);b.scripts.OnClick(b,'LeftButton')
 assert(t.book.edit==6 and state.bankQueue[id].qty==5)
 P:NoteInput(true);edge('PAD1','Down');state.bankQueue[id].qty=4;edge('PAD1','Up')
 assert(t.book.edit==6 and state.bankQueue[id].qty==4)
 edge('PADFORWARD','Down');t.book.edit=0;P:DrawTools();edge('PADFORWARD','Up')
 assert(t.book.edit==0 and state.plan[id]==6 and state.bankQueue[id].qty==4)
 t.book.edit=7;P:LoadBookSelection(t);hit('PAD1')
 assert(state.plan[id]==7 and state.bankQueue[id].qty==7)""",
 'manual plan does not block second pickup':two_plans+"""queue()
 local id=11459;local other
 for k in pairs(state.bankQueue) do if k~=id then other=k end end
 local amount=state.bankQueue[other].qty
 assert(P:OpenRecipeBook(id));local b=P.tool.book
 b.items[b.row].parts[1].alternative=true;P:DrawTools()
 assert(P.recipePanel.next.text=='Manual pickup' and P.keyboardHint.text:find('manually'))
 hit('PAD1');assert(state.plan[id] and not state.bankQueue[id] and state.bankQueue[other].qty==amount)
 openBank();complete();assert(count(1,0)==amount*2 and count(2,0)==amount,status())""",
 'purchase cannot enqueue incomplete plans':"""bags[0]={};local t=openRecipes();local b=t.book
 b.items[b.row].incomplete=true;hit('PAD1');hit('PAD1')
 local job=P.searchField.job;assert(job.required and job.recipeName and not job.bankRecipe)
 P:SaveOrderReceipt({job=job,qty=job.required,total=100})
 openBank();refresh();assert(attempt==0)""",
 'press interrupted on shopping tabs and per-plan buttons':two_plans+"""P:NoteInput(false);P:ShoppingList(true)
 local row,tab=P.toolButtons[1],P.toolHeader.shopping[3]
 tab.scripts.OnClick(tab,'LeftButton');assert(P.tool.auction=='ahList')
 tab.scripts.OnMouseDown(tab,'LeftButton');tab.scripts.OnLeave(tab);tab.scripts.OnClick(tab,'LeftButton')
 assert(P.tool.auction=='ahList')
 row.scripts.OnMouseDown(row,'RightButton');event('UI_SCALE_CHANGED');row.scripts.OnClick(row,'RightButton')
 assert(not state.bankQueue)
 local btn
 for _,b in ipairs(P.toolHeader.actions)do if b.action=='queuePlan' then btn=b end end
 btn.scripts.OnMouseDown(btn,'LeftButton');event('GAME_PAD_DISCONNECTED');btn.scripts.OnClick(btn,'LeftButton')
 assert(not state.bankQueue)
 btn.scripts.OnMouseDown(btn,'LeftButton');P:DrawTools();btn.scripts.OnClick(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(P.tool.queuedCount==1)""",
 'moving off a held selection cancels pickup':two_plans+"""hit('PAD3')
 edge('PADFORWARD','Down');hit('PADDDOWN');hit('PADDUP');edge('PADFORWARD','Up')
 assert(not state.bankQueue)
 P:ShoppingList(false);queueReview();hit('PADDDOWN')
 edge('PAD1','Down');hit('PADDUP');hit('PADDDOWN');edge('PAD1','Up')
 assert(not state.bankQueue and P.tool.auction=='ahClear')
 hit('PAD1');assert(P.tool.queuedCount==2)""",
 'interrupted review cannot clear or queue':two_plans+"""for _,all in ipairs({true,false}) do
 P:ShoppingList(false);P:ReviewShoppingList(all)
 local b=P.toolButtons[2]
 b.scripts.OnMouseDown(b,'LeftButton');P:NoteInput(true);b.scripts.OnClick(b,'LeftButton')
 assert(next(state.plan) and not state.bankQueue and P.tool.auction=='ahClear')
 b.scripts.OnMouseDown(b,'LeftButton');event('DISPLAY_SIZE_CHANGED');b.scripts.OnClick(b,'LeftButton')
 assert(next(state.plan) and not state.bankQueue and P.tool.auction=='ahClear')
end""",
 'a craft during review keeps the remaining pickup':two_plans+"""state.plan[11459]=6
 state.bankQueue={[11459]={qty=6,at=time()}}
 P:ShoppingList(false);queueReview()
 state.bankQueue[11459].qty=5;hit('PADDDOWN');hit('PAD1')
 assert(P.tool.auction=='ahList' and state.bankQueue[11459].qty==5)
 P:ShoppingList(true)
 for i,r in ipairs(P.tool.items) do if r.recipeID==11459 then
  P.tool.index=i;P:DrawTools()
  assert(r.crafts==6 and r.pickupQty==5 and r.orderLabel:find('x5') and P.marketSummary.detail.text:find('5 crafts'))
  state.bankQueue[11459].qty=4;hit('PADFORWARD');assert(state.bankQueue[11459].qty==4)
 end end""",
 'plan changed before review':two_plans+"""state.plan[11459]=9
 P:ReviewShoppingList(true);assert(P.tool.auction=='ahList' and not state.bankQueue)
 queueReview();assert(P.preview.text:find('full saved amounts'))
 hit('PADDDOWN');hit('PAD1');assert(state.bankQueue[11459].qty==9)""",
 'only two of eighteen saved recipes':many_plans+"""hit('PAD3')
assert(P.searchField.planRecipes and P.tool.queuedCount==1)
local function toggle(id)
 for pos,row in ipairs(P.tool.items) do
  if row.recipeID==id then
   local offset=pos-P.tool.index
   for i=1,math.abs(offset) do hit(offset>0 and 'PADDDOWN' or 'PADDUP') end
   assert(P.tool.items[P.tool.index].recipeID==id)
   hit('PADFORWARD');return
  end
 end
 error('Recipe missing')
end
toggle(80002);toggle(80003);toggle(80014)
assert(P.tool.queuedCount==2 and P.channel.text:find('2 of 18 queued'),P.channel.text)
assert(state.bankQueue[80003] and state.bankQueue[80014] and not state.bankQueue[80002])
openBank();complete()
assert(attempt==2 and count(1,0)==4 and count(2,0)==0 and count(3,0)==1 and count(4,0)==1,status())
for i=1,18 do assert(state.plan[80000+i]==1)end
assert(P.bankHint.title.text:find('2 plans') and P.bankHint.title.text:find('2 / 2 items'))""",
 'all eighteen after a single queue':many_plans+"""for i=1,P.tool.index do hit('PADDUP')end
for i=1,4 do if P.topKey=='queueAll' then break end;hit('PADDRIGHT')end
assert(P.topKey=='queueAll');hit('PAD1')
assert(P.tool.auction=='ahClear' and P.preview.text:find('18 of 18'))
hit('PADDDOWN');hit('PAD1')
assert(P.tool.queuedCount==18,P.channel.text)
openBank()
local last=0
for i=1,12 do
 if not P.bankPickup then break end
 assert(P.bankPickup.count==18)
 assert(P.bankHint.target>=last);last=P.bankHint.target
 clock=clock+.3;P:TickBank(.3)
end
assert(not P.bankPickup and P.bankHint.target==1 and attempt==5)
assert(count(1,0)==36 and count(2,0)==6 and count(3,0)==6 and count(4,0)==6)
assert(count(1,16)+count(1,15)==5 and count(3,16)==1 and count(4,15)==15 and count(2,15)==3)
exit();openBank();assert(attempt==5 and not P.bankPickup)
""",
 'choose bank plans with controller':two_plans+"""hit('PAD3')
assert(P.searchField.planRecipes and P.tool.index==1)
local a=P.tool.items[1].recipeID
local b=P.tool.items[2].recipeID
assert(a and b and a~=b and P.tool.items[1].pickupAction=='Queue')
hit('PADFORWARD')
assert(P.tool.queuedCount==1 and P.tool.items[1].pickupAction=='Unqueue' and P.toolButtons[1].price.text:find('Queued'))
hit('PADDDOWN');hit('PADFORWARD')
assert(P.tool.queuedCount==2 and P.tool.index==2)
hit('PADDUP');hit('PADFORWARD')
assert(P.tool.queuedCount==1 and state.bankQueue[b] and not state.bankQueue[a] and state.plan[a])
assert(P.tool.items[1].pickupAction=='Queue' and P.toolButtons[1].price.text:find('Saved'))
local qty=state.plan[b]
openBank();complete()
assert(count(1,0)==qty*2 and count(2,0)==qty and state.plan[a] and state.plan[b],status())
assert(P.bankHint.title.text:find('1 plan'))""",
 'choose bank plans with mouse':two_plans+"""P:NoteInput(false);P:ShoppingList(true);P:NoteInput(false);P:DrawTools()
local a=P.tool.items[1].recipeID
local b=P.tool.items[2].recipeID
local function click(button,key)
 assert(button:IsShown());button.scripts.OnMouseDown(button,key);button.scripts.OnClick(button,key)
end
click(P.toolButtons[1],'RightButton')
assert(state.bankQueue[a] and not state.bankQueue[b] and P.tool.queuedCount==1)
local function action(text)
 for _,btn in ipairs(P.toolHeader.actions) do
  if btn.action=='queuePlan' and btn:IsShown() then
   assert(btn.text.text==text);click(btn,'LeftButton');return
  end
 end
 error('No mouse action')
end
action('Unqueue')
assert(not state.bankQueue[a] and state.plan[a] and P.tool.queuedCount==0)
action('Queue')
assert(state.bankQueue[a] and state.plan[a] and P.tool.queuedCount==1)
click(P.toolButtons[2],'RightButton');assert(P.tool.queuedCount==2)
local btn=P.toolButtons[2];btn.scripts.OnMouseDown(btn,'RightButton');P:ShoppingList();btn.scripts.OnClick(btn,'RightButton')
assert(P.tool.queuedCount==2)
click(P.toolButtons[1],'LeftButton');assert(P.tool.book and P.tool.book.edit)""",
 'expired and changed plan':two_plans+"""hit('PAD3')
local first=P.tool.items[1]
local id=first.recipeID
state.plan[id]=first.crafts+1
hit('PADFORWARD')
assert(not state.bankQueue and P.tool.items[1].crafts==first.crafts+1)
hit('PADFORWARD')
assert(state.bankQueue[id].qty==first.crafts+1)
epoch=epoch+86400
hit('PADFORWARD')
assert(P.tool.queuedCount==0 and P.tool.items[1].pickupAction=='Queue')
hit('PADFORWARD')
assert(P.tool.queuedCount==1)
hit('PAD1');assert(P.tool.book and P.tool.book.edit==first.crafts+1)""",
 'queue all and missing events':two_plans+"""queue()
openBank()
assert(attempt==1 and P.bankPickup and P.bankHint.target==0 and P.bankDelay)
assert(P.bankHint.title.text:find('2 plans') and P.bankHint.title.text:find('0 / 9 items'))
clock=clock+.3;P:TickBank(.3)
assert(attempt==2 and P.bankHint.target>0 and P.bankHint.target<1)
local hint=P.bankHint
hint.scripts.OnUpdate(hint,.025)
assert(hint.progressValue>0 and hint.progressValue<hint.target)
clock=clock+.3;P:TickBank(.3)
assert(not P.bankPickup and hint.target==1 and status():find('Collected 9') and hint.title.text:find('In bags'))
assert(status():find('6 Flower, 3 Sungrass'),status())
assert(count(1,0)==6 and count(2,0)==3 and attempt==2)
exit();openBank();assert(attempt==2 and not P.bankPickup)""",
 'cancel with one already queued':two_plans+"""state.bankQueue={[11459]={qty=1,at=time()}}
 P:ShoppingList(false);assert(P.tool.queuedCount==1)
 queueReview();hit('PAD1')
 assert(state.bankQueue[11459] and P.tool.queuedCount==1)
 queue();openBank();complete();assert(count(1,0)==6 and count(2,0)==3)""",
 'changed shopping list':two_plans+"""queueReview();state.plan[11459]=9;hit('PADDDOWN');hit('PAD1');assert(not state.bankQueue)""",
 'mouse queue and shortage':two_plans+"""local function click(b) b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton') end
 click(P.toolHeader.shopping[5]);assert(P.tool.auction=='ahClear')
 click(P.toolButtons[2]);assert(P.tool.queuedCount==2)
 bags[16]={stack(1,2)};openBank();complete()
 assert(P.bankHint.title.text:find('5 / 9 items') and P.bankHint.target==5/9)
 assert(P.bankHint.title.text:find('Check pickup') and status():find('Still need 4') and count(1,0)==2 and count(2,0)==3,status())""",
 'destination briefly locked across plans':two_plans+"""queue();openBank()
 local run=P.bankPickup;local dst=run.expected
 assert(attempt==1 and run.moved==0)
 local stack=bags[dst.bag][dst.slot]
 stack.isLocked=true
 for i=1,5 do
  refresh()
  assert(P.bankPickup==run and run.expected==dst and attempt==1 and run.moved==0 and not cursor,status())
 end
 stack.isLocked=false;complete()
 assert(attempt==2 and count(1,0)==6 and count(2,0)==3 and status():find('Collected 9'),status())""",
 'destination still updating expires':two_plans+"""queue();openBank()
 local dst=P.bankPickup.expected
 bags[dst.bag][dst.slot].isLocked=true
 refresh();assert(P.bankPickup and attempt==1)
 clock=clock+5;P:TickBank(.3)
 assert(not P.bankPickup and attempt==1 and status():find('unconfirmed'),status())
 bags[dst.bag][dst.slot].isLocked=false
 refresh();exit();openBank();assert(attempt==1 and not P.bankPickup)""",
 'locked destination changed':two_plans+"""queue();openBank()
 local dst=P.bankPickup.expected
 local original=bags[dst.bag][dst.slot]
 bags[dst.bag][dst.slot]=stack(888,1);bags[dst.bag][6]=original
 bags[dst.bag][dst.slot].isLocked=true
 refresh();assert(not P.bankPickup and attempt==1,status())""",
 'stop if moving during destination confirmation':two_plans+"""queue();openBank()
 local dst=P.bankPickup.expected
 local stack=bags[dst.bag][dst.slot];stack.isLocked=true
 refresh();assert(P.bankPickup and attempt==1)
 event('PLAYER_STARTED_MOVING');stack.isLocked=false;event('PLAYER_STOPPED_MOVING')
 refresh();assert(not P.bankPickup and attempt==1)""",
 'source briefly locked across plans':two_plans+"""queue();openBank()
 local run=P.bankPickup;local dst=run.expected
 local src=bags[16][1]
 src.isLocked=true
 for i=1,6 do
  clock=clock+.3;P:TickBank(.3)
  assert(P.bankPickup==run and run.expected==dst and attempt==1 and run.moved==0 and not cursor,status())
 end
 src.isLocked=false;complete()
 assert(attempt==2 and count(1,0)==6 and count(2,0)==3 and status():find('Collected 9'),status())""",
 'bank snapshot pending before bag notification':two_plans+"""queue();openBank()
 assert(P:BankSnapshot().partial and P.bankPickup and attempt==1)
 complete();assert(not P:BankSnapshot().partial and attempt==2)
 assert(P:BankSnapshot().items[1]==24 and P:BankSnapshot().items[2]==17)""",
 'walking away before a lift settles':two_plans+"""queue();ignore=true;openBank()
 assert(P:BankSnapshot().partial and attempt==1)
 event('PLAYER_STARTED_MOVING')
 refresh();exit()
 assert(P:BankSnapshot().partial and attempt==1 and not P.bankPickup)
 event('PLAYER_STOPPED_MOVING');openBank();complete()
 assert(attempt==1 and not P:BankSnapshot().partial)""",
 'late count after final source emptied':two_plans+"""queue();bags[16]={stack(1,6)};openBank()
 local getter=C_Item.GetItemCount
 function C_Item.GetItemCount(id,bank)if id==1 and not bank then return 0 end;return getter(id,bank)end
 for i=1,6 do
  clock=clock+.3;P:TickBank(.3)
  assert(P.bankPickup and attempt==1 and P.bankHint.target==0 and P:BankSnapshot().partial,status())
 end
 C_Item.GetItemCount=getter;complete()
 assert(attempt==2 and count(1,0)==6 and count(2,0)==3,status())""",
 'close before the bank confirms':two_plans+"""queue();openBank()
 BankFrame=nil;exit()
 assert(P:BankSnapshot().partial and not P.bankPickup and attempt==1)
 openBank();complete();assert(attempt==1 and not P:BankSnapshot().partial)""",
 'late carried count':two_plans+"""queue();openBank()
 local getter=C_Item.GetItemCount
 function C_Item.GetItemCount(id,bank)if not bank and id==P.bankPickup.expected.id then return 0 end;return getter(id,bank)end
 clock=clock+.3;P:TickBank(.3)
 assert(P.bankPickup and attempt==1 and P.bankHint.target==0)
 C_Item.GetItemCount=getter
 complete()
 assert(attempt==2 and count(1,0)==6 and count(2,0)==3,status())""",
 'pending and partial':"""six();P:SaveOrderReceipt({job={id=2},qty=1,total=123})
 openBank();complete()
 assert(count(2,0)==5 and count(2,15)==17 and attempt==1,status())
 assert(status():find('Collected 3') and status():find('Due 1') and P.bankHint.target==3/4,status())
 bags[0][2]=nil;refresh();exit();openBank();assert(attempt==1 and not P.bankPickup)""",
 'purchase from recipe without a saved count':"""bags[0]={};bags[15]={stack(1,10),stack(2,2)}
 openRecipes();hit('PAD1');hit('PAD1')
 local job=P.searchField.job;assert(job.bankRecipe==11459 and job.required)
 P:SaveOrderReceipt({job=job,qty=job.required,total=100})
 openBank();complete();assert(attempt==1 and count(job.id,0)==0 and count(3-job.id,0)>0,status())""",
 'mail and shortage':"""six();P:SaveOrderReceipt({job={id=2},qty=1,total=123});bags[15]={}
 openBank();complete();assert(attempt==0 and P.bankHint.target==0 and status():find('Due 1') and status():find('Still need 3'),status())""",
 'mail already in bags':"""six();P:SaveOrderReceipt({job={id=2},qty=2,total=123})
 mail={};event('MAIL_SHOW');event('MAIL_INBOX_UPDATE');bags[0][2]=stack(2,4)
 openBank();complete();assert(count(2,0)==6 and count(2,15)==18,status())""",
 'two tabs and two ingredients':"""six();bags[0][1]=stack(1,10);bags[15]={stack(2,1),stack(1,20)};bags[16]={stack(2,5)}
 openBank();complete()
 assert(count(1,0)==12 and count(2,0)==6 and count(2,16)==2 and attempt==3,status())""",
 'multiple recipes with shared ingredients':"""one();hit('PAD2');hit('PADDDOWN');hit('PADFORWARD');hit('PADDUP');hit('PAD1')
 bags[0]={};bags[16]={stack(1,30)}
 openBank();complete();assert(count(1,0)==6 and count(2,0)==3 and attempt==2,status())""",
 'already covered':"""one();openBank();complete();assert(attempt==0 and status():find('No bank'),status())""",
 'stock short':"""six();bags[15]={stack(2,2)};openBank();complete()
 assert(attempt==1 and count(2,0)==4 and status():find('Still need 2'),status())""",
 'old plan and browsing':"""local t=openRecipes();t.book.state.plan[11459]=10
 hit('PAD1');openBank();refresh();assert(attempt==0)""",
 'ordinary receipt':"""P:SaveOrderReceipt({job={id=1},qty=2,total=100});openBank();assert(attempt==0)""",
 'removed':"""openRecipes();hit('PADFORWARD');hit('PAD1');hit('PADFORWARD');hit('PADDDOWN');hit('PAD1')
 bags[0]={};openBank();assert(attempt==0)""",
 'expired':"""six();epoch=epoch+86400;openBank();assert(attempt==0)""",
 'account bank':"""six();kind=9;openBank();assert(not P.bankStatus or not P.bankStatus:IsShown())
 kind=8;refresh();assert(attempt==0 and P.bankStatus:IsShown())
 kind=9;event('BANK_TABS_CHANGED');assert(not P.bankStatus:IsShown())""",
 'pickup indicator waits for verified movement':"""six();openBank()
 assert(attempt==1 and P.bankPickup and P.bankStatus.state=='scanning')
 complete();assert(P.bankStatus.state=='synced' and P.bankStatus.title.text:find('16 items') and attempt==1)""",
 'account tab keeps the previous personal bank untouched':"""openBank();exit()
 local last=P.db.materialPrefs.A.bank;assert(last.items[2]==20)
 kind=9;openBank();refresh();exit()
 assert(P.db.materialPrefs.A.bank==last and not last.partial and attempt==0)""",
 'other character':"""six();guid='B';openBank();assert(attempt==0)""",
 'occupied cursor':"""six();cursor={id=2};openBank();assert(attempt==0 and cursor and clears==0)""",
 'slow retries cannot collect queued stock':"""six();bags[15][1].isLocked=true;openBank()
 for i=1,3 do P:TickBank(.3) end
 assert(P.bankRecovery and not P.bankStart and not P.bankPickup)
 bags[15][1].isLocked=false;P:TickBank(1);refresh()
 assert(P.bankStatus.state=='synced' and attempt==0 and count(2,15)==20)""",
 'slot verification never bypasses pickup balance':"""six()
 function api.GetContainerItemID(b,i)local v=bags[b][i];return v and v.itemID end
 function C_Item.GetItemCount(id,bank)return count(id,0) end
 openBank();assert(P.bankReason=='Checking stacks' and attempt==0)
 P:TickBank(.3);assert(P:BankSnapshot().items[2]==20 and not P.bankPickup and attempt==0)
 assert(count(2,15)==20 and count(2,0)==2)""",
 'locked':"""six();bags[15][1].isLocked=true;openBank();assert(attempt==0)""",
 'full bags':"""six();for i=1,6 do bags[0][i]=stack(1,100)end
 openBank();assert(attempt==0 and status():find('No bag space'),status())""",
 'rejected destination':"""six();dropFail=true;openBank();refresh();refresh()
 assert(attempt==1 and clears==1 and not cursor and not P.bankPickup and count(2,0)==2,status())""",
 'duplicate event and timeout':"""six();ignore=true;openBank();refresh();refresh();assert(attempt==1)
 clock=clock+5;P.openBindingOwner.scripts.OnUpdate(P.openBindingOwner,.1)
 refresh();assert(not P.bankPickup and attempt==1 and status():find('unconfirmed'),status())""",
 'close after first stack':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();exit();openBank();refresh();assert(attempt==1 and not P.bankPickup)""",
 'combat start':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();combat=true;event('PLAYER_REGEN_DISABLED');combat=false;refresh();assert(attempt==1 and not P.bankPickup)""",
 'bank changed while waiting':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();kind=9;refresh();assert(attempt==1 and not P.bankPickup)""",
 'no split API':"""six();api.SplitContainerItem=nil;openBank();refresh();assert(attempt==0 and not P.bankPickup)""",
 'mouse without active gamepad':"""local t=openRecipes()
 local function click(btn)btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')end
 click(P.recipePanel.quantity);assert(t.book.edit==1)
 click(P.recipePanel.tabs[2]);assert(not t.book.edit);bags[0][2]=nil;P.padInactive=true
 openBank();complete();assert(attempt==1 and count(2,0)==1,status())""",
 'craft count reduced before visit':"""six();local state=P.db.materialPrefs.A
 P.db.recipeBooks=P.db.recipeBooks or {};P.db.recipeBooks.A={[171]={P.tool.book.items[1]}}
 P:RecordCraft('player','craft-one',11459);P:RecordCraft('player','craft-one',11459)
 assert(state.bankQueue[11459].qty==5 and state.plan[11459]==6)
 openBank();complete();assert(count(2,0)==5,status())""",
 'incomplete mail scan':"""six();P.db.materialPrefs.A.inbox={partial=true}
 openBank();assert(attempt==0 and not P.bankPickup)""",
 'replace instead of adding twice':"""six();hit('PADFORWARD');hit('PADDDOWN');hit('PAD1')
 openBank();complete();assert(count(2,0)==5,status())""",
 'inventory moved after pickup':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();bags[0][2]=stack(2,5);refresh();refresh()
 assert(attempt==1 and not P.bankPickup,status())""",
 'occupied cursor on later move':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();cursor={id=2};refresh()
 assert(attempt==1 and cursor and clears==0 and not P.bankPickup)""",
 'protected action cancels queue':"""six();bags[15]={stack(2,1),stack(2,10)}
 openBank();event('ADDON_ACTION_BLOCKED','PadChat','PickupContainerItem()');refresh()
 assert(attempt==1 and not P.bankPickup)""",
 'Ogre Strength':"""local t=openRecipes()
 local r=t.book.items[1];r.name='Elixir of Ogre Strength';r.output=3391
 r.parts={{item=2449,qty=1},{item=3356,qty=1},{item=3372,qty=1}}
 P.bankGroups=t.book.groups
 hit('PADFORWARD');hit('PAD1')
 local groups=t.book.groups
 P:SaveOrderReceipt({job={id=3372,bankRecipe=r.id},qty=1,total=90})
 bags[0]={};bags[15]={stack(2449,81),stack(3356,70),stack(3372,20)}
 local original=P.BankCraftList
 function P:BankCraftList(batch)self.bankGroups=groups;return original(self,batch)end
 openBank();complete()
 assert(attempt==2 and count(2449,0)==1 and count(3356,0)==1 and count(3372,0)==0,status())
 assert(count(2449,15)==80 and count(3356,15)==69 and count(3372,15)==20,status())""",
}
env.update(setup=setup,cases=cases)
exec('for name,case in cases.items():'+source.split('for name,case in cases.items():')[1],env)
