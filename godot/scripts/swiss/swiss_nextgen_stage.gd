extends Node3D
## Isolated next-generation Stage 5 adapter. Does not replace released
## descent.tscn, change a legacy MountainWorld or grant any unlock.
const STAGE:=4
const GeographicRings=preload("res://scripts/geographic_route_rings.gd")
var route_rings:Node3D
var geographic_foley:Node3D
var world:SwissTerrain
var terrain3d_visual:SwissTerrain3DBridge
var snow:SnowContactFX
var shared_ground_sprites:Node3D
const SHARED_SURFACE_SPRITES=preload("res://scripts/rolling_surface_particles.gd")
const SHARED_SURFACE_ATLAS=preload("res://scripts/surface_particle_atlas.gd")
var landmarks:SwissLandmarks
var tarns:SwissTarns
const RELEASES:=[Vector2(-30,-90),Vector2(-10,10),Vector2(70,50),SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M]
const RELEASE_NAMES:=["NORTH RIDGE","SUMMIT CREST","SOUTH SHOULDER","TRUE SUMMIT 2841m","SOUTHWEST RIDGE"]
var release_index:=1
var director:EverestScaleDirector
var lens_fx:CinematicLensFX
var hud:EverestTelemetryHUD
var targets:SwissTargetField
var tire:TireDeformableBody
var rubber:ShaderMaterial
var career:=CareerRuntime.new()
var exploration_panel:FreeExplorePanel
var exploration_origin:=Vector2(INF,INF)
var exploration_seat:=Vector3.ZERO
var exploration_launch_panel:EverestLaunchPanel
var career_touch_launch_panel:SwissCareerTouchLaunchPanel
var native_swiss_outer:Control
var native_swiss_interior:Control
var ledger:RefCounted
var spec:Dictionary={}
var state:="LOCKED"
var selected_tire_id:=""
var heading:=90.0
var power:=10.0
var radius:=0.4
var stage_score:=0
var shots_left:=5
var hit_ids:Dictionary={}
var pending_hits:Dictionary={}
var event_counts:Dictionary={}
var events:Array[Dictionary]=[]
# Scoring evidence is separately retained, like Everest: unique target
# IDs and finite rewards remain auditable after diagnostic history fills.
var score_events:Array[Dictionary]=[]
var trace:=LabTrace.new()
var launch_serial:=0
var sample_tick:=0
var score_claims:Dictionary={}
var stage_result:Dictionary={}
var elapsed:=0.0
var run_rest:=preload("res://scripts/run_rest_detector.gd").new()
var top_speed:=0.0
var path_length:=0.0
var last_position:=Vector3.ZERO
var visual:=false
var controls:Label
var tire_picker:OptionButton
var exposure:CameraAttributesPhysical
var target_patches_enabled:=true
var framed_samples:=0
var camera_samples:=0
var minimum_camera_clearance:=99999.0
var snow_releases:=0
var snow_peak_bodies:=0
var auto_return_remaining:=-1.0
var handoff_pending:=false
const CARRY_IN_RUNTIME="swiss_stage_runtime"
const CARRY_OUT_RUNTIME="everest_return_runtime"
const CARRY_OUT_STAGE="everest_return_stage"
var physical_hits:=0

func _ready()->void:
	trace.start()
	geographic_foley=preload("res://scripts/geographic_foley.gd").new();add_child(geographic_foley)
	geographic_foley.reset_contact(STAGE)
	visual=DisplayServer.get_name()!="headless"
	var terrain3d_requested:bool=ExperimentalFeatures.runtime_requested(&"terrain3d_swiss")
	world=SwissTerrain.new();world.survey_detail_enabled=WorldPreviewProfile.enabled("--swiss-survey-detail") or terrain3d_requested;add_child(world);world.build()
	if terrain3d_requested:
		terrain3d_visual=SwissTerrain3DBridge.new();add_child(terrain3d_visual);terrain3d_visual.configure(world,not visual)
	landmarks=SwissLandmarks.new();add_child(landmarks);landmarks.configure(world,visual)
	tarns=SwissTarns.new();add_child(tarns);tarns.configure(world,visual)
	tarns.entered.connect(_pond_entered)
	tarns.exited.connect(func(site,skip,wet):_event("water_exit",{"pond":site,"actual_skip":skip,"wet_seconds":wet}))
	if visual:_lighting()
	director=EverestScaleDirector.new();add_child(director);director.current=true
	if visual:lens_fx=CinematicLensFX.create_for_scene(self)
	if is_instance_valid(terrain3d_visual):terrain3d_visual.set_camera(director)
	if visual:
		hud=EverestTelemetryHUD.new();add_child(hud);_controls()
	# Read-only in capture/headless. The normal scene uses real existing
	# saved entitlements; a fresh profile cannot unlock Stage 5 here.
	if get_tree().has_meta(CARRY_IN_RUNTIME):
		career=get_tree().get_meta(CARRY_IN_RUNTIME)
		get_tree().remove_meta(CARRY_IN_RUNTIME)
	else:career.setup(not visual)
	if ResourceLoader.exists("res://scripts/career_hit_ledger.gd"):
		ledger=load("res://scripts/career_hit_ledger.gd").new()
	_setup_stage()
	if career.exploring():
		exploration_panel=FreeExplorePanel.attach(self)
		exploration_panel.call_deferred("open")
		if visual:_build_exploration_controls()
	elif ExperimentalFeatures.runtime_requested(&"touch_first_controls") and "--no-swiss-career-touch-launch" not in OS.get_cmdline_user_args():
		_build_touch_career_controls()

