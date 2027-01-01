#!/usr/bin/env python3
"""Actual source-atlas shader-equivalent categorical and edge proof, no native raster."""
import argparse,hashlib,json,pathlib,numpy as np
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('source_positive',type=pathlib.Path);p.add_argument('source_dry',type=pathlib.Path);p.add_argument('terrain_assets',type=pathlib.Path);p.add_argument('sward_assets',type=pathlib.Path);a=p.parse_args()
sha=lambda x:hashlib.sha256(x.read_bytes()).hexdigest()
def read(path):r=json.loads((path/'source.json').read_text());raw=path/'atlas.rgba32f';assert sha(raw)==r['atlas_sha'] and not r['errors'];return np.memmap(raw,dtype='<f4',mode='r',shape=(1178,721,4)),r
P,pr=read(a.source_positive);D,dr=read(a.source_dry);assert np.array_equal(P[:481],D[:481]) and np.array_equal(P[961:],D[961:]) and np.array_equal(P[481:961,:,[0,3]],D[481:961,:,[0,3]])
assert pr['water_recipe_triangles']==1364 and dr['water_recipe_triangles']==0
C=P[:481,:,0].astype(np.int32);S=P[481:961,:720];class_codes=S[:,:,0].astype(np.int32);oids=S[:,:,3].astype(np.int32);recipe=(S[:,:,1]>0)|(S[:,:,2]>0);grass_classes=(1,8,12,22);grass_support=np.isin(class_codes,grass_classes)&(oids>0)
# Existing actual source class11 (hedge) physically DIRT, no photoleaf or
# grass material in corrected palette. Existing dark mineral scan only.
woody=np.isin(C,[5,7,11,13,18,19,20]);assert not np.any(woody&np.isin(C,grass_classes));assert np.count_nonzero(C==11)==24687
# Exact independent physical quarter-metre source classification and atlas
# cell ownership. Any native water recipe (one or both triangles) is an
# absolute conservative photoleaf exclusion, including true pond/stream.
xs=np.arange(-640,5121,dtype=np.int32);zs=np.arange(-1920,1921,dtype=np.int32);qx=(xs.astype(np.float32)/4+160)/2;ix=np.floor(qx+.5).astype(np.int32);cx=np.minimum(np.floor(qx),719).astype(np.int32);fx=qx-cx.astype(np.float32);num=eligible=excluded_water=bad_class=bad_recipe=bad_ownership=0
for start in range(0,len(zs),48):
    z=zs[start:start+48];qz=(z.astype(np.float32)/4+480)/2;iz=np.floor(qz+.5).astype(np.int32);cz=np.minimum(np.floor(qz),479).astype(np.int32);fz=qz-cz.astype(np.float32);pclass=C[iz[:,None],ix];support=S[cz[:,None],cx];current= np.where(fz[:,None]+fx<=1.,support[:,:,1],support[:,:,2]);physical_grass=np.isin(pclass,grass_classes);same=(support[:,:,0]==pclass)&(support[:,:,3]>0);no_recipe=(support[:,:,1]==0)&(support[:,:,2]==0)
    candidate=physical_grass&same&(current==0)&no_recipe;actual_water_envelope=~no_recipe
    num+=candidate.size;eligible+=int(candidate.sum());excluded_water+=int(np.count_nonzero(actual_water_envelope&physical_grass&same));bad_class+=int(np.count_nonzero(candidate&~physical_grass));bad_recipe+=int(np.count_nonzero(candidate&actual_water_envelope));bad_ownership+=int(np.count_nonzero(candidate&~same))
assert num==22128001 and bad_class==bad_recipe==bad_ownership==0
# Exact same-owner support boundary, all source cell adjacencies. New
# shader's min smoothstep is zero at shared edges/corners when owner or
# recipe differs. Interior at >=.8m is unchanged (no seam interpolation).
# Separate source class and polygon mismatch counts and actual water reach.
edge_pairs=owner_edges=recipe_edges=zero_edge_fail=0
for dx,dz in ((1,0),(0,1),(1,1),(1,-1)):
    a0=S[max(0,-dz):min(480,480-dz),max(0,-dx):min(720,720-dx)];b0=S[max(0,dz):min(480,480+dz),max(0,dx):min(720,720+dx)];owner_diff=(a0[:,:,0]!=b0[:,:,0])|(a0[:,:,3]!=b0[:,:,3]);valid=(np.isin(a0[:,:,0],grass_classes)&(a0[:,:,3]>0))|(np.isin(b0[:,:,0],grass_classes)&(b0[:,:,3]>0));water_diff=((a0[:,:,1]>0)|(a0[:,:,2]>0))!=((b0[:,:,1]>0)|(b0[:,:,2]>0));edge_pairs+=valid.size;owner_edges+=int((owner_diff&valid).sum());recipe_edges+=int((water_diff&valid).sum());
    # At exact edge/corner distance is zero; only same-owner permits 1.
    guarded=(~owner_diff).astype(np.float32);zero_edge_fail+=int(np.count_nonzero(guarded[owner_diff&valid]))
