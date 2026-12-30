class_name IrishSligoNativeFree
extends Node3D
## Independent recordless, native-only geographic review.
## No normal career/Irish World, target score, save or Web substitution.
const SCENE="res://scenes/irish_sligo_native_free.tscn"
var grid:=IrishSligoNativeGrid.new()
var stream:IrishSligoNativeStream
var ground_art:=IrishSligoNativeMaterial.new()
var career:=CareerRuntime.new()
var tire:TireDeformableBody
var visual:MeshInstance3D
var rubber:ShaderMaterial
var collider:CollisionShape3D
var camera:Camera3D
var skate:=SkateCameraRig.new()
var formation:=FormationDrone.new()
var finish:=TireFinish.new()
var rest:=RunRestDetector.new()
var state:="LOADING"
var origin:=Vector2(-12.0,0.0)
var aim:=deg_to_rad(15.0)
var speed:=2.0
var spec:Dictionary={}
var mode:=0
var camera_button:Button
var start_button:Button
var reset_button:Button
var selector:OptionButton
var aim_slider:HSlider
var power_slider:HSlider
var power_caption:Label
var status:Label
var place_x:SpinBox
var place_z:SpinBox
var place_button:Button
var last_position:=Vector3.ZERO
var path_m:=0.0
var peak_speed:=0.0
var solver_ticks:=0
var contacts_seen:=0
var rest_seconds:=0.0
var retry_remaining:=0.0
var reason:=""
var launch_count:=0
var launch_witness:Dictionary={}
var last_stream_key:=Vector2i(-1,-1)
var stream_update:=0.0

func _ready()->void:
	_build_ui()
	if not IrishSligoNativeGrid.requested():
		_fault("Native recordless Sligo review not enabled.");return
	career.setup_exploration()
	if not career.read_only or not career.exploring():
		_fault("Recordless authority not available.");return
	call_deferred("_load_measured_world")

func _load_measured_world()->void:
	if not grid.configure(career.read_only and career.exploring()):
		_fault(grid.fault);return
	var mat:ShaderMaterial
	if DisplayServer.get_name()=="headless":
		if ground_art.build_class_atlas(grid)==null:
			_fault(ground_art.fault);return
	else:
		mat=ground_art.material(grid)
		if mat==null:_fault(ground_art.fault);return
	stream=IrishSligoNativeStream.new();add_child(stream)
	if not stream.configure(grid,mat,true):
		_fault(stream.fault);return
	var bounds:=grid.bounds()
	place_x.min_value=bounds.position.x+20.0;place_x.max_value=bounds.end.x-20.0
	place_z.min_value=bounds.position.y+20.0;place_z.max_value=bounds.end.y-20.0
	place_x.set_value_no_signal(origin.x);place_z.set_value_no_signal(origin.y)
	_build_environment()
	prepare()

func _build_environment()->void:
	var env:=Environment.new();env.background_mode=Environment.BG_SKY
	var sky:=Sky.new();var sky_material:=ProceduralSkyMaterial.new()
	sky_material.sky_top_color=Color("#587caa");sky_material.sky_horizon_color=Color("#becad2")
	sky_material.ground_bottom_color=Color("#50574b");sky_material.ground_horizon_color=Color("#c1c9bc")
	sky.sky_material=sky_material;env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	var world_env:=WorldEnvironment.new();world_env.environment=env;add_child(world_env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-39,-28,0);sun.light_energy=1.35;sun.shadow_enabled=true;add_child(sun)
	camera=Camera3D.new();camera.near=.04;camera.far=7500.0;add_child(camera);camera.make_current()

func _fault(message:String)->void:
	state="FAULT";reason=message
	if is_instance_valid(tire):tire.freeze=true
	_refresh()

func _seat(specification:Dictionary,angle:float)->float:
	var r:=float(specification.radius);var width:=float(specification.width)
	var flat:=grid.height_at(origin.x,origin.y)+r
	var needed:=flat
	var forward:=Vector2(cos(angle),sin(angle))
	var axis:=Vector2(-sin(angle),cos(angle))
	# Existing CareerLaunchProfile footprint equation, with actual Sligo
	# height provider rather than the MountainWorld-specific typed API.
	for i in 13:
		var theta:=lerpf(-PI*.5,PI*.5,float(i)/12.0)
		var lower:float=r*cos(theta)
		for j in [-.5,-.25,0.,.25,.5]:
			var p:=origin+forward*r*sin(theta)+axis*width*float(j)
			var y:=grid.height_at(p.x,p.y)
			if not is_finite(y):return NAN
			needed=maxf(needed,y+lower)
	return flat+.12+maxf(0.0,needed-flat-.018)

