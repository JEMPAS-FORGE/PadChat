"""Late /search must not negotiate a replacement chat route on the next bridge edge."""
from pathlib import Path
src=Path(__file__).with_name("test-auction-navigation.py")
prefix=src.read_text(encoding="utf8").split("tap('PADRSHOULDER')")[0]
body="""
P:RememberVoiceChannel('SAY')
P:PrepareVoiceProbe()
assert(P.searchField.voiceID and P.voiceProbeMarker:find('%%2Fsearch %d+'))
P:PTTReleaseFocus()
visit('CLOSED');visit('SHOW')
assert(not P.open and not P.searchField and P:GetText()=='old draft')
P:PreparePTT()
assert(not P.directVoiceToken and not P.pttBox:GetText():find('CKPTT_READY'),P.pttBox:GetText())
P:PTTReleaseFocus()
PadChat_Toggle()
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/search '))
P:AbortDirectVoice();P:Close();visit('CLOSED')
-- CLOSE can be delivered before the frame stops being visible.
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(not P.directVoiceToken and not P.pttBox:GetText():find('CKPTT_READY'))
P:PTTReleaseFocus()
a.IsVisible=function() return false end
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/s;'))
assert(b.text=='' and #sent==initial and #deliveries==0)

-- A mouse caret in Blizzard's Buy search still belongs to the controller
-- visit. A probe or a late companion callback must not displace it.
P:AbortDirectVoice();P:Close();focus=nil
a.IsVisible=visible
local pad=true
InputUtil={IsGamepadUIEnabled=function() return pad end}
visit('SHOW');b:SetFocus()
local blurs,markers=0,0
function b:ClearFocus() blurs=blurs+1;focus=nil end
local claim=P.pttBox.SetFocus
function P.pttBox:SetFocus() markers=markers+1;claim(self) end
P:PrepareVoiceProbe()
assert(focus==b and blurs==0 and markers==0 and not P.voiceProbeToken,'probe displaced controller Buy search')
assert(not P:CanDictateToField(b) and not P:BeginVoiceField(b))
local owner=P.openBindingOwner
pad=false;owner.scripts.OnEvent(owner,'GAME_PAD_ACTIVE_CHANGED',false)
assert(P:KeepAuctionLocal(),'device change released private route')
P:PrepareVoiceProbe()
assert(focus==b and blurs==0 and markers==0 and not P.voiceProbeToken)
PadChat_Toggle()
assert(P.searchField and P.searchField.box==b and focus==b)
P:PrepareVoiceProbe()
assert(focus==b and markers==0 and not P.voiceProbeToken)
P:Close();focus=nil
local oldShow=P.pttBox.Show
function P.pttBox:Show() oldShow(self);focus=b end
PadChat_Toggle();P:PrepareVoiceProbe()
assert(focus==b and markers==0 and not P.voiceProbeToken and not P.directVoiceToken)
P.pttBox.Show=oldShow;P:Close();focus=nil
visit('CLOSED');visit('SHOW')
assert(not P:KeepAuctionLocal(),'previous visit contaminated mouse-only session')
-- Interface switches can happen without a change of the last input device.
-- Both controller edges may have passed before the next PadChat action.
Enum=Enum or {};Enum.InputDeviceInterfaceType={Mkb=0,Gamepad=1}
local previous=AuctionHouseFrame.CommoditiesBuyFrame
local qty=CreateFrame('EditBox','NativeQty')
qty:SetText('17')
AuctionHouseFrame.CommoditiesBuyFrame={BuyDisplay={QuantityInput={InputBox=qty}}}
focus=qty
pad=true;owner.scripts.OnEvent(owner,'INPUT_DEVICE_INTERFACE_TRANSITION',1,0)
pad=false;owner.scripts.OnEvent(owner,'INPUT_DEVICE_INTERFACE_TRANSITION',0,1)
assert(P:NativeAuctionEditor(qty),'forgot native quantity controller during input transition')
P:PrepareVoiceProbe();P:PreparePTT()
assert(focus==qty and qty:GetText()=='17' and not P.voiceProbeToken and not P.directVoiceToken and markers==0)
focus=nil;AuctionHouseFrame.CommoditiesBuyFrame=previous
visit('CLOSED');visit('SHOW')
assert(not P:KeepAuctionLocal(),'controller was not used this visit')
owner.scripts.OnEvent(owner,'INPUT_DEVICE_INTERFACE_TRANSITION',0,1)
assert(P:KeepAuctionLocal(),'missed previous style when only the second edge was seen')
visit('CLOSED');visit('SHOW')
assert(not P:KeepAuctionLocal())
pad=true;owner.scripts.OnEvent(owner,'GAME_PAD_ACTIVE_CHANGED',true)
pad=false;owner.scripts.OnEvent(owner,'GAME_PAD_ACTIVE_CHANGED',false)
assert(P:KeepAuctionLocal(),'controller activation inside visit was forgotten')
focus=nil;PadChat_Toggle();P:PrepareVoiceProbe()
assert(focus==P.pttBox and P.voiceProbeToken and P.searchField.voiceID and P.voiceProbeMarker:find('%%2Fsearch %d+'))
assert(#sent==initial and #deliveries==0 and attempts==0)

"""
exec(compile(prefix+body+'""")',str(src),'exec'),{"__file__":str(src)})
print("PASS voice probe cancelled on close, no fallback to chat, fresh search, chat and native controller focus probes")
