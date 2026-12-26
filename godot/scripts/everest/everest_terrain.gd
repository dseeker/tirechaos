class_name EverestTerrain
extends Node3D
## Real-scale GLO-30 prototype: 1 Godot unit = 1 metre. +X east, +Z south.
## Height queries are sampled from the same exact triangles as near collision.
const DEM=preload("res://assets/elevation/everest/everest_dem_30m.tres")
const CHUNK_CELLS:=32
const CHUNK_M:=960.0
const CHUNKS:=8
const COARSE_STRIDE:=4
const FINISH_ELEVATION_M:=6200.0
const MIN_FINISH_DISTANCE_M:=2500.0
const COLLISION_GROUP:="everest_snow_surface"
var visual_material:ShaderMaterial
var coarse:Dictionary={}
var fine:Dictionary={}
var current_key:=Vector2i(-999,-999)
var predicted_key:=Vector2i(-999,-999)
var snow_front_keys:Array[Vector2i]=[]
var companion_keys:Array[Vector2i]=[]
var total_builds:=0
var max_resident:=0
var geology_colors:=PackedColorArray()
## Opt-in native appearance, never used for collision or geographic height.
const SURVEY_RELIEF_FLAG:="--everest-survey-relief"
var survey_relief_visual:=false
const SENTINEL_FLAG:="--everest-sentinel-art"
const SENTINEL_ROOT:="res://assets/elevation/everest/sentinel/"
var sentinel_art:=false

func set_survey_sun_occlusion(enabled:bool)->void:
	if is_instance_valid(visual_material) and survey_relief_visual:
		visual_material.set_shader_parameter("survey_sun_occlusion",enabled)

func _scenic_mesh(k:Vector2i)->ArrayMesh:
	# Reuse every actual 30m post; visual elevation and normals now match
	# physical mesh everywhere. Still no distant collision activation.
	return _fine_mesh(k) if survey_relief_visual else _coarse_mesh(k)

func build()->void:
	var sentinel_textures:=EverestSentinelArt.load_textures()
	sentinel_art=sentinel_textures.size()==2
	survey_relief_visual=(SURVEY_RELIEF_FLAG in OS.get_cmdline_user_args() or sentinel_art) and not OS.has_feature("web")
	# One immutable source-derived shape field used by all visual LODs.
	# Collider vertices/indices remain exactly the surveyed mesh.
	geology_colors.resize(DEM.dimensions.x*DEM.dimensions.y)
	for iz in DEM.dimensions.y:
		for ix in DEM.dimensions.x:
			geology_colors[iz*DEM.dimensions.x+ix]=EverestMaterialCoverage.shape_at(DEM,ix,iz)
	visual_material=ShaderMaterial.new()
	visual_material.shader=preload("res://shaders/everest_geospatial.gdshader")
	if survey_relief_visual:
		visual_material.set_shader_parameter("survey_relief_visual",true)
		visual_material.set_shader_parameter("survey_relief_map",load("res://assets/elevation/everest/everest_survey_relief.png"))
		visual_material.set_shader_parameter("survey_sun_occlusion",true)
		visual_material.set_shader_parameter("survey_shadow_end_m",150.0 if WebProfile.compatibility() else 420.0)
	for role in ["snow","rock"]:
		var id: String="snow_02" if role=="snow" else "marble_cliff_03"
		for channel in ["albedo","normal","roughness"]:
			visual_material.set_shader_parameter(role+"_"+channel,load("res://assets/terrain/%s_%s.jpg"%[id,channel]))
	visual_material.set_shader_parameter("snow_patch_albedo",load("res://assets/terrain/snow_03_albedo.jpg"))
	visual_material.set_shader_parameter("scree_albedo",load("res://assets/terrain/rock_ground_02_albedo.jpg"))
	visual_material.set_shader_parameter("ice_albedo",load("res://assets/terrain/glacial_ice_albedo.jpg"))
	visual_material.set_shader_parameter("ice_roughness",load("res://assets/terrain/glacial_ice_roughness.jpg"))
	if sentinel_art:
		visual_material.set_shader_parameter("sentinel_art",true)
		visual_material.set_shader_parameter("sentinel_roles",sentinel_textures[0])
		visual_material.set_shader_parameter("sentinel_detail",sentinel_textures[1])
		visual_material.set_shader_parameter("ice_normal",load("res://assets/terrain/glacial_ice_normal.jpg"))
		print("EVEREST SENTINEL SOURCE PILOT: actual registered 10m area cells, 20m SWIR/SCL; optical material only")
	# Renderer-specific terrain reflectance compensation. The actual GL
	# audit clips snow even with normalized nonphysical daylight; isolate
	# compensation to terrain so tire and HUD retain their true contrast.
	if WebProfile.compatibility():
		var physical_units:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
		visual_material.set_shader_parameter("snow_renderer_gain",.83 if physical_units else .58)
		visual_material.set_shader_parameter("rock_renderer_gain",.90 if physical_units else .70)
	for z in CHUNKS:
		for x in CHUNKS:
			var key:=Vector2i(x,z)
			var m:=MeshInstance3D.new()
			m.name="Scenic_%d_%d"%[x,z]
			m.mesh=_scenic_mesh(key)
			m.material_override=visual_material
			m.position=_chunk_origin(key)
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			coarse[key]=m
	if sentinel_art and DisplayServer.get_name()!="headless":
		var exterior:=EverestExterior.new();exterior.install(self,visual_material)
	request_chunks(summit_position())

