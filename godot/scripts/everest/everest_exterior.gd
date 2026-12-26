class_name EverestExterior
extends RefCounted
## Genuine 36km-square 60m reprojected GLO30 exterior, no collider.
## Same source datum/projection as original measured gameplay field.
const ROOT:=EverestSentinelArt.ROOT
const INNER:=3840.
const OUTER:=18000.
const WIDTH:=601
const CENTER:=Vector2(0,1920)
const DEM=preload("res://assets/elevation/everest/everest_dem_30m.tres")
const MATERIAL=preload("res://shaders/everest_exterior.gdshader")
static var source:Dictionary={}
static var data:=PackedFloat32Array()
var counts:Dictionary={}
static func load_source()->bool:
	if not data.is_empty():return true
	var file:=ROOT+"everest-exterior-60m.bin";var manifest:=ROOT+"everest-exterior.json"
	if not FileAccess.file_exists(file) or not FileAccess.file_exists(manifest):return false
	var m=JSON.parse_string(FileAccess.get_file_as_string(manifest))
	if not m is Dictionary or int(m.get("grid_width",0))!=WIDTH:return false
	if FileAccess.get_sha256(file)!=str(m.get("compressed_sha256","")):return false
	var raw:=FileAccess.get_file_as_bytes(file).decompress(WIDTH*WIDTH*4,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=WIDTH*WIDTH*4:return false
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	if h.finish().hex_encode()!=str(m.get("raw_sha256","")):return false
	source=m;data=raw.to_float32_array()
	return true
static func source_height(q:Vector2)->float:
	var uv:=(q+Vector2.ONE*OUTER)/60.
	var x:=clampi(floori(uv.x),0,WIDTH-2);var z:=clampi(floori(uv.y),0,WIDTH-2)
	var f:=(uv-Vector2(x,z)).clamp(Vector2.ZERO,Vector2.ONE);var k:=z*WIDTH+x
	return lerpf(lerpf(data[k],data[k+1],f.x),lerpf(data[k+WIDTH],data[k+WIDTH+1],f.x),f.y)-5000.
static func height(q:Vector2)->float:
	var r:=maxf(absf(q.x),absf(q.y));var near:=q.clamp(-Vector2.ONE*INNER,Vector2.ONE*INNER)
	if r<=INNER:return DEM.height(q.x+CENTER.x,q.y+CENTER.y)
	var actual:=source_height(q)
	if r<INNER+240.:
		actual+=(DEM.height(near.x+CENTER.x,near.y+CENTER.y)-source_height(near))*(1.-smoothstep(INNER,INNER+240.,r))
	return actual
static func local_normal(q:Vector2)->Vector3:
	var uv:=(q+CENTER-DEM.origin_m)/DEM.spacing_m
	var ix:=clampi(roundi(uv.x),0,256);var iz:=clampi(roundi(uv.y),0,256)
	return EverestMaterialCoverage.source_normal(DEM,ix,iz)
static func normal(q:Vector2)->Vector3:
	var r:=maxf(absf(q.x),absf(q.y));var near:=q.clamp(-Vector2.ONE*INNER,Vector2.ONE*INNER)
	if r<=INNER:return local_normal(q)
	var n:=Vector3(height(q-Vector2(60,0))-height(q+Vector2(60,0)),120.,height(q-Vector2(0,60))-height(q+Vector2(0,60))).normalized()
	return local_normal(near).lerp(n,smoothstep(INNER,INNER+240.,r)).normalized() if r<INNER+240. else n
static func exterior_shape(q:Vector2)->Color:
	# Geomorphology from real wider DSM, not clamped original edge texture.
	var near:=q.clamp(-Vector2.ONE*INNER,Vector2.ONE*INNER)
	var uv:=(near+CENTER-DEM.origin_m)/DEM.spacing_m
	var old:=EverestMaterialCoverage.shape_at(DEM,roundi(uv.x),roundi(uv.y))
	var r:=maxf(absf(q.x),absf(q.y))
	if r<=INNER:return old
	var c:=height(q);var w:=height(q-Vector2(60,0));var e:=height(q+Vector2(60,0));var n:=height(q-Vector2(0,60));var z:=height(q+Vector2(0,60))
	var axial:=(w+e+n+z)*.25-c
	var diagonal:=(height(q+Vector2(-60,-60))+height(q+Vector2(60,-60))+height(q+Vector2(-60,60))+height(q+Vector2(60,60)))*.25-c
	var cv:=clampf(.5+(axial*.75+diagonal*.25)/96.,0.,1.)
	var contrast:=clampf((absf(axial)+absf(diagonal)*.35+absf((w+e)-(n+z))*.12)/50.,0.,1.)
	var rng:=clampf((maxf(maxf(w,e),maxf(n,z))-minf(minf(w,e),minf(n,z)))/190.,0.,1.)
	return old.lerp(Color(cv,contrast,rng,1.),smoothstep(INNER,INNER+240.,r))
func _node(parent:Node3D,pts:Array[Vector2],ix:PackedInt32Array,m:Material,label:String)->void:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var color:=PackedColorArray()
	for q in pts:
		v.append(Vector3(q.x+CENTER.x,height(q),q.y+CENTER.y));n.append(normal(q))
		color.append(exterior_shape(q))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ix;arr[Mesh.ARRAY_COLOR]=color
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var mi:=MeshInstance3D.new();mi.name=label;mi.mesh=mesh;mi.material_override=m;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(mi)
	counts.triangles+=ix.size()/3;counts.mesh_count+=1
func bridge(parent:Node3D,r0:float,r1:float,a0:PackedFloat32Array,a1:PackedFloat32Array,m:Material,label:String)->void:
	for side in 4:
		var inner:=DolomiteGeographicHorizon.side_pos(r0,a0,side);var outer:=DolomiteGeographicHorizon.side_pos(r1,a1,side)
		var pts:Array[Vector2]=inner.duplicate();pts.append_array(outer)
		var idx:=PackedInt32Array();var k:=inner.size();var i:=0;var j:=0
		while i<inner.size()-1 or j<outer.size()-1:
			var u:float=(float(a0[i+1])+r0)/(2*r0) if i<inner.size()-1 else INF
			var w:float=(float(a1[j+1])+r1)/(2*r1) if j<outer.size()-1 else INF
			if u<=w:idx.append_array(PackedInt32Array([i,k+j,i+1]));i+=1
			else:idx.append_array(PackedInt32Array([i,k+j,k+j+1]));j+=1
		_node(parent,pts,idx,m,label+"_%d"%side)
func ring(parent:Node3D,r0:float,r1:float,step:float,m:Material,label:String)->void:
	var a:=DolomiteGeographicHorizon.axis(-r1,r1,step);var inside:=DolomiteGeographicHorizon.axis(-r0,r0,step);var lo:=DolomiteGeographicHorizon.axis(-r1,-r0,step);var hi:=DolomiteGeographicHorizon.axis(r0,r1,step)
	var strips:=[[lo,a],[hi,a],[inside,lo],[inside,hi]]
	for si in strips.size():
		var xs:PackedFloat32Array=strips[si][0];var zs:PackedFloat32Array=strips[si][1]
		var pts:Array[Vector2]=[];var ix:=PackedInt32Array()
		for x in xs:
			for z in zs:pts.append(Vector2(x,z))
		for i in xs.size()-1:
			for j in zs.size()-1:
				var p:=i*zs.size()+j;var b:=p+zs.size()
				ix.append_array(PackedInt32Array([p,b,p+1,b,b+1,p+1]))
		_node(parent,pts,ix,m,label+"_%d"%si)
func install(parent:Node3D,original_mat:Material)->void:
	if not load_source():return
	counts={"actual_extent_m":[36000,36000],"source_posts":WIDTH*WIDTH,"mesh_count":0,"triangles":0,"collision_added":false}
	## Identical physically calibrated source shader on every mesh: no material-step at ring seams.
	var material:=original_mat
	bridge(parent,INNER,3960.,DolomiteGeographicHorizon.axis(-INNER,INNER,30.),DolomiteGeographicHorizon.axis(-3960.,3960.,60.),original_mat,"EverestSurveyEdge")
	ring(parent,3960.,9000.,60.,material,"EverestTrueNear")
	bridge(parent,9000.,9120.,DolomiteGeographicHorizon.axis(-9000.,9000.,60.),DolomiteGeographicHorizon.axis(-9120.,9120.,120.),material,"EverestTrueLOD")
	ring(parent,9120.,OUTER,120.,material,"EverestTrueFar")
	print("EVEREST TRUE EXTERIOR ",JSON.stringify(counts))