## Integration hook. Caller passes its authoritative career progress, not
## a copied/generated award. Headless prior-history fixtures remain read-only.
func use_profile(progress:CareerProgress,mode:int,read_only:=true)->void:
	career.cancel()
	career.progress=progress
	career.read_only=read_only
	career.selected_id=progress.selected_tire
	career.set_mode(mode)
	_setup_stage()
func _setup_stage()->void:
	if is_instance_valid(route_rings):route_rings.dispose();route_rings=null
	career.start_stage()
	stage_score=0;shots_left=5;hit_ids.clear();pending_hits.clear();score_claims.clear();stage_result.clear();auto_return_remaining=-1.0
	physical_hits=0;snow_releases=0;snow_peak_bodies=0;camera_samples=0;framed_samples=0;minimum_camera_clearance=99999.0;events.clear();score_events.clear();event_counts.clear()
	if ledger!=null:ledger.call("reset",STAGE)
	if is_instance_valid(targets):targets.clear_live();targets.queue_free()
	targets=SwissTargetField.new();add_child(targets);targets.configure(world,visual)
	targets.enabled=target_patches_enabled
	landmarks.configure_forest_fill(targets)
	_event("swiss_stage_loaded",{"stage":STAGE,"true_scale":true,"elevation_datum_m":world.altitude_m(0.0),"authored_targets":targets.source_count,"mode":career.mode,"selected_tire":career.selected_id})
	if not career.progress.stage_available(STAGE,career.mode):
		state="LOCKED";_locked_preview();_refresh_picker();return
	selected_tire_id=career.selected_id
	if not career.progress.can_select_tire_for_mode(selected_tire_id,career.mode):
		state="LOCKED";_locked_preview();_refresh_picker();return
	if career.selected_choice!=0:
		# Special power effects are not ported to the geographic scene yet.
		# Do not silently drop a chosen ability or award a fake power result.
		state="EQUIP UNAVAILABLE";_locked_preview();_refresh_picker();return
	route_rings=GeographicRings.new();add_child(route_rings);route_rings.configure(self,STAGE)
	_reset_tire();_refresh_picker()
func _locked_preview()->void:
	geographic_foley.reset_contact(STAGE)
	if is_instance_valid(tire):
		tire.everest_target_contact_sink=Callable();tire.collision_layer=0;tire.queue_free();tire=null
	if is_instance_valid(snow):snow.queue_free();snow=null
	if visual:
		director.configure(world,0.4,exposure)
		if WebProfile.compatibility():director.attributes=null
		var p:=world.summit_position()
		director.position=p+Vector3(-12,10,0)
		var east:=world.local_from_lv95(SwissTerrain.VALLEYS[0].lv95);director.look_at(Vector3(east.x,world.height(east.x,east.y)+20,east.y))
		if controls!=null:
			var desktop_text:="SWISS ALPS | EQUIP UNAVAILABLE\nG returns to the garage. Select NO EQUIP for this terrain preview." if state=="EQUIP UNAVAILABLE" else "SWISS ALPS | LOCKED\nClear the first four career stages to earn access. G returns to career. This preview grants no tires or scores."
			var touch_text:="SWISS ALPS | EQUIP UNAVAILABLE\nTOUCH ACTIONS: RETURN TO CAREER. Select NO EQUIP for this terrain preview." if state=="EQUIP UNAVAILABLE" else "SWISS ALPS | LOCKED\nClear the first four career stages to earn access. TOUCH ACTIONS: RETURN TO CAREER. This preview grants no tires or scores."
			controls.text=TouchCopyReview.label(desktop_text,touch_text)
func choose_tire(id:String)->bool:
	if career.exploring():
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return false
	if state!="READY" or career.attempt_serial>=0:return false
	if not career.select(CareerProgress.TIRE_IDS.find(id)):return false
	selected_tire_id=id;_reset_tire();return true
func _reset_tire()->void:
	geographic_foley.reset_contact(STAGE)
	if is_instance_valid(tire):
		tire.everest_target_contact_sink=Callable();tire.collision_layer=0;tire.queue_free()
	if is_instance_valid(snow):snow.queue_free()
	snow=SnowContactFX.new();add_child(snow);snow.configure(world,visual,WebProfile.compatibility())
	if is_instance_valid(shared_ground_sprites):shared_ground_sprites.queue_free();shared_ground_sprites=null
	if SHARED_SURFACE_ATLAS.enabled():
		shared_ground_sprites=SHARED_SURFACE_SPRITES.new();add_child(shared_ground_sprites);shared_ground_sprites.configure(WebProfile.compatibility(),visual)
	tarns.reset()
	spec=career.spec()
	if spec.is_empty():state="LOCKED";return
	radius=float(spec.radius)
	tire=TireDeformableBody.new();tire.name="Stage5CareerTire"
	tire.mass=float(spec.mass);tire.inertia=career.fitted_inertia(spec)
	tire.linear_damp=float(spec.linear_damp);tire.angular_damp=float(spec.angular_damp)
	tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=24
	tire.collision_layer=4;tire.collision_mask=1|2
	tire.deformation.configure(spec,0)
	var pm:=PhysicsMaterial.new();pm.friction=float(spec.friction);pm.bounce=float(spec.bounce);tire.physics_material_override=pm
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=radius;cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	if visual:
		var mesh:=MeshInstance3D.new();mesh.mesh=CareerTireArt.build(spec,192 if WebProfile.compatibility() else 640);rubber=CareerRuntime.livery_material(spec,career.livery_for(str(spec.get("id",career.selected_id))));mesh.material_override=rubber;tire.add_child(mesh)
	tire.everest_target_contact_sink=_solver_target_contact
	var p:=_exploration_start();world.request_chunks(p);p=_exploration_start();tire.position=p+Vector3.UP*(radius+0.12);add_child(tire)
	career.install_ready_fitting(tire,tire.get_child(1) as Node3D if visual else null,spec,world.surface_kind(p.x,p.z))
	if career.exploring() and exploration_origin.is_finite():tire.position.y=maxf(exploration_seat.y,_seat_height(deg_to_rad(heading)))
	world.request_chunks(tire.position)
	if is_instance_valid(terrain3d_visual):terrain3d_visual.sync(tire.position)
	targets.sync(tire.position);landmarks.sync(tire.position)
	director.configure(world,radius,exposure)
	if WebProfile.compatibility():director.attributes=null
	var range_mps:=CareerLaunchProfile.speed_range(spec)
	power=clampf(power,range_mps.x,range_mps.y)
	if is_instance_valid(route_rings):route_rings.bind_tire(tire)
	state="READY";elapsed=0.0;run_rest.reset();path_length=0.0;top_speed=0.0;last_position=tire.position;pending_hits.clear();auto_return_remaining=-1.0