func is_true_scale_everest()->bool:return true
func altitude_m(world_y:float)->float:return world_y+DEM.absolute_datum_m
func height(x:float,z:float)->float: return DEM.height(x,z)
func absolute_elevation(x:float,z:float)->float: return height(x,z)+DEM.absolute_datum_m
func normal_at(x:float,z:float)->Vector3: return DEM.normal_at(x,z)
func summit_position()->Vector3:
	var p:Vector2=DEM.origin_m+Vector2(DEM.summit_cell)*DEM.spacing_m
	return Vector3(p.x,height(p.x,p.y),p.y)
func outside_map(p:Vector3)->bool:
	var o:Vector2=DEM.origin_m
	var e:=o+Vector2(DEM.dimensions-Vector2i.ONE)*DEM.spacing_m
	return p.x<o.x or p.x>e.x or p.z<o.y or p.z>e.y or p.y<-150.0
func reached_valley(p:Vector3)->bool:
	var summit:=summit_position()
	var radial:=Vector2(p.x-summit.x,p.z-summit.z).length()
	return not outside_map(p) and radial>=MIN_FINISH_DISTANCE_M and absolute_elevation(p.x,p.z)<=FINISH_ELEVATION_M and p.y<=height(p.x,p.z)+20.0
func _chunk_key(p:Vector3)->Vector2i:
	var u:Vector2=(Vector2(p.x,p.z)-DEM.origin_m)/CHUNK_M
	return Vector2i(clampi(floori(u.x),0,CHUNKS-1),clampi(floori(u.y),0,CHUNKS-1))
func _chunk_origin(k:Vector2i)->Vector3:
	var p:Vector2=DEM.origin_m+Vector2(k)*CHUNK_M
	return Vector3(p.x,0,p.y)
func _valid(k:Vector2i)->bool:
	return k.x>=0 and k.x<CHUNKS and k.y>=0 and k.y<CHUNKS

# Synchronous near ring only when the tile or predictive position changes.
# Full exact collision follows the tire; distant meshes are visual only.
# At 250m/s a 3s look-ahead is still only one tile. Existing ring is retained
# until new bodies have been added, then stale collision is removed safely.
func request_chunks(position_m:Vector3,velocity_mps:=Vector3.ZERO,flow_fronts:Array[Vector3]=[],actor_fronts:Array[Vector3]=[])->void:
	var center:=_chunk_key(position_m)
	var ahead:=_chunk_key(position_m+velocity_mps*3.0)
	var front_keys:Array[Vector2i]=[]
	for p in flow_fronts.slice(0,4):
		var k:=_chunk_key(p)
		if not outside_map(p) and k not in front_keys:front_keys.append(k)
	var actor_keys:Array[Vector2i]=[]
	for p in actor_fronts.slice(0,4):
		var k:=_chunk_key(p)
		if not outside_map(p) and k not in actor_keys:actor_keys.append(k)
	if center==current_key and ahead==predicted_key and front_keys==snow_front_keys and companion_keys==actor_keys:return
	companion_keys=actor_keys
	snow_front_keys=front_keys
	current_key=center
	predicted_key=ahead
	var wanted:Dictionary={}
	for z in range(-1,2):
		for x in range(-1,2):
			var k:=center+Vector2i(x,z)
			if _valid(k):wanted[k]=true
	# Add leading tile even at unusually high post-cliff velocity. No route
	# is preferred; this direction comes exclusively from actual tire motion.
	if _valid(ahead):wanted[ahead]=true
	# Retain a physical tile underneath each of up to four live snow fronts;
	# total residency stays <=14. No forced movement or snow score.
	for k in front_keys:wanted[k]=true
	# Up to two actual companion bodies plus their predicted positions, max18.
	for k in actor_keys:wanted[k]=true
	for k in wanted:
		if not fine.has(k):_activate(k)
	for k in fine.keys():
		if not wanted.has(k):
			var body:StaticBody3D=fine[k]
			body.collision_layer=0
			body.queue_free()
			fine.erase(k)
			coarse[k].visible=true
	max_resident=maxi(max_resident,fine.size())

