"""Validate bundled demand and reject incomplete feeds before writing Lua."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
import runpy
import datetime

root=Path(__file__).resolve().parents[1]
render=runpy.run_path(str(root/'Packaging'/'Refresh-Demand.py'))['render']
lua=LuaRuntime(unpack_returned_tuples=True)
p=lua.table()
lua.execute((root/'PadChat'/'Demand.lua').read_text(encoding='ascii'),'PadChat',p)
r=p.marketReport
others=dict(r.others.items())
assert set(others)|{r.house}=={f'{region} {kind} {side}' for region in ('EU','US') for kind in ('PvP','Normal') for side in ('Horde','Alliance','Blackwater')}
assert len(others)==11
for name,report in others.items():
    assert report.house==name and len(list(report.units.items()))>=1000
    assert datetime.datetime.fromtimestamp(report.at,datetime.timezone.utc).strftime('%d %b %H:%M UTC')==report.stamp
    if report.confirmed:
        assert all(0<n<=report.units[key] for key,n in report.confirmed.items())
assert r.house=='US PvP Horde' and len(list(r.units.items()))>100
assert datetime.datetime.fromtimestamp(r.at,datetime.timezone.utc).strftime('%d %b %H:%M UTC')==r.stamp
assert all(type(k) is int and type(v) is int and k>0 and v>=0 for k,v in r.units.items())
names=set()
for k,group in p.auctionNames.items():
    assert len(k)==2 and k.isalnum()
    parts=group.strip().replace('|','\n').splitlines()
    assert len(parts)==len(set(parts))
    names.update(parts)
assert len(names)>1000 and {'Crystal Vial','Arcane Crystal','Healing Potion'} <= names
at=1798683347000
house={'key':'us-2-113','grp':1,'faction':'horde','region':'us','house':113,'snapshot':at}
data=dict(house=house,hours=24,f=['other','vol24'],t=at,items=[dict(id=i+1,o=[223,i]) for i in range(150)])
for row,name in zip(data['items'],['Bad|Name','oops]];x=1','/run','Test\\item','Magic\nDust', 'PCVD1;77', 'Test Ore','Test Ore',"Khadgar's Whisker", 'Brave "A"']):
    row['name']=name
now=at//1000+600
lua.execute(render(data,now),'PadChat',p)
assert p.auctionNames['or'].strip()=='Test Ore'
assert p.auctionNames['wh'].strip()=="Khadgar's Whisker"
assert p.auctionNames['br'].strip()=='Brave "A"'
assert all(p.auctionNames[k] is None for k in ('ba','oo','ru','ma','pc'))
assert p.marketReport.units[17]==16 and p.marketReport.units[1]==0
for kw in [dict(hours=20),dict(house=dict(house,grp=2)),dict(house=dict(house,faction='alliance')),
           dict(items=data['items']+[data['items'][0]]),dict(items=[dict(id='3] = true',o=[0,1])]),
           dict(f=['n','m']),dict(items=[dict(id=1,o=[123,-1])])]:
    try: render(dict(data,**kw),now)
    except ValueError: pass
    else: raise AssertionError(kw)
for t in (at//1000-1,at//1000+36*3600):
    try: render(data,t)
    except ValueError: pass
    else: raise AssertionError(t)
print('PASS market report validation')
# The API's group, house and region identify the market. New columns can move.
import json
import tempfile
save=runpy.run_path(str(root/'Packaging'/'Refresh-Demand.py'))['save']
rows=[dict(id=i+1,o=[24,1,4],name='Shard '+str(i+1)) for i in range(150)]
feed=dict(data,f=['flowHours','sure24','vol24'],house=dict(house,items=150,hours=24),items=rows)
rows[0]['o']=[23,1,10]
rows[1]['o']=[None,None,None]
rows[2]['o']=[24,None,0]
rows[3]['o']=[24,0,12]
rows[4]['o']=[24,1,16]
with tempfile.TemporaryDirectory() as directory:
    dest=Path(directory)/'Demand.lua'
    # Never reintroduce stale volumes or untrusted markup from a previous catalogue.
    prior=render(data,now).replace('Test Ore','Test Ore|/run|old\\path')
    dest.write_bytes(prior.encode('ascii'))
    save(json.dumps(feed).encode(),dest,now)
    canonical=dest.read_bytes()
    lua.execute(canonical.decode('ascii'),'PadChat',p)
    report=p.marketReport
    assert report.units[1] is None and report.units[2] is None and report.units[3]==0
    assert report.units[4]==12 and report.units[5]==16 and report.confirmed[5]==1
    assert report.confirmed[1] is None and report.confirmed[4] is None
    assert p.auctionNames['or'].strip()=='Test Ore' and p.auctionNames['ol'] is None
    assert 'Shard 1' in p.auctionNames['sh'] and 'Shard 2' in p.auctionNames['sh']
    save(json.dumps(feed).encode(),dest,now)
    assert canonical==dest.read_bytes()
    def first(**kw):
        return dict(items=[dict(rows[0],**kw)]+rows[1:])
    for bad in [dict(f=['vol24','vol24','sure24']),dict(house=dict(house,items=151)),
                dict(house=dict(house,hours=21)),dict(house=dict(house,grp=True)),
                dict(t=at-1000,house=dict(house,snapshot=at-1000)),dict(items=rows[:110]),
                first(id=2),first(id=True),first(o=[24,7,6]),first(o=[25,3,8]),
                first(o=[24]),first(o=[24,0,False]),first(o=[24,1.5,6]),
                first(o=[24,1,-1]),dict(items=rows[:12]),dict(items=None)]:
        try:save(json.dumps(dict(feed,**bad)).encode(),dest,now)
        except ValueError:pass
        else:raise AssertionError(bad)
        assert canonical==dest.read_bytes() and not dest.with_suffix('.lua.tmp').exists()
assert all(0 < qty <= report.units[key] for key,qty in report.confirmed.items())
print('PASS partial days, confirmed subset, old name retention and atomic feed rejection')

# Manual Windows tool. All files live in a fixture and the downloader is supplied.
import time
refresh=runpy.run_path(str(root/'Packaging'/'Refresh-Demand.py'))['refresh_installed']
with tempfile.TemporaryDirectory() as folder:
    addon=Path(folder)/'PadChat'
    addon.mkdir()
    toc=addon/'PadChat.toc'
    toc.write_text('## Title: PadChat\nDemand.lua\n')
    dest=addon/'Demand.lua'
    old=render(data,now).encode('ascii')
    moment=int(time.time())
    timestamp=(moment-4000)*1000
    fresh=dict(data,t=timestamp,house=dict(house,snapshot=timestamp,items=1000),f=['vol24','flowHours','sure24'],
               items=[dict(id=i+1,o=[4,24,1],name='Shard '+str(i+1)) for i in range(1000)])
    # Move the test-only prior report back a day for any host clock.
    old=old.replace(str(at//1000).encode(),str(moment-86400).encode(),1)
    dest.write_bytes(old)
    state=Path(folder)/'state'
    calls=[]
    def mock():
        calls.append(True)
        return json.dumps(fresh).encode()
    assert 'updated' in refresh(addon,state,moment,mock)
    updated=dest.read_bytes()
    assert updated!=old and next(state.glob('*.bak')).read_bytes()==old
    assert 'recently' in refresh(addon,state,moment,mock) and len(calls)==1
    assert 'Already up to date' in refresh(addon,state,moment+3602,mock)
    assert updated==dest.read_bytes() and len(calls)==2
    for i,bad in enumerate([b'not a feed',b'{'*100,
        json.dumps(dict(fresh,house=dict(fresh['house'],faction='alliance'))).encode(),
        json.dumps(dict(fresh,items=fresh['items'][:500])).encode(),
        json.dumps(dict(fresh,t=timestamp-1000,house=dict(fresh['house'],snapshot=timestamp-1000))).encode()]):
        path=Path(folder)/('bad'+str(i))
        try:refresh(addon,path,moment,lambda:bad)
        except ValueError:pass
        else:raise AssertionError('bad market accepted')
        assert dest.read_bytes()==updated and not (path/'updating.lock').exists()
        assert 'recently' in refresh(addon,path,moment,mock) and len(calls)==2
    assert {f.name for f in addon.iterdir()}=={'PadChat.toc','Demand.lua'}
    toc.write_text('## Title: Something else\nDemand.lua\n')
    try:refresh(addon,state,moment+7200,mock)
    except ValueError:pass
    else:raise AssertionError('wrong addon accepted')
    assert len(calls)==2 and dest.read_bytes()==updated
print('PASS local market update, rollback copy, busy interval and invalid download protection')
