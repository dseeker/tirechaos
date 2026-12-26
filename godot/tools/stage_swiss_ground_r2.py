"""Stage pinned original sources and explicit native PBR import policies."""
import argparse,hashlib,json,re,shutil
from pathlib import Path
ap=argparse.ArgumentParser();ap.add_argument('--original',required=True,type=Path);ap.add_argument('--extra',required=True,type=Path);ap.add_argument('--project',required=True,type=Path);a=ap.parse_args()
p=a.project/'assets/swiss_last_light/road';dest=a.project/'assets/swiss_last_light_ground';dest.mkdir(parents=True,exist_ok=True)
template=(a.original/'leafy_grass/diff.jpg.import').read_text();rows=[]
for root,manifest in [(a.original,p/'ground_material_source_pinned.json'),(a.extra,p/'ground_material_extra_pinned.json')]:
 doc=json.loads(manifest.read_text())
 for name,asset in doc['assets'].items():
  for channel,row in asset['maps'].items():
   source=root/row['file'];assert source.stat().st_size==row['bytes'] and hashlib.sha256(source.read_bytes()).hexdigest()==row['sha256'],source
   target=dest/row['file'];target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,target)
   res='res://assets/swiss_last_light_ground/'+row['file'];ctex='res://.godot/imported/'+target.name+'-'+hashlib.md5(res.encode()).hexdigest()+'.ctex'
   side=Path(str(source)+'.import');text=side.read_text() if side.exists() else re.sub(r'^uid=.*\n','',template,flags=re.M)
   text=re.sub(r'path="res://\.godot/imported/[^\"]+"',f'path="{ctex}"',text)
   text=re.sub(r'dest_files=\["res://\.godot/imported/[^\"]+"\]',f'dest_files=["{ctex}"]',text)
   text=re.sub(r'source_file="[^\"]+"',f'source_file="{res}"',text)
   for key,val in {'compress/mode':'0','compress/normal_map':'1' if target.name=='nor_gl.jpg' else '0','mipmaps/generate':'true','detect_3d/compress_to':'0','process/normal_map_invert_y':'false','process/fix_alpha_border':'false','process/size_limit':'0'}.items():
    text=re.sub(r'^'+re.escape(key)+r'=.*$',key+'='+val,text,flags=re.M)
   Path(str(target)+'.import').write_text(text)
   rows.append({'file':row['file'],'sha256':row['sha256'],'mips':True,'normal_map':target.name=='nor_gl.jpg','color_sampler':target.name=='diff.jpg'})
shutil.copyfile(p/'ground_material_source_pinned.json',dest/'SOURCE-MATERIALS.json')
assert len(rows)==16
(dest/'IMPORT-POLICY.json').write_text(json.dumps(rows,indent=2,sort_keys=True)+'\n');print('Verified and staged 16 exact original source maps with pinned native PBR mip/data policies.')
