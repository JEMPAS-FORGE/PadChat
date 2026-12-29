"""Exercise the actual Controls menu and its save boundary in Lua 5.1."""
from pathlib import Path
test=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
local mode='sony'
function P:ControllerBindingMode() return mode end
function GetCVar(k)if k=='GamePadEmulateShift' then return 'PADLTRIGGER' end end
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('untouched');P:ShowOptions()
local function key(k)P:OptionsAction(k)end
local function hit(b)assert(b:IsShown());b.scripts.OnClick(b)end
local function pick(i)hit(P.uxModal.controls[i])end
local start=P.db.voiceOptions
local wire=P.db.voiceSettingsWire
local mic=start.mic
local kb=P:VoiceBindingKey(start)
-- Find the button with the D-pad from the Controls tab.
for i=1,10 do key('down') end
for i=1,3 do
 if P.uxControls[P.uxIndex]==P.bindController then break end
 key('right')
end
assert(P.uxControls[P.uxIndex]==P.bindController,'unreachable combo setup')
key('activate');key('activate')
assert(not P.uxModal and P.pendingVoice.pad=='RSTICK' and P.pendingVoice.padMod=='LTRIGGER')
assert(P.voiceInfo:GetText():find('Hold L2, then press R3',1,true),P.voiceInfo:GetText())
assert(P.db.voiceOptions==start and start.pad=='SHARE' and P.db.voiceSettingsWire==wire and reloads==0)
P:UXSaveReload()
assert(P.uxModal.kind=='dialog' and P.uxModal.index==2)
key('activate');assert(P.db.voiceOptions==start)
assert(P:UXSave() and P.db.voiceSettingsWire:find(';RSTICK;LTRIGGER;',1,true))
P:InitVoiceOptions()
assert(P.db.voiceOptions.pad=='RSTICK' and P.db.voiceOptions.padMod=='LTRIGGER')
assert(P:VoiceBindingKey()==kb and P.db.voiceOptions.mic==mic)
-- All three rows are independently editable. Cancel after the held choice.
hit(P.bindController);pick(2);pick(3);key('close')
assert(P.pendingVoice.pad=='RSTICK' and P.pendingVoice.padMod=='LTRIGGER')
hit(P.bindController);pick(2);pick(3);hit(P.uxNextPage);hit(P.uxNextPage)
assert(not P.uxNextPage:IsShown());hit(P.uxPreviousPage);hit(P.uxPreviousPage)
assert(not P.uxPreviousPage:IsShown());pick(3)
assert(P.pendingVoice.pad=='LSTICK' and P.pendingVoice.padMod=='RTRIGGER')
hit(P.bindController);pick(3);pick(1);hit(P.uxNextPage);hit(P.uxNextPage);pick(2)
assert(P.pendingOptions.button=='PADLSHOULDER' and P.pendingOptions.modifier=='NONE')
hit(P.bindController);pick(4);pick(2);pick(5)
assert(P.pendingOptions.channelButton=='PADRSTICK' and P.pendingOptions.channelModifier=='PADLTRIGGER')
hit(P.bindController);pick(1)
assert(P.uxModal.kind=='dialog' and P.uxModalTitle:GetText()=='Shortcut unavailable')
key('activate')
assert(P.pendingVoice.pad=='LSTICK' and P.pendingVoice.padMod=='RTRIGGER')
assert(P:UXSave());P:InitDB()
assert(P.db.bindings.button=='PADLSHOULDER' and P.db.bindings.channelButton=='PADRSTICK')
assert(P.db.voiceOptions.pad=='LSTICK' and P.db.voiceOptions.padMod=='RTRIGGER')
P.pendingOptions.channelButton='NONE';P.pendingOptions.channelModifier='NONE'
P.pendingOptions.button='NONE'
-- Each supported voice pair can be chosen without assigning a temporary button.
local count=0
for _,device in ipairs({'sony','xbox','unknown'}) do
 mode=device~='unknown' and device or nil
 for index,held in ipairs({'NONE','LTRIGGER','RTRIGGER','LSHOULDER','RSHOULDER'}) do
  for _,primary in ipairs(P.voiceButtonChoices) do
   if primary~='NONE' and primary~=held then
    hit(P.bindController);pick(2);pick(index)
    local pos
    for i,e in ipairs(P.uxPicker.entries)do assert(e.value~=held);if e.value==primary then pos=i end end
    assert(pos)
    while math.floor((P.uxPicker.selected-1)/6)<math.floor((pos-1)/6) do hit(P.uxNextPage) end
    while math.floor((P.uxPicker.selected-1)/6)>math.floor((pos-1)/6) do hit(P.uxPreviousPage) end
    pick((pos-1)%6+1)
    assert(not P.uxModal and P.pendingVoice.pad==primary and P.pendingVoice.padMod==held)
    count=count+1
   end
  end
 end
end
assert(count==228 and #sent==0 and reloads==0 and P:GetText()=='untouched')
print('PASS 76 PTT combinations x 3 controller detection modes, preset, conflict, cancellation, pages, draft and save persistence')
""")
