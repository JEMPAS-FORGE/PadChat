"""Even a whisper that stays visually identical must not auto-send across an auction switch."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
prefix=src.read_text().split('for setup, words, expected in')[0]
outcomes={}
for kind in ('WHISPER','BN_WHISPER'):
 for timing in ('stable','shown','roundtrip','onFocus','onInsert'):
  ns={'__file__':str(src)}
  exec(compile(prefix,str(src),'exec'),ns)
  lua=ns['lua']
  lua.execute("""
  function change()
   local owner=P.openBindingOwner
   owner.scripts.OnEvent(owner,'AUCTION_HOUSE_SHOW')
   if when~='shown' then owner.scripts.OnEvent(owner,'AUCTION_HOUSE_CLOSED') end
  end
  b=whisper(false)
  b.kind,when=...
  if b.kind=='WHISPER' then b.target='Friend-Realm' end
  b:SetText('Draft')
  probe()
  """,kind,timing)
  ns['stage']('sungrass')
  lua.execute("""
  if when=='onInsert' then
   local orig=b.Insert
   function b:Insert(s)orig(self,s);change() end
  elseif when=='onFocus' then
   local orig=b.SetFocus
   function b:SetFocus()orig(self);change() end
  elseif when~='stable' then change() end
  P:CommitDirectVoice();P:CommitDirectVoice()
  """)
  outcomes[kind+timing]=lua.eval('#deliveries')
for k,v in outcomes.items():
 assert v==int(k.endswith('stable')),(k,v,outcomes)
print('PASS 10 auction interruption tests for native and Battle.net replies')
