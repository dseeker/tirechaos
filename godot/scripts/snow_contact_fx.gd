class_name SnowContactFX
extends Node3D
## Read-only solver contact presentation. Trough is a compacted snow overlay
## bounded by genuinely raised visual mesh shoulders; collision is UNCHANGED.
## Persistent local ribbon batches + two fixed-size instanced particle pools.
const BATCH:=48
const NARROW:=7
const MAX_STAMPS_DESKTOP:=1536
const MAX_STAMPS_WEB:=768
const ATLAS=preload("res://scripts/surface_particle_atlas.gd")
var textured:=false
var atlas_visible_powder:=0
var atlas_visible_grains:=0
var atlas_projected_px2:=0.
var atlas_peak_px2:=0.
var terrain:Node3D
var visuals:=false
var web:=false
var photographic_powder:=false
var peak_photographic_relief:=0.0
var trace_count:=0
var powder_samples:=0
var ice_samples:=0
var burst_count:=0
var emitted_powder:=0
var emitted_ice:=0
var rut_count:=0
var peak_depth:=0.0
var peak_slip:=0.0
var peak_pressure:=0.0
var peak_rate:=0.0
var peak_particles:=0
var distance_m:=0.0
var last_point:=Vector3.INF
var last_stamp:=Vector3.INF
var last_kind:=""
var pending:Dictionary={}
var budget:=0.0
var elapsed:=0.0
var last_sample_time:=-99.0
var rng:=RandomNumberGenerator.new()
var clouds:Array[Dictionary]=[]
var flakes:Array[Dictionary]=[]
var powder_instances:MultiMeshInstance3D
var flake_instances:MultiMeshInstance3D
var rut_material:ShaderMaterial
var marks:Array[MeshInstance3D]=[]
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var uvs:=PackedVector2Array()
var colors:=PackedColorArray()
var cross_uvs:=PackedVector2Array()
var indices:=PackedInt32Array()
var current_batch:=0
func configure(source:Node3D,render:bool=true,force_web:bool=false)->void:
	terrain=source
	visuals=render and DisplayServer.get_name()!="headless"
	web=force_web or WebProfile.compatibility()
	textured=ATLAS.enabled()
	photographic_powder=not web and WorldPreviewProfile.enabled("--snow-photographic-rut")
	rng.seed=401279
	if visuals:
		rut_material=ShaderMaterial.new()
		rut_material.shader=preload("res://shaders/snow_contact_rut.gdshader")
		rut_material.set_shader_parameter("powder_map",load("res://assets/terrain/snow_02_albedo.jpg"))
		if photographic_powder:
			rut_material.shader=preload("res://shaders/snow_contact_photographic_rut.gdshader")
			for channel in ["albedo","normal","roughness"]:
				rut_material.set_shader_parameter("fresh_"+channel,load("res://assets/terrain/snow_02_%s.jpg"%channel))
				rut_material.set_shader_parameter("compacted_"+channel,load("res://assets/terrain/snow_03_%s.jpg"%channel))
			rut_material.set_shader_parameter("powder_map",load("res://assets/terrain/snow_02_albedo.jpg"))
		var cloud_material:=ShaderMaterial.new()
		cloud_material.shader=preload("res://shaders/snow_contact_powder.gdshader")
		var q:=QuadMesh.new()
		q.size=Vector2.ONE
		q.material=cloud_material
		powder_instances=_pool(ATLAS.quad(ATLAS.SNOW_POWDER,web,1.,.075) if textured else q,180 if web else 320)
		var pebble:=SphereMesh.new()
		pebble.radial_segments=5
		pebble.rings=2
		pebble.radius=.5
		pebble.height=1.0
		var m:=StandardMaterial3D.new()
		m.vertex_color_use_as_albedo=true
		m.roughness=.91
		pebble.material=m
		flake_instances=_pool(ATLAS.quad(ATLAS.SNOW_GRAIN,web,1.,.045) if textured else pebble,32 if web else 72)
	set_process(visuals)
