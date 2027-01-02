"""Offline conversation, group, mail and settings checks. Never send a message."""
from pathlib import Path
root=Path(__file__).resolve().parent
def pre(name,mark):
    path=root/('test-'+name+'.py')
    g={'__file__':str(path)}
    exec(compile(path.read_text(encoding='utf8').split(mark)[0],str(path),'exec'),g)
    return g
transport=pre('voice-polish',"print('Voice polish')")
loader=transport['addon']
# Inbox PTT must give the companion a selected query for its copy step,
# then commit only to the displayed recipient's draft, never to chat.
for view in ('list','thread','message','battle'):
    l=loader()
    l.execute("""
local view=...
function RegionalUniqueNamesEnabled() return true end
P:InitInbox();P:RememberVoiceChannel('YELL');P:Open()
P.db.voiceOptions.enabled=true
if view=='battle' then
 C_BattleNet={GetAccountInfoByID=function(id) return {bnetAccountID=id,battleTag='Friend#1'} end}
 P:RememberIncomingVoiceWhisper('Friend','BN_WHISPER',8,'hello')
else
 P:RememberIncomingVoiceWhisper('Tester Onme','WHISPER',nil,'hello')
end
P:InboxMenu()
if view=='thread' or view=='message' then P.tool.items[1].run() end
if view=='message' then P.tool.items[5].run() end
P:RememberIncomingVoiceWhisper('Other','WHISPER',nil,'later')
P:PTTReleaseFocus();P:AbortDirectVoice()
""",view)
    transport['stage'](l,'On my way')
    transport['commit'](l,'ISSUED')
    l.execute("""
local cmd=P:VoiceDestination()
assert(not P.tool and P.open and P:GetText()=='On my way' and #sent==0)
if ...=='battle' then assert(cmd:match('^/bnw 8%.%d+$')) else assert(cmd=='/w Tester-Onme',cmd) end
""",view)
for why in ('no conversation','clear','expired','changed','command'):
    l=loader()
    l.execute("""
local why=...
P:InitInbox();P:Open();P:RememberVoiceChannel('YELL')
if why=='changed' then
 local tag='Friend#1'
 C_BattleNet={GetAccountInfoByID=function(id) return {bnetAccountID=id,battleTag=tag} end}
 P:RememberIncomingVoiceWhisper('Friend','BN_WHISPER',8,'hi')
 P:InboxMenu();tag='Other#2'
else
 if why=='command' then P:SetText('/who') end
 if why~='no conversation' then P:RememberIncomingVoiceWhisper('Tester','WHISPER',nil,'hi') end
 P:InboxMenu()
 if why=='clear' then P.tool.items[#P.tool.items].run() end
 if why=='expired' then P.inbox=nil end
end
local draft=P:GetText()
P:PrepareVoiceProbe()
assert(P.voiceProbeToken and GetCurrentKeyBoardFocus()==P.pttBox and P.pttBox:GetText():match('^PCVQ2;[%d.]+;NORMAL;;.+'))
assert(not P.voiceDraft and P.tool and P:GetText()==draft and P:VoiceDestination()=='/y' and #sent==0)
P:PTTReleaseFocus();P:AbortDirectVoice()
assert(not GetCurrentKeyBoardFocus())
""",why)
print('PASS Inbox dictation from list, thread, message and Battle.net, with explicit refusals and no sends')
l=loader()
l.execute("P:Open();P:SetText('Meet me in')")
transport['stage'](l,'Orgrama, then iron forge.')
transport['commit'](l,'ISSUED')
l.execute("""
assert(P:GetText()=='Meet me in Orgrimmar, then iron forge.' and #sent==0)
P:Act('suggest');P:Act('right');P:Act('select')
assert(P:GetText()=='Meet me in Orgrimmar, then Ironforge.' and #sent==0)
P:Act('suggest');P:Act('select')
assert(P:GetText()=='Meet me in Orgrimmar, then iron forge.' and #sent==0)
P:Close()
local o=P.pttOwner
local tag='Friend#1'
C_BattleNet={GetAccountInfoByID=function(id) return {bnetAccountID=id,battleTag=tag} end}
P:InitInbox()
combat=true
P:RememberIncomingVoiceWhisper('Friend','BN_WHISPER',8,'Meet me')
assert(P.inboxBadge.text:GetText():find('After combat') and not P.open and not P.tool)
combat=false
P:Open();P:InboxMenu();P.tool.items[1].run()
assert(P.tool.title=='Friend#1');tag='Other#2';P.tool.items[1].run()
assert(P:VoiceDestination()=='/s' and #sent==0)
P:Close()
P:RememberIncomingVoiceWhisper('Other','BN_WHISPER',8,'New message')
assert(#P.inbox==1 and #P.inbox[1].lines==1 and P.inbox[1].lines[1].text=='New message')
P:Open();P:Wheel();P:Act('left')
assert(P.tool.items[8].sender=='Other#2')
tag='Replacement#3';P:Act('select')
assert(P.tool.wheel and P:VoiceDestination()=='/s' and #sent==0)
P:RememberIncomingVoiceWhisper('Replacement','BN_WHISPER',8,'Hey')
P:Act('select');assert(P.tool.wheel and P:VoiceDestination()=='/s')
P:Wheel();P:Act('left');P:Act('select')
assert(not P.tool and P:VoiceDestination():find('^/bnw 8%.') and #sent==0)
""")
print('PASS delivery to drafts, controller spelling review, combat and recycled Battle.net IDs')
l=loader()
l.execute(r"""
local mt=getmetatable(P.openBindingOwner)
local w,h=1366,768
function UIParent:GetWidth() return w end
function UIParent:GetHeight() return h end
function mt:SetScale(s)self.scale=s end
function mt:SetFont(_,s)self.font=s end
function mt:SetAlpha(a)self.alpha=a end
function mt:EnableMouse(on)self.mouse=on end
function mt:SetAllPoints(parent) self.allPoints=parent or true end
function mt:GetStringWidth()return #self.text*self.font*.6 end
function mt:GetStringHeight()return math.ceil(self:GetStringWidth()/self.w)*(self.font+4) end
function mt:SetTexCoord(l,r,t,b)
 assert(l>=0 and r<=1 and t>=0 and b<=1 and l<r and t<b)
 self.uv={l,r,t,b}
end
local timers={}
C_Timer.After=function(delay,fn)assert(delay==3);timers[#timers+1]=fn end
local function verify(...)
 local y=0
 for _,f in ipairs({...}) do
  assert(f:IsShown() and f.point[2]==UIParent and f.point[1]=='TOP')
  local top=-f.point[5]*f.scale
  assert(top>=y and top+f.h*f.scale<h and f.w*f.scale<=w-23)
  assert(not f.mouse and not f.scripts.OnClick and not f.scripts.OnGamePadButtonDown and not f.scripts.OnKeyDown)
  y=top+f.h*f.scale
 end
end
P:InboxLine({name='Traveler'},'Private message',false)
-- Rebuild here so the layout recorder sees the hit area, too.
P.inboxBadge=nil;P:InitInbox();P:InboxBadge()
local badge=P.inboxBadge
assert(badge.count.text=='1 whisper' and badge.text.text=='Open Inbox' and badge.open.mouse)
assert(badge.open.allPoints==badge and not badge.mouse)
P:VoiceChannelNotice('Whisper to Traveler\nReview your reply.','whisper')
local f=P.pttNotice
assert(f.title.text=='Whisper to Traveler' and f.text.text=='Review your reply.')
assert(f.noticeSkin.tone=='whisper' and #f.noticeSkin.parts==9)
assert(f.noticeSkin.icon.uv[1]==0 and f.noticeSkin.icon.uv[3]==.5 and f.noticeSkin.jewel.uv[3]==.75)
local corner=f.noticeSkin.parts[1]
assert(corner.texture=='Interface\\AddOns\\PadChat\\NoticeArt')
local icon=f.noticeSkin.icon
clock=clock+2.84;f.scripts.OnUpdate(f)
assert(f.alpha>0 and f.alpha<.5)
P:VoiceChannelNotice('Chat: Party\nTap to cycle','chat')
timers[1]()
assert(f:IsShown() and f.alpha==1 and f.noticeSkin.tone=='chat' and icon==f.noticeSkin.icon and icon.uv[1]==.25)
P.bankOpen=true
local run={count=2,moved=4,total=8}
P:ShowBankHint(true,'Collecting materials',run)
local bank=P.bankHint
assert(bank.noticeSkin.tone=='bank' and bank.track:IsShown() and bank.target==.5)
verify(badge,bank,f)
run.finished=true
P:ShowBankHint(true,'Still need 4',run)
assert(bank.noticeSkin.tone=='check')
run.moved=8;run.complete=true
P:ShowBankHint(true,'Collected 8',run)
assert(bank.noticeSkin.tone=='ready' and bank.target==1)
bank:Hide();verify(badge,f)
local top=f.point[5]
P.db.quietInbox=true;P:InboxBadge();verify(f)
assert(f.point[5]>top and not badge:IsShown())
P.db.quietInbox=false;P:InboxBadge()
local original=clock
P.db.appearance={}
for _,theme in ipairs({'Dark','Modern','Warcraft','Contrast'}) do
 P.db.appearance.theme=theme
 for _,width in ipairs({360,768,1024,1366,1920}) do
  w=width
  P:VoiceChannelNotice(string.rep('Long name ',16))
  verify(badge,f)
  assert(f.h>56 and not f.title:IsShown() and f.noticeSkin.theme==theme)
  assert(#f.noticeSkin.parts==9 and f.noticeSkin.parts[1]==corner and f.noticeSkin.icon==icon)
  if theme=='Modern' then
   assert(corner.texture=='Interface\\AddOns\\PadChat\\ModernTrim' and corner.uv[1]==888/1024 and corner.uv[3]==858/1024)
   assert(f.noticeSkin.parts[9].uv[2]==1016/1024 and f.noticeSkin.parts[9].uv[4]==922/1024)
   assert(f.noticeSkin.jewel:IsShown() and f.noticeSkin.jewel.texture==icon.texture)
  else
   assert(corner.texture=='Interface\\AddOns\\PadChat\\NoticeArt')
   assert(corner.uv[1]==(theme=='Warcraft' and 0 or .5))
   assert(corner.uv[3]==((theme=='Warcraft' or theme=='Dark') and 0 or .25))
  end
  assert(f.noticeSkin.dx*2<f.w and f.noticeSkin.dy*2<f.h)
 end
end
w=1366
P:VoiceChannelNotice('Review your offer.','trade','Trade with Traveler')
timers[#timers]();verify(badge,f)
assert(f.title.text=='Trade with Traveler' and f.fadeAt==nil and P.tradeHintUntil==original+8)
local previous=P.frame
P.frame={GetTop=function()return h-16 end,GetBottom=function()return 290 end}
P.open=true;P:ArrangeNotices();verify(badge,f)
assert(-badge.point[5]>=h-290)
-- A tall, docked panel leaves room alongside it for the entire stack.
local function alongside(panel,left,right,s)
 function panel:GetLeft() return left/s end
 function panel:GetRight() return right/s end
 function panel:GetTop() return (h-20)/s end
 function panel:GetBottom() return 25/s end
 function panel:GetEffectiveScale()return s end
 P:ArrangeNotices();verify(badge,f)
 for _,bar in ipairs({badge,f})do
  local centre=w/2+bar.point[4]*bar.scale
  local lo,hi=centre-bar.w*bar.scale/2,centre+bar.w*bar.scale/2
  assert(lo>=11.99 and hi<=w-11.99)
  assert(hi<=left-8 or lo>=right+8,'notice covered a docked control')
  assert(bar.scale>=.85)
 end
end
local priorTheme=P.db.appearance.theme
for _,theme in ipairs(P.themeChoices)do
 P.db.appearance.theme=theme;P.open=true
 for _,width in ipairs({1366,1600,1920}) do
  w=width
  for _,scale in ipairs({.65,1,1.3}) do
   alongside(P.frame,16,760,scale)
   alongside(P.frame,w-760,w-16,scale)
  end
 end
 local options=P.optionsFrame
 P.optionsFrame={IsShown=function()return true end}
 P.open=false
 alongside(P.optionsFrame,16,760,1)
 alongside(P.optionsFrame,w-760,w-16,1)
 P.optionsFrame=options
end
-- Leave space for detached or docked rankings, even at a different scale.
local oldPanel=P.recipePanel
P.open=true;w=1920;P.frame.pcRankOpen=true
local drawer={IsShown=function()return true end,GetEffectiveScale=function()return .75 end,
 GetTop=function()return h/.75 end,GetBottom=function()return 10 end}
P.recipePanel={drawer=drawer}
for _,right in ipairs({true,false})do
 function drawer:GetLeft()return (right and 1210 or 250)/.75 end
 function drawer:GetRight()return (right and 1670 or 700)/.75 end
 alongside(P.frame,right and 600 or 730,right and 1190 or 1320,1)
 assert((badge.point[4]<0)==right and (f.point[4]<0)==right)
end
local point=f.point;P:ArrangeNotices();assert(f.point==point,'unchanged notice was reanchored')
P.recipePanel=oldPanel
-- With no room beside the keyboard, use the two gaps without covering the controls.
P.db.appearance.theme='Horde';P.open=true;w,h=980,780
P.frame={GetTop=function()return h-125 end,GetBottom=function()return 102 end,
 GetLeft=function()return 100 end,GetRight=function()return w-100 end}
P:ArrangeNotices();verify(badge,f)
assert((-badge.point[5]+badge.h)*badge.scale<=58)
assert(-f.point[5]*f.scale>=h-82 and f.scale>=.85)
P.db.appearance.theme=priorTheme;w=1366
P.open=false;P.frame=previous;P:ArrangeNotices()
assert(badge.point[5]==-24 and not focus and #sent==0)
""")
print('PASS notification stacking, privacy, trade replacement, narrow layouts and keyboard clearance')

