"""Strict real Avalanche reset lifecycle readback validation (QA only)."""
import re

def _actual_career_save(s):
    # The scene-independent QA readback explicitly observed real file presence
    # and hash. Missing/invalid values are RED, not assumed absent.
    assert "career_save_file_exists" in s and "career_save_sha256" in s,"missing actual career save file witness"
    present=s["career_save_file_exists"];digest=s["career_save_sha256"]
    assert type(present) is bool and type(digest) is str,"invalid actual career save witness types"
    assert (present is False and digest=="") or (present is True and re.fullmatch(r"[a-f0-9]{64}",digest)),"invalid actual career save presence/hash pair"
    return {"actual_career_save_file_exists":present,"actual_career_save_sha256":digest}

def _same_layout(before,after):
    a=before["q"]["state"];b=after["q"]["state"]
    assert a["scene"]==b["scene"]=="res://scenes/avalanche.tscn" and a["scene_instance_id"]==b["scene_instance_id"]
    assert a["layout"]==b["layout"] and a["layout"]>0 and a["budget_used"]==b["budget_used"] and a["tire_count"]==b["tire_count"]
    digest=a["actual_avalanche_layout_sha256"]
    assert re.fullmatch(r"[a-f0-9]{64}",digest) and b["actual_avalanche_layout_sha256"]==digest
    career=_actual_career_save(a)
    assert career==_actual_career_save(b),"actual career file presence or hash changed"
    assert b["physics_tick"]>=a["physics_tick"] and b["frame"]>=a["frame"]
    return a,b,career

def verify_planning_return(before,after):
    a,b,career=_same_layout(before,after)
    # Exact current reset_planning clears physical active pool, not the
    # historical released count. New begin() owns the zero reset.
    assert a["phase"] in ("COUNTDOWN","RELEASE","PREVIEW","RESULTS") and b["phase"]=="PLANNING"
    assert b["active"]==0 and b["attempts"]==a["attempts"]
    assert type(a["released"]) is int and type(b["released"]) is int and b["released"]>=a["released"]>=0
    return {**career,"actual_planning_return":True,"before_released":a["released"],"actual_retained_released":b["released"],"actual_active_after":b["active"],"actual_attempts":b["attempts"],"actual_layout_sha256":b["actual_avalanche_layout_sha256"]}

def verify_fresh_countdown(before,after):
    a,b,career=_same_layout(before,after)
    assert a["phase"]=="PLANNING" and a["active"]==0 and b["phase"]=="COUNTDOWN"
    assert b["attempts"]==a["attempts"]+1 and b["released"]==b["active"]==0
    assert b["hits"]==b["score_base"]==b["score_final"]==0 and b["elapsed"]==0
    assert b["last_record_saved"] is False and b["preview_mode"] is False
    return {**career,"actual_fresh_countdown":True,"before_attempts":a["attempts"],"actual_attempts":b["attempts"],"actual_released":b["released"],"actual_active":b["active"],"actual_score_base":b["score_base"],"actual_score_final":b["score_final"],"actual_hits":b["hits"],"actual_layout_sha256":b["actual_avalanche_layout_sha256"]}
