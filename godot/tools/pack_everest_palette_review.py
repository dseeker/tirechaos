#!/usr/bin/env python3
"""Build only isolated review textures from verified actual source; no world changes."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import minimum_filter,distance_transform_edt
from PIL import Image
N=193; COUNT=N*N
PACK='30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766'
REL='5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def save(out,name,arr,report):
 p=out/name;Image.fromarray(arr).save(p);report[name]={'sha256':sha(p),'bytes':p.stat().st_size,'dimensions':list(arr.shape[:2][::-1])}
def height_unit(x):
 # Each source displacement is a relative pattern, not a common datum.
 lo,hi=np.percentile(x,[5,95]);return np.rint(np.clip((x.astype(float)-lo)/max(1.,hi-lo),0,1)*255).astype('u1'),[float(lo),float(hi)]
def main():
 q=argparse.ArgumentParser(description=__doc__);q.add_argument('relative',type=Path);q.add_argument('uncertainty',type=Path);q.add_argument('source',type=Path);q.add_argument('out',type=Path);a=q.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 assert sha(a.relative)==REL and sha(a.uncertainty/'uncertainty-review-manifest.json')==PACK
 prior=json.loads((a.uncertainty/'uncertainty-review-manifest.json').read_text());source=json.loads((a.source/'source-manifest.json').read_text());npz=np.load(a.relative);raw=npz['source_raw_m'];valid=npz['source_valid'];report={'schema':'tire-chaos-everest-isolated-palette-v1','relative_sha256':REL,'quality_pack_sha256':PACK,'source_manifest_sha256':sha(a.source/'source-manifest.json'),'source_role':'Geology-informed analog material; NOT mapped facies','topographic_role':'Actual native4m source sampled 5m, relative slope and concavity only; datum unresolved','files':{},'tiles':{},'height_normalization':{}}
 for f in source['source_files']: assert sha(a.source/f['name'])==f['sha256']
 for name in ('marble_cliff_04','marble_cliff_05'):
  def read(channel,ext,mode=None):
   im=Image.open(a.source/f'{name}_{channel}_1k.{ext}');return np.array(im.convert(mode) if mode else im)
  color=read('diff','jpg','RGB');normal=read('nor_gl','png','RGB');rough=read('rough','jpg','L');height,norm=height_unit(read('disp','png'));report['height_normalization'][name]=norm
  save(a.out,name+'_albedo_height.png',np.dstack((color,height)),report['files']);save(a.out,name+'_normal_roughness.png',np.dstack((normal,rough)),report['files'])
 rawsnow=np.array(Image.open(a.source/'snow_02_disp_1k.png'));assert rawsnow.dtype==np.uint8 and np.all(rawsnow[:,:,0]==rawsnow[:,:,1]) and np.all(rawsnow[:,:,1]==rawsnow[:,:,2]) and np.all(rawsnow[:,:,3]==255);snow,norm=height_unit(rawsnow[:,:,0]);report['height_normalization']['snow_02']=norm;save(a.out,'snow_02_height.png',snow,report['files'])
 for name,t in prior['tiles'].items():
  b=a.uncertainty/(name+'.bin');assert sha(b)==t['sha256'];qv=np.frombuffer(b.read_bytes(),dtype='u1',offset=COUNT*5,count=COUNT).reshape(N,N).astype(bool);art=np.frombuffer(b.read_bytes(),dtype='u1',offset=COUNT*6,count=COUNT).reshape(N,N);kx,kz=t['key'];section=np.s_[kz*192:kz*192+N,kx*192:kx*192+N];z=raw[section].astype(float);v=qv&valid[section]&np.isfinite(z);z=np.where(v,z,0);safe=minimum_filter(v.astype('u1'),size=13,mode='constant',cval=0)>0;shape=np.zeros((N,N,4),dtype='u1')
  # Planar slope and directional opposite-pair curvature at exact distances.
  slopes=[];concavities=[]
  for off in (1,3,6):
   dx=(np.roll(z,-off,1)-np.roll(z,off,1))/(10*off);dz=(np.roll(z,-off,0)-np.roll(z,off,0))/(10*off);s=np.sqrt(dx*dx+dz*dz);slopes.append(s/np.sqrt(1+s*s))
   eastwest=(np.roll(z,-off,1)+np.roll(z,off,1))*.5-z;northsouth=(np.roll(z,-off,0)+np.roll(z,off,0))*.5-z
   # Positive only for local valley/bench cross-profile, normalize by radius.
   concavities.append(np.maximum(eastwest,northsouth)/(off*5.))
  conc=np.clip((.3*concavities[0]+.4*concavities[1]+.3*concavities[2])/.22,0,1)
  dist=distance_transform_edt(np.pad(safe,1,constant_values=False))[1:-1,1:-1]*5.;w=np.clip((dist-7.5)/30.,0,1);w=w*w*(3-2*w);weight=np.minimum(np.rint(w*255).astype('u1'),art);active=weight>0
  shape[:,:,0]=np.where(active,np.rint(conc*255),0);shape[:,:,1]=np.where(active,np.rint(slopes[1]*255),0);shape[:,:,2]=np.where(active,np.rint(np.maximum(slopes[0],slopes[2])*255),0);shape[:,:,3]=weight;assert not np.any(shape[~safe]);assert not np.any(shape[~qv]);assert not np.any(shape[~active]);
  save(a.out,name+'_shape.png',shape,report['files']);report['tiles'][name]={'qualified_shape_posts':int(safe.sum()),'active_posts':int(active.sum()),'full_posts':int((weight==255).sum()),'strong_concavity_posts':int((active&(conc>.4)).sum()),'slope15_above60_posts':int((active&(slopes[1]>.866)).sum())}
  if name=='uncovered':assert not np.any(shape)
 p=a.out/'palette-review-manifest.json';p.write_text(json.dumps(report,indent=2,sort_keys=True)+'\n');print(json.dumps(report,indent=2));print('manifest sha256',sha(p))
if __name__=='__main__':main()
