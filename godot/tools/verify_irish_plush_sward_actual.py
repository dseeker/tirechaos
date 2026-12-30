#!/usr/bin/env python3
"""Independent actual physics/source/camera parity; no editorial claim."""
import pathlib,sys,json,hashlib
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; native="--native" in sys.argv
rows={}
for arm in ("stock","positive","negative"):
    p=root/arm; q=json.loads((p/"route.json").read_text())
    assert q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and len(q["rows"])==120
    assert [x["tick"] for x in q["rows"]]==list(range(1,121))
    assert q["common_changed"]==0
    assert len(q["frames"])==(3 if native else 0)
    if arm=="positive":
        s=q["sward"]; assert 1000<s["roots"]<=103680 and s["refused"]==0 and s["triangles"]==5*s["roots"]
        assert s["contact"]["contacts"]>0 and s["contact"]["stamps"]>0 and s["contact"]["uploads"]>0 and s["contact"]["airborne_writes"]==0
    else: assert not q["sward"]
    if native:
        for i,r in enumerate(q["frames"]):
            assert r["tick"]==(40,80,120)[i] and r["pixels"]==[1280,720] and r["renderer"]=="forward_plus" and r["driver"]=="vulkan"
            assert r["native_scale"]==1 and r["draw_calls"]>0 and r["primitives"]>0
            f=p/r["file"]; assert hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"]
            with Image.open(f) as im: assert im.format=="PNG" and im.size==(1280,720);im.verify()
    rows[arm]=q
assert rows["stock"]["rows"]==rows["positive"]["rows"]==rows["negative"]["rows"],"physical/event divergence: no promotion"
if native:
    assert any(r["pressure_witness"] and r["pressure_witness"]["visible"] for r in rows["positive"]["frames"])
    for i in range(3):
        keys=("tick","camera","fov","pixels","renderer","driver","adapter","native_scale","taa","msaa","state")
        assert all(rows["stock"]["frames"][i][k]==rows[a]["frames"][i][k] for a in ("positive","negative") for k in keys)
        imgs=[Image.open(root/a/rows[a]["frames"][i]["file"]).convert("RGB") for a in ("stock","positive","negative")]
        def rms(a,b):return max(ImageStat.Stat(ImageChops.difference(a,b)).rms)
        assert rms(imgs[0],imgs[1])>.1 and rms(imgs[0],imgs[2])<2.0
print("IRISH PLUSH ACTUAL TECHNICAL PASS, NOT ART ACCEPTANCE")
