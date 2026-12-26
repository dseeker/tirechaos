#!/usr/bin/env python3
"""Check next-gen hit/score/auto-return event causality; no score-only unlock."""
import argparse, collections, json, math
from pathlib import Path
GOALS=[1100,1750,2500,3000,3400,4000]
HITS=[3,4,5,6,7,8]
VALID={"RUN COMPLETE"}
def read(path):
    return [json.loads(l) for l in Path(path).read_text().splitlines() if l.strip()]
def validate(path, require_challenge=False):
    es=read(path)
    physical=collections.defaultdict(set)
    for e in es:
        k,d,t=e["event"],e["data"],e["trial"]
        if k=="score":
            physical[t].add(("BROKEN TARGET",d["target"]))
            physical[t].add(("CHAIN TARGET",d["target"]))
        elif k=="career_target_resisted":
            physical[t].add(("RESISTED TARGET",d["target"]))
        elif k=="career_moving_prop_impact" and d.get("first_scored_hit"):
            assert d["impulse_ns"]>0 and d["evidence_type"] in {"solver_manifold","solver_body_delta"},d
            physical[t].add(("DISPLACED TARGET",d["target"]))
            physical[t].add(("BROKEN TARGET",d["target"]))
        elif k=="contact":
            physical[t].add(("RIGID SCENERY","rigid:"+d["body"]))
        elif k=="wildlife_aerial_contact":
            physical[t].add(("AERIAL TARGET",d["target"]))
    stage=None
    unique=set()
    score=0
    rewards=set()
    speed_points=0
    rest_points=0
    once_styles=set()
    scored_targets=set()
    pending={}
    finished={}
    counts=collections.Counter()
    clears=[]
    light_breaks=0
    max_hits=0
    for e in es:
        k,d,t=e["event"],e["data"],e["trial"]
        counts[k]+=1
        if k=="stage_loaded":
            stage=d["biome"]
            score=0;unique=set();rewards=set();speed_points=0;rest_points=0;once_styles=set();scored_targets=set()
        elif k=="career_hit":
            id=d["target"]
            assert stage is not None and id not in unique,d
            assert d["category"] in {"BROKEN TARGET","CHAIN TARGET","RESISTED TARGET","DISPLACED TARGET","RIGID SCENERY","AERIAL TARGET"},d
            assert (d["category"],id) in physical[t],("no actual collision evidence",d)
            assert d["speed_mps"]>=1.2 and d["evidence_ns"]>0,d
            unique.add(id);max_hits=max(max_hits,len(unique))
            if d["category"] in {"RESISTED TARGET","RIGID SCENERY"}:scored_targets.add(id)
            assert d["unique_hits"]==len(unique) and d["hit_goal"]==HITS[stage],d
        elif k=="career_challenge_reward":
            name=d["reward"]
            assert d["points"]>0 and d["stage_hits"]==len(unique),d
            if name=="SPEED PB":
                speed_points+=d["points"]; assert speed_points<=150,d
            else:
                assert name not in rewards,d
                rewards.add(name)
                if name=="TEN HITS":
                    assert len(unique)>=10 and d["points"]==300,d
        elif k in {"score","style_bonus"}:
            if k=="score":
                assert d["target"] in unique and d["target"] not in scored_targets,d
                scored_targets.add(d["target"])
            elif d["kind"]=="VALLEY MILESTONE":
                assert d["kind"] not in once_styles,d
                once_styles.add(d["kind"])
            score+=d["points"]
            assert d["score"]==score,(k,d,score)
        elif k=="run_complete":
            if d["reason"] not in VALID: assert d["bonus"]==0,d
            motion=d["final_motion"]
            assert motion["distance_bonus_policy"]=="stage_rested_pb",d
            assert motion["distance_pb_before_points"]==rest_points,d
            expected=max(rest_points,int(motion["score_distance_m"]*2)) if d["reason"] in VALID else rest_points
            assert motion["distance_pb_after_points"]==expected and d["bonus"]==expected-rest_points,d
            rest_points=expected
            score+=d["bonus"]
            assert d["stage_score"]==score,(d,score)
            finished[t]=d
        elif k=="career_attempt_result":
            assert t in finished and stage==d["attempt"]["stage"],d
            mode=d["attempt"]["mode"]
            expected=mode!=3 and score>=GOALS[stage] and len(unique)>=HITS[stage] and finished[t]["reason"] in VALID
            assert d["recorded"]==(mode in (0,1)),d
            assert d["score"]==score and d["hits"]==len(unique) and d["hit_goal"]==HITS[stage],d
            assert d["challenge_metrics"]["hit_count"]==len(unique),d
            assert set(d["challenge_metrics"]["hit_ids"])==unique,d
            assert d["passed"]==expected and (d["stars"]>0)==expected,d
            if expected:clears.append({"stage":stage,"score":score,"hits":len(unique),"reason":finished[t]["reason"],"stars":d["stars"]})
        elif k=="career_auto_countdown":
            assert d["duration_real_s"]==3 and d["score"]==score and d["hits"]==len(unique),d
            pending[t]=d
        elif k=="career_auto_cancel":
            assert t in pending and d["score"]==score and d["hits"]==len(unique),d
            del pending[t]
        elif k=="career_auto_return":
            assert t in pending and math.isclose(d["delay_real_s"],3,abs_tol=.001),d
            assert d["score"]==score and d["hits"]==len(unique),d
            del pending[t]
        elif k=="career_volley_refill":
            assert d["volley"]>=2 and d["shots"]==5 and d["score"]==score and d["hits"]==len(unique),d
        elif k=="career_target_fracture_no_score":
            assert d["physical_fracture"] and d["points"]==0 and d["score"]==score,d
            if d["prior_hit"]: assert d["target"] in unique,d
        elif k=="career_finite_prop_impact":
            if d["fragment_mass_kg"]<=.181 and d["captured_payload_kg"]==0:
                light_breaks+=1
                assert d["post_translation_j"]<=d["original_translation_j"]+.1 and d["momentum_error_ns"]<.1,d
        elif k=="career_light_carton_impact":
            light_breaks+=1
            assert d["evidence_type"] in {"solver_manifold","solver_body_delta"},d
            assert d["target"] in unique and d["relative_speed_mps"]>=1.2 and d["impact_impulse_ns"]>0,d
            assert math.isclose(d["body_mass_kg"],d["fragment_mass_kg"],abs_tol=.00001),d
            assert d["fragment_momentum_error_ns"]<.0001,d
            assert math.isclose(d["fragment_release_energy_j"],d["body_post_energy_j"],abs_tol=.001),d
        elif k=="impact_spectacle":
            assert d["visual_only"] and d["energy_j"]>=0 and d["impulse_ns"]>=0,d
            caps=(25,32,12) if d["low_cost"] else (80,90,28)
            assert 0<d["dust"]<=caps[0] and 0<d["chips"]<=caps[1] and 0<d["streaks"]<=caps[2],d
    assert counts["career_hit"]>0 and clears
    if require_challenge:
        assert max_hits>=10 and counts["career_auto_return"]>=3 and counts["career_auto_cancel"]>=1 and counts["career_volley_refill"]>=1
        assert any(e["event"]=="career_challenge_reward" and e["data"]["reward"]=="TEN HITS" for e in es)
        assert any(e["event"]=="run_complete" and e["data"]["reason"]=="OUT OF MAP" for e in es)
    return {"events":len(es),"hits":counts["career_hit"],"maximum_stage_hits":max_hits,"light_mass_breaks":light_breaks,"qualified_clears":clears,"auto_returns":counts["career_auto_return"],"auto_cancels":counts["career_auto_cancel"],"volley_refills":counts["career_volley_refill"],"challenge_rewards":counts["career_challenge_reward"]}
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("trace")
    p.add_argument("--challenge",action="store_true")
    args=p.parse_args()
    print(json.dumps(validate(args.trace,args.challenge),indent=2))
