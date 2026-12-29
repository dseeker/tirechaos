#!/usr/bin/env python3
"""Verify actual native source physical-meter outputs. No image brightening,
visual acceptance, GPU performance claim, or runtime/default promotion."""
import argparse,pathlib,json,hashlib
import numpy as np
from PIL import Image
P=argparse.ArgumentParser();P.add_argument("raw",type=pathlib.Path);P.add_argument("--prior",type=pathlib.Path);A=P.parse_args();d=A.raw
arms=("stock","exposure","negative")
names=("03-bergwinkel-valley","05-near-ground-contact")
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def decode(p,h):
 assert sha(p)==h
 with Image.open(p) as im:
  assert im.size==(960,540) and im.mode in ("RGB","RGBA")
  im.load();return np.array(im.convert("RGB"),np.int16)
def meter_values(im,q):
 ret={}
 for card in q["cards"]:
  assert card["reflectance_linear"] in (.18,.8) and card["normal"]==[0.,1.,0.]
  p=card["source_projection"];assert p["logical_viewport_origin"]==[0.,0.] and p["logical_viewport_extent"]==[1600.,900.] and p["actual_framebuffer_extent"]==[960,540]
  logical=np.array(p["logical_xy"]);uv=logical/[1600,900];mapped=uv*[960,540];assert np.max(np.abs(uv-np.array(p["normalized_xy"])))<1e-6 and np.max(np.abs(mapped-p["unrounded_framebuffer_xy"]))<1e-4
  assert (np.floor(mapped+.5).astype(int)==p["pixel_xy"]).all() and p["pixel_xy"]==card["pixel_center"]
  x,y=map(int,card["pixel_center"])
  assert 20<=x<940 and 20<=y<520 and im[y,x].tolist()==card["rgb8_center_actual"]
  a=im[y-5:y+6,x-5:x+6]; l=a@np.array([.2126,.7152,.0722]); label=card["label"]
  ret[label]={"center_rgb8":im[y,x].tolist(),"median_rgb8":np.median(a.reshape(-1,3),0).tolist(),"median_display_luma8":float(np.median(l)),"p05":float(np.percentile(l,5)),"p95":float(np.percentile(l,95)),"fraction_clipped_any_channel":float((a.max(2)>=250).mean()),"fraction_black":float((a.max(2)<=8).mean())}
 assert set(ret)=={"sun_gray","sun_white","shade_gray","shade_white"}
 return ret
def display_proof(m):
 t={k:v["median_display_luma8"] for k,v in m.items()}
 # Actual source direct/shade test should visibly order known reflectance.
 # Strong comparative proof, not a physical meter calibration in lux.
 return {"sun_gray_gt_shade_gray":t["sun_gray"]>t["shade_gray"]+5.0,"sun_white_gt_shade_white":t["sun_white"]>t["shade_white"]+5.0,"sun_white_gt_gray":t["sun_white"]>t["sun_gray"]+10.0,"shade_white_gt_gray":t["shade_white"]>t["shade_gray"]+3.0}
