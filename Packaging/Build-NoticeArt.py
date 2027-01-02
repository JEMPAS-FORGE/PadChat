"""Build PadChat's notification atlas from original vector UI artwork.

Run with Python, resvg-py 0.6 and Pillow. The game only loads NoticeArt.tga.
Four 128x64 nine-slice backgrounds at 2x, then two rows of 64x64 emblems.
"""
from io import BytesIO
from pathlib import Path
from PIL import Image
from resvg_py import svg_to_bytes


def gradient(name, colours, radial=False):
    kind = 'radialGradient' if radial else 'linearGradient'
    axis = 'cx=".42" cy=".25" r=".8"' if radial else 'x2="0" y2="1"'
    stops = ''.join(f'<stop offset="{i/(len(colours)-1)}" stop-color="#{c}"/>'
                    for i, c in enumerate(colours))
    return f'<{kind} id="{name}" {axis}>{stops}</{kind}>'


def group(x, y, body):
    return f'<g transform="translate({x},{y})">{body}</g>'


def panel(i, bed, metal):
    # Leave the middle strips flat so a tall, wrapped review can extend vertically.
    stroke = f'url(#trim{i})'
    shape = ('M2 30 C2 13 16 3 32 3 H94 Q108 3 116 12 Q125 21 125 30 '
             'V34 Q125 43 116 52 Q108 61 94 61 H32 C16 61 2 51 2 34Z')
    scroll = '''M80 3 Q104 3 112 10 Q118 15 120 20 Q112 10 104 10
        Q109 10 109 14 Q109 18 105 17 Q103 16 105 14 Q105 16 107 15
        Q109 12 102 11 Q99 11 94 12 Q98 9 104 9 C94 6 85 7 80 3Z'''
    return f'''
    <defs>{gradient('bed'+str(i), bed)}{gradient('trim'+str(i),metal)}</defs>
    <path d="{shape}" fill="#050709" stroke="#020307" stroke-width="4" opacity=".40" transform="translate(0 1)"/>
    <path d="{shape}" fill="url(#bed{i})" fill-opacity=".97" stroke="#1c130b" stroke-width="3.1"/>
    <path d="{shape}" fill="none" stroke="{stroke}" stroke-width="1.22"/>
    <path d="M5 30 C5 14 19 6 33 6 H95 Q106 6 114 14 Q122 22 122 30 V34
             Q122 42 114 50 Q106 58 95 58 H33 C19 58 5 50 5 34Z"
          stroke="{stroke}" opacity=".34" stroke-width=".58" fill="none"/>
    <g fill="{stroke}" opacity=".72">
     <path d="{scroll}"/><path d="{scroll}" transform="translate(0 64) scale(1 -1)"/>
    </g>
    <path d="M16 8 Q24 2 43 2 L56 3 L38 4 Q24 4 16 8" fill="{stroke}"/>
    <path d="M16 56 Q24 62 43 62 L56 61 L38 60 Q24 60 16 56" fill="{stroke}"/>
    <path d="M31 4 L37 1 L50 3 L37 5Z" fill="{stroke}" opacity=".8"/>
    <path d="M31 60 L37 63 L50 61 L37 59Z" fill="{stroke}" opacity=".65"/>'''


def seal(i, ink, symbol):
    return f'''<defs>{gradient('ink'+str(i),ink,True)}</defs>
    <circle cx="32" cy="33" r="29" fill="#020408" opacity=".55"/>
    <circle cx="32" cy="32" r="28.2" fill="url(#metal)" stroke="#372315" stroke-width="1.1"/>
    <circle cx="32" cy="32" r="26.1" fill="url(#ink{i})" stroke="#241918" stroke-width="1.5"/>
    <circle cx="32" cy="32" r="24" fill="none" stroke="{('#'+ink[0])}" stroke-width=".9" opacity=".6"/>
    <path d="M4 30 Q6 2 33 4 Q11 4 4 30 M36 60 Q56 55 60 35 Q59 57 36 60" fill="#fff5c1"/>
    <path d="M5 31 Q12 52 26 55 L16 55 L8 48Z" fill="#a17646" opacity=".5"/>
    {symbol}
    <path d="M12 16 Q17 12 22 9 L21 13 L26 13 L19 15 L18 20 L17 15Z" fill="#fff4d2" opacity=".84"/>'''


