class_name VoxelSnowOutcrop
extends StaticBody3D
## One bounded editable snow-covered rock, seated as an existing fixed
## obstacle. Ground DEM is untouched and existing fixed-hit ID is retained.
signal edited(data:Dictionary)
var backend:="baked_voxel_tools_fallback"
var edit_state:=0
var unit_mesh:ArrayMesh
var voxel_buffer:Object
var visual:MeshInstance3D
var collider:CollisionShape3D
var radius_m:=1.0
var edit_pending:=false
var last_edit:Dictionary={}
var initial_solid:=0
var initial_faces:=0
var volcanic:=false
var basalt_variant:=0
var chips:Array[RigidBody3D]=[]
var debris_energy_j:=0.0

func configure(size_m:float,force_fallback:=false,volcanic_arch:=false,variant:=0)->bool:
	volcanic=volcanic_arch
	basalt_variant=clampi(variant,0,VoxelBasaltMesher.FAMILY_VARIANTS-1) if volcanic else 0
	radius_m=maxf(.3,size_m)
	collision_layer=1
	collision_mask=4|8
	add_to_group("terrain_obstacle")
	add_to_group("voxel_basalt_arch" if volcanic else "voxel_snow_outcrop")
	var pm:=PhysicsMaterial.new()
	pm.friction=.76;pm.bounce=.20 # same previous fixed-boulder contact settings
	physics_material_override=pm
	if VoxelOutcropMesher.native_available() and not force_fallback:
		voxel_buffer=VoxelBasaltMesher.create_buffer(basalt_variant) if volcanic else VoxelOutcropMesher.create_buffer()
		if voxel_buffer!=null:
			initial_solid=VoxelOutcropMesher.solid_cells(voxel_buffer)
			unit_mesh=VoxelOutcropMesher.mesh_unit(voxel_buffer,initial_solid)
			if unit_mesh!=null:backend="voxel_tools_native"
	if unit_mesh==null:
		voxel_buffer=null;unit_mesh=VoxelBasaltMesher.baked_unit(0,basalt_variant) if volcanic else VoxelOutcropMesher.baked_unit(0)
	if unit_mesh==null:return false
	initial_solid=int(unit_mesh.get_meta("solid_cells",0))
	initial_faces=unit_mesh.get_faces().size()/3
	var mesh:=VoxelOutcropMesher.scaled(unit_mesh,radius_m)
	if mesh==null:return false
	visual=MeshInstance3D.new();visual.name="VolumetricBasaltArch" if volcanic else "VolumetricSnowSurface"
	visual.mesh=mesh
	visual.material_override=_material()
	add_child(visual)
	collider=CollisionShape3D.new();collider.name="ExactVolumetricTriangles"
	collider.shape=mesh.create_trimesh_shape()
	add_child(collider)
	set_meta("voxel_backend",backend)
	set_meta("voxel_form","basalt_arch" if volcanic else "snow_outcrop")
	if "--voxel-runtime-qa" in OS.get_cmdline_user_args():
		print("VOXEL_RUNTIME backend=",backend," triangles=",initial_faces)
	return true

