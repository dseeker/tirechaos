class_name ChaosCreator
extends Node3D
## Bounded local terrain and layout editor. No account, external service, or
## online sharing; base64 JSON layout codes can be copied to another player.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const CreatorScenicDressing=preload("res://scripts/creator_scenic_dressing.gd")
const CreatorContactWitness=preload("res://scripts/creator_contact_witness_body.gd")
const CreatorContactFX=preload("res://scripts/creator_accepted_contact_fx.gd")
const KINDS=["Crate","Barrel","Boulder","Launch ramp"]
const MAX_OBJECTS=100
const START_X=-8.0
const X_MIN=-12.0
const X_MAX=54.0
const Z_MIN=-25.0
const Z_MAX=25.0
const GRID=1.5
const ORANGE=Color("#ff9152")
const CYAN=Color("#71d7e8")
const WHITE=Color("#eaf3f8")
var drop:=10.0
var roughness:=1.0
var layout: Array[Dictionary]=[]
var terrain: Node3D
var props: Node3D
var tire: RigidBody3D
var camera: Camera3D
var lens_fx:CinematicLensFX
var optics_light_root:Node3D
var formation:=preload("res://scripts/formation_drone.gd").new()
var drone_enabled:=false
var camera_choice:=0
# Optional Creator-only gameplay launch handoff; stock editor and other
# modes unchanged. Camera presentation never writes tire/prop physics.
var creator_camera_review:=false
var creator_environment_review:=false
var creator_contact_fx_review:=false
var creator_contact_fx_root:Node3D
var creator_fx_pending:Dictionary={}
var creator_fx_seen:Dictionary={}
var creator_contact_fx_records:Array[Dictionary]=[]
var creator_contact_fx_unresolved:Array[Dictionary]=[]
var creator_camera_mount_count:=0
var creator_camera_seeded:=false
var creator_chase_tracking:=false
var creator_chase_subject:=Vector3.ZERO
var creator_camera_seed_distance:=0.0
var skate:=SkateCameraRig.new()
var foley:DescentAudio
const TireSelection=preload("res://scripts/mode_tire_selection.gd")
var choice:=TireSelection.new()
var current_tire:=0
var tire_choice_label:Label
var legacy_picker:OptionButton
var current_kind:=0
var power:=2.0
var heading:=0.0
var running:=false
var launches:=0
var hits:=0
var last_hits:=0
var tick:=0
var low_speed:=0.0
var run_time:=0.0
var scored: Dictionary={}
var trace:=LabTrace.new()
var font: Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var status: Label
var stats: Label
var code_field: LineEdit
var launch_button: Button
var drop_slider: HSlider
var rough_slider: HSlider
var editor_panel:PanelContainer
var editor_scroll:ScrollContainer

func _ready() -> void:
	creator_camera_review=ExperimentalFeatures.runtime_requested(&"creator_camera_handoff")
	creator_environment_review=ExperimentalFeatures.runtime_requested(&"creator_environment_review") and ExperimentalFeatures.unavailable_reason(&"creator_environment_review").is_empty()
	creator_contact_fx_review=CreatorContactFX.enabled()
	trace.start()
	_setup_light()
	terrain=Node3D.new()
	terrain.name="Terrain"
	add_child(terrain)
	props=Node3D.new()
	props.name="Props"
	add_child(props)
	camera=Camera3D.new()
	camera.current=true
	camera.fov=52
	add_child(camera)
	lens_fx=CinematicLensFX.create_for_scene(self)
	optics_light_root=CinematicLensFX.aligned_standalone_light(self)
	foley=DescentAudio.new()
	add_child(foley)
	choice.configure()
	_build_ui()
	_rebuild_terrain()
	_to_editor_camera()
	_update()
	_event("sandbox_ready",{"tires":TireSpec.SPECS.size(),"objects":layout.size()})

func _exit_tree() -> void: trace.close()
func _event(name:String,data:Dictionary={}) -> void: trace.write(name,launches,data)
func height_at(x:float,z:float) -> float:
	var t:=clampf((x-START_X)/(X_MAX-START_X),0.0,1.0)
	var slope:=drop*pow(1.0-t,1.18)
	# Exact collision height subsequently comes from interpolated mesh; the
	# analytical derivative helps set stable visual placement and launch.
	var waves:float=roughness*(sin(x*0.17+z*0.16)*0.43+cos(x*0.31-z*0.14)*0.25)*sin(t*PI)
	return slope+waves

