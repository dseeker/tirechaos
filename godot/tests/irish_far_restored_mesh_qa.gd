extends SceneTree
# Actual streamed 2m mesh and collision shapes at seven geographic anchors.
# Headless verifies mesh resource, not native raster.
const LOD=preload("res://scripts/irish_meadow_render_lod.gd")
const PTS:=[Vector2(340.,-350.),Vector2(620.,350.),Vector2(940.,-350.),Vector2(940.,0.),Vector2(940.,350.),Vector2(1130.,0.),Vector2(1130.,350.)]
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var game:Variant=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in range(18):await physics_frame
	var world:MountainWorld=game.world
	var p:=world.regional_profile as IrishRegionalTerrain
	var s:RegionalTerrainStream=world.regional_stream
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_far_geomorphology")
	check(p!=null and p.far_geomorph_active==requested and p.far_geomorph_field.field.size()==(21901 if requested else 0),"actual loaded profile flag/cache")
	check(game.exploration_mode and game.state=="READY" and game.tire.freeze,"actual Free Exploration READY")
	var pose:Vector3=game.tire.global_position
	game.set_process(false);game.set_physics_process(false)
	var rows:Array=[]
	for q:Vector2 in PTS:
		var y:=p.collision_height(q.x,q.y)
		world.sync_region(Vector3(q.x,y,q.y),Vector3.ZERO)
		for j in range(8):await physics_frame
		var k:=s._key(Vector3(q.x,y,q.y))
		check(s.fine.has(k),"actual fine tile loaded "+str(q))
		if not s.fine.has(k):continue
		var tile:Dictionary=s.fine[k]
		var mesh:ArrayMesh=tile.visual.mesh
		var shape:ConcavePolygonShape3D=tile.shape.shape
		var ori:Vector3=tile.visual.position
		var ar:Array=mesh.surface_get_arrays(0)
		var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
		var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
		var faces:=shape.get_faces()
		var max_vertex:=0.;var max_face:=0.
		for pt:Vector3 in v:max_vertex=maxf(max_vertex,absf(pt.y-p.height(ori.x+pt.x,ori.z+pt.z)))
		if faces.size()==idx.size():
			# Actual shape uses exact same three source vertices per triangle:
			# allow winding reversal, not geometric movement or extra faces.
			for i in range(0,idx.size(),3):
				for j in range(3):
					var pt:Vector3=faces[i+j]
					var d:=minf(pt.distance_to(v[idx[i]]),minf(pt.distance_to(v[idx[i+1]]),pt.distance_to(v[idx[i+2]])))
					max_face=maxf(max_face,d)
		else:max_face=INF
		var recreated:=mesh.create_trimesh_shape() as ConcavePolygonShape3D
		var exact_engine_faces:bool=recreated.get_faces().to_byte_array()==faces.to_byte_array()
		check(max_vertex<.00005 and exact_engine_faces,"actual source mesh/collision engine-equivalent exact face bytes "+str(q))
		var m:=LOD.visual_mesh(p,ori,4,s._indices(160/4),false)
		var av:Array=m.surface_get_arrays(0)
		var vv:PackedVector3Array=av[Mesh.ARRAY_VERTEX]
		var ii:PackedInt32Array=av[Mesh.ARRAY_INDEX]
		var max_lod:=0.
		for pt:Vector3 in vv:max_lod=maxf(max_lod,absf(pt.y-p.height(ori.x+pt.x,ori.z+pt.z)))
		check(vv.size()==1681 and ii.size()==9600 and max_lod<.00005,"actual 4m visual-builder sampled posts "+str(q))
		var ray_error:=0.;var ray_count:=0
		for off:Vector2 in [Vector2.ZERO,Vector2(1.125,.75),Vector2(-1.3,1.55)]:
			var a:=q+off;var h:=p.collision_height(a.x,a.y)
			var ray:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x,h+20.,a.y),Vector3(a.x,h-20.,a.y),1,[game.tire.get_rid()]))
			if not ray.is_empty() and ray.collider==world.surface:
				ray_count+=1;ray_error=maxf(ray_error,absf(ray.position.y-h))
		check(ray_count==3 and ray_error<.03,"actual solver terrain rays "+str(q))
		rows.append({"xz":[q.x,q.y],"terrain_height":y,"tile":str(k),"mesh_vertices":v.size(),"collision_triangles":faces.size()/3,"source_error":max_vertex,"face_error":max_face,"exact_engine_faces":exact_engine_faces,"lod_vertices":vv.size(),"lod_source_error":max_lod,"ray_count":ray_count,"ray_error":ray_error})
	check(game.tire.freeze and game.tire.global_position==pose and game.stage_score==0 and not FileAccess.file_exists("user://descent_career_v2.cfg"),"inspection preserves actual tire and career")
	print("FAR_RESTORED_MESH ",JSON.stringify({"requested":requested,"active":p.far_geomorph_active,"checks":checks,"failures":failures,"native_raster_proven":false,"rows":rows}))
	game.trace.close()
	quit(0 if failures==0 else 1)
