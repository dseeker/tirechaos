#!/usr/bin/env python3
"""Independent exact existing RGBE solar ray measure; not absolute lux/weather."""
import argparse,hashlib,math,pathlib,json
import numpy as np
p=argparse.ArgumentParser();p.add_argument('hdr',type=pathlib.Path);a=p.parse_args()
assert hashlib.sha256(a.hdr.read_bytes()).hexdigest()=='430861cb722951c1eeff3b3c5762e7e73a610fcffc4186b5d828c5e7557fe1b4'
with a.hdr.open('rb') as f:
    while f.readline().strip():pass
    axis=f.readline().split();h,w=int(axis[1]),int(axis[3]);raw=np.zeros((h,w,4),np.uint8)
    assert (w,h)==(2048,1024)
    for y in range(h):
        u=f.read(4);assert u[:2]==b'\x02\x02' and u[2]*256+u[3]==w
        for c in range(4):
            x=0
            while x<w:
                n=f.read(1)[0];assert n
                if n>128:
                    k=n-128;raw[y,x:x+k,c]=f.read(1)[0];x+=k
                else:raw[y,x:x+n,c]=np.frombuffer(f.read(n),np.uint8);x+=n
    assert not f.read(1)
rgb=raw[:,:,:3].astype(float)*np.exp2(raw[:,:,3:4].astype(int)-136);luma=rgb@np.array([.2126,.7152,.0722]);az=(np.arange(w)+.5)*2*np.pi/w;el=np.pi/2-(np.arange(h)+.5)*np.pi/h;azm,elm=np.meshgrid(az,el);dirs=np.stack([np.sin(azm)*np.cos(elm),np.sin(elm),-np.cos(azm)*np.cos(elm)],axis=-1)
peak=np.unravel_index(luma.argmax(),luma.shape);assert peak==(267,1229)
angle=np.degrees(np.arccos(np.clip(dirs@dirs[peak],-1,1)));omega=np.cos(elm)*2*np.pi/w*np.pi/h;horizontal=np.maximum(0,np.sin(elm))*omega;cone=angle<=1.
v=(dirs[cone]*(luma[cone]*omega[cone])[:,None]).sum(0);v/=np.linalg.norm(v);azimuth=(math.degrees(math.atan2(v[0],-v[2]))+360)%360;elevation=math.degrees(math.asin(v[1]));half=(luma>=.5*luma.max())&(angle<2.);diameter=2*math.degrees(math.acos(1-omega[half].sum()/(2*np.pi)));ratio=float(np.sum(luma*horizontal*cone)/np.sum(luma*horizontal*~cone))
assert abs(azimuth-216.15562779287538)<1e-9 and abs(elevation-43.00521992328966)<1e-9 and abs(diameter-.5088845885090724)<1e-9 and abs(ratio-2.0086545761173653)<1e-9 and int(half.sum())==9
print(json.dumps({'actual_source_sha256':hashlib.sha256(a.hdr.read_bytes()).hexdigest(),'actual_source_rays':int(w*h),'solar_peak':[peak[1],peak[0]],'solar_azimuth_deg':azimuth,'solar_elevation_deg':elevation,'source_fwhm_equivalent_diameter_deg':diameter,'source_half_max_ray_count':int(half.sum()),'relative_direct_diffuse_horizontal':ratio,'stock_exponential_mor_model_m':-math.log(.05)/.00062,'clear_exponential_mor_model_m':-math.log(.05)/.00024,'actual_dingle_weather_measured':False,'actual_native_rendered':False},sort_keys=True,default=int))
