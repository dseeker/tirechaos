class_name TireTrail
extends Node3D
# Ground contact stamps and continuous tread strips: visual ruts only;
# the terrain collision mesh remains unchanged.
const LIMIT:=1800
const BATCH:=48
var count:=0
var peak:=0.0
var run_count:=0
var run_peak:=0.0
var previous:=Vector3.INF
var previous_velocity:=Vector3.ZERO
var previous_grounded:=false
var distance:=0.0
var batch_vertices:=PackedVector3Array()
var batch_uv:=PackedVector2Array()
var batch_normals:=PackedVector3Array()
var batch_colors:=PackedColorArray()
var batch_indices:=PackedInt32Array()
var batches: Array[MeshInstance3D]=[]
var material: ShaderMaterial
var snow_fx:SnowContactFX
const EarthTrack=preload("res://scripts/earth_contact_track.gd")
var earth_track:Node3D
var earth_enabled:=false
func _ready() -> void:
	earth_enabled=not WebProfile.compatibility() and WorldPreviewProfile.enabled("--solver-earth-track")
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/tire_track.gdshader")
func reset_run() -> void:
	if is_instance_valid(snow_fx):snow_fx.reset_contact()
	if is_instance_valid(earth_track):earth_track.reset_contact()
	run_count=0
	run_peak=0.0
	previous=Vector3.INF
	previous_velocity=Vector3.ZERO
	previous_grounded=false
func grid_height(world: MountainWorld,x:float,z:float) -> float:
	# Use the actual collision triangulation for both ordinary and dense
	# regional tiles. Hardcoded legacy 2m interpolation cuts through 1m relief.
	return world.surface_fx_height(x,z)
func _earth_scope(world:MountainWorld)->bool:
	if not earth_enabled or world.biome>2:return false
	# Current optional OpenGrass contact atlas may bind ground material too.
	# Keep composed backend held until overlap and renderer are validated.
	if is_instance_valid(world.regional_upland_landscape):
		var eco:RegionalGroundEcology=world.regional_upland_landscape.ground_ecology
		if is_instance_valid(eco) and eco.open_grass_enabled:return false
	return true
func step_contact(world: MountainWorld,tire: RigidBody3D,spec: Dictionary) -> Dictionary:
	var p:=tire.position
	var v:=tire.linear_velocity
	var kind:=world.surface_kind(p.x,p.z)
	var soft:float={"GRASS":0.74,"DIRT":1.0,"POWDER":1.0,"ICE":0.12,"BASALT":0.08}.get(kind,0.0)
	var contact:=tire.get_colliding_bodies().has(world.surface)
	if world.biome>=4:
		if not is_instance_valid(snow_fx):
			snow_fx=SnowContactFX.new();add_child(snow_fx);snow_fx.configure(world)
		if kind in ["POWDER","ICE"] and tire is TireDeformableBody:
			for manifold in tire.surface_manifolds:
				if is_instance_valid(manifold.collider) and manifold.collider==world.surface:
					snow_fx.observe(manifold.point,manifold.velocity,manifold.incoming,manifold.impulse,tire.mass,spec.radius,spec.width,manifold.slip,manifold.dt)
	if _earth_scope(world) and tire is TireDeformableBody:
		if not is_instance_valid(earth_track):
			earth_track=EarthTrack.new();add_child(earth_track);earth_track.configure()
		earth_track.observe(world,tire,spec)
	elif is_instance_valid(earth_track):earth_track.reset_contact()
	var result: Dictionary={}
	if contact and soft>0.0 and not world.outside_map(p):
		var normal:=world.normal_at(p.x,p.z)
		var incoming:=maxf(0.0,-previous_velocity.dot(normal))
		var impulse:=incoming*tire.mass if not previous_grounded else 0.0
		var slip:=absf(tire.angular_velocity.dot(tire.global_basis.z)*spec.radius+v.slide(normal).length())
		var hard:=clampf(impulse/160.0,0.0,1.0)
		var strength:=clampf((0.16+v.length()*0.008+slip*0.025+hard*0.7)*soft,0.04,0.95)
		var width:float=spec.width*(0.72+0.75*hard)
		var heading:=Vector3(v.x,0,v.z).normalized()
		if heading.length_squared()<0.1: heading=Vector3.RIGHT
		if not previous_grounded or previous==Vector3.INF or p.distance_to(previous)>2.0:
			previous=p-heading*(0.18+hard*0.42)
		var span:=Vector2(p.x-previous.x,p.z-previous.z).length()
		if (span>=0.26 or hard>0.18) and v.length()>0.6:
			_stamp(world,previous,p,width,strength,kind)
			previous=p
			result={"strength":strength,"impact_impulse":impulse,"surface":kind,"count":run_count,"width":width}
			if is_instance_valid(snow_fx):result["snow_contact_fx"]=snow_fx.snapshot()
	else:
		previous=Vector3.INF
	previous_grounded=contact
	previous_velocity=v
	return result
