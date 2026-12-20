"""Check the real addon reload paths with a simulated WoW frame API."""
from pathlib import Path
test=Path(__file__).with_name('test-options-experience.py')
base=test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
env={'__file__':str(test)}
exec(base,env)
l=env['l']
l.execute(r"""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('keep this draft');P:ShowOptions()
function ViewReload() P.optionReload.scripts.OnClick();return P.reloadPrompt end
local f=ViewReload()
assert(f:IsShown() and not P.optionsFrame:IsShown() and f.request=='reload')
local yes,no=f.confirm,f.cancel
assert(not yes.scripts.OnClick and yes.attrs.type1=='macro' and yes.attrs.useOnKeyDown==false)
assert(yes.clicks[1]=='LeftButtonUp' and yes.attrs.macrotext1=='')
assert(bindings.PAD1.name==yes:GetName() and bindings.PAD2.name==no:GetName() and bindings.ESCAPE.name==no:GetName())
no.scripts.OnClick()
assert(not f:IsShown() and not bindings.PAD1 and not bindings.PAD2 and not bindings.ESCAPE)
yes.scripts.PreClick(yes,'LeftButton');assert(yes.attrs.macrotext1=='')
P:ShowOptions();local other=CreateFrame('EditBox');other:SetFocus()
ViewReload();assert(P.optionsFrame:IsShown() and not f:IsShown());other:ClearFocus()
assert(ViewReload()==f)
other:SetFocus();yes.scripts.PreClick(yes,'LeftButton');assert(yes.attrs.macrotext1=='');other:ClearFocus()
yes.scripts.PreClick(yes,'RightButton');assert(yes.attrs.macrotext1=='')
yes.scripts.PreClick(yes,'LeftButton');assert(yes.attrs.macrotext1=='/reload')
local owner=P.openBindingOwner
owner.scripts.OnEvent(owner,'ADDON_ACTION_BLOCKED','PadChat','Reload()')
assert(not P.tvActionFailed and P.db.lastBlockedAction=='Reload()')
yes.scripts.PostClick(yes);assert(yes.attrs.macrotext1=='')
no.scripts.OnClick()
function GetServerTime() return 1800000000 end
P:ShowOptions();P:UXSetPage('Help');P.voiceRestart.scripts.OnClick()
assert(f.request=='restart' and not P.db.voiceRecoveryWire)
no.scripts.OnClick();assert(not P.db.voiceRecoveryWire)
P:ShowOptions();ViewReload();combat=true
yes.scripts.PreClick(yes,'LeftButton');assert(yes.attrs.macrotext1=='')
local driver=assert(loadstring(f.attrs['_onstate-combat']))
setfenv(driver,{self=f,newstate='active'});driver();combat=false
assert(not bindings.PAD1 and not bindings.ESCAPE and not f:IsShown())
assert(P:GetText()=='keep this draft' and #sent==0 and reloads==0)
""")
import re
for path in (test.parents[1]/'PadChat').glob('*.lua'):
 assert not re.search(r'\b(?:ReloadUI|C_UI[.]Reload)\s*[(]',path.read_text(encoding='utf-8-sig')),path.name
print('Reload path checks passed with mocked click and combat boundaries')
