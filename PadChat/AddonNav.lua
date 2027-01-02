-- Optional direct controller navigation in supported addon windows.
local _,P=...
local toolsModule=P.toolModules.tools
local entry,short=toolsModule.entry,toolsModule.short

-- Direct navigation. Only PadChat's own input frame and outline are created.
-- Leave the original controls, scripts, binding stack and arrow manager alone.
do
 local windows={
  {'OddJobsFrame','Odd Jobs'},{'CraftServicesFrame','Craft Services'},
  {'DetailsOptionsWindow','Details'},{'GearGuideFrame','Gear Guide'},{'GearQuestLogFrame','GearQuest'},{'OneForAllFrame','OneForAll'},
  {'CoinwardenMain','Coinwarden'},{'ForeverProfitFrame','Forever Profit'},{'FishingCoachMainFrame','Fishing Coach'},
  {'WaylaidHelperFrame','Waylaid Helper'},{'KeepOrTossFrame','Keep or Toss'},{'HerbsenseGuide','Herbsense'},
  {'DungeonNavFrame','Dungeon Nav'},{'RSExplorerFrame','RareScanner'},
  {'GearFinderClassicFrame','Gear Finder'},{'HeadHunterMainFrame','HeadHunter'},
  {'GrudgekeeperFrame','Grudgekeeper'},{'ForeverDungeonJournalFrame','Dungeon Journal'},
  {'AtlasLoot_GUI-Frame','AtlasLoot'},{'AtlasLoot_GUI-FavouritesFrame','AtlasLoot favourites'},
  {'AtlasFavListMainFrame','AtlasLoot favourites'},{'DBM_GUI_OptionsFrame','DBM'},
 }
 local function usable(f)
  return f and not (issecretvalue and issecretvalue(f)) and f.IsForbidden and not f:IsForbidden()
   and f.IsProtected and not f:IsProtected() and f.IsVisible and f:IsVisible()
   and (not f.GetEffectiveAlpha or f:GetEffectiveAlpha()>.05)
 end
 local function shown(f)
  local ok,v=pcall(usable,f)
  return ok and v
 end
 local function page(root)
  if usable(root) then
   for _,p in ipairs({root:GetChildren()}) do
    if usable(p) and (p.list or p.postBtn) then return p end
   end
  end
 end
 local function context(form)
  return table.concat({tostring(form.svc.value),tostring(form.opt.value),tostring((form.offer or form.price).value)},'\031')
 end
 local function noteContext(box)
  if not box or not OddJobsFrame or P.auctionOpen or InCombatLockdown() or P.tvActionFailed or P:TradeActive()
   or not usable(box) or not box.GetParent or box:GetParent()~=page(OddJobsFrame)
   or not box:IsObjectType('EditBox') or box:IsPassword() or box:IsNumeric() or box:IsMultiLine()
   or P:FieldWriteLocked(box) or not box:GetScript('OnTextChanged') then return end
  local p=box:GetParent()
  if p.postBtn and p.note==box then return 'request/'..context(p) end
  for i,slot in ipairs(p.slots or {}) do
   if slot.note==box then return 'offer/'..i..'/'..context(slot) end
  end
 end
 function P:AddonNoteContext(box)
  if not shown(OddJobsFrame) then return end
  local ok,value=pcall(noteContext,box)
  if ok then return value end
 end
 function P:CheckAddonNote(field,text)
  if self:AddonNoteContext(field.box)~=field.context or text:find('[%c|]') or #text:gsub('[\128-\191]','')>60 then
   self:VoiceChannelNotice('Check the service and use up to 60 plain characters.');return false
  end
  return true
 end
 function P:CommitAddonNote(field)
  local b=field.box
  if not field.context or self:AddonNoteContext(b)~=field.context then return end
  -- Odd Jobs ignores SetText changes when updating its local form model.
  local ok=pcall(b:GetScript('OnTextChanged'),b,true)
  if ok and field.returnToAddon and self:AddonNoteContext(b)==field.context then
   self:ResumeAddonNavigation(field.returnToAddon,b)
  end
  self:VoiceChannelNotice(ok and 'Note updated. Review it in Odd Jobs.' or 'Check the note in Odd Jobs.')
  return ok
 end
 local function blocked()
  local box=GetCurrentKeyBoardFocus()
  -- Odd Jobs focuses its own numeric edit as soon as its price popup opens.
  -- Keep Back available there without taking input from any other edit box.
  local ownPrice=box and P.addonNav and P.addonNav.root.f==OddJobsFrame
   and shown(OddJobsPriceFrame) and box==OddJobsPriceFrame.edit
  if InCombatLockdown() or P.auctionOpen or P:AuctionReturning() or P:TradeActive() or P.tvActionFailed or P:StudioModal()
   or P.voiceCapture or P.voiceField or P.voiceProbeToken or P.numberInputSuspended or P.padInactive
   or (box and not ownPrice) or CursorHasItem and CursorHasItem()
   or AuctionHouseFrame and AuctionHouseFrame:IsVisible() or GameMenuFrame and GameMenuFrame:IsVisible() then return true end
  for i=1,4 do
   local f=_G['StaticPopup'..i]
   if f and f:IsVisible() then return true end
  end
 end
 local function roots()
  local list={}
  for _,pair in ipairs(windows) do
   local f=_G[pair[1]]
   if shown(f) then list[#list+1]={f=f,label=pair[2],name=pair[1]} end
  end
  return list
 end
 function P:AddonShortcut()
  if self.searchField or self.inviteReady or self.invitePicking or self.bagLinks or self.auctionOpen then return end
  local found=false
  for _,v in ipairs(windows) do if shown(_G[v[1]]) then found=true;break end end
  if not found then return end
  local ok,busy=pcall(blocked)
  if ok and not busy then return 'Navigate' end
 end
 local function rect(f)
  local x,y,w,h=f:GetRect()
  if not x or not y or not w or not h or w<5 or h<5 then return end
  local s=f:GetEffectiveScale()/UIParent:GetEffectiveScale()
  return {b=f,x=(x+w*.5)*s,y=(y+h*.5)*s,w=w*s,h=h*s,scale=s}
 end
 local function layer(state)
  local f=state.root.f
  if _G[state.root.name]~=f or not usable(f) then return end
  if f==OddJobsFrame then
   if shown(OddJobsDropdownPopup) then return OddJobsDropdownPopup end
   if shown(OddJobsPriceFrame) then return OddJobsPriceFrame end
   if shown(OddJobsPlayerMenu) then return OddJobsPlayerMenu end
  end
  return f
 end
 local function identity(f)
  if f:IsObjectType('EditBox') then return P:AddonNoteContext(f),f:GetText() end
  local q=f.req or f:GetParent() and f:GetParent().req
  if type(q)=='table' then return q,q.sender,f:GetScript('OnClick'),f:GetText() end
  if type(f.item)=='table' and f.item.data and f.item.key then
   return f.item.key,f.item.data.name,f:GetScript('OnClick'),f:GetText()
  end
  return f:GetScript('OnClick'),f:GetText()
 end
 local function collect(root)
  local result,seen={},0
  local bounds=rect(root)
  if not bounds then return result end
  local function visit(parent,scroll,depth)
   if depth>12 or seen>1200 then return end
   for _,f in ipairs({parent:GetChildren()}) do
    seen=seen+1
    if seen>1200 then return end
    if usable(f) then
     local pane=scroll
     if f:IsObjectType('ScrollFrame') then pane=rect(f) end
     local edit=f:IsObjectType('EditBox')
     local button=(f:IsObjectType('Button') or f:IsObjectType('CheckButton')) and f:GetScript('OnClick') and f.Click
     if (button or edit and P:AddonNoteContext(f)) and f:IsEnabled() and f:IsMouseEnabled()
      and not f:GetAttribute('type') and not f:GetAttribute('type1') and not f:GetAttribute('macrotext') then
      local node=rect(f)
      if node and math.abs(node.x-bounds.x)<bounds.w/2+4
       and (pane or math.abs(node.y-bounds.y)<bounds.h/2+4) then
       node.scroll=pane;node.edit=edit
       node.off=pane and (math.abs(node.y-pane.y)>pane.h/2 or math.abs(node.x-pane.x)>pane.w/2)
       node.a,node.c,node.click,node.label=identity(f)
       result[#result+1]=node
      end
     end
     if f:GetNumChildren()>0 then visit(f,pane,depth+1) end
    end
   end
  end
  visit(root,nil,0)
  return result
 end
 local directions={PADDLEFT={-1,0},PADDRIGHT={1,0},PADDUP={0,1},PADDDOWN={0,-1}}
 -- Remember a visible control only while it still represents the same
 -- action. Never retain chat text or a request object between visits.
 local remembered=setmetatable({},{__mode='k'})
 local function nextNode(list,from,dir,column)
  local best,score,aligned,alignedScore
  for _,v in ipairs(list) do
   local same=from.scroll and v.scroll and from.scroll.b==v.scroll.b
   if v.b~=from.b and (not v.off or same and dir[2]~=0 and math.abs(v.x-v.scroll.x)<=v.scroll.w/2) then
    local dx,dy=v.x-(column or from.x),v.y-from.y
    local along=dx*dir[1]+dy*dir[2]
    local side=math.abs(dx*dir[2]+dy*dir[1])
    local size=dir[1]==0 and v.w or v.h
    local depth=dir[1]==0 and math.min(from.h,v.h) or math.min(from.w,v.w)
    local drift=math.max(0,side-size*.5)
    local across=dir[1]==0 and from.w or from.h
    local lane=math.min(size,across)
    -- Prefer the next control in the same row/column. A broad list row
    -- underneath several tabs remains reachable from any of those tabs.
    local offset=column and drift or math.max(0,side-math.abs(size-across)*.5)
    if along>depth*.42 and (drift<=along*1.8 or side<=size*.5+6) then
     local cost=along+drift*3+math.min(side,100)*.12+math.min(lane,offset)*1.6
     if not score or cost<score then best,score=v,cost end
     if side<=size*.5+3 and (not alignedScore or cost<alignedScore) then
      aligned,alignedScore=v,cost
     end
    end
   end
  end
  if aligned and alignedScore<=score*2 then return aligned end
  return best
 end
 -- Only dismiss the exact window being navigated. Odd Jobs uses Hide
 -- for its own X. Other recognised roots must opt into Escape dismissal.
 local function closable(state)
  if state.root.f==OddJobsFrame then return true end
  if type(UISpecialFrames)=='table' then
   for _,name in ipairs(UISpecialFrames) do
    if name==state.root.name then return true end
   end
  end
 end
 local function paint(state,v)
  local frame=state.frame
  state.current=v
  local empty=not v
  if empty then
   if state.layer==state.root.f and not closable(state) then return P:StopAddonNavigation() end
   v=rect(state.layer)
   if not v then return P:StopAddonNavigation() end
  elseif state.layer==state.root.f then
   remembered[state.layer]=not v.edit and not v.b.req and type(v.a)~='table'
    and {b=v.b,a=v.a,c=v.c,at=GetTime()} or nil
  end
  frame:ClearAllPoints()
  frame:SetSize(v.w+6,v.h+6)
  frame:SetPoint('CENTER',UIParent,'BOTTOMLEFT',v.x,v.y)
  local title=state.root.label
  local back=state.layer~=state.root.f and 'Back' or closable(state) and 'Close' or 'Exit navigation'
  local sony=P:ControllerBindingMode()=='sony'
  local selectHint=empty and '' or '     D-pad  Move     '..(sony and 'Cross' or 'A')..(v.edit and '  Type' or '  Select')
  frame.caption:SetText(title..selectHint..'     '..(sony and 'Circle' or 'B')..'  '..back
   ..(state.multiple and (sony and '     L1/R1  Window' or '     LB/RB  Window') or ''))
  frame:Show()
 end
 local function focus(state,v)
  local pane=v.scroll
  if pane then
   local s=pane.b
   local top=v.y+v.h/2-pane.y-pane.h/2
   local bottom=v.y-v.h/2-pane.y+pane.h/2
   local delta=top>0 and top or bottom<0 and bottom or 0
   if math.abs(delta)>.25 then
    local before=s:GetVerticalScroll()
    local at=math.max(0,math.min(s:GetVerticalScrollRange(),before-delta/pane.scale))
    s:SetVerticalScroll(at)
    v.y=v.y+(at-before)*pane.scale
   end
   if math.abs(v.y-pane.y)>pane.h/2 or math.abs(v.x-pane.x)>pane.w/2 then
    return P:StopAddonNavigation()
   end
  end
  paint(state,v)
 end
 local function locate(state)
  local root=layer(state)
  if not root then return end
  if state.layer~=root then
   if state.layer then state.recall=nil end
   state.layer=root;state.press=nil;state.current=nil;state.back=nil
   state.repeatKey=nil;state.returnStep=nil;state.column=nil
  end
  local list=collect(root)
  local best,nearest
  local saved=state.saved[root]
  for _,v in ipairs(list) do
   if not v.off then
    if state.current and v.b==state.current.b or not state.current and saved==v.b then return v,list end
    if state.current then
     local old=state.current
     local distance=(v.x-old.x)^2+(v.y-old.y)^2
     if not nearest or distance<nearest then best=v;nearest=distance end
    elseif not saved and state.recall and state.recall.b==v.b and state.recall.a==v.a and state.recall.c==v.c then
     return v,list
    end
    if root==OddJobsFrame and not state.current and not saved and not v.edit
     and (v.b:GetText() or ''):match('^Providers') then best=v;nearest=0 end
    if not nearest and (not best or v.y>best.y+10 or math.abs(v.y-best.y)<=10 and v.x<best.x) then best=v end
   end
  end
  return best,list
 end
 function P:StopAddonNavigation()
  local state=self.addonNav
  if not state then return end
  self.addonNav=nil
  state.frame:Hide()
  if not InCombatLockdown() then pcall(state.frame.EnableGamePadButton,state.frame,false) end
 end
 -- While Select is held, even a temporary disappearance or a recycled row
 -- invalidates that press. A later release must never activate a new action.
 local function sameControl(v,old)
  return old and v and v.b==old.b and v.a==old.a and v.c==old.c and v.click==old.click and v.label==old.label
   and math.abs(v.x-old.x)<2 and math.abs(v.y-old.y)<2 and math.abs(v.w-old.w)<2 and math.abs(v.h-old.h)<2
 end
 local function heldControl(state)
  if layer(state)~=state.layer or blocked() then return false end
  local pressed=state.press
  if not pressed then return true end
  local f=pressed.b
  if not usable(f) or not f:IsEnabled() or not f:IsMouseEnabled()
   or f:GetAttribute('type') or f:GetAttribute('type1') or f:GetAttribute('macrotext') then return false end
  local v=rect(f)
  if not v then return false end
  v.a,v.c,v.click,v.label=identity(f)
  return sameControl(v,pressed)
 end
 local function update(state,key,release)
  if P.open or blocked() then return P:StopAddonNavigation() end
  local root=layer(state)
  if not root then return P:StopAddonNavigation() end
  if not key and state.current and root==state.layer and usable(state.current.b) then
   local current=state.current
   local r=rect(current.b)
   if r and current.b:IsEnabled() and current.b:IsMouseEnabled() and r.x==current.x and r.y==current.y and r.w==current.w and r.h==current.h then
    local a,c,click,label=identity(current.b)
    if a==current.a and c==current.c and click==current.click and label==current.label then return end
    state.press=nil
   end
  end
  if key=='PAD2' then
   state.press=nil;state.repeatKey=nil
   if not release then
    state.back=root==state.layer and root or nil
    return
   end
   local same=state.back==root and state.layer==root
   state.back=nil
   if not same then
    key=nil
   elseif root==state.root.f then
    local close=closable(state)
    P:StopAddonNavigation()
    if close and not P.open and not P.addonNav and not blocked() and layer(state)==root then
     root:Hide()
    end
    return
   else
    root:Hide();key=nil
    if P.addonNav~=state then return end
    if P.open or blocked() then return P:StopAddonNavigation() end
   end
  elseif (key=='PADLSHOULDER' or key=='PADRSHOULDER') and release and root==state.root.f then
   local choices=roots()
   for i,r in ipairs(choices) do
    if r.f==root then state.root=choices[(i-1+(key=='PADLSHOULDER' and -1 or 1))%#choices+1];break end
   end
   state.multiple=#choices>1
  end
  local v,list=locate(state)
  if state.press and not sameControl(v,state.press) then state.press=nil end
  if not v then
   if not layer(state) then return P:StopAddonNavigation() end
   return paint(state,nil)
  end
  if key=='PAD1' then
   state.returnStep=nil;state.repeatKey=nil
   local pressed=state.press
   state.press=nil
   if not release then
    if sameControl(v,state.current) then state.press=v end
   elseif sameControl(v,pressed) then
    if v.edit then
     P:StopAddonNavigation()
     if P:AddonNoteContext(v.b) then
      P:Open(v.b)
      if P.searchField and P.searchField.box==v.b and P.searchField.kind=='addonNote' then
       P.searchField.returnToAddon=state.root
      end
     end
     return
    end
    state.saved[state.layer]=v.b
    v.b:Click('LeftButton')
    if P.addonNav~=state then return end
    if P.open or blocked() then return P:StopAddonNavigation() end
    v=locate(state)
    if not v then
     if not layer(state) then return P:StopAddonNavigation() end
     return paint(state,nil)
    end
   end
  elseif directions[key] and not release then
   state.press=nil
   local dir=directions[key]
   local step=state.returnStep
   local dest
   -- Reverse the last move exactly across uneven rows, even when the
   -- nearest button to the centre of a wide row is a different tab.
   if step and step.to==v.b and step.x==-dir[1] and step.y==-dir[2] then
    for _,candidate in ipairs(list) do
     if not candidate.off and candidate.b==step.b and candidate.a==step.a and candidate.c==step.c
      and (candidate.x-v.x)*dir[1]+(candidate.y-v.y)*dir[2]>0 then dest=candidate;break end
    end
   end
   -- Preserve the original column through multiple full-width rows.
   -- A horizontal move, popup or shifted row starts a new column.
   local column
   if dir[2]~=0 then
    local anchor=state.column
    column=anchor and anchor.layer==state.layer and anchor.b==v.b and anchor.a==v.a and anchor.c==v.c
     and math.abs(v.x-anchor.x)<=v.w*.5 and anchor.x or v.x
   end
   dest=dest or nextNode(list,v,dir,column)
   if dest then
    state.column=column and {x=column,b=dest.b,a=dest.a,c=dest.c,layer=state.layer} or nil
    state.returnStep={x=dir[1],y=dir[2],to=dest.b,b=v.b,a=v.a,c=v.c}
    v=dest
   end
  end
  state.saved[state.layer]=v.b
  focus(state,v)
 end
 local function dispatch(key,up)
  local state=P.addonNav
  if not state then return end
  if not pcall(update,state,key,up) then P:StopAddonNavigation() end
 end
 local function makeFrame()
  local f=P.NewFrame('Frame',nil,UIParent)
  f:Hide();f:SetFrameStrata('TOOLTIP');f:EnableMouse(false)
  for _,edge in ipairs({'TOP','BOTTOM','LEFT','RIGHT'}) do
   local t=f:CreateTexture(nil,'OVERLAY')
   t:SetColorTexture(1,.83,.09,1)
   if edge=='TOP' or edge=='BOTTOM' then
    t:SetHeight(3);t:SetPoint(edge..'LEFT');t:SetPoint(edge..'RIGHT')
   else
    t:SetWidth(3);t:SetPoint('TOP'..edge);t:SetPoint('BOTTOM'..edge)
   end
  end
  local banner=f:CreateTexture(nil,'BACKGROUND')
  banner:SetColorTexture(.025,.02,.055,.93);banner:SetSize(638,30)
  banner:SetPoint('BOTTOM',UIParent,'BOTTOM',0,42)
  f.caption=f:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  f.caption:SetPoint('CENTER',banner,'CENTER')
  f:SetScript('OnGamePadButtonDown',function(_,key)
   local state=P.addonNav
   if not state or state.keys[key] then return end
   state.keys[key]=true
   state.repeatKey=nil
   if directions[key] then state.repeatKey=key;state.delay=.37;state.repeatPress=P:CaptureRepeat(key) end
   if key=='PAD1' or key=='PAD2' or directions[key] then dispatch(key,false) end
  end)
  f:SetScript('OnGamePadButtonUp',function(_,key)
   local state=P.addonNav
   if not state or not state.keys[key] then return end
   state.keys[key]=nil
   if state.repeatKey==key then state.repeatKey=nil end
   if not directions[key] then dispatch(key,true) end
  end)
  f:SetScript('OnUpdate',function(_,dt)
   local state=P.addonNav
   if not state then return end
   if InCombatLockdown() or P.padInactive or P.open or P.auctionOpen or not shown(state.root.f) then return P:StopAddonNavigation() end
   if state.press or state.back then
    local ok,same=pcall(heldControl,state)
    if not ok or not same then state.press=nil;state.back=nil end
   end
   state.elapsed=state.elapsed+dt
   if state.repeatKey then
    state.delay=state.delay-dt
    if state.delay<=0 then
     if not P:RepeatHeld(state.repeatPress) then
      state.keys[state.repeatKey]=nil;state.repeatKey=nil
     else
      state.delay=.115;dispatch(state.repeatKey,false);return
     end
    end
   end
   if state.elapsed>=.16 then state.elapsed=0;dispatch() end
  end)
  return f
 end
 function P:StartAddonNavigation(label)
  if not self.open or self.addonNav or self:AddonShortcut()~=label then return end
  self:Close()
  if self.open or blocked() then return end
  local list=roots()
  if not list[1] then return end
  self:ResumeAddonNavigation(list[1])
 end
 function P:ResumeAddonNavigation(root,button)
  if self.open or self.addonNav or blocked() or _G[root.name]~=root.f or not usable(root.f) then return end
  if not self.addonOutline then self.addonOutline=makeFrame() end
  local f=self.addonOutline
  local recall=remembered[root.f]
  if recall and (button or GetTime()-recall.at>120) then recall=nil end
  self.addonNav={frame=f,keys={},saved={[root.f]=button},root=root,recall=recall,elapsed=0,multiple=#roots()>1}
  local ok,on=pcall(function()
   f:EnableGamePadButton(true)
   return f:IsGamePadButtonEnabled()
  end)
  if ok and on then dispatch() else self:StopAddonNavigation() end
  if not self.addonNav then self:VoiceChannelNotice('No available controls in this window.') end
 end

 -- Discover real launchers at the time of opening. Never guess slash commands
 -- from folder names, enable modules, or invoke a launch action during discovery.
 local aliases={rarescannerldb='rarescanner',atlaslootclassic='atlasloot',gearquestforever='gearquest',dbmcore='dbm',
  gearfinderclassic='gearfinder',waylaidauctionhelper='waylaidhelper',deadlybossmods='dbm',
  foreverdungeonjournal='dungeonjournal',detailsdamagemeter='details',ninjalooterreport='ninjalooter'}
 local captions={oddjobs='Odd Jobs',craftservices='Craft Services',gearfinder='Gear Finder',gearquest='GearQuest',
  gearguide='Gear Guide',waylaidhelper='Waylaid Helper',dungeonjournal='Dungeon Journal',fishingcoach='Fishing Coach',
  foreverprofit='Forever Profit',foreverfishing='Forever Fishing',keeportoss='Keep or Toss',details='Details',
  dbm='DBM',atlasloot='AtlasLoot',ninjalooter='Ninja Looter',dungeonnav='Dungeon Nav'}
 local function plain(s)
  if type(s)~='string' or issecretvalue and issecretvalue(s) then return '' end
  return (s:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('[%c|]',''):match('^%s*(.-)%s*$'))
 end
 local function key(s)
  local id=plain(s):lower():gsub('[%s%p]','')
  return aliases[id] or id
 end
 local function texture(v)
  if issecretvalue and issecretvalue(v) then return end
  local n=tonumber(v)
  if n and n>0 then return n end
  if type(v)=='string' and v~='' and not n and not v:find('[%c|]') then return v end
 end
 local function library(name)
  if not LibStub then return end
  local ok,lib=pcall(function() return LibStub:GetLibrary(name,true) end)
  if ok then return lib end
 end
 -- Explicit, source-checked alternatives for addons with no general launcher,
 -- or where the minimap button can run a different user-configured command.
 local commands={
  {'HeadHunter','HEADHUNTER','/hh',''},
  {'CraftServices','CRAFTSERVICES','/cs','show','Requests'},
  {'AtlasLootClassic','ATLASLOOT','/atlasloot',''},
  {'OneForAll','ONEFORALL','/oneforall',''},
  {'GearGuide','GEARGUIDE','/gearguide','browse'},
  {'Coinwarden','COINWARDEN','/coinwarden',''},
  {'MapWise','FOREVERATLAS','/mapwise','standalone'},
  {'NinjaLooterReport','NINJALOOTERREPORT','/nlr','config','Settings'},
  {'GTFO','GTFO','/gtfo','options','Settings'},
  {'Auctionator','Auctionator','/auctionator','config','Settings'},
  {'Spoken','SPOKEN','/spoken','settings','Settings'},
  {'GearQuestForever','GEARQUEST','/gearquest',''},
  {'BigWigs','BigWigs','/bw','','Settings'},
 }
 local rightButton={bigwigs=true,waylaidhelper=true}
 local options={craftservices=true,dbm=true,bigwigs=true,details=true}
 local function active(id)
  for _,v in ipairs(windows) do
   if key(v[2])==id and shown(_G[v[1]]) then return {name=v[1],label=v[2],f=_G[v[1]]} end
  end
 end
 local compact={waylaidhelper='Waylaid',craftservices='Crafting',dungeonjournal='Journal',
  foreverfishing='Fishing',foreverprofit='Profit',fishingcoach='Fish Coach',ninjalooter='Ninja Loot'}
 local function catalog()
  local map,list={},{}
  local api=C_AddOns or {}
  local info,count=api.GetAddOnInfo or GetAddOnInfo,api.GetNumAddOns or GetNumAddOns
  local meta,loaded=api.GetAddOnMetadata or GetAddOnMetadata,api.IsAddOnLoaded or IsAddOnLoaded
  local function add(name,label,icon,fn,run,mode)
   local id=key(name)
   if id=='' or id=='padchat' or id=='padchatr3trace' or type(fn)~='function' then return end
   local art=texture(icon)
   if map[id] then
    if not map[id].icon then map[id].icon=art end
    return
   end
   local text=captions[id] or plain(label)
   if text=='' then text=plain(name) end
   if mode=='Launcher' and options[id] then mode='Settings' end
   local item={id=id,label=short(text,48),icon=art,fn=fn,run=run,mode=mode or (options[id] and 'Settings' or 'Open')}
   map[id]=item;list[#list+1]=item
  end
  local function enabled(name) return not loaded or loaded(name) end
  local function metadata(name,field) return meta and meta(name,field) end
  local function fromToc(name,title)
   if not name or not enabled(name) then return end
   local callback=metadata(name,'AddonCompartmentFunc')
   -- Only take an addon-specific export. Never resolve a global WoW command.
   if type(callback)~='string' or not callback:match('^[%w_]+$') then return end
   local id=key(name)
   local prefix=key(name:match('^[^_%-]+'))
   if not (id=='details' and callback=='Details_OpenDefaultOptionsWindow')
    and (#prefix<3 or key(callback):sub(1,#prefix)~=prefix or not callback:lower():find('compartment',1,true)) then return end
   local fn=_G[callback]
   add(name,title,metadata(name,'IconTexture'),fn,function()
    fn(name,rightButton[id] and 'RightButton' or 'LeftButton')
   end)
  end
  if count and info and meta then
   local ok,n=pcall(count)
   if ok and type(n)=='number' then
    for i=1,n do
     local read,name,title=pcall(info,i)
     if read then
      if type(name)=='table' then name,title=name.name,name.title end
      pcall(fromToc,name,title)
     end
    end
   end
  end
  -- Some clients hide the compartment metadata but retain the export.
  for _,name in ipairs({'OddJobs','CraftServices','DungeonNav','ForeverDungeonJournal','GearFinderClassic','Grudgekeeper',
    'Herbsense','KeepOrToss','FishingCoach','WaylaidHelper','RareScanner','ForeverProfit','OpenMap','Details'}) do
   local addon=name
   local fn=_G[addon=='Details' and 'Details_OpenDefaultOptionsWindow' or addon..'_OnAddonCompartmentClick']
   if type(fn)=='function' then
    pcall(function()
     if enabled(addon) then
      add(addon,addon,metadata(addon,'IconTexture'),fn,function()
       fn(addon,rightButton[key(addon)] and 'RightButton' or 'LeftButton')
      end)
     end
    end)
   end
  end
  for _,v in ipairs(commands) do
   local name,token,slash,arg,mode=unpack(v)
   local fn=SlashCmdList and SlashCmdList[token]
   if type(fn)=='function' and plain(_G['SLASH_'..token..'1']):lower()==slash then
    pcall(function()
     if not enabled(name) then return end
     local function openCommand() fn(arg) end
     -- The default compartment entry opens configuration. Prefer the live board.
     if name=='CraftServices' and map.craftservices then
      local item=map.craftservices
      item.fn,item.run,item.mode=fn,openCommand,mode
     else add(name,name,metadata(name,'IconTexture'),fn,openCommand,mode) end
    end)
   end
  end
  local db=library('LibDBIcon-1.0')
  local function broker(name,obj)
   if not obj or obj.type~='launcher' or type(obj.OnClick)~='function' or key(name)=='spoken' then return end
   local button=db and db.GetMinimapButton and db:GetMinimapButton(name)
   local fn=obj.OnClick
   add(name,obj.label or name,obj.icon,fn,function()
    fn(button or P.frame,rightButton[key(name)] and 'RightButton' or 'LeftButton')
   end,'Launcher')
  end
  if db and db.GetButtonList then
   pcall(function()
    for _,name in ipairs(db:GetButtonList()) do
     local b=db:GetMinimapButton(name)
     if b then pcall(broker,name,b.dataObject) end
    end
   end)
  end
  local ldb=library('LibDataBroker-1.1')
  if ldb and ldb.DataObjectIterator then
   pcall(function()
    for name,obj in ldb:DataObjectIterator() do pcall(broker,name,obj) end
   end)
  end
  local entries=AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons
  if type(entries)=='table' then
   for _,data in ipairs(entries) do
    pcall(function()
     local name,fn=plain(data.text),data.func
     if data.disabled or data.isTitle or name=='' or key(name)=='spoken' or data.hasArrow then return end
     add(name,name,data.icon,fn,function()
      fn(P.frame,nil,nil,nil,rightButton[key(name)] and 'RightButton' or 'LeftButton')
     end,'Launcher')
    end)
   end
  end
  for _,r in ipairs(roots()) do
   local root=r
   add(r.label,r.label,nil,P.ResumeAddonNavigation,function() P:ResumeAddonNavigation(root) end,'Navigate')
  end
  for _,item in ipairs(list) do
   if active(item.id) then item.mode='Navigate' end
  end
  table.sort(list,function(a,b)
   if (a.id=='oddjobs')~=(b.id=='oddjobs') then return a.id=='oddjobs' end
   return a.id<b.id
  end)
  return list,map
 end
 local function available()
  return not P.addonNav and not P.searchField and not P.inviteReady and not P.invitePicking
   and not P.bagLinks and not P.order and not P.voiceDraft and not blocked()
 end
 function P:CanLaunchAddons()
  if not self.open or not (OddJobs_OnAddonCompartmentClick or C_AddOns and C_AddOns.GetNumAddOns
   or GetNumAddOns or LibStub or AddonCompartmentFrame) then return end
  local ok,ready=pcall(available)
  return ok and ready
 end
 local function activate(t,item)
  if P.tool~=t or not P:CanLaunchAddons() then return end
  if IsShiftKeyDown and IsShiftKeyDown() or IsAltKeyDown and IsAltKeyDown() or IsControlKeyDown and IsControlKeyDown() then
   P:VoiceChannelNotice('Release modifiers before choosing an addon.');return
  end
  local ok,_,map=pcall(catalog)
  local now=ok and map[item.id]
  if not now or now.fn~=item.fn or now.mode~=item.mode then
   P:CloseTools();P:VoiceChannelNotice('Launchers changed. Open AddOns again.');return
  end
  local root=active(item.id)
  P:Close()
  if P.open or not available() then return end
  if root then return P:ResumeAddonNavigation(root) end
  if not pcall(now.run) then P:VoiceChannelNotice('Could not open '..item.label..'. Check its own shortcut.');return end
  -- Some addons build their frame on first use. Allow layout to settle before
  -- looking for controls and never attach to another window as a fallback.
  local visit=P.addonWheelVisit
  local function resume()
   if visit~=P.addonWheelVisit or P.open or not available() then return end
   local r=active(item.id)
   if r then P:ResumeAddonNavigation(r) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(.1,resume) else resume() end
 end
 function P:AddonWheel(list,pageNumber,back)
  if not self:CanLaunchAddons() then return end
  if not list then
   local ok,result=pcall(catalog)
   if not ok or #result==0 then self:VoiceChannelNotice('No addon launchers available.');return end
   list=result
  end
  self.addonWheelVisit=(self.addonWheelVisit or 0)+1
  local pages=math.ceil(#list/6)
  local pageNo=pageNumber or 1
  -- Distribute evenly so a seventh launcher never ends up alone.
  local extra=#list%pages
  local base=math.floor(#list/pages)
  local size=base+(pageNo<=extra and 1 or 0)
  local first=(pageNo-1)*base+math.min(extra,pageNo-1)+1
  local state={list=list,page=pageNo,pages=pages}
  local rows={addonWheel=state}
  for i=first,math.min(#list,first+size-1) do
   local item=list[i]
   local row=entry(item.label,function()
    local t=P.tool
    if t and t.addonWheel==state then activate(t,item) end
   end)
   row.wheelName=compact[item.id] or item.label
   row.wheelCaption=short(row.wheelName,12)
   row.addonIcon=item.icon or (item.id=='coinwarden' and 'Interface\\Icons\\INV_Misc_Coin_01' or 'Interface\\Icons\\INV_Misc_Book_09')
   row.tip=item.mode
   rows[#rows+1]=row
  end
  self:Tools('AddOns',rows,true,back)
 end
end

P.toolModules=nil
