"""Offline regression cases for native menus, protected action reports and focus changes."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
root=Path(__file__).resolve().parents[1]
fixture=(root/'Tests/Fixtures/options-runtime.lua').read_text(encoding='utf-8-sig')
fixture=fixture.replace('name=name,scripts={},attrs={}','name=name,scripts={},attrs={},shown=true')
fixture=fixture.replace("'SetJustifyH'", "'SetJustifyH','SetJustifyV'")
addon=root/'PadChat'
sources=[(addon/line).read_text(encoding='utf8') for line in (addon/'PadChat.toc').read_text().splitlines() if line.endswith('.lua')]
cases={
'native controller group still changing':"""
local mgr={currentCoreBindingActive=true,bindingSetStack={{treatBindsAsCore=false}}}
GamepadSharedUtility={InputBindingManager=mgr}
local writes=0
local real=SetOverrideBindingClick
function SetOverrideBindingClick(...) writes=writes+1;return real(...) end
P:Open();P:ShowOptions();assert(not P.open and not P.optionBindingsActive and writes==0)
assert(not P:ShowReloadPrompt())
mgr.currentCoreBindingActive=false;mgr.bindingSetStack={}
P:Open();P:ShowOptions();assert(not P.open and not P.optionBindingsActive and writes==0)
mgr.currentCoreBindingActive=true
P:Open();assert(P.open and writes>0)
P:Close()
mgr.bindingSetStack={{treatBindsAsCore=false}};mgr.currentCoreBindingActive=false
P:Open();assert(P.open);P:Close()
mgr.assumeCoreBindingsUsable=true;mgr.currentCoreBindingActive=true
P:Open();assert(P.open);P:Close()
""",
'distinguish focus, Back and blocked retries':"""
P.db.detailDisabled=nil
fire('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
fire('ADDON_ACTION_BLOCKED','PadChat','SpellStopCasting()')
fire('ADDON_ACTION_BLOCKED','PadChat','SpellStopTargeting()')
fire('ADDON_ACTION_BLOCKED','PadChat','SpellStopTargeting()')
local reports=P.db.otherControllerReports
assert(#reports==3 and reports[2].action=='SpellStopCasting' and reports[3].count==2)
assert(P.db.lastBlockedAction=='SetPreferredGamepadInteractTarget()')
flush();tick()
assert(not P.open and not P.optionsFrame and not bindings.PAD1)
""",
'no restore of focus during UI transition':"""
GamepadSharedUtility={InputBindingManager={currentCoreBindingActive=true,bindingSetStack={{}}}}
P:PrepareVoiceProbe();assert(not P.voiceProbeToken and not focus)
assert(not P:ControllerInputStable())
GamepadSharedUtility.InputBindingManager.bindingSetStack={}
assert(P:ControllerInputStable())
""",
'blocked settings':"""
P:ShowOptions();P:BeginVoiceCapture();assert(P.voiceCapture and bindings.PAD2)
fire('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
assert(P.tvActionFailed)
flush();tick()
assert(not P.voiceCapture and not P.optionsFrame:IsShown() and not bindings.PAD2)
assert(not bindings.ESCAPE and not bindings.PAD1)
""",
'blocked reload':"""
assert(P:ShowReloadPrompt() and bindings.PAD2)
fire('ADDON_ACTION_FORBIDDEN','PadChat','SpellStopCasting()')
flush();tick()
assert(P.tvActionFailed and not P.reloadPrompt:IsShown() and not bindings.PAD1 and not bindings.ESCAPE)
""",
'combat menu':"""
assert(P:ShowReloadPrompt())
local old=P.reloadPrompt.Hide
function P.reloadPrompt:Hide() assert(not combat,'insecure Hide on a protected prompt');old(self) end
combat=true
EventRegistry['MenuProxy.OnShow']({})
tick()
combat=false;fire('PLAYER_REGEN_ENABLED')
assert(not P.reloadPrompt:IsShown())
""",
'menu hidden without close':"""
local m,s={},{}
EventRegistry['MenuProxy.OnShow'](m);EventRegistry['MenuProxy.OnShow'](s);tick()
assert(P:NativeMenuOpen())
EventRegistry['MenuProxy.OnHide'](s);assert(P:NativeMenuOpen())
EventRegistry['MenuProxy.OnHide'](m);tick();assert(not P:NativeMenuOpen())
""",
'main menu interrupts dirty options':"""
P:ShowOptions();P.pendingOptions.keyboard='F8';P:BeginVoiceCapture()
GameMenuFrame={IsShown=function()return true end}
tick();assert(not P.voiceCapture and not P.optionBindingsActive and not bindings.PAD1 and not bindings.PAD2)
assert(P.pendingOptions.keyboard=='F8' and P.db.bindings.keyboard~='F8')
P:ShowOptions();assert(not P.optionsFrame:IsShown())
GameMenuFrame=nil;tick();P:ShowOptions();assert(P.optionsFrame:IsShown() and P.pendingOptions.keyboard=='F8')
""",
'map interrupts whisper':"""
P:Open();P:RememberVoiceChannel('WHISPER','Test-Realm');P:SetText('keep this draft')
WorldMapFrame={IsVisible=function()return true end}
tick()
assert(not P.open and not bindings.PAD1 and not bindings.PAD2 and P:GetText()=='keep this draft')
PadChat_Toggle();assert(not P.open)
WorldMapFrame=nil;tick();P:Open();assert(P.open and P:GetText()=='keep this draft')
""",
'zone transition':"""
P:Open();P:SetText('hold');fire('PLAYER_LEAVING_WORLD');tick()
assert(not P.open and not bindings.PAD1 and not bindings.ESCAPE and P:GetText()=='hold')
fire('PLAYER_ENTERING_WORLD');flush();tick();assert(not P.open)
""",
}
bag_fixture="""
padStyle=true
InputUtil={IsGamepadUIEnabled=function() return padStyle end}
bag=CreateFrame('EditBox','BagItemSearchBox');BagItemSearchBox=bag
bag:SetText('ore');bag:Show()
function bag:IsObjectType(kind) return kind=='EditBox' end
function bag:IsVisible() return self:IsShown() end
function bag:IsEnabled() return true end
function bag:IsPassword() return false end
function bag:IsProtected() return false end
function bag:IsNumeric() return false end
function bag:IsMultiLine() return false end
function bag:GetMaxLetters() return 15 end
function bag:GetMaxBytes() return 0 end
function bag:GetCursorPosition() return 3 end
function bag:Insert() error('unexpected insert') end
function bag:HookScript() hooked=true end
changes=0
function bag:SetFocus() changes=changes+1;focus=self end
function bag:ClearFocus() changes=changes+1;focus=nil end
local take=P.pttBox.SetFocus
function P.pttBox:SetFocus()
 if focus==bag then changes=changes+1 end
 take(self)
end
focus=bag
function untouched()
 assert(focus==bag and changes==0 and bag:GetText()=='ore' and not P.open)
 assert(not P.voiceProbeToken and not P.voiceField and not bindings.PAD1)
end
"""
bag_cases={
'installed search handlers survive switching from pad to mouse':"""
Enum=Enum or {};Enum.InputDeviceInterfaceType={Mkb=0,Gamepad=1}
padStyle=false
fire('INPUT_DEVICE_INTERFACE_TRANSITION',0,1)
P:SetText('Keep this message')
PadChat_Toggle();untouched()
P:PrepareVoiceProbe();untouched();P:PreparePTT();untouched()
assert(not P:BeginVoiceField(bag));P:AbortDirectVoice();untouched()
P:BeginVoiceWords();P:SelectDiagnosticReport();untouched()
assert(P:GetText()=='Keep this message' and not P.voiceWordsEditing and not P.reportBox)
focus=nil;P:Open(bag,true);assert(P.open and not focus)
P:SetText('cloth');assert(P:ApplySearchField())
assert(not focus and changes==0 and bag:GetText()=='cloth')
""",
'controller enabled and disabled while a bag dictation is parked':"""
padStyle=false;assert(P:BeginVoiceField(bag))
assert(focus==P.pttBox);changes=0
Enum=Enum or {};Enum.InputDeviceInterfaceType={Mkb=0,Gamepad=1}
padStyle=true;fire('INPUT_DEVICE_INTERFACE_TRANSITION',1,0)
padStyle=false;fire('INPUT_DEVICE_INTERFACE_TRANSITION',0,1)
P:PTTReleaseFocus();P:AbortDirectVoice()
assert(not focus and changes==0 and not P.voiceField and bag:GetText()=='ore')
""",
'gamepad already active before the first bag visit':"""
fire('PLAYER_ENTERING_WORLD')
padStyle=false
P:Open(bag,true);untouched()
P:PrepareVoiceProbe();untouched()
""",
'mouse sessions still own normal focus without gamepad setup':"""
padStyle=false;Enum=Enum or {};Enum.InputDeviceInterfaceType={Mkb=0,Gamepad=1}
fire('INPUT_DEVICE_INTERFACE_TRANSITION',0,nil)
fire('GAME_PAD_CONNECTED')
P:Open(bag,true);assert(P.open and not focus)
P:SetText('cloth');assert(P:ApplySearchField() and bag:GetText()=='cloth')
""",
'native chat gains focus as voice transport opens':"""
focus=nil
local chat=CreateFrame('EditBox','ChatFrame1EditBox')
chat.chatFrame={editBox=chat,ClearGamepadFocus=function() end}
chat:SetText('unsent whisper')
local show=P.pttBox.Show
function P.pttBox:Show() show(self);focus=chat;opened=true end
P:PrepareVoiceProbe()
assert(opened and focus==chat and chat:GetText()=='unsent whisper')
assert(not P.voiceProbeToken and not P.pttBox:IsShown())
""",
'chat becomes controller owned while parking':"""
padStyle=false
local show=P.pttBox.Show
function P.pttBox:Show()
 show(self);bag.chatFrame={editBox=bag,ClearGamepadFocus=function() end}
end
assert(not P:BeginVoiceField(bag));P:AbortDirectVoice();untouched()
""",
'focused bag via controller or explicit search':"""
P:SetText('saved draft')
PadChat_Toggle();untouched()
assert(P.pttNotice:IsShown() and P.pttNotice.text:GetText():find('Circle'))
P:OpenSearch();untouched();P:Open(bag,true);untouched()
assert(P:GetText()=='saved draft')
""",
'focused bag dictation':"""
P:PrepareVoiceProbe();untouched()
assert(P.pttNotice:IsShown() and P.pttNotice.text:GetText():find('Circle'))
P:PreparePTT();untouched()
assert(not P.pttBox:IsShown())
""",
'bag gains focus as voice transport opens':"""
focus=nil
local show=P.pttBox.Show
function P.pttBox:Show() show(self);focus=bag;opened=true end
P:PrepareVoiceProbe();assert(opened);untouched()
assert(not P.pttBox:IsShown())
""",
'first auction purchase warning keeps context':"""
P.db.detailDisabled=nil
focus=nil;P.auctionOpen=true
P:TraceAuctionField('buy-quantity');clock=clock+2
fire('ADDON_ACTION_BLOCKED','PadChat','C_AuctionHouse.StartCommoditiesPurchase()')
local first=P.db.firstBlocks[1]
assert(first.buyStep=='buy-quantity' and first.buyStepAge==2 and first.bagGuardAge==nil)
assert(first.action=='C_AuctionHouse.StartCommoditiesPurchase()' and P.tvActionFailed)
""",
'no detailed recording when disabled':"""
P.db.detailDisabled=true;P:PollOpeningChord(.1);PadChat_Toggle();untouched()
P.auctionOpen=true;P:TraceAuctionField('view-native')
assert(not P.bagFocusAt and not P.bagGuardAt and not P.buyStepAt)
""",
'direct voice on native bag':"""
assert(not P:BeginVoiceField(bag));untouched()
P:WatchVoiceSearchBox(bag);assert(not hooked)
""",
'controller style activated before voice restore':"""
padStyle=false;assert(P:BeginVoiceField(bag));assert(focus==P.pttBox)
padStyle=true;changes=0
P:PTTReleaseFocus();P:AbortDirectVoice()
assert(not focus and changes==0 and not P.voiceField)
""",
'controller style activated before parking':"""
padStyle=false;assert(P:BeginVoiceField(bag));P:PTTReleaseFocus()
assert(focus==bag);padStyle=true;changes=0
assert(not P:ParkVoiceField());P:AbortDirectVoice();untouched()
""",
'keyboard and mouse UI':"""
padStyle=false;GamepadMode={FrameControlsManager={}}
P:Open();assert(P.searchField.box==bag and not focus)
P:SetText('herbs');assert(P:ApplySearchField() and bag:GetText()=='herbs')
""",
'controller highlight after Back':"""
focus=nil
GamepadMode={FrameControlsManager={isUIFocused=true,focusedFrame=bag}}
SmartNavigation={currentButton=bag}
PadChat_Toggle();assert(P.searchField and P.searchField.box==bag)
P:SetText('cloth');assert(P:ApplySearchField())
assert(not focus and changes==0 and bag:GetText()=='cloth')
""",
'bag focused while PadChat draft open':"""
focus=nil;P:Open(bag,true);assert(P.open)
P:SetText('cloth');focus=bag;P:ApplySearchField();untouched()
""",
'settings cannot evict controller chat':"""
local chat=CreateFrame('EditBox','ChatFrame1EditBox')
chat.chatFrame={editBox=chat,ClearGamepadFocus=function() end}
focus=chat;P:SelectDiagnosticReport();P:BeginVoiceWords()
assert(focus==chat and not P.voiceWordsEditing and not P.reportBox)
""",
'resume respects another editor opened by a callback':"""
padStyle=false;bag:SetText('')
bag.chatFrame={editBox=bag,IsVisible=function()return true end}
function bag:GetChatType() return 'SAY' end
function bag:GetCursorPosition() return 0 end
function bag:SetChatType() end
function bag:SetTellTarget() end
local take=P.pttBox.SetFocus
function P.pttBox:SetFocus() take(self);bag:Hide() end
local chat=CreateFrame('EditBox','ChatFrame2EditBox')
chat.chatFrame={editBox=chat,ClearGamepadFocus=function() end}
local show=bag.Show
function bag:Show() show(self);focus=chat end
assert(P:BeginVoiceField(bag));changes=0
P:PTTReleaseFocus();P:AbortDirectVoice()
assert(focus==chat and changes==0 and not P.voiceField)
""",
'settings input cannot evict bag search':"""
P:SelectDiagnosticReport();untouched()
P:BeginVoiceWords();untouched()
""",
'controller interface check unavailable':"""
InputUtil.IsGamepadUIEnabled=function() error('not ready') end
PadChat_Toggle();untouched()
InputUtil=nil;GamepadMode={FrameControlsManager={}}
P:PrepareVoiceProbe();untouched()
""",
'first block after leaving bag':"""
P.db.detailDisabled=nil
P:PollOpeningChord(.1);PadChat_Toggle()
focus=nil;clock=clock+4
fire('ADDON_ACTION_FORBIDDEN','PadChat','SetPreferredGamepadInteractTarget()')
local first=P.db.firstBlocks[1]
assert(first.bagFocusAge==4 and first.bagGuardAge==4)
clock=clock+1
fire('ADDON_ACTION_FORBIDDEN','PadChat','SpellStopCasting()')
assert(#P.db.firstBlocks==1 and first.bagGuardAge==4)
for _,v in pairs(first) do assert(v~='ore') end
""",
}
for name,body in bag_cases.items():cases[name]=bag_fixture+body
failures=[]
for name,body in cases.items():
    lua=LuaRuntime(unpack_returned_tuples=True)
    lua.execute(fixture)
    lua.execute("""
function GetBindingAction()return '' end
EventRegistry={}
function EventRegistry:RegisterCallback(e,fn,owner) self[e]=function(menu)fn(owner,menu)end end
""")
    for code in sources:lua.execute(code,'PadChat',lua.globals().P)
    lua.execute("""
P:InitDB()
local o=P.openBindingOwner
function fire(...) o.scripts.OnEvent(o,...) end
function tick() clock=clock+.1;o.scripts.OnUpdate(o,.1) end
fire('PLAYER_LOGIN')
local pending={}
function C_Timer.After(_,fn)pending[#pending+1]=fn end
function flush()local q=pending;pending={};for _,f in ipairs(q)do f()end end
""")
    try:lua.execute(body+"\nassert(#sent==0)")
    except Exception as exc:failures.append((name,str(exc).splitlines()[0]))
assert not failures,failures
print('PASS',len(cases),'controller guard cases')

# Run the actual Forever binding stack against the new guards, including
# the synchronous callback before currentCoreBindingActive is updated.
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute(fixture)
lua.execute("""
function GetBindingAction()return '' end
function InGlue() return false end
InputUtil={RegisterForInterfaceTransitions=function()end,RegisterGamepadInit=function()end,
 RegisterGamepadUninit=function()end,IsGamepadUIEnabled=function()return true end}
GamepadSharedUtility={BindingStack={}}
""")
lua.execute((root/'API/InputBindingStack-InputBindingManager.lua').read_text(encoding='utf8'))
for code in sources:lua.execute(code,'PadChat',lua.globals().P)
lua.execute("""
P:InitDB()
local o=P.openBindingOwner
o.scripts.OnEvent(o,'PLAYER_LOGIN')
local m=GamepadSharedUtility.InputBindingManager
local changes=0
m:BindToCoreBindingActive(function(active)
 changes=changes+1
 assert(not P:ControllerInputStable())
 P:Open();P:ShowOptions();P:PrepareVoiceProbe()
 assert(not P.open and not P.optionBindingsActive and not P.voiceProbeToken and not focus and not bindings.PAD1)
end)
for i=1,50 do
 local a={type='InputBindingSet',treatBindsAsCore=false,BindAll=function()end,
   RunOnBuried=function()end,Iterator=function()return pairs({})end}
 m:AddBindingSet(a);assert(P:ControllerInputStable())
 m:RemoveSet(a);assert(P:ControllerInputStable())
end
assert(changes==100 and #sent==0)
P:Open();assert(P.open);P:Close()
""")
print('PASS 100 synchronous Forever binding transitions')