func select_release(index:int)->bool:
	if state!="READY" or career.exploring():return false
	release_index=posmod(index,RELEASES.size());world.release_m=RELEASES[release_index]
	_reset_tire();return true
func _seat_height(aim:float)->float:
	if career.exploring() and exploration_origin.is_finite():return FreeExplorePlacement.seat_y(world,exploration_origin,spec,aim-PI*.5)
	var p:=world.summit_position()
	var forward:=Vector2(sin(aim),-cos(aim))
	var axis:=Vector2(-forward.y,forward.x)
	var top:=p.y+radius
	for i in 13:
		var t:=lerpf(-PI*.5,PI*.5,float(i)/12.)
		for side in [-.5,-.25,0.,.25,.5]:
			var q:=Vector2(p.x,p.z)+forward*radius*sin(t)+axis*float(spec.width)*float(side)
			top=maxf(top,world.height(q.x,q.y)+radius*cos(t))
	return top+0.12
func launch(requested_speed:float,aim_deg:float)->bool:
	if state!="READY" or shots_left<=0 or not is_instance_valid(tire) or (career.exploring() and is_instance_valid(exploration_panel) and exploration_panel.visible):return false
	if career.exploring() and exploration_origin.is_finite():
		var reason:=FreeExplorePlacement.release_safe(self,world,exploration_origin,spec,deg_to_rad(aim_deg-90.0))
		if not reason.is_empty():
			if is_instance_valid(exploration_panel):exploration_panel.open();exploration_panel.status.text=reason
			return false
	if ledger==null:return false # no career gate without shared formal ledger
	if career.attempt_serial<0 and not career.begin(STAGE):return false
	if career.stage_tire_id!=career.selected_id:return false
	spec=career.spec()
	if not career.install_ready_fitting(tire,tire.get_child(1) as Node3D if visual else null,spec,world.surface_kind(tire.position.x,tire.position.z)):
		career.cancel();return false
	_event("career_mechanical_fitting_launch",{"fitting_id":career.resolved_fitting_id(),"recordless":career.fitting_recordless(),"mass_kg":tire.mass,"inertia":LabTrace.vec(tire.inertia),"bounce":tire.physics_material_override.bounce,"friction":tire.physics_material_override.friction})
	shots_left-=1
	launch_serial+=1;sample_tick=0
	ledger.call("begin_launch")
	var speeds:=CareerLaunchProfile.speed_range(spec);power=clampf(requested_speed,speeds.x,speeds.y)
	heading=fposmod(aim_deg,360.0);var a:=deg_to_rad(heading);var dir:=Vector3(sin(a),0,-cos(a))
	tire.position.y=_seat_height(a);tire.rotation.y=atan2(-dir.z,dir.x)
	tire.freeze=false;tire.linear_velocity=dir*power;tire.angular_velocity=Vector3.UP.cross(dir)*CareerLaunchProfile.launch_spin(power,radius)
	last_position=tire.position;director.start_measurement(tire);state="RUNNING"
	_event("launch",{"id":selected_tire_id,"mass_kg":tire.mass,"radius_m":radius,"speed_mps":power,"heading":heading,"release_site":RELEASE_NAMES[release_index],"release_position":LabTrace.vec(tire.position),"shots_left":shots_left})
	return true
# Actual solver manifold, no score or scene mutation in force integration.
func _solver_target_contact(body:Node,point:Vector3,incoming:Vector3,impulse:float)->void:
	if state!="RUNNING" or not is_instance_valid(body) or impulse<=0.0:return
	var id:String=body.get_meta("target_id","")
	if id.is_empty() or hit_ids.has(id):return
	var previous:Dictionary=pending_hits.get(id,{})
	if previous.is_empty() or impulse>float(previous.impulse):pending_hits[id]={"body":body,"point":point,"incoming":incoming,"impulse":impulse}
func _apply_target_hits()->void:
	for id in pending_hits:
		var h:Dictionary=pending_hits[id]
		if not is_instance_valid(h.body) or hit_ids.has(id):continue
		var category:String=h.body.get_meta("target_category","rock")
		var speed:float=h.incoming.length()
		if bool(ledger.call("hit",id,category,speed,float(h.impulse),elapsed)):
			geographic_foley.target_contact(h.point,category,speed)
			hit_ids[id]=true;targets.mark_hit(h.body);physical_hits+=1
			var base_points:int=h.body.get_meta("base_points",350)
			stage_score+=base_points
			_event("physical_target_hit",{"id":id,"category":category,"speed_mps":speed,"normal_impulse_ns":h.impulse,"base_points":base_points,"score":stage_score,"point":[h.point.x,h.point.y,h.point.z]})
	pending_hits.clear()
