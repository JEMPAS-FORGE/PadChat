"""Exercise both branches of the new dial using the extracted release addon."""
from pathlib import Path
from PIL import Image
test=Path(__file__).with_name('test-options-experience.py')
base=test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0]
env={'__file__':str(test)}
exec(base,env)
l=env['l']
l.execute(r"""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('keep');P:ShowOptions()
assert(P.db.voiceOptions.voiceControllerDevice=='AUTO' and not P:UXDirty())
local old=P.db.voiceOptions
P:UXFocus(P.channelMode);P:OptionsAction('right')
assert(P.uxControls[P.uxIndex]==P.voiceDevice)
P:OptionsAction('activate');assert(#P.uxPicker.entries==4)
P:OptionsAction('down');P:OptionsAction('close');assert(not P:UXDirty())
for i,name in ipairs({'PS5','PS4','XINPUT','AUTO'}) do
 P.voiceDevice.scripts.OnClick()
 assert(P.uxPicker.selected==i)
 P.uxModal.controls[(i%4)+1].scripts.OnClick()
 assert(P.pendingVoice.voiceControllerDevice==name and P:UXDirty())
 assert(P:VoiceSyncNeeded() and P.voiceSave.text:GetText()=='Save')
 assert(P.db.voiceOptions.voiceControllerDevice~=name and P:UXSave())
 assert(P.db.voiceOptions.voiceControllerDevice==name and not P:UXDirty())
 for _,k in ipairs({'pad','padMod','key','mic','enabled'}) do assert(P.db.voiceOptions[k]==old[k]) end
end
assert(P:GetText()=='keep' and #sent==0 and reloads==0)
""")
print("Controller picker, persistence and isolation passed")
