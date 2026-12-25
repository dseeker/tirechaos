extends SceneTree
## Actual height profiles and render mesh edge curves, plus actual 1m Jolt
## collider data. No renderer draw inferred from headless; capture separately.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var profiles:Array[RegionalTerrainScale]=[IrishRegionalTerrain.new(),RegionalTerrainScale.new(),DolomiteRadialTerrain.new(),CalderaRegion.new(),CalderaRadialRegion.new()]
	var stages:Array[int]=[0,1,2,3,3]
	const TILE:=RegionalTerrainScale.TILE
	var strips:=0;var vertex_count:=0;var max_error:=0.0;var max_area_error:=0.0;var max_depth:=0.0;var total_crossings:=0
	for i in profiles.size():
		var p:=profiles[i];p.configure(stages[i]);p.enable_dense_geometry()
		var valid:=true;var geom_count:=0;var profile_depth:=0.0
		var medium:=maxi(4,p.coarse_spacing_m/4)
		# True map edges plus interior tile edges. Every origin aligned to
		# actual 160m tile grid and each sample remains within the original map.
		var center:=p.minimum+((Vector2(-12,0)-p.minimum)/TILE).floor()*TILE
		var middle:=p.minimum+((p.maximum-p.minimum)*.5/TILE).floor()*TILE
		var origins:Array[Vector2]=[p.minimum+Vector2(TILE,TILE),p.maximum-Vector2(TILE*2,TILE*2),Vector2(p.minimum.x,p.minimum.y+TILE*3),Vector2(p.maximum.x,p.maximum.y-TILE),Vector2(p.minimum.x+TILE*3,p.minimum.y),Vector2(p.maximum.x-TILE,p.maximum.y),center,center+Vector2.RIGHT*TILE,center+Vector2.DOWN*TILE,middle]
		for k in origins.size():
			var origin:=origins[k]
			var along:=Vector2.DOWN if k in [0,1,2,3,6,8] else Vector2.RIGHT
			for pair in [Vector2i(1,p.coarse_spacing_m),Vector2i(1,medium),Vector2i(medium,p.coarse_spacing_m),Vector2i(p.coarse_spacing_m,p.coarse_spacing_m)]:
				var d:=RegionalLodSeam.edge_geometry(p,origin,along,pair.x,pair.y)
				var vertices:PackedVector3Array=d.vertices;var indices:PackedInt32Array=d.indices
				if pair.x==pair.y:
					valid=valid and vertices.is_empty() and indices.is_empty() and d.area_m2==0.0;continue
				if vertices.is_empty():continue
				geom_count+=1;strips+=1;vertex_count+=vertices.size();total_crossings+=d.crossings
				profile_depth=maxf(profile_depth,d.max_gap_m);max_depth=maxf(max_depth,d.max_gap_m)
				var area:=0.0
				for j in range(0,indices.size(),6):
					var a:=vertices[indices[j]];var b:=vertices[indices[j+1]];var c:=vertices[indices[j+2]]
					area+=(b-a).cross(c-a).length()*.5
					valid=valid and indices[j]==indices[j+3] and indices[j+1]==indices[j+5] and indices[j+2]==indices[j+4]
				var area_error:=absf(area-float(d.area_m2));max_area_error=maxf(max_area_error,area_error)
				valid=valid and area_error<maxf(.04,float(d.area_m2)*.002)
				for v in vertices:
					var q:=Vector2(v.x,v.z);var rel:=q-origin;var t:=rel.dot(along)
					var a:=RegionalLodSeam.edge_height(p,origin,along,t,pair.x);var b:=RegionalLodSeam.edge_height(p,origin,along,t,pair.y)
					var error:=minf(absf(v.y-a),absf(v.y-b));max_error=maxf(max_error,error)
					valid=valid and v.is_finite() and error<.002 and absf(rel.cross(along))<.001 and t>=-.001 and t<=TILE+.001
					valid=valid and q.x>=p.minimum.x-.001 and q.x<=p.maximum.x+.001 and q.y>=p.minimum.y-.001 and q.y<=p.maximum.y+.001
				# Real ArrayMesh created even via headless dummy renderer. Surface
				# normal is the true local top normal, not a dark downward wall.
				var rendered_mesh:=RegionalLodSeam.mesh(p,d)
				valid=valid and rendered_mesh!=null and rendered_mesh.get_surface_count()==1
				if rendered_mesh!=null:
					var aa:=rendered_mesh.surface_get_arrays(0);var ns:PackedVector3Array=aa[Mesh.ARRAY_NORMAL]
					valid=valid and ns.size()==vertices.size()
					for n in ns:valid=valid and n.is_finite() and n.y>=0.0
		# Shared scenic ring uses identical coarse posts along the physical edge.
		var ax:=ScenicTerrainApron.axis(p.minimum.x,p.maximum.x,float(p.coarse_spacing_m))
		var az:=ScenicTerrainApron.axis(p.minimum.y,p.maximum.y,float(p.coarse_spacing_m))
		for x in ax.inside:
			valid=valid and absf(ScenicTerrainApron.height(Vector2(x,p.minimum.y),p)-p.height(x,p.minimum.y))<.00001
		for z in az.inside:
			valid=valid and absf(ScenicTerrainApron.height(Vector2(p.maximum.x,z),p)-p.height(p.maximum.x,z))<.00001
		check(valid and geom_count>0,"profile %d exact mixed-edge coverage, apron coarse posts and no same-tier skirts"%i)
		print("LOD SEAM PROFILE ",i," mixed_strips=",geom_count," max_actual_gap_m=",profile_depth)
	check(strips>=60 and vertex_count>1000 and total_crossings>0,"actual 1m mixed LOD samples, split crossing strips and no arbitrary depth")
	print("LOD SEAM SUMMARY strips=",strips," vertices=",vertex_count," crossings=",total_crossings," max_edge_error_m=",max_error," max_area_error_m2=",max_area_error," maximum_existing_gap_m=",max_depth)
	# Actual radial stage and exact native Jolt heightfield data. Visual seam
	# connectors cannot modify collider identity, vertex data, routes or score.
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2
	check(g._career_set_stage(2,CareerProgress.Mode.CAREER),"actual unlocked radial Dolomite")
	await ticks(4)
	var stream:RegionalTerrainStream=g.world.regional_stream;var p:DolomiteRadialTerrain=g.world.regional_profile
	check(p.dense_geometry and p.fine_spacing_m==1,"actual 1m dense playable terrain")
	var key:Vector2i=stream.fine.keys()[0];var entry:Dictionary=stream.fine[key];var body:CollisionShape3D=entry.shape
	var shape:HeightMapShape3D=body.shape
	check(shape!=null and shape.map_width==161 and shape.map_depth==161,"actual unmodified 161x161 Jolt shape")
	var base:=stream._origin(key);var max_height_error:=0.0
	for ix in [0,17,80,143,160]:
		for iz in [0,19,80,141,160]:max_height_error=maxf(max_height_error,absf(shape.map_data[iz*161+ix]-p.height(base.x+ix,base.z+iz)))
	check(max_height_error<.0002,"actual collider posts exactly equal authored 1m geometry")
	# New base mesh removes only artificial extruded faces, never top faces.
	var old:=stream._mesh(key,p.coarse_spacing_m,true);var now:=stream._mesh(key,p.coarse_spacing_m,false)
	var oa:=old.surface_get_arrays(0);var na:=now.surface_get_arrays(0)
	var ov:PackedVector3Array=oa[Mesh.ARRAY_VERTEX];var nv:PackedVector3Array=na[Mesh.ARRAY_VERTEX]
	var oi:PackedInt32Array=oa[Mesh.ARRAY_INDEX];var ni:PackedInt32Array=na[Mesh.ARRAY_INDEX]
	check(ov.size()>nv.size() and oi.size()>ni.size() and ov.slice(0,nv.size())==nv and oi.slice(0,ni.size())==ni,"actual unchanged coarse top vertices/triangles; only redundant skirt removed")
	check(stream.collider.collision_layer==1 and stream.fine.size()>0 and entry.shape==body and body.shape==shape,"same authoritative physics collider/identity")
	var baseline:bool="--baseline-regional-seams" in OS.get_cmdline_user_args()
	check(stream.bridges_enabled!=baseline,"actual selected regional visual seam policy")
	# Exercise actual renderer-node ownership even in dummy mode. These
	# meshes are visual-only; no graphics quality asserted. Restore the
	# original headless streamer before the ordinary launch.
	var collider_count:=stream.collider.get_child_count()
	stream.dense_visuals=true;stream._reconcile_lod_seams()
	if not baseline:
		var owners:=true;var names:Dictionary={}
		for edge:Vector3i in stream.seam_nodes:
			var node:MeshInstance3D=stream.seam_nodes[edge]
			owners=owners and not names.has(node.name) and node.material_override==stream.material and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.get_child_count()==0
			names[node.name]=true
		check(owners and stream.seam_nodes.size()>0 and stream.collider.get_child_count()==collider_count,"actual 1m stream creates one-owner visual meshes with shared material and zero extra collision")
		var builds:=stream.seam_builds;var count:=stream.seam_nodes.size()
		stream._reconcile_lod_seams()
		check(stream.seam_builds==builds and stream.seam_nodes.size()==count,"actual unchanged edge signatures avoid rebuild or duplicate nodes")
		for edge in stream.seam_signatures.keys():stream._drop_seam(edge)
		check(stream.seam_nodes.is_empty() and stream.seam_signatures.is_empty() and stream.collider.get_child_count()==collider_count,"actual visual edge retirement leaves physical collider unchanged")
	else:check(stream.seam_nodes.is_empty(),"actual baseline uses no exact connector meshes")
	stream.dense_visuals=false
	g._select_tire(3);g.slow_enabled=false;g.aim_slider.value=45.0;g.power_slider.value=g.power_slider.max_value;g.launch();await ticks(600)
	check(g.tire.position.is_finite() and g.tire.linear_velocity.is_finite() and g.total_path>0,"actual natural legal tire launch remains finite")
	print("LOD SEAM ACTUAL PHYSICS ",JSON.stringify({"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"mass":g.tire.mass,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"path_m":g.total_path,"state":g.state,"shape_error_m":max_height_error}))
	print("LOD SEAM QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
