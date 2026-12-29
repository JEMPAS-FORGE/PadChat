local _,P=...
-- WoW coordinates are logical UI units. Fit without changing the player's UI scale.
function P.PanelFit(width,height,viewWidth,viewHeight)
 local scale=math.min(1,(viewWidth-24)/width,(viewHeight-24)/height)
 return math.max(.15,scale)
end
function P:FitPanel(frame,width,height,bottom)
 local function fit()
  if InCombatLockdown() then return end
  local w=UIParent.GetWidth and UIParent:GetWidth() or 1024
  local h=UIParent.GetHeight and UIParent:GetHeight() or 768
  local scale=P.PanelFit(width,height,w,h)
  if frame==self.optionsFrame or frame==self.voiceOptionsFrame then
   local a=self.pendingAppearance or self.db and self.db.appearance
   if a and type(a.keyboardSize)=='number' then scale=math.max(.15,math.min(a.keyboardSize,(w-24)/width,(h-24)/height)) end
  end
  if frame.SetScale then frame:SetScale(scale) end
  frame:ClearAllPoints()
  if bottom and height*scale+bottom<=h-12 then frame:SetPoint('BOTTOM',UIParent,'BOTTOM',0,bottom/scale)
  else frame:SetPoint('CENTER',UIParent,'CENTER',0,0) end
 end
 frame.padchatFit=fit;fit()
end
function P:RefitPanels()
 for _,frame in ipairs({self.frame,self.optionsFrame,self.voiceOptionsFrame,self.pttNotice}) do
  if frame==self.frame and self.PlaceKeyboard and self.open then
   self:PlaceKeyboard()
   if self.tool and not InCombatLockdown() then self.tool.pageRow=nil;self.tool.pageSlot=nil;self:DrawTools() end
  elseif frame and frame.padchatFit then frame.padchatFit() end
 end
end
-- Input hints are session-only. The connected device still determines the
-- glyph family, but connecting one never overrides a recent mouse click.
function P:PadHints()
 if self.hintPad~=nil then return self.hintPad end
 return not self.padInactive and self:ControllerBindingMode()~=nil
end
function P:NoteInput(pad)
 if self.hintPad==pad then return end
 self.hintPad=pad
 self.hintsDirty=self.open or self.optionsFrame and self.optionsFrame:IsShown()
end
function P:RefreshInputHints()
 if not self.hintsDirty or InCombatLockdown() then return end
 self.hintsDirty=nil
 if self.tvActionFailed or self.voiceCapture or self.voiceWordsEditing or self:StudioModal() then return end
 if self.uxFooter and self.optionsFrame:IsShown() then
  self:SettingsInputHints()
 elseif self.open and not self.order and (not self.searchField or self:SearchFieldReady()) then
  if self.tool then self:DrawTools() else self:Refresh() end
 end
end
function P:ControllerHelp()
 if self:ControllerBindingMode()=='sony' then return 'X: select   Square: delete   Triangle: space','L1: channel   R1: words   L2: shift   R2: symbols   Options: send   Circle: close','X: activate   Circle: back' end
 return 'A: select   X: delete   Y: space','LB: channel   RB: words   LT: shift   RT: symbols   Start: send   B: close','A: activate   B: back'
end

-- A fixed height budget gives smaller UI sizes more space for full rows.
-- The two rows reserved for prices never scroll with the ingredients.
function P.RecipeRows(size,viewHeight)
 local budget=math.min(648,(viewHeight or 768)-24)
 return math.max(4,math.min(10,math.floor((budget/(size or 1)-300)/48)))
end
