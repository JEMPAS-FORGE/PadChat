visitAuction('SHOW');mgr:FrameShown(AH)
assert(nav.currentButton==Search)
tapNative('PADDDOWN');assert(nav.currentButton==diag)
click(Search);assert(nav.currentButton==Search)
mgr:FrameShown(bags);mgr:FrameShown(prof)
tapNative('PADLTRIGGER');assert(nav.currentButton==Search)
tapNative('PADRTRIGGER');assert(nav.currentButton==recipe)
tapNative('PADRTRIGGER');assert(nav.currentButton==bag)
click(nil);assert(not mgr.isUIFocused and stack.currentCoreBindingActive)
click(Search);assert(nav.currentButton==Search and mgr.focusedFrame==AH)
mgr:FrameHidden(bags);mgr:FrameHidden(prof);mgr:FrameHidden(AH);visitAuction('CLOSED')
assert(stack.currentCoreBindingActive and not nav.bindingActive)
print('PASS native off-axis selection and panel order',targetCalls)
visitAuction('SHOW');mgr:FrameShown(AH);mgr:FrameShown(prof)
assert(nav.currentButton==recipe and mgr.focusedFrame==prof)
focus=nil;PadChat_Toggle()
assert(not P.open and P:GetText()=='old draft')
click(Search);PadChat_Toggle()
assert(P.open and P.browseKeys)
P:SetText('stale')
local s=P.browseInput
local function press(k)s.scripts.OnGamePadButtonDown(s,k)end
local function release(k)s.scripts.OnGamePadButtonUp(s,k)end
press('PADFORWARD')
click(recipe);assert(mgr.focusedFrame==prof)
release('PADFORWARD')
assert(Search.text=='' and not P.open and not P.browseKeys)
click(Search)
local cross=false
function IsKeyDown(key)return key=='PAD1' and cross end
tick();cross=true;tick();nativeClick();click(recipe);cross=false;tick()
assert(not P.open and focus==Search)
PadChat_Toggle();assert(not P.open and focus==Search)
focus=nil;click(Search);tick();cross=true;tick();nativeClick();click(diag);cross=false;tick()
assert(not P.open)
focus=nil;click(Search);Search.blockSmartNavClick=true
tick();cross=true;tick();tapNative('PAD1');cross=false;tick()
assert(not focus and not P.open,'ignored native click block')
Search.blockSmartNavClick=nil
nav.visible=false
tick();cross=true;tick();cross=false;tick()
assert(not P.open,'activated a hidden arrow')
nav.visible=true
print('PASS no stale shortcut, Apply or Cross, hidden or blocked button')
focus=nil;click(recipeBox);PadChat_Toggle()
assert(P.searchField and P.searchField.box==recipeBox and P.searchField.panel==prof)
P:SetText('potion');press('PADFORWARD');release('PADFORWARD')
assert(recipeBox.text=='potion' and Search.text=='' and not P.open)
mgr:FrameShown(bags);click(bagBox);PadChat_Toggle()
assert(P.searchField and P.searchField.box==bagBox and P.searchField.panel==bags)
P:Close();mgr:FrameHidden(bags)
click(Search);diag.hidden=true;tapNative('PADDDOWN')
assert(nav.currentButton==straight);diag.hidden=false
focus=nil;click(Search);PadChat_Toggle();assert(P.open)
P:SetText('stale');press('PADFORWARD');mgr:HandlePopupShown(popup)
assert(mgr.focusedFrame==popup)
release('PADFORWARD');assert(Search.text=='' and not P.open)
mgr:HandlePopupHide(popup);assert(mgr.focusedFrame==AH)
print('PASS recipe and bag search, hidden neighbor and popup recovery')
click(Search);PadChat_Toggle();P:SetText('stale')
local close=P.Close
P.Close=function(self)close(self);click(recipe)end
P:ApplySearchField();P.Close=close
assert(Search.text=='' and not P.open and mgr.focusedFrame==prof)
click(Search);PadChat_Toggle();P:SetText('stale');press('PADFORWARD')
click(nil);release('PADFORWARD')
assert(Search.text=='' and not P.open and not mgr.isUIFocused)
click(Search);PadChat_Toggle();P:SetText('stale')
local parent=Search.GetParent;Search.GetParent=function()error('unavailable')end
P:ApplySearchField();Search.GetParent=parent
assert(Search.text=='' and not P.open)
P.db.marketOnClick=true
-- A physical click may reach the game before the panel manager switches.
click(recipe);focus=nil
function GetMouseFoci()return {Search}end
event('GLOBAL_MOUSE_DOWN','LeftButton');click(Search);Search:MouseDown();event('GLOBAL_MOUSE_UP','LeftButton');tick()
assert(P.open and P.searchField.box==Search and P.searchField.panel==AH)
press('PADFORWARD');tapNative('PADRTRIGGER');assert(mgr.focusedFrame==prof)
release('PADFORWARD');assert(not P.open and Search.text=='' and focus==Search)
nativeBlur();click(Search);tick()
press('PADFORWARD');assert(not P.open)
mgr:FrameHidden(prof);mgr:FrameHidden(AH);visitAuction('CLOSED')
assert(stack.currentCoreBindingActive and not nav.bindingActive)
print('PASS transfer during close, loss of focus and inaccessible owner')
local calls=targetCalls
for i=1,50 do
 P.db.marketOnClick=i%2==0
 visitAuction('SHOW');mgr:FrameShown(AH)
 for _=1,50 do tick() end
 assert(not P.open and not P.browseKeys)
 nativeBlur();AuctionHouseSearchBoxMixin.Reset(Search)
 assert(Search.Instructions.visible and not Search.clearButton.visible)
 click(Search)
 tick();cross=true;tick();nativeClick();cross=false;tick()
 if not P.db.marketOnClick then assert(not P.open);PadChat_Toggle() end
 assert(P.open and P.searchField.box==Search and P.browseKeys and focus==Search)
 P:SetText('ore '..i);press('PADFORWARD');release('PADFORWARD')
 assert(Search.text=='ore '..i and not P.open and not P.browseKeys and P:GetText()=='old draft')
 assert(not Search.Instructions.visible and Search.clearButton.visible and AuctionHouseSearchBoxMixin.GetSearchString(Search)=='ore '..i)
 nativeBlur();mgr:FrameHidden(AH);visitAuction('CLOSED')
 assert(stack.currentCoreBindingActive and not nav.bindingActive and not mgr.isUIFocused)
end
assert(targetCalls-calls==100 and keyboardWrites==0)
verifyNoDelivery()
print('PASS 50 successful transfers, 100 targeting callbacks, no transactions or chat')
-- Deliberately inject one notification inside the native listener to
-- verify diagnostic ordering. This is not an emulation of WoW taint.
P.db.firstBlocks={};P.db.detailDisabled=nil
local previous=SetPreferredGamepadInteractTarget
function SetPreferredGamepadInteractTarget(target)
 previous(target)
 event('ADDON_ACTION_BLOCKED','PadChat','SetPreferredGamepadInteractTarget()')
end
visitAuction('SHOW');mgr:FrameShown(AH)
local first=P.db.firstBlocks[1]
assert(first and first.panel:match('/on/off$') and first.build=='0.2.4-beta.6')
print('PASS injected first-block state',first.panel)
verifyNoDelivery()
