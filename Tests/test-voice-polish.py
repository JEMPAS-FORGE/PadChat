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
# Simulate Forever's per-window filter and its independent inbox event. No
# player name or message text can be supplied through the local reply link.
def whisper_links():
    l=addon()
    l.execute(r"""
    function RegionalUniqueNamesEnabled() return true end
    filters={}
    function ChatFrameUtil.AddMessageEventFilter(event,callback)
     assert(not filters[event]);filters[event]=callback
    end
    EventRegistry={RegisterCallback=function(_,event,callback,owner)
     assert(event=='SetItemRef' and not click)
     function click(link,key) callback(owner,link,'[Reply]',key or 'LeftButton',{}) end
    end}
    P:InitWhisperLinks();P:InitWhisperLinks()
    function incoming(name,id,account)
     local event=account and 'CHAT_MSG_BN_WHISPER' or 'CHAT_MSG_WHISPER'
     local args={'hello',name,'',nil,nil,nil,nil,nil,nil,nil,id,'guid',account,'trailing'}
     local function display()
      local result={filters[event]({},event,unpack(args,1,14))}
      assert(result[1]==false and result[2]:match('^hello  .*%[Reply%]'))
      for i=2,14 do assert(result[i+1]==args[i]) end
      return result[2]:match('|H([^|]+)|h')
     end
     local link=display()
     P.pttOwner.scripts.OnEvent(P.pttOwner,event,unpack(args,1,14))
     assert(display()==link and not link:find(name,1,true) and not link:find('hello',1,true))
     return link
    end
    P:RememberVoiceChannel('YELL');P.db.voiceOptions.enabled=true
    """)
    return l
for mode in ('click','typing','typing-key','new-target','saved','conflict'):
    l=whisper_links()
    l.execute(r"""
    local mode=...
    if mode=='saved' then P.db.draft='Earlier draft';P:InitDB() end
    local link=incoming('First Last',71)
    assert(#P.inbox==1 and #P.inbox[1].lines==1 and P.inbox[1].lines[1].text=='hello')
    incoming('Second Last',72)
    click(link,'RightButton');assert(not P.open)
    click(link..':Other');assert(not P.open)
    combat=true;click(link);combat=false;assert(not P.open)
    local box=CreateFrame('EditBox');box:SetFocus();click(link)
    assert(not P.open and focus==box);box:ClearFocus()
    click(link)
    assert(P.open and not P.tool and P:VoiceDestination()=='/w First-Last' and P:GetText()=='')
    if mode=='saved' then assert(P.heldInboxDraft and P.heldInboxDraft.text=='Earlier draft') end
    if mode=='typing' or mode=='typing-key' or mode=='conflict' then
     P.typeButton.scripts.OnClick(P.typeButton,'LeftButton')
     local b=P.typeBox
     assert(P.physicalTyping and focus==b)
     function b:GetCursorPosition() return 3 end
     b:SetText('Hi there');b.scripts.OnTextChanged(b,true)
     if mode=='conflict' then
      P.bridgeConflicts[2]='in use';P:PrepareVoiceProbe()
      assert(focus==b and P:GetText()=='Hi there' and not P.voiceProbeToken)
      P.bridgeConflicts[2]=nil
     end
     if mode=='typing-key' then
      function IsControlKeyDown() return true end
      function IsShiftKeyDown() return true end
      function IsAltKeyDown() return false end
      b.scripts.OnKeyDown(b,'F2')
      assert(P.voiceProbeToken and P.voiceDraft.pos==3 and not P.physicalTyping)
     end
    end
    incoming('Third Last',73)
    """,mode)
    stage(l,'meet')
    l.execute("assert(P:VoiceDestination()=='/w First-Last' and #sent==0); incoming('Another',74)")
    if mode=='new-target':
        l.execute("P:RememberVoiceChannel('WHISPER','Other')")
        commit(l,'REFUSED')
        l.execute("assert(#sent==0 and P:GetText()=='')")
    else:
        commit(l,'ISSUED')
        l.execute("assert(#sent==0 and P:VoiceDestination()=='/w First-Last');local s=P:GetText();assert(s==...,s)",
                  'Hi meet there' if mode in ('typing','typing-key','conflict') else 'meet')
    print('PASS direct chat reply',mode)
