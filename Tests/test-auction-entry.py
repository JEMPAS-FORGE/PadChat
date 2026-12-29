"""Check held input crossing from existing chat, bag and settings to Auction House."""
from pathlib import Path
test=Path(__file__).with_name('test-auction-panel-edges.py')
prefix=test.read_text().split("if scenario=='alreadyPrompt'")[0]
fixture=prefix.split('fixture="""')[1]+"""
local route,edge=string.match(scenario,'^(%a+)%-(%a+)$')
shown=false
if route=='options' then
 P:ShowOptions();assert(P.optionsFrame:IsShown())
 P.pendingAppearance.size=24
 assert(P:UXDirty())
elseif route=='chat' then
 P:Open();P:SetText('retained');P.model.row=5;P.model.col=5;P:Refresh()
 assert(P.open and not P.searchField and bindings.PADFORWARD)
elseif route=='bag' then
 local bag=CreateFrame('EditBox')
 bag.IsVisible=yes;bag.IsEnabled=yes;bag.IsObjectType=yes;bag.IsProtected=no;bag.IsPassword=no
 bag.IsNumeric=no;bag.IsMultiLine=no;bag.GetMaxBytes=box.GetMaxBytes;bag.GetMaxLetters=box.GetMaxLetters
 BagItemSearchBox=bag
 if edge=='blur' or edge=='blurcycle' then
  focus=bag
  local called=false
  function bag:ClearFocus()
   called=true;focus=nil;open()
   if edge=='blurcycle' then closed();AuctionHouseFrame=nil;clock=clock+1 end
  end
  P:Open(bag)
  assert(called and not P.open and not P.searchField and not P.browseKeys)
  return stat
 end
 P:Open(bag);assert(P.searchField);P:SetText('ore')
end
stat.secure=0
wrap(_G,'SetOverrideBindingClick','set');wrap(_G,'SetOverrideBinding','set');wrap(_G,'ClearOverrideBindings','clear')
local mgr={isUIFocused=true,focusedFrame=house}
GamepadMode={FrameControlsManager=mgr}
SmartNavigation={activeInfo={frame=house},bindingActive=true}
local key=route=='options' and 'PADDRIGHT' or 'PADFORWARD'
local before=bindings[key]
if edge=='reactive' or edge=='roundtrip' then
 local close=P.Close
 function P:Close(...)
  self.Close=close;close(self,...);open()
  if edge=='roundtrip' then closed();AuctionHouseFrame=nil;clock=clock+1 end
 end
elseif edge~='ordinary' then
 shown=true;AuctionHouseFrame=house
 if edge~='visible' then open() end
 if edge=='mouse' then fire('GAME_PAD_ACTIVE_CHANGED',false);fire('GAME_PAD_ACTIVE_CHANGED',true) end
 if edge=='popup' then StaticPopup1={IsVisible=yes} end
 if edge=='closing' or edge=='reopen' then closed() end
 if edge=='reopen' then open() end
 if edge=='hidden' then shown=false end
end
stat.stillBound=before and bindings[key] and bindings[key].name==before.name or false
stat.pressOpen=P.open or false
stat.actions=0
local send=P.sendButton
local orig=P.UXAction
function P:UXAction(...)stat.actions=stat.actions+1;return orig(self,...)end
if stat.stillBound and route~='idle' then
 local b=widgets[before.name]
 if route=='options' then
  b.scripts.OnClick(b,'LeftButton',false)
 elseif b==send then
  send.scripts.PreClick(send,'LeftButton',false)
  if (send.attrs.macrotext or '')~='' then stat.actions=1 end
 elseif b==P.applySearchButton then
  b.scripts.OnClick(b,'LeftButton',false)
  if BagItemSearchBox.text=='ore' then stat.actions=1 end
 else error('Unexpected binding') end
end
if edge~='ordinary' and edge~='visible' then
 if route=='chat' then assert(not P.open and P:GetText()=='retained') end
 if route=='options' then
  assert(not P.optionsFrame:IsShown() and P.pendingAppearance.size==24 and P:UXDirty())
  assert(not P.optionBindingsActive and not P.settingsPress)
 end
end
local writes=stat.set
if edge=='shown' then
 if route=='options' then
  P:ShowOptions()
  assert(P.settingsPress and P:UXDirty() and P.pendingAppearance.size==24)
  local count=stat.actions
  widgets[before.name].scripts.OnClick(nil,'LeftButton',false)
  assert(stat.actions==count)
  local f=P.optionsFrame
  f.scripts.OnGamePadButtonDown(f,'PADDRIGHT');f.scripts.OnGamePadButtonUp(f,'PADDRIGHT')
  assert(stat.actions==count+1)
  stat.actions=count
 elseif route=='chat' then
  if not recovered then
   P:Open()
   assert(P.open and P:GetText()=='retained')
   send.scripts.PreClick(send,'LeftButton',false)
   assert((send.attrs.macrotext or '')~='')
   closed()
   assert(not P.open and P:GetText()=='retained')
  end
  mgr.isUIFocused=false;mgr.focusedFrame=nil;SmartNavigation.bindingActive=false;SmartNavigation.activeInfo=nil
  if recovered then closed() end
  AuctionHouseFrame=nil;clock=clock+1
  P:Open();assert(P.open and P:GetText()=='retained')
  send.scripts.PreClick(send,'LeftButton',false)
  assert((send.attrs.macrotext or '')~='')
 end
end
stat.set=writes
assert(#sent==0 and calls==0 and reloads==0)
return stat
"""
def run(dst):
 src=dst/'Tests/test-options-experience.py'
 loader=src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
 rows={}
 for r in (False,True):
  for route in ('idle','chat','options','bag'):
   for e in ('ordinary','visible','shown','mouse','popup','hidden','closing','reopen','reactive','roundtrip','blur','blurcycle'):
    if e in ('reactive','roundtrip','blur','blurcycle') and route!='bag':continue
    env={'__file__':str(src)}
    exec(compile(loader,str(src),'exec'),env)
    rows['/'.join(['recovery' if r else 'clean',route,e])]=dict(env['l'].execute(fixture,r,route+'-'+e))
 return rows

data=run(test.parents[1])
for name,row in data.items():
 profile,route,edge=name.split('/')
 assert row['actions']==int(edge=='ordinary' and route!='idle'),(name,row)
 assert row['set']==0,(name,row)
 if edge not in ('ordinary','visible','reactive','roundtrip','blur','blurcycle') and route!='idle':assert not row['stillBound'],(name,row)
print('PASS',len(data),'preexisting chat, bag and options on auction entry')
