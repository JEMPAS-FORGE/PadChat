"""Replay the warning above Settings with and without combat. Offline only."""
from pathlib import Path
src = Path(__file__).with_name("test-reload.py")
env = {"__file__":str(src)}
exec(src.read_text(encoding="utf8").split('l.execute(r"""')[0],env)
env["l"].execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:ShowOptions();P:UXSetPage('Controls')
local function expect(reason)
 assert(not P:ReloadReady() and not P:ShowReloadPrompt())
 local message=P.voiceInfo:GetText()
 assert(message:find(reason,1,true),message)
 assert(not P.reloadPrompt or not P.reloadPrompt:IsShown())
 assert(P.optionsFrame:IsShown() and reloads==0)
end
local popup=CreateFrame('Frame')
popup:Show();StaticPopup1=popup
function popup:IsVisible() return self:IsShown() end
combat=false;expect('popup')
assert(not P.voiceInfo:GetText():find('combat') and popup:IsShown())
combat=true;expect('combat lockdown');combat=false;expect('popup')
StaticPopup1=nil;GamepadMode={PopupHandler={visiblePopups={popup}}};expect('popup')
GamepadMode=nil
local box=CreateFrame('EditBox');box:SetFocus();expect('text box')
assert(GetCurrentKeyBoardFocus()==box);box:ClearFocus()
P.voiceCapture=true;expect('shortcut');P.voiceCapture=false
P.voiceWordsEditing=true;expect('voice words');P.voiceWordsEditing=false
P.directVoicePending={};expect('dictation');P.directVoicePending=nil
SecureTransferDialog=popup;expect('transfer');SecureTransferDialog=nil
local trade=P.TradeActive;P.TradeActive=function()return true end;expect('trade');P.TradeActive=trade
assert(P:ReloadReady() and P:ShowReloadPrompt())
local f=P.reloadPrompt
StaticPopup1=popup
f.confirm.scripts.PreClick(f.confirm,'LeftButton')
assert(f.confirm.attrs.macrotext1=='' and f.note:GetText():find('popup') and popup:IsShown())
StaticPopup1=nil
f.confirm.scripts.PreClick(f.confirm,'LeftButton')
assert(f.confirm.attrs.macrotext1=='/reload' and reloads==0)
print('PASS distinct blockers, combat priority, confirmation recheck, no auto-reload')
""")
