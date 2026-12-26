class_name RegionalTerrainStream
extends Node3D
## Bounded exact local collision tiles under one stable StaticBody3D.
## Far tiles are coarse visual-only subsets of identical height sampling.
## No path-follow or tire force. Seam vertices sample common world metres.
const TILE:=RegionalTerrainScale.TILE
const FINE_SPACING:=2
const COARSE_SPACING:=16
const MAX_FINE:=12
var profile:RegionalTerrainScale
var collider:StaticBody3D
var material:ShaderMaterial
var coarse:Dictionary={}
var fine:Dictionary={}
var center_key:=Vector2i(-999,-999)
var ahead_key:=Vector2i(-999,-999)
var detail_quadrant:=Vector2i.ZERO
var peak_collision_triangles:=0
var peak_mesh_build_ms:=0.0
var peak_cached_upload_ms:=0.0
var peak_prefetch_ms:=0.0
var peak_array_cache:=0
var cache_hits:=0
var ready_cache_hits:=0
var prefetch_waits:=0
var peak_ready_upload_ms:=0.0
var peak_join_wait_ms:=0.0
var cache_misses:=0
var dense_visuals:=false
var dense_indices:=PackedInt32Array()
var last_dense_heightmap:=PackedFloat32Array()
var prefetch_thread:=Thread.new()
var prefetch_key:=Vector2i(-999,-999)
var prefetched:Dictionary={}
var base_meshes:Dictionary={}
var medium_tiles:Dictionary={}
var medium_wanted:Dictionary={}
var peak_medium_tiles:=0
var peak_medium_build_ms:=0.0
var peak_fine:=0
var builds:=0
var world:Node3D
var last_position:=Vector3.INF
var rocks_mesh:Mesh
# Visual-only exact LOD connectors, one canonical owner per edge. Baseline
# downward skirts remain available exclusively for matched visual QA.
var seam_nodes:Dictionary={}
var seam_signatures:Dictionary={}
var peak_seams:=0
var seam_builds:=0
var peak_seam_build_ms:=0.0
var bridges_enabled:=true
var survey_cliff_spacings:Dictionary={}
var survey_static_edges:Dictionary={}
var survey_grid_indices:Dictionary={}
var survey_facet_keys:Dictionary={}
var survey_facet_stats:Dictionary={}
var survey_facet_mapwide:=false
var survey_facet_centers:Dictionary={}
var survey_facet_active:Dictionary={}
var survey_facet_wanted:Array[Vector2i]=[]
var survey_facet_worker:=Thread.new()
var survey_facet_build_key:=Vector2i(-999,-999)
var survey_facet_tick:=1.0
var survey_facet_peak:=0
var survey_facet_uploads:=0
var survey_facet_retires:=0
var survey_facet_discards:=0
var survey_facet_peak_upload_ms:=0.0
var geographic_horizon_metrics:Dictionary={}
# Native Highland source detail is a visual-only profile, not a physical LOD.
var highland_visual_plan:Dictionary={}
var highland_root_relief:HighlandCanopyRootRelief
var highland_measured_normal_material:ShaderMaterial
var base_visual_build_ms:=0.0
var base_visual_peak_ms:=0.0
var base_visual_triangles:=0
var apron_visual_triangles:=0
var visual_configure_ms:=0.0
var highland_shadow_tick:=0.0
var highland_shadow_tiles:Dictionary={}
var highland_shadow_peak:=0
var highland_shadow_triangles_peak:=0
var highland_shadow_update_peak_ms:=0.0
var highland_seam_raw_gap_peak_m:=0.0
var highland_seam_area_peak_m2:=0.0
func configure(land:Node3D,info:RegionalTerrainScale,body:StaticBody3D,mat:ShaderMaterial)->void:
	var configure_start:=Time.get_ticks_usec()
	world=land
	profile=info
	collider=body
	material=mat
	dense_visuals=DisplayServer.get_name()!="headless"
	bridges_enabled=RegionalLodSeam.allowed()
	if bridges_enabled and profile is DolomiteSurveyTerrain and DolomiteSurveyCliffDetail.allowed():survey_cliff_spacings=DolomiteSurveyCliffDetail.tile_spacings()
	if bridges_enabled and profile is HighlandSurveyTerrain and HighlandSurveyCliffDetail.allowed():
		highland_visual_plan=HighlandSurveyCliffDetail.plan(profile)
		if not highland_visual_plan.is_empty():
			survey_cliff_spacings=highland_visual_plan.spacings
			if HighlandCanopyRootRelief.allowed():
				var patch:=HighlandCanopyRootRelief.new()
				if patch.configure(profile,survey_cliff_spacings):highland_root_relief=patch
				else:push_warning("Original source root relief not activated: "+patch.status)
			if "--highland-adaptive-source-normals" in OS.get_cmdline_user_args() and material.shader.resource_path in ["res://shaders/highland_observed_habitat.gdshader","res://shaders/highland_regional_scan.gdshader"]:
				highland_measured_normal_material=material.duplicate() as ShaderMaterial
				highland_measured_normal_material.set_shader_parameter("measured_cliff_normals",true)
	if profile is DolomiteSurveyTerrain and not survey_cliff_spacings.is_empty() and DolomiteCliffFacetPilot.allowed():
		survey_facet_mapwide=DolomiteCliffFacetPilot.mapwide_allowed()
		survey_facet_keys=DolomiteCliffFacetPilot.keys(survey_facet_mapwide)
		if survey_facet_mapwide:
			for k in survey_facet_keys:
				var o:=_origin(k)+Vector3(TILE*.5,0,TILE*.5)
				o.y=profile.height(o.x,o.z);survey_facet_centers[k]=o
	set_process(profile.dense_geometry and dense_visuals)
	if profile.dense_geometry:
		dense_indices=_indices(TILE/profile.fine_spacing_m)
	var dims:=Vector2i(profile.dimensions()/TILE)
	for iz in dims.y:
		for ix in dims.x:
			var k:=Vector2i(ix,iz)
			if DisplayServer.get_name()=="headless":
				coarse[k]=null
			else:
				var m:=MeshInstance3D.new()
				var mesh_start:=Time.get_ticks_usec()
				m.mesh=_mesh(k,int(survey_cliff_spacings.get(k,profile.coarse_spacing_m)),profile.dense_geometry and not bridges_enabled)
				var ms:=float(Time.get_ticks_usec()-mesh_start)/1000.
				base_visual_build_ms+=ms;base_visual_peak_ms=maxf(base_visual_peak_ms,ms)
				var measured_mesh:=m.mesh as ArrayMesh
				if measured_mesh!=null:base_visual_triangles+=measured_mesh.surface_get_array_index_len(0)/3
				m.material_override=highland_measured_normal_material if highland_measured_normal_material!=null and int(survey_cliff_spacings.get(k,profile.coarse_spacing_m))<=4 else material
				# Highland selectively enables a bounded actual coarse caster set
				# after the camera exists; never cast the entire map/apron by default.
				m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not survey_cliff_spacings.is_empty() and highland_visual_plan.is_empty() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.position=_origin(k)
				add_child(m)
				coarse[k]=m
				if profile.dense_geometry:base_meshes[k]=m.mesh
	if not survey_cliff_spacings.is_empty():
		for k in survey_cliff_spacings:
			if int(survey_cliff_spacings[k])!=profile.coarse_spacing_m:_add_edges(k,survey_static_edges)
	if DisplayServer.get_name()!="headless":
		if profile.stage!=0:rocks_mesh=world._import_mesh("boulder")
		_build_far_landscape()
	sync(Vector3(-12.0,profile.height(-12,0),0),Vector3.ZERO)
	visual_configure_ms=float(Time.get_ticks_usec()-configure_start)/1000.
	if highland_root_relief!=null and DisplayServer.get_name()!="headless":print("HIGHLAND CANOPY ROOT VISUAL RELIEF ",JSON.stringify(highland_root_relief.snapshot()))
