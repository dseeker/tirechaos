extends RefCounted
## Existing licensed native source art; no physical body or scoring writes.
const FLAG:="--swiss-crate-source-art-review"
const NEGATIVE:="--no-swiss-crate-source-art-review"
const ASSET:="res://assets/models/crate.glb"
const BOX_UNIT:=Vector3(1.6,1.25,1.4)
const MAX_BUNDLE_TRIANGLES:=5200
const MAX_LIVE_BUNDLES:=16
const VISUAL_NAME:="SourceCrateBundle"
static var _cases_mesh:Mesh
static var _straps:Mesh
static var _checked:=false
static var _prepare_checked:=false
static var _source:Dictionary={}
static var _single:Dictionary={}
static var _bundle:Dictionary={}

static func allowed(args:PackedStringArray=OS.get_cmdline_user_args(),web:bool=OS.has_feature("web"))->bool:
	return not web and FLAG in args and NEGATIVE not in args

static func _used_vertices(mesh:Mesh)->PackedVector3Array:
	var points:=PackedVector3Array()
	for surface in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(surface)
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():points.append_array(vertices)
		else:
			for i in indices:
				if i<0 or i>=vertices.size():return PackedVector3Array()
				points.append(vertices[i])
	return points

static func _actual_bounds(mesh:Mesh)->AABB:
	var faces:=_used_vertices(mesh)
	if faces.is_empty():return AABB()
	var bounds:=AABB(faces[0],Vector3.ZERO)
	for q in faces:
		if not q.is_finite():return AABB()
		bounds=bounds.expand(q)
	return bounds

static func source()->Dictionary:
	if _checked:return _source
	_checked=true
	if not ResourceLoader.exists(ASSET):return {}
	var packed:=load(ASSET) as PackedScene
	if packed==null:return {}
	var root:=packed.instantiate()
	var found:=root.find_children("*","MeshInstance3D",true,false)
	if found.size()!=1:root.free();return {}
	var mi:=found[0] as MeshInstance3D
	var mesh:=mi.mesh
	# Known original imported source has one identity mesh; reject modified
	# layout or material rather than draw an incorrectly scaled substitute.
	if mesh==null or mi.get_parent()!=root or mi.transform!=Transform3D.IDENTITY or mesh.get_surface_count()!=1:
		root.free();return {}
	root.free()
	var mat:=mesh.surface_get_material(0) as StandardMaterial3D
	if mat==null or mat.albedo_texture==null or not mat.normal_enabled or mat.normal_texture==null or mat.roughness_texture==null:return {}
	var bounds:=_actual_bounds(mesh)
	if bounds.size.distance_to(Vector3(.529101,.463955,1.166326))>.002:return {}
	if mesh.get_faces().size()/3!=5176:return {}
	var lod:=WebProfile.reduced_mesh(mesh,1600)
	var lod_bounds:=_actual_bounds(lod)
	var lod_ok:=lod!=null
	# The existing reduction helper selects real importer index sets, not
	# made-up triangles; actual used-face bounds are checked separately.
	lod_ok=lod_ok and lod.get_surface_count()==1 and lod.surface_get_material(0)==mat and lod.get_faces().size()/3*4<=MAX_BUNDLE_TRIANGLES and lod.get_faces().size()/3>=1000 and lod_bounds.size.distance_to(bounds.size)<.004
	_source={"mesh":mesh,"material":mat,"bounds":bounds,"lod":lod if lod_ok else null,"lod_bounds":lod_bounds}
	return _source

static func _cell_fit(bounds:AABB,size:Vector3,position:Vector3)->Transform3D:
	# Original long Z dimension becomes the larger X of the closed box;
	# preserve actual source normals and UV/material via mesh transform.
	var scale:=Vector3(size.z/bounds.size.x,size.y/bounds.size.y,size.x/bounds.size.z)
	var basis:=Basis(Vector3.UP,PI*.5)*Basis.from_scale(scale)
	return Transform3D(basis,position-basis*bounds.get_center())

