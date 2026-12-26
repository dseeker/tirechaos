extends SceneTree
# Standard normal game entrypoint, example plan, 100 actual Jolt tires.
# Test horizon only; gameplay has no time cap. No injected velocity/score.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	check(StormRegion.Summit.enabled() and g.select_map(2),"normal Mountain Pass selection with summit flag")
	for i in 3:await physics_frame
	var b:=StormRegion.bounds(2)
	check(b.size==Vector2(1560,360) and g.launch_x()==-850. and g.field_x()==540.,"actual extended physical grid and launch/field bounds")
	var match_ok:=true
	for point in [Vector2(-850.37,-40.3),Vector2(-620.1,18.3),Vector2(-466.7,30.2),Vector2(-231.6,-40.4),Vector2(-70.2,15.3),Vector2(350.3,-24.4)]:
		var p:=Vector3(point.x,g.ground_height(point.x,point.y),point.y)
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*2.,1)
		var actual:=g.get_world_3d().direct_space_state.intersect_ray(ray)
		match_ok=match_ok and not actual.is_empty() and actual.collider==g.region_node.terrain and absf(actual.position.y-p.y)<.03
	check(match_ok,"all six actual summit/rough/field Jolt ray heights align")
	check(g.layout.size()==75 and g.targets.size()==75 and g.budget_used==270 and g.budget_limit()==270,"75 real purchased and planted impact props in larger separate budget")
	check(g.ground_height(g.launch_x(),0)-g.ground_height(0,0)>420.,"over 420m real elevation before impact field")
	check("summit" in g._record_path(2,100) and "summit" in g._layout_path(2),"summit profile separate local records/layout")
	g.tire_count=100;g.pattern=1
	check(g.begin(),"actual normal 100-tire release")
	var manual:=false
	for tick in 43200:
		await physics_frame
		if g.phase=="RESULTS":break
		if not manual and g.phase=="RELEASE" and g.elapsed>3.0:
			var input:=InputEventKey.new();input.keycode=KEY_C;input.pressed=true
			g._unhandled_input(input);manual=true
			check(g.camera_view==1,"actual manual C selects formation camera")
		if tick%2400==0:
			print("SUMMIT LIVE ",g.elapsed," moving=",g.stopped_at_motion," hits=",g.hits," furthest=",g.furthest_x," peak=",g.summit_speed_peaks," airborne=",g.summit_airborne.size()," tumble=",g.summit_tumbled.size())
	check(g.phase=="RESULTS","natural physical finish within bounded 360s fixture")
	if g.phase!="RESULTS":
		print("UNSETTLED ",g.elapsed," active=",g.active.size()," hits=",g.hits," furthest=",g.furthest_x)
		quit(1);return
	var r:=g.result
	var s:Dictionary=r.summit_run
	print("SUMMIT RESULT "+JSON.stringify(r))
	check(r.released==100 and r.peak_active<=100,"real full bounded pool released")
	check(r.motion_at_finish==0 and r.finish_reason in ["SETTLED","OUT OF MAP"],"actual physical quiet/out-of-map finish")
	check(s.section_peak_speed_mps[0]>22.22 and s.section_peak_speed_mps[1]>27.78,"actual gravity-built >80km/h before and >100km/h across rough section")
	check(s.monitored_airborne_tires>0 and s.peak_clearance_m>.8 and s.longest_sampled_flight_s>.10,"actual conservative airborne telemetry")
	check(s.monitored_tumbled_tires>0,"actual tire axle tilt/wobble telemetry")
	check(r.first_hit_s>20. and r.seconds>40.,"long meaningful run before physical impacts")
	check(r.section_arrivals[0]>0 and r.section_arrivals[1]>0 and r.section_arrivals[2]>0 and r.furthest_x-g.launch_x()>1200.,"real first-to-third demolition sections and >1.2km travel")
	check(r.hits>=10 and r.hits<=r.objects and r.score>0,"actual unique dense impact score")
	check(manual and g.camera_view==1 and Engine.time_scale==1.0,"manual C selection preserved across all collisions")
	print("SUMMIT FULL QA %d assertions, %d failures"%[checks,bad])
	quit(1 if bad else 0)
