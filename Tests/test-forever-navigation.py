"""Offline integration of the Forever controller UI on build 71619 and PadChat.
No changes to WoW. Lua 5.1 engine endpoints are test doubles, including the
security boundary, rendered frames and physical input. Never ship this fixture.
"""
from pathlib import Path
import json,hashlib
root=Path(__file__).resolve().parents[1]
cache=root/'API'
pins=json.loads((cache/'nav-pins.json').read_text())
assert pins['source']=='2b3f09328bec9bc7ccc08aa3a15090d0307d86ac'
src=root/'Tests/test-auction-navigation.py'
prefix=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
exec(compile(prefix+'''P:Close()
AH=a;Search=b;visitAuction=visit
function verifyNoDelivery() assert(attempts==0 and #sent==initial and #deliveries==0) end
""")''',str(src),'exec'),scope:={'__file__':str(src)})
lua=scope['lua']
def load(name):
 matches=[p for p in pins['files'] if p['path'].endswith('/'+name+'.lua')]
 assert len(matches)==1,name
 ref=matches[0]
 raw=(cache/ref['file']).read_bytes()
 assert hashlib.sha256(raw).hexdigest()==ref['digest']
 return raw.decode('utf-8-sig')
def stage(name):
 lua.execute((cache.parent/'Tests/Fixtures'/('nav-'+name+'.lua')).read_text(encoding='utf8'),name='@'+name)
stage('fixture')
for name in ['InputBindingSet','InputButtonBinding','InputFunctionBinding','InputAxisBinding','InputBindingManager','BindingSetFactory','Utility','SmartNavigation','FrameControlsManager']:
 result=lua.execute(load(name),name='@'+name+'.lua')
 if name=='Utility':lua.globals().navUtility=result
bar=load('MainActionBarFrame')
lua.execute(bar.split('function GamepadMainActionBarFrameMixin:NextActionBarPage')[0])
lua.execute('function GamepadMainActionBarFrameMixin:UpdateInteractIcons()'+bar.split('function GamepadMainActionBarFrameMixin:UpdateInteractIcons()')[1].split('function GamepadMainActionBarFrameMixin:OnEvent')[0])
templates=load('InputBoxTemplates')
for start,stop in [('InputBoxInstructions_OnTextChanged','InputBoxInstructions_UpdateColorForEnabledState'),('SearchBoxTemplate_OnLoad','SearchBoxTemplate_ClearText')]:
 lua.execute('function '+start+templates.split('function '+start,1)[1].split('function '+stop,1)[0],name='@InputBoxTemplates.lua')
bar=load('Blizzard_AuctionHouseSearchBar')
lua.execute('AuctionHouseSearchBoxMixin = {}'+bar.split('AuctionHouseSearchBoxMixin = {}',1)[1].split('AuctionHouseSearchBarMixin =',1)[0],name='@AuctionHouseSearchBar.lua')
stage('client')
stage('cases')

