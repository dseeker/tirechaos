class_name TireTrials
extends Node3D
## Physically simulated mini-games: bowling and local hot-seat curling.
## No path-follow or scripted target hits. Aim and power affect initial impulse only.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const BowlingOptics=preload("res://scripts/bowling_cinema_optics.gd")
enum Mode { BOWLING, CURLING }
enum State { AIM, ROLLING, RESULT, COMPLETE }
@export var mode: Mode=Mode.BOWLING
const START_X=-12.0
const TARGET_X=8.0
const RINGS=[0.43,0.95,1.65,2.4]
const RING_POINTS=[100,50,20,10]
const ROUND_LIMIT=5
const STONES_PER_SIDE=5
const TRACK_LIMIT=3.0
const TIRE_RADIUS=0.4
const TIRE_WIDTH=0.25
const ORANGE=Color("#ff9152")
const CYAN=Color("#70ddf2")
const CREAM=Color("#eaf3f8")
const NIGHT=Color("#102030")
const TireSelection=preload("res://scripts/mode_tire_selection.gd")
var choice:=TireSelection.new()
var tire_choice_label:Label
var timing_hud:Control
var dock_panel:PanelContainer
var dock_tire_row:HBoxContainer
var dock_summary:VBoxContainer
var state: State=State.AIM
var round_index:=0
var roll_index:=0
var player:=0
var shot:=0
var bowling_score:=0
var down_this_round:=0
var pins: Array[RigidBody3D]=[]
var pin_sites: Array[Vector3]=[]
var pin_scored: Dictionary={}
var stones: Array[RigidBody3D]=[]
var owners: Dictionary={}
var curling_score: Array[int]=[0,0]
var active_tire: RigidBody3D
var ghost: MeshInstance3D
var aim_line: MeshInstance3D
var entities: Node3D
var camera: Camera3D
var lens_fx:CinematicLensFX
var bowling_optics:=BowlingOptics.new()
var trial_exposure:CameraAttributesPhysical
var formation:=preload("res://scripts/formation_drone.gd").new()
var drone_enabled:=false
var camera_choice:=0
var skate:=SkateCameraRig.new()
var camera_focus:=Vector3.ZERO
var camera_pos:=Vector3.ZERO
var foley: DescentAudio
var trace:=LabTrace.new()
var clock:=0.0
var shot_clock:=0.0
var calm_clock:=0.0
var elapsed_ticks:=0
var aim:=0.0
var power:=3.0
var offset:=0.0
var top_speed:=0.0
var effect_cd:=0.0
var last_result: Dictionary={}
var power_slider: HSlider
var angle_slider: HSlider
var offset_slider: HSlider
var shot_button: Button
var status_label: Label
var score_label: Label
var round_label: Label
var hint_label: Label
var side_label: Label
var display_font: Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var rubber: ShaderMaterial
var pin_mesh: ArrayMesh
var pin_shape: Shape3D
var _last_preview:=Vector2(INF,INF)

func _ready() -> void:
	trace.start()
	choice.configure()
	_build_arena()
	bowling_optics.configure(camera,trial_exposure,mode==Mode.BOWLING and ExperimentalFeatures.runtime_requested(BowlingOptics.FEATURE))
	lens_fx=CinematicLensFX.create_for_scene(self)
	_build_ui()
	_reset()
	set_physics_process(true)

func _exit_tree() -> void:
	trace.close()

func _event(name: String, data: Dictionary={}) -> void:
	trace.write(name,shot,data)

func _reset() -> void:
	for body in entities.get_children(): body.queue_free()
	pins.clear()
	pin_sites.clear()
	pin_scored.clear()
	stones.clear()
	owners.clear()
	curling_score=[0,0]
	active_tire=null
	round_index=0
	roll_index=0
	shot=0
	player=0
	bowling_score=0
	down_this_round=0
	last_result={}
	choice.reset_run()
	power=float(power_slider.min_value)
	if not choice.selected_id.is_empty():power=minf(power,float(choice.spec().max_launch_speed))
	aim=0
	offset=0
	power_slider.value=power
	angle_slider.value=0.0
	offset_slider.value=0.0
	if mode==Mode.BOWLING: _rack()
	_event("trial_mode",{"mode":"bowling" if mode==Mode.BOWLING else "curling","physics_hz":Engine.physics_ticks_per_second})
	_aim_ready()

func _aim_ready() -> void:
	state=State.AIM
	power=power_slider.min_value;aim=0.;offset=0.
	power_slider.value=power;angle_slider.value=0.;offset_slider.value=0.
	shot_clock=0.0
	calm_clock=0.0
	top_speed=0.0
	active_tire=null
	ghost.visible=true
	aim_line.visible=true
	_last_preview=Vector2(INF,INF)
	_update_aim()
	_refresh_ui()
	camera_pos=Vector3(START_X-5.0,2.85,4.0)
	camera_focus=Vector3(-3.0,0.5,0.0)

func launch() -> bool:
	if state!=State.AIM: return false
	choice.mark_launch()
	shot+=1
	shot_clock=0.0
	calm_clock=0.0
	state=State.ROLLING
	top_speed=0.0
	ghost.visible=false
	aim_line.visible=false
	active_tire=_create_tire()
	var heading:=Vector3(cos(deg_to_rad(aim)),0,sin(deg_to_rad(aim)))
	var initial_position:=Vector3(START_X,(selected_radius()+0.04) if mode==Mode.BOWLING else (selected_width()*0.5+0.035),offset)
	entities.add_child(active_tire)
	active_tire.global_position=initial_position
	active_tire.rotation.y=-deg_to_rad(aim)
	active_tire.linear_velocity=heading*power
	if mode==Mode.BOWLING:
		# Axle points along +Z in the launch frame; positive X rolling is -Z spin.
		active_tire.angular_velocity=Vector3(0,0,-power/selected_radius()).rotated(Vector3.UP,-deg_to_rad(aim))
		for i in pins.size():
			var p:=pins[i]
			if is_instance_valid(p) and not pin_scored.has(p.get_instance_id()):
				# Measure displacement relative to the actual position at release.
				pin_sites[i]=p.position
				p.freeze=false
	else:
		active_tire.angular_velocity=Vector3(0,power*0.17,0)
		stones.append(active_tire)
		owners[active_tire.get_instance_id()]=player
	_event("launch",{"mode":"bowling" if mode==Mode.BOWLING else "curling","round":round_index+1,"roll":roll_index+1,"player":player,"aim":aim,"power":power,"offset":offset,"tire_id":choice.selected_id,"mass":active_tire.mass,"radius":selected_radius(),"width":selected_width(),"recordless":choice.recordless(),"position":LabTrace.vec(active_tire.global_position),"velocity":LabTrace.vec(active_tire.linear_velocity)})
	_refresh_ui()
	return true