func _claim()->void:
	var rewards:Dictionary=ledger.call("claim_rewards")
	for label in rewards:
		var points:int=int(rewards[label])
		if points>0:
			stage_score+=points;score_claims[label]=int(score_claims.get(label,0))+points
			_event("ledger_reward",{"label":label,"points":points,"score":stage_score})
func _pond_entered(site:int,speed:float,glancing:bool)->void:
	geographic_foley.pond_entry(Vector3(tire.position.x,world.water_surface_at(tire.position.x,tire.position.z),tire.position.z),speed)
	_event("water_entry",{"pond":site,"speed_mps":speed,"glancing":glancing})
func _snow_event(kind:String,data:Dictionary)->void:
	_event(kind,data)
	if kind=="snow_avalanche_release":snow_releases+=1
func _event(kind:String,data:Dictionary)->void:
	event_counts[kind]=int(event_counts.get(kind,0))+1
	trace.write(kind,launch_serial,data)
	# Bounded diagnostic history, full counters never discarded.
	if events.size()<4096:events.append({"event":kind,"time":elapsed,"data":data.duplicate(true)})
	if kind in ["physical_target_hit","ledger_reward"]:
		score_events.append({"event":kind,"time":elapsed,"data":data.duplicate(true)})
func _motion_failure(p:Vector3,v:Vector3,angular:Vector3)->String:
	# Never stream tiles, sample terrain, or score a nonfinite solver state.
	if not p.is_finite() or not v.is_finite() or not angular.is_finite():return "UNSTABLE"
	if world.outside_map(p):return "OFF MAP"
	return ""
func _physics_process(delta:float)->void:
	if state!="RUNNING":return
	var p:=tire.position;var v:=tire.linear_velocity
	var failure:=_motion_failure(p,v,tire.angular_velocity)
	if not failure.is_empty():
		run_rest.reset();_finish_run(failure);return
	if career.resolved_fitting_id()!="stock":career.update_rolling_fitting_grip(tire,world.surface_kind(p.x,p.z),float(spec.friction))
	world.request_chunks(p,v)
	if is_instance_valid(terrain3d_visual):terrain3d_visual.sync(p)
	# Forest visual roots must see this tick's actual complementary
	# clipmap mask, not the previous tile. Physical terrain/target order
	# remains unchanged; optional renderer owns no physics.
	targets.sync(p);landmarks.sync(p)
	for m in tire.surface_manifolds:
		if is_instance_valid(m.collider) and m.collider.is_in_group(SwissTerrain.COLLISION_GROUP):
			snow.observe(m.point,m.velocity,m.incoming,m.impulse,tire.mass,radius,float(spec.width),m.slip,m.dt)
	tarns.observe(tire,radius,delta)
	if is_instance_valid(shared_ground_sprites):
		shared_ground_sprites.note_water_contact(tarns.active_site>=0,delta)
		var existing_source:=Callable()
		if "source_ground_fx" in self:
			var local_source:Variant=get("source_ground_fx")
			if is_instance_valid(local_source) and local_source.has_method("visual_role"):existing_source=Callable(local_source,"visual_role")
		shared_ground_sprites.observe_geographic(tire,world,SwissTerrain.COLLISION_GROUP,spec,delta,existing_source)
	geographic_foley.observe_body(tire,SwissTerrain.COLLISION_GROUP,snow.kind_at,tarns.active_site>=0,STAGE,delta,Engine.time_scale<0.95)
	if is_instance_valid(route_rings):route_rings.step(last_position,p,v)
	elapsed+=delta;path_length+=last_position.distance_to(p);last_position=p;top_speed=maxf(top_speed,v.length())
	_apply_target_hits();ledger.call("observe",v.length(),path_length);_claim()
	director.sample_physics(tire,delta,true)
	sample_tick+=1
	if trace.file!=null and sample_tick%trace.stride==0:
		trace.write("sample",launch_serial,{"position":LabTrace.vec(p),"velocity":LabTrace.vec(v),"altitude_m":world.altitude_m(p.y),"radial_m":world.progress_distance(p),"bearing":world.actual_bearing(p),"destination_bearing_index":world.destination_bearing_index(p),"path_m":path_length,"score":stage_score,"hits":hit_ids.size(),"camera_position":LabTrace.vec(director.position),"director":director.telemetry(),"snow_contact":snow.snapshot(),"pond_entries":tarns.water_entries,"active_terrain_tiles":world.fine.size(),"survey_detail":world.detail_snapshot()})
	if not visual:
		director.track(world,tire,radius,delta,true)
		_sample_camera()
	if visual and rubber!=null:tire.deformation.apply(rubber)
	if run_rest.observe(tire,radius,delta,tarns.supports_rest(tire,radius)):_finish_run("RUN COMPLETE")
