"""Exercise the display and spelling shortcuts with both input modes."""
from pathlib import Path

src = Path(__file__).with_name('test-options-experience.py')
env = {'__file__': str(src)}
exec(src.read_text(encoding='utf8').split("l.execute('''\nP:InitDB()")[0], env)
env['l'].execute(r'''
function P:ControllerBindingMode() return 'sony' end
P:InitDB()
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P.db.voiceOptions.enabled=true
P:NoteInput(true)
P:Open()
P:DraftPhrase('Meet us at Whaling caverns.')
P:Refresh()
assert(P.studioFooter and P.keyboardHint.text:find('Whaling caverns  >  Wailing Caverns',1,true),P.keyboardHint.text)
P:NoteInput(false);P:Refresh()
assert(P.keyboardHint.text:find('Click Fix name',1,true))
P:NoteInput(true);P:ShowOptions(true)
local function checkPage(page,count)
 P:UXSetPage(page)
 local n=0
 for _,title in ipairs(P.uxSections) do
  assert(title:IsShown()==(page==title.uxPage))
  if title:IsShown() then n=n+1 end
 end
 assert(n==count)
 for i,b in ipairs(P.uxControls) do
  local a=b.optionRect
  assert(a.x>=0 and a.x+a.w<=780 and a.y>=0 and a.y+38<=550)
  for j=1,i-1 do
   local r=P.uxControls[j].optionRect
   assert(a.x+a.w<=r.x or r.x+r.w<=a.x or math.abs(a.y-r.y)>=38,b.text.text)
  end
 end
end
checkPage('Controls',0);checkPage('Basics',3)
P:UXFocus(P.quickDisplay);P:UXAction('activate')
assert(P.uxModalTitle.text=='Display and wheels')
P:UXAction('close');assert(not P:UXDirty())
P:UXFocus(P.quickDictionary);P:UXAction('activate')
assert(P.uxModalTitle.text:find('WoW dictionary'))
P:UXAction('close');assert(not P:UXDirty())
-- Navigate to the quick settings using the real controller layout.
checkPage('Basics',3)
local function act(a) P:OptionsAction(a) end
local function click(b) b.scripts.OnClick(b,'LeftButton') end
for i=1,4 do act('down') end
for i=1,5 do
 if P.uxControls[P.uxIndex]==P.quickVendor then break end
 act('right')
end
assert(P.uxControls[P.uxIndex]==P.quickVendor)
act('activate')
local m=P.uxModal
assert(m.kind=='vendor' and m.index==3 and m.values.yards==25 and not P.db.vendorLimits)
assert(P.vendorPanel.status and P.vendorPanel.status:GetText()~='')
local previous=P.vendorPanel.status:GetText()
local reads=0
local original=P.VendorAlertPreview
function P:VendorAlertPreview(rule) reads=reads+1;return 'Range '..rule.yards end
P.vendorPanel.scripts.OnUpdate(P.vendorPanel,.55)
P.vendorPanel.scripts.OnUpdate(P.vendorPanel,.56)
assert(reads==1 and P.vendorPanel.status:GetText()=='Range 25')
P.VendorAlertPreview=original
assert(m.controls[4].reading.text==P.Coins(5,' ',16) and P.uxModalText.text:find('Cross'))
for i,b in ipairs(m.controls) do
 local a=b.optionRect
 assert(a.x>=0 and a.x+a.w<=780 and a.y>=100 and a.y+38<550)
 for j=1,i-1 do
  local r=m.controls[j].optionRect
  assert(a.x+a.w<=r.x or r.x+r.w<=a.x or math.abs(a.y-r.y)>=38)
 end
end
for i=1,3 do act('right') end
assert(m.values.yards==40 and P:VendorLimits().yards==25)
act('activate')
assert(P.uxPicker.current==40 and not P.vendorPanel:IsShown())
act('down');act('close')
assert(P.uxModal.values.yards==40 and P.uxModal.index==3 and P.vendorPanel:IsShown())
act('down');act('activate');act('down');act('activate')
assert(P.uxModal.values.profit==10 and P.uxModal.index==4)
for i=1,6 do act('down') end
if P.uxModal.index==10 then act('right') end
assert(P.uxModal.index==11)
act('activate')
assert(not P.uxModal and not P:UXDirty() and P:VendorLimits().yards==40 and P:VendorLimits().profit==10 and reloads==0)
P:NoteInput(false);click(P.quickVendor)
m=P.uxModal
click(m.controls[2]);assert(m.values.nearby and not m.values.shop)
for i,spec in ipairs(P.vendorAlertFields) do
 local row=m.controls[i+2]
 for n=1,#spec.values do click(row.arrows[-1]) end
 assert(m.values[spec.key]==spec.values[1])
 for n=1,#spec.values do row.scripts.OnMouseWheel(row,1) end
 assert(m.values[spec.key]==spec.values[#spec.values])
end
assert(P.uxModalText.text:find('scroll'))
click(m.controls[10]);assert(m.values.yards==25 and not m.values.shop)
click(m.controls[12]);assert(P:VendorLimits().yards==40 and P:VendorLimits().shop and not P.uxModal)
click(P.quickVendor)
click(P.uxModal.controls[3]);local cancel=P.uxModal.controls[#P.uxModal.controls];click(cancel)
assert(P.uxModal.kind=='vendor' and P.uxModal.values.yards==40)
click(P.uxModal.controls[1]);click(P.uxModal.controls[11])
assert(not P:VendorLimits().nearby and P:VendorLimits().shop)
P:FlipAlerts();assert(not P:VendorLimits().shop and not P:VendorLimits().nearby)
P:FlipAlerts();assert(P:VendorLimits().shop and not P:VendorLimits().nearby)
click(P.quickVendor);act('right');act('close')
assert(not P.uxModal and P.db.vendorLimits.yards==40)
click(P.quickVendor);m=P.uxModal
combat=true;click(m.controls[11]);act('right');combat=false
assert(P.uxModal==m and P.db.vendorLimits.yards==40)
P:UXDismissModal()
assert(not P.vendorPanel:IsShown() and not P:UXDirty() and not focus and #sent==0)
checkPage('Voice',2)
P.voiceDictionary.scripts.OnClick(P.voiceDictionary)
P.uxModal.controls[2].scripts.OnClick(P.uxModal.controls[2])
assert(P.pendingVoice.wowWords=='suggest' and P.db.voiceOptions.wowWords~='suggest')
assert(P.voiceDictionary.text.text:find('Suggest only') and P:UXDirty())
local entries,chosen={},nil
for i=1,9 do entries[i]={label='Name '..i,value=i} end
P:NoteInput(true)
P:UXPick('Choose spelling',entries,2,function(value) chosen=value end)
assert(P.uxModalText.text:find('Cross') and P.uxPicker.selected==2)
local wheel=P.uxModalFrame.scripts.OnMouseWheel
wheel(P.uxModalFrame,-1)
assert(not P:PadHints() and P.uxPicker.selected==8 and P.uxModalText.text:find('Scroll'))
assert(P.uxModalText.text:find('Page 2 of 2') and not chosen)
P:NoteInput(true);P:SettingsInputHints()
assert(P.uxModalText.text:find('Circle') and P.uxPicker.selected==8)
P:UXAction('activate')
assert(chosen==8 and not P.uxModal)
assert(P:GetText()=='Meet us at Whaling caverns.')
''')
print('PASS setup layout, correction preview, display and voice shortcuts, mouse paging and input changes')
