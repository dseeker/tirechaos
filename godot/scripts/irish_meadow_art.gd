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
# Optional editor-baked pilot. Original runtime art path remains default.
var baked_plan:MeadowScatterBake
var baked_meshes:Array[Mesh]=[]
var baked_mid_meshes:Array[Mesh]=[]
var baked_full_triangles:PackedInt32Array
var baked_mid_triangles:PackedInt32Array
var baked_live:Dictionary={}
var baked_live_instances:=0
var baked_live_triangles:=0
var baked_live_batches:=0
var baked_lod_switches:=0
var baked_sync_clock:=0.0
var baked_reference:=Vector3.INF
var baked_clearance_grid:Dictionary={}
var baked_live_records:Dictionary={}
var peak_baked_live_cells:=0
var peak_baked_live_instances:=0
var baked_generation_ms:=0.0
var baked_pending_cells:=0
var baked_catalog:=PackedInt32Array()
var baked_small:Array[int]=[]
var baked_tall:Array[int]=[]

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

static func configure_padded_grass(material:ShaderMaterial,id:String,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	# Use existing licensed valid-color padding, but keep the exact original
	# alpha texture/mip coverage because this shader scissor is .42, not .34.
	material.set_shader_parameter("use_padded_plant_color",false)
	if "--meadow-padded-grass-atlas" not in args or "--no-meadow-padded-grass-atlas" in args or id not in ["grass_medium_01","grass_medium_02"]:return false
	var path:="res://assets/models/upland_ground/"+id+"_padded_color.png"
	if not ResourceLoader.exists(path):return false
	var color:=load(path) as Texture2D
	if color==null:return false
	material.set_shader_parameter("plant_padded_color",color)
	material.set_shader_parameter("use_padded_plant_color",true)
	return true

func _variants(id:String,wind:float,web:bool=false)->Array[Mesh]:
	var source:Node=load(ROOT+id+".glb").instantiate()
	var out:Array[Mesh]=[]
	for child in source.find_children("*","MeshInstance3D",true,false):
		var mesh:Mesh=child.mesh
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/irish_vegetation_web.gdshader") if web else preload("res://shaders/irish_vegetation.gdshader")
		m.set_shader_parameter("plant_color",load(ROOT+id+"_color.png"))
		configure_padded_grass(m,id)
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

func _bake_catalog(profile:String)->void:
	web_budget=profile=="web"
	distance_near=6.0 if web_budget else 20.0
	distance_far=12.0 if web_budget else 32.0
	cell_cutoff=distance_far+12.0
	var tiny:=_variants("grass_medium_01",.50,web_budget)
	var bunch:=_variants("grass_medium_02",.88,web_budget)
	var flowers:=_variants("dandelion_01",.63,web_budget)
	var herbs:=_variants("shrub_03",.78,web_budget)
	baked_catalog=PackedInt32Array([tiny.size(),bunch.size(),flowers.size(),herbs.size()])
	for k in tiny.size():
		if tiny[k].get_aabb().size.y<.14:baked_small.append(k)
		else:baked_tall.append(k)
	baked_meshes.append_array(tiny);baked_meshes.append_array(bunch)
	baked_meshes.append_array(flowers);baked_meshes.append_array(herbs)
	for mesh in baked_meshes:
		baked_mid_meshes.append(WebProfile.reduced_mesh(mesh,80 if web_budget else 120,false))
		baked_full_triangles.append(_mesh_triangles(mesh))
		baked_mid_triangles.append(_mesh_triangles(baked_mid_meshes.back()))

func make_bake(terrain:MountainWorld,profile:String,area:Rect2)->MeadowScatterBake:
	world=terrain
	_bake_catalog(profile)
	return MeadowScatterBake.build(terrain,area,profile,baked_catalog,baked_small,baked_tall)

func build_baked(terrain:MountainWorld,plan:MeadowScatterBake,profile:String,reference:Vector3)->bool:
	world=terrain
	_bake_catalog(profile)
	if not is_instance_valid(plan) or not plan.is_valid_for(terrain,profile,baked_catalog):return false
	baked_plan=plan
	baked_clearance_grid=MeadowScatterBake.exclusion_grid(terrain)
	instances=plan.count
	for cell in plan.cells:
		var records:PackedFloat32Array=plan.cells[cell]
		for i in range(0,records.size(),MeadowScatterBake.STRIDE):
			var idx:=int(records[i])
			counts[idx]=counts.get(idx,0)+1
	for idx in counts:source_triangles+=baked_full_triangles[idx]*int(counts[idx])
	sync_baked(reference)
	return true

func _mesh_triangles(mesh:Mesh)->int:
	var count:=0
	for i in mesh.get_surface_count():
		var arr:=mesh.surface_get_arrays(i)
		count+=int(arr[Mesh.ARRAY_INDEX].size()/3) if arr[Mesh.ARRAY_INDEX]!=null else int(arr[Mesh.ARRAY_VERTEX].size()/3)
	return count

func _spawn_baked_cell(cell:Vector2i)->void:
	var start:=Time.get_ticks_usec()
	var data:PackedFloat32Array=baked_plan.template_cell(world,cell,baked_catalog,baked_small,baked_tall,baked_clearance_grid) if baked_plan.regional_mode() else baked_plan.cells[cell]
	baked_generation_ms=maxf(baked_generation_ms,float(Time.get_ticks_usec()-start)*.001)
	baked_live_records[cell]=data
	var groups:Dictionary={}
	for i in range(0,data.size(),MeadowScatterBake.STRIDE):
		var idx:=int(data[i])
		if not groups.has(idx):groups[idx]=[]
		groups[idx].append(Transform3D(Basis(Vector3.UP,data[i+4]).scaled(Vector3.ONE*data[i+5]),Vector3(data[i+1],data[i+2],data[i+3])))
	var nodes:Array[MultiMeshInstance3D]=[]
	var origin:=Vector3(cell.x*MeadowScatterBake.CELL,0,cell.y*MeadowScatterBake.CELL)
	for idx in groups:
		var transforms:Array=groups[idx]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=baked_meshes[idx]
		mm.instance_count=transforms.size()
		for i in transforms.size():
			var tr:Transform3D=transforms[i];tr.origin-=origin
			mm.set_instance_transform(i,tr)
		var inst:=MultiMeshInstance3D.new()
		inst.name="BakedMeadow_%s_%s_%s"%[cell.x,cell.y,idx]
		inst.multimesh=mm;inst.position=origin
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end=cell_cutoff
		inst.visibility_range_end_margin=0.0
		inst.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		inst.set_meta("baked_variant",idx)
		inst.set_meta("baked_mid",false)
		add_child(inst);nodes.append(inst);cells.append(inst)
	baked_live[cell]=nodes

func sync_baked(reference:Vector3,budget:int=-1)->void:
	if baked_plan==null:return
	baked_reference=reference
	var center:=Vector2(reference.x,reference.z)
	var origin:=Vector2i(floori(center.x/MeadowScatterBake.CELL),floori(center.y/MeadowScatterBake.CELL))
	var rings:=ceili((cell_cutoff+MeadowScatterBake.CELL)/MeadowScatterBake.CELL)
	var keep:Dictionary={}
	for x in range(-rings,rings+1):
		for z in range(-rings,rings+1):
			var cell:=origin+Vector2i(x,z)
			var mid:=Vector2(cell)*MeadowScatterBake.CELL+Vector2.ONE*MeadowScatterBake.CELL*.5
			if mid.distance_to(center)>cell_cutoff+MeadowScatterBake.CELL or not baked_plan.has_cell(cell):continue
			keep[cell]=true
	for cell in baked_live.keys():
		if keep.has(cell):continue
		for inst in baked_live[cell]:
			cells.erase(inst);remove_child(inst);inst.queue_free()
		baked_live.erase(cell)
		baked_live_records.erase(cell)
	var missing:Array=keep.keys().filter(func(k):return not baked_live.has(k))
	missing.sort_custom(func(a,b):return (Vector2(a)*MeadowScatterBake.CELL+Vector2.ONE*MeadowScatterBake.CELL*.5).distance_squared_to(center)<(Vector2(b)*MeadowScatterBake.CELL+Vector2.ONE*MeadowScatterBake.CELL*.5).distance_squared_to(center))
	var spawn_count:=missing.size() if budget<0 else mini(budget,missing.size())
	for i in spawn_count:_spawn_baked_cell(missing[i])
	baked_pending_cells=missing.size()-spawn_count
	baked_live_instances=0;baked_live_triangles=0;baked_live_batches=0
	for cell in baked_live:
		var mid:=Vector2(cell)*MeadowScatterBake.CELL+Vector2.ONE*MeadowScatterBake.CELL*.5
		var distance:=center.distance_to(mid)
		# Hysteresis avoids repeatedly switching the same per-cell mesh.
		# Original transforms and shadow/collision policy never change.
		for inst:MultiMeshInstance3D in baked_live[cell]:
			var idx:int=inst.get_meta("baked_variant")
			var is_mid:bool=inst.get_meta("baked_mid")
			var should_mid:=distance>distance_near+( -2.0 if is_mid else 2.0)
			if should_mid!=is_mid:
				inst.multimesh.mesh=baked_mid_meshes[idx] if should_mid else baked_meshes[idx]
				inst.set_meta("baked_mid",should_mid);baked_lod_switches+=1
			baked_live_instances+=inst.multimesh.instance_count
			baked_live_triangles+=(baked_mid_triangles[idx] if should_mid else baked_full_triangles[idx])*inst.multimesh.instance_count
			baked_live_batches+=inst.multimesh.mesh.get_surface_count()
	native_cells=cells.size()
	peak_baked_live_cells=maxi(peak_baked_live_cells,baked_live.size())
	peak_baked_live_instances=maxi(peak_baked_live_instances,baked_live_instances)
	near_triangles=baked_live_triangles;near_batches=baked_live_batches

func step(dt:float,p:Vector3,motion:float)->void:
	clock+=dt
	if baked_plan!=null:
		baked_sync_clock+=dt
		if baked_sync_clock>=.15:
			baked_sync_clock=0.0
			var camera:=get_viewport().get_camera_3d()
			var ref:=camera.global_position if is_instance_valid(camera) else p
			if baked_pending_cells>0 or not baked_reference.is_finite() or Vector2(ref.x,ref.z).distance_to(Vector2(baked_reference.x,baked_reference.z))>2.0:sync_baked(ref,6 if baked_plan.regional_mode() else -1)
	if web_budget and clock<next_visual_update:return
	next_visual_update=clock+.0667
	for m in materials:
		m.set_shader_parameter("wind_clock",clock)
		m.set_shader_parameter("tire_position",p)
		m.set_shader_parameter("tire_motion",motion)