func advance() -> void:
	if state==State.AIM:
		launch()
	elif state==State.RESULT:
		if mode==Mode.BOWLING:
			if is_instance_valid(active_tire): active_tire.queue_free()
			# Remove fallen pins after roll one; remaining pins stand where they
			# stopped, so the second throw is a genuine spare opportunity.
			for i in range(pins.size()-1,-1,-1):
				var p:=pins[i]
				if not is_instance_valid(p): continue
				if pin_scored.has(p.get_instance_id()):
					p.queue_free()
					pins.remove_at(i)
					pin_sites.remove_at(i)
			if roll_index==0 and down_this_round<10:
				roll_index=1
				for p in pins:
					p.linear_velocity=Vector3.ZERO
					p.angular_velocity=Vector3.ZERO
					p.freeze=true
			else:
				round_index+=1
				if round_index>=ROUND_LIMIT:
					state=State.COMPLETE
					_refresh_ui()
					return
				roll_index=0
				down_this_round=0
				_rack()
		else:
			if shot>=2*STONES_PER_SIDE:
				state=State.COMPLETE
				_refresh_ui()
				return
			player=1-player
			round_index=shot / 2
		_aim_ready()
	elif state==State.COMPLETE:
		_reset()

func _physics_process(delta: float) -> void:
	clock+=delta
	effect_cd=maxf(0.0,effect_cd-delta)
	if state==State.AIM:
		if mode==Mode.BOWLING and round_index>=1 and roll_index==0:
			# On advanced racks the actual pin positions sway before release.
			# They remain in their launch positions and become dynamic on launch.
			for i in pins.size():
				var p:=pins[i]
				if is_instance_valid(p):
					p.position=pin_sites[i]+Vector3(0,0,sin(clock*(1.1+round_index*0.33)+float(i)*0.51)*minf(float(round_index)*0.28,.92))
		return
	if state!=State.ROLLING or not is_instance_valid(active_tire): return
	shot_clock+=delta
	elapsed_ticks+=1
	var speed:=active_tire.linear_velocity.length()
	top_speed=maxf(top_speed,speed)
	if mode==Mode.BOWLING:
		# Out-of-lane or beyond the pin deck, the tire counts as a gutter;
		# nearby pins still settle physically before judging the roll.
		if active_tire.position.x>14.2 or absf(active_tire.position.z)>TRACK_LIMIT+0.8 or active_tire.position.y< -1.0:
			active_tire.freeze=true
		var pins_busy:=false
		for p in pins:
			if not is_instance_valid(p): continue
			if p.linear_velocity.length()>0.15 or p.angular_velocity.length()>0.6: pins_busy=true
		if (active_tire.freeze or speed<0.22) and not pins_busy: calm_clock+=delta
		else: calm_clock=0.0
		if calm_clock>0.6 or shot_clock>16.0:
			_finish_bowling()
	else:
		var bodies_busy:=false
		for s in stones:
			if not is_instance_valid(s): continue
			if s.position.x>19 or absf(s.position.z)>TRACK_LIMIT+1.5 or s.position.y< -1.0:
				s.freeze=true
				s.hide()
				s.collision_layer=0
				s.collision_mask=0
			if s.visible and s.linear_velocity.length()>0.1: bodies_busy=true
		if not bodies_busy: calm_clock+=delta
		else: calm_clock=0.0
		if calm_clock>0.65 or shot_clock>30.0:
			_finish_curling()
	if elapsed_ticks%60==0 and state==State.ROLLING:
		_event("sample",{"position":LabTrace.vec(active_tire.position),"velocity":LabTrace.vec(active_tire.linear_velocity),"time":shot_clock})
		_refresh_ui()

func _finish_bowling() -> void:
	var newly:=0
	for p in pins:
		if not is_instance_valid(p): continue
		var pin_id:=p.get_instance_id()
		var idx:=pins.find(p)
		var original:=pin_sites[idx]
		var displaced:=Vector2(p.position.x-original.x,p.position.z-original.z).length()
		var tipped:=p.global_basis.y.dot(Vector3.UP)<0.63
		if not pin_scored.has(pin_id) and (tipped or displaced>1.3 or p.position.y<0.1 or absf(p.position.z)>2.7):
			pin_scored[pin_id]=true
			newly+=1
			_event("pin_down",{"pin":str(p.name),"rack":round_index+1,"position":LabTrace.vec(p.position),"up_dot":p.global_basis.y.dot(Vector3.UP),"displacement":displaced})
		p.freeze=true
	down_this_round+=newly
	var strike:=roll_index==0 and down_this_round==10
	var spare:=roll_index==1 and down_this_round==10
	var added:=newly*10+(200 if strike else (100 if spare else 0))
	bowling_score+=added
	last_result={"rack":round_index+1,"throw":roll_index+1,"pins":newly,"total":down_this_round,"strike":strike,"spare":spare,"points":added,"score":bowling_score,"duration_s":shot_clock,"top_speed_kmh":top_speed*3.6}
	_event("bowling_result",last_result)
	active_tire.freeze=true
	state=State.RESULT
	_refresh_ui()

