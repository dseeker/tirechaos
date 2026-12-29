"""Synthetic validator mutations only, never actual UI or route evidence."""
import copy,unittest
from test_validate_web_temporal_review import aligned_fixture
from validate_web_legal_launch_route import ROUTE,FLAGS,validate_ui_input,validate_contact
from validate_web_temporal_review import validate_capture

def source(value=8):
    return {"state":"READY","run_id":0,"tick":0,"shots":5,"stage":0,"tire_id":"child_bike","career_mode":0,"career_active":True,"frozen":True,"score":0,"hits":0,"actual_speed":value,"actual_aim_radians":0,"power":{"rect":[.1,.8,.2,.08],"value":value,"min":2,"max":13,"step":.1,"visible":True,"editable":True},"aim":{"rect":[.4,.8,.2,.08],"value":0,"min":-180,"max":180,"step":.1,"visible":True,"editable":True},"viewport":[1600,900]}

def fixture():
    p=aligned_fixture();p["alignment"]["launch"]["after"]["velocity"]=[13,0,0]
    pointer={"process_frame":1,"physics_frame":0,"button":1,"double_click":False,"position_normalized":[.295,.84]}
    p["legal_ui_route"]={"route":ROUTE,"press":dict(pointer,pressed=True,controls=source()),"release":dict(pointer,pressed=False,controls=source(13)),"armed":{"process_frame":2,"physics_frame":0,"controls":source(13)},"error":""}
    return p

def terminal(p):
    launch=p["alignment"]["launch"];e={"run_id":1,"process_frame":launch["process_frame"]+69,"physics_frame":launch["physics_frame"]+545,"tick":545}
    hit=dict(e,kind="career_hit",event_seq=62,data={"target":"B0-SITE-07","category":"BROKEN TARGET","unique_hits":1,"evidence_type":"solver_manifold","evidence_ns":.942,"speed_mps":7.65})
    carton=dict(e,kind="career_light_carton_impact",event_seq=68,data={"target":"B0-SITE-07","evidence_type":"solver_manifold","direct":True,"impact_impulse_ns":.942,"relative_speed_mps":7.65,"position":[1,2,3]})
    audio=dict(e,kind="audio_cue",event_seq=69,data={"cue":"wood","position":[1,2,3],"speed":7.65})
    return {"world_preview_active":True,"world_preview_flags":FLAGS.copy(),"audio_events":4,"career_unique_hits":2,"stage_score":1039,"qa_legal_launch_route":{"controls":{},"input":copy.deepcopy(p["legal_ui_route"]),"contact":{"first_hit":hit,"first_carton":carton,"first_audio":audio}}}

class Verify(unittest.TestCase):
    def test_existing_strict_alignment_and_explicit_ui(self):
        p=fixture()
        w=validate_capture(p,"images",.8,require_aligned=True,expected_ui_route=ROUTE)
        self.assertEqual(len(w["rows"]),120)
        self.assertEqual(w["legal_ui_route"],p["legal_ui_route"])
        with self.assertRaises(ValueError):validate_capture(p,"images",.8,require_aligned=True)
        p["rows"][61]["tick"]=57
        with self.assertRaises(ValueError):validate_capture(p,"images",.8,require_aligned=True,expected_ui_route=ROUTE)
    def test_actual_measured_single_pointer_not_state_setter(self):
        p=fixture()
        u=p["legal_ui_route"]
        self.assertEqual(validate_ui_input(u,p["alignment"],p["rows"][0]),u)
        for key,value in (("button",2),("position_normalized",[.15,.84]),("pressed",False),("double_click",True),("process_frame",99)):
            q=copy.deepcopy(u);q["press"][key]=value
            with self.assertRaises(ValueError):validate_ui_input(q,p["alignment"],p["rows"][0])
        for key,value in (("value",12.99),("max",14),("editable",False),("visible",False),("rect",[.9,.8,.3,.1])):
            q=copy.deepcopy(u);q["armed"]["controls"]["power"][key]=value
            with self.assertRaises(ValueError):validate_ui_input(q,p["alignment"],p["rows"][0])
        q=copy.deepcopy(u);q["armed"]["controls"]["aim"]["value"]=1
        with self.assertRaises(ValueError):validate_ui_input(q,p["alignment"],p["rows"][0])
        q=copy.deepcopy(u);q["armed"]["controls"]["run_id"]=1
        with self.assertRaises(ValueError):validate_ui_input(q,p["alignment"],p["rows"][0])
        p["alignment"]["launch"]["after"]["velocity"]=[8,0,0]
        with self.assertRaises(ValueError):validate_ui_input(u,p["alignment"],p["rows"][0])
    def test_actual_source_contact_must_be_first_direct_hit_and_same_frame_sound(self):
        p=fixture();t=terminal(p)
        c=validate_contact(t,p["alignment"],p["legal_ui_route"])
        self.assertEqual(c["first_hit"]["data"]["target"],"B0-SITE-07")
        for key,field,value in (("first_hit","tick",528),("first_hit","physics_frame",p["alignment"]["launch"]["physics_frame"]+528),("first_carton","process_frame",9999),("first_audio","event_seq",76),("first_audio","tick",999)):
            bad=copy.deepcopy(t);bad["qa_legal_launch_route"]["contact"][key][field]=value
            with self.assertRaises(ValueError):validate_contact(bad,p["alignment"],p["legal_ui_route"])
        for key,field,value in (("first_hit","target","other"),("first_hit","category","RESISTED TARGET"),("first_hit","unique_hits",2),("first_carton","direct",False),("first_carton","impact_impulse_ns",0),("first_audio","cue","stone"),("first_audio","position",[0,0,0])):
            bad=copy.deepcopy(t);bad["qa_legal_launch_route"]["contact"][key]["data"][field]=value
            with self.assertRaises(ValueError):validate_contact(bad,p["alignment"],p["legal_ui_route"])
        bad=copy.deepcopy(t);bad["audio_events"]=0
        with self.assertRaises(ValueError):validate_contact(bad,p["alignment"],p["legal_ui_route"])
if __name__=="__main__":unittest.main()