R={};IM={};M={};E={};technical=[];ordinary=[]
for a in arms:
 p=d/a
 r=json.loads((p/"report.json").read_text());R[a]=r
 assert r["scene_arm"]==a and r["actual_native_inspection_only"] and r["no_launch_no_score"] and r["no_test_geometry_remaining"]
 assert r["renderer"]=="forward_plus" and r["render_driver"]=="vulkan" and r["draw_frames_each"]==32
 device=json.loads((p/"actual-selected-device-proof.json").read_text()); assert device["actual_name"]==device["actual_report_name"]==device["selected_cpu_name"]==r["adapter"] and device["actual_index"]==device["requested_index"]==r["requested_cpu_index"]
 b=R["stock"];assert r["source_hashes"]==b["source_hashes"] and r["coarse_all_tiles"]==b["coarse_all_tiles"] and r["initial_collision"]==b["initial_collision"] and r["initial_fine_keys"]==b["initial_fine_keys"] and r["material"]==b["material"]
 assert r["original_environment"]==r["active_environment"] and r["actual_meter"]["environment"]==r["active_environment"]
 assert (p/"godot.log").read_text().count("ACTUAL SWISS ONE STOP SOURCE CAMERA BINDING ")==1
 log=(p/"godot.log").read_text();line=next(x for x in log.splitlines() if x.startswith("ACTUAL SWISS ONE STOP SOURCE CAMERA BINDING "));binding=json.loads(line.removeprefix("ACTUAL SWISS ONE STOP SOURCE CAMERA BINDING "));assert binding=={"arm":a,"actual_native_source_binding":a=="exposure","actual_saved_off":True,"source_shutter_inverse_s":320. if a=="exposure" else 640.,"source_no_qa_mutation":True}
 assert r["landmark_source_seat_witness"]==b["landmark_source_seat_witness"] and r["actual_parked_tire_projection"]==b["actual_parked_tire_projection"] and r["actual_near_ground_source"]==b["actual_near_ground_source"]
 assert r["landmark_actual_view_witnesses"]==b["landmark_actual_view_witnesses"]
 assert tuple(v["label"] for v in r["landmark_actual_view_witnesses"])==names
 for v in r["landmark_actual_view_witnesses"]:assert v["near_source_matched_actual_gpu_instances"]==v["near_source_expected_active"] and v["max_active_trunk_root_height_error_m"]<.002
 lw=r["landmark_source_seat_witness"];assert lw["actual_structure_count"]>20 and lw["bergwinkel_exact_source_independent_samples"]>300 and lw["maximum_footing_gap_m"]<=.001 and lw["maximum_floor_intrusion_m"]<=.001 and lw["actual_mature_spruce"] and lw["actual_near_source_triangles"]==14282 and lw["actual_mid_source_triangles"]==2520 and not lw["actual_village_craft"] and lw["actual_village_realist"]
 e=r["active_environment"];orig=b["active_environment"]
 changed={k for k in e if e[k]!=orig[k]}
 expected=({"camera_ev100","camera_shutter_inverse_s"} if a=="exposure" else set())
 assert changed==expected,(a,changed,expected)
 assert not e["adjustments_enabled"] and not e["auto_exposure"] and e["exposure"]==1.0 and e["sky_diffuse_ceiling"]==orig["sky_diffuse_ceiling"] and abs(e["sky_diffuse_ceiling"]-2.8)<1e-6
 assert type(e["sky_diffuse_ceiling_declared_api"]) is float and abs(e["sky_diffuse_ceiling_declared_api"]-2.8)<1e-6 and e["sky_diffuse_ceiling_value_source"] in ("material_override","native_shader_default_api") and e["sky_diffuse_ceiling_declared_api"]==orig["sky_diffuse_ceiling_declared_api"] and e["sky_diffuse_ceiling_value_source"]==orig["sky_diffuse_ceiling_value_source"]
 assert abs(e["camera_shutter_inverse_s"]-(320. if a=="exposure" else 640.))<1e-4
 assert abs(e["camera_aperture"]-8.0)<1e-4 and abs(e["camera_iso"]-100.)<1e-4
 assert abs(e["sky_intensity"]-13000.)<1e-3
 assert abs(e["sun_lux"]-82500.)<1e-3
 assert abs(e["ambient_sky_contribution"]-1.0)<1e-5
 assert abs(e["ambient_energy"]-.88)<1e-5
 E[a]={"changed_fields":sorted(changed),"actual_environment":e}
 m=r["actual_meter"]
 for key in ("camera_position","camera_target","camera_forward","photo_sun_direction","direct_normal_cosine","cards"):
  q=m[key];q0=b["actual_meter"][key]
  if key=="cards":
   assert [{k:v for k,v in c.items() if k!="rgb8_center_actual"} for c in q]==[{k:v for k,v in c.items() if k!="rgb8_center_actual"} for c in q0]
  else:assert q==q0
 im=decode(p/"00-physical-meter.png",m["sha256"]);IM[a,"meter"]=im
 M[a]=meter_values(im,m)
 technical.append({"arm":a,"card_order_proof":display_proof(M[a])})
 rowmap={q["name"]:q for q in r["rows"]};assert tuple(rowmap)==names
 for n,q in rowmap.items():
  bq=next(t for t in b["rows"] if t["name"]==n)
  fields=("camera_forward","eye_world","focus_m","frustum_far","frustum_near","ground_world","height","width","physical_focal_mm","physical_vertical_fov_deg","source_xz_m","target_world","terrain_altitude_m","fine_keys","physical_collision","photo_source_reference","terrain_tile_witness")
  assert all(q[k]==bq[k] for k in fields),(a,n)
  assert abs(q["manual_ev100"]-e["camera_ev100"])<1e-6
  IM[a,n]=decode(p/(n+".png"),q["sha256"])
 for x in ("pre-staged.patch","post-staged.patch","pre-tracked.patch","post-tracked.patch"):assert not (p/x).read_bytes()
