"""Long-lived Lua state, mixed native input, and delayed synthetic voice packets."""
from pathlib import Path
import urllib.parse
import zlib

src=Path(__file__).with_name("test-forever-navigation.py")
env={"__file__":str(src)}
exec(compile(src.read_text(encoding="utf8").split("stage('cases')")[0],str(src),"exec"),env)
lua=env["lua"]

lua.execute("""
local cross=false
-- The short fixtures dispatch timers immediately. Here they can spill into
-- a later visit or the quiet period after the last panel has disappeared.
local queue={}
function C_Timer.After(dt,fn) queue[#queue+1]={at=clock+dt,fn=fn} end
local frameTick=tick
function tick()
 frameTick()
 local pending=queue;queue={}
 for _,timer in ipairs(pending) do
  if clock>=timer.at then timer.fn() else queue[#queue+1]=timer end
 end
 assert(#queue<50,'unbounded timer backlog')
end
local function guard(fn)
 return function(owner,...)
  if owner~=UIParent then
   assert(not P.auctionOpen and AH.hidden and not mgr.isUIFocused and not InCombatLockdown(),'binding write during handoff')
  end
  return fn(owner,...)
 end
end
SetOverrideBinding=guard(SetOverrideBinding)
SetOverrideBindingClick=guard(SetOverrideBindingClick)
ClearOverrideBindings=guard(ClearOverrideBindings)
function IsKeyDown(k)return k=='PAD1' and cross end
function GetMouseFoci()return {Search}end
local function down(k)local s=P.browseInput;s.scripts.OnGamePadButtonDown(s,k)end
local function up(k)local s=P.browseInput;s.scripts.OnGamePadButtonUp(s,k)end
P.db.marketOnClick=true
local function visit(i)
 AH.hidden=false
 visitAuction('SHOW');mgr:FrameShown(AH)
 nativeBlur();AuctionHouseSearchBoxMixin.Reset(Search)
 click(Search)
 if i%3==0 then
  event('GAME_PAD_ACTIVE_CHANGED',false)
  event('GLOBAL_MOUSE_DOWN','LeftButton');Search:MouseDown();event('GLOBAL_MOUSE_UP','LeftButton');tick()
  event('GAME_PAD_ACTIVE_CHANGED',true)
 elseif i%3==1 then
  tick();cross=true;tick();nativeClick();cross=false;tick()
 else
  clock=clock+.25;PadChat_Toggle()
 end
 assert(P.open and P.searchField.box==Search and P.browseKeys,'missing keyboard')
 local mode=i%10
 local expected=''
 P:SetText('ore '..i)
 if mode==9 then
  down('PADDDOWN');assert(P.repeatAction)
 else
  down('PADFORWARD')
 end
 if mode==0 then expected='ore '..i
 elseif mode==1 then event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true)
 elseif mode==2 then mgr:HandlePopupShown(popup)
 elseif mode==3 then combat=true;event('PLAYER_REGEN_DISABLED');combat=false;event('PLAYER_REGEN_ENABLED')
 elseif mode==4 then expected='manual';Search:SetText(expected)
 elseif mode==5 then event('GAME_PAD_DISCONNECTED');event('GAME_PAD_CONNECTED')
 elseif mode==6 then visitAuction('CLOSED');visitAuction('SHOW')
 elseif mode==7 then event('TRADE_SHOW');event('TRADE_CLOSED')
 elseif mode==8 then P:SetText('changed')
 else event('GAME_PAD_ACTIVE_CHANGED',false);event('GAME_PAD_ACTIVE_CHANGED',true);assert(not P.repeatAction) end
 up(mode==9 and 'PADDDOWN' or 'PADFORWARD')
 if mode==2 then mgr:HandlePopupHide(popup) end
 assert(Search.text==expected,'bad write')
 if mode==0 then assert(not P.open,'apply left keyboard open') end
 nativeBlur();mgr:FrameHidden(AH);AH.hidden=true;visitAuction('CLOSED')
 if i%7==0 then visitAuction('CLOSED') end
 tick()
 if i%12==0 then for j=1,10 do tick() end end
 assert(not P.open and not P.searchField and not P.browseKeys and not P.repeatAction and not P.releaseBrowsePending,'leaked state')
 assert(P:GetText()=='old draft' and not P.tool and not P.keyboardBindingsActive,'draft or binding')
 assert(stack.currentCoreBindingActive and not nav.bindingActive and not mgr.isUIFocused,'native stack')
 assert(#P.db.auctionTrace<=96 and #(P.db.coreTransitions or {})<=32,'trace size')
 assert(keyboardWrites==0,'keyboard override')
 verifyNoDelivery()
end
for i=1,1200 do
 local ok,err=pcall(visit,i)
 if not ok then error('cycle '..i..' '..err) end
end
-- Let the last delayed notifications expire over five idle seconds.
for i=1,125 do tick() end
assert(#queue==0 and not P.tradeBindingPending and not P.modeCheckPending,'unresolved timer or deferred binding')
assert(not P.open and not P.browseKeys and stack.currentCoreBindingActive and keyboardWrites==0)
verifyNoDelivery()
print('PASS 1200 auction cycles, 120 deliberate fills, targeting callbacks',targetCalls)
""",name="@mixed-soak")

# Exercise the handoff from probe to receipt using only generated input.
src=src.with_name("test-auction-navigation.py")
env={"__file__":str(src)}
exec(compile(src.read_text(encoding="utf8").split("tap('PADRSHOULDER')")[0]+"""
Search=b;visitAuction=visit
function verifyNoDelivery() assert(attempts==0 and #sent==initial and #deliveries==0) end
P:RememberVoiceChannel('SAY')
\"\"\")""",str(src),"exec"),env)
lua=env["lua"]
for i in range(240):
    marker=lua.execute("""
    clock=clock+.4
    if not P.open then visitAuction('SHOW');PadChat_Toggle() end
    assert(P.open and P.searchField and Search.text=='')
    P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
    assert(P.directVoiceToken)
    return P.pttBox:GetText()
    """)
    token,route,_=marker.removeprefix("CKPTT_READY3:").split(";")
    assert route.startswith("/search ")
    words="herb "+str(i)
    checksum=zlib.adler32((route+"\n"+words).encode())
    packet=f"PCVD1;1;{token};{route};{urllib.parse.quote(words)};{checksum}"
    lua.execute("""
    local packet,mode,words=...
    P:ReceiveDirectVoice(packet);assert(P.directVoicePending);P:PTTReleaseFocus()
    local function fire(evt) local o=P.openBindingOwner;o.scripts.OnEvent(o,evt) end
    if mode==1 then visitAuction('CLOSED');visitAuction('SHOW')
    elseif mode==2 then P:SetText('typed')
    elseif mode==3 then clock=clock+10
    elseif mode==4 then combat=true;fire('PLAYER_REGEN_DISABLED');combat=false;fire('PLAYER_REGEN_ENABLED')
    elseif mode==5 then fire('TRADE_SHOW');fire('TRADE_CLOSED') end
    P:CommitDirectVoice();P:CommitDirectVoice()
    assert(Search.text==(mode==0 and words or ''),'wrong voice delivery '..mode)
    if mode==2 then assert(P:GetText()=='typed') end
    P:AbortDirectVoice();P:Close();visitAuction('CLOSED')
    assert(P:GetText()=='old draft' and not P.directVoiceToken and not P.directVoicePending and not focus)
    verifyNoDelivery();Search:SetText('')
    """,packet,i%6,words,name="@voice-soak")
print("PASS 240 synthetic deliveries, 40 accepted, 200 interrupted, duplicate commits")
