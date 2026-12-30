#!/usr/bin/env python3
"""Actual old/fine/negative solver parity and native pressure diagnostic."""
import pathlib,sys,json,hashlib,math
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; native="--native" in sys.argv
arms=("old-plush","fine","fine-negative"); out={}
def read_frame(p,r):
    f=p/r["file"]; assert hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"]
    with Image.open(f) as im: assert im.format=="PNG" and im.size==(1280,720);im.verify()
    with Image.open(f) as im:return im.convert("RGB")
def rms(a,b):return max(ImageStat.Stat(ImageChops.difference(a,b)).rms)
for arm in arms:
    q=json.loads((root/arm/"route.json").read_text()); out[arm]=q
    assert q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and len(q["rows"])==120 and q["common_changed"]==0
    assert [r["tick"] for r in q["rows"]]==list(range(1,121))
    s=q["sward"]; assert s["fine_active"]==(arm=="fine") and s["roots"]>1000 and s["refused"]==0
    assert s["individual_leaves"]==s["roots"]*(3 if arm=="fine" else 1) and s["triangles"]==s["individual_leaves"]*5
    assert s["contact"]["contacts"]>0 and s["contact"]["stamps"]>0 and s["contact"]["uploads"]>0 and s["contact"]["airborne_writes"]==0
    assert len(q["frames"])==(3 if native else 0) and len(q["close_frames"])==(3 if native else 0)
    if native:
        for i,r in enumerate(q["frames"]):
            assert r["tick"]==(40,80,120)[i] and r["pixels"]==[1280,720] and r["renderer"]=="forward_plus" and r["driver"]=="vulkan"
            assert r["native_scale"]==1 and r["draw_calls"]>0 and r["primitives"]>0
            read_frame(root/arm,r)
        c=q["close_frames"]; assert [x["label"] for x in c]==["on","off","restored"] and [x["pages_active"] for x in c]==[True,False,True]
        keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer")
        assert all(c[0][k]==b[k] for b in c[1:] for k in keys)
        assert c[0]["actual_tick"]==80 and c[0]["amount"]>.05 and c[0]["native_scale"]==1
        images=[read_frame(root/arm,r) for r in c]
        x=round(c[0]["contact_uv"][0]*1280);y=round(c[0]["contact_uv"][1]*720)
        roi=(max(0,x-45),max(0,y-45),min(1280,x+46),min(720,y+46))
        delta=rms(images[0].crop(roi),images[1].crop(roi));restore=rms(images[0].crop(roi),images[2].crop(roi))
        print(arm,"actual contact ROI",roi,"ON/OFF RMS",delta,"restored RMS",restore)
        assert delta>.08 and restore<2.0 and delta>restore
a,b,c=[out[x] for x in arms]
assert a["rows"]==b["rows"]==c["rows"],"physical parity diverged"
for q in (b,c):
    assert q["sward"]["contact"]==a["sward"]["contact"],"real source pressure parity differs"
    shared=a["sward"]["root_hashes"].keys() & q["sward"]["root_hashes"].keys()
    assert len(shared)>20 and all(a["sward"]["root_hashes"][k]==q["sward"]["root_hashes"][k] for k in shared)
if native:
    for i in range(3):
        keys=("tick","camera","fov","pixels","renderer","driver","adapter","native_scale","taa","msaa","state")
        assert all(a["frames"][i][k]==q["frames"][i][k] for q in (b,c) for k in keys)
        images=[read_frame(root/arm,out[arm]["frames"][i]) for arm in arms]
        assert rms(images[0],images[1])>.1 and rms(images[0],images[2])<2.0
print("IRISH FINE SWARD ACTUAL TECHNICAL PASS, NOT ART ACCEPTANCE")
