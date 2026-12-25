extends SceneTree
## Isolated real measured terrain, actual building meshes and Jolt solver.
## No full career allocation; tests source alignment, centerlines, bounded
## geometry and exact physical contact independently of game outcomes.
var tests:=0
var bad:=0
var touched:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var w:=MountainWorld.new();root.add_child(w);w.add_child(w.targets);w.add_child(w.debris);w.biome=2
	var p:=DolomiteSurveyTerrain.new();p.configure(2);w.regional_profile=p
	check(p.loaded and DolomiteSurveyArt.initialize(),"actual exact source terrain and geographic habitat loaded")
	if not p.loaded:quit(2);return
	var s:=DolomiteMappedPlateau.new();w.add_child(s)
	if not s.configure(w):check(false,"actual mapped plateau configure");quit(3);return
	await frames(3)
	var m=JSON.parse_string(FileAccess.get_file_as_string(DolomiteMappedPlateau.PATH+"schlern_buildings.json"))
	check(int(m.source_footprint_count)==55 and m.sources.size()==2 and s.source_count==55,"actual complete 55 official CC0 footprints and matching source part records loaded")
	check(s.buildings.has(1015228) and s.buildings.has(1014318) and s.buildings.has(1014958),"all three verified Schlernhaus actual footprint IDs instantiated")
	check(s.buildings.size()>=52 and s.buildings.size()+s.skipped.size()==55,"full map footprint accounting: no silently fabricated or missing source buildings")
	var exact:=true;var shell_match:=true;var max_seat:=0.;var source_vertex_count:=0;var all_phys:=true
	for id in s.buildings:
		var rec:Dictionary=s.buildings[id];var body:StaticBody3D=rec.body;var shape:=body.get_node("ExactAuthoredExteriorCollider").shape as ConcavePolygonShape3D
		var faces:=shape.get_faces();var mesh:=body.get_node("MappedFootprintExterior").mesh as Mesh;var visual:Dictionary={}
		for k in mesh.get_surface_count():
			for v:Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:visual[Vector3i(roundi(v.x*10000),roundi(v.y*10000),roundi(v.z*10000))]=true
		for v in faces:shell_match=shell_match and visual.has(Vector3i(roundi(v.x*10000),roundi(v.y*10000),roundi(v.z*10000)))
		all_phys=all_phys and body.collision_layer==1 and body.is_in_group("scenery_obstacle") and not body.is_in_group("terrain_obstacle") and faces.size()/3==int(rec.geometry.collider_triangles)
		for j in rec.poly.size():
			var q:Vector2=rec.poly[j];var local:=q-Vector2(body.position.x,body.position.z);var ground:=w.surface_fx_height(q.x,q.y)-body.position.y-.24;var best:=INF
			for v in faces:best=minf(best,Vector3(local.x,ground,local.y).distance_to(v))
			max_seat=maxf(max_seat,best);source_vertex_count+=1
			exact=exact and best<.002
	check(exact and source_vertex_count>200,"all actual footprint ground-wall vertices match current measured physical ground and source polygon positions; max error %.6fm"%max_seat)
	check(shell_match and all_phys,"all physical building collision triangles are exact visible shell vertices; no score group or unseen wall")
	var main:Dictionary=s.buildings[1015228];var cb:StaticBody3D=main.body
	check(absf(float(main.source.area_m2)-632.0938)<.001 and Vector2(cb.position.x,cb.position.z).distance_to(Vector2(-19.5000009,507.9998786))<16.,"verified real Schlernhaus footprint area and Alpenverein independent geographic location")
	check(int(main.geometry.windows)>=30 and int(main.geometry.detail_triangles)>500 and int(main.geometry.shell_triangles)>40,"main landmark actual detailed window, facade, pitched roof geometry built")
	check(bool(main.geometry.landmark_joined_gables) and bool(main.geometry.landmark_oriel) and bool(main.geometry.landmark_belfry),"authored joined roofs, projecting bay and landmark belfry geometry enabled")
	var materials:Dictionary=s.architecture.mats
	var roof:ShaderMaterial=materials.metal_roof;var rock:ShaderMaterial=materials.landmark_stone
	check(float(roof.get_shader_parameter("roof_metalness"))<=.4 and float(roof.get_shader_parameter("roof_roughness"))>=.8 and Vector3(roof.get_shader_parameter("roof_base")).length()<.3,"bounded dark rough weathered zinc material parameters, not native visual claim")
	check(rock.get_shader_parameter("stone_color")!=null and rock.get_shader_parameter("stone_normal")!=null and rock.get_shader_parameter("stone_rough")!=null,"all three original actual CC0 rubble scan resources bound to weathered shader")
	check(s.collider_triangles==1509 and s.shell_triangles==1979,"material and decorative reveals preserve exact structural mesh and collider triangle counts")
	var fake:=Node3D.new();fake.position=cb.position;w.targets.add_child(fake);check(not s._clear_existing(main.poly),"existing fictional target overlap guards mapped building placement without moving target");fake.queue_free();await frames(2)
	# Actual longest footprint wall ray and real physical Jolt rigid contact.
	var poly:PackedVector2Array=main.poly;var i:=0;var maxlen:=0.
	for k in poly.size():
		var l:=poly[k].distance_to(poly[(k+1)%poly.size()])
		if l>maxlen:maxlen=l;i=k
	var a:=poly[i];var b:=poly[(i+1)%poly.size()];var mid:=(a+b)*.5;var direction:=(b-a).normalized();var side:=Vector2(direction.y,-direction.x)
	if Geometry2D.is_point_in_polygon(mid+side*.5,poly):side=-side
	var n:=Vector3(side.x,0,side.y);var point:=Vector3(mid.x,cb.position.y+2.7,mid.y)
	var query:=PhysicsRayQueryParameters3D.create(point+n*3.,point-n*3.,1);var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and hit.collider==cb and hit.position.distance_to(point)<.025,"actual Jolt ray contacts exact mapped Schlernhaus wall, not a blocking proxy")
	var wheel:=RigidBody3D.new();wheel.name="PhysicalMappedWallFixture";wheel.gravity_scale=0;wheel.mass=14.;wheel.collision_layer=4;wheel.collision_mask=1;wheel.contact_monitor=true;wheel.max_contacts_reported=8;wheel.continuous_cd=true;wheel.position=point+n*2.7
	var cs:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=.34;cylinder.height=.15;cs.shape=cylinder;cs.rotation.z=PI*.5;wheel.add_child(cs);w.add_child(wheel);wheel.body_entered.connect(func(body):
		if body==cb:touched=true)
	wheel.linear_velocity=-n*8.
	for tick in 72:
		await physics_frame
		if tick%12==0:print("SCHLERN WHEEL STEP ",tick," pos=",wheel.global_position," to_wall=",(wheel.global_position-point).dot(n)," vel=",wheel.linear_velocity," contacts=",wheel.get_colliding_bodies().size())
	check(touched and wheel.linear_velocity.dot(-n)<3.0,"actual Jolt rigid wheel-like body hits and decelerates at real mapped physical wall; no fabricated score")
	print("SCHLERN MAPPED SOLVER ",JSON.stringify({"engine":ProjectSettings.get_setting("physics/3d/physics_engine"),"incoming_mps":8.0,"remaining_mps":wheel.linear_velocity.length(),"contact":touched,"wall_source":1015228,"point":str(point)}))
	wheel.queue_free()
	check(is_instance_valid(s.trails) and s.trails.actual_pieces==167 and s.trails.source_segments==5639 and absf(s.trails.length_m-58351.044)<.02,"actual separately ODbL 167 clipped trail pieces / 5,639 source segments /58.35 km")
	if is_instance_valid(s.trails):
		check(s.trails.get_node_or_null("MappedTrailsAttribution/ODbLAttribution")!=null and s.trails.get_node("MappedTrailsAttribution/ODbLAttribution").text.contains("OpenStreetMap"),"actual runtime OpenStreetMap attribution displayed with mapped route source")
		check(s.trails.near_path(Vector2(-12,0),25.) and s.trails.near_path(Vector2(cb.position.x,cb.position.z),35.),"actual source mapped routes near both Petz and Schlernhaus, not invented straight line")
		# Real near-world mesh stream and exact measured seating. inspect
		# separate actual source plateau positions and eight broad bearings.
		var ground_ok:=true;var checked:=0;var route_cells:=0
		for site in [Vector2(-12,0),Vector2(cb.position.x,cb.position.z),Vector2(700,400),Vector2(1300,-950),Vector2(-1800,850),Vector2(1800,-1400),Vector2(2300,-1850),Vector2(-600,1600)]:
			s.sync(Vector3(site.x,p.height(site.x,site.y),site.y),true);await frames(2)
			route_cells+=s.trails.active.size()
			for rec in s.trails.active.values():
				var mesh:Mesh=rec.node.mesh
				for surf in mesh.get_surface_count():
					var vertices:PackedVector3Array=mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]
					for j in range(0,vertices.size(),maxi(1,vertices.size()/16)):
						var v:=vertices[j];ground_ok=ground_ok and absf(v.y-w.surface_fx_height(v.x,v.z)-.034)<.001;checked+=1
		check(ground_ok and checked>100 and route_cells>10,"actual emitted trail mesh vertices conform original measured ground with 3.4cm visual clearance, multiple map sectors")
		check(s.trails.peak_cells<=25 and s.trails.peak_triangles<45000 and s.trails.find_children("*","CollisionShape3D",true,false).is_empty(),"bounded streamed trail geometry and zero extra trail colliders")
	check(s.grass_meshes.size()>0 and s.grass_peak>0 and s.grass_peak<5000 and s.grass_peak_triangles<900000,"actual CC0 tiny source grass geometry bounded on high-cover plateau regions")
	print("SCHLERN MAPPED PLATEAU SNAPSHOT ",JSON.stringify(s.snapshot()))
	print("SCHLERN MAPPED PLATEAU QA ",tests-bad,"/",tests)
	w.queue_free();await process_frame;quit(bad)
