"""Test shipping Lua in TOC order and run the actual current transport in isolation."""
from pathlib import Path
from urllib.parse import quote
import zlib, tempfile, shutil, runpy

root=Path(__file__).resolve().parents[1]
release=root
runtime=root/'Tests/test-review.py'
loader={'__file__':str(runtime)}
exec(runtime.read_text(encoding='utf-8-sig').split('for source in (local,):')[0],loader)
def addon():
    l=loader['load_addon'](root)
    l.execute("""P:RememberVoiceChannel('SAY')
    C_ChatInfo={SendChatMessage=function(body,kind) table.insert(sent,kind..':'..body) end}
    """)
    return l
def stage(l,words,field=True):
    l.execute("""P:PrepareVoiceProbe()
    P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;')
    P:PTTReleaseFocus()
    P:PreparePTT()""")
    marker=l.eval('P.pttBox:GetText()')
    assert marker.startswith('CKPTT_READY3:'),marker
    token,cmd,label=marker.split(':')[1].split(';')
    if field: assert cmd.startswith('/search ') and label=='PadChat draft',marker
    else: assert cmd=='/s'
    payload='PCVD1;7;'+token+';'+cmd+';'+quote(words,safe='-._~')+';'+str(zlib.adler32((cmd+'\n'+words).encode()))
    l.execute("P.pttBox:SetText(...);P:ReceiveDirectVoice(...);assert(P.directVoicePending);P:PTTReleaseFocus()",payload)
    return cmd
def commit(l,expect):
    l.execute("P:CommitDirectVoice();P:CommitDirectVoice()")
    ack=l.eval('P.directVoiceMarker')
    assert ';'+expect+';' in ack,ack
    l.execute("P:PTTReleaseFocus()")
print('Voice polish')
l=addon()
l.execute("P:Open()")
one=stage(l,'invite the healer')
commit(l,'ISSUED')
assert l.eval("P:GetText()=='invite the healer' and P.open and #sent==0 and P.db.draft==P:GetText()")
two=stage(l,'please')
assert one!=two
commit(l,'ISSUED')
l.execute("""assert(P:GetText()=='invite the healer please' and #sent==0 and not focus)
P:Act('suggest');assert(P.model.rows[1][1].action=='undoVoice')
P:Act('select');assert(P:GetText()=='invite the healer' and not P.model.voiceUndo)
P.sendButton.scripts.PreClick();assert(P.sendButton.attrs.macrotext=='/s invite the healer')""")
print('PASS draft in two phrases, literal invite, one-step undo and explicit Send only')
l=addon()
l.execute("P:Open();P:SetText('Hi ')")
stage(l,'café')
commit(l,'ISSUED')
l.execute("""assert(P:GetText()=='Hi café');P:Act('delete');assert(P:GetText()=='Hi caf' and not P.model.voiceUndo)""")
print('PASS UTF-8, spacing and stale undo removed after edit')
for change in ["P:Close()","P:Close();P:Open()","P:SetText('new')","P:SetText('new');P:SetText('old')",
               "P:RememberVoiceChannel('YELL')","P.invitePicking=true","combat=true","clock=9",
               "P.tvActionFailed=true","focus=CreateFrame('EditBox','ForeignEdit')"]:
    l=addon()
    l.execute("P:Open();P:SetText('old')")
    stage(l,'hello')
    l.execute(change)
    before=l.eval('P:GetText()')
    commit(l,'REFUSED')
    assert l.eval('P:GetText()')==before and l.eval('#sent')==0,change
print('PASS 10 stale or unsafe draft states refused without sending')
for old,new in [('','/invite Other'),('a'*219,'xx')]:
    l=addon()
    l.execute("P:Open();P:SetText(...)",old)
    stage(l,new)
    commit(l,'REFUSED')
    assert l.eval('P:GetText()')==old and l.eval('#sent')==0
l=addon()
l.execute("P:Open();P:SetText('/lol');P:PrepareVoiceProbe();assert(P.voiceProbeMarker:match(';NORMAL;;'))")
print('PASS command and overflow protection')
for outcome,expect in [('return false','ERROR'),("error('failed')",'ERROR'),('P.tvActionFailed=true','ERROR'),('','ISSUED')]:
    l=addon()
    l.execute("calls=0;C_ChatInfo.SendChatMessage=function() calls=calls+1;"+outcome+" end")
    stage(l,'hello',False)
    commit(l,expect)
    assert l.eval('calls')==1
print('PASS direct delivery and failed calls acknowledged once, no automatic retry')
fixture=root/'Tests/test-options-experience.py'
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN');P:ShowVoiceOptions()
for _,page in ipairs({'Controls','Voice','Appearance','Help'}) do
 P:UXSetPage(page)
 local reach={[1]=true}
 for pass=1,#P.uxControls do
  for i,b in ipairs(P.uxControls) do
   local a=b.optionRect
   assert(a.x>=20 and a.x+a.w<=760 and (a.y+38<=374 or a.y>=500))
   for j=i+1,#P.uxControls do
    local c=P.uxControls[j].optionRect
    assert(a.x+a.w<=c.x or c.x+c.w<=a.x or math.abs(a.y-c.y)>=38)
   end
   if reach[i] then
    for _,dir in ipairs({'up','down','left','right'}) do
     local k=P:NextOptionControl(P.uxControls,i,dir)
     reach[k]=true
    end
   end
  end
 end
 for i,b in ipairs(P.uxControls) do assert(reach[i],page..' unreachable '..b.text:GetText()) end
