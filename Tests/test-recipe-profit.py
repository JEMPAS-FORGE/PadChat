"""Offline listing, recipe and order isolation tests. No real game or purchases."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['g']['g']['env']['prefix']+g['setup'].replace('outputItemID=i==11459 and 77 or nil','quantityMin=1,quantityMax=1,outputItemID=i+100000')+"""
function GetRealZoneText()return 'Orgrimmar' end
local function moveHouse(t,zone)
 function GetRealZoneText()return zone or 'Tanaris' end
 t.book.rate,t.book.assumed=P:RecipeHouse()
 P:DrawTools()
end
local scans=0
local lots={{1,2,20},{1,12,240},{2,10,300},{111459,1,1000},{102329,1,900},{102331,1,800},{102332,1,700},{102333,1,600},{102334,1,100},{102335,1,50}}
function api.IsThrottledMessageSystemReady() return true end
function api.ReplicateItems() scans=scans+1 end
function api.GetNumReplicateItems() return #lots end
function api.GetReplicateItemInfo(i)
 local v=lots[i+1]
 return 'n',123,v[2],nil,nil,nil,nil,nil,nil,v[3],nil,nil,nil,nil,nil,0,v[1],not v[4]
end
function P.frame:GetLeft()return 300 end
function P.frame:GetRight()return 1060 end
function UIParent:GetWidth()return 1500 end
local function openRecipes()
 market();spoke(-1,-1,'Recipes');P:PollMarket(.1)
 return P.tool,P.searchField.rank
end
local function finish()
 assert(scans==0);event('REPLICATE_ITEM_LIST_UPDATE');P:PollMarket(.1)
end
local function manual(automatic,prepare)
 if not automatic then api.ReplicateItems=nil end
 function api.MakeItemKey(id)return {itemID=id} end
 function api.GetItemKeyInfo(key)return {itemName='Name '..key.itemID} end
 function api.SendSearchQuery(key) assert(key.itemID);scans=scans+1 end
 function api.HasFullCommoditySearchResults()return true end
 function api.GetNumCommoditySearchResults()return 1 end
 function api.GetCommoditySearchResultInfo(id)return {itemID=id,unitPrice=id==1 and 10 or id==2 and 30 or 1000,auctionID=id,quantity=10} end
 local t=openRecipes()
 if prepare then return t end
 hit('PAD4');assert(scans==1 and P.priceScan)
 return t
end
local function respond(expected)
 for i=1,(expected or 9)+1 do
  local s=P.priceScan
  if not s then break end
  event('COMMODITY_SEARCH_RESULTS_UPDATED',s.id)
  clock=clock+1;P:PollMarket(.2)
 end
 assert(not P.priceScan and scans==(expected or 9))
