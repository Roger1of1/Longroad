# Sanity-check independent glyph shaping, with timer-like inputs.
from ctypes import CDLL,c_void_p as ptr,c_char_p as string,c_uint as uint,c_int as integer,POINTER,byref
import json,pathlib,sys
from fontTools.ttLib import TTFont
lib=CDLL('libharfbuzz.so.0')
def function(name,result,*args):
    fn=getattr(lib,'hb_'+name)
    fn.argtypes=args;fn.restype=result;return fn
blob_for_file=function('blob_create_from_file',ptr,string)
face_for_blob=function('face_create',ptr,ptr,uint)
font_for_face=function('font_create',ptr,ptr)
ot=function('ot_font_set_funcs',None,ptr)
make=function('buffer_create',ptr)
txt=function('buffer_add_utf8',None,ptr,string,integer,uint,integer)
guess=function('buffer_guess_segment_properties',None,ptr)
run=function('shape',None,ptr,ptr,ptr,uint)
info=function('buffer_get_glyph_infos',POINTER(uint),ptr,POINTER(uint))
positions=function('buffer_get_glyph_positions',POINTER(integer),ptr,POINTER(uint))
dispose=function('buffer_destroy',None,ptr)
r=pathlib.Path(__file__).resolve().parents[1];clip=json.loads((r/'Validation/clip.json').read_text())
tests=0
for name in [*clip['fonts'],clip['pulseFont']]:
    p=r/'Fonts'/(name+'.ttf');f=TTFont(p)
    font=font_for_face(face_for_blob(blob_for_file(bytes(p)),0));ot(font)
    for lead in ['1:','24:02:','123:45:']:
        for i in range(60):
            s=(lead+f'{i:02}').encode(); buf=make();txt(buf,s,len(s),0,len(s));guess(buf);run(font,buf,None,0)
            count=uint();gid=info(buf,byref(count));adv=positions(buf,byref(count))
            label=f.getGlyphName(gid[(count.value-1)*5])
            exp=('ligaturefull' if i%2==0 else 'ligatureempty') if name==clip['pulseFont'] else 'p'+str(i%4)
            assert label==exp and adv[(count.value-1)*5]==560 and count.value<=9,(name,i,label,exp,count.value)
            dispose(buf);tests+=1
print('PASS  ',tests,'timer strings shaped with Linux HarfBuzz. Final glyph IDs and advances match. Apple Core Text is untested.')