func _finish_run(reason:String)->void:
	geographic_foley.update_roll(0.0,false,STAGE)
	# Record unfrozen motion, not the zeroed velocity of a frozen result.
	var final_motion:=run_rest.snapshot()
	var p:=tire.position
	var v:=tire.linear_velocity
	var angular:=tire.angular_velocity
	final_motion["linear_mps"]=v.length() if v.is_finite() else null
	final_motion["rim_mps"]=angular.length()*radius if angular.is_finite() else null
	final_motion["position"]=LabTrace.vec(p) if p.is_finite() else null
	final_motion["fluid_supported"]=p.is_finite() and tarns.supports_rest(tire,radius)
	var valley:=world.valley_tag(p) if p.is_finite() else ""
	_apply_target_hits();_claim();tire.freeze=true;state=reason
	var status:Dictionary=ledger.call("snapshot")
	var hits:int=int(status.get("hit_count",0));var hit_goal:int=int(status.get("hit_goal",CareerHitLedger.hit_goal_for(STAGE)))
	_event("run_complete",{"reason":reason,"path_m":path_length,"score":stage_score,"hits":hits,"altitude":world.altitude_m(p.y) if p.is_finite() else null,"valley":valley,"ponds":tarns.visited.keys(),"final_motion":final_motion})
	# User's career rule: score + distinct genuine hits + valid normal end.
	# Reaching the physical valley is an optional additional objective/medal,
	# not a prerequisite for passing. Off-map or timeout cannot pass.
	stage_result=career.call("finish",stage_score,not valley.is_empty(),reason,false,status)
	_event("career_attempt_result",stage_result)
	if not career.exploring() and reason in ["RUN COMPLETE","OFF MAP"]:auto_return_remaining=3.0
func retry()->bool:
	if career.exploring():return explore_ready()
	if state in ["READY","RUNNING","LOCKED","EQUIP UNAVAILABLE"] or bool(stage_result.get("passed",false)):return false
	if shots_left<=0:
		shots_left=5
		ledger.call("refill")
		_event("career_volley_refill",{"shots_left":shots_left,"score":stage_score,"hits":hit_ids.size()})
	_reset_tire();return true
func prepare_navigation_departure(reload:=false)->void:
	# The authoritative same CareerRuntime travels in memory. An active
	# abandoned launch is canceled; no score or award is manufactured.
	career.cancel()
	if reload:
		get_tree().set_meta(CARRY_IN_RUNTIME,career)
	elif not career.exploring():
		get_tree().set_meta(CARRY_OUT_RUNTIME,career)
		var return_stage:=career.progress.recommended_stage(career.mode)
		get_tree().set_meta(CARRY_OUT_STAGE,clampi(return_stage,0,3))
func return_to_career()->void:
	if career.exploring():
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return
	if handoff_pending:return
	_native_swiss_before_hide()
	handoff_pending=true
	prepare_navigation_departure(false)
	get_tree().call_deferred("change_scene_to_file","res://scenes/descent_next_gen.tscn")
func _sample_camera()->void:
	camera_samples+=1
	if director.is_position_in_frustum(tire.position):framed_samples+=1
	minimum_camera_clearance=minf(minimum_camera_clearance,director.position.y-world.height(director.position.x,director.position.z))