# Nonphysical scenic ring: exact inside-boundary elevations and matched
# coarse edge tessellation, then restrained distant landforms. Never
# extrapolate the playable quadratic basin outside its designed bounds.
func _scenic_height(x:float,z:float)->float:
	return ScenicTerrainApron.height(Vector2(x,z),profile)
func _scenic_normal(x:float,z:float)->Vector3:
	return ScenicTerrainApron.normal(Vector2(x,z),profile)
func _build_far_landscape()->void:
	var lo:=profile.minimum;var hi:=profile.maximum
	var outer_step:=20.0 if not survey_cliff_spacings.is_empty() else (40.0 if profile.has_method("surveyed_apron_height") else ScenicTerrainApron.OUTER_STEP_M)
	if profile.has_method("surveyed_apron_spacing"):outer_step=float(profile.call("surveyed_apron_spacing"))
	var footprint:=ScenicTerrainApron.bounds(profile)
	var axes_x:=ScenicTerrainApron.axis(lo.x,hi.x,float(profile.coarse_spacing_m),outer_step,footprint.position.x,footprint.end.x)
	var axes_z:=ScenicTerrainApron.axis(lo.y,hi.y,float(profile.coarse_spacing_m),outer_step,footprint.position.y,footprint.end.y)
	var far_mat:=material.duplicate() as ShaderMaterial
	far_mat.set_shader_parameter("distant_backdrop",true)
	# Shared mixed-resolution axes across four strips eliminate corner
	# T-junctions and exact coarse-inner-boundary sampling mismatch.
	var areas:=[ [axes_x.low,axes_z.full],[axes_x.high,axes_z.full],[axes_x.inside,axes_z.low],[axes_x.inside,axes_z.high] ]
	for ai in areas.size():
		var area:Array=areas[ai]
		var xs:PackedFloat32Array=area[0];var zs:PackedFloat32Array=area[1]
		var nx:=xs.size()-1;var nz:=zs.size()-1
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ix in nx+1:
			for iz in nz+1:
				var x:float=xs[ix];var z:float=zs[iz]
				st.set_normal(_scenic_normal(x,z))
				st.set_uv(Vector2(x,z)/3.2)
				st.add_vertex(Vector3(x,_scenic_height(x,z),z))
		for ix in nx:
			for iz in nz:
				var a:=ix*(nz+1)+iz;var b:=a+nz+1
				for i in [a,b,a+1,b,b+1,a+1]:st.add_index(i)
		if not bridges_enabled:
			# Render-only seam skirt below exact inner edge for the occasional
			# fine physical tile reaching the coarse ring. No extra collisions.
			var inner:PackedFloat32Array=axes_z.inside if ai<2 else axes_x.inside
			var fixed_edge:float=lo.x if ai==0 else (hi.x if ai==1 else (lo.y if ai==2 else hi.y))
			var index:=(nx+1)*(nz+1)
			var n:=Vector3.LEFT if ai==0 else (Vector3.RIGHT if ai==1 else (Vector3.FORWARD if ai==2 else Vector3.BACK))
			var depth:=maxf(2.0,float(profile.coarse_spacing_m)*.40)
			for k in inner.size()-1:
				var p0:=Vector2(fixed_edge,inner[k]) if ai<2 else Vector2(inner[k],fixed_edge)
				var p1:=Vector2(fixed_edge,inner[k+1]) if ai<2 else Vector2(inner[k+1],fixed_edge)
				var v0:=Vector3(p0.x,_scenic_height(p0.x,p0.y),p0.y);var v1:=Vector3(p1.x,_scenic_height(p1.x,p1.y),p1.y)
				for v in [v0,v1,v0-Vector3.UP*depth,v1-Vector3.UP*depth]:
					st.set_normal(n);st.set_uv(Vector2(v.x,v.z)/3.2+Vector2(0,v.y*.005));st.add_vertex(v)
				for i in [0,1,2,1,3,2,0,2,1,1,2,3]:st.add_index(index+i)
				index+=4
		st.generate_tangents()
		var m:=MeshInstance3D.new();m.name="ScenicApron_%d"%ai
		m.mesh=st.commit();m.material_override=far_mat
		var apron_mesh:=m.mesh as ArrayMesh
		if apron_mesh!=null:apron_visual_triangles+=apron_mesh.surface_get_array_index_len(0)/3
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not survey_cliff_spacings.is_empty() and highland_visual_plan.is_empty() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	# Existing 8.32km regional survey apron remains untouched. New actual
	# geographic exterior starts on the exact same displayed outer axis.
	if DolomiteGeographicHorizon.active(profile):
		var horizon:=DolomiteGeographicHorizon.new()
		if horizon.configure(profile as DolomiteSurveyTerrain):
			var macro:Texture2D=null
			if DolomiteSurveyArt.allowed():macro=load(DolomiteSurveyArt.PATH+"schlern_macro.jpg") as Texture2D
			horizon.install(self,axes_x.full,far_mat,macro)
			geographic_horizon_metrics=horizon.metrics.duplicate()

