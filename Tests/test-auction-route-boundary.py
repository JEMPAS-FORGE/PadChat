"""Exercise real probe, marker, paste and commit with fake WoW. No device, input or network."""
from pathlib import Path
import zlib
test=Path(__file__).with_name('test-voice-polish.py')
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("print('Voice polish')")[0],env)
def exercise(change,point,draft=False):
 l=env['addon']()
 l.execute("""
 function event(e)
  local o=P.openBindingOwner
  o.scripts.OnEvent(o,e)
 end
 function visible() return true end
 function appear() AuctionHouseFrame={IsVisible=visible,IsShown=visible} end
 function enter() appear();event('AUCTION_HOUSE_SHOW') end
 function leave() AuctionHouseFrame=nil;event('AUCTION_HOUSE_CLOSED');clock=clock+.5 end
 function switch() enter();leave() end
 P.db.voiceOptions.draftFirst=false
 """)
 if draft:l.execute("P:Open();P:SetText('existing')")
 l.execute("""P:PrepareVoiceProbe()
 assert(P.voiceProbeToken)
 P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;')
 P:PTTReleaseFocus()""")
 if point=='recording':l.execute(change)
 l.execute('P:PreparePTT()')
 marker=l.eval('P.pttBox:GetText()') or ''
 if marker.startswith('CKPTT_READY3:'):
  token,cmd,label=marker.split(':',1)[1].split(';')
  if draft: assert cmd.startswith('/search ')
  else: assert cmd=='/s'
  body='sungrass'
  packet='PCVD1;32;'+token+';'+cmd+';'+body+';'+str(zlib.adler32((cmd+'\n'+body).encode()))
  if point=='marker':l.execute(change)
  l.execute('P.pttBox:SetText(...);P:ReceiveDirectVoice(...);P:PTTReleaseFocus()',packet)
  if point=='pending':l.execute(change)
  if point=='release':
   l.execute("""local clear=P.pttBox.ClearFocus
   function P.pttBox:ClearFocus()
    self.ClearFocus=clear
    clear(self)
    """+change+"""
   end""")
  l.execute('P:CommitDirectVoice();P:CommitDirectVoice()')
 else:l.execute('P:PTTReleaseFocus()')
 return l.eval('#sent'),l.eval("P:GetText():find('sungrass')~=nil")
tests={'normal':'','show':'enter()','visit':'switch()','beforeShow':'appear()',
 'reopen':'switch();enter()','multiple':'switch();switch()',
 'blocked':'enter();P.tvActionFailed=true;leave()','world':'enter();event("PLAYER_LEAVING_WORLD");AuctionHouseFrame=nil'}
points=('recording','marker','pending','release')
stats={(n,pt):exercise(action,pt) for n,action in tests.items() for pt in points}
# Verify behavior
for (name,pt),result in stats.items():
 assert result==(int(name=='normal'),False),(name,pt,result)
print('PASS',len(stats),'direct chat auction crossing and single-issue checks')
