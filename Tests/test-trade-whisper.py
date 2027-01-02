"""Simulate clicking a character in Trade, then opening PadChat. No real chat."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
g={'__file__':str(src)}
exec(compile(src.read_text(encoding='utf8').split('for setup, words, expected in')[0],str(src),'exec'),g)
lua=g["lua"]
lua.execute("""
AuctionHouseFrame=nil;clock=clock+3;P.auctionOpen=nil;P.auctionClosedAt=nil
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
local sentBefore=#sent
local function openTell(name,text,kind)
 local b=whisper(false);b.kind=kind or 'WHISPER';b.target=name;b:SetText(text or '')
 function b:ClearFocus() switch(nil) end
 nativeChat=b
 if kind=='BN_WHISPER' then b:SetFocus() else ChatFrameUtil.SendTell(name) end
 return b
end
local b=openTell('Taylor-Realm')
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
local state={buttons={false,false}}
C_GamePad.GetActiveDeviceID=function()return 4 end
C_GamePad.GetDeviceMappedState=function()return state end
C_GamePad.ButtonBindingToIndex=function(key)return ({PADBACK=0,PADLTRIGGER=1})[key]end
P.padInactive=nil;P:PollOpeningChord(.05);state.buttons={true,true};P:PollOpeningChord(.05)
assert(P.open and not P.searchField and not focus and P:VoiceDestination()=='/w Taylor-Realm')
assert(b.kind=='SAY' and P:GetText()=='')
P:RememberIncomingVoiceWhisper('Other-Realm')
P:SetText('Could you enchant my weapon?')
P:PrepareSend()
assert(P.sendButton.attrs.macrotext=='/w Taylor-Realm Could you enchant my weapon?',P.sendButton.attrs.macrotext)
P:Close()
b=openTell('Casey-Realm');PadChat_Toggle()
assert(P.open and P:GetText()=='' and P:VoiceDestination()=='/w Casey-Realm')
assert(P.conversations[1].model.text=='Could you enchant my weapon?')
P:Close()
b=openTell('Other-Realm','Hey there');PadChat_Toggle()
assert(P.open and P:GetText()=='Hey there' and P:VoiceDestination()=='/w Other-Realm')
P:Close()
b=openTell('Other-Realm','Different');PadChat_Toggle()
assert(not P.open and focus==b and b.text=='Different')
b:ClearFocus()
b=openTell('Example#0000','','BN_WHISPER');PadChat_Toggle()
assert(P.open and P:VoiceDestination():match('^/bnw 17%.') and P:GetText()=='')
P:Close()
b=openTell('Unknown#9999','','BN_WHISPER');PadChat_Toggle()
assert(not P.open and focus==b)
b:ClearFocus()
b=openTell('Casey-Realm','/run something');PadChat_Toggle()
assert(not P.open and focus==b)
b:ClearFocus()
b=openTell('Casey-Realm');b.protected=true;PadChat_Toggle()
assert(not P.open and focus==b)
b:ClearFocus()
b=openTell('Sam-Realm','/w Sam-Realm ','SAY');PadChat_Toggle()
assert(P.open and P:GetText()=='' and P:VoiceDestination()=='/w Sam-Realm')
P:Close()
-- A player link can focus Tell without calling SendTell. On controller
-- handoff native focus may vanish on the same frame as the touchpad edge.
local function link(who)
 local box=whisper(false);box.kind='WHISPER';box.target=who
 function box:ClearFocus() switch(nil) end
 nativeChat=box;box:SetFocus()
 state.buttons={false,true};P:PollOpeningChord(.05)
 return box
