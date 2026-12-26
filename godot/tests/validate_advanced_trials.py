"""Validate measured advanced Trial score and contact records, not mock state."""
import json, math, sys
from pathlib import Path

for path in map(Path,sys.argv[1:]):
    rows=[json.loads(line) for line in path.read_text().splitlines()]
    assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end",path
    assert all(r["seq"]==i for i,r in enumerate(rows,1)),path
    mode=""
    score=launches=results=0
    combos=0
    placed=[]
    gate_count=0
    direct=set()
    contact=set()
    cascades={}
    cascade_score=0
    par_sum=0
    strokes_before=0
    total_time=0.0
    successes=0
    last_stage=None
    for row in rows:
        event,d=row["event"],row["data"]
        if event=="advanced_trial":
            mode=d["mode"]
            score=combos=par_sum=strokes_before=0
            total_time=0.0
        elif event=="stage_ready":
            last_stage=d
        elif event=="advanced_launch":
            launches+=1
            gate_count=0
            direct=set()
            contact=set()
            cascades={}
            cascade_score=0
            assert d["mode"]==mode
            # Golf must recover from any actual lie, including beside or
            # behind its green. Other forward precision trials keep +/-35.
            aim_limit=180.0 if mode=="TIRE GOLF" else 35.0
            assert -aim_limit<=d["aim"]<=aim_limit and 2.0<=d["power"]<=14.0
            assert all(map(math.isfinite,d["position"]+d["velocity"]))
            vx,_,vz=d["velocity"]
            assert math.hypot(vx,vz)>0
            measured_heading=math.degrees(math.atan2(vz,vx))
            assert abs((measured_heading-d["aim"]+180.0)%360.0-180.0)<0.01
        elif event=="advanced_sample":
            assert all(map(math.isfinite,d["position"]+d["velocity"]))
            assert d["time"]>=0
            if "dummy_offset" in d:
                assert d["dummy_offset"]<3.0 and d["axle_rate"]>=0 and d["radians"]>=0
        elif event=="derby_dummy":
            assert d["bodies"]==7 and d["joints"]==7
        elif event=="artist_direct":
            direct.add(d["object"])
            assert d["speed"]>=0
        elif event=="artist_rigid_link":
            contact.add(tuple(sorted((d["a"],d["b"]))))
        elif event=="artist_cascade":
            obj,dep,parent=d["object"],d["depth"],d["parent"]
            assert obj not in cascades
            if dep==1:
                assert obj in direct and parent=="TIRE"
            else:
                assert parent in cascades and cascades[parent]+1==dep
                assert tuple(sorted((obj,parent))) in contact
            gain=20+10*min(dep-1,9)
            assert d["points"]==gain
            cascade_score+=gain
            assert d["total"]==cascade_score
            cascades[obj]=dep
        elif event=="speed_checkpoint":
            gate_count+=1
            assert d["checkpoint"]==gate_count
            cp=last_stage["checkpoints"][gate_count-1]
            x,y,z=d["position"]
            widths=last_stage.get("checkpoint_half_widths",[])
            half_width=widths[gate_count-1] if widths else last_stage["course_width"]*0.44
            assert abs(x-cp[0])<0.03 and abs(z-cp[2])<=half_width+0.001
            assert d["time"]>0
        elif event=="advanced_result":
            results+=1
            successes+=bool(d["success"])
            if mode=="DIZZY DERBY":
                assert d["spins"]==int(d["radians"]/(2*math.pi))
                assert d["passenger_bodies"]==7 and d["joints"]==7
                pts=d["spins"]*100+(100 if d["success"] and not d["safety_stop"] else 0)
                if d["safety_stop"]: assert not d["success"] and d["dizzy"]>=75
            elif mode=="RING TOSS EXTREME":
                tx,_,tz=d["tire_position"]; px,_,pz=d["pole_position"]
                assert math.isclose(d["distance"],math.hypot(tx-px,tz-pz),abs_tol=1e-5)
                if d["landed"]:
                    assert d["distance"]<=d["target_radius"] and d["flatness"]>0.88
                    combos+=1
                else:
                    combos=0
                assert d["combo"]==combos
                pts=100*combos
            elif mode=="TIRE GOLF":
                assert d["total_strokes"]>=strokes_before+1
                strokes_before=d["total_strokes"]
                if d["reached"]:
                    par_sum+=d["par"]
                    tx,_,tz=d["tire_position"]; gx,_,gz=d["goal"]
                    assert math.hypot(tx-gx,tz-gz)<=d["goal_radius"]+0.001
                    pts=max(10,100+25*(d["par"]-d["strokes"]))
                else:
                    pts=0
                assert d["total_par"]==par_sum
            elif mode=="AVALANCHE ARTIST":
                assert d["objects"]==len(cascades) and d["direct"]==len(direct)
                assert d["chain_depth"]==max(cascades.values(),default=0)
                assert d["one_tire"] is True
                pts=cascade_score
            elif mode=="SPEED DEMON":
                assert d["checkpoints"]==gate_count and d["time"]>0
                if d["finished"]:
                    assert d["required"]==gate_count
                    total_time+=d["time"]
                    pts=gate_count*100+max(0,200-int(d["time"]/max(d["time_target_s"],1.0)*100)) if d.get("course_revision",1)>=2 else gate_count*100+max(0,200-int(d["time"]*10))
                else: pts=0
                assert math.isclose(total_time,d["total_time"],abs_tol=1e-5)
            else: raise AssertionError(mode)
            assert d["points"]==pts,(mode,d,pts)
            score+=pts
            assert d["score"]==score,(mode,d,score)
    assert launches==results>0,(path,launches,results)
    print(json.dumps({"mode":mode,"records":len(rows),"launches":launches,"results":results,"successful_runs":successes,"score":score}))
    print("All recorded launch, physical contact, score and sequence invariants passed.")
