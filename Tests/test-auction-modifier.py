"""Do not write an R3 override from the crossbar hook while native ownership is changing."""
from pathlib import Path
import hashlib
root=Path(__file__).resolve().parents[1]
src=root/'Tests/test-physical-r3.py'
manager=root/'API/InputBindingStack-InputBindingManager.lua'
assert hashlib.sha256(manager.read_bytes()).hexdigest()=='cc6a80ad885c329d98d330bef8442fe093e75cfc86c9054b8774d507f5ffd518'
prefix=src.read_text().split("assert(writes==0,'PadChat registered")[0]
body="""
GamepadSharedUtility={BindingStack={}}
function InGlue() return false end
function InputUtil.RegisterForInterfaceTransitions() end
function InputUtil.RegisterGamepadInit() end
function InputUtil.RegisterGamepadUninit() end
"""+manager.read_text().replace(chr(92),chr(92)*2)+(root/'Tests/Fixtures/phase2-r3.lua').read_text()+'""")'
for recovery in (False,True):
 env={'__file__':str(src)}
 trial=prefix.replace('P:ApplyVoiceBindings()', 'P.nativeIsolation='+str(recovery).lower()+';P:ApplyVoiceBindings()')
 exec(compile(trial+body,str(src),'exec'),env)
 row=dict(env['lua'].globals().report)
 assert row.pop('reacquired')==30 and not any(row.values()),row
print('PASS 60 mixed-input returns with a held trigger, modifier timing, R3 alone and voice chord')