func _origin(k:Vector2i)->Vector3:
	var q:=profile.minimum+Vector2(k)*TILE
	return Vector3(q.x,0,q.y)
func _key(p:Vector3)->Vector2i:
	var q:=(Vector2(p.x,p.z)-profile.minimum)/TILE
	return Vector2i(floori(q.x),floori(q.y))
# Static measured adaptive survey visual mesh. Packed arrays avoid millions
# of SurfaceTool calls; exact original field positions, no collision changes.
func _survey_visual_mesh(k:Vector2i,spacing:int)->ArrayMesh:
	if highland_root_relief!=null and highland_root_relief.tiles.has(k) and spacing==int(survey_cliff_spacings.get(k,0)):
		var patched:=highland_root_relief.build(k,spacing)
		if patched!=null:return patched
		push_warning("Original source root relief mesh not activated for "+str(k))
	if not survey_facet_mapwide and survey_facet_keys.has(k) and spacing==int(survey_cliff_spacings.get(k,0)):
		var pilot:DolomiteCliffFacetPilot=DolomiteCliffLedgePilot.new() if DolomiteCliffLedgePilot.ledges_allowed() else DolomiteCliffFacetPilot.new()
		var relief:=pilot.build(profile as DolomiteSurveyTerrain,k,spacing)
		survey_facet_stats[k]=pilot.metrics.duplicate()
		return relief
	var ori:=_origin(k);var cells:=TILE/spacing;var count:=(cells+1)*(cells+1)
	var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var tan:=PackedFloat32Array()
	v.resize(count);n.resize(count);uv.resize(count);tan.resize(count*4)
	for ix in cells+1:
		for iz in cells+1:
			var i:=ix*(cells+1)+iz;var x:=float(ix*spacing);var z:=float(iz*spacing)
			var wx:=ori.x+x;var wz:=ori.z+z
			v[i]=Vector3(x,profile.height(wx,wz),z)
			var normal:=Vector3(profile.height(wx-1.25,wz)-profile.height(wx+1.25,wz),2.5,profile.height(wx,wz-1.25)-profile.height(wx,wz+1.25)).normalized()
			n[i]=normal;uv[i]=Vector2(wx,wz)/3.2
			var t:=(Vector3.RIGHT-normal*normal.x).normalized()
			if t.length_squared()<.5:t=Vector3.FORWARD
			tan[i*4]=t.x;tan[i*4+1]=t.y;tan[i*4+2]=t.z;tan[i*4+3]=-1.0
	if not survey_grid_indices.has(spacing):survey_grid_indices[spacing]=_indices(cells)
	var ar:=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_TANGENT]=tan;ar[Mesh.ARRAY_INDEX]=survey_grid_indices[spacing]
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);return mesh
func _mesh(k:Vector2i,spacing:int,skirt:bool=false)->ArrayMesh:
	if not survey_cliff_spacings.is_empty() and not skirt:return _survey_visual_mesh(k,spacing)
	var ori:=_origin(k)
	var cells:=TILE/spacing
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights:=PackedFloat32Array()
	if profile.dense_geometry:
		heights.resize((cells+1)*(cells+1))
		for ix in cells+1:
			for iz in cells+1:heights[ix*(cells+1)+iz]=profile.height(ori.x+ix*spacing,ori.z+iz*spacing)
	for ix in cells+1:
		for iz in cells+1:
			var x:=float(ix*spacing)
			var z:=float(iz*spacing)
			var wx:=ori.x+x
			var wz:=ori.z+z
			var normal:=Vector3.UP
			if DisplayServer.get_name()!="headless":
				if profile.dense_geometry:
					var west:=heights[(ix-1)*(cells+1)+iz] if ix>0 else profile.height(wx-spacing,wz)
					var east:=heights[(ix+1)*(cells+1)+iz] if ix<cells else profile.height(wx+spacing,wz)
					var north:=heights[ix*(cells+1)+iz-1] if iz>0 else profile.height(wx,wz-spacing)
					var south:=heights[ix*(cells+1)+iz+1] if iz<cells else profile.height(wx,wz+spacing)
					normal=Vector3(west-east,spacing*2.0,north-south).normalized()
				else:normal=profile.normal_at(wx,wz)
			s.set_normal(normal)
			s.set_uv(Vector2(wx,wz)/3.2)
			s.add_vertex(Vector3(x,heights[ix*(cells+1)+iz] if profile.dense_geometry else profile.height(wx,wz),z))
	for ix in cells:
		for iz in cells:
			var a:=ix*(cells+1)+iz
			var b:=a+cells+1
			for i in [a,b,a+1,b,b+1,a+1]:s.add_index(i)
	if skirt:_append_skirt(s,k,spacing,(cells+1)*(cells+1))
	if DisplayServer.get_name()!="headless":s.generate_tangents()
	return s.commit()
