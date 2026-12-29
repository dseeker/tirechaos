#!/usr/bin/env python3
"""Source-only deterministic visual coverage mask from actual co-registered
Sentinel spectral/class data. Unknown and other land cover never receive
snow or bare-ground weight. Authored feather only inside known source mask.
No albedo, terrain displacement, physical surface/score or runtime change."""
from pathlib import Path
import numpy as np,json,hashlib,sys
from scipy.ndimage import distance_transform_edt
from PIL import Image
R=Path(sys.argv[1] if len(sys.argv)>1 else 'research/everest-sentinel-geographic-source-20251117')
q=np.load(R/'ACTUAL-EVEREST-WORLD-SOURCE-SAMPLES.npz',allow_pickle=False)
M=json.loads((R/'SOURCE-MANIFEST.json').read_text())
s=q['source_confirm_snow_ice'];b=q['source_confirm_nonvegetated_bare_ground'];o=q['source_other_landcover'];u=q['source_unknown_mask'];assert s.shape==(769,769) and np.all(s.astype(int)+b.astype(int)+o.astype(int)+u.astype(int)==1)
def inward_weight(a):
 d=distance_transform_edt(np.pad(a,1,constant_values=False))[1:-1,1:-1]*10.
 t=np.clip(d/30.0,0.,1.);w=np.round(255*t*t*(3-2*t)).astype(np.uint8);w[~a]=0
 assert np.all(w[a]>0) and np.all(w[~a]==0)
 return w
cls=np.stack((s,b,o),axis=2).astype(np.uint8)*255
weighted=np.stack((inward_weight(s),inward_weight(b),o.astype(np.uint8)*255),axis=2)
assert np.all(weighted[u]==0) and np.all(weighted[o,:2]==0) and np.all(weighted[:,:,0][~s]==0) and np.all(weighted[:,:,1][~b]==0) and not np.any((weighted[:,:,0]>0)&(weighted[:,:,1]>0))
files={}
for name,data in [('everest-sentinel-source-hard-class-rgb.png',cls),('everest-sentinel-source-inward-weight-rgb.png',weighted)]:
 p=R/name;Image.fromarray(data,mode='RGB').save(p,compress_level=8)
 assert np.array_equal(np.asarray(Image.open(p).convert('RGB')),data);files[name]=hashlib.sha256(p.read_bytes()).hexdigest()
result={'scope':'actual Sentinel-2 L2A derived source-class and authored inward feather weight; no albedo or physical terrain change','source_manifest_sha256':hashlib.sha256((R/'SOURCE-MANIFEST.json').read_bytes()).hexdigest(),'source_item_id':M['source_item_id'],'source_notice':'Contains modified Copernicus Sentinel data (2025).','source_true_geographic_macro_DEM_unchanged':M['game_DEM_sha256'],'exact_size':[769,769],'registered_post_pitch_m':10.0,'source_actual_class_resolution_m':20,'source_world_origin_xz_m':M['game_domain_xz_origin_m'],'source_world_extent_m':M['game_domain_extent_m'],'shader_uv_formula':'((world_xz - vec2(-3840,-1920))/10.0 + vec2(0.5))/769.0; outside exact domain unchanged','RGB_hard_class':'R confirmed snow/ice; G confirmed nonvegetated bare-ground proxy; B other land cover; all black unknown; no alpha','RGB_weight_mask':'R/G authored inward 30m smoothstep distance inside actual confirmed class only. B other; black unknown. No source classification extrapolation, no unknown or other snow/bare weight. Edge padded outside as unknown.','exact_unknown_post_count':int(u.sum()),'exact_unknown_zero_RGB_post_count':int(np.sum((weighted==0).all(2)&u)),'actual_snow_weight_min_max':[int(weighted[s,0].min()),int(weighted[s,0].max())],'actual_bare_weight_min_max':[int(weighted[b,1].min()),int(weighted[b,1].max())],'suggested_texture_import':'lossless RGB data/no alpha/no source_color; nearest class sampling with optional same-class feather; source resolution remains 20m classification, no invented detail','derived_files_sha256':files}
(R/'SOURCE-VISUAL-COVER-MASK-MANIFEST.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))