letter = '''
<g transform="rotate(-12 32 32)" stroke="#542c26" stroke-width="1.4" stroke-linejoin="round">
 <rect x="14" y="21" width="36" height="24" rx="3" fill="url(#paper)"/>
 <path d="M14 43 L29 30 L34 30 L50 43 Q49 45 47 45 H17Z" fill="url(#paper)"/>
 <path d="M14 23 L31 37 H34 L50 23 Q49 21 47 21 H17Z" fill="url(#paper)"/>
 <path d="M16 22 L48 22" stroke="#fff8d5"/>
 <path d="M29 36 L25 47 L31 44 L34 48 L36 36Z" fill="#b62951"/>
 <circle cx="32" cy="35" r="5.6" fill="url(#ruby)"/>
 <path d="M29 34 Q30 31 34 32" fill="none" stroke="#ffc899"/>
</g>'''
chat = '''
<path d="M29 23 H43 Q51 23 51 32 V35 Q51 43 46 43 L48 50 L38 43 H32 Q23 43 23 35 V31 Q23 23 29 23" fill="#66afdf" stroke="#162f53" stroke-width="2"/>
<path d="M21 17 H34 Q44 17 44 26 V30 Q44 39 34 39 H26 L15 46 L17 38 Q11 36 11 29 V26 Q11 17 21 17" fill="url(#paper)" stroke="#443322" stroke-width="1.8"/>
<g fill="#583d2e"><circle cx="20" cy="28" r="2.2"/><circle cx="27.5" cy="28" r="2.2"/><circle cx="35" cy="28" r="2.2"/></g>'''
bag = '''
<g stroke="#32190f" stroke-width="1.6">
 <path d="M23 25 L24 18 Q32 11 40 18 L41 25" fill="none" stroke-width="6"/>
 <path d="M23 25 L24 18 Q32 11 40 18 L41 25" fill="none" stroke="#da934c" stroke-width="3"/>
 <path d="M18 22 L46 22 L51 42 Q51 49 43 49 H21 Q13 49 13 42Z" fill="url(#hide)"/>
 <path d="M22 22 V48 M42 22 V48" stroke="#66321a" stroke-width="4"/>
 <path d="M15 23 Q15 19 21 19 H43 Q49 19 49 23 V29 Q49 35 32 36 Q15 35 15 29Z" fill="url(#hide)"/>
 <path d="M16 24 Q16 20 22 20 H42" stroke="#ffd085" fill="none"/>
 <rect x="28" y="28" width="8" height="15" rx="1" fill="#784020"/>
 <rect x="26" y="31" width="12" height="9" rx="1.5" fill="url(#gold)"/>
 <path d="M32 34 V38" stroke-width="2.8"/>
</g>'''
gavel = '''
<path d="M26 46 H49 L52 50 H23Z" fill="url(#gold)" stroke="#542e0e" stroke-width="1.4"/>
<g transform="rotate(37 32 29)" stroke="#421e0a" stroke-width="1.5" stroke-linejoin="round">
 <path d="M29 22 L35 22 L36 52 Q32 55 28 52Z" fill="url(#hide)"/>
 <path d="M30 27 V49" stroke="#ffcb74" stroke-width="1.4"/>
 <rect x="27" y="47" width="10" height="5" rx="1" fill="url(#gold)"/>
 <rect x="17" y="16" width="30" height="14" rx="2" fill="url(#hide)"/>
 <rect x="15" y="13" width="7" height="20" rx="1.6" fill="url(#gold)"/>
 <rect x="42" y="13" width="7" height="20" rx="1.6" fill="url(#gold)"/>
 <path d="M32 17 L37 23 L32 29 L27 23Z" fill="url(#gold)"/>
</g>'''
coins = ''.join(f'<ellipse cx="{x}" cy="{y}" rx="11" ry="5" fill="url(#gold)" stroke="#6a3512" stroke-width="1.4"/>'
                for x,y in [(39,42),(39,37),(39,32),(39,27),(39,22),(23,44),(23,39),(23,34)]) + '''
<path d="M22 13 L24 21 L31 23 L24 25 L22 32 L20 25 L13 23 L20 21Z" fill="#fffbc6"/>'''
quill = '''
<path d="M15 49 Q20 37 21 31 Q25 15 49 13 Q47 26 42 30 L37 30 L40 32 Q37 38 25 40Z" fill="url(#paper)" stroke="#3e2010" stroke-width="1.5"/>
<path d="M16 50 Q27 34 42 21 M25 38 L25 30 M30 33 L38 32" stroke="#875025" stroke-width="1.5" fill="none"/>
<path d="M13 51 Q24 35 43 20" stroke="#ffe186" stroke-width="2" fill="none"/>'''

jewel = '''
<path d="M32 1 Q34 24 51 32 Q34 40 32 63 Q30 40 13 32 Q30 24 32 1" fill="url(#metal)" stroke="#281707" stroke-width="1.6"/>
<path d="M32 13 L43 32 L32 51 L21 32Z" fill="#251817"/>
<path d="M32 17 L40 32 L32 47 L24 32Z" fill="url(#gold)"/>
<path d="M32 17 L32 32 L24 32Z" fill="#fffdd4"/>
<path d="M32 47 L32 32 L40 32Z" fill="#93511c"/>'''


def build():
    styles = [
        (['23344b','141d31','0c1220'],['ffe19a','b48851','705037','d2a05b','725337']),
        (['203642','112332','0c161e'],['95c6cd','53818b','375561','6d919a','436473']),
        (['40291f','291915','19100c'],['ffe0a1','b7894a','7b5737','bb8643','896137']),
        (['000000']*3,['ffffff']*5),
    ]
    sprites = [(['984d90','49284e','231324'],letter),(['428cc0','204b7d','091732'],chat),
               (['5a99ab','22475d','0b1520'],bag),(['bb8144','583422','1b1012'],gavel),
               (['946437','543422','251818'],coins),(['658aa7','2c445e','14182b'],quill)]
    art = [gradient('metal',['ffe7a7','ad7341','634329','f9d488','916039']),
           gradient('gold',['fff9b3','ffcb55','ac5518','ffd470']),
           gradient('paper',['fff6cf','f6d590','d89549']),
           gradient('ruby',['ffa885','d83647','780e2d'],True),
           gradient('hide',['ffc378','bd6934','753117','512214'])]
    shapes = [group(i%2*128, i//2*64, panel(i, *pair)) for i,pair in enumerate(styles)]
    shapes += [group(i%4*64,128+i//4*64,seal(i,*pair)) for i,pair in enumerate(sprites)]
    shapes += [group(128,192,jewel)]
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 256 256">'
           + '<defs>'+''.join(art)+'</defs>'+''.join(shapes)+'</svg>')
    sheet = Image.open(BytesIO(svg_to_bytes(svg_string=svg)))
    assert sheet.size==(512,512) and sheet.mode=='RGBA'
    sheet.save(Path(__file__).resolve().parents[1]/'PadChat'/'NoticeArt.tga')


if __name__ == '__main__':
    build()