# Render-only seam guards. Coarse and near tile silhouettes can differ at
# sampled edge vertices; closing the visual crack adds no collision face.
func _append_skirt(s:SurfaceTool,k:Vector2i,spacing:int,base:int=0)->void:
	var origin:=_origin(k)
	var depth:=maxf(2.0,float(profile.coarse_spacing_m)*.65)
	for side in 4:
		for cell in TILE/spacing:
			var a:=float(cell*spacing)
			var b:=a+spacing
			var edge0:=Vector2(a,0) if side==0 else (Vector2(TILE,a) if side==1 else (Vector2(a,TILE) if side==2 else Vector2(0,a)))
			var edge1:=Vector2(b,0) if side==0 else (Vector2(TILE,b) if side==1 else (Vector2(b,TILE) if side==2 else Vector2(0,b)))
			var y0:=profile.height(origin.x+edge0.x,origin.z+edge0.y)
			var y1:=profile.height(origin.x+edge1.x,origin.z+edge1.y)
			var n:=Vector3(0,0,-1) if side==0 else (Vector3.RIGHT if side==1 else (Vector3.BACK if side==2 else Vector3.LEFT))
			for v in [Vector3(edge0.x,y0,edge0.y),Vector3(edge1.x,y1,edge1.y),Vector3(edge0.x,y0-depth,edge0.y),Vector3(edge1.x,y1-depth,edge1.y)]:
				s.set_normal(n)
				s.set_uv(Vector2(origin.x+v.x,origin.z+v.z)/3.2+Vector2(0,v.y*.005))
				s.add_vertex(v)
			for i in [0,1,2,1,3,2,0,2,1,1,2,3]:s.add_index(base+i)
			base+=4
func _visual_skirt(k:Vector2i,spacing:int)->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_skirt(s,k,spacing)
	s.generate_tangents()
	return s.commit()
# Worker data preparation only: no nodes, rendering calls, scene access
# or mutable shared resources. Profile height/noise is immutable after build.
func _indices(cells:int)->PackedInt32Array:
	var out:=PackedInt32Array()
	out.resize(cells*cells*6)
	var j:=0
	for ix in cells:
		for iz in cells:
			var a:=ix*(cells+1)+iz
			var b:=a+cells+1
			out[j]=a;out[j+1]=b;out[j+2]=a+1;out[j+3]=b;out[j+4]=b+1;out[j+5]=a+1
			j+=6
	return out
func _prepare_dense_arrays(k:Vector2i)->Dictionary:
	var started:=Time.get_ticks_usec()
	var spacing:=profile.fine_spacing_m
	var ori:=_origin(k)
	var cells:=TILE/spacing
	var stride:=cells+1
	var count:=stride*stride
	var heights:=PackedFloat32Array()
	heights.resize(count)
	var heightmap:=PackedFloat32Array()
	heightmap.resize(count)
	for ix in stride:
		for iz in stride:
			var h:=profile.height(ori.x+ix*spacing,ori.z+iz*spacing)
			heights[ix*stride+iz]=h
			heightmap[iz*stride+ix]=h
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var tangents:=PackedFloat32Array()
	vertices.resize(count);normals.resize(count);uvs.resize(count)
	if dense_visuals:tangents.resize(count*4)
	for ix in stride:
		for iz in stride:
			var i:=ix*stride+iz
			var x:=float(ix*spacing);var z:=float(iz*spacing)
			var wx:=ori.x+x;var wz:=ori.z+z
			var n:=Vector3.UP
			if dense_visuals:
				var west:=heights[i-stride] if ix>0 else profile.height(wx-spacing,wz)
				var east:=heights[i+stride] if ix<cells else profile.height(wx+spacing,wz)
				var north:=heights[i-1] if iz>0 else profile.height(wx,wz-spacing)
				var south:=heights[i+1] if iz<cells else profile.height(wx,wz+spacing)
				n=Vector3(west-east,spacing*2.0,north-south).normalized()
				var t:=(Vector3.RIGHT-n*n.x).normalized()
				if t.length_squared()<.5:t=Vector3.FORWARD
				tangents[i*4]=t.x;tangents[i*4+1]=t.y;tangents[i*4+2]=t.z;tangents[i*4+3]=-1.0
			vertices[i]=Vector3(x,heights[i],z)
			normals[i]=n
			uvs[i]=Vector2(wx,wz)/3.2
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=dense_indices
	if dense_visuals:arrays[Mesh.ARRAY_TANGENT]=tangents
	return {"arrays":arrays,"heightmap":heightmap,"ms":float(Time.get_ticks_usec()-started)/1000.0}
func _finish_prefetch()->void:
	if not prefetch_thread.is_started():return
	var result:Dictionary=prefetch_thread.wait_to_finish()
	peak_prefetch_ms=maxf(peak_prefetch_ms,result.ms)
	prefetched[prefetch_key]=result
	peak_array_cache=maxi(peak_array_cache,prefetched.size())
