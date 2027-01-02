"""Run the release TOC, and native-field probes with no game, microphone or outbound chat."""
from pathlib import Path
import xml.etree.ElementTree as ET
t=Path(__file__).resolve().parent
fixture=t/'test-options-experience.py'
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
slots=[x for x in ET.parse(t.parent/'PadChat/Bindings.xml').getroot() if x.get('name','').startswith('PADCHAT_SLOT')]
assert len(slots)==6 and all(x.get('runOnUp')=='true' for x in slots)
for slot in slots:l.execute('assert(loadstring(...))',slot.text)
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();assert(P.open)
P:SetText('café test')
P:Edit('backWord');assert(P:SelectedWord()=='test')
P:Edit('copy');P:Edit('prev');P:Edit('prev');P:Edit('prev')
assert(P.model.pos==3)
P:Edit('next');assert(P.model.pos==5)
P:Edit('nextWord');assert(P:DraftPhrase('raid.'));assert(P:GetText()=='café raid')
P:Edit('undo');assert(P:GetText()=='café test')
P:Edit('redo');assert(P:GetText()=='café raid')
P:Edit('word');P:Edit('paste');assert(P:GetText()=='café test')
P:Edit('delWord');assert(P:GetText()=='café ')
P:Edit('all');P:Edit('insert','Whaling')
P:Edit('word');assert(#P:WordAlternatives()>0)
P:DraftPhrase('Wailing.');assert(P:GetText()=='Wailing')
P:CorrectionOptions();assert(not P:Studio().dictionary.whaling)
P.tool.index=3;P:Act('select');P:CloseTools();assert(P:Studio().dictionary.whaling=='Wailing')
P:SetText('');P:Studio().punctuation='sentence';P:DraftPhrase('whaling');assert(P:GetText()=='Wailing.')
P:Studio().commands=true;P:DraftPhrase('Start again.');assert(P:GetText()=='')
P:DraftPhrase('undo edit');assert(P:GetText()=='Wailing.')
P:SetText('');assert(not P:DraftPhrase('/reload'));assert(not P:DraftPhrase(string.rep('a',221)))
P:SetText('On my way');P:QuickMenu(true);P.tool.index=2;P:Act('select')
P:SetText('');P:QuickMenu();P.tool.index=2;P:Act('select');assert(P:GetText()=='On my way')
P:RememberDraft();P:SetText('');P:HistoryMenu();P:Act('select');assert(P:GetText()=='On my way')
P:Wheel();assert(#P.tool.items==8)
P:PrepareSend();assert(not P.justSent and not P.sendButton:IsShown())
P:ToolStick(1,0);assert(P.tool.index==3);P:ToolStick(0,1);P:Act('select');assert(not P.tool)
P:SetText('');P:Wheel();P.tool.index=6
LFGListFrame={SearchPanel={selectedResult=7,IsVisible=function() return true end}}
C_LFGList={GetSearchResultInfo=function(id) return {leaderName='Leader-Realm'} end}
P:Act('select');assert(P.tool.items[1].label:match('Group leader'))
LFGListFrame.SearchPanel.selectedResult=8;P:Act('select');assert(P:VoiceDestination()=='/s')
P:Recipients('Whisper');P:Act('select');assert(P:VoiceDestination()=='/w Leader-Realm')
P:HistoryMenu();assert(P.tool.items[1].label=='No entries available');P:CloseTools()
P:EditMenu();assert(#P.tool.items==10 and P.tool.items[2].label=='Done')
assert(P.tool.items[7].label=='Shopping List')
assert(P.tool.items[8].label:match('^Inbox') and P.tool.items[9].label=='Quick replies' and P.tool.items[10].label=='Bank items')
P:Act('close')
local pages={}
for i=1,43 do pages[i]={label='Row '..i} end
P:Tools('Paging',pages)
local saved=P.db.appearance;P.db.appearance={}
for _,pair in ipairs({{1,14},{1.15,10},{1.3,8},{.9,16},{.8,20},{1.3,8}}) do
 P.db.appearance.keyboardSize=pair[1];P:RefitPanels()
 assert(P.tool.pageSize==pair[2] and P.tool.index==1)
 P:Act('suggest');assert(P.tool.index==pair[2]+1 and P.toolButtons[1].index==P.tool.index)
 for i=pair[2]+1,#P.toolButtons do assert(not P.toolButtons[i]:IsShown()) end
 P:Act('channel');assert(P.tool.index==1)
end
P:Act('close');P.db.appearance=saved;P:RefitPanels()
P:ShowOptions();P.studioOptions.scripts.OnClick();assert(P.open and P.tool)
P:CloseTools();P:LayoutMenu();P:Act('select');assert(P.db.appearance.theme=='Modern')
for _,theme in ipairs({'Horde','Alliance','Dark','Contrast','DeathKnight','DemonHunter','Druid','Evoker','Hunter','Mage','Monk','Paladin','Priest','Rogue','Shaman','Warlock','Warrior','Warcraft','Modern'}) do
 P:Act('select')
 assert(P.db.appearance.theme==theme and P.db.voiceStyleWire=='PCS1;'..theme..';Full')
end
P:Close();P:Open();assert(not P.tool and P:AppearanceSettings().theme=='Modern')
P:Close()
clock=100;function GetTime() return clock end
function edge(k,d) P:SlotEdge(k,'down');clock=clock+d;P:SlotEdge(k,'up') end
P:Studio().shortcuts[1]={tap='Wheel',double='Quick messages',hold='Edit'}
local delayed;C_Timer.After=function(_,f) delayed=f end
edge(1,.1);assert(not P.open);clock=clock+.31;delayed();assert(P.tool.wheel)
P:Close();edge(1,.05);edge(1,.05);assert(P.tool.title:find('Quick'));P:Close()
edge(1,.55);assert(P.tool.title:find('Edit'));P:Close()
edge(1,.05);StaticPopup1={IsVisible=function() return true end,IsShown=function() return true end}
clock=clock+.31;delayed();assert(not P.open);StaticPopup1=nil
P.tvActionFailed=true;edge(1,.55);assert(not P.open)
""")
print('PASS controller menus, UTF-8, dictation, corrections, history, routes, review, slots, layout and blocked actions')
source=(t/'test-focused-field.py').read_text(encoding='utf8')
env={'__file__':str(t/'test-focused-field.py')}
exec(compile(source.split('for setup, words, expected in')[0],'focused-runtime','exec'),env)
l=env['lua']
l.execute("""
function boxFor(text)
 local b=native(text)
 function b:ClearFocus() focus=nil end
 function b:IsMultiLine() return false end
 function b:GetNumber() return tonumber(self.text) end
 return b
end
SendMailNameEditBox=boxFor('Friend');SendMailBodyEditBox=boxFor('Hello')
b=SendMailBodyEditBox;b:SetFocus();P:Open();assert(P.searchField.kind=='multiline')
P:DraftPhrase('there.');assert(b.text=='Hello' and P:GetText()=='Hello there.')
SendMailNameEditBox.text='Other';P:ApplySearchField();assert(not P.open and b.text=='Hello')
MacroFrame={selectedMacro=1};MacroFrameText=boxFor('/wave');b=MacroFrameText;b:SetFocus()
P:Open();P:Edit('insert','\\n/lol');P:PrepareSend();assert(not P.justSent)
assert(P:ApplySearchField() and b.text=='/wave\\n/lol')
b=boxFor('');LFGListApplicationDialog={resultID=4,Description={EditBox=b}}
assert(not P:CanDictateToField(b) and not P:FindSearchField(b))
b=boxFor('3');b.numeric=true
local money={IsVisible=function() return true end,SilverBox=b}
local item=5
local sale={IsVisible=function() return true end,PriceInput={MoneyInputFrame=money},GetItem=function() return item end}
AuctionHouseFrame={IsVisible=function() return true end,IsShown=function() return true end,ItemSellFrame=sale}
-- A visible auction panel must finish SHOW before PadChat acquires an editor.
local owner=P.openBindingOwner
owner.scripts.OnEvent(owner,'AUCTION_HOUSE_SHOW')
local field=P:NumberField(b);assert(field.money=='Silver' and field.max==99 and field.label=='Buyout  /  Silver')
local bid=boxFor('4');bid.numeric=true
local enabled=true
sale.SecondaryPriceInput={IsVisible=function() return enabled end,MoneyInputFrame={IsVisible=function() return enabled end,GoldBox=bid}}
local quote=P:NumberField(bid);assert(quote.label=='Starting bid  /  Gold')
enabled=false;assert(not P:CurrentNumberField(quote))
enabled=true
GamepadMode={FrameControlsManager={isUIFocused=true}}
SmartNavigation={currentButton=bid}
PadChat_Toggle();assert(P.searchField.box==bid and P.searchField.number.label==quote.label)
P:SetText('7');enabled=false;P:ApplySearchField();assert(bid.text=='4' and b.text=='3' and not P.open)
SmartNavigation=nil;GamepadMode=nil
b:SetFocus();P:Open();P:SetText('100');P:ApplySearchField();assert(b.text=='3' and P.open)
P:SetText('22');item=6;P:ApplySearchField();assert(not P.open and b.text=='3')
b:SetFocus();P:Open();P:SetText('22');P:ApplySearchField();assert(b.text=='22' and not P.open)
local a=boxFor('1');a.numeric=true;assert(not P:NumberField(a))
b.protected=true;assert(not P:CanDictateToField(b));assert(#deliveries==0)
owner.scripts.OnEvent(owner,'AUCTION_HOUSE_CLOSED')
AuctionHouseFrame=nil
clock=clock+1
b=boxFor('17');b.numeric=true
TradePlayerInputMoneyFrame={IsVisible=function() return true end,copper=b}
partner='npc1';function UnitGUID() return partner end
local coin=P:NumberField(b);assert(coin.label=='Trade Copper')
partner='npc2';assert(not P:CurrentNumberField(coin))
b=boxFor('');BankFrame={SearchBox=b};assert(P:FindSearchField(b)==b)
b.password=true;assert(not P:FindSearchField(b));BankFrame=nil
b=boxFor('');FriendsTabHeader={BroadcastFrame={EditBox=b}};assert(P:FindSearchField(b)==b)
b:SetFocus();P:Open();P:Edit('insert','Available');P:Act('close');assert(b.text=='')
P:Open();P:Recipients('Battle.net');assert(P.tool.items[1].label==bnTag);bnTag='Changed#9999';P:Act('select')
assert(not P:VoiceDestination():match('^/bnw') and #deliveries==0)
P:Recipients('Battle.net');P:Act('select');assert(P:VoiceDestination():match('^/bnw') and #deliveries==0)
P:Close()
""")
print('PASS mail recipient drift, macro-only editing, restricted application, price bounds, changed listing and no sends')

# Exercise full speech delivery, including a delayed result, using the real wire format.
env={'__file__':str(t/'test-voice-polish.py')}
exec((t/'test-voice-polish.py').read_text().split("print('Voice polish')")[0],env)
l=env['addon']()
def speak(words,expected='ISSUED',change=''):
    env['stage'](l,words)
    if change:l.execute(change)
    env['commit'](l,expected)
l.execute("P:Open();P:SetText('need a tank');P:Edit('word')")
speak('healer.')
l.execute("assert(P:GetText()=='need a healer' and #sent==0)")
speak('thanks','REFUSED',"P:Edit('prev')")
l.execute("assert(P:GetText()=='need a healer');P:Edit('end')")
speak('hello','REFUSED',"GameMenuFrame={IsVisible=function() return true end,IsShown=function() return true end}")
l.execute("assert(#sent==0);GameMenuFrame=nil;P:Close();P:Studio().commands=true")
env['stage'](l,'start again',False)
env['commit'](l,'ISSUED')
l.execute("assert(#sent==1 and sent[1]=='SAY:start again')")
print('PASS packet replacement, stale selection and menu cancellation, literal direct chat')
