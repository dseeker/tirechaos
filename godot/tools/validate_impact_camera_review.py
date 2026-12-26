"""Real staged contact and moving camera evidence, not natural career or GPU performance claims."""
import argparse,hashlib,json,math,re,struct
from statistics import median
from pathlib import Path
ERROR=re.compile(r"SCRIPT ERROR:|SHADER ERROR:|Shader compilation failed|Parse Error:",re.I)
def req(ok,label):
    if not ok: raise ValueError(label)
def validate(d,case,variant,commit):
    d=Path(d);m=json.loads((d/"impact-review.json").read_text());rows=m["rows"]
    req(m["source_sha"]==commit and m["review_case"]==case and m["variant"]==variant,"exact source/case")
    req(m["staged_approach_not_natural"] and m["game_camera_only_after_release"],"honest staged review")
    req(m["renderer"]==("forward_plus" if case=="crate" else "gl_compatibility") and re.search("llvmpipe|lavapipe",m["device"],re.I),"actual CPU rendering")
    req(not ERROR.search((d/"render.log").read_text()) and not ERROR.search((d/"import.log").read_text()),"actual compiled renderer")
    req(rows[0]["name"]=="00-staged-approach" and rows[-1]["name"]=="99-return-follow" and rows[0]["hits"]==rows[0]["score"]==0 and rows[-1]["shot"]==1 and rows[-1]["time_factor"]==1,"actual start and return")
    active=[r for r in rows if r["active"]]
    req(len(active)>=3 and rows[-1]["sequence_elapsed_s"]==4.0 and min(r["time_factor"] for r in active)<=.35,"actual four-second slow motion")
    for x in rows:
        p=(d/(x["name"]+".png")).read_bytes();req(p[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",p[16:24])==(480,270) and hashlib.sha256(p).hexdigest()==x["sha256"] and x["draws"]>0 and x["primitives"]>0,"actual framebuffer "+x["name"])
        req(x["rolling"]["solid_clumps"]==0,"no continuous rolling opaque clumps")
    trace=[json.loads(line) for line in (d/"trace.jsonl").read_text().splitlines() if line.strip()]
    ev=lambda name:[x["data"] for x in trace if x["event"]==name]
    hits=[x for x in ev("career_hit") if x["target"]==m["target_id"]]
    req(len(hits)==1 and hits[0]["evidence_type"] in ("solver_manifold","solver_body_delta") and hits[0]["evidence_ns"]>0,"actual physical scored target")
    req(any(e["reason"]=="complete" for e in ev("impact_cinematic_exit")),"actual runtime completed orbit")
    if case=="crate":
        impacts=[x for x in ev("career_moving_prop_impact") if x["target"]==m["target_id"] and x["direct"]]
        releases=[x for x in ev("career_moving_crate_release") if x["target"]==m["target_id"]]
        req(impacts and releases and impacts[0]["source_mass_kg"]>10 and impacts[0]["impulse_ns"]>0,"actual moving crate impulse")
        r=releases[0];req(r["pieces"]==6 and abs(r["mass_kg"]-12)<.001 and r["momentum_error_ns"]<.1 and abs(r["fragment_energy_j"]-r["body_energy_j"])<.2,"actual physical panel conservation")
        req(max(x["attached_panels"] for x in active)==(6 if variant=="candidate" else 0),"actual first-contact panel target tracking")
        if variant=="candidate":req(all(x["tracked_id"]==m["target_id"] for x in active),"actual target id")
    else:req(m["tire_mass_kg"]<.5,"actual child tire")
    bursts=[b for x in active for b in x["bursts"]]
    req(bursts and all(b["chips"]>0 for b in bursts),"actual physical impact dust and chips present")
    if variant=="candidate":req(max(b["dust_alpha"] for b in bursts)<.25 and max(b["dust_quad_m"] for b in bursts)<.68,"actual bounded translucent dust material")
    else:req(max(b["dust_alpha"] for b in bursts)>.5 and max(b["dust_quad_m"] for b in bursts)>.67,"baseline dense dust")
    rel=lambda r:[a-b for a,b in zip(r["camera_world"],r["tire"])]
    v0=rel(active[0]);max_angle=max(abs(math.atan2(v0[0]*rel(r)[2]-v0[2]*rel(r)[0],v0[0]*rel(r)[0]+v0[2]*rel(r)[2])) for r in active)
    result={"case":case,"variant":variant,"source_sha":commit,"target_id":m["target_id"],"tire_mass_kg":m["tire_mass_kg"],"stage_speed_mps":m["staged_speed_mps"],"actual_impulse_ns":hits[0]["evidence_ns"],"rendered_impact_frames":len(active),"orbit_angle_rad":max_angle,"focal_mm_range":[min(x["focal_mm"] for x in active),max(x["focal_mm"] for x in active)],"tire_framed_pct":100*sum(r["tire_framed"] for r in active)/len(active),"median_tire_px":median(x["tire_projected_diameter_px"] for x in active),"max_fragments":max(len(r["fragments"]) for r in active),"max_attached_panels":max(r["attached_panels"] for r in active),"max_dust_alpha":max(b["dust_alpha"] for b in bursts),"max_dust_quad_m":max(b["dust_quad_m"] for b in bursts),"max_dust_count":max(b["dust_count"] for b in bursts),"max_chips":max(b["chips"] for b in bursts),"simulated_travel_m":math.dist(active[0]["tire"],rows[-1]["tire"]),"rendered_real_window_s":(rows[-1]["clock_usec"]-active[0]["clock_usec"])/1e6}
    return result
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--dir",required=True);p.add_argument("--case",choices=("crate","small"),required=True);p.add_argument("--variant",choices=("baseline","candidate"),required=True);p.add_argument("--commit",required=True)
    a=p.parse_args();r=validate(a.dir,a.case,a.variant,a.commit);Path(a.dir,"review-metrics.json").write_text(json.dumps(r,indent=2)+"\n");print(json.dumps(r,indent=2))