func _predict_prefetch(p:Vector3,v:Vector3)->void:
	if not profile.dense_geometry or OS.has_feature("web") or fine.is_empty():return
	if prefetch_thread.is_started() and not prefetch_thread.is_alive():_finish_prefetch()
	var k:=_key(p)
	for q in prefetched.keys():
		if Vector2(q-k).length()>3.1 or fine.has(q):prefetched.erase(q)
	if prefetch_thread.is_started():return
	var projected:=Vector2(p.x+v.x*5.0,p.z+v.z*5.0)
	var best:=Vector2i(-999,-999)
	var best_cost:=INF
	for dx in range(-2,3):
		for dz in range(-2,3):
			var q:=k+Vector2i(dx,dz)
			if not coarse.has(q) or fine.has(q) or prefetched.has(q):continue
			var o:=_origin(q)
			var c:=Vector2(o.x+TILE*.5,o.z+TILE*.5)
			var cost:=minf(c.distance_to(projected),c.distance_to(Vector2(p.x,p.z))+TILE*.25)
			if cost<best_cost:best_cost=cost;best=q
	if best.x==-999:return
	if prefetched.size()>=8:
		var worst:=Vector2i(-999,-999)
		var worst_cost:=-INF
		for q in prefetched:
			var o:=_origin(q)
			var c:=Vector2(o.x+TILE*.5,o.z+TILE*.5)
			var cost:=minf(c.distance_to(projected),c.distance_to(Vector2(p.x,p.z))+TILE*.25)
			if cost>worst_cost:worst_cost=cost;worst=q
		if best_cost+TILE*.35>=worst_cost:return
		prefetched.erase(worst)
	prefetch_key=best
	prefetch_thread.start(_prepare_dense_arrays.bind(best))
func _dense_mesh(k:Vector2i)->ArrayMesh:
	var joined:=false
	if prefetch_thread.is_started() and prefetch_key==k:
		if prefetch_thread.is_alive():
			joined=true
			prefetch_waits+=1
			var start_us:=Time.get_ticks_usec()
			_finish_prefetch()
			peak_join_wait_ms=maxf(peak_join_wait_ms,float(Time.get_ticks_usec()-start_us)/1000.0)
		else:_finish_prefetch()
	var result:Dictionary
	if prefetched.has(k):
		result=prefetched[k]
		prefetched.erase(k)
		cache_hits+=1
		if not joined:ready_cache_hits+=1
	else:
		result=_prepare_dense_arrays(k)
		cache_misses+=1
	last_dense_heightmap=result.heightmap
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result.arrays)
	return mesh
func _exit_tree()->void:
	# Join the pure-data worker before the immutable profile is destroyed.
	if prefetch_thread.is_started():prefetch_thread.wait_to_finish()
	if survey_facet_worker.is_started():survey_facet_worker.wait_to_finish()
	prefetched.clear()
# Camera-near medium visual tiers only, never physics. Restore coarse
# immutable meshes after leaving the local area.
func _update_medium_lod(k:Vector2i)->void:
	if not profile.dense_geometry or not dense_visuals:return
	var wanted:Dictionary={}
	var camera:=get_viewport().get_camera_3d()
	for dx in range(-2,3):
		for dz in range(-2,3):
			var q:=k+Vector2i(dx,dz)
			if not coarse.has(q) or fine.has(q) or survey_facet_active.has(q):continue
			if int(survey_cliff_spacings.get(q,profile.coarse_spacing_m))<=maxi(4,profile.coarse_spacing_m/4):continue
			var o:=_origin(q)+Vector3(TILE*.5,0,TILE*.5)
			o.y=profile.height(o.x,o.z)
			if camera!=null:
				var distance:=maxf(1.0,camera.global_position.distance_to(o))
				var pixels:=float(profile.coarse_spacing_m)*get_viewport().get_visible_rect().size.y/(distance*2.0*tan(deg_to_rad(camera.fov*.5)))
				if pixels<9.0:continue
			wanted[q]=true
	for q in medium_tiles.keys():
		if not wanted.has(q):
			coarse[q].mesh=base_meshes[q]
			medium_tiles.erase(q)
	medium_wanted=wanted
# One medium visual upload per rendered frame, not a whole ring in one
# physics tick. Existing coarse mesh stays visible until replacement.
func _process(_delta:float)->void:
	if not profile.dense_geometry or not dense_visuals:return
	if not highland_visual_plan.is_empty():_update_highland_shadows(_delta)
	if survey_facet_mapwide:_update_facet_lod(_delta)
	var chosen_spacing:=maxi(4,profile.coarse_spacing_m/4)
	for q in medium_wanted:
		if medium_tiles.has(q) or fine.has(q) or survey_facet_active.has(q) or q in survey_facet_wanted:continue
		var start_us:=Time.get_ticks_usec()
		coarse[q].mesh=_mesh(q,chosen_spacing,not bridges_enabled)
		medium_tiles[q]=true
		_reconcile_lod_seams()
		peak_medium_tiles=maxi(peak_medium_tiles,medium_tiles.size())
		peak_medium_build_ms=maxf(peak_medium_build_ms,float(Time.get_ticks_usec()-start_us)/1000.0)
		break
