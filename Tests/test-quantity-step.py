"""Offline controller edges and D-pad ownership with the pinned AH mixins."""
from pathlib import Path
import runpy,urllib.parse,zlib
t=Path(__file__).resolve().parent
lua=runpy.run_path(str(t/'test-quantity.py'))['lua']
lua.execute("""
P:Close();focus=nil;combat=false;C_GamePad=nil
local original=display.QuantityInput.InputBox
b=original;b:SetNumber(1);display.oldQuantitySelected=nil
AuctionHouseFrame={CommoditiesBuyFrame={BuyDisplay=display},TriggerEvent=function(_,event,n)
 assert(event=='quantity');events=events+1;display:OnQuantitySelectionChanged(n) end}
display:OnLoad();display.resultsLoaded=true;events=0
local manager={isUIFocused=true}
GamepadMode={FrameControlsManager=manager,PopupHandler={visiblePopups={}}}
local nav={bindingActive=true}
SmartNavigation=nav
function nav:GetCurrentButton() return self.currentButton end
function nav:IsCursorHidden() return self.hidden end
local other={}
local held={}
function IsKeyDown(k) return held[k] end
local user={}
function GetBindingAction(key,over)
 if over and user[key] then return user[key] end
 if over and bindings[key] then return 'CLICK '..bindings[key].name..':LeftButton' end
 if over then return 'CLICK InputFunctionBindingButton_'..key..':LeftButton' end
 return ''
end
local o=P.openBindingOwner
function frame(dt) clock=clock+(dt or .02);o.scripts.OnUpdate(o,dt or .02) end
function event(e) o.scripts.OnEvent(o,e) end
local function edge(k,down)
 held[k]=down
 local button=widgets[assert(bindings[k],k).name]
 button.scripts.OnClick(button,'LeftButton',down)
end
function tap(k) edge(k,false) end
function cross() tap('PAD1') end
local function clear() assert(not bindings.PADDUP and not bindings.PADDDOWN and not bindings.PAD2) end
nav.currentButton=other;frame();assert(not bindings.PAD1);clear()
nav.currentButton=b
manager.isUIFocused=false;frame();assert(not bindings.PAD1)
manager.isUIFocused=true;nav.hidden=true;frame();assert(not bindings.PAD1);nav.hidden=false
user.PAD1='CLICK OtherAddon:LeftButton';frame();assert(not bindings.PAD1);user.PAD1=nil
user.PADDDOWN='CLICK OtherAddon:LeftButton';frame();assert(not bindings.PAD1);user.PADDDOWN=nil
frame();clear();assert(bindings.PAD1.name=='PadChatNumberPAD1')
user.PADDUP='CLICK OtherAddon:LeftButton';cross();clear();user.PADDUP=nil
cross();assert(P:AdjustingNumber()==b and bindings.PADDUP and not P.open)
edge('PADDUP',true);assert(b.text=='2' and events==1 and display.TotalPrice.amount==70)
frame(.2);assert(b.text=='2')
frame(.27);assert(b.text=='3' and events==2 and display.TotalPrice.amount==110)
frame(.13);assert(b.text=='4' and events==3)
edge('PADDUP',false);frame(.2);assert(b.text=='4' and events==3)
tap('PADDDOWN');assert(b.text=='3' and events==4)
cross();clear();assert(events==4 and not P:AdjustingNumber())
frame();cross();tap('PADDUP');tap('PAD2');clear()
assert(b.text=='3' and events==6 and display.TotalPrice.amount==110)
frame();cross();tap('PADDDOWN');tap('PADDDOWN');tap('PADDDOWN');assert(b.text=='1' and events==8)
edge('PADDUP',true);nav.currentButton=other;frame(.6);clear();assert(b.text=='2' and not bindings.PAD1)
held.PADDUP=false;nav.currentButton=b;frame();cross();item=999;tap('PADDUP');clear();assert(b.text=='2')
item=5631;frame();cross();b:SetNumber(7);tap('PAD2');clear();assert(b.text=='7')
frame();cross();event('GAME_PAD_DISCONNECTED');frame();clear();assert(not bindings.PAD1)
event('GAME_PAD_CONNECTED');frame();cross();GamepadMode.PopupHandler.visiblePopups={{}};frame();clear()
GamepadMode.PopupHandler.visiblePopups={};frame();cross()
local secure=bindings.PADDUP.owner
combat=true;local snippet=assert(loadstring(secure.attrs['_onstate-combat']))
setfenv(snippet,{newstate='active',self=secure});snippet()
event('PLAYER_REGEN_DISABLED');frame();clear()
combat=false;event('PLAYER_REGEN_ENABLED');frame();cross()
P:Open();assert(P.model.numeric and P.open and not P:AdjustingNumber());P:Close()
-- Native selection that gives text focus also works when the cursor hides.
nav.hidden=true;b:SetFocus();frame();tap('PADDUP');cross();clear();assert(focus==b and b.text=='8')
-- Finishing a number hands control to WoW without clearing native focus.
for i=1,15 do frame();clear();assert(focus==b and not bindings.PAD1 and not P:AdjustingNumber()) end
focus=nil;frame();assert(not P.returnedNumber)
nav.hidden=false;frame();cross();P:PrepareVoiceProbe()
assert(P.searchField and P.searchField.number and P.voiceProbeMarker:find('%%2Fsearch'))
P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;');P:PreparePTT()
""")
token,route,_=lua.eval('P.pttBox:GetText()').removeprefix('CKPTT_READY3:').split(';')
assert route.startswith('/search ')
checksum=zlib.adler32((route+'\nfive').encode())
lua.execute('P:ReceiveDirectVoice(...);P:PTTReleaseFocus();P:CommitDirectVoice()',f'PCVD1;1;{token};{route};five;{checksum}')
lua.execute("""
assert(b.text=='5' and display.TotalPrice.amount==190 and P.pttBox:GetText():find('ISSUED'))
P:PTTReleaseFocus();assert(P:GetText()=='old chat draft' and #sent==sentBefore and #deliveries==0)
""")
print('PASS quantity selection, held-repeat, X finish, Circle restore, stock floor, native navigation, collision, combat, popup, disconnect, item change, keypad and field-only voice.')