func _setup_light() -> void:
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	var panorama:=PanoramaSkyMaterial.new()
	panorama.panorama=load("res://assets/skies/table_mountain_1_puresky.hdr")
	var sky:=Sky.new()
	sky.sky_material=panorama
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=0.85
	env.ambient_light_energy=0.65
	env.background_energy_multiplier=0.65
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility()
	world.environment=env
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=500.0
	exposure.exposure_sensitivity=100.0
	world.camera_attributes=exposure
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-44,-125,0)
	sun.light_intensity_lux=80000
	sun.light_temperature=5300
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=120.0
	add_child(sun)
	WebProfile.apply_environment(world)
	WebProfile.apply_sun(sun)
	StandaloneLighting.install(self,world,sun,"creator")

func _clear_node(node:Node3D) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _rebuild_terrain() -> void:
	if running: return
	if creator_contact_fx_review:_reset_creator_fx(false)
	if is_instance_valid(tire):
		tire.queue_free()
		tire=null
	_clear_node(terrain)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns:=ceili((X_MAX-X_MIN)/GRID)
	var rows:=ceili((Z_MAX-Z_MIN)/GRID)
	var dx:float=(X_MAX-X_MIN)/float(columns)
	var dz:float=(Z_MAX-Z_MIN)/float(rows)
	for i in columns:
		for j in rows:
			var x:=X_MIN+float(i)*dx
			var z:=Z_MIN+float(j)*dz
			for p in [Vector2(x,z),Vector2(x+dx,z),Vector2(x,z+dz),Vector2(x+dx,z),Vector2(x+dx,z+dz),Vector2(x,z+dz)]:
				st.set_uv(p/3.2)
				st.set_normal(Vector3(height_at(p.x-0.1,p.y)-height_at(p.x+0.1,p.y),0.2,height_at(p.x,p.y-0.1)-height_at(p.x,p.y+0.1)).normalized())
				st.add_vertex(Vector3(p.x,height_at(p.x,p.y),p.y))
	st.generate_tangents()
	var mesh:=st.commit()
	var ground:=MeshInstance3D.new()
	ground.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
	mat.normal_enabled=true
	mat.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg")
	mat.roughness_texture=load("res://assets/terrain/leafy_grass_roughness.jpg")
	mat.roughness=0.9
	ground.material_override=mat
	var editable_bounds:=Rect2(Vector2(X_MIN,Z_MIN),Vector2(X_MAX-X_MIN,Z_MAX-Z_MIN))
	if creator_environment_review:ground.material_override=CreatorScenicDressing.material_for(editable_bounds)
	terrain.add_child(ground)
	var collider:=StaticBody3D.new()
	collider.name="EditableHill"
	collider.collision_layer=1
	var pm:=PhysicsMaterial.new()
	pm.friction=0.8
	pm.bounce=0.07
	collider.physics_material_override=pm
	terrain.add_child(collider)
	var shape:=CollisionShape3D.new()
	shape.shape=mesh.create_trimesh_shape()
	collider.add_child(shape)
	if creator_environment_review:
		CreatorScenicDressing.add_scenery(terrain,editable_bounds,columns,rows,height_at,ground.material_override as ShaderMaterial)
	_rebuild_props()
	_event("terrain_rebuilt",{"drop":drop,"roughness":roughness,"vertices":mesh.get_faces().size()})
	_to_editor_camera()

func _rebuild_props() -> void:
	_clear_node(props)
	for d in layout: _spawn(d)

func add_object(kind:int,x:float,z:float) -> bool:
	if running or kind<0 or kind>=KINDS.size() or layout.size()>=MAX_OBJECTS: return false
	if not is_finite(x) or not is_finite(z) or x<START_X+2 or x>X_MAX-2 or z<Z_MIN+1 or z>Z_MAX-1: return false
	var item:Dictionary={"kind":kind,"x":snappedf(x,0.1),"z":snappedf(z,0.1)}
	layout.append(item)
	_spawn(item)
	_event("placement",item)
	_update()
	return true