# Only actual mapped steep/error-sensitive coarse tiles within the live
# directional shadow range qualify. Potential upstream offscreen casters
# are retained, and a small range hysteresis prevents repeated toggles.
func _update_highland_shadows(delta:float)->void:
	highland_shadow_tick-=delta
	if highland_shadow_tick>0.:return
	highland_shadow_tick=.25
	var camera:=get_viewport().get_camera_3d()
	var sun:DirectionalLight3D
	for child in world.get_children():
		if child is DirectionalLight3D and child.shadow_enabled:sun=child;break
	if camera==null or sun==null:return
	var started:=Time.get_ticks_usec()
	var eligible:Array[Dictionary]=[];var eye:=camera.global_position
	var sunward:=sun.global_basis.z
	var shadow_range:=sun.directional_shadow_max_distance
	for k:Vector2i in survey_cliff_spacings:
		var spacing:=int(survey_cliff_spacings[k])
		if spacing>=8 or fine.has(k):continue
		var node:=coarse.get(k) as MeshInstance3D
		if node==null or node.mesh==null or not node.visible:continue
		var box:AABB=node.global_transform*node.mesh.get_aabb()
		var nearest:Vector3=eye.clamp(box.position,box.end)
		var distance:=eye.distance_to(nearest)
		var previous:=highland_shadow_tiles.has(k)
		if distance>shadow_range+(HighlandSurveyCliffDetail.SHADOW_HYSTERESIS_M if previous else 0.):continue
		var center:=box.get_center()
		var visible:=camera.is_position_in_frustum(center)
		var upstream:bool=(center-eye).dot(sunward)>0.
		if not visible and not upstream and distance>shadow_range*.35:continue
		var rank:=distance-(20. if visible else 0.)-(10. if upstream else 0.)-(5. if previous else 0.)
		eligible.append({"key":k,"rank":rank,"spacing":spacing})
	eligible.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.rank)<float(b.rank))
	var wanted:Dictionary={};var tris:=0
	for row in eligible:
		if wanted.size()>=HighlandSurveyCliffDetail.MAX_SHADOW_TILES:break
		var k:Vector2i=row.key
		wanted[k]=true
		var caster:=coarse.get(k) as MeshInstance3D
		if highland_root_relief!=null and caster!=null and caster.mesh is ArrayMesh:tris+=int((caster.mesh as ArrayMesh).surface_get_array_index_len(0)/3)
		else:tris+=2*int(pow(TILE/int(row.spacing),2))
	for k:Vector2i in highland_shadow_tiles:
		if wanted.has(k):continue
		var node:=coarse.get(k) as MeshInstance3D
		if node!=null:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k:Vector2i in wanted:
		if highland_shadow_tiles.has(k):continue
		var node:=coarse.get(k) as MeshInstance3D
		if node!=null:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	highland_shadow_tiles=wanted
	highland_shadow_peak=maxi(highland_shadow_peak,wanted.size());highland_shadow_triangles_peak=maxi(highland_shadow_triangles_peak,tris)
	highland_shadow_update_peak_ms=maxf(highland_shadow_update_peak_ms,float(Time.get_ticks_usec()-started)/1000.)
# One pure-data worker builds authored facet arrays; main thread uploads one
# tile at most per frame. Current physical/medium/coarse seam system remains
# authoritative: replacement has exact same base border spacing and heights.
func _prepare_facet_arrays(k:Vector2i,spacing:int)->Dictionary:
	var pilot:DolomiteCliffFacetPilot=DolomiteCliffLedgePilot.new() if DolomiteCliffLedgePilot.ledges_allowed() else DolomiteCliffFacetPilot.new()
	return pilot.build_arrays(profile as DolomiteSurveyTerrain,k,spacing)
func _update_facet_lod(dt:float)->void:
	survey_facet_tick+=dt
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	if survey_facet_tick>=.45:
		survey_facet_tick=0.0
		var rank:=DolomiteCliffFacetPilot.select(survey_facet_keys,survey_facet_centers,camera.global_position,-camera.global_basis.z,camera.fov,get_viewport().get_visible_rect().size.y,fine,DolomiteCliffFacetPilot.MAX_TILES+8)
		# Retain a resident tile within the slightly wider ranked band to
		# avoid visible thrash around equal camera distances.
		survey_facet_wanted.clear()
		for k in rank:
			if survey_facet_active.has(k):survey_facet_wanted.append(k)
		for k in rank:
			if survey_facet_wanted.size()>=DolomiteCliffFacetPilot.MAX_TILES:break
			if not k in survey_facet_wanted:survey_facet_wanted.append(k)
		for k in survey_facet_active.keys():
			if k in survey_facet_wanted and not fine.has(k):continue
			if is_instance_valid(coarse.get(k)):coarse[k].mesh=base_meshes[k]
			survey_facet_active.erase(k);survey_facet_stats.erase(k);survey_facet_retires+=1
	if survey_facet_worker.is_started():
		if survey_facet_worker.is_alive():return
		var result:Dictionary=survey_facet_worker.wait_to_finish();var k:=survey_facet_build_key
		if k in survey_facet_wanted and not fine.has(k) and is_instance_valid(coarse.get(k)):
			if medium_tiles.has(k):medium_tiles.erase(k);_reconcile_lod_seams()
			var start:=Time.get_ticks_usec()
			coarse[k].mesh=DolomiteCliffLedgePilot.make_ledge_mesh(result.arrays,result.get("block_arrays",[]))
			survey_facet_peak_upload_ms=maxf(survey_facet_peak_upload_ms,float(Time.get_ticks_usec()-start)/1000.0)
			survey_facet_uploads+=1
			survey_facet_active[k]=true;survey_facet_stats[k]=result.metrics
			survey_facet_peak=maxi(survey_facet_peak,survey_facet_active.size())
		else:survey_facet_discards+=1
	if survey_facet_active.size()>=DolomiteCliffFacetPilot.MAX_TILES:return
	for k in survey_facet_wanted:
		if survey_facet_active.has(k) or fine.has(k):continue
		survey_facet_build_key=k
		survey_facet_worker.start(_prepare_facet_arrays.bind(k,int(survey_cliff_spacings[k])))
		break
