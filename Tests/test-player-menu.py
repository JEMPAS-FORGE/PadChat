"""Offline menu focus and recovery. Never send input to a running client."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(src)}
script=src.read_text(encoding='utf8').split("l.execute('''\nP:InitDB()")[0]
script=script.replace('l.execute(fixture)',"""l.execute(fixture)
l.execute('''
EventRegistry={}
function EventRegistry:RegisterCallback(event,fn,owner)
 self[event]=function(menu)fn(owner,menu)end
end
''')""")
exec(script,env)
env['l'].execute(r'''
P:InitDB()
local o=P.openBindingOwner
o.scripts.OnEvent(o,'PLAYER_LOGIN')
local function tick() clock=clock+.1;o.scripts.OnUpdate(o,.1) end
local show,close=EventRegistry['MenuProxy.OnShow'],EventRegistry['MenuProxy.OnClose']
local menu,sub={},{}
local saved=P.db.bindings.keyboard
local original=ClearOverrideBindings
local writes=0
function ClearOverrideBindings(owner)
 assert(owner~=menu and owner~=sub and not combat)
 writes=writes+1;original(owner)
end
P:Open();P:RememberVoiceChannel('WHISPER','Stranger-Realm');P:SetText('keep me')
P:BeginPhysicalTyping();assert(P.open and focus==P.typeBox and bindings.PAD1)
local before=writes
show(menu);assert(P:StudioModal() and writes==before)
tick();assert(not focus and not P.open and not bindings.PAD1 and not bindings.PAD2 and not bindings.PADDUP)
assert(P:GetText()=='keep me' and not P.keyboardDispatch and #sent==0)
show(sub);close(menu);tick()
PadChat_Toggle();P:ShowOptions()
assert(P:StudioModal() and not P.open and not P.optionBindingsActive)
close(sub);tick();assert(not P:StudioModal() and not P.open)
P:ShowOptions();assert(P.optionBindingsActive and bindings.PAD2)
P.pendingOptions.keyboard='F8'
show(menu);tick()
assert(not P.optionsFrame:IsShown() and not bindings.PAD2 and P.pendingOptions.keyboard=='F8')
close(menu);tick();assert(not bindings.PAD1 and not P.open)
-- The native gamepad owner and an unrelated add-on must keep their keys.
bindings.PAD1={owner=menu,name='NativeSelect'}
bindings.PAD2={owner=sub,name='OtherCancel'}
GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=menu}}
Menu={IsMenuProxy=function(f)return f==menu end}
tick();assert(P:NativeMenuOpen())
GamepadMode.FrameControlsManager.focusedFrame=nil;tick()
DropDownList1={IsShown=function()return true end}
tick();assert(P:StudioModal())
DropDownList1=nil;tick()
assert(bindings.PAD1.owner==menu and bindings.PAD2.owner==sub)
combat=true;before=writes;show(menu);tick();SlashCmdList.PADCHAT('release')
assert(writes==before);close(menu);combat=false;tick()
bindings.PAD1=nil;bindings.PAD2=nil
P:Open();assert(P.open and bindings.PAD1)
SlashCmdList.PADCHAT('release');tick()
assert(not P.open and not bindings.PAD1 and not bindings.PAD2 and P.db.bindings.keyboard==saved)
assert(#sent==0 and P:GetText()=='keep me' and not focus)
print('PASS player menu, submenus, native focus, draft, combat, settings and release')
''')
