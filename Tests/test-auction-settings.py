"""Test real settings calls inside the synthetic delivery and native reply paths."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-route-boundary.py')
env={'__file__':str(src)}
exec(src.read_text().split("\ntests={")[0],env)
out={}
setup='local mt=getmetatable(P.frame);mt.SetJustifyV=function()end;mt.EnableMouseWheel=function()end;'
for scenario,change in {'controls':'P:ShowOptions()','voice':'P:ShowVoiceOptions()','dismissed':'P:ShowVoiceOptions();P.optionsFrame:Hide()','roundtrip':'switch()','stable':''}.items():
 for point in ('recording','marker','pending','release'):
  for draft in [False,True]:
   sent,wrote=env['exercise'](setup+change,point,draft)
   out[('draft' if draft else 'chat',scenario,point)]=(sent,wrote)
import urllib.parse,zlib
# Use the full TOC including OptionsUX. Borrow only native EditBox mocks and the packet encoder.
fixture=src.with_name('test-focused-field.py').read_text().split('for setup, words, expected in')[0]
fixture=fixture[fixture.index('lua.execute("""'):]
for scenario,change in {'controls':'P:ShowOptions()','voice':'P:ShowVoiceOptions()','dismissed':'P:ShowVoiceOptions();P.optionsFrame:Hide()'}.items():
 for kind in ['WHISPER','BN_WHISPER']:
  for when in ('stable','shown','SetFocus','Insert'):
   lua=env['env']['addon']()
   ns=dict(lua=lua,zlib=zlib,urllib=urllib)
   exec(fixture,ns)
   lua.execute(setup+'function change() '+change+' end')
   lua.execute("""b=whisper(false);b.kind=...
   if b.kind=='WHISPER' then b.target='Friend-Realm' end
   b:SetText('Draft');probe()""",kind)
   ns['stage']('sungrass')
   if when=='shown':lua.execute('change()')
   if when in ('SetFocus','Insert'):
    lua.execute('local name=...;local orig=b[name];b[name]=function(...)orig(...);change() end',when)
   lua.execute('P:CommitDirectVoice();P:CommitDirectVoice()')
   out[kind,scenario,when]=lua.eval('#deliveries'),False
# Verify
errors={}
for k,v in out.items():
 route,scenario,when=k
 stable=scenario=='stable' or when=='stable'
 want=(int(stable and route!='draft'),stable and route=='draft')
 if v!=want:errors[k]=v
assert not errors,errors
for page in ['ShowVoiceOptions','ShowOptions']:
 l=env['env']['addon']()
 l.execute(setup+'P:'+page+'();P:PrepareVoiceProbe();assert(P.voiceProbeMarker:find(";TEST;"));P:PTTReleaseFocus();P.optionsFrame:Hide();clock=clock+1')
 env['env']['stage'](l,'sungrass',False)
 env['env']['commit'](l,'ISSUED')
 assert l.eval('#sent')==1
print('PASS',len(out),'settings, auction draft and reply delivery checks')
