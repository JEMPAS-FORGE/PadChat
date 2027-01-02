from pathlib import Path
import runpy
root=Path(__file__).resolve().parent.parent
l=runpy.run_path(str(root/'Tests/test-runtime.py'))['l']
l.execute('''
P.db.voiceOptions.key=119;P.db.voiceOptions.keyName='F8'
P:ShowVoiceOptions();P.pendingVoice.pad='NONE';P.pendingVoice.mic='Test Microphone'
local base={F8='OPENALLBAGS'}
function GetBindingAction(key,overrides) assert(overrides==false);return base[key] or '' end
local reloads=0;function ReloadUI() reloads=reloads+1 end
local draft=P:GetText();local before=#sent
P:SaveVoiceWithWarnings();assert(reloads==0 and P.voiceSave.text:GetText()=='Accept conflicts & save')
assert(P.voiceInfo:GetText():find('OPENALLBAGS'))
P.voiceOptionsFrame:Hide();P:ShowVoiceOptions();P.pendingVoice.pad='NONE'
P:SaveVoiceWithWarnings();assert(reloads==0) -- dismissal cannot retain consent
base.F8='TOGGLEBAG1';P:SaveVoiceWithWarnings();assert(reloads==0 and P.voiceInfo:GetText():find('TOGGLEBAG1'))
P:SaveVoiceWithWarnings();assert(not P.reloadPrompt and P.voiceSave.text:GetText()=='Saved' and P.voiceOptionsFrame:IsShown())
assert(reloads==0 and base.F8=='TOGGLEBAG1')
P:ShowVoiceOptions();P.pendingVoice.pad='NONE';P.pendingVoice.mods=1
assert(P:VoiceBindingWarnings(P.pendingVoice)=='') -- Ctrl-F8 is separate
P.pendingVoice.pad='NORTH';P.pendingVoice.padMod='LTRIGGER';base.PAD4='ACTIONBUTTON3'
assert(P:VoiceBindingWarnings(P.pendingVoice):find('ACTIONBUTTON3'))
P.pendingVoice.enabled=false;assert(P:VoiceBindingWarnings(P.pendingVoice)=='');P.pendingVoice.enabled=true
P.pendingVoice.pad='NONE';P.pendingVoice.mods=0;base={}
for _,bad in ipairs({'/invite somebody','bad~name','bad`name','bad;name',string.rep('x',601),string.rep('a,',32)..'a'}) do assert(not P:ValidVoiceWords(bad),bad) end
assert(P:ValidVoiceWords("Thunder Bluff, Friend-Realm, é"))
P:BeginVoiceWords();P.voiceWordsBox:SetText('Thunder Bluff, Friend-Realm');P:EndVoiceWords(true)
assert(not focus and P.pendingVoice.vocabulary=='Thunder Bluff, Friend-Realm')
P:BeginVoiceWords();P.voiceWordsBox:SetText('discard me');P:VoiceOptionsAction('close')
assert(not P.voiceWordsEditing and P.pendingVoice.vocabulary=='Thunder Bluff, Friend-Realm')
P:NextVoiceGuide();assert(P.db.voiceGuideStep==1)
P.pendingVoice.mic='';P:NextVoiceGuide();assert(P.db.voiceGuideStep==1)
P.pendingVoice.mic='Test Microphone';P:NextVoiceGuide();assert(P.db.voiceGuideStep==2)
P.pendingVoice.key=27;P:NextVoiceGuide();assert(P.db.voiceGuideStep==2)
P.pendingVoice.key=119;P:NextVoiceGuide();assert(P.db.voiceGuideStep==3)
P:SaveVoiceWithWarnings();assert(not P.reloadPrompt and P.voiceSave.text:GetText()=='Saved' and P.voiceOptionsFrame:IsShown())
assert(reloads==0 and P.db.voiceGuideStep==4)
assert(P.db.voiceSettingsWire:find('Thunder Bluff%%2C Friend%-Realm$'))
P:InitDB();P:ShowVoiceOptions();assert(P.voiceInfo:GetText():find('Setup 4/4'))
local a=P.db.appearance
local theme,motion=a.theme,a.effects
for id,name in ipairs({'Warcraft','Modern','Horde','Alliance','Dark','Contrast','DeathKnight','DemonHunter',
 'Druid','Evoker','Hunter','Mage','Monk','Paladin','Priest','Rogue','Shaman','Warlock','Warrior'}) do
 for n,effect in ipairs({'Off','Subtle','Full'}) do
  a.theme=name;a.effects=effect
  P:PrepareVoiceProbe()
  local t=P.voiceProbeToken
  assert(t:match('^[0-9.]+$') and #t<=40 and t:sub(-7)==string.format('.77.%02d%d',id,n-1),name)
  assert(P.pttBox:GetText():find('PCVQ2;'..t..';TEST;',1,true)==1)
  P:ReadVoiceStatus('PCVS1;'..t..';ready;20;hello')
  assert(not P.voiceProbeToken and P.db.voiceGuideStep==4)
 end
end
a.theme=theme;a.effects=motion
P:PrepareVoiceProbe();local token=P.voiceProbeToken
local stale=token:gsub('^%d',function(d) return tostring((tonumber(d)+1)%10) end)
P:ReadVoiceStatus('PCVS1;'..stale..';test;20;hello');assert(P.db.voiceGuideStep==4 and P.voiceProbeToken==token)
P:ReadVoiceStatus('PCVS1;'..token..';ready;20;hello');assert(P.db.voiceGuideStep==4)
P:PrepareVoiceProbe();token=P.voiceProbeToken
P:ReadVoiceStatus('PCVS1;'..token..';test;20;');assert(P.db.voiceGuideStep==4)
P:PrepareVoiceProbe();token=P.voiceProbeToken
P:ReadVoiceStatus('PCVS1;'..token..';test;20;hello');assert(P.db.voiceGuideComplete and not P.db.voiceGuideStep)
assert(#sent==before and P:GetText()==draft)
P.voiceOptionsFrame:Hide()
''')
print('Passed conflict acknowledgement/invalidation, guided setup/resume/owned non-delivery test, vocabulary encoding/edit cancellation and controller access.')
