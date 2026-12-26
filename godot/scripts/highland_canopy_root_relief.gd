class_name HighlandCanopyRootRelief
extends RefCounted
## Local source-native 1m interior posts and coplanar edge stitches.
## Only coarse visual mesh replacement. Existing physical terrain and tile
## perimeter source lines remain exactly unchanged.
const PLAN="res://assets/elevation/highland_canopy_root_relief.json"
const HASH="5c74287d7bd3e51c845f1cd29d979ff349ff5317bfbb1df429561c36a0ae44d9"
const TILE=160
var plan:Dictionary={}
var tiles:Dictionary={}
var profile:Variant
var status:="uninitialized"
var actual_meshes:=0
var actual_triangles:=0
var added_triangles:=0
var max_perimeter_error:=0.
var max_shared_vertex_error:=0.
var setup_ms:=0.
var max_build_ms:=0.
var samples:Dictionary={}
var cached_meshes:Dictionary={}
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var uvs:=PackedVector2Array()
var tangents:=PackedFloat32Array()
var indices:=PackedInt32Array()
var lookup:Dictionary={}
var heights:Dictionary={}
var cell_triangles:Dictionary={}
var origin:=Vector2.ZERO
var current_cells:Dictionary={}
var current_spacing:=0

static func allowed()->bool:
	return not OS.has_feature("web") and "--highland-source-canopy-root-relief" in OS.get_cmdline_user_args()

func configure(p:Variant,spacings:Dictionary)->bool:
	var start:=Time.get_ticks_usec()
	if not FileAccess.file_exists(PLAN) or FileAccess.get_sha256(PLAN)!=HASH:
		status="missing pinned original canopy root visual relief plan"
		return false
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	if not raw is Dictionary:return false
	plan=raw
	profile=p
	if str(profile.get("field").manifest.original_float32_le_sha256)!=str(plan.original_DTM_float32_sha256) or plan.stats.source_roots!=398:return false
	for row in plan.tiles:
		var k:=Vector2i(int(row.tile[0]),int(row.tile[1]))
		if int(spacings.get(k,0))!=int(row.spacing):return false
		var cellset:Dictionary={}
		for c in row.cells:cellset[Vector2i(int(c[0]),int(c[1]))]=true
		tiles[k]={"row":row,"cells":cellset}
	setup_ms=float(Time.get_ticks_usec()-start)/1000.
	status="verified original source localized canopy root relief"
	return tiles.size()==25

func _height(q:Vector2)->float:
	if not heights.has(q):heights[q]=profile.height(origin.x+q.x,origin.y+q.y)
	return float(heights[q])

func _perimeter(q:Vector2)->float:
	if q.x==0. or q.x==TILE:
		var a:=floorf(q.y/current_spacing)*current_spacing
		return lerpf(_height(Vector2(q.x,a)),_height(Vector2(q.x,minf(float(TILE),a+current_spacing))),fmod(q.y,current_spacing)/current_spacing)
	var a:=floorf(q.x/current_spacing)*current_spacing
	return lerpf(_height(Vector2(a,q.y)),_height(Vector2(minf(float(TILE),a+current_spacing),q.y)),fmod(q.x,current_spacing)/current_spacing)

func _vertex(q:Vector2,y:float)->int:
	if lookup.has(q):
		var existing:=int(lookup[q])
		max_shared_vertex_error=maxf(max_shared_vertex_error,absf(vertices[existing].y-y))
		return existing
	var i:=vertices.size()
	lookup[q]=i
	vertices.append(Vector3(q.x,y,q.y))
	var w:=origin+q
	var n:=Vector3(profile.height(w.x-1.25,w.y)-profile.height(w.x+1.25,w.y),2.5,profile.height(w.x,w.y-1.25)-profile.height(w.x,w.y+1.25)).normalized()
	normals.append(n)
	uvs.append(w/3.2)
	var tangent:=(Vector3.RIGHT-n*n.x).normalized()
	if tangent.length_squared()<.5:tangent=Vector3.FORWARD
	tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,-1.]))
	if q.x==0. or q.x==TILE or q.y==0. or q.y==TILE:
		max_perimeter_error=maxf(max_perimeter_error,absf(y-_perimeter(q)))
	return i

func _emit(a:Vector2,ya:float,b:Vector2,yb:float,c:Vector2,yc:float)->void:
	indices.append(_vertex(a,ya))
	indices.append(_vertex(b,yb))
	indices.append(_vertex(c,yc))

func _edge(out:Array,a:Vector2,ya:float,b:Vector2,yb:float,subdivide:bool)->void:
	var count:=current_spacing if subdivide else 1
	for i in count:
		var t:=float(i)/count
		out.append({"q":a.lerp(b,t),"y":lerpf(ya,yb,t)})

func _unchanged(c:Vector2i)->void:
	var step:=float(current_spacing)
	var a:=Vector2(c)*step
	var b:=a+Vector2(step,0.)
	var d:=a+Vector2(step,step)
	var cc:=a+Vector2(0.,step)
	var ha:=_height(a)
	var hb:=_height(b)
	var hc:=_height(cc)
	var hd:=_height(d)
	var north:=current_cells.has(c+Vector2i(0,-1))
	var west:=current_cells.has(c+Vector2i(-1,0))
	var east:=current_cells.has(c+Vector2i(1,0))
	var south:=current_cells.has(c+Vector2i(0,1))
	if not north and not west:_emit(a,ha,b,hb,cc,hc)
	else:
		var edge:Array=[]
		_edge(edge,a,ha,b,hb,north)
		_edge(edge,b,hb,cc,hc,false)
		_edge(edge,cc,hc,a,ha,west)
		var center:=(a+b+cc)/3.
		var y:=(ha+hb+hc)/3.
		for i in edge.size():_emit(center,y,edge[i].q,float(edge[i].y),edge[(i+1)%edge.size()].q,float(edge[(i+1)%edge.size()].y))
	if not east and not south:_emit(b,hb,d,hd,cc,hc)
	else:
		var edge:Array=[]
		_edge(edge,b,hb,d,hd,east)
		_edge(edge,d,hd,cc,hc,south)
		_edge(edge,cc,hc,b,hb,false)
		var center:=(b+d+cc)/3.
		var y:=(hb+hd+hc)/3.
		for i in edge.size():_emit(center,y,edge[i].q,float(edge[i].y),edge[(i+1)%edge.size()].q,float(edge[(i+1)%edge.size()].y))

