from pathlib import Path
import json,struct,hashlib,copy,glob
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt
out=Path(__file__).resolve().parents[2]/'assets/irish_surface'
out.mkdir(exist_ok=True)
def write_glb(n,selection):
 p=Path(n); d=json.loads((p/(n+'.gltf')).read_text()); b=(p/(n+'.bin')).read_bytes()
 chosen=[x for x in d['nodes'] if x['name'] in selection]
 assert len(chosen)==len(selection),n
 meshes=[]
 for node in chosen:
  m=copy.deepcopy(d['meshes'][node['mesh']]); node['name']=node['name'].replace(n+'_','').replace('_LOD0','')
  node['mesh']=len(meshes);node.pop('translation',None); node.pop('matrix',None)
  for prim in m['primitives']:prim.pop('material',None)
  meshes.append(m)
 d['meshes']=meshes;d['nodes']=chosen;d['scenes']=[{'nodes':list(range(len(chosen)))}]; d['scene']=0
 for k in ['materials','images','textures','samplers']:d.pop(k,None)
 d['buffers'][0].pop('uri',None)
 # Keep source accessors/buffers byte-identical; only selected real variants are instantiated.
 jj=json.dumps(d,separators=(',',':')).encode();jj+=b' '*((-len(jj))%4); b+=b'\0'*((-len(b))%4)
 glb=struct.pack('<4sII',b'glTF',2,12+8+len(jj)+8+len(b))+struct.pack('<I4s',len(jj),b'JSON')+jj+struct.pack('<I4s',len(b),b'BIN\0')+b
 (out/(n+'.glb')).write_bytes(glb)
 alpha=Image.open(p/'alpha.png').convert('L'); a=np.asarray(alpha)
 # Copy source texels untouched where opaque; fill black padding with nearest
 # valid color/normal/ORM texel before mipmapping, respecting real alpha.
 valid=a>128
 iy,ix=distance_transform_edt(~valid,return_distances=False,return_indices=True)
 for role,pattern in [('color','*diff*'),('normal','*nor_gl*'),('orm','*arm*')]:
  fp=next((p/'textures').glob(pattern)); arr=np.asarray(Image.open(fp).convert('RGB')).copy()
  assert arr.shape[:2]==a.shape
  arr[~valid]=arr[iy[~valid],ix[~valid]]
  if role=='color':
   rgba=np.dstack((arr,a));Image.fromarray(rgba).save(out/(n+'_color.png'),optimize=True)
  else:
   Image.fromarray(arr).save(out/(n+'_'+role+'.jpg'),quality=94,subsampling=0)
 print(n,'selected',len(chosen),'opaque texels',int(valid.sum()),'GLB',len(glb))
write_glb('grass_medium_01',[f'grass_medium_01_tiny_{c}_LOD0' for c in 'abcdef']+[f'grass_medium_01_tall_{c}_LOD0' for c in 'abc'])
write_glb('grass_medium_02',['grass_medium_02_a','grass_medium_02_c'])
write_glb('dandelion_01',['dandelion_01_a_LOD0','dandelion_01_c_LOD0'])
write_glb('shrub_03',['shrub_03_a','shrub_03_c'])
# Existing source leaf scan albedo/normal/rough are already in project.
# Pack newly acquired AO and roughness as one scalar texture.
for n in ['leafy_grass','sparse_grass','grass_path_3']:
 p=Path(n)
 ao=np.asarray(Image.open(p/'ao.jpg').convert('L'))
 rough=np.asarray(Image.open(p/'roughness.jpg').convert('L'))
 orm=np.stack([ao,rough,np.zeros_like(ao)],axis=-1)
 Image.fromarray(orm).save(out/(n+'_orm.jpg'),quality=95,subsampling=0)
 if n!='leafy_grass':
  for role in ['albedo','normal']:
   # Keep original verified 2K scans.
   (out/(n+'_'+role+'.jpg')).write_bytes((p/(role+'.jpg')).read_bytes())
