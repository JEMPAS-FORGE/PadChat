"""Use production keyboard handlers and simulated native selection, PTT and secure send."""
from pathlib import Path
source=Path(__file__).with_name("test-voice-polish.py")
env={"__file__":str(source)}
exec(compile(source.read_text(encoding="utf8").split("print('Voice polish')")[0],str(source),"exec"),env)
l=env["addon"]()
l.execute("""
function P:ControllerBindingMode() return 'sony' end
function press(k)
 local button=P.buttons[k]
 button.scripts.OnClick(button,'LeftButton',true)
 button.scripts.OnClick(button,'LeftButton',false)
end
local function forbidden() error('unexpected native action') end
C_Container={GetContainerItemLink=function()end}
shown=true;selected=17
LFGBrowseFrame={IsVisible=function()return shown end,results={18,17,19},selectionBehavior={
 HasSelection=function()return selected~=nil end,
 GetSelectedElementData=function()return {{data={resultID=selected}}} end,
 ClearSelections=forbidden}}
LFGListFrame={SearchPanel={selectedResult=18,IsVisible=function() return false end}}
results={[17]={leaderName='First Last',searchResultID=17},[18]={leaderName='Second-Realm'},[19]={leaderName='Mine',hasSelf=true}}
function RegionalUniqueNamesEnabled()return true end
C_LFGList={GetSearchResultInfo=function(id)return results[id] end,ApplyToGroup=forbidden,Search=forbidden}
function openLeaders()
 if not P.open then P:Open() end
 assert(P.open and not P.tool and P.model.rows[1][1].action=='leader' and #P.model.rows[1]<=5)
 press('PADRSHOULDER');assert(P.model.row==1 and P.model.col==1)
 press('PAD1');assert(P.tool and P.tool.title=='Whisper group leader')
end
openLeaders()
assert(#P.tool.items==1 and P.tool.items[1].label=='First Last')
P:PrepareSend();assert(P.sendButton.attrs.macrotext=='')
press('PAD1');assert(P.open and not P.tool and P:VoiceDestination()=='/w First-Last' and #sent==0)
assert(P.channel.text:find('First Last',1,true))
""")
env["stage"](l,'invite please')
env["commit"](l,'ISSUED')
l.execute("""
assert(P:GetText()=='invite please' and P.open and #sent==0 and not focus)
assert(P.model.rows[1][1].action=='undoVoice' and P.model.rows[1][2].action=='leader')
selected=18
P:RememberIncomingVoiceWhisper('Other')
P.sendButton.scripts.PreClick()
assert(P.sendButton.attrs.macrotext=='/w First-Last invite please' and #sent==0)
P:SetText('');P:RememberVoiceChannel('SAY')
openLeaders();selected=17;press('PAD1')
assert(P.tool and P:VoiceDestination()=='/s' and P.tool.items[1].label=='First Last')
results[17].leaderName='Replaced';press('PAD1')
assert(P.tool and P:VoiceDestination()=='/s')
results[17].isDelisted=true;press('PAD1')
assert(P.tool and P.tool.items[1].hint and #P.tool.items==1)
results[17]={};press('PAD1');assert(P.tool.items[1].hint)
results[17].leaderName='Valid';press('PAD1');assert(P.tool.items[1].label=='Valid')
LFGBrowseFrame.searching=true;press('PAD1');assert(P.tool.items[1].hint and P:VoiceDestination()=='/s')
LFGBrowseFrame.searching=false;press('PAD1');assert(P.tool.items[1].label=='Valid')
shown=false;press('PAD1');assert(P.tool and P:VoiceDestination()=='/s')
press('PAD2');P:Close();P:Open();assert(P.model.rows[1][1].action~='leader')
P:Close();shown=true;selected=nil
openLeaders();assert(#P.tool.items==2 and P.tool.items[1].label=='Second-Realm')
LFGBrowseFrame.results={17};press('PAD1')
assert(P.tool and P:VoiceDestination()=='/s' and P.tool.items[1].label=='Valid')
press('PAD1');assert(P:VoiceDestination()=='/w Valid')
P:SetText('Can I join?');P:PrepareSend();assert(P.sendButton.attrs.macrotext=='/w Valid Can I join?')
P:SetText('');selected=18
P:Wheel();P.tool.index=6;press('PAD1')
assert(P.tool.items[1].label=='Group leader - Second-Realm')
press('PAD1');assert(P:VoiceDestination()=='/w Second-Realm')
P:SetText('keep draft')
for _,name in ipairs({'Secret','Bad|text','Bad/name','Bad;name'}) do
 function issecretvalue(value)return value=='Secret' end
 results[18].leaderName=name
 openLeaders();assert(P.tool.items[1].hint and #P.tool.items==1);press('PAD2')
end
C_LFGList.GetSearchResultInfo=function()error('not available')end
openLeaders();assert(P.tool.items[1].hint);press('PAD2')
assert(P:GetText()=='keep draft' and #sent==0)
""")
print("PASS Browse selection, R1 and Cross, draft voice, typed whisper, manual Send, list refresh, hidden names, stale recipient and wheel")
