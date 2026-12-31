#!/usr/bin/env python3
'''Extract intact licensed real source grass leaf islands, retaining all original faces and UVs.''' 
import argparse,hashlib,json,math,pathlib,struct
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P=argparse.ArgumentParser();P.add_argument('source');P.add_argument('output');a=P.parse_args();out=pathlib.Path(a.output);out.mkdir(parents=True,exist_ok=True)
def sha(b):return hashlib.sha256(b).hexdigest()
raw=pathlib.Path(a.source).read_bytes();assert sha(raw)=='84da62172126a60d394706332a6e4c4386f5243e8df9de738edecfba85994c8b'
n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);data=raw[28+n:]
def acc(i):
 x=j['accessors'][i];v=j['bufferViews'][x['bufferView']];off=v.get('byteOffset',0)+x.get('byteOffset',0);typ={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[x['componentType']];dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[x['type']];dt=np.dtype(typ);stride=v.get('byteStride',dim*dt.itemsize);return np.ndarray((x['count'],dim),dtype=dt,buffer=data,offset=off,strides=(stride,dt.itemsize)).copy()
# Actual narrow source blade and distinct source curved leaves, selected on
# original geometry aspect + photographed atlas regions. No reconstructed leaf.
chosen=[('Plane.042',3),('Plane.045',6),('Plane.043',8),('Plane.055',1)]
model={'asset':{'version':'2.0','generator':'Tire Chaos exact source leaf island extraction'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'buffers':[{}],'bufferViews':[],'accessors':[]};buffer=bytearray();manifest=[]
def add(arr,target,kind,ctype):
 idx=len(model['bufferViews']);buf=arr.tobytes();off=len(buffer);buffer.extend(buf);buffer.extend(b'\0'*((-len(buffer))%4));model['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(buf),'target':target});a={'bufferView':idx,'componentType':ctype,'count':int(len(arr)),'type':kind};
 if target==34962 and kind=='VEC3':a['min']=arr.min(0).tolist();a['max']=arr.max(0).tolist()
 model['accessors'].append(a);return len(model['accessors'])-1
for vi,(name,ci) in enumerate(chosen):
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
 meshname=f'ActualSourceLeaf_{vi}';attrs={'POSITION':add(dst,34962,'VEC3',5126),'NORMAL':add(normal,34962,'VEC3',5126),'TANGENT':add(tangent4,34962,'VEC4',5126),'TEXCOORD_0':add(source_uv.astype('<f4'),34962,'VEC2',5126),'TEXCOORD_1':add(uv1,34962,'VEC2',5126)};idx=add(face,34963,'SCALAR',5123);model['meshes'].append({'name':meshname,'primitives':[{'attributes':attrs,'indices':idx,'mode':4}]});model['nodes'].append({'mesh':vi,'name':meshname});model['scenes'][0]['nodes'].append(vi)
 manifest.append({'variant':meshname,'actual_source_mesh':name,'actual_connected_component':ci,'source_vertices':len(ids),'source_faces':len(faces),'source_height_m':h,'source_root':root.tolist(),'source_yaw_radians':angle,'actual_source_vertex_indices_sha256':sha(ids.astype('<u4').tobytes()),'actual_source_positions_sha256':sha(src.astype('<f4').tobytes()),'actual_source_uv0_sha256':sha(source_uv.astype('<f4').tobytes()),'actual_source_faces_sha256':sha(faces.astype('<u4').tobytes()),'actual_output_triangles':len(faces),'unit_height_template':True})
model['buffers'][0]['byteLength']=len(buffer);js=json.dumps(model,separators=(',',':')).encode();js+=b' '*((-len(js))%4);header=struct.pack('<III',0x46546c67,2,12+8+len(js)+8+len(buffer));blob=header+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(buffer),0x004e4942)+buffer;(out/'actual_source_leaf_variants.glb').write_bytes(blob)
info={'source':'Poly Haven Grass Medium 01 CC0, exact existing source asset','license':'CC0','url':'https://polyhaven.com/a/grass_medium_01','original_glb_sha256':sha(raw),'original_source_atlas':'assets/irish_surface/grass_medium_01_color.png','actual_source_atlas_sha256':'0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5','actual_output_glb_sha256':sha(blob),'actual_output_bytes':len(blob),'variants':manifest,'actual_source_normal_sha256':'54337a5d6afd01c19b3b9dfef5295895c0e08b947cdd3b4e366fc95c2f852f9f','actual_source_orm_sha256':'f0604bcc743d5d05e8904f9c001b1d290c24684f08299f62f722c78786251043','note':'Derived tangent basis from exact source UV and geometry. Uniform unit-height templates; actual runtime must scale to honest 6-12 cm. Original atlas UV0 unchanged; UV1 is normalized procedural bend coordinate only. Every original connected component face retained.'};(out/'SOURCES.json').write_text(json.dumps(info,indent=2)+'\n');print(json.dumps(info,indent=2))