func sync(p:Vector3,v:Vector3=Vector3.ZERO)->void:
	_predict_prefetch(p,v)
	var k:=_key(p)
	if coarse.has(center_key):
		var center_origin:=_origin(center_key)
		var margin:=12.0
		if p.x>=center_origin.x-margin and p.x<=center_origin.x+TILE+margin and p.z>=center_origin.z-margin and p.z<=center_origin.z+TILE+margin:k=center_key
	var prediction:=_key(p+v*2.0)
	var center_origin:=_origin(k)+Vector3(TILE*.5,0,TILE*.5)
	var quadrant:=Vector2i(-1 if p.x<center_origin.x else 1,-1 if p.z<center_origin.z else 1)
	if k==center_key and prediction==ahead_key and (not profile.dense_geometry or quadrant==detail_quadrant):return
	detail_quadrant=quadrant
	center_key=k
	ahead_key=prediction
	var wanted:Dictionary={}
	if profile.dense_geometry:
		# Four 160m near tiles, plus predictive tiles on the actual velocity
		# sweep. The current tile and nearest three neighbours always exist.
		for offset in [Vector2i.ZERO,Vector2i(quadrant.x,0),Vector2i(0,quadrant.y),quadrant]:
			var q:Vector2i=k+offset
			if coarse.has(q):wanted[q]=true
		for i in range(1,5):
			var q:=_key(p+v*.5*float(i))
			if coarse.has(q) and wanted.size()<6:wanted[q]=true
	else:
		for iz in range(-1,2):
			for ix in range(-1,2):
				var q:=k+Vector2i(ix,iz)
				if coarse.has(q):wanted[q]=true
	if coarse.has(prediction) and (not profile.dense_geometry or wanted.size()<6):wanted[prediction]=true
	# Build new physical seams before retiring previous tiles.
	for q in wanted:
		if not fine.has(q):_activate(q)
	for q in fine.keys():
		if not wanted.has(q):_retire(q)
	peak_fine=maxi(peak_fine,fine.size())
	peak_collision_triangles=maxi(peak_collision_triangles,fine.size()*2*int(pow(TILE/profile.fine_spacing_m,2)))
	_update_medium_lod(k)
	_reconcile_lod_seams()
# Edge key (lower x/y tile index, axis 0 east or 1 south). A boundary
# beyond the playable map uses exact scenic apron coarse inner-edge samples.
func _visual_spacing(k:Vector2i)->int:
	if fine.has(k):return profile.fine_spacing_m
	if medium_tiles.has(k):return maxi(4,profile.coarse_spacing_m/4)
	return int(survey_cliff_spacings.get(k,profile.coarse_spacing_m))
func _add_edges(k:Vector2i,wanted:Dictionary)->void:
	for edge in [Vector3i(k.x,k.y,0),Vector3i(k.x-1,k.y,0),Vector3i(k.x,k.y,1),Vector3i(k.x,k.y-1,1)]:wanted[edge]=true
func _drop_seam(edge:Vector3i)->void:
	if seam_nodes.has(edge):
		var node:MeshInstance3D=seam_nodes[edge]
		remove_child(node);node.queue_free();seam_nodes.erase(edge)
	seam_signatures.erase(edge)
func _reconcile_lod_seams()->void:
	if not dense_visuals or not bridges_enabled:return
	var candidates:Dictionary=survey_static_edges.duplicate()
	for k in fine:_add_edges(k,candidates)
	for k in medium_tiles:_add_edges(k,candidates)
	var wanted:Dictionary={}
	for edge:Vector3i in candidates:
		var k:=Vector2i(edge.x,edge.y);var axis:=Vector2i.RIGHT if edge.z==0 else Vector2i.DOWN
		var other:=k+axis
		if not coarse.has(k) and not coarse.has(other):continue
		var spacing_a:=_visual_spacing(k);var spacing_b:=_visual_spacing(other)
		if spacing_a==spacing_b:continue
		var signature:=Vector2i(spacing_a,spacing_b);wanted[edge]=true
		if seam_signatures.get(edge,Vector2i.ZERO)==signature:continue
		_drop_seam(edge)
		var started:=Time.get_ticks_usec()
		var origin:=profile.minimum+Vector2(k+axis)*TILE
		var along:=Vector2.DOWN if edge.z==0 else Vector2.RIGHT
		var geometry:=RegionalLodSeam.edge_geometry(profile,origin,along,spacing_a,spacing_b)
		if not highland_visual_plan.is_empty():
			highland_seam_raw_gap_peak_m=maxf(highland_seam_raw_gap_peak_m,float(geometry.max_gap_m))
			highland_seam_area_peak_m2=maxf(highland_seam_area_peak_m2,float(geometry.area_m2))
		var mesh:=RegionalLodSeam.mesh(profile,geometry)
		if mesh!=null:
			var node:=MeshInstance3D.new();node.name="LodSeam_%d_%d_%d"%[edge.x,edge.y,edge.z]
			node.mesh=mesh;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node);seam_nodes[edge]=node
		seam_signatures[edge]=signature;seam_builds+=1
		peak_seam_build_ms=maxf(peak_seam_build_ms,float(Time.get_ticks_usec()-started)/1000.0)
	for edge in seam_signatures.keys():
		if not wanted.has(edge):_drop_seam(edge)
	peak_seams=maxi(peak_seams,seam_nodes.size())
