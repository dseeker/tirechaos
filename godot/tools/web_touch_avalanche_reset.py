"""Strict real Avalanche reset lifecycle readback validation (QA only)."""
import re

def _same_layout(before,after):
    a=before["q"]["state"];b=after["q"]["state"]
    assert a["scene"]==b["scene"]=="res://scenes/avalanche.tscn" and a["scene_instance_id"]==b["scene_instance_id"]
    assert a["layout"]==b["layout"] and a["layout"]>0 and a["budget_used"]==b["budget_used"] and a["tire_count"]==b["tire_count"]
    digest=a["actual_avalanche_layout_sha256"]
    assert re.fullmatch(r"[a-f0-9]{64}",digest) and b["actual_avalanche_layout_sha256"]==digest
    assert before["w"]["actual_career_file_sha256"]==after["w"]["actual_career_file_sha256"]
    assert b["physics_tick"]>=a["physics_tick"] and b["frame"]>=a["frame"]
    return a,b

def verify_planning_return(before,after):
    a,b=_same_layout(before,after)
    # Exact current reset_planning clears physical active pool, not the
    # historical released count. New begin() owns the zero reset.
    assert a["phase"] in ("COUNTDOWN","RELEASE","PREVIEW","RESULTS") and b["phase"]=="PLANNING"
    assert b["active"]==0 and b["attempts"]==a["attempts"]
    assert type(a["released"]) is int and type(b["released"]) is int and b["released"]>=a["released"]>=0
    return {"actual_planning_return":True,"before_released":a["released"],"actual_retained_released":b["released"],"actual_active_after":b["active"],"actual_attempts":b["attempts"],"actual_layout_sha256":b["actual_avalanche_layout_sha256"]}

def verify_fresh_countdown(before,after):
    a,b=_same_layout(before,after)
    assert a["phase"]=="PLANNING" and a["active"]==0 and b["phase"]=="COUNTDOWN"
    assert b["attempts"]==a["attempts"]+1 and b["released"]==b["active"]==0
    assert b["hits"]==b["score_base"]==b["score_final"]==0 and b["elapsed"]==0
    assert b["last_record_saved"] is False and b["preview_mode"] is False
    return {"actual_fresh_countdown":True,"before_attempts":a["attempts"],"actual_attempts":b["attempts"],"actual_released":b["released"],"actual_active":b["active"],"actual_score_base":b["score_base"],"actual_score_final":b["score_final"],"actual_hits":b["hits"],"actual_layout_sha256":b["actual_avalanche_layout_sha256"]}
