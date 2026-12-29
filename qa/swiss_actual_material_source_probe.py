from pathlib import Path
from PIL import Image
import numpy as np,hashlib,json,sys
root=Path(sys.argv[1] if len(sys.argv)>1 else "godot/assets")
sources={
"snow_powder":("terrain/snow_02_albedo.jpg","terrain/snow_02_normal.jpg","terrain/snow_02_roughness.jpg"),
"snow_weathered":("terrain/snow_03_albedo.jpg","terrain/snow_03_normal.jpg","terrain/snow_03_roughness.jpg"),
"rock_marble":("terrain/marble_cliff_03_albedo.jpg","terrain/marble_cliff_03_normal.jpg","terrain/marble_cliff_03_roughness.jpg"),
"rock_layered":("elevation/dolomite_survey_wall/rock038_color_height.png","elevation/dolomite_survey_wall/rock038_surface.png",None),
"grass":("terrain/short_grass_albedo.jpg","terrain/short_grass_normal.jpg","terrain/short_grass_roughness.jpg"),
"rooftop_slate":("terrain/alpine_architecture/slate_albedo.jpg","terrain/alpine_architecture/slate_normal.jpg","terrain/alpine_architecture/slate_roughness.jpg"),
"roof_terracotta":("terrain/alpine_architecture/terracotta_albedo.jpg","terrain/alpine_architecture/terracotta_normal.jpg","terrain/alpine_architecture/terracotta_roughness.jpg"),
"plaster":("terrain/alpine_architecture/plaster_albedo.jpg","terrain/alpine_architecture/plaster_normal.jpg","terrain/alpine_architecture/plaster_roughness.jpg"),
"spruce_needles":("models/mature_spruce/spruce_lod1_needles_color.png","models/mature_spruce/spruce_lod1_needles_normal.png",None),
"spruce_atlas":("models/mature_spruce/spruce_actual_impostor.png",None,None),
}
def tex(p):
 f=root/p; z=Image.open(f);z.load(); return np.asarray(z).astype(np.float32)/255,{"name":p,"size":list(z.size),"mode":z.mode,"sha256":hashlib.sha256(f.read_bytes()).hexdigest()}
def srgb(a):return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def stats(a):return np.quantile(a,[.05,.25,.5,.75,.95]).tolist()
def linluma(a):return srgb(a)@np.array([.2126,.7152,.0722])
results={}
for name,(al,normal,rough) in sources.items():
 a,q=tex(al); alpha=a[:,:,3]>.52 if name=="spruce_needles" else (a[:,:,3]>.39 if name=="spruce_atlas" else np.ones(a.shape[:2],bool))
 rgb=a[:,:,:3][alpha];l=linluma(rgb);q.update({"actual_encoded_rgb_median":np.median(rgb,axis=0).tolist(),"source_linear_luma_quantiles":stats(l),"alpha_visible_fraction":float(alpha.mean()),"scope":"decoded source texture, no actual rendered albedo claim"})
 if name=="snow_powder":q["authored_palette_approx_luma_range_mid_source"]=[float(np.median(l)*.72*.82),float(np.median(l)*.93*1.04)] # actual palette also color weighting
 if name in ("rock_marble","rock_layered"):q["authored_palette_approx_luma_range_mid_source"]=[float(np.median(l)*.36*.82*.86),float(np.median(l)*.66*1.04*.86)]
 if normal:
  n,z=tex(normal);xy=n[:,:,:2]*2-1;rad=np.minimum(1,np.linalg.norm(xy,axis=2));angle=np.degrees(np.arcsin(rad));z["normal_xy_angle_deg_quantiles"]=stats(angle[alpha] if alpha.shape==angle.shape else angle)
  if name=="rock_layered":z["packed_roughness_quantiles"]=stats(n[:,:,2]);z["packed_ao_quantiles"]=stats(n[:,:,3])
  q["normal"]=z
 if rough:
  r,z=tex(rough);z["actual_map_channel_quantiles"]=stats(r[:,:,0] if r.ndim>2 else r);q["roughness"]=z
 results[name]=q
print(json.dumps(results,indent=2))