func _terrain_normal(x:float,z:float)->Vector3:
	var q:=grid.cell_at(x,z)
	if q.x<0:return Vector3.ZERO
	var a:=grid.position_at_post(q.x,q.y);var b:=grid.position_at_post(q.x+1,q.y)
	var c:=grid.position_at_post(q.x,q.y+1);var d:=grid.position_at_post(q.x+1,q.y+1)
	var u:float=(x-a.x)/(b.x-a.x);var v:float=(z-a.z)/(c.z-a.z)
	return (c-a).cross(b-a).normalized() if u+v<=1.0 else (b-d).cross(c-d).normalized()

func prepare()->void:
	if not is_instance_valid(stream) or not stream.stream_ready:return
	if not stream.sync_subject(Vector3(origin.x,grid.height_at(origin.x,origin.y),origin.y),Vector3.ZERO):
		_fault(stream.fault);return
	if is_instance_valid(tire):remove_child(tire);tire.queue_free()
	spec=career.spec()
	if spec.is_empty():_fault("Tire unavailable");return
	var y:=_seat(spec,aim)
	if not is_finite(y):_fault("Measured launch footprint unavailable");return
	tire=TireDeformableBody.new();tire.name="RollingTire"
	tire.deformation.configure(spec,selector.selected)
	tire.freeze=true;tire.mass=float(spec.mass);tire.inertia=career.fitted_inertia(spec)
	tire.linear_damp=float(spec.linear_damp);tire.angular_damp=float(spec.angular_damp)
	tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=24
	tire.collision_layer=4;tire.collision_mask=1|2|8
	var pm:=PhysicsMaterial.new();pm.friction=float(spec.friction);pm.bounce=float(spec.bounce);tire.physics_material_override=pm
	collider=CollisionShape3D.new();var cylinder:=CylinderShape3D.new()
	cylinder.radius=float(spec.radius);cylinder.height=float(spec.width)
	collider.shape=cylinder;collider.rotation.x=PI/2.0;tire.add_child(collider)
	visual=MeshInstance3D.new();visual.mesh=CareerTireArt.build(spec,640)
	rubber=CareerRuntime.livery_material(spec,0);finish.configure(rubber,spec);visual.material_override=rubber
	visual.extra_cull_margin=float(spec.radius)*.4;tire.add_child(visual)
	tire.position=Vector3(origin.x,y,origin.y);tire.rotation.y=-aim
	add_child(tire)
	if not career.install_ready_fitting(tire,visual,spec,"GRASS"):_fault("Stock tire loadout unavailable");return
	var bracket:=CareerLaunchProfile.speed_range(spec)
	power_slider.min_value=bracket.x;power_slider.max_value=bracket.y
	speed=clampf(speed,bracket.x,bracket.y);power_slider.set_value_no_signal(speed)
	rest.reset();rest_seconds=0.0;solver_ticks=0;contacts_seen=0;path_m=0.0;peak_speed=0.0
	last_position=tire.global_position;last_stream_key=grid.key_at(origin.x,origin.y);stream_update=0.0
	skate.reset();formation.stop();camera.near=clampf(float(spec.radius)*.13,.027,.12)
	state="READY";reason="";retry_remaining=0.0;_refresh()

func _seat_ready()->void:
	if state!="READY" or not is_instance_valid(tire):return
	var y:=_seat(spec,aim)
	if not is_finite(y):_fault("Measured launch footprint unavailable");return
	tire.position=Vector3(origin.x,y,origin.y);tire.rotation.y=-aim
	skate.reset();formation.stop();_refresh()