l=loader()
l.execute("""
function UnitGUID(u) if u=='player' then return 'player-a' end end
local function msg(ev,who,text)
 local o=P.pttOwner;o.scripts.OnEvent(o,ev,text,who)
end
local function choose(label)
 for i,r in ipairs(P.tool.items) do
  if r.label:find(label,1,true) then P.tool.index=i;P:ToolAction('select');return end
 end
 error('Missing '..label..' on '..P.tool.title)
end
local o=P.openBindingOwner
P:InitInbox()
msg('CHAT_MSG_WHISPER','Player-Realm','hello')
msg('CHAT_MSG_WHISPER_INFORM','Player-Realm','my reply')
msg('CHAT_MSG_WHISPER','Other','hey')
assert(P:UnreadCount()==2 and P.inboxBadge:IsShown() and #P.inbox==2 and #P.inbox[2].lines==2)
assert(P.inbox[2].lines[1].mine and P.voiceRecentWhispers[1].name=='Other')
assert(not P.inboxBadge.text:GetText():find('Other'))
P:Open();assert(P.open);P:SetText('original')
P:EditMenu();choose('Inbox');choose('Player-Realm')
assert(P:UnreadCount()==1 and P.tool.title=='Player-Realm')
choose('Favourite');assert(P:Studio().favorites['wow:player-realm'])
msg('CHAT_MSG_WHISPER','Another','incoming')
choose('Reply');assert(P:VoiceDestination()=='/w Player-Realm' and P:GetText()=='')
P:SetText('my private draft');P:InboxMenu();choose('Other');choose('Reply')
assert(P:VoiceDestination()=='/w Other' and P:GetText()=='')
P:InboxMenu();choose('Player-Realm');choose('Reply');assert(P:GetText()=='my private draft')
P:SetText('');P:PhraseGroups();choose('Party');choose('On my way')
assert(P:GetText()=='On my way.' and P:VoiceDestination()=='/w Player-Realm')
P:PhraseGroups();choose('Group Finder');choose('Save my draft');choose('Save this text')
assert(P.db.everyday['player-a']['Group Finder']=='On my way.')
P:CloseTools()
P:SetText('');P:PhraseGroups();choose('Group Finder');choose('My saved')
assert(P:GetText()=='On my way.' and #sent==0)
P:Close()
for i=1,50 do msg('CHAT_MSG_WHISPER','Hero','hi '..i) end
assert(#P.inbox[1].lines==30 and P.inbox[1].unread==30)
for i=1,40 do msg('CHAT_MSG_WHISPER','Hero'..i,'hi') end
assert(#P.inbox==20 and P:UnreadCount()==20)
o.scripts.OnEvent(o,'PLAYER_LEAVING_WORLD')
assert(not P.inbox and not P.inboxBadge:IsShown() and not P.whisperPreview)
""")
l=pre('options-experience',"l.execute('''")['l']
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
function UnitName(u) return ({player='Reyla',party1='Paw',party2='invalid;name'})[u] end
function GetRealZoneText() return 'Orgrimmar' end
function GetActionInfo(i) if i<3 then return 'spell',99 end end
C_Spell={GetSpellName=function(id)return 'Holy Light' end}
local packs=P:LocalVoiceHints({})
assert(#packs==3 and packs[1].value=='Orgrimmar' and packs[2].value=='Reyla, Paw' and packs[3].value=='Holy Light')
P:ShowOptions(true)
P.db.lastBlockedAction='ClearTarget()';P.db.lastBlockedAt=12
P.db.lastBlockedMarketStage='pending'
assert(P:DiagnosticReport():find('Awaiting purchase result'))
P.db.detailDisabled=true;assert(not P:DiagnosticReport():find('Awaiting purchase result'));P.db.detailDisabled=nil
P.db.lastBlockedMarketStage='PrivateItem';assert(not P:DiagnosticReport():find('PrivateItem'))
P.db.lastBlockedMarketStage=nil
P.db.blockedHistory={{action='ClearTarget()',at=12,build='0.2.4-local.ui6'}}
P.db.controllerReports={{owner='Auctionator',at=13,build='0.2.4-local.ui24'}}
P.auctionPaused=true
P.recovery.scripts.OnClick();assert(P.uxModalTitle:GetText()=='Controller recovery')
local text=P.uxModalText:GetText()
assert(text:find('Previous session') and text:find('ui6') and text:find('Auctionator') and text:find('Close the Auction House'),text)
P.uxModal.controls[2].scripts.OnClick();assert(P.uxModalTitle:GetText()=='Last block')
P.uxModal.controls[2].scripts.OnClick();assert(P.uxModalTitle:GetText()=='Controller recovery')
P.db.detailDisabled=true;assert(not P:BlockSummary():find('Auctionator'));P.db.detailDisabled=nil
P.db.controllerReports[1].owner='|Hbad';assert(not P:BlockSummary():find('bad'))
P.db.controllerReports[1].owner='Auctionator';P.lastBlockedFunction='ClearTarget()';P.db.lastBlockedAt=14
assert(P:BlockSummary():find('This session') and not P:BlockSummary():find('Auctionator'))
P.db.otherControllerReports={{owner='Auctionator',at=15,context='other',action='SetPreferredGamepadInteractTarget',count=8,build='0.2.4-beta.4-local.ui51'}}
P.db.blockSteps={'old-incident'}
P.db.otherControllerReports[1].marketStage='quantity'
local report=P.db.otherControllerReports[1]
assert(P:BlockSummary():find('Auctionator') and P:BlockSummary():find('ui51'))
P:ShowBlockSteps(true)
local text=P.uxModalText:GetText()
assert(text:find('Choosing quantity'))
assert(text:find('Auctionator') and text:find('Controller focus') and text:find('8 times') and not text:find('old%-incident'))
assert(P.uxModal.index==2)
P.uxModal.controls[2].scripts.OnClick()
P.lastControllerReport=report;assert(P:BlockSummary():find('This session'))
report.at=14;assert(not P:BlockSummary():find('Auctionator'))
report.at=15;report.owner='external';report.action='|Hbad';P:ShowBlockSteps(true)
assert(P.uxModalText:GetText():find('another addon') and not P.uxModalText:GetText():find('bad'))
P.uxModal.controls[2].scripts.OnClick()
P.db.detailDisabled=true;assert(not P:BlockSummary():find('another addon'));P.db.detailDisabled=nil
report.owner='Injected|H';assert(not P:BlockSummary():find('Injected'))
P.db.otherControllerReports=nil;P.lastControllerReport=nil;P.db.blockSteps=nil
P.lastBlockedFunction=nil;P.db.lastBlockedAction=nil;P.db.controllerReports=nil;P.auctionPaused=nil
P:OptionsAction('activate');assert(not P.uxModal)
P:UXSetPage('Voice');P.editHints.scripts.OnClick();P.uxModal.controls[3].scripts.OnClick()
assert(P.uxModalTitle:GetText():find('WoW dictionary'))
P.uxModal.controls[4].scripts.OnClick();assert(P.pendingVoice.wowDirect and not P.db.voiceOptions.wowDirect)
P.uxModal.controls[2].scripts.OnClick();assert(P.pendingVoice.wowWords=='suggest' and P:UXDirty())
P:UXSetPage('Appearance');P.displayChoices.scripts.OnClick()
assert(P.pendingAppearance.releaseWheel and P.uxModalText.text:find('Aim and release',1,true))
assert(P.pendingAppearance.effects=='Full')
for _,value in ipairs({'Subtle','Off','Full'}) do
 P.uxModal.controls[4].scripts.OnClick()
 assert(P.pendingAppearance.effects==value and P.uxModalText.text:find(value,1,true) and P.uxModal.index==4)
end
P.uxModal.controls[3].scripts.OnClick();assert(P.pendingAppearance.releaseWheel==false and P.uxModalText.text:find('Aim and confirm',1,true))
P.uxModal.controls[3].scripts.OnClick();assert(P.pendingAppearance.releaseWheel)
P.uxModal.controls[1].scripts.OnClick();assert(P.pendingAppearance.size==24 and P.pendingAppearance.keyboardSize==1.3)
P.displayChoices.scripts.OnClick();P.uxModal.controls[2].scripts.OnClick()
assert(P.pendingAppearance.opacity==.8 and P.pendingAppearance.compact and P:UXDirty())
P:UXClose();P.uxModal.controls[2].scripts.OnClick()
assert(not P.optionsFrame:IsShown())
P.db.appearance={releaseWheel=true};P:Open();P:Wheel()
P:ToolStick(0,0);P:ToolStick(0,1);P:NoteInput(false);P:ToolStick(0,0)
assert(P.tool and P.tool.wheel)
P:NoteInput(true);P:ToolStick(0,1);P:ToolStick(0,0);assert(not P.tool and #sent==0)
""")
print('PASS inbox, drafts, context, hints, recovery, presets, wheel')

l=loader()
l.execute("""
local count,aliases=P:WarcraftWordCount()
print('WoW dictionary',count,aliases)
assert(count>1100 and aliases>200)
P:Open();assert(P.open)
local function try(value,want)
 P:SetText('');assert(P:DraftPhrase(value));assert(P:GetText()==want,P:GetText())
end
try('Meet me in Orgrama.', 'Meet me in Orgrimmar.')
try('ORGRAMA, then zulgurub and naxramas!', "Orgrimmar, then Zul'Gurub and Naxxramas!")
try('myorgrama Orgrama-Realm Orgramas Orgrama123', 'myorgrama Orgrama-Realm Orgramas Orgrama123')
try('org grammar and iron forge','org grammar and iron forge')
P:AcceptNameFix();assert(P:GetText()=='Orgrimmar and iron forge')
P:AcceptNameFix();assert(P:GetText()=='Orgrimmar and Ironforge')
try('Sun grass and peace bloom','Sun grass and peace bloom')
P:AcceptNameFix();assert(P:GetText()=='Sungrass and peace bloom')
P:SetText('Orgrama');P:DraftPhrase('tomorrow');assert(P:GetText()=='Orgrama tomorrow')
P:SetText('/w Orgrama');P:DraftPhrase('Orgrama');assert(P:GetText()=='/w Orgrama Orgrama')
local v=P.db.voiceOptions
v.wowWords='suggest';try('Orgrama','Orgrama');assert(P.model.voiceUndo.nameFix.name=='Orgrimmar')
P:AcceptNameFix();assert(P:GetText()=='Orgrimmar')
v.wowWords='off';try('Orgrama','Orgrama');assert(not P.model.voiceUndo.nameFix)
v.wowWords='auto'
P:Studio().dictionary.orgrama='MyGrammar'
try('Orgrama','MyGrammar')
P:WriteChatWords();assert(not P.db.chatWordPairs:find('orgrama'))
v.wowDirect=true;v.correctChat=true;P:WriteChatWords()
assert(P.db.chatWordPairs:find('orgrama=MyGrammar') and not P.db.chatWordPairs:find('orgrama=Orgrimmar'))
P:Studio().dictionary.orgrama=nil;P:WriteChatWords()
local n=0
for pair in P.db.chatWordPairs:gmatch('[^,]+') do
 assert(pair:match("^[a-zA-Z'%-]+=[a-zA-Z'%-]+$"));n=n+1
end
assert(n>25 and n<=60 and P.db.chatWordPairs:find('orgrama=Orgrimmar'))
for _,pack in ipairs(P:WarcraftHintPacks({})) do
 local used,total=P:HintBudget(pack.value)
 assert(used==total and P:ValidVoiceWords(pack.value),pack.label)
end
P:SetText('Orgrama');P:FixWords(nil,0);assert(P.model.fix.choices[1].replacement=='Orgrimmar')
P:Act('close');P:SetText('Hearthglen');assert(#sent==0)
""")
print('PASS Warcraft spelling, draft only, suggestions, opt-in helper limits')
l=pre('finder-whisper','env["stage"](l,')['l']
l.execute("""
P:PhraseGroups();assert(P.tool.items[1].label=='Group Finder')
P.tool.items[1].run();selected=18;P.tool.items[1].run()
assert(P:GetText()=='' and #sent==0)
selected=17;P.tool.items[1].run()
assert(P:GetText():find('spot') and #sent==0 and not P.tool)
""")
src=root/'test-mail-to.py'
env={'__file__':str(src)}
exec(src.read_text(encoding='utf8').split("P:SetText('keep chat');b=recipient('')")[0]+'\n""")',env)
env['l'].execute((root.parent/'PadChat'/'Everyday.lua').read_text(encoding='utf8'),'PadChat',env['l'].globals().P)
env['l'].execute("""
function UnitGUID()return 'A' end
b=recipient('');b:SetFocus();P:Open();P:SetText('Écho-Realm')
P:EditMenu();P.tool.items[1].run();P.tool.items[1].run()
assert(P.db.everyday.A.addresses[1]=='Écho-Realm' and b.text=='')
P:CloseTools();P:ApplySearchField()
assert(b.text=='Écho-Realm' and P.recentPost[1]=='Écho-Realm')
SendMailBodyEditBox=native('')
function SendMailBodyEditBox:IsMultiLine()return true end
P:Open(SendMailBodyEditBox,true)
assert(P:DraftPhrase('Orgrama') and P:GetText()=='Orgrama')
P:SetText('');P:EditMenu();assert(P.tool.items[1].label=='Mail templates')
P.tool.items[1].run();P.tool.items[1].run()
assert(P:GetText():find('materials') and SendMailBodyEditBox.text=='')
""")
print('PASS group finder changes, mail drafts and address book')
g=pre('bank-pickup','\ncases={')
start="""bags[0]={};openBank();complete();P:Open()
assert(P.open);P:SetText('');P:StockMenu()
assert(P.tool and P.tool.items[2].label:find('x20'),P.tool and P.tool.title or 'no menu')
P.tool.items[2].run();P.tool.items[2].run();P.tool.items[7].run()
local commit=P.tool.items[2].run
"""
cases={
 'saved bank filter':"""openBank();complete();event('BANKFRAME_CLOSED');BankFrame=nil
 P:Open();P:SetText('2');P:StockMenu();assert(P.tool.title:find('Saved'))
 assert(P.tool.items[1].label=='Filter by draft');P.tool.items[1].run()
 assert(P.tool.items[1].label=='Show all' and P.tool.items[2].label:find('x20'))
 P.tool.items[2].run();assert(attempt==0 and P:GetText()=='2')""",
 'partial withdrawal':start+"""commit();assert(not P.open and attempt==1 and count(2,0)==2 and count(2,15)==18 and not cursor)""",
 'stale selection':start+"""bags[15][1].stackCount=19;commit();assert(attempt==0)""",
 'bank departure':start+"""event('BANKFRAME_CLOSED');commit();assert(attempt==0 and not P.bankOpen and not P.open)""",
 'full bags':start+"""for i=1,6 do bags[0][i]=stack(9,5) end;commit();assert(attempt==0 and not cursor)""",
 'switch tab':start+"""kind=9;commit();assert(attempt==0)""",
 'matching deposit':"""bags[0]={stack(2,5),stack(9,3)};openBank();complete();P:Open()
 local hits=0
 function api.UseContainerItem(b,i,x,k,flag)
  assert(b==0 and i==1 and not x and k==8 and flag==false);hits=hits+1
 end
 P:SetText('');P:StockMenu();P.tool.items[1].run()
 assert(P.tool.items[2].label:find('x5') and P.tool.items[3].label=='Refresh')
 P.tool.items[2].run();P.tool.items[1].run()
 assert(hits==0);local commit=P.tool.items[2].run;commit();commit()
 assert(hits==1 and not P.open)"""
}
module="lua.execute((src.parents[1]/'PadChat'/'Everyday.lua').read_text(encoding='utf8'),'PadChat',lua.globals().P)"
g['env'].update(setup=g['setup'].replace('lua.execute("""',module+'\nlua.execute("""',1),cases=cases)
exec('for name,case in cases.items():'+g['source'].split('for name,case in cases.items():')[1],g['env'])

# A saved text draft has no confirmed destination at login. Cross and
# mouse clicks must open the selected conversation without sending it.
test=root/'test-options-experience.py'
env={'__file__':str(test)}
exec(test.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
for draft,mode in [('', 'pad'), ('existing note', 'pad'), ('existing note', 'mouse'), ('existing note', 'notice')]:
 l=env['load_settings']()
 l.execute(r"""
local F=getmetatable(P.openBindingOwner).__index
function F:SetTexCoord() end
function F:SetRotation(a) self.angle=a end
function P:ControllerBindingMode() return 'sony' end
function RegionalUniqueNamesEnabled() return true end
local draft,mode=...
PadChatDB={draft=draft,appearance={theme='Warlock',effects='Full'}}
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:NoteInput(true);P:RememberVoiceChannel('YELL')
P:RememberIncomingVoiceWhisper('Tester Onme','WHISPER',nil,'kings pls')
local function click(b,key)
 assert(b and b:IsShown())
 key=key or 'LeftButton'
 if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,key) end
 b.scripts.OnClick(b,key)
end
if mode=='notice' then
 click(P.inboxBadge.open)
else
 P:Open()
end
local function tap(key)
 local b=P.buttons[key];b.scripts.OnClick(b,'LeftButton',true);b.scripts.OnClick(b,'LeftButton',false)
end
if mode=='mouse' then
 -- A connected pad doesn't prevent switching to the mouse. An interrupted
 -- press must not open anything after switching back, even within one frame.
 assert(not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown())
 P:NoteInput(false);P:RefreshInputHints()
 assert(P.chatWheelButton:IsShown() and P.chatInbox:IsShown() and P.chatInbox.text.text=='Inbox (1)')
 for _,b in ipairs({P.chatWheelButton,P.chatInbox}) do
  b.scripts.OnMouseDown(b,'LeftButton');P:NoteInput(true);P:NoteInput(false)
  b.scripts.OnClick(b,'LeftButton');assert(not P.tool)
 end
 click(P.chatWheelButton);assert(P.tool.items.chatWheel)
 P:Act('close');click(P.chatInbox)
elseif mode=='pad' then
 assert(not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown())
 P:Wheel();tap('PAD3')
end
assert(P.tool.title:find('Inbox') and P.inboxBack:IsShown())
if mode=='pad' then tap('PAD1') else click(P.toolButtons[1],'RightButton') end
assert(P.tool.items[1].label=='Reply' and P.channel.text:find('Whisper') and P.preview.text:find('kings pls'))
P:RememberIncomingVoiceWhisper('Someone Else','WHISPER',nil,'another')
if mode=='pad' then tap('PAD1') else click(P.toolButtons[1]) end
assert(not P.tool and P.open and not P.inboxBack:IsShown() and P:VoiceDestination()=='/w Tester-Onme')
assert(P:GetText()=='' and #sent==0)
if mode~='pad' then
 -- Without native chat APIs the verified editor still takes typing directly.
 assert(GetCurrentKeyBoardFocus()==P.typeBox and P.physicalTyping)
 P:EndPhysicalTyping()
else assert(not P.physicalTyping and not P.chatWheelButton:IsShown() and not P.chatInbox:IsShown()) end
if draft~='' then
 P:Wheel();P:Act('space');assert(P.tool.items[1].label:find('Earlier draft'))
 P:Act('select');assert(not P.tool and P:GetText()==draft and P.draftRoute=='restored' and #sent==0)
end
""",draft,mode)

# Explicit mouse presses only. Native chat owns its text, focus and Enter.
for mode in ('direct','history','new-whisper','new-same','cancel','stale','combat','busy','override','voice','close-focus','bn','recycled','duplicate'):
 l=loader()
 l.execute(r"""
local mode=...
function RegionalUniqueNamesEnabled() return true end
function P:ControllerBindingMode() return 'sony' end
GamepadMode={FrameControlsManager={}}
local api=ChatFrameUtil
local box=CreateFrame('EditBox')
box.chatFrame={editBox=box,ClearGamepadFocus=function() error('foreign focus') end}
function box:ClearFocus() error('native focus moved') end
function box:SetText() error('native text changed') end
function box:GetChatType() return self.kind end
function box:GetTellTarget() return self.target end
function api.ChooseBoxForSend() return box end
local calls=0
local function open(kind,name,...)
 assert(select('#',...)==0 and not P.open and not P.keyboardBindingsActive and not P.cleanupPending and not focus)
 calls=calls+1;box.kind=kind;box.target=name;nativeChat=box;box:SetFocus()
 if mode=='new-same' then P:RememberIncomingVoiceWhisper('Pilot Onme','WHISPER',nil,'newer') end
end
function api.SendTell(name,...) open('WHISPER',name,...);P:SelectNativeVoiceWhisper(name) end
function api.SendBNetTell(name,...) open('BN_WHISPER',name,...) end
P:RememberVoiceChannel('YELL');P:NoteInput(true);P:SetText('Unfinished note')
local bn=mode=='bn' or mode=='recycled' or mode=='duplicate'
local tag='Example#123'
if bn then
 local function friend(id) return {bnetAccountID=id,battleTag=id==1 and tag or 'Another#89',accountName='Example'} end
 C_BattleNet={GetAccountInfoByID=friend,GetFriendAccountInfo=friend,SendWhisper=function() error('sent') end}
 function BNGetNumFriends() return mode=='duplicate' and 2 or 1 end
 function BNGetDisplayName() return 'Example' end
 P:RememberIncomingVoiceWhisper('Example','BN_WHISPER',1,'hello')
else P:RememberIncomingVoiceWhisper('Pilot Onme','WHISPER',nil,'hello') end
local function click(b,key)
 b.scripts.OnMouseDown(b,key);b.scripts.OnClick(b,key)
end
local link=P.inboxBadge.open
click(link,'RightButton');assert(not P.open)
link.scripts.OnMouseDown(link,'LeftButton');link.scripts.OnLeave(link);link.scripts.OnClick(link,'LeftButton');assert(not P.open)
click(link,'LeftButton')
assert(P.tool.items.inboxTitle and not P:PadHints() and not P.physicalTyping and not focus)
assert(P.preview.text:find('hello') and P.hint2.text:find('Right%-click') and P.hint.text:find('Enter to send'),P.hint.text)
if mode=='history' then
 click(P.toolButtons[1],'RightButton')
 assert(P.tool.items[1].label=='Reply' and calls==0 and P.preview.text:find('hello'))
end
local b=P.toolButtons[1]
b.scripts.OnMouseDown(b,'LeftButton')
if mode=='new-whisper' then P:RememberIncomingVoiceWhisper('Second Onme','WHISPER',nil,'later')
elseif mode=='new-same' then assert(P:UnreadCount()==1)
elseif mode=='cancel' then b.scripts.OnLeave(b)
elseif mode=='stale' then P.inbox=nil
elseif mode=='combat' then combat=true
elseif mode=='busy' then box.text='unsubmitted'
elseif mode=='override' then function api.GetChatFocusOverride() return {} end
elseif mode=='voice' then P.voiceProbeToken='777'
elseif mode=='recycled' then tag='Reused#333'
elseif mode=='close-focus' then
 local old=P.Close
 function P:Close() old(self);focus={} end
end
b.scripts.OnClick(b,'LeftButton')
if mode=='direct' or mode=='history' or mode=='new-whisper' or mode=='new-same' or mode=='bn' then
 assert(calls==1 and not P.open and focus==box and box.target==(bn and 'Example' or 'Pilot Onme'),mode)
 assert(P:UnreadCount()==((mode=='new-whisper' and 1) or (mode=='new-same' and 2) or 0),mode)
 assert(P:GetText()=='Unfinished note' and not P.tellHandoff and not P.menuTell)
 assert(P.pendingNativeWhisper and not P:VoiceTransportDestination())
 focus=nil;nativeChat=nil
 for i=1,3 do clock=clock+.3;P:PollTellHandoff() end
 assert(not P.open)
elseif mode=='duplicate' then assert(calls==0 and P.open and P.physicalTyping and P:VoiceDestination():match('^/bnw 1%.'))
else assert(calls==0 and not P.physicalTyping and P:GetText()=='Unfinished note',mode) end
assert(#sent==0 and not P.openingInboxChat)
""",mode)
print('PASS 14 mouse Inbox routes and interruption cases without sending')
