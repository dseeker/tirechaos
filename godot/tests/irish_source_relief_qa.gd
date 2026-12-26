extends SceneTree
const Relief=preload("res://scripts/irish_source_relief.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	check(Relief.allowed(false,PackedStringArray([Relief.FLAG])),"explicit source relief flag enabled on native")
	check(not Relief.allowed(false,PackedStringArray([])) and not Relief.allowed(true,PackedStringArray([Relief.FLAG])) and not Relief.allowed(false,PackedStringArray([Relief.FLAG,"--no-irish-source-relief"])),"default, compatibility/Web and explicit opt-out unchanged")
	var mat:=IrishMeadowArt.turf_material(false)
	check(mat.shader.resource_path.ends_with("irish_turf_source_relief.gdshader"),"actual compact turf selects source relative-height shader")
	var web:=IrishMeadowArt.turf_material(true)
	check(web.shader.resource_path.ends_with("irish_turf_web.gdshader"),"web exact existing shader")
	var expected:Dictionary={"relief_leaf":"3d1d59b4f5d48a4c182c654ad88011861c7782a1fb7db0000f18d8dd847fcd67","relief_sparse":"8d8a5a07ad132e96db1411df0a9f583640ef52b3d8b331bfd0aa9af8879e1319","relief_gravel":"bcbe061984380701df344c080777b0943e047f186dec706de997b844a71d1392"}
	for role in expected:
		var texture:=mat.get_shader_parameter(role) as Texture2D
		if texture==null:check(false,role+" actual texture missing");continue
		var im:=texture.get_image()
		check(im.get_size()==Vector2i(512,512) and im.has_mipmaps() and FileAccess.get_sha256(texture.resource_path)==expected[role],role+" verified imported grayscale source with mipmaps and exact derived SHA256")
		check(web.get_shader_parameter(role)==null,role+" unbound in Web material")
		var lo:=1.0;var hi:=0.0
		for z in range(0,512,16):
			for x in range(0,512,16):
				var r:=im.get_pixel(x,z).r;lo=minf(lo,r);hi=maxf(hi,r)
		check(hi-lo>.7,role+" real source relative-height range")
	var world:=MountainWorld.new()
	root.add_child(world)
	world.build(0,true)
	await physics_frame
	check(world.ground_material.shader.resource_path.ends_with("irish_turf_source_relief.gdshader"),"actual world binds candidate turf, not only material fixture")
	check(world.target_count==54 and world.hazard_count==3,"actual compact target and hazard count unchanged")
	check(is_instance_valid(world.irish_meadow) and world.irish_meadow.materials.size()==15,"all real source vegetation materials exist")
	var optical:=true;var unchanged:=true
	for m in world.irish_meadow.materials:
		optical=optical and m.shader.resource_path.ends_with("irish_vegetation_source_relief.gdshader")
		unchanged=unchanged and is_equal_approx(float(m.get_shader_parameter("lod_near")),20.) and is_equal_approx(float(m.get_shader_parameter("lod_far")),32.)
	for c in world.irish_meadow.cells:
		unchanged=unchanged and c.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(optical and unchanged,"actual source botanical shading only, native LOD and no-caster contract")
	check(world.irish_meadow.find_children("*","CollisionObject3D",true,false).is_empty(),"no new vegetation collider")
	var q:=Vector2(12.,9.)
	var h:=world.height(q.x,q.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+2.,q.y),Vector3(q.x,h-2.,q.y),1)
	var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(float(hit.position.y)-h)<.4,"actual Jolt terrain still seats at physical height")
	print("IRISH SOURCE RELIEF QA ",passed,"/",passed+failed)
	quit(failed)
