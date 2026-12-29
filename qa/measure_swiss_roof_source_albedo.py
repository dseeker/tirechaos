#!/usr/bin/env python3
"""Actual source JPG reflectance proxy; not renderer or measured building albedo."""
import argparse,hashlib,json,pathlib,numpy as np
from PIL import Image
P=argparse.ArgumentParser();P.add_argument('source_folder',type=pathlib.Path);P.add_argument('output',type=pathlib.Path);A=P.parse_args();p=A.source_folder;m=json.loads((p/'SOURCES.json').read_text());assert m['license']=='CC0'
old={'slate':['aeb6bf','727779','8a8480','a6aaa2'],'terracotta':['a89077','a0694e','82736a','c09972']};craft={'slate':['d7d4ca','a2a3a3','b7b0a7','c6cbc8'],'terracotta':['c6aa91','bc8d78','ccb39d','d0b38b']};factors=[1.,.90,.88,.96];weights=np.array([.2126,.7152,.0722]);sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
def lin(v):return np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
res={}
for role in ('slate','terracotta'):
 sources=[r for r in m['textures'] if r['path'].startswith(role+'_')];assert len(sources)==3
 for rec in sources:
  f=p/rec['path'];assert len(f.read_bytes())==rec['bytes'] and sha(f)==rec['sha256'] and hashlib.md5(f.read_bytes()).hexdigest()==rec['md5']
 im=np.asarray(Image.open(p/(role+'_albedo.jpg')).convert('RGB')).astype(float)/255;assert im.shape==(1024,1024,3)
 base=lin(im);q=base@weights;rough=np.asarray(Image.open(p/(role+'_roughness.jpg')).convert('L'))/255;normal=np.asarray(Image.open(p/(role+'_normal.jpg')).convert('RGB')).astype(float)/255*2-1
 def old_values(group):return [float(np.median((base*lin(np.array(list(bytes.fromhex(c)))/255))@weights)) for c in group[role]]
 med=float(np.median(q));res[role]={'source_original_exact_records':sources,'source_original_srgb_RGB8_median':(np.median(im.reshape(-1,3),0)*255).tolist(),'source_original_linear_luminance_percentiles_5_50_95':np.percentile(q,[5,50,95]).tolist(),'existing_realist_profile_tints_srgb_hex':old[role],'existing_realist_source_luminance_median_proxy':old_values(old),'existing_craft_profile_tints_srgb_hex':craft[role],'existing_craft_source_luminance_median_proxy':old_values(craft),'proposed_authored_neutral_linear_factors':factors,'proposed_source_luminance_median_proxy':[med*f for f in factors],'source_normal_RGB_signed_median':np.median(normal.reshape(-1,3),0).tolist(),'source_roughness_median':float(np.median(rough))}
report={'scope':'actual existing exact CC0 local source asset bytes; standard sRGB→linear texture multiplication proxy, not measured roof reflectance or actual renderer output; authored neutral factors preserve88–100 percent of original source luminance, never increase beyond source','source_manifest_sha256':sha(p/'SOURCES.json'),'source_license':m['license'],'source_license_url':m['license_url'],'roles':res}
A.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
