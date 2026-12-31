extends SceneTree
## Ordinary fresh READY real mature source trunk authority and geometric
## clearance. Actual physics space rays on transformed original source faces.
var failures:=0
var checks:=0
var game:Node3D
var world:MountainWorld
var native:=false
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _picture(cam:Camera3D,name:String,p:Vector2,q:Vector2)->Dictionary:
	RenderingServer.render_loop_enabled=false
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+2.2,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+5.0,q.y));cam.fov=65.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape
	geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for j in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"eye":[cam.global_position.x,cam.global_position.y,cam.global_position.z],"hash":FileAccess.get_sha256(filename) if ok else ""}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--woodland-dir="):output=a.trim_prefix("--woodland-dir=")
	native=DisplayServer.get_name()!="headless"
	if native:RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for j in 12:await physics_frame
	world=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.stage_score==0,"actual ordinary child tire READY")
	var before_tire:Vector3=game.tire.global_position
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_physical_woodland_corridors")
	var woods:=world.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
	ck(expected==is_instance_valid(woods),"actual independent authoritative late woodland only if effective")
	var geo:=world.regional_upland_landscape
	var original_names:=PackedStringArray()
	var body_count:=0;var new_bodies:=0
	for child in world.find_children("*","CollisionObject3D",true,false):
		body_count+=1
		if is_instance_valid(woods) and woods.is_ancestor_of(child):new_bodies+=1
		else:original_names.append(str(world.get_path_to(child)))
	original_names.sort()
	var rays:=0;var source_exact:=0;var grounded:=0;var min_spacing:=INF;var root_rows:Array=[];var groups:=0
	var snap:Dictionary={}
	if expected and is_instance_valid(woods):
		snap=woods.snapshot();groups=int(snap.groves)
		ck(woods.roots.size()>=12 and woods.roots.size()<=woods.MAX_TREES and new_bodies==woods.roots.size() and groups>=3,"bounded real mature group bodies all registered at READY")
		ck(snap.wood_triangles<=woods.MAX_WOOD_TRIANGLES,"bounded actual authoritative source triangle count")
		var space:=world.get_world_3d().direct_space_state
		for i in woods.roots.size():
			var d:Dictionary=woods.roots[i]
			var actor:=d.body as StaticBody3D
			var shape_node:=actor.get_child(0) as CollisionShape3D
			var shape:=shape_node.shape as ConcavePolygonShape3D
			var points:=shape.get_faces()
			var exact:=points.size()==woods.faces.size()
			if exact:
				for j in points.size():
					if points[j].distance_to(woods.faces[j]*float(d.factor))>.00001:exact=false;break
			if exact:source_exact+=1
			var p:Vector2=d.p;var h:=world.surface_fx_height(p.x,p.y)
			if not world.in_lake(p.x,p.y) and absf(float(d.origin.y)-h)<=.35 and p.x>=48.0 and (p.x>=160.0 or absf(p.y)>=63.0):grounded+=1
			for j in i:min_spacing=minf(min_spacing,p.distance_to(woods.roots[j].p))
			var hit:=false
			for triangle in points.size()/3:
				var k:=triangle*3
				var a:Vector3=shape_node.global_transform*points[k]
				var b:Vector3=shape_node.global_transform*points[k+1]
				var c:Vector3=shape_node.global_transform*points[k+2]
				var mid:Vector3=(a+b+c)/3.0
				if mid.y-h<.3 or mid.y-h>3.0:continue
				var normal:= (b-a).cross(c-a).normalized()
				if normal.length_squared()<.8:continue
				var query:=PhysicsRayQueryParameters3D.create(mid+normal*.055,mid-normal*.055,1)
				query.hit_back_faces=true
				var result:=space.intersect_ray(query)
				if result.get("collider")==actor:
					hit=true;rays+=1;break
			root_rows.append({"id":d.id,"actual_shape_exact":exact,"actual_source_ray":hit,"actual_ground_offset":d.origin.y-h,"p":[p.x,p.y]})
		ck(source_exact==new_bodies and rays==new_bodies and grounded==new_bodies and min_spacing>=3.0,"every actual source wood exact, direct trunk ray and ground/spacing witness")
	else:ck(new_bodies==0,"stock and explicit negative add no actual wood")
	var preview:Array=[]
	if native:
		DirAccess.make_dir_recursive_absolute(output)
		RenderingServer.render_loop_enabled=true
		await process_frame;await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image();ck(img!=null and img.save_png(output+"/00-actual-ready.png")==OK,"actual native unchanged READY")
		RenderingServer.render_loop_enabled=false
		game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D
		cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		for site in [[Vector2(70,-85),Vector2(92,-95)],[Vector2(90,86),Vector2(108,105)],[Vector2(280,IrishRegionalTerrain.MEADOWS.river_center(292.0)+10.0),Vector2(292,IrishRegionalTerrain.MEADOWS.river_center(292.0)+23.0)],[Vector2(900,-155),Vector2(925,-180)]]:
			preview.append(await _picture(cam,"inspection-grove-"+str(preview.size()),site[0],site[1]))
		ck(game.tire.global_position==before_tire and game.stage_score==0,"inspection camera only no gameplay pose/score changes")
	print("IRISH_PHYSICAL_WOODLAND_QA "+JSON.stringify({"flag":expected,"actual_body_count":body_count,"new_bodies":new_bodies,"original_body_names_sha256":JSON.stringify(Array(original_names)).sha256_text(),"original_layout_digest":geo.layout_digest(),"source_exact":source_exact,"source_direct_rays":rays,"grounded_roots":grounded,"min_new_trunk_distance_m":min_spacing if is_finite(min_spacing) else 0.0,"groups":groups,"roots":root_rows,"woodland":snap,"inspection":preview,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)

