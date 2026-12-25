extends SceneTree
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var profile:=CalderaRadialRegion.new();profile.configure();profile.enable_rugged_geology()
	var stream:=RegionalTerrainStream.new();stream.profile=profile
	var max_scene:=0.
	for x in [-3520,-2880,2880,3520]:
		for z in [-3520,-2880,0,2880,3520]:
			max_scene=maxf(max_scene,stream._scenic_height(x,z))
	check(max_scene<profile.height(-12,0)*.82,"outer authored scenic apron no longer raises huge surrounding horizon wall")
	check(absf(stream._scenic_height(-2240,0)-profile.height(-2240,0))<.001,"scenic apron starts exactly at physical terrain edge")
	stream.free()
	var shader_mat:=ShaderMaterial.new();shader_mat.shader=preload("res://shaders/mountain.gdshader")
	var fallback:=CalderaTerrain3DBridge.new();root.add_child(fallback)
	check(not fallback.configure(profile,shader_mat,true) and shader_mat.get_shader_parameter("caldera_clip_enabled")!=true,"explicit Web/default fallback leaves original terrain")
	if not ClassDB.class_exists("Terrain3D"):quit(failed);return
	var bridge:=CalderaTerrain3DBridge.new();root.add_child(bridge)
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current()
	check(bridge.configure(profile,shader_mat),"official 1.1 Terrain3D actually imports exact authored 8m data")
	if not bridge.enabled:print(bridge.status);quit(1);return
	bridge.set_camera(camera)
	await process_frame
	check(bridge.terrain.data.get_regions_active().size()==64 and bridge.terrain.collision.mode==0,"64 actual visual clipmap regions; no competing plugin collision")
	var max_delta:=0.0
	var arbitrary_delta:=0.0
	var count:=0
	for z in [-1600,-800,-160,0,160,800,1600]:
		for x in [-1600,-800,-160,0,160,800,1600]:
			var p:=Vector2(x,z)
			var delta:=absf(bridge.plugin_height(p)-profile.height(x,z))
			max_delta=maxf(max_delta,delta);count+=int(delta<.003)
			var q:=p+Vector2(3.13,4.27)
			arbitrary_delta=maxf(arbitrary_delta,absf(bridge.plugin_height(q)-profile.collision_height(q.x,q.y)))
	check(count==49,"49/49 exact authored source posts; max delta %.6fm"%max_delta)
	check(arbitrary_delta>.025,"arbitrary interpolated plugin vs actual physical discrepancy %.3fm proves visual-only boundary needed"%arbitrary_delta)
	check(not bridge.uses_plugin_visual(Vector2(-12,0)) and not bridge.uses_plugin_visual(Vector2(-680,350)) and not bridge.uses_plugin_visual(Vector2(2300,0)),"near physical tile, real distant lava pool and out-of-slice visual retain original mesh")
	var far_point:=Vector2(-1500,-1200)
	check(bridge.uses_plugin_visual(far_point),"distant nonlava authored terrain receives actual native clipmap")
	bridge.sync(Vector3(far_point.x,0,far_point.y))
	check(not bridge.uses_plugin_visual(far_point),"actual subject relocation restores original physically authoritative visual surface")
	var node:=Node3D.new();root.add_child(node)
	var surface:=StaticBody3D.new();surface.collision_layer=1;node.add_child(surface)
	var physical:=RegionalTerrainStream.new();node.add_child(physical)
	physical.configure(node,profile,surface,shader_mat)
	var actual_rays:=0
	for q in [Vector2(-12.2,.3),Vector2(50.2,.3),Vector2(-159.8,.1),Vector2(-640.2,-480.3),far_point+Vector2(.23,.44)]:
		var y:=profile.collision_height(q.x,q.y)
		physical.sync(Vector3(q.x,y,q.y));bridge.sync(Vector3(q.x,y,q.y))
		await physics_frame;await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,y+25,q.y),Vector3(q.x,y-25,q.y),1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider==surface and absf(hit.position.y-y)<.025 and not bridge.uses_plugin_visual(q):actual_rays+=1
	check(actual_rays==5,"5/5 actual Jolt ray hits remain authored local surface with plugin excluded")
	print("CALDERA TERRAIN3D QA %d assertions %d failures; max scenic y %.2fm; "%[tests,failed,max_scene],bridge.snapshot());quit(failed)
