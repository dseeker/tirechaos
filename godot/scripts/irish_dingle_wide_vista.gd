class_name IrishDingleWideVista
extends RefCounted
## Visual-only real GLO30 exterior, no collider or playable/source height changes.
const FLAG:=&"irish_actual_dingle_c_wide_vista"
const BASE:="res://assets/elevation/irish_dingle_c_wide_vista/"
const H_SHA:="6f7f09b5fa3feb6ebbcee0549d410dea15f1ef6f7729d6610de15442c13ea66e"
const W_SHA:="57727d9fd531132b850c1da45e1b33b0742635aa71f0ba3e15be30625fe96780"
const LO:=Vector2(-8192,-8192)
const HI:=Vector2(8192,8192)
const N:=513
const STEP:=32.0
const OFFSET:=.23397779956
const TRANSITION:=480.0
var source:IrishDingleCoherentTerrain
var heights:=PackedFloat32Array()
var water:=PackedByteArray()
var metrics:Dictionary={}
var loaded:=false
static func allowed(p:RegionalTerrainScale)->bool:
	return p is IrishDingleCoherentTerrain and (p as IrishDingleCoherentTerrain).actual_dingle_c_active and ExperimentalFeatures.runtime_requested(FLAG)
static func active(p:RegionalTerrainScale)->bool:
	return allowed(p) and bool(p.get_meta("actual_dingle_wide_vista_active",false))
func _read(m:Dictionary,key:String,expected:String,count:int)->PackedByteArray:
	var recipe:Dictionary=m.get("files",{}).get(key,{})
	if str(recipe.get("raw_sha256",""))!=expected or int(recipe.get("raw_bytes",0))!=count:return PackedByteArray()
	var packed:=PackedByteArray()
	for row:Dictionary in recipe.get("chunks",[]):
		var f:=BASE+str(row.file)
		if FileAccess.get_sha256(f)!=str(row.sha256):return PackedByteArray()
		var b:=FileAccess.get_file_as_bytes(f)
		if b.size()!=int(row.bytes):return PackedByteArray()
		packed.append_array(b)
	if packed.size()!=int(recipe.get("compressed_bytes",0)):return PackedByteArray()
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(packed)
	if h.finish().hex_encode()!=str(recipe.compressed_sha256):return PackedByteArray()
	var raw:=packed.decompress(count,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=count:return PackedByteArray()
	h.start(HashingContext.HASH_SHA256);h.update(raw)
	return raw if h.finish().hex_encode()==expected else PackedByteArray()
func configure(p:RegionalTerrainScale)->bool:
	if not allowed(p):return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(BASE+"manifest.json"))
	if not parsed is Dictionary:return false
	var hs:=_read(parsed,"height",H_SHA,N*N*4);var ws:=_read(parsed,"water-class",W_SHA,N*N)
	if hs.is_empty() or ws.is_empty():return false
	source=p as IrishDingleCoherentTerrain;heights=hs.to_float32_array();water=ws;loaded=true
	return true
func source_height_at(p:Vector2)->float:
	var f:=((p-LO)/STEP).clamp(Vector2.ZERO,Vector2(N-1,N-1));var i:=mini(floori(f.x),N-2);var j:=mini(floori(f.y),N-2)
	var u:=f.x-i;var v:=f.y-j;var k:=i*N+j;var a:=heights[k];var b:=heights[k+N];var c:=heights[k+1];var d:=heights[k+N+1]
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v-OFFSET
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)-OFFSET
func water_class_at(p:Vector2)->int:
	if not loaded or p.x<LO.x or p.x>HI.x or p.y<LO.y or p.y>HI.y:return -1
	var f:=(p-LO)/STEP;return water[clampi(roundi(f.x),0,N-1)*N+clampi(roundi(f.y),0,N-1)]
func water_class_texture()->ImageTexture:
	var rowmajor:=PackedByteArray();rowmajor.resize(N*N)
	for x in N:
		for z in N:rowmajor[z*N+x]=water[x*N+z]
	return ImageTexture.create_from_image(Image.create_from_data(N,N,false,Image.FORMAT_R8,rowmajor))
func height_at(p:Vector2)->float:
	var apron:=source.surveyed_apron_bounds();var q:=p.clamp(apron.position,apron.end);var d:=p.distance_to(q)
	if d==0.0:return source.surveyed_apron_height(p)
	var h:=source_height_at(p)
	if d>=TRANSITION:return h
	return h+(source.surveyed_apron_height(q)-source_height_at(q))*(1.0-smoothstep(0.0,TRANSITION,d))
func normal_at(p:Vector2)->Vector3:
	var apron:=source.surveyed_apron_bounds();var q:=p.clamp(apron.position,apron.end);var d:=p.distance_to(q)
	if d==0.0:return source.surveyed_apron_normal(p)
	var n:=Vector3(height_at(p-Vector2(8,0))-height_at(p+Vector2(8,0)),16,height_at(p-Vector2(0,8))-height_at(p+Vector2(0,8))).normalized()
	if d>=STEP:return n
	return source.surveyed_apron_normal(q).lerp(n,smoothstep(0.0,STEP,d)).normalized()
func _axis(lo:float,hi:float,step:float)->PackedFloat32Array:
	var a:=PackedFloat32Array();a.append(lo);var x:=lo+step
	while x<hi:a.append(x);x+=step
	a.append(hi);return a
func _concat(a:PackedFloat32Array,b:PackedFloat32Array,c:PackedFloat32Array)->PackedFloat32Array:
	var result:=a.duplicate();result.append_array(b.slice(1));result.append_array(c.slice(1));return result
func _vertex(st:SurfaceTool,p:Vector2)->void:
	st.set_normal(normal_at(p));st.set_uv(p/3.2);st.add_vertex(Vector3(p.x,height_at(p),p.y))
