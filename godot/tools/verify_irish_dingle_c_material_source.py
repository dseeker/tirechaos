#!/usr/bin/env python3
"""Independent actual atlas and float32 terrain shader-equivalent CPU audit, not GPU QA."""
import argparse, hashlib, json, pathlib, zlib
import numpy as np

p=argparse.ArgumentParser();p.add_argument('source',type=pathlib.Path);p.add_argument('positive',type=pathlib.Path);p.add_argument('dry',type=pathlib.Path);a=p.parse_args()
sha=lambda b:hashlib.sha256(b).hexdigest()
def read(arm):
    report=json.loads((arm/'source.json').read_text());raw=(arm/'atlas.rgba32f').read_bytes()
    assert not report['errors'] and sha(raw)==report['atlas_sha']
    return report,np.frombuffer(raw,'<f4').reshape(1178,721,4)
pr,positive=read(a.positive);dr,dry=read(a.dry)
assert np.array_equal(positive[:481],dry[:481]) and np.array_equal(positive[961:],dry[961:])
assert np.array_equal(positive[481:961,:,[0,3]],dry[481:961,:,[0,3]])
assert np.count_nonzero(dry[481:961,:,1:3])==0
assert np.count_nonzero(positive[481:961,:,1:3])==pr['water_recipe_triangles']
manifest=json.loads((a.source/'manifest.json').read_text())
def raw_source(key,typ):
    m=manifest['files'][key];b=b''.join((a.source/x['file']).read_bytes() for x in m['chunks']);assert sha(b)==m['compressed_sha256'];r=zlib.decompress(b);assert sha(r)==m['raw_sha256'];return np.frombuffer(r,typ).reshape(721,481).T
height=raw_source('height','<f4');classes=raw_source('classes','<u2')
assert np.array_equal(positive[:481,:,0],classes) and np.array_equal(positive[:481,:,1],height)
# Quarter-metre actual mesh sample positions, independent nearest class source.
xs=np.arange(-640,5121,dtype=np.int32);zs=np.arange(-1920,1921,dtype=np.int32)
ix=np.floor((xs.astype(np.float32)/4+160)/2+.5).astype(np.int32);iz=np.floor((zs.astype(np.float32)/4+480)/2+.5).astype(np.int32)
assert np.array_equal(ix,(xs+640+4)//8) and np.array_equal(iz,(zs+1920+4)//8)
count=0
for start in range(0,len(zs),96):
    z=iz[start:start+96];ref=classes[z[:,None],ix];actual=positive[z[:,None],ix,0];assert np.array_equal(ref,actual);count+=ref.size
# Native triangle heights under represented float32 in-game source points.
rows=np.fromfile(a.positive/'actual-pond-rows.f32','<f4').reshape(-1,5)
q=np.clip((rows[:,:2]-np.array([-160,-480],np.float32))/np.float32(2),0,np.array([720,480],np.float32));cells=np.minimum(np.floor(q),[719,479]).astype(np.int32);f=q-cells.astype(np.float32);x,z=cells.T;u,v=f.T
h0=positive[z,x,1];h1=positive[z,x+1,1];h2=positive[z+1,x,1];h3=positive[z+1,x+1,1];first=u+v<=1
h=np.where(first,h0+(h1-h0)*u+(h2-h0)*v,h3+(h2-h3)*(1-u)+(h1-h3)*(1-v));site=positive[z+481,x,np.where(first,1,2)].astype(int)-1
expected=rows[:,3]>0.5;candidate=(site==rows[:,2])&(h<rows[:,4]-np.float32(.025)-np.float32(.00005));false_wet=int(np.count_nonzero(candidate & ~expected));missing=expected & ~candidate;maximum=float((rows[:,4]-np.float32(.025)-h)[missing].max(initial=0));assert false_wet==0 and maximum<=.00006
# Exact source polygon and class restricted geographic interpolation support.
cell=positive[481:961,:720];clazz=cell[:,:,0].astype(int);oid=cell[:,:,3].astype(int);grass=np.isin(clazz,[1,8,12,22])&(oid>0)
macro=positive[1082:1178,:144];assert np.count_nonzero(macro[:,:,3])==9949 and np.all(macro[:,:,3][macro[:,:,3]!=0]==1)
xx,zz=np.meshgrid(np.arange(720)*2+1,np.arange(480)*2+1);qx=(xx-5)/10;qz=(zz-5)/10;lx=np.floor(qx).astype(int);lz=np.floor(qz).astype(int);fx=qx-lx;fz=qz-lz;coverage=np.zeros_like(qx);signal=np.zeros((*qx.shape,3))
for dx,dz in [(0,0),(1,0),(0,1),(1,1)]:
    sx=lx+dx;sz=lz+dz;valid=(sx>=0)&(sx<144)&(sz>=0)&(sz<96);sx=np.clip(sx,0,143);sz=np.clip(sz,0,95);mx=sx*5+2;mz=sz*5+2;sample=macro[sz,sx];same=(clazz==clazz[mz,mx])&(oid==oid[mz,mx]);w=valid*same*sample[:,:,3]*(fx if dx else 1-fx)*(fz if dz else 1-fz);coverage+=w;signal+=w[:,:,None]*sample[:,:,:3]
use=grass&(coverage>1e-5);r=np.clip(signal[use]/coverage[use,None]*2-1,-1,1);reference=np.array([.05874458,.34218358395989973,.23765169201001113]);luma=np.exp2(r[:,0]);g=reference[1]+r[:,1]*.16;b=reference[2]+r[:,2]*.10;assert np.all((luma>=.5)&(luma<=2)) and np.all((g>0)&(g<1)) and np.all((b>0)&(b<1))
print(json.dumps({'quarter_metre_nearest_classes':count,'class_mismatches':0,'physical_source_posts':int(classes.size),'actual_pond_rows':len(rows),'false_wet':false_wet,'conservative_exclusions':int(missing.sum()),'max_excluded_margin_m':maximum,'actual_source_grass_cells':int(grass.sum()),'same_polygon_macro_supported':int(use.sum()),'coverage_mean':float(coverage[grass].mean()),'coverage_p05_50_95':np.percentile(coverage[grass],[5,50,95]).tolist(),'bounded_luma_ratio_p05_50_95':np.percentile(luma,[5,50,95]).tolist(),'actual_water_recipe_codes':int(np.count_nonzero(positive[481:961,:,1:3])),'non_water_atlas_identical':True,'native_rendered':False},sort_keys=True))
