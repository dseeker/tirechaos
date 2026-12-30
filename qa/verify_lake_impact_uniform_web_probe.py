#!/usr/bin/env python3
"""Independent real Web owner/shader readback and framebuffer pixel proof."""
import hashlib,json,pathlib,sys
from PIL import Image
D=pathlib.Path(sys.argv[1])
NATIVE="7280f54d5bb5ea03f9b128a757f85917780daeb1cf69516c69b0418a9f7fb899"
expected={"SwissTarns":(187,748,1496,5,56),"MountainWorld":(194,194,1552,13,112)}
labels=("dry","fixture_impact","stable_wet","expired")
all_rows=[];all_summaries=[];all_pixels=[]
for arm,active in (("stock",False),("positive",True),("negative",False)):
 r=json.loads((D/(arm+".json")).read_text())
 assert not r["errors"] and len(r["identity"])==len(r["summaries"])==1
 i=r["identity"][0];s=r["summaries"][0];rows=r["rows"];p=s["actual_pixel_proof"]
 assert i["actual_web"] is True and i["renderer"]=="gl_compatibility" and i["driver"] and i["full_quality"] is True and i["actual_userfs"] is True and i["quality_index"]==2 and i["quality_scale"]==1
 assert s["requested"]==active and not s["hardware_claim"] and not s["actual_gameplay_claim"]
 assert s["actual_stored_off_key_present"] is False and s["actual_saved"] is False and s["actual_cli_locked"]==(arm!="stock")
 assert s["actual_settings_hash_before"]==s["actual_settings_hash_after"]=="absent"
 assert len(rows)==762 and len(s["summaries"])==4
 for detail in s["summaries"]:
  n,sp,ss,pp,ps=expected[detail["owner"]]
  assert detail["updates"]==n and detail["baseline_packs"]==sp and detail["baseline_impact_setters"]==ss
  assert detail["audit"]=={"packed_arrays":pp if active else sp,"impact_setters":ps if active else ss,"clock_setters":n*4},(arm,detail)
 assert len({(d["owner"],d["shader"]) for d in s["summaries"]})==4
 assert p["actual_production_water_materials"]==4 and p["actual_source_depth_px"]==[48,48] and p["fixture_not_gameplay"] is True
 assert p["actual_pixel_audit"]=={"packed_arrays":3 if active else 16,"clock_setters":16,"impact_setters":24 if active else 32}
 assert [x["label"] for x in p["actual_web_pixel_rows"]]==list(labels)
 assert [x["source_impacts"] for x in p["actual_web_pixel_rows"]]==[0,1,1,0]
 pixels=[]
 for x in p["actual_web_pixel_rows"]:
  label=x["label"];path=D/(arm+"-"+label+".png")
  png=path.read_bytes()
  assert hashlib.sha256(png).hexdigest()==r["actual_png_sha"][label]==x["actual_png_sha"]
  with Image.open(path) as im:
   assert im.size==(320,240) and x["dimensions"]==[320,240]
   rgba=im.convert("RGBA");raw=rgba.tobytes()
   colors={rgba.getpixel((u,v)) for v in range(0,240,8) for u in range(0,320,8)}
  assert hashlib.sha256(raw).hexdigest()==x["actual_rgba_sha"] and len(colors)==x["distinct_sample_colors"] and len(colors)>8
  assert x["actual_shader"]=="res://shaders/lake_web.gdshader" and x["fixture_not_gameplay"] is True
  pixels.append(raw)
 assert len({hashlib.sha256(raw).hexdigest() for raw in pixels})>=3 and pixels[1]!=pixels[2]
 all_rows.append(rows);all_summaries.append(s);all_pixels.append(pixels)
assert all(rows==all_rows[0] for rows in all_rows)
assert len({s["actual_rows_sha"] for s in all_summaries})==1
assert all(pixels==all_pixels[0] for pixels in all_pixels)
def pixel_identity(s):
 p=s["actual_pixel_proof"]
 return {**{k:v for k,v in p.items() if k not in ("actual_pixel_audit","actual_web_pixel_rows")},"rows":[{k:v for k,v in r.items() if k!="actual_png_sha"} for r in p["actual_web_pixel_rows"]]}
assert all(pixel_identity(s)==pixel_identity(all_summaries[0]) for s in all_summaries)
h=all_summaries[0]["actual_rows_sha"]
print(json.dumps({"actual_web_arms":3,"actual_rows_each":762,"actual_rows_sha":h,"matches_prior_native_rows_sha":h==NATIVE,"actual_pixel_frames_each":4,"actual_rgba_sha":[hashlib.sha256(b).hexdigest() for b in all_pixels[0]],"stock_packed_arrays":1884,"positive_packed_arrays":36,"stock_impact_setters":6096,"positive_impact_setters":336,"clock_setters_unchanged":3048,"hardware_claim":False,"gameplay_claim":False},sort_keys=True))
