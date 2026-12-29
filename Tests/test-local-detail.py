"""Exercise the local-only setting on startup. Never write a locked or secure CVar."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-handoff.py')
body=src.read_text(encoding='utf8').split('assert(#sent==sentBefore)')[0]
body+="""
local v,locked,secure,readonly,count='0',false,false,false,0
C_CVar={
 GetCVarInfo=function(key) assert(key=='taintLog');return v,'0',false,false,locked,secure,readonly end,
 SetCVar=function(key,value) assert(key=='taintLog');v=value;count=count+1;return true end
}
local function start() o.scripts.OnEvent(o,'ADDON_LOADED','PadChat') end
start();assert(count==1 and v=='2')
start();assert(count==1)
v='0';locked=true;start();locked=false;secure=true;start();secure=false;readonly=true;start();readonly=false
combat=true;start();combat=false
assert(count==1)
C_Timer.After=function(_,f) f() end
SlashCmdList.PADCHAT('log off');start();assert(count==1 and v=='0')
SlashCmdList.PADCHAT('log on');assert(count==2 and v=='2')
SlashCmdList.PADCHAT('log off');assert(count==3 and v=='0')
start();assert(count==3 and #sent==sentBefore)
\"\"\"
"""
exec(compile(body+src.read_text(encoding='utf8').split('assert(#sent==sentBefore)')[1].split('\n',2)[2],str(src),'exec'),{'__file__':str(src)})
