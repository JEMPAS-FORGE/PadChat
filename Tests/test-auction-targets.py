"""No writes after native field restrictions or auction targets change."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
ns={'__file__':str(src)}
exec(compile(src.read_text().split('for setup, words, expected in')[0],str(src),'exec'),ns)
lua=ns['lua']
lua.execute((src.parent/'Fixtures/phase3-cases.lua').read_text())
values=dict(lua.globals().report)
expected={'normalPrice','normalQuantity','ordinarySearch','detailSearch','synchronousWrite','synchronousFocusWrite'}
assert len(values)==33,values
assert {k for k,v in values.items() if v}==expected,values
print('PASS',len(values),'auction targets, locks, page transitions and callbacks')
