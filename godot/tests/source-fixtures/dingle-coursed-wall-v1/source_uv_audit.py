import json,pathlib,numpy as np
from PIL import Image
p=pathlib.Path('.');rows=[]
for src in ['namaqualand_boulder_05','rock_07','rock_09','rock_moss_set_02']:
 f=p/'source'/src/(src+'_2k.gltf'); x=json.load(open(f)); b=(f.parent/x['buffers'][0]['uri']).read_bytes(); arr=np.array(Image.open(f.parent/'textures'/f'{src}_diff_2k.jpg').convert('RGB'))
 def accessor(n):
  a=x['accessors'][n]; v=x['bufferViews'][a['bufferView']]; dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']]; size={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]; stride=v.get('byteStride',np.dtype(dt).itemsize*size); return np.ndarray((a['count'],size),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(stride,np.dtype(dt).itemsize)).copy()
 def calc(pos,uv,ids):
  ids=ids.reshape(-1,3); points=pos[ids];tu=uv[ids];u=tu.mean(1); ix=(u[:,0]*2047).clip(0,2047).astype(int);iy=(u[:,1]*2047).clip(0,2047).astype(int); col=arr[iy,ix];area=np.linalg.norm(np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0]),axis=1)*.5; black=col.max(1)<12; return {'count':len(ids),'black_uv_centroid_face_fraction':float(black.mean()),'black_uv_centroid_area_fraction':float(area[black].sum()/max(area.sum(),1e-10)),'dark_rgb_p1':np.quantile(col.max(1),.01).item(),'dark_rgb_p10':np.quantile(col.max(1),.1).item(),'median_rgb':np.median(col,axis=0).tolist()}
 for i,m in enumerate(x['meshes']):
  for pr in m['primitives']:
   a=pr['attributes']; print('original',src,i,calc(accessor(a['POSITION']),accessor(a['TEXCOORD_0']),accessor(pr['indices'])))
 for z in sorted((p/'derived').glob(src+'*.npz')):
  x2=np.load(z); print('derived',z.stem,calc(x2['positions'],x2['uv'],x2['indices']))
