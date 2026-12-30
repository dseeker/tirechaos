#!/usr/bin/env python3
"""Actual tiny TAA causal control; previous full-game strict RED unchanged."""
import pathlib,json,hashlib,sys
from PIL import Image,ImageChops,ImageStat
p=pathlib.Path(sys.argv[1]);q=json.loads((p/"evidence.json").read_text())
assert q["checks_failed"]==0 and len(q["rows"])==7
imgs={};rows={}
for r in q["rows"]:
    name=r["label"];rows[name]=r;f=p/r["png"];assert hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"]
    assert r["end_drawn"]-r["start_drawn"]==3 and r["quality"]["taa"] and r["quality"]["msaa"]==1 and r["quality"]["scale"]==1 and r["quality"]["renderer"]=="forward_plus" and r["quality"]["driver"]=="vulkan"
    assert r["camera"]==q["rows"][0]["camera"] and r["fov"]==q["rows"][0]["fov"]
    with Image.open(f) as im:assert im.format=="PNG" and im.size==(1280,720);im.verify()
    with Image.open(f) as im:imgs[name]=im.convert("RGB")
assert [r["phase"] for r in q["rows"] if r["phase_matched"]]==[3,3,3,3]
def rms(a,b):return max(ImageStat.Stat(ImageChops.difference(imgs[a],imgs[b])).rms)
legacy_delta=rms("legacy-on","legacy-off");legacy_restore=rms("legacy-on","legacy-restored")
delta=rms("phase-on","phase-off");restore=rms("phase-on","phase-restored");control=rms("phase-on","phase-control")
result={"scope":"tiny actual native renderer causal fixture only, no game/terrain","legacy_delta":legacy_delta,"legacy_restored":legacy_restore,"matched_delta":delta,"matched_restored":restore,"matched_same_state":control,"threshold_unchanged":2.0,"pass":delta>.08 and restore<2.0 and control<2.0 and delta>restore}
(p/"independent.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result));assert result["pass"]