end
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('')
b=link('First Last');b:ClearFocus();nativeChat=nil
state.buttons={true,true};P:PollOpeningChord(.05)
assert(P.open and P.tool and P.tool.title=='Confirm whisper' and P.tool.items[1].label=='Whisper First Last')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:RememberIncomingVoiceWhisper('Intervening-Player')
P:Act('select');assert(not P.tool and P.channel.text=='Whisper First Last' and P:VoiceDestination()=='/w First-Last')
assert(P.keyboardHint.text:find('First Last'))
P:SetText('Hello');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/w First-Last Hello')
P:Close();P:RememberVoiceChannel('SAY');P:SetText('')
b=link('Other Name');b:ClearFocus();nativeChat=nil;PadChat_Toggle()
assert(P.tool.title=='Confirm whisper');P:Act('close');assert(not P.open and P:VoiceDestination()=='/s')
b=link('Slow Switch');b:ClearFocus();nativeChat=nil;clock=clock+4;PadChat_Toggle()
assert(P.tool and P.tool.title=='Confirm whisper' and P.tool.items[1].label=='Whisper Slow Switch')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='');P:Act('close')
b=link('New Name');b:ClearFocus();nativeChat=nil;clock=clock+7;PadChat_Toggle()
assert(P.open and not P.tool and P:VoiceDestination()=='/s')
assert(P.model.contactAction and P.model.contactAction.action=='fromChat')
P.model.row=1;P.model.col=1;P:Act('select')
assert(P.tool and P.tool.title=='Confirm whisper');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:Act('close');PadChat_Toggle()
P:Recipients('Whisper');assert(P.tool.items[1].label=='From chat - New Name')
P:Act('select');assert(P:VoiceDestination()=='/w New-Name')
P:Close();clock=clock+61;P:RememberVoiceChannel('SAY');PadChat_Toggle();P:SetText('First Last')
P:Recipients('Whisper');assert(not P:RecentTell(60))
for i,choice in ipairs(P.tool.items) do if choice.label=='Use typed name - First Last' then P.tool.index=i;break end end
P:Act('select');assert(P:VoiceDestination()=='/w First-Last' and P:GetText()=='')
P:Close();P:RememberVoiceChannel('SAY')
b=link('Sample Name');b:SetText('private draft');P:PollOpeningChord(.05)
b:ClearFocus();nativeChat=nil;PadChat_Toggle()
assert(not P.tool and not P:RecentTell(60) and b.text=='private draft');P:Close()
b=link('New Player');b.protected=true;P:PollOpeningChord(.05);b:ClearFocus();nativeChat=nil
assert(not P:RecentTell(60))
P.db.bindings.modifier='NONE'
b=link('Plain Button')
state.buttons={true,false};P:PollOpeningChord(.05);assert(not P.open)
b:ClearFocus();nativeChat=nil;state.buttons={false,false};P:PollOpeningChord(.05)
assert(P.open and P.tool and P.tool.title=='Confirm whisper' and P.tool.items[1].label=='Whisper Plain Button')
P:Act('close');P.db.bindings.modifier='PADLTRIGGER'
b=link('Young Player');state.buttons={true,true};P:PollOpeningChord(.05)
assert(P.open and not P.tool and P.channel.text=='Whisper Young Player' and P:VoiceDestination()=='/w Young-Player')
P:Close();P:SetText('');P.conversations=nil;P:RememberVoiceChannel('SAY')
local o=P.openBindingOwner
local function fire(ev,id) o.scripts.OnEvent(o,ev,id) end
-- Mouse selects Tell. The very first controller sample after activation is both buttons down.
fire('GAME_PAD_ACTIVE_CHANGED',false);b=link('Mouse First')
assert(not P.open);fire('GAME_PAD_ACTIVE_CHANGED',true)
state.buttons={true,true};P:PollOpeningChord(.05)
assert(P.open and P:VoiceDestination()=='/w Mouse-First' and not focus)
P:Close();P:RememberVoiceChannel('SAY')
fire('GAME_PAD_ACTIVE_CHANGED',false);b=link('Held Key')
state.buttons={true,true};P:PollOpeningChord(.05);fire('GAME_PAD_ACTIVE_CHANGED',true);P:PollOpeningChord(.05)
assert(not P.open and focus==b)
state.buttons={false,false};P:PollOpeningChord(.05)
local ctrl,shift=IsControlKeyDown,IsShiftKeyDown
function IsControlKeyDown()return false end
function IsShiftKeyDown()return false end
P.db.bindings.keyboard='F9'
b.keys.OnKeyDown(b,'F6');assert(not P.open)
b.keys.OnKeyDown(b,'F9');assert(P.open and P:VoiceDestination()=='/w Held-Key')
widgets.PadChatToggle.scripts.OnClick();assert(P.open)
P:Close();P:RememberVoiceChannel('SAY')
IsControlKeyDown,IsShiftKeyDown=ctrl,shift
local function fail() error('unexpected transaction or forbidden access') end
AcceptTrade=fail;SetTradeMoney=fail;PickupTradeMoney=fail;ClickTradeButton=fail
local enchant
function GetTradePlayerItemInfo(id) assert(id==7);return 'Sword',nil,nil,nil,enchant end
local members={NPC='Taylor',raid1='Alex',raid2='Bea',raid3='Self'}
function UnitIsPlayer(u) return members[u]~=nil end
function UnitFullName(u) return members[u],'Realm' end
function UnitGUID(u) return members[u] and 'GUID-'..members[u] end
function UnitIsUnit(u) return members[u]=='Self' end
function UnitIsGroupLeader(u) return u=='raid2' end
function GetTargetTradeMoney() return 51234 end
local money=125034
function GetPlayerTradeMoney() return money end
local queue,reminders={},{}
C_Timer.After=function(t,fn)
 if t==.4 then table.insert(queue,fn) elseif t==8 then table.insert(reminders,fn) end
