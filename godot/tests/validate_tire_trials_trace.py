"""Audit genuine trial traces emitted by Godot. No score injection."""
import json, math, sys
from pathlib import Path

def ring(d):
    return next((score for r, score in [(0.43,100),(.95,50),(1.65,20),(2.4,10)] if d<=r),0)

for filename in sys.argv[1:]:
    rows = [json.loads(line) for line in Path(filename).read_text().splitlines()]
    assert rows[0]['event'] == 'session_start' and rows[-1]['event']=='session_end'
    assert all(r['seq']==i for i,r in enumerate(rows,1))
    score=0
    rack_pins={}
    contacts=launches=results=strikes=spares=hundreds=0
    pending=[]
    for row in rows:
        event,d=row["event"],row["data"]
        if event=="trial_mode":
            score=0
            rack_pins={}
            pending=[]
        elif event=="launch":
            pending=[]
            launches+=1
            assert -12<=d["aim"]<=12 and 3<=d["power"]<=14
        elif event=="sample":
            assert all(math.isfinite(x) for x in d["position"]+d["velocity"])
            assert d["time"]>=0
        elif event=="rigid_contact":
            contacts+=1
            assert d["relative_speed"]>=0
        elif event=="pin_down":
            pin=(d["rack"],d["pin"])
            assert pin not in rack_pins
            rack_pins[pin]=True
            pending.append(pin)
        elif event=="bowling_result":
            results+=1
            new=d["pins"]
            assert new==len(pending)
            assert d["total"]==sum(p[0]==d["rack"] for p in rack_pins)
            assert 0<=new<=d["total"]<=10
            assert d["strike"] == (d["throw"]==1 and d["total"]==10)
            assert d["spare"] == (d["throw"]==2 and d["total"]==10)
            added=new*10+200*d["strike"]+100*d["spare"]
            assert d["points"]==added
            score+=added
            assert score==d["score"]
            strikes+=d["strike"]
            spares+=d["spare"]
            pending=[]
        elif event=="curling_result":
            results+=1
            assert len(d["positions"])==d["stones"]
            totals=[0,0]
            seen=set()
            for s in d["positions"]:
                assert s["stone"] not in seen
                seen.add(s["stone"])
                x,y,z=s["position"]
                assert all(map(math.isfinite,[x,y,z]))
                if s["in_play"]: totals[s["owner"]]+=ring(math.hypot(x-8,z))
            assert d["scores"]==totals
            assert d["points"]==(ring(d["distance"]) if d["in_play"] else 0)
            hundreds+=d["points"]==100
    assert launches==results
    assert contacts>0
    print(json.dumps({"file":filename,"records":len(rows),"launches":launches,"physical_contacts":contacts,"results":results,"strikes":strikes,"spares":spares,"hundred_point_stones":hundreds}))
    print("All sequence, physical state, unique pins and score invariants passed.")