l=whisper_links()
l.execute("""
local link=incoming('Former',100)
for i=1,30 do incoming('Former',100+i) end
click(link);assert(not P.open)
local prior=incoming('Other',201);P.inbox=nil
click(prior);assert(not P.open)
issecretvalue=function(v) return v=='hidden' end
assert(filters.CHAT_MSG_WHISPER({},'CHAT_MSG_WHISPER','hidden','First')==false)
bnTag='Friend#3456'
local function friend() return {bnetAccountID=17,battleTag=bnTag,accountName='Friend',gameAccountInfo={isOnline=true}} end
function BNGetNumFriends() return 1 end
C_BattleNet={GetFriendAccountInfo=friend,GetAccountInfoByID=friend,SendWhisper=function() error('auto-send') end}
local bn=incoming('Friend',401,17)
click(bn);assert(P.open and P:VoiceDestination():match('^/bnw 17%.'))
P:Close();bnTag='Changed#5678';P:RememberBNetRecipient(17)
click(bn);assert(not P.open and #sent==0)
""")
print('PASS expired and restricted links and Battle.net recipient reuse')
# A passive whisper change must not mix two players' private drafts.
l=addon()
l.execute("""P:Open();assert(P:ChooseRoute('WHISPER','Nova'));P:SetText('existing')
 assert(P.draftRoute:match('^/w Nova'))
 original=P.draftRoute""")
stage(l,'additional text')
l.execute("""P.draftRoute='/w Other|';P.displayRoute=P.draftRoute""")
commit(l,'REFUSED')
l.execute("""assert(P:GetText()=='existing' and not P:DraftRetry() and #sent==0)
 P.draftRoute=original;P.displayRoute=original;assert(P:DraftRetry())
 P:RetryDraft();assert(P:GetText()=='existing additional text' and not P:DraftRetry() and #sent==0)""")
# A non-empty restored draft has no proven recipient. Keep text until
# explicit confirmation and restore its original protection with Undo.
l=addon()
l.execute("""P.db.draft='old words';P:InitDB();P:Open();P.db.voiceOptions.enabled=true
assert(P:ChooseRoute('WHISPER','Nova-Moon'));P:Refresh()
assert(P:GetText()=='old words' and P:PrivateDraftConflict())
assert(P.keyboardHint.text:find('Edit > Start fresh',1,true),P.keyboardHint.text)
P:EditMenu();assert(P.tool.items[1].label=='Start fresh...')
P:Act('select');assert(P.tool.items[1].label=='Keep draft' and P.tool.index==1)
P:Act('select');assert(P:GetText()=='old words')
P:Act('select');P:RememberVoiceChannel('WHISPER','Other-Moon')
P.tool.index=2;P:Act('select');assert(P:GetText()=='old words' and #sent==0)
P:RememberVoiceChannel('WHISPER','Nova-Moon')
P:Act('select');P.tool.index=2;P:Act('select')
assert(P:GetText()=='' and not P.tool and not P.draftRoute and #sent==0)
P:Edit('undo');assert(P:GetText()=='old words' and P.draftRoute=='restored')
P:Edit('redo');assert(P:GetText()=='' and not P.draftRoute)""")
stage(l,'hello there')
commit(l,'ISSUED')
l.execute("""assert(P:GetText()=='hello there' and P:VoiceDestination()=='/w Nova-Moon' and #sent==0)""")
# Reproduce a stale setup command in a two-part Forever whisper.
for old in ('/padui','  /PadUI  '):
    l=addon()
    l.execute("""RegionalUniqueNamesEnabled=function() return true end
    P.db.draft=...;P:InitDB()
    assert(P.db.draft=='' and P:GetText()=='' and not P.draftRoute)
    P:Open();assert(P:ChooseRoute('WHISPER','Nova Moon'))
    assert(P:VoiceDestination()=='/w Nova-Moon' and P:GetText()=='' and not P.tool)""",old)
    stage(l,'meet at the bank')
    commit(l,'ISSUED')
    l.execute("""assert(P:GetText()=='meet at the bank' and P.open and #sent==0)
    assert(P:VoiceDestination()=='/w Nova-Moon')
    P.sendButton.scripts.PreClick()
    assert(P.sendButton.attrs.macrotext=='/w Nova-Moon meet at the bank' and #sent==0)""")
