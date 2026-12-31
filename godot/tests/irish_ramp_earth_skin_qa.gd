extends SceneTree
## Actual ordinary Ireland READY geometry/material witness; no launch or writes.
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func points(a:PackedVector3Array)->Array:
	var out:Array=[]
	for p in a:out.append(v(p))
	return out
func run()->void:
	var arm:="stock"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ramp-earth-arm="):arm=a.trim_prefix("--ramp-earth-arm=")
	var expected:=arm=="positive"
	check(arm in ["stock","positive","negative"] and OS.get_environment("RAMP_EARTH_QA_ISOLATED")=="1" and "ramp-earth-qa" in OS.get_environment("XDG_DATA_HOME") and not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual isolated disposable profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	check(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"actual ordinary child Ireland READY")
	check(ExperimentalFeatures.runtime_requested(&"irish_ramp_earth_skin_review")==expected and ExperimentalFeatures.cli_decision(&"irish_ramp_earth_skin_review")==(null if arm=="stock" else expected),"explicit independent positive and negative policy")
	check(IrishRampSkin.active(game)==expected,"actual feature scope")
	var ramp:StaticBody3D=game.challenges.ramp
	if not is_instance_valid(ramp):check(false,"actual ramp exists");quit(2);return
	check(ramp.has_meta("irish_starter_ramp_shoulders"),"actual proven physical shoulders retained")
	var colliders:Array[Dictionary]=[]
	var visuals:Array[Dictionary]=[]
	var bars:Array[Dictionary]=[]
	var ground_count:=0;var soil_count:=0
	var ground:ShaderMaterial=game.world.ground_material
	for child in ramp.get_children():
		if child is CollisionShape3D:
			var c:=child as CollisionShape3D
			var p:=PackedVector3Array()
			if c.shape is ConvexPolygonShape3D:p=c.shape.points
			elif c.shape is ConcavePolygonShape3D:p=c.shape.get_faces()
			colliders.append({"name":str(c.name),"class":c.shape.get_class(),"transform":tf(c.global_transform),"disabled":c.disabled,"points":points(p)})
		elif child is MeshInstance3D:
			var m:=child as MeshInstance3D
			if m.mesh is BoxMesh:
				bars.append({"name":str(m.name),"transform":tf(m.global_transform),"faces":points(m.mesh.get_faces()),"visible":m.visible})
				continue
			var materials:Array=[]
			for i in m.mesh.get_surface_count():
				var mat:Material=m.material_override if m.material_override!=null else m.mesh.surface_get_material(i)
				if expected and mat==ground:
					ground_count+=1
					materials.append({"type":"actual_same_world_ground","shader":ground.shader.resource_path})
				elif expected and mat is StandardMaterial3D:
					var d:=mat as StandardMaterial3D
					check(d.uv1_triplanar and d.uv1_world_triplanar and d.normal_enabled and d.albedo_texture!=null and d.normal_texture!=null and d.roughness_texture!=null,"actual source metric triplanar soil PBR")
					materials.append({"type":"actual_soil_source","albedo":d.albedo_texture.resource_path,"normal":d.normal_texture.resource_path,"roughness":d.roughness_texture.resource_path})
					soil_count+=1
				else:materials.append({"type":mat.get_class() if mat!=null else "missing"})
				if expected:
					var arrays:=m.mesh.surface_get_arrays(i)
					var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
					var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
					var valid:=normals.size()>0 and tangents.size()==normals.size()*4
					for nn in normals:valid=valid and nn.is_finite() and nn.length_squared()>.8
					for t in tangents:valid=valid and is_finite(t)
					check(valid,"actual finite per-render-face PBR normals/tangents")
			visuals.append({"name":str(m.name),"transform":tf(m.global_transform),"faces":points(m.mesh.get_faces()),"materials":materials})
	check(colliders.size()==2 and visuals.size()==2 and bars.size()==6,"actual original convex wedge, physical shoulder, two exact visuals and six decorative bars")
	check(game.challenges.rings.size()==8,"all eight physical scoring ring centers retained")
	var ring_rows:Array=[]
	for r in game.challenges.rings:ring_rows.append({"id":r.id,"center":v(r.center),"normal":v(r.normal),"sequence":r.sequence,"index":r.index,"count":r.count,"body_transform":tf(r.body.global_transform)})
	var target_rows:Array=[]
	for child in game.world.targets.get_children():
		var t:=child as DescentTarget
		if t!=null:target_rows.append({"id":t.target_id,"kind":t.kind,"transform":tf(t.global_transform)})
	target_rows.sort_custom(func(a,b):return String(a.id)<String(b.id))
	var receipt:Dictionary=ramp.get_meta("irish_ramp_earth_skin",{})
	check(bool(ramp.has_meta("irish_ramp_earth_skin"))==expected,"actual positive skin applied; stock/negative untouched")
	if expected:
		check(ground_count>=2 and soil_count>=1 and bool(receipt.get("visual_only",false)),"actual world ground and exposed soil materials")
		check(bars.all(func(b):return not bool(b.visible)),"only decorative painted traction bars hidden")
	else:
		check(bars.all(func(b):return bool(b.visible)) and ground_count==0 and soil_count==0,"stock painted ramp and bars unchanged")
	check(game.stage_score==0 and game.career_hits.launches==0 and not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"no gameplay, score or save mutation")
	print("IRISH_RAMP_EARTH_READY "+JSON.stringify({"arm":arm,"checks":checks,"failures":failures,"ramp_transform":tf(ramp.global_transform),"layer":ramp.collision_layer,"mask":ramp.collision_mask,"colliders":colliders,"visuals":visuals,"bars":bars,"rings":ring_rows,"targets":target_rows,"receipt":receipt}))
	game.trace.close()
	quit(0 if failures==0 else 1)
