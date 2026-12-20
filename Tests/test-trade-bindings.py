from pathlib import Path
src=Path(__file__).with_name('test-review.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('for source in (local,):')[0],env)
lua=env['load_addon'](env['local'])
lua.execute('''
local o=P.openBindingOwner
local function ev(f,e) f.scripts.OnEvent(f,e) end
local calls,queue=0,{}
for _,name in ipairs({'SetOverrideBinding','SetOverrideBindingClick','ClearOverrideBindings'}) do
 local original=_G[name]
 _G[name]=function(...) calls=calls+1;return original(...) end
end
C_Timer.After=function(_,fn) table.insert(queue,fn) end
local function flush() local old=queue;queue={};for _,fn in ipairs(old) do fn() end end
local function tick() o.scripts.OnUpdate(o,.04) end
ev(o,'GROUP_ROSTER_UPDATE');flush()
assert(calls==0,'Roster update rewrote bindings: '..calls)
ev(P.pttOwner,'CHAT_MSG_WHISPER');flush()
assert(calls==0,'Whisper rewrote bindings')
ev(o,'GAME_PAD_CONNECTED');ev(P.pttOwner,'PLAYER_ENTERING_WORLD')
ev(o,'TRADE_SHOW');flush();tick()
assert(calls==0,'Pending timer wrote into trade')
TradeFrame={IsVisible=function() return true end}
ev(o,'GAME_PAD_CONNECTED');ev(o,'GROUP_ROSTER_UPDATE');ev(P.pttOwner,'PLAYER_ENTERING_WORLD')
flush();tick();assert(calls==0)
ev(o,'TRADE_CLOSED');tick();assert(calls==0,'Still visible')
TradeFrame=nil;combat=true;tick();assert(calls==0,'Combat')
combat=false;tick();flush()
assert(calls>0 and bindings['CTRL-SHIFT-F1'] and bindings['CTRL-SHIFT-F2'] and not P.tvActionFailed)
local done=calls
tick();flush();tick();assert(done==calls,'Repeated refresh')
assert(#sent==0)
''')
print('PASS roster, whisper, queued timers, trade visibility, combat and deferred controller refresh')
