local _,P=...
-- PadChat's standalone vendor catalogue. Copper per pack, before discounts.
-- Stock and locations are hints; the actual shop overrides them per character.
-- Reference: foreverbase.org/en/db/npc/<id>/ and vendor quotes in WoW Forever.
local goods,shops={},{}
local function item(id,name,price,n,limited)
 goods[id]={id=id,name=name,total=price,n=n or 1,limited=limited}
end
item(3371,'Empty Vial',20,5)
item(3372,'Leaded Vial',200,5)
item(8925,'Crystal Vial',2500,5)
item(18256,'Imbued Vial',30000,5)
item(5642,'Recipe: Free Action Potion',1800,1,true)
item(13478,'Recipe: Elixir of Superior Defense',13000,1,true)
item(2320,'Coarse Thread',10)
item(2321,'Fine Thread',100)
item(4291,'Silken Thread',500)
item(8343,'Heavy Silken Thread',2000)
item(14341,'Rune Thread',5000)
item(2324,'Bleach',25)
item(2325,'Black Dye',1000)
item(2604,'Red Dye',50)
item(2605,'Green Dye',100)
item(4340,'Gray Dye',350)
item(4341,'Yellow Dye',500)
item(4342,'Purple Dye',2500)
item(6260,'Blue Dye',50)
item(6261,'Orange Dye',1000)
item(10290,'Pink Dye',2500)
item(4289,'Salt',50)
item(2678,'Mild Spices',10,5)
item(2692,'Hot Spices',40)
item(3713,'Soothing Spices',160)
item(2880,'Weak Flux',100)
item(3466,'Strong Flux',2000)
item(4399,'Wooden Stock',200)
item(4400,'Heavy Stock',2000)
item(6217,'Copper Rod',124)
item(6530,'Nightcrawlers',100,1,true)
item(10938,'Lesser Magic Essence',800,1,true)
item(10940,'Strange Dust',800,1,true)
item(765,'Silverleaf',40,1,true)
item(785,'Mageroyal',80,1,true)
item(2447,'Peacebloom',40,1,true)
item(2449,'Earthroot',80,1,true)
item(2453,'Bruiseweed',100,1,true)
item(929,'Healing Potion',300,1,true)
item(858,'Lesser Healing Potion',100,1,true)
item(3385,'Lesser Mana Potion',120,1,true)
item(2901,'Mining Pick',10)
item(2928,'Dust of Decay',20)
item(2930,'Essence of Pain',50)
item(3857,'Coal',500)
item(4470,'Simple Wood',38)
item(5140,'Flash Powder',25)
item(5173,'Deathweed',100)
item(5956,'Blacksmith Hammer',18)
item(6256,'Fishing Pole',23)
item(6529,'Shiny Bauble',50)
item(6532,'Bright Baubles',250)
item(7005,'Skinning Knife',10)
item(8923,'Essence of Agony',200)
item(8924,'Dust of Deterioration',100)
item(11291,'Star Wood',4500)
item(17020,'Arcane Powder',1000)
item(17021,'Wild Berries',700)
item(17026,'Wild Thornroot',1000)
item(17028,'Holy Candle',700)
item(17029,'Sacred Candle',1000)
item(17030,'Ankh',2000)
item(17031,'Rune of Teleportation',1000)
item(17032,'Rune of Portals',2000)
item(17034,'Maple Seed',200)
item(17035,'Stranglethorn Seed',400)
item(17036,'Ashwood Seed',800)
item(17037,'Hornbeam Seed',1400)
item(17038,'Ironwood Seed',2000)
local vials={3371,3372,8925,18256}
local thread={2320,2321,4291,8343,14341,2325,2604,2605,4340,4341,4342,6260,6261,10290}
local spices={2678,2692,3713}
local function shop(id,name,side,map,zone,x,y,...)
 local s={id=id,name=name,side=side,map=map,zone=zone,x=x/100,y=y/100,items={}}
 for i=1,select('#',...) do
  for _,k in ipairs((select(i,...))) do s.items[k]=goods[k] end
 end
 shops[id]=s
end
shop(3348,"Kor'geld",'Horde',1454,'Orgrimmar',56,34.1,vials,{5642,13478})
shop(3367,'Felika','Horde',1454,'Orgrimmar',60.6,48.9,vials,spices,
 {2320,2321,4291,8343,14341,2325,2604,4340,4341,4342,4289,2880,3466,4399,4400,6217,6530})
shop(3364,'Borya','Horde',1454,'Orgrimmar',63.1,51.5,thread,{2324})
shop(3366,'Tamar','Horde',1454,'Orgrimmar',63,45.5,thread,{4289})
shop(3400,"Xen'to",'Horde',1454,'Orgrimmar',57.6,52.9,spices)
shop(3405,"Zeal'aya",'Horde',1454,'Orgrimmar',55,39.5,{3371,3372,8925})
shop(3334,'Rekkul','Horde',1454,'Orgrimmar',42.1,49.5,{3371,3372,8925})
shop(3490,"Hula'mahi",'Horde',1413,'The Barrens',51.4,30.2,{3371,3372,8925,765,785,2447,2449,2453})
shop(3010,'Mani Winterhoof','Horde',1456,'Thunder Bluff',47.4,33.7,vials)
shop(3014,'Nida Winterhoof','Horde',1456,'Thunder Bluff',49.6,39.6,vials)
shop(4610,'Algernon','Horde',1458,'Undercity',51.7,74.7,vials)
shop(4553,'Ronald Burch','Horde',1458,'Undercity',62.3,43.1,spices)
shop(1313,'Maria Lumere','Alliance',1453,'Stormwind',55.9,85.6,vials,{765,785,2447,2449,2453})
shop(1347,'Alexandra Bolero','Alliance',1453,'Stormwind',53.1,81.8,thread,{2324})
shop(5178,'Soolie Berryfizz','Alliance',1455,'Ironforge',66.2,54.5,vials,{5642,13478,858,3385})
shop(5128,'Bombus Finespindle','Alliance',1455,'Ironforge',39.6,34.5,thread,{4289})
shop(5158,'Tilli Thistlefuzz','Alliance',1455,'Ironforge',61,44,{6217,10938,10940})
shop(4256,'Golnir Bouldertoe','Alliance',1455,'Ironforge',51.5,26.3,{2880,3466})
shop(4226,'Ulthir','Alliance',1457,'Darnassus',55.8,24.5,vials,{5642,858,3385})
shop(1453,'Dewin Shimmerdawn','Alliance',1437,'Wetlands',8,56.3,vials,{929,858,3385})