func _spawn(d:Dictionary) -> void:
	var kind:int=d.kind
	var rigid:=RigidBody3D.new()
	rigid.name="Prop_%03d"%props.get_child_count()
	rigid.set_meta("prop_kind",kind)
	rigid.mass=[3.0,8.0,50.0,100.0][kind]
	rigid.freeze=kind>=2
	rigid.continuous_cd=true
	rigid.collision_layer=2
	rigid.collision_mask=7
	var pm:=PhysicsMaterial.new()
	pm.friction=0.55
	pm.bounce=0.12
	rigid.physics_material_override=pm
	var shape:=CollisionShape3D.new()
	var mesh:=MeshInstance3D.new()
	var y:=0.5
	if kind==0 or kind==3:
		var b:=BoxShape3D.new()
		b.size=Vector3(0.9,0.9,0.9) if kind==0 else Vector3(3.0,0.23,1.8)
		shape.shape=b
		var m:=BoxMesh.new()
		m.size=b.size
		mesh.mesh=m
		mesh.material_override=LabArena.material(Color("#a97640") if kind==0 else Color("#9c3e21"),0.08,0.66)
		y=0.48 if kind==0 else 0.62
		if kind==3: rigid.rotation.z=0.28
	elif kind==1:
		var c:=CylinderShape3D.new()
		c.radius=0.42
		c.height=1.0
		shape.shape=c
		var m:=CylinderMesh.new()
		m.top_radius=c.radius
		m.bottom_radius=c.radius
		m.height=c.height
		mesh.mesh=m
		mesh.material_override=LabArena.material(Color("#285889"),0.6,0.45)
		y=0.54
	else:
		var s:=SphereShape3D.new()
		s.radius=0.72
		shape.shape=s
		var m:=SphereMesh.new()
		m.radius=s.radius
		m.height=s.radius*2.0
		mesh.mesh=m
		mesh.material_override=LabArena.material(Color("#717872"),0.03,0.88)
		y=0.70
	# Existing licensed crate/barrel/boulder meshes are reused at approximately
	# the same physical size. The ramp is a deliberately simple editor prop.
	var paths=["res://assets/models/crate.glb","res://assets/models/barrel.glb","res://assets/models/boulder.glb"]
	if kind<3:
		var scene: PackedScene=load(paths[kind])
		if scene!=null:
			var visual:Node3D=scene.instantiate()
			visual.position.y=-0.42 if kind!=2 else -0.5
			visual.scale=[Vector3(1.7,1.9,0.82),Vector3(1.38,1.1,1.38),Vector3(1,1,1)][kind]
			rigid.add_child(visual)
			mesh.free()
		else: rigid.add_child(mesh)
	elif creator_environment_review:
		rigid.add_child(CreatorScenicDressing.ramp_visual());mesh.free()
	else: rigid.add_child(mesh)
	rigid.add_child(shape)
	props.add_child(rigid)
	rigid.position=Vector3(d.x,height_at(d.x,d.z)+y,d.z)

func choose_tire(id:String)->bool:
	if running or not choice.choose(id):return false
	if is_instance_valid(legacy_picker):legacy_picker.disabled=not id.is_empty()
	if is_instance_valid(tire_choice_label):tire_choice_label.text=choice.description().replace("SCORED CHALLENGE","SANDBOX / NO CAREER RECORD").replace("TIRE-SPECIFIC LOCAL BEST","SANDBOX / NO CAREER RECORD")
	return true
func selected_spec()->Dictionary:
	return TireSpec.SPECS[current_tire] if choice.selected_id.is_empty() else choice.spec()