func _pool(mesh:Mesh,capacity:int)->MultiMeshInstance3D:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=textured
	mm.mesh=mesh
	mm.instance_count=capacity
	mm.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
func reset_contact()->void:
	pending.clear()
	last_point=Vector3.INF
	last_stamp=Vector3.INF
	last_kind=""
	budget=0.0
	last_sample_time=-99.0
# Swiss authored surface comes from actual existing map water/ice/powder.
# Everest uses same altitude/grade snow envelope as avalanche component.
# High, steep glazed faces get a light ice scrape, never loose powder.
func kind_at(p:Vector3)->String:
	if not is_instance_valid(terrain) or terrain.outside_map(p):return ""
	if terrain.has_method("surface_kind"):return String(terrain.surface_kind(p.x,p.z))
	if terrain.has_method("absolute_elevation"):
		if float(terrain.absolute_elevation(p.x,p.z))<5700.0:return ""
		var y:float=terrain.normal_at(p.x,p.z).y
		if y<cos(deg_to_rad(65.0)):return ""
		if y<cos(deg_to_rad(47.0)):return "ICE"
		return "POWDER"
	return ""
# Called by actual contact observers; merge all impulse contributions in
# a tick before emission. No rendering, physics changes or tree mutation.
func observe(point:Vector3,velocity:Vector3,incoming:Vector3,impulse:float,mass:float,radius:float,width:float,slip:float,dt:float)->void:
	if impulse<=0.0 or mass<=0.0 or not point.is_finite() or not velocity.is_finite():return
	var kind:=kind_at(point)
	if kind not in ["POWDER","ICE"]:return
	var normal:Vector3=terrain.normal_at(point.x,point.z)
	if not pending.is_empty() and pending.kind!=kind:
		if impulse<=float(pending.impulse):return
		pending.clear()
	if pending.is_empty():
		pending={"point_sum":Vector3.ZERO,"impulse":0.0,"velocity":velocity,"incoming":incoming,"mass":mass,"radius":radius,"width":width,"slip":slip,"dt":dt,"kind":kind,"normal":normal}
	pending.point_sum+=point*impulse
	pending.impulse+=impulse
	pending.slip=maxf(float(pending.slip),slip)
	if incoming.dot(normal)<Vector3(pending.incoming).dot(normal):pending.incoming=incoming
func _physics_process(delta:float)->void:
	elapsed+=delta
	if pending.is_empty():
		# No line through airborne gaps, water, rock or grass.
		if elapsed-last_sample_time>.035:
			last_point=Vector3.INF
			last_stamp=Vector3.INF
			budget=0.0
		return
	var item:=pending
	pending={}
	_resolve(item)
func _height(x:float,z:float)->float:
	if terrain.has_method("surface_fx_height"):
		return float(terrain.surface_fx_height(x,z))
	if terrain.has_method("_lake_ground_height"):
		return float(terrain._lake_ground_height(x,z))
	return terrain.height(x,z)
