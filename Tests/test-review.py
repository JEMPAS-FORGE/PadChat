"""Offline PadChat review. Run with Python 3 and lupa.lua51. No game or microphone."""
import contextlib
import io
from pathlib import Path
import runpy
import zlib

root = Path(__file__).resolve().parents[2]
local = Path(__file__).resolve().parents[1]

issues = []


def check(label, good, evidence):
    print('PASS' if good else 'FAIL', label, evidence)
    if not good:
        issues.append(label)


def load_addon(source):
    runtime = source / 'Tests/test-runtime.py'
    # Reuse only the simulated WoW environment. Load every addon module in TOC order.
    setup, marker, _ = runtime.read_text(encoding='utf-8-sig').partition('for name in [')
    assert marker, 'Review the fixture loader before running against a different harness'
    env = {'__file__': str(runtime)}
    exec(compile(setup, str(runtime), 'exec'), env)
    lua = env['l']
    addon = source / 'PadChat'
    for file in (addon / 'PadChat.toc').read_text(encoding='utf-8-sig').splitlines():
        if file.endswith('.lua'):
            lua.execute((addon / file).read_text(encoding='utf-8-sig'), 'PadChat', lua.globals().P)
    lua.execute("P:InitDB(); P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')")
    return lua


for source in (local,):
    print(source.name)
    lua = load_addon(source)
    before, shown, macro = lua.execute("""
        P.db.bindings.separateChannel=true; P.db.bindings.channelKey='F6'; P:ApplyOpenBindings()
        P:RememberVoiceChannel('WHISPER','Friend-Realm')
        P:Open(); P:SetText('private draft')
        local before=P.channel:GetText()
        PadChat_CycleChannel()
        P.sendButton.scripts.PreClick()
        return before,P.channel:GetText(),P.sendButton.attrs.macrotext
    """)
    assert 'Friend-Realm' in before
    check('No public send under a whisper label',
          shown != before or not macro or macro.startswith('/w Friend-Realm '),
          (before, shown, macro))

    lua = load_addon(source)
    token = lua.execute("""
        channelName='General - Test'
        function GetChannelList() return 4,channelName,false end
        C_ChatInfo={SendChatMessage=function(text,kind,lang,target) table.insert(sent,kind..' '..target) end}
        P:RememberVoiceChannel('CHANNEL',4); P:PreparePTT()
        return P.directVoiceToken
    """)
    assert token
    checksum = zlib.adler32(b'/4\nhello')
    # The runtime mock does not raise OnTextChanged on SetText.
    lua.execute('P.pttBox:SetText(...); P.pttBox.scripts.OnTextChanged(P.pttBox)',
                f'PCVD1;7;{token};/4;hello;{checksum}')
    assert lua.eval('P.directVoicePending ~= nil')
    count, issued = lua.execute("""
        P:PTTReleaseFocus(); channelName='Trade - City'
        P:CommitDirectVoice()
        return #sent,sent[1]
    """)
    check('Refuse reused General slot', count == 0, (count, issued))

    lua = load_addon(source)
    probe, delivery, shortcut = lua.execute("""
        P.db.bindings.keyboard='F9'; P:ApplyOpenBindings()
        P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'ADDON_ACTION_BLOCKED','PadChat','Example')
        P:ApplyOpenBindings()
        P:RememberVoiceChannel('SAY'); P:PrepareVoiceProbe()
        local marker=P.pttBox:GetText() or ''
        if P.voiceProbeToken then P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;') end
        P:PreparePTT()
        return marker,P.directVoiceToken,bindings.F9 and bindings.F9.name
    """)
    check('Do not advertise normal dictation when delivery is paused',
          ';NORMAL;%2Fs;' not in probe or bool(delivery), (probe, delivery))
    check('Release paused keyboard shortcut', not shortcut, shortcut)

    lua = load_addon(source)
    warning, saved, binding = lua.execute("""
        function GetBindingAction(k,over)
            if k=='F7' and over then return 'CLICK OtherAddon:LeftButton' end
            return ''
        end
        local v={enabled=true,pad='NONE',padMod='NONE',key=118,keyName='F7',kind='keyboard',
                 mods=0,mic='@windows-default',startup='KEEP'}
        local w=P:VoiceBindingWarnings(v)
        local ok=P:SaveVoiceOptions(v)
        return w,ok,bindings.F7 and bindings.F7.name
    """)
    check('Warn before taking another addon shortcut', bool(warning) or not saved or not binding,
          (warning, saved, binding))

    lua = load_addon(source)
    lua.execute("""
        P:RememberVoiceChannel('WHISPER','Friend-Realm');P:Open();P:SetText('keep private')
        P:RememberVoiceChannel('SAY');assert(P:VoiceDestination()=='/s')
        P:PrepareSend();assert(P.sendButton.attrs.macrotext=='' and P:GetText()=='keep private')
        clock=clock+7;P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
        P:SetText('edited draft');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
        P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s edited draft')
        P:RememberVoiceChannel('YELL');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
        P:Close();P:Open();P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
        assert(#sent==0)
    """)
    print('PASS Changed destination confirmation, timeout, edits and close')
    lua = load_addon(source)
    lua.execute("""
        channelName='General - First'
        function GetChannelList() return 4,channelName,false end
        P:RememberVoiceChannel('CHANNEL',4);P:PrepareVoiceProbe()
        P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;')
        channelName='General - Second';assert(not P:VoiceDestination())
        P:RememberVoiceChannel('CHANNEL',4);P:PreparePTT()
        assert(not P.directVoiceToken and P.pttBox:GetText():find('CKPTT_DENIED:',1,true))
        P:PTTReleaseFocus();P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
        assert(P.directVoiceToken)
    """)
    print('PASS Reassigned slot during recording and explicit reselection')
    lua = load_addon(source)
    lua.execute("""
        local o=P.openBindingOwner
        P.db.bindings.keyboard='F9';P:ApplyOpenBindings()
        combat=true
        o.scripts.OnEvent(o,'ADDON_ACTION_BLOCKED','OtherAddon','Example')
        assert(not P.tvActionFailed)
        o.scripts.OnEvent(o,'ADDON_ACTION_FORBIDDEN','PadChat','Example')
        assert(P.pausePending and bindings.F9)
        combat=false;o.scripts.OnEvent(o,'PLAYER_REGEN_ENABLED')
        assert(not bindings.F9 and not P.pausePending and not bindings[P:VoiceBindingKey()])
        assert(bindings['CTRL-SHIFT-F2'] and not bindings['CTRL-SHIFT-F9'])
        o.scripts.OnEvent(o,'GROUP_ROSTER_UPDATE');assert(not bindings.F9)
    """)
    print('PASS Combat cleanup deferred, no rebind while paused')
    lua = load_addon(source)
    lua.execute("""
        P.db.bindings.channelKey='F6';P.db.bindings.keyboard='F9'
        function GetBindingAction(key,over)
            if key=='F9' and over then return 'CLICK Other:LeftButton' end
            if key=='F6' then return over and 'CLICK Third:LeftButton' or 'ACTIONBUTTON3' end
            if key=='F7' and over then return 'CLICK PadChatVoiceKey:LeftButton' end
            return ''
        end
        local w=P:BindingWarning()
        assert(w:find('CLICK Other:') and w:find('CLICK Third:') and w:find('ACTIONBUTTON3'))
        assert(#P:BindingConflicts('F7')==0)
    """)
    print('PASS Keyboard and cycle key warnings, native and effective overrides')

# Extend the local physical-button fixture in memory. Its normal trigger() polls
# between button edges. Here the physical trigger arrives first with no intervening poll.
test = local / 'Tests/test-physical-r3.py'
script = test.read_text(encoding='utf-8-sig')
marker = 'P:Close();focus=nil;P:ApplyVoiceBindings()'
assert script.count(marker) == 1
extra = """
left=true;GamepadMode.OnCrossBarModifierChanged('left',true)
press(true);poll();hold();press(false);trigger(false)
sameFrameWheels=wheels; sameFramePings=plain
plain=0;wheels=0;wheelRelease=0
"""
env = {'__file__': str(test)}
with contextlib.redirect_stdout(io.StringIO()):
    runpy.run_path(str(test))
    exec(compile(script.replace(marker, marker + extra), str(test), 'exec'), env)
counts = env['lua'].execute('return sameFrameWheels,sameFramePings')
check('L2 then R3 in one frame opens no ping wheel or ping', counts == (0, 0), counts)
raise SystemExit(1 if issues else 0)
