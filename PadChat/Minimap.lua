local _,P=...
function P:PositionMinimapButton()
 if not self.minimapButton then return end
 -- 225 is already occupied by common quest voice add-ons. Start on the left
 -- edge instead, while preserving a position the player explicitly dragged.
 local saved=self.db.minimapAngle
 local angle=math.rad(type(saved)=='number' and saved==saved and saved or 180)
 local width=Minimap.GetWidth and Minimap:GetWidth() or 156
 local radius=(type(width)=='number' and width or 156)/2+5
 self.minimapButton:ClearAllPoints()
 self.minimapButton:SetPoint('CENTER',Minimap,'CENTER',math.cos(angle)*radius,math.sin(angle)*radius)
end
function P:InitMinimapButton()
 if self.minimapButton or not Minimap then return end
 local b=self.NewFrame('Button','PadChatMinimapButton',Minimap);self.minimapButton=b
 b:SetSize(32,32);b:SetFrameStrata('MEDIUM')
 b:SetFrameLevel(math.max(8,(Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 3)+5))
 b:EnableMouse(true);b:RegisterForClicks('LeftButtonUp','RightButtonUp','MiddleButtonUp');b:RegisterForDrag('LeftButton')
 b:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight')
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetSize(23,23);bg:SetPoint('CENTER',0,0);bg:SetColorTexture(.08,.06,.03,1)
 -- PadChat's current Warcraft-themed branding distinguishes it from quest voice icons.
 local icon=b:CreateTexture(nil,'ARTWORK');icon:SetSize(23,23);icon:SetPoint('CENTER',0,0)
 icon:SetTexture('Interface\\AddOns\\PadChat\\PadChatIconWarcraft');b.icon=icon
 -- The stock tracking border keeps the button readable beside other add-ons.
 local border=b:CreateTexture(nil,'OVERLAY');border:SetSize(54,54);border:SetPoint('TOPLEFT',-1,1);border:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
 b:SetScript('OnClick',function(_,button)
  if self.minimapDragged then self.minimapDragged=false;return end
  self:NoteInput(false)
  if button=='MiddleButton' then self:StudioAction('Shopping List')
  elseif button=='RightButton' then PadChat_Toggle() else self:ShowOptions() end
 end)
 b:SetScript('OnEnter',function()
  if GameTooltip then GameTooltip:SetOwner(b,'ANCHOR_LEFT');GameTooltip:AddLine('PadChat')
   if self.batteryLabel then GameTooltip:AddLine('Controller battery: '..self.batteryLabel,1,.86,.51) end
   if self:PadHints() then
    local _,pad=self:BindingDescription(self:ControllerBindingMode())
    local action=self:TapForWheel() and '   Tap for wheel, hold for keyboard' or '   Open or close PadChat'
    GameTooltip:AddLine(pad=='None' and 'Choose an opening shortcut in Controls' or pad..action,1,1,1)
    GameTooltip:AddLine('Choose Options on the PadChat keyboard for settings',1,1,1)
   else
    GameTooltip:AddLine('Left-click for settings',1,1,1)
    GameTooltip:AddLine('Right-click to open or close PadChat',1,1,1)
    GameTooltip:AddLine('Middle-click for Shopping List outside the Auction House',1,1,1)
    local key=self:OpeningLabels()
    if key then GameTooltip:AddLine(key..'   Open or close PadChat',1,1,1) end
    GameTooltip:AddLine('Drag to move around the minimap',1,1,1)
   end
   GameTooltip:Show() end
 end)
 b:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 b:SetScript('OnDragStart',function()
  if InCombatLockdown() then return end
  self.minimapDragged=true
  b:SetScript('OnUpdate',function()
   local mx,my=Minimap:GetCenter();local x,y=GetCursorPosition();local scale=Minimap:GetEffectiveScale()
   if mx and my and scale and scale>0 then self.db.minimapAngle=math.deg(math.atan2(y/scale-my,x/scale-mx));self:PositionMinimapButton() end
  end)
 end)
 b:SetScript('OnDragStop',function() b:SetScript('OnUpdate',nil) end)
 self:PositionMinimapButton();b:Show()
end

-- WoW supplies discrete levels, not a percentage or a charging flag.
local levels=Enum and Enum.GamePadPowerLevel or {Critical=0,Low=1,Medium=2,High=3,Wired=4,Unknown=5}
local states={
 Critical={label='Critical',bars=1,r=1,g=.25,b=.19,warning=2},
 Low={label='Low',bars=2,r=1,g=.66,b=.12,warning=1},
 Medium={label='Medium',bars=3,r=.39,g=.85,b=1},
 High={label='High',bars=4,r=.39,g=.96,b=.49},
 Wired={label='Wired',plug=true},
 Unknown={label='Level unavailable'},
 Disconnected={label='No controller'},
}
local function readPower()
 local api=C_GamePad
 if not api or not api.GetAllDeviceIDs then return 'Disconnected' end
 local ids=api.GetAllDeviceIDs()
 if #ids==0 then return 'Disconnected' end
 local id=ids[1]
 if #ids>1 then
  id=api.GetActiveDeviceID and api.GetActiveDeviceID()
  local found=false
  for _,device in ipairs(ids) do if id==device then found=true;break end end
  if not found then return 'Unknown' end
 end
 if not api.GetPowerLevel then return 'Unknown',id end
 local value=api.GetPowerLevel(id)
 if value~=nil then
  for key,level in pairs(levels) do
   if level==value and states[key] then return key,id end
  end
 end
 return 'Unknown',id