static func curling_ring_score(distance:float) -> int:
	for i in RINGS.size():
		if distance<=RINGS[i]: return RING_POINTS[i]
	return 0

func _calculate_curling_scores() -> Array[int]:
	var totals: Array[int]=[0,0]
	for s in stones:
		if not is_instance_valid(s) or not s.visible: continue
		var dist:=Vector2(s.position.x-TARGET_X,s.position.z).length()
		totals[owners[s.get_instance_id()]]+=curling_ring_score(dist)
	return totals

func _finish_curling() -> void:
	# Leave every surviving tire physically collidable: later throws can knock
	# an opponent out of the house or shield a high-value stone.
	for s in stones:
		if not is_instance_valid(s) or not s.visible: continue
		s.linear_velocity=Vector3.ZERO
		s.angular_velocity=Vector3.ZERO
		s.sleeping=true
	curling_score=_calculate_curling_scores()
	var dist:=Vector2(active_tire.position.x-TARGET_X,active_tire.position.z).length()
	var positions: Array[Dictionary]=[]
	for s in stones:
		if not is_instance_valid(s): continue
		positions.append({"stone":str(s.name),"owner":owners[s.get_instance_id()],"in_play":s.visible,"position":LabTrace.vec(s.position)})
	last_result={"positions":positions,"distance":dist,"in_play":active_tire.visible,"points":curling_ring_score(dist) if active_tire.visible else 0,"player":player,"scores":curling_score.duplicate(),"final_position":LabTrace.vec(active_tire.position),"stones":stones.size(),"duration_s":shot_clock,"top_speed_kmh":top_speed*3.6}
	_event("curling_result",last_result)
	state=State.RESULT
	_refresh_ui()

func _bowling_optics_allowed()->bool:
	var settings:=get_node_or_null("/root/PlayerSettings")
	var values:Dictionary=settings.values if is_instance_valid(settings) else {}
	return is_instance_valid(lens_fx) and lens_fx.allowed and not bool(values.get("reduce_motion",false)) and int(values.get("quality",2))>=2 and float(values.get("lens_strength",1.0))>.001 and "--low-quality" not in OS.get_cmdline_user_args()

func _process(delta: float) -> void:
	# The original Skate frustum/ground rig must not evaluate one frame
	# through stale telephoto optics after an explicit C or comfort/L cut.
	if bowling_optics.active and (state!=State.ROLLING or not _bowling_optics_allowed() or (camera_choice==0 and bowling_optics.profile!="BOWLING_SKATE_CAM")):
		bowling_optics.restore(camera,SkateCameraRig.VERTICAL_FOV if camera_choice==0 and state==State.ROLLING else 65.0,"restore stock before camera rig")
	if not drone_enabled and camera_choice==0 and state==State.ROLLING and is_instance_valid(active_tire):
		var p:Vector3=active_tire.global_position
		var v:Vector3=active_tire.linear_velocity
		if not skate.active:skate.resume(camera)
		camera.fov=SkateCameraRig.VERTICAL_FOV
		skate.step(camera,p,v,delta/maxf(Engine.time_scale,.01),null,_camera_ground,SkateCameraRig.comfort(camera),selected_radius())
		camera_pos=camera.position;camera_focus=skate.focal
		foley.update_roll(v.length(),true,4 if mode==Mode.CURLING else 0,"ICE" if mode==Mode.CURLING else "DIRT",p,false,false)
		_update_trial_optics(delta)
		return
	if skate.active:skate.reset()
	camera.fov=65.0
	if drone_enabled:
		if state==State.AIM:_update_aim()
		var p:Vector3=active_tire.global_position if is_instance_valid(active_tire) else (ghost.global_position if is_instance_valid(ghost) else Vector3(START_X,.5,0))
		var v:Vector3=active_tire.linear_velocity if is_instance_valid(active_tire) else Vector3.ZERO
		formation.step(camera,p,v,selected_radius(),delta/maxf(Engine.time_scale,.01))
		camera_pos=camera.position
		camera_focus=p
		foley.update_roll(v.length(),state==State.ROLLING,4 if mode==Mode.CURLING else 0,"ICE" if mode==Mode.CURLING else "DIRT",p,false,false)
		_update_trial_optics(delta)
		return
	formation.stop()
	if state==State.AIM:
		camera_pos=camera_pos.lerp(Vector3(START_X-5,3.0,4),minf(delta*3.0,1.0))
		_update_aim()
		camera_focus=Vector3(-2.0,0.45,0)
	elif state==State.ROLLING and is_instance_valid(active_tire):
		var focus:=active_tire.position
		var chase:=Vector3(-4.3,2.8,3.5)
		if focus.x>5.0:
			chase=Vector3(4.0,3.8,4.8)
			focus=Vector3(TARGET_X,0.35,0)
		camera_pos=camera_pos.lerp(focus+chase,minf(delta*3.2,1.0))
		camera_focus=camera_focus.lerp(focus,minf(delta*5.2,1.0))
	elif state==State.RESULT or state==State.COMPLETE:
		camera_pos=camera_pos.lerp(Vector3(11.0,7.8,5.7),minf(delta*3,1.0))
		camera_focus=camera_focus.lerp(Vector3(TARGET_X,0.1,0),minf(delta*4,1.0))
	camera.position=camera_pos
	camera.look_at(camera_focus,Vector3.UP)
	if is_instance_valid(active_tire):
		foley.update_roll(active_tire.linear_velocity.length(),state==State.ROLLING,4 if mode==Mode.CURLING else 0,"ICE" if mode==Mode.CURLING else "DIRT",active_tire.position,false,false)
	_update_trial_optics(delta)

func _camera_ground(x:float,z:float)->float:
	# Actual lane top and surrounding authored floor top.
	return 0.0 if absf(z)<=3.0 and x>=-17.0 and x<=19.0 else -.37

