#!/usr/bin/env python3
"""Pure comparison unit tests only; never simulate or claim a gameplay route."""
import ast,re,unittest
from collections import Counter
from pathlib import Path
class ComparisonTests(unittest.TestCase):
    def setUp(self):
        names={'reportdiff','equivalent','normalized_event','gameplay_events','events_equal','rendered_rows','direct_targets','fragment_rows'}
        tree=ast.parse((Path(__file__).with_name('verify_irish_dingle_c_short_full_overlap.py')).read_text())
        self.n={'re':re,'diff':Counter(),'alias':Counter(),'examples':[],'GEN':re.compile(r'^@StaticBody3D@\d+$'),'profile':{'full_headless':{'direct_source_events':['career_moving_prop_impact']}},'full':{'rig_ticks':1200}}
        exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in names],type_ignores=[]),'comparison-only','exec'),self.n)
        self.eq=self.n['equivalent']
    def test_exact_pose_and_score(self):
        self.assertTrue(self.eq({'position':[1,2,3],'score':9},{'position':[1,2,3],'score':9}))
    def test_physical_position_change_red(self):
        self.assertFalse(self.eq({'position':[1,2,3],'score':9},{'position':[1,2,4],'score':9}))
        self.assertFalse(self.eq({'speed':1.0},{'speed':1.0000000001}))
    def test_only_generated_ground_alias(self):
        r={'collider_name':'@StaticBody3D@123','collider_class':'StaticBody3D','classified_ground':True,'actual_hit_position':[1,2,3],'actual_hit_normal':[0,1,0]}
        s=dict(r,collider_name='@StaticBody3D@125')
        self.assertTrue(self.eq(r,s))
        self.assertFalse(self.eq(r,dict(s,actual_hit_position=[1,2,4])))
        self.assertFalse(self.eq(r,dict(s,actual_hit_normal=[1,0,0])))
        self.assertFalse(self.eq(r,dict(s,classified_ground=False)))
        self.assertFalse(self.eq(r,dict(s,collider_class='RigidBody3D')))
    def test_target_identity_not_aliased(self):
        self.assertFalse(self.eq({'target':'B0-DINGLE-PROP-01'},{'target':'B0-DINGLE-PROP-02'}))
    def test_ground_contact_name_only(self):
        a={'body':'@StaticBody3D@123','position':[1,2,3]}
        b={'body':'@StaticBody3D@125','position':[1,2,3]}
        self.assertTrue(self.eq(a,b,('raw','contact','data')))
        self.assertFalse(self.eq(a,dict(b,position=[1,3,3]),('raw','contact','data')))
        self.assertFalse(self.eq(a,b,('raw','not-contact','data')))
    def test_raw_gameplay_event_order_and_prefix(self):
        a={'event':'sample','data':{'speed':1},'physics_tick':14,'monotonic_usec':1,'seq':11,'trial':0}
        b=dict(a,monotonic_usec=999,physics_tick=24)
        x=self.n['gameplay_events']([a],10);y=self.n['gameplay_events']([b],20)
        self.assertTrue(self.n['events_equal'](x,y,'events'))
        self.assertFalse(self.n['events_equal'](x,[dict(y[0],data={'speed':2})],'events'))
        self.assertFalse(self.n['events_equal'](x,[],'events',prefix=True))
        self.assertTrue(self.n['events_equal'](x,y+[y[0]],'events',prefix=True))
        self.assertFalse(self.n['events_equal'](x,y+[y[0]],'events',prefix=False))
    def test_render_metadata_not_geometry(self):
        a={'event':'actual_camera_render','actual_engine_physics_tick':14,'actual_engine_process_frame':2,'actual_monotonic_usec':1,'actual_render_transform':[1,2,3],'actual_render_clearance':{'sphere_clear':True}}
        b=dict(a,actual_engine_physics_tick=24,actual_engine_process_frame=100,actual_monotonic_usec=999)
        x=self.n['rendered_rows']([a],10);y=self.n['rendered_rows']([b],20)
        self.assertTrue(self.eq(x,y))
        bad=dict(b,actual_render_clearance={'sphere_clear':False})
        self.assertFalse(self.eq(x,self.n['rendered_rows']([bad],20)))
    def test_fragment_arrival_order_not_canonicalized(self):
        fn=self.n['fragment_rows']; one={'event':'contact','physics_tick':14,'data':{'body':'Fragment_1','position':[1,2,3],'speed':2},'batch_id':1,'raw_batch_ordinal':1,'raw_callback_ordinal':1,'raw_monotonic_usec':5,'trial':1}; two=dict(one,data=dict(one['data'],body='Fragment_4'),raw_batch_ordinal=2,raw_callback_ordinal=2)
        start={'event':'session_start'}; end={'event':'session_end','raw_callback_count':2}
        x=fn([start,one,two,end],10);y=fn([start,dict(one,physics_tick=24,raw_monotonic_usec=9),dict(two,physics_tick=24,raw_monotonic_usec=10),end],20)
        self.assertTrue(self.eq(x,y));self.assertFalse(self.eq(x,fn([start,dict(two,raw_batch_ordinal=1,raw_callback_ordinal=1),dict(one,raw_batch_ordinal=2,raw_callback_ordinal=2),end],10)))
        self.assertFalse(self.eq(x[:1],y));self.assertNotEqual(x[0]['data']['body'],x[1]['data']['body'])
        with self.assertRaises(ValueError):fn([start,one,two,dict(end,raw_callback_count=1)],10)
        with self.assertRaises(ValueError):fn([start,two,one,end],10)
    def test_genuine_direct_credit_not_ledger_only(self):
        target='B0-DINGLE-PROP-01';r={'final':{'ledger':{target:{}}}}
        h={'event':'career_hit','physics_tick':4,'data':{'target':target,'evidence_ns':.2,'category':'DISPLACED TARGET','evidence_type':'solver_manifold'}}
        cb={'event':'career_moving_prop_impact','physics_tick':4,'data':{'target':target,'direct':True,'impact_impulse_ns':.2,'evidence_type':'solver_manifold'}}
        fn=self.n['direct_targets']
        self.assertEqual(len(fn([h,cb],0,r)),1)
        self.assertFalse(fn([h],0,r))
        self.assertFalse(fn([h,dict(cb,data=dict(cb['data'],direct=False))],0,r))
        self.assertFalse(fn([h,dict(cb,data=dict(cb['data'],impact_impulse_ns=.21))],0,r))
        self.assertFalse(fn([h,dict(cb,physics_tick=5)],0,r))
if __name__=='__main__':unittest.main(verbosity=2)
