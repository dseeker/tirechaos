#!/usr/bin/env python3
import hashlib,json,numpy as np,sys
from pathlib import Path
crop,out=map(Path,sys.argv[1:]); out.mkdir(parents=True,exist_ok=True)
a=np.load(crop); fine=a['fine_0_5m'].astype(np.float64); coarse=a['coarse_at_fine_posts'].astype(np.float64)
assert fine.shape==coarse.shape==(400,400) and np.isfinite(fine).all() and np.isfinite(coarse).all()
def norm(h):
 z,x=np.gradient(h,.5,edge_order=1); n=np.stack((-x,np.ones_like(h),-z),-1); return n/np.linalg.norm(n,axis=-1,keepdims=True)
f,c=norm(fine),norm(coarse); d=f-c
rows,cols=np.indices((400,400)); dist=np.minimum.reduce([rows,cols,399-rows,399-cols])*.5
edge=np.clip(dist/12,0,1); edge=edge**2*(3-2*edge)
raw=np.concatenate([d,edge[...,None]],axis=-1).astype('<f2'); b=raw.tobytes(); (out/'swiss_residual_rgba16f.bin').write_bytes(b)
sha=lambda x:hashlib.sha256(x).hexdigest()
angle=np.degrees(np.arccos(np.clip(np.sum(f*c,axis=-1),-1,1)))
q=lambda x:[float(k) for k in np.percentile(x,[0,50,95,99,100])]
rec={'source_crop_sha256':sha(crop.read_bytes()),'fine_raw_sha256':sha(a['fine_0_5m'].tobytes()),'coarse_raw_sha256':sha(a['coarse_2m'].tobytes()),'data_sha256':sha(b),'dimensions':[400,400],'pitch_m':.5,'pixel_area_world_xz':[-500,360,-300,560],'alpha_edge_m':12,'channel_order':'signed world x,y,z normalized normal residual delta and alpha','normal_angle_degrees_percentiles_0_50_95_99_100':q(angle),'normal_residual_magnitude_percentiles_0_50_95_99_100':q(np.linalg.norm(d,axis=-1)),'half_quantization_max':float(np.max(np.abs(raw[...,:3].astype(float)-d))),'edge_alpha_exact_zero':bool(np.all(raw[[0,-1],:,3]==0) and np.all(raw[:,[0,-1],3]==0)),'interior_full_alpha_count':int(np.count_nonzero(raw[...,3]==1))}
assert rec['edge_alpha_exact_zero'] and rec['half_quantization_max']<.0005
(out/'source-metrics.json').write_text(json.dumps(rec,indent=2)+'\n');print(json.dumps(rec))
