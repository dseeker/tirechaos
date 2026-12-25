extends SceneTree
## Actual pinned native extension and measured geometry, never used in default
## CI unless the optional plugin has been installed in isolated dev checkout.
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func ray_match(w:SwissTerrain,x:float,z:float)->bool:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,4000,z),Vector3(x,-200,z),1);var r:=w.get_world_3d().direct_space_state.intersect_ray(q)
	return not r.is_empty() and r.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(r.position.y-w.height(x,z))<.035
func run()->void:
	var w:=SwissTerrain.new();w.survey_detail_enabled=true;w.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(w);w.build();await frames(3)
	var fallback:=SwissTerrain3DBridge.new();root.add_child(fallback)
	check(not fallback.configure(w,true) and w.visual_material.get_shader_parameter("terrain3d_visual_enabled")!=true,"explicit deterministic fallback creates no optional renderer or terrain mask")
	if not ClassDB.class_exists("Terrain3D"):
		if "--require-terrain3d" in OS.get_cmdline_user_args():check(false,"native package requires actual Terrain3D class")
		print("Optional official plugin absent; fallback proof only.");quit(failed);return
	var camera:=Camera3D.new();root.add_child(camera);camera.position=w.summit_position()+Vector3(0,20,0);camera.make_current()
	var bridge:=SwissTerrain3DBridge.new();root.add_child(bridge)
	check(bridge.configure(w,false),"actual official native Terrain3D clipmap imports measured survey height/control and PBR textures")
	if not bridge.enabled:print(bridge.status);quit(1);return
	bridge.set_camera(camera);await frames(3)
	print("TERRAIN3D SNAPSHOT ",bridge.snapshot())
	check(bridge.terrain.data.get_regions_active().size()==100 and bridge.terrain.vertex_spacing==2.0 and bridge.terrain.collision.mode==0,"100 genuine GPU clipmap regions; no competing plugin collision")
	var physical:=0;var post_exact:=0;var excluded:=0;var max_delta:=0.0;var max_post_delta:=0.0
	var center:=w.summit_position();var micro:=w.survey_detail.micro_at(Vector2(center.x,center.z));var o:=w.survey_detail.micro_origin(micro)
	for z in [12,22,44,72,100,128,146]:
		for x in [12,22,44,72,100,128,146]:
			var post:=o+Vector2(x,z);var delta:=absf(bridge.plugin_height(post)-w.height(post.x,post.y));max_post_delta=maxf(max_post_delta,delta);post_exact+=int(delta<.025)
			var p:=post+Vector2(.74,1.42);max_delta=maxf(max_delta,absf(bridge.plugin_height(p)-w.height(p.x,p.y)));physical+=int(ray_match(w,p.x,p.y));excluded+=int(not bridge.uses_plugin_visual(p))
	print("TERRAIN3D PARITY source post mismatch ",max_post_delta," arbitrary height max mismatch ",max_delta)
	check(post_exact==49,"49/49 actual matching source posts at world2m vertices")
	check(physical==49 and excluded==49,"49/49 actual tire-local Jolt rays align; mismatched plugin visual excluded near collision")
	check(max_delta>.035,"real plugin arbitrary interpolation discrepancy detected; safe visual-only mask is necessary")
	check(bridge.uses_plugin_visual(Vector2(-2400,2200)) and not bridge.uses_plugin_visual(Vector2(4000,0)),"plugin clipmap selected only on intended distant surveyed slice, custom horizon elsewhere")
	var prior:=bridge.bounds;var q:=Vector3(-400,w.height(-400,460),460);w.request_chunks(q);bridge.sync(q);await frames(3)
	check(bridge.bounds!=prior and not bridge.uses_plugin_visual(Vector2(q.x,q.z)) and ray_match(w,q.x+.3,q.z+.7),"contact block follows real subject without changing physical source authority")
	print("SWISS TERRAIN3D NATIVE BRIDGE QA %d assertions, %d failures"%[tests,failed]);quit(failed)
