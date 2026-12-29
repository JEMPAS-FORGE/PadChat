"""Count secure-widget operations while editing. Replay settings and native focus edges in TOC order."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
loader=src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
fixture="""
local recovered,scenario=...
P:InitDB()
local o=P.openBindingOwner
local function fire(...) o.scripts.OnEvent(o,...) end
if recovered then P.db.controllerBlockSeen=true end
fire('ADDON_LOADED','PadChat');fire('PLAYER_LOGIN')
local mt=getmetatable(P.frame)
local available=true
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled and available end
P:Open();P:SetText('keep draft');P:Close()
local shown=true
local function visible()return shown end
local function no()return false end
local function yes()return true end
local box=CreateFrame('EditBox')
box.IsVisible=visible;box.IsEnabled=yes;box.IsObjectType=yes;box.IsProtected=no
box.IsPassword=no;box.IsNumeric=no;box.IsMultiLine=no
function box:GetMaxBytes() return 0 end
function box:GetMaxLetters() return 0 end
local calls=0
local function forbidden() calls=calls+1;error('unexpected outbound operation') end
local house={IsVisible=visible,IsShown=visible,SearchBar={SearchBox=box,StartSearch=forbidden},BrowseResultsFrame={IsVisible=visible}}
local other={IsVisible=yes}
function box:GetParent() return house end
C_AuctionHouse={SendBrowseQuery=forbidden,PostItem=forbidden,StartCommoditiesPurchase=forbidden}
local stat={set=0,clear=0,secure=0,actions=0,problem=0}
local function wrap(t,key,field)
 local old=t[key]
 t[key]=function(...)
  stat[field]=stat[field]+1
  return old(...)
 end
end
for _,method in ipairs({'SetPoint','ClearAllPoints','SetSize','Hide','Show','SetAttribute'}) do
 wrap(P.sendButton,method,'secure')
end
local function open()
 shown=true;AuctionHouseFrame=house;fire('AUCTION_HOUSE_SHOW')
end
local function tick()clock=clock+.05;o.scripts.OnUpdate(o,.05) end
local function closed()shown=false;fire('AUCTION_HOUSE_CLOSED')end
local function check(v)if not v then stat.problem=stat.problem+1 end end
if scenario=='alreadyPrompt' then P:ShowReloadPrompt() end
open()
wrap(_G,'RegisterStateDriver','driver')
stat.driver=0
wrap(_G,'SetOverrideBindingClick','set');wrap(_G,'SetOverrideBinding','set');wrap(_G,'ClearOverrideBindings','clear')
local function press(f,k,down)
 local fn=f.scripts[down and 'OnGamePadButtonDown' or 'OnGamePadButtonUp']
 if fn then fn(f,k) end
end
local function tap(f,k)press(f,k,true);press(f,k,false) end
if scenario:match('^mouse') then
 P:Open(box,true)
 assert(P.searchField and P.searchField.box==box)
 P:SetText('ore')
 local key=P.keys[5][5]
 local function down() if key.scripts.OnMouseDown then key.scripts.OnMouseDown(key,'LeftButton') end end
 local function click() key.scripts.OnClick(key,'LeftButton') end
 down()
 if scenario=='mouseReopen' then closed();open();P:Open(box,true);P:SetText('herb')
 elseif scenario=='mouseEdit' then P:SetText('herb')
 elseif scenario=='mouseDevice' then fire('GAME_PAD_ACTIVE_CHANGED',true)
 elseif scenario=='mouseFirst' then fire('GAME_PAD_ACTIVE_CHANGED',false)
 elseif scenario=='mouseTrade' then fire('TRADE_SHOW');fire('TRADE_CLOSED') end
 click()
 if scenario=='mouseFirst' or scenario=='mouseStable' then
  check(not P.open and box.text=='ore')
 elseif scenario=='mouseTrade' then
  -- Release input immediately. Only a new shortcut can restore the draft.
  check(not P.open and not P.browseKeys and not box.text and P:GetText()=='keep draft')
  P:Open(box,true)
  check(P.open and not box.text and P:GetText()=='ore')
  down();click();check(not P.open and box.text=='ore')
 else
  check(P.open and not box.text)
  if P.open then
   local draft=P:GetText();down();click();check(not P.open and box.text==draft)
  end
 end
elseif scenario=='editor' or scenario=='reopen' or scenario=='title' then
 P:Open(box,true)
 assert(P.searchField and P.searchField.box==box)
 local panel=P.browseInput
 if scenario=='editor' then
  for i=1,8 do P:Refresh() end
  P:SetText('ore')
  shown=false;closed()
  check(not P.open and P:GetText()=='keep draft' and not box.text)
 elseif scenario=='reopen' then
  P:SetText('old');press(panel,'PADFORWARD',true)
  closed();open();P:Open(box,true);P:SetText('new')
  press(panel,'PADFORWARD',false)
  check(not box.text and P.open and P:GetText()=='new')
  tap(panel,'PADFORWARD')
  check(box.text=='new' and not P.open and P:GetText()=='keep draft')
 else
  P.topKey='options';tap(panel,'PAD1')
  check(P.optionsFrame and P.optionsFrame:IsShown() and P.settingsPress and not P.open and P:GetText()=='keep draft')
 end