end
P:SetText('hello');P:Open();assert(P.open)
fire('TRADE_SHOW');assert(P.pttNotice.text.text:find('Will Not Be Traded',1,true))
assert(not P.open and not P.keyboardBindingsActive and P:GetText()=='hello')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
fire('TRADE_PLAYER_ITEM_CHANGED',7)
assert(P.pttNotice.text.text:find('Wait for the enchant',1,true))
enchant='Agility'
fire('TRADE_PLAYER_ITEM_CHANGED',7)
assert(P.pttNotice.text.text:find('Check the enchant',1,true))
fire('PLAYER_TRADE_MONEY');fire('PLAYER_TRADE_MONEY')
queue[1]();assert(P.pttNotice.text.text:find('Check the enchant',1,true))
money=234501;queue[2]();assert(P.pttNotice.text.text:find('Changed'));assert(P.pttNotice.text.text:find(P.Coins(234501),1,true))
assert(P.pttNotice.text.text:find('You receive   '..P.Coins(51234),1,true))
assert(P.pttNotice.title.text:find('Trade with Taylor-Realm',1,true) and P.pttNotice.noticeSkin.tone=='trade')
assert(#reminders==0 and P.tradeHintUntil==clock+8)
clock=clock+7;o.scripts.OnUpdate(o,.01);assert(P.pttNotice:IsShown())
clock=clock+1;o.scripts.OnUpdate(o,.01);assert(not P.pttNotice:IsShown() and not P.tradeHintUntil)
money=76543;PadChat_Toggle()
assert(not P.open and P.pttNotice:IsShown() and P.pttNotice.text.text:find(P.Coins(76543),1,true))
assert(P.pttNotice.text.text:find('Sword') and P.pttNotice.text.text:find('Agility'))
enchant='Haste';fire('TRADE_PLAYER_ITEM_CHANGED',7)
assert(P.pttNotice.text.text:find('Enchant changed',1,true))
enchant=nil;fire('TRADE_PLAYER_ITEM_CHANGED',7)
assert(P.pttNotice.text.text:find('Wait for the enchant',1,true))
enchant='Agility'
local oldPlayer=GetTradePlayerItemInfo
function GetTradePlayerItemInfo(i) if i==7 then return oldPlayer(i) elseif i==1 then return 'Flower',10,3 end end
function GetTradeTargetItemInfo(i) if i==1 then return 'Dye',12,2 elseif i==3 then return 'Bottle',3,1 end end
fire('TRADE_TARGET_ITEM_CHANGED',1)
assert(P.pttNotice.text.text:find('Flower x3',1,true) and P.pttNotice.text.text:find('Dye x2 + 1 more',1,true))
assert(P.pttNotice.text.text:find(P.Coins(76543),1,true))
PadChat_Toggle()
assert(P.pttNotice.text.text:find('1    Flower x3     /     Dye x2',1,true),P.pttNotice.text.text)
assert(P.pttNotice.text.text:find('3    -     /     Bottle',1,true))
assert(P.pttNotice.text.text:find('You pay   '..P.Coins(25309),1,true))
assert(P.noticeHeight>138 and not P.open)
GetTradeTargetItemInfo=nil;GetTradePlayerItemInfo=oldPlayer
local savedMoney=GetTargetTradeMoney;GetTargetTradeMoney=nil;PadChat_Toggle()
assert(P.pttNotice.text.text:find('You receive   Check WoW',1,true));GetTargetTradeMoney=savedMoney
focus={IsForbidden=function()return true end,SetText=fail,ClearFocus=fail,GetText=fail}
local gold=focus
P:Open();P:PrepareVoiceProbe();P:PreparePTT()
assert(focus==gold and not P.open and not P:VoiceTransportDestination())
focus=nil;P:PrepareVoiceProbe();assert(not P:VoiceTransportDestination())
fire('PLAYER_TRADE_MONEY')
P:VoiceChannelNotice('unrelated')
fire('TRADE_CLOSED')
queue[3]();assert(P.pttNotice.text.text=='unrelated' and P.pttNotice:IsShown())
assert(not P:VoiceTransportDestination())
P:PrepareVoiceProbe();assert(P:VoiceTransportDestination());P:PTTReleaseFocus()
fire('TRADE_SHOW');fire('TRADE_CLOSED');assert(not P.tradeHintUntil);P:PreparePTT()
assert(not P:VoiceTransportDestination() and not P.pttBox:IsShown())
clock=clock+2;P:SetText('');P:Open()
assert(P.model.rows[1][1].action=='tradeTell')
P.model.row=1;P.model.col=1;P:Refresh();assert(P.keyboardHint.text:find('Taylor-Realm',1,true))
P:Act('select');assert(P:VoiceDestination()=='/w Taylor-Realm' and P.open and not P.tool)
P:RememberVoiceChannel('SAY');P:Refresh()
P:Recipients('Whisper');assert(P.tool.items[1].label=='Last trade - Taylor-Realm')
P:Act('select');assert(P:VoiceDestination()=='/w Taylor-Realm')
P:Close();P:Open();P.model.row=1;P.model.col=1
assert(P.model.rows[1][1].action=='tradeTell')
P:RememberVoiceChannel('SAY');clock=clock+121;P:Act('select')
assert(not P:LastTrader() and P:VoiceDestination()=='/s' and not P.tool)
fire('TRADE_SHOW');fire('TRADE_CLOSED');clock=clock+2;P:Open()
P:Recipients('Whisper');clock=clock+121;assert(not P:LastTrader())
P:Act('select');assert(not P.tool);P:Close()
LE_PARTY_CATEGORY_INSTANCE=2
local instance=true
function IsInGroup(cat) return not cat or instance end
function IsInRaid() return true end
function GetNumGroupMembers() return 3 end
function GetRaidRosterInfo(i) if i==2 then return 'Bea',2,4 end end
function UnitGroupRolesAssigned(u) if u=='raid2' then return 'HEALER' end return 'NONE' end
P.conversations=nil;P:RememberVoiceChannel('SAY');P:SetText('');P:Open()
local function group()
 for i,k in ipairs(P.model.rows[1]) do
  if k.action=='groupChat' then P.model.row=1;P.model.col=i;P:Act('select');return end
 end
 error('Missing Group key')
end
group()
assert(P.tool.title=='Group chat' and #P.tool.items==5 and P.tool.items[4].label=='Leader - Bea-Realm')
P.tool.index=4;P:DrawTools()
assert(P.preview:GetText():find('Group 4  /  Healer',1,true) and P.hint.text:find('privately'))
members.raid2='Replaced';P:Act('select')
assert(P.tool and P:VoiceDestination()=='/s')
assert(P.keyboardHint.text:find('instance group'))
P:Act('select');assert(P:VoiceDestination()=='/i')
P:SetText('Ready');P:Refresh();P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/i Ready')
instance=false;assert(not P:VoiceDestination())
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P:SetText('');P:Refresh()
group();P:Act('select');assert(P:VoiceDestination()=='/ra')
group();P.tool.index=2;P:Act('select');assert(P:VoiceDestination()=='/p')
group();P.tool.index=3;P:Act('select');assert(P:VoiceDestination()=='/w Replaced-Realm')
assert(#sent==sentBefore and #deliveries==0)
""")
print('PASS Trade click, L2 + touchpad, route retention, older drafts, native prefix, Battle.net and refusals')
