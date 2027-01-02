"""Run Lua through the release TOC mocks with no live client."""
from pathlib import Path
def insert(file,marker,extra):
 src=Path(__file__).with_name(file)
 body=src.read_text(encoding='utf-8-sig')
 assert body.count(marker)==1
 exec(compile(body.replace(marker,marker+'\n'+extra),str(src),'exec'),{'__file__':str(src)})
insert('test-friend-whispers.py',"assert(P:VoiceDestination()=='/w Beta-Realm' and not P.tool and sent==0)",r"""
local function quick(i)
 P:QuickMenu();P.tool.index=i;P:Act('select')
end
quick(10);assert(P.tool.items[1].label:match('Beta') and #P.tool.items==2)
P:Act('close');assert(P.tool.title=='Quick messages');P:Act('close')
local history=P.sentDrafts
P.sentDrafts={{route='different',text='secret text'},{route=P.displayRoute,text='bring sungrass'}}
quick(9);assert(#P.tool.items==1 and P.tool.items[1].label=='bring sungrass')
P:Act('select');assert(P:GetText()=='bring sungrass' and sent==0)
P:SetText('bring ');P:Refresh();assert(P.model.rows[1][1].label=='sungrass')
P:SetText('se');P:Refresh();assert(P.model.rows[1][1].label~='secret')
P:SetText('');P.sentDrafts=history
P:RememberIncomingVoiceWhisper(nil,'BN_WHISPER',12)
quick(10);assert(#P.tool.items==3)
bn[2].battleTag='Changed#9';P.tool.index=2;P:Act('select')
assert(P.tool.title=='Recent friends' and #P.tool.items==2 and P:VoiceDestination()=='/w Beta-Realm')
P:CloseTools();bn[2].battleTag='Alpha#5';P.voiceRecentWhispers={}
""")
insert('test-menu-polish.py',"P:UXFocus(P.voicePad)\nassert(P.voiceInfo:GetText():find('Hold L2, then press R3.',1,true))",r"""
local scale
function P.optionsFrame:SetScale(s) scale=s end
P.pendingAppearance.keyboardSize=1.3;P:UXRefresh()
assert(P.keyScale.text:GetText():find('TV mode') and scale>1 and scale<=1.3)
P.pendingAppearance.keyboardSize=1;P:UXRefresh();assert(scale==1)
P:UXSetPage('Appearance')
local before=P:AppearanceSettings().keyboardSize
local mock=getmetatable(P.optionsFrame)
function mock:SetOrientation(o) self.orientation=o end
function mock:SetMinMaxValues(a,b) self.lo=a;self.hi=b end
function mock:SetValueStep(step) self.step=step end
function mock:SetObeyStepOnDrag(snap) self.snap=snap end
function mock:SetThumbTexture(t) self.thumb=t end
function mock:SetValue(v) self.value=v;self.scripts.OnValueChanged(self,v) end
P.keyScale.scripts.OnClick(P.keyScale)
local slider=P.sizeSlider
assert(slider.snap and slider.lo==1 and slider.hi==5 and slider.step==1 and slider.orientation=='HORIZONTAL')
assert(slider.value==3 and P.uxModal.step==3)
P:UXAction('left');P:UXAction('left');P:UXAction('left');assert(P.uxModal.step==1)
P:UXAction('close');assert(not slider:IsShown() and P.pendingAppearance.keyboardSize==1)
for i,n in ipairs({10,8,7,5,4}) do
 P.keyScale.scripts.OnClick(P.keyScale)
 slider:SetValue(i)
 assert(slider.count.text:find(n..' recipes, '..(n-2)..' ingredients',1,true))
 assert(P.pendingAppearance.keyboardSize==P.uiSizes[i==1 and 3 or i-1])
 P:UXAction('activate')
 assert(not P.uxModal and not slider:IsShown() and scale==math.min(P.uiSizes[i],(1024-24)/780) and P:AppearanceSettings().keyboardSize==before)
end
P.keyScale.scripts.OnClick(P.keyScale);P:UXAction('right');assert(P.uxModal.step==5)
P:UXAction('left');assert(P.uxModal.step==4)
P:UXAction('close');assert(P.pendingAppearance.keyboardSize==1.3)
P.pendingAppearance.keyboardSize=1;P:UXSetPage('Controls');P:UXFocus(P.voicePad)
""")
insert('test-studio.py',"P:Open();assert(P.open)",r"""
local old=P.db.appearance
P.db.appearance={keyboardSize=1.3}
local hint,preview
function P.hint:SetFont(f,s,...) hint=s end
function P.preview:SetFont(f,s,...) preview=s end
function GetBindingText() return '|A:pad-button:0:0|a' end
P:PlaceKeyboard();assert(P.tvMode and hint==17 and preview==20 and P:PadGlyph('PAD1','X')=='|A:pad-button:20:20|a')
P.db.appearance=old;P:PlaceKeyboard();assert(not P.tvMode and hint==15 and preview==18 and P:PadGlyph('PAD1','X')=='|A:pad-button:0:0|a')
GetBindingText=nil
local saved=P.voiceLastChannel
P.voiceLastChannel={chatType='CHANNEL',trade=true};assert(P:NewModel('bu'):Rows()[1][1].word=='buying')
P.voiceLastChannel={chatType='PARTY'};assert(P:NewModel('pu'):Rows()[1][1].word=='pull')
P.voiceLastChannel=saved
""")
insert('test-auction-navigation.py',"assert(P.searchField and P.model.auction and P.model.rows[1][1].label=='Auction wheel')",r"""
P:RememberAuctionSearch('Silver Ore')
P:SetText('si');P:Refresh()
assert(P.model.rows[5][8].action=='ahComplete' and P.auctionPick:IsShown())
assert(P.auctionPick.text:GetText()=='Silver Ore' and P.keyboardHint.text:find('Matches'))
local x,w=P.model:KeyGeometry(5,8);assert(x+w/2<=761)
P.model.row=5;P.model.col=8;P:Act('select')
assert(P:GetText()=='Silver Ore' and b.text=='' and not P.model.completion)
P:SetText('');P.model.row=1;P.model.col=1;P:Refresh()
""")
print('PASS context, recent messages, identity checks, TV mode, completion and draft-only editing')

