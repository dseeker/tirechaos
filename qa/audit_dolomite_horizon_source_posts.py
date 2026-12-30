#!/usr/bin/env python3
"""Independent source-metric audit of omitted registered 20m topographic posts.
No game asset edits, no screenshots, no new geographic acquisition.
Requires numpy and exact packaged native source root.
"""
from pathlib import Path
import argparse,hashlib,json,zlib
import numpy as np
p=argparse.ArgumentParser()
p.add_argument('source',type=Path,help='godot/assets/elevation/dolomite_geographic_horizon')
p.add_argument('--out',type=Path)
a=p.parse_args()
m=json.loads((a.source/'schlern_far_80m.json').read_text())
def grid(key,width):
    q=m[key];raw0=(a.source/q['encoded_file']).read_bytes()
    assert len(raw0)==q['encoded_bytes'] and hashlib.sha256(raw0).hexdigest()==q['encoded_sha256']
    raw=zlib.decompress(raw0)
    assert len(raw)==width*width*2 and hashlib.sha256(raw).hexdigest()==q['uncompressed_sha256']
    return np.frombuffer(raw,'<u2').reshape(width,width)*.1
far,near=grid('far_grid',1001),grid('near_grid',641)
v=np.arange(-6400,6401,20);x,z=np.meshgrid(v,v);r=np.maximum(abs(x),abs(z))
def sample(src,x,z,origin,step):
    ux=(x-origin)/step;uz=(z-origin)/step
    ix=np.minimum(np.floor(ux).astype(int),src.shape[1]-2);iz=np.minimum(np.floor(uz).astype(int),src.shape[0]-2)
    fx=ux-ix;fz=uz-iz
    return (src[iz,ix]*(1-fx)+src[iz,ix+1]*fx)*(1-fz)+(src[iz+1,ix]*(1-fx)+src[iz+1,ix+1]*fx)*fz
t=np.clip((r-5760)/640,0,1);t=t*t*(3-2*t)
def source(far,near):
    return near*(1-t)+sample(far,x,z,-40000,80)*t
ix=np.minimum(np.floor((x+6400)/40).astype(int),319);iz=np.minimum(np.floor((z+6400)/40).astype(int),319)
fx=((x+6400)/40)-ix;fz=((z+6400)/40)-iz
def old40(h):
    a=h[iz*2,ix*2];b=h[iz*2,ix*2+2];c=h[iz*2+2,ix*2];d=h[iz*2+2,ix*2+2]
    # Original actual ArrayMesh diagonal, not bilinear interpolation.
    return np.where(fx+fz<=1,a*(1-fx-fz)+b*fx+c*fz,d*(fx+fz-1)+b*(1-fz)+c*(1-fx))
h=source(far,near);stock=old40(h);err=h-stock
new=(r>=4640)&(r<=6400)&(((x+6400)%40!=0)|((z+6400)%40!=0))
sl=np.degrees(np.arctan(np.hypot(*np.gradient(h,20))))
def metric(sel):
    e=abs(err[sel])
    return {'samples':len(e),'rms_m':float(np.sqrt(np.mean(e**2))),'absolute_error_m_percentiles_50_90_95_99_100':[float(q) for q in np.percentile(e,[50,90,95,99,100])],'count_ge5m':int((e>=5).sum()),'count_ge10m':int((e>=10).sum()),'count_ge20m':int((e>=20).sum())}
# Emulate registered Godot PackedFloat32Array decode then world-relative
# Vector3.y storage; double arithmetic for actual triangle interpolation.
hf=(source(far.astype(np.float32).astype(np.float64),near.astype(np.float32).astype(np.float64))-900).astype(np.float32).astype(np.float64)
ef=abs(hf-old40(hf))[new]
q=np.argwhere(new)[np.argmax(abs(err[new]))];i,j=map(int,q)
out={'scope':'actual packaged registered 20m source relative to original40m exterior triangulation; excludes 480m datum seam; not original10m observations or physical collision/render','existing_source_notice':m['tinitaly_attribution'],'source_near_uncompressed_sha256':m['near_grid']['uncompressed_sha256'],'source_far_uncompressed_sha256':m['far_grid']['uncompressed_sha256'],'metrics_all':metric(new),'metrics_steep_ge35':metric(new&(sl>=35)),'metrics_steep_ge50':metric(new&(sl>=50)),'metrics_pure20_no_far_blend':metric(new&(r<=5760)),'maximum_absolute_error_source_post':{'world_xz':[int(x[i,j]),int(z[i,j])],'source_absolute_elevation_m':float(h[i,j]),'old40_triangle_absolute_elevation_m':float(stock[i,j]),'signed_source_minus_stock_m':float(err[i,j]),'measured_slope_deg':float(sl[i,j])},'world_y_float32_model':{'rms_m':float(np.sqrt(np.mean(ef**2))),'max_m':float(ef.max()),'thresholds':{str(k):{'count':int((ef>=k).sum()),'predeclared_1mm_representation_lower':int((ef>=k+.001).sum()),'predeclared_1mm_representation_upper':int((ef>=k-.001).sum())} for k in (5,10,20)}}}
assert out['metrics_all']['samples']==146832 and abs(err[i,j]+68.25)<1e-8 and [x[i,j],z[i,j]]==[4100,5500]
assert [out['world_y_float32_model']['thresholds'][str(k)]['predeclared_1mm_representation_lower'] for k in (5,10,20)]==[4368,1141,210]
assert [out['world_y_float32_model']['thresholds'][str(k)]['predeclared_1mm_representation_upper'] for k in (5,10,20)]==[4440,1152,211]
output=json.dumps(out,indent=2,allow_nan=False)+'\n'
if a.out:a.out.write_text(output)
print(output,end='')