func _activate(k:Vector2i)->void:
	var origin:=_origin(k)
	var start_us:=Time.get_ticks_usec()
	var old_hits:=cache_hits
	var old_ready_hits:=ready_cache_hits
	var mesh:=_dense_mesh(k) if profile.dense_geometry else _mesh(k,profile.fine_spacing_m)
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	visual.material_override=material
	if profile.stage==0 and WebProfile.compatibility():visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position=origin
	add_child(visual)
	if not bridges_enabled and profile.dense_geometry and DisplayServer.get_name()!="headless":
		var skirt:=MeshInstance3D.new()
		skirt.mesh=_visual_skirt(k,profile.fine_spacing_m)
		skirt.material_override=material
		skirt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(skirt)
	var shape:=CollisionShape3D.new()
	shape.position=origin
	if profile.dense_geometry and not profile is KilaueaSurveyRegion:
		# Godot's regular-grid HeightMapShape uses matching triangle diagonal
		# and takes native float32 posts. No redundant concave mesh BVH.
		var terrain_shape:=HeightMapShape3D.new()
		terrain_shape.map_width=TILE/profile.fine_spacing_m+1
		terrain_shape.map_depth=terrain_shape.map_width
		terrain_shape.map_data=last_dense_heightmap
		shape.position+=Vector3(TILE*.5,0,TILE*.5)
		shape.shape=terrain_shape
	else:
		# Measured 2m native grid must retain real horizontal spacing.
		# HeightMapShape has unit post spacing; use the exact sampled
		# triangle mesh rather than silently compressing x/z.
		shape.shape=mesh.create_trimesh_shape()
	collider.add_child(shape)
	if is_instance_valid(coarse[k]):coarse[k].hide()
	fine[k]={"visual":visual,"shape":shape}
	builds+=1
	if DisplayServer.get_name()!="headless":_local_scatter(k,visual)
	var build_ms:=float(Time.get_ticks_usec()-start_us)/1000.0
	peak_mesh_build_ms=maxf(peak_mesh_build_ms,build_ms)
	if cache_hits>old_hits:peak_cached_upload_ms=maxf(peak_cached_upload_ms,build_ms)
	if ready_cache_hits>old_ready_hits:peak_ready_upload_ms=maxf(peak_ready_upload_ms,build_ms)
func _retire(k:Vector2i)->void:
	var d:Dictionary=fine[k]
	collider.remove_child(d.shape)
	d.shape.queue_free()
	remove_child(d.visual)
	d.visual.queue_free()
	fine.erase(k)
	if is_instance_valid(coarse[k]):coarse[k].show()
func _local_scatter(k:Vector2i,parent:Node3D)->void:
	# Non-colliding small ground rock/foliage dressing; solid boulders and
	# trees/targets are the explicit physical placements from MountainWorld.
	var ori:=_origin(k)
	if PhotogrammetryDetail.allowed() and not PhotogrammetryDetail.provider_palette(profile.stage,10000.0).is_empty():
		PhotogrammetryDetail.add_microclast_batches(world,profile.stage,k,ori,float(TILE),parent)
		return
	if rocks_mesh==null:return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(k.x,k.y,profile.stage+800))
	var trs:Array[Transform3D]=[]
	for i in (38 if profile.stage==2 else 23):
		var x:=rng.randf_range(0,TILE)
		var z:=rng.randf_range(0,TILE)
		var wx:=ori.x+x
		var wz:=ori.z+z
		var r:=rng.randf_range(.15,.55)
		trs.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*r),Vector3(x,profile.height(wx,wz)+.05,z)))
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=WebProfile.visual_mesh(rocks_mesh,450)
	mm.instance_count=trs.size()
	for i in trs.size():mm.set_instance_transform(i,trs[i])
	var inst:=MultiMeshInstance3D.new()
	inst.multimesh=mm
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
func snapshot()->Dictionary:
	return {"coarse_tiles":coarse.size(),"fine_tiles":fine.size(),"peak_fine_tiles":peak_fine,"fine_builds":builds,"tile_m":TILE,"fine_spacing_m":profile.fine_spacing_m,"peak_collision_triangles":peak_collision_triangles,"peak_mesh_build_ms":peak_mesh_build_ms,"peak_cached_upload_ms":peak_cached_upload_ms,"peak_ready_upload_ms":peak_ready_upload_ms,"ready_cache_hits":ready_cache_hits,"prefetch_waits":prefetch_waits,"peak_join_wait_ms":peak_join_wait_ms,"peak_medium_build_ms":peak_medium_build_ms,"peak_prefetch_ms":peak_prefetch_ms,"prefetch_hits":cache_hits,"sync_misses":cache_misses,"peak_array_cache":peak_array_cache,"peak_medium_tiles":peak_medium_tiles,"visual_lod_seams":seam_nodes.size(),"peak_visual_lod_seams":peak_seams,"visual_lod_seam_builds":seam_builds,"peak_visual_lod_seam_build_ms":peak_seam_build_ms,"coarse_spacing_m":profile.coarse_spacing_m,"survey_adaptive_tiles":survey_cliff_spacings.size(),"base_visual_build_ms":base_visual_build_ms,"base_visual_peak_ms":base_visual_peak_ms,"base_visual_triangles":base_visual_triangles,"apron_visual_triangles":apron_visual_triangles,"visual_configure_ms":visual_configure_ms,"highland_adaptive_source_hash":highland_visual_plan.get("source_hash",""),"highland_adaptive_plan_hash":highland_visual_plan.get("manifest_sha256",""),"highland_adaptive_tier_counts":highland_visual_plan.get("tier_counts",{}),"highland_adaptive_planned_triangles":highland_visual_plan.get("planned_triangles",0),"highland_shadow_tiles":highland_shadow_tiles.size(),"highland_shadow_peak":highland_shadow_peak,"highland_shadow_triangles_peak":highland_shadow_triangles_peak,"highland_shadow_update_peak_ms":highland_shadow_update_peak_ms,"highland_seam_raw_gap_peak_m":highland_seam_raw_gap_peak_m,"highland_seam_area_peak_m2":highland_seam_area_peak_m2,"geographic_horizon":geographic_horizon_metrics,"survey_facet_eligible_tiles":survey_facet_keys.size(),"survey_facet_mapwide":survey_facet_mapwide,"survey_facet_active_tiles":survey_facet_active.size(),"survey_facet_peak":survey_facet_peak,"survey_facet_uploads":survey_facet_uploads,"survey_facet_retires":survey_facet_retires,"survey_facet_discards":survey_facet_discards,"survey_facet_peak_upload_ms":survey_facet_peak_upload_ms,"survey_static_edges":survey_static_edges.size(),"physical_bounds":[profile.minimum.x,profile.maximum.x,profile.minimum.y,profile.maximum.y]}
