extends SceneTree
# Genuine authored adult tree source, climate-limited lower habitat,
# unchanged existing map plan and actual exact Jolt trunk bbox/rays.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	for stage in [0,1]:
		if stage>0:
			check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"legal Highland stage")
			await physics_frame
		var geo:RegionalUplandLandscape=g.world.regional_upland_landscape
		if geo==null:quit(1);return
		var tree:Dictionary=geo.models[7]
		var species:="silver-birch" if stage==0 else "scots-pine"
		check(tree.role==species and tree.bounds.size.y>=16.0 and tree.bounds.size.y<=22.0,"actual mature source physical dimensions "+species)
		var count:=0;var safe:=true;var rays:=0
		var material_ok:=true
		for lod:Mesh in [tree.near,tree.far]:
			var foliage:=0
			for i in lod.get_surface_count():
				var mat:=lod.surface_get_material(i) as StandardMaterial3D
				if mat.resource_name.begins_with("MatureFoliage_"):
					foliage+=1
					material_ok=material_ok and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and mat.albedo_texture.get_image().detect_alpha()!=Image.ALPHA_NONE and mat.albedo_texture.get_image().has_mipmaps() and mat.normal_texture!=null and mat.normal_texture.get_image().has_mipmaps()
			material_ok=material_ok and foliage>0
		check(material_ok,"source real alpha cards, not fake opaque leaves "+species)
		for i in range(geo.base_macro_count,geo.plans.size()):
			var d:Dictionary=geo.plans[i]
			if d.kind=="grove woodland":continue
			if d.kind!="mature woodland":safe=false;continue
			count+=1
			var h:float=g.world.surface_fx_height(d.p.x,d.p.y)
			var env:=geo._habitat(d.p,h,geo.profile.normal_at(d.p.x,d.p.y))
			safe=safe and env.altitude<(.521 if stage==0 else .401) and env.channel>25.9 and geo.profile.normal_at(d.p.x,d.p.y).y>=.88
			for target in g.world.targets.get_children():
				safe=safe and d.p.distance_to(Vector2(target.position.x,target.position.z))>=d.radius+(3.50 if target.kind<3 else 3.05)-.01
			if rays>=3:continue
			g.world.sync_region(d.origin);geo.sync(d.origin,Vector3.ZERO,true)
			await physics_frame
			if not geo.active.has(i):continue
			var body:StaticBody3D=geo.active[i]
			var col:CollisionShape3D=body.get_child(0)
			var src:PackedVector3Array=col.shape.get_faces()
			var exact:bool=src.size()==tree.faces.size()
			if exact:
				for k in [0,src.size()/2,src.size()-1]:exact=exact and src[k].is_equal_approx(tree.faces[k]*d.factor)
			if not exact:continue
			for k in range(0,src.size()-2,3):
				var a:Vector3=col.global_transform*src[k]
				var b:Vector3=col.global_transform*src[k+1]
				var c:Vector3=col.global_transform*src[k+2]
				var mid:Vector3=(a+b+c)/3.0
				if mid.y<g.world.surface_fx_height(mid.x,mid.z)+.5:continue
				var n:Vector3=(b-a).cross(c-a).normalized()
				if n.length()<.5:continue
				var hit:=body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid+n*.12,mid-n*.12,1))
				if not hit.is_empty() and hit.collider==body:rays+=1;break
		check(count>=12 and safe,"distributed adult grove in sheltered physical habitat, targets clear "+species)
		check(rays>=3 and geo.peak_guard_misses==0,"actual exact source trunk Jolt ray contacts "+species)
		print("MATURE UPLAND ",species," actual_bounds=",tree.bounds," source_tris=",tree.near_triangles,"/",tree.far_triangles," actual_trunk=",tree.faces.size()/3," mature=",count," rays=",rays," snapshot=",JSON.stringify(geo.snapshot()))
	print("MATURE UPLAND QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
