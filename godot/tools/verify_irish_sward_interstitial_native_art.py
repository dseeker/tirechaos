#!/usr/bin/env python3
"""Native actual interstitial source art and phase diagnostics. No art auto-accept."""
import hashlib
import json
import pathlib
import sys
from PIL import Image, ImageChops, ImageStat

root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]
arms=("complementary","interstitial","interstitial-negative")
DENSE={40:("62fb652952c301269376dc5c3b03fb29c7ae884f0d00f8fbbf0e9f83bf3ba3e1",51193),80:("811da9f57d4c37c91562845810f29715d3129afec056baf1b82b5c35c09cf931",54464),120:("d0d52291a8068b76316339f40b1e90f0d8f78340cde16657f83b6d88b3abeaaf",49478)}
MASK={40:"32507bf2a05659fc95b18e270b392de2b7a244ae5174cb57a7f61dcfdcd9961a",80:"0002a50786f5aa31035ceb67279cc7b99381b0dba9ad4a0ceef4de5e671cc3f8",120:"3e115cebe3ccf9998a58aece64482e2b700a5c6d9edb8fb25146724913085741"}
KNOWN_SOLVER="3b333d938b7f6558eb30d92fb66f2137a1f84320101f7f1f94b3144e3f329c70"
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
    return {k:v for k,v in s.items() if k!="interstitial_density"}


def appearance(s):
    return {k:v for k,v in s.items() if k!="dense_active"}


def real_dust(d,contact=True):
    return d['ordinary_source'] and d['source_shape'] and d['visible'] and d['fixed_seed'] and d['seed']==712094 and d['speed_scale']==1 and (not contact or d['contact_frames']>0)


def quality(frame):
    return frame["renderer"]=="forward_plus" and frame["driver"]=="vulkan" and frame["native_scale"]==1 and frame["taa"] and frame["msaa"]==1 and frame["draw_calls"]>0 and frame["primitives"]>0 and frame["actual_bound_scope"]