end
"""
wire=Path(__file__).with_name('test-market-spelling.py').read_text().split('local function wire(s)')[1].split('"""')[0]
setup+="local function wire(s)"+wire
receipts="""
local epoch=12000000
function time()return epoch end
local dye=249430
local recipe={id=2329,name='Magenta Dye',output=dye,yieldMin=2,yieldMax=2,parts={{item=1,qty=2},{item=2,qty=1}}}
P.db.recipeBooks={A={[171]={recipe}}}
local titles={[1]='Flower',[2]='Vial',[dye]='Magenta Dye',[5]='Red Dye'}
function C_Item.GetItemNameByID(i)return titles[i] end
local mail={}
function GetInboxNumItems()return #mail end
function GetInboxHeaderInfo(i)return nil,nil,nil,nil,nil,nil,30-(epoch-mail[i].at)/86400 end
function GetInboxInvoiceInfo(i)
 local m=mail[i]
 return m.kind,titles[m.id],nil,m.total,999999,55,m.cut or 0,0,0,0,m.qty
end
function GetInboxItem(i)
 local m=mail[i]
 if m.kind=='buyer' then return titles[m.id],m.id,2,m.qty end
end
local function buy(id,n,c)
 P:SaveOrderReceipt({job={id=id},qty=n,total=c})
end
local function add(kind,id,n,c,fee,at)
 mail[#mail+1]={kind=kind,id=id,qty=n,total=c,cut=fee,at=at or epoch}
end
local function collect()
 event('MAIL_SHOW');epoch=epoch+3;event('MAIL_INBOX_UPDATE')
 mail={};event('MAIL_INBOX_UPDATE')
 return P.db.materialPrefs.A
end
local function craft(cast)
 P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'UNIT_SPELLCAST_SUCCEEDED','player',cast,2329)
end
local function inputs()
 buy(1,2,201);add('buyer',1,2,201);add('buyer',2,1,12)
 return collect()
end
local function sell(n,c,at)
 epoch=epoch+100
 add('seller',dye,n,c,10,at)
 return collect().receipts[1]
end
"""
cases={
 'mouse jumps across all rankings':"""local t,s=openRecipes()
 t.book.items[1].parts[2].qty=3;finish()
 local b,p=t.book,P.recipePanel
 event('GAME_PAD_ACTIVE_CHANGED',false);P:RefreshInputHints()
 assert(p.hold.text=='Click to type' and P.hint.text:find('Top 5') and P.hint2.text:find('Right%-click'))
 for mode=1,3 do
  for i=1,5 do
   local btn=p.rank.lines[i].button
   local r=s.best[i].r
   assert(btn:IsShown() and btn.w>=230 and btn.h>=44)
   btn.scripts.OnEnter(btn);assert(p.rank.note.text:find('view ingredients'))
   btn.scripts.OnMouseDown(btn,'LeftButton')
   P:DrawTools()
   btn.scripts.OnClick(btn,'LeftButton')
   assert(b.items[b.row].id==r.id and P.searchField.recipeID==r.id and p.product.output==r.output)
   assert(b.right and t.index==1 and btn.mark:IsShown() and #t.items==#r.parts)
   btn.scripts.OnLeave(btn);assert(p.rank.note.text==p.rank.info)
  end
  p.ranking.scripts.OnClick(p.ranking,'LeftButton')
 end
 event('GAME_PAD_ACTIVE_CHANGED',true);P:RefreshInputHints()
 assert(not P.hint.text:find('Click') and p.hold.text:find('Type') and not p.hold.text:find('Click'))
 assert(scans==0 and not P.order)""",
 'mouse outside filter':"""local t,s=openRecipes();finish()
 local b,p=t.book,P.recipePanel
 P:TypeRecipeFilter('Potion')
 assert(b.filter and b.items[b.row].id~=11459)
 local box=p.recipeInput;box:SetFocus()
 local btn=p.rank.lines[1].button
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton')
 assert(not b.filter and not focus and b.tabs[b.tab].key=='all' and b.right and b.items[b.row].id==11459)
 P:BookAction(t,'pin');P:BookAction(t,'tab2')
 assert(b.tabs[b.tab].key=='pins')
 local pick=p.rank.lines[4].button
 pick.scripts.OnMouseDown(pick,'LeftButton');pick.scripts.OnClick(pick,'LeftButton')
 assert(b.tab==1 and b.items[b.row].id==s.best[4].r.id and b.state.pins[11459] and scans==0)""",
 'stale and blocked mouse picks':"""local t,s=openRecipes();finish()
 local b,p=t.book,P.recipePanel
 local first=b.items[b.row].id
 local btn=p.rank.lines[4].button
 local function down()btn.scripts.OnMouseDown(btn,'LeftButton')end
 local function up()
  btn.scripts.OnClick(btn,'LeftButton')
  assert(not b.right and b.items[b.row].id==first and scans==0)
 end
 down();P:BookAction(t,'ranking');up()
 down();btn.scripts.OnLeave(btn);up()
 down();combat=true;up();combat=false
 down();P.auctionVisit=P.auctionVisit+1;up();P.auctionVisit=P.auctionVisit-1
 down();P:BookAction(t,'plan');assert(not btn:IsShown());up();P:BookAction(t,'close')
 btn.scripts.OnMouseDown(btn,'RightButton');up()
 down();P:Close();up()""",
 'mouse empty rankings':"""lots={};local t,s=openRecipes();finish()
 assert(#s.best==0)
 for i=1,5 do local b=P.recipePanel.rank.lines[i].button;assert(not b:IsShown() and not b.pick) end""",
 'automatic sale':receipts+"""local s=inputs()
 assert(#s.receipts==2 and s.nextPO==2 and #s.costLots==2)
 craft('cast-1');craft('cast-1')
 assert(#s.costLots==3 and s.costLots[3].total==213)
 local row=sell(1,100)
 assert(row.cost==107 and row.basis=='Craft' and #row.orders==2)
 local row2=sell(1,200);assert(row2.cost==106 and row2.basis=='Craft')
 PadChat_Toggle();spoke(1,0,'Sales')
 assert(P.tool.items[1].summary.sum==67 and P.hint2.text:find('Cost') and P.hint2.text:find('PO%-0001') and P.keyboardHint.text:find('Profit 2/2'))
 hit('PADDRIGHT');assert(P.tool.items[1].summary.sum==213 and P.tool.items[1].label:find('PO%-0002'))
 hit('PADDLEFT');hit('PAD1');hit('PAD2');assert(row2.cost==106)
 local r=sell(1,200);assert(not r.cost)""",
 'mail repeats and duplicates':receipts+"""buy(1,2,200);buy(1,2,200)
 add('buyer',1,2,200);add('buyer',1,2,200);add('buyer',2,2,200)
 local s=collect();assert(#s.receipts==3 and #s.costLots==3 and s.nextPO==3)
 assert(s.receipts[2].po~=s.receipts[3].po)
 epoch=epoch+200;add('buyer',1,2,200);collect();assert(#s.receipts==4 and #s.costLots==4)""",
 'split delivery':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);event('MAIL_SHOW')
 add('buyer',1,3,310);local s=collect()
 assert(#s.receipts==1 and s.receipts[1].total==510 and s.receipts[1].qty==5 and #s.receipts[1].parts==2)
 assert(#s.costLots==2 and s.costLots[1].orders[1]==s.costLots[2].orders[1])""",
 'fifo direct and inferred':receipts+"""local s=inputs()
 epoch=epoch+12;add('buyer',1,2,500);add('buyer',2,1,18);collect()
 local row=sell(2,270);assert(row.cost==213 and row.basis=='Recipe')
 craft('cast-x');local nextRow=sell(2,200);assert(nextRow.cost==518 and nextRow.basis=='Craft')
 assert(not sell(2,210).cost)""",
 'wrong split price':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);add('buyer',1,3,309)
 local s=collect();assert(#s.receipts==3 and #s.costLots==2 and not s.receipts[3].parts)
 assert(s.costLots[1].orders[1]~=s.costLots[2].orders[1])""",
 'wrong split quantity':receipts+"""buy(1,5,510)
 add('buyer',1,2,200);add('buyer',1,2,310)
 local s=collect();assert(#s.receipts==3 and #s.costLots==2 and not s.receipts[3].parts)""",
 'mixed lot and later prices':receipts+"""add('buyer',1,1,100);add('buyer',1,1,350);add('buyer',2,1,15)
 collect();craft('cast-z')
 add('buyer',1,5,5000);collect()
 local r=sell(2,180);assert(r.cost==465 and #r.orders==3)""",
 'manual overrides persist':receipts+"""inputs();craft('cast')
 local r=sell(2,500);assert(r.cost==213)
 PadChat_Toggle();spoke(1,0,'Sales');hit('PAD1');hit('PADDDOWN');hit('PADDDOWN');hit('PADDRIGHT');hit('PADDDOWN');hit('PAD1')
 assert(r.cost==214 and r.basis=='Manual')
 add('seller',dye,2,500,10,r.at);collect();assert(r.cost==214)""",
 'mail older than stock':receipts+"""inputs();craft('first')
 assert(not sell(2,120,epoch-86400).cost)
 assert(sell(2,120).cost==213)""",
 'untracked ingredient':receipts+"""add('buyer',1,2,500);collect()
 craft('first');add('buyer',2,1,15);collect()
 assert(not sell(2,125).cost and not sell(2,150).cost)""",
 'ignored events':receipts+"""local s=inputs()
 P:RecordCraft('target','cast',2329);P:RecordCraft('player','unrelated',1)
 recipe.yieldMax=5;craft('variable')
 assert(#s.costLots==2 and not sell(1,130).cost)""",
 'character separation':receipts+"""local s=inputs();craft('cast')
 guid='B';add('seller',dye,2,230,10);collect()
 assert(not P.db.materialPrefs.B.receipts[1].cost)
 guid='A';assert(sell(2,230).cost==213)""",
 'house detection':"""local id=9857
 function UnitGUID(unit) if unit=='npc' then return 'Creature-0-1-2-3-'..id..'-12345' end end
 visit('CLOSED');visit('SHOW')
 local t=manual();respond()
 assert(t.book.rate==15 and not t.book.assumed and P.recipeRate==15)
 id=8670;assert(P:RecipeHouse()==5)
 id=0;function GetRealZoneText()return 'Unknown area' end
 local rate,assumed=P:RecipeHouse();assert(rate==5 and assumed)
 C_Map={GetAreaInfo=function(i) if i==440 then return 'Unknown area' end end}
 assert(P:RecipeHouse()==15)
 visit('CLOSED');assert(not P.recipeRate)""",
 'filter':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();respond()
 local b=t.book;local marketModel=P.model
 b.items[1].name='Elixir of Greater Strength';b.items[2].name='Elixir of Strength'
 b.groups[2].items[1].name='Elixir'
 hit('PADDUP');hit('PADDUP');hit('PADDUP');assert(P.topKey=='delete')
 hit('PADDRIGHT');assert(P.topKey=='recipeSearch')
 hit('PAD1');assert(not P.tool and P.searchField.recipeEdit and P.model.recipeFilter)
 P:SetText('elixer strenght');assert(#P:RecipeMatches()==2 and P:RecipeMatches()[1]==b.items[2])
 P:SetText('no match');hit('PADFORWARD');assert(not P.tool and P.searchField.recipeEdit)
 P:SetText('elixir');hit('PADFORWARD')
 assert(P.model==marketModel and P.tool==t and #b.items==2 and b.items[1].name=='Elixir of Strength')
 assert(b.filter and P.recipePanel.clearFilter:IsShown())
 hit('PADDDOWN');hit('PAD1');assert(b.right);hit('PAD2');hit('PAD2');assert(not b.filter and #b.items==7)
 local p=P.recipePanel
 p.filter.scripts.OnClick(p.filter);P:SetText('elixir');hit('PAD2');assert(P.tool==t and not b.filter)
 p.prof.scripts.OnClick(p.prof);assert(b.group==2 and not b.filter)
 hit('PAD3');assert(b.group==1)""",
 'inline recipe field':"""local t=manual();respond()
 local p=P.recipePanel;local box=p.recipeInput
 assert(p.prompt.text=='Filter recipes...' and p.product.text.text==('Search'..string.char(10)..'AH') and P.hint2.text:find('Left  Search AH'))
 local old=P:GetText()
 local function typeName(s)
  box:SetText(s);box.scripts.OnTextChanged(box,true)
  assert(P.tool==t and P:GetText()==old and box:GetText()==s and GetCurrentKeyBoardFocus()==box)
 end
 t.book.items[1].name='Elixir of Greater Strength'
 t.book.items[2].name='Strength'
 box:SetFocus();box.scripts.OnEditFocusGained(box)
 typeName('str');assert(#t.book.items==2 and t.book.items[1].name=='Strength')
 typeName('STRength');assert(#t.book.items==2)
 typeName('nonsense');assert(p.noMatch:IsShown() and not p.product:IsShown() and not p.rows[1]:IsShown())
 hit('PADFORWARD');assert(not t.book.edit)
 box:SetFocus();typeName('elixir');assert(#t.book.items==1 and not p.noMatch:IsShown())
 box.scripts.OnEnterPressed(box);assert(not GetCurrentKeyBoardFocus() and t.book.filter)
 box:SetFocus();box.scripts.OnEscapePressed(box);assert(not GetCurrentKeyBoardFocus() and not t.book.filter and #t.book.items==7)
 box:SetFocus();typeName('elixir');wire('strength.');P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(not P.tool and P:GetText()=='strength')
 hit('PADFORWARD');assert(P.tool==t and #t.book.items==2 and box:GetText()=='strength')
 box:SetFocus();typeName('nope');hit('PAD2');assert(not t.book.filter and not t.book.miss and not p.noMatch:IsShown())
 box:SetFocus();typeName('Elixir');hit('PAD3');assert(not GetCurrentKeyBoardFocus())
 box:SetFocus();visit('CLOSED');assert(not P.open and not GetCurrentKeyBoardFocus() and P:GetText()=='old draft')""",
 'voice filter':"""local t=manual()
 local p=P.recipePanel;local prev=P:GetText()
 t.book.items[1].name='Elixir of Strength'
 p.filter.scripts.OnClick(p.filter)
 respond();assert(P.searchField.recipeEdit and not P.tool)
 wire('strength.');P:CommitDirectVoice()
 assert(P:GetText()=='strength' and P.keyboardHint.text:find('Elixir of Strength') and not P.tool)
 P:PTTReleaseFocus();hit('PADFORWARD')
 assert(P.tool==t and #t.book.items==1 and t.book.filter and P:GetText()==prev)
 p.clearFilter.scripts.OnClick(p.clearFilter);assert(#t.book.items==7 and not t.book.filter)""",
 'late voice':"""local t=manual();respond();local prev=P:GetText()
 P:BookAction(t,'recipeSearch');wire('strength.')
 hit('PAD2');P:CommitDirectVoice()
 assert(P.tool==t and P:GetText()==prev and not t.book.filter)""",
 'hold during refresh':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();local b=t.book
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'}
 b.items[1].name='Elixir of Strength'
 hit('PAD1');assert(b.right);local old=t.items
 edge('PAD3','Down');clock=clock+.3;P:LoadBookSelection(t,true);assert(old~=t.items)
 P.frame.scripts.OnUpdate(P.frame,.01);assert(P.tool==t and not P:RecipeSquareHeld())
 clock=clock+.22;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld() and P.tool==t and b.group==1)
 local probe=P.PrepareVoiceProbe
 function P:PrepareVoiceProbe()
  probe(self);assert(self.voiceProbeMarker:find('Recipe filter %%28Square%%29'),self.voiceProbeMarker)
 end
 wire('strength.')
 assert(not P:RecipeSquareHeld());edge('PAD3','Up')
 P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(P:GetText()=='strength' and b.group==1 and P.searchField.recipeEdit)
 hit('PADFORWARD');assert(P.tool==t and b.filter and #b.items==1)""",
 'cross from header':"""local t=manual();respond();P.topKey='recipeSearch';P:DrawTools()
 edge('PAD1','Down');P:LoadBookSelection(t,true);edge('PAD1','Up')
 assert(P.searchField.recipeEdit and not P.tool)
 P:SetText('oil');hit('PAD3');assert(P:GetText()=='oi')
 hit('PAD2');assert(P.tool==t)""",
 'hold from header':"""local t=manual();respond();P.topKey='recipeSearch';P:DrawTools()
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'}
 edge('PAD3','Down');clock=clock+.51;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld() and P.tool==t)
 clock=clock+2;P.frame.scripts.OnUpdate(P.frame,.01);assert(not P:RecipeSquareHeld())
 edge('PAD3','Up');assert(P.tool==t and not P.searchField.recipeEdit)
 edge('PAD3','Down');clock=clock+.51;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(P:RecipeSquareHeld());edge('PAD3','Up');assert(not P:RecipeSquareHeld())
 P:PrepareVoiceProbe();assert(not P.voiceProbeMarker:find('Square'))""",
 'disabled square':"""local t=manual();respond();P.db.voiceOptions={enabled=false,pad='RSTICK'}
 edge('PAD3','Down');clock=clock+.6;P.frame.scripts.OnUpdate(P.frame,.01)
 assert(not P:RecipeSquareHeld());edge('PAD3','Up');assert(P.tool==t)""",
 'direct recipe talk':"""function P:ControllerBindingMode() return 'sony' end
 P.db.voiceOptions=P.db.voiceOptions or {};local v=P.db.voiceOptions
 v.enabled=true;v.pad='RSTICK';v.padMod='LTRIGGER';P.padInactive=nil
 local t=manual();respond();local prev=P:GetText()
 t.book.items[1].name='Elixir of Strength'
 assert(P.recipePanel.hold.text:find('Cross  Type') and P.recipePanel.hold.text:find('Hold  Square  Dictate'),P.recipePanel.hold.text)
 assert(not GetCurrentKeyBoardFocus())
 edge('PADLTRIGGER','Down');wire('strength.');edge('PADLTRIGGER','Up')
 P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(P.searchField.recipeEdit and P:GetText()=='strength')
 hit('PADFORWARD');assert(P.tool==t and #t.book.items==1 and t.book.filter and P:GetText()==prev)
 function P:ControllerBindingMode() return 'xbox' end
 hit('PAD2');P:DrawTools();assert(P.recipePanel.hold.text:find('A  Type') and P.recipePanel.hold.text:find('Hold  X  Dictate'))
 v.enabled=false;P:DrawTools();assert(not P.recipePanel.hold.text:find('Dictate'))""",
 'no recipe talk during edits':"""local t=manual();respond()
 hit('PADFORWARD');assert(t.book.edit);P:PrepareVoiceProbe()
 assert(P.tool==t and t.book.edit and not P.searchField.recipeEdit)
 hit('PAD2');P.tvActionFailed=true;P:PrepareVoiceProbe()
 assert(P.tool==t and not P.searchField.recipeEdit)""",
 'filter hold':"""active=true;P:ReadRecipeBook();active=false
 function P:ControllerBindingMode() return 'sony' end
 local t=manual();respond();local b=t.book
 P.db.voiceOptions={enabled=true,pad='RSTICK',padMod='LTRIGGER'};P:DrawTools()
 local function hold(sec)
  edge('PAD3','Down');clock=clock+sec;P.frame.scripts.OnUpdate(P.frame,.01)
  if P:RecipeSquareHeld() then P:PrepareVoiceProbe();P:PTTReleaseFocus() end
  edge('PAD3','Up')
 end
 assert(P.recipePanel.hold.text:find('Hold  Square') and P.recipePanel.prof.text.text:find('Square'))
 hold(.6);assert(P.searchField.recipeEdit and not P.tool and b.group==1 and P.frame.h==540)
 hit('PAD2');assert(P.tool==t and P.frame.h==636)
 hold(.2);assert(b.group==2 and not P.searchField.recipeEdit)
 hit('PAD3');assert(b.group==1)
 hit('PAD1');assert(b.right);hold(.7);assert(P.searchField.recipeEdit)
 hit('PAD2');assert(P.tool==t and b.right)
 hit('PAD2');edge('PAD3','Down');hit('PADDDOWN');clock=clock+.6;edge('PAD3','Up')
 assert(P.tool==t and not P.searchField.recipeEdit and b.group==1)
 hit('PADFORWARD');hold(.7);assert(b.edit and not P.searchField.recipeEdit)
 hit('PAD2');function P:ControllerBindingMode()return 'xbox' end
 P:DrawTools();assert(P.recipePanel.hold.text:find('Hold  X'))
 edge('PAD3','Down');visit('CLOSED');clock=clock+.6;edge('PAD3','Up');assert(not P.open)""",
 'cost layout':"""local t=manual();respond();local p=P.recipePanel
 assert(p.totals:IsShown() and p.totals.lines[4][1].text=='Net profit')
 assert(p.totals.lines[4][2].text=='+'..expectedMoney(0,9,0) and p.totals.margin.text=='90% margin')
 assert(p.rows[1].point[2]+p.rows[1].w+12==p.parts[1].point[2])
 for count=3,12 do t.items[count]=t.items[1] end
 for _,v in ipairs({{1,7},{.8,10},{.9,8},{1.15,5},{1.3,4}}) do
  P.db.appearance={keyboardSize=v[1]};P:PlaceKeyboard();P:DrawTools()
  local rows,visible=v[2],v[2]-2
  assert(t.book.lines==rows and P.frame.h==300+rows*48)
  assert(p.parts[visible]:IsShown() and not (p.parts[visible+1] and p.parts[visible+1]:IsShown()))
  local y=p.totals.point[3]
  assert(p.totals:IsShown() and y<p.parts[visible].point[3]-44 and p.thumb:IsShown())
  hit('PAD1')
  for i=2,12 do
   hit('PADDDOWN');assert(t.index==i and p.totals:IsShown() and p.totals.point[3]==y)
   assert(p.parts[math.min(i,visible)].pos==i)
  end
  hit('PADDDOWN');assert(t.index==1 and p.parts[1].pos==1)
  hit('PADRSHOULDER');assert(t.index==visible+1)
  hit('PADLSHOULDER');assert(t.index==1);hit('PAD2')
 end
 hit('PADDDOWN');assert(p.totals:IsShown() and not p.thumb:IsShown())
 hit('PADFORWARD');assert(not p.totals:IsShown())
 hit('PAD2');assert(p.totals:IsShown())
 P:TypeRecipeFilter('zzzzz');assert(not p.totals:IsShown() and not p.priced:IsShown())""",
 'automatic density':"""local ids={}
 for i=1,26 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');local p=P.recipePanel
 local function check(n)
  local last=math.min(n,#t.book.items-math.floor((t.book.row-1)/n)*n)
  assert(t.book.lines==n and p.rows[last]:IsShown() and (not p.rows[last+1] or not p.rows[last+1]:IsShown()))
  local button=p.rows[1+(t.book.row-1)%n]
  assert(button.pos==t.book.row and button.point[3]==p.product.point[3])
  assert(P.frame.h==300+48*n and -P.hint.point[3]>163-p.rows[n].point[3]+44)
 end
 check(7);hit('PADRSHOULDER');assert(t.book.row==8);check(7)
 P.db.appearance={keyboardSize=.8};P:RefitPanels();check(10)
 hit('PADRSHOULDER');assert(t.book.row==18);check(10)
 hit('PADRSHOULDER');assert(t.book.row==26);check(10)
 hit('PADLSHOULDER');assert(t.book.row==18);check(10)
 P.db.appearance={keyboardSize=1};function UIParent:GetHeight()return 566 end
 P:RefitPanels();check(5)
 hit('PAD4');assert(P.priceScan.lines==5 and P.priceScan.page==4)
 respond(28);assert(P.searchField.rank.checked==26)
 check(5)
 function UIParent:GetWidth()return 1100 end
 function P.frame:GetLeft()return 160 end
 function P.frame:GetRight()return 940 end
 P:RefitPanels();assert(not p.rank:IsShown())
 function UIParent:GetWidth()return 1500 end
 P:RefitPanels();assert(p.rank:IsShown())
 P:CloseTools();assert(P.frame.h==540)""",
 'readability':"""local t=manual();respond()
 local panel=P.recipePanel
 local row=panel.rows[1]
 local ingredient=panel.parts[1]
 local name='Elixir of Greater Arcane Protection'
 t.book.items[1].name=name
 local mat='Large Brilliant Shimmering Fragment'
 t.items[1].label=mat
 local function sample(line,limit)
  function line:IsTruncated()return #(self.text:gsub('|T.-|t','oo'))>limit end
 end
 sample(row.text,20);sample(row.margin,18);sample(ingredient.text,21);sample(P.hint2,75)
 for _,theme in ipairs({'Warcraft','Classic','Dark','Contrast'}) do
  P.db.appearance={theme=theme}
  for _,line in ipairs({row.text,row.margin,ingredient.text,ingredient.status,ingredient.stock}) do
   function line:SetTextColor(r,g,b)self.ink={r,g,b} end
   function line:GetTextColor()return unpack(self.ink) end
  end
  t.book.right=false;P:DrawTools()
  assert(row.text.text:sub(-3)=='...' and P.keyboardHint.text:find(name,1,true) and not P.hint2.text:find('Page'))
  assert(panel.totals:IsShown() and panel.totals.lines[1][2].text==expectedMoney(0,0,50) and P.recipePanel.totals.lines[3][2].text==expectedMoney(0,0,50))
  assert(row.margin.text:find('+'..expectedMoney(0,9,0),1,true) and not row.margin.text:find('...',1,true))
  assert(row.margin.ink[1]==row.text.ink[1])
  t.book.right=true;P:DrawTools()
  assert(P.keyboardHint.text:find(mat,1,true) and P.hint2.text:find('Left  Recipes'))
  assert(ingredient.status.ink[1]==ingredient.text.ink[1] and ingredient.stock.ink[1]==ingredient.text.ink[1])
  if theme=='Contrast' then assert(ingredient.status.ink[1]<.1 and row.text.ink[1]>.5) end
 end
 assert(t.book.items[1].name==name and t.items[1].label==mat)
 t.book.right=false;t.book.items[1].name='Oil';P:DrawTools()
 assert(P.hint2.text:find('Left  Search AH') and not P.keyboardHint.text:find('Elixir'))""",
 'tap':"""market();P:InitPTT()
 local cycle=widgets.PadChatPTTCycle.scripts.OnClick
 P.db.bindings.separateChannel=true;cycle();assert(not P.tool)
 P.db.bindings.separateChannel=false;cycle();assert(P.tool.auctionWheel)
 cycle();assert(P.tool.auctionWheel);hit('PAD2')
 P:Close();visit('CLOSED');AuctionHouseFrame=nil;clock=clock+2;P:Open();P:SetText('still here')
 cycle();assert(P.tool.wheel and P:GetText()=='still here')""",
 'cache':"""local t,s=openRecipes();finish();assert(s.field==nil)
 P:Close();local t2,s2=openRecipes();assert(t2~=t and scans==0 and s==s2 and s2.complete)
 P:Close();visit('CLOSED');visit('SHOW');local t3,s3=openRecipes();assert(s3~=s and not s3.complete and scans==0)""",
 'bag first with older vial plans':"""local t=openRecipes();local b=t.book
 local r=b.items[b.row]
 local s=b.state
 s.plan[2329]=35;s.plan[r.id]=10;s.planOrder={[2329]=1,[r.id]=2}
 for _,recipe in ipairs({r,b.items[2]}) do recipe.parts={{item=3372,qty=1}} end
 assert(b.items[2].id==2329)
 function C_Item.GetItemNameByID(i) if i==3372 then return 'Leaded Vial' end end
 stock[3372]=10;P:LoadBookSelection(t)
 local view=P.recipePanel.parts[1]
 assert(view.stock.text=='10 / 10' and view.status.text=='In bags')
 assert(t.items[1].bags==10 and t.items[1].missing==0 and t.items[1].collect==0)
 hit('PADDRIGHT');hit('PAD1');assert(#queries==0 and not P.order)
 stock[3372]=6;event('BAG_UPDATE_DELAYED')
 assert(view.stock.text=='6 / 10' and view.status.text=='Bags 6   Buy 4')
 assert(t.items[1].missing==4 and s.plan[2329]==35)
 expectedLookup=true;hit('PAD1');assert(#queries==1 and queries[1]=='Leaded Vial')
 local job=P.searchField.job;local listing={commodity=true,quantity=500}
 assert(P:OrderQuantity(job,listing)==4)
 stock[3372]=10;assert(not P:OrderQuantity(job,listing))""",
 'bag changes override mail and prevent stale purchase':"""local t=openRecipes()
 t.book.state.plan[t.book.items[t.book.row].id]=10
 P.ordered={[2]={confirmed=true,qty=8}}
 P:LoadBookSelection(t)
 local j=t.items[1].item==2 and 1 or 2
 local view=P.recipePanel.parts[j]
 assert(t.items[j].missing==0 and view.status.text=='Ordered - check mail')
 stock[2]=10;event('BAG_UPDATE_DELAYED')
 assert(view.status.text=='In bags' and view.stock.text=='10 / 10' and P.ordered[2].confirmed)
 stock[2]=nil;event('BAG_UPDATE_DELAYED')
 assert(view.status.text=='Count unavailable' and not t.items[j].missing)
 t.index=j;t.book.right=true;hit('PAD1');assert(#queries==0 and not P.order)""",
 'shared':"""local t,s=openRecipes();finish()
 hit('PADFORWARD');hit('PADDUP');hit('PAD1');hit('PAD2');hit('PADDDOWN')
 local function herbRow()
  for _,v in ipairs(t.items) do if v.item==2 then return v end end
 end
 assert(herbRow().bags==2 and herbRow().missing==0 and herbRow().qty==1)
 hit('PADFORWARD');hit('PADDUP');hit('PAD1');assert(herbRow().missing==0 and herbRow().qty==2)
 hit('PAD2');hit('PADDUP');assert(herbRow().missing==0)
 P:ShoppingList()
 assert(P.tool.auction=='ahList' and P.tool.items[1].item==2 and P.tool.items[1].missing==2)""",
 'professions':"""active=true;P:ReadRecipeBook();active=false
 lots[#lots+1]={199001,1,5000}
 local t,s=openRecipes();assert(#t.book.groups==2 and #s.recipes==7);finish()
 assert(t.book.group==1 and s.priced==7 and s.best[1].r.profession=='Alchemy')
 hit('PAD3');s=P.searchField.rank;finish();assert(#s.recipes==1 and s.best[1].r.profession=='Cooking')
 assert(P.recipePanel.rank.lines[1][3].text=='Cooking')
 hit('PAD2');if not P.tool then hit('PAD1') end
 spoke(-1,-1,'Recipes');P.topKey='ranking';hit('PAD4');assert(P.tool.book.ranked and P.channel.text:find('Cooking'))
 local top=P.tool;moveHouse(top);assert(top.book.ranked and top.book.items[1].id==99001)
 hit('PAD1');assert(top.book.right and #top.items==2)""",
 'additional profession':"""local get=GetProfessionInfo
 function GetProfessions()return 1,2,3 end
 function GetProfessionInfo(i)if i==2 then return 'First Aid',1,10,100,1,0,129 end return get(i) end
 known[90011]=true
 function C_TradeSkillUI.GetProfessionSpells(id) if id==129 then return {90011,90011} end end
 lots[#lots+1]={190011,1,5000}
 local t,s=openRecipes();hit('PAD3');s=P.searchField.rank;finish();assert(s.priced==1 and s.best[1].r.profession=='First Aid')""",
 'side':"""local t,s=openRecipes();hit('PADDDOWN');finish()
 assert(t.book.row==2 and s.complete and #s.best==5 and s.priced==7)
 assert(s.best[1].net==900 and s.best[5].net==520)
 local panel=P.recipePanel.rank
 assert(panel:IsShown() and panel.lines[1][1].text:find('A Stone'))
 moveHouse(t);assert(s.best[1].net==800)
 clock=clock+61;P:PollMarket(.1);assert(P:RecipeMargin(t,s.best[1].r).age>=61 and s.complete)
 clock=clock+900;P:PollMarket(.1);assert(s.complete and #s.best==5 and scans==0)""",
 'depth':"""local t,s=openRecipes();finish()
 hit('PADFORWARD');hit('PADDUP');hit('PADDUP');hit('PAD1')
 local v=P:RecipeMargin(t,t.book.items[1])
 assert(v.cost==190 and v.sales==3000 and v.cut==150 and v.net==2660)
 assert(P.recipePanel.rows[1].percent.text:find('88%.7%% margin'))
 local totals=P.recipePanel.totals
 assert(totals:IsShown() and totals.lines[4][1].text=='Profit for 3' and totals.lines[4][2].text=='+'..expectedMoney(0,26,60))
 assert(totals.lines[1][2].text==expectedMoney(0,1,90) and totals.lines[2][1].text=='Sell 3')
 assert(t.book.right and t.items[1].missing==1)
 hit('PADFORWARD');hit('PADLTRIGGER');hit('PAD1')
 assert(not t.book.state.plan[11459])""",
 'small':"""function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 1080 end
 market();spoke(-1,-1,'Recipes');P.topKey='ranking';hit('PAD4');P:PollMarket(.1);finish()
 assert(P.tool.book.ranked and #P.tool.book.items==5 and not P.recipePanel.rank)
 hit('PAD1');assert(P.tool.book.right)
 hit('PAD2');hit('PAD2');assert(not P.tool.book.ranked)""",
 'insufficient':"""lots[1][2]=1;lots[2][1]=999;local t,s=openRecipes();finish()
 assert(#s.best==0 and s.priced==0 and not P:RecipeMargin(t,t.book.items[1]))""",
 'incomplete':"""lots[4][4]=true;local t,s=openRecipes();finish()
 assert(s.priced==6 and s.best[1].net==805 and not P:RecipeMargin(t,t.book.items[1]))""",
 'defer':"""function api.IsThrottledMessageSystemReady()return false end
 local t,s=openRecipes();assert(s.running and scans==0)
 visit('CLOSED');P:PollMarket(.1);assert(not P.rankScan and scans==0)""",
 'sliced':"""for i=1,320 do lots[#lots+1]={999,1,2} end
 local t,s=openRecipes();finish();assert(s.cursor==160 and not s.complete)
 P:PollMarket(.1);P:PollMarket(.1);assert(s.complete and scans==0)""",
 'cancel':"""local t,s=openRecipes();a.BuyDialog={IsVisible=visible};finish()
 assert(not s.complete and not P.rankScan)""",
 'all pages':"""local t=manual();local first=P.priceScan.id
 event('COMMODITY_SEARCH_RESULTS_UPDATED',999);assert(P.priceScan.id==first)
 respond();assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 assert(P:RecipeMargin(t,t.book.items[7]).net==900 and t.book.row==1)
 assert(P.searchField.rank.checked==7 and P.searchField.rank.priced==7)
 clock=clock+61;assert(P:RecipeMargin(t,t.book.items[1]).age>=61)
 clock=clock+900;assert(P:RecipeMargin(t,t.book.items[1]).age>=961)""",
 'one profession big queue':"""local ids={}
 for i=1,110 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');hit('PAD4');assert(#t.book.groups==2 and #P.priceScan.recipes==110)
 assert(#P.priceScan.ids==112 and P.recipePanel.prices.text.text:find('All'))
 local found={}
 function api.GetCommoditySearchResultInfo(id)
  assert(not found[id]);found[id]=true
  return {itemID=id,unitPrice=id==190110 and 5000 or id<100 and 10 or 1000,auctionID=id,quantity=10}
 end
 hit('PADRSHOULDER');local old=t.book.row
 respond(112);local s=P.searchField.rank
 assert(s.complete and s.priced==110 and s.checked==110 and #s.best==5)
 assert(s.best[1].r.profession=='Cooking' and s.best[1].net==4720)
 assert(t.book.row==old and t.book.group==2)
 assert(P:RecipeMargin(t,t.book.groups[2].items[1]).age>100)
 assert(P.recipePanel.priced.text:find('110 / 110 priced'))
 assert(found[1] and found[2] and not found[111459] and found[190110])
 hit('PAD2');if not P.tool then hit('PAD1') end
 spoke(-1,-1,'Recipes');P.topKey='ranking';hit('PAD4');assert(P.tool.book.ranked and P.tool.book.items[1].id==90110)""",
 'disconnect while pricing':"""local t=manual();local scan=P.priceScan
 event('GAME_PAD_DISCONNECTED');assert(P.priceScan==scan and scan.running)
 respond();assert(scan.complete and not P.priceScan)""",
 'repeat':"""local t=manual();local original=P.priceScan;hit('PAD4');assert(P.priceScan==original and t.book.prices==original)
 respond();assert(P.searchField.rank.priced==7)""",
 'throttle':"""local t=manual();local id=P.priceScan.id;event('COMMODITY_SEARCH_RESULTS_UPDATED',id)
 function api.IsThrottledMessageSystemReady()return false end
 clock=clock+10;P:PollMarket(.1);assert(scans==1 and P.priceScan)
 clock=clock+50;P:PollMarket(.1);assert(scans==1 and P.priceScan and P.keyboardHint.text:find('Waiting'))
 clock=clock+65;P:PollMarket(.1);assert(scans==1 and not P.priceScan)""",
 'leave':"""local t=manual();hit('PAD2');clock=clock+1;P:PollMarket(.1)
 assert(not P.priceScan and scans==1)""",
 'close':"""manual();visit('CLOSED');assert(not P.priceScan);clock=clock+1;P:PollMarket(.1);assert(scans==1)""",
 'late snapshot':"""local t=manual(true);respond(9)
 local full=P.searchField.rank;assert(full.manual and full.priced==7 and not P.rankScan)
 event('REPLICATE_ITEM_LIST_UPDATE');P:PollMarket(.1);assert(P.searchField.rank==full)
 hit('PAD4');hit('PAD4');assert(P.priceScan and P:RecipeMargin(t,t.book.items[7]).net==900)""",
 'item and commodity':"""local t=manual()
 function api.HasFullItemSearchResults(key)return true end
 function api.GetNumItemSearchResults(key)return 2 end
 function api.GetItemSearchResultInfo(key,i)return {itemKey=key,quantity=1,auctionID=i,containsOwnerItem=i==1,buyoutAmount=i==1 and 1 or 2000} end
 event('ITEM_SEARCH_RESULTS_UPDATED',{itemID=111459,itemLevel=99});assert(P.priceScan.id==111459)
 event('ITEM_SEARCH_RESULTS_UPDATED',P.priceScan.key);clock=clock+1;P:PollMarket(.1)
 respond();assert(P:RecipeMargin(t,t.book.items[1]).net==1850 and P.searchField.rank.priced==7)""",
 'keep last on failure':"""local t=manual();respond()
 local old=P.searchField.rank;hit('PAD4')
 for i=1,8 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(not P.priceScan and P.searchField.rank==old and P:RecipeMargin(t,t.book.items[1]).net==900)
 assert(P.keyboardHint.text:find('No response'))""",
 'button':"""local t=manual(false,true)
 local button=P.recipePanel.prices;button.scripts.OnClick(button)
 assert(P.priceScan and #P.priceScan.recipes==7 and scans==1)
 respond();assert(P.searchField.rank.priced==7)""",
 'margin':"""local t,s=openRecipes();finish()
 local row=P.recipePanel.rows[1]
 local side=P.recipePanel.rank
 assert(s.best[1].margin==90 and row.percent.text:find('90%% margin'))
 assert(side.lines[1][4].text=='1800%' and P.recipePanel.totals.lines[3][2].text==expectedMoney(0,0,50))
 moveHouse(t);assert(row.percent.text:find('80%% margin') and side.lines[1][4].text=='1600%')
 assert(P.recipePanel.totals.lines[3][2].text==expectedMoney(0,1,50))
 assert(math.abs(P:RecipeMargin(t,t.book.items[7]).margin+14)<0.0001)
 assert(P.recipePanel.rows[7].percent.text:find('%-14%% margin'))""",
 'large values stay whole':"""lots[4][3]=123456790
 local t,s=openRecipes();finish()
 local row=P.recipePanel.rows[1]
 function row.margin:GetStringWidth()return #(self.text:gsub('|T.-|t','oo'))*11 end
 P:DrawTools()
 local v=P:RecipeMargin(t,t.book.items[1])
 local copper=math.abs(v.net)
 local expected=expectedMoney(math.floor(copper/10000),math.floor(copper/100)%100,copper%100,12)
 assert(row.margin.text:find(expected,1,true) and not row.margin.text:find('...',1,true),row.margin.text)
 assert(row.margin:GetStringWidth()<=212)""",
 'break even':"""lots[4][3]=52;local t,s=openRecipes();finish()
 local v=P:RecipeMargin(t,t.book.items[1]);assert(v.net==0 and v.margin==0 and v.cut==2)
 assert(P.recipePanel.rows[1].percent.text:find('0%% margin'))""",
 'percentage basis':"""lots[1]={1,2,500000};lots[2]={1,4,1200000};lots[3]={2,1,250000};lots[4]={111459,1,1000000}
 local t,s=openRecipes();finish()
 local v=P:RecipeMargin(t,t.book.items[1])
 assert(v.net==200000 and v.margin==20 and v.cut==50000 and s.best[1].margin==20)
 assert(P.recipePanel.totals.lines[3][2].text==expectedMoney(5,0,0))""",
 'halfway':"""local t=manual()
 for i=1,4 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 for i=1,5 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(P.priceScan and P:RecipeMargin(t,t.book.items[1]).net==900)
 respond(14);assert(P.searchField.rank.priced==7 and P.searchField.rank.checked==7)""",
 'cold key':"""local t=manual(false,true);local orig=api.GetItemKeyInfo
 api.GetItemKeyInfo=function()return nil end
 hit('PAD4');assert(scans==0 and P.priceScan.wait)
 api.GetItemKeyInfo=orig;clock=clock+.2;P:PollMarket(.1);respond()""",
 'quick category and promote':"""local t=manual(false,true)
 P:BookAction(t,'pin');P:BookAction(t,'tab2')
 assert(#t.book.items==1);clock=clock+.4;P:PollMarket(.2)
 local s=P.priceScan;assert(s and s.section and #s.recipes==1 and #s.ids==3)
 hit('PAD4');assert(P.priceScan==s and not s.section);respond();assert(P.searchField.rank.priced==7)""",
 'category on its own':"""local t=manual(false,true)
 P:BookAction(t,'pin');P:BookAction(t,'tab2');clock=clock+.4;P:PollMarket(.2)
 respond(3);assert(P.searchField.rank.priced==1)
 hit('PAD4');respond(9);assert(P.searchField.rank.priced==7)""",
 'switch during scan':"""active=true;P:ReadRecipeBook();active=false
 local t=manual();local id=P.priceScan.id
 hit('PAD3');assert(not P.priceScan)
 clock=clock+1;P:PollMarket(.1)
 assert(P.priceScan.profession=='Cooking' and P.priceScan.id==199001)
 event('COMMODITY_SEARCH_RESULTS_UPDATED',id);assert(P.priceScan.id==199001)
 respond(4);assert(P.searchField.rank.priced==1)""",
 'three quarters':"""local ids={}
 for i=1,108 do known[90000+i]=true;ids[i]=90000+i end
 function C_TradeSkillUI.GetProfessionSpells(id)if id==185 then return ids end end
 local t=manual(false,true);hit('PAD3');local b=t.book
 local g=b.groups[b.group]
 for i,r in ipairs(g.items) do g.categories[r.id]=i<=40 and 'Potions' or i<=80 and 'Reagents' or i==108 and 'Camping' or 'Draughts' end
 P:BookAction(t,'pin');P:BookAction(t,'tab3')
 local btn=P.recipePanel.prices;btn.scripts.OnClick(btn)
 local function go(label)
  for i,tab in ipairs(b.tabs) do if tab.label==label then P:BookAction(t,'tab'..i);return end end
  error(label)
 end
 for i=1,83 do
  if i==58 then go('Reagents') elseif i==69 then go('Draughts') elseif i==83 then go('Camping') end
  event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1)
 end
 assert(P.priceScan.checked==81 and #b.items==1 and P.priceScan.id==g.items[108].output)
 for i=1,6 do clock=clock+5;P:PollMarket(.1);P:PollMarket(.1) end
 assert(P.priceScan);respond(116);assert(P.searchField.rank.priced==108 and P:RecipeMargin(t,b.items[1]).net==900)""",
 'lost connection resume':"""local t=manual()
 for i=1,7 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 function api.IsThrottledMessageSystemReady()return false end
 clock=clock+5;P:PollMarket(.1);clock=clock+121;P:PollMarket(.2)
 assert(not P.priceScan and P.recipePanel.prices.text.text=='Resume')
 assert(P.hint.text:find('Resume') and P.keyboardHint.text:find('Prices kept'),P.keyboardHint.text)
 assert(P.keyboardHint.text:find('5 / 7'),P.keyboardHint.text)
 for i=1,5 do assert(P:RecipeMargin(t,t.book.items[i]).net==900) end
 P:Close();t=openRecipes();assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 function api.IsThrottledMessageSystemReady()return true end
 hit('PAD4');assert(P.priceScan.checked==5);respond(10)
 assert(P.searchField.rank.priced==7)
 P:Close();visit('CLOSED');visit('SHOW');t=openRecipes();assert(not P:RecipeMargin(t,t.book.items[1]))""",
 'sales icons from local recipe books':receipts+"""
 local state=collect()
 local data={
  {'Minor Arcane Elixir',247754,134728,60},
  {'Elixir of Lesser Agility',3390,134872,10},
  {'Elixir of Agility',8949,134873,1},
  {'Magenta Dye',249430,237071,3}}
 local book,rows={},{}
 for i,v in ipairs(data) do
  book[i]={name=v[1],output=v[2],icon=v[3],id=1000+i}
  rows[i]={kind='sold',name=v[1],id=i==1 and v[2] or nil,qty=v[4],at=epoch,total=1000,cut=50}
 end
 P.db.recipeBooks.A={[171]=book,[2937]={book[3]}}
 P.db.recipeBooks.B={[171]={{name='Magenta Dye',output=10,icon=27}}}
 state.receipts=rows
 state.observedSales={{id=8949,qty=1,at=epoch}}
 function C_Item.GetItemInfoInstant()end
 function C_Item.GetItemIconByID(id)if id==247754 then return 134728 else return 134400 end end
 PadChat_Toggle();spoke(1,0,'Sales');assert(#P.tool.items==4)
 for i,v in ipairs(data) do
  if i>1 then hit('PADDDOWN') end
  assert(P.tool.items[i].result.icon==v[3])
  assert(P.toolButtons[i].itemArt.icon.texture==v[3] and P.marketSummary.itemArt.icon.texture==v[3])
  assert(P.tool.items[i].summary.received==3800 and (i==1 or not rows[i].id))
 end
 hit('PAD1');assert(P.tool.auction=='ahCost' and P.marketSummary.itemArt.icon.texture==237071)
 hit('PAD2');assert(P.tool.index==4)
 function C_Item.GetItemIconByID(id)if id==249430 then return 771 end end
 P:AuctionReport('ahSales',4);assert(P.marketSummary.itemArt.icon.texture==771)
 book[5]={name='Magenta Dye',output=88,icon=99}
 P:AuctionReport('ahSales',4);assert(not P.tool.items[4].result.reportID and P.marketSummary.itemArt.icon.texture==134939)
 rows[4].id=249430;P:AuctionReport('ahSales',4);assert(P.marketSummary.itemArt.icon.texture==771)""",
 'deferred report art':receipts+"""local state=collect()
 state.observedSales={{id=4338,qty=14,at=epoch}}
 local requests,loaded=0,false
 function C_Item.GetItemInfoInstant(id)if loaded and id==4338 then return id,nil,nil,nil,555 end end
 function C_Item.GetItemIconByID()end
 function C_Item.GetItemNameByID(id)if loaded and id==4338 then return 'Cloth' end end
 function C_Item.RequestLoadItemDataByID(id)assert(id==4338);requests=requests+1 end
 PadChat_Toggle();spoke(1,0,'Sales');P:DrawTools()
 local t=P.tool
 assert(t.items[1].label=='Item 4338   x14' and requests==1)
 loaded=true
 P.openBindingOwner.scripts.OnEvent(nil,'ITEM_DATA_LOAD_RESULT',4338,true)
 assert(P.tool==t and t.items[1].label=='Cloth   x14' and t.index==1)
 assert(P.marketSummary.itemArt.icon.texture==555 and P.toolButtons[1].itemArt.icon.texture==555)
 hit('PADDRIGHT');P.openBindingOwner.scripts.OnEvent(nil,'ITEM_DATA_LOAD_RESULT',4338,true)
 assert(P.tool.auction=='ahBought' and requests==1)""",
 'sale report':"""local epoch=11000000
 function time()return epoch end
 function GetInboxNumItems()return 4 end
 function GetInboxHeaderInfo()return nil,nil,nil,nil,nil,nil,29 end
 function GetInboxInvoiceInfo(i)
  if i==3 then return 'buyer','Other',nil,100,100,10,5,0,0,0,1 end
  if i==4 then return 'seller_temp_invoice','Other',nil,100,100,10,5,0,0,0,1 end
  return 'seller','Magenta Dye','buyer',2440,2440,500,122,0,0,0,1
 end
 event('MAIL_INBOX_UPDATE');epoch=epoch+5;event('MAIL_INBOX_UPDATE')
 market();spoke(1,0,'Sales');assert(P.tool.auction=='ahSales' and #P.tool.items==2)
 assert(P.marketSummary.value.text==expectedMoney(0,23,18) and P.tool.items[1].price:find('Received') and P.channel.text:find(expectedMoney(0,46,36),1,true))
 local row=P.tool.items[1].receipt;assert(not row.buyer)
 hit('PAD1');assert(P.tool.auction=='ahCost')
 hit('PADDDOWN');hit('PADRSHOULDER');hit('PADRSHOULDER');hit('PADRSHOULDER')
 hit('PADDDOWN');hit('PADDDOWN');hit('PAD1')
 assert(row.cost==3000 and P.tool.auction=='ahSales' and P.tool.items[1].price:find(expectedMoney(0,6,82),1,true) and P.tool.items[1].summary.sum==-682)
 hit('PAD1');hit('PAD3');hit('PAD2');assert(row.cost==3000)
 hit('PADFORWARD');assert(P.tool.auction=='ahSales')
 hit('PADDRIGHT');assert(P.tool.auction=='ahBought')
 hit('PADDLEFT');assert(P.tool.auction=='ahSales')
 local tabs=P.toolHeader.reportTabs
 tabs[2].scripts.OnClick(tabs[2]);assert(P.tool.auction=='ahBought')
 tabs[1].scripts.OnClick(tabs[1]);assert(P.tool.auction=='ahSales')
 epoch=epoch+31*86400;P:AuctionReport('ahSales');assert(not P.tool.items[1].receipt)""",
 'recipe purchases':"""function time()return 12000000 end
 P.db.recipeBooks={A={[171]={{name='Magenta Dye',output=249430,yieldMin=1,yieldMax=1,parts={{item=1,qty=2},{item=2,qty=1}}}}}}
 local v={job={id=1},qty=10,total=5000,name='Flower'}
 P:SaveOrderReceipt(v);P:SaveOrderReceipt(v)
 P:SaveOrderReceipt({job={id=2},qty=2,total=24,name='Vial'})
 function GetInboxNumItems()return 1 end
 function GetInboxHeaderInfo()return nil,nil,nil,nil,nil,nil,29 end
 function GetInboxInvoiceInfo(i)return 'seller','Magenta Dye',nil,5000,5000,10,250,0,0,0,2 end
 P:ReadSaleMail()
 PadChat_Toggle();spoke(1,0,'Sales');hit('PADDRIGHT')
 assert(#P.tool.items==2 and P.tool.items[1].summary.sum==5024)
 hit('PADDLEFT');hit('PAD1')
 local s=P.tool.items[1].cost;assert(s.suggested==2024 and not s.receipt.cost)
 hit('PAD2');assert(P.tool.items[1].price:find('Est.') and P.tool.items[1].summary.projected==2726 and P.tool.items[1].summary.sum==0)
 hit('PAD2');assert(P.tool.auctionWheel and P.tool.index==2)""",
 'estimated materials and confirmed proceeds':receipts+"""local r=sell(2,600)
 epoch=epoch+90;P:RecordAsk(1,35);P:RecordAsk(2,21)
 PadChat_Toggle();spoke(1,0,'Sales')
 local v=P.tool.items[1];local s=v.summary
 assert(v.suggested==91 and not r.cost and r.estimateSource=='AH prices')
 assert(s.projected==499 and s.count==0 and s.estimates==1 and s.sum==0)
 assert(s.received==590 and s.gross==600 and s.fees==10)
 assert(P.keyboardHint.text:find('Est. profit 1/1') and P.hint2.text:find('AH prices'))
 epoch=epoch+15;P:RecordAsk(1,300)
 P:AuctionReport('ahSales');assert(P.tool.items[1].suggested==91 and not r.cost)
 hit('PAD1');hit('PAD2');assert(not r.cost)
 hit('PAD1');hit('PADDDOWN');hit('PADDDOWN');hit('PADDRIGHT');hit('PADDDOWN');hit('PAD1')
 assert(r.cost==92 and P.tool.items[1].summary.sum==498 and P.tool.items[1].summary.estimates==0)""",
 'partial and stale quotes':receipts+"""local r=sell(2,600)
 P:RecordAsk(1,30);epoch=epoch+86401;P:RecordAsk(2,12)
 PadChat_Toggle();spoke(1,0,'Sales')
 local v=P.tool.items[1]
 assert(not v.suggested and not r.cost and v.price:find('Received') and v.summary.received==590)
 assert(P.keyboardHint.text:find('No costs matched'))
 P:AuctionReport('ahSummary');assert(P.tool.items[3].price:find(expectedMoney(0,5,90),1,true))""",
 'mixed receipt coverage':receipts+"""local s=inputs();craft('one')
 local first=sell(2,300);assert(first.cost==213)
 add('seller',5,1,300,12);collect()
 PadChat_Toggle();spoke(1,0,'Sales')
 local t=P.tool.items[1].summary
 assert(t.gross==600 and t.fees==22 and t.received==578 and t.sum==77 and t.count==1 and t.receipts==2)
 assert(P.keyboardHint.text:find('Profit 1/2'))
 hit('PADDDOWN');assert(P.channel.text:find(expectedMoney(0,5,78),1,true) and P.keyboardHint.text:find('Profit 1/2'))""",
 'sale count only':"""function time()return 10000000 end
 function api.GetOwnedAuctions()return {{auctionID=44,status=1,itemKey={itemID=45},quantity=8,buyoutAmount=99999}} end
 AUCTIONATOR_POSTING_HISTORY={['45']={{price=12499},{price=2440}}}
 event('OWNED_AUCTIONS_UPDATED');PadChat_Toggle();spoke(1,0,'Sales')
 assert(P.keyboardHint.text:find(expectedMoney(1,24,99),1,true) and P.keyboardHint.text:find(expectedMoney(0,24,40),1,true))
 assert(P.tool.items[1].price=='No receipt' and P.marketSummary.value.text=='Unknown')
 hit('PAD1');assert(P.tool.auction=='ahSales')""",
 'confirmed seller':"""function time()return 10000000 end
 local t=manual(false,true)
 local r=t.book.items[1]
 function api.GetOwnedAuctions()return {{auctionID=20,status=1,itemKey={itemID=r.output},quantity=7},
 {auctionID=21,status=0,itemKey={itemID=r.output},quantity=90},
 {auctionID=22,status=1,itemKey={itemID=199001},quantity=100},
 {auctionID=23,status=1,itemKey={itemID=r.output},quantity=5}} end
 event('OWNED_AUCTIONS_UPDATED');event('OWNED_AUCTIONS_UPDATED');P:DrawTools()
 local side=P.recipePanel.rank
 assert(side.units.text=='12' and side.seller.text:find('Your top'))
 function time()return 13000000 end
 P:DrawTools();assert(side.units.text=='')""",
 'matching estimates':"""function time()return 10000000 end
 local t=manual(false,true)
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum=Enum or {};Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 WowfahPrices={at=time(),house='US PvP Horde',p={[111459]={100,50,34},[199001]={1,2,999}}}
 P:DrawTools();local side=P.recipePanel.rank
 assert(side.units.text=='34' and side.seller.text:find('Est.'))
 moveHouse(t);assert(side.units.text=='')
 moveHouse(t,'Orgrimmar');WowfahPrices={at=time()-200000,house='US PvP Horde',p=WowfahPrices.p}
 P:DrawTools();assert(side.units.text=='')""",
 'unrelated addon warning':"""local t=manual()
 local s=P.priceScan
 event('ADDON_ACTION_BLOCKED','TestAddon','OtherAction()')
 assert(P.priceScan==s);respond();assert(P.searchField.rank.priced==7)""",
 'own warning pause':"""local t=manual()
 for i=1,4 do event('COMMODITY_SEARCH_RESULTS_UPDATED',P.priceScan.id);clock=clock+1;P:PollMarket(.1) end
 event('ADDON_ACTION_BLOCKED','PadChat','OtherAction()')
 assert(not P.priceScan and P.db.lastRecipePause.checked==2 and P.db.lastRecipePause.total==7)
 assert(P:RecipeMargin(t,t.book.items[1]).net==900)""",
 'partial retry preserves shared ingredient':"""local t=manual();respond()
 hit('PAD4');local id
 for i=1,10 do
  id=P.priceScan.id
  if id==1 then clock=clock+5 else event('COMMODITY_SEARCH_RESULTS_UPDATED',id) end
  clock=clock+1;P:PollMarket(.1);P:PollMarket(.1)
 end
 assert(not P.priceScan and scans==19 and P.recipePanel.prices.text.text=='Resume')
 assert(P:RecipeMargin(t,t.book.items[1]).net==900)
 hit('PAD4');assert(P.priceScan.id==1);respond(20)
 assert(P.searchField.rank.priced==7 and not t.book.checkNote)""",
 'ranking selector':"""local t,s=openRecipes()
 t.book.items[1].parts[2].qty=3;finish()
 local p=P.recipePanel
 assert(s.mode=='roi' and s.best[1].net==805 and math.abs(s.best[1].roi-1610)<.0001 and p.rank.lines[1][4].text=='1610%',tostring(s.mode)..' '..s.best[1].net..' '..s.best[1].roi..' '..p.rank.lines[1][4].text)
 local edge=0
 assert(not p.fee and p.prof.point[3]==105 and p.filter.point[3]==105 and p.prof.point[2]+p.prof.w<p.filter.point[2])
 for _,btn in ipairs({p.plan,p.prices,p.pin,p.ranking}) do
  assert(btn:IsShown() and btn.point[2]>=edge and btn.point[3]==61)
  edge=btn.point[2]+btn.w
 end
 assert(edge<=740 and p.ranking.text.text:find('Best investment'))
 hit('PADDUP');hit('PADDUP');hit('PADDLEFT')
 assert(P.topKey=='ranking');hit('PAD1')
 assert(s.mode=='net' and s.best[1].net==840 and p.rank.lines[1][4].text=='84%' and P.topKey=='ranking')
 hit('PAD1');assert(s.mode=='margin' and s.best[1].net==805 and p.rank.lines[1][4].text=='89.4%')
 hit('PAD2');assert(not P.topKey)
 P:Close();t,s=openRecipes();assert(s.mode=='margin' and p.ranking.text.text:find('Highest margin'))
 p.ranking.scripts.OnClick(p.ranking);assert(s.mode=='roi' and scans==0)""",
 'ranked view changes':"""market();spoke(-1,-1,'Recipes');P.topKey='ranking';hit('PAD4');P:PollMarket(.1)
 local t=P.tool;t.book.items[1].parts[2].qty=3;finish()
 assert(t.book.ranked and t.book.items[1].output==102329)
 assert(P.recipePanel.rows[1].percent.text:find('return'))
 P:BookAction(t,'ranking');assert(t.book.ranked and t.book.items[1].output==111459)
 assert(P.recipePanel.rows[1].percent.text:find('margin'))
 P:BookAction(t,'ranking');assert(t.book.ranked and t.book.items[1].output==102329)""",
 'finished product':"""local t=openRecipes()
 names[111459]='Finished Elixir'
 hit('PADDLEFT');assert(P.topKey=='product' and P.hint.text:find('Search AH') and P.keyboardHint.text:find('finished item'))
 hit('PAD2');assert(not P.topKey and not t.book.right and #queries==0)
 hit('PADDLEFT');hit('PAD1')
 assert(#queries==1 and queries[1]=='Finished Elixir' and P.tool.auction=='ahResults')
 assert(P.searchField.job.id==111459 and not P.searchField.job.required)
 expectedLookup=true;ready();assert(P.tool.empty)
 hit('PAD2');assert(P.tool==t and t.book.row==1 and not t.book.right)""",
 'one moving price button':"""local t=openRecipes()
 local panel=P.recipePanel
 local find=panel.product
 P.db.appearance={keyboardSize=1.15};P:PlaceKeyboard();P:DrawTools()
 local function aligned(slot)
  assert(find==panel.product and find:IsShown() and find.text.text==('Search'..string.char(10)..'AH') and find.text.w>=62 and find.w==70 and find.output==t.book.items[t.book.row].output)
  for i=1,5 do
   local row=panel.rows[i]
   assert(not row.find and row.point[2]+row.w==380)
   if i==slot then assert(find.point[3]==row.point[3] and find.point[2]+find.w<row.point[2])
   else assert(row.w==380 and row.point[2]==0) end
  end
 end
 aligned(1)
 hit('PADDLEFT');hit('PADDDOWN');assert(P.topKey=='product' and t.book.row==2);aligned(2)
 hit('PADDRIGHT');assert(not P.topKey and t.book.row==2 and not t.book.right)
 hit('PAD1');assert(t.book.right);aligned(2);hit('PADDLEFT');assert(not t.book.right)
 hit('PADDLEFT');hit('PADDUP');aligned(1);hit('PADDUP');assert(P.topKey=='tab1')
 hit('PAD2');hit('PADFORWARD');assert(not find:IsShown() and panel.rows[1].w==380)
 hit('PAD2');aligned(1)
 hit('PADDLEFT');hit('PADRSHOULDER');assert(t.book.row==6 and P.topKey=='product');aligned(1)
 hit('PADDDOWN');assert(t.book.row==7 and P.topKey=='product');aligned(2)
 local id=t.book.items[7].output;names[id]='Frost Oil';P:DrawTools();assert(P.hint.text:find('Frost Oil'))
 hit('PAD1');assert(#queries==1 and queries[1]=='Frost Oil' and P.searchField.job.id==id)
 expectedLookup=true;ready();hit('PAD2');assert(P.tool==t and t.book.row==7 and not t.book.right);aligned(2)""",
 'search click':"""local t=openRecipes()
 local id=t.book.items[4].output;names[id]='Fourth item'
 local btn=P.recipePanel.product
 local row=P.recipePanel.rows[4];row.scripts.OnClick(row)
 assert(#queries==0 and btn.point[3]==row.point[3] and btn.output==id)
 btn.scripts.OnClick(btn)
 assert(#queries==1 and queries[1]=='Fourth item' and P.searchField.job.id==id)
 expectedLookup=true;ready();hit('PAD2');assert(P.tool==t and t.book.row==4 and not t.book.right)""",
 'missing output':"""local t=openRecipes()
 local btn=P.recipePanel.product
 t.book.items[2].output=nil;P:DrawTools()
 hit('PADDLEFT');hit('PADDDOWN');assert(t.book.row==2 and not P.topKey and not btn:IsShown())
 btn.scripts.OnClick(btn);assert(#queries==0)
 hit('PAD1');assert(t.book.right)""",
 'uncached output':"""local t=openRecipes()
 hit('PADDLEFT');hit('PAD1');assert(P.tool==t and #queries==0)
 hit('PADDLEFT');hit('PADDLEFT');assert(P.tool.auction=='ahBags')""",
 'partial':"""local t=manual();function api.HasFullCommoditySearchResults(id)return id~=1 end
 respond();assert(not P:RecipeMargin(t,t.book.items[1]))""",
 'unreliable':"""local t=manual();respond()
 local r=t.book.items[1];r.yieldMax=2;assert(not P:RecipeMargin(t,r))
 r.yieldMin=2;assert(P:RecipeMargin(t,r).net==1850)
 r.parts[1].alternative=true;assert(not P:RecipeMargin(t,r))""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(#queries==(expectedLookup and 1 or 0) and not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed pricing',name)
  raise
print('PASS',len(cases),'profit scenarios')
