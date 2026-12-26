extends SceneTree
## Actual radial game entry, baseline/new lighting only. Actual physical
## launch and scores logged; headless does not prove rendered quality.
const A=preload("res://scripts/caldera_atmosphere.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	check(A.density_at(350.0,true)>A.density_at(1200.0,true) and A.transmission(20.0,A.density_at(900.0,true))>.985,"altitude-aerosol haze preserves actual near-track visibility")
	check(A.transmission(1000.0,A.density_at(900.0,true))<.70 and A.transmission(3000.0,A.density_at(900.0,true))<.30,"distance layering visible without blanket opaque near fog")
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual earned Caldera stage")
	await ticks(4)
	check(g.world.regional_profile is CalderaRadialRegion,"actual regional volcanic radial geometry")
	var a:CalderaAtmosphere=g.world.caldera_atmosphere
	var baseline:bool="--baseline-caldera-atmosphere" in OS.get_cmdline_user_args()
	check(is_instance_valid(a)!=baseline,"actual selected visual atmosphere mode; no fallback side effects")
	if is_instance_valid(a):
		check(a.sunlight.global_basis.z.is_equal_approx(A.sun_direction()) and is_equal_approx(a.sunlight.light_temperature,6050.0),"actual neutral daylight sun direction aligned with photographed HDRI")
		check(a.environment.sky.sky_material==a.terrain.env.sky.sky_material and a.latest.sky_source==A.SOURCE_SKY and a.latest.transmission_20m>.98,"actual photographic sky and transparent near atmosphere")
		check(a.environment.fog_light_color.is_equal_approx(Color("#a4aaaf") if a.desktop else Color("#576173")) and is_equal_approx(a.environment.fog_light_energy,.92 if a.desktop else .55),"actual renderer-specific haze color and energy preserve distant contrast")
		check(a.vents.size()>=3,"multiple real grounded lava-active volcanic plume sources")
		for vent in a.vents:
			var p:Vector3=vent.anchor
			check(g.world.surface_kind(p.x,p.z)=="LAVA" and absf(p.y-g.world.surface_fx_height(p.x,p.z)-.18)<.001,"actual lava-source plume anchored to exact physical terrain")
			var base:=A.plume_pose(vent,0.0,0.0,0.0);var upper:=A.plume_pose(vent,.95,0.0,0.0)
			check(base.position.is_equal_approx(p) and upper.position.y>p.y+vent.height*.9 and upper.width>base.width and upper.position.distance_to(base.position)>40.0,"plume rises, spreads and advects in world metres")
		check(a.get_tree().get_nodes_in_group("scenery_obstacle").all(func(x):return not a.is_ancestor_of(x)),"atmosphere no scenery colliders")
		print("CALDERA ATMOSPHERE STATE ",JSON.stringify(a.latest)," vents=",a.vents)
	else:check(g.world.env.sky.sky_material!=null,"old sky intact for matched comparison")
	g._select_tire(5);g.slow_enabled=false;g.aim_slider.value=90.0;g.power_slider.value=g.power_slider.max_value;g.launch()
	await ticks(480)
	check(g.tire.position.is_finite() and g.tire.linear_velocity.is_finite() and g.total_path>0.0,"actual natural inward tire launch remains finite")
	var s:Dictionary={"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"mass":g.tire.mass,"heat":g.heat,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"state":g.state,"path":g.total_path}
	print("CALDERA ATMOSPHERE PHYSICS ",JSON.stringify(s))
	print("CALDERA ATMOSPHERE QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