func launch() -> bool:
	if running: return false
	if creator_contact_fx_review:_reset_creator_fx(false)
	if is_instance_valid(tire):
		tire.queue_free()
	var spec:Dictionary=selected_spec()
	var actual:=not choice.selected_id.is_empty()
	if actual:power=minf(power,float(spec.max_launch_speed))
	tire=CreatorContactWitness.new() if creator_contact_fx_review else RigidBody3D.new()
	tire.name="SandboxTire"
	tire.mass=spec.mass
	if actual:tire.inertia=choice.inertia()
	tire.continuous_cd=true
	tire.contact_monitor=true
	tire.max_contacts_reported=16
	tire.collision_layer=4
	tire.collision_mask=3
	tire.linear_damp=spec.linear_damp
	tire.angular_damp=spec.angular_damp
	var pm:=PhysicsMaterial.new()
	pm.friction=spec.friction
	pm.bounce=spec.bounce
	tire.physics_material_override=pm
	var collider:=CollisionShape3D.new()
	var c:=CylinderShape3D.new()
	c.radius=spec.radius
	c.height=spec.width
	collider.shape=c
	collider.rotation.x=PI/2
	tire.add_child(collider)
	var visual:=MeshInstance3D.new()
	visual.mesh=choice.mesh() if actual else TireMesh.build_carcass(spec.radius,spec.width,spec.tread)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/rubber.gdshader")
	mat.set_shader_parameter("carcass",true)
	mat.set_shader_parameter("radius",spec.radius)
	mat.set_shader_parameter("width",spec.width)
	mat.set_shader_parameter("tread",spec.tread)
	visual.material_override=choice.material() if actual else mat
	tire.add_child(visual)
	add_child(tire)
	tire.position=Vector3(START_X,height_at(START_X,0)+spec.radius+0.07,0.0)
	tire.rotation.y=-deg_to_rad(heading)
	var dir:=Vector3(cos(deg_to_rad(heading)),0,sin(deg_to_rad(heading)))
	tire.linear_velocity=dir*power
	tire.angular_velocity=Vector3(0,0,-power/spec.radius).rotated(Vector3.UP,-deg_to_rad(heading))
	if creator_contact_fx_review:tire.call("prime_readback",tire.linear_velocity,tire.angular_velocity)
	tire.body_entered.connect(_contact)
	launches+=1
	last_hits=0
	run_time=0
	low_speed=0
	tick=0
	scored.clear()
	running=true
	_event("sandbox_launch",{"type":spec.name,"mass":spec.mass,"power":power,"heading":heading,"position":LabTrace.vec(tire.position)})
	if creator_camera_review:_creator_launch_camera_handoff()
	_update()
	return true

func _contact(body:Node) -> void:
	if running and body.get_parent()==props and not scored.has(body.get_instance_id()):
		scored[body.get_instance_id()]=true
		hits+=1
		last_hits+=1
		foley.impact(tire.position,[0,1,2,1][int(body.get_meta("prop_kind",0))],tire.linear_velocity.length())
		_event("sandbox_contact",{"prop":str(body.name),"speed":tire.linear_velocity.length(),"position":LabTrace.vec(tire.position)})
		if creator_contact_fx_review:_creator_fx_accepted(body)
		_update()

func _reset_creator_fx(keep_evidence:bool)->void:
	if is_instance_valid(creator_contact_fx_root):
		creator_contact_fx_root.visible=false
		creator_contact_fx_root.queue_free()
		creator_contact_fx_root=null
	creator_fx_pending.clear();creator_fx_seen.clear()
	if not keep_evidence:
		creator_contact_fx_records.clear();creator_contact_fx_unresolved.clear()

func _creator_fx_accepted(body:Node)->void:
	# Original _contact already accepted and scored this distinct source prop.
	var kind:=int(body.get_meta("prop_kind",-1))
	if kind<0 or kind>2:return # ramp is the original solid launch surface
	var id:=body.get_instance_id()
	if creator_fx_seen.has(id) or creator_fx_pending.has(id):return
	creator_fx_pending[id]={"frame":Engine.get_physics_frames(),"prop":str(body.name),"kind":kind}

func _drain_creator_fx(finalize:=false)->void:
	if not is_instance_valid(tire) or not tire.has_method("accepted_witness"):return
	var frame:=Engine.get_physics_frames()
	for id in creator_fx_pending.keys():
		var accepted:Dictionary=creator_fx_pending[id]
		var w:Dictionary=tire.call("accepted_witness",id,int(accepted.frame))
		if w.is_empty():
			if finalize or frame-int(accepted.frame)>4:
				var missing:Dictionary={"prop":accepted.prop,"accepted_frame":accepted.frame,"reason":"no matched actual positive solver manifold"}
				creator_contact_fx_unresolved.append(missing);_event("creator_contact_fx_unresolved",missing)
				creator_fx_pending.erase(id)
			continue
		var body:=instance_from_id(int(id)) as RigidBody3D
		if not is_instance_valid(body) or body.get_parent()!=props or not scored.has(id):
			creator_fx_pending.erase(id);continue
		var settings:=get_tree().root.get_node_or_null("PlayerSettings")
		var low_cost:bool=WebProfile.compatibility() or (is_instance_valid(settings) and int(settings.values.get("quality",2))<2)
		var plan:=CreatorContactFX.plan(accepted,w,float(selected_spec().radius),low_cost)
		if plan.is_empty():
			var rejected:Dictionary={"prop":accepted.prop,"accepted_frame":accepted.frame,"reason":"invalid actual source manifold profile"}
			creator_contact_fx_unresolved.append(rejected);_event("creator_contact_fx_unresolved",rejected)
			creator_fx_pending.erase(id);continue
		creator_fx_seen[id]=true;creator_fx_pending.erase(id)
		plan["actual_native_spawn"]=false
		if DisplayServer.get_name()!="headless":
			if not is_instance_valid(creator_contact_fx_root):
				creator_contact_fx_root=Node3D.new();creator_contact_fx_root.name="CreatorAcceptedImpactFX";add_child(creator_contact_fx_root)
			var actual:=ImpactSpectacle.create(creator_contact_fx_root,w.point,w.incoming,int(plan.material_kind),plan)
			plan["actual_native_spawn"]=not actual.is_empty()
			if not actual.is_empty():plan["actual_bound_chip_mesh"]=actual
		creator_contact_fx_records.append(plan);_event("creator_contact_fx",plan)

