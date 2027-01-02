"""Finished item previews in the offline auction client."""
from pathlib import Path
base=Path(__file__).with_name('test-recipe-profit.py')
env={'__file__':str(base)}
exec(base.read_text(encoding='utf8').split('\ncases={')[0],env)
src=env['src']
setup=env['setup']+"""
local F=getmetatable(P.frame).__index
function F:SetOwner(owner,anchor) self.owner=owner;self.anchor=anchor end
function F:SetClampedToScreen(on) self.clamped=on end
function F:EnableMouse(on) self.mouseEnabled=on end
function F:ClearLines() self.itemID=nil;self.lines={} end
function F:AddLine(s) table.insert(self.lines,s) end
function F:SetItemByID(id) self.itemID=id;self:AddLine('Item '..id) end
function F:GetWidth() return 255 end
function F:GetEffectiveScale() return 1 end
function UIParent:GetEffectiveScale() return 1 end
local function showing(id)
 local tip=P.recipeTip
 assert(tip and tip:IsShown() and tip.owner==P.recipePanel and tip.clamped and tip.mouseEnabled==false)
 assert(tip.itemID==id and not P.bagDetail)
 return tip
end
local function hidden()
 assert(not P.recipePreview and (not P.recipeTip or not P.recipeTip:IsShown()))
end
"""
cases={
 'Best sellers shows the matched report time, independent of price checks and focus':"""local stamp=1798784135
 local now=stamp+7200
 function time()return now end
 function date(fmt,at)
  if fmt~='%d %b %H:%M' then return end
  if at==stamp then return '01 Jan 17:15' end
  if at==stamp+36*3600 then return '03 Jan 05:15' end
 end
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local report={at=stamp,house='US PvP Horde',stamp='01 Jan 06:15 UTC',units={[6149]=4380}}
 P.marketReport={at=now,house='US PvP Alliance',stamp='01 Jan 08:15 UTC',units={},others={['US PvP Horde']=report}}
 local t,s=openRecipes();local b=t.book
 b.items[1].output=6149;b.seller=nil;b.state.recipeRanking='sales'
 b.state.observedSales={[44]={id=6149,qty=7,at=now}}
 P:DrawTools()
 local frame=P.recipePanel;local side=frame.rank;local row=side.lines[1].button
 local expected='Updated 01 Jan 17:15 local'
 assert(side.note.text==expected,side.note.text)
 row.scripts.OnEnter(row,true)
 assert(side.note.text==expected and not P:PadHints())
 local lines=table.concat(showing(6149).lines,' ')
 assert(lines:find('tk.gg',1,true) and not lines:find('%d%d:%d%d') and not lines:find('Estimate expires'))
 now=now+3600;s.at=GetTime();P:DrawTools()
 assert(side.note.text==expected and b.seller.at==now)
 row.scripts.OnLeave(row);assert(side.note.text==expected)
 now=stamp+86400;frame.scripts.OnUpdate(frame,.6)
 assert(side.note.text:find('24h+ old',1,true) and side.note.text:find('01 Jan 17:15 local',1,true))
 assert(side.seller.text:find('Your top 3',1,true))
 now=stamp+36*3600;frame.scripts.OnUpdate(frame,.6)
 assert(side.info:find('expired') and not side.marketStamp and s.best[1].qty==7)
 frame.rows[1].scripts.OnEnter(frame.rows[1],true)
 lines=table.concat(showing(6149).lines,' ')
 assert(lines:find('Market report expired') and not lines:find('%d%d:%d%d') and not lines:find('sold / day'))
 assert(scans==0)""",
 'market catches up without a manual scan':"""local now=1798611299
 function time() return now end
 function date(fmt,at) if fmt=='%d %b %H:%M' and at==1798611300+36*3600 then return '01 Jan 05:15' end end
 P.marketReport={at=1798611300,house='US PvP Horde',stamp='30 Dec 06:15 UTC',units={[6149]=4380}}
 function GetCurrentRegion() return 1 end
 function UnitFactionGroup() return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id) return id==1 end}
 local t,s=openRecipes();local b=t.book
 b.items[1].output=6149;b.seller=nil;b.state.recipeRanking='sales';P:DrawTools()
 local frame=P.recipePanel
 assert(not b.seller.estimated and b.seller.boundary==now+1)
 now=now+1;frame.scripts.OnUpdate(frame,.6)
 assert(b.seller.estimated and b.seller.boundary==now+24*3600 and scans==0)
 assert(frame.rank.note.text=='Updated 30 Dec 06:15 UTC',frame.rank.note.text)
 frame.rows[1].scripts.OnEnter(frame.rows[1],true)
 assert(not table.concat(showing(6149).lines,' '):find('%d%d:%d%d'))
 now=now+36*3600;frame.scripts.OnUpdate(frame,.6)
 local lines=table.concat(showing(6149).lines,' ')
 assert(not b.seller.estimated and not lines:find('Estimate expires') and lines:find('Refresh checks prices only') and scans==0)""",
 'idle expiry cancels a held click and uses the same prices':"""local now=1798611300+36*3600-1
 function time()return now end
 P.marketReport={at=1798611300,house='US PvP Horde',stamp='30 Dec 06:15 UTC',units={[6149]=4380,[6371]=12800},confirmed={[6149]=151,[6371]=13000}}
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local t,s=openRecipes();local b=t.book
 b.items[1].output=6149;b.items[2].output=6371
 b.state.observedSales={[1]={id=6149,qty=3,at=now}}
 b.seller=nil;b.state.recipeRanking='sales';P:DrawTools()
 local frame=P.recipePanel;local side=frame.rank;local row=side.lines[1].button
 assert(s.best[1].qty==12800 and b.seller.estimated)
 local old=b.seller
 for i=1,120 do frame.scripts.OnUpdate(frame,.1) end
 assert(old==b.seller and scans==0)
 row.scripts.OnMouseDown(row,'LeftButton');assert(row.press)
 frame.rows[1].scripts.OnEnter(frame.rows[1],true)
 assert(table.concat(showing(6149).lines,' '):find('4380 sold / day'))
 now=now+1
 row.scripts.OnClick(row,'LeftButton')
 assert(b.row==1 and not b.right)
 frame.scripts.OnUpdate(frame,.5)
 assert(b.seller~=old and s.best[1].qty==3 and not b.seller.estimated and side.info:find('expired'))
 assert(scans==0 and b.row==1 and not b.right)
 local lines=table.concat(showing(6149).lines,' ')
 assert(not lines:find('sold / day') and not lines:find('classified as bought'))
 assert(lines:find('Market report expired') and lines:find('You sold 3 in 30 days'))""",
 'rolling paid units never double count or imply a sale from expired mail':"""local now=1798611400
 function time()return now end
 local t,s=openRecipes();local b=t.book
 b.items[1].output=6149
 b.state.observedSales={[1]={id=6149,qty=6,at=now-7*86400+1},[2]={id=6149,qty=4,at=now-9*86400}}
 b.state.receipts={{id=6149,kind='sold',paidMail=true,at=now-7*86400+2,qty=5,total=100,cut=5},
  {id=6149,kind='sold',paidMail=true,at=now-10*86400,qty=7,total=140,cut=7},
  {id=6149,kind='expired',at=now,qty=20,total=200,cut=10},
  {id=6149,kind='buy',at=now,qty=50,total=400,cut=0},
  {id=6149,kind='sold',at=now,qty=11,total=100,cut=5}}
 b.seller=nil;b.state.recipeRanking='mine';P:DrawTools()
 local f=P.recipePanel
 local function check(n)
  assert(b.seller.totals[6149]==12 and s.best[1].qty==12)
  local lines=table.concat(showing(6149).lines,' ')
  assert(lines:find('You sold 12 in 30 days') and lines:find(n..' in 7 days'),lines)
 end
 check(6)
 now=now+1;f.scripts.OnUpdate(f,.5);check(5)
 now=now+1;f.scripts.OnUpdate(f,.5);check(0)
 now=now+30*86400;f.scripts.OnUpdate(f,.5)
 assert(not b.seller.totals[6149] and not s.best[1] and scans==0)""",
 'report respects unverified rules and shows zero separately from unknown':"""local now=1798611400
 function time()return now end
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2,HardcoreRuleset=3}
 C_GameRules={IsGameRuleActive=function(id)if id==3 then error('unavailable') end return id==1 end}
 P.marketReport={at=now,house='US PvP Horde',stamp='Test',units={[6149]=0,[6371]=0.5}}
 assert(not P:VendorDemand(now,5))
 C_GameRules.IsGameRuleActive=function(id)return id==1 end
 assert(P:VendorDemand(now,5) and not P:VendorDemand(now,0))
 local t=openRecipes();local b=t.book
 b.items[1].output=6149;b.items[2].output=6371
 b.seller=nil;b.state.recipeRanking='sales';P:DrawTools()
 assert(not b.seller.estimated and b.seller.demand[6149]==0 and not b.seller.demand[6371])
 assert(table.concat(showing(6149).lines,' '):find('0 sold / day'))""",
 'mouse over another recipe while ingredients selected':"""local t,s=openRecipes();finish()
 local panel=P.recipePanel
 hit('PADDRIGHT');assert(t.book.right);hidden()
 local row=panel.rows[3]
 row.scripts.OnEnter(row,true);P:RefreshInputHints()
 local output=t.book.items[3].output
 local first=showing(output)
 assert(row.hoverMark:IsShown())
 for i=1,30 do
  event('GAME_PAD_ACTIVE_CHANGED',true);P:RefreshInputHints()
  assert(not P:PadHints() and P.hint2.text:find('Hover'),'idle controller stole the mouse tooltip')
  assert(showing(output)==first and t.book.row==1 and t.book.right)
  event('GAME_PAD_ACTIVE_CHANGED',false);P:RefreshInputHints()
 end
 local stick=P.frame.scripts.OnGamePadStick
 assert(stick)
 stick(P.frame,'Right',.95,0);stick(P.frame,'Left',.55,.05)
 P:RefreshInputHints();showing(output);assert(not P:PadHints())
 hit('PADDLEFT');showing(t.book.items[1].output);assert(P:PadHints() and not row.hoverMark:IsShown())
 row.scripts.OnEnter(row,false);showing(t.book.items[1].output)
 row.scripts.OnEnter(row,true);showing(output)
 stick(P.frame,'Left',0,0);stick(P.frame,'Left',0,-.9)
 assert(P:PadHints() and t.book.row==2);showing(t.book.items[2].output)
 row.scripts.OnLeave(row);showing(t.book.items[2].output)""",
 'rank hover stays on the item until a real controller action':"""local t,s=openRecipes();finish()
 local btn=P.recipePanel.rank.lines[3].button
 btn.scripts.OnEnter(btn,true);P:RefreshInputHints()
 showing(s.best[3].r.output)
 event('GAME_PAD_ACTIVE_CHANGED',true);P:RefreshInputHints()
 showing(s.best[3].r.output);assert(not P:PadHints())
 hit('PADDDOWN');showing(t.book.items[2].output)
 btn.scripts.OnLeave(btn);showing(t.book.items[2].output)""",
 'US PvP Horde demand and personal sales stay separate':"""local now=1798611300+60
 function time()return now end
 P.marketReport={at=1798611300,house='US PvP Horde',stamp='30 Dec 06:15 UTC',units={[6149]=4380,[6371]=12800},confirmed={[6149]=151,[6371]=13000}}
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local t,s=openRecipes();local b=t.book
 local first,second=b.items[1],b.items[2]
 first.output=6149;second.output=6371
 b.state.observedSales={[1]={id=6149,qty=1,at=now}}
 b.state.receipts={{id=6149,kind='sold',at=now,qty=1,total=228,cut=11,estimate=597,estimateSource='AH prices'}}
 b.seller=nil;b.state.recipeRanking='sales';P:DrawTools()
 local tip=showing(6149);local text=table.concat(tip.lines,' ')
 assert(text:find('Includes 151 classified as bought by tk.gg',1,true))
 assert(text:find('4380 sold / day') and text:find('You sold 1 in 30 days') and not text:find('30 Dec'),text)
 local side=P.recipePanel.rank
 assert(side.note.text:find('30 Dec') and side.sub.text:find('Est. units/day'))
 assert(text:find('Est. avg profit / item') and text:find('-'..expectedMoney(0,3,80),1,true) and text:find('1 of 1 units'))
 assert(side.sellers[1].amount.text=='-'..expectedMoney(0,3,80) and side.sellers[1].units.text=='1')
 assert(not side.lines[1][3].text:find('Avg'))
 assert(s.best[1].r==second and s.best[1].qty==12800)
 P:BookAction(t,'rankingMenu');hit('PADDDOWN');assert(b.dropdown.entries[b.dropdown.index].mode=='mine');hit('PAD1')
 assert(s.mode=='mine' and #s.best==1 and s.best[1].qty==1 and side.sub.text:find('30 days'))
 P:BookAction(t,'rankingMenu');hit('PADDDOWN');hit('PAD1');assert(s.mode=='roi');hit('PAD2')
 P:NoteInput(false);P:RefreshInputHints();local button=P.recipePanel.rows[2]
 button.scripts.OnEnter(button);assert(table.concat(showing(6371).lines,' '):find('12800 sold / day'))
 assert(not table.concat(showing(6371).lines,' '):find('classified as bought'))
 button.scripts.OnLeave(button)
 now=1798611300+36*3600+1;b.state.recipeRanking='sales';P:DrawTools()
 assert(#s.best==1 and s.best[1].qty==1 and not b.seller.estimated)
 button.scripts.OnEnter(button);assert(not table.concat(showing(6371).lines,' '):find('sold / day'))""",
 'no mismatched market estimates':"""function time()return 1798611400 end
 P.marketReport={at=1798611300,house='US PvP Horde',stamp='30 Dec 06:15 UTC',units={[6149]=4380,[6371]=12800},confirmed={[6149]=151,[6371]=13000}}
 function GetCurrentRegion()return 1 end
 function UnitFactionGroup()return 'Horde' end
 Enum.GameRule={PvPRuleset=1,RPRuleset=2}
 C_GameRules={IsGameRuleActive=function(id)return id==1 end}
 local t=openRecipes();local b=t.book;b.items[1].output=6149
 local function none()
  b.seller=nil;P:DrawTools();assert(not b.seller.estimated and not table.concat(showing(6149).lines,' '):find('sold / day'))
 end
 b.assumed=true;none();b.assumed=nil
 b.rate=15;none();b.rate=5;function GetCurrentRegion()return 3 end;none()
 function GetCurrentRegion()return 1 end;function UnitFactionGroup()return 'Alliance' end;none()
 function UnitFactionGroup()return 'Horde' end;C_GameRules.IsGameRuleActive=function()return true end;none()
 C_GameRules=nil;none()""",
 'browse':"""local t=openRecipes();local b=t.book
 P.db.appearance={keyboardSize=1.15};P:PlaceKeyboard();P:DrawTools()
 local tip=showing(111459);assert(tip.lines[2]=='Makes 1 per craft')
 assert(P.hint2.text:find('Left  Search AH') and not P.hint2.text:find('item info'))
 b.items[2].yieldMin=2;b.items[2].yieldMax=4
 hit('PADDDOWN');showing(b.items[2].output);assert(tip.lines[2]=='Makes 2 - 4 per craft')
 hit('PADDLEFT');hidden();assert(P.topKey=='product')
 hit('PADDRIGHT');showing(b.items[2].output);assert(b.row==2 and not b.right)
 hit('PAD1');assert(b.right);hidden();hit('PADDLEFT');showing(b.items[2].output)
 hit('PADDLEFT');hidden();hit('PAD2');showing(b.items[2].output)
 hit('PADRSHOULDER');assert(b.row>2);showing(b.items[b.row].output);P:Close();hidden()""",
 'rank':"""local t,s=openRecipes();finish()
 hit('PADDRIGHT');hit('PADDRIGHT');showing(s.best[1].r.output)
 hit('PADDDOWN');showing(s.best[2].r.output);assert(t.book.row==1)
 hit('PAD2');hidden();assert(t.book.right)
 P:NoteInput(false);P:RefreshInputHints()
 local btn=P.recipePanel.rank.lines[3].button
 btn.scripts.OnEnter(btn);showing(s.best[3].r.output);btn.scripts.OnLeave(btn);hidden()""",
 'mouse':"""local t=openRecipes()
 P:NoteInput(false);P:RefreshInputHints()
 hidden();assert(P.hint2.text:find('Hover'))
 local btn=P.recipePanel.rows[3];local id=t.book.items[3].output
 assert(not btn.info and not P.recipePanel.parts[1].scripts.OnEnter)
 btn.scripts.OnEnter(btn);showing(id);assert(t.book.row==1)
 btn.scripts.OnLeave(btn);hidden()
 btn.scripts.OnEnter(btn);btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');showing(id)
 assert(t.book.row==3 and t.book.right)
 btn.scripts.OnLeave(btn);hidden()
 P:NoteInput(true);P:RefreshInputHints();hidden()
 hit('PADDLEFT');showing(id)""",
 'mixed input':"""local t=openRecipes()
 local row=P.recipePanel.rows[3]
 row.scripts.OnEnter(row,false);showing(111459)
 hit('PADDDOWN');showing(t.book.items[2].output)
 row.scripts.OnEnter(row,true);showing(t.book.items[3].output)
 assert(not P:PadHints() and t.book.row==2)
 hit('PADDUP');showing(111459);row.scripts.OnLeave(row);showing(111459)
 hit('PADDUP');hidden();assert(P.topKey=='category')""",
 'uncached':"""
 local count=0
 function C_Item.IsItemDataCachedByID(id) return false end
 function C_Item.RequestLoadItemDataByID(id) count=count+1 end
 local t=openRecipes();P:DrawTools();assert(count==1 and showing(nil).lines[2]:find('Loading'))
 hit('PADDDOWN');assert(count==2)
 local function loaded(id,ok)
  local o=P.openBindingOwner;o.scripts.OnEvent(o,'ITEM_DATA_LOAD_RESULT',id,ok)
 end
 loaded(111459,true);showing(nil);assert(count==2)
 local id=t.book.items[2].output;loaded(id,true);showing(id)
 hit('PADDUP');loaded(111459,false);assert(showing(nil).lines[2]:find('unavailable'))
 P:DrawTools();assert(count==3);hit('PADDDOWN');hit('PADDLEFT');loaded(id,true);hidden()""",
 'no output':"""local t=openRecipes()
 t.book.items[2].output=nil;P:DrawTools()
 showing(111459);hit('PADDDOWN');hidden()
 assert(not P.topKey)""",
 'fallback':"""
 F.SetItemByID=nil
 function F:SetHyperlink(link) assert(link=='item:111459');self.itemID=111459 end
 local t=openRecipes();showing(111459)
 function F:SetHyperlink(link) error('unavailable') end
 hit('PADDDOWN');hidden();assert(not P.topKey and t.book.row==2)""",
 'recycled mouse row':"""local t=openRecipes()
 P.db.appearance={keyboardSize=1.15};P:PlaceKeyboard();P:DrawTools()
 local row=P.recipePanel.rows[1]
 row.scripts.OnEnter(row,true);showing(111459)
 t.book.row=6;P:LoadBookSelection(t)
 assert(row.pos==6);showing(t.book.items[6].output)
 row.scripts.OnHide(row);hidden()""",
 'late mouse data':"""local t=openRecipes()
 local row=P.recipePanel.rows[3]
 function C_Item.IsItemDataCachedByID(id) return false end
 function C_Item.RequestLoadItemDataByID(id) end
 row.scripts.OnEnter(row,true);showing(nil)
 row.scripts.OnLeave(row);hidden()
 local o=P.openBindingOwner;o.scripts.OnEvent(o,'ITEM_DATA_LOAD_RESULT',t.book.items[3].output,true)
 hidden();assert(t.book.row==1)""",
 'compact rank':"""function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 1080 end
 local t,s=openRecipes();finish()
 hit('PADDRIGHT');hit('PADDRIGHT');showing(s.best[1].r.output)
 hit('PADDDOWN');showing(s.best[2].r.output);hit('PAD1');hidden()""",
 'compact':"""function P.frame:GetLeft()return 25 end
 function UIParent:GetWidth()return 1080 end
 local t=openRecipes();assert(showing(111459).point[3]=='CENTER')
 hit('PADFORWARD');hidden()""",
}
for name,case in cases.items():
 script=setup+case+'\nassert(#queries==0 and not selected and buys==0 and quotes==0 and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try: exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed preview',name)
  raise
print('PASS',len(cases),'finished item scenarios')
