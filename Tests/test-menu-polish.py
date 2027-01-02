from pathlib import Path
test=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
local mode='sony'
function P:ControllerBindingMode() return mode end
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P.db.voiceOptions.pad='RSTICK';P.db.voiceOptions.padMod='LTRIGGER';P.db.voiceOptions.enabled=true
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
P:Open();P:SetText('');P:Refresh()
assert(P.preview:GetText():find('L2 + R3',1,true),P.preview:GetText())
P:SetText('sample');P:Act('suggest');P:Act('up')
assert(P.topKey=='draft' and P.keyboardHint:GetText():find('Left or Right'))
P:Act('select');assert(P.topKey=='cursor' and P.keyboardHint:GetText():find('L2 + R3',1,true))
P:Act('close');assert(P:GetText()=='sample' and #sent==0);P:SetText('')
mode='xbox';P:Refresh();assert(P.preview:GetText():find('LT + RS',1,true))
P.db.voiceOptions.enabled=false;P:Refresh();assert(not P.preview:GetText():find('dictate'))
mode='sony';P.db.voiceOptions.enabled=true
P:SetText('Preserve this draft');P:ShowOptions()
P:UXSetPage('Voice');P:UXFocus(P.voiceReview);assert(P.voiceInfo:GetText():find('Send on release'))
P.voiceInfo:SetText('Warning');P:UXFocus(P.voiceMic);assert(P.voiceInfo:GetText()=='Warning')
P:UXSetPage('Help');P:UXFocus(P.autoSearch);assert(P.voiceInfo:GetText():find('Manual'))
P:UXSetPage('Appearance');P:UXFocus(P.keyScale);assert(P.voiceInfo:GetText():find('TV mode'))
P:UXSetPage('Controls')
P:UXFocus(P.voicePad)
assert(P.voiceInfo:GetText():find('Hold L2, then press R3.',1,true))
assert(P.uxActiveVoice:GetText():find('L2 + R3',1,true))
assert(P.optionButton.text:GetText()=='Touchpad')
P.voiceInfo:SetText('Test warning')
P:OptionsAction('left');assert(P.voiceInfo:GetText()=='Test warning')
P:UXSetPage('Controls');P.voicePad.scripts.OnClick()
local m=P.uxModal;assert(m.controls[m.index].currentLabel:IsShown())
P:OptionsAction('up');assert(P.uxModal.controls[m.index].currentLabel:IsShown())
P:OptionsAction('right')
for _,row in ipairs(P.uxModal.controls) do assert(not row.currentLabel or not row.currentLabel:IsShown()) end
P:OptionsAction('close')
assert(P.pendingVoice.pad=='RSTICK')
mode='xbox';P:UXRefresh();P:UXFocus(P.voicePad)
assert(P.voiceInfo:GetText():find('Hold LT',1,true));assert(P.optionButton.text:GetText()=='Back')
mode=nil;P:UXRefresh();assert(P.optionButton.text:GetText()=='Touchpad / Back')
for _,theme in ipairs({'Contrast','Dark'}) do
 P.pendingAppearance.theme=theme;P:UXRefresh()
 for _,page in ipairs({'Voice','Appearance','Help','Controls'}) do
  P:UXSetPage(page);for _,b in ipairs(P.uxControls) do P:UXFocus(b);assert(b.menuRim and b.menuMark) end
 end
end
-- Finish the pending theme dialog before testing the wheel in isolation.
P:UXClose()
assert(P.uxModal and P.uxModalTitle.text=='Keep your changes?')
P.uxModal.controls[2].scripts.OnClick()
assert(not P.uxModal and not P.optionsFrame:IsShown())
P:Open();P:Wheel()
assert(P.toolHub:IsShown() and P.toolTarget:GetText()=='Say')
P:ToolStick(1,1);assert(P.toolTarget:GetText()=='Party')
P.toolButtons[7].scripts.OnEnter(P.toolButtons[7]);assert(P.toolTarget:GetText()=='Battle.net')
P:QuickMenu();assert(not P.toolHub:IsShown() and P.toolHeading:GetText()=='Quick messages')
P:ToolAction('right');P:ToolAction('close')
assert(not P.toolHeader:IsShown() and P:GetText()=='Preserve this draft' and #sent==0)
assert(P.db.voiceOptions.pad=='RSTICK' and P.db.bindings.modifier=='PADLTRIGGER' and reloads==0)
""")
print('Menu previews, three themes, legend fallback, current markers, controller and mouse navigation, draft retention passed.')
