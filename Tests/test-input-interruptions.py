"""Reproduce interrupted presses against independent Lua 5.1 client sessions."""
from pathlib import Path

def fixture(name, stop):
    src = Path(__file__).with_name("test-"+name+".py")
    env = {"__file__":str(src)}
    prefix, _ = src.read_text(encoding="utf8").split(stop,1)
    exec(compile(prefix,str(src),"exec"),env)
    return env

def navigation():
    return fixture("forever-navigation","stage('cases')")["lua"]

def settings():
    src=Path(__file__).with_name("test-merged-stability.py")
    body=src.read_text().split("up('PAD2');assert")[0]
    exec(compile(body+"""
down('PAD2');fire('AUCTION_HOUSE_CLOSED');up('PAD2')
assert(f:IsShown(),'release closed settings across auction exit')
down('PAD2');fire('AUCTION_HOUSE_SHOW');up('PAD2')
assert(f:IsShown(),'release closed settings across auction entry')
hit('PAD2');assert(not f:IsShown() and not f.enabled and writes==0)
\"\"\")""",str(src),'exec'),{'__file__':str(src)})

setup="""
P.db.marketOnClick=true
visitAuction('SHOW');mgr:FrameShown(AH)
nativeBlur();click(Search)
local cross=false
function IsKeyDown(k) return k=='PAD1' and cross end
function GetMouseFoci()return {Search}end
local function press(k)local s=P.browseInput;s.scripts.OnGamePadButtonDown(s,k)end
local function release(k)local s=P.browseInput;s.scripts.OnGamePadButtonUp(s,k)end
tick()
"""
cases={
"cross":"""
cross=true;tick();nativeClick()
event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true)
cross=false;tick();assert(not P.open,'stale Cross reopened Search')
""",
"mouse":"""
event('GAME_PAD_ACTIVE_CHANGED',false)
event('GLOBAL_MOUSE_DOWN','LeftButton');Search:MouseDown()
event('GAME_PAD_ACTIVE_CHANGED',true)
event('GLOBAL_MOUSE_UP','LeftButton');tick()
assert(not P.open,'old mouse gesture opened Search after gamepad took over')
""",
"changed":"""
PadChat_Toggle();P:SetText('ore');press('PADFORWARD')
P:SetText('herb');release('PADFORWARD')
assert(Search.text=='' and P.open and P:GetText()=='herb','confirmed new draft with an old press')
press('PADFORWARD');release('PADFORWARD');assert(Search.text=='herb' and not P.open)
""",
"trade":"""
PadChat_Toggle();P:SetText('ore');press('PADFORWARD')
event('TRADE_SHOW');event('TRADE_CLOSED');release('PADFORWARD')
assert(Search.text=='','old press survived trade')
""",
"firstMouse":"""
event('GLOBAL_MOUSE_DOWN','LeftButton');event('GAME_PAD_ACTIVE_CHANGED',false)
Search:MouseDown();event('GLOBAL_MOUSE_UP','LeftButton');tick()
assert(P.open and P.searchField.box==Search,'first mouse click lost')
""",
}
failed=[]
for name,body in cases.items():
    try:
        navigation().execute(setup+body+"\nverifyNoDelivery()",name="@"+name)
    except Exception as e:
        failed.append(name)
        print(str(e).splitlines()[0])
try:
    settings()
except Exception as e:
    failed.append("settings")
    print(str(e).splitlines()[0])
assert not failed,failed
print("PASS interrupted Cross, mouse handoff, changed draft, trade, first click and settings")
