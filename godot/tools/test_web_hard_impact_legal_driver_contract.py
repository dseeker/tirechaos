"""Synthetic source/provenance and pointer/launch-gate mutations only."""
import copy,json,tempfile,unittest
from pathlib import Path
from web_hard_impact_export_provenance import MATERIAL_FLAGS,digest_file,verify_export,expected_shell,expected_served_files
from run_web_hard_impact_legal_route import ENGINE_IDENTITY,ENGINE_BANNER,BROWSER_VERSION,validate_device,validate_space,expected_adapters,source_contact
from validate_web_legal_launch_route import FLAGS,ROUTE

def control(value):
    return {"state":"READY","run_id":0,"tick":0,"shots":5,"stage":0,"tire_id":"child_bike","career_mode":0,"career_active":True,"frozen":True,"score":0,"hits":0,"actual_speed":value,"actual_aim_radians":0,"power":{"rect":[.1,.8,.2,.08],"value":value,"min":2,"max":13,"step":.1,"visible":True,"editable":True},"aim":{"rect":[.4,.8,.2,.08],"value":0,"min":-180,"max":180,"step":.1,"visible":True,"editable":True},"viewport":[1600,900]}

def scenario():
    pointer={"process_frame":10,"physics_frame":80,"button":1,"double_click":False,"position_normalized":[.295,.84]}
    u={"route":ROUTE,"press":dict(pointer,pressed=True,controls=control(8)),"release":dict(pointer,pressed=False,controls=control(13)),"armed":{"process_frame":11,"physics_frame":88,"controls":control(13)},"error":""}
    space={"physical_keycode":32,"keycode":32,"process_frame":15,"physics_frame":120,"actual_armed":True}
    l={"event":"launch","run_id":1,"tick":0,"process_frame":15,"physics_frame":120,"data":{"speed":13,"aim":0,"stage":0,"shots_left":4,"career_tire_id":"child_bike"}}
    b={**l,"event":"career_launch_loadout","data":{"stage_hit_count":0,"stage_score":0}}
    en={**l,"event":"career_launch_energy","data":{"mass_kg":.36,"momentum_ns":.36*13,"translation_j":.5*.36*13**2}}
    ev={"run_id":1,"tick":545,"process_frame":84,"physics_frame":665}
    h={**ev,"kind":"career_hit","event_seq":62,"data":{"target":"B0-SITE-07","category":"BROKEN TARGET","unique_hits":1,"evidence_type":"solver_manifold","evidence_ns":.94,"speed_mps":7.65}}
    ca={**ev,"kind":"career_light_carton_impact","event_seq":68,"data":{"target":"B0-SITE-07","direct":True,"evidence_type":"solver_manifold","impact_impulse_ns":.94,"relative_speed_mps":7.65,"position":[1,2,3]}}
    au={**ev,"kind":"audio_cue","event_seq":69,"data":{"cue":"wood","position":[1,2,3],"speed":7.65}}
    legal={"actual_input":u,"actual_space":[dict(space,pressed=True),dict(space,pressed=False)],"actual_controls":{},"actual_contact":{"first_hit":h,"first_carton":ca,"first_audio":au},"engine_identity":copy.deepcopy(ENGINE_IDENTITY),"render_method":"gl_compatibility","render_driver":"synthetic","adapter_name":"synthetic","adapter_vendor":"synthetic","graphics_api":"synthetic"}
    return legal,{"events":[b,l,en]},{"actual_input":copy.deepcopy(u)},{"world_preview_active":True,"world_preview_flags":FLAGS.copy(),"audio_events":4,"stage_score":100,"career_unique_hits":2}

class Verify(unittest.TestCase):
    def test_exact_transformed_html_and_complete_hidden_manifest(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp)
            html='const WORLD_PREVIEW_EXPORT = true;\nconst previewArgs = WORLD_PREVIEW_EXPORT\n      ? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]}\n      : {};'
            for name in ("index.js","index.wasm","index.pck",".nojekyll"):(d/name).write_bytes(b"synthetic" if name!=".nojekyll" else b"")
            (d/"index.html").write_text(html)
            (d/"build-manifest.json").write_text(json.dumps({p.name:digest_file(p) for p in d.iterdir()}))
            export=verify_export(d)
            for name,flags in MATERIAL_FLAGS.items():
                shell=expected_shell(d,flags)
                self.assertEqual(shell.count(b"--v04-world-preview"),1)
                self.assertEqual(shell.count(b"--web-material-contact-review"),2)
                self.assertEqual(set(expected_served_files(export,shell)),set(p.name for p in d.iterdir()))
            with self.assertRaises(ValueError):expected_shell(d,["--unknown"])
            (d/".nojekyll").write_text("different")
            with self.assertRaises(ValueError):verify_export(d)
    def test_real_space_and_source_physical_launch_energy(self):
        legal,capture,armed,status=scenario()
        launch=validate_space(legal,capture,armed)
        self.assertEqual(source_contact(status,legal,launch,armed)["first_hit"]["data"]["target"],"B0-SITE-07")
        q=copy.deepcopy(legal);q["actual_space"].append(q["actual_space"][0])
        with self.assertRaises(ValueError):validate_space(q,capture,armed)
        q=copy.deepcopy(legal);q["actual_space"][0]["physics_frame"]-=1
        with self.assertRaises(ValueError):validate_space(q,capture,armed)
        q=copy.deepcopy(capture);q["events"][2]["data"]["momentum_ns"]=1
        with self.assertRaises(ValueError):validate_space(legal,q,armed)
        q=copy.deepcopy(legal);q["actual_contact"]["first_hit"]["tick"]=528
        with self.assertRaises(ValueError):source_contact(status,q,launch,armed)
    def test_independent_structured_engine_and_browser_gl(self):
        legal,*_=scenario()
        device={"browser_version":BROWSER_VERSION,"webgl2_context":True,"renderer":"synthetic SwiftShader","gl_version":"WebGL 2.0 synthetic","glsl_version":"WebGL GLSL ES 3.00 synthetic"}
        logs=[ENGINE_BANNER,"log: WebGL 2.0 Compatibility synthetic"]
        validate_device(device,logs,legal)
        q=copy.deepcopy(legal);q["engine_identity"]["hash"]="wrong"
        with self.assertRaises(ValueError):validate_device(device,logs,q)
        d=copy.deepcopy(device);d["webgl2_context"]=False
        with self.assertRaises(ValueError):validate_device(d,logs,legal)
        with self.assertRaises(ValueError):validate_device(device,logs+logs,legal)
    def test_scoped_adapter_is_not_global(self):
        self.assertTrue(expected_adapters("scope")["hard_impact_atlas"])
        self.assertFalse(expected_adapters("scope")["shared_impact_atlas"])
        self.assertFalse(expected_adapters("scope")["surface_fx_textured"])
        self.assertEqual(expected_adapters("negative"),expected_adapters("stock"))
if __name__=="__main__":unittest.main()
