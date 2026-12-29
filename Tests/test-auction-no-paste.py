"""Auction House protected mode. The helper copies the route then releases, with no status paste."""
from pathlib import Path
import urllib.parse,zlib
src=Path(__file__).with_name('test-auction-navigation.py')
body=src.read_text(encoding='utf8').split("tap('PADRSHOULDER')")[0]
body+="""
P:Close()
P.db.lastBlockedAction='SetPreferredGamepadInteractTarget()'
P.db.lastBlockedContext='auction exit'
visit('SHOW');b:SetFocus()
P:PrepareVoiceProbe();assert(not P.voiceProbeToken and focus==b)
focus=nil;PadChat_Toggle()
assert(P.searchField and P.searchField.box==b)
P:PrepareVoiceProbe()
assert(P.voiceProbeMarker:find('%%2Fsearch %d+'))
P:PTTReleaseFocus();P:PreparePTT()
assert(P.pttBox:GetText():find('^CKPTT_READY3:'))
searchbox=b
\"\"\")
"""
exec(compile(body,str(src),'exec'))
token,cmd=lua.eval('P.pttBox:GetText()').split(':',1)[1].split(';')[:2]
assert cmd.startswith('/search ')
words='copper ore.'
packet='PCVD1;45;'+token+';'+cmd+';'+urllib.parse.quote(words,safe='-._~')+';'+str(zlib.adler32((cmd+'\n'+words).encode()))
lua.execute('P:ReceiveDirectVoice(...);P:PTTReleaseFocus();P:CommitDirectVoice()',packet)
assert lua.eval("searchbox:GetText()=='copper ore' and P:GetText()=='old draft' and not P.open and P.pttBox:GetText():find('ISSUED')")
print('PASS manual auction keyboard, probe without status paste, voice field applied and prior chat draft restored')
