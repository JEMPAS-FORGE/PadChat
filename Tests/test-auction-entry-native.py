"""Full TOC, pinned Forever controller manager and observed release-only actions. No game I/O."""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parents[1]
test=root/'Tests/test-options-experience.py'
loader=test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
pins=(root/'Tests/test-forever-navigation.py').read_text().split('def load(name):')[1].split("stage('cases')")[0]
cache=root/'API'
loadnav='def load(name):'+pins
setup="""
P:InitDB()
function event(...)local o=P.openBindingOwner;o.scripts.OnEvent(o,...)end
if ... then P.db.controllerBlockSeen=true end
event('ADDON_LOADED','PadChat');event('PLAYER_LOGIN')
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled()return self.enabled end
local function fail()error('unexpected outbound operation')end
SendChatMessage=fail
C_ChatInfo={SendChatMessage=fail}
C_BattleNet={SendWhisper=fail}
C_AuctionHouse={SendBrowseQuery=fail,PostItem=fail,StartCommoditiesPurchase=fail}
function native(text)
 local b=CreateFrame('EditBox');b:SetText(text)
 b.HookScript=function()end
 b.IsEnabled=function()return true end
 b.IsProtected=function()return false end
 b.IsPassword=b.IsProtected;b.IsNumeric=b.IsProtected;b.IsMultiLine=b.IsProtected
 b.GetMaxBytes=function()return 0 end;b.GetMaxLetters=b.GetMaxBytes
 return b
end
Search=native('')
AH={SearchBar={SearchBox=Search,StartSearch=fail},BrowseResultsFrame={IsVisible=function()return true end}}
function visitAuction(e)event('AUCTION_HOUSE_'..e)end
P:RememberVoiceChannel('SAY')
"""
runner="""
local recovered,mode,order,trial=...
P.nativeIsolation=recovered
AH.hidden=true;AuctionHouseFrame=nil
local s={writes=0,clears=0,nested=0,listener=0,late=0,dead=0,retained=0,setup=0,targets=0}
local depth=0
local watch=false
local function trace(fn,which)
 return function(owner,...)
  if watch and owner~=UIParent then
   s[which]=s[which]+1
   if depth>0 then s.nested=s.nested+1 end
   if stack.currentCoreBindingActive~=stack:IsOnlyCoreBindingSetActive() then s.listener=s.listener+1 end
  end
  return fn(owner,...)
 end
end
SetOverrideBinding=trace(SetOverrideBinding,'writes')
SetOverrideBindingClick=trace(SetOverrideBindingClick,'writes')
ClearOverrideBindings=trace(ClearOverrideBindings,'clears')
local function nativeCall(fn,...)
 depth=depth+1;fn(...);depth=depth-1
end
local function open()
 AuctionHouseFrame=AH;AH.hidden=false
 if order=='early' then visitAuction('SHOW') end
 nativeCall(mgr.FrameShown,mgr,AH)
 if order~='early' then visitAuction('SHOW') end
 nativeCall(click,Search)
 assert(mgr.focusedFrame==AH and nav.bindingActive)
end
local function leave()
 AH.hidden=true
 if order=='early' then visitAuction('CLOSED') end
 nativeCall(mgr.FrameHidden,mgr,AH)
 if order~='early' then visitAuction('CLOSED') end
 AuctionHouseFrame=nil
 for j=1,10 do tick() end
 assert(stack.currentCoreBindingActive and not mgr.isUIFocused and not nav.bindingActive)
end
local chat=mode=='chat'
local title=mode=='voice' or mode=='capture' or mode=='hints' or mode=='test'
local options=mode=='settings' or title
if chat then
 P:Open();P:SetText('retained');P.model.row=5;P.model.col=5;P:Refresh()
 assert(P.open and not P.searchField)
elseif options then
 P.db.voiceGuideStep=2
 if title then P:ShowVoiceOptions() else P:ShowOptions() end
 assert(P.optionsFrame:IsShown())
 P.pendingAppearance.size=24
 if mode=='capture' then P:BeginVoiceCapture();assert(P.voiceCapture) end
 if mode=='hints' then
  P:BeginVoiceWords();P.voiceWordsBox:SetText('Sungrass, ore')
  assert(P.voiceWordsEditing and focus==P.voiceWordsBox)
 end
 if mode=='test' then P:TestControllerButtons();assert(P.testingButtons) end
end
local act=0
local old=P.UXAction
function P:UXAction(...)act=act+1;return old(self,...)end
watch=true;open()
if order=='duplicate' then visitAuction('SHOW') end
event('GAME_PAD_ACTIVE_CHANGED',false)
nativeCall(click,Search)
event('GAME_PAD_ACTIVE_CHANGED',true)
if chat then
 if P.open and P.sendButton:IsShown() then
  P.sendButton.scripts.PreClick(P.sendButton,'LeftButton',false)
  if (P.sendButton.attrs.macrotext or '')~='' then s.late=s.late+1 end
 end
 if P:GetText()~='retained' then s.dead=s.dead+1 end
elseif options then
 if P.optionsFrame:IsShown() then
  P.optionActions.PADDRIGHT.scripts.OnClick(nil,'LeftButton',false)
  s.late=act
 end
 if P.voiceCapture or P.testingButtons or P.voiceWordsEditing then s.setup=1 end
 if not P.pendingAppearance or P.pendingAppearance.size~=24 or P.db.voiceGuideStep~=2 then s.dead=s.dead+1 end
elseif mode=='search' then
 P:Open(Search,true)
 assert(P.open and P.searchField)
 P:SetText('ore')
 if trial then
  assert(P.browseKeys)
  local f=P.browseInput
  f.scripts.OnGamePadButtonDown(f,'PADFORWARD')
  visitAuction('SHOW')
  f.scripts.OnGamePadButtonUp(f,'PADFORWARD')
  assert(not P.open and Search.text=='')
  P:Open(Search,true);P:SetText('ore')
 end
 P:ApplySearchField()
 assert(not P.open and Search.text=='ore')
end
if P.open or P.optionsFrame and P.optionsFrame:IsShown() then s.retained=1 end
leave()
if order=='duplicate' then visitAuction('CLOSED') end
s.targets=targetCalls
watch=false
if trial then
 assert(not P.open and not P.voiceCapture and not P.optionBindingsActive)
 if options then
  if title then P:ShowVoiceOptions() else P:ShowOptions() end
  assert(P.optionsFrame:IsShown() and P.pendingAppearance.size==24 and P:UXDirty())
  local n=act
  if P.settingsPress then
   local f=P.optionsFrame
   f.scripts.OnGamePadButtonDown(f,'PADDRIGHT')
   f.scripts.OnGamePadButtonUp(f,'PADDRIGHT')
  else P.optionActions.PADDRIGHT.scripts.OnClick() end
  assert(act==n+1)
  if mode=='hints' then
   assert(not P.voiceWordsEditing and not focus)
   assert(P.pendingVoice.vocabulary~='Sungrass, ore' and P.db.voiceOptions.vocabulary~='Sungrass, ore')
   P:BeginVoiceWords()
   assert(P.voiceWordsBox:GetText()=='Sungrass, ore','lost interrupted words')
   P:EndVoiceWords(false);P:BeginVoiceWords()
   assert(P.voiceWordsBox:GetText()~='Sungrass, ore','cancel did not clear old words')
  end
  if mode=='test' then assert(not P.testingButtons and not P.uxModalFrame.scripts.OnUpdate) end
 elseif chat then
  if order=='duplicate' and recovered then
   P:Open();assert(not P.open and P:GetText()=='retained')
   for j=1,8 do tick() end
  end
  P:Open();assert(P.open and P:GetText()=='retained')
  P.sendButton.scripts.PreClick(P.sendButton,'LeftButton',false)
  assert((P.sendButton.attrs.macrotext or '')~='')
 end
end
assert(#sent==0 and reloads==0)
return s
"""
def run(trial=True):
 results={}
 for recovery in (False,True):
  for mode in globals().get('subset',('idle','chat','settings','voice','capture','search','test','hints')):
   for order in ('early','late','duplicate'):
    key='/'.join(['recovered' if recovery else 'clean',mode,order])
    env={'__file__':str(test)}
    exec(compile(loader,str(test),'exec'),env)
    lua=env['l']
    lua.execute(setup,recovery)
    manifest=json.loads((cache/'nav-pins.json').read_bytes())
    assert manifest['source']=='2b3f09328bec9bc7ccc08aa3a15090d0307d86ac'
    env.update(lua=lua,cache=cache,hashlib=hashlib,pins=manifest)
    try:
     exec(loadnav,env)
     results[key]=dict(lua.execute(runner,recovery,mode,order,trial))
    except Exception:
     print('Failure',key)
     raise
 return results
# Check
data=run()
for k,v in data.items():
 assert v['targets']==2 and v['clears']<=1 and not any(v[t] for t in ('writes','nested','listener','late','dead','retained','setup')),(k,v)
print('PASS',len(data),'pinned controller entry cases including setup and retained drafts')
