"""Repeatable mixed input and close-order variations, including reconnect and combat."""
from pathlib import Path
def sweep(n,seed):
 src=Path(__file__).with_name('test-options-experience.py')
 start=src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
 lua=(src.parent/'Fixtures/phase5-order.lua').read_text()
 results={}
 for recovery in (False,True):
  for mode in ('timers','keyboard','voice'):
   for prompt in (False,True):
    env={'__file__':str(src)}
    exec(compile(start,str(src),'exec'),env)
    errors,first,checks=env['l'].execute(lua,seed,recovery,mode,prompt,n)
    results[f'{recovery}/{mode}/{prompt}']={'errors':dict(errors),'first':dict(first),'checks':checks}
 return results
# Tests
report=sweep(80,261226)
for scenario,r in report.items():
 assert not r['errors'],(scenario,r)
print('PASS 960 shuffled auction exits,',sum(v['checks'] for v in report.values()),'transition checks')
