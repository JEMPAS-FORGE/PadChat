from pathlib import Path
import sys
root=Path(__file__).resolve().parent.parent
from lupa.lua51 import LuaRuntime
l=LuaRuntime(unpack_returned_tuples=True)
l.execute('''
P={}; widgets={}; clock=1; combat=false; focus=nil; bindings={}; sent={}; hooks={}
UIParent={}; UISpecialFrames={}; SlashCmdList={}; C_Timer={After=function(_,fn) fn() end}
function GetTime() return clock end
function GetBindingAction() return "" end
function SendChatMessage() end
function InCombatLockdown() return combat end
function GetCurrentKeyBoardFocus() return focus end
function IsInGroup() return false end
function IsInRaid() return false end
function IsInGuild() return false end
function GetChannelList() return 4,'General - Test',false end
function GetChannelName(id) return id==4 and 4 or 0 end
DEFAULT_CHAT_FRAME={AddMessage=function() end}
function ClearOverrideBindings(owner) for key,value in pairs(bindings) do if value.owner==owner then bindings[key]=nil end end end
function SetOverrideBindingClick(owner,priority,key,name,button) assert(not combat);bindings[key]={name=name,owner=owner} end
function SetOverrideBinding(owner,priority,key,name) assert(not combat);bindings[key]={name=name,owner=owner} end
function hooksecurefunc(object,name,fn)
 if type(object)~='table' then hooks[object]=name;return end
 local original=object[name]
 object[name]=function(...) original(...);fn(...) end
end
function RegisterStateDriver(frame,state,condition) frame.driver={state,condition} end
local Frame={}
Frame.__index=Frame
-- Forever exposes this on Frame. Missing/refused capture is covered separately.
function Frame:EnableGamePadButton(v) self.gamePadButtonEnabled=v end
function Frame:IsGamePadButtonEnabled() return self.gamePadButtonEnabled==true end
for _,method in ipairs({'SetParent','ClearAllPoints','SetPoint','SetFont','SetFontObject','SetAllPoints','SetFrameStrata','EnableMouse','EnableMouseWheel','SetJustifyH','SetHeight','SetWidth','SetTexture','SetAutoFocus','SetMaxLetters','SetAlpha','RegisterForClicks','HighlightText','RegisterEvent','SetColorTexture','EnableGamePadStick','SetTextColor','EnableKeyboard','RegisterForDrag'}) do Frame[method]=function() end end
function Frame:RegisterEvent(event) self.events=self.events or {};self.events[event]=true end
function Frame:SetScript(key,fn) self.scripts[key]=fn end
function Frame:GetScript(key) return self.scripts[key] end
function Frame:SetPoint(...) self.point={...} end
function Frame:SetFrameRef(key,frame) self.refs=self.refs or {};self.refs[key]=frame end
function Frame:GetFrameRef(key) return self.refs[key] end
function Frame:ClearBindings() ClearOverrideBindings(self) end
function Frame:GetName() return self.name end
function Frame:SetSize(w,h) self.w=w;self.h=h end
function Frame:SetFrameLevel(level) self.level=level end
function Frame:GetFrameLevel() return self.level or 3 end
function Frame:SetHighlightTexture(texture) self.highlight=texture end
function Frame:SetTexture(texture) self.texture=texture end
function Frame:GetSize() return self.w,self.h end
function Frame:SetAttribute(key,value) assert(not combat);self.attrs[key]=value end
function Frame:RegisterForClicks(...) self.clicks={...} end
function Frame:Show() self.shown=true end
function Frame:IsShown() return self.shown end
function Frame:Hide() local shown=self.shown;self.shown=false;if shown and self.scripts and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Frame:SetText(text) self.text=text end
function Frame:GetText() return self.text or '' end
function Frame:SetFocus() focus=self end
function Frame:ClearFocus() if focus==self then focus=nil end end
function Frame:CreateTexture() return setmetatable({},Frame) end
function Frame:CreateFontString() return setmetatable({},Frame) end
function CreateFrame(kind,name,parent,template)
 local f=setmetatable({name=name,scripts={},attrs={}},Frame);widgets[name or (#widgets+1)]=f;return f
end
SLASH_WHISPER1='/w'
ChatFrameUtil={
 GetActiveWindow=function() return nativeChat end,
 ReplyTell=function() if nativeChat then nativeChat:SetFocus() end end,
 ReplyTell2=function() if nativeChat then nativeChat:SetFocus() end end,
 SendTell=function(name)
  if nativeChat and not nativeChat.skipFocus then nativeChat:SetFocus() end
 end,
}
''')
# Derived fixtures attach the companion and full settings UI themselves.
# Everything else follows the same module order as the game.
toc=(root/'PadChat'/'PadChat.toc').read_text(encoding='utf-8-sig').splitlines()
for name in [line[:-4] for line in toc if line.endswith('.lua')]:
 if name in {'VoiceField','VoiceDirect','OptionsUX','Demand','WarcraftWords'}: continue
 l.execute((root/'PadChat'/f'{name}.lua').read_text(encoding='utf-8-sig'),'PadChat',l.globals().P)
