"""Read this sample's ASCII project and check target membership, resources, schemes and anchors. Python 3 standard library."""
from pathlib import Path
from xml.etree import ElementTree as ET
import json, plistlib, re, struct
r=Path(__file__).resolve().parents[1]
p=r/'SceneryLab.xcodeproj'
toks=re.findall(r'"(?:[^"\\]|\\.)*"|[a-zA-Z_0-9]+|[{}()=;,]',(p/'project.pbxproj').read_text().split('\n',1)[1])
def pop():return toks.pop(0)
def parse():
    t=pop()
    if t=='{':
        d={}
        while toks[0]!='}':
            k=pop();assert pop()=='=' and k not in d
            d[k]=parse()
            assert pop()==';'
        pop();return d
    if t=='(':
        a=[]
        while toks[0]!=')':
            a.append(parse());assert pop()==','
        pop();return a
    return json.loads(t) if t.startswith('"') else t
doc=parse();assert not toks
objs=doc['objects'];root=objs[doc['rootObject']]
targets={objs[t]['name']:objs[t] for t in root['targets']}
assert set(targets)=={'SceneryLab','SceneryWidgets','SceneryUITests'}
paths={}
def collect(g,base):
    item=objs[g]
    if item.get('sourceTree')=='BUILT_PRODUCTS_DIR':return
    f=base/item.get('path','')
    if 'children' in item:
        for c in item['children']:collect(c,f)
    else:assert f.is_file(),f;paths[g]=f
collect(root['mainGroup'],r)
for name,t in targets.items():
    phases={objs[n]['isa']:objs[n] for n in t['buildPhases']}
    def phase(typ):return [paths[objs[k]['fileRef']] for k in phases['PBX'+typ+'BuildPhase']['files']]
    sources=phase('Sources')
    assert all(s.suffix=='.swift' for s in sources)
    if name=='SceneryUITests':
        assert len(sources)==1 and sources[0].name=='WidgetSimCheckTests.swift'
        continue
    assert sum(f.read_text().count('@main') for f in sources)==1
    supplied=phase('Resources')
    expected=set((r/'Fonts').glob('*.ttf'))|set((r/'Art').glob('*'))
    if name=="SceneryLab":expected|=set((r/"Journey").glob("*"))
    assert set(supplied)==expected and len(supplied)==(51 if name=="SceneryLab" else 24)
    for config in objs[t['buildConfigurationList']]['buildConfigurations']:
        opt=objs[config]['buildSettings']
        info=plistlib.loads((r/opt['INFOPLIST_FILE']).read_bytes())
        assert set(info['UIAppFonts'])=={x.name for x in supplied if x.suffix=='.ttf'}
        if name=='SceneryWidgets':
            assert info['NSExtension']['NSExtensionPointIdentifier']=='com.apple.widgetkit-extension'
        else:
            phaseEmbed=phases['PBXCopyFilesBuildPhase']
            assert phaseEmbed['dstSubfolderSpec']=='13'
            assert objs[phaseEmbed['files'][0]]['fileRef']==targets['SceneryWidgets']['productReference']
for scheme in (p/'xcshareddata/xcschemes').glob('*.xcscheme'):
    for ref in ET.parse(scheme).iter('BuildableReference'):
        obj=objs[ref.get('BlueprintIdentifier')]
        assert obj['name']==ref.get('BlueprintName') and objs[obj['productReference']]['path']==ref.get('BuildableName')
clip=json.loads((r/'Validation/clip.json').read_text())
assert struct.unpack('>II',(r/'Art/LRSceneryStill.png').read_bytes()[16:24])==(clip['widthPx'],clip['heightPx'])
assert len(list((p/'xcshareddata/xcschemes').glob('*.xcscheme')))==4
assert {s.name for s in (r/'Journey').glob('*.png')}=={'bank.png','path.png','dunes.png'}|{f'walk{i}.png' for i in range(15)}|{f'rest{i}.png' for i in range(8)}
assert {s.name for s in (r/'Fonts').glob('*.ttf')}=={s+'.ttf' for s in [*clip['fonts'],clip['pulseFont']]}
for family in ('Small','Medium'):
    assert (r/f'Art/LRSceneryCape{family}.jpg').stat().st_size>2000
print('PASS   3 targets, 4 schemes, 2 plists, 24 widget resources, 27 app-only resources, embedded extension and font declarations.')