func _update_trial_optics(dt:float)->void:
	# Indoor key lights are not the sun. Keep only the real optical overlay.
	var profile:=("TRIAL_SKATE_CAM" if skate.active else "TRIAL_WIDE") if state==State.ROLLING else "LAUNCH_WIDE"
	if bowling_optics.configured:
		var settings:=get_node_or_null("/root/PlayerSettings")
		var values:Dictionary=settings.values if is_instance_valid(settings) else {}
		var allowed:=_bowling_optics_allowed()
		var rack_focus:=camera_choice==2 and is_instance_valid(active_tire) and active_tire.position.x>5.0
		var candidate:=bowling_optics.step(camera,dt/maxf(Engine.time_scale,.01),camera_choice,state==State.ROLLING,allowed,float(values.get("lens_strength",1.0)),SkateCameraRig.VERTICAL_FOV if skate.active else 65.0,active_tire,selected_radius(),selected_width(),pins,rack_focus)
		if not candidate.is_empty():profile=candidate
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(dt/maxf(Engine.time_scale,.01),profile,camera)

func _unhandled_key_input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SPACE,KEY_ENTER:
			# Accept belongs to a focused button or numeric text field. Godot
			# can also pass that key through as unhandled; don't fire a second
			# action, or prematurely launch while the charge button is held.
			var focused:=get_viewport().gui_get_focus_owner()
			if focused is BaseButton or focused is LineEdit:return
			advance()
		KEY_R: _reset()
		KEY_M: foley.muted=not foley.muted
		KEY_L:
			if is_instance_valid(lens_fx):lens_fx.toggle_scene()
			get_viewport().set_input_as_handled()
		KEY_C:
			camera_choice=(camera_choice+1)%3
			drone_enabled=camera_choice==1
			skate.reset();formation.stop()
			_event("camera_manual",{"formation":drone_enabled})
			_refresh_rolling_camera_status()
		# Escape/F8 are owned exclusively by persistent ModeNavigation.
		KEY_A,KEY_LEFT:
			if state==State.AIM: angle_slider.value-=0.5
		KEY_D,KEY_RIGHT:
			if state==State.AIM: angle_slider.value+=0.5
		KEY_W,KEY_UP:
			if state==State.AIM: power_slider.value+=0.25
		KEY_S,KEY_DOWN:
			if state==State.AIM: power_slider.value-=0.25
		KEY_Q:
			if state==State.AIM: offset_slider.value-=0.1
		KEY_E:
			if state==State.AIM: offset_slider.value+=0.1

func _setup_lights() -> void:
	var env_node:=WorldEnvironment.new()
	var env:=Environment.new()
	env_node.environment=env
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#09121d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c1dcf0")
	env.ambient_light_energy=0.40
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility()
	env.ssil_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility()
	env.glow_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility()
	env.glow_intensity=0.16
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=5.6
	exposure.exposure_shutter_speed=200.0
	exposure.exposure_sensitivity=200.0
	env_node.camera_attributes=exposure
	add_child(env_node)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-60,-32,0)
	key.light_intensity_lux=5000.0
	key.light_temperature=5500
	key.shadow_enabled=true
	key.directional_shadow_max_distance=45.0
	add_child(key)
	WebProfile.apply_environment(env_node,Color("#c1dcf0"),.34)
	WebProfile.apply_sun(key,Color("#fff1da"),.65)
	StandaloneLighting.install(self,env_node,key,str(Mode.keys()[mode]).to_lower())
	trial_exposure=env_node.camera_attributes as CameraAttributesPhysical