print('PASS restored legacy shortcut no longer blocks a two-part character whisper, draft only')
l=addon()
l.execute("""P.db.draft='/padui';P:InitDB();P:Open();P:Edit('undo')
assert(P:GetText()=='/padui' and #sent==0)""")
for old in ('/padui help','/w Nova private','/lol','keep my message','we used /padui'):
    l=addon()
    l.execute("""local old=...;P.db.draft=old;P:InitDB()
    assert(P.db.draft==old and P:GetText()==old and P.draftRoute=='restored')""",old)
l=addon()
l.execute("""SLASH_PADUI1='/padui';P.db.draft='/padui';P:InitDB()
assert(P:GetText()=='/padui' and P.draftRoute=='restored')""")
print('PASS Undo and preservation of registered commands, arguments and ordinary saved drafts')
for old in ('/padui',' /w Other secret','/lol'):
    l=addon()
    l.execute("""P:Open();assert(P:ChooseRoute('WHISPER','Nova-Moon'))
    local old=...;P.db.voiceOptions.enabled=true;P:SetText(old)
    for _,pad in ipairs({false,true}) do
     P:NoteInput(pad);P:Refresh()
     assert(P.keyboardHint.text:find('Edit > Clear command',1,true))
    end
    P:PrepareVoiceProbe()
    assert(P.voiceProbeMarker:match(';NORMAL;;') and P.voiceProbeMarker:find('Clear command',1,true))
    assert(not P.voiceProbeMarker:find('secret',1,true) and P:GetText()==old and #sent==0)
    P:PTTReleaseFocus();P:EditMenu()
    assert(P.tool.items[1].label=='Clear command...' and P.tool.index==1)
    P:Act('select');assert(P.tool.items[1].label=='Keep command')
    P:Act('select');assert(P:GetText()==old and P.tool.items[1].label=='Clear command...')
    P:Act('select');P.tool.index=2;P:Act('select')
    assert(P.open and not P.tool and P:GetText()=='' and not P.draftRoute)
    P:Edit('undo');assert(P:GetText()==old)
    P:Edit('redo');assert(P:GetText()=='' and P:VoiceDestination()=='/w Nova-Moon' and #sent==0)""",old)
    stage(l,'hello')
    commit(l,'ISSUED')
    l.execute("""assert(P:GetText()=='hello' and P:VoiceDestination()=='/w Nova-Moon' and #sent==0)""")
print('PASS active slash stays protected, private command contents omitted, clear or keep then resume whisper')
l=addon()
l.execute("P:Open();P:ChooseRoute('WHISPER','Nova-Moon');P:SetText('Hi')")
stage(l,'there')
commit(l,'ISSUED')
l.execute("assert(P:GetText()=='Hi there' and #sent==0)")
stage(l,'private')
l.execute("P:RememberVoiceChannel('WHISPER','Other-Moon')")
commit(l,'REFUSED')
l.execute("assert(P:GetText()=='Hi there' and #sent==0)")
assert 'Recipient or channel changed' in l.eval('P.deliveryStatus')
assert 'Other-Moon' not in l.eval('P.deliveryStatus')
print('PASS adding a phrase to an existing whisper and refusing a recipient change in flight')
for change,reason in [('P.model.pos=0','Cursor moved'),("P:SetText('secret')",'Draft edited'),
    ('clock=clock+121','timed out'),('combat=true','after combat'),
    ("P:RememberVoiceChannel('WHISPER','Other-Moon')",'Recipient or channel changed')]:
    l=addon()
    l.execute("P:Open();P:ChooseRoute('WHISPER','Nova-Moon');P:SetText('private');P:PrepareVoiceProbe()")
    l.execute(change)
    command,hint=l.eval('P:VoiceTransportDestination()')
    assert not command and reason in hint and not any(word in hint for word in ['secret','private','Moon']),hint
    assert l.eval('#sent')==0
