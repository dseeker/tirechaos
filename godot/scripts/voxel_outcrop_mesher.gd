class_name VoxelOutcropMesher
extends RefCounted
## Local signed-distance snow/stone volume, not the surveyed ground surface.
## Runtime access through ClassDB keeps Web/non-addon builds parseable.
## Native mesh is produced by official Voxel Tools Transvoxel; fallback
## files are the exact unit mesh states made by this same native code.
const GRID:=32
const CENTER:=Vector3(16,16,16)
const UNIT_RADIUS_VOXELS:=10.0
const SDF:=1 # VoxelBuffer.CHANNEL_SDF
const CUT_RADIUS:=4.8
const CUT_CENTERS:=[Vector3(-8.0,2.0,0.0),Vector3(8.0,2.0,0.0),Vector3(0.0,2.0,-7.0),Vector3(0.0,2.0,7.0)]
const FALLBACK_DIR:="res://assets/voxel/"

static func native_available()->bool:
	return not OS.has_feature("web") and ClassDB.class_exists("VoxelBuffer") and ClassDB.class_exists("VoxelMesherTransvoxel")

static func _ellipsoid(q:Vector3,r:Vector3)->float:
	return ((q/r).length()-1.0)*minf(r.x,minf(r.y,r.z))

static func _smooth_min(a:float,b:float,k:float)->float:
	var h:=maxf(k-absf(a-b),0.0)/k
	return minf(a,b)-.25*h*h*k

static func create_buffer()->Object:
	if not native_available():return null
	var buffer:Object=ClassDB.instantiate("VoxelBuffer")
	buffer.call("create",GRID,GRID,GRID)
	for z in GRID:
		for y in GRID:
			for x in GRID:
				var p:=Vector3(x,y,z)-CENTER
				var a:=_ellipsoid(p-Vector3(0,-1.7,0),Vector3(9.8,6.6,8.0))
				var b:=_ellipsoid(p-Vector3(-.8,3.8,.4),Vector3(8.5,4.2,6.5))
				var d:=_smooth_min(a,b,1.8)
				# Small, deterministic wind-worn irregularity.
				d+=.22*sin(p.x*.62+p.z*.31)*sin(p.y*.78-p.z*.40)
				buffer.call("set_voxel_f",clampf(d,-1.0,1.0),x,y,z,SDF)
	# True volumetric overhang: carve an open tunnel through the lower
	# shoulder, rather than a heightmap depression or an invisible proxy.
	var tool:Object=buffer.call("get_voxel_tool")
	tool.set("channel",SDF);tool.set("mode",1) # MODE_REMOVE
	tool.call("do_path",PackedVector3Array([CENTER+Vector3(1.7,-1.6,-13),CENTER+Vector3(1.7,-1.6,13)]),PackedFloat32Array([3.65,3.65]))
	return buffer

static func solid_cells(buffer:Object)->int:
	var count:=0
	for z in GRID:
		for y in GRID:
			for x in GRID:
				if float(buffer.call("get_voxel_f",x,y,z,SDF))<0.0:count+=1
	return count

static func carve(buffer:Object,sector:int)->void:
	assert(sector>=1 and sector<=CUT_CENTERS.size())
	var tool:Object=buffer.call("get_voxel_tool")
	tool.set("channel",SDF);tool.set("mode",1)
	tool.call("do_sphere",CENTER+CUT_CENTERS[sector-1],CUT_RADIUS)

static func mesh_unit(buffer:Object,solid_count:int)->ArrayMesh:
	if buffer==null:return null
	var mesher:Object=ClassDB.instantiate("VoxelMesherTransvoxel")
	var materials:Array[Material]=[]
	var source:Mesh=mesher.call("build_mesh",buffer,materials,{})
	if source==null or source.get_surface_count()==0:return null
	var pad:float=float(mesher.call("get_minimum_padding"))
	var origin:=CENTER-Vector3.ONE*pad
	var result:=ArrayMesh.new()
	for i in source.get_surface_count():
		var src:Array=source.surface_get_arrays(i)
		var vertices:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
		for v in vertices.size():vertices[v]=(vertices[v]-origin)/UNIT_RADIUS_VOXELS
		var a:Array=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=vertices
		a[Mesh.ARRAY_NORMAL]=src[Mesh.ARRAY_NORMAL]
		a[Mesh.ARRAY_INDEX]=src[Mesh.ARRAY_INDEX]
		# Deliberately retain only vanilla geometry attributes. Transvoxel
		# custom channels are renderer-specific and not needed by this
		# triplanar material or exact triangle collider.
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	result.set_meta("solid_cells",solid_count)
	result.set_meta("voxel_source","Voxel Tools v1.7x Transvoxel")
	return result

static func baked_unit(state:int)->ArrayMesh:
	var path:=FALLBACK_DIR+"outcrop_state_%d.res"%state
	return load(path) as ArrayMesh if ResourceLoader.exists(path) else null

static func scaled(unit:ArrayMesh,size:float)->ArrayMesh:
	if unit==null:return null
	var result:=ArrayMesh.new()
	for i in unit.get_surface_count():
		var a:Array=unit.surface_get_arrays(i)
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for v in vertices.size():vertices[v]*=size
		a[Mesh.ARRAY_VERTEX]=vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	result.set_meta("solid_cells",unit.get_meta("solid_cells",0))
	return result

static func geometry_hash(mesh:Mesh)->String:
	# Baked and native outputs must have identical face geometry, not just
	# the same approximate silhouette; hash binary float vertex bytes.
	if mesh==null:return ""
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	ctx.update(mesh.get_faces().to_byte_array())
	return ctx.finish().hex_encode()