l.execute('''
assert(P.toolModules==nil and P.IsReportView and P.RecipeMargin and P.Recipients and P.BankEvent and P.ReadSaleMail)
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN');P:Open();assert(P.open)
assert(bindings.PAD1.name=='PadChatActionPAD1')
assert(bindings.PADFORWARD.name=='PadChatSend')
P.model.row=2;P.model.col=1;P:Act('select');assert(P:GetText()=='Q')
P:Act('space');P:Act('delete');assert(P:GetText()=='Q')
P:Act('channel');assert(P:VoiceDestination()=='/y' and P:GetText()=='' and P.conversations[1].model.text=='Q')
P:SetText('Q')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/y Q')
P.model.row=5;P.model.col=5;P:Refresh();assert(bindings.PAD1.name=='PadChatSend')
P:Close();assert(not P.open and not bindings.PAD1 and P.db.draft=='Q')
P:Open();assert(P:GetText()=='Q');P:SetText('');P:Close()
-- Exercise real close entry points, not just calling P:Close directly.
P:SetText('keep this draft');P:Open();P.closeButton.scripts.OnClick()
assert(not P.open and not bindings.PAD1 and not P.sendButton.shown and P:GetText()=='keep this draft')
P:Open();assert(#UISpecialFrames==0 and bindings.ESCAPE.owner==P.keyboardOwner)
widgets[bindings.ESCAPE.name].scripts.OnClick()
assert(not P.open and not bindings.ESCAPE and P:GetText()=='keep this draft')
P:Open();P.frame:Hide();assert(not bindings.ESCAPE)
assert(not P.open and not bindings.PAD2 and P:GetText()=='keep this draft')
for _,edge in ipairs({'release','legacy','both'}) do
 P:Open();local b=P.buttons.PAD2
 if edge=='both' then b.scripts.OnClick(b,'LeftButton',true) end
 if edge=='legacy' then b.scripts.OnClick(b,'LeftButton') else b.scripts.OnClick(b,'LeftButton',false) end
 assert(not P.open and not bindings.PAD1 and not P.sendButton.shown)
end
-- A paired press/release must type once; release-only clients must also type.
P:SetText('');P:Open();P.model.row=2;P.model.col=1;P:Refresh()
local select=P.buttons.PAD1;select.scripts.OnClick(select,'LeftButton',true);select.scripts.OnClick(select,'LeftButton',false)
assert(P:GetText()=='Q');select.scripts.OnClick(select,'LeftButton',false);assert(P:GetText()=='Qq');P:Close()
-- Footer geometry leaves a gap below every button at either layout.
for _,symbols in ipairs({false,true}) do
 P.model.numbers=symbols;P:Refresh()
 local bottom=-P.keys[5][1].point[3]+P.keys[5][1].h
 assert(-P.hint.point[3]>=bottom+16)
 assert(-P.hint2.point[3]>=-P.hint.point[3]+20)
 assert(-P.keyboardHint.point[3]+20<=P.frame.h-12)
end
-- Keyboard-only dictation retains the companion protocol.
P:RememberVoiceChannel('SAY');P:PreparePTT();assert(P.pttBox.text=='CKPTT_READY2:1;/s;SAY');P:PTTReleaseFocus()
P:RememberVoiceChannel('PARTY');P:PreparePTT();assert(P.pttBox.text:find('CKPTT_DENIED:'));P:PTTReleaseFocus()
P:RememberVoiceChannel('WHISPER','Bad|name');assert(P:VoiceDestination()==nil)
function RegionalUniqueNamesEnabled() return true end
P:RememberVoiceChannel('REPLY','Friendly Player','WHISPER');assert(P:VoiceDestination()=='/w Friendly-Player')
P:Open();assert(P:VoiceDestination()=='/w Friendly-Player');P:SetText('draft');P:PreparePTT()
assert(P:GetText()=='draft' and P.pttBox.text:find('CKPTT_DENIED:'));P:PTTReleaseFocus();P:Close()
-- Combat entry cannot mutate secure attributes or bindings.
combat=true;P:Open();assert(not P.open);P:PrepareSend();combat=false
-- Closing keeps drafts and a normal new send prepares the correct command.
P:SetText('thank you');P:RememberVoiceChannel('GUILD');assert(not P:BuildMacroText())
P:RememberVoiceChannel('SAY');assert(P:BuildMacroText()=='/s thank you')
P:Open();P.justSent=true;P.sendButton.scripts.PostClick();assert(not P.open and P:GetText()=='')
-- Exercise the secure action's real press/release decision. WoW falls back to
-- ActionButtonUseKeyDown when an individual button has no explicit preference.
-- A release-only Send must execute once with either global preference, for a
-- mouse click or a keyboard/controller binding, and leave no chat focus.
local function secureClick(button,down,isKeyPress,globalKeyDown)
 local phase=down and 'AnyDown' or 'AnyUp';local registered=false
 for _,click in ipairs(button.clicks) do if click==phase then registered=true end end
 if not registered then return end
 button.scripts.PreClick(button,'LeftButton',down)
 local use=button.attrs.useOnKeyDown
 if use==nil then use=globalKeyDown end
 if not isKeyPress then use=false end
 if (down and use) or (not down and not use) then
  if button.attrs.macrotext~='' then
   sent[#sent+1]=button.attrs.macrotext
   hooks.SendChatMessage(button.attrs.macrotext:sub(4),'SAY')
  end
 end
 button.scripts.PostClick(button,'LeftButton',down)
end
for _,globalKeyDown in ipairs({false,true}) do
 for _,isKeyPress in ipairs({false,true}) do
  P:RememberVoiceChannel('SAY');P:SetText('secure send test');P:Open()
  local count=#sent
  secureClick(P.sendButton,true,isKeyPress,globalKeyDown)
  secureClick(P.sendButton,false,isKeyPress,globalKeyDown)
  assert(#sent==count+1 and sent[#sent]=='/s secure send test')
  assert(not P.open and P:GetText()=='' and not focus)
 end
end
P:Open();combat=true
local secure=assert(loadstring(P.keyboardOwner.attrs['_onstate-combat']))
setfenv(secure,{self=P.keyboardOwner,newstate='active'});secure()
assert(not bindings.PAD1 and not bindings.PADFORWARD and not P.sendButton.shown)
P:Close();assert(P.cleanupPending);combat=false
-- Native Share and touchpad are separate; glyph-only Xbox overrides must not
-- make Back open the keyboard. Mixed/unknown devices keep their original keys.
local devices={{vendorID=1356,productID=1476}}
C_GamePad={GetAllDeviceIDs=function() local ids={} for i in ipairs(devices) do ids[#ids+1]=i end return ids end,
 GetDeviceRawState=function(i) return devices[i] end}
local event=P.openBindingOwner.scripts.OnEvent
event(P.openBindingOwner,'GAME_PAD_CONNECTED')
assert(bindings.PADBACK.name=='PadChatToggle' and bindings.PADSOCIAL.name=='PadChatShare')
assert(widgets.PadChatShare.scripts.OnClick==nil)
-- The native loot/focus prompt can take PADBACK after login even if the
-- global binding lookup was empty at login.
local oldEnum,oldCVar=Enum,GetCVar
Enum={BindingContext={GamepadModeInGameCore=1}}
GetCVar=function(key) return key=='GamePadEmulateShift' and 'PADLTRIGGER' or 'NONE' end
P:ApplyOpenBindings()
assert(not bindings.PADBACK and bindings['SHIFT-PADBACK'].name=='PadChatOpenTouch')
GetCVar=function() return 'NONE' end
P:ApplyOpenBindings()
assert(not bindings.PADBACK and not bindings['SHIFT-PADBACK'])
Enum,GetCVar=oldEnum,oldCVar
devices={{vendorID=1118,productID=654,labelStyle='Shapes'}}
event(P.openBindingOwner,'GAME_PAD_ACTIVE_CHANGED')
assert(bindings.PADBACK.name=='PadChatShare' and not bindings.PADSOCIAL)
devices={{vendorID=1356,productID=1476},{vendorID=1118,productID=654}}
event(P.openBindingOwner,'GAME_PAD_CONNECTED');assert(not bindings.PADBACK and not bindings.PADSOCIAL)
devices={{vendorID=999,productID=1}}
event(P.openBindingOwner,'GAME_PAD_CONNECTED');assert(not bindings.PADBACK)
devices={{vendorID=1356,productID=1476}};combat=true
event(P.openBindingOwner,'GAME_PAD_CONNECTED');assert(not bindings.PADBACK)
combat=false;event(P.openBindingOwner,'PLAYER_REGEN_ENABLED')
assert(bindings.PADSOCIAL.name=='PadChatShare')
''')
print('Passed full addon startup, controller bindings, draft persistence, send preparation/cleanup, voice compatibility, whisper addresses, channel guards and combat refusal.')

