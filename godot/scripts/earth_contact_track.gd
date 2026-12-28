extends Node3D
## Optional optical earth track from actual Jolt terrain manifold only.
## Never applies force, changes collider, surface, score, or terrain height.
const BATCH:=48
const LIMIT:=1536
const CROSS:=9
var render_enabled:=false
var material:ShaderMaterial
var last_point:=Vector3.INF
var last_stamp:=Vector3.INF
var last_solver_tick:=-1
var last_id:=0
var contacts:=0
var stamps:=0
var excluded:=0
var gaps:=0
var max_pressure:=0.0
var max_slip:=0.0
var max_berm:=0.0
var last:Dictionary={}
var meshes:Array[MeshInstance3D]=[]
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var uvs:=PackedVector2Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var batch_count:=0
func configure()->void:
	render_enabled=DisplayServer.get_name()!="headless"
	if render_enabled:
		material=ShaderMaterial.new()
		material.shader=preload("res://shaders/earth_contact_track.gdshader")
		for channel in ["albedo","normal","roughness"]:
			material.set_shader_parameter("earth_"+channel,load("res://assets/terrain/grass_path_2_%s.jpg"%channel))
static func mapped_soil(class_id:int)->bool:
	# Source mapped DIRT also includes water, roads and exposed rock.
	# Only cultivated and bare/disturbed land qualify for this earth overlay.
	return class_id in [20,21]
static func eligible(world:MountainWorld,p:Vector3)->bool:
	if world.biome>2 or world.outside_map(p) or world.in_lake(p.x,p.z) or world.surface_kind(p.x,p.z)!="DIRT":return false
	if world.regional_profile is HighlandSurveyTerrain or world.regional_profile is DolomiteSurveyTerrain:return false
	if world.regional_profile is IrishMappedTerrain:return mapped_soil(world.regional_profile.class_at(Vector2(p.x,p.z)))
	return true
func reset_contact()->void:
	last_point=Vector3.INF;last_stamp=Vector3.INF;last_solver_tick=-1;last_id=0
func _gap()->void:
	if last_point.is_finite():gaps+=1
	last_point=Vector3.INF;last_stamp=Vector3.INF
static func profile(u:float,depth:float)->float:
	var edge:=absf(u*2.0-1.0)
	return depth*smoothstep(.35,.68,edge)*(1.0-smoothstep(.72,1.0,edge))
func observe(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary)->void:
	var id:=tire.get_instance_id()
	if id!=last_id:reset_contact();last_id=id
	var tick:=tire.fitting_contact_tick
	if tick==last_solver_tick:return
	if last_solver_tick>=0 and tick!=last_solver_tick+1:_gap()
	last_solver_tick=tick
	var point:=Vector3.ZERO;var velocity:=Vector3.ZERO;var impulse:=0.0;var slip:=0.0;var dt:=0.0;var manifold_count:=0
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=world.surface or float(m.impulse)<=.00001:continue
		var p:Vector3=m.point
		if not p.is_finite() or not eligible(world,p):excluded+=1;continue
		var j:float=m.impulse
		point+=p*j;velocity+=Vector3(m.velocity)*j;slip+=float(m.slip)*j;dt=maxf(dt,float(m.dt));impulse+=j;manifold_count+=1
	if manifold_count==0 or impulse<=.00001:_gap();return
	point/=impulse;velocity/=impulse;slip/=impulse
	if not eligible(world,point):_gap();return
	var normal:=world.normal_at(point.x,point.z)
	var tangent:=velocity.slide(normal)
	var speed:=tangent.length()
	var direction:=Vector3(tangent.x,0,tangent.z).normalized()
	if direction.length_squared()<.1:_gap();return
	var width:float=spec.width;var radius:float=spec.radius
	var load:=impulse/maxf(.0001,tire.mass*9.82*dt)
	width*=clampf(.90+.08*sqrt(maxf(0.,load)),.88,1.15)
	var length:=maxf(.04,radius*sqrt(clampf(.025+.036*sqrt(maxf(0.,load)),.025,.16))*2.0)
	var pressure:=impulse/maxf(.0001,dt*width*length)
	var strength:=clampf(.18+.41*smoothstep(150.,18000.,pressure)+.17*smoothstep(0.,3.5,slip)+.20*sqrt(clampf(load,0.,2.)),.08,.97)
	# Above-ground relief only, bounded by tire width (not excavation).
	var depth:=clampf(width*.12*strength,.001,.12)
	contacts+=1;max_pressure=maxf(max_pressure,pressure);max_slip=maxf(max_slip,slip)
	var p:=Vector3(point.x,world.surface_fx_height(point.x,point.z),point.z)
	last={"solver_tick":tick,"point":LabTrace.vec(point),"width_m":width,"length_m":length,"impulse_ns":impulse,"slip_mps":slip,"pressure_proxy_pa":pressure,"load_ratio":load,"strength":strength,"manifolds":manifold_count,"center_delta_m":point.distance_to(tire.global_position)}
	if last_point.is_finite() and Vector2(p.x-last_point.x,p.z-last_point.z).length()>speed*maxf(dt,.001)*2.1+maxf(.10,radius*.22):_gap()
	if not last_stamp.is_finite():last_stamp=p-direction*length*.28
	var span:=Vector2(p.x-last_stamp.x,p.z-last_stamp.z).length()
	if speed>.45 and span>=maxf(.025,length*.38):
		if span<=maxf(length*3.0,.38) and _eligible_strip(world,last_stamp,p,width):
			stamps+=1;max_berm=maxf(max_berm,depth)
			if render_enabled:_stamp(world,last_stamp,p,width,depth,strength)
		else:excluded+=1
		last_stamp=p
	last_point=p