assert not (d/"final-tracked.patch").read_bytes() and not (d/"final-staged.patch").read_bytes()
for n in ("00-physical-meter",*names):assert sha(d/"stock"/(n+".png"))==sha(d/"negative"/(n+".png")),(n,"negative drift")
if A.prior:
 prev=json.loads(A.prior.read_text());assert prev["arm"]=="all" and prev["source_hashes"]==R["stock"]["source_hashes"] and prev["initial_collision"]==R["stock"]["initial_collision"]
 for q in R["stock"]["rows"]:
  v=next(x for x in prev["rows"] if x["name"]==q["name"])
  fields=("camera_forward","eye_world","focus_m","frustum_far","frustum_near","physical_focal_mm","physical_vertical_fov_deg","source_xz_m","target_world","photo_source_reference")
  for field in fields:assert q[field]==v[field],(q["name"],field)
  if q["name"]=="03-bergwinkel-valley":assert q["ground_world"]==v["ground_world"] and q["terrain_altitude_m"]==v["terrain_altitude_m"]
  else:
   proof=R["stock"]["actual_near_ground_source"]
   assert proof["source_same_eye_target"] and proof["prior_exact_report_sha"]==sha(A.prior)=="6e0a3e86c5ff9e4d5425283229645071f6065fc308468db9a820a81052a20483"
   assert proof["old_unloaded_coarse_ground"]==v["ground_world"] and proof["active_current_survey_ground"]==q["ground_world"] and abs(proof["current_survey_query"]-q["ground_world"][1])<.001
   assert abs(q["ground_world"][1]-1570.82409667969)<.0002 # exact actual prior local Jolt support witness, representational only
def deltas(a,b):
 x=IM[a,b];y=IM["stock",b]; diff=x-y
 return {"whole_max_channel_delta_ge8_fraction":float((abs(diff).max(2)>=8).mean()),"mean_abs_rgb8":float(abs(diff).mean()),"display_luma_delta":float((diff@np.array([.2126,.7152,.0722])).mean()),"fraction_any_channel_ge250":float((x.max(2)>=250).mean())}
for a in arms:
 t={k:M[a][k]["median_display_luma8"]-M["stock"][k]["median_display_luma8"] for k in M[a]}
 tire=R[a]["actual_parked_tire_projection"];x0,y0,x1,y1=tire["pixel_bounds"];assert 0<=x0<x1<960 and 0<=y0<y1<540
 im=IM[a,"05-near-ground-contact"];roi=im[y0:y1+1,x0:x1+1];luma=roi@np.array([.2126,.7152,.0722]);scene_metrics={}
 for n in names:
  q=IM[a,n];l=q@np.array([.2126,.7152,.0722]);scene_metrics[n]={"whole_display_luma_percentile_5_50_95_99":[float(x) for x in np.percentile(l,[5,50,95,99])],"whole_any_channel_clipped_fraction":float((q.max(2)>=250).mean()),"whole_all_channels_clipped_fraction":float((q.min(2)>=250).mean()),"whole_near_black_fraction":float((q.max(2)<=8).mean())}
 ordinary.append({"arm":a,"delta_meter_display_luma":t,"ordinary_scene_pixel_deltas":{n:deltas(a,n) for n in names},"actual_parked_tire_projected_aabb_roi":{"bounds":[x0,y0,x1,y1],"display_luma_percentile_5_50_95":[float(x) for x in np.percentile(luma,[5,50,95])],"near_black_fraction":float((roi.max(2)<=8).mean()),"clipped_fraction":float((roi.max(2)>=250).mean()),"roi_is_not_segmentation":True},"actual_scene_dynamic_range":scene_metrics})
# Write all actual raw-derived metrics before any remaining diagnostic failure.
out={"scope":"actual production flag one-stop source-native scene, no QA exposure setter, matched source scene; no visual acceptance","stock_negative_all_three_byte_identical":True,"actual_cards":M,"environment_arms":E,"actual_order_proofs":technical,"measured_arm_effects":ordinary,"actual_frames":len(IM),"landmark_source_seat_witness":R["stock"]["landmark_source_seat_witness"],"landmark_actual_view_witnesses":R["stock"]["landmark_actual_view_witnesses"],"visual_acceptance":False}
(d/"independent-runtime-one-stop-source-scene.json").write_text(json.dumps(out,indent=2)+"\n")
print(json.dumps(out,indent=2))
# No forced successful visual result. Actual stock card-lit/shade ordering must
# prove the real source meter. Otherwise this diagnostic stays red and raw kept.
assert all(technical[0]["card_order_proof"].values()),"actual baseline card meter did not prove both reflectance and direct-vs-shadow ordering"
assert all(technical[-1]["card_order_proof"].values()),"negative actual card meter order drift"


assert all(all(x["card_order_proof"].values()) for x in technical),"all actual arms must retain proved source reflectance and direct/shadow ordering"

by_arm={q["arm"]:q for q in ordinary};x=by_arm["exposure"];base=by_arm["stock"]
for n in names:
 assert x["actual_scene_dynamic_range"][n]["whole_display_luma_percentile_5_50_95_99"][1]>base["actual_scene_dynamic_range"][n]["whole_display_luma_percentile_5_50_95_99"][1]
 assert x["actual_scene_dynamic_range"][n]["whole_any_channel_clipped_fraction"]==0.0
assert x["actual_parked_tire_projected_aabb_roi"]["display_luma_percentile_5_50_95"][1]>base["actual_parked_tire_projected_aabb_roi"]["display_luma_percentile_5_50_95"][1]
