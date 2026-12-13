"""Exercise the addon against the verified Forever auction and spinner mixins offline."""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parents[1]
source=(root/'Tests/test-focused-field.py').read_text(encoding='utf8')
exec(compile(source.split('for setup, words, expected in')[0],'focused-runtime','exec'))
import os
api=Path(os.environ.get('PADCHAT_UI_FIXTURES',root/'UITestCache'))
tree=json.loads((root/'API/fields-tree.json').read_text(encoding='utf-8-sig'))
def load(file,start,end):
    path=api/file
    data=path.read_bytes()
    digest=hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()
    assert any(row['sha']==digest and row['path'].endswith(file.split('-',1)[1]) for row in tree)
    code=data.decode('utf-8-sig')
    lua.execute(code[code.index(start):code.index(end,code.index(start))])
load('Shared-Blizzard_AuctionHouseSharedTemplates.lua','AuctionHouseQuantityInputBoxMixin =','AuctionHousePriceDisplayFrameMixin =')
load('Shared-Blizzard_AuctionHouseSellFrame.lua','AuctionHouseAlignedQuantityInputFrameMixin =','AuctionHouseAlignedPriceInputFrameMixin =')
load('Shared-Blizzard_AuctionHouseCommoditiesBuyFrame.lua','AuctionHouseCommoditiesBuyDisplayMixin =','function AuctionHouseCommoditiesBuyDisplayMixin:StartCommoditiesPurchase')
lua.execute('AuctionHouseUtil={}')
load('Shared-Blizzard_AuctionHouseUtil.lua','function AuctionHouseUtil.AggregateSearchResultsByQuantity','function AuctionHouseUtil.AggregateCommoditySearchResultsByMaxPrice')
load('Shared-Blizzard_AuctionHouseUtil.lua','function AuctionHouseUtil.SanitizeAuctionHousePrice','function AuctionHouseUtil.RowDataIsWoWToken')
load('InputBox-InputBoxTemplates.lua','NumericInputSpinnerMixin =','function NumericInputSpinnerMixin:StartIncrement')
lua.execute("""
function mix(obj,t) for k,v in pairs(t) do obj[k]=v end return obj end
function noop() end
function Clamp(n,a,b) return math.min(math.max(n,a),b) end
function GetMoney() return 100000 end
function forbidden() error('Unexpected transaction') end
AuctionHouseFrameMixin={Event={CommoditiesQuantitySelectionChanged='quantity'}}
AuctionHouseBackgroundMixin={OnLoad=noop}
local prices={{unitPrice=35,quantity=3,numOwnerItems=1},{unitPrice=40,quantity=25,numOwnerItems=0}}
C_AuctionHouse={SupportsCopperValues=function() return true end,MakeItemKey=function(id) return id end,
 HasSearchResults=function() return true end,GetNumCommoditySearchResults=function() return #prices end,
 GetCommoditySearchResultInfo=function(_,i) return prices[i] end,
 StartCommoditiesPurchase=forbidden,ConfirmCommoditiesPurchase=forbidden,PostCommodity=forbidden}
function qty(text)
 local box=native(text);box.numeric=true;box.limit=8
 function box:GetNumber() return tonumber(self.text) or 0 end
 function box:SetNumber(n) self:SetText(tostring(n));if self.OnTextChanged then self:OnTextChanged(false) end end
 box.scripts.OnEnterPressed=forbidden
 return box
end
function money()
 return {SetAmount=function(self,n) self.amount=n end,GetAmount=function(self) return self.amount end}
end
b=mix(qty('1'),AuctionHouseQuantityInputBoxMixin)
local control=mix({InputBox=b,MaxButton={Hide=noop}},AuctionHouseAlignedQuantityInputFrameMixin)
events=0;item=5631;sentBefore=#sent
display=mix({QuantityInput=control,resultsLoaded=true,
 ItemDisplay={NineSlice={Hide=noop},SetAuctionHouseFrame=noop,GetItemID=function() return item end},
 UnitPrice=money(),TotalPrice=money(),BuyButton={SetDisableTooltip=noop,Click=forbidden},
 GetAuctionHouseFrame=function() return AuctionHouseFrame end},AuctionHouseCommoditiesBuyDisplayMixin)
AuctionHouseFrame={CommoditiesBuyFrame={BuyDisplay=display},TriggerEvent=function(_,event,n)
 assert(event=='quantity');events=events+1;display:OnQuantitySelectionChanged(n) end}
display:OnLoad()
P:SetText('old chat draft');P:RememberVoiceChannel('WHISPER','Friend-Realm')
b:SetFocus();P:Open();assert(P.open and P.model.numeric and P.channel:GetText()=='Buy quantity')
P:Act('select');assert(P:GetText()=='5' and b.text=='1')
P:Act('suggest');assert(P:GetText()=='6');P:Act('channel');assert(P:GetText()=='5')
P:Act('close');assert(b.text=='1' and P:GetText()=='old chat draft' and events==0)
b:SetFocus();P:Open();P:Act('select');P.applySearchButton.scripts.OnClick()
assert(b.text=='5' and events==1 and display.TotalPrice.amount==190 and not P.open)
assert(P:GetText()=='old chat draft' and P:VoiceDestination()=='/w Friend-Realm')
b:SetFocus();P:Open();P:Act('select');P:Act('right');P:Act('select');assert(P:GetText()=='56')
P:Act('delete');assert(P:GetText()=='5');P:Act('space');assert(P:GetText()=='')
P:Act('select');item=123;P:ApplySearchField();assert(not P.open and events==1);item=5631
""")
def dictate(words,ok):
    lua.execute("probe()")
    stage(words)
    lua.execute("P:CommitDirectVoice()")
    assert ('ISSUED' in lua.eval('P.pttBox:GetText()'))==ok,words
    lua.execute("P:PTTReleaseFocus()")
