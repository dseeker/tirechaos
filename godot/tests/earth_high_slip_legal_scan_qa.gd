extends SceneTree
## Bounded public Free Explore legal release scan. Real map, actual tire
## roster, exact seat/heading/power validation, no injected velocity/contact.
const EarthTrack=preload("res://scripts/earth_contact_track.gd")
const ROUTES=[
 {"id":"cross-monster-ridge","site":Vector2(-1995,133),"angle":30.,"tire":"monster_truck"},
 {"id":"cross-mining-ridge","site":Vector2(-1995,133),"angle":30.,"tire":"mining_truck"},
 {"id":"cross-ultra-ridge","site":Vector2(-1995,133),"angle":30.,"tire":"ultra_mining_truck"},
 {"id":"cross-tractor-west","site":Vector2(-2025,133),"angle":195.,"tire":"tractor"},
 {"id":"down-heavy-truck","site":Vector2(-1967,135),"angle":0.,"tire":"heavy_truck"},
 {"id":"cross-quarry-east","site":Vector2(-1965,133),"angle":45.,"tire":"quarry_loader"},
]
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var route_index:=0;var max_ticks:=360;var stop_on_qualified:=true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route-index="):route_index=a.trim_prefix("--route-index=").to_int()
		if a.begins_with("--route-ticks="):max_ticks=clampi(a.trim_prefix("--route-ticks=").to_int(),1,360)
		if a=="--full-route-window":stop_on_qualified=false
	if route_index<0 or route_index>=ROUTES.size():quit(2);return
	var route:Dictionary=ROUTES[route_index];var site:Vector2=route.site;var tire_id:String=route.tire;var angle:float=route.angle
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	set_meta(FreeExplorePlacement.STAGE_META,0)
	var g:Node3D=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g);await ticks(8)
	var world:MountainWorld=g.world
	check(g.exploration_mode and g.career.exploring() and g.career.read_only and g.state=="READY","public actual read-only exploration READY")
	check(world.regional_profile is IrishMappedTerrain,"real named mapped Irish source")
	if failures>0:quit(1);return
	var source:=world.regional_profile as IrishMappedTerrain
	var spec:Dictionary=CareerTireArt.lookup(tire_id)
	var classes:Array=[];var d:=Vector2.from_angle(deg_to_rad(angle))
	for dist in [0.,2.,4.,6.,8.,12.,16.,20.,24.]:classes.append(source.class_at(site+d*dist))
	check(classes.all(func(c):return c in [20,21]),"actual source corridor soil classes for legal launch")
	g.aim_slider.value=fposmod(angle+90.,360.)
	var placed:Dictionary=await g.explore_place(site,tire_id)
	if not placed.get("ok",false):
		print("LEGAL ROUTE BLOCKED ",JSON.stringify({"route_index":route_index,"id":route.id,"site":[site.x,site.y],"tire":tire_id,"heading_deg":angle,"reason":placed.get("reason","")}))
		quit(0);return
	g.exploration_panel.close();g.aim_slider.value=fposmod(angle+90.,360.)
	g.career.choose_fitting_preference(tire_id,0)
	g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false
	check(g.career.selected_id==tire_id and g.tire.freeze and g.tire.linear_velocity.length()<.001,"actual selected tire legally seated and motionless")
	check(g.career.resolved_fitting_id()=="stock","actual stock fitting, no ability or synthetic force")
	check(Vector2(g.tire.position.x,g.tire.position.z).distance_to(site)<.01 and absf(wrapf(g.aim-deg_to_rad(angle),-PI,PI))<.001,"actual public position/heading")
	var n:=world.normal_at(site.x,site.y);var start:Vector3=g.tire.global_position
	print("LEGAL ROUTE ",JSON.stringify({"route_index":route_index,"id":route.id,"site":[site.x,site.y],"source_classes":classes,"tire":tire_id,"mass":g.tire.mass,"heading_deg":angle,"power_mps":g.speed,"seat":LabTrace.vec(start),"ground_y":placed.ground_y,"normal_y":n.y,"read_only":g.career.read_only,"max_ticks":max_ticks}))
	g.launch();check(g.state=="RUNNING" and not g.tire.freeze,"actual public legal release")
	if g.state!="RUNNING":quit(1);return
	var enabled:=WorldPreviewProfile.enabled("--solver-earth-track")
	var ring:Dictionary={};var earth:Node3D=world.trail.earth_track;var prev:int=earth.stamps if is_instance_valid(earth) else 0;var start_stamps:=prev
	var matching:=0;var unmatched:=0;var actual_soil:=0;var max_any_slip:=0.0;var max_any_impulse:=0.0;var max_stamped_slip:=0.0;var max_stamped_impulse:=0.0;var best_slip_at_impulse:=0.0;var best_impulse_at_slip:=0.0;var qualified:Dictionary={};var rows_count:=0;var max_speed:=0.0
	for i in max_ticks:
		await physics_frame
		var tire:TireDeformableBody=g.tire;var rows:Array=[]
		for m in tire.surface_manifolds:
			if m.collider!=world.surface:continue
			var cls:=source.class_at(Vector2(m.point.x,m.point.z))
			if cls in [20,21]:actual_soil+=1;max_any_slip=maxf(max_any_slip,float(m.slip));max_any_impulse=maxf(max_any_impulse,float(m.impulse))
			rows.append({"class":cls,"point":LabTrace.vec(m.point),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity)})
		ring[tire.fitting_contact_tick]=rows;rows_count+=1;max_speed=maxf(max_speed,tire.linear_velocity.length())
		print("PHYSICAL ",i," ",JSON.stringify({"position":LabTrace.vec(tire.position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":g.stage_score,"legacy_count":world.trail.run_count,"solver_tick":tire.fitting_contact_tick,"manifolds":rows}))
		if is_instance_valid(world.trail.earth_track):earth=world.trail.earth_track
		if is_instance_valid(earth) and earth.stamps>prev:
			var last:Dictionary=earth.last;var r:Array=ring.get(int(last.solver_tick),[]);var sum_j:=0.0;var weighted_slip:=0.0;var weighted_point:=Vector3.ZERO
			for m in r:
				if not m.class in [20,21]:continue
				var j:float=m.impulse;sum_j+=j;weighted_slip+=j*float(m.slip);weighted_point+=Vector3(m.point[0],m.point[1],m.point[2])*j
			var matched:=sum_j>0.0 and absf(sum_j-float(last.impulse_ns))<.000001 and absf(weighted_slip/maxf(sum_j,.000001)-float(last.slip_mps))<.00001 and (weighted_point/maxf(sum_j,.000001)).distance_to(Vector3(last.point[0],last.point[1],last.point[2]))<.0001
			if matched:matching+=1
			else:unmatched+=1
			max_stamped_slip=maxf(max_stamped_slip,float(last.slip_mps));max_stamped_impulse=maxf(max_stamped_impulse,float(last.impulse_ns))
			if float(last.impulse_ns)>=100.0:best_slip_at_impulse=maxf(best_slip_at_impulse,float(last.slip_mps))
			if float(last.slip_mps)>=5.0:best_impulse_at_slip=maxf(best_impulse_at_slip,float(last.impulse_ns))
			var q:=last.duplicate(true);q["actual_source_manifolds"]=r;q["matched"]=matched;q["row"]=i;q["stamps"]=earth.stamps
			print("EARTH STAMP WITNESS ",JSON.stringify(q));prev=earth.stamps
			if matched and float(last.slip_mps)>=5.0 and float(last.impulse_ns)>=100.0 and qualified.is_empty():qualified=q
			if not qualified.is_empty() and stop_on_qualified:break
		if g.state!="RUNNING":break
	check(actual_soil>0,"actual legal release encounters eligible source soil manifold")
	check((is_instance_valid(earth)==enabled),"actual optional earth binding")
	if enabled:check(unmatched==0,"every observed optical stamp matches actual source manifold")
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==save_after,"ordinary career save unmodified by legal Free Explore")
	print("ROUTE SUMMARY ",JSON.stringify({"route_index":route_index,"id":route.id,"actual_rows":rows_count,"actual_soil_manifolds":actual_soil,"actual_any_slip_mps":max_any_slip,"actual_any_impulse_ns":max_any_impulse,"actual_max_speed_mps":max_speed,"stamps":prev-start_stamps,"matched_stamps":matching,"wrong_stamps":unmatched,"max_stamped_slip_mps":max_stamped_slip,"max_stamped_impulse_ns":max_stamped_impulse,"best_stamped_slip_at_impulse_100ns":best_slip_at_impulse,"best_stamped_impulse_at_slip_5mps":best_impulse_at_slip,"qualified":not qualified.is_empty(),"witness":qualified,"legacy_count":world.trail.run_count,"read_only":g.career.read_only,"state":g.state}))
	print("LEGAL EARTH SCAN QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
