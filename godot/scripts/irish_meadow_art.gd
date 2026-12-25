class_name IrishMeadowArt
extends Node3D
## CC0 real vegetation geometry at supplier metre scale; spatially varying
## meadow communities. No rigid vegetation micro-colliders, no scoring.
const ROOT="res://assets/irish_surface/"
var world:Node3D
var materials:Array[ShaderMaterial]=[]
var native_cells:=0
var instances:=0
var source_triangles:=0
var near_triangles:=0
var near_batches:=0
var counts:Dictionary={}
var cells:Array[MultiMeshInstance3D]=[]
var clock:=0.0
var next_visual_update:=0.0
var web_budget:=false
var distance_near:=20.0
var distance_far:=32.0
var cell_cutoff:=44.0

static func turf_material(web:bool=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/irish_turf_web.gdshader") if web else preload("res://shaders/irish_turf.gdshader")
	for role in (["color"] if web else ["color","normal","orm"]):
		var suffix: String="albedo" if role=="color" else role
		mat.set_shader_parameter("leaf_"+role,load(ROOT+"leafy_grass_orm.jpg" if role=="orm" else "res://assets/terrain/leafy_grass_"+suffix+".jpg"))
		if not web or role=="color":
			mat.set_shader_parameter("sparse_"+role,load(ROOT+"sparse_grass_"+suffix+".jpg"))
			mat.set_shader_parameter("gravel_"+role,load(ROOT+"grass_path_3_"+suffix+".jpg"))
	for role in (["color","normal"] if web else ["color","normal","rough"]):
		var suffix: String={"color":"albedo","normal":"normal","rough":"roughness"}[role]
		mat.set_shader_parameter("short_"+role,load("res://assets/terrain/short_grass_"+suffix+".jpg"))
	return mat

func _variants(id:String,wind:float,web:bool=false)->Array[Mesh]:
	var source:Node=load(ROOT+id+".glb").instantiate()
	var out:Array[Mesh]=[]
	for child in source.find_children("*","MeshInstance3D",true,false):
		var mesh:Mesh=child.mesh
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/irish_vegetation_web.gdshader") if web else preload("res://shaders/irish_vegetation.gdshader")
		m.set_shader_parameter("plant_color",load(ROOT+id+"_color.png"))
		if not web:
			m.set_shader_parameter("plant_normal",load(ROOT+id+"_normal.jpg"))
			m.set_shader_parameter("plant_orm",load(ROOT+id+"_orm.jpg"))
		m.set_shader_parameter("height_m",mesh.get_aabb().size.y)
		m.set_shader_parameter("wind_response",wind)
		m.set_shader_parameter("lod_near",distance_near)
		m.set_shader_parameter("lod_far",distance_far)
		for i in mesh.get_surface_count():mesh.surface_set_material(i,m)
		materials.append(m)
		out.append(WebProfile.reduced_mesh(mesh,240 if id in ["grass_medium_01","grass_medium_02"] else 400,false) if web else mesh)
	source.free()
	return out

func build(terrain:Node3D,detailed:bool,web:bool,fixture:Rect2=Rect2())->void:
	world=terrain
	web_budget=web
	distance_near=6.0 if web else 20.0
	distance_far=12.0 if web else 32.0
	cell_cutoff=distance_far+12.0
	var tiny:=_variants("grass_medium_01",.50,web)
	var bunch:=_variants("grass_medium_02",.88,web)
	var flowers:=_variants("dandelion_01",.63,web)
	var herbs:=_variants("shrub_03",.78,web)
	var meshes:Array[Mesh]=[]
	meshes.append_array(tiny)
	meshes.append_array(bunch)
	meshes.append_array(flowers)
	meshes.append_array(herbs)
	var rng:=RandomNumberGenerator.new()
	rng.seed=177315
	var groups:Dictionary={}
	# Source grass has 4–11 cm tiny variants. Dense short turf is shaded by
	# scan texture; geometry augments it rather than scaling giant tufts.
	var spacing:=2.15 if web else (.31 if detailed else 1.5)
	var bounds:=Rect2(Vector2(-26,-47),Vector2(world.finish_x+34.0,94.0))
	if fixture.size.x>0.0:bounds=fixture
	var nx:=ceili(bounds.size.x/spacing)
	var nz:=ceili(bounds.size.y/spacing)
	var small:Array[int]=[]
	var tall:Array[int]=[]
	for k in tiny.size():
		if tiny[k].get_aabb().size.y<.14:small.append(k)
		else:tall.append(k)
	for i in nx:
		for j in nz:
			var x:float=bounds.position.x+(i+rng.randf())*spacing
			var z:float=bounds.position.y+(j+rng.randf())*spacing
			if world.normal_at(x,z).y<.76:continue
			var exposure:float=world.earth_exposure(x,z)
			var band:=.55+.25*sin(x*.21+z*.13)+.18*cos(z*.31-x*.083)
			# Same earth exposure and slope thresholds as the turf shader.
			# Sparse ground transitions gradually, avoiding a hard cut at
			# the authored vegetation rectangle and grass rooted in bare soil.
			var soil:=maxf(.52*smoothstep(.70,.94,exposure),.72*smoothstep(.16,.42,1.0-world.normal_at(x,z).y))
			var cover:=clampf(.78-.70*soil+.11*(band-.5),.12,.88)
			if fixture.size.x<=0.0:
				var edge:=minf(minf(x-bounds.position.x,bounds.end.x-x),minf(z-bounds.position.y,bounds.end.y-z))
				cover*=smoothstep(0.0,8.0,edge)
			if rng.randf()>cover:continue
			# Source-order tiny and tall variants were preserved, variants in
			# this imported list are sorted by real height below.
			# Limit variants per spatial cell (all six remain across field),
			# reducing visible draw batches without reusing a single clump.
			var cell_hash:=absi(hash(Vector2i(floori(x/12.0),floori(z/12.0))))
			var window:=mini(small.size(),2 if web else 3)
			var index:int=small[(cell_hash+rng.randi_range(0,window-1))%small.size()]
			if not tall.is_empty() and rng.randf()<(.075 if web else .035)*band:
				index=tall[cell_hash%tall.size()]
			elif not bunch.is_empty() and rng.randf()<(.045 if web else .035)*band:
				index=tiny.size()+cell_hash%bunch.size()
			var scale:=rng.randf_range(.76,1.35)
			_place(groups,index,x,z,scale,rng)
	# Botanical rooted plants occur in sparse clustered patches, not all over.
	# Dandelion leaves/flowers from actual source, taller paired-leaf herbs.
	var n_patches:=12 if web else 46
	if fixture.size.x>0.0:n_patches=12
	for i in n_patches:
		var x:=rng.randf_range(-18.0,world.finish_x-4.0)
		var z:=rng.randf_range(3.0,43.0)*(-1 if i%2==0 else 1)
		if fixture.size.x>0.0:
			x=rng.randf_range(bounds.position.x+1.0,bounds.end.x-1.0)
			z=rng.randf_range(bounds.position.y+1.0,bounds.end.y-1.0)
		for j in (1 if web else 3):
			var px:=x+rng.randf_range(-.65,.65)
			var pz:=z+rng.randf_range(-.65,.65)
			if world.normal_at(px,pz).y<.84:continue
			var use_flower:=rng.randf()<.46
			var idx:int=tiny.size()+bunch.size()+rng.randi_range(0,flowers.size()-1) if use_flower else tiny.size()+bunch.size()+flowers.size()+rng.randi_range(0,herbs.size()-1)
			_place(groups,idx,px,pz,rng.randf_range(.75,1.2),rng)
	for key in groups:
		var trs:Array=groups[key]
		var mesh:=meshes[key.x]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=mesh
		mm.instance_count=trs.size()
		var origin:=Vector3(key.y*12.0,0,key.z*12.0)
		for i in trs.size():
			var tr:Transform3D=trs[i]
			tr.origin-=origin
			mm.set_instance_transform(i,tr)
		var inst:=MultiMeshInstance3D.new()
		inst.name="IrishMeadow_%s_%s_%s"%[key.x,key.y,key.z]
		inst.multimesh=mm
		# Cell extent is at most 12m; the shader's geometry has collapsed
		# before Godot can cull the whole conservative batch.
		inst.visibility_range_end=cell_cutoff
		inst.visibility_range_end_margin=0.0
		inst.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		inst.position=origin
		cells.append(inst)
		instances+=trs.size()
		var tri:=0
		for surface in mesh.get_surface_count():
			var arr:=mesh.surface_get_arrays(surface)
			tri+=int(arr[Mesh.ARRAY_INDEX].size()/3)
		source_triangles+=tri*trs.size()
		if Vector2(origin.x+6.0+12.0,origin.z+6.0).length()<=cell_cutoff:
			near_triangles+=tri*trs.size()
			near_batches+=1
		counts[key.x]=counts.get(key.x,0)+trs.size()
	native_cells=cells.size()

func _place(groups:Dictionary,index:int,x:float,z:float,scale:float,rng:RandomNumberGenerator)->void:
	var key:=Vector3i(index,floori(x/12.0),floori(z/12.0))
	if not groups.has(key):groups[key]=[]
	var orient:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale)
	groups[key].append(Transform3D(orient,Vector3(x,world.height(x,z)-.009,z)))

func step(dt:float,p:Vector3,motion:float)->void:
	clock+=dt
	if web_budget and clock<next_visual_update:return
	next_visual_update=clock+.0667
	for m in materials:
		m.set_shader_parameter("wind_clock",clock)
		m.set_shader_parameter("tire_position",p)
		m.set_shader_parameter("tire_motion",motion)
