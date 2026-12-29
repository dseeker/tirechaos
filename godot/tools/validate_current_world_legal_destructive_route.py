"""Held actual source-route gates; no fabricated/synthetic game evidence.
Requires actual native route observation and actual existing LabTrace files.
"""
import argparse,json,math
from pathlib import Path
from test_web import validate_terminal
FLAGS=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
EXPECTED_TARGET={"destructive-0":"B0-SITE-07"}
def require(ok,label):
    if not ok:raise ValueError(label)
def jsonl(path):return [json.loads(s) for s in Path(path).read_text().splitlines()]
def one(rows,kind):
    matches=[r["data"] for r in rows if r["kind"]==kind]
    require(len(matches)==1,"one actual "+kind)
    return matches[0]
def trace_events(rows,name):
    return [r for r in rows if r["event"]==name and r["trial"]==1]
def event_one(rows,name):
    e=trace_events(rows,name)
    require(len(e)==1,"one actual trace event "+name)
    return e[0]
def read_case(directory,case,expected_foley=False):
    require(case=="destructive-0" and not expected_foley,"predeclared original destructive-only source")
    rows=jsonl(directory/"observations.jsonl");trace=jsonl(directory/"trace.jsonl")
    require(len(rows)<=30010 and len(trace)<2_000_000,"bounded actual source observations")
    require(rows[0]["kind"]=="before" and rows[-1]["kind"]=="result","actual complete source observation sequence")
    before=one(rows,"before");launch=one(rows,"launch");first=one(rows,"first_hit")
    terminal=one(rows,"terminal");ready=one(rows,"auto_ready");result=one(rows,"result")
    require(result["failures"]==0 and before["case"]==case and before["actual_feature"] is expected_foley and before["expected_foley"] is expected_foley,"actual source fixture green and intended flag")
    require(before["world_flags"]==FLAGS and before["physics_hz"]==120 and before["engine_hash"]=="6b1d9928daae3867beddb1110a99468b4b09cf34" and before["slow_enabled"] is True and before["power"]==13 and before["aim"]==0,"actual official current world / ordinary UI identity")
    require(math.dist(before["spawn"],[-12,144.323715209961,0])<.001,"actual same initial source spawn")
    targets=before["targets"];ids=[t["id"] for t in targets]
    require(ids==sorted(set(ids)) and EXPECTED_TARGET[case] in ids and all(not t["broken"] for t in targets),"actual unique initial physical target registry")
    require(launch["run_id"]==1 and launch["shots"]==4 and launch["tick"]==0 and launch["state"]=="RUNNING" and launch["time_scale"]==1 and math.isclose(math.hypot(*launch["velocity"]),13,abs_tol=1e-5),"actual one legal public UI launch")
    ticks=[r["data"] for r in rows if r["kind"]=="tick"]
    require([r["tick"] for r in ticks]==list(range(1,terminal["tick"]+1)),"actual ordered complete solver tick rows")
    prefix=[r for r in ticks if 56<=r["tick"]<=528 and r["tick"]%8==0]
    require([r["tick"] for r in prefix]==list(range(56,529,8)) and all(r["time_scale"]==1 and r["paused"] is False and r["distance"]>=4 and r["run_id"]==1 for r in prefix),"actual unchanged legal moving capture prefix")
    require(first["target"]==EXPECTED_TARGET[case] and first["row"]["tick"]>528,"actual first predeclared target after moving prefix")
    key=first["target"];ledger=first["row"]["hits"][key]
    hit_events=trace_events(trace,"career_hit")
    require(bool(hit_events),"actual source trace hit exists")
    hit=hit_events[0]
    require(hit["data"]["target"]==key and hit["data"]["category"]==ledger["category"] and hit["data"]["evidence_ns"]==ledger["evidence_ns"] and hit["data"]["evidence_ns"]>0,"actual target trace/ledger/physical evidence")
    require(hit["physics_tick"] in {r["actual_physics_frame"] for r in ticks} and hit["physics_tick"]-launch["actual_physics_frame"]>528,"actual contact solver frame observed after prefix")
    require(not expected_foley and ledger["category"]=="BROKEN TARGET" and first["row"]["impact_count"]>0 and first["row"]["audio_events"]>0,"actual destructive hit and sound, not resisted cue")
    matching=[r for r in trace_events(trace,"career_light_carton_impact") if r["data"]["target"]==key and r["data"]["direct"] is True and r["data"]["impact_impulse_ns"]>0 and r["data"]["evidence_type"] in ("solver_manifold","solver_body_delta")]
    require(len(matching)==1,"actual direct destructive carton solver evidence")
    e=matching[0];require(e["physics_tick"]==hit["physics_tick"],"actual same hit frame")
    audio=[r for r in trace_events(trace,"audio_cue") if r["seq"]==e["seq"]+1 and r["physics_tick"]==e["physics_tick"] and r["data"]["cue"]=="wood" and r["data"]["position"]==e["data"]["position"] and r["data"]["speed"]==e["data"]["relative_speed_mps"]]
    require(len(audio)==1,"actual source trace material sound bound to destructive target")
    require(next(t for t in terminal["targets"] if t["id"]==key)["broken"] is True,"actual destructive target stays broken")
    complete=event_one(trace,"run_complete");countdown=event_one(trace,"career_auto_countdown")
    validate_terminal({"run_id":complete["trial"],"data":complete["data"]},{"run_id":countdown["trial"],"data":countdown["data"]})
    auto=event_one(trace,"career_auto_return")
    require(abs(auto["data"]["delay_real_s"]-3)<.02 and not trace_events(trace,"career_auto_cancel") and ready["state"]=="READY" and ready["run_id"]==1 and ready["shots"]==4 and ready["score"]==terminal["score"] and ready["hits"]==terminal["hits"],"actual natural source terminal and same-world autoREADY")
    witness=[{k:v for k,v in x.items() if k not in ("monotonic_usec",)} for x in (hit,e,audio[0],complete,countdown,auto)]
    return {"before":before,"launch":launch,"ticks":ticks,"first":first,"terminal":terminal,"ready":ready,"witness":witness,"actual_trace_events":len(trace)}
def physical(row):
    # Source physical parity only. Preserve raw actual process/physics IDs
    # (not a browser camera witness); compare exact launch-relative frame.
    return {k:v for k,v in row.items() if k not in ("audio_events","actual_process_frame","actual_physics_frame")}
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--stock",type=Path,required=True)
    parser.add_argument("--repeat",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    stock=read_case(args.stock,"destructive-0")
    other=read_case(args.repeat,"destructive-0")
    # Require exact source state, full observed route, actual audio counters,
    # and direct target/impulse/fragment/sound/terminal/autoREADY witnesses.
    # No nearest, tolerance, synthetic placement or alternate target.
    require(stock["before"]==other["before"] and physical(stock["launch"])==physical(other["launch"]) and [physical(r) for r in stock["ticks"]]==[physical(r) for r in other["ticks"]] and [r["audio_events"] for r in stock["ticks"]]==[r["audio_events"] for r in other["ticks"]] and physical(stock["first"]["row"])==physical(other["first"]["row"]) and stock["first"]["targets"]==other["first"]["targets"] and physical(stock["terminal"])==physical(other["terminal"]) and physical(stock["ready"])==physical(other["ready"]) and stock["witness"]==other["witness"],"actual independent destructive source reproducibility, physical and sound source exact")
    result={"actual_destructive_source_route_reproduced":True,"actual_browser_raster_or_hardware_accepted":False}
    args.out.write_text(json.dumps(result,indent=2)+"\n")
if __name__=="__main__":main()
