extends SceneTree
# Actual gameplay entry and independent Jolt terrain inspection. Does not
# move or launch the tire, does not alter source, scores or target geometry.
const Layout=preload("res://scripts/highland_survey_target_layout.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world;var p:RegionalTerrainScale=w.regional_profile
	check(p!=null and p.has_method("highland_survey_snapshot") and p.radial_launch and g.aim_slider.min_value==0. and g.aim_slider.max_value==360.,"actual Highlands career scene enters genuine survey and full legal compass controls")
	if p==null or not p.has_method("highland_survey_snapshot"):quit(3);return
	var launch:Vector3=g.tire.global_position
	check(absf(launch.x+12.)<.001 and absf(launch.z)<.001 and launch.y>w.surface_fx_height(-12.,0.) and g.state=="READY","real tire seats on unaltered actual measured high shoulder")
	var fixed:Array[Vector3]=[];var expected:=Layout.fixed_sites(p);var all_exact:=true;var ids:Dictionary={}
	for i in expected:
		var b:=w.get_node_or_null("FixedBoulder_%02d"%i) as StaticBody3D
		if b==null:all_exact=false;continue
		var q:Vector2=expected[i].p
		all_exact=all_exact and Vector2(b.position.x,b.position.z).is_equal_approx(q) and b.has_meta("highland_survey_radius") and b.find_children("*","CollisionShape3D",true,false).size()==1
		fixed.append(Vector3(q.x,q.y,float(expected[i].radius)))
	var planned:=Layout.generate(p,fixed);var actual_light:=0
	for site in w.targets.get_children():
		var q:=Vector2(site.position.x,site.position.z)
		all_exact=all_exact and not ids.has(site.target_id) and not p.outside(site.position)
		for a in fixed:all_exact=all_exact and q.distance_to(Vector2(a.x,a.y))>=a.z+2.19
		if site.career_light_mass>0.:actual_light+=1
		ids[site.target_id]=true
	check(all_exact and fixed.size()==expected.size() and w.targets.get_child_count()==planned.size() and actual_light==w.regional_cartons.size(),"actual source-authored fixed/target sites and stable identities, original genuine light cartons")
	g.set_process(false);g.set_physics_process(false)
	var rays:=0;var max_error:=0.
	for sector in 8:
		var a:=TAU*sector/8.;var limit:float=p.call("radial_limit",a,30.)
		var q:Vector2=p.call("radial_site",a,limit*.42)
		var y:=w.surface_fx_height(q.x,q.y)
		w.sync_region(Vector3(q.x,y+3.,q.y),Vector3.ZERO)
		for f in 3:await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,y+2.,q.y),Vector3(q.x,y-2.,q.y),1)
		var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider")==w.surface:
			rays+=1;max_error=maxf(max_error,absf(hit.position.y-y))
	check(rays>=7 and max_error<.025 and w.regional_stream.peak_fine<=RegionalTerrainStream.MAX_FINE,"actual Jolt streamed measured terrain physical heights across independent compass sites")
	check(g.tire.global_position.is_equal_approx(launch) and g.stage_score==0 and g.career_hits.hits.is_empty(),"no artificial run movement or score from survey inspection")
	print("HIGHLAND SURVEY ACTUAL STAGE ",JSON.stringify({"targets":ids.size(),"light_targets":actual_light,"fixed":fixed.size(),"terrain_rays":rays,"max_ground_error":max_error,"peak_fine":w.regional_stream.peak_fine,"physical_bounds":w.physical_bounds()}))
	print("HIGHLAND SURVEY STAGE QA ",checks-bad,"/",checks)
	quit(bad)
