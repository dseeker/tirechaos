"""Strict receipt-only correlation for two legal heavyweight Web QA transitions.

The caller separately requires actual full state, one semantic completion and
the real DOM/engine pointer mapping. This helper cannot qualify a transition.
"""
import math

def verify_transition_receipt(before, after):
    prior=before["q"]
    final=after["q"]
    packet=after.get("raw_receipt")
    assert isinstance(packet,dict) and packet.get("schema")==1, "actual raw receipt missing"
    rows=packet.get("rows")
    assert isinstance(rows,list) and 0<len(rows)<=8, "invalid bounded raw receipt"
    seqs=[e["seq"] for e in rows]
    assert all(type(v) is int and v>0 for v in seqs) and seqs==sorted(set(seqs)), "nonmonotonic raw receipt"
    assert packet["seq"]==seqs[-1], "stale raw receipt sequence"
    prev=max((e["seq"] for e in prior["input_history"]),default=0)
    actual=[e for e in rows if e["seq"]>prev]
    full=[e for e in final["input_history"] if e["seq"]>prev]
    assert len(actual)==len(full)==2, "one actual press and release required"
    assert [r["kind"] for r in actual]==["touch_press","touch_release"], "non-normal actual receipt"
    assert actual[0]["index"]==actual[1]["index"], "actual receipt identity mismatch"
    assert actual[0]["pressed"] is True and actual[1]["pressed"] is False and all(r["canceled"] is False for r in actual), "actual receipt polarity/cancel mismatch"
    assert [r["seq"] for r in actual]==[prev+1,prev+2], "unexpected extra or missing engine events"
    for r,q in zip(actual,full):
        assert {k:v for k,v in r.items() if k!="engine_monotonic_ms"}==q, "immediate receipt differs from full engine readback"
        t=r.get("engine_monotonic_ms")
        assert type(t) is int and t>=0, "missing engine monotonic time"
        assert isinstance(r["position"],list) and len(r["position"])==2 and all(isinstance(v,(int,float)) and math.isfinite(v) for v in r["position"])
    assert actual[1]["engine_monotonic_ms"]>=actual[0]["engine_monotonic_ms"], "engine receipt time reversed"
    for key in ("touch_press","touch_release","touch_cancel","touch_drag","mouse_button","key"):
        expected=prior["input_counters"][key]+int(key in ("touch_press","touch_release"))
        assert packet["counters"][key]==final["input_counters"][key]==expected, ("raw/full counter mismatch",key)
    return {"actual_raw_receipt_schema":1,"prior_full_input_seq":prev,"after_raw_seq":packet["seq"],"actual_events":actual,"actual_full_input_match":True,"actual_counter_match":True}
