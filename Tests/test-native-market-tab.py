from pathlib import Path
src=Path(__file__).with_name('test-forever-navigation.py')
exec(compile(src.read_text().split("stage('cases')")[0],str(src),'exec'))
lua.execute("""
AuctionHouseFrameDisplayMode={Buy={}}
AH.displayMode=AuctionHouseFrameDisplayMode.Buy
Enum=Enum or {};Enum.AuctionHouseSortOrder={Price=7}
AH.Tabs={}
for i=1,3 do AH.Tabs[i]=frame({},AH,70*i,200,'Button') end
WaylaidHelperAHTab=frame({},AH,280,200,'Button')
local lib={internalState={Tabs={}}}
for i=1,5 do lib.internalState.Tabs[i]=frame({},AH,280+70*i,200,'Button') end
for _,b in ipairs(AH.children)do function b:GetRight()return self.x+10 end end
LibStub=function(name,optional) assert(name=='LibAHTab-1-0');return lib end
function UIParent:GetEffectiveScale()return 1 end
function UIParent:GetWidth()return 1200 end
for _,b in ipairs(AH.children) do
 function b:GetTop()return 200 end
 function b:GetEffectiveScale()return 1 end
end
local count=#AH.children
local create=CreateFrame
function CreateFrame(k,n,p,t)
 assert(p~=AH and t~='AuctionHouseFrameDisplayModeTabTemplate')
 return create(k,n,p,t)
end
visitAuction('SHOW');mgr:FrameShown(AH)
P:UpdateMarketTab()
local tab=P.marketTab
assert(tab:IsShown() and tab.point[2]==UIParent and tab.x==643 and #AH.children==count and #AH.Tabs==3)
assert(not tab.matched and tab.tabWidth==94 and tab.tabHeight==31)
AH.SellTab=AH.Tabs[2]
function AH.SellTab:GetHeight()return 36 end
function AH.SellTab:GetEffectiveScale()return 1.25 end
for i,key in ipairs({'Left','Middle','Right'}) do
 AH.SellTab[key]={GetAtlas=function()return key end}
 tab.slices[i].SetAtlas=function(self,name)self.atlas=name end
end
P:UpdateMarketTab()
assert(tab.matched and tab.tabHeight==45 and tab.tabWidth==118 and tab.slices[2].atlas=='Middle')
assert(tab.slices[1]:IsShown() and not tab.trim[1]:IsShown() and #AH.Tabs==3)
AH.SellTab.Middle=nil
function AH.SellTab:GetEffectiveScale()return 1 end
P:UpdateMarketTab()
assert(not tab.matched and tab.tabHeight==36 and not tab.slices[1]:IsShown() and tab.trim[1]:IsShown())
click(AH.Tabs[1])
for i=2,9 do tapNative('PADDRIGHT');assert(nav.currentButton.x==70*i) end
assert(nav.currentButton==lib.internalState.Tabs[5])
tapNative('PADDLEFT');assert(nav.currentButton==lib.internalState.Tabs[4])
tab.scripts.OnClick()
assert(P.open and not P.tool and P.searchField.market and P.model.rows[1][1].action=='ahWheel')
local input=P.browseInput
input.scripts.OnGamePadButtonDown(input,'PAD1')
input.scripts.OnGamePadButtonUp(input,'PAD1')
assert(P.open and P.tool.auctionWheel and P.tool.items[1].label=='Market')
input.scripts.OnGamePadButtonDown(input,'PAD2')
input.scripts.OnGamePadButtonUp(input,'PAD2')
assert(P.open and P.searchField.market and not P.tool and P.model.rows[1][1].action=='ahWheel')
input.scripts.OnGamePadButtonDown(input,'PAD2')
input.scripts.OnGamePadButtonUp(input,'PAD2')
assert(not P.open)
visitAuction('CLOSED');assert(not tab:IsShown() and #AH.children==count)
verifyNoDelivery()
print('PASS isolated tab geometry, unchanged native navigation, entry and exit')
""")
