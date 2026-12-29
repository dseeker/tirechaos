#!/usr/bin/env python3
import hashlib,json,numpy as np,sys
from pathlib import Path
p=Path(sys.argv[1]); v=np.fromfile(p/'swiss_residual_rgba16f.bin',dtype='<f2').reshape(400,400,4).astype(float)
assert hashlib.sha256((p/'swiss_residual_rgba16f.bin').read_bytes()).hexdigest()=='f7b2321db8c8feeb283bf3cdbded97b4e483c277276c068fa444d80b2e27bb51'
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def eval_normal(prior,world,cover,distance):
 uv=(np.asarray(world)-[-500,360])/200
 if np.min(uv)<=0 or np.max(uv)>=1 or distance>=210 or cover[1]<=.20 or cover[0]>=1:return prior,0
 q=uv*400-.5; i=np.clip(np.floor(q).astype(int),0,399); j=np.minimum(i+1,399); f=np.clip(q-i,0,1)
 d=(1-f[0])*(1-f[1])*v[i[1],i[0]]+f[0]*(1-f[1])*v[i[1],j[0]]+(1-f[0])*f[1]*v[j[1],i[0]]+f[0]*f[1]*v[j[1],j[0]]
 e=smooth(.25,12.25,np.min(np.minimum(uv,1-uv))*200)
 w=min(d[3],e)*smooth(.20,.75,cover[1])*(1-cover[0])*(1-smooth(45,210,distance)); n=prior+w*d[:3];return n/np.linalg.norm(n),w
prior=np.array([0.,1.,0.]); y,x=np.unravel_index(np.argmax(np.linalg.norm(v[...,0:3],axis=-1)*v[...,3]),v.shape[:2]); world=[-500+(x+.5)*.5,360+(y+.5)*.5]
checks={}
for label,pose,cover,dist in [('near',world,[0,1,0],5),('mid',world,[0,1,0],125),('far',world,[0,1,0],210),('snow',world,[1,0,0],5),('grass',world,[0,0,1],5),('edge',[-499.75,460],[0,1,0],5),('outside',[-501,460],[0,1,0],5),('nonrepeat',[world[0]+200,world[1]],[0,1,0],5)]:
 n,w=eval_normal(prior,pose,cover,dist); checks[label]={'world_xz':pose,'weight':float(w),'normal':n.tolist(),'angle_deg':float(np.degrees(np.arccos(np.clip(n@prior,-1,1))))}
assert checks['near']['weight']==1 and checks['near']['angle_deg']>10 and 0<checks['mid']['weight']<1
for key in ('far','snow','grass','edge','outside','nonrepeat'):assert checks[key]['weight']==0 and checks[key]['normal']==prior.tolist()
print(json.dumps({'actual_source_cpu_sample_only':True,'native_render_claim':False,'checks':checks},indent=2))
