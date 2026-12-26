#!/usr/bin/env python3
"""Derive geographically exact, shadow-rejecting color ratios from official
10 cm source PNGs. This is measured chroma guidance, NOT irradiance/albedo.
No original pixel is invented or marketed as new native detail. Original
source imagery remains a separate lossless archive.
"""
import argparse,hashlib,io,json,zipfile
from pathlib import Path
import numpy as np
from PIL import Image
PHOTO_SHA="14a888caecfbfc504745fd5e600006b7f7bc1f6b16ada35d1a32108b87e9dd6f"
SOURCE_MANIFEST_SHA="329d4c2fa14aa0b7a3aa603e4ad47f3d047795ae5560c67be0d44608cbee9f6a"
MIN_RATIO=.35;MAX_RATIO=1.8
WEIGHTS=np.array([.2126,.7152,.0722],dtype=np.float64)
def sha(b):return hashlib.sha256(b).hexdigest()
def file_sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  while b:=f.read(1024*1024):h.update(b)
 return h.hexdigest()
def smooth(x):
 x=np.clip(x,0.,1.);return x*x*(3.-2.*x)
def save_json(p,v):p.write_text(json.dumps(v,indent=2,sort_keys=True)+'\n')
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--photo-pack',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args()
 assert file_sha(a.photo_pack)==PHOTO_SHA
 a.out.mkdir(parents=True,exist_ok=True)
 d=a.out/'macro';d.mkdir(exist_ok=True)
 entries=[];lut=np.arange(256,dtype=np.float64)/255
 lut=np.where(lut<=.04045,lut/12.92,((lut+.055)/1.055)**2.4)
 max_luma_error=0.;maximum_linear_luma_ratio=0.
 test_albedo=np.array([.20,.28,.10],dtype=np.float64);test_y=float(test_albedo@WEIGHTS)
 with zipfile.ZipFile(a.photo_pack) as z:
  mbytes=z.read('regional_source_manifest.json');assert sha(mbytes)==SOURCE_MANIFEST_SHA
  m=json.loads(mbytes)
  for row in m['microtile_results']:
   raw=z.read(row['photo_file']);assert sha(raw)==row['photo_sha256']
   photo=np.asarray(Image.open(io.BytesIO(raw)).convert('RGB'),np.uint8)
   assert photo.shape==(1600,1600,3) and sha(photo.tobytes())==row['photo_decoded_sha256']
   # The 320×320 area averages align precisely to 0.5m DTM posts/areas.
   linear=lut[photo].reshape(320,5,320,5,3).mean(axis=(1,3))
   y=linear@WEIGHTS
   ratio=np.clip(linear/np.maximum(y[...,None],.01),MIN_RATIO,MAX_RATIO)
   confidence=smooth((y-.025)/.075)
   # Premultiply deviation from neutral, so even generated mipmaps do
   # not reintroduce dark-shadow chroma through low-confidence samples.
   signal=1.+(ratio-1.)*confidence[...,None]
   rgb=np.rint(np.clip((signal-MIN_RATIO)/(MAX_RATIO-MIN_RATIO),0.,1.)*255.).astype(np.uint8)
   alpha=np.rint(confidence*255.).astype(np.uint8)
   out=np.dstack((rgb,alpha))
   # Verify CPU equivalent of shader luma preservation.
   decoded=MIN_RATIO+(MAX_RATIO-MIN_RATIO)*rgb.astype(np.float64)/255.
   tinted=test_albedo*(1.+(decoded-1.)*.45)
   tiled_y=tinted@WEIGHTS
   corrected=tinted*(test_y/np.maximum(tiled_y,.00001))[...,None]
   err=float(np.max(np.abs(corrected@WEIGHTS-test_y)));max_luma_error=max(max_luma_error,err)
   assert err<1e-12
   name=f"micro_{row['micro'][0]:02}_{row['micro'][1]:02}_chroma_50cm.png";path=d/name
   Image.fromarray(out).save(path,compress_level=6)
   q=np.quantile(y,[.1,.5,.9]);maximum_linear_luma_ratio=max(maximum_linear_luma_ratio,float(q[2]/max(.000001,q[0])))
   entries.append({"micro":row['micro'],"world_origin_m":row['world_origin_m'],"bounds_lv95":row['bounds_lv95'],"original_photo_sha256":row['photo_sha256'],"original_decoded_rgb_sha256":row['photo_decoded_sha256'],"file":name,"packed_sha256":file_sha(path),"decoded_rgba_sha256":sha(out.tobytes()),"bytes":path.stat().st_size,"shape":[320,320,4],"native_pixel_area_gsd_m":.5,"luma_original_quantiles":q.tolist(),"mean_confidence":float(confidence.mean()),"low_confidence_fraction":float(np.mean(confidence<.1)),"cpu_max_luma_preservation_error":err})
 assert len(entries)==49
 manifest={"source_photo_archive_sha256":PHOTO_SHA,"source_region_manifest_sha256":SOURCE_MANIFEST_SHA,"source_provider":"swisstopo SWISSIMAGE 2022 (open government data), service supplied original 10cm pixel grid","world_anchor_lv95":[2780960,1190720],"map_origin_east_south":[-4960,-5280],"region_world_bounds":[3360,320,4480,1440],"tile_count":49,"source_area_average":"exact 5×5 original native pixels in linear RGB, no artificial sharpening","encoded_color_ratio_range":[MIN_RATIO,MAX_RATIO],"confidence_method":"smoothstep linear photo luminance 0.025..0.100; low illumination/uncertain color suppressed. Alpha records confidence; color deviation from neutral already confidence weighted.","shader_contract":"tint PBR base with decoded color ratio only, normalize resulting albedo luminance back to PBR base; no photo luminance, roughness, normal, direct light or shadow is baked into the surface","mipmap_contract":"confidence-weighted chroma deviations permit linear filtering; neutral low-confidence signal","max_shader_strength":.45,"derived_texture_size":[320,320,4],"max_resident_layers":4,"gpu_rgba8_mipmap_budget_bytes_upper":4*320*320*4*4//3+1024,"maximum_original_tile_p90_p10_luma_ratio":maximum_linear_luma_ratio,"cpu_max_luma_preservation_error":max_luma_error,"runtime_download":False,"rows":entries}
 save_json(a.out/'regional_photo_macro_manifest.json',manifest)
 pack=a.out/'swiss_regional_photo_macro.zip'
 with zipfile.ZipFile(pack,'w',allowZip64=True) as z:
  for f in sorted(list(d.glob('*.png'))+[a.out/'regional_photo_macro_manifest.json'],key=lambda x:x.name):
   info=zipfile.ZipInfo(f.name,(2020,1,1,0,0,0));info.external_attr=0o100644<<16
   z.writestr(info,f.read_bytes(),compress_type=zipfile.ZIP_STORED if f.suffix=='.png' else zipfile.ZIP_DEFLATED,compresslevel=9)
 print("REGIONAL_PHOTO_MACRO",json.dumps({"pack_sha256":file_sha(pack),"pack_bytes":pack.stat().st_size,"manifest_sha256":file_sha(a.out/'regional_photo_macro_manifest.json'),"original_source_sha256":PHOTO_SHA,"tiles":len(entries),"max_luma_error":max_luma_error,"max_original_luma_ratio":maximum_linear_luma_ratio,"gpu_mipmap_budget_bytes_upper":manifest["gpu_rgba8_mipmap_budget_bytes_upper"]}))
if __name__=='__main__':main()
