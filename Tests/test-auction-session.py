"""Late field writes must not cross Auction House visits or confirmations."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'))
lua.execute("""
function visit(evt)
 local o=P.openBindingOwner
 o.scripts.OnEvent(o,'AUCTION_HOUSE_'..evt)
end
function reopen() visit('CLOSED');visit('SHOW') end
function dialog() AuctionHouseFrame.BuyDialog={IsVisible=function() return true end} end
function setup()
 b=native('')
 AuctionHouseFrame={IsVisible=function() return true end}
 AuctionatorShoppingFrame={SearchOptions={SearchString=b}}
 visit('SHOW')
 probe()
end
""")
lua.execute("""
local function filterTest(shopping)
 local input=native('')
 local function visible() return true end
 AuctionHouseFrame={IsVisible=visible}
 if shopping then AuctionatorShoppingFrame={IsVisible=visible,SearchOptions={SearchString=input}}
 else AuctionatorCancellingFrame={IsVisible=visible,SearchFilter=input} end
 visit('SHOW')
 input:SetFocus();PadChat_Toggle()
 assert(P.open and P.searchField.kind=='auctionFilter' and focus==input)
 assert(P:SpeechHintProfile(P.searchField.label)=='Trade')
 P:SetText('Oil');assert(P:ApplySearchField() and input.text=='Oil')
 focus=nil;SmartNavigation={currentButton=input};GamepadMode={FrameControlsManager={isUIFocused=true}}
 PadChat_Toggle();assert(P.open and P.searchField.box==input)
 P:SetText('Discard')
 if shopping then AuctionatorShoppingFrame={IsVisible=visible,SearchOptions={SearchString=input}}
 else AuctionatorCancellingFrame=nil end
 assert(not P:SearchFieldReady());P:ApplySearchField();assert(input.text=='Oil')
 SmartNavigation=nil;GamepadMode=nil;AuctionatorShoppingFrame=nil
 visit('CLOSED');clock=clock+3
end
filterTest(true);filterTest(false)
""")
for scenario in ['reopen()', 'dialog()', '']:
 lua.execute('setup()')
 stage('Copper ore.')
 lua.execute(scenario+' P:CommitDirectVoice();P:PTTReleaseFocus()')
 assert lua.eval('b.text')==('' if scenario else 'Copper ore'),scenario
 assert lua.eval('#deliveries==0 and focus~=b') if scenario else lua.eval('#deliveries==0')
 lua.execute("focus=nil;P:AbortDirectVoice()")
lua.execute("""
P:SetText('draft')
local initial=#sent
b=native('');function b:IsMultiLine() return false end
AuctionHouseFrame={SearchBar={SearchBox=b},IsVisible=function() return true end}
visit('SHOW');P:Open(b);assert(P.searchField)
P:SetText('Old query');reopen();P:ApplySearchField()
assert(b.text=='' and not P.open and P:GetText()=='draft')
P:Open(b);assert(P.searchField);P:SetText('New query');P:ApplySearchField()
assert(b.text=='New query' and #sent==initial)
function debugstack()
 return '[string "Interface/AddOns/Blizzard_GamepadActionBars/MainActionBarFrame.lua"]:373: function secret '..'Interface/AddOns/PadChat/VoiceOptions.lua:354: private text'
end
local o=P.openBindingOwner
o.scripts.OnEvent(o,'ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
assert(P.tvActionFailed and P.db.lastBlockedAction=='SetPreferredGamepadInteractTarget()')
assert(P.db.lastBlockedSource=='VoiceOptions:354 MainActionBarFrame:373',P.db.lastBlockedSource)
assert(#sent==initial)
""")
print('PASS Auction House session, late delivery, popup focus, fresh search and chat draft')
