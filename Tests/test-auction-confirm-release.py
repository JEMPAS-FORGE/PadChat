"""Check only Lua decisions and mocked edit-box writes. Never execute a macro."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
loader=src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
fixture="""
local key,scenario,route=...
P:InitDB()
local o=P.openBindingOwner
local function fire(...)o.scripts.OnEvent(o,...)end
fire('ADDON_LOADED','PadChat');fire('PLAYER_LOGIN')
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled()return self.enabled end
local function yes()return true end
local function no()return false end
local function field()
 local b=CreateFrame('EditBox')
 b.IsVisible=yes;b.IsEnabled=yes;b.IsObjectType=yes;b.IsProtected=no
 b.IsPassword=no;b.IsNumeric=no;b.IsMultiLine=no
 function b:GetMaxBytes()return 0 end
 function b:GetMaxLetters()return 0 end
 return b
end
local box=field()
local ah={IsVisible=yes,SearchBar={SearchBox=box},BrowseResultsFrame={IsVisible=yes}}
local function fail()error('unexpected operation')end
local emotes=0
C_AuctionHouse={SendBrowseQuery=fail,PostItem=fail,StartCommoditiesPurchase=fail}
C_ChatInfo={SendChatMessage=fail,PerformEmote=function()emotes=emotes+1;return false end}
C_BattleNet={SendWhisper=fail}
P:RememberVoiceChannel('SAY')
if route=='bnet' then
 function C_BattleNet.GetAccountInfoByID(id)return {bnetAccountID=id,battleTag='Example#1234',gameAccountInfo={isOnline=true}} end
 P:RememberBNetRecipient(31)
 P:RememberVoiceChannel('REPLY',31,'BN_WHISPER')
 assert(P:VoiceDestination()=='/bnw 31.1')
end
local draft=route=='emote' and '/lol' or 'kept'
P:Open();P:SetText(draft);P.model.row=5;P.model.col=5;P:Refresh();P:Close()
local s=P.sendButton
local secure=0
function s:SetScale(scale)secure=secure+1 end
local hide=s.Hide
function s:Hide(...)secure=secure+1;return hide(self,...) end
AuctionHouseFrame=ah;fire('AUCTION_HOUSE_SHOW')
P:Open(box,true);assert(P.open and P.searchField)
if scenario=='tools' then
 P:Act('suggest')
 assert(P.tool)
 P:Refresh()
end
local held=scenario~='fresh' and scenario~='mouse' and scenario~='capture' and scenario~='test' and scenario~='tools'
local device=1
local dual=scenario=='both' or scenario=='stagger'
local other=key=='PAD1' and 'PADFORWARD' or 'PAD1'
local extra=dual
local function down(k)return held and k==key or extra and k==other end
if scenario~='fallback' then
 C_GamePad={GetActiveDeviceID=function()return device end,
  GetDeviceMappedState=function()return {buttons={down('PAD1'),down('PADFORWARD')}} end,
  ButtonBindingToIndex=function(k) if k=='PAD1' then return 0 elseif k=='PADFORWARD' then return 1 end end}
else
 function IsKeyDown(k)return down(k) end
end
local input=P.browseInput
if input and held then input.scripts.OnGamePadButtonDown(input,key) end
if input and dual then input.scripts.OnGamePadButtonDown(input,other) end
AuctionHouseFrame=nil;fire('AUCTION_HOUSE_CLOSED');clock=clock+1
assert(not P.open and P:GetText()==draft and not box.text)
if scenario=='tools' then return secure==0,secure end
local function tick(dt)
 clock=clock+dt
 if P.open then P.frame.scripts.OnUpdate(P.frame,dt) end
end
local target
if route=='apply' then
 target=field();BagItemSearchBox=target;P:Open(target)
 assert(P.searchField and P.searchField.box==target)
 P:SetText('ore')
 P.model.row=5;P.model.col=5;P:Refresh()
else
 if scenario=='capture' or scenario=='test' then
  P:ShowOptions()
  if scenario=='capture' then P:BeginVoiceCapture() else P:TestControllerButtons() end
 end
 P:Open()
 if not P.open then return scenario=='capture' or scenario=='test',0 end
 assert(not P.searchField and P:GetText()==draft)
 P.model.row=5;P.model.col=5;P:Refresh()
end
local function dispatch(mouse)
 local binding=assert(bindings[key])
 local b=assert(widgets[binding.name])
 if mouse then
  if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,'LeftButton') end
  if b.scripts.OnMouseUp then b.scripts.OnMouseUp(b,'LeftButton') end
 end
 if b==s then
  s.scripts.PreClick(s,'LeftButton',false)
  return (s.attrs.macrotext or '')~='' or P.bnKeyboardSend~=nil or emotes>0
 elseif b==P.applySearchButton or b==P.buttons.PAD1 then
  b.scripts.OnClick(b,'LeftButton',false)
  return target and target.text=='ore' or false
 else error('unexpected binding') end
end
if scenario=='long' then tick(.5);tick(.6) end
if scenario=='device' then device=2;fire('GAME_PAD_ACTIVE_CHANGED',false);fire('GAME_PAD_ACTIVE_CHANGED',true) end
held=false
if scenario=='both' then extra=false end
if scenario=='sameFrame' then tick(.033) end
if scenario=='missed' then tick(.04);tick(.18) end
local actual=dispatch(scenario=='mouse')
local expect=scenario=='fresh' or scenario=='mouse' or scenario=='missed'
if actual~=expect then return false,actual and 1 or -1 end
if dual then
 if scenario=='stagger' then tick(.17);extra=false end
 key,other=other,key
 if dispatch(false) then return false,3 end
 tick(.04);tick(.15)
end
if not expect and scenario~='capture' and scenario~='test' then
 if not P.open or target and target.text or not target and P:GetText()~=draft then return false,2 end
 tick(.08);held=true;tick(.08);held=false
 if not dispatch(false) then return false,-2 end
end
assert(#sent==0 and reloads==0)
return true,0
"""
def sweep(public=False):
 result={}
 for route in ('chat','emote','bnet','apply'):
  for key in ('PADFORWARD','PAD1'):
   for case in ('held','long','sameFrame','device','missed','fallback','fresh','mouse','capture','test','tools','both','stagger'):
    if case in ('test','capture','tools') and (route!='chat' or key!='PADFORWARD'):continue
    if case=='tools' and public:continue
    if route=='apply' and case=='mouse':continue
    env={'__file__':str(src)}
    exec(compile(loader,str(src),'exec'),env)
    ok,value=env['l'].execute(fixture,key,case,route)
    result['/'.join([route,key,case])]=0 if ok else value or 99
 return result
# Verify
data=sweep()
bad={k:v for k,v in data.items() if v}
assert not bad,bad
print('PASS',len(data),'cross-window controller releases, mouse and capture checks')
