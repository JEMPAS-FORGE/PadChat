"""Click Buy Search, then use the actual mapped trigger and touchpad edges."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
P:Close()
local o=P.openBindingOwner
local pad={buttons={false,false}}
C_GamePad={GetActiveDeviceID=function() return 5 end,GetDeviceMappedState=function() return pad end,
 ButtonBindingToIndex=function(k) return ({PADLTRIGGER=0,PADBACK=1})[k] end}
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
P.db.lastBlockedContext='auction exit'
visit('SHOW')
local cleared=0
function b:ClearFocus() cleared=cleared+1;focus=nil end
b.text='ore'
local function poll(l,t) pad.buttons={l,t};P:PollOpeningChord(.04) end
local function open()
 o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',false)
 b:SetFocus();poll(false,false)
 assert(not P.open and not b.keys.OnKeyDown and not b.keys.OnEditFocusLost)
 o.scripts.OnEvent(o,'GAME_PAD_ACTIVE_CHANGED',true)
 poll(true,false);assert(not P.open)
 poll(true,true);poll(true,true)
 widgets.PadChatOpenTouch.scripts.OnClick(nil,'LeftButton',true)
 poll(true,false);poll(false,false)
 P.frame.scripts.OnUpdate(nil,.04)
 assert(P.open and P.searchField.box==b and P.searchField.auction and P:SearchFieldReady())
 assert(P:GetText()==b.text and focus==b and cleared==0)
end
open();tap('PADDDOWN');tap('PAD1');assert(P:GetText()~='ore' and b.text=='ore')
tap('PAD2');assert(not P.open and b.text=='ore' and P:GetText()=='old draft')
open();P:SetText('copper ore');P.applySearchButton.scripts.OnClick()
assert(not P.open and b.text=='copper ore' and focus==b)
open();P:SetText('stale');b.text='manually changed';P:ApplySearchField()
assert(not P.open and b.text=='manually changed')
open();local other=native('other');other:SetFocus();P:ApplySearchField()
assert(not P.open and focus==other and other.text=='other')
open();P:SetText('stale');a.BuyDialog={IsVisible=visible};P:ApplySearchField()
assert(b.text=='manually changed');a.BuyDialog=nil;P:Close()
open();P:SetText('stale');visit('CLOSED');visit('SHOW');P:ApplySearchField()
assert(not P.open and b.text=='manually changed' and P:GetText()=='old draft')
assert(cleared==0 and attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
voice=src.with_name('test-auction-no-paste.py')
script=voice.read_text(encoding='utf8')
assert "focus=nil;PadChat_Toggle()" in script
exec(compile(script.replace('focus=nil;PadChat_Toggle()','PadChat_Toggle();assert(focus==b)'),str(voice),'exec'),{'__file__':str(voice)})
print('PASS Search-first controller, cancel, apply, stale text, foreign focus, dialog, revisit and voice')
