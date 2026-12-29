"""Replay the December 22 handoffs and exercise controller actions under refresh."""
from pathlib import Path
def fixture(name,stop):
 src=Path(__file__).with_name('test-'+name+'.py')
 ns={'__file__':str(src)}
 setup=src.read_text(encoding='utf-8-sig').split(stop)[0]
 if name=='planner':setup+='"""'
 exec(compile(setup,str(src),'exec'),ns)
 return ns

def simulate(ns,script):
 src=ns['src']
 exec(compile(script,str(src),'exec'),{'__file__':str(src)})

recovery=fixture('ah-focus-recovery','cases={')
# Use the real event dispatcher and parser, not a mocked classification.
for line,x,y,z in [(190,122,114,549),(164,621,639,705),(164,621,639,86)]:
 stack=('/PadChat/Events.lua:1 /InputBindingManager.lua:42 /InputBindingManager.lua:38 /InputBindingManager.lua:%d '
        '/MainActionBarFrame.lua:373 /MainActionBarFrame.lua:57 /MainActionBarFrame.lua:41 '
        '/FrameControlsManager.lua:%d /FrameControlsManager.lua:%d /FrameControlsManager.lua:%d')%(line,x,y,z)
 if z==705:stack+=' /HoldBindings.lua:229'
 scripts=[
  ("visit('CLOSED')" if z!=705 else "block(false);assert(P.auctionPaused and not P.tvActionFailed)",True),
  ("P.directVoicePending={}",False),
  ("P.tradeOpen=true",False),
  ("PadChat_Toggle()",False),
  ("own=' /PadChat/Editor.lua:5'",False),
  ("visit('CLOSED');clock=clock+4",False),
  ("own=' /SmartNavigation.lua:999'",False),
 ]
 for setup,idle in scripts:
  code=setup+"""
local writes=0
local function write() writes=writes+1 end
SetOverrideBindingClick=write;SetOverrideBinding=write;ClearOverrideBindings=write
function debugstack() return '%s'..own end
event('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
"""%stack
  if idle:
   code+="""
event('ADDON_ACTION_FORBIDDEN','PadChat','SetPreferredGamepadInteractTarget')
assert(P.auctionPaused and not P.tvActionFailed and writes==0)
assert(P.db.blockedHistory[#P.db.blockedHistory].scope=='auction')
visit('SHOW');PadChat_Toggle();assert(not P.open)
P:PrepareVoiceProbe();assert(not P.voiceProbeToken and not P:VoiceTransportDestination())
visit('CLOSED');AuctionHouseFrame=nil;clock=clock+1
P:PreparePTT();assert(not P.directVoiceToken)
P:PTTReleaseFocus();P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/s;'))
P:AbortDirectVoice();P:Open();assert(P.open and not P.searchField and P:GetText()=='old draft')
"""
  else:code+="assert(P.tvActionFailed and not P.db.blockedHistory[#P.db.blockedHistory].scope)\n"
  code+='assert(attempts==0 and #sent==initial and #deliveries==0)\n""")'
  simulate(recovery,recovery['prefix']+recovery['fixture']+code)
print("PASS 21 controller handoff cases")