func _physics_process(delta:float) -> void:
	if not running or not is_instance_valid(tire): return
	if creator_contact_fx_review:_drain_creator_fx()
	tick+=1
	run_time+=delta
	var p:=tire.position
	if tire.linear_velocity.length()<0.3: low_speed+=delta
	else: low_speed=0
	if tick%120==0:
		_event("sandbox_sample",{"position":LabTrace.vec(p),"velocity":LabTrace.vec(tire.linear_velocity)})
		_update()
	if p.x>X_MAX+1 or p.x<X_MIN-2 or p.z>Z_MAX+1 or p.z<Z_MIN-1 or p.y<-4 or low_speed>1.3 or run_time>35:
		stop_run()

func stop_run() -> void:
	if not running: return
	if creator_contact_fx_review:
		_drain_creator_fx(true)
		_reset_creator_fx(true)
	running=false
	tire.freeze=true
	_event("sandbox_result",{"contacts":last_hits,"total_contacts":hits,"time":run_time,"position":LabTrace.vec(tire.position)})
	_to_editor_camera()
	_update()

func _process(delta:float) -> void:
	if running and is_instance_valid(tire):
		foley.update_roll(tire.linear_velocity.length(),true,0,"GRASS",tire.position,tire.position.y-height_at(tire.position.x,tire.position.z)>selected_spec().radius+0.2)
		if camera_choice==0 and not drone_enabled:
			formation.stop()
			if not skate.active:skate.resume(camera)
			camera.fov=SkateCameraRig.VERTICAL_FOV
			skate.step(camera,tire.global_position,tire.linear_velocity,delta/maxf(Engine.time_scale,.01),null,height_at,SkateCameraRig.comfort(camera),float(selected_spec().radius))
		elif drone_enabled:
			skate.reset();camera.fov=52.0
			formation.step(camera,tire.global_position,tire.linear_velocity,float(selected_spec().radius),delta/maxf(Engine.time_scale,.01),height_at)
		else:
			skate.reset();camera.fov=52.0
			formation.stop()
			if creator_camera_review:_creator_chase_follow(delta)
			else:
				camera.position=camera.position.lerp(tire.position+Vector3(-5.3,3.8,5.1),minf(delta*3.0,1.0))
				camera.look_at(tire.position+Vector3(1.5,0,0))
	else: foley.update_roll(0.0,false,0)
	# Editor ray picking must stay geometrically accurate.
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(delta/maxf(Engine.time_scale,.01),("CREATOR_SKATE_CAM" if skate.active else "CREATOR_WIDE") if running else "LAUNCH_WIDE",camera,optics_light_root)
# The editor already cuts from layout view to gameplay on Launch. Seed
# only the selected real non-Skate camera at this single source handoff,
# from the just-created actual tire. Manual C during a run never remounts.
func _creator_launch_camera_handoff()->void:
	creator_camera_seeded=false;creator_chase_tracking=false;creator_camera_seed_distance=0.
	if camera_choice==0 or not is_instance_valid(tire):return
	var p:=tire.global_position
	var radius:float=selected_spec().radius
	var direction:=Vector3(tire.linear_velocity.x,0.,tire.linear_velocity.z)
	if direction.length()<.05:direction=Vector3.RIGHT
	direction=direction.normalized()
	var offset:=Vector3(-5.3,3.8,5.1)
	if camera_choice==1:
		# Initial true drone eye behind/side of actual launch heading. The
		# existing Formation controller owns every following orbit frame.
		var side:=Vector3(-direction.z,0.,direction.x)
		var distance:=maxf(4.8,radius*10.)
		var elevation:=deg_to_rad(28.)
		var azimuth:=deg_to_rad(55.)
		offset=(-direction*cos(azimuth)+side*sin(azimuth))*distance*cos(elevation)+Vector3.UP*distance*sin(elevation)
	var margin:=maxf(.45,radius*.4)
	for turn in [0.,-35.,35.,-70.,70.]:
		var desired:=p+offset.rotated(Vector3.UP,deg_to_rad(float(turn)))
		# Reuse the shipped terrain-aware Formation safe destination and
		# Skate clearance probe (sphere + actual terrain sight ray).
		var eye:=formation._safe_destination(camera,p,desired,height_at,margin)
		if eye.distance_to(p)>maxf(12.,offset.length()+4.) or not skate.visible(camera,null,height_at,p,eye):continue
		camera.global_position=eye
		var focus:=p+Vector3(1.5,0,0) if camera_choice==2 else p
		var aim:=focus-eye
		if aim.length()>.1:camera.look_at(focus,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else direction)
		creator_camera_seeded=true
		creator_camera_mount_count+=1
		creator_camera_seed_distance=eye.distance_to(p)
		creator_chase_subject=p;creator_chase_tracking=camera_choice==2
		return

