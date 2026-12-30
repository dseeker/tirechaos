#!/usr/bin/env python3
"""Independent compound actual raw comparators; preserve original component gates."""
import hashlib,json,pathlib,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
G=ROOT/"godot"
D=pathlib.Path(sys.argv[1])
sys.path.insert(0,str(G/"tools"))
import test_web_shadow_ray_reuse_raster as shadow
from web_touch_qa_server import verify_initial_large_pace
from web_touch_cdp_stream import PROTECTED
ARMS=("stock","all-positive","all-negative","mixed")
ROLE={"stock":"stock","all-positive":"positive","all-negative":"negative","mixed":"positive"}
LABELS=("dry","fixture_impact","stable_wet","expired")
def sha(p):
 h=hashlib.sha256()
 with p.open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()
def load(p):return json.loads(p.read_text())
def original(script,folder,label):
 r=subprocess.run([sys.executable,str(ROOT/script),str(folder)],text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60)
 (D/(label+".log")).write_text(r.stdout);assert r.returncode==0,(label,r.stdout);print(r.stdout,flush=True)
def comparator_inputs(label,mapping):
 r8=D/(label+"-r8-original-inputs");lake=D/(label+"-lake-original-inputs")
 r8.mkdir();lake.mkdir()
 for role,arm in mapping.items():
  folder=D/arm
  # Exact raw original console log; no row editing or synthesized marker.
  shutil.copyfile(folder/"console.log",r8/(role+".log"))
  # Exact actual raw JSON/PNG bytes with role filenames only.
  shutil.copyfile(folder/"lake.json",lake/(role+".json"))
  for name in LABELS:shutil.copyfile(folder/f"lake-{name}.png",lake/f"{role}-{name}.png")
 return r8,lake
sealed=load(D/"qa-only-export-seal.json")
shadow_reports={};r8_reports={}
for arm in ARMS:
 folder=D/arm
 assert not load(folder/"errors.json")
 console=(folder/"console.log").read_text()
 assert sum(x.startswith("ACTUAL TIRE HEIGHT MESH ") for x in console.splitlines())==15
 assert "WebGL 2.0" in console and "Compatibility" in console
 r=load(folder/"r8.json");assert not r["errors"] and len(r["identity"])==len(r["summaries"])==1
 i=r["identity"][0]
 assert i["actual_web"] is True and i["renderer"]=="gl_compatibility" and i["driver"] and i["actual_full_quality"] is True
 r8_reports[arm]=r["summaries"][0]
 inv=load(folder/"seal.json");assert {n:v for n,v in inv.items() if n!="index.html"}=={n:v for n,v in sealed.items() if n!="index.html"}
 t=load(folder/"actual-source-transport.json");bodies=t["actual_bodies"]
 assert len(bodies)==4 and {r["path"] for r in bodies}==set(PROTECTED)
 for body in bodies:
  name=body["path"];expected=inv[name]
  assert body["expected"]==expected and body["actual_bytes"]==expected["bytes"] and body["actual_sha256"]==expected["sha256"] and body["actual_status"]==200 and body["loading_finished"] and not body["loading_failed"] and not body["cached"]
  if name in ("index.pck","index.wasm"):assert body["stream_enabled"] and body["streamed_bytes"]>0 and body["stream_events"]>0 and not body["small_body_retrieved"]
  else:assert body["small_body_retrieved"] and not body["stream_enabled"]
 verify_initial_large_pace(t["paced"],inv)
 assert set(PROTECTED)<=set(t["server"])
 for name,server in t["server"].items():assert server["status"]==200 and server["complete"] is True and server["bytes_sent"]==inv[name]["bytes"] and server["sha256"]==inv[name]["sha256"]
 for name,digest in t["actual_worklet_page_hashes"].items():assert name in t["server"] and digest==inv[name]["sha256"]
 for name,expected in t["sealed_worklets"].items():assert expected==inv[name] and expected["sha256"]==shadow.ENGINE[name]
 caps=load(folder/"captures.json");assert len(caps)==15
 for n,c in enumerate(caps,1):
  phase=(n-1)//3;kind=("projected","repeat","without")[(n-1)%3]
  assert c["id"]==n and c["phase"]==phase and c["kind"]==kind
  m=c["actual_metrics"];proof=c["actual_target"]
  assert m["rect"]==[0,0,960,540] and m["inner"]==[960,540] and m["visual"]==[960,540,0,0] and m["dpr"]==1 and m["backing"]==m["gl"]==[960,540] and "swiftshader" in m["renderer"].lower()
  assert proof["actual_capture_method"]=="CDP Page.captureScreenshot fromSurface" and proof["target_id"] and proof["actual_pixel_size"]==proof["expected_pixel_size"]==[960,540]
  for typ in ("engine","browser"):assert c[typ+"_sha256"]==sha(folder/f"{phase}-{kind}-{typ}.png")
 # Exact original authoritative validator, no changed geometry/ray/mask gate.
 shadow_reports[arm]=shadow.validate(ROLE[arm],load(folder/"raw-result.json"),folder)
for arm in ARMS[1:]:
 assert shadow_reports[arm]==shadow_reports["stock"],("authoritative shadow geometry/rays/contribution",arm)
 for phase in range(5):
  for kind in ("projected","repeat","without"):
   for typ in ("engine","browser"):
    name=f"{phase}-{kind}-{typ}.png"
    assert shadow.png((D/arm/name).read_bytes()).tobytes()==shadow.png((D/"stock"/name).read_bytes()).tobytes(),(arm,name)
r8,lake=comparator_inputs("primary",{"stock":"stock","positive":"all-positive","negative":"all-negative"})
original("qa/verify_tire_height_r8_review.py",r8,"primary-r8-comparator")
original("qa/verify_lake_impact_uniform_web_probe.py",lake,"primary-lake-comparator")
# Mixed actually selects R8+shadow and explicitly disables lake. Reuse the
# unchanged original comparators with that actual arm in its matching role.
r8_mixed,_=comparator_inputs("mixed-r8",{"stock":"stock","positive":"mixed","negative":"all-negative"})
_,lake_mixed=comparator_inputs("mixed-lake",{"stock":"stock","positive":"all-positive","negative":"mixed"})
original("qa/verify_tire_height_r8_review.py",r8_mixed,"mixed-r8-comparator")
original("qa/verify_lake_impact_uniform_web_probe.py",lake_mixed,"mixed-lake-comparator")
assert r8_reports["mixed"]==r8_reports["all-positive"]
print(json.dumps({"actual_full_source_dedicated_web_arms":4,"r8_full_mesh_rows_each":15,"lake_material_rows_each":762,"actual_lake_pngs":16,"actual_shadow_engine_browser_pngs":120,"actual_ordered_shadow_rays_each":sum(len(r) for r in shadow_reports["stock"]["rays"]),"actual_all_component_original_gates":True,"actual_large_response_byte_proof_each":True,"actual_gameplay_claim":False,"actual_hardware_ipad":False,"performance_claim":False},sort_keys=True))
