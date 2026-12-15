"""Validate actual GSUB, OpenType SVG and shutter data with fontTools. No iOS SDK required."""
from pathlib import Path
from fontTools.ttLib import TTFont
import struct,json,base64,hashlib,sys,xml.etree.ElementTree as ET
r=Path(__file__).resolve().parents[1]
conf=json.loads((r/'Validation/clip.json').read_text())
w,h=conf['widthPx'],conf['heightPx']
def openfont(name):
    f=TTFont(r/'Fonts'/(name+'.ttf'))
    assert f['name'].getDebugName(6)==name
    assert set(f['hmtx'].metrics.values())=={(w,0)}
    assert f['head'].unitsPerEm==f['hhea'].ascent==h
    cmap=f.getBestCmap()
    rules=f['GSUB'].table.LookupList.Lookup[0].SubTable[0].ligatures
    table=[]
    for i in range(60):
        first,last=[cmap[ord(c)] for c in f"{i:02}"]
        table.append(next(l.LigGlyph for l in rules[first] if l.Component==[last]))
    return f,table
f,shutter=openfont(conf['pulseFont'])
assert all((f['glyf'][s].numberOfContours>0)==(i%2==0) for i,s in enumerate(shutter))
assert tuple(f['glyf']['ligaturefull'].coordinates.calcBounds())==(0,0,w,h)
lanes=[]; lookup={}
for name in conf['fonts']:
    f,table=openfont(name);glyphs={}
    for doc in f['SVG '].docList:
        svg=ET.fromstring(doc.data)
        assert svg.attrib['id']=='glyph'+str(doc.startGlyphID)
        im=svg.find('.//{http://www.w3.org/2000/svg}image')
        png=base64.b64decode(im.attrib['{http://www.w3.org/1999/xlink}href'].split(',')[-1])
        assert png[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',png[16:24])==(w,h)
        digest=hashlib.sha256(png).hexdigest();lookup[digest]=png
        glyphs[f.getGlyphName(doc.startGlyphID)]=digest
    lanes.append([glyphs[s] for s in table])
assert len(lanes)==20 and len(lookup)==40
ordered=[]
for tick in range(6000):
    opened=[]
    for i in range(20):
        if all(shutter[((tick-o)//100)%60]=='ligaturefull' for o in (10*(i-1),10*(i+1)-100)):
            opened.append(lanes[i][((tick-10*i)//100)%60])
    assert len(opened)==2 and opened[0]==opened[1], (tick,opened)
    if tick<400 and tick%10==0:ordered.append(opened[0])
    assert opened[0]==ordered[tick//10%40]
assert len(set(ordered))==40
assert lookup[ordered[2]]==(r/'Art/LRSceneryStill.png').read_bytes()
if len(sys.argv)>1:
    folder=Path(sys.argv[1]);folder.mkdir(exist_ok=True)
    for i,k in enumerate(ordered):(folder/f'{i}.png').write_bytes(lookup[k])
checks=0
for height,small,medium in [(148,148,321),(155,155,329),(158,158,338),(170,170,364),(180,180,382),(190,190,406)]:
    for width in [small,medium]:
        for sc in [2,3]:
            unit=max(height/240,width/528)
            left=width*.424-245*unit
            assert left<=0 and left+w*unit>=width
            assert left+210*unit>0 and left+278*unit<width
            assert height-166*unit>0
            checks+=1
print('PASS   21 registered font names and metrics, 1,260 ligatures, 40 unique glyph frames, still matches frame 2.')
print('PASS   6,000 simulated timestamps, both lanes agree across seconds and minute wrap. Layout covers',checks,'geometry cases.')
print('No SpringBoard, CoreText timing, energy or memory measurements. The clock model assumes synchronized floor rounding.')
