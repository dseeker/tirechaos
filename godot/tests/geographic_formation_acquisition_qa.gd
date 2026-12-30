extends SceneTree
## Actual real geographic Free Exploration public Atlas seat and launch.
## Never writes camera/body transforms, solver, score, or progress. Headless
## source qualification, not actual raster or GPU wall-time.
const Fit=preload("res://scripts/impact_framing.gd")
const SITE:="SWISS-TARGET-7615"
const SWISS_RELEASE:=Vector2(2457.99438476562,4752.4052734375)
const EVEREST_RELEASE:=Vector2(-2.64162969589233,-54.9337158203125)
var g:Node3D
var actor:TireDeformableBody
var target:RigidBody3D
var target_start:=Vector3.ZERO
var stage:=4
var arm:="stock"
var out:=""
var before_save:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var launch:Dictionary={}
var actual_keys:Array[String]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	if not ok:errors.append(label);printerr("FAIL "+label)
	else:print("PASS "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func key(k:Key)->void:
	actual_keys.append(OS.get_keycode_string(k))
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
		await process_frame
func tap_now(k:Key)->void:
	actual_keys.append(OS.get_keycode_string(k))
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.pressed=down;root.push_input(e,true)
func finish(code:int)->void:
	var hit:Dictionary={}
	if is_instance_valid(g):
		for h in g.events:
			if h.event=="physical_target_hit" and h.data.get("id","")==SITE:hit=h.data.duplicate(true);break
		g.trace.close()
	var result:Dictionary={"stage":stage,"arm":arm,"headless_only":true,"native_raster_proven":false,"actual_source_launch":launch,"actual_keys":actual_keys,"actual_hit":hit,"actual_rows":rows,"actual_score":g.stage_score if is_instance_valid(g) else 0,"actual_hits":g.hit_ids.keys() if is_instance_valid(g) else [],"actual_save_before":before_save,"actual_save_after":saved_hash(),"actual_acquisition":g.director.formation_launch_snapshot() if is_instance_valid(g) else {},"errors":errors}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("actual-geographic-formation.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(result,"\t")+"\n")
	if is_instance_valid(g):g.career.cancel()
	print("GEOGRAPHIC FORMATION ",stage," ",arm," rows=",rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--formation-stage="):stage=int(a.trim_prefix("--formation-stage="))
		if a.begins_with("--formation-arm="):arm=a.trim_prefix("--formation-arm=")
		if a.begins_with("--formation-raw="):out=a.trim_prefix("--formation-raw=")
	if stage not in [4,5] or arm not in ["stock","positive","negative","comfort","late"] or out.is_empty() or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or not OS.get_environment("XDG_DATA_HOME").contains("geographic-formation-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	before_save=saved_hash()
	var expected:=arm in ["positive","comfort","late"]
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("reduce_motion",arm=="comfort",false)
	if not need(ExperimentalFeatures.runtime_requested(&"geographic_formation_acquisition")==expected,"actual startup optional source feature"):finish(3);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed
	for i in 2:await physics_frame
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	if not need(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual original Free Exploration destination"):finish(3);return
	set_meta(FreeExplorePlacement.STAGE_META,stage);nav.hub.cards[11].pressed.emit()
	for i in 550:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==stage and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if not need(is_instance_valid(g) and g.career.exploring() and g.career.read_only,"actual selected recordless geographic READY"):finish(3);return
	for i in 3:await physics_frame
	var panel:FreeExplorePanel=g.exploration_panel
	if panel.visible:await key(KEY_F7)
	if not need(not panel.visible,"actual original F7 close Atlas"):finish(3);return
	var heading:=90. if stage==4 else 245.
	var heading_steps:=roundi(wrapf(heading-float(g.heading),-180.,180.)/5.)
	for i in absi(heading_steps):await key(KEY_D if heading_steps>0 else KEY_A)
	if not need(absf(wrapf(g.heading-heading,-180.,180.))<.01,"actual original aim keys"):finish(4);return
	await key(KEY_F7)
	if not need(panel.visible,"actual original F7 opens Atlas"):finish(4);return
	var release:=SWISS_RELEASE if stage==4 else EVEREST_RELEASE
	var tire_id:="heavy_truck" if stage==4 else "adult_bike"
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find(tire_id));panel.map.selected=release;panel._picked(release)
	if not need(not panel.confirm_button.disabled,"actual safe public Atlas-selected source point"):finish(4);return
	panel.confirm_button.pressed.emit()
	for i in 100:
		await physics_frame
		if not panel.busy:break
	if not need(not panel.visible and g.career.selected_id==tire_id and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(release)<.05,"actual public terrain seating"):finish(4);return
	actor=g.tire
	if stage==4:
		target=g.targets.live.get(SITE)
		if not need(is_instance_valid(target) and target.get_meta("target_id")==SITE,"actual unchanged source target"):finish(4);return
		target_start=target.global_position
	var speed:=10. if stage==4 else 13.5
	var power_steps:=roundi((speed-float(g.power))/.5)
	for i in absi(power_steps):await key(KEY_W if power_steps>0 else KEY_S)
	if not need(absf(g.power-speed)<=.251 and actor.freeze and g.stage_score==0,"actual original power keys and ready tire"):finish(4);return
	if arm!="late":await key(KEY_C)
	if not need(g.director.manual_view==(0 if arm=="late" else 1),"actual original manual C camera"):finish(4);return
	var before_mount:Dictionary=g.director.formation_launch_snapshot()
	if not need(before_mount.review==expected and before_mount.pending==expected and not before_mount.mounted and before_mount.mount_count==0,"actual launch pending only optional review, no prior mount"):finish(4);return
	var prepose:=pose(actor)
	tap_now(KEY_SPACE)
	if not need(g.state=="RUNNING" and not actor.freeze and g.launch_serial==1,"actual one genuine original Space launch"):finish(4);return
	launch={"tire":tire_id,"pose":pose(actor),"ready_pose":prepose,"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"power":g.power,"heading":g.heading,"actual_shots_left":g.shots_left,"recordless":g.career.read_only,"deformation_update_at_launch":actor.deformation.update_count}
	var clear_close:=0
	var max_mounts:=0
	# Actual source integration counter disambiguates the initial
	# physics_frame notification phase. Retain the genuine update0 launch
	# observation plus every actual integrated update1..360; no shifted
	# sampling, synthetic interpolation or dropping an actual solver row.
	var update_at_launch:=int(actor.deformation.update_count)
	var previous_update:=update_at_launch-1
	for opportunity in 365:
		if opportunity>0:await physics_frame
		if not is_instance_valid(actor) or g.state!="RUNNING":break
		var update:=int(actor.deformation.update_count)
		if update==previous_update:continue
		if not need(update==previous_update+1,"actual consecutive source deformation integration identity "+str(update)):break
		previous_update=update
		var i:=update-update_at_launch
		if arm=="late" and i==120:tap_now(KEY_C)
		var d:EverestScaleDirector=g.director
		var fit:=Fit.projected(d,actor.global_position,actor.global_basis,float(g.spec.radius),float(g.spec.width))
		var clear:=d.skate.visible(d,null,Callable(g.world,"height"),actor.global_position,d.global_position)
		var distance:=d.global_position.distance_to(actor.global_position)
		var clearance:=d.global_position.y-float(g.world.height(d.global_position.x,d.global_position.z))
		var mounted:Dictionary=d.formation_launch_snapshot()
		var max_orbit_distance:=maxf(7.5,float(g.spec.radius)*17.)
		max_mounts=maxi(max_mounts,int(mounted.mount_count))
		if i>=4 and clear and clearance>.3 and distance<=max_orbit_distance*1.10 and fit.full and fit.bounds.size.y>=.09:clear_close+=1
		rows.append({"tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"relative_solver_update":i,"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"state":g.state,"score":g.stage_score,"hit_count":g.hit_ids.size(),"time_scale":Engine.time_scale,"target_pose":pose(target) if is_instance_valid(target) else [],"target_velocity":vec(target.linear_velocity) if is_instance_valid(target) else [],"deformation":{"count":actor.deformation.contact_count,"impulse":actor.deformation.normal_impulse,"peak_squash":actor.deformation.peak_squash,"peak_stretch":actor.deformation.peak_stretch,"updates":actor.deformation.update_count},"camera":{"pose":pose(d),"distance":distance,"clearance":clearance,"clear":clear,"full":fit.full,"height_ratio":fit.bounds.size.y,"manual":d.manual_view,"actual_orbit":d.formation.snapshot(),"acquisition":mounted}})
		if i==360:break
	need(rows.size()==361 and rows[0].relative_solver_update==0 and rows[-1].relative_solver_update==360,"actual launch observation plus complete 360 consecutive integrated source rows")
	need(saved_hash()==before_save and g.career.read_only,"ordinary career save unchanged")
	var final:Dictionary=g.director.formation_launch_snapshot()
	need(not final.pending and max_mounts<=1,"actual first RUNNING opportunity consumed, no midrun reacquisition")
	if arm=="positive":
		need(final.attempted and final.mounted and max_mounts==1 and final.old_distance>final.new_distance*1.75,"actual large stale source camera safely acquires once")
		need(clear_close>=int(float(rows.size())*.65),"actual sustained whole, terrain-clear, readable local Formation subject after mount")
	else:
		need(not final.attempted and not final.mounted and max_mounts==0,"actual stock/negative/comfort or late manual C never cuts")
	if stage==4:
		need(is_instance_valid(target) and target.global_position.distance_to(target_start)>=4. and g.hit_ids.has(SITE) and g.stage_score>=494,"actual strong real unchanged target contact and displacement")
	if arm=="late":need(g.director.manual_view==1,"actual late original manual C enters Formation without launch cut")
	finish(0)
