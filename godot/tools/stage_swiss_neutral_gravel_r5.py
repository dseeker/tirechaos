"""Acquire exact official original neutral-gray gravel, stage same native PBR policies."""
import argparse,concurrent.futures,hashlib,json,re,shutil,time,urllib.request
from pathlib import Path
from PIL import Image
ap=argparse.ArgumentParser();ap.add_argument('--project',required=True,type=Path);ap.add_argument('--cache',type=Path);a=ap.parse_args()
root=a.project/'assets/swiss_last_light_ground';source=a.project/'tools/source_data/swiss_neutral_gravel_r5/SOURCES.json';doc=json.loads(source.read_text());template=(root/'gravel_road/diff.jpg.import').read_text();rows=[]
assert doc['asset']=='gravel_floor_02' and doc['provider_dimensions_m']==[2.,2.] and doc['license']=='CC0 1.0'
def verified(p,row):
 return p.exists() and p.stat().st_size==row['bytes'] and hashlib.sha256(p.read_bytes()).hexdigest()==row['sha256'] and hashlib.md5(p.read_bytes()).hexdigest()==row['md5']
def fetch(item):
 name,row=item;target=root/row['file'];target.parent.mkdir(parents=True,exist_ok=True)
 if a.cache:
  original=a.cache/row['file'];assert verified(original,row),original;shutil.copyfile(original,target)
 elif not verified(target,row):
  for attempt in range(3):
   try:
    req=urllib.request.Request(row['url'],headers={'User-Agent':'Tire Chaos open source terrain asset QA (CC0 source provenance)'})
    with urllib.request.urlopen(req,timeout=180) as f,open(target,'wb') as out:shutil.copyfileobj(f,out)
    assert verified(target,row),target;break
   except Exception:
    if attempt==2:raise
    time.sleep(2**attempt)
 assert verified(target,row),target
 with Image.open(target) as im:assert im.size==(4096,4096) and (name!='disp.png' or im.mode.startswith('I;16')),target
 res='res://assets/swiss_last_light_ground/'+row['file'];ctex='res://.godot/imported/'+target.name+'-'+hashlib.md5(res.encode()).hexdigest()+'.ctex'
 text=re.sub(r'^uid=.*\n','',template,flags=re.M);text=re.sub(r'path="res://\.godot/imported/[^\"]+"',f'path="{ctex}"',text);text=re.sub(r'dest_files=\["res://\.godot/imported/[^\"]+"\]',f'dest_files=["{ctex}"]',text);text=re.sub(r'source_file="[^\"]+"',f'source_file="{res}"',text)
 for key,val in {'compress/mode':'0','compress/normal_map':'1' if name=='nor_gl.jpg' else '0','mipmaps/generate':'true','detect_3d/compress_to':'0','process/normal_map_invert_y':'false','process/fix_alpha_border':'false','process/size_limit':'0'}.items():text=re.sub(r'^'+re.escape(key)+r'=.*$',key+'='+val,text,flags=re.M)
 Path(str(target)+'.import').write_text(text)
 return {'file':row['file'],'sha256':row['sha256'],'mips':True,'normal_map':name=='nor_gl.jpg','color_sampler':name=='diff.jpg','provider_original':True}
with concurrent.futures.ThreadPoolExecutor(5) as pool:
 for row in pool.map(fetch,sorted(doc['maps'].items())):rows.append(row);print('Verified official original',row['file'],row['sha256'],flush=True)
assert len(rows)==5
(dest:=root/'gravel_floor_02').mkdir(exist_ok=True);shutil.copyfile(source,dest/'SOURCES.json');(dest/'IMPORT-POLICY.json').write_text(json.dumps(rows,indent=2,sort_keys=True)+'\n')
