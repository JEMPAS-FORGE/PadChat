"""Synthetic chat, no network or game input. Exercise real secure button callbacks."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
base=src.read_text(encoding='utf8').split('for setup, words, expected in')[0]
cases={
 'emote edited':"P:SetText('/lol');C_ChatInfo.PerformEmote=function() P:SetText('another message');return false end;prepare();finish();assert(P.open and P:GetText()=='another message')",
 'trade channel':"GetChannelList=function()return 2,'Trade - City',false end;GetChannelName=function()return 2,'Trade - City' end;assert(P:ChooseRoute('CHANNEL',2));P:SetText('offer');prepare();assert(macro()=='/2 offer');hooks.SendChatMessage('offer','CHANNEL',nil,'2');finish();assert(not P.open)",
 'other channel':"GetChannelList=function()return 2,'Trade - City',false end;GetChannelName=function()return 2,'Trade - City' end;assert(P:ChooseRoute('CHANNEL',2));P:SetText('offer');prepare();assert(macro()=='/2 offer');hooks.SendChatMessage('offer','CHANNEL',nil,3);finish();kept()",
 'closed emote':"P:SetText('/lol');P:Close();local called=false;C_ChatInfo.PerformEmote=function() called=true end;prepare();assert(not called and macro()=='')",
 'live voice without focus':"P:PrepareVoiceProbe();P:PTTReleaseFocus();prepare();assert(macro()=='')",
 'expired voice':"P:PrepareVoiceProbe();assert(P.voiceDraft);clock=clock+121;P:PTTReleaseFocus();prepare();assert(macro()=='/s offer')",
 'expired delivery':"P.directVoicePending={expires=clock-1};prepare();assert(macro()=='/s offer')",
 'bnet edits':"assert(P:ChooseRoute('BN_WHISPER',17));P:SetText('offer');local send=P.SendBNetVoice;function P:SendBNetVoice(...) local ok=send(self,...);self:SetText('new draft');return ok end;prepare();finish();assert(#deliveries==1 and P.open and P:GetText()=='new draft')",
 'ordinary':"prepare();assert(macro()=='/s offer');hooks.SendChatMessage('offer','SAY');finish();assert(not P.open and P:GetText()=='')",
 'foreign focus':"focus=native('another editor');prepare();assert(macro()=='' and focus.text=='another editor')",
 'voice underway':"P:PrepareVoiceProbe();assert(P.voiceDraft);prepare();assert(macro()=='')",
 'outgoing unrelated':"prepare();hooks.SendChatMessage('different','SAY');finish();kept()",
 'other destination':"prepare();hooks.SendChatMessage('offer','WHISPER',nil,'Example-Realm');finish();kept()",
 'edit after click':"prepare();P:SetText('new draft');hooks.SendChatMessage('offer','SAY');finish();assert(P.open and P:GetText()=='new draft')",
 'new keyboard':"prepare();P:Close();P:Open();hooks.SendChatMessage('offer','SAY');finish();kept()",
 'late confirmation':"prepare();clock=clock+3;hooks.SendChatMessage('offer','SAY');finish();kept()",
 'secret text':"issecretvalue=function(v) return v=='secretvalue' end;prepare();hooks.SendChatMessage('secretvalue','SAY');finish();kept();assert(not P.db.words.secretvalue)",
 'secret target':"issecretvalue=function(v) return v=='Private' end;hooks.SendChatMessage('example','WHISPER',nil,'Private');assert(P:VoiceDestination()=='/s')",
 'voice metadata':"P:SetText('PCVS1;1250.52;ready;0;helper');prepare();assert(macro()=='')",
 'interrupted bnet':"assert(P:ChooseRoute('BN_WHISPER',17));P:SetText('offer');prepare();assert(P.bnKeyboardSend);focus=native('another');finish();assert(#deliveries==0 and P.open)",
 'bnet trade':"assert(P:ChooseRoute('BN_WHISPER',17));P:SetText('offer');prepare();assert(P.bnKeyboardSend);TradeFrame={IsVisible=function()return true end};finish();assert(#deliveries==0)",
 'bnet reload popup':"assert(P:ChooseRoute('BN_WHISPER',17));P:SetText('offer');prepare();assert(P.bnKeyboardSend);StaticPopup1={IsVisible=function()return true end};finish();assert(#deliveries==0)",
 'bnet normal':"assert(P:ChooseRoute('BN_WHISPER',17));P:SetText('offer');prepare();finish();finish();assert(#deliveries==1 and not P.open)",
 'regional whisper':"RegionalUniqueNamesEnabled=function()return true end;assert(P:ChooseRoute('WHISPER','Example Friend'));P:SetText('offer');prepare();assert(macro()=='/w Example-Friend offer');hooks.SendChatMessage('offer','WHISPER',nil,'Example Friend');finish();assert(not P.open)",
 'target drift':"assert(P:ChooseRoute('WHISPER','Test-Realm'));P:SetText('offer');prepare();hooks.SendChatMessage('offer','WHISPER',nil,'Other-Realm');finish();kept()",
 'stale macro':"prepare();hooks.SendChatMessage('offer','SAY');finish();assert(macro()=='')",
 'short trade on whisper open':"""
P:SetText('');P:Close()
local b=whisper(false);b.kind='WHISPER';b.target='Name-Realm'
function b:ClearFocus()
 switch(nil)
 local o=P.openBindingOwner
 o.scripts.OnEvent(o,'TRADE_SHOW');o.scripts.OnEvent(o,'TRADE_CLOSED')
end
b:SetFocus();PadChat_Toggle();assert(not P.open)
""",
}
failed=[]
for name,code in cases.items():
 env={'__file__':str(src)}
 exec(compile(base,str(src),'exec'),env)
 try:
  env['lua'].execute("""
AuctionHouseFrame=nil;P.auctionOpen=nil;P.auctionClosedAt=nil;clock=clock+10
P:SetText('');P:RememberVoiceChannel('SAY');P:Open();P:SetText('offer')
local function prepare() P.sendButton.scripts.PreClick() end
local function macro() return P.sendButton.attrs.macrotext end
local function finish() P.sendButton.scripts.PostClick() end
local function kept() assert(P.open and P:GetText()=='offer') end
assert(P.open and P:VoiceDestination()=='/s')
"""+code)
 except Exception as e:failed.append((name,str(e).splitlines()[0]))
for name,err in failed:print('FAIL',name,err)
print('RESULT',len(cases)-len(failed),len(cases))
assert not failed

