#!/usr/bin/env python3
"""Native actual complementary source art and phase diagnostics. No art auto-accept."""
import hashlib
import json
import pathlib
import sys
from PIL import Image, ImageChops, ImageStat

root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]
arms=("lush","complementary","complementary-negative")
reports={}; pressure=[]; rolling=[]; close_art=[]; fail=[]


def check(ok,label):
    if not ok:fail.append(label)


def read_frame(directory,record):
    f=directory/record["file"]
    assert hashlib.sha256(f.read_bytes()).hexdigest()==record["sha256"]
    with Image.open(f) as im:
        assert im.format=="PNG" and im.size==(1280,720)
        im.verify()
    with Image.open(f) as im:
        return im.convert("RGB")


def rms(a,b):
    return max(ImageStat.Stat(ImageChops.difference(a,b)).rms)


def tire_raster_witness(image,uv):
    # Independent actual rendered rubber silhouette: original validated
    # automatic close had 2582 pixels at this true projected tire center,
    # prior stale wide had zero. No image edit or source substitution.
    x=round(uv[0]*1280); y=round(uv[1]*720)
    roi=(max(0,x-40),max(0,y-40),min(1280,x+41),min(720,y+41))
    crop=image.crop(roi); width=crop.width
    positions=[]
    for i,p in enumerate(crop.getdata()):
        if max(p)<75 and max(p)-min(p)<35:
            positions.append((i%width,i//width))
    if positions:
        span=[max(p[0] for p in positions)-min(p[0] for p in positions)+1,
              max(p[1] for p in positions)-min(p[1] for p in positions)+1]
    else:span=[0,0]
    return {"roi":roi,"actual_dark_neutral_pixels":len(positions),"bbox_span":span}


def physical_sward(s):
    return {k:v for k,v in s.items() if k!="complementary_coverage"}


def appearance(s):
    return {k:v for k,v in s.items() if k not in ("complementary_active","legacy_variant_count")}


def quality(frame):
    return frame["renderer"]=="forward_plus" and frame["driver"]=="vulkan" and frame["native_scale"]==1 and frame["taa"] and frame["msaa"]==1 and frame["draw_calls"]>0 and frame["primitives"]>0 and frame["actual_bound_scope"]


for arm in arms:
    route=root/arm/"route.json"
    if not route.is_file():
        fail.append(f"{arm} missing actual route")
        continue
    q=json.loads(route.read_text());reports[arm]=q
    check(q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and len(q["rows"])==120 and q["common_changed"]==0,f"{arm} actual complete physical route")
    check([r["tick"] for r in q["rows"]]==list(range(1,121)),f"{arm} exact actual ticks")
    s=q["sward"]; check(s.get("fine_active") and s.get("lush_active") and s.get("roots",0)>1000 and s.get("refused")==0,f"{arm} actual root residency")
    check(s.get("individual_leaves")==s.get("roots",0)*3 and s.get("triangles")==s.get("individual_leaves",0)*7,f"{arm} original lush source leaf geometry")
    c=s.get("contact",{});check(c.get("contacts",0)>0 and c.get("stamps",0)>0 and c.get("uploads",0)>0 and c.get("airborne_writes")==0,f"{arm} actual ground atlas pressure")
    a=q["actual_appearance"];check(a.get("valid") and a.get("lush_active") and a.get("mesh_tris")==21 and a.get("complementary_active")== (arm=="complementary") and a.get("legacy_variant_count")== (16 if arm=="complementary" else 0),f"{arm} exact original art/source shader scope")
    f=q["frames"];c=q["close_frames"]
    check(len(f)==3 and len(c)==4,f"{arm} actual three rolling + complete phase quartet")
    for i,r in enumerate(f):
        try:
            check(i<3 and r["tick"]==(40,80,120)[i] and r["pixels"]==[1280,720] and quality(r),f"{arm} actual native rolling frame quality {i}")
            read_frame(root/arm,r)
        except Exception as exc:fail.append(f"{arm} rolling frame {i}: {exc}")
    if len(c)!=4:continue
    try:
        check([x["label"] for x in c]==["on","control","off","restored"] and [x["pages_active"] for x in c]==[True,True,False,True],f"{arm} phase quartet original contact toggles")
        keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer","driver","adapter","taa","msaa")
        check(all(c[0][k]==b[k] for b in c[1:] for k in keys),f"{arm} actual phase invariant body/camera/settings")
        check(c[0]["actual_tick"]==80 and c[0]["amount"]>.05 and all(quality(r) for r in c),f"{arm} actual phase renderer/source quality")
        check(all(r["start_drawn"]%16==0 and r["end_drawn"]==r["start_drawn"]+3 and r["phase"]==3 and r["reset_without_draw"] for r in c),f"{arm} actual equal phase, undrawn history reset, three real draws")
        check(all(c[i]["start_drawn"]>=c[i-1]["end_drawn"] for i in [1,2,3]),f"{arm} actual ordered phase draw counters")
        flush=c[0]["camera_flush"]
        check(all(r["camera_flush"]==flush for r in c) and flush["valid"] and flush["draw_before"]==flush["draw_after"] and flush["process_after"]>flush["process_before"] and flush["quality"] and flush["loop_disabled"],f"{arm} actual strictly undrawn camera transform flush")
        images=[read_frame(root/arm,r) for r in c]
        rolling80=read_frame(root/arm,f[1])
        old_raster=tire_raster_witness(rolling80,c[0]["tire_uv"])
        close_rasters=[tire_raster_witness(image,c[0]["tire_uv"]) for image in images]
        raster_valid=all(w["actual_dark_neutral_pixels"]>=500 and min(w["bbox_span"])>=30 and w["actual_dark_neutral_pixels"]>=old_raster["actual_dark_neutral_pixels"]+300 for w in close_rasters)
        check(raster_valid,f"{arm} actual projected close tire raster silhouette, not cached rolling view")
        x=round(c[0]["contact_uv"][0]*1280);y=round(c[0]["contact_uv"][1]*720)
        roi=(max(0,x-45),max(0,y-45),min(1280,x+46),min(720,y+46))
        crops=[im.crop(roi) for im in images]
        control=rms(crops[0],crops[1]);delta=rms(crops[0],crops[2]);restore=rms(crops[0],crops[3])
        passed=raster_valid and control<2.0 and delta>.08 and restore<2.0 and delta>restore and delta>control
        pressure.append({"arm":arm,"roi":roi,"same_state_rms":control,"on_off_rms":delta,"restored_rms":restore,"strict_prior_gate_pass":passed,"actual_close_raster_valid":raster_valid,"rolling_tire_raster":old_raster,"actual_close_rasters":close_rasters,"camera_flush":flush,"phase_ordinals":[[r["start_drawn"],r["end_drawn"]] for r in c]})
        check(passed,f"{arm} original strict physical pressure restoration and same-state control")
        if arm=="complementary":
            projected=[r["projected_overlap"]["strong"] for r in f]
            check(sum(projected)>0 and c[0]["projected_overlap"]["strong"]>0,f"{arm} actual qualifying old roots projected in real rolling and close views")
            for r in f+c:
                for w in r["projected_overlap"]["witnesses"]:
                    check(w["count"]>=8 and w["attenuation"]>.5 and w["old_coverage"]>.75 and all(.05<=x<=.95 for x in w["uv"]),f"{arm} actual projected eligible source root")
    except Exception as exc:fail.append(f"{arm} phase validation: {exc}")

if len(reports)==3:
    a,b,c=[reports[x] for x in arms]
    check(a["rows"]==b["rows"]==c["rows"],"full original physical rows exact across arms")
    for q in (b,c):
        check(physical_sward(a["sward"])==physical_sward(q["sward"]),"original sward pressure, roots, source and geometry exactly equal")
        check(appearance(a["actual_appearance"])==appearance(q["actual_appearance"]),"actual original lush source appearance exact")
    check(a["actual_appearance"]==c["actual_appearance"],"explicit negative true original material source")
    if all(len(q["frames"])==3 and len(q["close_frames"])==4 for q in (a,b,c)):
        for i in range(3):
            try:
                keys=("tick","camera","fov","pixels","renderer","driver","adapter","native_scale","taa","msaa","state")
                check(all(a["frames"][i][k]==q["frames"][i][k] for q in (b,c) for k in keys),f"rolling {i} actual view/solver parity")
                check(all(physical_sward(a["frames"][i]["sward"])==physical_sward(q["frames"][i]["sward"]) for q in (b,c)),f"rolling {i} original real pressure/root parity")
                images=[read_frame(root/arm,reports[arm]["frames"][i]) for arm in arms]
                delta=rms(images[0],images[1]);restore=rms(images[0],images[2]);passed=delta>.1 and restore<2.0
                rolling.append({"tick":a["frames"][i]["tick"],"complementary_rms":delta,"negative_rms":restore,"pass":passed})
                check(passed,f"rolling {a['frames'][i]['tick']} original raster gate")
            except Exception as exc:fail.append(f"rolling {i} comparison: {exc}")
        try:
            keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer","driver","adapter","taa","msaa","phase")
            check(all(a["close_frames"][0][k]==q["close_frames"][0][k] for q in (b,c) for k in keys),"close art actual same contact, view, solver settings and phase")
            images=[read_frame(root/arm,reports[arm]["close_frames"][0]) for arm in arms]
            delta=rms(images[0],images[1]);restore=rms(images[0],images[2]);passed=delta>.1 and restore<2.0
            close_art.append({"tick":80,"complementary_rms":delta,"negative_rms":restore,"pass":passed})
            check(passed,"close art matched actual raster difference and negative gate")
        except Exception as exc:fail.append(f"close art comparison: {exc}")
else:fail.append("all three actual native arms required")
result={"source":rev,"actual_native":True,"pressure":pressure,"rolling":rolling,"close_art":close_art,"failures":fail,"technical_pass":not fail,"editorial_accepted":False}
(root/"independent-review.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
assert not fail,fail