func _eligible_strip(world:MountainWorld,a:Vector3,b:Vector3,width:float)->bool:
	var direction:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	if direction.length_squared()<.1:return false
	var side:=Vector3(-direction.z,0,direction.x)
	# Conservative source boundary: test all grid crossings of actual width
	# and centerline every <= .10 m, with a bounded segment length.
	var steps:=maxi(1,ceili(Vector2(b.x-a.x,b.z-a.z).length()/.10))
	for i in steps+1:
		var center:=a.lerp(b,float(i)/steps)
		for j in CROSS:
			if not eligible(world,center+side*(float(j)/(CROSS-1)-.5)*width*1.35):return false
	return true
func _stamp(world:MountainWorld,a:Vector3,b:Vector3,width:float,depth:float,strength:float)->void:
	var direction:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var side:=Vector3(-direction.z,0,direction.x)
	var start:=vertices.size()
	for r in 2:
		var center:=a if r==0 else b
		for j in CROSS:
			var u:=float(j)/(CROSS-1)
			var q:=center+side*(u-.5)*width*1.35
			q.y=world.surface_fx_height(q.x,q.z)+.012+profile(u,depth)
			vertices.append(q)
			var gradient:=(profile(clampf(u+.002,0,1),depth)-profile(clampf(u-.002,0,1),depth))/(.004*width*1.35)
			normals.append((world.normal_at(q.x,q.z)-side*gradient).normalized())
			uvs.append(Vector2(u,float(r)))
			colors.append(Color(strength,0,0,1))
	for j in CROSS-1:indices.append_array(PackedInt32Array([start+j,start+j+CROSS,start+j+1,start+j+1,start+j+CROSS,start+j+CROSS+1]))
	if batch_count==0:
		var mi:=MeshInstance3D.new();mi.material_override=material;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(mi);meshes.append(mi)
		if meshes.size()>LIMIT/BATCH:meshes.pop_front().queue_free()
	batch_count+=1
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);meshes.back().mesh=mesh
	if batch_count>=BATCH:batch_count=0;vertices.clear();normals.clear();uvs.clear();colors.clear();indices.clear()
func snapshot()->Dictionary:
	return {"contacts":contacts,"stamps":stamps,"excluded":excluded,"gaps":gaps,"peak_pressure_proxy_pa":max_pressure,"peak_slip_mps":max_slip,"peak_optical_berm_m":max_berm,"collision_displacement_m":0.0,"rendered":render_enabled,"batches":meshes.size(),"last":last}
