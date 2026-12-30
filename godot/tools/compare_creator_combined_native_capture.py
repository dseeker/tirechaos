#!/usr/bin/env python3
"""Read-only actual native Creator scenery paired physical/visual witness; boards are never editorial acceptance."""
import argparse,json,math,pathlib,sys
from PIL import Image,ImageChops,ImageDraw
p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(p):return json.loads(p.read_text(),object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
errors=[];reports={}
def need(ok,label):
    if not ok:raise ValueError(label)
def equal(a,b):
    if isinstance(a,(int,float)) and not isinstance(a,bool) and isinstance(b,(int,float)) and not isinstance(b,bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=1e-4
    if type(a)!=type(b):return False
    if isinstance(a,list):return len(a)==len(b) and all(equal(x,y) for x,y in zip(a,b))
    if isinstance(a,dict):return a.keys()==b.keys() and all(equal(a[k],b[k]) for k in a)
    return a==b
def comparable(c):
    art=c["actual_art"]
    frames=[]
    for f in c["frames"]:
        row={k:f[k] for k in ("body_pose","body_speed","body_velocity","body_spin","hits","running","time_scale","camera_pose","camera_fov","body_full","body_height_ratio","body_clear","actual_skate","actual_formation")}
        row["relative_tick"]=f["tick"]-c["frames"][0]["tick"];row["relative_process"]=f["process_frame"]-c["frames"][0]["process_frame"]
        row["props"]=[{k:b[k] for k in ("id","actual","displacement","speed","projection")} for b in f["props"]];frames.append(row)
    contacts=[{**{k:x[k] for k in ("prop","actual_speed_mps","actual_source")},"relative_tick":x["tick"]-c["frames"][0]["tick"]} for x in c["direct_contacts"]]
    return {"source_hull":{k:art[k] for k in ("original_geometry_sha","original_collider_sha","original_ground_face_count","original_collider_face_count","ramp_collider_size","ramp_collider_pose")},"launch":c["launch"],"initial_props":c["initial_props"],"frames":frames,"contacts":contacts}
for view in range(3):
    try:
        sources={};proofs={}
        for arm in ("stock","positive"):
            raw=a.root/f"camera-{view}-{arm}"/"raw";c=load(raw/"candidate-capture.json");q=load(raw/"candidate-native-verification.json")
            need(q["technical_gate_passed"] and q["expected_art"]==(arm=="positive") and c["candidate_source"]=="50dc3025d47a2ec14112c2470e0a4a39b2d2073e" and q["actual_unique_pngs"]==120 and not q["public_media_eligible"] and not q["editorial_accepted"] and c["camera_choice"]==view,"actual technical capture arm")
            sources[arm]=(raw,c);proofs[arm]=q
        need(equal(comparable(sources["stock"][1]),comparable(sources["positive"][1])),"exact same authored launch, actual playable hull/prop physics/camera/solver relative rows across matched native art")
        board=Image.new("RGB",(960,6*292+26),"#111923");draw=ImageDraw.Draw(board)
        draw.text((4,4),"STOCK / POSITIVE • actual same source route • candidate-only, editorial review pending",fill="white")
        changed=[]
        for i in [0,30,55,60,67,119]:
            j=[0,30,55,60,67,119].index(i);y=j*292+26
            ims=[]
            for col,arm in enumerate(("stock","positive")):
                raw,c=sources[arm]
                with Image.open(raw/c["frames"][i]["path"]) as im:
                    im=im.convert("RGB");ims.append(im.copy());im.thumbnail((480,270));board.paste(im,(col*480,y+22))
                draw.text((col*480+4,y+3),f"{arm} | camera {view} | actual frame {i}",fill="white")
            diff=ImageChops.difference(*ims)
            r,g,b=diff.split();m=ImageChops.lighter(ImageChops.lighter(r,g),b);hist=m.histogram()
            changed.append(sum(hist[17:])/float(ims[0].width*ims[0].height))
        need(any(x>.005 for x in changed),"actual visually distinct matched native scene pixels, not editorial claim")
        board.save(a.root/f"camera-{view}-actual-before-after.jpg",quality=90)
        reports[str(view)]={"actual_matched_native_frames":120,"actual_changed_pixel_fraction_keyframes":changed,"actual_before_after_frame_indices":[0,30,55,60,67,119],"actual_contact_speeds_mps":proofs["positive"]["actual_dynamic_contact_speeds_mps"],"actual_art":proofs["positive"]["actual_art"],"actual_contact_fx_records":proofs["positive"]["actual_contact_fx_records"],"actual_live_fx_frames":proofs["positive"]["actual_live_fx_frames"],"actual_live_medium_frames":proofs["positive"]["actual_live_medium_frames"]}
    except Exception as e:errors.append(str(view)+": "+str(e))
result={"acceptance":not errors and len(reports)==3,"actual_matched_native_pairs":reports,"physical_gpu_qualified":False,"public_media_eligible":False,"editorial_accepted":False,"errors":errors}
(a.root/"actual-before-after-verification.json").write_text(json.dumps(result,indent=2,allow_nan=False)+"\n")
print(result);sys.exit(not result["acceptance"])