end
P:UXSetPage('Appearance');assert(P.uxSample:IsShown() and P.uxSampleBars[1]:IsShown())
P.appearanceMeter.scripts.OnClick();assert(not P.uxSampleBars[1]:IsShown());P.appearanceMeter.scripts.OnClick()
P:UXSetPage('Voice');assert(not P.uxSample:IsShown())
P.quickTest.scripts.OnClick();assert(P.voiceCheckDeadline and P.voiceInfo:GetText():find('Hold'))
P.voiceHints.scripts.OnClick();assert(#P.uxPicker.entries==6);packs=P.uxPicker.entries
P:UXAction('activate');P:UXAction('activate');assert(not P:UXDirty())
P.pendingVoice.vocabulary='Auberdine'
P.voiceHints.scripts.OnClick();P:UXAction('activate');assert(#P.uxModal.controls==3)
P.uxModal.controls[1].scripts.OnClick()
assert(P.pendingVoice.vocabulary:match('^Auberdine, Deadmines') and P.db.voiceOptions.vocabulary=='')
P.voiceHints.scripts.OnClick();P:UXAction('down');P:UXAction('activate');assert(#P.uxModal.controls==2)
P:UXAction('close')
assert(P.pendingVoice.vocabulary:match('^Auberdine, Deadmines'))
P.editHints.scripts.OnClick();P.uxModal.controls[1].scripts.OnClick();P.voiceWordsBox:SetText('/invalid');P:EndVoiceWords(true)
assert(P.voiceWordsEditing and P.voiceWordsStatus:GetText():find('commands'))
P:EndVoiceWords(false)
P:SetText('keep this')
P:VoiceRecoveryRetrieved('recovered message',true);P.uxModal.index=1;P:UXAction('activate')
assert(P.uxModal.index==1);P:UXAction('activate');assert(P:GetText()=='keep this')
P:VoiceRecoveryRetrieved('/lol',false);assert(#P.uxModal.controls==1);P:UXAction('close')
P:VoiceRecoveryRetrieved(string.rep('a',221),false);assert(#P.uxModal.controls==1);P:UXAction('close')
P:VoiceRecoveryRetrieved('more words',true);assert(#P.uxModal.controls==3 and P.uxModal.index==3)
P.uxModal.controls[2].scripts.OnClick()
if P.uxModal then assert(P.uxModalTitle:GetText()=='Keep your changes?');P.uxModal.controls[2].scripts.OnClick() end
assert(P.open and P:GetText()=='keep this more words' and P.draftRoute=='recovered',P:GetText())
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P.model:Travel(false);assert(P:GetText()=='keep this')
""")
print('PASS default keep draft, no command or oversized recovery import')
print('PASS geometry and D-pad reachability for all pages, preview, saved PTT test and hint consent')
speech=runpy.run_path(str(release/'Helper/speech_vocabulary.py'))
for s in [l.eval('packs[%d].value'%i) for i in range(1,7)]+['a'*60+', '+'b'*43,'a'*60+', '+'b'*44,'ab,AB,  c  d, d','Café, Abc, café']:
    used,total=l.eval('function(s) return P:HintBudget(s) end')(s)
    terms=speech['custom_terms'](s)
    prompt=speech['recognition_prompt'](s)
    assert len(terms)==total and prompt.startswith('World of Warcraft. '+', '.join(terms[:used])),s
    if used<total: assert terms[used] not in prompt
    if s and len(s)<96: assert used==total
# Nine bytes remain. Skip the long hint and fit both shorter ones, including separators.
prefix='a'*60+', '+'é'*17
hints=prefix+', Scarlet Monastery, DPS, dps, MC'
prompt=speech['recognition_prompt'](hints)
assert prompt=='World of Warcraft. '+prefix+', DPS, MC.' and len(prompt.encode('utf-8'))==125
assert l.eval('function(s) return P:HintBudget(s) end')(hints)==(4,5)
# Preserve the default Trade prompt. Backfilling "raid" here changed coarse stone to core stone.
trade='copper ore, coarse stone, linen cloth, lesser healing potion, light leather, silverleaf, peacebloom'
assert speech['recognition_prompt'](trade)=='World of Warcraft. '+trade+'.'
print('PASS six hint choices and prompt boundary against speech_vocabulary.py')
with tempfile.TemporaryDirectory(dir=root) as tmp:
    t=Path(tmp)
    (t/'Helper').mkdir()
    for name in ('VoicePTT.cs','VoiceDirectDelivery.cs','VoiceDiagnostics.cs'):
        shutil.copyfile(release/'Helper'/name,t/'Helper'/name)
    harness=(release/'Tests/test-direct-delivery.py').read_text(encoding='utf-8-sig').split("(root/'DIRECT-TEST-REPORT.json')")[0]
    assert 'Auction House search' in harness
    harness=harness.replace('Auction House search','PadChat draft')
    exec(compile(harness,'test-direct-delivery.py','exec'),{'__file__':str(t/'Tests/test-direct-delivery.py')})
