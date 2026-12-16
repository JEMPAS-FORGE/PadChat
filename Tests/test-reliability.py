"""Offline, read only production Lua loaded in TOC order. No chat, mic or game."""
from pathlib import Path
source=Path(__file__).with_name('test-voice-polish.py')
env={'__file__':str(source)}
exec(source.read_text(encoding='utf8').split("print('Voice polish')")[0],env)
addon,stage,commit=[env[k] for k in ('addon','stage','commit')]
l=addon()
l.execute("""
P.db.voiceOptions.draftFirst=true
P.db.voiceOptions.review=false
P.db.voiceOptions.correctChat=true
P:Studio().dictionary={hoard="Horde", bad="/invite", extra="two words"}
P:WriteChatWords()
assert(P.db.chatWordPairs=='hoard=Horde')
""")
stage(l,'Invite me')
commit(l,'ISSUED')
l.execute("""assert(P.open and P:GetText()=='Invite me' and #sent==0)
 P:Close();P:PrepareVoiceProbe()
 P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;helper-0.2.3-beta.1')
 assert(P.helperBuild=='0.2.3-beta.1')
 P.deliveryStatus='Secret'; P.db.voiceOptions.mic='Private'
 local report=P:DiagnosticReport()
 assert(not report:find('Private') and not report:find('Secret') and not report:find('Invite me') and report:find('0.2.3',1,true))
""")
l=addon()
l.execute("""
 local slots={};local occupied=true
 function GetBindingAction(key,over) if occupied and (key=='CTRL-SHIFT-F1' or over and key=='CTRL-SHIFT-F5') then return 'OTHER' end return '' end
 function SetOverrideBindingClick(owner,priority,key,button) slots[key]=button end
 P.refreshDirectSlots()
 assert(not slots['CTRL-SHIFT-F1'] and not slots['CTRL-SHIFT-F5'] and P.db.voiceBlockedKeys=='1,5')
 occupied=false;P.refreshDirectSlots()
 assert(slots['CTRL-SHIFT-F1']=='PadChatPTTDirectSend' and slots['CTRL-SHIFT-F5']=='PadChatPTTAbort' and P.db.voiceBlockedKeys=='')
 P.db.voiceOptions.draftFirst=true;combat=true;P:PrepareVoiceProbe()
 assert(not P.open and not P.voiceDraft and #sent==0)
 assert(not P.voiceProbeMarker or not P.voiceProbeMarker:find('%%2Fs;'))
""")
print('PASS explicit draft, corrections wire, version, redaction, collision/recovery, combat')
