"""Controller entry and character-only clearing. No game, voice device or network."""
from pathlib import Path
src=Path(__file__).with_name('test-market-spelling.py')
g={'__file__':str(src)}
exec(src.read_text().split('\ncases={')[0],g)
setup=g['setup']+"""
local function tick()
 clock=clock+.05
 o.scripts.OnUpdate(o,.05)
end
local function waitForBuy()
 for i=1,36 do tick() end
end
local function enter()
 visit('CLOSED');clock=clock+2
 visit('SHOW')
 assert(not P.open)
end
local function clearReview()
 hit('PADDUP');hit('PADDRIGHT');hit('PADDRIGHT');assert(P.topKey=='clearList')
 hit('PAD1');assert(P.tool.auction=='ahClear' and P.tool.index==1)
end
"""
localOpen="""
local function openBuy()
 enter();waitForBuy();assert(not P.open)
 PadChat_Toggle();assert(P.tool and P.tool.auctionWheel)
 spoke(0,1,'Market');assert(P.open and P.searchField.market and not P.tool)
end
"""
setup+=localOpen
cases={
 'mixed mouse and pad':"""P.privateBuy=true;enter();focus=b
 PadChat_Toggle();assert(P.searchField.market and focus==b and not P.tool)
 P:SetText('silver ore');edge('PADFORWARD','Down')
 local target=P.frame
 function GetMouseFoci()return {target} end
 event('GLOBAL_MOUSE_DOWN','LeftButton');edge('PADFORWARD','Up');tick()
 assert(#queries==0 and P.open and P.browseKeys)
 target={GetParent=function()return a end}
 edge('PAD2','Down');event('GLOBAL_MOUSE_DOWN','LeftButton')
 edge('PAD2','Up');assert(P.open);tick()
 assert(not P.open and not P.browseKeys and focus==b and b.text=='ore')
 assert(P.interruptedSearch and P.interruptedSearch.text=='silver ore')
 event('GLOBAL_MOUSE_UP','LeftButton');event('GAME_PAD_ACTIVE_CHANGED',true)
 PadChat_Toggle();assert(P.searchField.market and P:GetText()=='silver ore')
 hit('PAD2');assert(not P.open)""",
 'private search after recorded block':"""P.db.controllerBlockSeen=true;P.db.handoffFlags='currentCoreBindingActive=self'
 event('ADDON_LOADED','PadChat');assert(P.privateBuy)
 enter();PadChat_Toggle();assert(P.tool and P.tool.auctionWheel)
 spoke(0,1,'Market');assert(P.searchField.market)
 P:SetText('silver ore');assert(not P.model.showMarket)
 P:ToggleMarket();P:ApplySearchField()
 assert(P.searchField.market and P:GetText()=='silver ore' and #queries==0)
 hit('PAD2');assert(P.tool.auctionWheel and P:GetText()=='silver ore');hit('PAD2');assert(not P.open)""",
 'stale handoff':"""openBuy();function GetMouseFoci()return {a} end
 event('GLOBAL_MOUSE_DOWN','LeftButton');P:Close();P:OpenMarketSearch(b)
 tick();assert(P.open and P.searchField.market and P.browseKeys)""",
 'trade interrupts search':"""openBuy();P:SetText('steel sword')
 edge('PADFORWARD','Down')
 o.scripts.OnEvent(o,'TRADE_SHOW');assert(not P.open and not P.browseKeys and P:GetText()=='old draft')
 o.scripts.OnEvent(o,'TRADE_CLOSED');edge('PADFORWARD','Up')
 PadChat_Toggle();assert(P.open and P.searchField.market and not P.tool and P:GetText()=='steel sword')
 P:Close();P:OpenMarketSearch(b);assert(P:GetText()=='ore')""",
 'popup interrupts search':"""openBuy();P:SetText('steel sword')
 StaticPopup1={IsVisible=function() return true end};tick();assert(not P.open)
 StaticPopup1=nil;PadChat_Toggle();assert(P.searchField.market and P:GetText()=='steel sword')""",
 'new visit discards search':"""openBuy();P:SetText('steel sword')
 o.scripts.OnEvent(o,'TRADE_SHOW');o.scripts.OnEvent(o,'TRADE_CLOSED')
 openBuy();assert(P:GetText()=='ore' and not P.interruptedSearch)""",
 'changed field discards search':"""openBuy();P:SetText('steel sword')
 o.scripts.OnEvent(o,'TRADE_SHOW');o.scripts.OnEvent(o,'TRADE_CLOSED')
 b.text='manual';P:OpenMarketSearch(b);assert(P:GetText()=='manual' and not P.interruptedSearch);b.text='ore'""",
 'expired search':"""openBuy();P:SetText('steel sword')
 o.scripts.OnEvent(o,'TRADE_SHOW');o.scripts.OnEvent(o,'TRADE_CLOSED')
 clock=clock+121;P:OpenMarketSearch(b);assert(P:GetText()=='ore' and not P.interruptedSearch)""",
 'dictate then wheel':"""openBuy();wire('Sungrass.');P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(P:GetText()=='Sungrass' and P.searchField.market and not P.tool)
 hit('PAD1');assert(P.tool.auctionWheel);spoke(-1,-1,'Recipes');assert(P.tool.book)""",
 'dictate then search':"""openBuy();wire('Sungrass.');P:CommitDirectVoice();P:PTTReleaseFocus()
 assert(#queries==0 and P:GetText()=='Sungrass')
 hit('PADFORWARD');assert(#queries==1 and queries[1]=='Sungrass' and P.tool.auction=='ahResults')""",
 'preserve draft':"""openBuy();wire('Sungrass.');visit('CLOSED');P:CommitDirectVoice()
 assert(not P.open and P:GetText()=='old draft')""",
 'entry':"""enter();waitForBuy();waitForBuy()
 assert(not P.open and not P.browseKeys and not P.searchField and P:GetText()=='old draft')
 widgets.PadChatToggle.scripts.OnClick()
 assert(P.open and P.browseKeys and P.tool.auctionWheel and not P.keyboardBindingsActive)
 spoke(0,1,'Market');assert(P.searchField.market and not P.tool)
 hit('PAD1');assert(P.tool.auctionWheel)
 hit('PAD2');assert(P.open and not P.tool);hit('PAD2');assert(P.tool.auctionWheel);hit('PAD2');waitForBuy()
 assert(not P.open and P:GetText()=='old draft')
 enter();waitForBuy();assert(not P.open)
 visit('SHOW');waitForBuy();assert(not P.open)
 PadChat_Toggle();assert(P.tool.auctionWheel);visit('CLOSED');assert(not P.open)""",
 'focus':"""enter();focus=b;waitForBuy();assert(not P.open and focus==b)
 PadChat_Toggle();assert(P.open and not P.tool and P.searchField.box==b and focus==b)""",
 'controller':"""enter()
 local pad={buttons={false,false}}
 P.db.bindings.button='PADBACK';P.db.bindings.modifier='PADLTRIGGER'
 C_GamePad={GetActiveDeviceID=function()return 1 end,GetDeviceMappedState=function()return pad end,
 ButtonBindingToIndex=function(k)return ({PADLTRIGGER=0,PADBACK=1})[k] end}
 waitForBuy();assert(not P.open)
 pad.buttons[1]=true;P:PollOpeningChord(.05);assert(not P.open)
 pad.buttons[2]=true;P:PollOpeningChord(.05)
 assert(P.open and P.browseKeys and P.tool.auctionWheel)
 pad.buttons={false,false};P:PollOpeningChord(.05)
 assert(P.tool.auctionWheel and P.db.bindings.modifier=='PADLTRIGGER')""",
 'custom chord':"""enter()
 local pad={buttons={false,false}}
 P.db.bindings.button='PAD3';P.db.bindings.modifier='PADRTRIGGER'
 C_GamePad={GetActiveDeviceID=function()return 1 end,GetDeviceMappedState=function()return pad end,
 ButtonBindingToIndex=function(k)return ({PADRTRIGGER=0,PAD3=1})[k] end}
 waitForBuy();P:PollOpeningChord(.05)
 pad.buttons[2]=true;P:PollOpeningChord(.05);assert(not P.open)
 pad.buttons[2]=false;P:PollOpeningChord(.05)
 pad.buttons[1]=true;P:PollOpeningChord(.05)
 pad.buttons[2]=true;P:PollOpeningChord(.05)
 assert(P.tool.auctionWheel and P.browseKeys and P.db.bindings.button=='PAD3')""",
 'manual search gesture':"""enter();focus=b;function GetMouseFoci()return {b} end
 event('GLOBAL_MOUSE_DOWN','LeftButton');event('GLOBAL_MOUSE_UP','LeftButton')
 waitForBuy();assert(not P.open and focus==b and not P:AuctionSearchOnClick())""",
 'blocked':"""enter();P.auctionPaused=true;waitForBuy();assert(not P.open)""",
 'timeout':"""enter();a.BrowseResultsFrame=nil;waitForBuy();a.BrowseResultsFrame={IsVisible=visible};tick();assert(not P.open)""",
 'tab changed':"""enter();tick();a.displayMode=999;tick();a.displayMode=AuctionHouseFrameDisplayMode.Buy;waitForBuy();assert(not P.open)""",
 'early click':"""enter();event('GLOBAL_MOUSE_DOWN','LeftButton');waitForBuy();assert(not P.open)""",
 'manual':"""P.db.autoSearchOff=true;enter();waitForBuy();assert(not P.open)""",
 'on click':"""P.db.marketOnClick=true;enter();waitForBuy();assert(not P.open)""",
 'modal':"""enter();tick();a.BuyDialog={IsVisible=visible};tick();a.BuyDialog=nil;waitForBuy();assert(not P.open)""",
 'other edit':"""enter();focus=native('');tick();focus=nil;waitForBuy();assert(not P.open)""",
 'exit':"""enter();tick();visit('CLOSED');waitForBuy();assert(not P.open)""",
 'voice pending':"""enter();P.voiceProbeToken='test';tick();P.voiceProbeToken=nil;waitForBuy();assert(not P.open)""",
 'keep':"""planSix();local p=P.tool.prefs;clearReview();hit('PAD1')
 assert(P.tool.auction=='ahList' and P.tool.planCount==1 and next(p.plan))
 clearReview();hit('PADDDOWN');hit('PADFORWARD');assert(P.tool.auction=='ahClear')
 hit('PAD2');assert(P.tool.planCount==1 and next(p.plan))""",
 'clear':"""planSix();local p=P.tool.prefs;local saved=p.pins
 p.plan[99999999]=3;P.ordered={[2]={confirmed=true,qty=4}}
 local other={plan={[5]=6}};P.db.materialPrefs.other=other
 P:ReviewShoppingList(false);assert(P.tool.auction=='ahList' and p.plan[99999999]==3)
 clearReview();assert(P.preview.text:find('2 planned recipes'))
 hit('PADDDOWN');hit('PAD1')
 assert(not next(p.plan) and p.pins==saved and other.plan[5]==6 and P.ordered[2].qty==4)
 assert(P.tool.planCount==0 and not P.toolHeader.shopping[3]:IsShown() and P.tool.items[1].label=='Add a recipe')
 hit('PAD1');assert(P.tool.book)""",
 'plan changed':"""planSix();local p=P.tool.prefs;clearReview();p.plan[99999999]=4
 hit('PADDDOWN');hit('PAD1');assert(p.plan[99999999]==4 and P.tool.auction=='ahList')""",
 'close while held':"""planSix();local p=P.tool.prefs;clearReview();hit('PADDDOWN')
 edge('PAD1','Down');visit('CLOSED');edge('PAD1','Up');assert(not P.open and next(p.plan))""",
 'mouse clear':"""planSix();local t=P.toolHeader.shopping;local btn=t[3]
 assert(btn.point[2]+btn.w<P.toolHeader.middle.point[2])
 btn.scripts.OnMouseDown(btn,'LeftButton');btn.scripts.OnClick(btn,'LeftButton');assert(P.tool.auction=='ahClear')
 local c=P.toolButtons[2];c.scripts.OnClick(c,'LeftButton');assert(P.tool.auction=='ahClear')
 c.scripts.OnMouseDown(c,'LeftButton');c.scripts.OnClick(c,'LeftButton');assert(P.tool.planCount==0)""",
}
for name,case in cases.items():
 script=g['g']['env']['g']['g']['env']['prefix']+setup+case+'\nassert(#queries=='+('1' if name=='dictate then search' else '0')+' and not selected and buys==0 and quotes==0 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print("Failed",name)
  raise
print("PASS",len(cases),"entry and shopping reset scenarios")