func _build_arena() -> void:
	entities=Node3D.new()
	entities.name="PhysicsArena"
	add_child(entities)
	_setup_lights()
	var lane:=ShaderMaterial.new()
	lane.shader=preload("res://shaders/trials_lane.gdshader")
	lane.set_shader_parameter("ice",mode==Mode.CURLING)
	var floor_material:=_material(Color("#243646"),0.17,0.65)
	_floor_box(Vector3(36,0.35,6.0),Vector3(1,-0.175,0),lane,0.08 if mode==Mode.CURLING else 0.68)
	_floor_box(Vector3(44,0.3,16),Vector3(0,-0.52,0),floor_material,0.8)
	var trim:=_material(Color("#274d73"),0.50,0.36)
	var dark:=_material(Color("#111f31"),0.40,0.45)
	var stripe:=_material(CYAN if mode==Mode.CURLING else ORANGE,0.22,0.45)
	for s in [-1,1]:
		# Matte arena sidewalls and corrugated panelling replace empty sky.
		_deco_box(Vector3(38,5.5,0.2),Vector3(1,2.85,s*7.45),dark)
		_deco_box(Vector3(38,0.045,0.04),Vector3(1,3.8,s*7.29),stripe)
		for p in 19:
			_deco_box(Vector3(0.055,4.4,0.09),Vector3(-17+2*p,2.75,s*7.29),trim)
		# Low rails outside the legal lane are not guides; a tire leaving the
		# playing surface is invalidated before it can bounce back in.
		_deco_box(Vector3(38,0.1,0.085),Vector3(1,0.04,s*3.02),stripe)
		_deco_box(Vector3(38,1.0,0.35),Vector3(1,0.5,s*7.2),trim)
		for j in 10:
			_deco_box(Vector3(0.15,5.5,0.18),Vector3(-17+4*j,2.75,s*7.2),dark)
			_deco_box(Vector3(0.8,0.15,0.7),Vector3(-17+4*j,5.5,s*6.4),trim)
		for j in 6:
			var lamp:=OmniLight3D.new()
			lamp.light_color=Color("#c4e7ff") if s==-1 else Color("#ffb67c")
			lamp.light_intensity_lumens=6500
			lamp.omni_range=12
			WebProfile.apply_lamp(lamp,.38)
			add_child(lamp)
			lamp.position=Vector3(-14+j*6,5.4,s*5.5)
	# Opposite dark wall, banners and overhead light strips frame the sport venue.
	for beam in 6:
		_deco_box(Vector3(0.17,0.24,14.4),Vector3(-15+beam*6.8,5.6,0),trim)
		var bar:=_material(Color("#f4e3ce") if mode==Mode.BOWLING else Color("#c7e9ff"),0,0.5)
		bar.emission_enabled=true
		bar.emission=bar.albedo_color
		bar.emission_energy_multiplier=1.5
		_deco_box(Vector3(0.085,0.075,8.2),Vector3(-15+beam*6.8,5.44,0),bar)
	for side in [-1,1]:
		_deco_box(Vector3(38,0.2,0.3),Vector3(1,5.6,side*7.2),trim)
	_deco_box(Vector3(0.45,7.0,14.4),Vector3(21,3.5,0),dark)
	_deco_box(Vector3(0.25,0.1,10.3),Vector3(20.7,4.8,0),stripe)
	# Deep seating tiers, fascia and illuminated arena branding. No
	# collision geometry outside the actual measured lane.
	for side in [-1,1]:
		for tier in 3:
			var y:=.35+tier*.45
			var z:=float(side)*(7.75+tier*.60)
			_deco_box(Vector3(38,.18,.52),Vector3(1,y,z),trim)
			_deco_box(Vector3(38,.36,.10),Vector3(1,y+.22,z+float(side)*.22),dark)
	var sign:=Label3D.new()
	sign.text="STRIKE CLUB" if mode==Mode.BOWLING else "ICE HOUSE"
	sign.font=display_font
	sign.font_size=160
	sign.pixel_size=0.018
	sign.modulate=CREAM
	sign.outline_size=0
	sign.no_depth_test=false
	add_child(sign)
	sign.position=Vector3(20.68,3.9,0)
	sign.rotation.y=-PI/2
	_deco_box(Vector3(0.12,0.012,5.7),Vector3(START_X+0.55,0.008,0),stripe)
	if mode==Mode.BOWLING:
		var white:=_material(Color("#edf4e9"),0.02,0.37)
		for j in 7:
			_deco_box(Vector3(0.50,0.015,0.065),Vector3(-6,0.014,-2.25+j*0.75),white)
		# A broad pin deck with a diagonal dashed foul line.
		_deco_box(Vector3(0.07,0.012,5.9),Vector3(6.7,0.009,0),white)
		for j in 10:
			_deco_box(Vector3(0.32,0.012,0.075),Vector3(10.6,0.008,-2.7+j*0.6),stripe)
		pin_mesh=_make_pin_mesh()
		pin_shape=_make_pin_mesh(false).create_convex_shape(true,true)
	else:
		var ring_colors: Array[Color]=[Color("#f8f6df"),Color("#d04e55"),Color("#dde9e9"),Color("#2868a8")]
		# The ring center & scoring thresholds use the exact same metric radii.
		for i in range(RINGS.size()-1,-1,-1):
			var disc:=CylinderMesh.new()
			disc.top_radius=RINGS[i]
			disc.bottom_radius=RINGS[i]
			disc.height=0.002
			disc.radial_segments=128
			var mat:=_material(ring_colors[i],0.04,0.5)
			var marker:=MeshInstance3D.new()
			marker.mesh=disc
			marker.material_override=mat
			add_child(marker)
			marker.position=Vector3(TARGET_X,0.004+float(RINGS.size()-i)*0.002,0)
		_deco_box(Vector3(0.035,0.015,5.92),Vector3(4.7,0.014,0),stripe)
		camera_pos=Vector3(START_X-5,3.0,4)
	camera=Camera3D.new()
	camera.fov=65
	camera.current=true
	add_child(camera)
	foley=DescentAudio.new()
	add_child(foley)
	rubber=ShaderMaterial.new()
	rubber.shader=preload("res://shaders/rubber.gdshader")
	rubber.set_shader_parameter("carcass",true)
	rubber.set_shader_parameter("hybrid",false)
	ghost=MeshInstance3D.new()
	ghost.mesh=TireMesh.build_carcass(TIRE_RADIUS,TIRE_WIDTH,1.0)
	ghost.material_override=rubber
	add_child(ghost)
	if mode==Mode.CURLING: ghost.rotation.x=PI/2
	aim_line=MeshInstance3D.new()
	add_child(aim_line)
	camera.position=Vector3(START_X-5,3.0,4)
	camera.look_at(Vector3(-2,0.5,0))

func _material(color:Color,metal:float=0.0,rough:float=0.6) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.metallic=metal
	m.roughness=rough
	return m

func _floor_box(size:Vector3,pos:Vector3,mat:Material,friction:float) -> void:
	var body:=StaticBody3D.new()
	add_child(body)
	body.position=pos
	var pm:=PhysicsMaterial.new()
	pm.friction=friction
	body.physics_material_override=pm
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	shape.shape=box
	body.add_child(shape)
	var mesh:=MeshInstance3D.new()
	var cube:=BoxMesh.new()
	cube.size=size
	mesh.mesh=cube
	mesh.material_override=mat
	body.add_child(mesh)

func _deco_box(size:Vector3,pos:Vector3,mat:Material) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	var cube:=BoxMesh.new()
	cube.size=size
	mesh.mesh=cube
	mesh.material_override=mat
	add_child(mesh)
	mesh.position=pos
	return mesh

