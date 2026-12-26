"""Download exact CC0 original 4K PBR surfaces from official Poly Haven.
No color/noise synthesis, cropping, blending or invented heightmap.
Source dimensions are confirmed on the official asset pages (2m wide each).
"""
import argparse, hashlib, json, pathlib, urllib.request

AP = argparse.ArgumentParser()
AP.add_argument('--out',type=pathlib.Path,required=True)
args=AP.parse_args();out=args.out;out.mkdir(parents=True,exist_ok=True)
ua={'User-Agent':'Tire Chaos open source Godot CC0 material source verification / https://github.com/dseeker/tirechaos'}
def get(url):
    with urllib.request.urlopen(urllib.request.Request(url,headers=ua),timeout=120) as r:return r.read()
manifest={'license':'CC0 1.0','license_url':'https://polyhaven.com/license','resolution':'4k','width_m':2.0,'assets':{}}
for asset in ('gravel_road','forrest_ground_03','leafy_grass'):
    info=json.loads(get('https://api.polyhaven.com/info/'+asset)); meta=json.loads(get('https://api.polyhaven.com/files/'+asset)); rows={}
    for key,fmt in [('diff','jpg'),('nor_gl','jpg'),('arm','jpg'),('disp','png')]:
        data=meta[key]['4k'][fmt]; url=data['url']; raw=get(url); assert hashlib.md5(raw).hexdigest()==data['md5'] and len(raw)==data['size'],(asset,key)
        path=out/asset/(key+'.'+fmt); path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
        rows[key]={'file':str(path.relative_to(out)),'url':url,'bytes':len(raw),'md5':data['md5'],'sha256':hashlib.sha256(raw).hexdigest()}
        print(asset,key,len(raw),rows[key]['sha256'],flush=True)
    manifest['assets'][asset]={'asset_url':'https://polyhaven.com/a/'+asset,'api_info':info,'maps':rows}
(out/'SOURCE-MATERIALS.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
