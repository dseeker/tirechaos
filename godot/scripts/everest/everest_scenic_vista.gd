class_name EverestScenicVista
extends Node3D
## Native opt-in visual continuation. Provides no height query to gameplay,
## static bodies, shapes, or other collision. Ring matches exact 30m boundary.
const FLAG:="--everest-scenic-vista"
const DATA:="res://assets/elevation/everest/everest_scenic_120m.bin"
const SHA:="742691e8cdb547b92df8ff027e526cc45c6214ee96786cf23b34e709eeb6e020"
const SIZE:=345
const ORIGIN:=Vector2i(-20640,-18720)
const INNER_MIN:=140
const INNER_MAX:=204
const STEP_M:=120.0
const TILE:=32
var heights:=PackedFloat32Array()
var source:Resource
var vertices_total:=0
var triangles_total:=0
var seam_posts:Dictionary={}
var tiles:=0

static func enabled()->bool:
	return FLAG in OS.get_cmdline_user_args() and not OS.has_feature("web") and RenderingServer.get_current_rendering_method()=="forward_plus"

func build(dem:Resource,material:ShaderMaterial)->bool:
	source=dem
	if FileAccess.get_sha256(DATA)!=SHA:
		push_warning("Everest scenic vista data unavailable; retaining original scenery")
		return false
	var raw:=FileAccess.get_file_as_bytes(DATA).decompress(SIZE*SIZE*2,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=SIZE*SIZE*2:return false
	heights.resize(SIZE*SIZE)
	for i in heights.size():heights[i]=float(raw.decode_u16(i*2))*.2-source.absolute_datum_m
	name="EverestScenicVista"
	var far_material:=material.duplicate() as ShaderMaterial
	# Source relief visibility texture covers playable domain only. Never
	# clamp that shadow field across an exterior mountain.
	far_material.set_shader_parameter("survey_relief_visual",false)
	far_material.set_shader_parameter("scenic_vista_inner",false)
	for z in range(0,SIZE-1,TILE):
		for x in range(0,SIZE-1,TILE):
			_mesh_tile(Vector2i(x,z),far_material)
	return tiles>0

func _sample(ix:int,iz:int)->float:
	return heights[clampi(iz,0,SIZE-1)*SIZE+clampi(ix,0,SIZE-1)]

func _is_seam(p:Vector2i)->bool:
	var lo:=INNER_MIN*4
	var hi:=INNER_MAX*4
	return ((p.x==lo or p.x==hi) and p.y>=lo and p.y<=hi) or ((p.y==lo or p.y==hi) and p.x>=lo and p.x<=hi)

func _properties(p:Vector2i)->Array:
	var world:=Vector2(ORIGIN+p*30)
	if _is_seam(p):
		var q:=p-Vector2i(INNER_MIN*4,INNER_MIN*4)
		var h:float=source.sample_vertex(q.x,q.y)
		seam_posts[p]=h
		return [Vector3(world.x,h,world.y),EverestMaterialCoverage.source_normal(source,q.x,q.y),EverestMaterialCoverage.shape_at(source,q.x,q.y)]
	var x:=float(p.x)/4.0
	var z:=float(p.y)/4.0
	var ix:=clampi(floori(x),0,SIZE-2)
	var iz:=clampi(floori(z),0,SIZE-2)
	var h:=lerpf(lerpf(_sample(ix,iz),_sample(ix+1,iz),x-ix),lerpf(_sample(ix,iz+1),_sample(ix+1,iz+1),x-ix),z-iz)
	var j:=roundi(x)
	var k:=roundi(z)
	var w:=_sample(j-1,k)
	var e:=_sample(j+1,k)
	var n:=_sample(j,k-1)
	var s:=_sample(j,k+1)
	var c:=_sample(j,k)
	# Scale shape differences by coarse sample distance: these are actual
	# broad source forms, not invented high-resolution rock fractures.
	var curve:=((w+e+n+s)*.25-c)/4.0
	var diag:=((_sample(j-1,k-1)+_sample(j+1,k-1)+_sample(j-1,k+1)+_sample(j+1,k+1))*.25-c)/4.0
	var shape:=Color(clampf(.5+(curve*.75+diag*.25)/48.0,0.0,1.0),clampf((absf(curve)+absf(diag)*.35+absf((w+e)-(n+s))*.03)/25.0,0.0,1.0),clampf((maxf(maxf(w,e),maxf(n,s))-minf(minf(w,e),minf(n,s)))/380.0,0.0,1.0))
	return [Vector3(world.x,h,world.y),Vector3(w-e,STEP_M*2.0,n-s).normalized(),shape]

func _mesh_tile(start:Vector2i,material:ShaderMaterial)->void:
	var v:Array[Vector3]=[]
	var n:Array[Vector3]=[]
	var c:Array[Color]=[]
	var idx:=PackedInt32Array()
	var cache:Dictionary={}
	# Standard Array reference semantics avoid a packed-array copy-on-write
	# in the local vertex closure. Pack once after building the tile.
	var vertex:=func(p:Vector2i)->int:
		if cache.has(p):return cache[p]
		var data:=_properties(p)
		var i:=v.size()
		cache[p]=i
		v.append(data[0]);n.append(data[1]);c.append(data[2])
		return i
	for z in range(start.y,mini(start.y+TILE,SIZE-1)):
		for x in range(start.x,mini(start.x+TILE,SIZE-1)):
			if x>=INNER_MIN and x<INNER_MAX and z>=INNER_MIN and z<INNER_MAX:continue
			var a:=Vector2i(x,z)*4
			var corners:Array[Vector2i]=[a,a+Vector2i(4,0),a+Vector2i(4,4),a+Vector2i(0,4)]
			var perimeter:Array[Vector2i]=[]
			for j in 4:
				var p:=corners[j]
				var q:=corners[(j+1)%4]
				perimeter.append(p)
				if _is_seam(p) and _is_seam(q):
					for sub in range(1,4):perimeter.append(p+(q-p)*sub/4)
			if perimeter.size()==4:
				var ids:Array[int]=[]
				for p in perimeter:ids.append(vertex.call(p))
				for i in [ids[0],ids[1],ids[3],ids[1],ids[2],ids[3]]:idx.append(i)
			else:
				var center:int=vertex.call(a+Vector2i(2,2))
				for j in perimeter.size():
					idx.append(center);idx.append(vertex.call(perimeter[j]));idx.append(vertex.call(perimeter[(j+1)%perimeter.size()]))
	if idx.is_empty():return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array(v)
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array(n)
	arrays[Mesh.ARRAY_COLOR]=PackedColorArray(c)
	arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var instance:=MeshInstance3D.new()
	instance.name="ScenicVista_%d_%d"%[start.x,start.y]
	instance.mesh=mesh
	instance.material_override=material
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	vertices_total+=v.size()
	triangles_total+=idx.size()/3
	tiles+=1

static func apply_sky(env:Environment)->void:
	# Art direction from high-alpine real photography; not a measured
	# atmospheric model. A clear zenith and lighter hazy horizon, with the
	# original manual photometric exposure and directional sunlight retained.
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("#174a9b")
	sky.sky_horizon_color=Color("#497ebd")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.ground_bottom_color=Color("#53667a")
	sky.sky_curve=.24
	sky.ground_curve=.23
	sky.sun_angle_max=3.0
	sky.sun_curve=.15
	env.sky.sky_material=sky
	env.background_intensity=16500.0
	env.background_energy_multiplier=1.0
	env.fog_light_color=Color("#b8cfe4")
	env.fog_density=.000055
	env.fog_sky_affect=.025
	env.fog_sun_scatter=.07
