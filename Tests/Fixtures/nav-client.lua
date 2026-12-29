mgr=GamepadMode.FrameControlsManager
mgr.RefreshFocus=noop -- visuals
nav=CreateFromMixins(SmartNavigationMixin)
SmartNavigation=nav;nav:ResetVars();nav:SetupInputBindings()
nav.enabled=true;nav.xRes=1920
nav.RunCurrentButtonEnterScript=noop;nav.RunCurrentButtonLeaveScript=noop;nav.UpdateCursorPosition=noop
nav.ShowCursor=function(self,select) self.visible=true;if select then self:SelectFirstButton() end end
nav.HideCursor=function(self) self:ClearNavigationInput();self.visible=false;self:SelectButton(nil) end
nav.GetAlpha=function(self)return self.visible and 1 or 0 end
nav.Hide=function(self) if self.showing then self.showing=false;self:OnHide() end end
local handle=nav.HandlePanelOpen
nav.HandlePanelOpen=function(self,...)self.showing=true;return handle(self,...)end
function frame(t,parent,x,y,kind)
 t.parent=parent;t.x=x;t.y=y;t.children={};t.kind=kind or 'Frame'
 if parent then table.insert(parent.children,t) end
 function t:GetParent()return self.parent end
 function t:GetChildren()return unpack(self.children)end
 function t:IsObjectType(k)return self.kind==k end
 function t:GetSize()return 20,20 end
 function t:GetScaledRect()return self.x-10,self.y-10,20,20 end
 function t:GetCenter()return self.x,self.y end
 function t:GetLeft()return self.x-10 end
 function t:GetBottom()return self.y-10 end
 function t:IsVisible()return not self.hidden end
 t.IsShown=t.IsVisible;t.IsRectValid=yes;t.SetHighlightLocked=noop
 t.GetScript=t.GetScript or noop;t.HookScript=t.HookScript or noop
 return t
end
frame(AH,nil,250,400);frame(Search,AH,100,500,'EditBox')
diag=frame({},AH,120,478,'Button');straight=frame({},AH,100,445,'Button')
bags=frame({},nil,750,400);bag=frame({},bags,750,450,'Button')
prof=frame({},nil,500,400);recipe=frame({},prof,500,460,'Button')
recipeBox=frame(native(''),prof,500,400,'EditBox')
function recipeBox:IsMultiLine()return false end
ProfessionsFrame=prof;prof.CraftingPage={RecipeList={SearchBox=recipeBox}}
bagBox=frame(native(''),bags,750,405,'EditBox');BagItemSearchBox=bagBox
function bagBox:IsMultiLine()return false end
popup=frame({},nil,700,450);frame({},popup,700,450,'Button')
P.nativeIsolation=true;P.db.navPausedAfterBlock=true
local owner=P.openBindingOwner
function event(...)owner.scripts.OnEvent(owner,...)end
function tick()clock=clock+.04;owner.scripts.OnUpdate(owner,.04)end
function click(region)mgr:OnGlobalRegionMouseDown(region,'LeftButton')end
function ResetUI() focus=nil;P:Close();P.padInactive=nil end
local trigger=GamepadMainActionBarFrameMixin
local icon={SetTexture=noop}
trigger.PageUnit={ActionBarModKeyDownStateCheck=noop,ShowModifierIcons=noop,actionBars={topBar={HideHighlight=noop,Right={ActionButton1={SpecialActionIcon=icon}}}}}
function ResolveNonBindableInteract()return {overheadTarget='target'}end
stack=GamepadSharedUtility.InputBindingManager;targetCalls=0
function SetPreferredGamepadInteractTarget(target)
 targetCalls=targetCalls+1
 assert((target~=nil)==stack:IsOnlyCoreBindingSetActive())
 assert(stack.currentCoreBindingActive~=stack:IsOnlyCoreBindingSetActive())
end
stack:BindToCoreBindingActive(GenerateClosure(trigger.UpdateActionBarFocusedState,trigger))

Search.searchIcon={SetVertexColor=noop}
Search.Instructions={SetShown=function(s,on)s.visible=on end,SetText=noop}
Search.clearButton={Show=function(s)s.visible=true end,Hide=function(s)s.visible=false end}
function Search:HasFocus()return focus==self end
function Search:MouseDown()self:SetFocus();SearchBoxTemplate_OnEditFocusGained(self)end
function Search:MouseUp()end
local set=Search.SetText
function Search:SetText(text)set(self,text);SearchBoxTemplate_OnTextChanged(self)end
function Search:OnEnterPressed()error('native submission')end
SearchBoxTemplate_OnLoad(Search)
function nativeBlur()focus=nil;SearchBoxTemplate_OnEditFocusLost(Search)end
function nativeClick()tapNative('PAD1');assert(focus==Search and Search.clearButton.visible)end

