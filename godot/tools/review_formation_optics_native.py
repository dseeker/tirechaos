#!/usr/bin/env python3
"""Measure actual Forward+ same-pose aperture A/B, not simulated blur.
Raw close, f9, restored-close and live wide images are retained. The repeat
close image estimates temporal/TAA variation; do not infer visible bokeh if
actual background sharpness cannot be separated from that repeat noise.
"""
import argparse, hashlib, json, pathlib
import numpy as np
from PIL import Image, ImageDraw
ap=argparse.ArgumentParser();ap.add_argument("--capture",type=pathlib.Path,required=True);a=ap.parse_args()
root=a.capture;d=json.loads((root/"native-optics-proof.json").read_text())
assert d["rendered"] and not d["preflight"] and d["renderer"]=="forward_plus" and d["physical_units"],"actual native physical renderer required"
assert d["actual_public_equivalent_inputs"] and d["failures"]==0 and d["checks"]>=5 and d["continued_motion_m"]>3.0,d
rows=d["rows"];close=rows["close"];wide=rows["wide"];diag=rows["diagnostic"]
assert diag["physical_camera_exact"] and diag["ev_invariant"] and diag["diagnostic_not_live_footage"],diag
orig=diag["actual_close"];f9=diag["actual_f9"];rest=diag["actual_restored_close"]
assert orig==rest and orig["focal_mm"]==f9["focal_mm"] and orig["focus_m"]==f9["focus_m"] and orig["iso"]==f9["iso"] and orig["exposure_multiplier"]==f9["exposure_multiplier"]
assert orig["aperture_f"]<4.2 and abs(f9["aperture_f"]-9.0)<1e-4 and abs(orig["ev100"]-f9["ev100"])<.0002
assert close["full_tire"] and wide["full_tire"] and close["actual_attributes"]["focal_mm"]>47.0 and wide["actual_attributes"]["focal_mm"]<29.5
assert not close["formation"].get("camera_safety_rejected",False) and not wide["formation"].get("camera_safety_rejected",False)
for row in (close,wide):
 c=row["formation"]["cameraman"]
 assert c["sphere_clear"] and c["fallback_count"]==c["recovery_count"]==c["unresolved_count"]==0,c

def load(meta):
 assert meta["rendered"] and meta["resolution"]==[1280,720],meta
 p=root/meta["file"]
 assert hashlib.sha256(p.read_bytes()).hexdigest()==meta["sha256"],p
 im=Image.open(p).convert("RGB");assert im.size==(1280,720)
 return im
images={"close":load(close["image"]),"f9":load(diag["f9_image"]),"repeat":load(diag["restored_image"]),"wide":load(wide["image"])}
arr={k:np.asarray(v,dtype=np.float64)/255.0 for k,v in images.items()}
lum={k:np.dot(v,[.2126,.7152,.0722]) for k,v in arr.items()}
A=(lum["close"]+lum["repeat"])*.5;B=lum["f9"]
h,w=A.shape;yy,xx=np.mgrid[0:h,0:w];x=xx/w;y=yy/h
x0,y0,x1,y1=close["bounds_uv"]
# Avoid HUD, near central tire and its immediate ground-contact dust. The
# upper band is an independent farther scene region; do not pick pixels
# based on which treatment looks better after viewing.
far=(x>.14)&(x<.86)&(y>.29)&(y<max(.33,min(.50,y0-.065)))
outside=~((x>x0-.07)&(x<x1+.07)&(y>y0-.07)&(y<y1+.07))
scene=(x>.12)&(x<.88)&(y>.29)&(y<.75)&outside
subject=(x>=x0)&(x<=x1)&(y>=y0)&(y<=y1)

def gradient(z):
 gy,gx=np.gradient(z);return np.hypot(gx,gy)
ga,gb=gradient(A),gradient(B)

def metric(mask):
 assert int(mask.sum())>1000,"empty probe region"
 close_grad=float(ga[mask].mean());f9_grad=float(gb[mask].mean())
 visual_delta=float(np.abs(B[mask]-A[mask]).mean())
 repeat_delta=float(np.abs(lum["close"][mask]-lum["repeat"][mask]).mean())
 ratio=f9_grad/max(close_grad,1e-9)
 return {"pixels":int(mask.sum()),"close_mean_gradient":close_grad,"f9_mean_gradient":f9_grad,"f9_to_close_gradient_ratio":ratio,"aperture_mean_abs_luma_delta":visual_delta,"repeat_mean_abs_luma_delta":repeat_delta,"separated":bool(ratio>=1.025 and visual_delta>=max(.0015,1.7*repeat_delta))}
metrics={"far_upper":metric(far),"scene_background":metric(scene),"subject":metric(subject)}
# Subject remains visibly sharp relative to its same-pose f9 alternative;
# if no background region gives meaningful repeat-separated difference,
# retain evidence and hold the visual acceptance gate.
subject_ratio=metrics["subject"]["f9_to_close_gradient_ratio"]
separated=(metrics["far_upper"]["separated"] or metrics["scene_background"]["separated"]) and .55<=subject_ratio<=1.60
report={"actual_native_rendered":True,"same_pose_focal_focus_and_ev_verified":True,"source_sha":d["source_sha"],"renderer":d["renderer"],"driver":d["driver"],"actual_close_aperture":orig["aperture_f"],"actual_close_focal_mm":orig["focal_mm"],"actual_f9_aperture":f9["aperture_f"],"background_visible_dof_separated_from_repeat":bool(separated),"metrics":metrics,"note":"Still diagnostic only; compare actual raw frames independently. A passing numerical difference is not general photorealism."}
(root/"native-optics-pixel-review.json").write_text(json.dumps(report,indent=2)+"\n")
board=Image.new("RGB",(1280,810),(19,23,29));draw=ImageDraw.Draw(board)
labels=[("close",f"Actual close: {orig['focal_mm']:.1f} mm, f/{orig['aperture_f']:.2f}"),("f9",f"Same frozen pose: {orig['focal_mm']:.1f} mm, f/9 (matched EV)"),("repeat","Restored close aperture, same frozen pose"),("wide",f"Actual moving wide: {wide['actual_attributes']['focal_mm']:.1f} mm")]
for i,(k,label) in enumerate(labels):
 col=i%2;row=i//2;left=col*640;top=row*405
 board.paste(images[k].resize((640,360),Image.Resampling.LANCZOS),(left,top+36))
 draw.text((left+12,top+11),label,fill=(245,247,247))
board.save(root/"actual-optics-native-board.jpg",quality=95)
print(json.dumps(report,indent=2))
if not separated:raise SystemExit("Actual background DOF not separated from repeat noise; visual acceptance held")