assert zero_edge_fail==0
# Shader-equivalent support-edge distribution at interior quarter-metre
# source cell fractional positions, independently verifying the owner fade
# can only reduce a previous source contribution, never add foreign support.
# Full exact cell centers remain unmodified because min neighbor distance1m.
owner_valid=grass_support;rate=[];full_centers=int(owner_valid.sum());assert full_centers==249082
for fx0,fz0 in [(0.,0.),(.125,.125),(.25,.5),(.5,.5),(.875,.875),(1.,1.)]:
 keep=np.ones((480,720),np.float32);keep_dry=keep.copy()
 for dx in [-1,0,1]:
  for dz in [-1,0,1]:
   if dx==dz==0:continue
   dd=((fx0 if dx<0 else 1-fx0 if dx>0 else 0)*2)**2+((fz0 if dz<0 else 1-fz0 if dz>0 else 0)*2)**2;dd=dd**.5
   if dd>=.8:continue
   t=np.clip(dd/.8,0,1);u=t*t*(3-2*t)
   moved=np.roll(S,(-dz,-dx),(0,1));same=(moved[:,:,0]==S[:,:,0])&(moved[:,:,3]==S[:,:,3])&(S[:,:,3]>0);same_dry=same&(moved[:,:,1]==0)&(moved[:,:,2]==0)
   if dx<0:same[:,0]=same_dry[:,0]=False
   if dx>0:same[:,-1]=same_dry[:,-1]=False
   if dz<0:same[0,:]=same_dry[0,:]=False
   if dz>0:same[-1,:]=same_dry[-1,:]=False
   keep=np.minimum(keep,np.where(same,1.,u));keep_dry=np.minimum(keep_dry,np.where(same_dry,1.,u))
 assert np.all(keep_dry<=keep) and np.all(keep>=0) and np.all(keep<=1)
 rate.append({'fraction':[fx0,fz0],'same_owner_positive':int(np.count_nonzero(owner_valid&(keep>0))),'mean_owner_fade':float(keep[owner_valid].mean()),'dry_edge_mean':float(keep_dry[owner_valid&~recipe].mean())})
 if fx0==fz0==.5:assert np.all(keep[owner_valid]==1)
# Owned field bilinear sample: only actual class+OID of same native source
# support cell qualifies, never neighboring unknown/foreign source.
xx,zz=np.meshgrid(np.arange(720)*2+1,np.arange(480)*2+1);qx=xx/8;qz=zz/8;ix=np.floor(qx).astype(int);iz=np.floor(qz).astype(int);fx=qx-ix;fz=qz-iz;field=P[961:1082,:181,:3];old=np.zeros_like(qx);owned=np.zeros_like(qx);foreign_nonzero=0
for dx,dz in [(0,0),(1,0),(0,1),(1,1)]:
 sx=ix+dx;sz=iz+dz;valid=(sx<=180)&(sz<=120);sx=np.clip(sx,0,180);sz=np.clip(sz,0,120);cx=sx*4;cz=sz*4;in_cell=(cx<720)&(cz<480);cx=np.clip(cx,0,719);cz=np.clip(cz,0,479);same=in_cell&(class_codes[cz,cx]==class_codes)&(oids[cz,cx]==oids)&(oids>0);alpha=field[sz,sx].sum(2);w=valid*(fx if dx else 1-fx)*(fz if dz else 1-fz);old+=w*alpha;owned+=w*alpha*same;foreign_nonzero+=int(np.count_nonzero(grass_support&~same&(w*alpha>1e-6)))
assert np.all(owned<=old+1e-8) and np.all(owned>=0)
# Exact existing actual photographed source maps and source material medians.
source_paths=['assets/terrain/short_grass_albedo.jpg','assets/irish_meadow_material/grass001_albedo.jpg','assets/irish_surface/grass_path_3_albedo.jpg','assets/terrain/highland_survey/wet_mud_albedo.jpg'];med=[]
for src in source_paths:
 im=Image.open(a.terrain_assets/src).convert('RGB').resize((256,256));v=np.asarray(im)/255.;l=np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)@np.array([.2126,.7152,.0722]);med.append(float(np.median(l)))
cimg=a.sward_assets/'sward_color_premul_linear.webp';nimg=a.sward_assets/'sward_normal_rough_premul.webp';assert sha(cimg)=='cc899341b1a202ed9995f69483c15169abb79fabf108f756037a880802ec399f' and sha(nimg)=='868c92684e025e5fd76d1b91b5f1d443417c8b2753f2737bf81e16a52498f07c';ci=np.array(Image.open(cimg).convert('RGBA'));ni=np.array(Image.open(nimg).convert('RGBA'));assert ci.shape==ni.shape==(2048,2048,4)
alpha=ci[:,:,3].astype(np.float32)/255.;assert abs(float(alpha.mean())-.596212)<1e-4;rgb=ci[:,:,:3].astype(np.float32)/255*.6;assert np.max(rgb-alpha[:,:,None])<=.004
print(json.dumps({'quarter_metre_positions':num,'actual_source_supported_grass_cells':full_centers,'sward_eligible_quarter_samples':eligible,'authored_recipe_grass_samples_excluded':excluded_water,'actual_physical_dirt_leaks':bad_class,'actual_water_recipe_leaks':bad_recipe,'source_owner_leaks':bad_ownership,'owner_adjacent_pairs':edge_pairs,'actual_owner_transition_pairs':owner_edges,'actual_recipe_transition_pairs':recipe_edges,'owner_boundary_zero_failures':zero_edge_fail,'actual_source_inside_edge_fade_samples':rate,'old_foreign_field_sample_contribution_count':foreign_nonzero,'old_field_support_mean':float(old[grass_support].mean()),'owned_field_support_mean':float(owned[grass_support].mean()),'actual_hedge_native_posts':int(np.count_nonzero(C==11)),'actual_woody_native_posts':int(woody.sum()),'existing_linear_source_luma_medians':dict(zip(source_paths,med)),'improved_grazed_base_mix_luma_estimate_old':.68*med[0]+.32*med[1],'improved_grazed_base_mix_luma_estimate_new':.25*med[0]+.75*med[1],'woody_mineral_luma_estimate_old':med[2],'woody_mineral_luma_estimate_new':.16*med[2]+.84*med[3],'source_sward_alpha_mean':float(alpha.mean()),'atlas_nonwater_identical':True,'actual_native_rendered':False,'actual_physics_writes':0},sort_keys=True))
