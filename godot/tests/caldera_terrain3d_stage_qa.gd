extends SceneTree
# Actual next-generation career world uses optional bridge, camera hook and
# original collision after a legal launch. Eligibility fixture only.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual unlocked Caldera career stage")
	await ticks(6);g._select_tire(5);g.slow_enabled=false
	var bridge:CalderaTerrain3DBridge=g.world.caldera_clipmap
	check(is_instance_valid(bridge),"actual MountainWorld instantiated optional bridge seam")
	if not ClassDB.class_exists("Terrain3D"):
		check(not bridge.enabled and g.world.ground_material.get_shader_parameter("caldera_clip_enabled")!=true,"default no-addon fallback keeps actual scene")
		print("CALDERA CLIPMAP STAGE QA ",checks," checks, ",failures," failures");quit(failures);return
	check(bridge.enabled and bridge.terrain.collision.mode==0,"actual stage native extension active, visual-only collision exclusion")
	var start:Vector3=g.tire.position
	check(not bridge.uses_plugin_visual(Vector2(start.x,start.z)),"actual released tire is on original visible collision geometry")
	g.aim_slider.value=270.;g.power_slider.value=g.power_slider.max_value;g.launch()
	await ticks(120)
	check(g.tire.position.distance_to(start)>1.0,"actual legal release moves under original physics")
	var p:Vector3=g.tire.position
	check(not bridge.uses_plugin_visual(Vector2(p.x,p.z)),"actual moving subject retains physical local rendering")
	var collision_y:float=g.world.surface_fx_height(p.x,p.z)
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,collision_y+8,p.z),Vector3(p.x,collision_y-8,p.z),1)
	query.exclude=[g.tire.get_rid()]
	var hit:=root.world_3d.direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and absf(hit.position.y-collision_y)<.035,"actual moving stage Jolt ray still aligned to authoritative terrain")
	print("CALDERA CLIPMAP STAGE QA ",checks," checks, ",failures," failures, real tire displacement ",p.distance_to(start));quit(failures)