func _tri(st:SurfaceTool,a:Vector2,b:Vector2,c:Vector2)->void:
	# Godot clockwise front faces, same diagonal orientation as existing apron.
	if (b-a).cross(c-a)<0.0:
		_vertex(st,a);_vertex(st,c);_vertex(st,b)
	else:
		_vertex(st,a);_vertex(st,b);_vertex(st,c)
func _grid(xs:PackedFloat32Array,zs:PackedFloat32Array)->ArrayMesh:
	var nx:=xs.size();var nz:=zs.size();var verts:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var ids:=PackedInt32Array()
	verts.resize(nx*nz);normals.resize(nx*nz);uv.resize(nx*nz)
	for x in nx:
		for z in nz:
			var p:=Vector2(xs[x],zs[z]);var i:=x*nz+z;verts[i]=Vector3(p.x,height_at(p),p.y);normals[i]=normal_at(p);uv[i]=p/3.2
	for x in nx-1:
		for z in nz-1:
			var i:=x*nz+z;ids.append_array(PackedInt32Array([i,i+nz,i+1,i+nz,i+nz+1,i+1]))
	var ar:=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_NORMAL]=normals;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=ids
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);return m
func _collar(inner_lo:Vector2,inner_hi:Vector2,horizontal:bool,positive:bool)->ArrayMesh:
	# Exact 8m original inner edge, 32m exterior edge; no skirt, overlap or T-junction.
	var alo:=inner_lo.x if horizontal else inner_lo.y;var ahi:=inner_hi.x if horizontal else inner_hi.y
	var fixed:=inner_hi.y if horizontal and positive else (inner_lo.y if horizontal else (inner_hi.x if positive else inner_lo.x))
	var outer:=fixed+(STEP if positive else -STEP);var coarse:=_axis(alo,ahi,STEP)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in coarse.size()-1:
		var a:=coarse[j];var b:=coarse[j+1];var oa:=Vector2(a,outer) if horizontal else Vector2(outer,a);var ob:=Vector2(b,outer) if horizontal else Vector2(outer,b)
		var fine:=_axis(a,b,8.0)
		for k in fine.size()-1:
			var ia:=Vector2(fine[k],fixed) if horizontal else Vector2(fixed,fine[k]);var ib:=Vector2(fine[k+1],fixed) if horizontal else Vector2(fixed,fine[k+1]);_tri(st,oa,ia,ib)
		var last:=Vector2(b,fixed) if horizontal else Vector2(fixed,b);_tri(st,oa,last,ob)
	return st.commit()
func build_meshes()->Array[ArrayMesh]:
	var result:Array[ArrayMesh]=[];var r:=source.surveyed_apron_bounds();var a:=r.position;var b:=r.end;var c:=a-Vector2.ONE*STEP;var d:=b+Vector2.ONE*STEP
	for horizontal in [false,true]:
		for positive in [false,true]:result.append(_collar(a,b,horizontal,positive))
	# Four 32m corner quads, plus outer strip axes explicitly conserving both
	# coarse collar corner posts and partition edges. No micro skirts.
	for x in [a.x,b.x]:
		for z in [a.y,b.y]:
			var xx:float=x+(-STEP if x==a.x else STEP);var zz:float=z+(-STEP if z==a.y else STEP);result.append(_grid(PackedFloat32Array([minf(x,xx),maxf(x,xx)]),PackedFloat32Array([minf(z,zz),maxf(z,zz)])))
	var xl:=_axis(LO.x,c.x,STEP);var xi:=_concat(_axis(c.x,a.x,STEP),_axis(a.x,b.x,STEP),_axis(b.x,d.x,STEP));var xh:=_axis(d.x,HI.x,STEP)
	var zl:=_axis(LO.y,c.y,STEP);var zi:=_concat(_axis(c.y,a.y,STEP),_axis(a.y,b.y,STEP),_axis(b.y,d.y,STEP));var zh:=_axis(d.y,HI.y,STEP);var zfull:=_concat(zl,zi,zh)
	# Cap each mesh width; world tile bounds support culling, preserve exact vertices on every tile edge.
	for area in [[xl,zfull],[xh,zfull],[xi,zl],[xi,zh]]:
		var xs:PackedFloat32Array=area[0];var zs:PackedFloat32Array=area[1]
		for i in range(0,xs.size()-1,64):
			for j in range(0,zs.size()-1,64):result.append(_grid(xs.slice(i,mini(i+65,xs.size())),zs.slice(j,mini(j+65,zs.size()))))
	return result
func install(parent:Node3D,visual_material:ShaderMaterial=null)->bool:
	if not loaded:return false
	var mat:=visual_material
	if mat==null:
		mat=ShaderMaterial.new();mat.shader=preload("res://shaders/irish_dingle_wide_vista.gdshader");mat.set_shader_parameter("water_classes",water_class_texture())
	var meshes:=build_meshes();var vertices:=0;var faces:=0
	for i in meshes.size():
		var mesh:=meshes[i];var ar:=mesh.surface_get_arrays(0);vertices+=ar[Mesh.ARRAY_VERTEX].size();faces+=(ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX]!=null else ar[Mesh.ARRAY_VERTEX].size())/3
		var m:=MeshInstance3D.new();m.name="ActualDingleVista_%03d"%i;m.mesh=mesh;m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(m)
	metrics={"source_height_sha":H_SHA,"source_water_sha":W_SHA,"mesh_tiles":meshes.size(),"vertices":vertices,"triangles":faces,"colliders":0};source.set_meta("actual_dingle_wide_vista_active",true);source.set_meta("actual_dingle_wide_vista_metrics",metrics)
	return true