func _material()->StandardMaterial3D:
	# Existing licensed physically based snow maps, world-space triplanar
	# mapping keeps genuine tunnel/undercut texture free from UV stretching.
	var m:=StandardMaterial3D.new()
	if volcanic:
		var scanned:="res://assets/terrain/caldera_dark_rock"
		var has_scan:=ResourceLoader.exists(scanned+"_albedo.jpg")
		if not has_scan:scanned="res://assets/terrain/rock_ground_02"
		m.albedo_color=Color("#a4a09a") if has_scan else Color("#55514b")
		if basalt_variant==1:m.albedo_color*=Color("#e9d8bd")
		elif basalt_variant==2:m.albedo_color*=Color("#b7c5cf")
		m.albedo_texture=load(scanned+"_albedo.jpg")
		m.normal_enabled=true;m.normal_texture=load(scanned+"_normal.jpg");m.normal_scale=.9
		m.roughness=1.0;m.roughness_texture=load(scanned+"_roughness.jpg")
		if has_scan:
			m.ao_enabled=true;m.ao_texture=load(scanned+"_ao.jpg")
		m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*(1.0/2.4212 if has_scan else .65)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return m
	m.albedo_color=Color("#b9c9d2")
	m.albedo_texture=load("res://assets/terrain/snow_02_albedo.jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/terrain/snow_02_normal.jpg")
	m.normal_scale=.65
	m.roughness=.86
	m.roughness_texture=load("res://assets/terrain/snow_02_roughness.jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*.75
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func observe_manifolds(tire:TireDeformableBody)->void:
	# This method is called only from actual RUNNING physics. A genuine
	# Jolt normal impulse at this exact object's mesh triggers at most
	# one bounded edit; support loads and grazing are filtered out.
	if edit_state!=0 or edit_pending or not is_instance_valid(tire):return
	var impulse:=0.0
	var weighted:=Vector3.ZERO
	var approach:=Vector3.ZERO
	for h in tire.surface_manifolds:
		if h.collider!=self or not is_finite(float(h.impulse)) or float(h.impulse)<=0.0:continue
		impulse+=float(h.impulse)
		weighted+=Vector3(h.point)*float(h.impulse)
		if Vector3(h.incoming).length_squared()>approach.length_squared():approach=h.incoming
	if impulse<maxf(8.0,tire.mass*.40) or approach.length()<2.5 or .5*tire.mass*approach.length_squared()<15.0:return
	var point:=weighted/impulse
	if volcanic and (impulse<maxf(85.0,tire.mass*.65) or approach.length()<5.0 or .5*tire.mass*approach.length_squared()<120.0):return
	var local:=to_local(point)
	if Vector2(local.x,local.z).length()<radius_m*.16:
		local=global_basis.inverse()*(-approach)
	var sector:int=1 if local.x<0.0 else 2
	if absf(local.z)>absf(local.x):sector=3 if local.z<0.0 else 4
	if volcanic:sector=VoxelBasaltMesher.sector(local,radius_m,basalt_variant)
	edit_pending=true
	_commit_edit.call_deferred(sector,impulse,point,approach.length(),tire.mass,approach.normalized())

func _commit_edit(sector:int,impulse:float,point:Vector3,speed:float,mass:float,direction:=Vector3.ZERO)->void:
	if not is_inside_tree() or edit_state!=0:return
	var before:=Time.get_ticks_usec()
	var edited_unit:ArrayMesh
	var removed:=0
	if backend=="voxel_tools_native" and voxel_buffer!=null:
		if volcanic:VoxelBasaltMesher.carve(voxel_buffer,sector,basalt_variant)
		else:VoxelOutcropMesher.carve(voxel_buffer,sector)
		var count:=VoxelOutcropMesher.solid_cells(voxel_buffer)
		edited_unit=VoxelOutcropMesher.mesh_unit(voxel_buffer,count)
	else:edited_unit=VoxelBasaltMesher.baked_unit(sector,basalt_variant) if volcanic else VoxelOutcropMesher.baked_unit(sector)
	if edited_unit==null:
		edit_pending=false
		return
	removed=initial_solid-int(edited_unit.get_meta("solid_cells",initial_solid))
	if removed<=0:
		edit_pending=false
		return
	var mesh:=VoxelOutcropMesher.scaled(edited_unit,radius_m)
	if mesh==null or mesh.get_faces().size()<60:
		edit_pending=false
		return
	# Same vanilla triangular surface drives both rendered geometry and
	# real collider, swapped together on the deferred main-thread action.
	var shape:=mesh.create_trimesh_shape()
	if shape==null:
		edit_pending=false
		return
	visual.mesh=mesh
	collider.shape=shape
	unit_mesh=edited_unit
	edit_state=sector
	edit_pending=false
	last_edit={"id":str(name),"backend":backend,"sector":sector,"impulse_ns":impulse,"approach_mps":speed,"tire_mass_kg":mass,"point":LabTrace.vec(point),"removed_cells":removed,"initial_solid_cells":initial_solid,"before_triangles":initial_faces,"after_triangles":mesh.get_faces().size()/3,"face_sha256":VoxelOutcropMesher.geometry_hash(edited_unit),"remesh_ms":float(Time.get_ticks_usec()-before)/1000.0}
	if volcanic:
		_spawn_basalt_chips(point,direction,speed,mass)
		last_edit["debris_count"]=chips.size()
		last_edit["basalt_variant"]=basalt_variant
		last_edit["debris_initial_energy_j"]=debris_energy_j
	last_edit["form"]="basalt_arch" if volcanic else "snow_outcrop"
	edited.emit(last_edit.duplicate())

func _spawn_basalt_chips(point:Vector3,direction:Vector3,speed:float,tire_mass:float)->void:
	# Representative low-mass spall fragments, not a bulk rock fracture
	# model. Real gravity/collision with ground, no score or tire collision.
	var rng:=RandomNumberGenerator.new();rng.seed=83020+edit_state
	for i in 7:
		var chip:=RigidBody3D.new();chip.name="VolcanicSpall_%02d"%i
		chip.collision_layer=0;chip.collision_mask=1;chip.mass=.15+rng.randf()*.35
		chip.linear_damp=.12;chip.angular_damp=.2
		var size:=rng.randf_range(.10,.24)
		var vertices:=PackedVector3Array([Vector3(-size,-size*.5,-size*.55),Vector3(size*.8,-size*.6,-size*.35),Vector3(size*.55,-size*.5,size*.72),Vector3(-size*.5,-size*.4,size*.4),Vector3(0,size*.9,0)])
		var hull:=ConvexPolygonShape3D.new();hull.points=vertices
		var shape:=CollisionShape3D.new();shape.shape=hull;chip.add_child(shape)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in [0,2,1,0,3,2,0,4,3,0,1,4,1,2,4,2,3,4]:st.add_vertex(vertices[idx])
		st.generate_normals();var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=visual.material_override;chip.add_child(mesh)
		add_child(chip)
		chip.global_position=point-direction*.28+Vector3(rng.randf_range(-.32,.32),rng.randf_range(.15,.55),rng.randf_range(-.32,.32))
		var v:=(-direction*.45+Vector3(rng.randf_range(-.35,.35),rng.randf_range(.35,.8),rng.randf_range(-.35,.35))).normalized()*minf(4.0,speed*.3)
		var available:=maxf(0.0,.5*tire_mass*speed*speed*.025-debris_energy_j)
		v=v.limit_length(sqrt(2.0*available/chip.mass))
		chip.linear_velocity=v;debris_energy_j+=.5*chip.mass*v.length_squared()
		chips.append(chip)