func _make_pin_mesh(visible_mesh:=true) -> ArrayMesh:
	# Lathed, tapered real pin silhouette, with a red neck band. The
	# corresponding convex hull drives actual chain reactions.
	var profile: Array[Vector2]=[
		Vector2(0.07,-0.4),Vector2(0.11,-0.39),Vector2(0.14,-0.31),
		Vector2(0.158,-0.16),Vector2(0.145,-0.04),Vector2(0.095,0.09),
		Vector2(0.063,0.18),Vector2(0.052,0.23),Vector2(0.065,0.28),
		Vector2(0.094,0.32),Vector2(0.086,0.375),Vector2(0.048,0.398),
		Vector2(0.001,0.41)]
	if visible_mesh:
		profile.push_front(Vector2(0,-0.4))
		profile.append(Vector2(0,0.41))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(profile.size()-1):
		for a in 32:
			var theta:=TAU*float(a)/32.0
			var next_theta:=TAU*float(a+1)/32.0
			var tris: Array=[[r,theta],[r+1,next_theta],[r+1,theta],[r,theta],[r,next_theta],[r+1,next_theta]] if visible_mesh else [[r,theta],[r+1,theta],[r+1,next_theta],[r,theta],[r+1,next_theta],[r,next_theta]]
			for v in tris:
				var p:=profile[v[0]]
				st.set_color(Color("#cb2d3f") if p.y>0.17 and p.y<0.30 else Color("#fff9e7"))
				var before:=profile[maxi(0,v[0]-1)]
				var after:=profile[mini(profile.size()-1,v[0]+1)]
				var tangent:Vector2=after-before
				var n:=Vector3(tangent.y*cos(v[1]),-tangent.x,tangent.y*sin(v[1])).normalized()
				if visible_mesh: st.set_normal(n)
				st.add_vertex(Vector3(p.x*cos(v[1]),p.y,p.x*sin(v[1])))
	if not visible_mesh: st.generate_normals()
	var result:=st.commit()
	return result

func _rack() -> void:
	for p in pins:
		if is_instance_valid(p): p.queue_free()
	pins.clear()
	pin_sites.clear()
	pin_scored.clear()
	var mat:=_material(Color.WHITE,0.0,0.31)
	mat.vertex_color_use_as_albedo=true
	for row in 4:
		for col in row+1:
			var pin:=RigidBody3D.new()
			pin.name="Pin_%d_%d"%[row,col]
			pin.mass=1.6+0.2*round_index
			pin.freeze=true
			pin.continuous_cd=true
			pin.contact_monitor=true
			pin.max_contacts_reported=6
			pin.linear_damp=0.3
			pin.angular_damp=0.4
			var pm:=PhysicsMaterial.new()
			pm.friction=0.49
			pm.bounce=0.12
			pin.physics_material_override=pm
			var collider:=CollisionShape3D.new()
			collider.shape=pin_shape
			pin.add_child(collider)
			var mesh:=MeshInstance3D.new()
			mesh.mesh=pin_mesh
			mesh.material_override=mat
			pin.add_child(mesh)
			entities.add_child(pin)
			pin.position=Vector3(TARGET_X-0.6+row*0.48,0.415,(float(col)-float(row)*0.5)*0.53)
			pin_sites.append(pin.position)
			pins.append(pin)
			pin.body_entered.connect(_contact.bind(pin))

func selected_radius()->float:return TIRE_RADIUS if choice.selected_id.is_empty() else float(choice.spec().radius)
func selected_width()->float:return TIRE_WIDTH if choice.selected_id.is_empty() else float(choice.spec().width)
func choose_tire(id:String)->bool:
	if state!=State.AIM or not choice.choose(id):return false
	_refresh_tire_preview()
	_refresh_ui()
	return true
func _refresh_tire_preview()->void:
	if not is_instance_valid(ghost):return
	var actual:=not choice.selected_id.is_empty()
	power_slider.max_value=minf(14. if mode==Mode.BOWLING else 11.,float(choice.spec().max_launch_speed)) if actual else (14. if mode==Mode.BOWLING else 11.)
	power=minf(power,power_slider.max_value);power_slider.value=power
	ghost.mesh=choice.mesh(96) if actual else TireMesh.build_carcass(TIRE_RADIUS,TIRE_WIDTH,1.0)
	ghost.material_override=choice.material() if actual else rubber
	var max_offset:=minf(2.1,TRACK_LIMIT-(selected_radius() if mode==Mode.CURLING else selected_width()*.5)-.12)
	offset_slider.min_value=-max_offset;offset_slider.max_value=max_offset;offset=clampf(offset,-max_offset,max_offset)
	offset_slider.value=offset
	if is_instance_valid(timing_hud):timing_hud.call("configure",angle_slider.min_value,angle_slider.max_value,power_slider.min_value,power_slider.max_value,offset_slider.min_value,offset_slider.max_value,true)
	_last_preview=Vector2(INF,INF);_update_aim()
func _create_tire() -> RigidBody3D:
	var body:=RigidBody3D.new()
	body.name="Tire_%02d"%shot
	var actual:=not choice.selected_id.is_empty()
	var s:=choice.spec()
	body.mass=float(s.mass) if actual else (20.0 if mode==Mode.BOWLING else 10.0)
	if actual:body.inertia=choice.inertia(mode==Mode.CURLING)
	body.continuous_cd=true
	body.contact_monitor=true
	body.max_contacts_reported=10
	body.linear_damp=0.07 if mode==Mode.BOWLING else 0.015
	body.angular_damp=0.08 if mode==Mode.BOWLING else 0.12
	var pm:=PhysicsMaterial.new()
	pm.friction=(0.68 if mode==Mode.BOWLING else 0.08)*(float(s.friction)/.85 if actual else 1.)
	pm.bounce=0.04
	body.physics_material_override=pm
	var shape_node:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=selected_radius()
	shape.height=selected_width()
	shape_node.shape=shape
	if mode==Mode.BOWLING: shape_node.rotation.x=PI/2
	body.add_child(shape_node)
	var vis:=MeshInstance3D.new()
	vis.mesh=choice.mesh() if actual else TireMesh.build_carcass(TIRE_RADIUS,TIRE_WIDTH,1.0)
	vis.material_override=choice.material() if actual else rubber
	body.add_child(vis)
	if mode==Mode.CURLING:
		vis.rotation.x=PI/2
		body.axis_lock_angular_x=true
		body.axis_lock_angular_z=true
		# A coloured cap marks the team but does not obscure the open carcass.
		var team_mesh:=TorusMesh.new()
		team_mesh.inner_radius=lerpf(float(s.bead_radius),selected_radius(),.42) if actual else .32
		team_mesh.outer_radius=team_mesh.inner_radius+selected_radius()*.075
		var band:=MeshInstance3D.new()
		band.mesh=team_mesh
		band.material_override=_material(ORANGE if player==0 else CYAN,0.28,0.45)
		body.add_child(band)
		band.position.y=selected_width()*0.48
	body.body_entered.connect(_contact.bind(body))
	return body