print('PASS precise private refusal reasons before voice delivery')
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
P.voiceHints.scripts.OnClick();packs=P.uxPicker.entries
assert(#packs>=33 and #packs<=36 and packs[1].label=='Dungeons' and packs[6].label=='Built-in hints only')
assert(packs[#packs-14].label=='Capital cities' and packs[#packs-14].value:find('Orgrimmar') and packs[#packs-7].label=='Alchemy')
assert(packs[#packs-6].label=='Quest and travel' and packs[#packs].label=='Blackrock')
assert(packs[#packs-26].label=='Classes' and packs[#packs-25].label=='Druid')
for i=2,#packs do
 P:UXAction('down')
 assert(P.uxPicker.selected==i and P.uxModal.controls[P.uxModal.index].uxPickIndex==i)
end
P:UXAction('activate');assert(P.uxModalText:GetText():find('Blackrock Depths'))
P:UXAction('close');assert(not P:UXDirty())
P.voiceHints.scripts.OnClick()
for i=1,math.floor((#packs-1)/6) do P.uxNextPage.scripts.OnClick() end
local last=P.uxModal.controls[(#packs-1)%6+1]
assert(last.uxPickIndex==#packs);last.scripts.OnClick()
assert(P.uxModalText:GetText():find('Blackrock Depths'))
P:UXAction('close');assert(not P:UXDirty())
P.voiceHints.scripts.OnClick()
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
P:VoiceRecoveryRetrieved('message to discard',false)
local old=P.uxModal.controls[2]
P:UXAction('close')
assert(not old.uxAction and P.uxModalText:GetText()=='')
old.scripts.OnClick(old,'LeftButton')
assert(not P.uxModal and not P.open and P:GetText()=='keep this' and #sent==0)
P:VoiceRecoveryRetrieved('PCVD1;7;test',true);assert(not P.uxModal)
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
for s in [l.eval('packs[%d].value'%i) for i in range(1,l.eval('#packs')+1)]+['a'*60+', '+'b'*43,'a'*60+', '+'b'*44,'ab,AB,  c  d, d','Café, Abc, café']:
    used,total=l.eval('function(s) return P:HintBudget(s) end')(s)
    terms=speech['custom_terms'](s)
    prompt=speech['recognition_prompt'](s)
    assert len(terms)==total and prompt.startswith('World of Warcraft. '+', '.join(terms[:used])),s
    if used<total: assert terms[used] not in prompt
    if s and len(s)<96: assert used==total
print('PASS all hint choices and prompt boundary against speech_vocabulary.py')
with tempfile.TemporaryDirectory(dir=root) as tmp:
    t=Path(tmp)
    (t/'Helper').mkdir()
    for name in ('VoicePTT.cs','VoiceDirectDelivery.cs','VoiceDiagnostics.cs'):
        shutil.copyfile(release/'Helper'/name,t/'Helper'/name)
    harness=(release/'Tests/test-direct-delivery.py').read_text(encoding='utf-8-sig').split("(root/'DIRECT-TEST-REPORT.json')")[0]
    assert 'Auction House search' in harness
    harness=harness.replace('Auction House search','PadChat draft')
    exec(compile(harness,'test-direct-delivery.py','exec'),{'__file__':str(t/'Tests/test-direct-delivery.py')})
