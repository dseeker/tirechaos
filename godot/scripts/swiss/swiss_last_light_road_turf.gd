extends Node3D
## Native cosmetic ground ecology. Deterministic locally streamed whole-area
## metric grid. The exact source R/G/B roles select road/verge/woodland floor;
## actual source tiny grass mesh/UV/alpha maps retained, no synthetic blades.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const MESH_PATH="res://assets/irish_surface/grass_medium_01.glb"
const COLOR_PATH="res://assets/models/upland_ground/grass_medium_01_padded_color.png"
const NORMAL_PATH="res://assets/irish_surface/grass_medium_01_normal.jpg"
const ARM_PATH="res://assets/irish_surface/grass_medium_01_orm.jpg"
const STEP:=.14
const NEAR:=12.5
const FAR:=30.0
const TOTAL_LIMIT:=12500
var variants:Array[Mesh]=[]
var info:Array[Dictionary]=[]
var batches:Array[MultiMeshInstance3D]=[]
var world:SwissTerrain
var source_mask:Image
var anchor:=Vector2.INF
var active_count:=0
var triangles:=0
var near_count:=0
var grass_count:=0
var woodland_count:=0
var road_count:=0
var min_height:=INF
var max_height:=0.
var max_width:=0.
var coverage_bounds:=Rect2()
var positions:PackedVector3Array=[]
var source_ready:=false
var up_to_date:=false

func configure(w:SwissTerrain)->bool:
	world=w
	if not ROAD.mask_verified():return false
	if FileAccess.file_exists(ROAD.MASK):
		source_mask=Image.new()
		if source_mask.load(ProjectSettings.globalize_path(ROAD.MASK))!=OK:return false
	else:
		var tex:=load(ROAD.MASK) as Texture2D
		if tex==null:return false
		source_mask=tex.get_image()
		if source_mask.is_compressed() and source_mask.decompress()!=OK:return false
	if source_mask.get_size()!=Vector2i(1600,1600):return false
	var packed:=load(MESH_PATH) as PackedScene
	if packed==null:return false
	var source:=packed.instantiate()
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/swiss_last_light_road_turf.gdshader")
	mat.set_shader_parameter("plant_color",load(COLOR_PATH));mat.set_shader_parameter("plant_normal",load(NORMAL_PATH));mat.set_shader_parameter("plant_arm",load(ARM_PATH))
	for name in ["tiny_a","tiny_b","tiny_c","tiny_d","tiny_e","tiny_f"]:
		for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if str(mi.name)!=name or mi.mesh==null:continue
			# Retain original intact mesh including all UV and blade geometry.
			var m:=mi.mesh.duplicate() as Mesh
			for i in m.get_surface_count():m.surface_set_material(i,mat)
			var box:=m.get_aabb()
			if box.size.y<.03 or box.size.y>.15:continue
			variants.append(m)
			var face_count:=0
			for i in m.get_surface_count():
				var a:=m.surface_get_arrays(i);face_count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
			info.append({"anchor":Vector3(box.get_center().x,box.position.y,box.get_center().z),"height":box.size.y,"width":maxf(box.size.x,box.size.z),"tris":face_count,"name":name})
			var n:=MultiMeshInstance3D.new();n.name="NativeSourceTurf_"+name
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON;add_child(n);batches.append(n)
	source.free();source_ready=variants.size()==6
	return source_ready

func role(p:Vector2)->Color:
	var pixel:=Vector2i(floori((p.x-ROAD.ORIGIN.x)*10.),floori((p.y-ROAD.ORIGIN.y)*10.))
	if not ROAD.contains(p):return Color(1.,0.,0.)
	return source_mask.get_pixel(pixel.x,pixel.y)

func _jitter(x:int,z:int,salt:int)->float:
	# Stable keyed placement, not visual noise generated into a material.
	var h:=posmod(x*73856093+z*19349663+salt*83492791,2147483647)
	h=((h^(h>>16))*0x45d9f3b)&0x7fffffff
	h=((h^(h>>16))*0x45d9f3b)&0x7fffffff
	h=(h^(h>>16))&0x7fffffff
	return float(h)/2147483647.

