extends SceneTree
# Real headless Jolt and exact native source, no synthetic curve constraints.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	var requested:=ROAD.requested()
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	if not requested:
		check(world.last_light_surface==null,"default original world has no source road microtile")
		print("SWISS LAST LIGHT ROAD SOURCE QA ",passes,"/",passes+failures);quit(failures);return
	var surface:Variant=world.last_light_surface
	check(surface!=null and surface.ready and surface.road_mode and surface.origin==ROAD.ORIGIN and surface.data_sha==ROAD.DTM_SHA,"actual verified new source 0.5m microtile and canonical photographed layout")
	if surface==null or not surface.ready:quit(1);return
	var q:=Vector2(3618.6,893.)
	world.request_chunks(Vector3(q.x,world.survey_height_at(q.x,q.y),q.y))
	var targets:=SwissTargetField.new();root.add_child(targets);targets.configure(world,false)
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false);landmarks.configure_forest_fill(targets)
	landmarks.sync(Vector3(q.x,world.height(q.x,q.y),q.y))
	for k in 4:await physics_frame
	var patch:StaticBody3D=world.detail_patch_nodes.get(ROAD.MICRO)
	check(patch!=null and world.fine.has(ROAD.CHUNK),"actual road physical patch resident")
	if patch==null:quit(1);return
	var face_count:=0;var model:MeshInstance3D
	for child in patch.get_children():
		if child is MeshInstance3D:model=child
		if child is StaticBody3D:
			for collision in child.get_children():
				if collision is CollisionShape3D and collision.shape is ConcavePolygonShape3D:face_count+=collision.shape.get_faces().size()/3
	check(model!=null and model.mesh==surface.mesh and face_count==204800,"render source mesh and actual partitioned Jolt faces both204800")
	var ray_error:=0.;var normal_dot:=1.;var count:=0
	for p in [Vector2(3618.63,893.21),Vector2(3603.2,880.2),Vector2(3591.6,870.01),Vector2(3580.6,860.5),Vector2(3520.1,900.3),Vector2(3679.9,910.1)]:
		var h:=world.height(p.x,p.y);var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+3,p.y),Vector3(p.x,h-3,p.y),1)
		var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():continue
		count+=1;ray_error=maxf(ray_error,absf(hit.position.y-h));normal_dot=minf(normal_dot,hit.normal.dot(world.normal_at(p.x,p.y)))
	check(count==6 and ray_error<.003 and normal_dot>.999,"six actual route/seam Jolt rays align physical source height and normal")
	var seam:=0.;var direct:=0.;var direct_posts:=0
	for z in 321:
		for x in 321:
			var p:=ROAD.ORIGIN+Vector2(x,z)*.5
			var edge:=minf(minf(float(x),float(320-x)),minf(float(z),float(320-z)))*.5
			var i:=z*321+x
			if edge==0:seam=maxf(seam,absf(surface.grid[i]-world._base_height(p.x,p.y)))
			if edge>=12.0:direct=maxf(direct,absf(surface.grid[i]-surface.source[i]));direct_posts+=1
	check(seam<.00015 and direct==0 and direct_posts>70000,"source terrain no invented displacement; previous base seam exact")
	var road_tree_count:=0;var old_tree_in_region:=0;var clearance:=INF;var collider_count:=0;var bad_collider:=0
	var site_rows:Array[Dictionary]=[]
	for k in landmarks.tree_sites:
		for site in landmarks._all_tree_sites(k):
			var p:=Vector2(site.p.x,site.p.z)
			if not ROAD.contains(p):continue
			if not bool(site.get("road_source",false)):old_tree_in_region+=1;continue
			road_tree_count+=1
			var d:=ROAD.distance(p,surface.road_layout);clearance=minf(clearance,d.x-d.y-float(site.radius))
			site_rows.append({"id":site.id,"xz":[p.x,p.y],"height":site.height,"radius":site.radius})
			if landmarks.active_trunks.has(site.id):
				var body:StaticBody3D=landmarks.active_trunks[site.id]
				var col:CollisionShape3D=body.get_child(0)
				collider_count+=1
				if not col.shape is CylinderShape3D or not is_equal_approx(col.shape.radius,float(site.radius)) or not is_equal_approx(col.shape.height,float(site.height)*.65):bad_collider+=1
	check(road_tree_count>=100 and old_tree_in_region==0 and clearance>.65,"new actual canopy-derived forest positions replace all old sites and preserve measured road clearance")
	check(collider_count>100 and bad_collider==0,"actual existing SwissLandmarks cylinder physics at source-derived tree sites")
	var signature:=JSON.stringify(site_rows).sha256_text()
	check(world.height(3618.6,893.)>world.height(3580.6,860.),"actual surveyed road naturally descends NW without reshaping")
	if ROAD.art():
		var expected_shader:="res://shaders/swiss_last_light_road_ground_pbr.gdshader" if "--swiss-last-light-ground-cover" in OS.get_cmdline_user_args() else "res://shaders/swiss_last_light_road_terrain.gdshader"
		check(world.visual_material.shader.resource_path==expected_shader,"native new road PBR and registered cover mask selected")
	else:check(world.visual_material.shader.resource_path!="res://shaders/swiss_last_light_road_terrain.gdshader","shared original art uses same new physical road and forest sites")
	print("ROAD SHARED SOURCE WITNESS ",JSON.stringify({"source_sha":surface.data_sha,"layout_sha":ROAD.SHA,"road_tree_count":road_tree_count,"legacy_tree_in_region":old_tree_in_region,"existing_physical_cylinders":collider_count,"min_road_edge_clearance_m":clearance,"tree_site_signature":signature,"ray_error_m":ray_error,"ray_normal_dot":normal_dot,"seam_error":seam,"source_error":direct,"direct_posts":direct_posts,"raw_dtm_triangles":face_count,"non_tree_target_count":targets.source_count,"road_grade_nw_m":world.height(3618.6,893.)-world.height(3580.6,860.)}))
	print("SWISS LAST LIGHT ROAD SOURCE QA ",passes,"/",passes+failures)
	quit(failures)