func _process(delta:float)->void:
	if auto_return_remaining>=0.0:
		auto_return_remaining-=delta
		if auto_return_remaining<=0.0:
			auto_return_remaining=-1.0
			if bool(stage_result.get("passed",false)):return_to_career();return
			else:retry()
	if state=="READY" and is_instance_valid(tire):
		world.prefetch_near(tire.position)
		if career.exploring() and exploration_origin.is_finite():
			tire.position.y=_seat_height(deg_to_rad(heading));tire.rotation.y=atan2(cos(deg_to_rad(heading)),sin(deg_to_rad(heading)))
	_refresh_touch_career_controls()
	if not visual or not is_instance_valid(tire):return
	if state=="READY":
		var a:=deg_to_rad(heading);var aim:=Vector3(sin(a),0,-cos(a))
		director.ready_ground_view(world,tire,radius,delta/maxf(Engine.time_scale,.01),aim)
	else:director.track(world,tire,radius,delta/maxf(Engine.time_scale,.01),state=="RUNNING")
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(delta/maxf(Engine.time_scale,.01),director.optic.profile if state=="RUNNING" else "LAUNCH_WIDE",director,self,world)
	if state=="RUNNING":_sample_camera()
	if is_instance_valid(hud):
		var d:Dictionary=director.telemetry()
		if state=="READY":d.altitude_m=world.altitude_m(tire.position.y)
		hud.refresh(d)
		hud.title.text="SWISS ALPS  /  "+str(director.telemetry().get("camera","SUMMIT"))
		hud.status.text="%s   ·   %s   ·   PONDS %d   ·   © swisstopo / Copernicus DEM"%["FREE LAUNCH" if career.exploring() and exploration_origin.is_finite() else RELEASE_NAMES[release_index],["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(heading/45.),8)] if state=="READY" else "%d°"%roundi(world.actual_bearing(tire.position)),tarns.visited.size()]
	if controls!=null and not career.exploring():
		var desktop_hint:="Q/E ridge seat  A/D aim  W/S power  SPACE release  R clean reset  C camera  G career  |  Career selection honors earned profile"
		var touch_hint:="TOUCH ACTIONS: CAMERA / PAUSE" if state=="RUNNING" else "TOUCH ACTIONS: CAMERA / RETRY / RETURN TO CAREER"
		if state=="READY" and is_instance_valid(career_touch_launch_panel) and career_touch_launch_panel.visible and not career_touch_launch_panel.launch_button.disabled:touch_hint="CHOOSE RIDGE · SET AIM/POWER · TAP LAUNCH · TOUCH ACTIONS: CAMERA / RETRY"
		controls.text="%s  •  %s  •  %.1f m/s  •  %.0f°  •  Score %d / %d  •  Hits %d / %d  •  Throws %d\n%s"%[state,selected_tire_id,power,heading,stage_score,CareerProgress.target_for(STAGE),hit_ids.size(),CareerHitLedger.hit_goal_for(STAGE),shots_left,TouchCopyReview.label(desktop_hint,touch_hint)]
	if controls!=null and not career.exploring() and is_instance_valid(route_rings):controls.text+="  |  "+route_rings.status()
	if career.exploring() and controls!=null:
		controls.text="FREE EXPLORATION  •  SWISS ALPS  •  "+state+"\n"+TouchCopyReview.label("F7 MAP  •  NO CAREER RECORD","TOUCH ACTIONS: CAMERA / PAUSE  •  NO CAREER RECORD" if state=="RUNNING" else "TOUCH ACTIONS: FREE EXPLORE MAP  •  NO CAREER RECORD")
		if is_instance_valid(exploration_launch_panel):
			hud.reserve_bottom(exploration_launch_panel.size.y+12.0 if exploration_launch_panel.visible else 0.0)
			exploration_launch_panel.reflect(state,heading,power,CareerLaunchProfile.speed_range(spec),true,stage_score,hit_ids.size(),shots_left,false)
			exploration_launch_panel.summary.text="SESSION POINTS %d  •  HITS %d"%[stage_score,hit_ids.size()]
			var touch_explore_tip:="TOUCH ACTIONS: CAMERA / PAUSE  ·  NO CAREER RECORDS" if state=="RUNNING" else "MAP  ·  NO LAUNCH AVAILABLE  ·  NO CAREER RECORDS"
			if state=="READY" and not exploration_launch_panel.launch_button.disabled:
				touch_explore_tip="CLOSE MAP TO SET AIM/POWER  ·  NO CAREER RECORDS" if is_instance_valid(exploration_panel) and exploration_panel.visible else "MAP  ·  SET AIM/POWER  ·  TAP LAUNCH  ·  NO CAREER RECORDS"
			elif state not in ["READY","RUNNING","LOCKED","EQUIP UNAVAILABLE"] and not exploration_launch_panel.launch_button.disabled:touch_explore_tip="TAP CONTINUE TO RETURN READY  ·  MAP  ·  NO CAREER RECORDS"
			exploration_launch_panel.tip.text=TouchCopyReview.label("F7 map placement  ·  A/D aim  ·  W/S power  ·  SPACE release  ·  no career records",touch_explore_tip)
			exploration_launch_panel.garage_button.text=TouchCopyReview.label("MAP [F7]","MAP")
			if TouchCopyReview.active():exploration_launch_panel.reset_button.text="RETURN TO READY"
func _build_touch_career_controls()->void:
	if is_instance_valid(career_touch_launch_panel):return
	# Keep the original desktop controls/callbacks. Only the opted-in
	# touch Career session replaces their visible keyboard-only layout.
	if is_instance_valid(controls):controls.hide()
	if is_instance_valid(tire_picker):tire_picker.hide()
	var layer:=CanvasLayer.new();layer.layer=5;add_child(layer)
	career_touch_launch_panel=SwissCareerTouchLaunchPanel.new()
	var navigation:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(navigation) and navigation.native_safe_review_requested():
		# One exact native safe interior. Full-screen render, old HUD and
		# CanvasLayer remain unchanged; no second offset authority.
		native_swiss_outer=Control.new();native_swiss_outer.name="NativeSwissFullHUDRoot"
		native_swiss_outer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		layer.add_child(native_swiss_outer)
		native_swiss_outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		native_swiss_interior=Control.new();native_swiss_interior.name="NativeSwissLaunchSafeInterior"
		native_swiss_interior.mouse_filter=Control.MOUSE_FILTER_IGNORE
		native_swiss_outer.add_child(native_swiss_interior)
		native_swiss_interior.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		native_swiss_interior.add_child(career_touch_launch_panel)
		career_touch_launch_panel.set_native_safe_parent(native_swiss_interior)
	else:layer.add_child(career_touch_launch_panel)
	career_touch_launch_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	career_touch_launch_panel.layout_for_viewport()
	career_touch_launch_panel.set_releases(RELEASE_NAMES,release_index)
	career_touch_launch_panel.set_tires(career.progress.available_tires_for_mode(career.mode),career.selected_id)
	career_touch_launch_panel.requested_release.connect(func(index:int):
		if handoff_pending or career.exploring():return
		select_release(index)
		_refresh_touch_career_controls())
	career_touch_launch_panel.requested_tire.connect(func(id:String):
		if handoff_pending or career.exploring():return
		if not choose_tire(id):_refresh_picker()
		_refresh_touch_career_controls())
	career_touch_launch_panel.requested_heading.connect(func(value:float):
		if handoff_pending or career.exploring():return
		if state=="READY":heading=fposmod(value,360.0)
		_refresh_touch_career_controls())
	career_touch_launch_panel.requested_power.connect(func(value:float):
		if handoff_pending or career.exploring():return
		if state=="READY" and not spec.is_empty():
			var speeds:=CareerLaunchProfile.speed_range(spec)
			power=clampf(value,speeds.x,speeds.y)
		_refresh_touch_career_controls())
	career_touch_launch_panel.primary_pressed.connect(_touch_career_primary)
	career_touch_launch_panel.return_pressed.connect(func():
		if state!="RUNNING" and not handoff_pending:return_to_career())
	_refresh_touch_career_controls()
	if is_instance_valid(native_swiss_interior):_configure_native_swiss_ui.call_deferred()

func _configure_native_swiss_ui()->void:
	if not is_instance_valid(native_swiss_interior) or not is_instance_valid(career_touch_launch_panel):return
	var navigation:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(navigation):navigation.configure_native_swiss_ui(self,native_swiss_interior,native_swiss_outer,career_touch_launch_panel)

func _native_swiss_before_hide()->void:
	if not is_instance_valid(native_swiss_interior) or not is_instance_valid(career_touch_launch_panel):return
	var navigation:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(navigation):navigation.native_swiss_panel_before_hide(self,career_touch_launch_panel)

func _native_swiss_opened()->void:
	if not is_instance_valid(native_swiss_interior) or not is_instance_valid(career_touch_launch_panel):return
	var navigation:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(navigation):navigation.native_swiss_panel_opened(self,career_touch_launch_panel)

func native_swiss_launch_minimum()->Vector2:
	return career_touch_launch_panel.native_safe_minimum() if is_instance_valid(career_touch_launch_panel) else Vector2(INF,INF)

func _touch_career_primary()->void:
	if not is_instance_valid(career_touch_launch_panel) or career.exploring() or handoff_pending:return
	if state=="READY":launch(power,heading)
	elif state not in ["RUNNING","LOCKED","EQUIP UNAVAILABLE"]:
		auto_return_remaining=-1.0
		if stage_result.get("passed",false):return_to_career()
		else:retry()
	_refresh_touch_career_controls()

func _refresh_touch_career_controls()->void:
	if not is_instance_valid(career_touch_launch_panel):return
	if career.exploring():
		if career_touch_launch_panel.visible:_native_swiss_before_hide()
		career_touch_launch_panel.hide()
		return
	var was_visible:=career_touch_launch_panel.visible
	var will_show:=state!="RUNNING" and not handoff_pending
	if was_visible and not will_show:_native_swiss_before_hide()
	var speeds:=CareerLaunchProfile.speed_range(spec) if not spec.is_empty() else Vector2(0,1)
	career_touch_launch_panel.reflect(state,heading,power,speeds,release_index,career.attempt_serial>=0,stage_score,CareerProgress.target_for(STAGE),hit_ids.size(),CareerHitLedger.hit_goal_for(STAGE),shots_left,bool(stage_result.get("passed",false)),handoff_pending)
	if not was_visible and career_touch_launch_panel.visible:_native_swiss_opened()
	if is_instance_valid(hud):
		var reserve:=0.0
		if career_touch_launch_panel.visible:
			reserve=career_touch_launch_panel.size.y+12.0
			if is_instance_valid(native_swiss_interior):
				reserve=maxf(0.0,get_viewport().get_visible_rect().end.y-career_touch_launch_panel.get_global_rect().position.y)
		hud.reserve_bottom(reserve)

func _build_exploration_controls()->void:
	if is_instance_valid(tire_picker):tire_picker.hide()
	var layer:=CanvasLayer.new();layer.layer=5;add_child(layer);exploration_launch_panel=EverestLaunchPanel.new();layer.add_child(exploration_launch_panel)
	exploration_launch_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);exploration_launch_panel.offset_left=20;exploration_launch_panel.offset_right=-20;exploration_launch_panel.offset_top=-184;exploration_launch_panel.offset_bottom=-14
	exploration_launch_panel.set_tires(career.progress.available_tires_for_mode(career.mode),career.selected_id)
	exploration_launch_panel.requested_heading.connect(func(v):if state=="READY":heading=fposmod(v,360.))
	exploration_launch_panel.requested_power.connect(func(v):if state=="READY":power=clampf(v,CareerLaunchProfile.speed_range(spec).x,CareerLaunchProfile.speed_range(spec).y))
	exploration_launch_panel.primary_pressed.connect(func():
		if state=="READY":launch(power,heading)
		else:explore_ready())
	exploration_launch_panel.garage_pressed.connect(func():exploration_panel.open())
	exploration_launch_panel.camera_pressed.connect(func():director.cycle_camera())
	exploration_launch_panel.reset_pressed.connect(func():explore_ready())
func _controls()->void:
	var layer:=CanvasLayer.new();add_child(layer);controls=Label.new();controls.position=Vector2(20,18);controls.add_theme_font_size_override("font_size",18);controls.add_theme_constant_override("outline_size",8);controls.add_theme_color_override("font_outline_color",Color.BLACK);layer.add_child(controls)
	tire_picker=OptionButton.new();tire_picker.position=Vector2(20,80);layer.add_child(tire_picker);tire_picker.item_selected.connect(func(i):choose_tire(str(tire_picker.get_item_metadata(i))))
func _refresh_picker()->void:
	if tire_picker!=null:
		tire_picker.clear()
		for id in career.progress.available_tires_for_mode(career.mode):
			var i:=CareerProgress.TIRE_IDS.find(id);tire_picker.add_item(CareerProgress.TIRE_LABELS[i]);tire_picker.set_item_metadata(tire_picker.item_count-1,id)
			if id==selected_tire_id:tire_picker.select(tire_picker.item_count-1)
	if is_instance_valid(career_touch_launch_panel):
		career_touch_launch_panel.set_tires(career.progress.available_tires_for_mode(career.mode),career.selected_id)
		_refresh_touch_career_controls()
func _unhandled_input(event:InputEvent)->void:
	if _exploration_keys(event):return
	if not event is InputEventKey or not event.pressed:return
	match event.keycode:
		KEY_Q:select_release(release_index-1)
		KEY_E:select_release(release_index+1)
		KEY_A:heading=fposmod(heading-5,360.0)
		KEY_D:heading=fposmod(heading+5,360.0)
		KEY_W:power+=0.5
		KEY_S:power-=0.5
		KEY_SPACE:
			if career.exploring() and state!="READY":explore_ready()
			else:launch(power,heading)
		KEY_R:
			if career.exploring():explore_ready()
			else:_setup_stage()
		KEY_C:director.cycle_camera()
		KEY_L:
			if not event.echo and is_instance_valid(lens_fx):lens_fx.toggle_scene()
			get_viewport().set_input_as_handled()
		KEY_G:
			if state!="RUNNING":return_to_career()
func _exit_tree()->void:
	if is_instance_valid(native_swiss_interior):
		var navigation:Variant=get_node_or_null("/root/ModeNavigation")
		if is_instance_valid(navigation):navigation.retire_native_swiss_ui(self)
	trace.close()
func _lighting()->void:
	var environment:=Environment.new();var sky:=Sky.new()
	var pano:=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	if WebProfile.compatibility():
		var pm:=PanoramaSkyMaterial.new();pm.panorama=pano;sky.sky_material=pm
	else:
		var calibrated:=ShaderMaterial.new();calibrated.shader=preload("res://shaders/outdoor_sky.gdshader");calibrated.set_shader_parameter("panorama",pano);sky.sky_material=calibrated
	sky.radiance_size=Sky.RADIANCE_SIZE_128;sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	environment.sky=sky;environment.background_mode=Environment.BG_SKY
	environment.background_intensity=13000.0;environment.background_energy_multiplier=1.;environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;environment.ambient_light_energy=.90;environment.ambient_light_sky_contribution=1.0
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX;environment.tonemap_exposure=1.0
	environment.fog_enabled=true;environment.fog_light_color=Color("#a6c8ed");environment.fog_density=.00010;environment.fog_sky_affect=.025;environment.fog_sun_scatter=.10
	var en:=WorldEnvironment.new();en.environment=environment;exposure=CameraAttributesPhysical.new();exposure.exposure_aperture=8.0;exposure.exposure_shutter_speed=400;exposure.exposure_sensitivity=100;en.camera_attributes=exposure;add_child(en)
	var sun:=DirectionalLight3D.new();sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP)
	sun.light_intensity_lux=82500;sun.light_temperature=6500;sun.light_angular_distance=.53;sun.shadow_enabled=true
	sun.directional_shadow_max_distance=320;sun.shadow_bias=.046;sun.shadow_normal_bias=.43;sun.shadow_contact_shadows_allow=true;add_child(sun)
	WebProfile.apply_environment(en,Color("#bdd0df"),.32)
	WebProfile.apply_sun(sun,Color("#f1f3eb"),.85)
	if WebProfile.compatibility():
		environment.tonemap_exposure=.82;environment.background_energy_multiplier=1.0
	if "--baseline-swiss-visual" not in OS.get_cmdline_user_args():
		SwissVisualCalibration.apply(en,sun,exposure,WebProfile.compatibility(),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
		DesktopVisualQuality.install_surveyed(self,en,sun,STAGE)
	if WebProfile.compatibility() and not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):exposure=null

