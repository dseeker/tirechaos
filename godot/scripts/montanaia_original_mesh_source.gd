extends RefCounted
## Optional actual 2022 CC-BY Montanaia SfM mesh + verified old-DTM seam.
## Both visible and physical geometry use original-source near mesh and same exact collar.
## Original 1m terrain everywhere beyond the recorded outer rectangle retained.
const FLAG:="--dolomite-montanaia-original-mesh"
const ROOT:="res://assets/elevation/dolomite_montanaia/registered_mesh/"
const SOURCE_SHA:="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"
const DTM_SHA:="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8"
const PHOTO_SHA:="67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0"
# Exact manifest SHA inserted only after actual data pipeline passes; absent => disabled.
const MANIFEST_SHA:="d9154cb1a1843bd44583467ec99f18381e924637de037fa0cbd11f3dad4193c5"
var manifest:Dictionary={}
var outer:=Rect2(Vector2(-94.,-155.),Vector2(200.,264.))
var inner:=Rect2(Vector2(-70.,-131.),Vector2(152.,216.))
var ready:=false
var status:="unloaded"
var near_mesh:Mesh
var far_mesh:Mesh
var collar_mesh:ArrayMesh
var source_visual:MeshInstance3D
var collar_visual:MeshInstance3D
var near_shape:CollisionShape3D
var collar_shape:CollisionShape3D
var query_verts:=PackedFloat32Array()
var query_indices:=PackedInt32Array()
var query_offsets:=PackedInt32Array()
var query_faces:=PackedInt32Array()
var grid_w:=0
var grid_h:=0
var query_misses:=0
var far_active:=false
var lod_switches:=0
var source_min_y:=INF
func valid_bytes(row:Dictionary)->PackedByteArray:
    var file:=ROOT+str(row.name)
    if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=str(row.sha256):return PackedByteArray()
    var raw:=FileAccess.get_file_as_bytes(file).decompress(int(row.raw_bytes),FileAccess.COMPRESSION_DEFLATE)
    if raw.size()!=int(row.raw_bytes):return PackedByteArray()
    var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
    if hash.finish().hex_encode()!=row.raw_sha256:return PackedByteArray()
    return raw
func _scene_mesh(label:String)->Mesh:
    var row:Dictionary=manifest.lods[label]
    var path:=ROOT+label+".gltf"
    if FileAccess.get_sha256(path)!=str(row.gltf_sha256):return null
    for b in row.buffers:
        if FileAccess.get_sha256(ROOT+str(b.uri))!=str(b.sha256):return null
    var packed:=load(path) as PackedScene
    if packed==null:return null
    var instance:=packed.instantiate()
    var result:Mesh
    var nodes:=instance.find_children("*","MeshInstance3D",true,false)
    if instance is MeshInstance3D:nodes.push_front(instance)
    for mi in nodes:
        if mi.mesh==null:continue
        if result!=null or not mi.transform.is_equal_approx(Transform3D.IDENTITY):instance.free();return null
        result=mi.mesh
    instance.free()
    if result==null:return null
    var tris:=0
    for surface in result.get_surface_count():
        var ar:=result.surface_get_arrays(surface)
        var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
        tris+=idx.size()/3
        var mat:=result.surface_get_material(surface) as BaseMaterial3D
        if mat==null or mat.albedo_texture==null or mat.albedo_texture.get_width()!=8192 or mat.albedo_texture.get_height()!=8192:return null
    if tris!=int(row.actual_triangles):return null
    return result
func initialize(profile:Variant)->bool:
    if OS.has_feature("web") or not FLAG in OS.get_cmdline_user_args() or not RegionalLodSeam.allowed():status="not requested or exact terrain seam support disabled";return false
    if MANIFEST_SHA.is_empty() or FileAccess.get_sha256(ROOT+"REGISTERED-MESH.json")!=MANIFEST_SHA:status="registered mesh manifest missing or checksum mismatch";return false
    var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"REGISTERED-MESH.json"))
    if not data is Dictionary or data.source_archive_sha256!=SOURCE_SHA or data.source_texture_sha256!=PHOTO_SHA or profile.field.manifest.raw_float32_sha256!=DTM_SHA:status="actual source hash mismatch";return false
    manifest=data
    if FileAccess.get_sha256(ROOT+"original-photo.jpg")!=PHOTO_SHA:status="original photo checksum mismatch";return false
    if manifest.inner_world_xz!=[-70.,-131.,82.,85.] or manifest.outer_world_xz!=[-94.,-155.,106.,109.]:status="source extent mismatch";return false
    near_mesh=_scene_mesh("near");far_mesh=_scene_mesh("far")
    if near_mesh==null or far_mesh==null:status="original source LOD missing or invalid";return false
    var raw:=valid_bytes(manifest.surface_query.geometry)
    if raw.size()<16:status="surface query checksum mismatch";return false
    var nv:=raw.decode_s32(0);var nf:=raw.decode_s32(4);var no:=raw.decode_s32(8);var ni:=raw.decode_s32(12)
    var off:=16
    if nv<=0 or nf<=0 or no!=200*264+1 or ni<=0 or raw.size()!=16+nv*12+nf*12+no*4+ni*4:status="surface query schema mismatch";return false
    query_verts=raw.slice(off,off+nv*12).to_float32_array();off+=nv*12
    query_indices=raw.slice(off,off+nf*12).to_int32_array();off+=nf*12
    query_offsets=raw.slice(off,off+no*4).to_int32_array();off+=no*4
    query_faces=raw.slice(off).to_int32_array()
    grid_w=200;grid_h=264
    if query_offsets[0]!=0 or query_offsets[-1]!=query_faces.size():status="surface query offsets mismatch";return false
    for i in range(1,query_verts.size(),3):source_min_y=minf(source_min_y,query_verts[i])
    raw=valid_bytes(manifest.collar.geometry)
    if raw.size()<8:status="collar checksum mismatch";return false
    nv=raw.decode_s32(0);nf=raw.decode_s32(4)
    if nv<=0 or nf<=0 or raw.size()!=8+nv*12*2+nv*16+nf*12:status="collar schema mismatch";return false
    off=8
    var vf:=raw.slice(off,off+nv*12).to_float32_array();off+=nv*12
    var nn:=raw.slice(off,off+nv*12).to_float32_array();off+=nv*12
    var cc:=raw.slice(off,off+nv*16).to_float32_array();off+=nv*16
    var ii:=raw.slice(off).to_int32_array()
    var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var uv:=PackedVector2Array()
    v.resize(nv);n.resize(nv);c.resize(nv);uv.resize(nv)
    for i in nv:
        v[i]=Vector3(vf[i*3],vf[i*3+1],vf[i*3+2]);n[i]=Vector3(nn[i*3],nn[i*3+1],nn[i*3+2]);c[i]=Color(cc[i*4],cc[i*4+1],cc[i*4+2],cc[i*4+3]);uv[i]=Vector2(v[i].x,v[i].z)/3.2
    var ar:=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_COLOR]=c;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=ii
    collar_mesh=ArrayMesh.new();collar_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
    ready=true
    status="verified original 2022 source, physical source/collar mesh ready"
    print("MONTANAIA SOURCE MESH ",JSON.stringify(snapshot()))
    return true