l.execute("if P.optionsFrame then P.optionsFrame:Hide() end; P:Close();focus=nil;combat=false")

l.execute('''
local function searchBox(text, bytes, letters)
 local box=CreateFrame('EditBox')
 box.text=text
 box:SetScript('OnEnterPressed',function() error('Search must be submitted by the player') end)
 function box:IsObjectType(kind) return kind=='EditBox' end
 function box:IsVisible() return not self.hidden end
 function box:IsEnabled() return not self.disabled end
 function box:IsProtected() return self.protected end
 function box:IsPassword() return self.password end
 function box:IsNumeric() return self.numeric end
 function box:IsMultiLine() return self.multiline end
 function box:GetMaxBytes() return bytes end
 function box:GetMaxLetters() return letters end
 return box
end
local auction=searchBox('old',7,0)
local bag=searchBox('café',0,5)
local recipe=searchBox('flask',12,0)
local settings=searchBox('audio',12,0)
AuctionHouseFrame={SearchBar={SearchBox=auction}}
BagItemSearchBox=bag
ProfessionsFrame={CraftingPage={RecipeList={SearchBox=recipe}}}
SettingsPanel={SearchBox=settings}
local normal=searchBox('unrelated',20,0)
P:SetText('Keep this chat draft');P:RememberVoiceChannel('SAY')
local chatModel=P.model
normal:SetFocus();PadChat_Toggle();assert(not P.open and focus==normal)
normal:ClearFocus()
-- The selected search field owns a separate model and has no secure Send button.
auction:SetFocus();widgets.PadChatToggle.scripts.OnClick()
assert(P.open and P.searchField.box==auction and P:GetText()=='old' and not focus)
assert(bindings.PADFORWARD.name=='PadChatApplySearch' and not P.sendButton.shown)
assert(P.keys[5][5].text.text=='Apply' and P.channel.text=='Auction House')
P:Act('channel');P:CycleVoiceChannel();P:PreparePTT()
assert(P:VoiceDestination()=='/s' and not focus and not P.pttBox.shown)
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
P.model.row=5;P.model.col=4;P:Act('select');assert(P:GetText()=='' and auction:GetText()=='old')
assert(P.model:Insert('copper') and not P.model:Insert('xx'))
P:Refresh()
P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGOUT')
assert(P.db.draft=='Keep this chat draft')
widgets.PadChatApplySearch.scripts.OnClick()
assert(auction:GetText()=='copper' and not P.open and not bindings.PADFORWARD)
assert(P.model==chatModel and P.db.draft=='Keep this chat draft')
assert(P:GetText()=='Keep this chat draft' and bag:GetText()=='café')

-- Verify both mouse and select paths, Unicode field limits, and cancelling edits.
bag:SetFocus();P:Open();assert(P.searchField.label=='Bags')
assert(P.model:Insert('s') and not P.model:Insert('x'))
P.keys[5][5].scripts.OnClick()
assert(not P.open and bag:GetText()=='cafés')
recipe:SetFocus();P:Open();P:SetText('leave original');P.frame:Hide()
assert(recipe:GetText()=='flask' and P.model==chatModel and not bindings.PAD1)
settings:SetFocus();P:Open();P:SetText('different')
settings:SetText('edited elsewhere');P:ApplySearchField()
assert(not P.open and settings:GetText()=='edited elsewhere')
auction:SetFocus();P:Open();P:SetText('iron')
normal:SetFocus();P:ApplySearchField()
assert(not P.open and focus==normal and auction:GetText()=='copper')
normal:ClearFocus()
auction:SetFocus();P:Open();auction.hidden=true;P.frame.scripts.OnUpdate(nil,.04)
assert(not P.open and auction:GetText()=='copper')
auction.hidden=false
for _,property in ipairs({'disabled','protected','password','numeric','multiline'}) do
 auction[property]=true;auction:SetFocus();P:Open();assert(not P.open and focus==auction)
 auction:ClearFocus();auction[property]=false
end
auction:SetFocus();combat=true;P:Open();assert(not P.open and focus==auction)
combat=false;auction:ClearFocus()
-- The explicit command needs one visible search field if there is no focus.
SlashCmdList.PADCHAT('search');assert(not P.open)
bag.hidden=true;recipe.hidden=true;settings.hidden=true
SlashCmdList.PADCHAT('search');assert(P.searchField.box==auction);P:Close()
-- A controller opening chord works even if WoW consumes native edit-box bindings.
C_GamePad.GetActiveDeviceID=function() return 1 end
local mapped={buttons={false,false}}
C_GamePad.GetDeviceMappedState=function() return mapped end
C_GamePad.ButtonBindingToIndex=function(key) return ({PADBACK=0,PADLTRIGGER=1})[key] end
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
auction:SetFocus();P:PollOpeningChord(.04);mapped.buttons={true,true};P:PollOpeningChord(.04)
assert(P.open and P.searchField.box==auction);P:Close()
assert(P:SaveOpeningBindings(P.db.bindings.keyboard,'PADBACK','NONE'))
mapped.buttons={false,false}
auction:SetFocus();P:PollOpeningChord(.04)
mapped.buttons={true,false};P:PollOpeningChord(.04);assert(not P.open)
mapped.buttons={false,false};P:PollOpeningChord(.04)
assert(P.open and P.searchField.box==auction)
widgets.PadChatToggle.scripts.OnClick()
assert(P.open);P:Close()
P:Open();assert(not P.searchField and P.model==chatModel and bindings.PADFORWARD.name=='PadChatSend')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s Keep this chat draft')
P:Close()
''')
print('Passed Auction House, bag, profession and settings search entry, controller opening, edit limits, focus/cancel safety and chat isolation.')

