"""Original official extra PBR channels for source diagnostics, exact bytes."""
import argparse,hashlib,json,pathlib,urllib.request
from PIL import Image,ImageStat
ap=argparse.ArgumentParser();ap.add_argument('--out',required=True,type=pathlib.Path);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
headers={'User-Agent':'Tire Chaos open source Godot CC0 material source verification / https://github.com/dseeker/tirechaos'}
def get(url):
 with urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=120) as r:return r.read()
manifest={'license':'CC0 1.0','license_url':'https://polyhaven.com/license','assets':{}}
for asset in ('gravel_road','forrest_ground_03','leafy_grass'):
 info=json.loads(get('https://api.polyhaven.com/info/'+asset));assert info['dimensions']==[2000,2000]
 doc=json.loads(get('https://api.polyhaven.com/files/'+asset));rows={}
 for key,fmt in [('Rough','jpg')]+([('Mask','png')] if asset=='leafy_grass' else []):
  row=doc[key]['4k'][fmt];raw=get(row['url']);assert len(raw)==row['size'] and hashlib.md5(raw).hexdigest()==row['md5']
  f=a.out/asset/(key.lower()+'.'+fmt);f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(raw)
  im=Image.open(f);assert im.size==(4096,4096);sample=im.copy();sample.thumbnail((512,512));sample.save(f.parent/(key.lower()+'-preview.png'))
  rows[key]={'file':str(f.relative_to(a.out)),'url':row['url'],'bytes':len(raw),'md5':row['md5'],'sha256':hashlib.sha256(raw).hexdigest(),'size':list(im.size),'mode':im.mode,'median':ImageStat.Stat(sample).median,'extrema':im.getextrema()}
  print(asset,key,rows[key],flush=True)
 manifest['assets'][asset]={'source':'https://polyhaven.com/a/'+asset,'dimensions_mm':info['dimensions'],'maps':rows}
(a.out/'EXTRA-SOURCE-MANIFEST.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
