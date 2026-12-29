"""Controller Browse, partial pages, mouse gaps, focus and real Options release."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
P:Close()
P.db.appearance=P.db.appearance or {};P.db.appearance.keyboardSize=1.15;P:RefitPanels()
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
P.db.lastBlockedContext='auction exit'
visit('SHOW');b:SetFocus()
local cleared=0
function b:ClearFocus() cleared=cleared+1 end
P:PollOpeningChord(.06);PadChat_Toggle()
assert(P.open and P.searchField.box==b and focus==b and cleared==0)
tap('PAD2');assert(not P.open and focus==b and cleared==0)
focus=nil
b.text='PCVS1;1250.527;ready;0;helper-0.2.3-beta.1'
PadChat_Toggle();assert(P:GetText()=='');tap('PAD2');assert(b.text:match('^PCVS1'))
b.text='';PadChat_Toggle();tap('PADRSHOULDER')
local function apply() P.applySearchButton.scripts.OnClick() end
assert(P.tool and P.tool.auction=='ahResults')
for i=1,4 do tap('PADDDOWN') end
assert(P.tool.index==5)
P.frame.scripts.OnMouseWheel(P.frame,-1);assert(P.tool.index==10)
tap('PADRSHOULDER');assert(P.tool.index==14)
tap('PADLSHOULDER');assert(P.tool.index==10)
tap('PADLTRIGGER');assert(P.tool.index==1)
tap('PADRTRIGGER');assert(P.tool.index==14)
tap('PADDLEFT');assert(P.tool.auction=='ahResults' and P.tool.index==14)
tap('PADDRIGHT');assert(P.tool.auction=='ahBags')
tap('PADDRIGHT');tap('PADDRIGHT');assert(P.tool.auction=='ahRecent')
tap('PADDLEFT');assert(P.tool.auction=='ahMaterials');tap('PADDLEFT');tap('PADDLEFT');assert(P.tool.auction=='ahResults' and P.tool.index==14)
tap('PADLTRIGGER');apply();assert(not P.open and b.text=='Item 13' and P:GetText()=='old draft')
PadChat_Toggle();tap('PADLSHOULDER');link=nil;apply()
assert(P.open and P.tool.empty and b.text=='Item 13')
apply();assert(P.open and P.tool.empty);tap('PAD2');tap('PAD2')
PadChat_Toggle();tap('PADRSHOULDER');a.BuyDialog={IsVisible=visible};apply()
assert(b.text=='Item 13' and #sent==initial and #deliveries==0 and attempts==0)
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS mouse gap, partial last page, jump, quick apply, modal, stale item, focus and helper text isolation')
