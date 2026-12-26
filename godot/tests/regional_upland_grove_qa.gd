extends SceneTree
# Original mature-plan prefix identity; genuine newly added source
# trunk Jolt rays and original source-raster actual far alpha.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func prefix_digest(plans:Array[Dictionary])->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for d in plans:
		if d.kind=="grove woodland":continue
		var b:Basis=d.render.basis;var o:Vector3=d.render.origin
		h.update(str(d.id).to_utf8_buffer())
		h.update(PackedFloat32Array([b.x.x,b.x.y,b.x.z,b.y.x,b.y.y,b.y.z,b.z.x,b.z.y,b.z.z,o.x,o.y,o.z]).to_byte_array())
	return h.finish().hex_encode()
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	var enabled:bool="--regional-woodland-groves" in OS.get_cmdline_user_args()
	for stage in [0,1]:
		if stage>0:
			check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"legal Highland stage")
			await physics_frame
		var world:MountainWorld=g.world
		var geo:RegionalUplandLandscape=world.regional_upland_landscape
		var prefix:=prefix_digest(geo.plans)
		print("GROVE PREFIX stage=",stage," enabled=",enabled," prior_digest=",prefix," count=",geo.plans.size()," added=",geo.type_counts.get("grove woodland",0))
		if not enabled:continue
		var previous:Dictionary=geo.models[7];var added:Dictionary=geo.models[8]
		var mat:=added.ultra_far.surface_get_material(0) as ShaderMaterial
		var tex:=mat.get_shader_parameter("source_atlas") as Texture2D
		check(previous.near==added.near and previous.far==added.far and previous.faces==added.faces and added.ultra_triangles==2 and tex!=null and tex.get_image().detect_alpha()!=Image.ALPHA_NONE and tex.get_image().has_mipmaps(),"exact original mature source near/medium/trunk and actual two-triangle alpha source-raster far mesh")
		var rays:=0
		for side in 3:
			for i in geo.plans.size():
				var d:Dictionary=geo.plans[i]
				if d.kind!="grove woodland":continue
				var p:Vector2=d.p
				var sector:=clampi(floori((p.y-geo.profile.minimum.y)/geo.profile.dimensions().y*3.),0,2)
				if sector!=side:continue
				world.sync_region(d.origin);geo.sync(d.origin,Vector3.ZERO,true)
				await physics_frame
				if not geo.active.has(i):continue
				var body:StaticBody3D=geo.active[i]
				var col:CollisionShape3D=body.get_child(0)
				var src:PackedVector3Array=col.shape.get_faces()
				var actual:PackedVector3Array=added.faces
				if src.size()!=actual.size():continue
				var exact:=true
				for k in [0,src.size()/2,src.size()-1]:exact=exact and src[k].is_equal_approx(actual[k]*d.factor)
				if not exact:continue
				var hit_ok:=false
				for k in range(0,src.size()-2,3):
					var a:Vector3=col.global_transform*src[k]
					var b:Vector3=col.global_transform*src[k+1]
					var c:Vector3=col.global_transform*src[k+2]
					var mid:Vector3=(a+b+c)/3.
					if mid.y<world.surface_fx_height(mid.x,mid.z)+.4:continue
					var n:Vector3=(b-a).cross(c-a).normalized()
					if n.length()<.5:continue
					var hit:=body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid+n*.12,mid-n*.12,1))
					if not hit.is_empty() and hit.collider==body:hit_ok=true;break
				if hit_ok:rays+=1;break
		check(rays==3,"three actual newly added grove source trunk Jolt rays across lateral sectors stage "+str(stage))
		check(geo.peak_guard_misses==0 and geo.active.size()<=32,"new physical groves remain correctly guarded and bounded")
	print("REGIONAL GROVE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
