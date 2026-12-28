extends RefCounted
## Conservative visual-only relief from measured CC0 source rock rays. The
## standing target is STILL an actual sphere in Jolt; no physics changes.
const Data=preload("res://scripts/everest/everest_target_radial_data.gd")
const FLAG:="--everest-target-radial-art-review"
static var _meshes:Dictionary={}
static var _materials:Dictionary={}

static func allowed()->bool:
	return WorldPreviewProfile.enabled(FLAG)

static func variant(id:String)->int:
	return posmod(id.hash(),Data.SOURCE_NAMES.size())

static func shell(index:int)->ArrayMesh:
	if _meshes.has(index):return _meshes[index]
	if index<0 or index>=Data.RADII.size():return null
	var count:int=Data.RADII[index].size()
	if count!=642 or Data.DIRECTIONS.size()!=count*3:return null
	var points:=PackedVector3Array();points.resize(count)
	var normals:=PackedVector3Array();normals.resize(count)
	var tangents:=PackedFloat32Array();tangents.resize(count*4)
	for i in count:
		var d:=Vector3(Data.DIRECTIONS[i*3],Data.DIRECTIONS[i*3+1],Data.DIRECTIONS[i*3+2]).normalized()
		var r:float=Data.RADII[index][i]
		if not d.is_finite() or not is_finite(r) or r<.974999 or r>1.000001:return null
		points[i]=d*r
	var ids:=PackedInt32Array(Data.INDICES)
	var lod_ids:=PackedInt32Array(Data.LOD_INDICES)
	if ids.size()!=3840 or lod_ids.size()!=960:return null
	# Outward face-weighted actual mesh normals, clockwise render winding.
	for i in range(0,ids.size(),3):
		var a:int=ids[i];var b:int=ids[i+1];var c:int=ids[i+2]
		if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=count:return null
		var n:Vector3=(points[c]-points[a]).cross(points[b]-points[a])
		if n.dot(points[a])<=0.:return null
		normals[a]+=n;normals[b]+=n;normals[c]+=n
	for i in count:
		var n:=normals[i].normalized();normals[i]=n
		var t:=Vector3.UP.cross(n).normalized()
		if t.length_squared()<.5:t=Vector3.RIGHT.cross(n).normalized()
		tangents[i*4]=t.x;tangents[i*4+1]=t.y;tangents[i*4+2]=t.z;tangents[i*4+3]=1.
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents;arrays[Mesh.ARRAY_INDEX]=ids
	var result:=ArrayMesh.new()
	# Screen-space LOD selection is engine-owned; conservative key, shared
	# vertices and all-direction inner sphere bounds verified in headless QA.
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{1.0:lod_ids})
	_meshes[index]=result
	return result

static func material(category:String,index:int)->StandardMaterial3D:
	var prefix:="glacial_ice" if category=="ice" else ("rock_ground_02" if index==0 else "marble_cliff_03")
	if _materials.has(prefix):return _materials[prefix]
	var maps:Array[Texture2D]=[]
	for role in ["albedo","normal","roughness"]:
		var path:="res://assets/terrain/%s_%s.jpg"%[prefix,role]
		if not ResourceLoader.exists(path):return null
		var texture:=load(path) as Texture2D
		if texture==null:return null
		maps.append(texture)
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(.94,.97,1.) if category=="ice" else Color(.94,.95,.96)
	m.albedo_texture=maps[0];m.normal_enabled=true;m.normal_texture=maps[1]
	m.normal_scale=.70 if category=="ice" else 1.0
	m.roughness=1.;m.roughness_texture=maps[2];m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar=true;m.uv1_world_triplanar=false;m.uv1_triplanar_sharpness=4.
	# Unit source shell, object-local (no world-swimming as bodies tumble).
	m.uv1_scale=Vector3.ONE*(1.15 if prefix=="rock_ground_02" else .85)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[prefix]=m
	return m

static func attach(instance:MeshInstance3D,spec:Dictionary)->bool:
	if not allowed() or str(spec.get("category")) not in ["rock","ice"]:return false
	var radius:float=spec.radius
	if not is_finite(radius) or radius<=0.:return false
	var k:=variant(str(spec.id))
	var mesh:=shell(k);var mat:=material(spec.category,k)
	if mesh==null or mat==null:return false
	# Only the existing visual child changes; original collider and body
	# position, scale, mass, inertia, friction, signal and ledger untouched.
	instance.mesh=mesh;instance.scale=Vector3.ONE*radius;instance.material_override=mat
	instance.set_meta("everest_radial_source",Data.SOURCE_NAMES[k])
	return true
