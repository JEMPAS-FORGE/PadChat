"""Exercise the installed binding declaration and context ownership lifecycle."""
from pathlib import Path
import runpy
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
lua = runpy.run_path(str(root / 'Tests/test-runtime.py'))['l']
action = ET.parse(root / 'PadChat/Bindings.xml').find(".//Binding[@name='PADCHAT_VOICE_R3']")
assert action.get('bindingContext') == 'GamepadModeInGameCore'
assert action.get('runOnUp') == 'true'
lua.globals().dispatchVoice = lua.eval('function(keystate) ' + action.text + ' end')
lua.execute("""
local voice='PADCHAT_VOICE_R3'
local ping='TOGGLEPINGSYSTEM'
local key='SHIFT-PADRSTICK'
local ctx=9
local map={PADRSTICK=ping,PAD1='INTERACTTARGET',PAD2='ACTIONBUTTON1'}
local writes=0
local active=true
local deny=false
Enum={BindingContext={GamepadModeInGameCore=ctx}}
C_KeyBindings={GetBindingContextForAction=function(action) return ctx end,
 IsBindingContextActive=function() return active end}
GAMEPAD_MOD_LEFT='SHIFT';GAMEPAD_MOD_RIGHT='CTRL'
function GetBindingKey(action,over,context)
 if action=='GAMEPADLEFTMOD' and context==ctx then return 'PADLTRIGGER' end
 if action=='GAMEPADRIGHTMOD' then return 'PADRTRIGGER' end
 if action==ping then return 'PADRSTICK',map[key]==ping and key or nil end
end
function GetBindingAction(k,over,context)
 if over and bindings[k] then return bindings[k].name end
 if over and k==key then return ping end -- model a separate temporary input route
 if context==ctx then return map[k] or (k==key and ping) or '' end
 return ''
end
function SetBinding(k,action,context)
 assert(not combat and k==key and context==ctx)
 if deny then return false end
 writes=writes+1;map[k]=action;return true
end
local s=P.db.voiceOptions
s.enabled=true;s.pad='RSTICK';s.padMod='LTRIGGER';s.autoDefault=nil
P:ApplyVoiceBindings()
assert(map[key]==voice and map.PADRSTICK==ping and GetBindingAction(key,true,ctx)==voice)
assert(GetBindingAction('PADRSTICK',true,ctx)==ping and not bindings.PADRSTICK)
local function dispatch(k,edge)
 local action=GetBindingAction(k,true,ctx)
 if action==voice then dispatchVoice(edge);return 'voice' end
 return action
end
for _,edge in ipairs({'down','up'}) do
 assert(dispatch(key,edge)=='voice' and P.lastVoiceR3Edge==edge)
 assert(dispatch('PADRSTICK',edge)==ping)
end
dispatchVoice('down');assert(P.lastVoiceR3Edge=='down')
dispatchVoice('up');assert(P.lastVoiceR3Edge=='up')
P:ApplyVoiceBindings();assert(writes==1)
active=false;P:RefreshR3Context();assert(writes==1)
s.enabled=false;combat=true;P:RefreshR3Context();assert(writes==1)
combat=false;P:RefreshR3Context();assert(map[key]==nil and writes==2)
active=true;s.enabled=true;map[key]=ping;P:RefreshR3Context()
assert(map[key]==voice and P.db.r3ContextBinding.restorePing)
s.pad='SHARE';P:RefreshR3Context();assert(map[key]==ping)
map[key]='ACTIONBUTTON2';s.pad='RSTICK';P:RefreshR3Context()
assert(map[key]=='ACTIONBUTTON2')
map[key]=nil;P:RefreshR3Context();map[key]='ACTIONBUTTON3';s.enabled=false
P:RefreshR3Context();assert(map[key]=='ACTIONBUTTON3')
s.enabled=true;map[key]=nil;deny=true;P:RefreshR3Context()
assert(map[key]==nil and map.PADRSTICK==ping)
assert(map.PAD1=='INTERACTTARGET' and map.PAD2=='ACTIONBUTTON1')
-- WoW can reload bindings after login. The addon must yield to an explicit
-- player remap, and must only reclaim an available modified chord.
local owner
for _,frame in pairs(widgets) do if frame.events and frame.events.UPDATE_BINDINGS then owner=frame end end
assert(owner)
deny=false;P.r3FailedKey=nil;map[key]=nil;P:ApplyVoiceBindings()
map[key]='ACTIONBUTTON3';owner.scripts.OnEvent(owner,'UPDATE_BINDINGS')
assert(map[key]=='ACTIONBUTTON3' and not bindings[key])
local ev=P.openBindingOwner.scripts.OnEvent
ev(P.openBindingOwner,'GAME_PAD_ACTIVE_CHANGED',false)
local before=writes
map[key]=nil;owner.scripts.OnEvent(owner,'UPDATE_BINDINGS')
assert(writes==before and map[key]==nil and not bindings[key])
ev(P.openBindingOwner,'GAME_PAD_ACTIVE_CHANGED',true)
assert(map[key]==voice and bindings[key].name==voice and not bindings.PADRSTICK)

""")
print('PASS: modified R3 context, both binding edges, ordinary controls, reapply, '
      'combat deferral, changed shortcut, remaps, refusal and exact prior binding restoration.')