l.execute('''
local box=CreateFrame('EditBox','ChatFrame1EditBox')
function box:GetChatType() return self.kind end
function box:GetTellTarget() return self.target end
nativeChat=box
box.kind='WHISPER';box.target='Group-Leader'
box:SetText('')
local sentBefore=#sent
ChatFrameUtil.SendTell('Group Leader')
assert(P:VoiceDestination()=='/w Group-Leader')
assert(focus==box and box:GetText()=='' and #sent==sentBefore)
assert(P.pttNotice.title.text:find('Whisper to Group Leader',1,true) and P.pttNotice.text.text:find('hold PTT',1,true))
P:PrepareVoiceProbe();assert(focus==box and not P.voiceProbeToken)
box:ClearFocus()
P:RememberIncomingVoiceWhisper('Someone-Else')
P:PrepareVoiceProbe()
assert(P.voiceProbeMarker:find(';NORMAL;%2Fw Group-Leader;',1,true))
P:PTTReleaseFocus()
P:PreparePTT()
assert(P.pttBox:GetText():find(';/w Group-Leader;Whisper Group Leader',1,true))
P:PTTReleaseFocus()

P:RememberVoiceChannel('SAY');box:SetText('typed draft');ChatFrameUtil.SendTell('Group Leader')
assert(P:VoiceDestination()=='/s' and box:GetText()=='typed draft')
box:SetText('');box.target='Different-Leader';ChatFrameUtil.SendTell('Group Leader')
assert(P:VoiceDestination()=='/s')
box.target='Group-Leader';box.kind='BN_WHISPER';ChatFrameUtil.SendTell('Group Leader')
assert(P:VoiceDestination()=='/s')
box.kind='SAY';box:SetText('/w Group Leader ');ChatFrameUtil.SendTell('Group Leader')
assert(P:VoiceDestination()=='/w Group-Leader' and box:GetText()=='/w Group Leader ')
P:RememberVoiceChannel('SAY');ChatFrameUtil.SendTell('Bad|name')
assert(P:VoiceDestination()=='/s')
box:ClearFocus();box.skipFocus=true
ChatFrameUtil.SendTell('Group Leader');assert(P:VoiceDestination()=='/s' and not focus)
nativeChat=nil
''')
print('Passed native Send Message selection, whisper probe/delivery routing and refusal to touch ordinary drafts or Battle.net chat.')

