"""Synthetic gate unit tests only; actual callback route still unobserved."""
import copy,unittest
from validate_web_temporal_clock_witness import validate_clock

def fixture():
    launch={"physics_frame":100,"process_frame":10}
    def row(tick,process):
        return {"tick":tick,"physics_frame":100+tick,"process_frame":process,"actual_callback_delta":1/120,"engine_time_scale":1.0,
                "engine_process_delta":1/60,"engine_physics_delta":1/120,"cine_active":tick>=546,"cine_elapsed":(tick-546)/120 if tick>=546 else 0,
                "cine_factor":.3 if tick>=546 else 1.,"cine_clock_usec":int(tick*8333),"cine_trigger":"B0-SITE-07" if tick>=546 else "",
                "scene_time":tick/120,"position":[float(tick),1.,0.],"velocity":[13.,0.,0.],"score":320 if tick>=546 else 0,"hits":int(tick>=546)}
    contact={}
    for name,kind in (("first_hit","career_hit"),("first_carton","career_light_carton_impact"),("first_audio","audio_cue")):
        contact[name]={"kind":kind,"run_id":1,"tick":546,"physics_frame":646,"process_frame":79,"event_seq":len(contact)+1,"data":{"actual":kind}}
    payload={"actual_read_only":True,"solver_bound":900,"process_bound":900,"callback_process_priority":1000,"callback_physics_priority":1000,"terminal_seen":False,
             "solver_rows":[row(i,10+i//8) for i in range(1,901)],"process_rows":[row(i,10+i//8) for i in range(8,897,8)],
             "events":[dict(c,engine_time_scale=1.) for c in contact.values()]}
    return payload,launch,contact

class Gate(unittest.TestCase):
    def test_exact_bounded_source_and_event(self):
        p,l,c=fixture(); result=validate_clock(p,l,c)
        self.assertEqual(result["solver_rows"],900);self.assertEqual(result["first_hit_tick"],546);self.assertTrue(result["diagnostic_only"])
    def test_missing_reordered_or_nonfinite(self):
        p,l,c=fixture()
        for f in (lambda x:x["solver_rows"].pop(539),lambda x:x["solver_rows"].reverse(),
                  lambda x:x["solver_rows"][545].update(actual_callback_delta=float("nan")),lambda x:x["solver_rows"][545].update(engine_time_scale=0)):
            q=copy.deepcopy(p);f(q)
            with self.assertRaises(ValueError):validate_clock(q,l,c)
    def test_event_and_solver_identity(self):
        p,l,c=fixture()
        for f in (lambda x:x["events"][0].update(tick=547),lambda x:x["events"].pop(),lambda x:x["solver_rows"][545].update(physics_frame=647),lambda x:x.update(actual_read_only=False)):
            q=copy.deepcopy(p);f(q)
            with self.assertRaises(ValueError):validate_clock(q,l,c)

if __name__=="__main__":unittest.main()
