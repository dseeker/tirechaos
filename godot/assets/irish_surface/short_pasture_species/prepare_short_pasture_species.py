#!/usr/bin/env python3
'''Extract intact licensed real source grass leaf islands, retaining all original faces and UVs.''' 
import argparse,hashlib,json,math,pathlib,struct
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P=argparse.ArgumentParser();P.add_argument('source01');P.add_argument('source02');P.add_argument('output');a=P.parse_args();out=pathlib.Path(a.output);out.mkdir(parents=True,exist_ok=True)
def sha(b):return hashlib.sha256(b).hexdigest()
raws=[pathlib.Path(a.source01).read_bytes(),pathlib.Path(a.source02).read_bytes()]
assert [sha(raw) for raw in raws]==['84da62172126a60d394706332a6e4c4386f5243e8df9de738edecfba85994c8b','7cbd3281dc3a443fc79acbe2af0100133a967bb296f6eed85531c1ac9ccbcece']
j={};data=b''
def acc(i):
 x=j['accessors'][i];v=j['bufferViews'][x['bufferView']];off=v.get('byteOffset',0)+x.get('byteOffset',0);typ={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[x['componentType']];dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[x['type']];dt=np.dtype(typ);stride=v.get('byteStride',dim*dt.itemsize);return np.ndarray((x['count'],dim),dtype=dt,buffer=data,offset=off,strides=(stride,dt.itemsize)).copy()
# Actual narrow source blade and distinct source curved leaves, selected on
# original geometry aspect + photographed atlas regions. No reconstructed leaf.
chosen=[(0,'Plane.042',2),(0,'Plane.043',2),(0,'Plane.045',2),(0,'Plane.055',0),(1,'Plane.003',1),(1,'Plane.003',22),(1,'Plane.001',3),(1,'Plane.003',23)]
model={'asset':{'version':'2.0','generator':'Tire Chaos exact source leaf island extraction'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'buffers':[{}],'bufferViews':[],'accessors':[]};buffer=bytearray();manifest=[]
def add(arr,target,kind,ctype):
 idx=len(model['bufferViews']);buf=arr.tobytes();off=len(buffer);buffer.extend(buf);buffer.extend(b'\0'*((-len(buffer))%4));model['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(buf),'target':target});a={'bufferView':idx,'componentType':ctype,'count':int(len(arr)),'type':kind};
 if target==34962 and kind=='VEC3':a['min']=arr.min(0).tolist();a['max']=arr.max(0).tolist()
 model['accessors'].append(a);return len(model['accessors'])-1
for vi,(species,name,ci) in enumerate(chosen):
 raw=raws[species];n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);data=raw[28+n:]
 q=next(m for m in j['meshes'] if m['name']==name)['primitives'][0];v=acc(q['attributes']['POSITION']);norm=acc(q['attributes']['NORMAL']);uv=acc(q['attributes']['TEXCOORD_0']);inds=acc(q['indices']).reshape(-1,3);r=np.concatenate((inds[:,0],inds[:,1],inds[:,2]));c=np.concatenate((inds[:,1],inds[:,2],inds[:,0]));ncomp,l=connected_components(coo_matrix((np.ones(len(r)),(r,c)),shape=(len(v),len(v))),directed=False)
 ids=np.where(l==ci)[0];src=v[ids].copy();source_uv=uv[ids].copy();faces=inds[l[inds[:,0]]==ci];assert (l[faces]==ci).all();remap=np.full(len(v),-1,dtype=np.int64);remap[ids]=np.arange(len(ids));face=remap[faces].astype('<u2').reshape(-1,1)
 ymin=float(src[:,1].min());h=float(np.ptp(src[:,1]));root=src[src[:,1]<ymin+.1*h].mean(0);root[1]=ymin;top=src[src[:,1]>ymin+.8*h].mean(0);delta=top-root;angle=math.atan2(float(delta[0]),float(delta[2]));rot=np.array([[math.cos(angle),0,-math.sin(angle)],[0,1,0],[math.sin(angle),0,math.cos(angle)]],dtype=np.float64)
 # Actual intact source positions, rigid yaw and uniform unit-height map.
 dst=((src-root)/h)@rot.T;dst=dst.astype('<f4');normal=(norm[ids]@rot.T).astype('<f4');normal/=np.linalg.norm(normal,axis=1)[:,None];t=np.clip(dst[:,1],0,1);u=(dst[:,0]-dst[:,0].min())/max(float(np.ptp(dst[:,0])),1e-8);uv1=np.stack((u,t),axis=1).astype('<f4')
 # Derived tangent basis from the exact intact source position/UV triangles.
 tang=np.zeros_like(dst,dtype=np.float64);bitang=np.zeros_like(dst,dtype=np.float64)
 for ta,tb,tc in face.reshape(-1,3):
  p1=dst[tb]-dst[ta];p2=dst[tc]-dst[ta];u1=source_uv[tb]-source_uv[ta];u2=source_uv[tc]-source_uv[ta];det=float(u1[0]*u2[1]-u1[1]*u2[0])
  if abs(det)<1e-10:continue
  tangent=(p1*u2[1]-p2*u1[1])/det;bitangent=(p2*u1[0]-p1*u2[0])/det
  for ti in (ta,tb,tc):tang[ti]+=tangent;bitang[ti]+=bitangent
 tangent4=[]
 for ni,T,B in zip(normal,tang,bitang):
  T=T-ni*np.dot(ni,T)
  if np.linalg.norm(T)<1e-8:T=np.cross(ni,[0,1,0])
  if np.linalg.norm(T)<1e-8:T=np.cross(ni,[1,0,0])
  T/=np.linalg.norm(T);tangent4.append([*T,1.0 if np.dot(np.cross(ni,T),B)>=0.0 else -1.0])
 tangent4=np.array(tangent4,dtype='<f4')
 meshname=f'ActualNarrowLeaf_{vi}';attrs={'POSITION':add(dst,34962,'VEC3',5126),'NORMAL':add(normal,34962,'VEC3',5126),'TANGENT':add(tangent4,34962,'VEC4',5126),'TEXCOORD_0':add(source_uv.astype('<f4'),34962,'VEC2',5126),'TEXCOORD_1':add(uv1,34962,'VEC2',5126)};idx=add(face,34963,'SCALAR',5123);model['meshes'].append({'name':meshname,'primitives':[{'attributes':attrs,'indices':idx,'mode':4}]});model['nodes'].append({'mesh':vi,'name':meshname});model['scenes'][0]['nodes'].append(vi)
 manifest.append({'variant':meshname,'source_asset':species+1,'actual_source_mesh':name,'actual_connected_component':ci,'source_vertices':len(ids),'source_faces':len(faces),'source_height_m':h,'source_root':root.tolist(),'source_yaw_radians':angle,'actual_source_vertex_indices_sha256':sha(ids.astype('<u4').tobytes()),'actual_source_positions_sha256':sha(src.astype('<f4').tobytes()),'actual_source_uv0_sha256':sha(source_uv.astype('<f4').tobytes()),'actual_source_faces_sha256':sha(faces.astype('<u4').tobytes()),'actual_output_triangles':len(faces),'unit_height_template':True})
# Original photographed whole tuft silhouettes in the first source atlas.
# Supporting geometry is generated, not represented as an original source
# mesh. Each card is gently curved and contains the actual unmodified alpha.
regions=[(196,778,451,902),(593,779,811,900),(24,898,205,1005),(270,925,542,1007),(648,910,920,1008)]
for vi,rect in enumerate(regions):
 x0,y0,x1,y1=rect;aspect=(x1-x0)/(y1-y0);pts=[];nrm=[];uv=[];uv1=[];tan=[];faces=[]
 for card in range(3):
  theta=card*math.pi/3.+[.10,-.08,.14][card]+vi*.11;side=np.array([math.cos(theta),0,math.sin(theta)]);front=np.array([-side[2],0,side[0]]);base=len(pts)
  for k,t in enumerate([0.,.31,.67,1.]):
   # True source photo aspect not stretched. Original alpha does silhouette.
   bow=(.055+.018*card)*t*t;zoff=.015*math.sin(vi+card)*t
   for edge in [-1,1]:
    p=side*(edge*aspect*.5+zoff)+front*bow+np.array([0,t,0]);pts.append(p);nrm.append(front);tan.append([*side,1.]);uv.append([(x0+(x1-x0)*(edge+1)*.5)/1024.,(y1-(y1-y0)*t)/1024.]);uv1.append([(edge+1)*.5,t])
   if k:
    a0=base+(k-1)*2;a1=a0+1;b0=base+k*2;b1=b0+1;faces.extend([a0,a1,b0,a1,b1,b0])
 name=f'PhotoTuft_{vi}';pts=np.array(pts,dtype='<f4');nrm=np.array(nrm,dtype='<f4');tan=np.array(tan,dtype='<f4');uv=np.array(uv,dtype='<f4');uv1=np.array(uv1,dtype='<f4');face=np.array(faces,dtype='<u2').reshape(-1,1)
 attrs={'POSITION':add(pts,34962,'VEC3',5126),'NORMAL':add(nrm,34962,'VEC3',5126),'TANGENT':add(tan,34962,'VEC4',5126),'TEXCOORD_0':add(uv,34962,'VEC2',5126),'TEXCOORD_1':add(uv1,34962,'VEC2',5126)};idx=add(face,34963,'SCALAR',5123);mi=len(model['meshes']);model['meshes'].append({'name':name,'primitives':[{'attributes':attrs,'indices':idx,'mode':4}]});model['nodes'].append({'mesh':mi,'name':name});model['scenes'][0]['nodes'].append(mi)
 manifest.append({'variant':name,'source_asset':1,'generated_support_geometry':True,'exact_source_photo_rectangle_px':rect,'actual_output_triangles':len(faces)//3,'unit_height_template':True,'source_texture':'grass_medium_01_color.png'})
model['buffers'][0]['byteLength']=len(buffer);js=json.dumps(model,separators=(',',':')).encode();js+=b' '*((-len(js))%4);header=struct.pack('<III',0x46546c67,2,12+8+len(js)+8+len(buffer));blob=header+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(buffer),0x004e4942)+buffer;(out/'actual_short_pasture_species.glb').write_bytes(blob)
info={'source':'Poly Haven Grass Medium01 and Medium02 CC0 existing original source assets, exact available atlas photographs','license':'CC0','urls':['https://polyhaven.com/a/grass_medium_01','https://polyhaven.com/a/grass_medium_02'],'original_glb_sha256':[sha(raw) for raw in raws],'existing_atlas_sha256':['0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5','8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2'],'existing_normal_sha256':['54337a5d6afd01c19b3b9dfef5295895c0e08b947cdd3b4e366fc95c2f852f9f','e9c82a0a4926ced10663c60e82030b923f1de52dd93bc4717a347e02298e0c6e'],'existing_orm_sha256':['f0604bcc743d5d05e8904f9c001b1d290c24684f08299f62f722c78786251043','1ee22fccee5c7ed24e69536c36809e0f33226fd1cc5064ff9f51d5636133b467'],'actual_output_glb_sha256':sha(blob),'actual_output_bytes':len(blob),'variants':manifest,'note':'Eight intact narrow original connected source islands keep all original faces and UV0; derived tangent basis from exact geometry/UV. Five generated curved crossed supporting meshes use actual untouched existing photographed fine tuft alpha regions from source01; these are not original source mesh geometry. All templates uniformly height1, runtime real ground scale and actual tire solver pressure. Original source atlases and normal/ORM unchanged.'};(out/'SOURCES.json').write_text(json.dumps(info,indent=2)+'\n');print(json.dumps(info,indent=2))
