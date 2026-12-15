import json, sys, time, urllib.request
OUT=__import__('os').environ.get('LONGROAD_KEY_WORK','.')+'/'   # the keys' work folder, outside the repository
U={"child":"https://api.replicate.com/v1/files/N2RlNjE1N2QtMjJiMC00YjM0LTgzNDgtNDFjYzJlMmU4M2U4.png",
   "middle":"https://api.replicate.com/v1/files/ZDIyMTdmZmEtYmU0OC00ODc4LTk2ZWItOWQzY2E5NzhmODU1.png",
   "v1d":"https://api.replicate.com/v1/files/MTQ1MGMyMjMtODQyYS00YTMwLTgxODMtZDhhMTliMmU4MmVl.jpg",
   "v3b":"https://api.replicate.com/v1/files/MzE2ODZjNGMtNjg2ZS00MDM3LTliZDctMTcxZmZlMGI1YWZj.jpg"}
U=json.load(open(OUT+'uploads.json'))
H={"Authorization":"Bearer dummy","User-Agent":"design-mock-client/1.0","Content-Type":"application/json","Prefer":"wait=60"}
def req(url,data=None):
    r=urllib.request.Request(url,data=json.dumps(data).encode() if data else None,headers=H,method='POST' if data else 'GET')
    return json.load(urllib.request.urlopen(r,timeout=120))
model,name,refs,prompt=sys.argv[1],sys.argv[2],sys.argv[3].split(","),sys.argv[4]
ASPECT=sys.argv[5] if len(sys.argv)>5 else "2:3"
imgs=[U[r] for r in refs]
if model=='google/nano-banana': inp={"prompt":prompt,"image_input":imgs,"aspect_ratio":ASPECT,"output_format":"png"}
elif model=='bytedance/seedream-4': inp={"prompt":prompt,"image_input":imgs,"aspect_ratio":"2:3","size":"2K","max_images":1}
else: inp={"prompt":prompt,"input_image":imgs[0],"aspect_ratio":"match_input_image","output_format":"png"}
if model.startswith("black-forest") and len(sys.argv)>5: inp["seed"]=int(sys.argv[5])
p=req(f"https://api.replicate.com/v1/models/{model}/predictions",{"input":inp})
while p['status'] not in ('succeeded','failed','canceled'):
    time.sleep(3); p=req(p['urls']['get'])
out=p.get('output')
if isinstance(out,list): out=out[0] if out else None
print(name,p['status'],p['id'],p.get('error'))
if out: urllib.request.urlretrieve(out,OUT+name+'.'+out.rsplit('.',1)[-1].split('?')[0])
with open(OUT+'log.jsonl','a') as f:
    f.write(json.dumps({"model":model,"name":name,"refs":refs,"id":p['id'],"status":p['status'],"prompt":prompt,"created":p.get('created_at')})+"\n")
