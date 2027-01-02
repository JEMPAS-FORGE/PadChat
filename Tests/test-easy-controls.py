"""Real PadChat keyboard, fake input, no network, game or microphone."""
from pathlib import Path
src=Path(__file__).with_name('test-word-fix.py')
g={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split('def speak')[0],g)
run,l=g['run'],g['l']
run("""
P:SetText('looking');P:Act('suggest');press('PAD1')
assert(P:GetText()=='looking for group ',P:GetText())
P:SetText('yes')
local btn=P.buttons.PAD4
local time=GetTime;local now=time();GetTime=function()return now end
btn.scripts.OnClick(btn,'LeftButton',true);now=now+.5;P.frame.scripts.OnUpdate(P.frame,.5)
btn.scripts.OnClick(btn,'LeftButton',false)
assert(P.tool and P.tool.title=='Punctuation')
press('PAD1');assert(P:GetText()=='yes.',P:GetText())
press('PAD4');assert(P:GetText()=='yes. ')
GetTime=time
P:SetText('hi');P:Studio().commands=true
assert(P:DraftPhrase('new sentence'));assert(P:GetText()=='hi. ')
P:Studio().commands=false
P:SetText('');assert(P:DraftPhrase('new sentence'));assert(P:GetText():lower():find('new sentence'))
assert(P:AddApprovedHint('Sungrass'));local words=P.db.voiceOptions.vocabulary
assert(P:AddApprovedHint('sungrass') and words==P.db.voiceOptions.vocabulary)
assert(not P:AddApprovedHint('bad|hint'))
assert(P:CheckConnections():find('Controller'))
local saved=GetBindingAction
GetBindingAction=function(key) if key==P.db.bindings.keyboard then return 'EXAMPLE_BINDING' else return '' end end
assert(P:CheckConnections():find('EXAMPLE_BINDING'))
GetBindingAction=saved
local oldGlyph=GetBindingText
GetBindingText=function(key)return '|A:'..key..':14:14|a' end
P:MenuHints(true);assert(P.hint.text:find('|A:') and P.hint2.text:find('|A:'))
GetBindingText=oldGlyph
P:SetText(string.rep('a',215))
""")
g['env']['stage'](l,'additional example words')
g['env']['commit'](l,'REFUSED')
run("""
assert(P:DraftRetry() and P.keyboardHint.text:find('Shorten'))
local last=P.model.retryVoice
local id=last.identity;last.identity='invalid';assert(not P:DraftRetry());last.identity=id
P:RetryDraft();assert(P:GetText()==string.rep('a',215) and P:DraftRetry())
for i=1,25 do press('PAD3') end
P:Act('suggest');press('PAD1')
assert(P:GetText()==string.rep('a',190)..' additional example words',P:GetText())
assert(not P:DraftRetry() and #sent==0)
assert(P.helperContact and P:CheckConnections():find('Last reply'))
P:SetText('looking');assert(P.keyboardHint.text:find('punctuation'))
P:Act('suggest');press('PAD1');P:PunctuationMenu();press('PAD1')
assert(P:GetText()=='looking for group.')
P:SetText('')
C_FriendList={GetNumFriends=function()return 2 end,GetFriendInfoByIndex=function(i)
 return {name=({'Maple','Willow'})[i],connected=true} end}
P:FriendWhispers();P:Act('right');press('PAD4')
assert(P.tool.items[1].pinned and P.tool.items[1].label:find('Willow'),P.tool.items[1].label)
P:CloseTools();P:FriendWhispers();assert(P.tool.items[1].pinned)
press('PAD4');assert(not P.tool.items[1].pinned)
P:CloseTools()
P:QuickMenu();P:Act('right');P:CloseTools();P:QuickMenu();assert(P.tool.index==2);P:CloseTools()
P:SetText('green tea and honey');assert(P:CursorToken(7)=='tea');assert(P:CursorToken(0)=='green')
P:FixWords(nil,7);assert(P.model.fix);P:CancelWordFix()
P.auctionOpen=true
for i=1,5 do P:TraceMenuStep('ahList');P:TraceMenuStep('ahWheel') end
assert(#P.recentSteps==6 and P.recentSteps[6].code=='auction-wheel')
P.auctionOpen=nil
P.model.retryVoice={expires=GetTime()-1}
assert(not P:DraftRetry() and not P.model.retryVoice)
assert(#sent==0)
""")
run("""
P:ChooseRoute('WHISPER','Nova-Moon')
P:SetText(string.rep('a',220))
""")
g['env']['stage'](l,'Truid.')
g['env']['commit'](l,'REFUSED')
run("""
assert(P:DraftRetry() and P.keyboardHint.text:find('Shorten by 7 bytes'))
P:BeginPhysicalTyping()
local input=P.typeBox
assert(focus==input)
input.text='aaa';input.scripts.OnTextChanged(input,true)
P:EndPhysicalTyping();P:Refresh()
assert(P:DraftRetry())
local b=P.keys[1][1]
b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnLeave(b);b.scripts.OnClick(b,'LeftButton')
assert(P:GetText()=='aaa' and P:DraftRetry())
b.scripts.OnMouseDown(b,'LeftButton');b.scripts.OnClick(b,'LeftButton')
assert(P:GetText()=='aaa Druid.' and not P:DraftRetry())
P:Act('suggest');press('PAD1')
assert(P:GetText()=='aaa' and P:VoiceDestination()=='/w Nova-Moon' and #sent==0)
P:Studio().commands=true
P.model.retryVoice={command=P:VoiceDestination(),body='start again',expires=GetTime()+120}
P:RetryDraft()
assert(P:GetText()=='aaa start again' and #sent==0)
P.model.retryVoice={command=P:VoiceDestination(),body='waiting',expires=GetTime()+120}
P:Refresh()
P.model.retryVoice.expires=GetTime()
P.frame.scripts.OnUpdate(P.frame,.1)
assert(not P.model.retryVoice and P.model.rows[1][1].action~='retryVoice' and #sent==0)
""")
print('PASS easy controls and refused draft recovery')
