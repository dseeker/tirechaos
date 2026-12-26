extends RefCounted
## Source-authentic bounded native geographic art/terrain review only.
## Official 2023 swissALTI3D 0.5m pixel-centered DTM resampled bilinearly onto
## exact world grid. Same mesh and triangle query used in physical Jolt patch.
const MICRO:=Vector2i(50,39)
const CHUNK:=Vector2i(12,9)
const ORIGIN:=Vector2(3040.0,960.0)
const SIZE:=160.0
const STEP:=0.5
const CELLS:=320
const STRIDE:=321
const BORDER:=12.0
const DATA:="res://assets/swiss_last_light/survey/swissalti3d_50cm_grid.bin"
const SHA:="3d054024a6e3a86cd013fb4266f9ae43efd667db4e1226388790f8f7401d7d46"
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
var road_mode:=false
var road_layout:Dictionary={}
var micro:=MICRO
var chunk:=CHUNK
var origin:=ORIGIN
var data_sha:=SHA
var source:=PackedFloat32Array()
var grid:=PackedFloat32Array()
var mesh:ArrayMesh
var ready:=false

static func requested()->bool:
	return ROAD.requested() or (not WebProfile.compatibility() and ("--swiss-last-light-slice" in OS.get_cmdline_user_args() or "--swiss-last-light-surface" in OS.get_cmdline_user_args()))

func configure(world:Node3D)->bool:
	var path:=DATA
	road_mode=ROAD.requested()
	if road_mode:
		road_layout=ROAD.verified()
		if road_layout.is_empty():return false
		path=ROAD.DTM;data_sha=ROAD.DTM_SHA;origin=ROAD.ORIGIN;micro=ROAD.MICRO;chunk=ROAD.CHUNK
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=data_sha:
		push_warning("Last Light Swiss native DTM unavailable or wrong hash; retain original terrain")
		return false
	var bytes:=FileAccess.get_file_as_bytes(path)
	if bytes.size()!=STRIDE*STRIDE*4:return false
	source=bytes.to_float32_array()
	grid=source.duplicate()
	for z in STRIDE:
		for x in STRIDE:
			var edge:=minf(minf(float(x),float(CELLS-x)),minf(float(z),float(CELLS-z)))*STEP
			if edge>=BORDER:continue
			var p:=origin+Vector2(x,z)*STEP
			var k:=z*STRIDE+x
			grid[k]=lerpf(world._base_height(p.x,p.y),source[k],smoothstep(0.0,BORDER,edge))
	ready=true
	return true

func contains(p:Vector2)->bool:
	return ready and p.x>=origin.x and p.y>=origin.y and p.x<=origin.x+SIZE and p.y<=origin.y+SIZE

func _cell(p:Vector2)->Vector4:
	var uv:Vector2=(p-origin)/STEP
	var x:=clampi(floori(uv.x),0,CELLS-1);var y:=clampi(floori(uv.y),0,CELLS-1)
	return Vector4(x,y,clampf(uv.x-float(x),0,1),clampf(uv.y-float(y),0,1))

func height(p:Vector2)->float:
	var c:=_cell(p);var i:=int(c.y)*STRIDE+int(c.x)
	var a:=grid[i];var b:=grid[i+1];var d:=grid[i+STRIDE];var e:=grid[i+STRIDE+1]
	if c.z+c.w<=1.0:return a+(b-a)*c.z+(d-a)*c.w
	return e+(d-e)*(1.0-c.z)+(b-e)*(1.0-c.w)

func normal(p:Vector2)->Vector3:
	var c:=_cell(p);var i:=int(c.y)*STRIDE+int(c.x)
	var a:=grid[i];var b:=grid[i+1];var d:=grid[i+STRIDE];var e:=grid[i+STRIDE+1]
	return Vector3(a-b,STEP,a-d).normalized() if c.z+c.w<=1.0 else Vector3(d-e,STEP,b-e).normalized()

func build_mesh(world:Node3D)->ArrayMesh:
	if mesh!=null:return mesh
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ix:=PackedInt32Array()
	v.resize(STRIDE*STRIDE);n.resize(v.size());ix.resize(CELLS*CELLS*6)
	for z in STRIDE:
		for x in STRIDE:
			var i:=z*STRIDE+x
			v[i]=Vector3(x*STEP,grid[i],z*STEP)
			var p:=origin+Vector2(x,z)*STEP
			var a:=grid[z*STRIDE+maxi(0,x-1)];var b:=grid[z*STRIDE+mini(CELLS,x+1)]
			var c:=grid[maxi(0,z-1)*STRIDE+x];var d:=grid[mini(CELLS,z+1)*STRIDE+x]
			var edge:=minf(minf(float(x),float(CELLS-x)),minf(float(z),float(CELLS-z)))*STEP
			var fine:=Vector3(a-b,STEP*2.0,c-d).normalized()
			if edge>=BORDER:n[i]=fine
			else:n[i]=world._base_visual_normal(p).lerp(fine,smoothstep(0.,BORDER,edge)).normalized()
	for z in CELLS:
		for x in CELLS:
			var i:=z*STRIDE+x;var j:=(z*CELLS+x)*6
			ix[j]=i;ix[j+1]=i+1;ix[j+2]=i+STRIDE
			ix[j+3]=i+1;ix[j+4]=i+STRIDE+1;ix[j+5]=i+STRIDE
	mesh=world._arrays(v,n,ix)
	return mesh
