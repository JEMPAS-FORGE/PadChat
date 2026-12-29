"""Drive title buttons, keyboard shortcuts and Materials using the real PadChat handlers."""
from pathlib import Path
src=Path(__file__).with_name('test-options-experience.py')
env={'__file__':str(src)}
exec(src.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
env['l'].execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
P:Open();P:SetText('test draft')
local function tap(key)
 local button=P.buttons[key]
 button.scripts.OnClick(button,'LeftButton',true)
 button.scripts.OnClick(button,'LeftButton',false)
end
local m=P.model
m.row=2;m.col=5;P:Refresh()
tap('PADDUP');assert(m.row==1 and not P.topKey)
local col=m.col
tap('PADDUP');assert(P.topKey=='draft' and not P.repeatAction)
tap('PADDUP');assert(P.topKey=='options' and not P.repeatAction)
tap('PADDLEFT');assert(P.topKey=='channels')
tap('PAD1');assert(P.tool and P.tool.wheel)
tap('PAD2');assert(not P.tool and P:GetText()=='test draft')
P.destinationButton.scripts.OnClick(P.destinationButton);assert(P.tool and P.tool.wheel)
tap('PAD2');assert(not P.tool and P:GetText()=='test draft')
m.row=1;m.col=col;tap('PADDUP');tap('PADDUP');assert(P.topKey=='options')
tap('PADDRIGHT');assert(P.topKey=='close')
tap('PADDDOWN');assert(P.topKey=='draft')
tap('PADDDOWN');assert(not P.topKey and m.row==1 and m.col==col)
tap('PADDUP');tap('PAD2');assert(not P.topKey and P.open)
tap('PADDUP');tap('PADDUP');tap('PAD1')
assert(P.uxPage=='Basics' and P.optionsFrame:IsShown() and not P.open and P:GetText()=='test draft')
P:UXAction('down');assert(P.uxControls[P.uxIndex]==P.quickBind)
P:UXAction('right');assert(P.uxControls[P.uxIndex]==P.quickSetup)
P:UXAction('down');assert(P.uxControls[P.uxIndex]==P.quickDelivery)
P:UXAction('activate');assert(P.uxModal and P.uxModal.kind=='picker')
P:UXAction('close');assert(not P:UXDirty())
P:UXSetPage('Basics')
P.optionActions.PADDRIGHT.scripts.OnClick();P.optionActions.PAD1.scripts.OnClick()
assert(P.uxPage=='Controls')
P.optionActions.PADDRIGHT.scripts.OnClick();P.optionActions.PAD1.scripts.OnClick()
assert(P.uxPage=='Voice')
P.optionActions.PAD2.scripts.OnClick()
P:Open();assert(not P.topKey)
P:Act('up');P:Act('up');P:Act('up')
assert(P.topKey=='options')
P.keys[2][2].scripts.OnClick()
assert(not P.topKey and P.open and P:GetText():find('w'))
P:Act('up');P:Act('up');P:Act('up');P:Act('right');P:Act('select')
assert(not P.open and not P.topKey)
""")
src=Path(__file__).with_name('test-recipe-book.py')
body=src.read_text(encoding='utf8').split("local t=P.tool")[0]
body=body.replace('1,nil,3','1,nil,nil').replace('local known={','local known={[2550]=true,[2538]=true,')
body+=r"""
P:Close()
local mt=getmetatable(P.frame)
function mt:EnableGamePadButton(v) self.enabled=v end
function mt:IsGamePadButtonEnabled() return self.enabled end
function mt:SetTexCoord(...) end
P.nativeIsolation=true
PadChat_Toggle()
local function edge(k,dir) local s=P.browseInput;s.scripts['OnGamePadButton'..dir](s,k) end
local function key(k) edge(k,'Down');edge(k,'Up') end
local function up() key('PADDUP') end
local function ok() key('PAD1') end
local function back() key('PAD2') end
local function right() key('PADDRIGHT') end
local function down() key('PADDDOWN') end
local m=P.model
assert(m.row==1 and m.col==1)
right();right();down()
edge('PADDUP','Down')
clock=clock+1;P.frame.scripts.OnUpdate(P.frame,.05)
assert(not P.repeatAction and not P.topKey)
edge('PADDUP','Up')
assert(m.row==1 and m.rows[1][m.col].action=='ahWheel')
edge('PAD1','Down');up();edge('PAD1','Up')
assert(P.topKey=='options' and not P.tool and P.optionsButton.pcTrim.pcDesign=='k100Gold')
right();assert(P.closeButton.pcTrim.pcDesign=='k100Gold')
key('PADFORWARD');assert(P.open and b.text=='')
down();assert(not P.topKey and m.col==1)
P:ShoppingList(false);assert(P.tool.auction=='ahList')
up();assert(P.topKey=='missing');up();assert(P.topKey=='options')
back();assert(P.tool.auction=='ahList' and not P.topKey)
back();assert(not P.tool and m.row==1 and m.col==1)
ok();P:ToolStick(-1,0);ok()
local t=P.tool;local book=t.book
assert(book and book.row==1)
up();assert(P.topKey=='tab1' and not P.repeatAction)
up();assert(P.topKey=='plan')
if P.searchField.market then up();assert(P.topKey=='delete') end
up();assert(P.topKey=='options')
if P.searchField.market then down();assert(P.topKey=='delete') end
down();assert(P.topKey=='plan')
down();assert(P.topKey=='tab1')
down();assert(not P.topKey and book.row==1)
up();up();if P.searchField.market then up() else key('PADDLEFT') end;ok();assert(book.group==2 and not P.topKey)
up();up();if P.searchField.market then up() else key('PADDLEFT') end;ok();assert(book.group==1)
up();up();right();if P.searchField.market then right() end;ok();assert(book.state.pins[book.items[book.row].id])
up();right();ok();assert(book.tab==2 and not P.topKey)
up();key('PADFORWARD');assert(book.edit==1);back()
up();up();ok();assert(book.edit==1 and not P.topKey)
up();assert(book.edit==2);local edited=book.items[book.row].id;ok();assert(book.state.plan[edited]==2);if P.searchField.market then assert(P.tool.book.right);P:ShoppingList(false) end;assert(P.tool.planCount==1)
up();up();right();ok()
assert(not P.open and b.text=='' and P:GetText()=='old draft')
assert(attempts==0 and #sent==initial and #deliveries==0)
\"\"\")
"""
exec(compile(body+'"""'+chr(10)+src.read_text().splitlines()[-2],str(src),'exec'),{'__file__':str(src)})
print('PASS keyboard and private AH D-pad, header, settings, recipe navigation and plan, mixed mouse and stale input')