func sync(pos:Vector3)->void:
	if not source_ready:return
	var center:=Vector2(pos.x,pos.z)
	if not ROAD.contains(center):
		for b in batches:b.visible=false
		anchor=Vector2.INF;active_count=0;up_to_date=false;return
	if anchor.is_finite() and center.distance_squared_to(anchor)<4.0:return
	anchor=center;up_to_date=false
	# Full metric grid, not a few manually fixed lines. Far is a deterministic
	# subset of near sites (same positions). Geometry never follows camera.
	var groups:Array=[]
	for m in variants:groups.append([])
	var candidates:Array[Dictionary]=[]
	for z in range(floori((center.y-FAR)/STEP),ceili((center.y+FAR)/STEP)):
		for x in range(floori((center.x-FAR)/STEP),ceili((center.x+FAR)/STEP)):
			var p:=Vector2(float(x)+.13+.74*_jitter(x,z,1),float(z)+.13+.74*_jitter(x,z,2))*STEP
			var d:=p.distance_squared_to(center)
			if d>FAR*FAR or not ROAD.contains(p):continue
			var is_near:=d<=NEAR*NEAR
			if not is_near and (posmod(x,3)!=0 or posmod(z,3)!=0):continue
			var r:=role(p)
			# Gravel remains open. Forest ground is not uniformly lawn; its
			# sparse shoots are the lower woodland-density role.
			if r.r>.07:continue
			var probability:=clampf(r.g*.91+r.b*.105,0.,.94)
			if _jitter(x,z,3)>probability:continue
			var species:=mini(variants.size()-1,floori(_jitter(x,z,4)*variants.size()))
			var height:float=lerpf(.038,.105,_jitter(x,z,5)) if r.g>.35 else lerpf(.035,.082,_jitter(x,z,5))
			candidates.append({"q":p,"d":d,"kind":species,"scale":height/float(info[species].height),"height":height,"yaw":_jitter(x,z,6)*TAU,"near":is_near,"grass":r.g>.35})
	candidates.sort_custom(func(a,b):return a.d<b.d)
	active_count=0;triangles=0;near_count=0;grass_count=0;woodland_count=0;road_count=0;min_height=INF;max_height=0.;max_width=0.;coverage_bounds=Rect2();positions.clear()
	for k in mini(TOTAL_LIMIT,candidates.size()):
		var row:=candidates[k];var p:Vector2=row.q;var idx:int=row.kind
		var basis:=Basis(Vector3.UP,float(row.yaw)).scaled(Vector3.ONE*float(row.scale))
		var y:=world.height(p.x,p.y)
		if not is_finite(y):continue
		var rootp:=Vector3(p.x,y,p.y)
		groups[idx].append(Transform3D(basis,rootp-basis*info[idx].anchor))
		positions.append(rootp)
		if active_count==0:coverage_bounds=Rect2(p,Vector2.ZERO)
		else:coverage_bounds=coverage_bounds.expand(p)
		active_count+=1;triangles+=int(info[idx].tris)
		if bool(row.near):near_count+=1
		if bool(row.grass):grass_count+=1
		else:woodland_count+=1
		min_height=minf(min_height,float(row.height));max_height=maxf(max_height,float(row.height));max_width=maxf(max_width,float(info[idx].width)*float(row.scale))
		if role(p).r>.07:road_count+=1
	for i in groups.size():
		var rows:Array=groups[i];var node:=batches[i]
		if rows.is_empty():node.visible=false;continue
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=variants[i];mm.instance_count=rows.size()
		for j in rows.size():mm.set_instance_transform(j,rows[j])
		node.multimesh=mm;node.visible=true
	up_to_date=true

func snapshot()->Dictionary:
	return {"ready":source_ready,"source_variants":variants.size(),"instances":active_count,"triangles":triangles,"near_instances":near_count,"grass_role_instances":grass_count,"woodland_role_instances":woodland_count,"road_role_instances":road_count,"min_height_m":min_height if is_finite(min_height) else 0.,"max_height_m":max_height,"max_width_m":max_width,"bounds_m":[coverage_bounds.position.x,coverage_bounds.position.y,coverage_bounds.size.x,coverage_bounds.size.y],"grid_m":STEP,"source_mask_sha":ROAD.MASK_RAW_SHA,"physical_colliders":0,"up_to_date":up_to_date}