func _exploration_start()->Vector3:
	if career.exploring() and exploration_origin.is_finite():return Vector3(exploration_origin.x,FreeExplorePlacement.ground(world,exploration_origin),exploration_origin.y)
	return world.summit_position()
func explore_stage_index()->int:return STAGE
func explore_ready()->bool:
	if not career.exploring() or state in ["RUNNING","LOCKED","EQUIP UNAVAILABLE"]:return false
	if state!="READY":
		career.start_stage();stage_score=0;shots_left=5;hit_ids.clear();pending_hits.clear();score_claims.clear();score_events.clear();stage_result.clear();ledger.call("reset",STAGE);_reset_tire()
	return state=="READY"
func explore_switch_stage(index:int)->void:
	if not career.exploring() or state=="RUNNING" or index==STAGE or not career.progress.stage_available(index,career.mode) or handoff_pending:return
	handoff_pending=true;career.cancel();get_tree().set_meta(FreeExplorePlacement.RUNTIME_META,career);get_tree().set_meta(FreeExplorePlacement.STAGE_META,index)
	get_tree().call_deferred("change_scene_to_file",FreeExplorePlacement.SCENE)
func explore_place(point:Vector2,id:String)->Dictionary:
	if not career.exploring() or state!="READY" or not career.progress.can_select_tire_for_mode(id,career.mode):return {"ok":false,"reason":"Exploration placement unavailable."}
	var checked:=await FreeExplorePlacement.validate(self,world,point,CareerTireArt.lookup(id),deg_to_rad(heading-90.0))
	if not checked.get("ok",false):return checked
	if not career.select(CareerProgress.TIRE_IDS.find(id)):return {"ok":false,"reason":"Unable to select this tire."}
	selected_tire_id=id;exploration_origin=point;exploration_seat=checked.position;_reset_tire();_refresh_picker()
	if is_instance_valid(exploration_launch_panel):exploration_launch_panel.set_tires(career.progress.available_tires_for_mode(career.mode),career.selected_id)
	_event("exploration_placement",{"stage":STAGE,"position":LabTrace.vec(tire.position),"ground_y":checked.ground_y,"normal_y":checked.normal_y,"tire_id":id,"career_recorded":false})
	return checked
func _exploration_keys(e:InputEvent)->bool:
	if not career.exploring() or not is_instance_valid(exploration_panel):return false
	if exploration_panel.visible and e is InputEventKey:
		if e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_F7]:exploration_panel.close();get_viewport().set_input_as_handled()
		return true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F7:
		exploration_panel.open();get_viewport().set_input_as_handled();return true
	return false

func touch_review_actions()->Dictionary:
	var actions:Dictionary={"camera":"CHANGE CAMERA","retry":"RETRY CURRENT RUN"}
	if state!="RUNNING":
		actions["garage"]="RETURN TO CAREER"
		if career.exploring():actions["map"]="FREE EXPLORE MAP"

	return actions

func touch_review_action(action:String)->void:
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not touch_review_actions().has(action):return
	match action:
		"camera":director.cycle_camera()
		"retry":
			if career.exploring():explore_ready()
			else:_setup_stage()
		"garage":return_to_career()
		"map":
			if is_instance_valid(exploration_panel):exploration_panel.open()