func _fine_height(c:Vector2i,base:Vector2,i:int,j:int)->float:
	var step:=current_spacing
	if i==0 and not current_cells.has(c+Vector2i(-1,0)):
		return lerpf(_height(base),_height(base+Vector2(0,step)),float(j)/step)
	if i==step and not current_cells.has(c+Vector2i(1,0)):
		return lerpf(_height(base+Vector2(step,0)),_height(base+Vector2(step,step)),float(j)/step)
	if j==0 and not current_cells.has(c+Vector2i(0,-1)):
		return lerpf(_height(base),_height(base+Vector2(step,0)),float(i)/step)
	if j==step and not current_cells.has(c+Vector2i(0,1)):
		return lerpf(_height(base+Vector2(0,step)),_height(base+Vector2(step,step)),float(i)/step)
	return _height(base+Vector2(i,j))

func _refined(c:Vector2i)->void:
	var base:=Vector2(c)*current_spacing
	for i in current_spacing:
		for j in current_spacing:
			var a:=base+Vector2(i,j)
			var b:=a+Vector2(1.,0.)
			var cc:=a+Vector2(0.,1.)
			var d:=a+Vector2.ONE
			var ha:=_fine_height(c,base,i,j)
			var hb:=_fine_height(c,base,i+1,j)
			var hc:=_fine_height(c,base,i,j+1)
			var hd:=_fine_height(c,base,i+1,j+1)
			_emit(a,ha,b,hb,cc,hc)
			_emit(b,hb,d,hd,cc,hc)

func build(k:Vector2i,spacing:int)->ArrayMesh:
	if not tiles.has(k) or spacing!=int(tiles[k].row.spacing):return null
	if cached_meshes.has(k):return cached_meshes[k]
	var start:=Time.get_ticks_usec()
	origin=profile.minimum+Vector2(k)*TILE
	current_cells=tiles[k].cells
	current_spacing=spacing
	vertices=PackedVector3Array()
	normals=PackedVector3Array()
	uvs=PackedVector2Array()
	tangents=PackedFloat32Array()
	indices=PackedInt32Array()
	lookup.clear()
	heights.clear()
	cell_triangles.clear()
	var cells:=int(TILE/spacing)
	for ix in cells:
		for iz in cells:
			var q:=Vector2i(ix,iz)
			var begin:=indices.size()
			if current_cells.has(q):_refined(q)
			else:_unchanged(q)
			cell_triangles[q]=Vector2i(begin,indices.size())
	var ar:=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=vertices
	ar[Mesh.ARRAY_NORMAL]=normals
	ar[Mesh.ARRAY_TEX_UV]=uvs
	ar[Mesh.ARRAY_TANGENT]=tangents
	ar[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	var tris:=int(mesh.surface_get_array_index_len(0)/3)
	var extra:=tris-2*cells*cells
	if extra!=int(tiles[k].row.additional_triangles):
		push_error("source root relief actual extra triangle mismatch")
		return null
	actual_meshes+=1
	actual_triangles+=tris
	added_triangles+=extra
	for row in plan.roots:
		if int(row.tile[0])!=k.x or int(row.tile[1])!=k.y:continue
		var pos:=Vector2(float(row.world_xz[0]),float(row.world_xz[1]))-origin
		samples[row.id]=sample_actual_mesh(pos,mesh)
	max_build_ms=maxf(max_build_ms,float(Time.get_ticks_usec()-start)/1000.)
	cached_meshes[k]=mesh
	return mesh

func sample_actual_mesh(q:Vector2,mesh:ArrayMesh)->float:
	var grid:=Vector2i((q/current_spacing).floor())
	if not cell_triangles.has(grid):return NAN
	var span:Vector2i=cell_triangles[grid]
	var arrays:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for i in range(span.x,span.y,3):
		var aa:=v[ix[i]]
		var bb:=v[ix[i+1]]
		var cc:=v[ix[i+2]]
		var a:=Vector2(aa.x,aa.z)
		var b:=Vector2(bb.x,bb.z)
		var c:=Vector2(cc.x,cc.z)
		var den:float=(b-a).cross(c-a)
		if absf(den)<.000001:continue
		var u:float=(q-a).cross(c-a)/den
		var t:float=(b-a).cross(q-a)/den
		if u>=-.00001 and t>=-.00001 and u+t<=1.00001:return aa.y+(bb.y-aa.y)*u+(cc.y-aa.y)*t
	return NAN

func snapshot()->Dictionary:
	return {"status":status,"source_plan_hash":HASH,"mapped_tiles":tiles.size(),"actual_meshes":actual_meshes,"actual_triangles":actual_triangles,"additional_triangles":added_triangles,"max_perimeter_error_m":max_perimeter_error,"max_shared_vertex_error_m":max_shared_vertex_error,"source_roots_sampled_from_actual_mesh":samples.size(),"source_planned_root_stats":plan.get("stats",{}),"setup_ms":setup_ms,"max_build_ms":max_build_ms,"collision_changes":0}
