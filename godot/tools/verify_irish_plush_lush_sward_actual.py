#!/usr/bin/env python3
"""Actual fine/lush/negative solver parity and independent real pressure report.
All arms and actual frames reviewed before strict failure; no lowered criterion.
"""
import pathlib,sys,json,hashlib
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; native="--native" in sys.argv
arms=("fine","lush","lush-negative");out={};pressure=[];rolling=[];fail=[]
def read_frame(p,r):
    f=p/r["file"]; assert hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"]
    with Image.open(f) as im: assert im.format=="PNG" and im.size==(1280,720);im.verify()
    with Image.open(f) as im:return im.convert("RGB")
def rms(a,b):return max(ImageStat.Stat(ImageChops.difference(a,b)).rms)
for arm in arms:
    q=json.loads((root/arm/"route.json").read_text());out[arm]=q
    assert q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and len(q["rows"])==120 and q["common_changed"]==0
    assert [r["tick"] for r in q["rows"]]==list(range(1,121))
    s=q["sward"]; assert s["fine_active"] and s["lush_active"]==(arm=="lush") and s["roots"]>1000 and s["refused"]==0
    assert s["individual_leaves"]==s["roots"]*3 and s["triangles"]==s["individual_leaves"]*(7 if arm=="lush" else 5)
    assert s["contact"]["contacts"]>0 and s["contact"]["stamps"]>0 and s["contact"]["uploads"]>0 and s["contact"]["airborne_writes"]==0
    appearance=q["actual_appearance"];assert appearance["valid"] and appearance["lush_active"]==(arm=="lush") and appearance["mesh_tris"]==(21 if arm=="lush" else 15)
    assert len(q["frames"])==(3 if native else 0) and len(q["close_frames"])==(3 if native else 0)
    if native:
        for i,r in enumerate(q["frames"]):
            assert r["tick"]==(40,80,120)[i] and r["pixels"]==[1280,720] and r["renderer"]=="forward_plus" and r["driver"]=="vulkan"
            assert r["native_scale"]==1 and r["draw_calls"]>0 and r["primitives"]>0
            read_frame(root/arm,r)
        c=q["close_frames"];assert [x["label"] for x in c]==["on","off","restored"] and [x["pages_active"] for x in c]==[True,False,True]
        keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer","driver","adapter","taa","msaa")
        assert all(c[0][k]==b[k] for b in c[1:] for k in keys)
        assert c[0]["actual_tick"]==80 and c[0]["amount"]>.05 and c[0]["native_scale"]==1 and c[0]["taa"]
        assert all(c[i]["drawn_ordinal"]>c[i-1]["drawn_ordinal"] for i in [1,2])
        images=[read_frame(root/arm,r) for r in c]
        x=round(c[0]["contact_uv"][0]*1280);y=round(c[0]["contact_uv"][1]*720)
        roi=(max(0,x-45),max(0,y-45),min(1280,x+46),min(720,y+46))
        delta=rms(images[0].crop(roi),images[1].crop(roi));restore=rms(images[0].crop(roi),images[2].crop(roi))
        passed=delta>.08 and restore<2.0 and delta>restore
        pressure.append({"arm":arm,"roi":roi,"on_off_rms":delta,"restored_rms":restore,"strict_prior_gate_pass":passed,"drawn_ordinals":[x["drawn_ordinal"] for x in c]})
        if not passed:fail.append(f"{arm} close pressure original RMS gate")
a,b,c=[out[x] for x in arms]
assert a["rows"]==b["rows"]==c["rows"],"physical parity diverged"
for q in (b,c):
    assert q["sward"]["contact"]==a["sward"]["contact"],"real source pressure parity differs"
    assert a["sward"]["root_hashes"]==q["sward"]["root_hashes"],"exact same world-root distribution"
assert a["actual_appearance"]==c["actual_appearance"],"negative source appearance differs"
if native:
    for i in range(3):
        keys=("tick","camera","fov","pixels","renderer","driver","adapter","native_scale","taa","msaa","state")
        assert all(a["frames"][i][k]==q["frames"][i][k] for q in (b,c) for k in keys)
        images=[read_frame(root/arm,out[arm]["frames"][i]) for arm in arms]
        delta=rms(images[0],images[1]);restore=rms(images[0],images[2]);passed=delta>.1 and restore<2.0
        rolling.append({"tick":a["frames"][i]["tick"],"fine_lush_rms":delta,"negative_rms":restore,"pass":passed})
        if not passed:fail.append(f"rolling {a['frames'][i]['tick']} prior raster gate")
result={"source":rev,"native":native,"actual_physical_rows":120,"actual_pressure_exact":True,"actual_root_distribution_exact":True,"actual_source_negative_exact":True,"pressure":pressure,"rolling":rolling,"failures":fail,"technical_pass":not fail,"editorial_accepted":False}
(root/"independent-review.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
assert not fail,fail
