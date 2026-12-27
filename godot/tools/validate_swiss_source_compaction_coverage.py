"""Actual native shader-coverage image diagnostic, not marketing image."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image
import numpy as np
ap=argparse.ArgumentParser();ap.add_argument("capture");ap.add_argument("--prior",required=True);ap.add_argument("--out",required=True)
a=ap.parse_args();p=Path(a.capture)
d=json.loads((p/"last-light-moving-review.json").read_text());o=json.loads((Path(a.prior)/"last-light-moving-review.json").read_text())
assert o["source_sha"]=="079e8dfee68cebecb45dcdb06f5cf81cb638bc12" and d["diagnostic_capture"] and d["renderer"]=="forward_plus" and d["software"] and d["actual_legal_launch"] and d["settled_pair"]
assert len(d["physical_ticks"])==len(o["physical_ticks"])==36
for b,c in zip(o["physical_ticks"],d["physical_ticks"]):
 assert all(b[k]==c[k] for k in ("index","physics_tick","tire","velocity","angular_velocity","basis","score","hits","path_m","camera","actual_surface_contact"))
 assert b["source_ground_track"]["stamps"]==c["source_ground_track"]["stamps"] and b["source_ground_track"]["raster_written_pixels"]==c["source_ground_track"]["raster_written_pixels"]
 assert b["source_ground_contact_fx"]["emitted"]==c["source_ground_contact_fx"]["emitted"]
def im(name,sha):
 f=p/name;assert hashlib.sha256(f.read_bytes()).hexdigest()==sha
 with Image.open(f) as i:assert i.size==(1280,720);return np.array(i.convert("RGB")).astype(np.float32)
rows=[]
for f,w in zip(d["frames"],d["source_readiness_witnesses"]):
 b=f["diagnostic_pair"];same_index=next(x for x in o["source_readiness_witnesses"] if x["index"]==f["index"])
 assert b["actual_same_pose"] and b["same_source_seats"]==w["source_positions_sha"]==same_index["source_positions_sha"] and w["actual_body_unchanged"] and w["source_settled"]
 assert b["actual_contact_stamps"]>0 and b["actual_raster_pixels"]>0
 ws=b["witnesses"];assert [x["variant"] for x in ws]==["off","subtle","diagnostic","strong"]
 assert len({x["draws"] for x in ws})==len({x["primitives"] for x in ws})==1
 off,subtle,diag,strong=[im(x["name"],x["sha256"]) for x in ws]
 # Magenta diagnostic shown only by the actual terrain PBR shader where
 # real contact texture lookup returns positive compression. It is not
 # a gameplay screenshot and not a procedural substitute for contact.
 diag_delta=np.max(np.abs(diag-off),axis=2)
 shape=(diag[:,:,0]-diag[:,:,1]>24)&(diag[:,:,2]-diag[:,:,1]>24)&(diag_delta>20)
 # Use actual tire screen bounds to exclude unrelated horizon and foliage.
 bounds=f["camera"]["envelope"]["bounds_uv"]
 x0=max(0,int((bounds[0]-.36)*1280));x1=min(1280,int((bounds[2]+.35)*1280));y0=max(0,int((bounds[1]+.28)*720));y1=min(720,int((bounds[3]+.36)*720))
 inside=np.zeros(shape.shape,dtype=bool);inside[y0:y1,x0:x1]=True
 mask=shape&inside
 luminance=np.array([.2126,.7152,.0722],dtype=np.float32)
 baseline=off@luminance
 ds=(baseline-subtle@luminance)[mask];dl=(baseline-strong@luminance)[mask]
 row={"frame":f["index"],"actual_shader_positive_coverage_pixels":int(mask.sum()),"actual_stamps":b["actual_contact_stamps"],"actual_raster_pixels":b["actual_raster_pixels"],"subtle_median_source_darkening_rgb":float(np.median(ds)) if ds.size else 0.,"strong_median_source_darkening_rgb":float(np.median(dl)) if dl.size else 0.,"strong_more_darkened_fraction":float((dl>ds+1.).mean()) if dl.size else 0.,"strong_darkened_fraction":float((dl>2.).mean()) if dl.size else 0.,"same_draws":ws[0]["draws"],"same_primitives":ws[0]["primitives"]}
 rows.append(row)
assert any(x["actual_shader_positive_coverage_pixels"]>=60 and x["strong_median_source_darkening_rgb"]>2. and x["strong_median_source_darkening_rgb"]>=x["subtle_median_source_darkening_rgb"] and x["strong_darkened_fraction"]>.55 for x in rows),"actual shader coverage and source material darker correlation must be proven, not inferred from temporal pixel difference"
Path(a.out).write_text(json.dumps({"exact_prior_native_route_all36":True,"actual_frames":rows,"visual_acceptance":"Human source screenshot review required. Diagnostic magenta is QA only, not game art. Not measured physical displacement or in-situ damp reflectance."},indent=2))
print("Actual native ground shader positive contact coverage and source compression contrast proof passed.")