func _resolve(s:Dictionary)->void:
	var impulse:float=s.impulse
	var p:Vector3=s.point_sum/impulse
	var kind:String=s.kind
	if kind_at(p)!=kind:return
	p.y=_height(p.x,p.z)
	var n:Vector3=terrain.normal_at(p.x,p.z).normalized()
	var v:Vector3=s.velocity
	var tangent:=v.slide(n)
	var speed:=tangent.length()
	var radius:float=maxf(.05,s.radius)
	var width:float=maxf(.025,s.width)
	var dt:float=maxf(.001,s.dt)
	var pressure:=impulse/dt/maxf(.002,width*radius*.35)
	var approach:=maxf(0.0,-Vector3(s.incoming).dot(n))
	var load:=clampf(impulse/(float(s.mass)*9.82*dt),0.0,8.0)
	var dv:=impulse/float(s.mass)
	var slip:float=s.slip
	var gap:=elapsed-last_sample_time>.05 or last_kind!=kind
	var landing:=gap and approach>1.3 and dv>.6
	if gap:
		last_stamp=Vector3.INF
		budget=0.0
	last_sample_time=elapsed
	last_kind=kind
	trace_count+=1
	if kind=="POWDER":powder_samples+=1
	else:ice_samples+=1
	peak_slip=maxf(peak_slip,slip)
	peak_pressure=maxf(peak_pressure,pressure)
	var softness:=1.0 if kind=="POWDER" else .05
	var compact:=clampf(.20+.09*sqrt(load)+.12*log(1.0+pressure/5000.0)+speed*.009+slip*.018+(minf(dv*.07,.45) if landing else 0.0),.18,1.0)
	var depth:=clampf(radius*(.045+.15*compact+(.12 if landing else 0.0)),.008,.24)*softness
	peak_depth=maxf(peak_depth,depth)
	var heading:=tangent.normalized()
	if heading.length_squared()<.1:heading=Vector3(s.incoming).slide(n).normalized()
	if heading.length_squared()<.1:heading=Vector3.DOWN.slide(n).normalized()
	if heading.length_squared()<.1:heading=Vector3.RIGHT.slide(n).normalized()
	if heading.length_squared()<.1:return
	var side:=n.cross(heading).normalized()
	var track_width:=width*(.85+.30*compact+(.20 if landing else 0.0))
	if last_stamp==Vector3.INF:last_stamp=p-heading*maxf(radius*.22,.05)
	var span:=Vector2(p.x-last_stamp.x,p.z-last_stamp.z).length()
	var step:=clampf(radius*.8,.18,2.4)
	if (speed>.45 or landing) and (span>=step or landing):
		# Bound long high-speed stamps, and never connect across a classified
		# surface change. Sample interior points even in one fast tick.
		if span<=maxf(4.0,step*4.0) and kind_at(last_stamp.lerp(p,.5))==kind:
			_stamp(last_stamp,p,track_width,depth,compact,kind)
		last_stamp=p
	last_point=p
	if speed<.5 and not landing:return
	var rate:=clampf(22.0+speed*8.0+slip*6.0+load*9.0,24.0,240.0)*(1.0 if kind=="POWDER" else .035)
	if web:rate*=.64
	peak_rate=maxf(peak_rate,rate)
	budget+=rate*dt
	var amount:=floori(budget)
	budget-=amount
	if landing:
		burst_count+=1
		amount+=mini(24,5+int(dv*1.6)) if kind=="POWDER" else 2
	amount=mini(amount,28)
	for i in amount:
		if kind=="POWDER":emitted_powder+=1
		else:emitted_ice+=1
		if visuals:_spawn(p,n,heading,side,radius,width,speed,slip,compact,landing,kind)
func _spawn(p:Vector3,n:Vector3,heading:Vector3,side:Vector3,radius:float,width:float,speed:float,slip:float,compact:float,landing:bool,kind:String)->void:
	var sign_side:float=-1.0 if rng.randf()<.5 else 1.0
	var scale:=clampf(radius,.12,2.1)
	var spread:=clampf(.6+speed*.19+slip*.12,.7,18.0)
	var origin:=p+side*sign_side*width*.40+n*maxf(.025,radius*.08)
	var vel:=side*sign_side*spread*rng.randf_range(.6,1.2)+n*(.6+spread*rng.randf_range(.22,.62)) + heading*speed*rng.randf_range(.12,.48)
	if landing:vel+=n*spread*.32
	if kind=="POWDER":
		var item:Dictionary={"p":origin,"v":vel,"age":0.0,"life":rng.randf_range(.46,1.05),"size":scale*rng.randf_range(.36,.68),"opacity":rng.randf_range(.55,.82)*lerpf(.62,.95,compact),"color":Color(.84,.9,.98)}
		if clouds.size()>=powder_instances.multimesh.instance_count:clouds.pop_front()
		clouds.append(item)
	if kind=="ICE" or rng.randf()<.19:
		var item:Dictionary={"p":origin,"v":vel*1.12,"age":0.0,"life":rng.randf_range(.35,.76),"size":scale*rng.randf_range(.025,.095),"opacity":1.0,"color":Color(.92,.97,1.0)}
		if flakes.size()>=flake_instances.multimesh.instance_count:flakes.pop_front()
		flakes.append(item)
	peak_particles=maxi(peak_particles,clouds.size()+flakes.size())