dictate('Twenty-five.',True)
lua.execute("assert(b.text=='25' and events==2 and display.TotalPrice.amount==990)")
for words in ('zero','1.5','five or six','-4','thirty','1,2','buy five','one hundred two three','one two','5 gold','5/6'):
    dictate(words,False)
lua.execute("assert(b.text=='25' and events==2);probe()")
stage('five')
lua.execute("item=5;P:CommitDirectVoice();P:PTTReleaseFocus();assert(events==2 and b.text=='25');item=5631;display.resultsLoaded=false")
dictate('five',False)
lua.execute("""
assert(events==2 and b.text=='25');display.resultsLoaded=true
assert(P:ParseWholeNumber('one thousand two hundred and thirty-four')=='1234')
assert(P:ParseWholeNumber('1,234.')=='1234')
assert(P:ParseWholeNumber('set quantity to twelve')=='12')
local sell={QuantityInput=display.QuantityInput,GetItem=function() return item end,GetMaxQuantity=function() return 9 end}
AuctionHouseFrame={CommoditiesSellFrame=sell}
b:SetInputChangedCallback(function() events=events+1 end)
b:SetNumber(1)
""")
dictate('10',False)
dictate('six',True)
lua.execute("""
assert(b.text=='6' and events==3)
b=mix(qty('1'),NumericInputSpinnerMixin);b.min=1;b.max=35
b:SetOnValueChangedCallback(function(_,n) spinnerValue=n end)
""")
dictate('twelve',True)
dictate('thirty six',False)
lua.execute("""
assert(b.text=='12' and spinnerValue==12)
b=native('19');b.numeric=true;b.limit=2
""")
dictate('7.',True)
dictate('100',False)
lua.execute("""
assert(b.text=='7')
for _,flag in ipairs({'protected','password','disabled'}) do
 b[flag]=true;b:SetFocus();P:Open();assert(not P.open);b[flag]=false
end
b:SetFocus();combat=true;P:Open();assert(not P.open);combat=false
b:SetFocus();P:Open();b.text='10';P:ApplySearchField();assert(not P.open and b.text=='10')
assert(P:GetText()=='old chat draft' and #deliveries==0 and #sent==sentBefore)
P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
local state={buttons={true,false}}
C_GamePad={GetActiveDeviceID=function() return 1 end,
 GetDeviceMappedState=function() return state end,
 ButtonBindingToIndex=function(k) if k=='PADLTRIGGER' then return 0 elseif k=='PADBACK' then return 1 end end}
b:SetFocus();P:PollOpeningChord(.04);state.buttons[2]=true;P:PollOpeningChord(.04)
assert(P.open and P.model.numeric and not P.sendButton:IsShown())
assert(bindings.PADFORWARD.name=='PadChatApplySearch')
P:PrepareVoiceProbe()
assert(P.voiceProbeMarker:find('%%2Fsearch') and P.voiceProbeMarker:find(';Number'))
P:ReadVoiceStatus('PCVS1;'..P.voiceProbeToken..';ready;0;')
P:PreparePTT()
""")
token,route,_=lua.eval('P.pttBox:GetText()').removeprefix('CKPTT_READY3:').split(';')
assert route.startswith('/search ')
checksum=zlib.adler32((route+'\nforty two').encode())
lua.execute("P:ReceiveDirectVoice(...);P:PTTReleaseFocus();P:CommitDirectVoice()",f"PCVD1;1;{token};{route};forty%20two;{checksum}")
lua.execute("""
assert(b.text=='42' and not P.open and P.pttBox:GetText():find('ISSUED'))
P:PTTReleaseFocus()
assert(P:GetText()=='old chat draft' and #deliveries==0 and #sent==sentBefore)
""")
print('PASS keypad, number dictation, verified AH prices, stock, changed items, sell limits, native spinner and draft isolation.')
