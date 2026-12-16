"""Render an offline inspection sheet from actual Lua controls with sample bindings."""
from pathlib import Path
from html import escape
root=Path(__file__).resolve().parents[1]
fixture=root/'Tests/test-options-experience.py'
env={'__file__':str(fixture)}
exec(fixture.read_text(encoding='utf-8-sig').split("l.execute('''\nP:InitDB()")[0],env)
l=env['l']
l.execute("""
P:InitDB();P.openBindingOwner.scripts.OnEvent(P.openBindingOwner,'PLAYER_LOGIN')
C_GamePad={GetAllDeviceIDs=function() return {1} end,GetDeviceRawState=function() return {vendorID=1356} end}
local b=P.db.bindings;b.modifier='PADLTRIGGER';b.button='PADBACK'
local v=P.db.voiceOptions;v.pad='RSTICK';v.padMod='LTRIGGER'
P:ShowVoiceOptions()
""")
def div(x,y,w,h,text,style=''):
    return f'<div style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;{style}">{escape(text)}</div>'
p=l.globals().P
html="""<!DOCTYPE html><html lang=en><meta charset=utf-8><title>PadChat · Controller preview</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
body{background:#101d2b;color:#ede6d8;margin:40px auto;font:16px system-ui;width:min(780px,94vw)}
section{position:relative;width:780px;height:550px;background:#090e15;font:16px Georgia;color:#f5f5eb;box-shadow:0 10px 32px #0005}
div{position:absolute;box-sizing:border-box;display:flex;align-items:center;padding:0 8px;white-space:pre-wrap;overflow:hidden}
h1{font:30px Georgia;color:#ffcf76} p{color:#b7c6d4} button{padding:10px 18px;font:600 15px system-ui;color:#cde3ed;background:#182f41;border:none;margin:0 4px 12px 0;cursor:pointer}
button[aria-pressed=true]{background:#096058;color:white}article{display:none;transform-origin:top left}
</style><h1>PadChat</h1><p>Local 5 · Interactive layout preview with example bindings. Fonts and spacing may differ in WoW.</p><nav>"""
pages=['Voice','Controls','Appearance','Help','Draft']
for i,page in enumerate(pages):
    html+=f'<button onclick="show({i})">{page}</button>'
html+='</nav>'
for page in pages:
    html+='<article><section>'
    if page!='Draft':
        l.execute('P:UXSetPage(...)',page)
        html+=div(14,10,395,38,p.uxTitle.GetText(p.uxTitle),'font-size:22px;color:#ffce70')+div(410,10,350,46,p.uxActiveVoice.GetText(p.uxActiveVoice),'justify-content:end;color:#78efdb;font-size:15px')
        for i,b in p.uxControls.items():
            r=b.optionRect
            style='background:#1d2a3c;'
            if i<=4:style+='justify-content:center;'
            if i==p.uxIndex:style+='background:#ffc752;color:#201200;border-bottom:3px solid #5cefd5;'
            html+=div(r.x,r.y,r.w,38,b.text.GetText(b.text),style)
        if page=='Controls':
            for x,y,w,t in [(205,117,182,'Keyboard / mouse'),(397,117,194,'Controller button'),(601,117,159,'Hold first'),(20,146,180,'Open keyboard'),(20,193,180,'Push to talk'),(20,240,180,'Cycle chat channel')]:
                html+=div(x,y,w,28,t,'color:#ffdda5')
        if page=='Appearance':
            html+=div(20,302,160,38,'Preview','color:#ffdda5')+div(160,302,460,38,p.uxSampleText.GetText(p.uxSampleText),'justify-content:center;color:#75ff92')
            for i in range(20):html+=div(271+i*12,344,9,6,'','padding:0;background:#40ed94;opacity:'+('1' if i<13 else '.22'))
        html+=div(12,378,756,82,p.voiceInfo.GetText(p.voiceInfo),'color:#dce8f4;align-items:start')+div(12,462,756,32,p.uxDirtyLabel.GetText(p.uxDirtyLabel),'border-top:1px solid #405865;color:#bacfdc;font-size:15px')
    else:
        l.execute("""P:UXClose();P:Open();P:SetText("Looking for a healer for Deadmines.");P.model.voiceUndo={before='',after=P:GetText()};P:Act('suggest')""")
        html+=div(12,12,160,36,'PadChat','font-size:24px;color:#ffce70')+div(150,10,420,40,p.channel.GetText(p.channel),'justify-content:end;color:#78efdb')
        html+=div(590,12,82,30,'Options','background:#223043;justify-content:center')+div(680,12,80,30,'Close','background:#223043;justify-content:center')
        html+=div(18,54,744,106,p.preview.GetText(p.preview),'background:#16202d;font-size:18px')
        for row,buttons in p['keys'].items():
            for col,b in buttons.items():
                if b.shown:
                    t=b.text.GetText(b.text)
                    style='justify-content:center;background:#1d2a3c;font-size:18px;'
                    if row==p.model.row and col==p.model.col:style+='background:#ffc752;color:#201200'
                    elif t=='Send':style+='background:#094f4c'
                    html+=div(b.point[2],-b.point[3],b.w,49,t,style)
        for b in [p.hint,p.hint2,p.keyboardHint]:
            html+=div(20,-b.point[3],740,20,b.GetText(b),'justify-content:center;font-size:15px;color:#bde4df')
    html+='</section></article>'
html+="""<script>
function show(n){document.querySelectorAll('article').forEach((a,i)=>a.style.display=i===n?'block':'none');document.querySelectorAll('button').forEach((b,i)=>b.setAttribute('aria-pressed',String(i===n)))}
function fit(){document.querySelectorAll('article').forEach(a=>a.style.transform='scale('+Math.min(1,document.body.clientWidth/780)+')')}
show(0);fit();addEventListener('resize',fit)</script></html>"""
(root/'Preview.html').write_text(html,encoding='utf-8')
print('Five layout previews generated from Lua and fixture bindings.')
