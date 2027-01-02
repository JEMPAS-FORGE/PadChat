"""Run the actual event handlers using mock devices only."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split("l.execute('''\nP:InitDB()")[0],env)
env['l'].execute(r'''
P:InitDB()
local o=P.openBindingOwner
local function event(e,...) o.scripts.OnEvent(o,e,...);o.scripts.OnUpdate(o,.04) end
local bindingButtons={}
local bind=SetOverrideBindingClick
function SetOverrideBindingClick(owner,priority,key,name,button)
 bindingButtons[key]=button
 return bind(owner,priority,key,name,button)
end
event('PLAYER_LOGIN')
P:NoteInput(true)
assert(bindingButtons.F9=='RightButton')
widgets.PadChatToggle.scripts.OnClick(nil,bindingButtons.F9)
assert(P.open and not P:PadHints())
P:Close()
P:Open()
assert(not P:PadHints() and P.preview.text:find('Click here') and P.hint2.text:find('Esc'))
local family='sony'
function P:ControllerBindingMode() return family end
P.db.voiceOptions.enabled=true
P.db.voiceOptions.pad='RSTICK';P.db.voiceOptions.padMod='LTRIGGER'
event('GAME_PAD_ACTIVE_CHANGED',true)
assert(P.hint.text:find('D%-pad') and P.preview.text:find('L2 + R3',1,true))
event('GLOBAL_MOUSE_DOWN','LeftButton')
assert(not P:PadHints() and P.hint.text:find('Click') and P.preview.text:find(P:VoiceBindingKey(P.db.voiceOptions),1,true))
event('GAME_PAD_CONNECTED',1);assert(not P:PadHints())
P:RememberVoiceChannel('WHISPER','Example-Realm');P:SetText('unsent')
local draft=P.model
local writes=0
local original=SetOverrideBindingClick
function SetOverrideBindingClick(...) writes=writes+1;return original(...) end
P.boundControllerMode=family
for i=1,15 do
 event('GAME_PAD_ACTIVE_CHANGED',true)
 assert(P.hint2.text:find('Options') and not P.hint2.text:find('Click'))
 event('GAME_PAD_ACTIVE_CHANGED',false)
 assert(P.hint2.text:find('Click') and not P.hint.text:find('D%-pad'))
 assert(P.model==draft and P:GetText()=='unsent' and P:VoiceDestination()=='/w Example-Realm')
end
assert(writes==0 and not P.keyboardDispatch and not focus and #sent==0)
family='xbox';event('GAME_PAD_ACTIVE_CHANGED',true)
assert(P.hint2.text:find('Start') and P.hint.text:find('A'))
P:Wheel();event('GAME_PAD_ACTIVE_CHANGED',false)
assert(P.tool and P.tool.wheel and P.hint2.text:find('Click a channel'))
event('GAME_PAD_ACTIVE_CHANGED',true)
assert(P.hint2.text:find('Right stick') and P.hint2.text:find('Aim and release'))
P:CloseTools()
P:ShowOptions();assert(P.uxFooter.text:find('D%-pad'))
event('GLOBAL_MOUSE_DOWN','LeftButton');P:UXFocus(P.optionKey)
assert(P.uxFooter.text:find('Click') and P.voiceInfo.text:find('key or mouse button'))
P.voiceInfo:SetText('Existing warning')
event('GAME_PAD_ACTIVE_CHANGED',true)
assert(P.uxFooter.text:find('D%-pad') and P.voiceInfo.text=='Existing warning')
event('GAME_PAD_DISCONNECTED',1);assert(P.uxFooter.text:find('Click'))
assert(not P:UXDirty() and #sent==0 and not focus)
Minimap=CreateFrame('Frame','Minimap');P:InitMinimapButton()
GameTooltip={SetOwner=function(self)self.lines={}end,AddLine=function(self,v)table.insert(self.lines,v) end,
 Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end}
local function tooltip()
 local b=P.minimapButton
 b.scripts.OnEnter(b)
 assert(GameTooltip.visible)
 local txt=table.concat(GameTooltip.lines,' | ')
 b.scripts.OnLeave(b)
 assert(not GameTooltip.visible)
 return txt
end
P.db.bindings.keyboard='CTRL-F8'
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
assert(tooltip():find('CTRL + F8',1,true) and tooltip():find('Right%-click'))
P:NoteInput(true)
assert(tooltip():find('LT + Back',1,true) and not tooltip():find('Touchpad'))
family='sony'
assert(tooltip():find('L2 + Touchpad',1,true) and not tooltip():find('Right%-click'))
print('PASS mouse, keyboard, Sony and Xbox hints, retained draft, settings warnings and no binding rewrites')
''')
