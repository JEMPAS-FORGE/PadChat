"""The addon must never reuse stale helper data left in an edit box."""
from pathlib import Path
src=Path(__file__).with_name('test-focused-field.py')
exec(compile(src.read_text().split('for setup, words, expected in')[0],str(src),'exec'))
lua.execute("""
local o=P.openBindingOwner
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v)self.enabled=v end
function mt:IsGamePadButtonEnabled()return self.enabled end
local function visit(e)o.scripts.OnEvent(o,'AUCTION_HOUSE_'..e) end
local b=native('')
function b:IsMultiLine()return false end
local detail=false
AuctionHouseFrame={IsVisible=function()return true end,SearchBar={SearchBox=b},
 BrowseResultsFrame={IsVisible=function()return not detail end}}
local attempts=0
local function fail()attempts=attempts+1;error("unexpected delivery") end
C_ChatInfo.SendChatMessage=fail
C_AuctionHouse={SendBrowseQuery=fail,StartCommoditiesPurchase=fail,PostItem=fail}
P.nativeIsolation=true;P:Close();focus=nil;P:SetText('original')
local count=#sent
local samples={'PCVD1;77;1251.103;/search 9;sungrass;1234','PCVS1;1.1;ready;0;helper','PCVQ2;1;NORMAL;',
 'PCVD_ACK1:12;7;READY','CKPTT_READY3:1.1;/search 2;Auction','PCVRD1;1.31;0;example','PCVD1;77;12'}
local reused,wrong=0,0
visit('SHOW')
for _,page in ipairs({false,true})do
 detail=page
 for _,s in ipairs(samples) do
  for _,prefix in ipairs({'','ore '}) do
   local original=prefix..s
   b:SetText(original)
   P:Open(b,true)
   if not P.searchField or P:GetText()~='' then reused=reused+1 end
   P:Close()
   assert(b.text==original and P:GetText()=='original')
  end
 end
 b:SetText('Ore PCVD1')
 P:Open(b,true)
 assert(P:GetText()=='Ore PCVD1')
 P:Close()
end
visit('CLOSED');AuctionHouseFrame=nil;clock=clock+1
for _,s in ipairs(samples) do
 local c=native('text '..s)
 c.kind='WHISPER'
 function c:GetChatType()return self.kind end
 function c:GetTellTarget()return 'Example' end
 c:SetFocus()
 if P:BeginVoiceField(c) then wrong=wrong+1 end
 P:AbortDirectVoice()
end
assert(#sent==count and attempts==0 and #deliveries==0)
report={staleEdits=reused,staleVoice=wrong}
""")
stats=dict(lua.globals().report)
assert sum(stats.values())==0,stats
print('PASS 28 search box cases, 7 stale whisper probes and ordinary search text')