func _process(delta:float)->void:
	atlas_projected_px2=0.
	_update_pool(clouds,powder_instances,delta,true)
	_update_pool(flakes,flake_instances,delta,false)
	atlas_peak_px2=maxf(atlas_peak_px2,atlas_projected_px2)
func _update_pool(items:Array[Dictionary],node:MultiMeshInstance3D,delta:float,billboard:bool)->void:
	if node==null:return
	var camera:=get_viewport().get_camera_3d()
	var basis:=camera.global_basis.orthonormalized() if camera else Basis.IDENTITY
	for i in range(items.size()-1,-1,-1):
		var q:Dictionary=items[i]
		q.age+=delta
		if float(q.age)>=float(q.life):
			items.remove_at(i)
			continue
		q.v+=Vector3.DOWN*(2.2 if billboard else 9.82)*delta
		q.v*=exp(-delta*(1.5 if billboard else .35))
		q.p+=Vector3(q.v)*delta
	var m:=node.multimesh
	if textured:
		var count:=0;var cap:= (86 if web else 170) if billboard else (24 if web else 54)
		for q in items:
			if count>=cap:break
			var t:=float(q.age)/float(q.life)
			# Actual powder grains are mm/cm, cloud particles are fine
			# overlapping wisps, not white geometric chunks.
			var size:=clampf(float(q.size)*.82,.065,.31)*(1.+t*1.65) if billboard else clampf(float(q.size)*.52,.003,.022)
			var width:=size;var length:=size*(1.60 if billboard else 1.18)
			if not ATLAS.within_camera(camera,q.p,size,20. if web else 32.):continue
			var tint:Color=q.color
			tint.a=float(q.opacity)*(1.-smoothstep(.26,1.,t))*(1.0 if billboard else .85)
			var frame:=mini(3,floori(t*4.)) if billboard else posmod(int(q.life*10000.),4)
			ATLAS.write(m,count,q.p,q.v,width,length,tint,frame)
			count+=1;atlas_projected_px2+=ATLAS.projected_area(camera,q.p,width,length)
		m.visible_instance_count=count
		if billboard:atlas_visible_powder=count
		else:atlas_visible_grains=count
		return
	m.visible_instance_count=items.size()
	for i in items.size():
		var q:Dictionary=items[i]
		var t:=float(q.age)/float(q.life)
		var size:=float(q.size)*(1.0+t*2.8 if billboard else 1.0)
		var tint:Color=q.color
		tint.a=float(q.opacity)*(1.0-smoothstep(.26,1.0,t))
		var b:=basis.scaled(Vector3.ONE*size) if billboard else Basis.IDENTITY.scaled(Vector3.ONE*size)
		m.set_instance_transform(i,Transform3D(b,q.p))
		m.set_instance_color(i,tint)
static func photographic_profile(u:float,depth:float,compact:float)->Vector2:
	# Cross-track displacement is an optical above-ground overlay only.
	# Inner floor stays above collision surface; broad smooth outer berms
	# use actual observed contact depth, not a physically excavated groove.
	var edge:=absf(u*2.0-1.0)
	var t:=smoothstep(.34,.66,edge)*(1.0-smoothstep(.71,.99,edge))
	var height:=depth*lerpf(.82,1.08,compact)*t
	return Vector2(height,t)
