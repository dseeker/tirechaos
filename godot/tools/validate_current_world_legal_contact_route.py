"""Held actual source-route gates; no fabricated/synthetic game evidence.
Requires actual native route observation and actual existing LabTrace files.
"""
import argparse,json,math
from pathlib import Path
from test_web import validate_terminal
FLAGS=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
EXPECTED_TARGET={"resisted-16":"B0-SITE-68","destructive-0":"B0-SITE-07"}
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
    rows=jsonl(directory/"observations.jsonl");trace=jsonl(directory/"trace.jsonl")
    require(len(rows)<=30010 and len(trace)<2_000_000,"bounded actual source observations")
    require(rows[0]["kind"]=="before" and rows[-1]["kind"]=="result","actual complete source observation sequence")
    before=one(rows,"before");launch=one(rows,"launch");first=one(rows,"first_hit")
    terminal=one(rows,"terminal");ready=one(rows,"auto_ready");result=one(rows,"result")
    require(result["failures"]==0 and before["case"]==case and before["actual_feature"] is expected_foley and before["expected_foley"] is expected_foley,"actual source fixture green and intended flag")
    require(before["world_flags"]==FLAGS and before["physics_hz"]==120 and before["engine_hash"]=="6b1d9928daae3867beddb1110a99468b4b09cf34" and before["slow_enabled"] is True and before["power"]==13 and before["aim"]==(16 if case=="resisted-16" else 0),"actual official current world / ordinary UI identity")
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
    hit=event_one(trace,"career_hit") if case=="resisted-16" else hit_events[0]
    require(hit["data"]["target"]==key and hit["data"]["category"]==ledger["category"] and hit["data"]["evidence_ns"]==ledger["evidence_ns"] and hit["data"]["evidence_ns"]>0,"actual target trace/ledger/physical evidence")
    require(hit["physics_tick"] in {r["actual_physics_frame"] for r in ticks} and hit["physics_tick"]-launch["actual_physics_frame"]>528,"actual contact solver frame observed after prefix")
    if case=="resisted-16":
        require(ledger["category"]=="RESISTED TARGET" and first["row"]["tick"]==8495 and terminal["tick"]==23181 and terminal["score"]==776 and terminal["impact_count"]==0 and len(terminal["hits"])==1,"actual historical fresh resisted physical route reproduced")
        # Stock raw RED proved exactly two real contacts but only one
        # accepted ledger hit. Preserve the observed exact solver evidence;
        # the later same-target rejected duplicate must not cause Foley.
        contacts=trace_events(trace,"career_target_resisted")
        require(len(contacts)==2,"actual exact two resisted physical contacts")
        resisted,duplicate=contacts
        require([r["data"]["target"] for r in contacts]==[key,key] and [r["physics_tick"]-launch["actual_physics_frame"] for r in contacts]==[8494,8657] and [r["data"]["momentum_ns"] for r in contacts]==[2.00342396113967,.446956761954496],"actual exact accepted and duplicate physical contacts")
        require(resisted["data"]["momentum_ns"]==ledger["evidence_ns"] and hit["seq"]==resisted["seq"]+1 and hit["physics_tick"]==resisted["physics_tick"] and duplicate["seq"]>hit["seq"],"actual first contact alone adjacent to unique accepted ledger")
        require(not next(t for t in terminal["targets"] if t["id"]==key)["broken"],"actual original resisted target not fractured")
        audio=trace_events(trace,"audio_cue")
        require(terminal["audio_events"]==(1 if expected_foley else 0) and len(audio)==(1 if expected_foley else 0),"actual correct new single cue count or exact OFF")
        if expected_foley:
            d=audio[0]["data"]
            mat=next(t for t in before["targets"] if t["id"]==key)["material_kind"]
            require(d["target"]==key and d["contact_type"]=="resisted_target" and d["fracture"] is False and d["cue"]==["wood","metal","stone"][mat] and d["audio_events_before"]==0 and d["audio_events_after"]==1 and audio[0]["physics_tick"]==hit["physics_tick"],"actual qualified non-fracture audio event tied to same physical hit")
    else:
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
    return {"before":before,"launch":launch,"ticks":ticks,"first":first,"terminal":terminal,"ready":ready,"actual_trace_events":len(trace)}
def physical(row):
    # Source physical parity only. Preserve raw actual process/physics IDs
    # (not a browser camera witness); compare exact launch-relative frame.
    return {k:v for k,v in row.items() if k not in ("audio_events","actual_process_frame","actual_physics_frame")}
def compare_matrix(a):
    stock=a["stock"]
    for name in ("positive","negative"):
        arm=a[name]
        require({k:v for k,v in arm["before"].items() if k not in ("actual_feature","expected_foley")}=={k:v for k,v in stock["before"].items() if k not in ("actual_feature","expected_foley")},"actual initial physical registry/source parity")
        require(physical(arm["launch"])==physical(stock["launch"]),"actual exact launch parity")
        require([physical(r) for r in arm["ticks"]]==[physical(r) for r in stock["ticks"]],"complete exact observed physical solver route, not interpolated")
        require(physical(arm["terminal"])==physical(stock["terminal"]),"actual unchanged physical/score terminal")
        require(physical(arm["ready"])==physical(stock["ready"]),"actual unchanged same-world autoREADY")
        if name=="negative":require([r["audio_events"] for r in arm["ticks"]]==[r["audio_events"] for r in stock["ticks"]],"actual negative audio unchanged")
    return {"actual_source_route_matrix_passed":True,"actual_gameplay_audio_cue_exercised":True,"actual_browser_raster_or_audible_quality_accepted":False}
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--case",choices=("resisted-16","destructive-0"),required=True)
    parser.add_argument("--stock",type=Path,required=True);parser.add_argument("--positive",type=Path);parser.add_argument("--negative",type=Path)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    stock=read_case(args.stock,args.case)
    if args.case=="resisted-16":
        require(args.positive and args.negative,"actual three independent source arms")
        positive=read_case(args.positive,args.case,True);negative=read_case(args.negative,args.case)
        result=compare_matrix({"stock":stock,"positive":positive,"negative":negative})
    else:
        # A second independent fresh destructive source proof is mandatory.
        require(args.negative and args.positive is None,"two untouched same-source destructive route probes")
        other=read_case(args.negative,args.case)
        require(stock["before"]==other["before"] and physical(stock["launch"])==physical(other["launch"]) and [physical(r) for r in stock["ticks"]]==[physical(r) for r in other["ticks"]] and physical(stock["terminal"])==physical(other["terminal"]),"actual independent destructive source reproducibility")
        result={"actual_destructive_source_route_reproduced":True,"actual_browser_raster_or_hardware_accepted":False}
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2)+"\n")
if __name__=="__main__":main()
