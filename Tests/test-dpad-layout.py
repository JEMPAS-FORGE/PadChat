"""Check real menu handlers with uneven grids, centred keys, and short pages."""
from pathlib import Path
fixture=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:ShowOptions();P:UXSetPage('Help')
P.nativeNav.scripts.OnClick();assert(P.db.nativeNavOff and not P:UXDirty())
P.nativeNav.scripts.OnClick();assert(not P.db.nativeNavOff)
local entries={}
for i=1,14 do entries[i]={label='choice '..i,value=i} end
P:UXPick('choices',entries,6,function()error('must not activate')end)
for _,a in ipairs({'left','right','right','right','left'}) do P:UXAction(a) end
assert(P.uxPicker.selected==12)
P:UXAction('left');assert(P.uxPicker.selected==6)
P:UXAction('close');P:UXAction('close')
P:Open()
local m=P.model
for _,mode in ipairs({'chat','auction','mail','numeric'}) do
 local k=P:NewModel('')
 k.numeric=mode=='numeric';k.search=mode~='chat';k.auction=mode=='auction';k.mailRecipient=mode=='mail'
 k:Rows({})
 for r=1,5 do for c=1,#k.rows[r] do
  for _,d in ipairs({-1,1}) do
   k.navX=nil;k.row=r;k.col=c
   local before=k:KeyGeometry(r,c)
   k:Move(0,d)
   if k.row~=r then
    local gap=math.abs(k:KeyGeometry(k.row,k.col)-before)
    for j=1,#k.rows[k.row] do assert(gap<=math.abs(k:KeyGeometry(k.row,j)-before)+.001) end
    k:Move(0,-d);assert(k.row==r and k.col==c)
   end
  end
 end end
end
for count=1,23 do
 local a={}
 for j=1,count do a[j]={label='key '..j,run=function() error('no selection') end} end
 P:Tools('rows',a)
 local t=P.tool
 for j=1,count do
  for _,dir in ipairs({'left','right','up','down'}) do
   t.index=j;P:ToolAction(dir)
   if dir=='left' then assert(t.index==(j%2==0 and j-1 or j))
   elseif dir=='right' then assert(t.index==(j%2==1 and j<count and j+1 or j))
   elseif dir=='up' then assert(t.index==(j>2 and j-2 or j))
   else assert(t.index==(j+2<=count and j+2 or j)) end
  end
 end
 if count>10 then t.index=10;P:ToolAction('suggest');P:ToolAction('channel');assert(t.index==10) end
 P:CloseTools()
end
""")
print('PASS all directions on menus of 1-23 items, keyboard geometry, page return and native navigation toggle')

