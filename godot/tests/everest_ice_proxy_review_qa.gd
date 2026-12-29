extends SceneTree
## Exact production generated target identity and imported source mesh/hull;
## no full terrain scene, gameplay route or appearance acceptance.
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var requested:=ExperimentalFeatures.runtime_requested(&"everest_ice_proxy_review")
	var terrain:=EverestTerrain.new();root.add_child(terrain)
	var field:=EverestTargetField.new();terrain.add_child(field)
	field.configure(terrain,true)
	var specs:Array[Dictionary]=[]
	var assets:Dictionary={}
	var observed:Dictionary={}
	var registered:Array[Dictionary]=[]
	for k in field.placements:
		for spec:Dictionary in field.placements[k]:
			registered.append({"id":str(spec.id),"category":str(spec.category),"recipe":str(spec.recipe),"position":[spec.position.x,spec.position.y],"radius":float(spec.radius),"mass":float(spec.mass)})
			if spec.category!="ice":continue
			var key:=posmod(str(spec.id).hash(),2)
			if not assets.has(key):
				assets[key]=true;specs.append(spec)
	registered.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id)
	print("ACTUAL REGISTERED ",registered.size()," SHA256=",JSON.stringify(registered,"",true,true).sha256_text())
	check(specs.size()==2,"actual deterministic generated field includes both stable silhouette selectors")
	for spec in specs:
		var b:=field._spawn(spec)
		check(b.get_meta("target_id")==spec.id and b.get_meta("target_category")=="ice" and int(b.get_meta("base_points"))==400 and is_equal_approx(b.mass,float(spec.mass)),"real generated target ID category score mass unchanged")
		check(b.freeze and b.collision_layer==2 and b.collision_mask==5 and b.continuous_cd,"park layer mask CCD unchanged")
		check(absf(b.position.x-spec.position.x)<.001 and absf(b.position.z-spec.position.y)<.001,"actual authored XZ placement unchanged")
		if requested:
			var shape_node:=b.get_node_or_null("IceProxyConvexHull") as CollisionShape3D
			var vm:=b.get_node_or_null("IceProxy") as MeshInstance3D
			check(shape_node!=null and vm!=null and b.get_meta("ice_proxy_asset","") in ["rock_09","rock_07"],"genuine angular representative rock-source ice proxy")
			if shape_node==null or vm==null:continue
			var shape:=shape_node.shape as ConvexPolygonShape3D
			observed[str(b.get_meta("ice_proxy_asset",""))]=true
			check(shape!=null and shape.points.size()>=4,"real convex Jolt shape")
			if shape==null:continue
			var gap:=INF;var max_r:=0.;var vb:=0.
			for v in shape.points:
				max_r=maxf(max_r,v.length())
				var q:=b.transform*v
				gap=minf(gap,q.y-terrain.height(q.x,q.z))
			for v in vm.mesh.get_faces():vb=maxf(vb,(vm.transform*v).length())
			var mat:=vm.material_override as StandardMaterial3D
			check(maxf(max_r,vb)<=float(spec.radius)+.001 and absf(maxf(max_r,vb)-float(spec.radius))<.002,"entire visible and actual collision extents fit old radius")
			print("ACTUAL SOURCE ",spec.id," asset=",b.get_meta("ice_proxy_asset")," mass=",b.mass," radius=",spec.radius," collider_radius=",max_r," mesh_radius=",vb," gap=",gap," points=",shape.points.size())
			check(absf(gap-.022)<.002,"actual source hull seats with measured minimum ground gap")
			check(mat!=null and mat.albedo_texture.resource_path.ends_with("glacial_ice_albedo.jpg") and mat.normal_texture.resource_path.ends_with("glacial_ice_normal.jpg") and mat.roughness_texture.resource_path.ends_with("glacial_ice_roughness.jpg") and mat.uv1_triplanar and vm.mesh.surface_get_material(0)!=mat,"separate existing CC0 PBR override, original rock material unchanged")
			field.visual=false
			var hv:=field._spawn(spec)
			var hs:=hv.get_node_or_null("IceProxyConvexHull") as CollisionShape3D
			check(hs!=null and hv.get_node_or_null("IceProxy")==null and hv.transform.is_equal_approx(b.transform) and (hs.shape as ConvexPolygonShape3D).points==shape.points,"visual and headless geometry exact match")
			hv.free();field.visual=true
		else:
			check((b.get_child(0) as CollisionShape3D).shape is SphereShape3D and not b.has_meta("ice_proxy_asset"),"original sphere path when off or explicitly negative")
		b.free()
	if requested:check(observed.size()==2 and observed.has("rock_09") and observed.has("rock_07"),"both genuine distinct source silhouettes used")
	field.magnetic_mode=true
	if not specs.is_empty():
		var magnet:=field._spawn(specs[0])
		check((magnet.get_child(0) as CollisionShape3D).shape is SphereShape3D and not magnet.has_meta("ice_proxy_asset"),"magnetic mastery remains original path")
		magnet.free()
	check(not bool(ExperimentalFeatures.cli_decision(&"everest_ice_proxy_review",PackedStringArray(["--everest-ice-proxy-review","--no-everest-ice-proxy-review"]))),"explicit negative wins")
	print("EVEREST ICE PROXY QA ",passed,"/",passed+failed," requested=",requested)
	quit(0 if failed==0 else 1)
