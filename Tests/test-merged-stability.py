"""Local build. No actual game, microphone, chat or purchases."""
from pathlib import Path
root = Path(__file__).resolve().parents[1]
src = root/'Tests/test-options-experience.py'
env = {'__file__':str(src)}
exec(src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0], env)
env['l'].execute("""
P:InitDB()
local function fire(...) P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,...) end
P.db.controllerBlockSeen=true
fire('ADDON_LOADED','PadChat')
fire('PLAYER_LOGIN')
P:Open();P:SetText('keep');P:Close()
local mt=getmetatable(P.frame)
local available=true
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return available and self.enabled end
local writes=0
local function count() writes=writes+1 end
SetOverrideBindingClick=count;SetOverrideBinding=count;ClearOverrideBindings=count
AuctionHouseFrame={IsVisible=function() return true end}
-- The frame may be visible before SHOW or still be visible after CLOSED.
P:Open();assert(not P.open and writes==0,'opening during panel handoff bound gameplay controls')
fire('AUCTION_HOUSE_SHOW')
P:ShowOptions()
local f=P.optionsFrame
assert(f:IsShown() and writes==0 and f.enabled,'options took the controller')
local function down(k) f.scripts.OnGamePadButtonDown(f,k) end
local function up(k) f.scripts.OnGamePadButtonUp(f,k) end
local function hit(k) down(k);up(k) end
up('PAD2');assert(f:IsShown())
down('PAD2');fire('GAME_PAD_ACTIVE_CHANGED',false);fire('GAME_PAD_ACTIVE_CHANGED',true);up('PAD2')
assert(f:IsShown())
hit('PADDRIGHT');hit('PAD1');assert(P.uxPage=='Voice')
hit('PAD2');assert(not f:IsShown() and not f.enabled and writes==0)
P:ShowOptions();P:StageControllerPair('voice','LTRIGGER','RSTICK')
assert(P:UXDirty());P:UXSaveReload();assert(not P.uxModal and not P.reloadPrompt and writes==0)
f:Hide();assert(f:IsShown() and f.enabled and P.uxModal and writes==0)
P.uxModal.index=2;hit('PAD1');assert(not f:IsShown() and not f.enabled and writes==0)
available=false;P:ShowOptions();assert(not f:IsShown() and not f.enabled and writes==0)
available=true;P:ShowOptions();assert(f:IsShown() and f.enabled)
down('PAD1');combat=true;fire('PLAYER_REGEN_DISABLED')
assert(not f:IsShown() and P.releaseSettingsPending and not P.settingsPress)
combat=false;fire('PLAYER_REGEN_ENABLED')
assert(not f.enabled and not P.releaseSettingsPending and writes==0)
fire('AUCTION_HOUSE_CLOSED');P:Open();assert(not P.open and writes==0)
assert(P:GetText()=='keep')
""")
print('PASS auction entry, exit, private options, controller transfer, pending edits and refused capture')
