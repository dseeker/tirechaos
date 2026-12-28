extends SceneTree
# Compact real Jolt fixture using production target field spawn and geographic
# stage acceptance/ledger methods. No full map, profile, rendering or audio audition.
const Cue=preload("res://scripts/geographic_material_cue.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const Everest=preload("res://scripts/everest/everest_nextgen_stage.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print("PASS " if ok else "FAIL ",label)
func run()->void:
	var sound=preload("res://scripts/geographic_foley.gd").new();root.add_child(sound)
	var sw:=SwissTerrain.new();root.add_child(sw)
	var ev:=EverestTerrain.new();root.add_child(ev)
	var swiss_field:=SwissTargetField.new();swiss_field.world=sw;root.add_child(swiss_field)
	var everest_field:=EverestTargetField.new();everest_field.world=ev;root.add_child(everest_field)
	var swiss=Swiss.new();swiss.targets=swiss_field
	var everest=Everest.new();everest.targets=everest_field
	var dir:=EverestScaleDirector.new();root.add_child(dir);dir.formation_enabled=true;everest.director=dir
	var cases:=[
		["swiss_wood",swiss,swiss_field,"ski_crate","","wood","wood",.0],
		["swiss_metal",swiss,swiss_field,"resort_barrel","","metal","stone",.0],
		["swiss_stone",swiss,swiss_field,"rock","","stone","stone",.0],
		["everest_mixed_metal",everest,everest_field,"crate","oxygen_rack","metal","wood",.45],
		["everest_unknown",everest,everest_field,"crate","expedition_duffel","","wood",.36]
	]
	for c in cases:
		await run_case(c,sound)
	swiss.free();everest.free()
	print("GEOGRAPHIC MATERIAL CUE QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)
func run_case(c:Array,sound:Node)->void:
	var id:String=c[0];var stage:Node=c[1];var field:Node=c[2];var category:String=c[3]
	var body:RigidBody3D=field._spawn({"id":id,"category":category,"radius":.65,"mass":14.0,"position":Vector2.ZERO,"recipe":c[4]})
	# Authored production geometry and mass; relocate entire unchanged body to
	# isolated test space and launch once with normal rigid initial conditions.
	body.transform=Transform3D(Basis.IDENTITY,Vector3(0,20,0));body.freeze=false;body.gravity_scale=0.0
	stage.geographic_foley=sound;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4 if stage is Swiss else 5);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=0.5
	stage.hit_ids.clear();stage.pending_hits.clear();stage.stage_score=0;stage.physical_hits=0;stage.score_events.clear()
	sound.reset_contact(4 if stage is Swiss else 5)
	var before:int=sound.audio_events
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16;tire.gravity_scale=0.;tire.collision_layer=1;tire.collision_mask=2;tire.continuous_cd=true
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	var witnesses:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse,shape_index=-1):
		if stage is Swiss:stage._solver_target_contact(hit_body,point,incoming,impulse,shape_index)
		else:stage._solver_target_contact(hit_body,point,incoming,impulse,"tire",shape_index)
		witnesses.append({"shape_index":shape_index,"role":Cue.resolve(hit_body,shape_index),"impulse":impulse,"point":point,"incoming":incoming})
	stage.tire=tire
	root.add_child(tire);tire.position=Vector3(-3.0,20.0+float(c[7]),0);tire.linear_velocity=Vector3(9,0,0)
	var accepted:Dictionary={};var peak:=0.0
	for i in 100:
		await physics_frame
		if not stage.pending_hits.is_empty() and accepted.is_empty():accepted=stage.pending_hits[id].duplicate()
		stage._apply_target_hits()
		peak=maxf(peak,body.linear_velocity.length())
	var expected:String=c[5] if Cue.allowed() and not str(c[5]).is_empty() else c[6]
	check(not witnesses.is_empty() and not accepted.is_empty() and stage.physical_hits==1 and stage.ledger.hits.size()==1,id+" actual collision accepted exactly once")
	check(sound.target_hits==1 and sound.audio_events==before+2 and sound.last_target_material==expected,id+" expected existing two-layer cue "+expected)
	check(field.struck.has(id) and stage.stage_score==int(body.get_meta("base_points")) and peak>0.1,id+" real momentum and exact retirement/base score")
	check(Cue.resolve(body,-1)=="" and Cue.resolve(body,9999)=="",id+" invalid shape index fallback")
	if not accepted.is_empty():
		check(str(accepted.material)==(str(c[5]) if Cue.allowed() else ""),id+" accepted strongest actual component witness, no speculative role")
		print("GEOCUE ",JSON.stringify({"id":id,"role":accepted.material,"cue":sound.last_target_material,"points":stage.stage_score,"point":str(accepted.point),"incoming":str(accepted.incoming),"impulse":accepted.impulse,"peak":peak,"body_position":str(body.position),"body_velocity":str(body.linear_velocity),"tire_position":str(tire.position),"tire_velocity":str(tire.linear_velocity),"hits":stage.physical_hits,"audio_count":sound.audio_events-before,"manifolds":witnesses.size()}))
	tire.everest_target_contact_sink=Callable();tire.queue_free();body.queue_free()
	await process_frame
