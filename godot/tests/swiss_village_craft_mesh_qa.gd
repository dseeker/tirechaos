extends SceneTree
# Actual generated chalet/church meshes and imported PBR textures. This
# fixture does not instantiate SwissTerrain, alter colliders, or render.
var passes:=0
var failures:=0
func _initialize()->void: call_deferred("_run")
func check(ok:bool,label:String)->void:
	if ok:
		passes+=1;print("PASS ",label)
	else:
		failures+=1;printerr("FAIL ",label)
func _art(crafted:bool,web:bool=false)->Variant:
	var a:=SwissArchitecture.new()
	a.craft=crafted;a.realist=true;a.craft_web_budget=web
	return a
func _mesh_stats(node:MeshInstance3D)->Dictionary:
	var mesh:=node.mesh
	var count:=0
	var finite:=true
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		for p in a[Mesh.ARRAY_VERTEX]:
			finite=finite and p.is_finite()
		for n in a[Mesh.ARRAY_NORMAL]:
			finite=finite and n.is_finite() and n.length_squared()>.9
		for t in a[Mesh.ARRAY_TANGENT]:
			finite=finite and is_finite(t)
		count+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3)
	return {"triangles":count,"surfaces":mesh.get_surface_count(),"bounds":mesh.get_aabb(),"finite":finite}
func _contains_with_margin(base:AABB,after:AABB,margin:float)->bool:
	return base.grow(margin).encloses(after)
func _build(a:Variant,label:String,scale:float,church:bool,wood:bool,red:bool)->Dictionary:
	var b:=StaticBody3D.new();b.name=label
	var w:=7.*scale;var l:=10.*scale;var h:=5.*scale
	# Existing exact wall and roof collider recipes, independent from art.
	var box:=CollisionShape3D.new();var walls:=BoxShape3D.new();walls.size=Vector3(w,h,l);box.shape=walls;box.position.y=h*.5;b.add_child(box)
	var roof:=CollisionShape3D.new();var shape:=ConvexPolygonShape3D.new()
	var x:=(w+1.1)*.5;var z:=(l+.85)*.5
	shape.points=PackedVector3Array([Vector3(-x,h,-z),Vector3(x,h,-z),Vector3(0,h+2.7*scale,-z),Vector3(-x,h,z),Vector3(x,h,z),Vector3(0,h+2.7*scale,z)])
	roof.shape=shape;b.add_child(roof)
	var saved_points:=shape.points.duplicate();var saved_size:=walls.size
	root.add_child(b);a.build(b,w,l,h,scale,church,wood,red)
	var fixed:=walls.size==saved_size and shape.points==saved_points and b.find_children("*","CollisionShape3D",true,false).size()==2 and b.find_children("*","CollisionObject3D",true,false).is_empty()
	var base:=_mesh_stats(b.get_node("AlpineStructureBase"))
	var detail:=_mesh_stats(b.get_node("AlpineFacadeDetail"))
	var range_end:float=b.get_node("AlpineFacadeDetail").visibility_range_end
	b.free()
	return {"base":base,"detail":detail,"fixed":fixed,"range":range_end}
func _window_depth(a:Variant)->bool:
	a.configure();a._use_profile("DepthWitness",false)
	var b:=StaticBody3D.new();root.add_child(b)
	a._craft_window(Vector3.ZERO,1.0,1.2,Vector3.BACK,true)
	a._finish(b,"WindowWitness")
	var mesh:Mesh=b.get_node("WindowWitness").mesh
	var glass_max:=-INF;var frame_max:=-INF
	for i in mesh.get_surface_count():
		var mat:=mesh.surface_get_material(i)
		for v in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if mat in [a.materials.glass_cool,a.materials.glass_gray,a.materials.glass_warm]:glass_max=maxf(glass_max,v.z)
			if mat==a.materials.frame:frame_max=maxf(frame_max,v.z)
	print("WINDOW DEPTH frame_outer=",frame_max," glass_outer=",glass_max," reveal_m=",frame_max-glass_max)
	var ok:=is_finite(glass_max) and is_finite(frame_max) and frame_max-glass_max>.06
	b.free();return ok
func _run()->void:
	var baseline:Variant=_art(false)
	var craft:Variant=_art(true)
	var web:Variant=_art(true,true)
	var names:Array[String]=[]
	for i in 100:
		var n:="CraftHouse%d"%i
		var idx:=posmod(n.hash(),4)
		if names.size()<4 and not names.any(func(x):return posmod(x.hash(),4)==idx):names.append(n)
		if names.size()==4:break
	check(names.size()==4,"four deterministic residential profile labels")
	names.append("CraftChurch")
	var native_peak:=0;var web_peak:=0;var base_extra_peak:=0
	for i in names.size():
		var church:=i==4
		var scale:float=1.25 if church else [.8,1.0,1.15,1.3][i]
		var wood:=not church and i%2==0
		var old:=_build(baseline,names[i],scale,church,wood,false)
		var new:=_build(craft,names[i],scale,church,wood,false)
		var light:=_build(web,names[i],scale,church,wood,false)
		native_peak=maxi(native_peak,new.detail.triangles)
		web_peak=maxi(web_peak,light.detail.triangles)
		base_extra_peak=maxi(base_extra_peak,new.base.triangles-old.base.triangles)
		print("CRAFT MESH ",names[i]," scale=",scale," old_base=",old.base.triangles," new_base=",new.base.triangles," old_detail=",old.detail.triangles," native_detail=",new.detail.triangles," web_detail=",light.detail.triangles," surfaces=",new.detail.surfaces)
		check(old.fixed and new.fixed and light.fixed,names[i]+" untouched physical collider recipes and no new collision node")
		check(new.base.finite and new.detail.finite and light.base.finite and light.detail.finite,names[i]+" finite real vertices/normals/tangents")
		check(_contains_with_margin(old.base.bounds,new.base.bounds,.10) and _contains_with_margin(old.detail.bounds,new.detail.bounds,.10),names[i]+" decorative detail stays inside prior visual bounds with 10cm allowance")
		check(new.base.triangles>old.base.triangles and new.base.triangles-old.base.triangles<=200 and new.detail.triangles>old.detail.triangles and new.detail.triangles<=4000 and new.detail.surfaces<=16,names[i]+" actual bounded native eaves and facade geometry")
		check(light.detail.triangles==old.detail.triangles and light.range==old.range and new.range==240.,names[i]+" Web close-detail triangle budget unchanged; native cutoff preserved")
	check(craft.facade_profiles.size()==4 and craft.profile_counts.size()==4,"all four craft facade profiles used")
	var maps_ok:=true
	for p in craft.facade_profiles.values():
		for role in ["plaster","stone","slate","terracotta","timber"]:
			var m:StandardMaterial3D=p[role]
			maps_ok=maps_ok and m.albedo_texture!=null and m.normal_texture!=null and m.roughness_texture!=null and m.normal_enabled
	check(maps_ok,"all five actual scanned material roles retain diffuse/GL-normal/roughness maps")
	check(_window_depth(craft),"actual glass physically behind outer sash perimeter by >6cm")
	print("CRAFT BUDGET native_detail_peak=",native_peak," web_detail_peak=",web_peak," base_extra_peak=",base_extra_peak)
	print("SWISS VILLAGE CRAFT QA %d assertions, %d failures"%[passes+failures,failures]);quit(1 if failures>0 else 0)