func _creator_chase_follow(delta:float)->void:
	var p:=tire.global_position
	var dt:=clampf(delta/maxf(Engine.time_scale,.01),0.,.10)
	var movement:=p-creator_chase_subject if creator_chase_tracking else Vector3.ZERO
	if movement.length()>maxf(2.,dt*250.):movement=Vector3.ZERO
	creator_chase_subject=p;creator_chase_tracking=true
	# Actual subject travel feeds the damped following eye (same original
	# Chase offset and focus). No forced locked camera/physics movement.
	var base:=camera.global_position+movement
	var wanted:=p+Vector3(-5.3,3.8,5.1)
	var next:=base.lerp(wanted,minf(dt*3.,1.))
	var margin:=maxf(.45,float(selected_spec().radius)*.4)
	next.y=maxf(next.y,height_at(next.x,next.z)+margin)
	var space:=camera.get_world_3d().direct_space_state
	var travel:=next-camera.global_position
	if travel.length()>.01:
		var sweep:=space.cast_motion(skate.sphere_query(camera,camera.global_position,travel))
		if sweep.size()>=2 and sweep[0]<.999:
			next=camera.global_position+travel*maxf(0.,sweep[0]-.03)
	if skate.visible(camera,null,height_at,p,next):
		camera.global_position=next
	else:
		# Keep continuity rather than a mid-run teleport if an obstacle
		# blocks the eye; original source focus remains under user control.
		var fallback:=camera.global_position.lerp(wanted,minf(dt*3.,1.))
		fallback.y=maxf(fallback.y,height_at(fallback.x,fallback.z)+margin)
		var fallback_path:=fallback-camera.global_position
		var clear_path:=true
		if fallback_path.length()>.01:
			var fallback_sweep:=space.cast_motion(skate.sphere_query(camera,camera.global_position,fallback_path))
			clear_path=fallback_sweep.size()>=2 and fallback_sweep[0]>.98
		if clear_path and skate.visible(camera,null,height_at,p,fallback):camera.global_position=fallback
	var focus:=p+Vector3(1.5,0,0)
	var aim:=focus-camera.global_position
	if aim.length()>.1:camera.look_at(focus,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)

func creator_camera_acquisition_snapshot()->Dictionary:
	return {"enabled":creator_camera_review,"seeded":creator_camera_seeded,"mount_count":creator_camera_mount_count,"seed_distance_m":creator_camera_seed_distance,"chase_tracking":creator_chase_tracking,"camera_choice":camera_choice}

func _to_editor_camera() -> void:
	creator_chase_tracking=false;creator_camera_seeded=false
	skate.reset();formation.stop()
	if not is_instance_valid(camera): return
	camera.fov=52.0
	camera.position=Vector3(4,drop+24,33)
	camera.look_at(Vector3(16,drop*0.3,0))

func encode_layout() -> String:
	return Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":drop,"roughness":roughness,"objects":layout}))