for arm in arms:
    route=root/arm/"route.json"
    if not route.is_file():
        fail.append(f"{arm} missing actual route")
        continue
    q=json.loads(route.read_text());reports[arm]=q
    check(q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and len(q["rows"])==120 and q["common_changed"]==0,f"{arm} actual complete physical route")
    seed=q["dust_seed_setup"];before=seed["before"];after=seed["after"]
    old={k:v for k,v in before.items() if k not in ("seed","fixed_seed")};new={k:v for k,v in after.items() if k not in ("seed","fixed_seed")}
    check(seed["valid"] and seed["physical_unchanged"] and seed["common_source_unchanged"] and old==new and not before["fixed_seed"] and not before["emitting"] and before["contact_frames"]==0 and real_dust(after,False),f"{arm} actual seeded existing visible ordinary dust before legal launch only")
    check([r["tick"] for r in q["rows"]]==list(range(1,121)),f"{arm} exact actual ticks")
    check(hashlib.sha256(json.dumps(q["rows"],sort_keys=True).encode()).hexdigest()==KNOWN_SOLVER,f"{arm} exact prior genuine native solver route bytes")
    s=q["sward"]; check(s.get("fine_active") and s.get("lush_active") and s.get("roots",0)>1000 and s.get("refused")==0,f"{arm} actual root residency")
    check(s.get("individual_leaves")==s.get("roots",0)*3 and s.get("triangles")==s.get("individual_leaves",0)*7,f"{arm} original lush source leaf geometry")
    c=s.get("contact",{});check(c.get("contacts",0)>0 and c.get("stamps",0)>0 and c.get("uploads",0)>0 and c.get("airborne_writes")==0,f"{arm} actual ground atlas pressure")
    a=q["actual_appearance"];check(a.get("valid") and a.get("lush_active") and a.get("mesh_tris")==21 and a.get("complementary_active") and a.get("legacy_variant_count")==16 and a.get("dense_active")== (arm=="interstitial"),f"{arm} exact original art/source shader scope")
    f=q["frames"];c=q["close_frames"]
    check(len(f)==3 and len(c)==4,f"{arm} actual three rolling + complete phase quartet")
    for i,r in enumerate(f):
        try:
            check(i<3 and r["tick"]==(40,80,120)[i] and r["pixels"]==[1280,720] and quality(r) and real_dust(r["dust"]),f"{arm} actual native rolling frame quality and real dust {i}")
            read_frame(root/arm,r)
            sample=r["dense_sample"];tick=r["tick"];dense=sample["dense"]
            check(sample["mask_native_exact"] and sample["mask"]==MASK.get(tick),f"{arm}/{tick} exact actual original R8 bytes")
            if arm=="interstitial":
                check(dense["valid"] and (dense["actual_buffer_hash"],dense["roots"])==DENSE.get(tick),f"{arm}/{tick} exact independently qualified native dense buffers")
                check(dense["snapshot"]["roots"]==dense["roots"] and dense["snapshot"]["triangles"]==dense["roots"]*21<=1886976 and dense["snapshot"]["actual_shared_source"],f"{arm}/{tick} bounded actual source geometry and atlas")
                if tick==80:check(dense["nearest_pressure_root_m"]<.00025 and dense["actual_uploaded_pressure"]>.05,f"{arm} real root samples physical uploaded contact")
            else:check(not dense,f"{arm}/{tick} actual no interstitial allocation")
        except Exception as exc:fail.append(f"{arm} rolling frame {i}: {exc}")
    if len(c)!=4:continue
    try:
        check([x["label"] for x in c]==["on","control","off","restored"] and [x["pages_active"] for x in c]==[True,True,False,True],f"{arm} phase quartet original contact toggles")
        keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer","driver","adapter","taa","msaa","dust")
        check(all(c[0][k]==b[k] for b in c[1:] for k in keys),f"{arm} actual phase invariant body/camera/settings")
        check(c[0]["actual_tick"]==80 and c[0]["source_tick"]==72 and c[0]["amount"]>.05 and all(quality(r) and r["dense_material_active"]==(arm=="interstitial") and r["dense_pages_match"] and real_dust(r["dust"]) for r in c),f"{arm} actual phase renderer/source quality")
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
        if arm=="interstitial":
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
        check(appearance(a["actual_appearance"])==appearance(q["actual_appearance"]),"actual original complementary source appearance exact")
    check(a["dust_seed_setup"]["after"]==b["dust_seed_setup"]["after"]==c["dust_seed_setup"]["after"],"same existing actual seeded dust source in all arms")
    check(a["actual_appearance"]==c["actual_appearance"],"explicit negative true original complementary material source")
    if all(len(q["frames"])==3 and len(q["close_frames"])==4 for q in (a,b,c)):
        for i in range(3):
            try:
                keys=("tick","camera","fov","pixels","renderer","driver","adapter","native_scale","taa","msaa","state","dust")
                check(all(a["frames"][i][k]==q["frames"][i][k] for q in (b,c) for k in keys),f"rolling {i} actual view/solver parity")
                check(all(physical_sward(a["frames"][i]["sward"])==physical_sward(q["frames"][i]["sward"]) for q in (b,c)),f"rolling {i} original actual pressure/root/R8 parity")
                images=[read_frame(root/arm,reports[arm]["frames"][i]) for arm in arms]
                delta=rms(images[0],images[1]);restore=rms(images[0],images[2]);passed=delta>.1 and restore<2.0
                rolling.append({"tick":a["frames"][i]["tick"],"interstitial_rms":delta,"negative_rms":restore,"pass":passed})
                check(passed,f"rolling {a['frames'][i]['tick']} original raster gate")
            except Exception as exc:fail.append(f"rolling {i} comparison: {exc}")
        try:
            keys=("source_tick","actual_tick","point","amount","impulse","contact_uv","tire_uv","camera","fov","state","native_scale","renderer","driver","adapter","taa","msaa","phase","dust")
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
