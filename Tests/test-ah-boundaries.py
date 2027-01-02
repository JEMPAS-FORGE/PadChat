"""Exercise data-only results, mixed controller input and reused frames in Forever."""
from pathlib import Path
src=Path(__file__).with_name("test-auction-navigation.py")
prefix=src.read_text(encoding="utf8").split("tap('PADRSHOULDER')")[0]
init="""
P:Close()
local o=P.openBindingOwner
local function event(...) o.scripts.OnEvent(o,...) end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
local function edge(k,dir) local s=P.browseInput; s.scripts['OnGamePadButton'..dir](s,k) end
local function hit(k) edge(k,'Down');edge(k,'Up') end
for i,row in ipairs(rows) do if row.itemKey then row.itemKey.itemID=i end end
a.SelectBrowseResult=forbidden
P.nativeIsolation=true
PadChat_Toggle()
"""
cases={
"native listing":"""
hit('PADRSHOULDER');hit('PAD1')
assert(attempts==0 and P.open and P:GetText()=='Item 13' and b.text=='')
""",
"lost release":"""
hit('PADRSHOULDER');edge('PADDDOWN','Down')
assert(P.repeatAction and P.tool.index==2)
event('GAME_PAD_ACTIVE_CHANGED',false)
assert(not P.repeatAction)
event('GAME_PAD_ACTIVE_CHANGED',true)
edge('PADFORWARD','Down');event('GAME_PAD_DISCONNECTED')
event('GAME_PAD_CONNECTED');edge('PADFORWARD','Up')
assert(b.text=='' and P.open)
""",
"physical release without button up":"""
local pad={buttons={true}}
C_GamePad={GetActiveDeviceID=function() return 8 end,GetDeviceMappedState=function() return pad end,
 ButtonBindingToIndex=function(key) if key=='PADDDOWN' then return 0 end end}
local function tick() clock=clock+.5;P.frame.scripts.OnUpdate(P.frame,.5) end
hit('PADRSHOULDER');edge('PADDDOWN','Down')
assert(P.repeatAction and P.tool.index==2)
pad.buttons[1]=false;tick()
assert(not P.repeatAction and not P.browseKeys.PADDDOWN and P.tool.index==2)
pad.buttons[1]=true;edge('PADDDOWN','Down');tick()
assert(P.tool.index==4,'the next deliberate hold still works')
pad.buttons[1]=false;edge('PADDDOWN','Up');tick()
assert(P.tool.index==4 and not P.repeatAction)
edge('PADDDOWN','Down');P:NoteInput(false);tick();edge('PADDDOWN','Up')
assert(P.tool.index==5 and not P.repeatAction and not P:PadHints() and b.text=='')
""",
"zone transition":"""
P:SetText('Must not apply');event('PLAYER_LEAVING_WORLD')
assert(not P.open and not P.browseKeys and P:GetText()=='old draft')
event('PLAYER_ENTERING_WORLD');visit('SHOW');P:ApplySearchField();assert(b.text=='')
""",
"reentrant close":"""
P:SetText('Stale')
local finish=P.Close
function P:Close() finish(self);visit('CLOSED');visit('SHOW') end
P:ApplySearchField()
assert(b.text=='' and P:GetText()=='old draft')
""",
"initial install":"""
P:Close();P.nativeIsolation=false;P.db.lastBlockedAction=nil
visit('CLOSED');visit('SHOW')
b:SetFocus();P:PollOpeningChord(.1);assert(not b.keys.OnKeyDown and not b.keys.OnEditFocusLost);focus=nil
local original=SetOverrideBindingClick
local binds=0
function SetOverrideBindingClick(owner,priority,key,...)
 if owner==P.keyboardOwner and key~='ESCAPE' then binds=binds+1 end
 return original(owner,priority,key,...)
end
PadChat_Toggle();assert(P.browseKeys and binds==0)
for i=1,40 do
 hit('PADRSHOULDER');hit('PADDDOWN');hit('PAD2');hit('PAD2')
 assert(not P.browseKeys and not P.open and not P.browseInput:IsShown())
 visit('CLOSED');visit('SHOW');PadChat_Toggle()
end
assert(binds==0 and b.text=='')
""",
}
errors=[]
for tag,case in cases.items():
 try:
  script=prefix+init+case+"\nassert(attempts==0 and #sent==initial and #deliveries==0)\n"+'""")'
  exec(compile(script,str(src),'exec'),{"__file__":str(src)})
 except Exception as exc:
  errors.append(tag+' '+str(exc)[:130])
assert not errors,errors
print("PASS",list(cases))