shop(1257,"Keldric Boucher",'Alliance',1453,'Stormwind City',62.8,75.0,{858,3371,3372,8925,17020,17021,17026,17028,17029,17030,17031,17032,17034,17035,17036,17037,17038,18256})
shop(1286,"Edna Mullby",'Alliance',1453,'Stormwind City',64.7,71.3,{2320,2321,2325,2604,2678,2692,2880,2901,2928,3371,3372,3466,3713,3857,4289,4291,4340,4341,4342,4399,4400,5956,6217,6256,6530,6532,7005,8343,8925,14341,18256})
shop(1325,"Jasper Fel",'Alliance',1453,'Stormwind City',80.3,70.1,{2928,2930,3371,3372,5140,5173,8923,8924,8925})
shop(1326,"Sloan McCoy",'Alliance',1453,'Stormwind City',78.6,70.9,{2928,2930,3371,3372,5140,5173,8923,8924,8925})
shop(1456,"Kersok Prond",'Alliance',1437,'Wetlands',10.4,60.6,{2320,2321,2324,2678,2692,2880,2901,3371,3372,3466,3713,3857,4289,4291,4399,4400,5956,6217,6530,6532})
shop(1465,"Drac Roughcut",'Alliance',1432,'Loch Modan',35.6,49.1,{2320,2321,2324,2604,2605,2678,2692,2880,2901,3371,4289,5956,6217,6256,6260,6529,6530,7005})
shop(1692,"Golorn Frostbeard",'Alliance',1426,'Dun Morogh',46.7,53.5,{2320,2324,2604,2678,2880,2901,3371,4289,5956,6217,6256,6260,6529,7005})
shop(2118,"Abigail Shiel",'Horde',1420,'Tirisfal Glades',61.0,52.4,{2320,2324,2604,2678,2880,2901,3371,4289,5956,6217,6256,6260,6529,7005})
shop(3081,"Wunna Darkmane",'Horde',1412,'Mulgore',45.6,61.7,{2320,2324,2604,2678,2880,2901,3371,4289,5956,6217,6256,6260,6529,7005})
shop(3090,"Gerald Crawley",'Alliance',1433,'Redridge Mountains',20.0,41.1,{2928,2930,3371,3372,5140,5173,8923,8924,8925})
shop(3135,"Malissa",'Alliance',1431,'Duskwood',79.4,44.3,{2928,2930,3371,3372,5140,5173,8923,8924,8925})
shop(3168,"Flakk",'Horde',1411,'Durotar',53.0,42.0,{2320,2324,2604,2678,2880,2901,3371,4289,5956,6217,6256,6260,6529,7005})
shop(3187,"Tai'tasi",'Horde',1411,'Durotar',56.4,73.8,{2320,2324,2604,2678,2880,2901,3371,4289,5956,6217,6256,6260,6529,7005})
shop(3548,"Selina Weston",'Horde',1420,'Tirisfal Glades',61.8,50.0,{765,785,858,2447,3371,3372,8925,18256})
shop(4899,"Uma Bartulm",'Alliance',1445,'Dustwallow Marsh',64.1,47.7,{3371,3372,8925,18256})
shop(5594,"Alchemist Pestlezugg",'Both',1446,'Tanaris',50.9,27.0,{3371,3372,8925,18256})
shop(8157,"Logannas",'Alliance',1444,'Feralas',32.7,44.0,{858,3371,3372,3385,8925,18256})
shop(3323,"Horthus",'Horde',1454,'Orgrimmar',45.4,56.5,{17020,17021,17026,17028,17029,17030,17031,17032,17034,17035,17036,17037,17038})
shop(3335,"Hagrus",'Horde',1454,'Orgrimmar',46.0,45.7,{17020,17021,17026,17028,17029,17030,17031,17032,17034,17035,17036,17037,17038})
shop(3351,"Magenius",'Horde',1454,'Orgrimmar',45.7,40.9,{17020,17021,17026,17028,17029,17030,17031,17032,17034,17035,17036,17037,17038})
shop(3012,"Nata Dawnstrider",'Horde',1456,'Thunder Bluff',45.0,38.8,{4470,6217,10938,10940,11291})
shop(4575,"Hannah Akeley",'Horde',1458,'Undercity',82.8,15.8,{17020,17021,17026,17028,17029,17030,17031,17032,17034,17035,17036,17037,17038})
shop(4615,"Katrina Alliestar",'Horde',1458,'Undercity',54.7,48.9,{3371,3372,8925})

local function secret(v) return issecretvalue and issecretvalue(v) end
local function get(fn,...)
 if type(fn)~='function' then return end
 local ok,v=pcall(fn,...)
 if ok and not secret(v) then return v end
end
local function text(s)
 return not secret(s) and type(s)=='string' and #s>0 and #s<=180 and not s:find('[%c|]') and s or nil
end
local function amount(v,max)
 return not secret(v) and type(v)=='number' and v>0 and v<=(max or 99999999999) and v%1==0
end
local function coord(n) return not secret(n) and type(n)=='number' and n>0 and n<=1 end
local function npc(unit)
 local guid=get(UnitGUID,unit)
 return text(guid) and tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-')) or nil
end
local function position()
 local m=C_Map
 if not m then return end
 local id=get(m.GetBestMapForUnit,'player')
 if not amount(id) then return end
 local p=get(m.GetPlayerMapPosition,id,'player')
 if p and coord(p.x) and coord(p.y) then return id,p.x,p.y end
 -- Keep the map boundary even when coordinates are still loading.
 return id
end
local function book(p)
 if not p.db or not text(get(UnitGUID,'player')) then return end
 local state=p:FlipPreferences()
 if type(state.flips)~='table' then state.flips={} end
 local b=state.flips
 for _,key in ipairs({'shops','localAH','neutralAH'}) do if type(b[key])~='table' then b[key]={} end end
 return b,state
end
local function rate(p)
 return p.auctionOpen and p.recipeRate==15 and 15 or 5
end
local function current(b,r) return r==15 and b.neutralAH or b.localAH end
local function recent(t,now,limit) return amount(t) and t<=now and now-t<limit end
local function prune(t,cap,now,life)
 local n,oldest,at=0,nil,math.huge
 for k,v in pairs(t) do
  if not amount(k) or type(v)~='table' or not recent(v.at,now,life) then t[k]=nil
  else
   n=n+1
   if v.at<at then at=v.at;oldest=k end
  end
 end
 if n>=cap and oldest then t[oldest]=nil end
end
local function name(id,base)
 return id and text(get(C_Item and C_Item.GetItemNameByID,id)) or text(base.name) or goods[id] and goods[id].name or ('Item '..id)
end
-- Avoid equipment, bound goods, alternate currencies and unknown bind rules.
-- Never buy or interact with a shop on the player's behalf.
local function offer(i,slots)
 local info=get(C_MerchantFrame and C_MerchantFrame.GetItemInfo,i)
 if type(info)~='table' then return end
 local id=get(GetMerchantItemID,i)
 local valid=amount(id,2147483647)
 if not valid then
  if secret(info.currencyID) or not amount(info.currencyID) then return end
  slots[i]={slot=i,name=text(info.name) or 'Currency',reason='Currency'}
  return false
 end
 local v={id=id,slot=i,name=text(info.name) or goods[id] and goods[id].name or ('Item '..id),
  icon=amount(info.texture) and info.texture or nil}
 slots[i]=v
 if amount(info.price) then v.total=info.price end
 if amount(info.stackCount,10000) then v.n=info.stackCount end
 if secret(info.numAvailable) or not (info.numAvailable==-1 or amount(info.numAvailable,100000)) then
  v.reason=not secret(info.numAvailable) and info.numAvailable==0 and 'Sold out' or 'Unknown stock'
 elseif secret(info.hasExtendedCost) or info.hasExtendedCost~=false then v.reason='Other cost'
 elseif secret(info.isPurchasable) or info.isPurchasable~=true or not v.n or not v.total then v.reason='Unavailable' end
 if v.reason then return false end
 local api=C_Item and C_Item.GetItemInfo or GetItemInfo
 local ok,label,_,_,_,_,_,_,_,_,_,_,class,_,bind=pcall(api,id)
 v.name=text(info.name) or ok and text(label) or v.name
 if ok and not secret(bind) and bind and bind~=0 then v.reason='Restricted'
 elseif not goods[id] and (not ok or secret(class) or secret(bind) or bind~=0
  or not (class==0 or class==5 or class==7 or class==9 or class==15)) then v.reason='Unverified' end
 if v.reason then return false end
 v.limited=info.numAvailable>0
 -- Slot numbers and artwork are only used during this visit.
 return {id=id,name=v.name,n=v.n,total=v.total,limited=v.limited}
end
-- No hooks on merchant buttons. Only reconcile complete cash packs against
-- a settled change to bag counts AND money in the same merchant visit.
local function basket(s)
 local copper=get(GetMoney)
 if not copper or type(copper)~='number' or copper<0 or copper%1~=0 then return end
 local count=C_Item and C_Item.GetItemCount or GetItemCount
 local b={shop=s,copper=copper,items={}}
 for id in pairs(s.items) do
  local n=get(count,id,false,false,false,false)
  if type(n)=='number' and n>=0 and n%1==0 then b.items[id]=n end
 end
 return b
