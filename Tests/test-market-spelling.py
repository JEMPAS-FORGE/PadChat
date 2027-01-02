"""Exercise item suggestions and simulated voice handoff without game, mic or live inputs."""
from pathlib import Path
src=Path(__file__).with_name("test-shopping-list.py")
g={"__file__":str(src)}
exec(src.read_text().split("\ncases={")[0],g)
setup=g["setup"]+"""
local function hold()
 edge('PAD4','Down');clock=clock+.6;edge('PAD4','Up')
end
local function returnToSearch()
 hit('PAD2');assert(P.tool.auctionWheel)
 spoke(0,1,'Market');assert(P.searchField.market and not P.tool)
end
local function words(s)
 market();P:RememberAuctionSearch('Sungrass');P:SetText(s)
end
local function wire(s)
 P:PrepareVoiceProbe();P:PTTReleaseFocus();P:PreparePTT()
 local token=P.directVoiceToken
 local command=P:VoiceTransportDestination()
 assert(token and command:match('^/search '))
 local body=command..string.char(10)..s
 local a,b=1,0
 for i=1,#body do a=(a+body:byte(i))%65521;b=(b+a)%65521 end
 local escaped=s:gsub('[^a-zA-Z0-9._~-]',function(c) return string.format('%%%02X',c:byte()) end)
 local packet='PCVD1;45;'..token..';'..command..';'..escaped..';'..string.format('%.0f',65536*b+a)
 P:ReceiveDirectVoice(packet)
 assert(P.directVoicePending);P:PTTReleaseFocus()
end
"""
cases={
 'no professions':"""C_TradeSkillUI=nil;market();P:SetText('shadowfa')
 assert(P.auctionPick:IsShown() and P.auctionPick.text.text=='Shadowfang')
 hold();assert(P.tool.auction=='ahMatches' and P.tool.items[1].price=='Item index')
 hit('PAD1');assert(P:GetText()=='Shadowfang' and not P.auctionPick:IsShown())
 P:Edit('undo');assert(P:GetText()=='shadowfa' and P.auctionPick:IsShown())""",
 'word starts':"""market();P:SetText('arc cry');assert(P.model.completion=='Arcane Crystal')
 P:SetText('hea pot');assert(P.model.completion=='Healing Potion')
 P:SetText('strength');local found=false
 for _,v in ipairs(P:AuctionMatches('strength')) do if v.label=='Elixir of Ogre Strength' then found=true end end
 assert(found and P.model.matchCount<=5)
 P:SetText('khadgars wh');assert(P.model.completion=="Khadgar's Whisker")
 P:SetText('tclever');assert(P.model.completion=='SAF-T Clever Dynamite')""",
 'mouse suggestion':"""market();P:NoteInput(false);P:SetText('cryst vial')
 local pick=P.auctionPick;assert(pick:IsShown() and pick.action.text=='Use name')
 pick.scripts.OnMouseDown(pick,'LeftButton');pick.scripts.OnClick(pick,'LeftButton')
 assert(P:GetText()=='Crystal Vial' and not pick:IsShown() and not P.tool)""",
 'mouse stale':"""market();P:SetText('arc cry')
 local pick=P.auctionPick;pick.scripts.OnMouseDown(pick,'LeftButton')
 P:SetText('hea pot');pick.scripts.OnClick(pick,'LeftButton');assert(P:GetText()=='hea pot')""",
 'typing tab':"""market();local input=P.typeBox
 P.typeButton.scripts.OnClick(P.typeButton);assert(focus==input and P:SearchFieldReady())
 input.text='hea pot';input.scripts.OnTextChanged(input,true)
 assert(P.auctionPick:IsShown() and P.auctionPick.action.text:find('Tab') and P:GetText()=='hea pot')
 input.scripts.OnTabPressed(input);assert(not focus and P:GetText()=='Healing Potion' and not P.auctionPick:IsShown())
 P:Edit('undo');assert(P:GetText()=='hea pot' and P.auctionPick:IsShown())""",
 'typing review':"""market();P:BeginPhysicalTyping();local input=P.typeBox
 input.text='runecloth b';input.scripts.OnTextChanged(input,true);input.scripts.OnEnterPressed(input)
 assert(P.open and not focus and P:GetText()=='runecloth b' and P.auctionPick:IsShown() and P.model.matchCount>1)
 local key=P.keys[5][8];key.scripts.OnMouseDown(key,'LeftButton');key.scripts.OnClick(key,'LeftButton')
 assert(P.tool.auction=='ahMatches' and not P.auctionPick:IsShown())""",
 'typing switch to pad':"""market();P:BeginPhysicalTyping();local input=P.typeBox
 input.text='vial';input.scripts.OnTextChanged(input,true);hold()
 assert(not focus and P.tool.auction=='ahMatches' and #P.tool.items==5)
 local chosen=P.tool.items[2].label;hit('PADDDOWN');hit('PAD1')
 assert(not P.tool and P:GetText()==chosen and not focus)""",
 'typing close':"""market();P:BeginPhysicalTyping();local input=P.typeBox
 input.text='arc cry';input.scripts.OnTextChanged(input,true);visit('CLOSED');input.scripts.OnTabPressed(input)
 assert(not focus and not P.open and not P.physicalTyping and P:GetText()=='old draft')""",
 'typing visit change':"""market();P:BeginPhysicalTyping();local input=P.typeBox
 input.text='arc cry';input.scripts.OnTextChanged(input,true);P.auctionVisit=P.auctionVisit+1
 input.scripts.OnTabPressed(input);assert(P:GetText()=='arc cry' and not P:SearchFieldReady())""",
 'native retains focus':"""market();focus=b;P:BeginPhysicalTyping();assert(focus==b and not P.physicalTyping)""",
 'localised names only':"""function GetLocale()return 'deDE' end;market();P:SetText('arc cry')
 assert(not P.model.completion);P:RememberAuctionSearch('Arkanitbarren');P:SetText('arka')
 assert(P.model.completion=='Arkanitbarren')""",
 'no catalogue':"""P.auctionNames=nil;words('sun');assert(P.model.completion=='Sungrass' and P.model.matchCount==1)""",
 'input guards':"""market();for _,s in ipairs({'h','/healing','PCVD1;1;2','|healing','   '}) do assert(#P:AuctionMatches(s)==0) end
 P.searchField.recipeEdit={};assert(#P:AuctionMatches('arc cry')==0)""",
 'dictation and undo':"""planSix();returnToSearch();wire('sun grass.');P:CommitDirectVoice()
 assert(P.pttBox:GetText():find('ISSUED') and P:GetText()=='sun grass' and P.model.completion=='Sungrass')
 P:PTTReleaseFocus();hold();assert(P.tool.auction=='ahMatches' and P.tool.items[1].price=='Shopping List')
 hit('PAD1');assert(P:GetText()=='Sungrass' and not P.tool and P.model.row==1)
 P:Edit('undo');assert(P:GetText()=='sun grass');P:Edit('undo');assert(P:GetText()=='ore')
 P:Edit('redo');assert(P:GetText()=='sun grass');P:Edit('redo');assert(P:GetText()=='Sungrass')""",
 'duplicate':"""market();wire('silver ore');P:CommitDirectVoice();P:CommitDirectVoice()
 assert(#P.model.back==1 and P:GetText()=='silver ore')""",
 'changed field':"""market();wire('silver ore');P:SetText('new');P:CommitDirectVoice();assert(P:GetText()=='new')""",
 'voice marker':"""market();wire('PCVS1;1.2;ready');P:CommitDirectVoice();assert(P:GetText()=='ore')""",
 'slash':"""market();wire('/run bad');P:CommitDirectVoice();assert(P:GetText()=='ore')""",
 'voice switch':"""market();wire('Sungrass');visit('CLOSED');P:CommitDirectVoice();assert(not P.open and P:GetText()=='old draft')""",
 'controller clear undo':"""words('sun');P.model.row=5;P.model.col=4;hit('PAD1');assert(P:GetText()=='')
 P.model.col=7;hit('PAD1');assert(P.tool.title=='Edit draft');for i=1,4 do hit('PADDDOWN') end;hit('PAD1')
 assert(P:GetText()=='sun')""",
 'non ASCII voice':"""market();wire('藥草。');P:CommitDirectVoice();assert(P:GetText()=='藥草')
 P:PTTReleaseFocus();P:Edit('undo');assert(P:GetText()=='ore')""",
 'valid drafts':"""local samples={'药','藥','你好','감사합니다','초대 부탁드려요','遊戲','请组我，谢谢！','請組我，謝謝！','Sungrass','こんにちは','再见','準備好了'}
 market()
 for _,sample in ipairs(samples) do
  assert(not P.InvalidDraft(sample) and P.model:Replace(sample,0,#P:GetText()) and P:GetText()==sample)
  P:Edit('undo');assert(P:GetText()=='ore')
 end""",
 'invalid drafts':"""market();local c=string.char
 for _,bad in ipairs({c(0),c(124),c(31),c(127),c(194,128),c(192,175),c(240,159,152),c(237,160,128),c(226,128,168),c(244,144,128,128),c(128),c(224,128,128),c(226,10,128,160)}) do
  assert(P.InvalidDraft(bad) and P.InvalidDraft(bad,true) and not P.model:Insert(bad) and P:GetText()=='ore')
 end
 assert(P.InvalidDraft(c(10)) and not P.InvalidDraft(c(10),true))""",
 'tap space':"""words('sun');hit('PAD4');assert(P:GetText()=='sun ' and not P.tool)""",
 'one letter':"""words('sungraas');assert(P.model.completion=='Sungrass');hold();hit('PAD1');assert(P:GetText()=='Sungrass')""",
 'transposed':"""words('sungarss');assert(P.model.completion=='Sungrass')""",
 'extra letter':"""words('sunggrass');assert(P.model.completion=='Sungrass')""",
 'omission':"""words('sungras');assert(P.model.completion=='Sungrass')""",
 'punctuation':"""market();P:RememberAuctionSearch("Khadgar's Whisker");P:SetText('khadgars whisker')
 assert(P.model.completion=="Khadgar's Whisker")""",
 'short no guess':"""market();P:RememberAuctionSearch('Ore');P:SetText('Oar');assert(not P.model.completion)""",
 'utf8':"""market();P:RememberAuctionSearch('サン グラス');P:SetText('サングラス')
 assert(P.model.completion=='サン グラス');hold();hit('PAD1');assert(P:GetText()=='サン グラス')""",
 'choice':"""words('su');P:RememberAuctionSearch('Sunflower');P:Refresh()
 assert(P.model.matchCount==5 and P.model.rows[5][8].label=='Matches')
 P.model.row=5;P.model.col=8;hit('PAD1');hit('PADDDOWN');hit('PADFORWARD');assert(P.tool.auction=='ahMatches')
 hit('PAD1');assert(P:GetText()=='Sungrass' and not P.tool)""",
 'open material':"""stock[1]=0;planSix();returnToSearch();P:SetText('sun grass');hold();hit('PAD3')
 assert(P.tool.auction=='ahList' and P.tool.index==2 and P.marketSummary.value.text=='4' and P:GetText()=='sun grass')""",
 'plan changed':"""stock[1]=0;planSix();returnToSearch();P:SetText('sun grass');hold();stock[2]=7;hit('PAD3')
 assert(P.tool.auction=='ahList' and P.tool.review);hit('PAD1');assert(not P.tool.review and #queries==0)""",
 'rank and cap':"""market();for i=1,10 do P:RememberAuctionSearch('Sungrass '..i) end
 P:SearchPins()[1]='Sungrass';P:SetText('sun grass');hold()
 assert(#P.tool.items==5 and P.tool.items[1].label=='Sungrass')""",
 'pin no quantity':"""words('sun');hold();hit('PAD3');assert(P.tool.auction=='ahMatches')""",
 'pins and cancel':"""market();P:SearchPins()[1]='Sungrass';P:RememberAuctionSearch('sungrass');P:SetText('su')
 hold();assert(P.tool.items[1].label=='Sungrass' and P.tool.items[1].price=='Pinned')
 for i=2,#P.tool.items do assert(P.tool.items[i].label:lower()~='sungrass') end
 hit('PAD2');assert(P:GetText()=='su' and not P.tool)""",
 'bags':"""market();spoke(-1,1,'Bags');returnToSearch();P:SetText('cop');hold()
 assert(P.tool.items[1].label=='Copper Ore' and P.tool.items[1].price=='Bags')""",
 'late release':"""words('sun');edge('PAD4','Down');P:SetText('other');clock=clock+1;edge('PAD4','Up')
 assert(P:GetText()=='other' and not P.tool)""",
 'new visit':"""words('sun');hold();edge('PAD1','Down');visit('CLOSED');edge('PAD1','Up');assert(not P.open)""",
 'native draft':"""P:Open(b,true);P:RememberAuctionSearch('Sungrass');P:SetText('su');hold();hit('PAD1')
 assert(P:GetText()=='Sungrass' and b.text=='ore' and P.open)""",
 'limit':"""market();P.model.maxBytes=4;P:RememberAuctionSearch('Sungrass');P:SetText('su');assert(not P.model.completion)""",
 'bad entries':"""market();local pins=P:SearchPins();pins[1]='PCVD1;77;12';pins[2]='/run';pins[3]='|bad';pins[4]=42
 P:SetText('pc');assert(not P.model.completion);P:SetText('ru');assert(P.model.completion=='Runecloth')
 for _,v in ipairs(P:AuctionMatches('ru')) do assert(v.source=='Item index' and not v.label:find('/')) end""",
}
prefix=g['env']['g']['g']['env']['prefix']
load_index="lua.execute((root/'PadChat'/'Demand.lua').read_text(encoding='ascii'),'PadChat',lua.globals().P)"
prefix=prefix.replace('lua.execute("""',load_index+'\nlua.execute("""',1)
for name,case in cases.items():
 script=prefix+setup+case+'\nassert(#queries==0 and not selected and buys==0 and quotes==0 and b.text=="ore" and attempts==0 and #sent==initial and #deliveries==0)\n""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception:
  print('Failed spelling',name)
  raise
print('PASS',len(cases),'market spelling cases')