func decode_layout(code:String) -> bool:
	# Codes are entirely inert data, bound length, count, number ranges and
	# supported prop types, with atomic replacement only after validation.
	if running or code.length()>25000 or code.length()<4 or code.length()%4!=0: return false
	var base64_alphabet:="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	var plain:=code.rstrip("=")
	var padding:=code.length()-plain.length()
	if padding>2: return false
	for c in plain:
		if not base64_alphabet.contains(c): return false
	var raw:=Marshalls.base64_to_utf8(code)
	var parser:=JSON.new()
	if parser.parse(raw)!=OK: return false
	var doc:Variant=parser.data
	if not doc is Dictionary or doc.get("version")!=1: return false
	var d:Variant=doc.get("drop")
	var r:Variant=doc.get("roughness")
	var objects:Variant=doc.get("objects")
	if not (d is float or d is int) or not (r is float or r is int) or not objects is Array: return false
	if not is_finite(d) or not is_finite(r) or d<3 or d>22 or r<0 or r>3 or objects.size()>MAX_OBJECTS: return false
	var accepted: Array[Dictionary]=[]
	for item in objects:
		if not item is Dictionary: return false
		var k:Variant=item.get("kind")
		var x:Variant=item.get("x")
		var z:Variant=item.get("z")
		if not (k is int or k is float) or not (x is int or x is float) or not (z is int or z is float): return false
		if not is_finite(k) or not is_finite(x) or not is_finite(z) or k!=floor(k) or k<0 or k>=KINDS.size() or x<START_X+2 or x>X_MAX-2 or z<Z_MIN+1 or z>Z_MAX-1: return false
		accepted.append({"kind":int(k),"x":float(x),"z":float(z)})
	drop=float(d)
	roughness=float(r)
	layout=accepted
	drop_slider.value=drop
	rough_slider.value=roughness
	_rebuild_terrain()
	_event("layout_import",{"objects":layout.size()})
	_update()
	return true

func _unhandled_input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# Escape/F8 are owned exclusively by persistent ModeNavigation.
		if event.keycode==KEY_M: foley.muted=not foley.muted
		if event.keycode==KEY_L:
			if is_instance_valid(lens_fx):lens_fx.toggle_scene()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_C:
			camera_choice=(camera_choice+1)%3
			drone_enabled=camera_choice==1
			skate.reset();formation.stop()
			creator_chase_tracking=false
			_event("camera_manual",{"formation":drone_enabled,"camera_choice":camera_choice})
			_update()
		if event.keycode==KEY_SPACE:
			if running: stop_run()
			else: launch()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not running:
		var ray:=camera.project_ray_origin(event.position)
		var dir:=camera.project_ray_normal(event.position)
		var query:=PhysicsRayQueryParameters3D.create(ray,ray+dir*150.0,1)
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var p:Vector3=hit.position
			add_object(current_kind,p.x,p.z)

func _label(text:String,size:int,color:Color=WHITE) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	return l
func _button(box:Container,text:String,callback:Callable) -> Button:
	var b:=Button.new()
	b.text=text
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",22)
	b.custom_minimum_size.y=34
	b.pressed.connect(callback)
	box.add_child(b)
	return b
func _slider(box:Container,title:String,min_v:float,max_v:float,step_v:float,val:float,cb:Callable) -> HSlider:
	var lbl:=_label(title+"  %.1f"%val,18,CYAN)
	box.add_child(lbl)
	var s:=HSlider.new()
	s.min_value=min_v
	s.max_value=max_v
	s.step=step_v
	s.value=val
	s.value_changed.connect(func(v):lbl.text=title+"  %.1f"%v)
	s.value_changed.connect(cb)
	box.add_child(s)
	return s