end
local function settle(p,leaving)
 local old=p.vendorBasket
 if not old or not p.vendorPending or old.shop.id~=p.vendorHere then return end
 local new=basket(old.shop)
 local spent=new and old.copper-new.copper
 local total,inc=0,{}
 if new and spent>0 then
  for id,before in pairs(old.items) do
   local v=old.shop.items[id]
   local n=new.items[id] and new.items[id]-before
   if not n or n<0 or n%v.n~=0 then total=nil;break end
   if n>0 then
    local cost=n/v.n*v.total
    inc[#inc+1]={v,n,cost};total=total+cost
   end
  end
 end
 local match=total and total>0 and total==spent
 if not match and not leaving and GetTime()<p.vendorPending+1.5 then return end
 p.vendorPending=nil;p.vendorBasket=new
 if match then
  local now=get(time)
  for _,x in ipairs(inc) do p:RecordVendorPurchase(x[1],x[2],x[3],old.shop.name,now) end
 end
end
-- A stock refresh can arrive before the map finishes loading. Retain
-- the same shop's last usable location without copying old inventory.
local function knownLocation(s,map)
 return type(s)=='table' and amount(s.map) and (not map or s.map==map) and coord(s.x) and coord(s.y)
end
function P:LearnVendor()
 local id=npc('npc')
 local n=get(GetMerchantNumItems)
 local now=get(time)
 local b=book(self)
 if not id or not b or not amount(now) or not amount(n,250) or InCombatLockdown() then return end
 local base=shops[id]
 local label=text(get(UnitName,'npc')) or base and base.name
 if not label then return end
 local map,x,y=position()
 if not x then
  local old=b.shops[id]
  if not knownLocation(old,map) or not recent(old.at,now,7*86400) then old=base end
  if knownLocation(old,map) then map,x,y=old.map,old.x,old.y end
 end
 local s={id=id,name=label,at=now,items={},map=map,x=x,y=y,
  zone=text(get(GetRealZoneText)) or text(get(GetZoneText)) or base and base.zone}
 local slots={}
 for i=1,n do
  local v=offer(i,slots)
  if v==nil then
   slots[i]={slot=i,name='Item '..i,reason='Not loaded'}
   s.missing=(s.missing or 0)+1
  elseif v then s.items[v.id]=v end
 end
 if s.missing==n then return end
 self.vendorHere=id;self.vendorSlots=slots
 -- A loading slot must not erase other rows or overwrite saved stock.
 if s.missing then return s end
 if not b.shops[id] then prune(b.shops,120,now,30*86400) end
 b.shops[id]=s
 if not self.vendorBasket and not self.vendorCashPaused then self.vendorBasket=basket(s) end
 return s
end
local function catalogue(b,now,side)
 local t={}
 if side=='Alliance' or side=='Horde' then
  for id,s in pairs(shops) do if s.side==side or s.side=='Both' then t[id]=s end end
 end
 for id,s in pairs(b.shops) do
  if amount(id,2147483647) and type(s)=='table' and s.id==id and type(s.items)=='table' and text(s.name) and recent(s.at,now,7*86400)
   and (not shops[id] or side==shops[id].side or shops[id].side=='Both') then
   local base=shops[id]
   if not knownLocation(s) and knownLocation(base,s.map) then
    -- Older saved shops may have lost their coordinates during loading.
    t[id]={id=id,name=s.name,items=s.items,at=s.at,map=base.map,x=base.x,y=base.y,zone=s.zone or base.zone}
   else t[id]=s end
  end
 end
 return t
end

local function age(seconds)
 if seconds<60 then return 'just now' end
 if seconds<3600 then return math.floor(seconds/60)..'m ago' end
 return math.floor(seconds/3600)..'h ago'
end
local money=P.Coins
local function location(s)
 local zone=text(s.zone)
 if zone and coord(s.x) and coord(s.y) then return ('%s %.0f, %.0f'):format(zone,s.x*100,s.y*100) end
 return zone or 'Location unknown'
end
local function samples(b,state,r,now,only)
 local prices={}
 local function add(rows,direct)
  if type(rows)~='table' then return end
  for id in pairs(only or rows) do
   local q=rows[id]
   if type(q)=='table' and recent(q.at,now,86400) and (not prices[id] or prices[id].at<q.at or direct and prices[id].at==q.at) then
    prices[id]=direct and q or {at=q.at,price=not q.empty and q[1]}
   end
  end
 end
 local books=state.recipeQuotes
 books=type(books)=='table' and books[r==15 and 'neutral' or 'local']
 if type(books)=='table' then for _,rows in pairs(books) do add(rows,false) end end
 add(current(b,r),true)
 return prices
end
-- A listing can be expensive and still have no buyers. Show the evidence
-- separately from the estimated profit. Never count an estimate as a sale.
-- One set of allowed values drives the settings screen and validates saved
-- choices. Time units are explicit here and converted only at the point of use.
local limits={
 {key='yards',label='Detection range',unit='yards',default=25,
  values={5,10,15,20,25,30,35,40,45,50,55,60,65,70,75,80,85,90,95,100},
  hint='Approximate map distance. Visit a new vendor once to learn their location.'},
 {key='profit',label='Minimum profit per pack',unit='coins',default=5,
  values={1,2,5,10,15,20,25,30,40,50,75,100,150,200,250,300,400,500,750,1000,1500,2000,2500,5000,7500,10000,20000,50000,100000},
  hint='Estimated earnings after paying the vendor and the 5% Auction House fee.'},
 {key='percent',label='Minimum return on cost',unit='%',default=10,
  values={0,1,2,5,10,15,20,25,30,40,50,60,75,100,125,150,200,250,300,400,500},
  hint='Profit divided by pack cost. At 10%, a 1 gold pack must earn at least 10 silver.'},
 {key='age',label='Maximum AH price age',unit='min',default=120,
  values={15,30,45,60,90,120,180,240,360,480,720,1440},
  hint='Uses saved faction prices. Older listings may have changed. Refresh in Sales > Flips.'},
 {key='repeatMins',label='Same vendor cooldown',unit='min',default=10,
  values={1,2,3,4,5,6,7,8,9,10,15,20,30,45,60},
  hint='Time before another reminder for this vendor after an alert or shop visit.'},
 {key='gap',label='Time between alerts',unit='sec',default=15,
  values={0,3,5,7,10,15,20,25,30,45,60,90,120},
  hint='Minimum time between alert starts. Only one vendor appears at a time.'},
 {key='duration',label='Show alert for',unit='sec',default=7,
  values={3,4,5,6,7,8,9,10,12,15,20,25,30},
  hint='Alerts fade sooner if a price expires, you open a shop or enter combat.'}
}
P.vendorAlertFields=limits
local function checkedLimits(raw)
 local values=type(raw)=='table' and raw or {}
 local t={nearby=values.nearby~=false,shop=values.shop~=false}
 for _,field in ipairs(limits) do
  local value=values[field.key]
  t[field.key]=field.default
  for _,v in ipairs(field.values) do if value==v then t[field.key]=v;break end end
 end
 return t
end
local defaults=checkedLimits()
-- Flips keeps its original master switch. A quick pause preserves the two
-- individual choices and all thresholds for the next time it is enabled.
function P:VendorLimits(reset)
 local t=checkedLimits(not reset and self.db and self.db.vendorLimits)
 if not reset and self.db and self.db.hideVendorAlerts then t.nearby=false;t.shop=false end
 return t
end
local function activeLimits(p)
 local raw=p.db.vendorLimits
 if not raw then return defaults end
 if p.vendorLimitsSource~=raw then
  p.vendorLimitsSource=raw;p.vendorLimitsCache=checkedLimits(raw)
 end
 return p.vendorLimitsCache
end
local function assess(p,a,now,feed,r,config)
 local rule=config or defaults
 local q,id=a.q,a.v.id
 local vol=feed and feed.units[id]
 if secret(vol) or (vol~=0 and not amount(vol,999999999)) then vol=nil end
 -- Walk-by deals always use faction history, even after a neutral visit.
 local _,base=p:PriceContext(id,q.price,r)
 local risk
 if now-q.at>=rule.age*60 then risk='Recheck price'
 elseif base and q.price>=base*1.5 then risk='Price spike'
 elseif a.profit*100<a.v.total*rule.percent or a.profit<rule.profit then risk='Thin margin'
 elseif type(vol)=='number' and vol<a.v.n then risk='Low volume' end
 a.risk=risk
 a.volume=type(vol)=='number' and vol or nil
 return not risk
end
local function estimate(s,v,q,now,r,lifetime)
 if type(v)~='table' or not amount(v.id,2147483647) or type(q)~='table' or not recent(q.at,now,lifetime) or not amount(q.price) or not amount(v.n,10000) or not amount(v.total) then return end
 -- Keep the pack intact. Round the estimated fee up to avoid overstating thin margins.
 local gross=q.price*v.n
 if gross>99999999999 then return end
 local profit=gross-math.ceil(gross*r/100)-v.total
 return {shop=s,v=v,q=q,profit=profit,net=v.total+profit,each=profit/v.n,age=age(now-q.at)}
end
local function candidate(s,v,q,now,r,lifetime)
 local a=estimate(s,v,q,now,r,lifetime)
 if a and a.profit>0 then return a end
end
local function distance(map,x,y,s)
 if not map or not x or not y or map~=s.map or not coord(s.x) or not coord(s.y) then return math.huge end
 -- For equal offers on the player map, prefer the closer vendor.
 return ((x-s.x)*1.5)^2+(y-s.y)^2
end
local function better(a,b)
 if not b then return true end
 if a.direct~=b.direct then return a.direct end
 if a.each~=b.each then return a.each>b.each end
 if a.v.id~=b.v.id then return a.v.id<b.v.id end
 if a.distance~=b.distance then return a.distance<b.distance end
 if (a.shop.at or 0)~=(b.shop.at or 0) then return (a.shop.at or 0)>(b.shop.at or 0) end
 return a.shop.id<b.shop.id
end
function P:VendorOpportunities()
 local now=get(time)
 local b,state=book(self)
 local rows,byId={},{}
 if not b or not amount(now) then return rows,0,0 end
 local r=rate(self)
 local map,x,y=position()
 local shopsHere=catalogue(b,now,get(UnitFactionGroup,'player'))
 local wanted={}
 for _,s in pairs(shopsHere) do for id in pairs(s.items) do wanted[id]=true end end
 local prices=samples(b,state,r,now,wanted)
 local scanned,total,seen=0,0,{}
 local due=now+86400
 for _,s in pairs(shopsHere) do
  if s.at then due=math.min(due,s.at+7*86400) end
  for id,v in pairs(s.items) do
   if not seen[id] then
    seen[id]=true;total=total+1
    if prices[id] then scanned=scanned+1;due=math.min(due,prices[id].at+86400) end
   end
   local a=type(v)=='table' and v.id==id and candidate(s,v,prices[id],now,r,86400)
   if a then
    a.distance=distance(map,x,y,s)
    if better(a,byId[id]) then byId[id]=a end
   end
  end
 end
 for _,a in pairs(byId) do rows[#rows+1]=a end
 table.sort(rows,better)
 while #rows>10 do table.remove(rows) end
 local feed,why,nextAt=self:VendorDemand(now,r)
 -- An open report needs no price queries or per-frame catalogue scan.
 -- Rebuild only at a displayed age change, source change or expiry.
 local function dueAge(at)
  local unit=now-at<3600 and 60 or 3600
  due=math.min(due,now+unit-(now-at)%unit)
 end
 if feed then due=math.min(due,feed.at+36*3600)
 elseif amount(nextAt) and nextAt>now then
  due=math.min(due,nextAt)
 end
 for _,a in ipairs(rows) do
  assess(self,a,now,feed,r)
  if a.volume then
   dueAge(feed.at)
   a.demand='tk.gg  •  Est. '..a.volume..'/day  •  '..age(now-feed.at)
  else
   a.demand=feed and 'No demand estimate for this item' or 'Demand unavailable  •  '..(why or 'Market unverified')
  end
  dueAge(a.q.at)
 end
 return rows,scanned,total,{at=now,due=due,source=self.marketReport,rate=r}
end
function P:VendorReportExpired(list)
 local stamp=list and list.freshness
 if not stamp then return amount(get(time)) and book(self)~=nil end
 local now=get(time)
 return not amount(now) or now<stamp.at or now>=stamp.due or self.marketReport~=stamp.source or rate(self)~=stamp.rate
end
function P:VendorReportRows()
 local top,n,total,stamp=self:VendorOpportunities()
 local list={freshness=stamp}
 for i,a in ipairs(top) do
  local v,s=a.v,a.shop
  local title=name(v.id,v)
  local source=s.at and 'Seen' or 'Base'
  list[i]={label=i..'. '..title,query=title,compareID=v.id,flip=a,
   detail=source..' '..money(v.total)..' / '..v.n..'    AH '..money(a.q.price)..' each',
   caption='Est. profit / item',note=s.name,location=location(s),
   hint=(a.risk and a.risk..'  •  ' or '')..'AH '..a.age..'  •  +'..money(a.profit)..' / '..v.n..' after '..rate(self)..'% if sold'}
 end
 if not stamp then
  list[1]={label='Waiting for vendor data',caption='Top 10',detail='Prices will appear when data is available.',
   note='No estimate yet.',hint='Waiting for the game clock and character data.'}
 elseif not list[1] then
  list[1]={label=n==0 and 'Check vendor prices' or 'No profitable offers found',caption='Top 10',detail='Refresh here to check current AH listings.',
   note='Open shops to learn your prices and discover more goods.',hint='Only profitable items with a price from the last 24 hours appear.'}
 end
 list.count=n..'/'..total
 return list
end
-- A single exact listing can disprove an old profit. Never promote an
-- item on the strength of a browse result that may include our own stock.
function P:RecheckVendorDeal(job,list)
 if job.flipChecked or #list~=1 or not job.comparison or not job.comparison.flip then return end
 local a,row=job.comparison.flip,list[1]
 if row.historyID~=job.id or job.id~=a.v.id or not amount(row.minimum) or row.minimum>=a.q.price then return end
 local b=book(self)
 if not b then return end
 local prices=current(b,rate(self))
 local old=prices[job.id]
 if old and old.at>a.q.at then return end
 prices[job.id]={price=row.minimum,at=a.q.at}
 job.flipChecked=true
end
function P:VendorCompare(row,unit)
 local v=row.flip.v
 local gross=unit*v.n
 if gross>99999999999 then return 'Check pack prices in WoW.' end
 local delta=gross-math.ceil(gross*rate(self)/100)-v.total
 return 'Pack of '..v.n..' costs '..money(v.total)..'   /   After '..rate(self)..'% fee if sold   '..(delta<0 and '-' or '+')..money(math.abs(delta))
end
-- A refresh belongs to one visible report. Exactly one query in flight.
local function validScan(p,s)
 return s and s.tool==p.tool and p.open and p.tool.auction=='ahFlips' and p.auctionOpen and s.field==p.searchField
  and s.visit==p.auctionVisit and s.field.auctionVisit==s.visit and not p.auctionPaused and not p.tvActionFailed
  and not p.order and not p.priceScan and not p.voiceCapture and not InCombatLockdown() and not p:TradeActive()
  and not p.controllerHandoff and not p:NativeMenuOpen() and p:ControllerInputStable()
  and p:FlipMarketReady(s.field) and not (s.field.job and s.field.job.waiting)
end
local function finish(p,s,reason)
 p.flipScan=nil
 if s.tool~=p.tool then return end
 local hint=reason or (s.checked..' checked'..(s.failed>0 and '   •   '..s.failed..' unavailable' or ''))
 p:AuctionReport('ahFlips',s.tool.index,s.tool.items[s.tool.index])
 if p.tool and p.tool.auction=='ahFlips' then p.tool.scanNote=hint;p:DrawTools() end
end
function P:RefreshVendorFlips()
 local t=self.tool
 if not t or t.auction~='ahFlips' or not self.searchField then return end
 if self.flipScan then finish(self,self.flipScan,'Stopped');return end
 local s={tool=t,field=self.searchField,visit=self.auctionVisit,ids={},pos=1,checked=0,failed=0,deadline=GetTime()+120}
 local api=C_AuctionHouse
 local b,state=book(self)
 local now=get(time)
 if not b or not amount(now) or not validScan(self,s) or not api or not api.SendSearchQuery or not api.MakeItemKey
  or not api.IsThrottledMessageSystemReady then
  t.scanNote='Use Market on the Buy tab when the AH is ready.';self:DrawTools();return
 end
 local r=rate(self)
 local prices=samples(b,state,r,now)
 local seen={}
 for _,shop in pairs(catalogue(b,now,get(UnitFactionGroup,'player'))) do
  for id in pairs(shop.items) do
   local v=shop.items[id]
   if not seen[id] and amount(id,2147483647) and type(v)=='table' and v.id==id then
    s.ids[#s.ids+1]=id;seen[id]=true
   end
  end
 end
 -- Fill missing and oldest prices first. Later refreshes rotate through larger books.
 table.sort(s.ids,function(a,b)
  local x,y=prices[a] and prices[a].at or 0,prices[b] and prices[b].at or 0
  if x~=y then return x<y end
  return a<b
 end)
 s.limit=math.min(#s.ids,80)
 if s.limit==0 then t.scanNote='Visit a vendor first.';self:DrawTools();return end
 s.prices=current(b,r)
 self.flipScan=s;t.scanNote=nil;self:DrawTools()
end
local function advance(p,s,rows,why)
 if p.flipScan~=s then return end
 if rows and rows[1] and amount(rows[1].price) or why=='No listings' then
  local now=get(time)
  if amount(now) then
   if not s.prices[s.id] then prune(s.prices,1000,now,86400) end
   s.prices[s.id]={price=rows and rows[1] and rows[1].price or nil,at=now}
   if s.prices[s.id].price then p:RecordAsk(s.id,s.prices[s.id].price) end
   s.checked=s.checked+1
  end
  s.failures=0
 else
  s.failed=s.failed+1;s.failures=(s.failures or 0)+1
 end
 s.id=nil;s.key=nil;s.loading=nil;s.pos=s.pos+1
 if s.pos>s.limit then finish(p,s)
 elseif s.failures and s.failures>=6 then finish(p,s,'AH unavailable. Refresh to retry.')
 else p:DrawTools() end
end
function P:VendorPriceEvent(event,arg)
 local s=self.flipScan
 if not s then return end
 local commodity=event=='COMMODITY_SEARCH_RESULTS_UPDATED'
 if event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_LEAVING_WORLD' or event=='TRADE_SHOW' or event=='AUCTION_HOUSE_CLOSED'
  or event=='GAME_PAD_DISCONNECTED' or event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN' then self.flipScan=nil;return end
 if not s.id or secret(arg) or not commodity and event~='ITEM_SEARCH_RESULTS_UPDATED' then return end
 if commodity and arg~=s.id or not commodity and not self:FlipKeyMatches(arg,s.key) then return end
 if not validScan(self,s) then self.flipScan=nil;return end
 local ok,rows,why=pcall(self.FlipDepth,self,s.id,s.key,commodity)
 advance(self,s,ok and rows or nil,ok and why or 'Unavailable')
end
function P:PollVendorPrices()
 local s=self.flipScan
 if not validScan(self,s) then self.flipScan=nil;return end
 local now=GetTime()
 if now>s.deadline then finish(self,s,'AH busy. Refresh to continue.');return end
 if s.id then
  if now>=s.timeout then advance(self,s) end
  return
 end
 if now<(self.nextRecipePrice or 0) then return end
 local api=C_AuctionHouse
 if get(api.IsThrottledMessageSystemReady)~=true then return end
 local id=s.ids[s.pos]
 local key=get(api.MakeItemKey,id)
 if not key or secret(key.itemID) or key.itemID~=id or not self:FlipKeyMatches(key,key) then advance(self,s);return end
 if api.GetItemKeyInfo and not get(api.GetItemKeyInfo,key) then
  if not s.loading then s.loading=now;get(C_Item and C_Item.RequestLoadItemDataByID,id) end
  if now-s.loading>=2 then advance(self,s) else self.nextRecipePrice=now+.2 end
  return
 end
 s.id=id;s.key=key;s.timeout=now+4;self.nextRecipePrice=now+.85
 local ok,v=pcall(api.SendSearchQuery,key,{},true)
 if s.id==id and (not ok or secret(v) or v==false) then advance(self,s) end
end

-- Never move focus or register input. The hint dismisses itself.
local function hide(p)
 if p.vendorTip then
  p.vendorTip:Hide()
  p:RemoveVendorNotice(p.vendorTip)
  if p.vendorTip.pin then p.vendorTip.pin:Hide() end
 end
 p.vendorAlert=nil;p.vendorUntil=nil
end
function P:SaveVendorLimits(input)
 if not self.db or InCombatLockdown() or type(input)~='table' then return end
 local t=checkedLimits(input)
 local off=not t.nearby and not t.shop
 if off then t.nearby=true;t.shop=true end
 self.db.vendorLimits=t
 self.db.hideVendorAlerts=off or nil
 self.vendorView=nil;self.nextVendorCheck=nil
 hide(self)
 return true
end
function P:FlipAlerts()
 if not self.db then return end
 self.db.hideVendorAlerts=not self.db.hideVendorAlerts
 hide(self)
 if self.tool and self.tool.auction=='ahFlips' then self:DrawTools() end
end
-- Keep every vendor slot, including unavailable and unpriced items. Only
-- observed prices from this character's faction AH can produce a gain.
local function orderDeals(a,b)
 if (a.risk==nil)~=(b.risk==nil) then return a.risk==nil end
 if a.profit~=b.profit then return a.profit>b.profit end
 if a.v.id~=b.v.id then return a.v.id<b.v.id end
 return (a.v.slot or 0)<(b.v.slot or 0)
end
local function shopView(p,s,b,state,now,tick)
 local slots=p.vendorSlots
 local ids={}
 for _,v in ipairs(slots) do if v.id then ids[v.id]=true end end
 local prices=samples(b,state,5,now,ids)
 local feed=p:VendorDemand(now,5)
 local history=type(state.askHistory)=='table' and state.askHistory['local']
 local view={shop=s,items={},deals={},expires=tick+5}
 for i,v in ipairs(slots) do
  local q=prices[v.id]
  -- A recent observed asking price can fill a gap, but never replace
  -- a checked listing or an explicit "no listings" result.
  if not q and type(history)=='table' then
   local list=history[v.id]
   local last=type(list)=='table' and list[1]
   if type(last)=='table' and recent(last.at,now,7200) and amount(last.price) then q=last end
  end
  local reason=v.reason
  if not reason then
   if not q then reason='No price'
   elseif not recent(q.at,now,7200) then reason='Recheck'
   elseif not amount(q.price) then reason='No listings' end
  end
  local a=not reason and estimate(s,v,q,now,5,7200)
  if not a then
   a={shop=s,v=v,q=q,reason=reason or 'Check price',age=q and age(now-q.at)}
  elseif a.profit>0 then
   assess(p,a,now,feed,5)
   view.deals[#view.deals+1]=a
  end
  if q then
   local expires=q.at+(recent(q.at,now,7200) and 7200 or 86400)
   view.expires=math.min(view.expires,tick+expires-now)
  end
  view.items[i]=a
 end
 table.sort(view.deals,orderDeals)
 return view
end
-- Read stock UI state only. Never hook, resize, focus or attach children
-- to merchant buttons, the gamepad manager or Blizzard's tooltip.
local function readable(f)
 return not secret(f) and f and (type(f)=='table' or type(f)=='userdata')
  and (not f.IsForbidden or get(f.IsForbidden,f)==false)
end
local function fromButton(node,first,last)
 for _=1,4 do
  if not readable(node) or node==UIParent or node==MerchantFrame then return end
  local id=text(get(node.GetName,node))
  local n=id and (id:match('^MerchantItem(%d+)ItemButton$') or id:match('^MerchantItem(%d+)$'))
  if n then
   local index=first+tonumber(n)-1
   if index>=first and index<=last then return index end
   return
  end
  node=get(node.GetParent,node)
 end
end
local function highlighted(view,first,last)
 local tip=GameTooltip
 local visible=readable(tip) and get(tip.IsShown,tip)
 local owner=visible and get(tip.GetOwner,tip)
 local slot=fromButton(owner,first,last)
 if slot then return slot end
 -- Gamepad tooltips can be owned by a virtual cursor instead of a button.
 if visible and tip.GetItem then
  local ok,_,link=pcall(tip.GetItem,tip)
  local id=ok and not secret(link) and type(link)=='string' and tonumber(link:match('item:(%d+)'))
  if id then
   for i=first,last do if view.items[i].v.id==id then return i end end
  end
 end
 local nodes=get(GetMouseFoci)
 return fromButton(type(nodes)=='table' and nodes[1] or get(GetMouseFocus),first,last)
end
-- Keep the inventory index intact for native highlights and receipt tracking.
-- Only the positive estimates are eligible for either display.
local W,ROW=332,22
local gold,ink,muted={1,.83,.49},{1,.97,.89},{.72,.78,.86}
local gain,warning={.45,1,.72},{1,.74,.34}
local function block(f,layer,r,g,b,a)
 local t=f:CreateTexture(nil,layer)
 t:SetColorTexture(r,g,b,a)
 return t
end
local function place(t,x,y,w,h)
 t:ClearAllPoints();t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h);t:Show()
end
local function label(f,font,align)
 local t=f:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlight')
 t:SetJustifyH(align or 'LEFT')
 if t.SetWordWrap then t:SetWordWrap(false) end
 return t
end
local function write(t,msg,c,x,y,w,h)
 place(t,x,y,w,h);t:SetTextColor(c[1],c[2],c[3])
 if t.coinFont or msg:find('|T',1,true) then P.FitMoney(t,msg,w,13) else t:SetText(msg) end
end
local function makePanel(p)
 local f=p.NewFrame('Frame',nil,UIParent)
 f:Hide();f:EnableMouse(false);f:SetFrameStrata('HIGH')
 local rule=block(f,'ARTWORK',.85,.67,.35,.44)
 place(rule,9,24,W-18,1)
 if p.TrimVendor then p:TrimVendor(f,rule) end
 local badge=f:CreateTexture(nil,'OVERLAY')
 badge:SetTexture('Interface\\MoneyFrame\\UI-GoldIcon')
 place(badge,12,7,13,13);f.badge=badge
 f.title=label(f,'GameFontNormal')
 f.summary=label(f,nil,'RIGHT')
 f.rows={}
 p.vendorTip=f
 return f
end
local function rowWidgets(f,i)
 local row=f.rows[i]
 if not row then
  row={bg=block(f,'ARTWORK',.75,.55,.20,.20),gain=block(f,'BORDER',.18,.76,.51,.11),icon=f:CreateTexture(nil,'OVERLAY'),
   title=label(f),qty=label(f,nil,'RIGHT'),result=label(f,nil,'RIGHT'),
   flag=label(f,'GameFontHighlightSmall','RIGHT')}
  if row.icon.SetTexCoord then row.icon:SetTexCoord(.07,.93,.07,.93) end
  f.rows[i]=row
 end
 return row
end
-- Reserve only the space actually used by each price, warning and pack
-- size. Native text clipping can shorten a name, never the profit.
local function rightText(t,msg,c,y,x,limit)
 if not msg then t:Hide();return x end
 write(t,msg,c,x-limit,y,limit,ROW)
 local used=get(t.GetStringWidth,t)
 local w=used and used>0 and math.min(limit,math.ceil(used)+2) or limit
 if w<limit then place(t,x-w,y,w,ROW) end
 return x-w-7
end
local function drawRow(f,i,a,y,highlight,otherPage)
 local row=rowWidgets(f,i)
 local v=a.v
 if highlight then place(row.bg,11,y,W-22,ROW-1) else row.bg:Hide() end
 local icon=v.icon or get(C_Item and C_Item.GetItemIconByID,v.id)
 local x=14
 if amount(icon) then
  place(row.icon,x,y+3,16,16);row.icon:SetTexture(icon);x=x+21
 else row.icon:Hide() end
 local priceLeft=rightText(row.result,'+'..money(a.profit),gain,y,W-14,128)
 place(row.gain,priceLeft+3,y+1,W-priceLeft-11,ROW-2)
 local r=math.min(W-88,priceLeft)
 local qtyWidth=v.n>1 and 13+9*#tostring(v.n) or 0
 local flag=a.risk
 if flag and (otherPage or v.limited or r-x-qtyWidth<122) then
  flag=({['Price spike']='Spike',['Thin margin']='Thin',['Low volume']='Slow'})[flag] or flag
 end
 if v.limited then flag=flag and flag..' • Ltd' or 'Limited' end
 if otherPage then flag='P'..otherPage..(flag and '  '..flag or '') end
 r=rightText(row.flag,flag,(v.limited or a.risk) and warning or muted,y,r,math.min(110,r-x-qtyWidth-44))
 r=rightText(row.qty,v.n>1 and '×'..v.n or nil,muted,y,r,qtyWidth)
 write(row.title,name(v.id,v),highlight and gold or ink,x,y,math.max(1,r-x),ROW)
 return y+ROW
end
-- Size and position in UIParent coordinates. Read merchant edges rather
-- than anchoring a custom window to a protected Blizzard frame.
local function dock(f,h)
 local width=get(UIParent.GetWidth,UIParent) or 1024
 local height=get(UIParent.GetHeight,UIParent) or 768
 local scale=math.min(1,(width-24)/W,(height-24)/h)
 local x,y
 do
  local frame=MerchantFrame
  local base=get(UIParent.GetEffectiveScale,UIParent) or 1
  local right=readable(frame) and get(frame.GetRight,frame)
  local ratio=right and (get(frame.GetEffectiveScale,frame) or base)/base or 1
  local room=right and width-right*ratio-22
  y=right and height-(get(frame.GetTop,frame) or (height-80)/ratio)*ratio or 82
  if room and room>=W*.68 then
   scale=math.min(scale,room/W)
   x=right*ratio+10
   -- Reserve enough space for the native tooltip on wide layouts.
   x=x+math.min(152,math.max(0,room-W*scale))
  else
   local left=readable(frame) and get(frame.GetLeft,frame)
   x=left and left*ratio>W*scale+22 and left*ratio-W*scale-10 or width-W*scale-12
  end
 end
 y=math.max(12,math.min(y,height-h*scale-12))
 if f.SetScale then f:SetScale(scale) end
 f:SetSize(W,h);f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',x/scale,-y/scale)
end
-- Both reminders share the same quiet, one-line rows. Details replace
-- the header on highlight so the panel never grows when the cursor moves.
local function drawDeals(p,view,live,first,last,slot,perPage)
 local count=#view.deals
 if count==0 then hide(p);return end
 local rows=view.deals
 local n=count
 if not live then
  n=math.min(count,3)
 elseif count>5 and #view.items>perPage then
  rows={}
  for _,a in ipairs(view.deals) do
   if a.v.slot>=first and a.v.slot<=last then rows[#rows+1]=a end
  end
  n=#rows
  if n==0 then hide(p);return end
 end
 local f=p.vendorTip or makePanel(p)
 p:NoticeSkin(f,'vendor')
 local title,summary='AH profit / pack','Est. after 5% fee'
 if not live then
  title=view.shop.name
  summary='Est. profit / pack'..(count>n and '  +'..(count-n)..' more' or '')
 elseif slot then
  local a=view.items[slot]
  title='Est. gain / pack'
  summary='AH '..money(a.q.price)..' each • '..a.age
 elseif n<count then
  summary=n..' of '..count..'   •   After 5%'
 end
 local split=slot and 128 or 164
 write(f.title,title,gold,31,3,split-35,21)
 write(f.summary,summary,muted,split,3,W-split-14,21)
 if slot and f.summary.IsTruncated and f.summary:IsTruncated() then
  write(f.summary,'AH '..money(view.items[slot].q.price)..' each',muted,split,3,W-split-14,21)
 end
 local y=27
 for i=1,n do
  local a=rows[i]
  local index=a.v.slot
  local other=live and (index<first or index>last) and math.ceil(index/perPage)
  y=drawRow(f,i,a,y,live and slot==index,other)
 end
 for i=n+1,#f.rows do for _,t in pairs(f.rows[i]) do t:Hide() end end
 if f.pin then f.pin:Hide() end
 f.badge:Show()
 f:SetAlpha(live and 1 or 0)
 if live then
  p:RemoveVendorNotice(f)
  dock(f,y+4);f:Show()
 else p:StackNotice(f,'vendor',W,y+4) end
 if live then p.vendorUntil=view.expires end
end
local function displayShop(p,view)
 local frame=MerchantFrame
 if #view.deals==0 or frame and (not readable(frame) or secret(frame.selectedTab) or frame.selectedTab and frame.selectedTab~=1) then hide(p);return end
 local perPage=amount(MERCHANT_ITEMS_PER_PAGE,20) and MERCHANT_ITEMS_PER_PAGE or 10
 local page=frame and frame.page
 if not amount(page,250) then page=1 end
 local first=(page-1)*perPage+1
 local last=math.min(page*perPage,#view.items)
 if first>last then hide(p);return end
 local slot=highlighted(view,first,last)
 local a=view.items[slot]
 if not a or not a.profit or a.profit<=0 then slot=nil end
 if view.page==page and view.perPage==perPage and view.slot==slot and p.vendorTip and p.vendorTip:IsShown() then return end
 view.page=page;view.perPage=perPage;view.slot=slot
 drawDeals(p,view,true,first,last,slot,perPage)
end
local function near(map,x,y,s,w,h,radius,direct)
 if map and s.map and map~=s.map then return false end
 if not map or not x or not y or not s.map or not coord(s.x) or not coord(s.y) then return direct end
 local dx,dy=(x-s.x)*w,(y-s.y)*h
 local squared=dx*dx+dy*dy
 return squared<=radius*radius+.000001,squared
end
local function worldSize(map)
 if map and C_Map and C_Map.GetMapWorldSize then
  local ok,w,h=pcall(C_Map.GetMapWorldSize,map)
  if ok and not secret(w) and not secret(h) then
   if type(w)=='table' or type(w)=='userdata' then w,h=w.x,w.y end
   if not secret(w) and not secret(h) and type(w)=='number' and type(h)=='number' and w>0 and h>0 and w<math.huge and h<math.huge then return w,h end
  end
 end
 -- Conservative fallback for city and outdoor maps with no distance API.
 if map and map>=1453 and map<=1458 then return 1800,1200 end
 return 6000,4000
end
-- Both discovery and the settings preview check the same pack, price
-- age, demand and spike rules. An ordinary browse result is not enough.
local function qualifies(p,s,v,q,now,feed,rule,id)
 if type(v)~='table' or v.id~=id then return end
 local a=candidate(s,v,q,now,5,rule.age*60)
 if not a then return end
 if not assess(p,a,now,feed,5,rule) then return nil,a.risk end
 if now-q.at>=7200 then a.risk=a.age end
 return a
end
-- Show the nearest known merchant or the player's direct interaction.
-- This check never consumes the cooldown, opens a shop or requests prices.
function P:VendorAlertPreview(rule)
 if not rule.nearby then return 'Nearby alerts are off.' end
 local now=get(time)
 local b,state=book(self)
 if not b or not amount(now) then return 'Vendor check unavailable.' end
 local map,x,y=position()
 local w,h=worldSize(map)
 local direct=npc('softinteract')
 local shop,closest
 for id,s in pairs(catalogue(b,now,get(UnitFactionGroup,'player'))) do
  local ok,d=near(map,x,y,s,w,h,100,id==direct)
  if ok then
   if id==direct then shop,closest=s,d;break end
   if d and (not closest or d<closest or d==closest and id<shop.id) then shop,closest=s,d end
  end
 end
 if not shop then
  return x and 'No known shop within 100 yd. Visit a vendor to learn its location.'
   or 'Map position unavailable. Approach a known vendor to check.'
 end
 local name=#shop.name<=24 and shop.name or 'Nearby vendor'
 local prefix=name..(closest and ('   ~'..math.floor(math.sqrt(closest)+.5)..' yd') or '')..'   /   '
 if closest and closest>rule.yards*rule.yards+.000001 then return prefix..'Out of range' end
 local prices=samples(b,state,5,now,shop.items)
 local feed=self:VendorDemand(now,5)
 local count,priced,thin,spike,slow=0
 for id,v in pairs(shop.items) do
  local q=prices[id]
  if q and amount(q.price) and recent(q.at,now,rule.age*60) then
   priced=true
   local ok,reason=qualifies(self,shop,v,q,now,feed,rule,id)
   if ok then count=count+1
   elseif reason=='Thin margin' then thin=true
   elseif reason=='Price spike' then spike=true
   elseif reason=='Low volume' then slow=true end
  end
 end
 if count==0 then
  if not next(shop.items) then return prefix..'No eligible stock' end
  if not priced then return prefix..'Check prices in Sales > Flips > Refresh' end
  if thin then return prefix..'Below your limits' end
  if spike or slow then return prefix..'Skipped for price spikes or low volume' end
  return prefix..'No profit after fees'
 end
 local tick=GetTime()
 local seen=self.vendorSeen and self.vendorSeen[shop.id]
 local cooldown=seen and seen+rule.repeatMins*60-tick or 0
 local gap=self.lastVendorAlert and self.lastVendorAlert+rule.gap-tick or 0
 if cooldown>0 and cooldown>=gap then
  return prefix..'Repeat in '..(cooldown>=60 and math.ceil(cooldown/60)..' min' or math.ceil(cooldown)..' sec')
 end
 if gap>0 then return prefix..'Next alert in '..math.ceil(gap)..' sec' end
 return prefix..count..(count==1 and ' pack qualifies' or ' packs qualify')
end
-- This marker is a non-interactive child of our alert. Never parent it
-- to a nameplate, move a Blizzard frame or change the interaction target.
local function makeMarker(p,f)
 if not f.CreateLine then return end
 local pin=p.NewFrame('Frame',nil,f)
 pin:Hide();pin:EnableMouse(false);pin:SetSize(22,22)
 local function stroke(layer,size,r,g,b,a)
  local line=pin:CreateLine(nil,'OVERLAY',nil,layer)
  line:SetThickness(size);line:SetColorTexture(r,g,b,a)
  return line
 end
 pin.leftShadow=stroke(0,6,.06,.035,.015,.94)
 pin.rightShadow=stroke(0,6,.06,.035,.015,.94)
 pin.left=stroke(1,3.8,1,.9,.5,1)
 pin.right=stroke(1,3.8,1,.64,.13,1)
 pin.light=stroke(2,1.4,1,.99,.83,1)
 f.pin=pin
 return pin
end
local function pointMarker(pin,dx,dy,large)
 if pin.dx==dx and pin.dy==dy and pin.large==large then return end
 local size=large and 1.32 or 1
 local x,y=dx*size,dy*size
 local tipX,tipY=5*x,5*y
 local lx,ly=-4*x-6*y,-4*y+6*x
 local rx,ry=-4*x+6*y,-4*y-6*x
 local function segment(line,ax,ay,bx,by)
  line:ClearAllPoints()
  line:SetStartPoint('CENTER',pin,ax,ay)
  line:SetEndPoint('CENTER',pin,bx,by)
 end
 segment(pin.leftShadow,lx,ly,tipX,tipY)
 segment(pin.rightShadow,rx,ry,tipX,tipY)
 segment(pin.left,lx,ly,tipX,tipY)
 segment(pin.right,rx,ry,tipX,tipY)
 segment(pin.light,lx*.85,ly*.85,tipX,tipY)
 pin.dx=dx;pin.dy=dy;pin.large=large
end
local function number(n)
 return not secret(n) and type(n)=='number' and n>-math.huge and n<math.huge
end
local function visiblePlate(plate)
 return readable(plate) and get(plate.IsVisible or plate.IsShown,plate)==true
end
local function plateUnit(plate)
 if visiblePlate(plate) then return text(get(plate.GetUnit,plate)) or text(plate.namePlateUnitToken) end
end
local function vendorPlate(alert,now)
 local api=C_NamePlate
 if not api then return end
 local id=alert.shop.id
 -- Recheck identity on every use. Blizzard recycles plate frames.
 for _,unit in ipairs({'softinteract','target','mouseover'}) do
  if npc(unit)==id then
   local plate=get(api.GetNamePlateForUnit,unit)
   if visiblePlate(plate) then
    local bound=plateUnit(plate)
    if not bound or npc(bound)==id then return plate end
   end
  end
 end
 local token=alert.plate and plateUnit(alert.plate)
 if token and npc(token)==id then return alert.plate end
 alert.plate=nil
 if now<(alert.nextScan or 0) then return end
 alert.nextScan=now+.4
 local list=get(api.GetNamePlates)
 if type(list)~='table' then return end
 local found
 for _,plate in pairs(list) do
  local unit=plateUnit(plate)
  if unit and npc(unit)==id then
   if found then return end
   found=plate
  end
 end
 alert.plate=found
 return found
end
local function platePoint(plate)
 if not plate then return end
 local x,y=get(plate.GetCenter,plate),get(plate.GetTop,plate)
 local base,scale=get(UIParent.GetEffectiveScale,UIParent),get(plate.GetEffectiveScale,plate)
 local w,h=get(UIParent.GetWidth,UIParent),get(UIParent.GetHeight,UIParent)
 if not (number(x) and number(y) and number(scale) and scale>0 and number(base) and base>0 and number(w) and number(h)) then return end
 x,y=x*scale/base,y*scale/base
 if x>14 and x<w-14 and y>0 and y<h-32 then return x,y end
end
local function guide(p,alert,tick)
 local s=alert.shop
 local map,x,y=position()
 if map and s.map and map~=s.map then hide(p);return end
 local f=p.vendorTip
 local pin=f.pin or makeMarker(p,f)
 if not pin then return end
 local sx,sy=platePoint(vendorPlate(alert,tick))
 if sx then
  pointMarker(pin,0,-1,true)
  pin:ClearAllPoints()
  local scale=get(f.GetScale,f) or 1
  local settle=4*math.max(0,1-(tick-alert.start)/.24)^2
  pin:SetPoint('CENTER',UIParent,'BOTTOMLEFT',sx/scale,(sy+15+settle)/scale)
  f.badge:Show();pin:Show()
  return
 end
 -- Saved shop coordinates are approximate, especially where the recorded
 -- spot is the player's position at purchase. Avoid spinning at the door.
 pin:Hide();f.badge:Show()
 if not map or not x or not y or map~=s.map or not coord(s.x) or not coord(s.y) then return end
 local east,north=(s.x-x)*alert.w,(y-s.y)*alert.h
 local distance=math.sqrt(east*east+north*north)
 if distance<4 or distance>alert.radius+10 then return end
 local facing=get(GetPlayerFacing)
 if not number(facing) then return end
 -- Facing is zero at north and increases towards west. Transform the
 -- map vector into character-relative right and forward components.
 local c,d=math.cos(facing),math.sin(facing)
 pointMarker(pin,(east*c+north*d)/distance,(north*c-east*d)/distance,false)
 pin:ClearAllPoints();pin:SetPoint('CENTER',f,'TOPLEFT',17,-13)
 f.badge:Hide();pin:Show()
end
local function animateAlert(p,tick)
 local a=p.vendorAlert
 local left=p.vendorUntil-tick
 if left<=0 or p.open or p.auctionOpen or p.tradeOpen or p.bankOpen or p.voiceCapture or p.db.hideVendorAlerts then hide(p);return end
 local t=math.max(0,math.min(1,(tick-a.start)/.20,left/.8))
 if t~=a.opacity then p.vendorTip:SetAlpha(t*t*(3-2*t));a.opacity=t end
 if not a.noGuide and tick>=a.update then
  a.update=tick+.04
  -- A restricted or unavailable position must not break the reminder.
  if not pcall(guide,p,a,tick) then
   a.noGuide=true
   local f=p.vendorTip
   if f.pin then f.pin:Hide() end
   f.badge:Show()
  end
 end
end
function P:VendorVisit(event)
 if event=='PLAYER_MONEY' or event=='BAG_UPDATE_DELAYED' then
  if self.vendorBasket and not InCombatLockdown() then
   self.vendorPending=self.vendorPending or GetTime();self.vendorSettle=GetTime()+.2
  end
  return
 end
 if event=='MERCHANT_CLOSED' or event=='PLAYER_LEAVING_WORLD' then
  if event=='MERCHANT_CLOSED' and not InCombatLockdown() then pcall(settle,self,true) end
  self.vendorBasket=nil;self.vendorPending=nil
  self.vendorHere=nil;self.vendorDue=nil;self.vendorOpen=nil;self.vendorLive=nil
  self.vendorSlots=nil;self.vendorView=nil;hide(self)
 elseif event=='MERCHANT_SHOW' or event=='MERCHANT_UPDATE' and self.vendorOpen then
  if event=='MERCHANT_SHOW' then
   self.vendorBasket=nil;self.vendorPending=nil;self.vendorOpen=true
   self.vendorCashPaused=nil;self.vendorHere=npc('npc');hide(self)
   if self.vendorHere then
    self.vendorSeen=self.vendorSeen or {};self.vendorSeen[self.vendorHere]=GetTime()
   end
  end
  self.vendorLive=nil;self.vendorSlots=nil;self.vendorView=nil;self.vendorRetries=3
  self.vendorDue=self.vendorDue or GetTime()+.25
  if event=='MERCHANT_SHOW' then self.vendorLive=self:LearnVendor() end
 elseif event=='PLAYER_REGEN_DISABLED' then
  self.vendorBasket=nil;self.vendorPending=nil;self.vendorCashPaused=true;hide(self)
  if self.vendorOpen then self.vendorLive=nil;self.vendorView=nil;self.vendorDue=GetTime()+.25 end
 end
end
function P:PollVendorHint(dt)
 if not self.db or self.conflictingAddon or InCombatLockdown() or self.tvActionFailed then
  if self.vendorUntil then hide(self) end
  return
 end
 if self.vendorAlert then animateAlert(self,GetTime()) end
 self.vendorElapsed=(self.vendorElapsed or 0)+dt
 -- A mounted player can pass through a five-yard radius in less
 -- than a second. Only increase the sampling rate during movement.
 if self.vendorElapsed<(self.vendorOpen and .10 or self.vendorMoving and .20 or .5) then return end
 self.vendorElapsed=0
 local tick=GetTime()
 if self.vendorOpen and MerchantFrame and get(MerchantFrame.IsShown,MerchantFrame)==false then
  self:VendorVisit('MERCHANT_CLOSED')
 end
 if self.vendorPending and tick>=self.vendorSettle then settle(self,false) end
 if self.vendorDue and tick>=self.vendorDue then
  self.vendorDue=nil;self.vendorLive=nil
  if not MerchantFrame or get(MerchantFrame.IsShown,MerchantFrame) then self.vendorLive=self:LearnVendor() end
  if (not self.vendorLive or self.vendorLive.missing) and self.vendorRetries>0 then
   self.vendorRetries=self.vendorRetries-1;self.vendorDue=tick+.5
  end
 end
 local rule=activeLimits(self)
 if self.db.hideVendorAlerts or self.vendorOpen and not rule.shop or not self.vendorOpen and not rule.nearby
  or self.optionsFrame and self.optionsFrame:IsShown()
  or self.open or self.auctionOpen or self.tradeOpen or self.bankOpen or self.voiceCapture
  or self.controllerHandoff or self.nativeMenuActive or self.professionOpen or self:StudioModal()
  or self:NativeMenuOpen() or not self:ControllerInputStable() then hide(self);return end
 -- A walk-by reminder is rate limited. Walking up and opening the shop
 -- is a separate request to see a deal at the actual price and stock.
 local live=self.vendorLive
 if self.vendorOpen and (not live or live.id~=npc('npc')) then hide(self);return end
 if live then
  local view=self.vendorView
  if not view or view.shop~=live or tick>=view.expires then
   local now=get(time)
   local b,state=book(self)
   if not b or not amount(now) or not self.vendorSlots then hide(self);return end
   view=shopView(self,live,b,state,now,tick);self.vendorView=view
   self.vendorSeen=self.vendorSeen or {};self.vendorSeen[live.id]=tick
  end
  displayShop(self,view)
  return
 end
 if self.vendorUntil and tick<self.vendorUntil then return end
 if self.vendorUntil then hide(self) end
 if self.lastVendorAlert and tick-self.lastVendorAlert<rule.gap then return end
 local direct=npc('softinteract')
 if not self.vendorMoving and tick<(self.nextVendorCheck or 0) and direct==self.vendorSoftTarget then return end
 self.vendorSoftTarget=direct
 self.nextVendorCheck=tick+(self.vendorMoving and .2 or 1.5)
 local now=get(time)
 local b,state=book(self)
 if not b or not amount(now) or not next(b.localAH) and not (type(state.recipeQuotes)=='table' and state.recipeQuotes['local']) then return end
 local map,x,y=position()
 local w,h=worldSize(map)
 local nearby=catalogue(b,now,get(UnitFactionGroup,'player'))
 if not nearby[direct] or not near(map,x,y,nearby[direct],w,h,rule.yards,true) then direct=nil end
 local seen=self.vendorSeen or {};self.vendorSeen=seen
 local best,feed,view
 for id,s in pairs(nearby) do
  if (not seen[id] or tick-seen[id]>=rule.repeatMins*60) and (direct==id or near(map,x,y,s,w,h,rule.yards,false)) then
   local prices=samples(b,state,5,now,s.items)
   if feed==nil then feed=self:VendorDemand(now,5) or false end
   local group={shop=s,deals={}}
   for k,v in pairs(s.items) do
    local a=qualifies(self,s,v,prices[k],now,feed,rule,k)
    if a then
     group.deals[#group.deals+1]=a
     a.distance=distance(map,x,y,s)
     a.direct=id==direct
     if better(a,best) then best=a;view=group end
    end
   end
  end
 end
 if best then
  seen[best.shop.id]=tick;self.lastVendorAlert=tick
  table.sort(view.deals,orderDeals)
  local seconds=rule.duration
  for _,a in ipairs(view.deals) do seconds=math.min(seconds,a.q.at+rule.age*60-now) end
  drawDeals(self,view,false)
  self.vendorUntil=tick+seconds
  self.vendorAlert={shop=view.shop,start=tick,update=tick,w=w,h=h,radius=rule.yards}
  animateAlert(self,tick)
 end
end
