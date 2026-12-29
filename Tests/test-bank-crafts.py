"""Personal bank item transfers from controller clicks, using only fake containers."""
from pathlib import Path
src=Path(__file__).with_name('test-bank-market.py')
source=src.read_text(encoding='utf-8')
env={'__file__':str(src)}
exec(source.split('\ncases={')[0],env)
setup=env['setup']+"""
local moves=0
function IsShiftKeyDown()return false end
function IsControlKeyDown()return false end
Enum.BankType={Character=8,Account=9}
local kind,tab,slot=8,15,2
local panel={IsVisible=visible,purchasedBankTabData={{ID=15}}}
local b={IsVisible=visible,isInitialized=true,GetParent=function()return panel end,GetBankType=function()return kind end,
 GetBankTabID=function()return tab end,GetContainerSlotID=function()return slot end}
C_Bank={FetchPurchasedBankTabIDs=function(t)assert(t==8);return {15}end}
function C_Container.GetContainerNumSlots(b) return b==15 and 5 or 0 end
function C_Container.UseContainerItem(b,i)
 assert(kind==8 and b==15 and i==2 and not locked and not combat and P.bankOpen and not P.open)
 moves=moves+1
end
local function poll()
 clock=clock+.15;P:BankAssist()
end
local function enter()
 bank()
 BankFrame.BankPanel=panel
 function BankFrame:GetActiveBankType()return kind end
 GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=BankFrame}}
 SmartNavigation={currentButton=b,bindingActive=true}
 b.itemInfo=C_Container.GetContainerItemInfo(tab,slot)
 poll()
end
local function press(down)
 local f=P.bankMoveButton;assert(f,'button not ready')
 f.scripts.OnClick(f,'LeftButton',down)
end
local function tap()press(true);press(false)end
local function bags(bag,combined)
 local parent={IsVisible=visible}
 if combined then ContainerFrameCombinedBags=parent else ContainerFrame2=parent end
 local backpack={IsVisible=visible,containerFrame=parent,GetParent=function()return parent end,
  GetBagID=function()return bag end,GetID=function()return 2 end}
 function C_Bank.CanUseBank(k)return kind==8 and k==8 end
 function C_Container.GetContainerNumSlots(id)return id==15 and 5 or id==bag and 16 or 0 end
 function C_Container.UseContainerItem(id,i,unit,bankType,reagent)
  assert(id==bag and i==2 and unit==nil and bankType==8 and reagent==false)
  assert(kind==8 and not combat and not locked and P.bankOpen and not P.open)
  moves=moves+1
 end
 SmartNavigation.currentButton=backpack
 poll()
 return backpack
end
local function lines()
 local text=''
 if P.bankCard and P.bankCard:IsShown() then
  for _,line in ipairs(P.bankCard.rows) do if line:IsShown() then text=text..line:GetText()..'|' end end
 end
 return text
end
"""
cases={
 'own materials vs market':"""stock[1]=2;stock[2]=0;bankItems[2]=1;bank();exit()
 local t=manual();respond(8)
 local r=t.book.items[1];local v=P:RecipeCash(t,r)
 assert(v and v.net==950 and v.cost==0 and v.cut==50 and v.margin==95 and not v.roi)
 assert(P:RecipeMargin(t,r).net==900)
 local panel=P.recipePanel
 assert(panel.left:GetText():find('Buy all') and panel.totals.lines[4][1]:GetText()=='Cash profit')
 assert(panel.totals.lines[1][1]:GetText()=='Cash cost' and panel.totals.margin:GetText()=='95% margin')
 moveHouse(t);assert(P:RecipeCash(t,r).net==850)
 epoch=epoch+40*86400;assert(P:RecipeCash(t,r).cost==30)""",
 'paid and on hand':"""stock[1]=2;stock[2]=0
 P:SaveOrderReceipt({job={id=2},qty=1,total=23})
 P:SaveOrderReceipt({job={id=2},qty=1,total=25})
 local t=manual();respond(8);local r=t.book.items[1]
 assert(P:RecipeCash(t,r).cost==24)
 local state=t.book.state
 state.waitingMail=nil;stock[2]=1;state.costLots={{id=2,qty=2,total=47,used=1,at=epoch,orders={1}}}
 for i=1,3 do assert(P:RecipeCash(t,r).cost==23 and state.costLots[1].used==1) end
 state.costLots[1].total=nil;assert(P:RecipeCash(t,r).cost==30)""",
 'single recipe cash ignores other saved plans':"""stock[1]=2;stock[2]=2
 local t=manual();respond(8);local r=t.book.items[1]
 local s=t.book.state;s.plan[2329]=1;s.planOrder={[2329]=1}
 assert(P:RecipeCash(t,r).cost==0 and s.plan[2329]==1)
 s.plan[2329]=nil;s.plan[r.id]=3;assert(P:RecipeCash(t,r).cost==70)
 stock[1]=0;stock[2]=0;assert(not P:RecipeCash(t,r))""",
 'deposit combined bag zero':"""six();enter();bags(0,true)
 assert(P.bankBound and lines():find('Move stack to bank') and lines():find('Keep 2 in bags'),lines())
 press(true);assert(moves==0);press(false);press(false);poll();assert(moves==1)
 exit();assert(not bindings.PAD3 and not P.bankCard:IsShown())""",
 'partial stack advice':"""six();stock[2]=8;bankItems[2]=3
 enter();bags(0,true)
 assert(lines():find('Keep 6') and lines():find('Split off 2'),lines())
 assert(moves==0)
 exit()""",
 'deposit separate bag':"""enter();bags(3);assert(P.bankBound);tap();assert(moves==1 and P.db.bankAssistLastStack=='deposit')""",
 'deposit cancelled on change':"""enter();local bag=bags(1)
 press(true);SmartNavigation.currentButton=b;press(false);SmartNavigation.currentButton=bag
 press(true);bankItems[2]=4;press(false);bankItems[2]=2
 press(true);locked=true;press(false);locked=false
 press(true);kind=9;press(false);kind=8
 press(true);MerchantFrame={IsVisible=visible};press(false);MerchantFrame=nil
 press(true);C_Bank.CanUseBank=nil;press(false);poll();assert(not P.bankBound)
 bags(0,true);press(true);exit();press(false);assert(moves==0)""",
 'unknown bags refused':"""enter();bags(-1);assert(not P.bankBound);bags(9);assert(not P.bankBound)
 local bag=bags(1);assert(P.bankBound);ContainerFrame2=nil;poll();assert(not P.bankBound and moves==0)""",
 'native catcher and accessor':"""function GetBindingAction(k,o) if k=='PAD3' and o then return 'CLICK :LeftButton' end return '' end
 enter();SmartNavigation.bindingActive=nil;SmartNavigation.currentButton=nil
 function SmartNavigation:GetCurrentButton()return b end
 panel.purchasedBankTabData=nil;poll();assert(P.bankBound and lines():find('Move stack to bags'),lines())
 tap();assert(moves==1 and P.db.bankAssistLastStack=='withdraw')
 function SmartNavigation:IsCursorHidden()return true end
 poll();assert(not P.bankBound)""",
 'stale focus and nonempty override':"""enter();local bag=bags(2)
 function SmartNavigation:GetCurrentButton()return nil end
 poll();assert(not P.bankBound)
 SmartNavigation.GetCurrentButton=nil
 function GetBindingAction()return 'CLICK Other:LeftButton' end
 poll();assert(not P.bankBound and lines():find('Assigned elsewhere'),lines())
 assert(P.db.bankAssistStatus=='binding' and moves==0)""",
 'read recovery':"""enter();press(true);function SmartNavigation:GetCurrentButton()error('rebuilding') end
 local function tick(dt)clock=clock+dt;P.openBindingOwner.scripts.OnUpdate(P.openBindingOwner,dt)end
 tick(.15);assert(not P.bankBound and P.db.bankAssistFault=='selection')
 SmartNavigation.GetCurrentButton=nil;tick(.2);assert(not P.bankBound)
 tick(.4);assert(P.bankBound);press(false);assert(moves==0);tap();assert(moves==1)""",
 'whole stack once':"""bankItems[2]=20;enter();assert(P.bankBound and lines():find('x20'),lines())
 assert(bindings.PAD3.owner==P.bankOwner)
 press(true);assert(moves==0);press(false);press(false);assert(moves==1)
 for n=1,10 do poll() end
 assert(moves==1);exit();assert(not bindings.PAD3 and not P.bankCard:IsShown())""",
 'allocation after AH and mailbox':"""six();bankItems[2]=20
 P:SaveOrderReceipt({job={id=2},qty=1,total=120,name='Sungrass'})
 enter()
 local r=P.bankCrafts.byID[2]
 assert(r.need==6 and r.bags==2 and r.mail==1 and r.take==3,lines())
 assert(lines():find('17 extra',1,true),lines())
 assert(lines():find('Take 3') and lines():find('3   A Stone') and lines():find('x20'),lines())
 tap();assert(moves==1);stock[2]=22;bankItems[2]=nil;b.itemInfo=nil
 event('BAG_UPDATE_DELAYED');P:TickBank(.3);poll()
 assert(#P.bankCrafts==0 and not P.bankBound and not P.bankCard:IsShown())""",
 'shared allocation':"""six();bankItems[2]=5;local state=P.db.materialPrefs.A
 state.plan[2329]=4;state.planOrder[2329]=100
 enter();local r=P.bankCrafts.byID[2]
 assert(r.need==10 and r.take==5 and #r.uses==2 and r.uses[1].qty==4 and r.uses[2].qty==1,lines())
 SmartNavigation.currentButton=nil;poll();assert(not P.bankBound and lines():find('5   Sungrass'),lines())""",
 'mail already collected':"""six();P:SaveOrderReceipt({job={id=2},qty=2,total=300})
 P.ordered={[2]={confirmed=true,qty=2}};mail={};event('MAIL_SHOW');event('MAIL_INBOX_UPDATE')
 stock[2]=4;bankItems[2]=12;enter()
 assert(P.bankCrafts.byID[2].take==2,lines())""",
 'slot or stack changed':"""enter();press(true);slot=4;press(false);slot=2;press(true);bankItems[2]=3;press(false)
 bankItems[2]=2;press(true);locked=true;press(false);locked=false
 press(true);event('PLAYERBANKSLOTS_CHANGED',2);press(false);assert(moves==0)""",
 'closed or account':"""enter();press(true);kind=9;press(false);poll()
 assert(not P.bankBound);kind=8;poll();press(true);exit();press(false);assert(moves==0)""",
 'cursor and combat':"""enter();press(true);function CursorHasItem()return true end;press(false);poll();assert(not P.bankBound)
 CursorHasItem=nil;poll();press(true);combat=true;press(false);poll();combat=false;event('PLAYER_REGEN_ENABLED')
 assert(not bindings.PAD3 and moves==0)""",
 'different owner':"""enter();press(true);function GetBindingAction()return 'CLICK OtherButton:LeftButton' end
 press(false);poll();assert(not P.bankBound and moves==0)""",
 'keyboard returns':"""enter();assert(P.bankBound);PadChat_Toggle()
 assert(P.open and P.searchField and P.searchField.label=='Bank search' and not P.bankBound)
 assert(moves==0)""",
 'no slot or native focus':"""enter();SmartNavigation.bindingActive=false;poll();assert(not P.bankBound)
 SmartNavigation.bindingActive=true;GamepadMode.FrameControlsManager.isUIFocused=false;poll();assert(not P.bankBound)
 GamepadMode.FrameControlsManager.isUIFocused=true;tab=0;poll();assert(not P.bankBound)
 tab=16;poll();assert(not P.bankBound);tab=15;poll();assert(P.bankBound)
 press(true);SmartNavigation.currentButton=nil;press(false);poll();assert(not P.bankBound and moves==0)""",
 'bank no longer usable':"""enter();press(true);function C_Bank.CanUseBank()return false end
 press(false);poll();assert(moves==0 and not P.bankBound and not P.bankCard:IsShown())""",
 'keep allocation on conflicting key':"""six();bankItems[2]=3
 function GetBindingAction()return 'CLICK OtherButton:LeftButton' end
 enter();assert(not P.bankBound and lines():find('Take 3') and lines():find('Still need 1') and not lines():find('Move stack'),lines())""",
 'no loop on failure':"""enter();function C_Container.UseContainerItem() moves=moves+1;error('full') end
 tap();for i=1,30 do poll() end;assert(moves==1)""",
}
env.update(setup=setup,cases=cases)
exec('for name,case in cases.items():'+source.split('for name,case in cases.items():')[1],env)


