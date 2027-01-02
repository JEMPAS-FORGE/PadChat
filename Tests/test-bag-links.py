from pathlib import Path
import runpy
l=runpy.run_path(str(Path(__file__).with_name('test-runtime.py')))['l']
l.execute(r"""
P:Close();focus=nil;combat=false;P.tvActionFailed=nil;P.conflictingAddon=nil;P.voiceLastChannel={chatType='SAY'}
local ore='|cffffffff|Hitem:2770:::::::::|h[Copper Ore]|h|r'
local axe='|cnIQ2:|Hitem:123:1:0|h[Sample Axe]|h|r'
local items={ore,axe,'|Hitem:99|h[Fake]|h\n/run bad()',ore}
C_Container={
 GetContainerNumSlots=function(bag) return bag==0 and #items or 0 end,
 GetContainerItemLink=function(bag,slot) return items[slot] end,
 PickupContainerItem=function() error('picked up') end,
 UseContainerItem=function() error('used') end}
P.db.appearance=P.db.appearance or {};P.db.appearance.keyboardSize=1.15;P:RefitPanels()
P:SetText('Selling');P:Open()
local function menu()
 P:Act('suggest');P.model.col=#P.model.rows[1]
 assert(P.model.rows[1][P.model.col].action=='items')
 P:Act('select');assert(P.tool and P.tool.title=='Link a bag item')
end
-- Test a real GameTooltip-style interface without borrowing the game's shared tooltip.
local frame=getmetatable(P.frame).__index
function frame:SetOwner(owner,anchor) self.owner=owner;self.anchor=anchor end
function frame:SetClampedToScreen(on) self.clamped=on end
function frame:ClearLines() self.itemSlot=nil end
function frame:SetBagItem(b,s) self.itemSlot=s;self.itemBag=b end
function frame:GetWidth() return 255 end
function frame:GetLeft() return 340 end
function frame:GetRight() return 1120 end
function frame:GetEffectiveScale() return 1 end
local width=1460
function UIParent:GetWidth() return width end
function UIParent:GetEffectiveScale() return 1 end
C_Container.GetContainerItemInfo=function(b,s) return {iconFileID=12300+s,stackCount=s==1 and 14 or 1,quality=2} end
ITEM_QUALITY_COLORS={[2]={r=0,g=1,b=0}}
menu();assert(#P.tool.items==2)
local art=P.toolButtons[1].itemArt
local tip=P.bagTooltip
assert(art:IsShown() and art.icon.texture==12301 and art.count.text=='14')
assert(tip:IsShown() and tip.itemSlot==1 and tip.itemBag==0 and tip.clamped)
P:Act('right');assert(tip.itemSlot==2 and P.toolButtons[2].itemArt.count.text=='')
P.toolButtons[1].scripts.OnEnter(P.toolButtons[1]);assert(tip.itemSlot==1)
width=1180;function frame:GetLeft() return 60 end;P:Act('right');assert(tip.point[1]=='RIGHT' and tip.point[3]=='CENTER')
items[2]=ore;P.openBindingOwner.scripts.OnEvent(nil,'BAG_UPDATE_DELAYED')
assert(P.bagChanged and not tip:IsShown() and P.toolButtons[2].itemArt.icon.texture==134400)
items[2]=axe;P.openBindingOwner.scripts.OnEvent(nil,'BAG_UPDATE_DELAYED');assert(tip.itemSlot==2)
P:Act('left');assert(tip.itemSlot==1)
P:Act('close');assert(not tip:IsShown())
P:QuickMenu();assert(not art:IsShown() and not tip:IsShown());P:CloseTools()
for n=5,16 do items[n]='|Hitem:'..n..'|h[Slot '..n..']|h' end
menu();P:Act('suggest');assert(P.tool.index==11 and tip.itemSlot==13 and art.icon.texture==12313)
P:Act('channel');assert(P.tool.index==1 and tip.itemSlot==1)
P:Act('close')
for n=16,5,-1 do items[n]=nil end
menu()
P:Act('select')
assert(not P.tool and P:GetText()=='Selling' and P.db.draft=='Selling')
assert(P:BuildMacroText()=='/s Selling '..ore)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s Selling '..ore)
items[1]=axe;P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
items[1]=ore
menu();P:Act('select');assert(not P.bagLinks)
local shift=false
function IsShiftKeyDown() return shift end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
local hovered={GetBagID=function() return 0 end,GetID=function() return 2 end,IsVisible=function() return true end,
 IsMouseOver=function() return true end, GetRect=function() return 10,10,40,40 end,GetEffectiveScale=function() return 1 end}
function UIParent:GetEffectiveScale() return 1 end
function GetMouseFoci() return {hovered} end
P:PollBagLink();assert(not P.bagCover)
shift=true;P:PollBagLink()
local b=P.bagCover;assert(b and b:IsShown())
local function press() b.scripts.OnMouseDown(b,'LeftButton') end
local function release() b.scripts.OnClick(b,'LeftButton') end
release();assert(not P.bagLinks)
press();items[2]=ore;P:PollBagLink();release();assert(not P.bagLinks)
items[2]=axe;P:PollBagLink();press();P:SetText('Changed');release();assert(not P.bagLinks)
P:SetText('Selling')
local rect=hovered.GetRect
hovered.GetRect=function() error('recycled frame') end
P:PollBagLink();assert(not b:IsShown())
hovered.GetRect=rect;P:PollBagLink();press();release();assert(P:BuildMacroText()=='/s Selling '..axe)
shift=false;P:PollBagLink();assert(not b:IsShown())
P:SetText('/lol');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:SetText(string.rep('a',215));P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:SetText('');assert(P:BuildMacroText()=='/s '..axe)
P:Close();assert(not P.bagLinks and not b:IsShown())
P:Open();shift=true
P:PollBagLink();press();items[2]=ore;release();assert(not P.bagLinks)
combat=true;P:PollBagLink();assert(not b:IsShown());combat=false
P:Close()
-- The shared gamepad bag menu must be left entirely to WoW.
local registrations=0
Menu={ModifyMenu=function() registrations=registrations+1 end}
if P.RegisterBagMenu then P:RegisterBagMenu() end
assert(registrations==0,'PadChat modified the native item menu')
local function never() error('Unexpected inventory action') end
C_Item={ConfirmDeleteItem=never}
DeleteCursorItem=never
local carrying=false
function CursorHasItem() return carrying end
local trigger=false
function IsKeyDown(key) return trigger and key=='PADLTRIGGER' end
items[2]=axe;P:SetText('Inspect');P:Open()
trigger=true;shift=true;P:PollBagLink()
assert(not b:IsShown(),'Controller trigger became mouse Shift')
trigger=false;P:PollBagLink();assert(b:IsShown())
press();carrying=true;release();P:PollBagLink()
assert(not b:IsShown() and not P.bagLinks)
P:BagItemMenu();assert(not P.tool)
carrying=false;P:PollBagLink();assert(b:IsShown())
press();StaticPopup1={IsVisible=function() return true end}
release();P:PollBagLink();assert(not b:IsShown() and not P.bagLinks)
local box=CreateFrame('EditBox')
box.HookScript=never
P:WatchVoiceSearchBox(box)
P.openBindingOwner.scripts.OnUpdate(P.openBindingOwner,.04)
assert(not P.open and P:GetText()=='Inspect')
StaticPopup1=nil;shift=false
P:Open();menu();P:Act('right');P:Act('select')
assert(P.open and P.bagLinks[1].link==axe and P:GetText()=='Inspect')
P.voiceLastChannel={chatType='REPLY',replyType='BN_WHISPER'}
assert(P:BagRouteBlocked() and not P:ItemMacro('/bnw 7.2','Do not transmit'))
P.voiceLastChannel={chatType='SAY'};P:BagItemMenu();P:Act('right');assert(tip:IsShown())
P:Close();assert(not tip:IsShown())
P:Close()
-- Count the final message including multibyte text, the actual whisper address
-- and the spaces before text and every link. Do not leave a ghost attachment.
local start=#sent
P:SetText('');P:RememberVoiceChannel('WHISPER','Élodie-Realm');P:Open()
local prefix=P:VoiceDestination()
assert(prefix=='/w Élodie-Realm',prefix)
local room=255-#prefix-2-#ore
local full=string.rep('x',room-2)..'é'
local function attachOre()
 P:AttachItem({bag=0,slot=1,link=ore,label='[Copper Ore]'})
end
P:SetText(full..'x');attachOre()
assert(not P.bagLinks and P:GetText()==full..'x' and P.typeButton:IsShown())
P:BeginPhysicalTyping();assert(focus==P.typeBox);P:EndPhysicalTyping()
P:SetText(full);attachOre()
assert(P:BuildMacroText()==prefix..' '..full..' '..ore and #P:BuildMacroText()==255)
assert(P.keyboardHint.text:find('255 / 255',1,true) or P.draftMeter.text=='Limit reached')
P:SetText('  ');assert(P:BuildMacroText()==prefix..' '..ore)
assert(P:LinkedBytes(prefix,P:GetText())==#P:BuildMacroText())
P:SetText('Price?');P:BeginPhysicalTyping()
local input=P.typeBox
assert(focus==input and input.text=='Price?' and P.typeTip.text=='[Copper Ore]')
input.text=full..'x';input.scripts.OnTextChanged(input,true)
assert(P:GetText()==full..'x' and P.keyboardHint.text:find('1 byte ',1,true),P.keyboardHint.text)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not focus and not P.keyboardDispatch)
assert(P:GetText()==full..'x' and P.preview.text:find('[Copper Ore]',1,true))
P:BeginPhysicalTyping();input.text='Price?';input.scripts.OnTextChanged(input,true)
input.scripts.OnEnterPressed(input)
assert(P:GetText()=='Price?' and not focus and P:BuildMacroText()==prefix..' Price? '..ore)
assert(P.db.draft=='Price?' and not P.db.draft:find('item:'))
-- Individual removal keeps order and invalidates a previous destination review.
P:AttachItem({bag=0,slot=2,link=axe,label='[Sample Axe]'})
local herb='|Hitem:45|h[Élixir]|h'
items[3]=herb
P:AttachItem({bag=0,slot=3,link=herb,label='[Élixir]'})
attachOre();assert(#P.bagLinks==3)
P:RememberVoiceChannel('SAY');P:Refresh()
P:PrepareSend();assert(P.routeConfirm and P.sendButton.attrs.macrotext=='')
P:BagItemMenu();P:Act('right');assert(P.tool.items[P.tool.index].label:find('Sample Axe'))
P:Act('select')
assert(not P.routeConfirm and #P.bagLinks==2 and P:BuildMacroText()=='/s Price? '..ore..' '..herb)
P:PrepareSend();assert(P.routeConfirm and P.sendButton.attrs.macrotext=='')
items[3]=axe;P.openBindingOwner.scripts.OnEvent(nil,'BAG_UPDATE_DELAYED');P:RefreshInputHints()
assert(not P.routeConfirm and P.keyboardHint.text:find('Item 2 changed',1,true),P.keyboardHint.text)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and not P.routeConfirm)
items[3]=herb;P.openBindingOwner.scripts.OnEvent(nil,'BAG_UPDATE_DELAYED');P:RefreshInputHints()
assert(not P.keyboardHint.text:find('changed',1,true))
P:PrepareSend();assert(P.routeConfirm and P.sendButton.attrs.macrotext=='')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s Price? '..ore..' '..herb)
P.sendButton.scripts.PostClick()
assert(P.open and not P.justSent and P:GetText()=='Price?')
P:Close()
-- Unavailable slots, malformed names, control characters and untrusted display
-- labels never enter a draft. Also exercise the equipped item event.
P:Open()
local original=C_Container
C_Container={GetContainerNumSlots=function() error('bag unavailable') end,GetContainerItemLink=never}
attachOre();assert(not P.bagLinks)
C_Container.GetContainerNumSlots=original.GetContainerNumSlots
attachOre();assert(not P.bagLinks);C_Container=original
P:AttachItem({bag=0,slot=1,link=ore,label='[Another name]'});assert(not P.bagLinks)
for _,name in ipairs({'bad\n/run','\255','\194\128','|Hspell:1|h','\226\128\169'}) do
 items[1]='|Hitem:42|h['..name..']|h'
 P:AttachItem({bag=0,slot=1,link=items[1],label='['..name..']'})
 assert(not P.bagLinks)
end
items[1]=ore
P.voiceLastChannel={chatType='REPLY',replyType='BN_WHISPER'}
attachOre();assert(not P.bagLinks)
P.voiceLastChannel={chatType='SAY'}
local equipped=axe
function GetInventoryItemLink(unit,slot) if slot==16 then return equipped end end
P:AttachItem({equipped=16,link=axe,label='[Sample Axe]'})
assert(P:BuildMacroText()=='/s Price? '..axe)
equipped=nil;P.openBindingOwner.scripts.OnEvent(nil,'PLAYER_EQUIPMENT_CHANGED',16);P:RefreshInputHints()
assert(P.keyboardHint.text:find('Item 1 changed',1,true) and not P:BuildMacroText())
P:BagItemMenu();P:Act('select');assert(not P.bagLinks and P:GetText()=='Price?')
assert(#sent==start)
P:Close()
""")
print('PASS controller and Shift targets, rich item links, stale bag, expiry, chat-only scope, byte limits and command refusal, individual removal, slot changes, linked typing and exact whisper limits')
