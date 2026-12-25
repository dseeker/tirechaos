class_name IrishMappedHedgeArt
extends Node3D
## Visual-only map-wide hedge sections: real mapped class 5 center,
## local footprint orientation, textured volumetric far canopy, actual
## botanical source leaf meshes near. Not surveyed hedge height or collider.
const CELL:=64.0
const FAR_CELL:=160.0
var world:MountainWorld
var profile:IrishMappedTerrain
var low:=true
var count:=0
var valid_sources:=0
var far_batches:=0
var near_batches:=0
var shell_triangles:=0
var leaf_triangles:=0
var nearest_leaf_mesh:Mesh
var max_seat_error:=0.0
var site_records:Array[Vector3]=[]
var shell_meshes:Array[Mesh]=[]
var site_transform_sha256:=""
func plan_sites(owner:RegionalUplandLandscape)->Array[Dictionary]:
	world=owner.world;profile=owner.profile as IrishMappedTerrain;low=owner.low_budget
	var result:Array[Dictionary]=[]
	if not profile.manifest.has("hedges"):return result
	var n:=int(profile.manifest.hedges.count)
	var bytes:=profile._read("hedges.bin",n*5)
	if bytes.size()!=n*5:return result
	var r:=RandomNumberGenerator.new();r.seed=994404
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	# All 3D foliage centers use actual classified postings. No physical
	# shape or steering wall is created, and no existing target moves.
	for i in n:
		var j:=i*5
		var q:=Vector2(bytes.decode_s16(j),bytes.decode_s16(j+2))
		if profile.class_at(q)!=5:continue
		valid_sources+=1
		if not Rect2(profile.minimum+Vector2.ONE*3,profile.dimensions()-Vector2.ONE*6).has_point(q):continue
		var angle:=float(bytes[j+4])/255.0*PI
		var height:=r.randf_range(1.42,2.52)
		var length:=r.randf_range(5.2,7.15)
		var width:=r.randf_range(1.7,3.05)
		var up:=profile.normal_at(q.x,q.y)
		var dir:=Vector3(cos(angle),0,sin(angle)).slide(up).normalized()
		var basis:=Basis(dir,up,dir.cross(up))*Basis.from_scale(Vector3(length,height,width))
		var h:=world.surface_fx_height(q.x,q.y)
		var pose:=Transform3D(basis,Vector3(q.x,h-.07,q.y))
		var variant:=r.randi_range(0,2)
		var b:=pose.basis;var o:=pose.origin
		digest.update(PackedFloat32Array([b.x.x,b.x.y,b.x.z,b.y.x,b.y.y,b.y.z,b.z.x,b.z.y,b.z.z,o.x,o.y,o.z]).to_byte_array())
		result.append({"pose":pose,"point":q,"variant":variant})
		count+=1;site_records.append(Vector3(q.x,h,q.y))
		max_seat_error=maxf(max_seat_error,absf(pose.origin.y-h))
	site_transform_sha256=digest.finish().hex_encode()
	return result
func configure(owner:RegionalUplandLandscape)->bool:
	var planned:=plan_sites(owner)
	if planned.is_empty():return false
	var far_groups:Dictionary={}
	var near_groups:Dictionary={}
	for site in planned:
		var q:Vector2=site.point;var pose:Transform3D=site.pose
		var far_key:=Vector3i(floori(q.x/FAR_CELL),floori(q.y/FAR_CELL),site.variant)
		var near_key:=Vector2i(floori(q.x/CELL),floori(q.y/CELL))
		if not far_groups.has(far_key):far_groups[far_key]=[]
		far_groups[far_key].append(pose)
		if not near_groups.has(near_key):near_groups[near_key]=[]
		near_groups[near_key].append(pose)
	# Build real topology even in headless fixtures; only visual batch
	# residency is native. The source subset is bounded to 1537 triangles.
	for i in 3:
		shell_meshes.append(_shell(i));shell_triangles=int(shell_meshes.back().get_faces().size()/3)
	nearest_leaf_mesh=_extract_canopy(owner,owner.models[0].ultra_far)
	if nearest_leaf_mesh!=null:leaf_triangles=int(nearest_leaf_mesh.get_faces().size()/3)
	if DisplayServer.get_name()=="headless":return true
	# The far canopy has genuine irregular 3D volume, actual source leaves
	# supplement the near silhouette; never flatten an entire hedge into a quad.
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#77875d")
	mat.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
	mat.normal_enabled=not low
	if not low:mat.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg")
	mat.roughness=.91
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	for key:Vector3i in far_groups:
		_batch(shell_meshes[key.z],far_groups[key],Vector2i(key.x,key.y),FAR_CELL,mat,850.0 if low else 1280.0,true,"HedgeVolume_"+str(key))
		far_batches+=1
	if nearest_leaf_mesh!=null:
		for key:Vector2i in near_groups:
			_batch(nearest_leaf_mesh,near_groups[key],key,CELL,null,105.0 if low else 165.0,false,"HedgeLeaf_"+str(key))
			near_batches+=1
	return true

