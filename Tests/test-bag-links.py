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
P:SetText('Selling');P:Open()
local function menu()
 P:Act('suggest');P.model.col=#P.model.rows[1]
 assert(P.model.rows[1][P.model.col].action=='items')
 P:Act('select');assert(P.tool and P.tool.title=='Link a bag item')
end
menu();assert(#P.tool.items==2)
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
b.scripts.OnClick(b);assert(P:BuildMacroText()=='/s Selling '..axe)
shift=false;P:PollBagLink();assert(not b:IsShown())
P:SetText('/lol');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:SetText(string.rep('a',215));P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:SetText('');assert(P:BuildMacroText()=='/s '..axe)
P:Close();assert(not P.bagLinks and not b:IsShown())
P:Open();shift=true
P:PollBagLink();items[2]=ore;b.scripts.OnClick(b);assert(not P.bagLinks)
combat=true;P:PollBagLink();assert(not b:IsShown());combat=false
P:Close()
""")
print('PASS controller and Shift targets, rich item links, stale bag, expiry, chat-only scope, byte limits and command refusal')