static func _fit(mesh:Mesh,bounds:AABB,stack:bool)->Dictionary:
	if mesh==null or bounds.size.x<=0. or bounds.size.y<=0. or bounds.size.z<=0.:return {}
	var placements:Array[Transform3D]=[]
	var cell:=BOX_UNIT
	if stack:
		cell=Vector3(BOX_UNIT.x,BOX_UNIT.y*.5,BOX_UNIT.z*.5)
		for y in [-1,1]:
			for z in [-1,1]:
				placements.append(_cell_fit(bounds,cell,Vector3(0.,float(y)*cell.y*.5,float(z)*cell.z*.5)))
	else:placements.append(_cell_fit(bounds,cell,Vector3.ZERO))
	var cloud:=PackedVector3Array()
	var actual_faces:=_used_vertices(mesh)
	for tr in placements:
		for q in actual_faces:cloud.append(tr*q)
	var combined:=AABB(cloud[0],Vector3.ZERO)
	for q in cloud:combined=combined.expand(q)
	if combined.size.distance_to(BOX_UNIT)>.0001 or combined.get_center().length()>.0001:return {}
	var max_gap:=0.
	for i in 96:
		var y:=1.-2.*(float(i)+.5)/96.
		var dir:=Vector3(sqrt(1.-y*y)*cos(i*2.399963),y,sqrt(1.-y*y)*sin(i*2.399963))
		var support:=-INF
		for q in cloud:support=maxf(support,q.dot(dir))
		var expected:=dir.abs().dot(BOX_UNIT*.5)
		max_gap=maxf(max_gap,expected-support)
		if support>expected+.0001:return {}
	if max_gap>.13:return {}
	var s:=placements[0].basis.get_scale()
	return {"mesh":mesh,"transforms":placements,"bounds":combined,"max_support_gap_unit_m":max_gap,"anisotropy":maxf(s.x,maxf(s.y,s.z))/minf(s.x,minf(s.y,s.z)),"triangles":mesh.get_faces().size()/3*placements.size()}

static func single()->Dictionary:
	if not _single.is_empty():return _single
	var s:=source()
	if s.is_empty():return {}
	_single=_fit(s.mesh,s.bounds,false)
	return _single

static func bundle()->Dictionary:
	if not _bundle.is_empty():return _bundle
	var s:=source()
	if s.is_empty() or s.lod==null:return {}
	_bundle=_fit(s.lod,s.lod_bounds,true)
	return _bundle


# Sparse deterministic choice independent of registered placement/seeds,
# with a hard local visual cap. The original body remains a single target.
static func eligible(spec:Dictionary)->bool:
	var id:=str(spec.get("id",""))
	return not id.is_empty() and str(spec.get("category","")) in ["ski_crate","chalet_crate"] and not spec.get("whimsical",false) and posmod(id.hash(),4)==0

static func live_count(field:Node)->int:
	var count:=0
	for child in field.get_children():
		if child.has_node(VISUAL_NAME):count+=1
	return count

static func _strap_mesh()->Mesh:
	if _straps!=null:return _straps
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two taut straps bind the four small empty equipment cases into one
	# readable assembly. Original authored dark webbing, no downloaded art;
	# all visual geometry fits within the existing closed physical box.
	for x in [-.46,.46]:
		for side in [-1,1]:
			var horizontal:=BoxMesh.new();horizontal.size=Vector3(.058,.012,BOX_UNIT.z)
			st.append_from(horizontal,0,Transform3D(Basis.IDENTITY,Vector3(x,float(side)*(BOX_UNIT.y*.5-.006),0.)))
			var vertical:=BoxMesh.new();vertical.size=Vector3(.058,BOX_UNIT.y-.024,.012)
			st.append_from(vertical,0,Transform3D(Basis.IDENTITY,Vector3(x,0.,float(side)*(BOX_UNIT.z*.5-.006))))
	var mesh:=st.commit()
	if mesh==null or mesh.get_faces().size()/3!=96:return null
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#4f4a40");mat.roughness=.88
	mesh.surface_set_material(0,mat)
	_straps=mesh
	return _straps