end

-- Decorative only. Never register mouse, focus, key or controller handlers.
local function badge(parent,compact)
 local f=P.NewFrame('Frame',nil,parent)
 local w,h=compact and 24 or 32,compact and 12 or 16
 f:SetSize(w,h)
 local function rect(layer,x,y,w,h,r,g,b)
  local t=f:CreateTexture(nil,layer)
  t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h);t:SetColorTexture(r,g,b,1)
  return t
 end
 rect('BACKGROUND',0,0,w-2,h,.055,.04,.02)
 rect('BORDER',1,1,w-4,h-2,.91,.78,.51)
 rect('BORDER',w-2,compact and 4 or 5,2,compact and 4 or 6,.91,.78,.51)
 rect('ARTWORK',2,2,w-6,h-4,.035,.047,.065)
 f.cells={}
 local step=(w-8)/4
 for i=1,4 do f.cells[i]=rect('OVERLAY',3+(i-1)*step,3,step-1,h-6,.17,.19,.22) end
 f.plug={}
 local plug=compact and {{8,2,2,3},{12,2,2,3},{7,5,8,3},{10,8,2,2}}
  or {{11,3,2,3},{17,3,2,3},{10,6,10,4},{14,10,2,3}}
 for i,v in ipairs(plug) do
  f.plug[i]=rect('OVERLAY',v[1],v[2],v[3],v[4],.82,.9,1)
 end
 f.unknown=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 f.unknown:SetPoint('CENTER',-1,0);f.unknown:SetText('?')
 f:Hide()
 return f
end
local function draw(f,state,visible)
 if not f then return end
 if not visible then f:Hide();return end
 for i,t in ipairs(f.cells) do
  if state.bars then
   if i<=state.bars then t:SetColorTexture(state.r,state.g,state.b,1)
   else t:SetColorTexture(.17,.19,.22,1) end
   t:Show()
  else t:Hide() end
 end
 for _,t in ipairs(f.plug) do if state.plug then t:Show() else t:Hide() end end
 if state==states.Unknown then f.unknown:Show() else f.unknown:Hide() end
 f:Show()
end

function P:UpdateBattery()
 if not self.db then return end
 local ok,key,id=pcall(readPower)
 if not ok then key='Unknown';id=nil end
 local state=states[key]
 local mode=self.db.appearance and self.db.appearance.battery or 'Always'
 self.batteryLabel=state.label
 if self.batteryStatus then self.batteryStatus:SetText('Controller: '..state.label) end
 local visible=key~='Disconnected' and mode~='Off' and (mode~='Low only' or state.warning)
 if self.batteryState~=key or self.batteryMode~=mode then
  draw(self.screenBattery,state,visible)
  draw(self.keyboardBattery,state,visible and not (self.channelDial and self.channelDial.session))
  self.batteryState=key;self.batteryMode=mode
 end
 -- Ignore temporary gaps in telemetry. Rearm when the battery recovers.
 if key=='Disconnected' or key=='Wired' or key=='Medium' or key=='High' then
  self.batteryAlert=nil
 elseif visible and state.warning and (not self.batteryAlert or self.batteryAlert.id~=id or state.warning>self.batteryAlert.severity) then
  self.batteryAlert={id=id,severity=state.warning}
  self:Print('Controller battery: %s. Connect a charging cable.',state.label)
 end
end

function P:InitBattery()
 if self.batteryEvents then return end
 -- Keep the HUD badge inside the strip to the right of the calendar.
 -- Its centre sits 11 UI units below the top. The keyboard keeps the full size.
 self.screenBattery=badge(UIParent,true)
 self.screenBattery:SetFrameStrata('HIGH')
 self.screenBattery:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-5,-5)
 if self.title then
  self.keyboardBattery=badge(self.frame)
  self.keyboardBattery:SetPoint('LEFT',self.title,'RIGHT',8,0)
 end
 local events=self.NewFrame('Frame',nil,UIParent)
 self.batteryEvents=events
 local function update() P:UpdateBattery() end
 for _,event in ipairs({'GAME_PAD_POWER_CHANGED','GAME_PAD_CONNECTED','GAME_PAD_DISCONNECTED','GAME_PAD_ACTIVE_CHANGED','PLAYER_ENTERING_WORLD'}) do
  events:RegisterEvent(event)
 end
 events:SetScript('OnEvent',update)
 -- Refresh between events for controller switches and late device discovery.
 if C_Timer and C_Timer.NewTicker then self.batteryTicker=C_Timer.NewTicker(15,update) end
 self.batteryState=nil
 update()
end
