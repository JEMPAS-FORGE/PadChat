"""Late /search must not negotiate a replacement chat route on the next bridge edge."""
from pathlib import Path
src=Path(__file__).with_name("test-auction-navigation.py")
prefix=src.read_text(encoding="utf8").split("tap('PADRSHOULDER')")[0]
body="""
P:RememberVoiceChannel('SAY')
P:PrepareVoiceProbe()
assert(P.searchField.voiceID and P.voiceProbeMarker:find('%%2Fsearch %d+'))
P:PTTReleaseFocus()
visit('CLOSED');visit('SHOW')
assert(not P.open and not P.searchField and P:GetText()=='old draft')
P:PreparePTT()
assert(not P.directVoiceToken and not P.pttBox:GetText():find('CKPTT_READY'),P.pttBox:GetText())
P:PTTReleaseFocus()
PadChat_Toggle()
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/search '))
P:AbortDirectVoice();P:Close();visit('CLOSED')
-- CLOSE can be delivered before the frame stops being visible.
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(not P.directVoiceToken and not P.pttBox:GetText():find('CKPTT_READY'))
P:PTTReleaseFocus()
a.IsVisible=function() return false end
P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/s;'))
assert(b.text=='' and #sent==initial and #deliveries==0)
"""
exec(compile(prefix+body+'""")',str(src),'exec'),{"__file__":str(src)})
print("PASS voice probe cancelled on close, no fallback to chat, fresh search and chat probes")
