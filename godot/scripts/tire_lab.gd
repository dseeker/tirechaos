extends Node3D

const TIRE_LAYER := 4
const SPEED_MIN := 2.0
const SPEED_MAX := 16.0
@export var full_course:=true
var arena: LabArena
var select_course:OptionButton
var section_label:Label
var advanced_toggle:CheckButton
var advanced_panel:VBoxContainer
var path_m:=0.0
var rest_time:=0.0
var section:=0
var run_reason:=""
const REST_SPEED:=.22
const REST_RIM_SPEED:=.30
const REST_SECONDS:=1.15
var camera: LabCamera
var lens_fx:CinematicLensFX
var tire: Node3D
var rubber: ShaderMaterial
var tire_index := 0
var use_soft := false
var speed := 9.0
var aim := 0.0
var stiffness := 0.85
var pressure := 0.30
var compression := 0.10
var quality := true
var slow := false
var active := false
var score := 0
var knocked := 0
var contact_count:=0
var elapsed := 0.0
var max_speed := 0.0
var current_speed := 0.0
var last_center := Vector3.ZERO
var center := Vector3.ZERO
var soft_extent := Vector3.ZERO
var soft_point_count := 0
var debug_mesh: MeshInstance3D
var debug_on := false
var status_label: Label
var metrics_label: Label
var select_tire: OptionButton
var select_mode: OptionButton
var launch_button: Button
var attempt := 0
var trace := LabTrace.new()
var sim_tick := 0
var sliders: Dictionary = {}
var reset_button: Button
var offline_capture := false
var pending_impulse := false
var soft_spawn := Vector3.ZERO
var shot_speed := 0.0
var shot_aim := 0.0
var warmup_ticks := 0
var outcome := "READY"

func _ready() -> void:
	trace.start()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			offline_capture = true
		if arg=="--compact-lab":full_course=false
	_build_arena()
	camera = LabCamera.new()
	add_child(camera)
	camera.current = true
	camera.near = 0.08
	camera.far = 600.0 if full_course else 100.0
	lens_fx=CinematicLensFX.create_for_scene(self)
	_build_hud()
	debug_mesh = MeshInstance3D.new()
	debug_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(debug_mesh)
	reset_trial()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	trace.close()

func reset_trial() -> void:
	if attempt > 0:
		_event("trial_reset",{"previous_outcome":outcome,"score":score,"seconds":elapsed})
	attempt += 1
	sim_tick = 0
	pending_impulse = false
	active = false
	outcome = "READY"
	elapsed = 0.0
	path_m=0.0
	rest_time=0.0
	section=0
	run_reason=""
	score = 0
	knocked = 0
	contact_count=0
	max_speed = 0.0
	current_speed = 0.0
	soft_point_count = 0
	soft_extent = Vector3.ZERO
	if is_instance_valid(tire):
		remove_child(tire)
		tire.queue_free()
	tire = null
	arena.spawn_targets()
	for target in arena.targets:
		target.toppled.connect(_on_toppled.bind(target))
		if target is IndustrialTarget:target.course_contact.connect(_industrial_contact)
		if trace.file != null:
			target.contact_monitor = true
			target.max_contacts_reported = 32
			target.body_entered.connect(_target_contact.bind(target,true))
			target.body_exited.connect(_target_contact.bind(target,false))
	# Preview is a visual only; launch instantiates a fresh physics body.
	var spec: Dictionary = TireSpec.SPECS[tire_index]
	var preview := MeshInstance3D.new()
	preview.mesh = TireMesh.build_carcass(spec.radius,spec.width,spec.tread)
	preview.material_override = _rubber_material(spec,false)
	preview.position = _spawn_position(spec.radius)
	add_child(preview)
	tire = preview
	center = preview.position
	last_center = center
	camera.impact_shot = 0.0
	_event("trial_ready",{"tire":spec.name,"soft":use_soft,"targets":arena.targets.size(),"course":"industrial" if full_course else "compact"})
	_update_hud()

func _build_arena()->void:
	arena=IndustrialCourse.new() if full_course else LabArena.new()
	add_child(arena)
	arena.build()