# Bake the four exact importer-indexed source instances into one shared
# mesh resource. CPU geometry is verifiable even under the headless dummy
# renderer, which returns identity for MultiMesh per-instance readback.
# Preserve source UVs and index seams; transform tangent frame correctly.
static func _bake_cases(plan:Dictionary)->Mesh:
	var mesh:Mesh=plan.mesh
	var input:=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=input[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=input[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=input[Mesh.ARRAY_TANGENT]
	var uv:PackedVector2Array=input[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=input[Mesh.ARRAY_INDEX]
	if pos.is_empty() or normals.size()!=pos.size() or tangents.size()!=pos.size()*4 or uv.size()!=pos.size() or indices.is_empty():return null
	# This specific source has no skin, custom channels, colors or UV2.
	# Do not silently drop any newly added authored data.
	for slot in [Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		if input[slot]!=null and not input[slot].is_empty():return null
	var out_v:=PackedVector3Array();var out_n:=PackedVector3Array();var out_t:=PackedFloat32Array();var out_uv:=PackedVector2Array();var out_ix:=PackedInt32Array()
	for tr:Transform3D in plan.transforms:
		var normal_basis:=tr.basis.inverse().transposed()
		var remap:Dictionary={}
		for index in indices:
			if not remap.has(index):
				if index<0 or index>=pos.size():return null
				var n:Vector3=(normal_basis*normals[index]).normalized()
				var t:Vector3=(tr.basis*Vector3(tangents[index*4],tangents[index*4+1],tangents[index*4+2])).slide(n).normalized()
				var point:Vector3=tr*pos[index]
				if not point.is_finite() or not n.is_finite() or not t.is_finite() or not uv[index].is_finite() or n.length_squared()<.99 or t.length_squared()<.99 or not is_finite(tangents[index*4+3]):return null
				remap[index]=out_v.size();out_v.append(point);out_n.append(n);out_t.append_array(PackedFloat32Array([t.x,t.y,t.z,tangents[index*4+3]]));out_uv.append(uv[index])
			out_ix.append(remap[index])
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=out_v;arrays[Mesh.ARRAY_NORMAL]=out_n;arrays[Mesh.ARRAY_TANGENT]=out_t;arrays[Mesh.ARRAY_TEX_UV]=out_uv;arrays[Mesh.ARRAY_INDEX]=out_ix
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);result.surface_set_material(0,mesh.surface_get_material(0))
	if result.get_faces().size()/3!=plan.triangles:return null
	var bounds:=_actual_bounds(result)
	if bounds.size.distance_to(BOX_UNIT)>.0001 or bounds.get_center().length()>.0001:return null
	return result

static func prepare()->bool:
	if not allowed():return false
	if _prepare_checked:return _cases_mesh!=null and _straps!=null
	_prepare_checked=true
	var plan:=bundle()
	if plan.is_empty() or float(plan.anisotropy)>1.05:return false
	var straps:=_strap_mesh()
	if straps==null:return false
	_cases_mesh=_bake_cases(plan)
	return _cases_mesh!=null

static func attach(body:RigidBody3D,spec:Dictionary,field:Node)->bool:
	if not allowed() or not eligible(spec) or live_count(field)>=MAX_LIVE_BUNDLES:return false
	var r:=float(spec.get("radius",0.))
	if not is_finite(r) or r<=0. or not prepare():return false
	# No modification of the original shape, collision parameters, mass,
	# COM, solver, position, target metadata or material response.
	var visual:=Node3D.new();visual.name=VISUAL_NAME;visual.scale=Vector3.ONE*r
	var cases:=MeshInstance3D.new();cases.name="PhotographicWoodenCases";cases.mesh=_cases_mesh;visual.add_child(cases)
	var straps:=MeshInstance3D.new();straps.name="BoundEquipmentWebbing";straps.mesh=_straps;visual.add_child(straps)
	body.add_child(visual)
	return true