func _safe_release()->bool:
	var shape_query:=PhysicsShapeQueryParameters3D.new()
	shape_query.shape=collider.shape;shape_query.transform=collider.global_transform
	shape_query.collision_mask=1;shape_query.exclude=[tire.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(shape_query,1).is_empty()

func launch()->void:
	if state!="READY" or not is_instance_valid(tire) or not tire.freeze:return
	if not grid.contains_world(origin.x,origin.y) or not _safe_release():
		reason="Actual measured ground overlaps tire. Choose another position/aim.";_refresh();return
	var n:=_terrain_normal(origin.x,origin.y)
	if n.length_squared()<.9:return
	var direction:=Vector3(cos(aim),0,sin(aim)).slide(n).normalized()
	var bracket:=CareerLaunchProfile.speed_range(spec)
	speed=clampf(speed,bracket.x,bracket.y)
	# Exact stock release semantics: the one player-commanded initial
	# velocity/spin. No acceleration, steering or later scripted motion.
	tire.freeze=false;tire.linear_velocity=direction*speed
	tire.angular_velocity=tire.global_basis.z*(-CareerLaunchProfile.launch_spin(speed,float(spec.radius)))
	state="RUNNING";launch_count+=1;reason=""
	launch_witness={"position":LabTrace.vec(tire.global_position),"velocity":LabTrace.vec(tire.linear_velocity),"angular_velocity":LabTrace.vec(tire.angular_velocity),"mass":tire.mass,"id":career.selected_id,"power":speed,"aim":aim,"recordless":career.read_only and career.exploring(),"orientation":LabTrace.vec(tire.global_basis.z)}
	_refresh()

func _finish_run(label:String)->void:
	state="TERMINAL";reason=label
	tire.freeze=true;retry_remaining=3.0
	_refresh()

func _physics_process(dt:float)->void:
	if not is_instance_valid(tire) or not is_instance_valid(camera):return
	var p:=tire.global_position
	if state=="RUNNING":
		solver_ticks+=1
		if not p.is_finite() or not grid.contains_world(p.x,p.z):
			_finish_run("Measured survey boundary reached");return
		var v:=tire.linear_velocity;path_m+=last_position.distance_to(p);last_position=p
		peak_speed=maxf(peak_speed,v.length())
		if tire.get_contact_count()>0:contacts_seen+=1
		stream_update+=dt
		var k:=grid.key_at(p.x,p.z)
		if k!=last_stream_key or stream_update>=.25:
			if not stream.sync_subject(p,v):_fault(stream.fault);return
			last_stream_key=k;stream_update=0.0
		tire.deformation.apply(rubber)
		# Visual-only soil transfer follows measured manifold support.
		var cls:=grid.class_at(p.x,p.z)
		var kind:="DIRT" if cls in [2,3,4,8,9,15,20,21,22] else "GRASS"
		finish.step_contact(tire,tire.get_contact_count()>0,kind,_terrain_normal(p.x,p.z),dt)
		if rest.observe(tire,float(spec.radius),dt):
			rest_seconds=rest.duration;_finish_run("Physical rest confirmed")
		elif solver_ticks%12==0:_refresh()
	elif state=="TERMINAL":
		retry_remaining-=dt
		if retry_remaining<=0.0:prepare()
		elif solver_ticks%12==0:_refresh()
	if not grid.loaded or state=="FAULT":return
	# Do not query or fabricate camera terrain outside the surveyed rectangle.
	# Hold the last in-bounds eye near map limits.
	var safe:=grid.bounds().grow(-45.0)
	if not safe.has_point(Vector2(p.x,p.z)):return
	if mode==0:
		skate.step(camera,p,tire.linear_velocity,dt,null,grid.height_at,SkateCameraRig.comfort(camera),float(spec.radius))
	else:
		formation.step(camera,p,tire.linear_velocity,float(spec.radius),dt,grid.height_at)

func _cycle_camera()->void:
	mode=(mode+1)%2
	skate.reset();formation.stop();_refresh()
func _choose_tire(index:int)->void:
	if state=="READY" and career.select(index):prepare()
func _choose_place()->void:
	if state!="READY":return
	var proposed:=Vector2(place_x.value,place_z.value)
	if grid.bounds().grow(-20.0).has_point(proposed):
		origin=proposed;prepare()
func _aim_changed(value:float)->void:
	if state=="READY":aim=deg_to_rad(value);_seat_ready()
func _power_changed(value:float)->void:
	if state=="READY":speed=value;_refresh()
func _unhandled_input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_C:
		_cycle_camera();get_viewport().set_input_as_handled()
	elif event.keycode==KEY_SPACE and state=="READY":
		launch();get_viewport().set_input_as_handled()

func _build_ui()->void:
	var layer:=CanvasLayer.new();add_child(layer)
	var panel:=PanelContainer.new();panel.position=Vector2(12,12);layer.add_child(panel)
	var col:=VBoxContainer.new();panel.add_child(col)
	var title:=Label.new();title.text="SLIGO / MEASURED TERRAIN REVIEW";title.add_theme_font_size_override("font_size",24);col.add_child(title)
	var desc:=Label.new();desc.text="Native 1m GSI survey • recordless • no targets or structures yet";col.add_child(desc)
	selector=OptionButton.new();selector.name="SligoTire"
	for item in CareerProgress.TIRE_IDS:
		selector.add_item(str(CareerTireArt.lookup(item).name))
	selector.custom_minimum_size.y=44;selector.item_selected.connect(_choose_tire);col.add_child(selector)
	var location:=HBoxContainer.new();col.add_child(location)
	place_x=SpinBox.new();place_x.step=1.0;place_x.prefix="X ";place_x.custom_minimum_size.x=125;location.add_child(place_x)
	place_z=SpinBox.new();place_z.step=1.0;place_z.prefix="Z ";place_z.custom_minimum_size.x=125;location.add_child(place_z)
	place_button=Button.new();place_button.name="SligoPlace";place_button.text="POSITION";place_button.pressed.connect(_choose_place);location.add_child(place_button)
	var aim_label:=Label.new();aim_label.text="360° launch heading";col.add_child(aim_label)
	aim_slider=HSlider.new();aim_slider.name="SligoAim";aim_slider.min_value=-180;aim_slider.max_value=180;aim_slider.step=1;aim_slider.value=15;aim_slider.custom_minimum_size=Vector2(340,44);aim_slider.value_changed.connect(_aim_changed);col.add_child(aim_slider)
	power_caption=Label.new();col.add_child(power_caption)
	power_slider=HSlider.new();power_slider.name="SligoPower";power_slider.custom_minimum_size=Vector2(340,44);power_slider.step=.1;power_slider.value_changed.connect(_power_changed);col.add_child(power_slider)
	var row:=HBoxContainer.new();col.add_child(row)
	start_button=Button.new();start_button.name="SligoLaunch";start_button.text="LAUNCH [SPACE]";start_button.custom_minimum_size.y=44;start_button.pressed.connect(launch);row.add_child(start_button)
	camera_button=Button.new();camera_button.name="SligoCamera";camera_button.custom_minimum_size.y=44;camera_button.pressed.connect(_cycle_camera);row.add_child(camera_button)
	reset_button=Button.new();reset_button.name="SligoReset";reset_button.text="RESET";reset_button.custom_minimum_size.y=44;reset_button.pressed.connect(prepare);row.add_child(reset_button)
	status=Label.new();status.name="SligoStatus";col.add_child(status)
	var attribution:=Label.new();attribution.text="GSI public sector data; Tailte Éireann & EPA • CC BY 4.0";col.add_child(attribution)
	_refresh()

func _refresh()->void:
	if not is_instance_valid(status):return
	var is_ready:=state=="READY"
	selector.disabled=not is_ready;place_button.disabled=not is_ready;place_x.editable=is_ready;place_z.editable=is_ready
	aim_slider.editable=is_ready;power_slider.editable=is_ready;start_button.disabled=not is_ready
	reset_button.disabled=not is_instance_valid(stream) or state=="FAULT" or state=="LOADING"
	power_caption.text="Launch power %.1f m/s | heading %.0f°"%[speed,rad_to_deg(aim)]
	camera_button.text=("SKATE" if mode==0 else "FORMATION")+" [C]"
	var surface:="—"
	if grid.loaded and is_instance_valid(tire):
		var id:=grid.class_at(tire.position.x,tire.position.z)
		if id>0:surface=IrishSligoNativeMaterial.CLASS_NAMES[id]
	status.text="%s  %s\n%.1f m path • %.1f km/h peak • %s"%[state,reason,path_m,peak_speed*3.6,surface]