func _contact(other:Node,body:RigidBody3D) -> void:
	if state!=State.ROLLING or not other is RigidBody3D: return
	if effect_cd>0: return
	effect_cd=0.08
	var relative:float=(body.linear_velocity-(other as RigidBody3D).linear_velocity).length()
	_event("rigid_contact",{"body":body.name,"other":other.name,"relative_speed":relative})
	if relative>0.8: foley.impact(body.position,1 if mode==Mode.CURLING else 0,relative)

func _update_aim() -> void:
	if state!=State.AIM: return
	var preview:=Vector2(aim,offset)
	if preview.is_equal_approx(_last_preview): return
	_last_preview=preview
	var y:=selected_radius()+0.02 if mode==Mode.BOWLING else selected_width()*0.5+0.015
	ghost.position=Vector3(START_X,y,offset)
	ghost.rotation=Vector3(PI/2 if mode==Mode.CURLING else 0.,-deg_to_rad(aim),0.)
	var m:=ImmediateMesh.new()
	var dir:=Vector3(cos(deg_to_rad(aim)),0,sin(deg_to_rad(aim)))
	m.surface_begin(Mesh.PRIMITIVE_LINES)
	var start:=Vector3(START_X,0.05,offset)
	for k in 18:
		m.surface_add_vertex(start+dir*float(k)*0.55)
		m.surface_add_vertex(start+dir*(float(k)*0.55+0.28))
	m.surface_end()
	aim_line.mesh=m
	if aim_line.material_override==null:
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=ORANGE
		aim_line.material_override=mat

func _style(bg:Color,accent:Color) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=accent
	s.border_width_top=3
	s.content_margin_left=18
	s.content_margin_right=18
	s.content_margin_top=12
	s.content_margin_bottom=12
	s.corner_radius_top_left=6
	s.corner_radius_top_right=6
	s.corner_radius_bottom_left=6
	s.corner_radius_bottom_right=6
	return s

func _label(text:String,size:int,color:Color=CREAM,display:=false) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	if display: l.add_theme_font_override("font",display_font)
	return l

func _build_ui() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	var root:=Control.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var top:=HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left=24
	top.offset_right=-24
	top.offset_top=22
	top.add_theme_constant_override("separation",24)
	root.add_child(top)
	var left:=PanelContainer.new()
	left.custom_minimum_size.x=350
	left.add_theme_stylebox_override("panel",_style(Color("#102030d9"),ORANGE))
	top.add_child(left)
	var box:=VBoxContainer.new()
	left.add_child(box)
	box.add_child(_label(("BOWLING" if mode==Mode.BOWLING else "CURLING"),35,CREAM,true))
	round_label=_label("",23,CYAN,true)
	box.add_child(round_label)
	box.add_child(_label("A/D aim · W/S power · Q/E line · ESC pause",14,ORANGE,true))
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var right:=PanelContainer.new()
	right.custom_minimum_size.x=315
	right.add_theme_stylebox_override("panel",_style(Color("#102030d9"),CYAN))
	top.add_child(right)
	var scores:=VBoxContainer.new()
	right.add_child(scores)
	scores.add_child(_label("LIVE SCOREBOARD",18,CYAN,true))
	score_label=_label("",38,CREAM,true)
	scores.add_child(score_label)
	side_label=_label("",17,ORANGE,true)
	scores.add_child(side_label)
	var notes:=VBoxContainer.new();dock_summary=notes;notes.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status_label=_label("",28,CREAM,true);notes.add_child(status_label)
	hint_label=_label("",17,CYAN);notes.add_child(hint_label)
	var bottom:=PanelContainer.new();dock_panel=bottom
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_vertical=Control.GROW_DIRECTION_BEGIN
	bottom.offset_left=-515;bottom.offset_right=515;bottom.offset_top=-224;bottom.offset_bottom=-18
	var dock_style:=_style(Color("#102030e8"),ORANGE);dock_style.content_margin_top=7;dock_style.content_margin_bottom=7;bottom.add_theme_stylebox_override("panel",dock_style)
	root.add_child(bottom)
	var all:=VBoxContainer.new()
	bottom.add_child(all)
	var tire_row:=HBoxContainer.new();dock_tire_row=tire_row;all.add_child(tire_row)
	tire_row.add_child(_label("TIRE",20,CYAN,true))
	choice.build_picker(tire_row,choose_tire,Callable(),"Calibrated bowling tire" if mode==Mode.BOWLING else "Calibrated curling tire")
	tire_choice_label=_label("",16,CREAM);tire_choice_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;tire_choice_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tire_row.add_child(tire_choice_label)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	all.add_child(row)
	power_slider=_slider(row,"LAUNCH POWER   [W / S]",3,14 if mode==Mode.BOWLING else 11,power,0.25,func(v:float):power=v)
	angle_slider=_slider(row,"AIM   [A / D]",-12,12,0,0.25,func(v:float):aim=v)
	offset_slider=_slider(row,"START POSITION   [Q / E]",-2.1,2.1,0,0.05,func(v:float):offset=v)
	shot_button=Button.new()
	shot_button.custom_minimum_size=Vector2(180,48)
	shot_button.add_theme_font_override("font",display_font)
	shot_button.add_theme_font_size_override("font_size",30)
	shot_button.add_theme_stylebox_override("normal",_style(ORANGE,ORANGE))
	shot_button.add_theme_stylebox_override("hover",_style(Color("#ffb583"),ORANGE))
	shot_button.add_theme_color_override("font_color",NIGHT)
	shot_button.pressed.connect(advance)
	row.add_child(notes);row.add_child(shot_button)
	_install_timing_hud(row)
	# Keyboard help available in the header/tooltips; numeric settings are
	# already part of the gauge. No duplicate full-width footer dock.
	get_viewport().size_changed.connect(_refresh_ui)