planner=fixture('planner','local panel=P.recipePanel')
code=planner['body']+r"""
names[2]=nil
P:AuctionList('ahMaterials');assert(P.tool.book and P.tool.loadingItems[2])
key('PADDUP');key('PADDUP');assert(P.topKey=='plan')
names[2]='Sungrass';event('ITEM_DATA_LOAD_RESULT',2,true)
assert(P.topKey=='plan','Late name changed plan to '..tostring(P.topKey))
key('PAD2')
names[2]=nil;P:AuctionList('ahMaterials');key('PAD1')
local s=P.browseInput;s.scripts.OnGamePadButtonDown(s,'PAD1')
names[2]='Sungrass';event('ITEM_DATA_LOAD_RESULT',2,true)
s.scripts.OnGamePadButtonUp(s,'PAD1')
assert(P.open and P.tool.book.right and P.tool.items[P.tool.index].label=='Sungrass' and b.text=='')
key('PAD2');save(2)
local function refresh() event('BAG_UPDATE_DELAYED') end
local function row() return P.tool.items[P.tool.index] end
local function assertList() assert(P.open and P.tool.auction=='ahList' and b.text=='') end
key('PADDUP');assert(P.topKey=='missing');refresh();assert(P.topKey=='missing')
key('PADDUP');assert(P.topKey=='options')
refresh();assert(P.topKey=='options')
key('PADFORWARD');assertList()
key('PADDRIGHT');refresh();assert(P.topKey=='close')
key('PAD2');assertList();assert(not P.topKey)
-- New row sorts above the current ingredient; don't switch to that row.
assert(row().item==2)
stock[1]=0;refresh();assert(P.tool.index==2 and row().item==2)
stock[1]=4;refresh();assert(P.tool.index==1 and row().item==2)
-- The held release belongs to the old rendering of the list.
local input=P.browseInput
input.scripts.OnGamePadButtonDown(input,'PAD1')
stock[1]=0;refresh()
input.scripts.OnGamePadButtonUp(input,'PAD1')
assertList();assert(P.tool.index==2 and row().item==2)
-- A late item name can reorder a row even when the bags don't change.
names[1]=nil;refresh();assert(P.tool.loadingItems[1])
names[1]='Zebra';event('ITEM_DATA_LOAD_RESULT',1,true)
assert(row().item==2 and P.tool.index==1)
key('PADDUP');assert(P.topKey=='missing');key('PADDUP');names[1]=nil;refresh()
names[1]='Crystal Vial';event('ITEM_DATA_LOAD_RESULT',1,true)
assert(P.topKey=='options' and P.tool.index==2)
key('PAD2');assertList()
-- Collecting enough of the selected ingredient must not fill the next one.
stock[2]=2;refresh();refresh();assert(P.tool.review and row().item==1)
key('PAD1');assertList();assert(not P.tool.review)
stock[1]=4;refresh();assert(P.tool.review and not row().item)
key('PADFORWARD');assertList()
key('PAD3');assert(row().recipeID)
local recipe=row().recipeID
refresh();assert(row().recipeID==recipe)
key('PADDDOWN');assert(not row().recipeID)
refresh();assert(not row().recipeID and not P.tool.review)
stock[2]=0;key('PAD3');assert(row().item==2)
key('PAD1');assert(not P.open and b.text=='Sungrass' and P:GetText()=='old draft')
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
simulate(planner,code+'"""\n'+planner['src'].read_text().splitlines()[-2])
print('PASS shopping refresh, rows moving/disappearing, late names, held releases and title focus')

ui=fixture('options-experience',"l.execute('''\nP:InitDB()")
ui['l'].execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:RememberVoiceChannel('SAY');P:SetText('sample');P:Refresh()
local send=P.sendButton
assert(bindings.PADFORWARD.name==send:GetName())
P:PrepareSend();assert(send.attrs.macrotext=='/s sample')
P:Act('up');P:Act('up');assert(P.topKey=='draft')
local function guarded()
 P.bnKeyboardSend={};P.justSent=true
 send.scripts.PreClick()
 assert(send.attrs.macrotext=='' and not P.bnKeyboardSend and not P.justSent)
 send.scripts.PostClick();assert(P.open and P:GetText()=='sample')
end
guarded();P:Act('select');assert(P.topKey=='cursor');guarded()
P:Act('close');P:Act('up');P:Act('up');assert(P.topKey=='options')
guarded();P:Act('right');assert(P.topKey=='close');guarded()
P:Act('down');assert(P.topKey=='draft');guarded()
P:Act('down');P:PrepareSend();assert(send.attrs.macrotext=='/s sample')
P:Act('up');P:Act('up');P:SetText('/lol')
local emotes=0
C_ChatInfo={PerformEmote=function() emotes=emotes+1 end}
P:PrepareSend();assert(emotes==0 and send.attrs.macrotext=='' and not P.justSent)
P:Act('select');assert(P.optionsFrame:IsShown() and P:GetText()=='/lol')
""")
print('PASS Options / Start cannot send from title, ordinary chat send restored off title')
