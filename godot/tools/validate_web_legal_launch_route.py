"""Strict actual read-only legal UI pointer + source hit witness.
No synthetic player input or state writes. Independent browser evidence
must pass; prior native qualification is not browser qualification.
"""
import math
ROUTE="destructive-0"
FLAGS=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]

def check(ok,label):
    if not ok:raise ValueError(label)
def num(x):return type(x) in (float,int) and math.isfinite(x)
def integer(x):return type(x) is int and x>=0
def vec(x,n):return type(x) is list and len(x)==n and all(num(v) for v in x)
def rect(v):
    return vec(v,4) and all(0<=x<=1 for x in v) and v[2]>0 and v[3]>0 and v[0]+v[2]<=1 and v[1]+v[3]<=1
def controls(c,maximum=False):
    fields={"state","run_id","tick","shots","stage","tire_id","career_mode","career_active","frozen","score","hits","actual_speed","actual_aim_radians","power","aim","viewport"}
    check(type(c) is dict and set(c)==fields,"actual original UI controls witness")
    check(c["state"]=="READY" and c["run_id"]==0 and c["tick"]==0 and c["shots"]==5 and c["stage"]==0 and c["tire_id"]=="child_bike" and c["career_mode"]==0 and c["career_active"] is True and c["frozen"] is True and c["score"]==0 and c["hits"]==0,"actual clean original career launch source")
    check(vec(c["viewport"],2) and min(c["viewport"])>0,"actual root UI viewport")
    for k in ("power","aim"):
        s=c[k]
        check(type(s) is dict and set(s)=={"rect","value","min","max","step","visible","editable"} and rect(s["rect"]) and all(num(s[x]) for x in ("value","min","max","step")) and s["min"]<=s["value"]<=s["max"] and s["step"]>0 and s["visible"] is True and s["editable"] is True,"actual visible editable legal range geometry "+k)
    check(c["power"]["max"]==13 and c["aim"]["value"]==0 and c["actual_aim_radians"]==0 and c["actual_speed"]==c["power"]["value"],"actual original child range/aim/speed")
    if maximum:check(c["power"]["value"]==13,"actual ordinary UI selected exact maximum")
    return c

def validate_ui_input(w,alignment=None,first_ready=None):
    check(type(w) is dict and set(w)=={"route","press","release","armed","error"} and w["route"]==ROUTE and w["error"]=="","actual explicit legal route witness")
    for k,pressed in (("press",True),("release",False)):
        e=w[k]
        check(type(e) is dict and set(e)=={"process_frame","physics_frame","button","pressed","double_click","position_normalized","controls"} and integer(e["process_frame"]) and integer(e["physics_frame"]) and e["button"]==1 and e["pressed"] is pressed and e["double_click"] is False and vec(e["position_normalized"],2),"actual genuine Godot pointer "+k)
        c=controls(e["controls"]);x,y,ww,hh=c["power"]["rect"];px,py=e["position_normalized"]
        check(x+ww*.9<=px<x+ww and y<=py<y+hh,"actual measured power pointer near legal right edge")
    a,b=w["press"],w["release"]
    check(a["process_frame"]<=b["process_frame"] and a["physics_frame"]<=b["physics_frame"] and a["position_normalized"]==b["position_normalized"] and a["controls"]["power"]["rect"]==b["controls"]["power"]["rect"],"actual same measured pointer pair")
    armed=w["armed"]
    check(type(armed) is dict and set(armed)=={"process_frame","physics_frame","controls"} and integer(armed["process_frame"]) and integer(armed["physics_frame"]) and b["process_frame"]<=armed["process_frame"] and b["physics_frame"]<=armed["physics_frame"],"actual observer armed after ordinary pointer")
    c=controls(armed["controls"],True)
    check(c["power"]["rect"]==a["controls"]["power"]["rect"],"actual source control geometry unchanged")
    if alignment is not None:
        check(armed["process_frame"]<=first_ready["process_frame"]<=alignment["launch"]["process_frame"] and armed["physics_frame"]<=first_ready["physics_frame"]<=alignment["launch"]["physics_frame"],"actual source arm precedes original READY capture")
        check(armed["process_frame"]<=alignment["request_press"]["process_frame"] and armed["physics_frame"]<=alignment["request_press"]["physics_frame"],"actual public Space after source UI arm")
        velocity=alignment["launch"]["after"]["velocity"]
        check(math.isclose(math.hypot(*velocity),13,rel_tol=0,abs_tol=1e-5),"actual public launch physical speed")
    return w

def validate_contact(status,alignment,input_witness):
    check(status["world_preview_active"] is True and status["world_preview_flags"]==FLAGS,"actual original regional world flags")
    route=status.get("qa_legal_launch_route")
    check(type(route) is dict and set(route)=={"controls","input","contact"} and route["input"]==input_witness,"actual same ordinary UI route retained")
    contact=route["contact"]
    check(type(contact) is dict and set(contact)=={"first_hit","first_carton","first_audio"},"actual first accepted source contact witness")
    for key,kind in (("first_hit","career_hit"),("first_carton","career_light_carton_impact"),("first_audio","audio_cue")):
        e=contact[key]
        check(type(e) is dict and set(e)=={"kind","run_id","event_seq","process_frame","physics_frame","tick","data"} and e["kind"]==kind and e["run_id"]==1 and all(integer(e[k]) for k in ("event_seq","process_frame","physics_frame","tick")) and type(e["data"]) is dict,"actual source event "+kind)
        check(e["physics_frame"]-alignment["launch"]["physics_frame"]>528 and e["tick"]>528,"actual first genuine hit after unchanged exact rolling prefix")
    hit,carton,audio=[contact[k]for k in ("first_hit","first_carton","first_audio")]
    h,c,a=[e["data"]for e in (hit,carton,audio)]
    check(h["target"]==c["target"]=="B0-SITE-07" and h["category"]=="BROKEN TARGET" and h["unique_hits"]==1 and h["evidence_type"] in ("solver_manifold","solver_body_delta") and h["evidence_type"]==c["evidence_type"] and c["direct"] is True and num(h["evidence_ns"]) and h["evidence_ns"]>0 and h["evidence_ns"]==c["impact_impulse_ns"],"actual first direct physical destructive source target")
    check(num(c["relative_speed_mps"]) and c["relative_speed_mps"]>=1.2 and h["speed_mps"]==c["relative_speed_mps"] and a["cue"]=="wood" and a["speed"]==c["relative_speed_mps"] and vec(c["position"],3) and a["position"]==c["position"],"actual matching source material contact sound")
    check(hit["event_seq"]<carton["event_seq"] and audio["event_seq"]==carton["event_seq"]+1 and hit["physics_frame"]==carton["physics_frame"]==audio["physics_frame"] and hit["process_frame"]==carton["process_frame"]==audio["process_frame"] and hit["tick"]==carton["tick"]==audio["tick"],"actual same physical frame source hit/carton/adjacent audio")
    check(status["audio_events"]>0 and status["career_unique_hits"]>0 and status["stage_score"]>0,"actual natural route's genuine impact/audio/score")
    return contact
