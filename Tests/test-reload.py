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
assert(P.voiceSave.text:GetText()=='Saved')
P.voiceSave.scripts.OnClick()
assert(P.optionsFrame:IsShown() and (not P.reloadPrompt or not P.reloadPrompt:IsShown()))
function ViewReload()
 P:UXSetPage('Basics');P.recovery.scripts.OnClick()
 P.uxModal.controls[3].scripts.OnClick()
 return P.reloadPrompt
end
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
l.execute(r"""
local o=P.openBindingOwner
local function fire(e) o.scripts.OnEvent(o,e) end
local function tick(dt) clock=clock+dt;o.scripts.OnUpdate(o,dt) end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
local visible=true
local interacting=true
local function show()return visible end
AuctionHouseFrame={IsShown=show,IsVisible=show}
Enum=Enum or {};Enum.PlayerInteractionType={Auctioneer=21}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function(id)assert(id==21);return interacting end}
local prof={IsVisible=function()return true end}
local mgr={isUIFocused=true,focusedFrame=prof}
GamepadMode={FrameControlsManager=mgr}
SmartNavigation={bindingActive=true,activeInfo={frame=prof}}
fire('AUCTION_HOUSE_SHOW')
visible=false;interacting=false;fire('AUCTION_HOUSE_CLOSED')
tick(.55)
assert(P.auctionSettleUntil and P:AuctionSettingsBusy() and not P:ReloadBlockReason())
P:ShowOptions();local f=P.optionsFrame
assert(P.settingsPress and f:IsShown() and P.voiceOptionsFrame==f)
assert(P.uxTitle:GetText()=='PadChat   /   Settings' and P.voiceSave.text:GetText()=='Saved')
P:UXSetPage('Help')
assert(f==P.optionsFrame and P.uxTitle:GetText()=='PadChat   /   Settings')
P.voiceRestart.scripts.OnClick()
assert(P.reloadPrompt:IsShown() and P.reloadPrompt.request=='restart' and not f.enabled)
P.reloadPrompt.cancel.scripts.OnClick()
assert(not bindings.PAD1 and not bindings.PAD2)
-- A stale native arrow can still name the hidden auction after CLOSED.
mgr.focusedFrame=AuctionHouseFrame;SmartNavigation.activeInfo.frame=AuctionHouseFrame
tick(1)
assert(P:AuctionReturning() and P:SettingsAfterAuction() and not P:ReloadBlockReason())
P:ShowOptions();local start=P.uxIndex
f.scripts.OnGamePadButtonDown(f,'PADDRIGHT');f.scripts.OnGamePadButtonUp(f,'PADDRIGHT')
assert(P.uxIndex~=start)
P:UXReload();assert(P.reloadPrompt:IsShown())
interacting=true;P.reloadPrompt.confirm.scripts.PreClick(P.reloadPrompt.confirm,'LeftButton')
assert(P.reloadPrompt.confirm.attrs.macrotext1=='')
P.reloadPrompt.cancel.scripts.OnClick();interacting=false
mgr.isUIFocused=false;mgr.focusedFrame=nil;SmartNavigation.bindingActive=false;tick(1)
P:ShowOptions();assert(P.optionBindingsActive)
P.releaseControls.scripts.OnClick()
assert(not f:IsShown() and not bindings.PAD1 and not bindings.PAD2 and not P.optionBindingsActive)
-- Missing close notification. A hidden UI, a positive interaction or a failed
-- API call is insufficient. No release after reopening or while combat is active.
visible=true;interacting=false;fire('AUCTION_HOUSE_SHOW');tick(1);tick(1);assert(P.auctionOpen)
visible=false;interacting=true;tick(.3);tick(2);assert(P.auctionOpen)
local probe=C_PlayerInteractionManager.IsInteractingWithNpcOfType
C_PlayerInteractionManager.IsInteractingWithNpcOfType=function()error('missing')end
tick(.3);tick(1);assert(P.auctionOpen)
C_PlayerInteractionManager.IsInteractingWithNpcOfType=probe
interacting=false;tick(.3);fire('AUCTION_HOUSE_SHOW');tick(1);assert(P.auctionOpen)
combat=true;tick(1);assert(P.auctionOpen);combat=false;tick(.3);assert(P.auctionOpen)
tick(1);assert(not P.auctionOpen and P.db.recoveredAuctionExit)
tick(1);assert(not P.auctionSettleUntil and not P:AuctionReturning())
-- Stale PAD1 found on a hidden PadChat owner. Only release our own override.
function GetBindingAction(key) return bindings[key] and 'CLICK '..bindings[key].name..':LeftButton' or 'JUMP' end
SetOverrideBindingClick(P.keyboardOwner,true,'PAD1',P.buttons.PAD1:GetName(),'LeftButton')
P:ReleaseUnusedControls();assert(not bindings.PAD1 and P.db.lastCrossRoute=='keyboard')
for n=1,18 do P:ReleaseUnusedControls() end
assert(#P.db.controlReturn==12 and P.db.lastCrossRoute=='jump')
visible=true;fire('AUCTION_HOUSE_SHOW');visible=false;fire('AUCTION_HOUSE_CLOSED')
SetOverrideBindingClick(P.optionOwner,true,'PAD1',P.optionActions.PAD1:GetName(),'LeftButton')
tick(.6);assert(not bindings.PAD1 and P.db.lastCrossRoute=='settings')
tick(2.1);assert(not bindings.PAD1 and P.db.lastCrossRoute=='jump' and not P.checkCrossAt)
local other=CreateFrame('Frame')
SetOverrideBindingClick(other,true,'PAD1','SomeoneElse','LeftButton')
SetOverrideBindingClick(P.keyboardOwner,true,'PAD2',P.buttons.PAD2:GetName(),'LeftButton')
SetOverrideBindingClick(P.optionOwner,true,'PADDUP',P.optionActions.PADDUP:GetName(),'LeftButton')
local panel=P.browseInput
P.browseInput=CreateFrame('Frame');P.browseInput:Show();P.browseKeys=nil
P:ReleaseUnusedControls()
assert(not bindings.PAD2 and not bindings.PADDUP and not P.browseInput:IsShown())
P.browseInput=panel
P:ReleaseUnusedControls();assert(bindings.PAD1.owner==other)
ClearOverrideBindings(other)
P:Open();P:ReleaseUnusedControls();assert(P.open and bindings.PAD1.owner==P.keyboardOwner)
P:Close();assert(not bindings.PAD1 and #sent==0 and reloads==0)
""")
import re
for path in (test.parents[1]/'PadChat').glob('*.lua'):
 assert not re.search(r'\b(?:ReloadUI|C_UI[.]Reload)\s*[(]',path.read_text(encoding='utf-8-sig')),path.name
print('Reload path checks passed with mocked click and combat boundaries')
