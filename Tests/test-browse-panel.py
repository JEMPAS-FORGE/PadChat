"""Simulate the private controller panel, releases, listing refresh and a blocked handoff."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
P:Close()
P.nativeIsolation=true
local frame=getmetatable(P.frame)
function frame:EnableGamePadButton(v) self.enabled=v end
function frame:IsGamePadButtonEnabled() return self.enabled end
local secure=true
GamepadSharedUtility={InputBindingManager={currentCoreBindingActive=true}}
function issecurevariable(obj,key) assert(obj==GamepadSharedUtility.InputBindingManager and key=='currentCoreBindingActive');return secure,'PadChat' end
P.db.coreTransitions={};P.db.detailDisabled=nil
local bind=SetOverrideBindingClick
function SetOverrideBindingClick(owner,priority,key,...)
 if owner==P.keyboardOwner then assert(key=='ESCAPE',key) end
 bind(owner,priority,key,...)
end
for i,row in ipairs(rows) do if row.itemKey then row.itemKey.itemID=i end end
local inspected=0
function a:SelectBrowseResult(row) assert(row==rows[13]);inspected=inspected+1 end
PadChat_Toggle()
local surface=P.browseInput
assert(P.browseKeys and surface:IsShown())
local function down(k) surface.scripts.OnGamePadButtonDown(surface,k) end
local function up(k) surface.scripts.OnGamePadButtonUp(surface,k) end
local function hit(k) down(k);up(k) end
up('PAD1');assert(not P.tool)
hit('PADRSHOULDER');assert(P.tool.auction=='ahResults')
down('PAD1');hit('PADDDOWN');up('PAD1');assert(not P.tool.book and P.tool.index==2 and inspected==0)
hit('PADDUP');assert(P.tool.index==1)
local old=rows[13].minPrice
rows[13].minPrice=12;hit('PAD1');assert(inspected==0 and P.tool.notice)
hit('PADFORWARD');assert(inspected==0 and P.open and b.text=='' and P.tool.notice)
rows[13].minPrice=old;rows[13].itemKey.itemSuffix=7;hit('PAD1');assert(inspected==0)
rows[13].itemKey.itemSuffix=nil
local r=rows[13];rows[13]=rows[1];hit('PAD1');assert(inspected==0)
rows[13]=r;hit('PAD4');assert(not P.tool.notice)
down('PAD1');assert(inspected==0);up('PAD1')
assert(inspected==0 and P.open and not P.tool and P:GetText()=='Item 13' and b.text=='')
hit('PAD2')
assert(inspected==0 and not P.open and not P.browseKeys and not surface:IsShown() and b.text=='')
PadChat_Toggle();hit('PADRSHOULDER');hit('PADFORWARD')
assert(b.text=='Item 13' and inspected==0 and not P.open)
PadChat_Toggle();hit('PADRSHOULDER');a.BuyDialog={IsVisible=visible};hit('PAD1')
assert(not P.open and inspected==0)
secure=false;P:TraceCore('tick');P:TraceCore('tick')
assert(#P.db.coreTransitions==2 and P.db.coreTransitions[2].status=='self')
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body,str(src),'exec'),{'__file__':str(src)})
print('PASS private surface, release guards, stale offers, display only, Options fill, dialog refusal and trace transitions')
