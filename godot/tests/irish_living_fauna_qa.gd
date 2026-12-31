extends SceneTree
## Actual game READY and ordinary running world fauna. No injected tire pose,
## physical bird, score or collider changes. Native inspection only if present.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _physical(world:MountainWorld)->Dictionary:
	var ids:=PackedStringArray()
	for bird:LivingBird in world.birds:ids.append(bird.bird_id)
	ids.sort()
	var animals:=PackedStringArray()
	for animal in world.wildlife:animals.append(str(animal.name))
	animals.sort()
	return {"birds":Array(ids),"animals":Array(animals)}
func _insects(meadow:IrishLivingMeadow)->Dictionary:
	var result:Dictionary={}
	for row in meadow.live.values():
		for b:IrishMeadowButterfly in row.insects:
			result[str(b.name)]={"anchor":b.anchor,"position":b.position,"wing":b.wings[0].rotation.z,"clock":b.pose_clock,"node":b}
	return result
func _birds(meadow:IrishLivingMeadow)->Dictionary:
	var result:Dictionary={}
	for bird:LivingBird in meadow.birds:
		var bone:=Quaternion.IDENTITY
		if is_instance_valid(bird.bird_skeleton) and bird.bird_skeleton.get_bone_count()>1:bone=bird.bird_skeleton.get_bone_pose_rotation(1)
		result[bird.bird_id]={"anchor":bird.anchor,"position":bird.position,"wing":bird.wings[0].rotation.x,"clip":bird.bird_clip_time,"bone":bone,"node":bird,"imported":is_instance_valid(bird.bird_skeleton)}
	return result
func run()->void:
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_meadow_living_fauna_review")
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and expected==meadow.richer_fauna,"actual ordinary READY and independent visual fauna flag")
	var before:Vector3=game.tire.global_position;var physical:=_physical(world);var old_insects:=_insects(meadow);var old_birds:=_birds(meadow);var flower_matches:=0;var actual_dry:=0;var source_errors:=0;var flock_ids:=0
	if expected:
		for key:Vector2i in meadow.live:
			var flowers:Array=meadow._cell_plan(key).flowers
			for b:IrishMeadowButterfly in meadow.live[key].insects:
				if b.anchor in flowers:flower_matches+=1
				if not world.in_lake(b.anchor.x,b.anchor.y):actual_dry+=1
				if not String(b.name).begins_with("Pollinator_"):source_errors+=1
		for key:Vector2i in meadow.scenic_flocks:
			var row:Dictionary=meadow.scenic_flock_candidates[key]
			for bird:LivingBird in meadow.scenic_flocks[key]:
				if bird.bird_id in physical.birds or world.birds.has(bird) or world.in_lake(bird.anchor.x,bird.anchor.z):source_errors+=1
				if Vector2(bird.anchor.x,bird.anchor.z).distance_to(row.p)>4.0 or bird.altitude<7.5:source_errors+=1
				for phys:LivingBird in world.birds:
					if Vector2(bird.anchor.x,bird.anchor.z).distance_to(Vector2(phys.anchor.x,phys.anchor.z))<32.0:source_errors+=1
				flock_ids+=1
		ck(old_insects.size()>=4 and old_insects.size()==flower_matches and actual_dry==flower_matches and source_errors==0,"actual distinct real source flower anchors, dry pollinators, no physical overlap")
		ck(meadow.scenic_flocks.size()>=1 and flock_ids==old_birds.size() and old_birds.size()>=3,"actual fixed-world scenic flock and stable IDs")
	else:ck(meadow.scenic_flocks.is_empty(),"stock/negative original scenic source retained")
	# Existing ordinary READY process updates the living landscape in real game
	# scene. Advance actual engine frames, no synthetic clock injection.
	for i in 120:await physics_frame
	var new_insects:=_insects(meadow);var new_birds:=_birds(meadow);var insect_moved:=0;var bird_moved:=0;var imported_moved:=0;var stable:=0
	for id in old_insects:
		if not new_insects.has(id):continue
		var a:Dictionary=old_insects[id];var b:Dictionary=new_insects[id]
		if a.anchor==b.anchor and Vector3(a.position).distance_to(b.position)>.04 and absf(float(a.wing)-float(b.wing))>.015:insect_moved+=1
	for id in old_birds:
		if not new_birds.has(id):continue
		var a:Dictionary=old_birds[id];var b:Dictionary=new_birds[id]
		if a.anchor==b.anchor:stable+=1
		if Vector3(a.position).distance_to(b.position)>.10 and absf(float(a.wing)-float(b.wing))>.01:bird_moved+=1
		if a.imported and b.imported and absf(float(a.clip)-float(b.clip))>.001:imported_moved+=1
	ck(insect_moved>=1 and bird_moved>=1,"actual animated insect wing and body, bird wing and flight displacement")
	if expected:ck(stable==old_birds.size() and imported_moved>=1,"actual fixed source bird anchor and imported animated fly clip")
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty() and _physical(world)==physical,"actual READY living scenery leaves tire, score, original physical fauna IDs unchanged")
	print("IRISH_LIVING_FAUNA_QA "+JSON.stringify({"expected":expected,"real_insect_count":old_insects.size(),"actual_flower_anchors":flower_matches,"actual_dry_anchors":actual_dry,"actual_scenic_count":old_birds.size(),"actual_flocks":meadow.scenic_flocks.size(),"actual_stable_bird_ids":stable,"actual_insect_motion":insect_moved,"actual_bird_motion":bird_moved,"actual_imported_bird_animation":imported_moved,"source_errors":source_errors,"physical":physical,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
