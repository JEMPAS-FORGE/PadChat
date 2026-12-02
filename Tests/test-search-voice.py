from pathlib import Path
import runpy, urllib.parse, zlib
root=Path(__file__).resolve().parent.parent
l=runpy.run_path(str(root/'Tests/test-runtime.py'))['l']
l.execute((root/'PadChat/VoiceDirect.lua').read_text(),'PadChat',l.globals().P)
l.execute('P:InitPTT(); focus=nil; P:Close(); P:RememberVoiceChannel("SAY"); a=AuctionHouseFrame.SearchBar.SearchBox; a.hidden=false')
def start():
 l.execute('P:AbortDirectVoice();P:Close();a:SetText("old");a:SetFocus();P:PrepareVoiceProbe()')
 assert l.eval("P.voiceProbeMarker:find('%%2Fsearch %d+')") and l.eval('P.searchField.box==a')
 l.execute("P:PTTReleaseFocus();P:PreparePTT()")
 marker=l.eval('P.pttBox:GetText()'); assert marker.startswith('CKPTT_READY3:'),marker
 return marker.split(':',1)[1].split(';')[:2]
def stage(text):
 token,cmd=start()
 packet='PCVD1;1;'+token+';'+cmd+';'+urllib.parse.quote(text,safe='-._~')+';'+str(zlib.adler32((cmd+chr(10)+text).encode()))
 l.execute('P.pttBox:SetText(...);P:ReceiveDirectVoice(P.pttBox:GetText());P:PTTReleaseFocus()',packet)
 assert l.eval('P.directVoicePending~=nil')
before=l.eval('P.db.draft')
stage('copper.');l.execute('P:CommitDirectVoice()')
assert l.eval('a:GetText()')=='copper' and l.eval('P.db.draft')==before
assert 'ISSUED' in l.eval('P.pttBox.text')
for change in ('P:SetText("edit")','a:SetText("changed")','a.hidden=true','combat=true','focus=BagItemSearchBox','P:Close()',''):
 stage('too long for this box' if not change else 'copper')
 l.execute(change+'\nP:CommitDirectVoice()')
 assert 'REFUSED' in l.eval('P.pttBox.text'),change
 assert l.eval('a:GetText()')==('changed' if change.startswith('a:SetText') else 'old')
 l.execute('a.hidden=false;combat=false;focus=nil')
l.execute('P:AbortDirectVoice();P:Close();P.db.bindings.separateChannel=true;P:RememberVoiceChannel("SAY");widgets.PadChatPTTCycle.scripts.OnClick()')
assert l.eval('P:VoiceDestination()')[0]=='/s'
l.execute('PadChat_CycleChannel()');assert l.eval('P:VoiceDestination()')[0]=='/y'
l.execute('''
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
P.db.voiceOptions.pad='RSTICK';P.db.voiceOptions.padMod='LTRIGGER'
function GetCVar(key) return key=='GamePadEmulateShift' and 'PADLTRIGGER' or 'NONE' end
P.db.bindings.channelButton='PAD3';P.db.bindings.channelModifier='PADLTRIGGER'
P:ApplyOpenBindings();P:ApplyVoiceBindings()
assert(not bindings.PADBACK and not bindings.PADRSTICK and not bindings.PAD3)
assert(bindings['SHIFT-PADBACK'] and bindings['SHIFT-PADRSTICK'] and bindings['SHIFT-PAD3'])
P.db.bindings.channelButton='PADRSTICK'
assert(P:VoiceShortcutProblem(P.db.voiceOptions,P.db.bindings))
''')
print('PASS: focused search probe to acknowledged field update, refusal after draft/focus/field/combat changes, length limit, independent channel control and modified-only overrides.')

# An interrupted companion may never send finish/abort. Advance the same frame
# callback that runs during play, at three different handoff boundaries.
for checkpoint in ('ready','staged','receipt','external'):
 if checkpoint=='ready':start()
 else:
  stage('copper')
  if checkpoint=='receipt':l.execute('P:CommitDirectVoice()')
  elif checkpoint=='external':l.execute('focus=BagItemSearchBox')
 l.execute('clock=clock+4; P.openBindingOwner.scripts.OnUpdate(nil,.04)')
 assert not l.eval('P.pttBox:IsShown() or P.directVoicePending or P.directVoiceToken'),checkpoint
 assert l.eval('focus==BagItemSearchBox' if checkpoint=='external' else 'focus==nil')
 l.execute('P:CommitDirectVoice()')
 assert l.eval('a:GetText()')==('copper' if checkpoint=='receipt' else 'old')
 l.execute('focus=nil')
stage('silver');l.execute('P:CommitDirectVoice()');assert l.eval('a:GetText()')=='silver'
print('PASS: interrupted delivery releases owned focus, preserves other focus, discards stale text and accepts the next PTT.')

# A focused native EditBox can receive the companion chord instead of the global
# binding. Dispatch the field script, then the possible duplicate global click.
l.execute('''
P:AbortDirectVoice(); P:Close(); a:SetText('ore'); a:SetFocus()
local count=0
function a:HookScript(event,callback)
 assert(event=='OnKeyDown'); count=count+1; assert(count==1); self.fieldKey=callback
end
local ctrl,shift,alt=false,true,false
function IsControlKeyDown() return ctrl end
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return alt end
P:PollOpeningChord(.04); P:PollOpeningChord(.04)
assert(a.fieldKey,'focused field never receives the voice probe chord')
a:fieldKey('F2'); assert(focus==a and not P.voiceProbeToken)
ctrl=true; a:fieldKey('A'); assert(focus==a)
alt=true; a:fieldKey('F2'); assert(focus==a); alt=false
a:fieldKey('F2'); assert(focus==P.pttBox and P.searchField.box==a)
local id=P.searchField.voiceID; local token=P.voiceProbeToken
assert(P.voiceProbeMarker:find('%%2Fsearch %d+'))
P:PrepareVoiceProbe(); assert(P.searchField.voiceID==id and P.voiceProbeToken==token)
P:ReadVoiceStatus('PCVS1;'..token..';ready;0;'); assert(not P.voiceProbeToken)
P:PreparePTT(); assert(P.pttBox:GetText():find('/search '..id,1,true))
''')
marker=l.eval('P.pttBox:GetText()')
token,cmd=marker.split(':',1)[1].split(';')[:2]
body='silver'
packet='PCVD1;9;'+token+';'+cmd+';'+body+';'+str(zlib.adler32((cmd+chr(10)+body).encode()))
l.execute('P:ReceiveDirectVoice(...);P:PTTReleaseFocus();P:CommitDirectVoice()',packet)
assert l.eval('a:GetText()')==body and 'ISSUED' in l.eval('P.pttBox:GetText()')
print('PASS: focused Auction House key event, duplicate binding dispatch, READY and delivery to the original field.')
