#!/usr/bin/env python3
"""Distinct historical exact route hash comparison; original same-current validator remains."""
import argparse,pathlib,json,hashlib
EXPECTED={
 "before":"25b508f985f8c9980430ec2afc62dfc9d84a1686a2f63d44f8b00e01ef89c62f",
 "launch":"c4128686a8a59ce22e7f7fd8077da979a1c60199938843d3c75363a3642453ed",
 "tick":"ae6419d8ef4714d3c902da8c72e33e85ed6d089125ca88637dc0232b09a1dd16",
 "terminal":"22057b24f43ada8931c3390d2fe28f785adf6dc32d5b7b705cedc2a9b3f062ce",
 "auto_ready":"2644e5af77ababf156b95f0565a8224046807f9cc43c66e77670e236463d6e07"}
def sha(v):return hashlib.sha256(json.dumps(v,sort_keys=True,separators=(",",":")).encode()).hexdigest()
def physical(v):return {k:x for k,x in v.items() if k not in ("audio_events","actual_process_frame","actual_physics_frame")}
def main():
 p=argparse.ArgumentParser()
 for arm in ("stock","positive","negative"):p.add_argument("--"+arm,type=pathlib.Path,required=True)
 p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
 report={}
 for arm in ("stock","positive","negative"):
  path=getattr(a,arm);raw=path.read_bytes();rows=[json.loads(l) for l in raw.splitlines()];actual={}
  for k in EXPECTED:
   items=[r["data"] for r in rows if r["kind"]==k]
   if k=="tick":
    actual[k]=sha([physical(x) for x in items]);count=len(items)
   elif k=="before":
    assert len(items)==1
    actual[k]=sha({k:v for k,v in items[0].items() if k not in ("actual_feature","expected_foley")})
   else:
    assert len(items)==1;actual[k]=sha(physical(items[0]))
  report[arm]={"raw_sha256":hashlib.sha256(raw).hexdigest(),"rows":count,"actual_hashes":actual,"matched_historical_exact_fields":{k:actual[k]==v for k,v in EXPECTED.items()},"passed":count==23181 and actual==EXPECTED}
 result={"passed":all(x["passed"] for x in report.values()),"historical_source_case":"formal-parent d1a2 resisted-16 exact previous raw; not full public/other-mode baseline","historical_stock_observations_sha256":"f2692bd1bbebfd069bb833e857d09534bba334131c311c7f9d270ff9ac3b6568","expected":EXPECTED,"arms":report,"original_current_source_matrix_replaced":False,"raster_or_hardware_claim":False}
 a.out.write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));return int(not result["passed"])
if __name__=="__main__":raise SystemExit(main())
