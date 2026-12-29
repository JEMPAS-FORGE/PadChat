"""A final bridge release can synchronously change the destination or keyboard."""
from pathlib import Path
import zlib
cases={}
src=Path(__file__).with_name('test-focused-field.py')
prefix=src.read_text(encoding='utf8').split('for setup, words, expected in')[0]+'\nlua.execute("""\n'
import zlib
for name,action in {
 'ordinary':'',
 'differentFocus':'focus=native("untouched")',
 'cancel':'P:Close()',
 'reopened':'P:Close();P:Open(b,true)',
 'newVisit':'visit("CLOSED");visit("SHOW");P:Open(b,true)',
 'trade':'event("TRADE_SHOW");event("TRADE_CLOSED")',
 'edited':'P:SetText("new draft")',
 'newMode':'a.displayMode={}',
 'modal':'a.BuyDialog={IsVisible=visible}',
 'blocked':'P.tvActionFailed=true',
 'timeout':'clock=clock+4',
 'abort':'P:AbortDirectVoice()',
 'lock':'function b:IsSecurityDisableSetText() return true end',
 'chatFocus':'local c=native("draft");c.chatFrame={};focus=c',
}.items():
 body="""
local function event(e) local owner=P.openBindingOwner;owner.scripts.OnEvent(owner,e) end
local function visit(e)event('AUCTION_HOUSE_'..e) end
local function visible()return true end
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v)self.enabled=v end
function mt:IsGamePadButtonEnabled()return self.enabled end
local initial,attempts=#sent,0
local function fail() attempts=attempts+1; error('unexpected call') end
local b=native('')
function b:IsMultiLine()return false end
local a={IsVisible=visible,SearchBar={SearchBox=b,StartSearch=fail},BrowseResultsFrame={IsVisible=visible}}
AuctionHouseFrame=a
C_AuctionHouse={SendBrowseQuery=fail,StartCommoditiesPurchase=fail,PostItem=fail}
P.nativeIsolation=true;P:Close();focus=nil
P:SetText('keep')
visit('SHOW')
P:Open(b,true)
assert(P.searchField)
P:RememberVoiceChannel('SAY')
P:PrepareVoiceProbe()
P:PTTReleaseFocus()
P:PreparePTT()
assert(P.directVoiceToken and P.pttBox:GetText():find(';/search '))
local clear=P.pttBox.ClearFocus
local function change()
 """+action+"""
end
function commit(packet)
 P:ReceiveDirectVoice(packet)
 assert(P.directVoicePending)
 P:PTTReleaseFocus()
 function P.pttBox:ClearFocus()
  self.ClearFocus=clear
  clear(self)
  change()
 end
 P:CommitDirectVoice()
 P:CommitDirectVoice()
 return b.text~='',#sent~=initial or #deliveries~=0,attempts~=0,
    (focus==P.pttBox and (P.auctionOpen==nil or (P.searchField and not P.searchField.voiceID)) or false),
    P.open and P:GetText()=='sungrass' or false
end
"""
 ns={'__file__':str(src)}
 exec(compile(prefix+body+'""")',str(src),'exec'),ns)
 lua=ns['lua']
 token,cmd=lua.eval('P.pttBox:GetText()').split(':',1)[1].split(';')[:2]
 packet='PCVD1;77;'+token+';'+cmd+';sungrass;'+str(zlib.adler32((cmd+'\nsungrass').encode()))
 cases[name]=lua.globals().commit(packet)
# Verify
for name,outcome in cases.items():
 assert outcome==(name=='ordinary',False,False,False,False),(name,outcome)
print('PASS',len(cases),'auction voice receipt and reentrant release checks')
