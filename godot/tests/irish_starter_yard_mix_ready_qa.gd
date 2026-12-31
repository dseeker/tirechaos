extends SceneTree
## Actual ordinary READY source material/geometry witness only.
## No launch, score/position injection, solver callback or target mutation.
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func original_snapshot()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for node in game.world.targets.get_children():
		var t:=node as DescentTarget
		if t==null or t.target_id.begins_with("B0-STARTER-YARD-"):continue
		var shapes:Array[Dictionary]=[]
		for child in t.find_children("*","CollisionShape3D",true,false):
			var c:=child as CollisionShape3D
			if c==null or c.disabled or c.shape==null:continue
			var owner:=c.get_parent() as CollisionObject3D
			if owner==null or owner.collision_layer==0:continue
			var mesh:=c.shape.get_debug_mesh()
			shapes.append({"class":c.shape.get_class(),"transform":tf(c.global_transform),"bounds":v(mesh.get_aabb().size) if mesh!=null else []})
		out.append({"id":t.target_id,"kind":t.kind,"position":tf(t.global_transform),"layer":t.collision_layer,"mask":t.collision_mask,"shapes":shapes,"recipe":String(t.get_meta("irish_yielding_recipe",""))})
	out.sort_custom(func(a,b):return String(a.id)<String(b.id))
	return out
func run()->void:
	var arm:="stock"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--yard-mix-arm="):arm=a.trim_prefix("--yard-mix-arm=")
	var expected:=arm=="positive"
	check(arm in ["stock","positive","negative"] and OS.get_environment("IRISH_YARD_QA_ISOLATED")=="1" and "irish-yard-qa" in OS.get_environment("XDG_DATA_HOME") and not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual isolated disposable profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):check(false,"actual Ireland loaded");quit(2);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.career.mode==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"actual ordinary child Ireland READY")
	check(SourceProps.enabled() and ExperimentalFeatures.runtime_requested(&"irish_starter_yard_mix_review")==expected and ExperimentalFeatures.cli_decision(&"irish_starter_yard_mix_review")==(null if arm=="stock" else expected),"actual independent source yard mix policy")
	var old:=original_snapshot()
	var accepted:Array[Dictionary]=[]
	var recipes:Dictionary={}
	var bands:Dictionary={}
	for node in game.world.targets.get_children():
		var t:=node as DescentTarget
		if t==null or not t.target_id.begins_with("B0-STARTER-YARD-"):continue
		var body:=t.moving_body as IrishYieldingProp
		var valid:bool=is_instance_valid(body) and body.recipe_id in ["empty_pail","enamel_cup","watering_can"] and body.collision_layer==2 and body.collision_mask==15 and t.collision_layer==0 and body.freeze and t.has_meta("irish_starter_yard_band")
		check(valid,"actual finite approved non-carton prop "+t.target_id)
		if not valid:continue
		var spec:Dictionary=IrishYieldingProp.RECIPES.get(body.recipe_id,SourceProps.RECIPES.get(body.recipe_id,{}))
		check(absf(body.mass-float(spec.mass))<.001 and body.physical_size.distance_to(Vector3(spec.size))<.003 and body.material_role==spec.material_role,"actual independent source mass/material/size "+t.target_id)
		if SourceProps.RECIPES.has(body.recipe_id):check(body.source_visual_hash==String(spec.sha),"actual licensed metric source mesh identity "+t.target_id)
		var shape:CollisionShape3D=null
		for child in body.get_children():
			if child is CollisionShape3D and not child.disabled and child.shape!=null:shape=child;break
		check(is_instance_valid(shape) and shape.shape is ConvexPolygonShape3D,"actual source finite convex collision "+t.target_id)
		if not is_instance_valid(shape):continue
		var query:=PhysicsShapeQueryParameters3D.new();query.shape=shape.shape;query.transform=shape.global_transform
		query.exclude=[body.get_rid(),game.world.surface.get_rid()];query.collision_mask=1|2;query.collide_with_bodies=true;query.collide_with_areas=false
		var overlaps:Array[Dictionary]=game.world.get_world_3d().direct_space_state.intersect_shape(query,12)
		var names:Array[String]=[]
		for hit in overlaps:names.append(String(hit.collider.name))
		check(overlaps.is_empty(),"actual approved source prop no physical solid overlap "+t.target_id)
		check(not game.world.in_lake(t.global_position.x,t.global_position.z) and game.world.normal_at(t.global_position.x,t.global_position.z).y>=.85,"actual safe dry source ground "+t.target_id)
		recipes[body.recipe_id]=true;bands[str(t.get_meta("irish_starter_yard_band"))]=true
		accepted.append({"id":t.target_id,"recipe":body.recipe_id,"material":body.material_role,"mass_kg":body.mass,"physical_size":v(body.physical_size),"source_hash":body.source_visual_hash,
			"actual_position":v(t.global_position),"actual_body_position":v(body.global_position),"actual_shape":shape.shape.get_class(),"actual_overlaps":names,"band":int(t.get_meta("irish_starter_yard_band"))})
	if expected:check(accepted.size()>=8 and accepted.size()<=20 and recipes.size()==3 and bands.size()>=3,"actual broad added approved material variety across at least three bands")
	else:check(accepted.is_empty(),"stock/explicit negative existing physical objects only")
	check(game.world.target_count==old.size()+accepted.size(),"actual additive target identity accounting")
	check(game.state=="READY" and game.tire.freeze and game.career_hits.hits.is_empty() and game.career_hits.launches==0 and game.stage_score==0 and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual no launch/score/settings mutation")
	print("IRISH_STARTER_YARD_MIX_READY "+JSON.stringify({"arm":arm,"expected":expected,"actual_original_targets":old,"actual_added":accepted,"actual_recipes":recipes.keys(),"actual_bands":bands.keys(),"checks":checks,"failures":failures}))
	game.trace.close()
	quit(0 if failures==0 else 1)