func _build_ui() -> void:
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	var root:=Control.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(root)
	var panel:=PanelContainer.new()
	editor_panel=panel;panel.name="CreatorEditorPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.anchor_bottom=1.0
	panel.offset_left=20
	panel.offset_top=20
	panel.offset_right=380
	panel.offset_bottom=-20
	panel.custom_minimum_size.x=310
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#102030e8")
	style.border_color=ORANGE
	style.border_width_top=3
	style.content_margin_left=15
	style.content_margin_right=15
	style.content_margin_top=12
	style.content_margin_bottom=12
	panel.add_theme_stylebox_override("panel",style)
	root.add_child(panel)
	var shell:=VBoxContainer.new()
	shell.add_theme_constant_override("separation",7)
	panel.add_child(shell)
	shell.add_child(_label("CHAOS CREATOR",38))
	shell.add_child(_label("66 x 50 M SANDBOX / SCENIC EDGE" if creator_environment_review else "LOCAL CREATIVE SANDBOX",19,ORANGE))
	status=_label("",21,CYAN);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shell.add_child(status)
	stats=_label("",19,WHITE);stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shell.add_child(stats)
	# The original single minimum-size column grew below the viewport.
	# Keep launch/stop and back in a fixed footer, while all tools can be
	# reached by scrolling or normal keyboard focus at short resolutions.
	editor_scroll=ScrollContainer.new();editor_scroll.name="CreatorEditorScroll"
	editor_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	editor_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	editor_scroll.follow_focus=true
	shell.add_child(editor_scroll)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",7)
	editor_scroll.add_child(column)
	column.add_child(_label("01   SCULPT THE HILL",24,ORANGE))
	drop_slider=_slider(column,"VERTICAL DROP / M",3,22,1,drop,func(_v):pass)
	rough_slider=_slider(column,"AMPLITUDE",0,3,0.2,roughness,func(_v):pass)
	_button(column,"APPLY HILL",func():
		if not running:
			drop=drop_slider.value
			roughness=rough_slider.value
			_rebuild_terrain()
			_update())
	column.add_child(_label("02   PLACE OBJECTS",24,ORANGE))
	var objects:=OptionButton.new()
	for kind in KINDS: objects.add_item(kind)
	objects.item_selected.connect(func(i):current_kind=i)
	column.add_child(objects)
	column.add_child(_label("CLICK THE HILL TO PLACE",18,CYAN))
	var row:=HBoxContainer.new()
	column.add_child(row)
	_button(row,"RESET PROPS",func():if not running: _rebuild_props())
	_button(row,"CLEAR ALL",func():
		if not running:
			layout.clear()
			_rebuild_props()
			_update())
	column.add_child(_label("03   LAUNCH A TIRE",24,ORANGE))
	choice.build_picker(column,choose_tire,Callable(),"Legacy sandbox reference tires").fit_to_longest_item=false
	tire_choice_label=_label("SANDBOX / NO CAREER RECORD",14,ORANGE);tire_choice_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(tire_choice_label)
	legacy_picker=OptionButton.new();legacy_picker.fit_to_longest_item=false
	for spec in TireSpec.SPECS:legacy_picker.add_item(spec.name)
	legacy_picker.item_selected.connect(func(i):if not running and choice.selected_id.is_empty():current_tire=i)
	column.add_child(legacy_picker)
	_slider(column,"POWER / M/S",2,14,0.5,power,func(v):power=v)
	_slider(column,"HEADING / DEG",-180,180,1,heading,func(v):heading=v)
	column.add_child(_label("04   PORTABLE LAYOUT CODE",24,ORANGE))
	code_field=LineEdit.new()
	code_field.placeholder_text="Copy or paste code"
	code_field.custom_minimum_size.y=34
	column.add_child(code_field)
	var row2:=HBoxContainer.new()
	column.add_child(row2)
	_button(row2,"COPY",func():
		code_field.text=encode_layout()
		DisplayServer.clipboard_set(code_field.text))
	_button(row2,"IMPORT",func():
		if not decode_layout(code_field.text): status.text="INVALID LAYOUT CODE")
	var separator:=HSeparator.new();shell.add_child(separator)
	launch_button=_button(shell,"LAUNCH",func():
		if running: stop_run()
		else: launch())
	_button(shell,"BACK TO CAMPAIGN",func():get_node("/root/ModeNavigation").select_mode("res://scenes/descent.tscn"))
func _update() -> void:
	choice.set_editable(not running)
	if is_instance_valid(legacy_picker):legacy_picker.disabled=running or not choice.selected_id.is_empty()
	if not is_instance_valid(status): return
	# In-play camera gets the scene back; only live status, stop and back
	# remain visible. Editing and code import are restored on stopping.
	if is_instance_valid(editor_scroll):editor_scroll.visible=not running
	if is_instance_valid(editor_panel):
		editor_panel.anchor_bottom=0.0 if running else 1.0
		editor_panel.offset_bottom=0.0 if running else -20.0
	status.text=("ROLLING / NO MID-FLIGHT STEER  ·  "+("FORMATION" if drone_enabled else ("SKATE CAM" if camera_choice==0 else "CHASE"))+" [C]") if running else "EDITOR  /  CLICK TO PLACE"
	stats.text="%d OBJECTS  •  %d LAUNCHES  •  %d HITS"%[layout.size(),launches,hits]
	launch_button.text="STOP / RETURN TO EDITOR" if running else "LAUNCH / UNLIMITED"
