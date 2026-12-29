"""The visible keyboard shortcut tracks the active action without changing any binding."""
from pathlib import Path
src=Path(__file__).with_name('test-word-fix.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split("def speak")[0],env)
env['run']("""
local mode='sony'
function P:ControllerBindingMode() return mode end
P:NoteInput(true) -- An active controller can have an unknown glyph family.
P:SetText('sample');P:Refresh()
local b=P.keys[5][5]
local function shown()
 return P.hint2:GetText():find('  Send|r',1,true)
end
local function expect(text)
 assert(b.text:GetText()=='Send' and not b.shortcut)
 assert(P.hint2:GetText():find(text..'  Send',1,true),P.hint2:GetText())
end
expect('Options')
mode='xbox';P:Refresh();expect('Start')
mode=nil;P:Refresh();expect('Options / Start')
mode='sony';P:Refresh()
P:Act('suggest');press('PADDUP');assert(not shown())
press('PAD1');assert(P.topKey=='cursor' and not shown())
press('PAD2');expect('Options')
P:EditMenu();assert(not shown())
P:CloseTools();expect('Options')
P:FixWords();press('PAD1');assert(not shown())
press('PAD2');expect('Options')
assert(#sent==0)
""")
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
script=g['g']['g']['env']['prefix']+g['setup']+"""
function P:ControllerBindingMode() return 'sony' end
market();P:SetText('ore');P:Refresh()
local b=P.keys[5][5]
assert(b.text:GetText()=='Search' and not b.shortcut and P.hint2:GetText():find('Options  Search',1,true))
P:ToggleMarket();P:Refresh()
assert(b.text:GetText()=='Apply' and not b.shortcut and P.hint2:GetText():find('Options  Apply',1,true))
P:AuctionWheel();assert(not b.shortcut and #queries==0 and quotes==0 and buys==0)
"""+'""")'
exec(compile(script,str(src),'exec'),{'__file__':str(src)})
print("PASS visible Sony, Xbox and fallback prompts, paused states, Market and native search")
