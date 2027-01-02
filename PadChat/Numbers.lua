local _,P=...
-- Only whole numbers. Never extract a number from a price, range or sentence.
local small,tens={},{}
for i,w in ipairs({'one','two','three','four','five','six','seven','eight','nine','ten',
 'eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'}) do small[w]=i end
for i,w in ipairs({'twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety'}) do tens[w]=(i+1)*10 end
local function group(words,i,last)
 local value=0
 if words[i+1]=='hundred' and i+1<=last then
  local n=small[words[i]]
  if not n or n>9 then return end
  value=n*100;i=i+2
  if i>last then return value end
  if words[i]=='and' then i=i+1 end
 end
 if i==last then
  local n=small[words[i]] or tens[words[i]]
  if n then return value+n end
 elseif i+1==last then
  local t,u=tens[words[i]],small[words[last]]
  if t and u and u<10 then return value+t+u end
 end
end
function P:ParseWholeNumber(words)
 if type(words)~='string' or #words>120 then return end
 local s=words:lower():match('^%s*(.-)%s*$'):gsub('[%.!?]$',''):gsub('%s+',' ')
 s=s:gsub('^set quantity to ',''):gsub('^quantity ','')
 if s=='zero' then return '0' end
 if s:match('^%d%d?%d?,%d%d%d$') or s:match('^%d%d?%d?,%d%d%d,%d%d%d$') then s=s:gsub(',','') end
 if s:match('^%d+$') then
  if #s<=9 then return tostring(tonumber(s)) end
  return
 end
 s=s:gsub('(%a)%-(%a)','%1 %2')
 if s:find('[^a-z ]') then return end
 local tokens,scale={},nil
 for w in s:gmatch('%a+') do
  tokens[#tokens+1]=w
  if w=='thousand' then
   if scale then return end
   scale=#tokens
  end
 end
 local n
 if scale then
  local high=group(tokens,1,scale-1)
  if not high then return end
  local start=scale+1
  if tokens[start]=='and' then start=start+1 end
  local low=scale==#tokens and 0 or group(tokens,start,#tokens)
  if low then n=high*1000+low end
 else n=group(tokens,1,#tokens) end
 if n then return tostring(n) end
end

local function secret(value) return issecretvalue and issecretvalue(value) end
-- A modal can own the controls before the gamepad cursor moves away.
-- Check again on each button edge, repeat and delayed voice commit.
local function visible(frame)
 if not frame then return false end
 if frame.IsForbidden and frame:IsForbidden() then return true end
 if frame.IsVisible then return frame:IsVisible() end
 return frame.IsShown and frame:IsShown()
end
-- The gold confirmation may outlive TradeFrame. Read only public visibility.
-- Some clients keep the secure frame forbidden even when it is hidden.
function P:TransferVisible()
 local f=SecureTransferDialog
 if secret(f) or not f or f.IsForbidden and f:IsForbidden() then return false end
 local ok,shown=pcall(f.IsVisible or f.IsShown,f)
 return ok and not secret(shown) and shown==true
end
-- Forever treats a player context menu as a separate controller surface.
-- These callbacks only track lifetime. Release our controls on the next
-- update, outside Blizzard's synchronous menu and binding transitions.
local menus=setmetatable({},{__mode='k'})
if EventRegistry and EventRegistry.RegisterCallback then
 local function forget(_,menu)
  if not secret(menu) and menu then menus[menu]=nil end
 end
 EventRegistry:RegisterCallback('MenuProxy.OnClose',forget,menus)
 EventRegistry:RegisterCallback('MenuProxy.OnHide',forget,menus)
 EventRegistry:RegisterCallback('MenuProxy.OnShow',function(_,menu)
  if not secret(menu) and menu then menus[menu]=true end
 end,menus)
end
local function focusedMenu()
 local manager=GamepadMode and GamepadMode.FrameControlsManager
 local f=manager and manager.isUIFocused and manager.focusedFrame
 if not secret(f) and f and Menu and Menu.IsMenuProxy and Menu.IsMenuProxy(f) then
  if not (f.IsVisible or f.IsShown) or visible(f) then return true end
 end
 local list=DropDownList1
 if not secret(list) and list and not (list.IsForbidden and list:IsForbidden()) then return visible(list) end
end
-- Never change Blizzard's menu scripts or ask its controller manager to
-- change focus. Read public visibility, including the full-screen map.
local function publicVisible(frame)
 if frame.IsForbidden and frame:IsForbidden() then return false end
 return visible(frame)
end
local function nativeVisible(frame)
 if secret(frame) or not frame then return false end
 local ok,shown=pcall(publicVisible,frame)
 return ok and not secret(shown) and shown==true
end
-- Forever updates the input stack, notifies listeners and only then writes
-- currentCoreBindingActive. Never take input in the middle of that sequence.
-- A settled UI group is a valid destination, just like a settled HUD.
local function stable()
 local manager=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 if not manager then return true end
 local core,stack,override=manager.currentCoreBindingActive,manager.bindingSetStack,manager.assumeCoreBindingsUsable
 if secret(core) or secret(stack) or secret(override) then return false end
 if core==nil or type(stack)~='table' then return true end
 if override then return core==true end
 for i=1,32 do
  local entry=stack[i]
  if secret(entry) then return false end
  if not entry then return core==true end
  if type(entry)~='table' then return false end
  local treated=entry.treatBindsAsCore
  if secret(treated) then return false end
  if not treated then return core==false end
 end
 return false
end
function P:ControllerInputStable()
 local ok,result=pcall(stable)
 return ok and result==true
end
function P:NativeMenuOpen()
 if nativeVisible(GameMenuFrame) or nativeVisible(WorldMapFrame) then return true end
 if next(menus) then return true end
 if not DropDownList1 and not (GamepadMode and GamepadMode.FrameControlsManager and Menu and Menu.IsMenuProxy) then return false end
 local ok,shown=pcall(focusedMenu)
 return ok and not secret(shown) and shown==true
end
local function obscured(inTradePanel)
 if P:NativeMenuOpen() then return true end
 if P:TransferVisible() or not inTradePanel and P.TradeActive and P:TradeActive() then return true end
 local ah=AuctionHouseFrame
 if P.auctionOpen and AuctionatorDialog1 then
  for i=1,32 do
   local dialog=_G['AuctionatorDialog'..i]
   if not dialog then break end
   if visible(dialog) or i==32 then return true end
  end
 end
 if ah and (visible(ah.BuyDialog) or visible(ah.DialogOverlay)) then return true end
 for i=1,(STATICPOPUP_NUMDIALOGS or 4) do
  if visible(_G['StaticPopup'..i]) then return true end
 end
 local popups=GamepadMode and GamepadMode.PopupHandler
 return popups and popups.visiblePopups and #popups.visiblePopups>0
end
function P:StudioModal() return not not obscured() end
-- After a verified native interaction block, leave passive auction navigation
-- entirely to the game. Explicit keyboard and voice requests still validate
-- their targets. Do not change the player's saved bindings or other panels.
function P:ManualAuctionInput()
 if self:AuctionReturning() then return true end
 local d=self.db
 if not self.nativeIsolation and (not d or (d.lastBlockedContext~='auction exit' and d.lastBlockedContext~='auction open')
  or (d.lastBlockedAction~='SetPreferredGamepadInteractTarget()' and d.lastBlockedAction~='SetPreferredGamepadInteractTarget')) then return false end
 return self.auctionOpen or visible(AuctionHouseFrame)
  or self.auctionClosedAt and GetTime()-self.auctionClosedAt<.25 or false
end
-- The native Buy page changes the controller binding stack when its quantity
-- box gains or loses focus. A mouse click does not turn controller mode off.
-- Controller mode can change during a mouse click. Once WoW's controller
-- stack has been involved, keep that boundary until the auction closes.
function P:AuctionControllerMode()
 if self.auctionControllerVisit then return true end
 local enabled=InputUtil and InputUtil.IsGamepadUIEnabled
 local active
 if enabled then
  local ok,value=pcall(enabled)
  active=not ok or secret(value) or value~=false
 else
  active=GamepadMode and GamepadMode.FrameControlsManager and true or false
 end
 if active and self.auctionOpen then self.auctionControllerVisit=true end
 return active
end
function P:KeepAuctionLocal()
 return self.nativeIsolation or self.privateBuy or self.db and self.db.controllerBlockSeen or self:AuctionControllerMode()
end
local function quantityBox(frame,box)
 return frame and frame.QuantityInput and frame.QuantityInput.InputBox==box
end
function P:NativeAuctionEditor(box)
 local house=AuctionHouseFrame
 if secret(box) or not box or not house or house.IsForbidden and house:IsForbidden() then return false end
 if not (house.SearchBar and house.SearchBar.SearchBox==box
  or quantityBox(house.CommoditiesBuyFrame and house.CommoditiesBuyFrame.BuyDisplay,box)
  or quantityBox(house.CommoditiesSellFrame,box) or quantityBox(house.ItemSellFrame,box)) then return false end
 return self:KeepAuctionLocal()
end
local closedHouse,houseSession=nil,0
function P:NumberHouseChanged(open)
 if not open then self.auctionControllerVisit=nil else self:AuctionControllerMode() end
 houseSession=houseSession+1
 self.auctionVisit=houseSession
 self.marketSearchActive=nil;self.returnedNumber=nil
 self.interruptedSearch=nil
 -- A delayed phrase belongs to the draft from the previous visit.
 if self.voiceDraft then self.voiceDraft.cancelled=true end
 closedHouse=not open and AuctionHouseFrame or nil
 -- A new visit can reuse the same EditBox with identical text, even in
 -- third-party auction panels. Keep cancelled voice routes until cleanup
 -- so late transcripts cannot be treated as ordinary chat.
 if self.voiceField and not self.voiceField.nativeChat then self.voiceField.cancelled=true end
 if self.searchField then
  self.searchField.cancelled=true
  self:Close()
 end
 self:EndNumberAdjust()
end
local function inspect(box)
 if obscured() then return end
 if not box or secret(box) or (box.IsForbidden and box:IsForbidden()) or not box.IsObjectType
  or not box:IsObjectType('EditBox') or box:IsProtected() or not box:IsVisible() or not box:IsEnabled()
  or box:IsPassword() or not box:IsNumeric() or box.IsMultiLine and box:IsMultiLine()
  or box.GetChatType or box.chatFrame then return end
 local text=box:GetText()
 if secret(text) or type(text)~='string' or not text:match('^%d*$') then return end
 local f={box=box,label='Number',min=0,max=999999999,original=text}
 for _,limit in ipairs({box:GetMaxBytes(),box:GetMaxLetters()}) do
  if limit>0 and limit<10 then f.max=math.min(f.max,10^limit-1) end
 end
 local ah=AuctionHouseFrame
 local buy=ah and ah.CommoditiesBuyFrame and ah.CommoditiesBuyFrame.BuyDisplay
 local function owns(frame) return frame and frame.QuantityInput and frame.QuantityInput.InputBox==box end
 -- Keep direct WoW visits working. After a Market search this visit,
 -- never take over the native Buy field or run its quantity callback.
 if owns(buy) and (P.privateBuy or P.marketSearchActive and P:KeepAuctionLocal()) then return end
 local owner=owns(buy) and buy or ah and (owns(ah.CommoditiesSellFrame) and ah.CommoditiesSellFrame
  or owns(ah.ItemSellFrame) and ah.ItemSellFrame)
 -- While shopping, leave price, deposit and other unrelated inputs to WoW.
 local unit,context,subject,mode
 if not owner and P.MoneyPart then unit,context,subject,mode=P:MoneyPart(box) end
 if unit==false or P.RestrictedField and P:RestrictedField(box) then return end
 -- Only Auctionator's visible sale inputs. Never dispatch Enter or Post.
 -- Keep the rest of a price stable for the duration of a single coin edit.
 local tab=AuctionatorSellingFrame
 local sale=tab and tab.SaleItemFrame
 local price,coin,rest
 if sale and sale.Quantity and sale.Quantity.InputBox~=box then
  for _,key in ipairs({'Price','BidPrice'}) do
   local panel=sale[key]
   local money=panel and panel.MoneyInput
   if money and visible(panel) and visible(money) and not (money.IsProtected and money:IsProtected())
    and not (money.IsForbidden and money:IsForbidden()) then
    for _,part in ipairs({'Gold','Silver','Copper'}) do
     if money[part..'Box']==box then
      if part=='Copper' and money.hideCopper then return end
      price=key;coin=part;rest=sale.Quantity.InputBox:GetText()
      if secret(rest) or type(rest)~='string' or not rest:match('^%d+$') then return end
      for _,other in ipairs({'Gold','Silver','Copper'}) do
       local sibling=money[other..'Box']
       if sibling and sibling~=box and visible(sibling) then
        if sibling.IsForbidden and sibling:IsForbidden() or sibling:IsProtected() then return end
        local n=sibling:GetText()
        if secret(n) or type(n)~='string' or not n:match('^%d*$') then return end
        rest=rest..'/'..other..n
       end
      end
     end
    end
   end
  end
 end
 if sale and sale.Quantity and (sale.Quantity.InputBox==box or coin) then
  if not P.auctionOpen or closedHouse==ah or not visible(ah) or not visible(tab) or not visible(sale)
   or tab.ConfirmDropDown and tab.ConfirmDropDown.commoditiesPurchaseOngoing
   or visible(AuctionHouseMultisellProgressFrame)
   or box.IsSecurityDisableSetText and box:IsSecurityDisableSetText() then return end
  local info=sale.itemInfo
  if secret(info) or type(info)~='table' or secret(info.itemID) or type(info.itemID)~='number'
   or secret(info.location) or not info.location or secret(info.count) or type(info.count)~='number'
   or not C_Item.DoesItemExist(info.location) or C_Item.GetItemID(info.location)~=info.itemID then return end
  local count=C_AuctionHouse.GetAvailablePostCount(info.location)
  if secret(count) or type(count)~='number' or not (count>=1 and info.count>=1) then return end
  f.owner=sale;f.item=info;f.session=houseSession;f.location=info.location;f.saleID=info.itemID
  if coin then
   if price=='BidPrice' and (secret(info.isCommodity) or info.isCommodity~=false) then return end
   f.money=coin;f.otherCoins=rest;f.priceKind=price
   f.label=(price=='Price' and 'Buyout price' or 'Starting bid')..'  /  '..coin
   f.max=math.min(f.max,coin=='Gold' and 9999999 or 99)
  else
   f.label='Selling quantity';f.min=1;f.max=math.floor(math.min(f.max,count,info.count))
   if f.max<1 or not tonumber(text) or tonumber(text)<1 or tonumber(text)>f.max then return end
  end
 elseif owner then
  if closedHouse==ah or ((ah.IsVisible or ah.IsShown) and not visible(ah)) then return end
  f.session=houseSession;f.owner=owner;f.min=1;f.label=owner==buy and 'Buy quantity' or 'Sell quantity'
  f.callback=box:GetInputChangedCallback()
  if type(f.callback)~='function' then return end
  if owner==buy then f.buy=true;f.item=owner:GetItemID()
  else f.item=owner:GetItem();f.max=math.min(f.max,owner:GetMaxQuantity()) end
  if secret(f.item) or not f.item then return end
 elseif unit then
  if secret(subject) or closedHouse==ah and ah and context=='Listing' then return end
  f.money=unit;f.item=subject;f.label=context..' '..unit
  f.mailVisit=context=='Mail' and (P.mailSession or 0) or nil
  if mode then
   f.payment=f.mailVisit and mode or nil;f.label=mode..'  /  '..unit
   if mode=='C.O.D.' and unit=='Gold' and type(MAX_COD_AMOUNT)=='number' then f.max=math.min(f.max,MAX_COD_AMOUNT) end
  end
  f.session=context=='Listing' and houseSession or nil
  f.max=math.min(f.max,unit=='Gold' and 9999999 or 99)
 elseif visible(ah) then return
 elseif box.SetValue and box.GetMinValue and box.GetMaxValue and box.GetValue then
  f.spinner=true
  f.min=math.max(f.min,box:GetMinValue() or 0)
  f.max=math.min(f.max,box:GetMaxValue() or f.max)
 end
 if f.session then
  if not ah or ah.IsForbidden and ah:IsForbidden() or secret(ah.displayMode)
   or P.TradeActive and P:TradeActive() then return end
  f.house=ah;f.pageMode=ah.displayMode
  -- A bag slot can survive a sale item change. Keep identity only for
  -- the current edit, even if the same kind of item replaces this stack.
  local loc=f.location or f.item
  if not f.buy and C_Item and (type(loc)=='table' or type(loc)=='userdata') then
   if C_Item.DoesItemExist and not C_Item.DoesItemExist(loc) then return end
   if C_Item.GetItemID then
    f.itemID=C_Item.GetItemID(loc)
    if secret(f.itemID) or type(f.itemID)~='number' or f.saleID and f.saleID~=f.itemID then return end
   end
   if C_Item.GetItemGUID then
    f.itemGUID=C_Item.GetItemGUID(loc)
    if secret(f.itemGUID) or type(f.itemGUID)~='string' or f.itemGUID=='' then return end
   end
  end
 end
 return f
end
function P:NumberField(box)
 if box==self.pttBox or InCombatLockdown() then return end
 local ok,f=pcall(inspect,box)
 if not ok or not f then return end
 if f.session and self.AuctionPanelMatches then
  local valid,panel=self:AuctionPanelMatches(box)
  if not valid then return end
  f.panel=panel
 end
 return f
end
function P:CurrentNumberField(f,expected)
 local now=self:NumberField(f.box)
 if f.panel and (not now or now.panel~=f.panel) then return end
 if now and now.session==f.session and now.mailVisit==f.mailVisit and now.original==(expected or f.original) and now.owner==f.owner and now.item==f.item
  and now.house==f.house and now.pageMode==f.pageMode and now.itemID==f.itemID and now.itemGUID==f.itemGUID
  and now.saleID==f.saleID and now.otherCoins==f.otherCoins and now.location==f.location and now.money==f.money and now.label==f.label and now.callback==f.callback and now.spinner==f.spinner then return now end
end
function P:WriteNumber(f,text)
 if self.tvActionFailed or InCombatLockdown() then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and focus~=f.box then return end
 local now=self:CurrentNumberField(f)
 if not now then return end
 local n=type(text)=='string' and text:match('^%d+$') and tonumber(text)
 if not n or n<now.min or n>now.max then
  self:VoiceChannelNotice('Enter a whole number from '..now.min..' to '..now.max..'.')
  return
 end
 local ok,actual,reason=pcall(function()
  local box=now.box
  if now.buy then
   if not now.owner.resultsLoaded or not C_AuctionHouse.HasSearchResults(C_AuctionHouse.MakeItemKey(now.item)) then
    return nil,'Wait for the Auction House results, then try again.'
   end
   local available=AuctionHouseUtil.AggregateSearchResultsByQuantity(now.item,n)
   if available~=n then return nil,'Only '..available..' available. Choose another quantity.' end
  end
  if now.saleID then box:SetNumber(n)
  elseif now.owner then
   -- Programmatic changes skip Blizzard's userInput callback. Notify the
   -- quantity control once so prices and availability follow the new value.
    if now.buy and self.TraceAuctionField then self:TraceAuctionField('buy-quantity') end
   now.owner.QuantityInput:SetQuantity(n)
   local current=self:CurrentNumberField(now,tostring(n))
   local active=GetCurrentKeyBoardFocus()
   if not current or active and active~=box or P.tvActionFailed or obscured() or box:GetNumber()~=n
    or n<current.min or n>current.max then return end
   now.callback()
  elseif now.spinner then box:SetValue(n)
  else box:SetText(tostring(n)) end
  return tonumber(box:GetText())
 end)
 if self.tvActionFailed then return end
 if not ok or not actual then self:VoiceChannelNotice(ok and reason or 'Check the number in WoW before continuing.');return end
 if actual~=n then
  self:VoiceChannelNotice('WoW adjusted the value to '..actual..'. Review before confirming.')
  return
 end
 return true
end

-- A highlighted numeric box offers Cross. Only an entered box owns up/down.
-- Leave the native navigation code, saved controls and purchase buttons alone.
local owner,tip
local keys={'PAD1','PAD2','PADDUP','PADDDOWN'}
local buttons={}
local selected,active,initial,held,nextStep,needsClear
local function selectedBox()
 local mgr=GamepadMode and GamepadMode.FrameControlsManager
 if P.padInactive or not mgr or not mgr.isUIFocused or P:TradeActive() or not P.db or P.tvActionFailed or P.conflictingAddon or P.numberInputSuspended
  or P.open or P.voiceCapture or P.voiceField or P.voiceProbeToken or P.directVoiceToken
  or (P.optionsFrame and P.optionsFrame:IsShown()) or (P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown())
  or InCombatLockdown() then return end
 if obscured() then return end
 local focus=GetCurrentKeyBoardFocus()
 if focus and focus==P.pttBox then return end
 local nav=SmartNavigation
 if nav and nav.GetCurrentButton and nav.bindingActive~=false and not nav.isCursorSuspended
  and (not nav.IsCursorHidden or not nav:IsCursorHidden()) then
  local box=nav:GetCurrentButton()
  if box then
   if focus and box~=focus then return end
   -- Highlight alone is navigation, even for auto-focused fields.
   return box,false
  end
 end
 -- Native navigation can hide the cursor while an EditBox has focus.
 return focus,focus~=nil
end

local function available(key)
 local action=GetBindingAction(key,true)
 if not action or action=='' or action=='CLICK InputFunctionBindingButton_'..key..':LeftButton'
  or action=='CLICK InputFunctionBindingButton_'..key..':'
  or action=='CLICK InputFunctionBindingButton_'..key or action=='CLICK '..buttons[key]:GetName()..':LeftButton'
  or action==buttons[key]:GetName() then return true end
 -- A custom override, including a saved PadChat shortcut, takes priority.
 return action==GetBindingAction(key,false) and not action:match('^CLICK ') and not action:match('^PADCHAT_')
end

function P:HasNumberOverride() return selected~=nil or not not needsClear end
function P:EndNumberAdjust()
 local bound=selected or needsClear
 selected=nil;active=nil;held=nil;initial=nil;nextStep=nil
 if tip then tip:Hide() end
 if bound and owner then
  if InCombatLockdown() then needsClear=true
  else needsClear=nil;ClearOverrideBindings(owner) end
 end
end

local function current()
 if not selected or selectedBox()~=selected.box then return end
 for i=1,(active and #keys or 1) do
  if not available(keys[i]) then return end
 end
 return P:CurrentNumberField(selected)
end
function P:AdjustingNumber()
 if not active then return end
 if current() then return selected.box end
 self:EndNumberAdjust()
 return nil,true
end

local function showValue()
 local sony=P:ControllerBindingMode()=='sony'
 P:ShowNotice(tip,'number','general',selected.label..'    '..selected.original,
  sony and 'Up / Down   Adjust     Cross   Done     Circle   Undo' or 'Up / Down   Adjust     A   Done     B   Undo')
end
local function change(delta)
 local now=current()
 if not now or not active then P:EndNumberAdjust();return end
 local n=tonumber(now.original)+delta
 if n<now.min or n>now.max or not P:WriteNumber(now,tostring(n)) then held=nil;return end
 if not active or not selected or P.tvActionFailed then held=nil;return end
 selected.original=tostring(n)
 if not current() then P:EndNumberAdjust();return end
 showValue()
end
-- A synchronous ADDON_ACTION_BLOCKED can clear selection in the middle of
-- SetOverrideBindingClick. Stop immediately, even for a partial acquisition.
local function take(key)
 local target=selected
 if not target or P.tvActionFailed or InCombatLockdown() or obscured() then P:EndNumberAdjust();return false end
 SetOverrideBindingClick(owner,true,key,buttons[key]:GetName(),'LeftButton')
 if selected~=target or P.tvActionFailed or obscured() then
  needsClear=true;P:EndNumberAdjust();return false
 end
 return true
end
local function enter()
 if not current() then P:EndNumberAdjust();return end
 for i=2,#keys do
  local key=keys[i]
  if not available(key) or IsKeyDown and IsKeyDown(key) then
   P:VoiceChannelNotice('Release the buttons or use the number pad.');return
  end
 end
 initial=selected.original;active=true
 for i=2,#keys do
  local key=keys[i]
  if not take(key) then return end
 end
 showValue()
end
local function finish(undo)
 local now=current()
 if now and undo and now.original~=initial then
  if not P:WriteNumber(now,initial) then P:VoiceChannelNotice('Could not restore the original value. Check the quantity.') end
 end
 P:EndNumberAdjust()
 if now and not P.tvActionFailed and not obscured() and GetCurrentKeyBoardFocus()==now.box and not InCombatLockdown() then
  if P:NativeAuctionEditor(now.box) then
   -- Hand the next button to Blizzard. Clearing focus here runs its
   -- gamepad callbacks, and re-entering on the next tick traps Back.
   P.returnedNumber=now.box
  else now.box:ClearFocus() end
 end
end

local function click(button,_,down)
 if not selected then return end
 local key=button.key
 if key=='PAD1' then
  if active then finish(false) else enter() end
 elseif key=='PAD2' then
  if active then finish(true) end
 elseif active then
  if not down and button.pressed then
   button.pressed=nil;if held==key then held=nil end
   return
  end
  if down and button.pressed then return end
  button.pressed=down
  if down then held=key;nextStep=GetTime()+.45 end
  change(key=='PADDUP' and 1 or -1)
 end
end

local function buildControls()
 owner=P.NewFrame('Frame',nil,nil,'SecureHandlerStateTemplate')
 owner:SetAttribute('_onstate-combat',[[if newstate=='active' then self:ClearBindings() end]])
 RegisterStateDriver(owner,'combat','[combat] active; inactive')
 for i,key in ipairs(keys) do
  local b=P.NewFrame('Button','PadChatNumber'..key)
  b.key=key;buttons[key]=b
  if i<=2 then b:RegisterForClicks('AnyUp') else b:RegisterForClicks('AnyDown','AnyUp') end
  b:SetScript('OnClick',click)
 end
 tip=P.NewFrame('Frame',nil,UIParent)
 P:InitNotice(tip);tip:SetFrameStrata('TOOLTIP')
end

function P:PollNumberAdjust()
 if InCombatLockdown() then return end
 if self.numberSwitchPending then
  self.numberSwitchPending=nil
  self:EndNumberAdjust()
  return
 end
 if needsClear then self:EndNumberAdjust() end
 -- No focused controller group means there cannot be a candidate. Still
 -- run all teardown and focus-return paths when a field was already held.
 if not selected and not self.returnedNumber then
  local mgr=GamepadMode and GamepadMode.FrameControlsManager
  if not mgr or not mgr.isUIFocused or self.open or self.padInactive then return end
 end
 if not self:ControllerInputStable() or self:ManualAuctionInput() then
  if selected then self:EndNumberAdjust() end
  return
 end
 if self.returnedNumber then
  if GetCurrentKeyBoardFocus()==self.returnedNumber then return end
  self.returnedNumber=nil
 end
 local box,focused=selectedBox()
 if selected and (box~=selected.box or not current()) then self:EndNumberAdjust();return end
 if not box then return end
 if not selected then
  local field=self:NumberField(box)
  if not field or field.money or not tonumber(field.original) or IsKeyDown and IsKeyDown('PAD1') then return end
  if not owner then buildControls() end
  if P.tvActionFailed then return end
  for _,key in ipairs(keys) do if not available(key) then return end end
  for _,button in pairs(buttons) do button.pressed=nil end
  selected=field
  if not take('PAD1') then return end
  if focused then enter() end
 end
 if active and held then
  if not IsKeyDown or not IsKeyDown(held) then held=nil
  elseif GetTime()>=nextStep then
   nextStep=GetTime()+.12
   change(held=='PADDUP' and 1 or -1)
  end
 end
end
-- Trade offers are owned by WoW. The only action here is picking up
-- player money on a second explicit release, with an empty cursor.
do
 local function amount(fn)
  if not fn then return end
  local ok,n=pcall(fn)
  if ok and not secret(n) and type(n)=='number' and n>=0 and n<1e14 and n%1==0 then return n end
 end
 local function ready()
  if not P.tradeOpen or P.panelMoving or P.coinsAccepted or not TradeFrame or TradeFrame.IsForbidden and TradeFrame:IsForbidden() or not visible(TradeFrame)
   or P.open or P.tvActionFailed or P.conflictingAddon or P.voiceCapture or P.order or InCombatLockdown()
   or obscured(true) or visible(CoinPickupFrame) or not PickupPlayerMoney or not GetCursorInfo or GetCursorInfo()
   or amount(GetCursorMoney)~=0 or amount(GetPlayerTradeMoney)~=0 or GetCurrentKeyBoardFocus() then return end
  local guid=UnitGUID('NPC')
  if not secret(guid) and type(guid)=='string' and guid~='' then return guid end
 end
 function P:CloseTradeCoins()
  self.coinBatch=nil;self.coinShowUntil=nil;self.coinEdge=nil
  local f=self.coinPanel
  if f then
   f:Hide()
   if not InCombatLockdown() then
    if f.EnableGamePadButton then pcall(f.EnableGamePadButton,f,false) end
    if f.EnableKeyboard then pcall(f.EnableKeyboard,f,false) end
   end
  end
 end
 local function total(s) return s[1]*10000+s[2]*100+s[3] end
 local function same(s)
  local ok,id=pcall(ready)
  return ok and s and s==P.coinBatch and id==s.guid and s.visit==P.tradeGeneration
   and GetTime()<s.untilTime and visible(P.coinPanel)
 end
 local names={'Gold','Silver','Copper'}
 local limits={999999,99,99}
 local function invalidUnit(s)
  for i=1,3 do if s.invalid[i] then return i end end
 end
 -- Keep the amount and the remaining balance visible at every step.
 local function draw(s)
  local f=P.coinPanel
  if P.TradeSkin then P:TradeSkin(f) end
  for i,b in ipairs(f.keys) do
   P:PaintKey(b,i==s.unit and not s.review or i==8 and s.review,i==8)
   if i<=3 then b.text:SetText(names[i]..'  '..(s.invalid[i] and '?' or s[i])..P.CoinIcon(names[i])) end
  end
  local n,money,bad=total(s),amount(GetMoney),invalidUnit(s)
  local low=money and n>money
  local sony=P:ControllerBindingMode()=='sony'
  f.keys[8].text:SetText(s.review and 'Pick up coins' or 'Review')
  f.title:SetText(bad and ('Check '..names[bad]) or s.review and ('Pick up   '..P.Coins(n)..' ?')
   or n>0 and ('Trade coins     '..P.Coins(n)) or 'PadChat   /   Trade coins')
  if bad or not money or low then
   f.balance:SetTextColor(1,.72,.54)
   f.balance:SetText(bad and ('Enter '..names[bad]..' from 0 to '..limits[bad])
    or not money and 'Balance unavailable. Check your purse in WoW.'
    or 'Short by   '..P.Coins(n-money))
  else
   f.balance:SetTextColor(.66,.96,.86)
   f.balance:SetText((n==0 and 'In your purse   ' or 'Left after pickup   ')..P.Coins(money-n))
  end
  local hint,guide
  if s.pad then
   hint='Left / Right   Coin     Up / Down   1     '..(sony and 'L1 / R1' or 'LB / RB')..'   10'
   guide=(sony and 'Cross' or 'A')..(s.review and '  Pick up' or '  Review')..'      '..(sony and 'Square' or 'X')..'  Erase      '..(sony and 'Circle' or 'B')..(s.review and '  Back' or '  Close')
  elseif s.keyboard then
   hint='Type digits. Tab switches coins. Backspace erases.'
   guide=s.review and 'Enter  Pick up      Esc  Back' or 'Enter  Review      Esc  Close'
  else
   hint='Click a coin or press  '..(s.keys or 'your PadChat shortcut')
   guide='You place the coins and accept in WoW.'
  end
  f.hint:SetText(s.note or s.review and 'Pickup puts coins on your cursor. Place them yourself.' or hint)
  f.guide:SetText(guide)
  s.redraw=nil
 end
 function P:ResetTradeReview(message)
  local s=self.coinBatch
  if not s then return end
  if s.review or s.press and s.press.a=='confirm' then s.note=message end
  s.press=nil;s.review=nil;s.reviewInput=nil;s.reviewFunds=nil;s.reviewDevice=nil;s.redraw=true
 end
 local function capture(f,set,check,on)
  if not set or not pcall(set,f,on) then return false end
  if not check then return true end
  local ok,enabled=pcall(check,f)
  return ok and not secret(enabled) and enabled==on
 end
 local function activate(s,pad)
  local f=P.coinPanel
  if pad and not s.pad then
   s.heldEdits={}
   if s.keyboard and not capture(f,f.EnableKeyboard,f.IsKeyboardEnabled,false) then return end
   s.keyboard=nil
   s.pad=capture(f,f.EnableGamePadButton,f.IsGamePadButtonEnabled,true)
  elseif not pad and not s.keyboard then
   if s.pad and not capture(f,f.EnableGamePadButton,f.IsGamePadButtonEnabled,false) then return end
   s.pad=nil
   s.keyboard=capture(f,f.EnableKeyboard,f.IsKeyboardEnabled,true)
  end
  if not s.pad and not s.keyboard then s.note='Use the mouse buttons or the WoW coin fields.' end
 end
 local function action(s,k,input,device)
  if not same(s) then P:CloseTradeCoins();return end
  s.note=nil;s.press=nil;s.serial=s.serial+1;s.untilTime=GetTime()+45
  if k=='exit' then P:CloseTradeCoins();return end
  if k=='back' and not s.review then P:CloseTradeCoins();return end
  if k=='confirm' then
   local n=total(s)
   local money=amount(GetMoney)
   local bad=invalidUnit(s)
   if bad then
    s.unit=bad;s.typed=nil;s.review=nil;s.note='Correct the highlighted amount before review.'
   elseif n==0 or not money or n>money then
    s.review=nil;s.note=n==0 and 'Enter an amount first.' or 'Check the amount and available coins.'
   elseif not s.review or s.reviewInput~=input or s.reviewDevice~=device or s.reviewFunds~=money or s.review~=n then
    s.review=n;s.reviewInput=input;s.reviewDevice=device;s.reviewFunds=money
   else
    local revision=P.tradeCoinRevision
    P:CloseTradeCoins()
    local valid,id=pcall(ready)
    if not valid or id~=s.guid or P.tradeGeneration~=s.visit or revision~=P.tradeCoinRevision
     or amount(GetMoney)~=money then return end
    local ok=pcall(PickupPlayerMoney,n)
    if ok and amount(GetCursorMoney)==n then
     P:VoiceChannelNotice('Picked up '..P.Coins(n,' ')..'. Place on your side of Trade in WoW.','trade')
    else P:VoiceChannelNotice('Check your cursor. If empty, use the coin fields in WoW.','trade') end
    P.tradeHintToken=P.pttNoticeToken
    return
   end
  else
   s.review=nil;s.reviewInput=nil;s.reviewDevice=nil;s.reviewFunds=nil
   local i=s.unit
   if type(k)=='number' then s.unit=k;activate(s,false)
   elseif k=='left' or k=='right' then s.unit=(i-1+(k=='left' and -1 or 1))%3+1
   elseif k=='erase' then if not s.invalid[i] then s[i]=math.floor(s[i]/10) end;s.invalid[i]=nil
   elseif k:match('^%d$') then
    local n=(s.typed and s[i]*10 or 0)+tonumber(k)
    -- A rejected digit must not turn a requested 100 silver into 10.
    if n<=limits[i] then s[i]=n;s.invalid[i]=nil else s.invalid[i]=true end
   else
    local by=({up=1,down=-1,more=10,less=-10})[k]
    if by then s[i]=math.max(0,math.min(limits[i],s[i]+by));s.invalid[i]=nil end
   end
   s.typed=k=='erase' or type(k)=='string' and k:match('^%d$')~=nil
  end
  draw(s)
 end
 local keys={PADDLEFT='left',PADDRIGHT='right',PADDUP='up',PADDDOWN='down',PADLSHOULDER='less',PADRSHOULDER='more',
  PAD1='confirm',PAD2='back',PAD3='erase',LEFT='left',RIGHT='right',TAB='right',UP='up',DOWN='down',
  ENTER='confirm',NUMPADENTER='confirm',ESCAPE='back',BACKSPACE='erase'}
 -- Keep a release tied to its original press. A missing key-up cannot
 -- block Back or turn a second device's click into the final confirmation.
 local function press(s,key,a,input)
  if not same(s) then P:CloseTradeCoins();return end
  local old=s.press
  if old and old.key==key then return end
  if old and a=='confirm' then P:ResetTradeReview('Input changed. Review the amount again.');return end
  s.press={key=key,a=a,input=input,serial=s.serial,device=input=='pad' and P:ActivePadID()}
 end
 local function down(_,key)
  local s=P.coinBatch
  if not s or secret(key) or type(key)~='string' then return end
  local pad=key:match('^PAD')~=nil
  if pad and not s.pad or not pad and not s.keyboard then return end
  local a=keys[key] or key:match('^NUMPAD(%d)$') or key:match('^%d$')
  if not a then return end
  -- Typing overlaps. Apply digits in press order, ignoring key repeat,
  -- while keeping pickup exclusively on a matching release.
  if not pad and a~='confirm' and a~='back' then
   if s.heldEdits[key] then return end
   s.heldEdits[key]=true
   action(s,a,'keyboard')
  else press(s,key,a,pad and 'pad' or 'keyboard') end
 end
 local function up(_,key)
  local s=P.coinBatch
  if not s or secret(key) then return end
  if s.heldEdits[key] then s.heldEdits[key]=nil;return end
  local e=s.press
  if not e or e.key~=key or e.serial~=s.serial then return end
  if e.input=='pad' and e.device~=P:ActivePadID() then P:ResetTradeReview('Controller changed. Check the amount.');return end
  action(s,e.a,e.input,e.device)
 end
 local function build()
  local f=P.NewFrame('Frame',nil,UIParent)
  f:Hide();f:SetFrameStrata('DIALOG');f:SetSize(416,240);P:FitPanel(f,416,240,90)
  local edge=f:CreateTexture(nil,'BACKGROUND');edge:SetAllPoints();edge:SetColorTexture(.81,.62,.28,1)
  local bg=f:CreateTexture(nil,'BORDER');bg:SetPoint('TOPLEFT',2,-2);bg:SetPoint('BOTTOMRIGHT',-2,2);bg:SetColorTexture(.035,.05,.09,.99)
  local function label(frame,x,y,w,h,size)
   local t=frame:CreateFontString(nil,'OVERLAY');t:SetFont('Fonts\\FRIZQT__.TTF',size,'OUTLINE')
   t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h);t:SetJustifyH('CENTER');return t
  end
  f.title=label(f,6,4,404,30,18);f.title:SetTextColor(1,.84,.42)
  f.balance=label(f,8,157,400,22,15)
  f.hint=label(f,5,181,406,32,14);f.guide=label(f,5,213,406,21,14);f.guide:SetTextColor(.7,.92,1)
  f.keys={}
  local function button(x,y,w,text,k)
   local b=P.NewFrame('Button',nil,f)
   b:SetSize(w,36);b:SetPoint('TOPLEFT',x,-y)
   b.fill=b:CreateTexture(nil,'BACKGROUND');b.fill:SetAllPoints();b.text=label(b,3,0,w-6,36,16)
   b.text:SetText(text);P:MenuRow(b);f.keys[#f.keys+1]=b
   b:SetScript('OnMouseDown',function(_,mouse)
    local s=P.coinBatch
    if mouse=='LeftButton' and s then press(s,b,k,'mouse') end
   end)
   b:SetScript('OnClick',function(_,mouse)
    if mouse=='LeftButton' then up(nil,b) end
   end)
   b:SetScript('OnLeave',function()
    local s=P.coinBatch
    if s and s.press and s.press.key==b then s.press=nil end
   end)
  end
  button(10,36,148,'',1);button(162,36,120,'',2);button(286,36,120,'',3)
  button(10,77,96,'-10','less');button(110,77,96,'-1','down');button(210,77,96,'+1','up');button(310,77,96,'+10','more')
  button(10,118,248,'Review','confirm');button(262,118,144,'Close','exit')
  f:SetScript('OnHide',function() if P.coinBatch then P:CloseTradeCoins() end end)
  f:SetScript('OnGamePadButtonDown',down);f:SetScript('OnGamePadButtonUp',up)
  f:SetScript('OnKeyDown',down);f:SetScript('OnKeyUp',up)
  f:EnableKeyboard(false);if f.EnableGamePadButton then f:EnableGamePadButton(false) end
  P.coinPanel=f
 end
 function P:OpenTradeCoins(active)
  local ok,id=pcall(ready)
  if not ok or not id then return end
  if not self.coinPanel then build() end
  local s=self.coinBatch
  if s and not same(s) then self:CloseTradeCoins();return end
  if not s then
   -- A combat interruption can hide the frame before input flags can
   -- be cleared. A new trade always starts with passive mouse controls.
   if self.coinPanel.EnableGamePadButton then self.coinPanel:EnableGamePadButton(false) end
   if self.coinPanel.EnableKeyboard then self.coinPanel:EnableKeyboard(false) end
   s={0,0,0,invalid={},heldEdits={},guid=id,visit=self.tradeGeneration,unit=2,serial=0,untilTime=GetTime()+45,keys=self:AuctionOpenKeys()}
   self.coinBatch=s
  end
  self.coinShowUntil=nil
  if active then
   s.heldEdits={}
   self:ResetTradeReview('Controls active. Check the amount.')
   s.untilTime=GetTime()+45
   activate(s,self:PadHints())
  end
  draw(s);self.coinPanel:Show()
  return true
 end
 function P:PollTradeCoins(dt)
  self.coinTick=(self.coinTick or 0)+dt
  if self.coinTick<.03 then return end
  self.coinTick=0
  if self.coinShowUntil then
   if GetTime()>self.coinShowUntil then self.coinShowUntil=nil else self:OpenTradeCoins(false) end
  end
  local s=self.coinBatch
  if s then
   if not same(s) then self:CloseTradeCoins();return end
   if s.redraw then draw(s) end
   if s.pad then return end
  end
  local button,modifier=self:ControllerOpenBinding()
  if not button or not modifier then return end
  local id=self:ActivePadID()
  local state=self:ReadPadState(id)
  if not state or type(state.buttons)~='table' then self.coinEdge=nil;return end
  local held=self:MappedButtonDown(state,button)
  local last=self.coinEdge
  self.coinEdge={id=id,held=held}
  if held and last and last.id==id and not last.held and self:MappedButtonDown(state,modifier) then
   self:NoteInput(true);self:OpenTradeCoins(true)
  end
 end
end
