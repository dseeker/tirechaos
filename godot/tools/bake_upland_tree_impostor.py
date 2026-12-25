#!/usr/bin/env python3
"""CPU rasterize the actual converted CC0 source LOD2 to 4 azimuth real
alpha sprites. No generative imagery; original textured triangle raster,
orthographic camera and depth buffer, true source MASK alpha. Only the
distant visual LOD; real physical tree and near 3D meshes unaffected."""
from pathlib import Path
import struct,json,io,hashlib,math,sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
root=Path(__file__).resolve().parents[1]
species=sys.argv[1]
folder=root/"assets/models/upland_mature"/species
raw=(folder/(species+"_lod2.glb")).read_bytes()
length,kind=struct.unpack_from("<II",raw,12);doc=json.loads(raw[20:20+length]);offset=20+length
blen,_=struct.unpack_from("<II",raw,offset);binary=raw[offset+8:offset+8+blen]
dtypes={5126:"<f4",5125:"<u4",5123:"<u2",5121:"u1",5122:"<i2",5120:"i1"};dims={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
def values(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
 dtype=np.dtype(dtypes[a['componentType']]);n=dims[a['type']];stride=v.get('byteStride',n*dtype.itemsize)
 addr=v.get('byteOffset',0)+a.get('byteOffset',0)
 arr=np.ndarray((a['count'],n),dtype=dtype,buffer=binary,offset=addr,strides=(stride,dtype.itemsize)).copy()
 if a.get('normalized',False):
  if dtype.kind=='u':arr=arr.astype(np.float32)/np.iinfo(dtype).max
  else:arr=np.maximum(arr.astype(np.float32)/np.iinfo(dtype).max,-1.)
 return arr
def texture(index):
 tex=doc['textures'][index];image=doc['images'][tex['source']];v=doc['bufferViews'][image['bufferView']]
 b=binary[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
 return np.asarray(Image.open(io.BytesIO(b)).convert('RGBA'),dtype=np.float32)/255
meshes=[]
for node in doc['nodes']:
 if 'mesh' not in node:continue
 assert 'rotation' not in node and 'matrix' not in node
 scale=np.array(node.get('scale',[1,1,1]));trans=np.array(node.get('translation',[0,0,0]))
 for prim in doc['meshes'][node['mesh']]['primitives']:
  p=values(prim['attributes']['POSITION'])*scale+trans
  n=values(prim['attributes']['NORMAL'])/scale;n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8)
  uv=values(prim['attributes']['TEXCOORD_0'])
  inds=values(prim['indices']).astype(int).reshape(-1,3)
  mat=doc['materials'][prim['material']];pbr=mat.get('pbrMetallicRoughness',{})
  img=texture(pbr['baseColorTexture']['index']) if 'baseColorTexture' in pbr else np.ones((1,1,4))
  factor=np.array(pbr.get('baseColorFactor',[1,1,1,1]))
  meshes.append((p,n,uv,inds,img,factor,mat.get('alphaMode','OPAQUE'),mat.get('alphaCutoff',.5)))
allp=np.concatenate([m[0] for m in meshes]);base=allp.min(0);top=allp.max(0)
W,H=256,512
width=float(max(top[0]-base[0],top[2]-base[2])*1.15);min_y=float(base[1]-.08);max_y=float(top[1]+.12)
def bake(deg):
 a=math.radians(deg);direction=np.array([math.sin(a),0,math.cos(a)]);right=np.array([math.cos(a),0,-math.sin(a)])
 depth=np.full((H,W),-1e9,dtype=np.float32);result=np.zeros((H,W,4),dtype=np.float32)
 for pos,norm,uv,inds,tex,factor,mode,cutoff in meshes:
  pix=np.stack([(pos@right/width+.5)*W,(1-(pos[:,1]-min_y)/(max_y-min_y))*H],axis=1)
  dist=pos@direction
  for ind in inds:
   a,b,c=pix[ind];u=b-a;v=c-a;den=u[0]*v[1]-u[1]*v[0]
   if abs(den)<1e-5:continue
   lo=np.maximum([0,0],np.floor(np.min([a,b,c],axis=0)).astype(int))
   hi=np.minimum([W-1,H-1],np.ceil(np.max([a,b,c],axis=0)).astype(int))
   if (hi<lo).any():continue
   x,y=np.meshgrid(np.arange(lo[0],hi[0]+1)+.5,np.arange(lo[1],hi[1]+1)+.5)
   dx=x-a[0];dy=y-a[1];t=(dx*v[1]-dy*v[0])/den;z=(u[0]*dy-u[1]*dx)/den
   mask=(t>=0)&(z>=0)&(t+z<=1)
   if not mask.any():continue
   d=dist[ind[0]]+(dist[ind[1]]-dist[ind[0]])*t+(dist[ind[2]]-dist[ind[0]])*z
   current=depth[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
   mask&=d>current
   if not mask.any():continue
   puv=uv[ind[0]]+(uv[ind[1]]-uv[ind[0]])*t[...,None]+(uv[ind[2]]-uv[ind[0]])*z[...,None]
   ty=np.clip((np.mod(puv[...,1],1)*tex.shape[0]).astype(int),0,tex.shape[0]-1)
   tx=np.clip((np.mod(puv[...,0],1)*tex.shape[1]).astype(int),0,tex.shape[1]-1)
   color=tex[ty,tx]*factor
   if mode=="MASK":mask&=color[...,3]>=cutoff
   if not mask.any():continue
   pn=norm[ind[0]]+(norm[ind[1]]-norm[ind[0]])*t[...,None]+(norm[ind[2]]-norm[ind[0]])*z[...,None]
   shade=.82+.17*np.clip(pn[...,1],0,1)+.05*np.abs(pn@direction)
   color[...,:3]=np.clip(color[...,:3]*shade[...,None]*1.05,0,1);color[...,3]=1
   current[mask]=d[mask]
   dest=result[lo[1]:hi[1]+1,lo[0]:hi[0]+1];dest[mask]=color[mask]
 high=Image.fromarray(np.uint8(np.clip(result*255,0,255)),'RGBA')
 # Downsample premultiplied RGBA via Pillow, then nearest visible RGB
 # padding only at fully transparent texels to avoid dark mip halos.
 small=high.resize((128,256),Image.Resampling.LANCZOS)
 ar=np.asarray(small).copy();alpha=ar[:,:,3];visible=alpha>=128
 assert visible.mean()>.025,visible.mean()
 _,ii=distance_transform_edt(~visible,return_indices=True)
 hidden=alpha==0;ar[hidden,:3]=ar[ii[0][hidden],ii[1][hidden],:3]
 return Image.fromarray(ar,'RGBA'),float(visible.mean())
atlas=Image.new('RGBA',(512,256));fractions=[]
for i,angle in enumerate([0,90,180,270]):
 im,cover=bake(angle);atlas.paste(im,(128*i,0));fractions.append(cover)
out=folder/"actual_impostor.png";atlas.save(out)
meta={"source":species+"_lod2.glb","source_sha256":hashlib.sha256(raw).hexdigest(),"atlas_sha256":hashlib.sha256(out.read_bytes()).hexdigest(),"azimuths_deg":[0,90,180,270],"viewport_side_orthographic_m":[width,min_y,max_y],"rendered_source_triangles":sum(len(m[3]) for m in meshes),"alpha_coverage":fractions,"actual_bounds":[base.tolist(),top.tolist()],"purpose":"Actual source triangle rasterized alpha-cutout distant visual impostor, no collision or generated image."}
(folder/"IMPOSTOR.json").write_text(json.dumps(meta,indent=2)+"\n")
print(meta)
