"""Strict observed actual Settings vertical scroll and no-mutation witness (QA only)."""
import math
KEY="settings/touch_settings_scroll"
def measured_scrollbar(x):
    r=x["q"]["controls"][KEY];bar=r["actual_vertical_scrollbar"]
    assert r["class"]=="ScrollContainer" and r["visible"] and r["enabled"] and r["fully_visible"]
    maximum,page,value,capacity=(bar[k] for k in ("maximum","page","value","capacity"))
    assert all(type(v) in (float,int) and math.isfinite(v) for v in (maximum,page,value,capacity))
    assert maximum>=0 and page>=0 and capacity>=0 and abs(capacity-max(0,maximum-page))<=1e-5
    assert -.5<=value<=capacity+.5 and abs(value-r["scroll"][1])<=1.5
    assert bar["mode"]!=0,("disabled vertical scrollbar",bar) # Godot SCROLL_MODE_DISABLED=0
    return {"maximum":maximum,"page":page,"value":value,"capacity":capacity,"visible":bar["visible"],"scroll":r["scroll"],"mode":bar["mode"]}
def verify_scroll_arbitration(before,after):
    a=measured_scrollbar(before);b=measured_scrollbar(after)
    assert a["capacity"]>.1 and b["capacity"]>.1 and b["value"]>a["value"] and b["scroll"][1]>a["scroll"][1]
    aa=before["q"]["state"];bb=after["q"]["state"]
    assert aa["scene_instance_id"]==bb["scene_instance_id"] and aa["settings_values"]==bb["settings_values"] and aa["settings_file_sha256"]==bb["settings_file_sha256"] and aa["career_save_sha256"]==bb["career_save_sha256"]
    assert aa["actual_render_scale_3d"]==bb["actual_render_scale_3d"]==1.0 and aa["settings_values"]["quality"]==bb["settings_values"]["quality"]==2
    assert before["viewport"]["inner"]==after["viewport"]["inner"] and before["canvas"]["backing"]==after["canvas"]["backing"]
    d=bb["touch_adapter"]["scroll_drag_events"]-aa["touch_adapter"]["scroll_drag_events"]
    distance=bb["touch_adapter"]["scroll_distance_logical"]-aa["touch_adapter"]["scroll_distance_logical"]
    assert d>0 and distance>0 and bb["touch_adapter"]["active_finger"]==-1
    return {"actual_before":a,"actual_after":b,"actual_scroll_drag_events_delta":d,"actual_scroll_distance_delta":distance,"actual_viewport_css":after["viewport"]["inner"],"actual_backing":after["canvas"]["backing"],"actual_settings_and_save_unchanged":True}