func _set_course(index:int)->void:
	var desired:=index==0
	if desired==full_course:return
	_event("course_changed",{"course":"industrial" if desired else "compact"})
	if is_instance_valid(tire):remove_child(tire);tire.queue_free();tire=null
	if is_instance_valid(arena):remove_child(arena);arena.queue_free()
	full_course=desired
	_build_arena()
	arena.set_quality(quality)
	camera.far=600.0 if full_course else 100.0
	camera.initialized=false
	select_course.select(index)
	advanced_toggle.set_pressed_no_signal(not full_course)
	advanced_panel.visible=not full_course
	var slider:HSlider=sliders["Aim (degrees)"]
	slider.min_value=-35.0 if full_course else -12.0
	slider.max_value=35.0 if full_course else 12.0
	slider.value=clampf(rad_to_deg(aim),slider.min_value,slider.max_value)
	reset_trial()

func _spawn_position(radius: float) -> Vector3:
	var x := LabArena.SPAWN_X
	return Vector3(x,arena.surface_height(x,0)+radius/maxf(.75,arena.surface_gradient(x,0).y)+0.06,0.0)

func _rubber_material(spec: Dictionary, hybrid: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/rubber.gdshader")
	mat.set_shader_parameter("radius",spec.radius)
	mat.set_shader_parameter("width",spec.width)
	mat.set_shader_parameter("tread",spec.tread)
	mat.set_shader_parameter("hybrid",hybrid)
	mat.set_shader_parameter("carcass",true)
	return mat

func launch() -> void:
	if active or outcome != "READY" or not is_instance_valid(tire):
		reset_trial()
	var spec: Dictionary = TireSpec.SPECS[tire_index]
	remove_child(tire)
	tire.queue_free()
	shot_speed = speed
	shot_aim = aim
	var launch_direction := Vector3(cos(shot_aim),0.0,sin(shot_aim))
	if full_course:launch_direction=launch_direction.slide(arena.surface_gradient(LabArena.SPAWN_X,0)).normalized()
	else:
		launch_direction.y = tan(LabArena.RAMP_ANGLE)*launch_direction.x
		launch_direction = launch_direction.normalized()
	var position_start := _spawn_position(spec.radius)
	var yaw := -aim
	if use_soft:
		var body := SoftBody3D.new()
		body.mesh = TireMesh.build(spec.radius,spec.width,40,12)
		# Soft-body vertices are simulation-owned; avoid the hybrid shader.
		body.material_override = LabArena.material(Color("#30363c"),0.0,0.83)
		body.total_mass = spec.mass
		body.linear_stiffness = stiffness
		body.pressure_coefficient = pressure
		body.damping_coefficient = 0.04
		body.simulation_precision = 8
		body.collision_layer = TIRE_LAYER
		body.collision_mask = 3
		if full_course:body.add_to_group("industrial_lab_tire")
		# Bake launch orientation into mesh vertices via the node transform
		# before entering the physics world.
		body.position = position_start
		body.rotation.y = yaw
		add_child(body)
		tire = body
		pending_impulse = true
		soft_spawn = position_start
		warmup_ticks = 0
	else:
		var body := RigidBody3D.new()
		body.mass = spec.mass
		body.linear_damp = spec.linear_damp
		body.angular_damp = spec.angular_damp
		if full_course:
			# Open concrete course uses explicit rolling resistance rather
			# than stacking the compact cell damping on the engine default.
			body.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
			body.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
			body.linear_damp=spec.linear_damp*.70
			body.angular_damp=spec.angular_damp*.90
		body.continuous_cd = true
		body.can_sleep = true
		if trace.file != null:
			body.contact_monitor = true
			body.max_contacts_reported = 32
			body.body_entered.connect(_contact.bind(true))
			body.body_exited.connect(_contact.bind(false))
		body.collision_layer = TIRE_LAYER
		body.collision_mask = 3
		if full_course:body.add_to_group("industrial_lab_tire")
		var physics_mat := PhysicsMaterial.new()
		physics_mat.friction = spec.friction
		physics_mat.bounce = spec.bounce
		body.physics_material_override = physics_mat
		var visual := MeshInstance3D.new()
		visual.mesh = TireMesh.build_carcass(spec.radius,spec.width,spec.tread)
		rubber = _rubber_material(spec,true)
		visual.material_override = rubber
		body.add_child(visual)
		var collision := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = spec.radius
		cylinder.height = spec.width
		collision.shape = cylinder
		collision.rotation.x = PI/2.0
		body.add_child(collision)
		body.position = position_start
		body.rotation.y = yaw
		add_child(body)
		body.linear_velocity = launch_direction * speed
		body.angular_velocity = body.global_basis.z * (-speed/spec.radius)
		tire = body
	center = position_start
	last_center = center
	active = true
	outcome = "RUNNING"
	_event("launch",{"tire":spec.name,"mass_kg":spec.mass,"soft":use_soft,"speed_mps":shot_speed,"aim_deg":rad_to_deg(shot_aim),"compression":compression,"stiffness":stiffness,"pressure":pressure,"center":LabTrace.vec(center)})
	_update_hud()

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(tire):
		return
	sim_tick += 1
	var spec: Dictionary = TireSpec.SPECS[tire_index]
	if tire is SoftBody3D:
		var soft := tire as SoftBody3D
		soft_point_count = soft.get_point_count()
		if soft_point_count == 0:
			warmup_ticks += 1
			if warmup_ticks >= 120:
				_abort_soft("INITIALIZATION TIMEOUT")
			return
		var sum := Vector3.ZERO
		var bounds := AABB()
		for i in soft_point_count:
			# Godot Jolt returns simulated world positions after initialization.
			var p := soft.get_point_transform(i)
			if not p.is_finite():
				_abort_soft("NON-FINITE VERTEX")
				return
			sum += p
			bounds = AABB(p,Vector3.ZERO) if i == 0 else bounds.expand(p)
		center = sum/float(soft_point_count)
		soft_extent = bounds.size
		if soft_extent.length() > float(spec.radius)*6.0:
			_abort_soft("EXCESSIVE DEFORMATION")
			return
		if pending_impulse:
			warmup_ticks += 1
			if warmup_ticks < 4 or center.distance_to(soft_spawn)>0.65:
				last_center = center
				if warmup_ticks >= 120:
					_abort_soft("INITIALIZATION TIMEOUT")
				return
			# Equal translational + rolling velocity at each point, using a
			# uniform per-vertex mass approximation. Only applied once.
			var direction := Vector3(cos(shot_aim),tan(LabArena.RAMP_ANGLE)*cos(shot_aim),sin(shot_aim)).normalized()
			if full_course:direction=Vector3(cos(shot_aim),0,sin(shot_aim)).slide(arena.surface_gradient(LabArena.SPAWN_X,0)).normalized()
			var axle := Vector3.BACK.rotated(Vector3.UP,-shot_aim)
			var angular: Vector3 = axle * (-shot_speed/float(spec.radius))
			var point_mass: float = spec.mass / float(soft_point_count)
			for i in soft_point_count:
				var offset := soft.get_point_transform(i)-center
				soft.apply_impulse(i,angular.cross(offset)*point_mass)
			soft.apply_central_impulse(direction*shot_speed*float(spec.mass))
			pending_impulse = false
			_event("soft_impulse",{"vertices":soft_point_count,"extent":LabTrace.vec(soft_extent)})
			last_center = center
	else:
		var rigid := tire as RigidBody3D
		center = rigid.global_position
		var normal := arena.surface_gradient(center.x,center.z)
		var distance := (center.y-arena.surface_height(center.x,center.z))*normal.y
		var amount := compression * (1.0-smoothstep(float(spec.radius)*0.98,float(spec.radius)*1.24,distance))
		rubber.set_shader_parameter("contact_normal",normal)
		rubber.set_shader_parameter("compression",amount)
	var segment:=center.distance_to(last_center)
	current_speed = tire.linear_velocity.length() if tire is RigidBody3D else segment/maxf(delta,0.0001)
	if segment<3.0:path_m+=segment
	max_speed = maxf(max_speed,current_speed)
	last_center = center
	elapsed += delta
	if full_course:
		var current_section:=IndustrialCourse.section_at(center.x)
		if current_section!=section:
			section=current_section
			_event("industrial_section",{"section":section,"name":IndustrialCourse.SECTION_NAMES[section],"center":LabTrace.vec(center),"path_m":path_m})
	if trace.file != null and sim_tick % trace.stride == 0:
		var state := {"center":LabTrace.vec(center),"speed":current_speed,"peak_speed":max_speed,"soft_extent":LabTrace.vec(soft_extent),"vertices":soft_point_count,"camera_position":LabTrace.vec(camera.global_position),"camera_view":camera.view,"camera_impact_seconds":camera.impact_shot,"fps":-1 if offline_capture else Engine.get_frames_per_second(),"path_m":path_m,"section":section}
		if tire is RigidBody3D:
			state["linear_velocity"] = LabTrace.vec(tire.linear_velocity)
			state["angular_velocity"] = LabTrace.vec(tire.angular_velocity)
			state["rotation"] = LabTrace.vec(tire.rotation)
		elif trace.vertices:
			var positions: Array = []
			for i in soft_point_count:
				positions.append(LabTrace.vec(tire.get_point_transform(i)))
			state["soft_positions"] = positions
		var target_states: Array = []
		for target in arena.targets:
			target_states.append({"id":str(target.name),"position":LabTrace.vec(target.position),"rotation":LabTrace.vec(target.rotation),"velocity":LabTrace.vec(target.linear_velocity),"counted":target.counted})
		state["targets"] = target_states
		_event("sample",state)
	# A legitimate result is physical rest (linear and rim speed), or a
	# real boundary exit failure. No timer or hidden finish gate.
	if arena.outside(center):
		_finish_trial("out_of_bounds")
		return
	var rim_speed:float=tire.angular_velocity.length()*float(spec.radius) if tire is RigidBody3D else current_speed
	var linear_speed:float=tire.linear_velocity.length() if tire is RigidBody3D else current_speed
	if linear_speed<REST_SPEED and rim_speed<REST_RIM_SPEED and not pending_impulse:rest_time+=delta
	else:rest_time=0.0
	if rest_time>=REST_SECONDS:_finish_trial("physical_rest")

func _finish_trial(reason:String)->void:
	active=false
	run_reason=reason
	outcome="TRIAL COMPLETE" if reason=="physical_rest" else "OUT OF COURSE"
	if tire is RigidBody3D:tire.freeze=true
	_event("trial_complete",{"reason":reason,"center":LabTrace.vec(center),"peak_speed":max_speed,"final_speed":current_speed,"path_m":path_m,"section":section,"rest_seconds":rest_time,"physical_contacts":contact_count})
	_update_hud()

func _industrial_contact(target:IndustrialTarget,actor:Node,direct:bool)->void:
	if active:
		contact_count+=1
		_event("industrial_target_contact",{"id":str(target.name),"kind":target.target_kind,"actor":str(actor.name),"direct":direct,"center":LabTrace.vec(target.global_position)})

func _abort_soft(reason: String) -> void:
	active = false
	pending_impulse = false
	outcome = "SOFT TRIAL ABORTED: "+reason
	_event("soft_abort",{"reason":reason,"center":LabTrace.vec(center),"extent":LabTrace.vec(soft_extent)})
	# Remove unstable physics geometry; the next launch restores a fresh trial.
	if is_instance_valid(tire):
		remove_child(tire)
		tire.queue_free()
		tire = null
	_update_hud()

func _process(delta: float) -> void:
	var velocity:Vector3=tire.linear_velocity if tire is RigidBody3D else Vector3.RIGHT*current_speed
	camera.update_shot(delta/maxf(Engine.time_scale,0.01),center,active,float(TireSpec.SPECS[tire_index].radius),velocity,full_course,arena.surface_height)
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(delta/maxf(Engine.time_scale,.01),("LAB_SKATE_CAM" if camera.skate.active else "LAB_WIDE") if active else "LAUNCH_WIDE",camera,self if full_course else null,null,3 if quality else 0)
	if is_instance_valid(metrics_label):
		metrics_label.text = "%05d  SCORE    %02d / %02d  TARGETS\n%4.1f s   %4.1f km/h   PEAK %4.1f km/h\nTRAVEL %.1f m   %s" % [score,knocked,arena.targets.size(),elapsed,current_speed*3.6,max_speed*3.6,path_m,"OFFLINE CAPTURE" if offline_capture else "%d FPS"%Engine.get_frames_per_second()]
		if full_course:
			metrics_label.text=metrics_label.text.replace("   %d FPS"%Engine.get_frames_per_second(),"")
			metrics_label.text += "\n%02d PHYSICAL CONTACTS"%contact_count
		if use_soft and soft_point_count>0:
			metrics_label.text += "\n%d vertices   extent %.2f × %.2f × %.2f m" % [soft_point_count,soft_extent.x,soft_extent.y,soft_extent.z]
	if is_instance_valid(section_label):
		section_label.text=("%02d / 05   %s"%[section+1,IndustrialCourse.SECTION_NAMES[section]]) if full_course else "COMPACT LESSON · 27 TARGETS"
	if debug_on:
		_update_debug()

func _on_toppled(points: int,target: LabTarget) -> void:
	if not active:
		_event("target_toppled_unscored",{"id":str(target.name),"position":LabTrace.vec(target.global_position)})
		return
	score += points
	knocked += 1
	camera.on_impact()
	_event("target_scored",{"id":str(target.name),"points":points,"position":LabTrace.vec(target.global_position),"tilt_cos":target.global_basis.y.dot(Vector3.UP),"course_kind":target.target_kind if target is IndustrialTarget else "crate"})
	if camera.view!=LabCamera.View.FORMATION:_event("camera_impact",{"seconds":camera.impact_shot})

func _event(event: String,data: Dictionary = {}) -> void:
	if trace.file == null:
		return
	data.merge({"elapsed":elapsed,"score":score,"knocked":knocked,"sim_tick":sim_tick})
	trace.write(event,attempt,data)

func _contact(body: Node,entered: bool) -> void:
	if active and is_instance_valid(body):
		_event("contact_enter" if entered else "contact_exit",{"body":str(body.name),"target":body is LabTarget})

func _target_contact(body: Node,target: LabTarget,entered: bool) -> void:
	if is_instance_valid(body) and is_instance_valid(target):
		_event("target_contact_enter" if entered else "target_contact_exit",{"id":str(target.name),"body":str(body.name)})

func _update_debug() -> void:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#38eeed")
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	var ground := Vector3(center.x,arena.surface_height(center.x,center.z),center.z)
	mesh.surface_add_vertex(center)
	mesh.surface_add_vertex(ground)
	mesh.surface_add_vertex(ground)
	mesh.surface_add_vertex(ground+arena.surface_gradient(center.x,center.z)*0.7)
	var heading := Vector3(cos(aim),0,sin(aim))
	mesh.surface_add_vertex(center)
	mesh.surface_add_vertex(center+heading*1.5)
	if is_instance_valid(tire) and tire is RigidBody3D:
		var spec: Dictionary = TireSpec.SPECS[tire_index]
		for side in [-1,1]:
			for i in 48:
				var a := TAU*float(i)/48.0
				var b := TAU*float(i+1)/48.0
				var z: float = spec.width*side/2.0
				mesh.surface_add_vertex(tire.to_global(Vector3(cos(a)*spec.radius,sin(a)*spec.radius,z)))
				mesh.surface_add_vertex(tire.to_global(Vector3(cos(b)*spec.radius,sin(b)*spec.radius,z)))
	mesh.surface_end()
	debug_mesh.mesh = mesh

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		# Escape/F8 are owned exclusively by persistent ModeNavigation.
		KEY_SPACE: launch()
		KEY_R: reset_trial()
		KEY_C: camera.cycle(); _event("camera_changed",{"view":camera.view}); _update_hud()
		KEY_L:
			if is_instance_valid(lens_fx):lens_fx.toggle_scene()
		KEY_T: _set_soft(not use_soft)
		KEY_Q: _set_quality(not quality)
		KEY_D: _set_debug(not debug_on)
		KEY_P: _set_slow(not slow)
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: _set_tire(event.keycode-KEY_1)
		KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			_event("window_mode",{"mode":DisplayServer.window_get_mode()})
		_: return
	_event("key_action",{"key":OS.get_keycode_string(event.keycode)})
	get_viewport().set_input_as_handled()

func _set_tire(index: int) -> void:
	_event("setting_changed",{"setting":"tire","value":index})
	tire_index = index
	select_tire.select(index)
	reset_trial()

func _set_soft(value: bool) -> void:
	_event("setting_changed",{"setting":"soft","value":value})
	use_soft = value
	select_mode.select(int(value))
	reset_trial()

func _set_quality(value: bool) -> void:
	_event("setting_changed",{"setting":"quality","value":value})
	quality = value
	arena.set_quality(value)
	_update_hud()

func _set_debug(value: bool) -> void:
	_event("setting_changed",{"setting":"debug","value":value})
	debug_on = value
	debug_mesh.visible = value
	_update_hud()

func _set_slow(value: bool) -> void:
	_event("setting_changed",{"setting":"slow","value":value})
	slow = value
	Engine.time_scale = 0.30 if value else 1.0
	_update_hud()

func _update_hud() -> void:
	if not is_instance_valid(status_label):
		return
	var views := ["DIRECTOR","CHASE","OVERHEAD","FORMATION DRONE","SKATE CAM"]
	status_label.text = "%s  /  %s  /  %s%s  /  %s" % ["SOFT BODY (EXPERIMENTAL)" if use_soft else "HYBRID CONTACT PATCH","ULTRA" if quality else "LOW",("SKATE CAM" if camera.skate.active else views[camera.view]),"  /  SLOW MOTION" if slow else "",outcome]
	launch_button.text = TouchCopyReview.label("RELAUNCH [SPACE]","RELAUNCH") if active else TouchCopyReview.label("LAUNCH [SPACE]","LAUNCH")

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left",24)
	top.add_theme_constant_override("margin_right",24)
	top.add_theme_constant_override("margin_top",20)
	canvas.add_child(top)
	var header := VBoxContainer.new()
	top.add_child(header)
	var title := Label.new()
	title.text = "TIRE CHAOS  /  INDUSTRIAL TRAINING"
	title.add_theme_font_size_override("font_size",32)
	title.add_theme_constant_override("outline_size",5)
	title.add_theme_color_override("font_color",Color("#f5b765"))
	header.add_child(title)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size",17)
	status_label.add_theme_constant_override("outline_size",5)
	header.add_child(status_label)
	section_label=Label.new()
	section_label.add_theme_font_size_override("font_size",20)
	section_label.add_theme_color_override("font_color",Color("#f5b765"))
	section_label.add_theme_constant_override("outline_size",4)
	header.add_child(section_label)
	metrics_label = Label.new()
	metrics_label.add_theme_font_size_override("font_size",22)
	metrics_label.add_theme_constant_override("outline_size",5)
	metrics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	metrics_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	metrics_label.offset_right = -24
	metrics_label.offset_left = -650
	metrics_label.offset_top = 20
	canvas.add_child(metrics_label)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 24
	panel.offset_right = 370
	panel.offset_top = -24
	panel.offset_bottom = -24
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035,0.048,0.061,0.93)
	style.border_color = Color("#485862")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel",style)
	canvas.add_child(panel)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation",7)
	panel.add_child(controls)
	var heading := Label.new()
	heading.text = "LAB REFERENCE TIRES · TECHNICAL TEST"
	heading.add_theme_color_override("font_color",Color("#f5b765"))
	controls.add_child(heading)
	select_course=OptionButton.new()
	select_course.add_item("Industrial descent · 340 m")
	select_course.add_item("Compact practice · 27 targets")
	select_course.select(0 if full_course else 1)
	select_course.item_selected.connect(_set_course)
	select_course.focus_mode=Control.FOCUS_NONE
	controls.add_child(select_course)
	select_tire = OptionButton.new()
	for spec in TireSpec.SPECS.slice(0,5):
		select_tire.add_item("%s · %.0f kg" % [spec.name,spec.mass])
	select_tire.item_selected.connect(_set_tire)
	select_tire.focus_mode = Control.FOCUS_NONE
	controls.add_child(select_tire)
	select_mode = OptionButton.new()
	select_mode.add_item("Hybrid tire (rigid + deformation)")
	select_mode.add_item("True soft body (experimental)")
	select_mode.item_selected.connect(func(i: int): _set_soft(i==1))
	select_mode.focus_mode = Control.FOCUS_NONE
	controls.add_child(select_mode)
	_slider(controls,"Launch speed (m/s)",SPEED_MIN,SPEED_MAX,0.5,speed,func(v: float): speed=v)
	_slider(controls,"Aim (degrees)",-35.0 if full_course else -12.0,35.0 if full_course else 12.0,1.0,0.0,func(v: float): aim=deg_to_rad(v))
	advanced_toggle=CheckButton.new()
	advanced_toggle.text="Advanced tire physics"
	advanced_toggle.focus_mode=Control.FOCUS_NONE
	advanced_toggle.set_pressed_no_signal(not full_course)
	controls.add_child(advanced_toggle)
	advanced_panel=VBoxContainer.new()
	controls.add_child(advanced_panel)
	advanced_panel.visible=not full_course
	advanced_toggle.toggled.connect(func(value:bool):advanced_panel.visible=value)
	_slider(advanced_panel,"Hybrid compression",0.0,0.20,0.01,compression,func(v: float): compression=v)
	_slider(advanced_panel,"Soft stiffness",0.2,1.0,0.05,stiffness,func(v: float): stiffness=v)
	_slider(advanced_panel,"Soft pressure (trial coefficient)",0.0,1.5,0.05,pressure,func(v: float): pressure=v)
	launch_button = Button.new()
	launch_button.focus_mode = Control.FOCUS_NONE
	launch_button.custom_minimum_size.y = 42
	launch_button.pressed.connect(func(): _event("button",{"action":"launch"}); launch())
	controls.add_child(launch_button)
	var reset := Button.new()
	reset_button = reset
	reset.text = TouchCopyReview.label("RESET TEST [R]","RESET TEST")
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func(): _event("button",{"action":"reset"}); reset_trial())
	controls.add_child(reset)
	var hints := Label.new()
	hints.text = TouchCopyReview.label("Release, then let gravity roll the tire.\nEsc Pause · F8 Main Menu · C Camera\nT Soft experiment · P Slow-mo · Q Quality · D Debug","Release, then let gravity roll the tire.\nTap Launch or Reset Test.\nTouch Actions: Camera · Slow motion · Tire deformation")
	hints.add_theme_font_size_override("font_size",14)
	hints.add_theme_color_override("font_color",Color("#a8b8c5"))
	controls.add_child(hints)

func _slider(parent: VBoxContainer,title: String,min_value: float,max_value: float,step: float,value: float,callback: Callable) -> void:
	var label := Label.new()
	label.text = "%s   %.2f" % [title,value]
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	sliders[title] = slider
	slider.value_changed.connect(func(v: float): label.text="%s   %.2f" % [title,v]; callback.call(v); _event("slider_changed",{"control":title,"value":v}))
	parent.add_child(slider)

func touch_review_actions()->Dictionary:
	return {"camera":"CHANGE CAMERA","retry":"RESET TRIAL","launch":"LAUNCH","slow":"TOGGLE SLOW MOTION","soft":"TOGGLE TIRE DEFORMATION"}

func touch_review_action(action:String)->void:
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not touch_review_actions().has(action):return
	match action:
		"camera":camera.cycle();_event("camera_changed",{"view":camera.view});_update_hud()
		"retry":reset_trial()
		"launch":launch()
		"slow":_set_slow(not slow)
		"soft":_set_soft(not use_soft)
