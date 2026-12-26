#!/usr/bin/env python3
"""Derive terrain horizon visibility from the existing CC source DEM alone.
No external imagery, height inference, or elevation edits. Requires NumPy/Pillow.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import numpy as np
from PIL import Image

SUN = np.array([-.43, .68, .59], dtype=np.float64)


def smooth(a, b, x):
    p = np.clip((x-a)/(b-a), 0, 1)
    return p*p*(3-2*p)


def source(path):
    raw = path.read_bytes()
    m = re.search(rb'elevation_m\s*=\s*PackedFloat32Array\((.*?)\)', raw, re.S)
    h = np.fromstring(m.group(1).decode(), sep=',', dtype=np.float32).reshape(257,257)
    return h, hashlib.sha256(raw).hexdigest()


def horizon(h, direction, split_m=None):
    # Sample the original triangular surface (same diagonal as Jolt). The
    # ray spacing grows at range; finite-domain occlusion is a lower bound.
    gz, gx = np.mgrid[:257,:257].astype(np.float32)
    max_tangent = np.zeros_like(h)
    remote_tangent = np.zeros_like(h)
    offsets = np.unique(np.r_[np.arange(1,65,.5), np.arange(65,129,1), np.arange(129,365,2)])
    direction = np.array(direction, dtype=np.float32)
    direction /= np.linalg.norm(direction)
    for r in offsets:
        x = gx + direction[0]*r
        z = gz + direction[1]*r
        inside = (x>=0)&(z>=0)&(x<=256)&(z<=256)
        ix = np.minimum(np.clip(x,0,256).astype(np.int32),255)
        iz = np.minimum(np.clip(z,0,256).astype(np.int32),255)
        u,v = np.clip(x,0,256)-ix, np.clip(z,0,256)-iz
        a,b,c,d = h[iz,ix],h[iz,ix+1],h[iz+1,ix],h[iz+1,ix+1]
        height = np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
        tangent=np.where(inside,(height-h)/(r*30),0)
        max_tangent = np.maximum(max_tangent,tangent)
        if split_m is not None and r*30>=split_m: remote_tangent=np.maximum(remote_tangent,tangent)
    return max_tangent if split_m is None else (max_tangent,remote_tangent)


def old_surface_errors(h):
    # Exact current coarse fan topology at original 30m posts. Shared tile
    # boundaries include every source vertex; fan center is also a real post.
    e=[]
    for tz in range(8):
        for tx in range(8):
            v=h[tz*32:tz*32+33,tx*32:tx*32+33]
            for z in range(0,32,4):
                for x in range(0,32,4):
                    pts=[(x+d,z) for d in range(0,4,1 if z==0 else 4)]
                    pts.extend((x+4,z+d) for d in range(0,4,1 if x+4==32 else 4))
                    pts.extend((x+4-d,z+4) for d in range(0,4,1 if z+4==32 else 4))
                    pts.extend((x,z+4-d) for d in range(0,4,1 if x==0 else 4))
                    center=np.array([x+2,z+2]); p=np.array(pts)
                    q=np.array([(xx,zz) for zz in range(z,z+5) for xx in range(x,x+5)])
                    result=np.full(len(q),np.nan)
                    for j in range(len(p)):
                        a,b=p[j],p[(j+1)%len(p)]
                        ab=np.stack((a-center,b-center),axis=1)
                        u,w=((q-center)@np.linalg.inv(ab).T).T
                        mask=(u>=-1e-8)&(w>=-1e-8)&(u+w<=1.00000001)
                        cen=v[z+2,x+2]
                        result[mask]=cen+(v[a[1],a[0]]-cen)*u[mask]+(v[b[1],b[0]]-cen)*w[mask]
                    assert np.isfinite(result).all()
                    e.extend(abs(result-v[q[:,1],q[:,0]]))
    return np.array(e)


def main():
    ap=argparse.ArgumentParser(); ap.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]); args=ap.parse_args()
    root=args.root; dem=root/'assets/elevation/everest/everest_dem_30m.tres'
    h, sha=source(dem)
    tan_sun=SUN[1]/np.linalg.norm(SUN[[0,2]])
    # Approximately 2-degree finite-grid transition, not an actual penumbra.
    sun_horizon,remote_horizon=horizon(h,SUN[[0,2]],420)
    direct=1-smooth(tan_sun-.035,tan_sun+.035,sun_horizon)
    remote_direct=1-smooth(tan_sun-.035,tan_sun+.035,remote_horizon)
    sky=np.zeros_like(h)
    for a in np.arange(8)*np.pi/4:
        t=horizon(h,(np.cos(a),np.sin(a)))
        sky+=1/(1+t*t)/8 # projected hemisphere approximation around vertical
    # B contains direct horizon from terrain at least 420m away, so near
    # pixels can receive the otherwise missing remote mountain occlusion.
    dz,dx=np.gradient(h,30)
    slope=1-1/np.sqrt(1+dx*dx+dz*dz)
    path=root/'assets/elevation/everest/everest_survey_relief.png'
    pixels=np.rint(np.clip(np.stack((direct,sky,remote_direct),axis=-1),0,1)*255).astype(np.uint8)
    Image.fromarray(pixels,'RGB').save(path,optimize=True)
    err=old_surface_errors(h)
    zones={}
    for name,mask in [('all',np.ones_like(h,dtype=bool)),('northern_half',np.indices(h.shape)[0]<128),('high>7500m',h>7500),('middle6500-7500m',(h>=6500)&(h<=7500)),('lower<6500m',h<6500)]:
        zones[name]={'posts':int(mask.sum()),'blocked_direct_fraction':float((direct[mask]<.5).mean()),'remote_420m_blocked_fraction':float((remote_direct[mask]<.5).mean()),'sky_mean':float(sky[mask].mean()),'sky_min':float(sky[mask].min()),'slope_gt_35deg_fraction':float((slope[mask]>(1-np.cos(np.deg2rad(35)))).mean())}
    for iz in range(2):
        for ix in range(2):
            mask=np.zeros_like(h,dtype=bool);mask[iz*128:(iz+1)*128+1,ix*128:(ix+1)*128+1]=True
            zones[f'quadrant_{ix}_{iz}']={'posts':int(mask.sum()),'blocked_direct_fraction':float((direct[mask]<.5).mean()),'remote_420m_blocked_fraction':float((remote_direct[mask]<.5).mean()),'sky_mean':float(sky[mask].mean())}
    report={'source_sha256':sha,'image_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'posts':int(h.size),'spacing_m':30,'sun_world':SUN.tolist(),'sun_elevation_deg':float(np.degrees(np.arctan(tan_sun))),'old_coarse_post_error_m':{'p50':float(np.percentile(err,50)),'p95':float(np.percentile(err,95)),'max':float(err.max()),'rms':float(np.sqrt(np.mean(err**2)))},'full_source_post_error_m':0,'old_coarse_triangles_per_tile':352,'full_source_triangles_per_tile':2048,'full_map_triangles':131072,'coverage':zones}
    # Exact old fan count: 64 cells*4 edges, +4*8 border cells*(4-1).
    assert report['old_coarse_triangles_per_tile']==64*4+4*8*3
    dest=root/'benchmarks/descent/everest-survey-relief';dest.mkdir(parents=True,exist_ok=True)
    (dest/'source_metrics.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))

if __name__=='__main__':main()