l.execute('''
local calls={}
hash_EmoteTokenList={['/LOL']='LAUGH',['/LAUGH']='LAUGH',['/WAVE']='WAVE'}
C_ChatInfo=C_ChatInfo or {}
C_ChatInfo.PerformEmote=function(token,target)
 table.insert(calls,{token,target});return token=='WAVE' and target=='Blocked'
end
local function sendDraft(draft)
 if not P.open then P:Open() end
 P:SetText(draft)
 P.sendButton.scripts.PreClick()
 assert(P.sendButton.attrs.macrotext=='' and not P.bnKeyboardSend)
 P.sendButton.scripts.PostClick()
end
P:RememberVoiceChannel('SAY')
sendDraft('/lol');assert(#calls==1 and calls[1][1]=='LAUGH' and not P.open and P:GetText()=='')
local normalDestination=P.VoiceDestination
P.VoiceDestination=function() return '/bnw 31','Battle.net whisper' end
sendDraft(' /WaVe Friend ');assert(#calls==2 and calls[2][2]=='Friend' and not P.open)
sendDraft('/wave Blocked');assert(#calls==3 and P.open and P:GetText()=='/wave Blocked')
sendDraft('/loll');assert(#calls==3 and P:GetText()=='/loll' and P.open)
sendDraft('/run example()');assert(#calls==3 and P.open)
sendDraft('/lol'..string.char(10)..'/wave');assert(#calls==3 and P.open)
P.VoiceDestination=normalDestination
P:SetText('lol');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/s lol')
P:Close()
''')
print('Passed controller Send emotes, whisper isolation, invalid and restricted commands, and plain chat.')