func _extract_canopy(owner:RegionalUplandLandscape,source:Mesh)->Mesh:
	# Use only the actual licensed source's branches/leaves, not its trunk.
	# Normalize to metric section dimensions while preserving source UVs
	# and corrected importer materials; all scale is local per actual site.
	var surfaces:Array[int]=[]
	var bounds:=AABB()
	var first:=true
	for i in source.get_surface_count():
		var mat:Material=source.surface_get_material(i)
		if not owner._canopy_surface(owner._name(mat)):continue
		var points:PackedVector3Array=source.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		if points.is_empty():continue
		for point in points:
			if first:
				bounds=AABB(point,Vector3.ZERO);first=false
			else:bounds=bounds.expand(point)
		surfaces.append(i)
	if surfaces.is_empty() or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<.001:return null
	var size:=bounds.size
	var center:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var result:=ArrayMesh.new()
	for i in surfaces:
		var data:=source.surface_get_arrays(i)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=data[Mesh.ARRAY_TANGENT] if data[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
		for j in points.size():
			# Slightly overlap the opaque interior silhouette, retaining
			# true leaf outlines above/beside it at close player distance.
			points[j]=(points[j]-center)/size*Vector3(1.07,1.08,1.12)+Vector3(0,.02,0)
			if j<normals.size():normals[j]=(normals[j]*size).normalized()
			if j*4+3<tangents.size():
				var t:=Vector3(tangents[j*4],tangents[j*4+1],tangents[j*4+2])/size
				t=t.normalized();tangents[j*4]=t.x;tangents[j*4+1]=t.y;tangents[j*4+2]=t.z
		data[Mesh.ARRAY_VERTEX]=points;data[Mesh.ARRAY_NORMAL]=normals
		if not tangents.is_empty():data[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(source.surface_get_primitive_type(i),data)
		result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(i))
	return result

func _shell(variant:int)->Mesh:
	# Three overlapping irregular leafy clumps with an actual coarse
	# volumetric silhouette, not a strip/billboard. Fine texture and source
	# leaf geometry are used close; this topology is bounded at long range.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
	var r:=RandomNumberGenerator.new();r.seed=17871+variant*73
	const SEG:=8
	for clump in 4:
		var center_x:=lerpf(-.37,.37,float(clump)/3.0)+r.randf_range(-.035,.035)
		var center_z:=r.randf_range(-.10,.10)
		var height:=r.randf_range(.68,.95)
		var radius_x:=r.randf_range(.17,.24)
		var radius_z:=r.randf_range(.30,.49)
		var rings:Array[PackedVector3Array]=[]
		for band in 3:
			var row:=PackedVector3Array()
			var scale:float=([.66,1.0,.62][band])
			var y:float=([.035,.49,.85][band])*height
			for i in SEG:
				var a:=float(i)*TAU/SEG
				var jitter:=r.randf_range(.81,1.18)
				var yj:=r.randf_range(-.015,.015) if band==0 else r.randf_range(-.06,.06)
				row.append(Vector3(center_x+cos(a)*radius_x*scale*jitter,y+yj,center_z+sin(a)*radius_z*scale*jitter))
			rings.append(row)
		var tip:=Vector3(center_x+r.randf_range(-.07,.07),height,center_z+r.randf_range(-.10,.10))
		for seg in SEG:
			var j:=(seg+1)%SEG
			for k in 2:
				_face(st,rings[k][seg],rings[k+1][seg],rings[k][j])
				_face(st,rings[k][j],rings[k+1][seg],rings[k+1][j])
			_face(st,rings[2][seg],tip,rings[2][j])
	st.generate_normals();st.generate_tangents()
	return st.commit()
func _face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	for p:Vector3 in [a,b,c]:
		var v:=clampf(.78+.14*p.y+.055*sin(p.x*13.0+p.z*8.0),.67,.98)
		st.set_color(Color(v*.92,v,v*.88))
		st.set_uv(Vector2(p.x*3.0+p.y*.47,p.z*1.6+p.y*1.3))
		st.add_vertex(p)
func _batch(mesh:Mesh,poses:Array,cell:Vector2i,size:float,mat:Material,distance_m:float,shadow:bool,label:String)->void:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
	mm.instance_count=poses.size()
	var origin:=Vector3(cell.x*size,0,cell.y*size)
	for i in poses.size():
		var pose:Transform3D=poses[i];pose.origin-=origin
		mm.set_instance_transform(i,pose)
	var node:=MultiMeshInstance3D.new();node.name=label.validate_node_name();node.multimesh=mm;node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and not low else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=distance_m;node.visibility_range_end_margin=35.0
	add_child(node);node.position=origin
func snapshot()->Dictionary:
	return {"site_transform_sha256":site_transform_sha256,"mapped_class5_sites":valid_sources,"renderable_sections":count,"far_batches":far_batches,"near_batches":near_batches,"shell_triangles_per_section":shell_triangles,"leaf_triangles_per_section":leaf_triangles,"max_vertical_seat_error_m":max_seat_error,"collision_shapes":0,"near_leaf_source_surfaces":nearest_leaf_mesh.get_surface_count() if nearest_leaf_mesh else 0}
