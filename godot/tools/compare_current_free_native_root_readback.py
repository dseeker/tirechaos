#!/usr/bin/env python3
"""Actual unmodified native root texture and Image.get_image readback only."""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image,ImageStat
RUNTIME="dd07b04f681842775796edee46d57fba90e19275"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
ARMS=("default","960")
def read(p):return [json.loads(l) for l in p.read_text().splitlines() if l.strip()]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def close(a,b,t=.00001):return abs(a-b)<=t
def verify(folder,arm):
    obs=read(folder/"observations.jsonl");trace=read(folder/"runtime.jsonl")
    def grp(k):return [x["data"] for x in obs if x["kind"]==k]
    setup,=grp("setup"); result,=grp("result")
    assert setup["runtime_revision"]==RUNTIME and setup["engine"]==ENGINE and not setup["headless"] and setup["arm"]=="stock" and setup["layout_arm"]==arm
    assert not any(setup[k] for k in ("dry_grit","scope","dust","shared_surface","shared_shards","shared_atlas"))
    assert setup["save_before"]==result["save_after"] and result["failures"]==0 and not result["art_accepted"] and not result["actual_ui_changed_by_fixture"]
    ui,=grp("map_ui_before");place,=grp("placement")
    assert ui["panel_visible"] and not ui["busy"] and ui["marker"]==ui["spin"]==[6,0] and ui["selected_tire"]=="child_bike" and ui["source_selected_surface"]=="DIRT"
    assert ui["actual_confirm_visible"] and not ui["actual_confirm_disabled"] and ui["confirm_center_in_root"]
    assert place["public_ui_confirm_count"]==1 and place["actual_source_recordless"] and place["actual_source_same_terrain"]
    assert place["actual_pose"]["origin"][0]==6 and place["actual_pose"]["origin"][2]==0 and place["actual_ground"][0]==6 and place["actual_ground"][2]==0 and place["actual_ground_normal"][1]>=.7431448
    pe=[e for e in trace if e["event"]=="exploration_placement"];assert len(pe)==1
    e=pe[0]["data"];assert e["career_recorded"] is False and e["tire_id"]=="child_bike" and e["stage"]==0 and e["position"]==place["actual_pose"]["origin"] and close(e["ground_y"],place["actual_ground"][1]) and close(e["normal_y"],place["actual_ground_normal"][1])
    assert not any(e["event"]=="launch" for e in trace)
    frames=grp("native_layout");assert [f["phase"] for f in frames]==["map","placed"]
    assert frames[0]["actual_engine_drawn_frame"]<frames[1]["actual_engine_drawn_frame"]
    assert frames[0]["actual_ui_panel_visible"] and not frames[1]["actual_ui_panel_visible"]
    assert frames[1]["actual_tire"]==place["actual_pose"]
    expected=[1600,900] if arm=="default" else [960,540]
    metrics=[]
    qualities=[]
    for f in frames:
        q=f["quality"]
        assert q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and q["display"]!="headless" and q["adapter"]
        assert q["window_size"]==expected and q["logical_size"]==q["content_scale_size"]==[1600,900]
        assert q["content_scale_mode"]==1 and q["content_scale_factor"]==1 and q["taa"] and q["msaa"]==1 and q["root_3d_scale"]==1 and q["physical_lights"]
        assert f["actual_draw_calls"]>0 and f["actual_primitives"]>0 and f["actual_tire_frozen"] and f["actual_player_ready"] and f["actual_source_camera"]["camera_current"]
        assert all(n>0 for n in q["texture_size"]+f["actual_image_size"])
        assert f["actual_rs_texture_valid"] and f["actual_rs_readback_equals_root"] and f["actual_rs_image_size"]==f["actual_image_size"] and f["actual_rs_image_format"]==f["actual_image_format"]
        path=folder/f["raw_png"]
        assert path.name==f"native-root-{f['phase']}.png" and sha(path)==f["actual_png_sha256"]
        with Image.open(path) as im:
            assert im.format=="PNG" and list(im.size)==f["actual_image_size"]
            im.load()
            assert max(ImageStat.Stat(im.convert("RGB")).stddev)>5
        metrics.append({"phase":f["phase"],"actual_root_window":q["window_size"],"actual_root_logical":q["logical_size"],"actual_viewport_texture_reported":q["texture_size"],"actual_unmodified_root_png":f["actual_image_size"],"actual_image_format":f["actual_image_format"],"actual_rs_direct_image":f["actual_rs_image_size"],"actual_rs_direct_matches_root":f["actual_rs_readback_equals_root"],"actual_png_sha256":f["actual_png_sha256"],"actual_readback_matches_window":f["actual_image_size"]==q["window_size"],"actual_texture_matches_image":q["texture_size"]==f["actual_image_size"],"actual_draw_calls":f["actual_draw_calls"],"actual_primitives":f["actual_primitives"]})
        qualities.append({k:q[k] for k in ("content_scale_size","content_scale_mode","content_scale_aspect","content_scale_factor","taa","msaa","root_3d_scale","screen_space_aa","physical_lights")})
    assert qualities[0]==qualities[1]
    return {"actual_readback_diagnostic":True,"actual_frames":metrics,"actual_hardware":frames[0]["quality"]["adapter"],"actual_source_layout_unchanged":True,"art_accepted":False},(qualities[0],{k:v for k,v in ui.items() if k not in ("confirm_rect","confirm_center")},place)
def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True);a=p.parse_args()
    try:
        allq={arm:verify(a.root/arm,arm) for arm in ARMS}
        assert allq["default"][1]==allq["960"][1], "actual native source UI, quality or placed tire changed"
        print(json.dumps({"actual_native_root_readback_diagnostic":True,"actual_default_full_raster":all(x["actual_readback_matches_window"] for x in allq["default"][0]["actual_frames"]),"actual_requested960_full_raster":all(x["actual_readback_matches_window"] for x in allq["960"][0]["actual_frames"]),"art_accepted":False,"arms":{arm:q[0] for arm,q in allq.items()}},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,TypeError) as e:
        print(json.dumps({"actual_native_root_readback_diagnostic":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
