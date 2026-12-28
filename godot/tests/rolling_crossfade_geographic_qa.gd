extends SceneTree
# Actual small Jolt floor/contact verifier for optional two-loop Foley.
# No world or audition; only actual material contact routing and state.
var checks:=0
var failures:=0
var sound:Node3D
var kind:="POWDER"
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func surface(_point:Vector3)->String:return kind
func run()->void:
	var adapter_path:="res://scripts/geographic_foley.gd"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--foley-script="):adapter_path=arg.trim_prefix("--foley-script=")
	sound=load(adapter_path).new();root.add_child(sound);sound.reset_contact(4)
	check(sound.rolling_fade!=null and is_instance_valid(sound.roll_secondary),"actual optional two-slot audio adapter enabled")
	check(sound.recorded_bank_count==19 and sound.voices.size()==12,"existing licensed recorded bank and bounded spatial voice pool")
	check(sound.roll.bus=="Rolling" and sound.wind.bus=="Ambience" and sound.voices[0].bus=="Impact","existing volume buses shared with settings")
	check(sound.active_bed=="alpine","Swiss alpine bank")
	var floor:=StaticBody3D.new();floor.add_to_group("qa_actual_terrain");root.add_child(floor)
	var floor_shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(32,1,32);floor_shape.shape=box;floor.add_child(floor_shape);floor.position.y=-0.5
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	root.add_child(tire);tire.position=Vector3(0,2.1,0);tire.linear_velocity=Vector3(2,0,0)
	var contact_frames:=0;var quiet_air_frames:=0
	for i in 180:
		await physics_frame
		sound.observe_body(tire,"qa_actual_terrain",surface,false,4,1.0/120.0,false)
		if not tire.surface_manifolds.is_empty():contact_frames+=1
		elif sound.roll.volume_db<=-75 and sound.roll_secondary.volume_db<=-75:quiet_air_frames+=1
	check(quiet_air_frames>=15 and contact_frames>30,"real Jolt drop: silent airborne rolling and actual terrain manifold")
	check(sound.landings==1 and sound.audio_events==1 and sound.last_landing_power>=1.2,"actual landing one cue, no repeated resting contact spam")
	check(sound.output_surface=="POWDER" and sound.rolling_fade.desired=="POWDER" and sound.rolling_fade.assigned.has("POWDER"),"actual contact routes powder rolling stream")
	print("JOLT audio evidence contact_frames=",contact_frames," airborne_frames=",quiet_air_frames," landing_power=",sound.last_landing_power)
	kind="ICE"
	for i in 8:
		await physics_frame;sound.observe_body(tire,"qa_actual_terrain",surface,false,4,1.0/120.0,true)
	check(sound.output_surface=="ICE" and sound.rolling_fade.desired=="ICE" and sound.roll.pitch_scale==sound.roll_secondary.pitch_scale,"ice contact transitions and slow pitch")
	kind="ROCK"
	for i in 8:
		await physics_frame;sound.observe_body(tire,"qa_actual_terrain",surface,false,5,1.0/120.0,false)
	check(sound.output_surface=="BASALT" and sound.active_bed=="gale","Everest rock and gale region mapping")
	var before:int=sound.audio_events
	sound.pond_entry(tire.position,12.0)
	sound.observe_body(tire,"qa_actual_terrain",surface,true,4,1.0/120.0,false)
	check(sound.water_entries==1 and sound.audio_events==before+1 and sound.output_surface=="WATER","single explicit pond entry cue and wet rolling bank; no fabricated skip")
	sound.target_contact(tire.position,"ski_crate",10.0)
	check(sound.last_target_material=="wood" and sound.audio_events==before+3,"crate uses two wood material layers")
	sound.target_contact(tire.position,"ice",10.0)
	check(sound.last_target_material=="stone" and sound.audio_events==before+5,"ice target uses hard-contact material layers")
	sound.reset_contact(5)
	check(sound.roll.volume_db<=-75 and sound.roll_secondary.volume_db<=-75 and sound.wind.volume_db<=-75 and sound.landings==0 and sound.water_entries==0,"READY reset clears transient state and movement audio")
	sound.muted=true;sound.observe_body(tire,"qa_actual_terrain",surface,false,5,1.0/120.0,false)
	check(sound.roll.volume_db<=-75 and sound.roll_secondary.volume_db<=-75 and sound.wind.volume_db<=-75 and sound.ambience.volume_db<=-75,"muted layers remain silent")
	check(sound.rolling_fade.unsafe_replacements==0,"actual contact adapter never replaces an audible loop")
	print("GEOGRAPHIC CROSSFADE QA ",checks," assertions, ",failures," failures")
	quit(1 if failures>0 else 0)
