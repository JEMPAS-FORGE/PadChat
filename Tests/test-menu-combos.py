"""Drive the keyboard's actual action buttons without WoW, chat or audio."""
from pathlib import Path
fixture=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute(\x27\x27\x27\nP:InitDB()")[0],env)
env['l'].execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
local L,R='PADLSHOULDER','PADRSHOULDER'
local function key(k,d) local b=P.buttons[k];b.scripts.OnClick(b,'LeftButton',d) end
local function press(k) key(k,true);key(k,false) end
local function tick(n) clock=clock+n;P.frame.scripts.OnUpdate(P.frame,n) end
local function pick(i) P.tool.index=i;P:Act('select') end
local cycles=0
function P:CycleVoiceChannel() cycles=cycles+1 end
function P:ControllerBindingMode() return 'sony' end
P:Open();P:SetText('draft');local route=P.displayRoute
assert(P.hint2.text:match('L1') and P.hint2.text:match('R1'))
press(L);assert(cycles==1 and not P.tool)
key(L,true);tick(.41);assert(P.tool and P.tool.wheel);P.frame.scripts.OnGamePadStick(P.frame,'Right',1,0)
local n=P.tool.index;assert(n==3);key(L,false);assert(P.tool.index==n and cycles==1)
press('PAD2');assert(not P.tool and P.displayRoute==route)
key(L,true);clock=clock+.5;key(L,false);assert(P.tool.wheel and cycles==1);P:CloseTools()
key(R,true);tick(.5);assert(P.hint.text:match('Friends') and P.hint2.text:match('Square'))
key(R,false);assert(P.model.row==2 and not P.tool)
key(R,true);tick(.5);assert(P.keyboardHint.text:match('Windows desktop'))
key(L,true);tick(1.6);key(L,false);key(R,false)
assert(not P.menuHold and not P.tool and cycles==1 and P.model.row==2 and P:GetText()=='draft')
key(R,true);tick(.5);key(L,true);tick(.3);key(R,false);key(L,false)
assert(not P.menuHold and not P.tool and cycles==1 and P.model.row==2)
press(R);assert(P.model.row==1);P.model.row=2;P.model.col=5;P:Refresh()
local expected={PADDUP='Link a bag item',PADDLEFT='Whisper a friend',PADDRIGHT='Battle.net whispers',PADDDOWN='Quick messages',PAD3='Edit draft',PAD4='Recent'}
for k,title in pairs(expected) do
 for _,reverse in ipairs({false,true}) do
  key(R,true);key(k,true);assert(P.tool and P.tool.title==title,k)
  if k=='PAD4' then
   assert(P.tool.items[1].firstChat and P.preview.text=='No recent conversations yet.')
  end
  tick(.65);key(reverse and R or k,false);key(reverse and k or R,false)
  assert(P.tool.index==1 and not P.menuHold and not P.repeatAction)
  assert(P:GetText()=='draft' and P.displayRoute==route and not P.sendButton:IsShown())
  P:PrepareSend();assert(not P.justSent);press('PAD2');assert(not P.tool)
  assert(P.model.row==2 and P.model.col==5)
 end
end
P:ShortcutMenu();pick(1);assert(P.tool.title:match('Keyboard combos'))
pick(2);pick(9);assert(P:Studio().menus[2]=='History')
P:CloseTools();key(R,true);press('PADDLEFT');key(R,false);assert(P.tool.title=='Sent here this session')
P:CloseTools();P:KeyboardComboMenu();pick(8);pick(1);assert(P:Studio().menus[2]=='History')
pick(8);pick(2);assert(not P:Studio().menus)
pick(7);P:CloseTools();key(L,true);tick(.5);key(L,false);assert(cycles==2 and not P.tool)
P:KeyboardComboMenu();pick(7);P:CloseTools()
P.db.voiceOptions.pad='WEST';P.db.voiceOptions.padMod='RSHOULDER';P.db.voiceOptions.enabled=true
key(R,true);assert(P.hint2.text:match('Reserved'));press('PAD3');key(R,false);assert(not P.tool and P:GetText()=='draft')
P.db.voiceOptions.pad='RSTICK';P.db.voiceOptions.padMod='LTRIGGER'
-- Only up events, with a mapped shoulder sample before the click.
local state={buttons={false,false}}
C_GamePad={GetActiveDeviceID=function() return 4 end,GetDeviceMappedState=function() return state end,
 ButtonBindingToIndex=function(k) return k==L and 0 or k==R and 1 or 2 end}
state.buttons[2]=true;tick(.04);key('PADDLEFT',false);state.buttons[2]=false;key(R,false)
assert(P.tool.title=='Whisper a friend' and P.tool.index==1);P:CloseTools()
state.buttons[2]=true;tick(.04);state.buttons[3]=true
C_GamePad.ButtonBindingToIndex=function(k) return k==L and 0 or k==R and 1 or k=='PAD3' and 2 or 3 end
state.buttons[2]=false;key(R,false);state.buttons[3]=false;key('PAD3',false)
assert(P.tool.title=='Edit draft' and P:GetText()=='draft');P:CloseTools()
state.buttons[1]=true;tick(.04);tick(.41);state.buttons[1]=false;key(L,false)
assert(P.tool.wheel and cycles==2);P:CloseTools()
P:Close();state.buttons[2]=true;P:Open();tick(.5);state.buttons[2]=false;key(R,false)
assert(not P.menuHold and not P.tool)
key(R,true);P:Close();assert(not P.menuHold and not bindings[R] and not bindings[L])
P:Open();key(L,true);combat=true;P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_REGEN_DISABLED')
assert(not P.open and not P.menuHold and not P.tool and #sent==0 and cycles==2)
""")
print('PASS keyboard menu shortcuts, draft and destination, settings, held buttons, mapped releases, combat')
