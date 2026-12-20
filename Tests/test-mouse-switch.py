from pathlib import Path
src=Path(__file__).with_name('test-review.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for source in (local,):')[0],env)
lua=env['load_addon'](env['local'])
lua.execute('''
local o=P.openBindingOwner
local count,queue=0,{}
local function input(active)
 for _,f in ipairs({o,P.pttOwner,P.batteryEvents}) do
  if f.events.GAME_PAD_ACTIVE_CHANGED then
   f.scripts.OnEvent(f,'GAME_PAD_ACTIVE_CHANGED',active)
  end
 end
end
C_GamePad={GetAllDeviceIDs=function() return {1} end,
 GetDeviceRawState=function() return {vendorID=1356} end}
P.db.controllerSetupSeen=true;P.db.bindings.keyboard='F9'
P.db.voiceOptions.pad='RSTICK';P.db.voiceOptions.padMod='LTRIGGER'
P:ApplyOpenBindings();P:ApplyVoiceBindings()
local initial={}
for k,v in pairs(bindings) do initial[k]=v end
assert(initial.F9 and initial['CTRL-SHIFT-F1'])
for _,name in ipairs({'SetOverrideBinding','SetOverrideBindingClick','ClearOverrideBindings'}) do
 local original=_G[name]
 _G[name]=function(...) count=count+1;return original(...) end
end
C_Timer.After=function(_,fn) table.insert(queue,fn) end
local function flush()
 local old=queue;queue={};for _,fn in ipairs(old) do fn() end
 o.scripts.OnUpdate(o,.04)
end
for i=1,10 do
 input(false);flush();input(true);flush()
end
print('Writes for 10 mouse/controller round trips: '..count)
assert(count==0,'Rewrote bindings on ordinary switch')
for k,v in pairs(initial) do assert(bindings[k]==v,k) end
assert(not P.tvActionFailed and #sent==0)
input(false);input(true);input(false);flush();assert(count==0)
input(true);flush();assert(count==0)
C_GamePad.GetDeviceRawState=function() return {vendorID=1118,productID=654} end
o.scripts.OnEvent(o,'GAME_PAD_CONNECTED',1);flush()
assert(count>0 and bindings.F9 and bindings['CTRL-SHIFT-F1'])
''')
print('PASS mouse/controller switching, delayed callbacks, shortcuts and hardware replacement')
