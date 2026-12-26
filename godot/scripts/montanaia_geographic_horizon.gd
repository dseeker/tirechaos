class_name MontanaiaGeographicHorizon
extends RefCounted
## True regional DSM exterior only. Never inserted into physics world.
const ROOT:=MontanaiaPilotField.ROOT
const INNER:=1300.0
const OUTER:=12000.0
const WIDTH:=481
const FAR_PLANE:=18500.0
const MAT=preload("res://shaders/montanaia_geographic_horizon.gdshader")
static var data:=PackedFloat32Array()
static var source:Dictionary={}
var profile:MontanaiaPilotTerrain
var center:=Vector2.ZERO
var metrics:Dictionary={}
static func ensure()->bool:
	if not data.is_empty():return true
	var file:=ROOT+"montanaia_horizon_50m.bin"
	if not FileAccess.file_exists(ROOT+"montanaia-horizon.json"):return false
	var m=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"montanaia-horizon.json"))
	if not m is Dictionary or not FileAccess.file_exists(file) or m.encoded_sha256!=FileAccess.get_sha256(file):return false
	var raw:=FileAccess.get_file_as_bytes(file).decompress(WIDTH*WIDTH*4,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=WIDTH*WIDTH*4:return false
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	if h.finish().hex_encode()!=m.raw_sha256:return false
	data=raw.to_float32_array();source=m
	return true
static func active(p:RegionalTerrainScale)->bool:return p is MontanaiaPilotTerrain and not OS.has_feature("web") and ensure()
func configure(p:MontanaiaPilotTerrain)->bool:
	profile=p;center=p.field.origin+Vector2.ONE*INNER
	metrics={"actual_coverage_m":24000,"source_spacing_m":50,"source_posts":WIDTH*WIDTH,"optical_coverage":source.get("optical",{}).get("actual_coverage_fraction",0.0),"triangles":0,"mesh_count":0,"collision_added":false}
	return p.loaded and ensure()
func source_height(q:Vector2)->float:
	var uv:=(q+Vector2.ONE*OUTER)/50.
	var x:=clampi(floori(uv.x),0,WIDTH-2);var z:=clampi(floori(uv.y),0,WIDTH-2)
	var f:=(uv-Vector2(x,z)).clamp(Vector2.ZERO,Vector2.ONE);var k:=z*WIDTH+x
	return lerpf(lerpf(data[k],data[k+1],f.x),lerpf(data[k+WIDTH],data[k+WIDTH+1],f.x),f.y)-profile.field.datum
func height(q:Vector2)->float:
	var r:=maxf(absf(q.x),absf(q.y))
	var nearest:=q.clamp(-Vector2.ONE*INNER,Vector2.ONE*INNER)
	if r<=INNER:return profile.surveyed_apron_height(q+center)
	var actual:=source_height(q)
	if r<1500.0:
		var w:=1.-smoothstep(INNER,1500.,r)
		actual+=(profile.surveyed_apron_height(nearest+center)-source_height(nearest))*w
	return actual
func normal(q:Vector2)->Vector3:
	var r:=maxf(absf(q.x),absf(q.y))
	var nearest:=q.clamp(-Vector2.ONE*INNER,Vector2.ONE*INNER)
	if r<=INNER:return profile.surveyed_apron_normal(q+center)
	var n:=Vector3(height(q-Vector2(50,0))-height(q+Vector2(50,0)),100.,height(q-Vector2(0,50))-height(q+Vector2(0,50))).normalized()
	return profile.surveyed_apron_normal(nearest+center).lerp(n,smoothstep(INNER,1500.,r)).normalized() if r<1500. else n
func _node(parent:Node3D,points:Array[Vector2],ix:PackedInt32Array,m:Material,label:String)->void:
	var v:=PackedVector3Array();var n:=PackedVector3Array()
	for q in points:v.append(Vector3(q.x+center.x,height(q),q.y+center.y));n.append(normal(q))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var mi:=MeshInstance3D.new();mi.name=label;mi.mesh=mesh;mi.material_override=m;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(mi)
	metrics.triangles+=ix.size()/3;metrics.mesh_count+=1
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
func install(parent:Node3D,original_axis:PackedFloat32Array,original_mat:Material)->void:
	# Original 2600m measured square, exact inner perimeter posts.
	var a0:=PackedFloat32Array();a0.resize(original_axis.size())
	for i in a0.size():a0[i]=original_axis[i]-center.x
	var far:=ShaderMaterial.new();far.shader=MAT;far.set_shader_parameter("source_center",center)
	var opt:=ROOT+"montanaia-horizon-optical.png"
	if ResourceLoader.exists(opt) and (not FileAccess.file_exists(opt) or FileAccess.get_sha256(opt)==str(source.get("optical",{}).get("processed_sha256",""))):
		far.set_shader_parameter("far_optical",load(opt));far.set_shader_parameter("has_optical",true)
	bridge(parent,INNER,1400.,a0,DolomiteGeographicHorizon.axis(-1400.,1400.,50.),original_mat,"MontanaiaSurveyEdge")
	ring(parent,1400.,5000.,50.,far,"MontanaiaMeasuredNear")
	bridge(parent,5000.,5100.,DolomiteGeographicHorizon.axis(-5000.,5000.,50.),DolomiteGeographicHorizon.axis(-5100.,5100.,100.),far,"MontanaiaMeasuredLOD")
	ring(parent,5100.,OUTER,100.,far,"MontanaiaMeasuredFar")
	print("MONTANAIA TRUE EXTERIOR ",JSON.stringify(metrics))