func _install_timing_hud(row:HBoxContainer)->void:
	var path:="res://scripts/golf_timing_hud.gd"
	if not ResourceLoader.exists(path):return # independent source integration
	var script:=load(path) as Script
	if script==null:return
	timing_hud=script.new();row.add_child(timing_hud);row.move_child(timing_hud,0)
	timing_hud.call("configure",angle_slider.min_value,angle_slider.max_value,power_slider.min_value,power_slider.max_value,offset_slider.min_value,offset_slider.max_value,true)
	timing_hud.connect("angle_changed",func(v:float):angle_slider.value=v)
	timing_hud.connect("power_changed",func(v:float):power_slider.value=v)
	timing_hud.connect("offset_changed",func(v:float):offset_slider.value=v)
	timing_hud.connect("launch_requested",func():if state==State.AIM:launch())
	for slider in [power_slider,angle_slider,offset_slider]:
		slider.focus_mode=Control.FOCUS_NONE;slider.mouse_filter=Control.MOUSE_FILTER_IGNORE;slider.get_parent().hide()

func _sync_timing_hud(available:bool)->void:
	if not is_instance_valid(timing_hud):return
	timing_hud.call("set_launch_enabled",available);timing_hud.call("sync_values",aim,power,offset)
	timing_hud.visible=available;shot_button.visible=state in [State.RESULT,State.COMPLETE]
	dock_tire_row.visible=available;dock_summary.visible=not available
	var width:=1030. if available else (570. if state==State.ROLLING else 710.)
	width=minf(width,get_viewport().get_visible_rect().size.x-32.)
	var height:=224. if available else (82. if state==State.ROLLING else 92.)
	dock_panel.offset_left=-width*.5;dock_panel.offset_right=width*.5;dock_panel.offset_top=-height;dock_panel.offset_bottom=-18.
func _slider(parent:Container,title:String,min_v:float,max_v:float,initial:float,tick:float,callback:Callable) -> HSlider:
	var box:=VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	box.add_child(_label(title,20,CREAM,true))
	var s:=HSlider.new()
	s.min_value=min_v
	s.max_value=max_v
	s.step=tick
	s.value=initial
	s.custom_minimum_size.y=34
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.value_changed.connect(callback)
	s.value_changed.connect(func(_v):_refresh_ui())
	box.add_child(s)
	return s

func _refresh_rolling_camera_status()->void:
	# Only the already-visible live label. Manual C does not refresh or
	# mutate launch controls, scores, physics, or mode navigation.
	if state==State.ROLLING and is_instance_valid(status_label):
		status_label.text="IN PLAY   /   %02d KM/H  /  %s"%[roundi(active_tire.linear_velocity.length()*3.6 if is_instance_valid(active_tire) else 0.),"FORMATION" if drone_enabled else ("SKATE CAM" if camera_choice==0 else "CHASE")]

func _refresh_ui() -> void:
	if not is_instance_valid(shot_button): return
	if mode==Mode.BOWLING:
		round_label.text="RACK %d / %d  ·  THROW %d / 2"%[mini(round_index+1,ROUND_LIMIT),ROUND_LIMIT,roll_index+1]
		score_label.text="%04d POINTS"%bowling_score
		side_label.text="%d / 10 DOWN  ·  %s"%[down_this_round,"MOVING PINS" if round_index>0 else "STANDARD RACK"]
	else:
		round_label.text="PLAYER "+("A  /  ORANGE" if player==0 else "B  /  CYAN")+"   ·   STONE %d / %d"%[mini(shot+1 if state==State.AIM else shot,2*STONES_PER_SIDE),2*STONES_PER_SIDE]
		score_label.text="A  %03d   :   %03d  B"%curling_score
		side_label.text="CENTRE 100  ·  INNER 50  ·  MID 20  ·  OUTER 10"
	var available:=state==State.AIM
	choice.set_editable(available);tire_choice_label.text=choice.description().replace("TIRE-SPECIFIC LOCAL BEST","MATCH SCORE");tire_choice_label.tooltip_text=tire_choice_label.text;_sync_timing_hud(available)
	power_slider.editable=available
	angle_slider.editable=available
	offset_slider.editable=available
	shot_button.disabled=state==State.ROLLING
	match state:
		State.AIM:
			status_label.text="LINE UP YOUR SHOT"
			hint_label.text="Pick angle, starting position and speed. No steering after release."
			shot_button.text="LAUNCH ▶"
		State.ROLLING:
			_refresh_rolling_camera_status()
			hint_label.text="Pins settling • live physical collisions" if mode==Mode.BOWLING else "Live stones • scores update after settling"
			shot_button.text="ROLLING..."
		State.RESULT:
			if mode==Mode.BOWLING:
				status_label.text="STRIKE!" if last_result.strike else ("SPARE!" if last_result.spare else "%d PINS DOWN"%last_result.pins)
				hint_label.text="+%d points  ·  %d / 10 rack cleared"%[last_result.points,last_result.total]
			else:
				status_label.text="%d POINT RING"%last_result.points if last_result.points>0 else "OUTSIDE THE HOUSE"
				hint_label.text="+%d points  ·  %.2f m from centre"%[last_result.points,last_result.distance]
			shot_button.text="NEXT ▶"
		State.COMPLETE:
			status_label.text="TRIAL COMPLETE" if mode==Mode.BOWLING else ("PLAYER A WINS" if curling_score[0]>curling_score[1] else ("PLAYER B WINS" if curling_score[1]>curling_score[0] else "TIED GAME"))
			hint_label.text="Final score %d points"%bowling_score if mode==Mode.BOWLING else "Player A %d points   ·   Player B %d points"%curling_score
			shot_button.text="PLAY AGAIN"