func _stamp(world: MountainWorld,a: Vector3,b: Vector3,width:float,strength:float,kind:String) -> void:
	count+=1
	run_count+=1
	peak=maxf(peak,strength)
	run_peak=maxf(run_peak,strength)
	# In the explicit single-blade source pass, the actual independent
	# ground-contact atlas lays grass down. Keep legacy score/event counters
	# but do not paint a second projected body-centre strip over the tread.
	if kind=="GRASS" and is_instance_valid(world.regional_upland_landscape):
		var eco:RegionalGroundEcology=world.regional_upland_landscape.ground_ecology
		if is_instance_valid(eco) and eco.open_grass_enabled:return
	if is_instance_valid(earth_track) and _earth_scope(world) and kind=="DIRT" and EarthTrack.eligible(world,b):return
	if DisplayServer.get_name()=="headless" or kind in ["POWDER","ICE"]: return
	var dir:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	if dir.length_squared()<0.01: return
	var side:=Vector3(-dir.z,0,dir.x)
	var col:=Color("#423526") if kind=="DIRT" else Color("#4b5030")
	if kind=="POWDER": col=Color("#778fa2")
	elif kind in ["ICE","BASALT"]: col=Color("#666c72")
	col.a=strength
	var start:=batch_vertices.size()
	var len:=Vector2(b.x-a.x,b.z-a.z).length()
	# Multiple cross-section samples keep the strip aligned with uneven ground.
	for row in 2:
		var center:=a if row==0 else b
		for j in 5:
			var u:=float(j)/4.0
			var q:=center+side*(u-0.5)*width
			q.y=grid_height(world,q.x,q.z)+0.018+0.008*strength*absf(u*2.0-1.0)
			batch_vertices.append(q)
			batch_normals.append(world.normal_at(q.x,q.z))
			batch_uv.append(Vector2(u,distance+float(row)*len))
			batch_colors.append(col)
	for j in 4:
		batch_indices.append_array(PackedInt32Array([start+j,start+j+5,start+j+1,start+j+1,start+j+5,start+j+6]))
	distance+=len
	if count%BATCH==1 or batches.is_empty():
		var mi:=MeshInstance3D.new()
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override=material
		add_child(mi)
		batches.append(mi)
		if batches.size()>LIMIT/BATCH:
			batches.pop_front().queue_free()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=batch_vertices
	arrays[Mesh.ARRAY_NORMAL]=batch_normals
	arrays[Mesh.ARRAY_TEX_UV]=batch_uv
	arrays[Mesh.ARRAY_COLOR]=batch_colors
	arrays[Mesh.ARRAY_INDEX]=batch_indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	batches.back().mesh=mesh
	if count%BATCH==0:
		batch_vertices.clear()
		batch_normals.clear()
		batch_uv.clear()
		batch_colors.clear()
		batch_indices.clear()
