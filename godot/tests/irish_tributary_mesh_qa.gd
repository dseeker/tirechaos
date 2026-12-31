extends SceneTree
# Actual full-game water mesh resources, source masks/LOD and streamed solver
# terrain at the new rill. No gameplay or camera poses.
const T=preload("res://scripts/irish_meadow_tributary.gd")
const OLD_VERTICES:="f4ba36f9a50fc37bebe8395f088c6163c9d4f509ce07ed6172821a32381a6b0a"
const OLD_INDICES:="b9173359de1acd91e4aed81c1be62833e506da30df923cac3e97dad65a3f992d"
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func run()->void:
	var game:Variant=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in range(18):await physics_frame
	var world:MountainWorld=game.world
	var p:=world.regional_profile as IrishRegionalTerrain
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary")
	var expected:=requested and p.lower_brook_active
	check(p!=null and p.tributary_active==expected,"actual tributary request + real lower dependency")
	check(game.exploration_mode and game.tire.freeze and game.state=="READY","actual Free Exploration READY")
	var pose:Vector3=game.tire.global_position
	var main:=world.get_node_or_null("IrishMeadowBrook") as MeshInstance3D
	var rill:=world.get_node_or_null("IrishMeadowTributary") as MeshInstance3D
	check(main!=null and main.mesh!=null,"actual old canonical brook")
	check((rill!=null)==expected and world.lake_materials.size()==(5 if expected else 4),"actual optional new mesh and distinct material")
	if main==null:quit(3);return
	var ma:Array=main.mesh.surface_get_arrays(0)
	var mv:PackedVector3Array=ma[Mesh.ARRAY_VERTEX];var mi:PackedInt32Array=ma[Mesh.ARRAY_INDEX];var mc:PackedColorArray=ma[Mesh.ARRAY_COLOR]
	check(mv.size()==3285 and mi.size()==17472 and digest(mv)==OLD_VERTICES and digest(mi)==OLD_INDICES,"actual inherited old main mesh position and index bytes identical")
	var changed_main_colors:=0;var outside_change:=0;var max_main_depth_delta:=0.
	if expected:
		for i in mv.size():
			var pt:Vector3=mv[i]
			p.tributary_active=false;var before_depth:=clampf(pt.y-p.collision_height(pt.x,pt.z),0.,1.)
			p.tributary_active=true;var after_depth:=clampf(pt.y-p.collision_height(pt.x,pt.z),0.,1.)
			var delta:=absf(after_depth-before_depth);max_main_depth_delta=maxf(max_main_depth_delta,delta)
			if delta>.0001:
				changed_main_colors+=1
				if pt.x<T.START or pt.x>T.GROUND_END or absf(pt.z-T.center(pt.x))>T.BANK_MAX:outside_change+=1
		check(outside_change==0,"old main depth changes only in actual local joining shoulder")
	var row:Dictionary={};var material_ok:=false
	if expected and rill!=null:
		var a:Array=rill.mesh.surface_get_arrays(0)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ind:PackedInt32Array=a[Mesh.ARRAY_INDEX];var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var sections:=T.render_sections();var max_vertex:=0.;var max_color:=0.;var overlap:=0;var nonzero:=0
		for i in sections.size():
			var x:float=sections[i];var b:=T.water_bounds(x);var y:=T.level(x)
			for j in 9:
				var k:=i*9+j;var z:=lerpf(b.x,b.y,float(j)/8.)
				if k>=v.size():continue
				max_vertex=maxf(max_vertex,v[k].distance_to(Vector3(x,y,z)))
				var expected_depth:=clampf(y-p.collision_height(x,z),0.,1.) if b.y-b.x>.01 else 0.
				max_color=maxf(max_color,absf(colors[k].r-expected_depth))
				if colors[k].r>.005:nonzero+=1
				if v[k].z>T.main_left_edge(v[k].x)+.0001:overlap+=1
		check(sections.size()==99 and v.size()==891 and ind.size()==4704 and colors.size()==v.size(),"actual complete tributary indexed mesh")
		check(max_vertex<.0002 and max_color<.005 and overlap==0 and nonzero>300,"actual canonical clipped geometry and true bed-depth colors")
		var mm:=main.material_override as ShaderMaterial;var tm:=rill.material_override as ShaderMaterial
		material_ok=tm!=null and mm!=null and tm!=mm and tm.shader==mm.shader and tm.render_priority==mm.render_priority and tm.get_shader_parameter("meadow_water_art")==mm.get_shader_parameter("meadow_water_art") and world.lake_materials.has(tm)
		check(material_ok,"actual distinct live clone of selected brook water material")
		row={"vertices":v.size(),"indices":ind.size(),"vertex_sha":digest(v),"index_sha":digest(ind),"depth_color_sha":digest(colors),"max_vertex_error":max_vertex,"max_depth_color_error":max_color,"overlap_errors":overlap,"wet_vertices":nonzero}
	var lod:Dictionary=world.regional_stream.irish_visual_spacings
	var wet:=0;var wet_lod:=0;var old_wet:=0
	for x in range(90,841,2):
		for z in range(-240,241,2):
			var id:=world.water_site_at(float(x),float(z))
			if id<0:continue
			if id==4:
				wet+=1
				var k:=Vector2i(((Vector2(x,z)-p.minimum)/float(RegionalTerrainScale.TILE)).floor())
				if int(lod.get(k,0))==2:wet_lod+=1
			else:old_wet+=1
	check(wet==(97 if expected else 0) and wet_lod==wet and old_wet>=1395,"actual complete source wet tributary lattice and exact 2m LOD")
	game.set_process(false);game.set_physics_process(false)
	var rays:=0;var max_ray:=0.
	for x in [580.,610.,640.,652.]:
		var c:=T.center(x)
		for dz in [-4.,0.,4.]:
			var q:=Vector2(x,c+dz);var h:=world.surface_fx_height(q.x,q.y)
			world.sync_region(Vector3(q.x,h,q.y))
			for j in range(8):await physics_frame
			var ray:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x,h+8.,q.y),Vector3(q.x,h-8.,q.y),1,[game.tire.get_rid()]))
			if not ray.is_empty() and ray.collider==world.surface:rays+=1;max_ray=maxf(max_ray,absf(ray.position.y-h))
	check(rays==12 and max_ray<.03,"actual streamed solver terrain exact source profile at rill")
	check(game.tire.freeze and game.tire.global_position==pose and game.stage_score==0 and not FileAccess.file_exists("user://descent_career_v2.cfg"),"inspection preserves tire, score and career")
	print("IRISH_TRIBUTARY_ACTUAL_MESH ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":p.tributary_active,"main_vertex_sha":digest(mv),"main_index_sha":digest(mi),"main_color_sha":digest(mc),"changed_main_depth_vertices":changed_main_colors,"main_depth_outside_change":outside_change,"max_main_depth_delta":max_main_depth_delta,"tributary_mesh":row,"material_clone":material_ok,"wet_posts":wet,"wet_lod":wet_lod,"old_wet":old_wet,"actual_rays":rays,"max_ray_error":max_ray,"native_raster_proven":false}))
	game.trace.close()
	quit(0 if failures==0 else 1)