func _activate(k:Vector2i)->void:
	# Native full-survey scenic mesh is byte-identical to the exact fine
	# geometry; share its arrays rather than allocate a duplicate visual mesh.
	# The same trimesh collider is still created and streamed on demand.
	var mesh:ArrayMesh=coarse[k].mesh if survey_relief_visual else _fine_mesh(k)
	var body:=StaticBody3D.new()
	body.name="Physical_%d_%d"%[k.x,k.y]
	body.position=_chunk_origin(k)
	body.collision_layer=1
	body.collision_mask=0
	body.add_to_group(COLLISION_GROUP)
	var pm:=PhysicsMaterial.new()
	pm.friction=0.36
	pm.bounce=0.04
	body.physics_material_override=pm
	var c:=CollisionShape3D.new()
	c.shape=mesh.create_trimesh_shape()
	body.add_child(c)
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=visual_material
	body.add_child(m)
	add_child(body)
	fine[k]=body
	coarse[k].visible=false
	total_builds+=1

# Use smooth, global source-neighbor normals on render vertices. Physical
# normal query reports the actual triangle facet, independent of LOD.
func _vnormal(ix:int,iz:int)->Vector3:
	return EverestMaterialCoverage.source_normal(DEM,ix,iz)
func _geology(k:Vector2i,ix:int,iz:int)->Color:
	var x:=clampi(k.x*CHUNK_CELLS+ix,0,DEM.dimensions.x-1)
	var z:=clampi(k.y*CHUNK_CELLS+iz,0,DEM.dimensions.y-1)
	return geology_colors[z*DEM.dimensions.x+x]
func _vertex(k:Vector2i,ix:int,iz:int)->Vector3:
	return Vector3(ix*DEM.spacing_m,DEM.sample_vertex(k.x*CHUNK_CELLS+ix,k.y*CHUNK_CELLS+iz),iz*DEM.spacing_m)
func _arrays(v:PackedVector3Array,n:PackedVector3Array,c:PackedColorArray,idx:PackedInt32Array)->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_COLOR]=c
	a[Mesh.ARRAY_INDEX]=idx
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result
func _fine_mesh(k:Vector2i)->ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var c:=PackedColorArray()
	var idx:=PackedInt32Array()
	var stride:=CHUNK_CELLS+1
	for z in stride:
		for x in stride:
			v.append(_vertex(k,x,z))
			n.append(_vnormal(k.x*CHUNK_CELLS+x,k.y*CHUNK_CELLS+z))
			c.append(_geology(k,x,z))
	for z in CHUNK_CELLS:
		for x in CHUNK_CELLS:
			var i:=z*stride+x
			for j in [i,i+1,i+stride,i+1,i+stride+1,i+stride]:idx.append(j)
	return _arrays(v,n,c,idx)

# Coarse grid cells fan around their real sampled center. A cell touching
# a tile edge has *all* full-resolution edge vertices, making neighboring
# near/far tile perimeters geometrically identical (no skirts or holes).
func _coarse_mesh(k:Vector2i)->ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var c:=PackedColorArray()
	var idx:=PackedInt32Array()
	for z in range(0,CHUNK_CELLS,COARSE_STRIDE):
		for x in range(0,CHUNK_CELLS,COARSE_STRIDE):
			var perimeter:Array[Vector2i]=[]
			var top:=1 if z==0 else COARSE_STRIDE
			var right:=1 if x+COARSE_STRIDE==CHUNK_CELLS else COARSE_STRIDE
			var bottom:=1 if z+COARSE_STRIDE==CHUNK_CELLS else COARSE_STRIDE
			var left:=1 if x==0 else COARSE_STRIDE
			for d in range(0,COARSE_STRIDE,top):perimeter.append(Vector2i(x+d,z))
			for d in range(0,COARSE_STRIDE,right):perimeter.append(Vector2i(x+COARSE_STRIDE,z+d))
			for d in range(0,COARSE_STRIDE,bottom):perimeter.append(Vector2i(x+COARSE_STRIDE-d,z+COARSE_STRIDE))
			for d in range(0,COARSE_STRIDE,left):perimeter.append(Vector2i(x,z+COARSE_STRIDE-d))
			var center:=Vector2i(x+COARSE_STRIDE/2,z+COARSE_STRIDE/2)
			var base:=v.size()
			v.append(_vertex(k,center.x,center.y))
			n.append(_vnormal(k.x*CHUNK_CELLS+center.x,k.y*CHUNK_CELLS+center.y))
			c.append(_geology(k,center.x,center.y))
			for p in perimeter:
				v.append(_vertex(k,p.x,p.y))
				n.append(_vnormal(k.x*CHUNK_CELLS+p.x,k.y*CHUNK_CELLS+p.y))
				c.append(_geology(k,p.x,p.y))
			for i in perimeter.size():
				idx.append(base);idx.append(base+1+i);idx.append(base+1+(i+1)%perimeter.size())
	return _arrays(v,n,c,idx)
