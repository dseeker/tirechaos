#!/usr/bin/env python3
"""Pin genuine photometric grass blade source and derive cutout coordinates only."""
import argparse,hashlib,io,json,subprocess,zipfile,time
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import label,find_objects
URL="https://ambientcg.com/get?file=Foliage008_1K-PNG.zip"
SHA="19ec8ed8e1c383e91a3ff3750fd709b53d77721c0234346ec8c32b1a3186d859"
def main():
 ap=argparse.ArgumentParser();ap.add_argument("--out",type=Path,required=True);ap.add_argument("--zip",type=Path);ap.add_argument("--pin",type=Path,required=True);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 for retry in range(3):
  try:
   raw=a.zip.read_bytes() if a.zip else subprocess.check_output(["curl","-fsSL","--retry","2","--max-time","120",URL])
   break
  except Exception:
   if retry==2:raise
   time.sleep(3)
 assert hashlib.sha256(raw).hexdigest()==SHA,"Source changed; review license and pixels again"
 with zipfile.ZipFile(io.BytesIO(raw)) as z:
  def src(k):return z.read("Foliage008_1K-PNG_"+k+".png")
  color=np.asarray(Image.open(io.BytesIO(src("Color"))).convert("RGB"))
  mask=np.asarray(Image.open(io.BytesIO(src("Opacity"))).convert("L"))
  rough=np.asarray(Image.open(io.BytesIO(src("Roughness"))).convert("L"))
  assert color.shape==(1024,1024,3) and mask.shape==(1024,1024)
  rgba=np.dstack((color,mask));Image.fromarray(rgba).save(a.out/"sward_rgba.png")
  for k,o in [("NormalGL","sward_normal.png"),("Roughness","sward_rough.png"),("Scattering","sward_scattering.png")]:
   (a.out/o).write_bytes(src(k))
 labels,n=label(mask>127);strips=[]
 for i,roi in enumerate(find_objects(labels)):
  if roi is None:continue
  y,x=roi;component=(labels[roi]==i+1)
  if component.sum()<1000:continue
  compmask=(labels==i+1);sections=[]
  for t in np.linspace(.035,.965,6):
   xx=int(round(x.start+t*(x.stop-x.start-1)))
   yy=np.flatnonzero(compmask[:,xx])
   if not len(yy):raise ValueError("Measured blade interrupted")
   lo=max(y.start,int(yy.min())-3);hi=min(y.stop-1,int(yy.max())+3)
   sections.append([xx/1024,(lo+.5)/1024,(hi+.5)/1024])
  strips.append({"sections_uv":sections,"actual_length_m":(x.stop-x.start)*.06/1024,"opaque_pixels":int(component.sum())})
 assert len(strips)==7
 opaque=color[mask>220];v=opaque/255.;lin=np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
 manifest={"source_page":"https://ambientcg.com/view?id=Foliage008","license":"CC0","provider_technique":"Photometric Stereo","source_atlas_dimensions_m":[.06,.06],"source_zip_url":URL,"source_zip_sha256":SHA,"source_rgba_pixels_sha256":hashlib.sha256(rgba.tobytes()).hexdigest(),"opaque_rgb_median":np.median(opaque,0).tolist(),"opaque_green_red_linear_median":float(np.median(lin[:,1]/np.maximum(lin[:,0],1e-8))),"source_roughness_median":float(np.median(rough[mask>220])/255),"strips":strips,"maps":{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in a.out.glob("sward_*.png")},"derivative_note":"Actual source photographed flat blades, not 3D scan. Native authored curved geometry follows measured alpha strip width; no repaint/recolor. Physical plant density and artistic individual length scaling explicit. No claim species surveyed."}
 pin=json.loads(a.pin.read_text())
 assert manifest["source_zip_sha256"]==pin["source_zip_sha256"] and manifest["source_rgba_pixels_sha256"]==pin["source_rgba_pixels_sha256"]
 assert manifest["strips"]==pin["strips"]
 for name in ("sward_normal.png","sward_rough.png","sward_scattering.png"):
  assert manifest["maps"][name]==pin["maps"][name],name
 (a.out/"sward-manifest.json").write_text(json.dumps(manifest,indent=2))
 # Preserve actual alpha coverage and source data mip chains for short
 # photographed blades. RGB untouched; only original RGB+opacity assembly.
 for f in a.out.glob("sward_*.png"):
  res="res://assets/swiss_last_light_live_blades/"+f.name
  ctex="res://.godot/imported/"+f.name+"-"+hashlib.md5(res.encode()).hexdigest()+".ctex"
  normal=1 if f.name=="sward_normal.png" else 0
  alpha="true" if f.name=="sward_rgba.png" else "false"
  side=f'''[remap]\nimporter="texture"\ntype="CompressedTexture2D"\npath="{ctex}"\nmetadata={{"vram_texture": false}}\n\n[deps]\nsource_file="{res}"\ndest_files=["{ctex}"]\n\n[params]\ncompress/mode=0\ncompress/normal_map={normal}\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage={alpha}\nmipmaps/alpha_test_threshold=0.43\nprocess/normal_map_invert_y=false\nprocess/fix_alpha_border={alpha}\nprocess/premult_alpha=false\nprocess/size_limit=0\ndetect_3d/compress_to=0\n'''
  Path(str(f)+".import").write_text(side)
 print(json.dumps(manifest))
if __name__=="__main__":main()