func covers(x:float,z:float)->bool:
    return ready and x>=outer.position.x and x<=outer.end.x and z>=outer.position.y and z<=outer.end.y
func cut_cell(p:Vector2,size:float)->bool:
    return ready and p.x>=outer.position.x and p.y>=outer.position.y and p.x+size<=outer.end.x and p.y+size<=outer.end.y
func affects_tile(p:Vector2,size:float)->bool:
    return ready and Rect2(p,Vector2.ONE*size).intersects(outer)
func height_at(x:float,z:float)->float:
    if not covers(x,z):return NAN
    var ix:=clampi(floori(x-outer.position.x),0,grid_w-1)
    var iz:=clampi(floori(z-outer.position.y),0,grid_h-1)
    var cell:=iz*grid_w+ix
    var best:=-INF
    for j in range(query_offsets[cell],query_offsets[cell+1]):
        var f:=query_faces[j]*3
        var a:=query_indices[f]*3;var b:=query_indices[f+1]*3;var c:=query_indices[f+2]*3
        var ax:=query_verts[a];var az:=query_verts[a+2];var bx:=query_verts[b];var bz:=query_verts[b+2];var cx:=query_verts[c];var cz:=query_verts[c+2]
        var den:=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz)
        if absf(den)<1.e-9:continue
        var u:=((bz-cz)*(x-cx)+(cx-bx)*(z-cz))/den
        var v:=((cz-az)*(x-cx)+(ax-cx)*(z-cz))/den
        if u<-.00001 or v<-.00001 or u+v>1.00001:continue
        best=maxf(best,u*query_verts[a+1]+v*query_verts[b+1]+(1.-u-v)*query_verts[c+1])
    if not is_finite(best):query_misses+=1;return NAN
    return best
func mount(stream:Node3D,collider:StaticBody3D,terrain_mat:ShaderMaterial)->void:
    assert(ready)
    source_visual=MeshInstance3D.new();source_visual.name="OriginalMontanaiaPinnacle";source_visual.mesh=near_mesh;source_visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    stream.add_child(source_visual)
    collar_visual=MeshInstance3D.new();collar_visual.name="RegisteredSurveyTransitionCollar";collar_visual.mesh=collar_mesh
    var mat:=terrain_mat.duplicate() as ShaderMaterial;mat.set_shader_parameter("registered_source_collar",true);collar_visual.material_override=mat
    stream.add_child(collar_visual)
    near_shape=CollisionShape3D.new();near_shape.name="OriginalMontanaiaSourceCollision";near_shape.shape=near_mesh.create_trimesh_shape();(near_shape.shape as ConcavePolygonShape3D).backface_collision=true
    collider.add_child(near_shape)
    collar_shape=CollisionShape3D.new();collar_shape.name="RegisteredSurveyTransitionCollision";collar_shape.shape=collar_mesh.create_trimesh_shape();(collar_shape.shape as ConcavePolygonShape3D).backface_collision=true
    collider.add_child(collar_shape)
func sync_lod(eye:Vector3)->void:
    if not ready or not is_instance_valid(source_visual):return
    var d:=eye.distance_to(Vector3(outer.get_center().x,970.,outer.get_center().y))
    if (not far_active and d>450.) or (far_active and d<360.):
        far_active=not far_active;source_visual.mesh=far_mesh if far_active else near_mesh;lod_switches+=1
func snapshot()->Dictionary:
    return {"ready":ready,"status":status,"source_sha":SOURCE_SHA,"outer_xz":[outer.position.x,outer.position.y,outer.end.x,outer.end.y],"near_triangles":manifest.get("lods",{}).get("near",{}).get("actual_triangles",0),"far_triangles":manifest.get("lods",{}).get("far",{}).get("actual_triangles",0),"collar_triangles":manifest.get("collar",{}).get("triangles",0),"source_query_candidates":query_faces.size(),"source_query_misses":query_misses,"source_collision_is_near_render_mesh":true,"visual_far":far_active,"lod_switches":lod_switches}
