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
local function inspect(box)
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
 local owner=owns(buy) and buy or ah and (owns(ah.CommoditiesSellFrame) and ah.CommoditiesSellFrame
  or owns(ah.ItemSellFrame) and ah.ItemSellFrame)
 if owner then
  f.owner=owner;f.min=1;f.label=owner==buy and 'Buy quantity' or 'Sell quantity'
  f.callback=box:GetInputChangedCallback()
  if type(f.callback)~='function' then return end
  if owner==buy then f.buy=true;f.item=owner:GetItemID()
  else f.item=owner:GetItem();f.max=math.min(f.max,owner:GetMaxQuantity()) end
  if secret(f.item) or not f.item then return end
 elseif box.SetValue and box.GetMinValue and box.GetMaxValue and box.GetValue then
  f.spinner=true
  f.min=math.max(f.min,box:GetMinValue() or 0)
  f.max=math.min(f.max,box:GetMaxValue() or f.max)
 end
 return f
end
function P:NumberField(box)
 if box==self.pttBox or InCombatLockdown() then return end
 local ok,f=pcall(inspect,box)
 if ok then return f end
end
function P:CurrentNumberField(f)
 local now=self:NumberField(f.box)
 if now and now.original==f.original and now.owner==f.owner and now.item==f.item
  and now.callback==f.callback and now.spinner==f.spinner then return now end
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
  if now.owner then
   -- Programmatic changes skip Blizzard's userInput callback. Notify the
   -- quantity control once so prices and availability follow the new value.
   now.owner.QuantityInput:SetQuantity(n)
   if box:GetNumber()~=n then return end
   now.callback()
  elseif now.spinner then box:SetValue(n)
  else box:SetText(tostring(n)) end
  return tonumber(box:GetText())
 end)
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
 if not mgr or not mgr.isUIFocused or not P.db or P.tvActionFailed or P.conflictingAddon or P.numberInputSuspended
  or P.open or P.voiceCapture or P.voiceField or P.voiceProbeToken or P.directVoiceToken
  or (P.optionsFrame and P.optionsFrame:IsShown()) or (P.voiceOptionsFrame and P.voiceOptionsFrame:IsShown())
  or InCombatLockdown() then return end
 local popups=GamepadMode.PopupHandler
 if popups and popups.visiblePopups and #popups.visiblePopups>0 then return end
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
 return P:CurrentNumberField(selected)
end
function P:AdjustingNumber()
 if not active then return end
 if current() then return selected.box end
 self:EndNumberAdjust()
 return nil,true
end

local function showValue()
 tip.text:SetText(selected.label..'   '..selected.original..'     Up / Down: adjust     X / A: done     Circle / B: undo')
 tip:Show()
end
local function change(delta)
 local now=current()
 if not now or not active then P:EndNumberAdjust();return end
 local n=tonumber(now.original)+delta
 if n<now.min or n>now.max or not P:WriteNumber(now,tostring(n)) then held=nil;return end
 selected.original=tostring(n)
 if not current() then P:EndNumberAdjust();return end
 showValue()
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
  SetOverrideBindingClick(owner,true,key,buttons[key]:GetName(),'LeftButton')
 end
 showValue()
end
local function finish(undo)
 local now=current()
 if now and undo and now.original~=initial then
  if not P:WriteNumber(now,initial) then P:VoiceChannelNotice('Could not restore the original value. Check the quantity.') end
 end
 P:EndNumberAdjust()
 if now and GetCurrentKeyBoardFocus()==now.box and not InCombatLockdown() then now.box:ClearFocus() end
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
 tip:SetSize(760,42);tip:SetPoint('TOP',UIParent,'TOP',0,-76);tip:SetFrameStrata('TOOLTIP')
 tip.text=tip:CreateFontString(nil,'OVERLAY','GameFontNormalLarge');tip.text:SetAllPoints()
 tip:Hide()
end

function P:PollNumberAdjust()
 if InCombatLockdown() then return end
 if needsClear then self:EndNumberAdjust() end
 local box,focused=selectedBox()
 if selected and (box~=selected.box or not current()) then self:EndNumberAdjust();return end
 if not box then return end
 if not selected then
  local field=self:NumberField(box)
  if not field or not tonumber(field.original) or IsKeyDown and IsKeyDown('PAD1') then return end
  if not owner then buildControls() end
  for _,key in ipairs(keys) do if not available(key) then return end end
  for _,button in pairs(buttons) do button.pressed=nil end
  selected=field
  SetOverrideBindingClick(owner,true,'PAD1',buttons.PAD1:GetName(),'LeftButton')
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