elseif scenario=='alreadyPrompt' then
 local f=P.reloadPrompt
 f.confirm.scripts.PreClick(f.confirm,'LeftButton')
 check(f.confirm.attrs.macrotext1=='')
elseif scenario=='reload' then
 P:ShowReloadPrompt()
 check(not P.reloadPrompt or not P.reloadPrompt:IsShown())
elseif scenario=='unavailable' then
 available=false;P:ShowOptions()
 check(not P.optionsFrame or not P.optionsFrame:IsShown())
else
 local mgr={focusedFrame=house,isUIFocused=true}
 GamepadMode={FrameControlsManager=mgr}
 SmartNavigation={activeInfo={frame=house},bindingActive=true}
 P:ShowOptions()
 local f=P.optionsFrame
 check(f and f:IsShown() and P.settingsPress and f.enabled)
 local orig=P.UXAction
 function P:UXAction(...) stat.actions=stat.actions+1;return orig(self,...) end
 press(f,'PADDRIGHT',true)
 if scenario=='hide' then shown=false
 elseif scenario=='popup' then StaticPopup1={IsVisible=yes}
 elseif scenario=='event' then closed();open()
 elseif scenario=='device' then fire('GAME_PAD_ACTIVE_CHANGED',false);fire('GAME_PAD_ACTIVE_CHANGED',true)
 elseif scenario=='other' then mgr.focusedFrame=other;SmartNavigation.activeInfo.frame=other
 elseif scenario=='navFirst' then SmartNavigation.activeInfo.frame=other
 elseif scenario=='dirty' then
  P:StageControllerPair('voice','LTRIGGER','RSTICK')
  closed();mgr.focusedFrame=other;SmartNavigation.activeInfo.frame=other;clock=clock+.5
  f:Hide();check(f:IsShown() and P.uxModal and P.settingsPress and P:UXDirty())
 elseif scenario=='save' then
  local old=P.UXSave
  function P:UXSave(...) stat.problem=stat.problem+1;return false end
  P:UXSaveReload()
  check(not P.reloadPrompt and not P.uxModal)
 end
 press(f,'PADDRIGHT',false)
 if scenario=='stable' or scenario=='save' then check(stat.actions==1)
 else check(stat.actions==0) end
 if scenario=='stable' then
  tap(f,'PAD1');check(P.uxPage=='Voice')
  tap(f,'PAD2');check(not f:IsShown() and not f.enabled)
  -- Once WoW has returned control, the first ordinary open must still
  -- create its owner and clean up all temporary bindings on close.
  closed();mgr.isUIFocused=false;mgr.focusedFrame=nil;SmartNavigation.bindingActive=false
  clock=clock+1
  local auctionCounts={}
  for name,n in pairs(stat) do auctionCounts[name]=n end
  P:ShowOptions()
  assert(f:IsShown() and not f.enabled and not P.settingsPress and P.optionBindingsActive)
  assert(P.optionOwner and bindings.PAD1.owner==P.optionOwner and bindings.ESCAPE.owner==P.optionOwner)
  P.optionActions.PAD2.scripts.OnClick()
  assert(not f:IsShown() and not bindings.PAD1 and not bindings.ESCAPE)
  P:Open();assert(P:GetText()=='keep draft' and P.sendButton:IsShown())
  P:Close();assert(not P.sendButton:IsShown() and not bindings.PADFORWARD)
  assert(#sent==0 and calls==0 and reloads==0)
  return auctionCounts
 end
end
assert(#sent==0 and calls==0 and reloads==0)
return stat
"""
def exercise():
 result={}
 for recovery in (False,True):
  for case in ('editor','reopen','title','alreadyPrompt','reload','unavailable','stable','save','hide','popup','event','device','other','navFirst','dirty',
               'mouseReopen','mouseEdit','mouseDevice','mouseFirst','mouseTrade','mouseStable'):
   env={'__file__':str(src)}
   exec(compile(loader,str(src),'exec'),env)
   values=dict(env['l'].execute(fixture,recovery,case))
   result[('recovery/' if recovery else 'clean/')+case]=values
 return result
# Check
data=exercise()
fail={name:s for name,s in data.items() if s['set'] or s['clear'] or s['secure'] or s['driver'] or s['problem']}
assert not fail,fail
print('PASS',len(data),'private auction settings, stale edge, transfer and secure-widget checks')
