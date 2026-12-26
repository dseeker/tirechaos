extends SceneTree
## Mesh-only test; does not activate a world, targets, shadowmaps, or gameplay.
## Source fixture works in a full checkout or isolated tiny Godot project.
func _initialize()->void:call_deferred("run")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var w:=EverestTerrain.new()
	var dem=EverestTerrain.DEM
	w.geology_colors.resize(dem.dimensions.x*dem.dimensions.y)
	var base_rock:=0.0;var new_rock:=0.0;var altered:=0;var gentle_snow_preserved:=true;var zones:={}
	for z in dem.dimensions.y:
		for x in dem.dimensions.x:
			var shape:=EverestMaterialCoverage.shape_at(dem,x,z)
			w.geology_colors[z*dem.dimensions.x+x]=shape
			var xz:Vector2=dem.origin_m+Vector2(x,z)*dem.spacing_m
			var altitude:float=dem.sample_vertex(x,z)+dem.absolute_datum_m
			var n:=EverestMaterialCoverage.source_normal(dem,x,z)
			var a:float=EverestMaterialCoverage.weights(xz,altitude,n,shape).rock
			var b:float=EverestMaterialCoverage.weights(xz,altitude,n,shape,true).rock
			base_rock+=a;new_rock+=b
			if b-a>.01:altered+=1
			if n.y>.945:gentle_snow_preserved=gentle_snow_preserved and is_equal_approx(a,b)
			var zone:=0 if altitude<6500.0 else (1 if altitude<7500.0 else 2)
			var q:=Vector3i(0 if x<128 else 1,0 if z<128 else 1,zone)
			var totals:Vector3=zones.get(q,Vector3.ZERO)
			zones[q]=totals+Vector3(a,b,1.0)
	var coarse_tri:=0;var exact_tri:=0;var max_error:=0.0;var max_normal_error:=0.0;var equal_fine:=true;var edges:=true
	var cached:Dictionary={}
	for z in EverestTerrain.CHUNKS:
		for x in EverestTerrain.CHUNKS:
			var k:=Vector2i(x,z)
			w.survey_relief_visual=false
			var coarse:=w._scenic_mesh(k).surface_get_arrays(0)
			coarse_tri+=int(coarse[Mesh.ARRAY_INDEX].size()/3)
			w.survey_relief_visual=true
			var exact:=w._scenic_mesh(k).surface_get_arrays(0)
			var fine:=w._fine_mesh(k).surface_get_arrays(0)
			for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
				equal_fine=equal_fine and exact[channel]==fine[channel]
			var verts:PackedVector3Array=exact[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=exact[Mesh.ARRAY_NORMAL]
			var idx:PackedInt32Array=exact[Mesh.ARRAY_INDEX]
			exact_tri+=int(idx.size()/3)
			var p0:=w._chunk_origin(k)
			for i in verts.size():
				var p:=verts[i]+p0
				max_error=maxf(max_error,absf(p.y-dem.height(p.x,p.z)))
				var expected:=EverestMaterialCoverage.source_normal(dem,x*32+i%33,z*32+int(i/33))
				max_normal_error=maxf(max_normal_error,normals[i].distance_to(expected))
			for i in range(0,idx.size(),3):
				var p:Vector3=(verts[idx[i]]+verts[idx[i+1]]+verts[idx[i+2]])/3.0+p0
				max_error=maxf(max_error,absf(p.y-dem.height(p.x,p.z)))
			# Every boundary post and source normal shared exactly with left/top
			# neighbors; no LOD skirt or mismatch as physics enters/leaves tile.
			if x>0:
				var previous:Array=cached[Vector2i(x-1,z)]
				for j in 33:
					edges=edges and (verts[j*33]+p0).is_equal_approx(previous[0][j*33+32]+w._chunk_origin(Vector2i(x-1,z))) and normals[j*33].is_equal_approx(previous[1][j*33+32])
			if z>0:
				var previous:Array=cached[Vector2i(x,z-1)]
				for j in 33:
					edges=edges and (verts[j]+p0).is_equal_approx(previous[0][32*33+j]+w._chunk_origin(Vector2i(x,z-1))) and normals[j].is_equal_approx(previous[1][32*33+j])
			cached[k]=[verts,normals]
	check(cached.size()==64,"all 64 measured tiles")
	check(coarse_tri==22528,"original coarse visual topology")
	check(exact_tri==131072,"full source density bounded 131072 triangles")
	check(equal_fine,"exact visual/authoritative fine vertex, index, normals and color arrays")
	check(max_error<.002,"all vertices and triangle centroids match original DEM query, topological height error <2mm")
	check(max_normal_error<.002,"all shared source normals match within packed mesh tolerance")
	check(edges,"all 112 shared tile edges match exact positions and quantized source normals")
	var tx:Texture2D=load("res://assets/elevation/everest/everest_survey_relief.png")
	check(tx!=null and tx.get_width()==257 and tx.get_height()==257,"registered visibility map covers every source post")
	check(gentle_snow_preserved,"gentle slopes retain existing snow/ice material coverage")
	check(altered>1000 and new_rock>base_rock,"measured slope/shape exposed rock contrast applied across map")
	print("Everest all-map original mean rock=",base_rock/float(dem.dimensions.x*dem.dimensions.y)," revised=",new_rock/float(dem.dimensions.x*dem.dimensions.y)," changed posts >.01=",altered)
	print("Material coverage by quadrant and altitude band (old, revised, samples): ",zones)
	print("Everest native terrain mesh QA old triangles=",coarse_tri," exact triangles=",exact_tri," max mesh error=",max_error," normal error=",max_normal_error," assertions=",checks," failures=",failures)
	w.free();quit(failures)