func _stamp(a:Vector3,b:Vector3,width:float,depth:float,compact:float,kind:String)->void:
	rut_count+=1
	var photo:=photographic_powder and kind=="POWDER"
	if photo:peak_photographic_relief=maxf(peak_photographic_relief,photographic_profile(.84,depth,compact).x)
	if not visuals:return
	var direction:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	if direction.length_squared()<.1:return
	var side:=Vector3(-direction.z,0,direction.x)
	var length:=Vector2(b.x-a.x,b.z-a.z).length()
	var start:=verts.size()
	var samples:=13 if photo else NARROW
	for row in 2:
		var center:Vector3=a-direction*minf(.16,length*.18) if row==0 else b+direction*minf(.16,length*.18)
		for j in samples:
			var u:=float(j)/(samples-1)
			var q:=center+side*(u-.5)*width*1.35
			var edge:=absf(u*2.0-1.0)
			var ridge:=maxf(0.0,1.0-absf(edge-.67)/.34)
			var relief:=photographic_profile(u,depth,compact).x if photo else depth*.82*ridge
			q.y=_height(q.x,q.z)+.012+relief
			verts.append(q)
			var ground_normal:Vector3=terrain.normal_at(q.x,q.z)
			if photo:
				var du:=.002
				var gradient:=(photographic_profile(clampf(u+du,0,1),depth,compact).x-photographic_profile(clampf(u-du,0,1),depth,compact).x)/(2.0*du*width*1.35)
				normals.append((ground_normal-side*gradient).normalized())
			else:normals.append((ground_normal+side*signf(u-.5)*ridge*depth/maxf(.06,width)).normalized())
			uvs.append(Vector2(u,distance_m+float(row)*length))
			cross_uvs.append(Vector2(u,float(row)))
			colors.append(Color(compact,1.0 if kind=="ICE" else 0.0,0.0,1.0))
	for j in samples-1:
		indices.append_array(PackedInt32Array([start+j,start+j+samples,start+j+1,start+j+1,start+j+samples,start+j+samples+1]))
	distance_m+=length
	if current_batch==0:
		var mi:=MeshInstance3D.new()
		mi.material_override=rut_material
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		marks.append(mi)
		var limit:=MAX_STAMPS_WEB if web else MAX_STAMPS_DESKTOP
		if marks.size()>limit/BATCH:marks.pop_front().queue_free()
	current_batch+=1
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_TEX_UV2]=cross_uvs
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	marks.back().mesh=mesh
	if current_batch>=BATCH:
		current_batch=0
		verts.clear();normals.clear();uvs.clear();cross_uvs.clear();colors.clear();indices.clear()
func snapshot()->Dictionary:
	return {"powder_contacts":powder_samples,"ice_contacts":ice_samples,"rut_count":rut_count,"landing_bursts":burst_count,"powder_emitted":emitted_powder,"ice_emitted":emitted_ice,"max_visual_depth_m":peak_depth,"max_visual_shoulder_relief_m":peak_depth*.82,"collision_displacement_m":0.0,"peak_pressure_pa":peak_pressure,"peak_slip_mps":peak_slip,"peak_emission_rate":peak_rate,"max_particles":peak_particles,"batches":marks.size(),"rendered":visuals,"visual_only":true}

func textured_snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"enabled":textured,"backend":"instanced textured fine powder/grains with unchanged source solver observations","visible_powder":atlas_visible_powder,"visible_grains":atlas_visible_grains,"projected_transparent_px2_peak":atlas_peak_px2,"native_soft_depth":textured and not web,"particle_geometry":"quad atlas" if textured else "legacy"}

func photographic_snapshot()->Dictionary:
	return {"enabled":photographic_powder,"peak_berm_m":peak_photographic_relief,"collision_displacement_m":0.0}
