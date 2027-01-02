"""Standalone vendor discovery, price checks, expiry, Deal UI and no purchasing."""
from pathlib import Path
src=Path(__file__).with_name('test-recipe-profit.py')
g={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('\ncases={')[0],g)
setup=g['setup']+g['receipts']+"""
local who=3348
function UnitFactionGroup() return 'Horde' end
function UnitGUID(unit)
 if unit=='player' then return 'A' end
 if unit=='npc' and who then return 'Creature-0-1-2-3-'..who..'-000' end
end
function UnitName()return "Kor'geld" end
local px,py=.5601,.341
C_Map=C_Map or {}
function C_Map.GetBestMapForUnit()return 1454 end
function C_Map.GetPlayerMapPosition()return {x=px,y=py} end
function C_Map.GetMapWorldSize()return 1500,1000 end
local shop={{3371,18,5},{3372,180,5},{8925,2250,5},{18256,27000,5},{5642,1620,1,1},{13478,11700,1,0}}
C_MerchantFrame={}
function GetMerchantNumItems() return #shop end
function GetMerchantItemID(i)return shop[i][1] end
function C_MerchantFrame.GetItemInfo(i)
 local x=shop[i]
 return {name=titles[x[1]],price=x[2],stackCount=x[3],numAvailable=x[4] or -1,isPurchasable=true,hasExtendedCost=x[5] or false}
end
function BuyMerchantItem()error('must never buy')end
function C_Item.GetItemInfo(id) return 'Vendor '..id,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,7,0,id==333 and 1 or 0 end
local function prices()
 P:VendorOpportunities();local b=P:FlipPreferences().flips
 for id,value in pairs({[3371]=20,[3372]=44,[18256]=5487,[8925]=473}) do b.localAH[id]={at=epoch,price=value} end
 return b
end
local function enter()
 who=nil;PadChat_Toggle();spoke(1,0,'Sales');hit('PADDLEFT')
 assert(P.tool.auction=='ahFlips' and P.toolHeader.flipControls[1]:IsShown())
end
local function merchant()
 visit('CLOSED');P.auctionOpen=false
 MerchantFrame={selectedTab=1,page=1,IsShown=function()return true end,GetRight=function()return 360 end,
  GetTop=function()return 690 end,GetEffectiveScale=function()return 1 end}
 titles[3371]='Empty Vial';titles[3372]='Leaded Vial';titles[8925]='Crystal Vial'
 titles[18256]='Imbued Vial';titles[5642]='Recipe: Free Action Potion';titles[13478]='Recipe: Elixir of Superior Defense'
 local function button(i) return {GetName=function()return 'MerchantItem'..i..'ItemButton' end} end
 local pad,mouse
 GameTooltip={GetOwner=function()return pad and button(pad) end,IsShown=function()return pad~=nil end}
 function GetMouseFoci()return mouse and {button(mouse)} or {} end
 local function tick(n)
  clock=clock+(n or .11);P:PollVendorHint(n or .11)
  return P.vendorTip
 end
 local function aim(a,b)
  pad,mouse=a,b
  return tick()
 end
 return tick,aim
end
local function wireScan()
 function api.MakeItemKey(id)return {itemID=id} end
 function api.GetItemKeyInfo(key)return {itemName='Item'..key.itemID,isCommodity=true} end
 function api.SendSearchQuery(key) scans=scans+1 end
 function api.HasFullCommoditySearchResults()return true end
 function api.GetNumCommoditySearchResults()return 1 end
 function api.GetCommoditySearchResultInfo(id) return {itemID=id,unitPrice=id*2,auctionID=id,quantity=10} end
end
local function advance()
 clock=clock+1;P:PollMarket(.25)
end
"""
marker="""prices();local tick,aim=merchant()
who=nil;px=.5501;py=.341
local F=getmetatable(P.frame).__index
local lines,scans,states=0,0,{}
function F:SetTexCoord(...)self.uv={...}end
function F:SetAlpha(n)self.alpha=n end
function F:SetScale(n)self.scale=n end
function F:GetScale()return self.scale or 1 end
function F:CreateLine()
 local line={};lines=lines+1
 function line:SetColorTexture(...)self.rgba={...}end
 function line:SetThickness(w)self.width=w end
 function line:ClearAllPoints()end
 function line:SetStartPoint(anchor,parent,x,y)assert(anchor=='CENTER');self.start={x,y}end
 function line:SetEndPoint(anchor,parent,x,y)assert(anchor=='CENTER');self.finish={x,y}end
 return line
end
function UIParent:GetWidth()return 1440 end
function UIParent:GetHeight()return 900 end
function UIParent:GetEffectiveScale()return .8 end
local facing=0
function GetPlayerFacing()return facing end
local original=UnitGUID
function UnitGUID(u)
 if states[u] then return 'Creature-0-1-2-3-'..states[u]..'-000' end
 return original(u)
end
local byUnit,plates={},{}
local function plate(unit,id,x,y)
 local t={token=unit,x=x,y=y,shown=true,scale=.8}
 states[unit]=id;byUnit[unit]=t;plates[#plates+1]=t
 function t:IsForbidden()return self.forbidden or false end
 function t:GetUnit()return self.token end
 function t:IsVisible()return self.shown end
 function t:GetCenter()assert(not self.forbidden);return self.x,self.y-10 end
 function t:GetTop()return self.y end
 function t:GetEffectiveScale()return self.scale end
 return t
end
C_NamePlate={
 GetNamePlates=function()scans=scans+1;return plates end,
 GetNamePlateForUnit=function(unit)return byUnit[unit]end
}
local function close(a,b)return math.abs(a-b)<.001 end
"""
cases={
 'idle vendor updates preserve selection and scan note':"""local b=prices()
 b.localAH[3371].at=epoch-86400+2;enter()
 hit('PADDDOWN');local t=P.tool
 assert(t.items[t.index].compareID==3372)
 t.scanNote='Checked 4 items'
 epoch=epoch+1;advance();assert(P.tool==t and #t.items==2)
 epoch=epoch+1;advance()
 assert(P.tool==t and #t.items==1 and t.index==1 and t.items[1].compareID==3372)
 assert(P.keyboardHint.text:find('Checked 4 items') and scans==0 and #queries==0)""",
 'still held when the last deal expires':"""local b=prices()
 for _,q in pairs(b.localAH)do q.at=epoch-86400+1 end
 wireScan();enter();edge('PAD1','Down')
 epoch=epoch+1;advance();edge('PAD1','Up')
 assert(not P.tool.items[1].flip and #queries==0 and not P.flipScan and scans==0)
 hit('PAD1');assert(P.flipScan);advance();assert(scans==1)""",
 'empty list rejects a stale mouse release before the next frame':"""wireScan();enter()
 local btn=P.toolButtons[1];btn.scripts.OnMouseDown(btn,'LeftButton')
 P.recipeRate=15
 btn.scripts.OnClick(btn,'LeftButton')
 assert(not P.flipScan and #queries==0 and scans==0)""",
 'demand label switches at the report cutoff':"""prices()
 function GetCurrentRegion()return 1 end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 P.marketReport={at=epoch-36*3600+1,house='US PvP Horde',stamp='Test',units={[3371]=0}}
 enter();local line=P.marketSummary.source
 assert(line:IsShown() and line.text:find('Est. 0/day',1,true) and P.tool.items[1].flip.risk=='Low volume')
 epoch=epoch+1;advance()
 assert(line.text:find('Report expired') and not P.tool.items[1].flip.volume)
 P.marketReport={at=epoch,house='EU PvP Horde',stamp='Test',units={[3371]=999}}
 advance();assert(line.text:find('Different market') and not line.text:find('999'))
 assert(#queries==0 and scans==0)""",
 'age rollover never cancels an active price scan':"""local b=prices()
 b.localAH[3371].at=epoch-86400+1
 wireScan();enter();hit('PAD4');local s=P.flipScan
 epoch=epoch+1;advance()
 assert(s and P.flipScan==s and scans==1 and s.id)
 event('COMMODITY_SEARCH_RESULTS_UPDATED',s.id);assert(s.checked==1)
 hit('PAD4');assert(not P.flipScan and P.tool.auction=='ahFlips' and scans==1)""",
 'scan skips broken keys and mismatched saved goods':"""local b=prices()
 b.shops[3348]={id=3348,name='Test',at=epoch,items={
  [999888]={id=999887,n=2,total=42},bad={id=1,n=1,total=10},[999777]=false,
  [3371]={id=3371,n=5,total=10}}}
 wireScan();enter();assert(P.tool.items[1].query=='Empty Vial')
 hit('PAD4');local s=P.flipScan;assert(s)
 for _,id in ipairs(s.ids)do assert(type(id)=='number' and id~=999888 and id~=999777) end
 assert(scans==0)""",
 'late clock restores the unchanged idle tab':"""local b=prices();enter()
 local now=time
 function time()return nil end
 advance();assert(not P.tool.items[1].flip and P.tool.items[1].label:find('Waiting'))
 hit('PAD1');assert(not P.flipScan and #queries==0)
 time=now;advance();assert(P.tool.items[1].compareID==3371 and scans==0)""",
 'limits preview uses pending choices without alerting':marker+"""local rules=P:VendorLimits()
 local function check(s)
  local sample=P:VendorAlertPreview(rules)
  assert(sample:find(s,1,true),sample)
  assert(not P.vendorAlert and not P.vendorSeen and not P.lastVendorAlert and not P.vendorTip)
 end
 check("Kor'geld");check('1 pack qualifies')
 rules.yards=10;check('Out of range')
 rules.yards=15;rules.profit=100;check('Below your limits')
 rules.profit=5;rules.age=15;epoch=epoch+900;check('Refresh')
 rules.nearby=false;check('off')
 assert(P:VendorLimits().yards==25 and P:VendorLimits().profit==5 and scans==0)""",
 'limits preview explains separate timers':marker+"""local rules=P:VendorLimits()
 tick(1);tick(8)
 local s=P:VendorAlertPreview(rules)
 assert(s:find('Repeat in') and s:find("Kor'geld"),s)
 px=.606;py=.489
 s=P:VendorAlertPreview(rules);assert(s:find('Next alert in') and s:find('Felika'),s)
 rules.gap=0
 assert(P:VendorAlertPreview(rules):find('qualifies'))
 assert(not P.vendorSeen[3367] and not P.vendorAlert)""",
 'preview does not treat ordinary browse history as confirmed':marker+"""local b=P:FlipPreferences().flips
 b.localAH={}
 P:RecordAsk(3371,25)
 local s=P:VendorAlertPreview(P:VendorLimits())
 assert(s:find('Refresh'),s)
 tick(2);assert(not P.vendorAlert and not P.vendorTip and scans==0)""",
 'legacy shop with missing map preserves actual stock':marker+"""local b=P:FlipPreferences().flips
 b.shops[3348]={id=3348,name="Kor'geld",at=epoch,items={[3372]={id=3372,n=5,total=100}}}
 local f=tick(1)
 assert(f and P.vendorAlert and P.vendorAlert.shop.id==3348 and P.vendorAlert.shop.map==1454)
 assert(#f.rows==1 and f.rows[1].result.text=='+'..expectedMoney(0,1,9))
 assert(b.shops[3348].map==nil)""",
 'short approach while already walking':marker+"""P:SaveVendorLimits({yards=5})
 px=.54;assert(not tick(.6))
 event('PLAYER_STARTED_MOVING')
 px=.556;tick(.21);assert(not P.vendorAlert)
 px=.56-4/1500;local f=tick(.21)
 assert(f and f:IsShown() and P.vendorAlert and P.vendorAlert.shop.id==3348)
 event('PLAYER_STOPPED_MOVING')
 tick(8);assert(not f:IsShown() and not P.vendorMoving and scans<5)""",
 'known shop during a map position outage':marker+"""who=3348
 local b=P:FlipPreferences().flips;px=nil
 event('MERCHANT_SHOW');tick(1)
 assert(b.shops[3348] and b.shops[3348].x==.56)
 event('MERCHANT_CLOSED');who=nil
 px=.56;tick(601)
 assert(P.vendorAlert and P.vendorAlert.shop.id==3348)""",
 'learned coordinates survive a loading merchant update':marker+"""who=91234
 local b=P:FlipPreferences().flips
 event('MERCHANT_SHOW');tick(1)
 local saved=b.shops[91234]
 assert(saved and saved.x==px)
 px=nil;event('MERCHANT_UPDATE');tick(1)
 assert(b.shops[91234].x==saved.x and b.shops[91234].map==1454)
 C_Map.GetBestMapForUnit=function()return 1455 end
 event('MERCHANT_UPDATE');tick(1)
 assert(not b.shops[91234].x)
 """,
 'cross map when directions unavailable':marker+"""F.CreateLine=nil
 local f=tick(1);assert(f and f:IsShown())
 px=nil;C_Map.GetBestMapForUnit=function()return 1413 end
 tick(.11);assert(not f:IsShown() and not P.vendorAlert)""",
 'soft target cannot cross a known map boundary':marker+"""states.softinteract=3348
 px=nil;C_Map.GetBestMapForUnit=function()return 1455 end
 tick(1);assert(not P.vendorAlert)
 C_Map.GetBestMapForUnit=function()return 1454 end
 tick(2);assert(P.vendorAlert and P.vendorAlert.shop.id==3348 and not P.vendorTip.pin:IsShown())""",
 'fresh interaction target while stationary':marker+"""px=nil;tick(1);assert(not P.vendorAlert)
 states.softinteract=3348;tick(.51)
 assert(P.vendorAlert and P.vendorAlert.shop.id==3348)""",
 'faction price spike after visiting neutral house':marker+"""local st=P:FlipPreferences()
 st.askHistory={['local']={[3371]={{at=epoch-86400,day=math.floor(epoch/86400)-1,price=10}}},
 neutral={[3371]={{at=epoch-86400,day=math.floor(epoch/86400)-1,price=100}}}}
 P.recipeRate=15
 tick(1);assert(not P.vendorAlert)
 local a=P:VendorOpportunities()[1]
 assert(a.risk=='Price spike' and P.recipeRate==15)""",
 'no movement after zoning':marker+"""px=.46
 event('PLAYER_STARTED_MOVING');tick(.2)
 event('PLAYER_LEAVING_WORLD');assert(not P.vendorMoving)
 event('PLAYER_ENTERING_WORLD');assert(not P.vendorMoving)""",
 'configured range and compass':marker+"""px=.53
 assert(P:SaveVendorLimits({yards=40}));assert(not tick(1))
 assert(P:SaveVendorLimits({yards=50}))
 local f=tick(1)
 assert(f and f:IsShown() and f.pin:IsShown() and P.vendorAlert.radius==50)
 assert(f.pin.dx>.999)
 P:SaveVendorLimits({yards=10})
 assert(not f:IsShown() and not f.pin:IsShown() and not P.vendorUntil)""",
 'soft interact respects known range':marker+"""states.softinteract=3348
 P:SaveVendorLimits({yards=10});tick(2);assert(not P.vendorAlert)
 px=.56-10/1500;tick(2);assert(P.vendorAlert and P.vendorAlert.shop.id==3348)""",
 'minimum profit and return apply to every pack':"""local b=prices();local tick=merchant();who=nil
 b.localAH={[3371]={price=20,at=epoch},[3372]={price=44,at=epoch}}
 P:SaveVendorLimits({profit=100,percent=0});tick(1);assert(not P.vendorAlert)
 P:SaveVendorLimits({profit=75,percent=400});tick(1);assert(not P.vendorAlert)
 P:SaveVendorLimits({profit=75,percent=300});local f=tick(1)
 assert(f and f:IsShown() and #f.rows==1 and f.rows[1].result.text=='+'..expectedMoney(0,0,75))
 P:SaveVendorLimits({profit=5,percent=0,repeatMins=1})
 tick(61);assert(P.vendorAlert and f.rows[2].result.text=='+'..expectedMoney(0,0,9))
 P:SaveVendorLimits({profit=10,percent=0,repeatMins=1})
 tick(61);assert(P.vendorAlert and not f.rows[2].result:IsShown())""",
 'custom age is strict and shows age of older quotes':"""local b=prices();local tick=merchant();who=nil
 b.localAH={[3371]={price=20,at=epoch-900}}
 P:SaveVendorLimits({age=15});tick(1);assert(not P.vendorAlert)
 b.localAH[3371].at=epoch-7201;P:SaveVendorLimits({age=180});local f=tick(1)
 assert(P.vendorAlert and f.rows[1].flag.text=='2h ago')
 who=3348;event('MERCHANT_SHOW');tick(.6)
 assert(not f:IsShown() and P.vendorView.items[1].reason=='Recheck')""",
 'short duration and price expiry':"""local b=prices();local tick=merchant();who=nil
 P:SaveVendorLimits({duration=3,age=30,repeatMins=1})
 local f=tick(1);tick(2.9);assert(P.vendorAlert);tick(.11);assert(not P.vendorAlert)
 b.localAH[3371].at=epoch-1799;tick(60);assert(P.vendorAlert)
 tick(1.01);assert(not f:IsShown() and not P.vendorAlert)
 b.localAH[3371].at=epoch-1800;tick(61);assert(not P.vendorAlert)""",
 'repeat timer and gap between vendors':"""local b=prices();local tick=merchant();who=nil
 P:SaveVendorLimits({repeatMins=1,gap=30,duration=3})
 tick(1);assert(P.vendorAlert and P.vendorAlert.shop.id==3348)
 px=.606;py=.489;tick(29);assert(not P.vendorAlert)
 tick(1);assert(P.vendorAlert and P.vendorAlert.shop.id==3367)
 px=.56;py=.341;tick(29);assert(not P.vendorAlert)
 tick(1);assert(P.vendorAlert and P.vendorAlert.shop.id==3348)""",
 'shop and nearby can be used separately':"""local b=prices();local tick=merchant();who=nil
 P:SaveVendorLimits({nearby=false,profit=10000});tick(1);assert(not P.vendorAlert)
 who=3348;event('MERCHANT_SHOW');local f=tick(.6);assert(f:IsShown() and #P.vendorView.deals==2)
 event('MERCHANT_CLOSED');who=nil
 P:SaveVendorLimits({shop=false,repeatMins=1});tick(61);assert(P.vendorAlert)
 who=3348;event('MERCHANT_SHOW');tick(.6);assert(not f:IsShown() and b.shops[3348] and P.vendorLive)
 event('MERCHANT_CLOSED');who=nil
 tick(25);assert(not P.vendorAlert)
 tick(39);assert(P.vendorAlert)""",
 'legacy master and invalid settings':"""local b=prices();local tick=merchant();who=nil
 P.db.hideVendorAlerts=true;tick(1);assert(not P.vendorAlert and not P:VendorLimits().nearby and not P:VendorLimits().shop)
 P:SaveVendorLimits({nearby=false,shop=false,yards=70});tick(1)
 assert(P.db.hideVendorAlerts and not P.vendorAlert)
 P:FlipAlerts();assert(P:VendorLimits().yards==70 and P:VendorLimits().nearby and P:VendorLimits().shop)
 P.db.vendorLimits={yards=9000,age='60',gap=-1,profit=0,percent=-10,repeatMins={},duration=0}
 local t=P:VendorLimits()
 assert(t.yards==25 and t.age==120 and t.gap==15 and t.profit==5 and t.percent==10 and t.repeatMins==10 and t.duration==7)
 tick(1);assert(P.vendorAlert.radius==25)""",
 'direction follows player and eases out':marker+"""local f=tick(1);local pin=f.pin
 assert(f and f:IsShown() and f.alpha==0 and pin:IsShown() and not f.badge:IsShown())
 assert(pin.dx>.999 and close(pin.dy,0) and not pin.large and f.h==53 and f.w==332)
 tick(.1);assert(close(f.alpha,.5))
 facing=math.pi/2;tick(.1);assert(f.alpha==1 and close(pin.dx,0) and pin.dy<-.999)
 facing=math.pi;tick(.1);assert(pin.dx<-.999 and close(pin.dy,0))
 facing=math.pi*1.5;tick(.1);assert(close(pin.dx,0) and pin.dy>.999)
 facing=0;px=.56;py=.353;tick(.1);assert(close(pin.dx,0) and pin.dy>.999)
 px=.5601;py=.341;tick(.1);assert(not pin:IsShown() and f.badge:IsShown())
 px=.566;tick(.1);assert(pin:IsShown() and pin.dx<-.999)
 tick(5.5);assert(f.alpha==1)
 tick(.4);assert(close(f.alpha,.5))
 tick(.41);assert(not f:IsShown() and not pin:IsShown() and not P.vendorAlert and not P.vendorUntil)
 tick(6);assert(not f:IsShown() and lines==5 and scans<12)""",
 'verified scaled nameplate follows and drops on recycling':marker+"""local other=plate('nameplate1',111,40,60)
 local t=plate('nameplate2',3348,400,300);t.scale=1.2
 local f=tick(1);local pin=f.pin
 assert(pin:IsShown() and pin.large and pin.dy==-1 and f.badge:IsShown())
 assert(pin.point[2]==UIParent and close(pin.point[4],600) and close(pin.point[5],469))
 t.x=460;tick(.1);assert(close(pin.point[4],690))
 states[t.token]=123;tick(.1);assert(not pin.large and pin.point[2]==f)
 t.forbidden=true;states[t.token]=3348;tick(.5);assert(not pin.large)
 t.forbidden=false;t.shown=false;tick(.5);assert(not pin.large)
 t.shown=true;t.y=850;tick(.5);assert(not pin.large)
 t.y=300;tick(.1);assert(pin.large)
 event('PLAYER_REGEN_DISABLED');assert(not pin:IsShown() and not f:IsShown() and not P.vendorAlert)""",
 'explicit NPC and shop reset':marker+"""local a=plate('nameplate1',3348,300,200)
 local b=plate('nameplate2',3348,800,250)
 local f=tick(1);local pin=f.pin
 assert(not pin.large)
 states.softinteract=3348;byUnit.softinteract=b;tick(.1)
 assert(pin.large and close(pin.point[4],800))
 tick(6.5);assert(close(f.alpha,.5))
 who=3348;event('MERCHANT_SHOW');tick(.6)
 assert(f:IsShown() and f.alpha==1 and not pin:IsShown() and not P.vendorAlert and f.badge:IsShown())
 tick(10);assert(f:IsShown() and f.alpha==1)
 event('MERCHANT_CLOSED');assert(not f:IsShown())""",
 'missing direction does not suppress profit':marker+"""GetPlayerFacing=nil;C_NamePlate=nil
 local f=tick(1);tick(.5)
 assert(f:IsShown() and f.alpha==1 and f.badge:IsShown() and not f.pin:IsShown())
 C_Map.GetBestMapForUnit=function()return 1440 end
 tick(.1);assert(not f:IsShown() and not P.vendorAlert)""",
 'motion and stale quote cleanup':marker+"""local b=P:FlipPreferences().flips
 b.localAH[3371].at=epoch-7199
 local f=tick(1)
 assert(f:IsShown() and P.vendorAlert and f.pin:IsShown())
 tick(.6);assert(close(f.alpha,.5))
 tick(.42);assert(not f:IsShown() and not f.pin:IsShown())
 tick(1);assert(not f:IsShown())""",
 'no marker for unrelated unit or unreadable bearing':marker+"""local t=plate('nameplate1',3388,430,210)
 states.softinteract=3348;byUnit.softinteract=t;facing=nil
 local f=tick(1);tick(.5)
 assert(not f.pin:IsShown() and f.alpha==1 and f:IsShown())
 facing=0;tick(.2);assert(f.pin:IsShown() and not f.pin.large)
 P:FlipAlerts();assert(not f:IsShown() and not f.pin:IsShown() and not P.vendorAlert)""",
 'missing line API still fades':marker+"""F.CreateLine=nil
 local f=tick(1);tick(.5)
 assert(not f.pin and f.badge:IsShown() and f.alpha==1 and f:IsShown())
 tick(6.1);assert(close(f.alpha,.5));tick(.42);assert(not f:IsShown())""",
 'two missing compass positions respect map boundary':marker+"""local f=tick(1)
 assert(f.pin:IsShown())
 px=.45;tick(.2);assert(not f.pin:IsShown() and f.badge:IsShown())
 px=nil;tick(.2);assert(not f.pin:IsShown())
 px=.556;py=.347;tick(.2)
 assert(f.pin:IsShown() and close(f.pin.dx,math.sqrt(.5)) and close(f.pin.dy,math.sqrt(.5)))
 event('PLAYER_LEAVING_WORLD')
 assert(not f:IsShown() and not f.pin:IsShown())""",
 'shop coin columns fit large values and restore spacing':"""local b=prices()
 local tick,aim=merchant()
 b.localAH[3371].price=19999999999
 event('MERCHANT_SHOW');local f=tick(1)
 local function measure(t)
  function t:SetFont(_,n)self.size=n end
  function t:GetStringWidth()
   local icons=0
   local s=self.text:gsub('|T.-:(%d+):0:0|t',function(w)icons=icons+tonumber(w);return '' end)
   return #s*(self.size or 13)*.58+icons
  end
 end
 local row=f.rows[1]
 measure(f.summary);measure(row.result)
 function f.summary:IsTruncated()return self:GetStringWidth()>self.w end
 aim(1)
 assert(f.summary:GetStringWidth()<=f.summary.w and row.result:GetStringWidth()<=row.result.w)
 assert(f.summary.text:find('AH ',1,true) and f.summary.text:find('each',1,true),f.summary.text)
 assert(row.result.text=='+'..expectedMoney(9499999,99,77,12),row.result.text)
 b.localAH[3371].price=23;tick(6)
 assert(f.summary.text:find(expectedMoney(0,0,23),1,true) and row.result.text=='+'..expectedMoney(0,0,91))
 assert(P.vendorView.items[1].net==109 and f.h==75 and row.title.w>100)""",
 'partial rows fail independently while inventory loads':"""local b=prices();local tick,aim=merchant()
 local original=C_MerchantFrame.GetItemInfo
 function C_MerchantFrame.GetItemInfo(i)if i~=1 then return original(i) end end
 event('MERCHANT_SHOW');local f=tick(1)
 assert(f:IsShown() and P.vendorView.items[1].reason=='Not loaded' and P.vendorView.items[2].profit==29)
 assert(#f.rows==1 and f.h==53 and f.rows[1].title.text=='Leaded Vial')
 assert(not b.shops[3348] and not P.vendorBasket)
 C_MerchantFrame.GetItemInfo=original;tick(.6)
 assert(b.shops[3348].items[3371] and P.vendorView.items[1].profit==77 and #f.rows==2 and f.h==75)""",
 'second page gains appear on page one when there is room':"""local b=prices();local tick,aim=merchant()
 for i=7,11 do shop[i]={50000+i,5,1};titles[50000+i]='Sample '..i end
 b.localAH[50011]={at=epoch,price=1000}
 function UIParent:GetHeight()return 900 end
 event('MERCHANT_SHOW');local f=tick(1)
 assert(#f.rows==3 and f.rows[1].flag.text=='P2' and f.rows[1].title.text=='Sample 11')
 aim(3);assert(P.vendorView.slot==nil and not f.rows[1].bg:IsShown())
 MerchantFrame.page=2;aim(1);assert(f.rows[1].bg:IsShown() and not f.rows[1].flag:IsShown())
 assert(f.rows[2].flag.text=='P1' and f.h==97)""",
 'compact gains only with pad and mouse':"""local b=prices()
 local tick,aim=merchant()
 b.localAH[3371].price=23;b.localAH[3372].price=54;b.localAH[8925].price=472;b.localAH[18256]=nil
 local state=P:FlipPreferences()
 state.askHistory={['local']={[3371]={{price=8,day=math.floor(epoch/86400)-1}}}}
 event('MERCHANT_SHOW');local f=tick(.6)
 assert(f:IsShown() and #f.rows==2 and f.w==332 and f.h==75 and not f.purchase and not f.note)
 assert(f.rows[2].flag.text=='Price spike' and f.rows[2].result.text=='+'..expectedMoney(0,0,91),f.rows[2].flag.text)
 assert(f.rows[1].result.text=='+'..expectedMoney(0,0,76) and f.rows[1].qty.text=='×5')
 assert(P.vendorView.items[3].profit==-8 and P.vendorView.items[3].net==2242)
 assert(P.vendorView.items[4].reason=='No price' and P.vendorView.items[6].reason=='Sold out')
 assert(not b.shops[3348].items[3371].slot)
 aim(3,1);assert(P.vendorView.slot==nil and f.summary.text=='Est. after 5% fee')
 aim(nil,2);assert(f.rows[1].bg:IsShown() and f.summary.text:find(expectedMoney(0,0,54),1,true))
 assert(P.vendorView.items[2].net==256)
 aim(1);assert(f.rows[2].bg:IsShown() and not f.rows[1].bg:IsShown())
 for i=3,6 do aim(nil,i);assert(P.vendorView.slot==nil and f.summary.text=='Est. after 5% fee' and f.h==75) end
 aim(nil,nil);assert(not f.rows[1].bg:IsShown() and not f.rows[2].bg:IsShown())
 assert(not P.open and scans==0 and not P.flipScan and not next(f.scripts))""",
 'controller tooltip with cursor owner and buyback guard':"""prices()
 local tick,aim=merchant()
 event('MERCHANT_SHOW');local f=tick(1)
 function GameTooltip:GetOwner()return UIParent end
 function GameTooltip:GetItem()return 'Empty Vial','|Hitem:3371:0|h[Empty Vial]|h' end
 aim(3,2);assert(P.vendorView.slot==1 and f.rows[1].bg:IsShown())
 MerchantFrame.selectedTab=2;tick();assert(not f:IsShown())
 MerchantFrame.selectedTab=1;tick();assert(f:IsShown())
 function GameTooltip:IsForbidden()return true end
 aim(1,2);assert(P.vendorView.slot==2 and f.rows[2].bg:IsShown())
 MerchantFrame.IsShown=function()return false end;tick()
 assert(not f:IsShown() and not P.vendorView and not P.vendorSlots and not P.vendorOpen)""",
 'whole shop follows native pages beyond the top ten':"""local b=prices()
 local tick,aim=merchant()
 for i=1,23 do shop[i]={50000+i,5,1};b.localAH[50000+i]={at=epoch,price=500+i};titles[50000+i]='Sample '..i end
 event('MERCHANT_SHOW');local f=tick(1)
 assert(#P.vendorView.deals==23 and f.summary.text:find('10 of 23') and f.h==251)
 assert(f.rows[1].title.text=='Sample 10')
 for page=1,3 do
  MerchantFrame.page=page
  local count=math.min(10,23-10*(page-1))
  for i=1,count do
   aim(i);assert(f.rows[count-i+1].bg:IsShown() and P.vendorView.slot==(page-1)*10+i)
  end
 end
 aim(nil,nil)
 assert(f.summary.text:find('3 of 23') and f.rows[3].title:IsShown() and not f.rows[4].title:IsShown() and f.h==97)
 assert(scans==0 and #f.rows==10)""",
 'recheck, no listings and no speculative values':"""local b=prices()
 local tick,aim=merchant()
 local st=P:FlipPreferences()
 b.localAH={ [3372]={at=epoch-7200,price=999},[8925]={at=epoch},[18256]={at=epoch,price=5685} }
 b.neutralAH={[3371]={at=epoch,price=12345}}
 st.askHistory={['local']={[3371]={{price=10,at=epoch-900}},[8925]={{price=1000,at=epoch-1}}}}
 shop[7]={333,1,1};shop[8]={444,2,1,-1,true}
 b.localAH[333]={at=epoch,price=999};b.localAH[444]={at=epoch,price=999}
 event('MERCHANT_SHOW');local f=tick(.6)
 assert(P.vendorView.items[3371]==nil and P.vendorView.items[1].profit==29)
 assert(P.vendorView.items[2].reason=='Recheck' and P.vendorView.items[3].reason=='No listings')
 assert(P.vendorView.items[7].reason=='Restricted' and P.vendorView.items[8].reason=='Other cost')
 aim(1);assert(f.summary.text:find('15m ago') and #f.rows==2)
 aim(2);assert(not f.rows[1].bg:IsShown() and f.summary.text=='Est. after 5% fee')
 event('MERCHANT_CLOSED');assert(not f:IsShown() and scans==0)""",
 'unpriced shop is silent even on highlight':"""local tick,aim=merchant()
 event('MERCHANT_SHOW');local f=tick(1)
 assert(not f and #P.vendorView.deals==0)
 for i=1,6 do aim(i);aim(nil,i);assert(not P.vendorTip) end
 assert(not P.open and scans==0)""",
 'two pages of unverified equipment stay silent':"""local b=prices();local tick,aim=merchant()
 function C_Item.GetItemInfo(id)return 'Harness',nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,4,0,0 end
 for i=1,20 do
  shop[i]={60000+i,340,1};titles[60000+i]='Battered Leather '..i
  b.localAH[60000+i]={at=epoch,price=99999}
 end
 event('MERCHANT_SHOW');tick(.6)
 assert(#P.vendorView.items==20 and P.vendorView.items[1].reason=='Unverified' and #P.vendorView.deals==0)
 for i=1,20 do
  MerchantFrame.page=math.ceil(i/10)
  aim(1+(i-1)%10);assert(not P.vendorTip and not P.vendorUntil)
 end
 assert(scans==0 and not P.open)""",
 'fee wipes out margin and empty pages hide old gains':"""local b=prices();local tick,aim=merchant()
 for i=1,20 do
  shop[i]={70000+i,i%2==1 and 95 or 96,1}
  b.localAH[70000+i]={at=epoch,price=100}
 end
 event('MERCHANT_SHOW');assert(not tick(1))
 assert(P.vendorView.items[1].profit==0 and P.vendorView.items[2].profit==-1)
 for i=1,6 do shop[i][2]=90 end
 event('MERCHANT_UPDATE');local f=tick(.6)
 assert(f:IsShown() and #f.rows==6 and f.rows[1].result.text=='+'..expectedMoney(0,0,5))
 MerchantFrame.page=2;aim(1);assert(not f:IsShown() and not P.vendorUntil)
 MerchantFrame.page=1;aim(nil,1);assert(f:IsShown() and f.rows[1].bg:IsShown())
 for i=1,6 do shop[i][2]=95 end
 event('MERCHANT_UPDATE');tick(.6)
 assert(not f:IsShown() and #P.vendorView.deals==0)""",
 'nearby summary hands off to shop and clears excess rows':"""local b=prices()
 local tick,aim=merchant()
 for _,offer in ipairs(shop) do b.localAH[offer[1]]={at=epoch,price=50000};offer[4]=-1 end
 function UIParent:GetHeight()return 660 end
 who=nil;local f=tick(1)
 assert(f:IsShown() and f.summary.text:find('3 more') and #f.rows==3 and f.h==97)
 who=3348;event('MERCHANT_SHOW');tick(1)
 assert(f:IsShown() and #P.vendorView.deals==6 and f.rows[6].title:IsShown())
 shop[1][4]=0;event('MERCHANT_UPDATE');tick(.6)
 assert(#P.vendorView.deals==5 and not f.rows[6].result:IsShown())
 event('MERCHANT_CLOSED');who=nil;tick(620)
 assert(f:IsShown() and #f.rows==6 and f.rows[3].title:IsShown() and not f.rows[4].title:IsShown() and f.summary.text:find('2 more'))
 assert(not P.open and scans==0)""",
 'menus, handoff and disconnected pad':"""wireScan();enter();hit('PAD4');advance();assert(P.flipScan and scans==1)
 WorldMapFrame={IsShown=function()return true end,IsVisible=function()return true end}
 advance();assert(not P.flipScan and scans==1)
 WorldMapFrame=nil;hit('PAD4');advance();assert(P.flipScan)
 event('GAME_PAD_DISCONNECTED');assert(not P.flipScan)
 prices();visit('CLOSED');who=nil;P.auctionOpen=false
 P.controllerHandoff=true;P:PollVendorHint(2);assert(not P.vendorTip)""",
 'cash purchase to sale':"""local cash,have=100000,0
 function GetMoney()return cash end
 function C_Item.GetItemCount(id) return id==3371 and have or 0 end
 titles[3371]='Empty Vial'
 event('MERCHANT_SHOW');assert(P.vendorBasket)
 cash=cash-36;event('PLAYER_MONEY');clock=clock+.6;P:PollVendorHint(.6)
 local state=P:FlipPreferences();assert(not state.receipts or not state.receipts[1])
 have=10;event('BAG_UPDATE_DELAYED');event('MERCHANT_UPDATE')
 clock=clock+.6;P:PollVendorHint(.6);event('PLAYER_MONEY');event('MERCHANT_CLOSED')
 assert(#state.receipts==1 and state.receipts[1].vendor and state.receipts[1].total==36 and state.receipts[1].qty==10)
 epoch=epoch+20;add('seller',3371,5,100,5);collect()
 assert(#state.receipts==2 and state.receipts[1].cost==18 and state.receipts[1].basis=='Purchase')
 enter();hit('PADDRIGHT');assert(P.tool.items[1].summary.sum==77)""",
 'ambiguous cost and combat':"""local cash,have=2000,0
 function GetMoney()return cash end
 function C_Item.GetItemCount(id) return id==3371 and have or 0 end
 event('MERCHANT_SHOW');have=5;cash=cash-50;event('PLAYER_MONEY');event('BAG_UPDATE_DELAYED')
 clock=clock+2;P:PollVendorHint(2)
 have=10;cash=cash-18;event('PLAYER_MONEY');event('PLAYER_REGEN_DISABLED')
 event('MERCHANT_CLOSED')
 local state=P:FlipPreferences();assert(not state.receipts or #state.receipts==0)""",
 'review count and exclude with mouse and pad':"""enter();hit('PADDRIGHT')
 local state=P:FlipPreferences()
 local function sale(at,paid)return {kind='sold',name='a',at=at,expiry=at+25000,qty=1,total=100,cut=5,deposit=2,paidMail=paid} end
 state.receipts={sale(epoch,true),sale(epoch-2),sale(epoch-22),sale(epoch-22)}
 P:AuctionReport('ahSales');local btn=P.toolHeader.duplicates
 assert(btn:IsShown() and #P.tool.items==3 and P.tool.items[1].summary.received==285)
 hit('PAD3');assert(P.tool.items[1].flag and #P.tool.items==1)
 hit('PAD1');assert(P.tool.items[1].price=='Included')
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');assert(#P.tool.items==4 and P.tool.items[1].summary.received==380)
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');P.tool.items[1].run();hit('PAD3')
 assert(#P.tool.items==3 and #state.receipts==4)""",
 'exclude unreliable alerts':"""local b=prices()
 P:RecordAsk(3371,10)
 epoch=epoch+1000;prices();P:RecordAsk(3371,20)
 local rows=P:VendorReportRows()
 assert(rows[1].hint:find('Price spike') and rows[2].hint:find('Thin margin'))
 visit('CLOSED');who=nil;P.auctionOpen=false;P:PollVendorHint(2);assert(not P.vendorTip)
 epoch=epoch+7200;assert(P:VendorReportRows()[1].hint:find('Recheck price'))""",
 'volume guard':"""local b=prices()
 function GetCurrentRegion()return 1 end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 P.marketReport={at=epoch,house='US PvP Horde',stamp='Test',units={[3371]=4}}
 local a=P:VendorOpportunities()[1]
 assert(a.risk=='Low volume' and a.volume==4)
 visit('CLOSED');who=nil;P.auctionOpen=false;P:PollVendorHint(2);assert(not P.vendorTip)
 P.marketReport.at=epoch-36*3600;clock=clock+2;P:PollVendorHint(2)
 assert(P.vendorTip:IsShown() and P.vendorTip.rows[1].result.text=='+'..expectedMoney(0,0,75) and not P.vendorTip.rows[1].flag:IsShown())""",
 'stock freshness':"""local st=P:FlipPreferences()
 st.bank={at=epoch-300,items={[1]=12},locations={[1]={where='Bag',slot=5}}}
 local function detail()
  local _,bank,mail,take,stamp,stale=P:Supply(1,0,4)
  return P:SupplyDetail({bags=0,bank=bank,item=1,mail=mail,collect=take,bankAge=stamp,staleBank=stale})
 end
 assert(detail():find('5m ago') and detail():find('Bag #5'))
 epoch=epoch+86400;assert(detail():find('Recheck bank') and detail():find('1d ago'))
 st.bank.partial=true;assert(detail():find('incomplete'))""",
 'one hour idle with large recipe history':"""local b=prices()
 local st=P:FlipPreferences();local qs={}
 for i=1,4096 do qs[2000000+i]={500,at=epoch} end
 st.recipeQuotes={['local']={Alchemy=qs}}
 visit('CLOSED');who=nil;P.auctionOpen=false
 P:PollVendorHint(1);local tip=P.vendorTip
 collectgarbage('collect');local before=collectgarbage('count')
 for i=1,216000 do clock=clock+1/60;epoch=epoch+1/60;P:PollVendorHint(1/60) end
 collectgarbage('collect');assert(collectgarbage('count')-before<150)
 assert(tip==P.vendorTip and tip and not P.open and scans==0)""",
 'standalone':"""local b=prices()
 local top,n,total=P:VendorOpportunities()
 assert(#top==2 and n==4 and total>=30)
 assert(top[1].v.id==3371 and top[1].profit==75 and top[2].profit==9)
 assert(not Auctionator and not QuestieDB and not Coinwarden)
 assert(top[1].shop.id==3348 and top[2].shop.id==3348)
 px=.606;py=.489;assert(P:VendorOpportunities()[1].shop.id==3367)
 b.localAH[3371].at=epoch-86400
 assert(#P:VendorOpportunities()==1)
 b.localAH[3372].at=epoch+5
 assert(#P:VendorOpportunities()==0)""",
 'learn actual packs and restrictions':"""local b=prices()
 shop[7]={333,1,1};shop[8]={444,10,2};shop[9]={555,1,1,-1,true}
 event('MERCHANT_SHOW')
 local s=b.shops[3348];assert(s and s.items[3371].total==18 and s.items[444].n==2)
 assert(not s.items[333] and not s.items[555] and not s.items[13478] and s.items[5642].limited)
 local top=P:VendorOpportunities()
 assert(#top==2 and top[1].profit==77 and top[2].profit==29 and top[2].shop.id==3348)
 assert(P:VendorCompare({flip=top[1]},20):find('+'..expectedMoney(0,0,77),1,true))
 event('MERCHANT_CLOSED');assert(not P.vendorHere)
 epoch=epoch+8*86400;prices();assert(P:VendorOpportunities()[1].profit==75)""",
 'walk up then shop with discounted price':"""prices();visit('CLOSED');who=nil;P.auctionOpen=false
 P:PollVendorHint(1);local tip=P.vendorTip
 assert(tip and tip:IsShown() and tip.rows[1].result.text=='+'..expectedMoney(0,0,75))
 who=3348;event('MERCHANT_SHOW');clock=clock+.6;P:PollVendorHint(.6)
 assert(tip:IsShown() and tip.rows[1].result.text=='+'..expectedMoney(0,0,77))
 clock=clock+22;P:PollVendorHint(22);assert(tip:IsShown() and not P.open and scans==0)
 event('MERCHANT_CLOSED');who=nil;clock=clock+20;P:PollVendorHint(20);assert(not tip:IsShown())
 who=3348;event('MERCHANT_SHOW');clock=clock+.6;P:PollVendorHint(.6);assert(tip:IsShown())
 P:FlipAlerts();P:PollVendorHint(1);assert(not tip:IsShown())""",
 'unrelated soft target keeps proximity':"""prices();visit('CLOSED');who=nil;P.auctionOpen=false
 local original=UnitGUID
 function UnitGUID(unit)if unit=='softinteract' then return 'Creature-0-1-2-3-999999-000' end return original(unit) end
 P:PollVendorHint(1);assert(P.vendorTip and P.vendorTip:IsShown() and P.vendorTip.title.text:find("Kor'geld"))""",
 'shop inventory changes and quote expires':"""local b=prices();visit('CLOSED');P.auctionOpen=false
 event('MERCHANT_SHOW');clock=clock+1;P:PollVendorHint(1);local tip=P.vendorTip
 assert(tip and tip:IsShown())
 shop[1][4]=0;shop[2][4]=0;event('MERCHANT_UPDATE');clock=clock+1;P:PollVendorHint(1)
 assert(not tip:IsShown() and #P.vendorView.deals==0 and P.vendorView.items[1].reason=='Sold out')
 shop[2][4]=-1;event('MERCHANT_UPDATE');clock=clock+1;P:PollVendorHint(1)
 assert(tip:IsShown() and tip.rows[1].result.text=='+'..expectedMoney(0,0,29))
 epoch=epoch+7200;clock=clock+7200;P:PollVendorHint(7200);assert(not tip:IsShown() and P.vendorView.items[2].reason=='Recheck')
 event('MERCHANT_CLOSED');assert(not P.vendorLive and not P.vendorOpen)""",
 'unreadable stock hides nearby fallback':"""prices();visit('CLOSED');P.auctionOpen=false
 local orig=C_MerchantFrame.GetItemInfo;C_MerchantFrame.GetItemInfo=function()return nil end
 event('MERCHANT_SHOW');clock=clock+1;P:PollVendorHint(1);assert(not P.vendorTip)
 C_MerchantFrame.GetItemInfo=orig;clock=clock+1;P:PollVendorHint(1)
 assert(P.vendorTip and P.vendorTip:IsShown());event('PLAYER_REGEN_DISABLED');assert(not P.vendorTip:IsShown())""",
 'nearby and no focus':"""prices();visit('CLOSED');who=nil;P.auctionOpen=false
 px=.8;P:PollVendorHint(2);assert(not P.vendorTip)
 px=.56;clock=clock+2;P:PollVendorHint(2)
 assert(P.vendorTip and P.vendorTip:IsShown() and P.vendorTip.title.text:find("Kor'geld") and not P.open)
 assert(#P.vendorTip.rows==1 and P.vendorTip.h==53 and P.vendorTip.rows[1].result.text=='+'..expectedMoney(0,0,75))
 clock=clock+9;P:PollVendorHint(2);assert(not P.vendorTip:IsShown())
 clock=clock+40;P:PollVendorHint(2);assert(not P.vendorTip:IsShown())
 clock=clock+610;P:PollVendorHint(2);assert(P.vendorTip:IsShown())
 event('PLAYER_REGEN_DISABLED');assert(not P.vendorTip:IsShown())""",
 'no stale alerts':"""prices();epoch=epoch+7200;visit('CLOSED');P.auctionOpen=false
 P:PollVendorHint(2);assert(not P.vendorTip and #P:VendorOpportunities()==2)""",
 'tab and controls':"""prices();enter()
 assert(#P.tool.items==2 and P.tool.items[1].compareID==3371)
 hit('PAD3');assert(P.db.hideVendorAlerts)
 local b=P.toolHeader.flipControls[2];b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
 assert(not P.db.hideVendorAlerts)
 hit('PADDRIGHT');assert(P.tool.auction=='ahSales' and not b:IsShown())
 local tab=P.toolHeader.reportTabs[6];tab.scripts.OnMouseDown(tab,'LeftButton');tab.scripts.OnClick(tab,'LeftButton')
 assert(P.tool.auction=='ahFlips')
 hit('PAD1');assert(#queries==1 and queries[1]=='Empty Vial' and P.searchField.job.comparison)
 hit('PAD2');assert(P.tool.auction=='ahFlips')""",
 'compare lower exact listing':'''local b=prices();enter()
 local id=P.tool.items[1].compareID
 api.GetBrowseResults=function()return {{itemKey={itemID=id},totalQuantity=120,minPrice=3}} end
 api.GetItemKeyInfo=function()return {itemName='Empty Vial',isCommodity=true} end
 hit('PAD1');ready();assert(P.tool.job.comparison and not P.tool.viewListing)
 assert(P.keyboardHint.text:find('-'..expectedMoney(0,0,6),1,true),P.keyboardHint.text)
 hit('PAD1');assert(P.tool.auction=='ahFlips' and #P.tool.items==1 and P.tool.items[1].compareID==3372)
 assert(b.localAH[3371].price==3)''',
 'recipe cache fallback and expired empty listing':'''local b=prices()
 local st=P:FlipPreferences();b.localAH={}
 st.recipeQuotes={['local']={Alchemy={[3371]={20,10,at=epoch-5},[8925]={1000,4,at=epoch-5}},Other={[3371]={empty=true,at=epoch}}}}
 local top,n=P:VendorOpportunities()
 assert(#top==1 and top[1].v.id==8925 and n==2)
 b.localAH[8925]={at=epoch};assert(#P:VendorOpportunities()==0)''',
 'second character and faction':'''prices();local other='B'
 function UnitGUID(u)if u=='player' then return other end end
 function UnitFactionGroup()return 'Alliance' end
 assert(#P:VendorOpportunities()==0)
 prices();local top=P:VendorOpportunities()
 assert(top[1].shop.side=='Alliance' and top[1].shop.name~="Kor'geld")''',
 'throttle wrong response cancel':"""wireScan();enter()
 function api.IsThrottledMessageSystemReady()return false end
 hit('PAD4');advance();assert(P.flipScan and scans==0)
 function api.IsThrottledMessageSystemReady()return true end
 advance();local s=P.flipScan;assert(scans==1 and s.id)
 event('COMMODITY_SEARCH_RESULTS_UPDATED',9999);assert(s.checked==0)
 event('COMMODITY_SEARCH_RESULTS_UPDATED',s.id);assert(s.checked==1)
 P:PollMarket(.1);assert(scans==1)
 hit('PADDLEFT');advance();assert(not P.flipScan and scans==1)
 hit('PADDRIGHT');hit('PAD4');advance();assert(P.flipScan)
 event('PLAYER_REGEN_DISABLED');assert(not P.flipScan)""",
 'mouse refresh ranks ten and stops':"""wireScan();enter()
 local btn=P.toolHeader.flipControls[1];btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');assert(P.flipScan)
 local s=P.flipScan
 for i=1,s.limit do
  advance();assert(s.id);event('COMMODITY_SEARCH_RESULTS_UPDATED',s.id)
 end
 assert(not P.flipScan and #P.tool.items==10 and scans==s.limit)
 for i=2,10 do assert(P.tool.items[i-1].flip.each>=P.tool.items[i].flip.each) end
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');advance();assert(P.flipScan);btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(not P.flipScan and scans==s.limit+1)""",
 'house isolation':"""local b=prices();enter();P.recipeRate=15
 assert(#P:VendorOpportunities()==0)
 b.neutralAH[3372]={price=44,at=epoch};assert(#P:VendorOpportunities()==0)
 b.neutralAH[3372].price=50
 local top=P:VendorOpportunities()
 assert(#top==1 and top[1].profit==12)
 P.recipeRate=5;assert(#P:VendorOpportunities()==2)""",
 'partial, empty and walking away':"""wireScan();enter();hit('PAD4');advance()
 local s=P.flipScan;local id=s.id
 s.prices[id]={at=epoch-120,price=2000}
 function api.HasFullCommoditySearchResults()return false end
 event('COMMODITY_SEARCH_RESULTS_UPDATED',id);assert(s.prices[id].at==epoch-120)
 advance();id=s.id;s.prices[id]={at=epoch-120,price=2000}
 function api.HasFullCommoditySearchResults()return true end
 function api.GetNumCommoditySearchResults()return 0 end
 event('COMMODITY_SEARCH_RESULTS_UPDATED',id)
 assert(s.prices[id].at==epoch and not s.prices[id].price)
 advance();visit('CLOSED');advance();assert(not P.flipScan and scans==3)""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed vendor case',name)
  raise
print('PASS',len(cases),'standalone vendor scenarios')
