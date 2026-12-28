class_name AdvancedTireTrials
extends Node3D
## Five physics-driven standalone Trials. All launch mechanics use physical
## bodies and actual contact/placement events. No score injection or mid-flight
## steering. The Dizzy Derby passenger is a cartoon articulated crash dummy.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const DerbyTerrain=preload("res://scripts/derby_varied_terrain.gd")
const SpeedIntent=preload("res://scripts/speed_intentional_launch.gd")
const ArtistGoals=preload("res://scripts/artist_chain_goals.gd")
enum Mode { DERBY, RING, GOLF, ARTIST, SPEED }
enum State { AIM, RUNNING, RESULT, COMPLETE }
@export var mode:Mode=Mode.RING
const TITLES=["DIZZY DERBY","RING TOSS EXTREME","TIRE GOLF","AVALANCHE ARTIST","SPEED DEMON"]
const ORANGE=Color("#ff9152")
const CYAN=Color("#7fe2f3")
const WHITE=Color("#f0f3f5")
const STAGES=[3,8,18,5,3]
const RADIUS=0.4
const WIDTH=0.25
const RING_RADIUS=0.75
const RING_WIDTH=0.24
const RECORD_PATH="user://tire_trials_records.cfg"
const TireSelection=preload("res://scripts/mode_tire_selection.gd")
var choice:=TireSelection.new()
var tire_choice_label:Label
var timing_hud:Control
var loft_input:SpinBox
var state:State=State.AIM
var stage:=0
var shot:=0
var score:=0
var combo:=0
var best_score:=0
var best_time:=0.0
var power:=2.0
var aim:=0.0
var pitch:=45.0
var offset:=0.0
var elapsed:=0.0
var calm:=0.0
var clock:=0.0
var ticks:=0
var run_time:=0.0
var top_speed:=0.0
var hit_cd:=0.0
var lie:=Vector3.ZERO
var previous_lie:=Vector3.ZERO
var goal:=Vector3.ZERO
var goal_radius:=1.4
var hole_strokes:=0
var total_strokes:=0
var total_par:=0
var par:=3
var hazards:Array[Vector3]=[]
var reached:=false
var last_result:Dictionary={}
var world_node:Node3D
var props:Node3D
var active:Node3D
var tire:RigidBody3D
var camera:Camera3D
var lens_fx:CinematicLensFX
var optics_light_root:Node3D
var formation:=preload("res://scripts/formation_drone.gd").new()
var drone_enabled:=false
var camera_choice:=0
var skate:=SkateCameraRig.new()
var ghost:MeshInstance3D
var guide:MeshInstance3D
var foley:DescentAudio
var trace:=LabTrace.new()
var font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var top_label:Label
var status_label:Label
var score_label:Label
var info_label:Label
var record_label:Label
var power_slider:HSlider
var angle_slider:HSlider
var extra_slider:HSlider
var offset_slider:HSlider
var launch_button:Button
var pole:AnimatableBody3D
var pole_base:=Vector3.ZERO
var pole_target_radius:=0.33
var ring_hold:=0.0
var chain_bodies:Array[RigidBody3D]=[]
var chain_origins:Dictionary={}
var chain_levels:Dictionary={}
var chain_contacts:Dictionary={}
var chain_labels:Dictionary={}
var chain_count:=0
var chain_depth:=0
var direct_hits:=0
var chain_points:=0
var artist_goals_review:=false
var checkpoints:Array[Vector3]=[]
var next_checkpoint:=0
var last_position:=Vector3.ZERO
const LONG_COURSE_REVISION:=3
const SPEED_LENGTHS=[1200.0,1950.0,2800.0]
const DERBY_LENGTHS=[650.0,1050.0,1500.0]
const SPEED_DROPS=[358.0,615.0,952.0]
const DERBY_DROPS=[90.0,152.0,222.0]
const SPEED_COURSES=["ALPINE PASS","GLACIER RIDGE","BLACKSTONE DESCENT"]
const DERBY_COURSES=["MEADOW RAMBLE","HIGHLAND RIDGE","ALPINE ROLLER"]
const COURSE_TILE_M:=160.0
const COURSE_SPACING_M:=2.0
var physical_course_tiles:=0
var physical_course_triangles:=0
var checkpoint_half_widths:Array[float]=[]
var last_velocity:=Vector3.ZERO
var last_derby_shock_time:=-100.0
var course_len:=37.0
var course_drop:=0.0
var course_distance:=0.0
var course_sections:Array[String]=[]
var course_section:=0
var course_limit:=120.0
var course_width:=4.4
var speed_total_time:=0.0
var speed_intent_review:=false
var speed_launch_gate:Dictionary={}
var passenger:Array[RigidBody3D]=[]
var joints:Array[PinJoint3D]=[]
var spin_angle:=0.0
var dizzy:=0.0
var derby_spin_load:=0.0
var derby_risk_review:=false
var derby_rough_load:=0.0
var derby_peak_dizzy:=0.0
var derby_shock_count:=0
var derby_time_review:=false
var ring_goal_review:=false
var safe_stop:=false
var derby_distance:=0.0
var ghost_cache:=Vector3(INF,INF,INF)
var ground_mat:Material
var track_mat:Material
var warning_mat:Material
var metal_mat:Material
var rubber_mat:ShaderMaterial
var camera_pos:=Vector3.ZERO
var camera_focus:=Vector3.ZERO
var trial_controls:PanelContainer
var dock_tire_row:HBoxContainer
var trial_status:PanelContainer
var trial_progress:ProgressBar

func _ready() -> void:
	trace.start()
	choice.configure()
	derby_risk_review=mode==Mode.DERBY and DerbyTerrain.enabled()
	derby_time_review=mode==Mode.DERBY and DerbySafeTime.enabled()
	speed_intent_review=mode==Mode.SPEED and SpeedIntent.enabled()
	artist_goals_review=mode==Mode.ARTIST and ArtistGoals.enabled()
	ring_goal_review=mode==Mode.RING and RingLandingGoal.enabled()
	# All review modes load normal tire entitlements first and isolate their records.
	if derby_risk_review or derby_time_review or speed_intent_review or artist_goals_review or ring_goal_review:choice.capture=true
	_load_record()
	_setup_lights()
	world_node=Node3D.new();world_node.name="TrialWorld";add_child(world_node)
	props=Node3D.new();props.name="TrialProps";add_child(props)
	active=Node3D.new();active.name="TrialBodies";add_child(active)
	camera=Camera3D.new();camera.current=true;camera.fov=60;add_child(camera)
	lens_fx=CinematicLensFX.create_for_scene(self)
	optics_light_root=CinematicLensFX.aligned_standalone_light(self)
	foley=DescentAudio.new();add_child(foley)
	ground_mat=_ground_material()
	track_mat=ShaderMaterial.new()
	track_mat.shader=preload("res://shaders/wet_concrete.gdshader")
	warning_mat=_mat(ORANGE,0.10,0.43)
	metal_mat=_mat(Color("#405c6a"),0.62,0.4)
	rubber_mat=ShaderMaterial.new()
	rubber_mat.shader=preload("res://shaders/rubber.gdshader")
	rubber_mat.set_shader_parameter("carcass",true)
	rubber_mat.set_shader_parameter("hybrid",false)
	_build_ui()
	_reset()

func _exit_tree() -> void: trace.close()
func event(n:String,d:Dictionary={}) -> void: trace.write(n,shot,d)
func _clear(node:Node3D) -> void:
	for child in node.get_children():
		node.remove_child(child);child.queue_free()
func _reset() -> void:
	stage=0;shot=0;score=0;combo=0;hole_strokes=0;total_strokes=0;total_par=0;speed_total_time=0.0
	last_result={}
	choice.reset_run()
	_load_record()
	_build_stage()
	event("advanced_trial",{"mode":TITLES[mode],"stages":STAGES[mode]})

func _derby_varied()->bool:return derby_risk_review and stage==0

func _course_revision()->int:
	if _derby_varied():return DerbyTerrain.REVISION
	if speed_intent_review:return SpeedIntent.REVISION
	return LONG_COURSE_REVISION

func _build_stage() -> void:
	_clear(active);_clear(props);_clear(world_node)
	tire=null;ghost=null;guide=null;pole=null
	passenger.clear();joints.clear();chain_bodies.clear();chain_origins.clear();chain_levels.clear();chain_contacts.clear();chain_labels.clear();hazards.clear();checkpoints.clear();checkpoint_half_widths.clear()
	derby_rough_load=0.0;derby_peak_dizzy=0.0;derby_shock_count=0
	speed_launch_gate.clear()
	course_distance=0.0;course_section=0;course_sections.clear();course_drop=0.0;next_checkpoint=0;physical_course_tiles=0;physical_course_triangles=0;chain_count=0;chain_depth=0;direct_hits=0;chain_points=0;spin_angle=0.0;dizzy=0.0;derby_spin_load=0.0;safe_stop=false;hole_strokes=0
	if mode in [Mode.DERBY,Mode.SPEED]:ground_mat=_ground_material()
	match mode:
		Mode.DERBY: _build_derby()
		Mode.RING: _build_ring()
		Mode.GOLF: _build_golf()
		Mode.ARTIST: _build_artist()
		Mode.SPEED: _build_speed()
	_aim_ready()
	event("stage_ready",{"stage":stage+1,"lie":LabTrace.vec(lie),"goal":LabTrace.vec(goal),"par":par,"checkpoints":checkpoints.map(func(p):return LabTrace.vec(p)),"course_width":course_width,"goal_radius":goal_radius,"target_radius":pole_target_radius,"course_length":course_len+absf(lie.x),"drop":course_drop,"sections":course_sections,"course_revision":_course_revision() if mode in [Mode.SPEED,Mode.DERBY] else 1,"checkpoint_half_widths":checkpoint_half_widths,"physical_course_tiles":physical_course_tiles,"physical_course_triangles":physical_course_triangles})

func _fit_tire(spec:Dictionary)->String:
	if mode==Mode.RING:
		# Largest real pole cap across all 8 stages, plus honest clearance.
		if float(spec.bead_radius)<=1.12*(.11+float(stage)*.025)+.025:return "Bore too narrow for this stage’s pole cap"
		if float(spec.radius)>1.4 or float(spec.width)>.82:return "Too large for the ring-toss platform"
	if mode==Mode.DERBY:
		if float(spec.bead_radius)<.48 or float(spec.width)<.38:return "Crash-dummy harness requires a larger hollow tire"
	return ""
func choose_tire(id:String)->bool:
	if state!=State.AIM or not choice.choose(id):return false
	if is_instance_valid(ghost):
		ghost.mesh=choice.mesh(96) if not id.is_empty() else TireMesh.build_carcass(_trial_radius(),_trial_width(),1.,96)
		ghost.material_override=choice.material() if not id.is_empty() and mode!=Mode.DERBY else _tire_material(_trial_radius(),_trial_width(),mode==Mode.DERBY)
		ghost_cache=Vector3(INF,INF,INF);_update_preview()
	power_slider.max_value=14. if id.is_empty() else minf(14.,float(choice.spec().max_launch_speed));power=minf(power,power_slider.max_value);power_slider.value=power
	if is_instance_valid(timing_hud):timing_hud.call("configure",angle_slider.min_value,angle_slider.max_value,power_slider.min_value,power_slider.max_value,offset_slider.min_value,offset_slider.max_value,mode!=Mode.GOLF)
	_load_record();_update_ui();return true
func _trial_radius()->float:
	if not choice.selected_id.is_empty():return float(choice.spec().radius)
	if mode==Mode.SPEED:return [.50,.62,.75][stage]
	return RING_RADIUS if mode==Mode.RING else (1.05 if mode==Mode.DERBY else RADIUS)
func _trial_width()->float:
	if not choice.selected_id.is_empty():return float(choice.spec().width)
	if mode==Mode.SPEED:return [.30,.36,.44][stage]
	return RING_WIDTH if mode==Mode.RING else (0.72 if mode==Mode.DERBY else WIDTH)
func _aim_ready() -> void:
	_clear(active)
	tire=null;passenger.clear();joints.clear()
	state=State.AIM
	choice.refresh_picker()
	elapsed=0.0;calm=0.0;top_speed=0.0;ticks=0;reached=false;ring_hold=0.0
	ghost_cache=Vector3(INF,INF,INF)
	if is_instance_valid(ghost): ghost.queue_free()
	ghost=MeshInstance3D.new()
	var r:=_trial_radius()
	var w:=_trial_width()
	ghost.mesh=choice.mesh(96) if not choice.selected_id.is_empty() else TireMesh.build_carcass(r,w,1.0,96)
	ghost.material_override=choice.material() if not choice.selected_id.is_empty() and mode!=Mode.DERBY else _tire_material(r,w,mode==Mode.DERBY)
	world_node.add_child(ghost)
	ghost.position=lie+Vector3.UP*(r+0.03 if mode!=Mode.RING else 0.95)
	if is_instance_valid(guide): guide.queue_free()
	guide=MeshInstance3D.new()
	world_node.add_child(guide)
	var guide_mat:=StandardMaterial3D.new();guide_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;guide_mat.albedo_color=ORANGE
	guide.material_override=guide_mat
	power=float(power_slider.min_value)
	power_slider.max_value=14. if choice.selected_id.is_empty() else minf(14.,float(choice.spec().max_launch_speed));power=minf(power,power_slider.max_value)
	pitch=extra_slider.min_value if mode==Mode.RING else 45.0;aim=0.0;offset=0.0
	power_slider.value=power;angle_slider.value=aim;extra_slider.value=pitch;offset_slider.value=offset
	if is_instance_valid(loft_input):loft_input.set_value_no_signal(pitch)
	camera_pos=lie+Vector3(-6,5.6,6.0)
	camera_focus=_aim_focus()
	_update_preview();_update_ui()

func launch() -> bool:
	if state!=State.AIM or not choice.valid(choice.selected_id): return false
	choice.mark_launch()
	shot+=1;elapsed=0.0;calm=0.0;top_speed=0.0;course_distance=0.0;course_section=0;reached=false;ring_hold=0.0;run_time=0.0
	speed_launch_gate.clear()
	previous_lie=lie
	state=State.RUNNING
	ghost.hide();guide.hide()
	var dir:=Vector3(cos(deg_to_rad(aim)),0,sin(deg_to_rad(aim)))
	var r:=_trial_radius()
	var w:=_trial_width()
	var pos:=lie+Vector3(0,0,offset if mode!=Mode.GOLF else 0.0)
	pos.y=_height(pos.x,pos.z)+r+0.03
	var horizontal:=mode==Mode.RING
	if horizontal: pos.y=_height(pos.x,pos.z)+0.95
	tire=_new_tire(r,w,mode==Mode.DERBY or horizontal,horizontal)
	active.add_child(tire);tire.position=pos;tire.rotation.y=-deg_to_rad(aim)
	if mode==Mode.RING:
		tire.linear_velocity=dir*power*cos(deg_to_rad(pitch))+Vector3.UP*power*sin(deg_to_rad(pitch))
		tire.angular_velocity=Vector3(0,2.0,0)
	else:
		tire.linear_velocity=dir*power
		tire.angular_velocity=Vector3(0,0,-power/r).rotated(Vector3.UP,-deg_to_rad(aim))
	tire.body_entered.connect(_tire_contact)
	if mode==Mode.DERBY:
		spin_angle=0.0;dizzy=0.0;derby_spin_load=power/1.05;safe_stop=false
		derby_rough_load=0.0;derby_peak_dizzy=0.0;derby_shock_count=0
		_build_dummy(pos)
		for p in passenger:
			p.linear_velocity=tire.linear_velocity
	if mode==Mode.ARTIST:
		for b in chain_bodies:
			b.freeze=false
	if mode==Mode.GOLF:
		hole_strokes+=1;total_strokes+=1
	last_position=pos
	last_velocity=tire.linear_velocity
	last_derby_shock_time=-100.0
	event("advanced_launch",{"mode":TITLES[mode],"stage":stage+1,"power":power,"aim":aim,"pitch":pitch,"offset":offset,"tire_id":choice.selected_id,"mass":tire.mass,"radius":r,"width":w,"recordless":choice.recordless(),"position":LabTrace.vec(pos),"velocity":LabTrace.vec(tire.linear_velocity)})
	_update_ui()
	return true

func advance() -> void:
	if state==State.AIM: launch()
	elif state==State.RESULT:
		if mode==Mode.GOLF and not reached:
			_aim_ready()
			return
		if (derby_time_review and not last_result.get("qualified",false)) or (ring_goal_review and not last_result.get("landed",false)):
			_build_stage()
			return
		if mode==Mode.SPEED and not last_result.get("finished",false):
			_build_stage()
			return
		if artist_goals_review and not last_result.get("success",false):
			_build_stage()
			return
		stage+=1
		if stage>=STAGES[mode]:
			state=State.COMPLETE
			_save_record()
			_update_ui()
			return
		_build_stage()
	elif state==State.COMPLETE: _reset()

func _physics_process(delta:float) -> void:
	clock+=delta;hit_cd=maxf(0.0,hit_cd-delta)
	if mode==Mode.RING and is_instance_valid(pole) and state in [State.AIM,State.RUNNING]:
		var move:=0.0 if stage==0 else sin(clock*(0.65+0.15*stage))*minf(1.6,0.30+float(stage)*0.32)
		pole.position=pole_base+Vector3(0,0,move)
	if state!=State.RUNNING or not is_instance_valid(tire): return
	elapsed+=delta;run_time+=delta;ticks+=1
	var p:=tire.position
	var v:=tire.linear_velocity
	if not p.is_finite() or not v.is_finite():
		_finish(false,"UNSTABLE BODY")
		return
	top_speed=maxf(top_speed,v.length())
	course_distance+=p.distance_to(last_position)
	if mode in [Mode.DERBY,Mode.SPEED]:
		var section:=clampi(floori((p.x-lie.x)/maxf(goal.x-lie.x,1.0)*float(course_sections.size())),0,maxi(course_sections.size()-1,0))
		if section>course_section:
			course_section=section
			event("course_section",{"section":section+1,"name":course_sections[section],"distance":course_distance,"elapsed":elapsed,"speed":v.length()})
	calm=calm+delta if tire.linear_velocity.length()<0.18 and tire.angular_velocity.length()<0.7 else 0.0
	match mode:
		Mode.DERBY:
			# Actual axle angular displacement, not speedometer-based fiction.
			var rate:=absf(tire.angular_velocity.dot(tire.global_basis.z))
			spin_angle+=rate*delta
			derby_distance=maxf(0.0,p.x-lie.x)
			# Sustained comfortable rolling no longer inevitably ends in 10s.
			# Actual spin above the safe rate and excess speed build risk.
			derby_spin_load=lerpf(derby_spin_load,rate,1.0-exp(-delta*3.1))
			if _derby_varied():
				# Measure actual vertical acceleration changes. Smooth compound
				# tire chatter; no per-position risk or forced motion.
				var vertical_accel:=absf(v.y-last_velocity.y)/maxf(delta,.0001)
				derby_rough_load=lerpf(derby_rough_load,minf(vertical_accel,15.0),1.0-exp(-delta*2.7))
				dizzy=clampf(dizzy+delta*DerbyTerrain.risk_rate(v.length(),derby_spin_load,derby_rough_load),0,100)
				derby_peak_dizzy=maxf(derby_peak_dizzy,dizzy)
			else:dizzy=clampf(dizzy+delta*(maxf(0.0,derby_spin_load-14.0)*.28+pow(maxf(0.0,v.length()-9.7),2.0)*4.5-1.0),0,100)
			if dizzy>=75.0:
				safe_stop=true;_finish(false,"SAFETY STOP")
			elif p.x>=goal.x or calm>2.0 or elapsed>course_limit or p.y<_height(p.x,p.z)-5.0 or absf(p.z-_course_center(p.x))>course_width*.5:
				_finish(p.x>=goal.x and absf(p.z-goal.z)<=course_width*.5,"DERBY FINISHED" if p.x>=goal.x and absf(p.z-goal.z)<=course_width*.5 else "SAFE END")
		Mode.RING:
			var distance:=Vector2(p.x-pole.position.x,p.z-pole.position.z).length()
			var flat:=absf(tire.global_basis.y.dot(Vector3.UP))
			var below_top:=p.y<_height(p.x,p.z)+(0.45 if choice.selected_id.is_empty() else maxf(.45,_trial_width()*.5+.15))
			# A chosen smaller real bead must actually surround the pole
			# cap, not simply stop somewhere inside the legacy painted disc.
			var ring_limit:=pole_target_radius
			if not choice.selected_id.is_empty():ring_limit=minf(ring_limit,maxf(.005,float(choice.spec().bead_radius)-1.12*(.11+float(stage)*.025)))
			var centered:=distance<=ring_limit and flat>0.88 and below_top
			ring_hold=ring_hold+delta if centered and v.length()<0.65 else 0.0
			if ring_hold>0.28:
				_finish(true,"RING LANDED")
			elif calm>1.0 or elapsed>12.0 or p.y< -4.0 or absf(p.z)>8.0 or p.x>19.0:
				_finish(false,"MISSED THE POLE")
		Mode.GOLF:
			var dist:=Vector2(p.x-goal.x,p.z-goal.z).length()
			if dist<=goal_radius and p.y<_height(p.x,p.z)+(1.2 if choice.selected_id.is_empty() else maxf(1.2,_trial_radius()+.45)):
				reached=true;_finish(true,"GREEN REACHED")
			elif p.y< -3 or p.x<-7 or p.x>course_len+4 or absf(p.z)>course_width+1:
				hole_strokes+=1;total_strokes+=1;lie=previous_lie;_finish(false,"OUT OF BOUNDS  +1 STROKE")
			elif _in_hazard(p):
				hole_strokes+=1;total_strokes+=1;lie=previous_lie;_finish(false,"SAND TRAP  +1 STROKE")
			elif calm>0.7 or elapsed>20:
				lie=Vector3(p.x,_height(p.x,p.z),p.z);_finish(false,"PLAY IT FROM HERE")
		Mode.ARTIST:
			_step_chain()
			var busy:=false
			for b in chain_bodies:
				if b.linear_velocity.length()>0.17 or b.angular_velocity.length()>0.45: busy=true
			if (calm>0.7 or p.x>goal.x or absf(p.z)>7) and not busy and elapsed>1.0:
				_finish_artist_chain()
			elif elapsed>18.0 or p.y<-4.0:
				_finish_artist_chain()
		Mode.SPEED:
			# Swept X-crossing to prevent skipped gates at high speed, with
			# actual interpolated lateral position inside physical checkpoint.
			while next_checkpoint<checkpoints.size():
				var cp:=checkpoints[next_checkpoint]
				if p.x<cp.x or last_position.x>cp.x: break
				var t:=clampf((cp.x-last_position.x)/maxf(p.x-last_position.x,0.00001),0.0,1.0)
				var pass_point:=last_position.lerp(p,t)
				var accepted:=absf(pass_point.z-cp.z)<=checkpoint_half_widths[next_checkpoint] and absf(pass_point.y-_height(cp.x,pass_point.z)-(0. if choice.selected_id.is_empty() else _trial_radius()))<2.1
				if speed_intent_review and next_checkpoint==0:
					speed_launch_gate={"crossing":LabTrace.vec(pass_point),"gate":LabTrace.vec(cp),"half_width":checkpoint_half_widths[0],"accepted":accepted,"lateral_error":absf(pass_point.z-cp.z),"elapsed":elapsed,"aim":aim,"power":power,"offset":offset}
					event("speed_launch_gate",speed_launch_gate)
				if accepted:
					next_checkpoint+=1
					event("speed_checkpoint",{"checkpoint":next_checkpoint,"position":LabTrace.vec(pass_point),"time":elapsed})
					_update_ui()
				else:
					_finish(false,"MISSED CHECKPOINT")
					break
			if state==State.RUNNING:
				if next_checkpoint==checkpoints.size() and p.x>=goal.x:
					_finish(true,"FINISH")
				elif p.y<_height(p.x,p.z)-5.0 or absf(p.z-_course_center(p.x))>course_width*.57 or calm>2.0 or elapsed>course_limit:
					_finish(false,"COURSE FAILED")
	last_position=p
	last_velocity=v
	if ticks%60==0 and state==State.RUNNING:
		var sample:Dictionary={"position":LabTrace.vec(p),"velocity":LabTrace.vec(v),"time":elapsed,"distance":course_distance,"section":course_section+1}
		if mode==Mode.DERBY:
			sample["axle_rate"]=absf(tire.angular_velocity.dot(tire.global_basis.z))
			sample["radians"]=spin_angle
			sample["dummy_offset"]=passenger[0].position.distance_to(p)
			if _derby_varied():
				sample["dizzy"]=dizzy;sample["physical_rough_load"]=derby_rough_load;sample["lateral_m"]=p.z-_course_center(p.x);sample["shock_contacts"]=derby_shock_count
		event("advanced_sample",sample)
		_update_ui()

func _finish_artist_chain()->void:
	if not artist_goals_review:
		_finish(chain_count>0,"CHAIN COMPLETE")
		return
	# Qualify solely from existing actual collision/contact chain graph.
	# A partial but real cascade still receives the existing point credit;
	# only progression to the next layout requires the measured goal.
	var met:=ArtistGoals.met(stage,chain_count,chain_depth,direct_hits)
	_finish(met,"CASCADE GOAL MET" if met else "CASCADE GOAL MISSED")

func _finish(success:bool,reason:String) -> void:
	if state!=State.RUNNING: return
	tire.freeze=true
	for b in passenger: b.freeze=true
	for b in chain_bodies: b.freeze=true
	state=State.RESULT
	var points:=0
	match mode:
		Mode.DERBY:
			var spins:=int(spin_angle/TAU)
			points=spins*100+(100 if success and not safe_stop else 0)
			last_result={"spins":spins,"radians":spin_angle,"dizzy":dizzy,"safety_stop":safe_stop,"passenger_bodies":passenger.size(),"joints":joints.size(),"points":points}
		Mode.RING:
			combo=combo+1 if success else 0
			points=100*maxi(1,combo) if success else 0
			last_result={"landed":success,"combo":combo,"tire_position":LabTrace.vec(tire.position),"pole_position":LabTrace.vec(pole.position),"distance":Vector2(tire.position.x-pole.position.x,tire.position.z-pole.position.z).length(),"target_radius":pole_target_radius,"flatness":absf(tire.global_basis.y.dot(Vector3.UP)),"points":points}
		Mode.GOLF:
			if success:
				total_par+=par
				points=maxi(10,100+25*(par-hole_strokes))
			last_result={"hole":stage+1,"strokes":hole_strokes,"total_strokes":total_strokes,"par":par,"total_par":total_par,"reached":success,"points":points,"lie":LabTrace.vec(lie),"tire_position":LabTrace.vec(tire.position),"goal":LabTrace.vec(goal),"goal_radius":goal_radius}
		Mode.ARTIST:
			points=chain_points
			last_result={"objects":chain_count,"chain_depth":chain_depth,"direct":direct_hits,"points":points,"one_tire":true}
			if artist_goals_review:
				last_result["goal_objects"]=ArtistGoals.objects(stage);last_result["goal_depth"]=ArtistGoals.depth(stage);last_result["goal_met"]=success;last_result["recordless"]=choice.recordless()
		Mode.SPEED:
			if success:
				speed_total_time+=elapsed
				points=next_checkpoint*100+maxi(0,200-int(elapsed/maxf(course_len/13.0,1.0)*100.0))
			last_result={"checkpoints":next_checkpoint,"required":checkpoints.size(),"time":elapsed,"finished":success,"points":points,"total_time":speed_total_time,"time_target_s":course_len/13.0,"course_revision":_course_revision()}
	score+=points
	last_result["distance_m"]=course_distance
	if mode in [Mode.SPEED,Mode.DERBY]:
		last_result["course_revision"]=_course_revision()
		if _derby_varied():
			last_result["peak_dizzy"]=derby_peak_dizzy;last_result["shock_contacts"]=derby_shock_count;last_result["recordless"]=choice.recordless()
		if speed_intent_review:
			last_result["launch_gate"]=speed_launch_gate.duplicate(true);last_result["recordless"]=choice.recordless()
		last_result["section_count"]=course_sections.size()
		last_result["reached_section"]=course_section+1
		last_result["terminal_position"]=LabTrace.vec(tire.position)
		last_result["horizontal_goal_m"]=goal.x-lie.x
	last_result["top_speed_kmh"]=top_speed*3.6
	last_result["duration_s"]=elapsed
	last_result["success"]=success;last_result["reason"]=reason;last_result["score"]=score
	if derby_time_review:
		last_result["qualified"]=DerbySafeTime.qualified(stage,success,safe_stop,elapsed)
		last_result["qualification_target_s"]=DerbySafeTime.target(stage)
		last_result["qualification_status"]="SAFE TIME QUALIFIED" if last_result.qualified else ("SAFE FINISH / TIME MISSED" if success else reason+" / RETRY")
	event("advanced_result",last_result)
	_save_record()
	_update_ui()

func _tire_contact(body:Node) -> void:
	if state!=State.RUNNING: return
	if mode==Mode.ARTIST and body is RigidBody3D and chain_origins.has(body.get_instance_id()):
		var id:=body.get_instance_id()
		if not chain_levels.has(id):
			chain_levels[id]=1;direct_hits+=1
			event("artist_direct",{"object":str(body.name),"speed":tire.linear_velocity.length()})
	if mode==Mode.DERBY and body is StaticBody3D and elapsed-last_derby_shock_time>.28:
		# Ground contact churn from the compound tread is not a crash.
		# Measure actual incoming velocity normal to the current hillside,
		# rather than total rolling speed on each body-enter callback.
		var p:=tire.position
		var n:=Vector3(_height(p.x-.15,p.z)-_height(p.x+.15,p.z),.30,_height(p.x,p.z-.15)-_height(p.x,p.z+.15)).normalized()
		var approach:=maxf(0.0,-last_velocity.dot(n))
		if approach>2.0:
			last_derby_shock_time=elapsed
			dizzy=clampf(dizzy+minf(7.0,approach*.8),0,100)
			if _derby_varied():
				derby_shock_count+=1;derby_peak_dizzy=maxf(derby_peak_dizzy,dizzy)
			event("derby_shock",{"normal_speed":approach,"position":LabTrace.vec(p),"dizzy":dizzy})
	if hit_cd<=0.0 and body is RigidBody3D:
		hit_cd=0.12
		event("advanced_contact",{"other":str(body.name),"speed":tire.linear_velocity.length()})
		foley.impact(tire.position,0,tire.linear_velocity.length())

func _chain_contact(other:Node,b:RigidBody3D) -> void:
	if state!=State.RUNNING or not other is RigidBody3D or other==tire: return
	var id:=b.get_instance_id()
	var other_id:=other.get_instance_id()
	if not chain_origins.has(other_id): return
	# Collision graph retained even if callbacks precede first measured fall.
	if not chain_contacts.has(id): chain_contacts[id]=[]
	if not chain_contacts[id].has(other_id):
		chain_contacts[id].append(other_id)
		event("artist_rigid_link",{"a":str(b.name),"b":str(other.name)})
	if not chain_contacts.has(other_id): chain_contacts[other_id]=[]
	if not chain_contacts[other_id].has(id): chain_contacts[other_id].append(id)

func _step_chain() -> void:
	# Propagate only via actual recorded rigid contacts. A physical chain
	# link must have fallen/moved; touching in the initial rack earns nothing.
	for b in chain_bodies:
		var id:=b.get_instance_id()
		if chain_labels.has(id): continue
		var moved:=b.position.distance_to(chain_origins[id])>0.36 or absf(b.global_basis.y.dot(Vector3.UP))<0.7
		if not moved: continue
		var level:=int(chain_levels.get(id,0))
		var via: int=0
		if level==0:
			for adjacent in chain_contacts.get(id,[]):
				if chain_labels.has(adjacent):
					var candidate:=int(chain_labels[adjacent])+1
					if level==0 or candidate<level:
						level=candidate;via=adjacent
		if level<=0: continue
		chain_levels[id]=level;chain_labels[id]=level
		chain_count+=1;chain_depth=maxi(chain_depth,level)
		var gain:=20+10*mini(level-1,9)
		chain_points+=gain
		event("artist_cascade",{"object":str(b.name),"parent":str(instance_from_id(via).name) if via!=0 and is_instance_valid(instance_from_id(via)) else "TIRE","depth":level,"points":gain,"total":chain_points,"position":LabTrace.vec(b.position)})
		_update_ui()

func _build_derby() -> void:
	course_len=DERBY_LENGTHS[stage];course_drop=DERBY_DROPS[stage]
	course_width=34.0 if _derby_varied() else [24.0,28.0,34.0][stage]
	course_limit=[260.0,370.0,500.0][stage]
	if _derby_varied():course_sections=["START RIDGE","BANKED ROLLERS","CROSS-SLOPE MEADOW","OFFSET CRESTS","ROLLING VALLEY","SAFE FINISH"]
	else:course_sections=["START RIDGE","OPEN MEADOW","WOODLAND BANK","ROLLING SHELF","DEEP VALLEY","SAFE FINISH"]
	lie=Vector3(-5,_height(-5,0),0)
	var end_z:=_course_center(course_len)
	goal=Vector3(course_len,_height(course_len,end_z),end_z)
	_ground(-14.0 if _derby_varied() else -8.0,course_len+5,-course_width*.5,course_width*.5,true)
	for i in range(1,course_sections.size()):
		var x:=lie.x+(goal.x-lie.x)*float(i)/float(course_sections.size())
		_gate(x,_course_center(x),course_width*.42,course_sections[i])
	_gate(goal.x,goal.z,course_width*.44,"SAFE FINISH")
	_build_course_dressing()

func _build_ring() -> void:
	course_len=17.0;course_width=7.0
	lie=Vector3(-5,0,0);pole_base=Vector3(4.5+float(stage)*0.3,0,0)
	goal=pole_base;pole_target_radius=maxf(.15,0.33-float(stage)*0.025)
	_ground(-10,19,-8,8)
	var pole_height:=0.40-float(stage)*0.025
	pole=AnimatableBody3D.new();pole.name="MovingPole";pole.sync_to_physics=true
	pole.collision_layer=1;pole.collision_mask=4
	props.add_child(pole);pole.position=pole_base
	var sh:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=0.11+float(stage)*0.025;cyl.height=pole_height;sh.shape=cyl
	sh.position.y=pole_height*0.5;pole.add_child(sh)
	var m:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=cyl.radius;cm.bottom_radius=cyl.radius;cm.height=pole_height;m.mesh=cm;m.material_override=warning_mat;m.position.y=pole_height*0.5;pole.add_child(m)
	var cap:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=cyl.radius*1.12;sphere.height=sphere.radius*2.0;cap.mesh=sphere;cap.material_override=metal_mat;pole.add_child(cap);cap.position.y=pole_height
	# Painted visual acceptance target shrinks as levels increase.
	_disc(pole,Vector3(0,0.013,0),pole_target_radius,Color("#dca445"))
	_disc(pole,Vector3(0,0.01,0),RING_RADIUS+0.1,Color("#405d6c"))
	_box(world_node,Vector3(0.08,0.02,6),Vector3(lie.x+0.15,0.012,0),warning_mat,false)
	for i in 12:
		_box(world_node,Vector3(0.035,0.018,0.30),Vector3(lie.x+float(i),0.012,0),metal_mat,false)
	_precision_hall(-10.0,19.0,8.0,"RING TOSS  /  TARGET CLUB")

func _build_golf() -> void:
	course_len=22.0+float(stage%6)*3.2+float(stage/6)*3.0
	course_width=7.0-float(stage%6)*0.25
	par=2+stage/6
	lie=Vector3(-4,_height(-4,0),0)
	# Real authored green alternates to either side. A neutral line
	# cannot solve the hole merely by gravity, even at minimum charge.
	var goal_z:float=(1. if stage%2==0 else -1.)*(2.60+minf(.50,float(stage)*.035))
	goal=Vector3(course_len-3,_height(course_len-3,goal_z),goal_z)
	goal_radius=1.65-float(stage%6)*0.10
	_ground(-7,course_len+3,-course_width,course_width)
	_terrain_disc(goal,goal_radius,Color("#68b86e"),0.027,true)
	_terrain_disc(goal,0.24,Color("#eaf3f8"),0.035,false)
	_box(world_node,Vector3(0.05,1.65,0.05),goal+Vector3.UP*0.85,warning_mat,false)
	_box(world_node,Vector3(0.62,0.32,0.055),goal+Vector3(0.30,1.45,0),warning_mat,false)
	# Fair alternate routes: avoid side bunkers, use optional bounce banks,
	# and increasingly offset the green. Central line remains a viable start.
	for i in 2+stage/7:
		var z:=(-1.0 if i%2==0 else 1.0)*(course_width-1.6)
		# The last hazard group guards the alternate route, not the narrow
		# final green approach; its optional ramp faces the opposite half.
		if i==int(2+stage/7)-1:z=-signf(goal_z)*(course_width-1.6)
		# Leave a playable final approach now that each green is off-axis.
		# Keep late bunker/ramp/obstacle groups intact and move them upstream.
		var x:=minf(5.0+float(i)*course_len/4.0,goal.x-7.5)
		var h:=Vector3(x,_height(x,z),z)
		hazards.append(h)
		_terrain_disc(h,1.25,Color("#c5a678"),0.027,false)
		_box(world_node,Vector3(1.0,0.9,1.0),Vector3(x+2,_height(x+2,-z)+0.45,-z),metal_mat,true)
		if stage>=6:
			var ramp:=_box(world_node,Vector3(2.0,0.18,1.4),Vector3(x+1.8,_height(x+1.8,z*0.60)+0.42,z*0.60),warning_mat,true)
			ramp.rotation.z=0.21
	_golf_surroundings()
func _golf_surroundings()->void:
	var turf:=_outdoor_material("leafy_grass",Color("#65875b"),Color("#4b6742"),3.3)
	for side in [-1,1]:
		_box(world_node,Vector3(course_len+15,.26,16.0),Vector3(course_len*.5,-.35,float(side)*(course_width+8.0)),turf,false)
		var tree:=_scenic_mesh("alpine_fir")
		if tree==null:continue
		tree=WebProfile.visual_mesh(tree,500)
		for i in 6:
			var x:=float(i)*course_len/5.0
			var z:=float(side)*(course_width+3.0+sin(i*1.7)*1.3)
			var t:=MeshInstance3D.new();t.mesh=tree;t.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc:=4.0/maxf(tree.get_aabb().size.y,.001)
			t.scale=Vector3.ONE*sc;t.position=Vector3(x,-tree.get_aabb().position.y*sc-.3,z);world_node.add_child(t)


func _build_artist() -> void:
	course_len=18+stage*5.0;course_width=7+float(stage)*.5
	lie=Vector3(-4,0,0);goal=Vector3(course_len-3,0,0)
	_ground(-7,course_len,-course_width,course_width)
	# A physical domino line with a small bend, a heavy final barrel and
	# crate cluster. All items are live Jolt rigid bodies on launch.
	var x:=1.0
	# Offset the whole actual cascade starter away from the neutral
	# rolling line; player must intentionally offset or aim toward it.
	var cascade_z:float=(1. if stage%2==0 else -1.)*(1.35+minf(.16,float(stage)*.04))
	for i in 12+stage*5:
		var z:=cascade_z+sin(float(i)*0.17)*float(stage)*0.20
		_artist_prop(Vector3(0.18,1.10,0.58),Vector3(x,0.56,z),1.2,0,ORANGE)
		x+=0.49
	var tail_z:=cascade_z+sin(float(11+stage*5)*0.17)*float(stage)*0.20
	_artist_prop(Vector3(0.72,0.72,0.72),Vector3(x+0.04,0.38,tail_z),2.1,1,CYAN)
	for i in 3:
		_artist_prop(Vector3(0.60,0.65,0.60),Vector3(x+0.85,0.34,tail_z+(i-1)*0.64),1.7,0,Color("#a36f47"))
	_precision_hall(-7.0,course_len,course_width,"AVALANCHE ARTIST  /  CASCADE STUDIO")

func _artist_prop(size:Vector3,pos:Vector3,mass:float,kind:int,color:Color) -> void:
	var b:=RigidBody3D.new();b.name="Cascade_%02d"%chain_bodies.size()
	b.mass=mass;b.freeze=true;b.continuous_cd=true;b.contact_monitor=true;b.max_contacts_reported=12;b.collision_layer=2;b.collision_mask=7
	b.linear_damp=0.22;b.angular_damp=0.4
	var mat:=PhysicsMaterial.new();mat.friction=0.48;mat.bounce=0.07;b.physics_material_override=mat
	var c:=CollisionShape3D.new();var m:=MeshInstance3D.new()
	if kind==1:
		var s:=CylinderShape3D.new();s.radius=0.36;s.height=0.72;c.shape=s;c.rotation.x=PI/2
		var cy:=CylinderMesh.new();cy.top_radius=0.36;cy.bottom_radius=0.36;cy.height=0.72;m.mesh=cy;m.rotation.x=PI/2
	else:
		var s:=BoxShape3D.new();s.size=size;c.shape=s
		var bm:=BoxMesh.new();bm.size=size;m.mesh=bm
	var surf:=_mat(color,0.10,.59)
	if kind==0:
		surf.albedo_texture=load("res://assets/terrain/farm_wood_albedo.jpg")
		surf.normal_enabled=true;surf.normal_texture=load("res://assets/terrain/farm_wood_normal.jpg")
		surf.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.material_override=surf
	# Visible scanned props are fit to the existing, unchanged collision boxes.
	if kind==1 or size.x>.4:
		var art:=_scenic_mesh("barrel" if kind==1 else "crate")
		if art!=null:
			art=WebProfile.visual_mesh(art,600)
			var box:=art.get_aabb()
			m.mesh=art;m.material_override=null;m.rotation=Vector3.ZERO
			m.scale=Vector3(size.x/maxf(box.size.x,.001),size.y/maxf(box.size.y,.001),size.z/maxf(box.size.z,.001))
			if kind==1:m.rotation.x=PI/2
			m.position=-(m.transform.basis*(box.position+box.size*.5))
	b.add_child(c);b.add_child(m);props.add_child(b);b.position=pos
	chain_bodies.append(b);chain_origins[b.get_instance_id()]=pos
	b.body_entered.connect(_chain_contact.bind(b))

func _build_speed() -> void:
	course_len=SPEED_LENGTHS[stage];course_drop=SPEED_DROPS[stage]
	course_width=[34.0,42.0,50.0][stage]
	course_limit=[230.0,330.0,440.0][stage]
	course_sections=["SUMMIT RELEASE","OPEN RIDGE","BANKED CHUTE","ROCKY TRAVERSE","HIGH VELOCITY STRAIGHT","VALLEY APPROACH","FINISH APPROACH"]
	lie=Vector3(-4,_height(-4,0),0);goal=Vector3(course_len-1,_height(course_len-1,_course_center(course_len-1)),_course_center(course_len-1))
	_ground(-8,course_len+4,-course_width*.5,course_width*.5,true)
	var count:int=[14,21,30][stage]
	for j in count:
		var x:float=12.0 if j==0 else 28.0+(course_len-50.0)*float(j)/float(count-1)
		var z:=_course_center(x)
		# Distinct broad and tighter physical acceptance gates: later courses
		# reward a well-chosen launch bearing, not simply passing X.
		# First visible timing portal tests the actual release bearing
		# before the broad physical valley begins naturally banking the tire.
		var width:float=[5.5,5.1,4.7][stage] if j==0 else course_width*(.44 if j%3!=1 else (.42-.012*stage))
		var label:="GATE %02d"%(j+1)
		if speed_intent_review and j==0:
			z+=SpeedIntent.lateral_offset(stage);width=SpeedIntent.half_width(stage)
			label="GATE 01 / "+SpeedIntent.side(stage)
		# One shared exact source of truth for visible posts and score plane.
		checkpoints.append(Vector3(x,_height(x,z),z));checkpoint_half_widths.append(width)
		_gate(x,z,width,label)
	_gate(goal.x,goal.z,course_width*.44,"FINISH")
	_build_course_dressing()

func _course_center(x:float) -> float:
	if mode not in [Mode.SPEED,Mode.DERBY]:return 0.0
	var start:float=5.0 if mode==Mode.DERBY else 4.0
	var f:=clampf((x+start)/(course_len+start),0.0,1.0)
	var width:float=([4.0,6.0,8.0][stage] if mode==Mode.SPEED else [2.4,3.8,5.4][stage])
	return width*sin(f*TAU*(1.0+.25*stage))*sin(f*PI)+width*.22*sin(f*TAU*3.0)*sin(f*PI)

func _height(x:float,z:float) -> float:
	if mode in [Mode.DERBY,Mode.SPEED]:
		var start:float=5.0 if mode==Mode.DERBY else 4.0
		var f:=clampf((x+start)/(course_len+start),0.0,1.0)
		var lateral:=z-_course_center(x)
		# Actual rolling shelves, long varied grade changes and off-axis
		# bank/ridge structures; continuous geometric height, not force rails.
		var profile:=sin(f*PI)
		var relief:float=course_drop*(.010 if mode==Mode.DERBY else .014)*sin(f*TAU*3.0)*profile
		relief+=course_drop*(.0028 if mode==Mode.DERBY else .0045)*sin(f*TAU*6.0+stage*.4)*profile
		var rim:=smoothstep(.38,.93,absf(lateral)/(course_width*.5))
		var bank:float=lateral*lateral*(.008 if mode==Mode.DERBY else .011)
		var edge_rock:=rim*(.8+stage*.58)*sin(x*.054+signf(lateral)*2.1+stage)*profile
		var micro:float=(.075 if mode==Mode.DERBY else .14)*sin(x*.22+z*.073)*profile
		return course_drop*(1.0-f)+relief+bank+edge_rock+micro+(DerbyTerrain.relief(x,lateral,course_len) if _derby_varied() else 0.0)
	if mode==Mode.GOLF:
		var f:=clampf((x+4)/maxf(course_len+4,1.0),0.0,1.0)
		return maxf(0.0,2.0-f*2.0)+sin(x*0.21+z*0.13)*float(stage%3)*0.10*sin(f*PI)
	return 0.0

func _ground(x0:float,x1:float,z0:float,z1:float,narrow:=false) -> void:
	if mode in [Mode.SPEED,Mode.DERBY]:
		_build_long_ground(x0,x1,z0,z1)
		return
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx:=ceili((x1-x0)/(2.0 if mode in [Mode.SPEED,Mode.DERBY] else 1.0));var nz:=ceili((z1-z0)/(2.0 if mode in [Mode.SPEED,Mode.DERBY] else 1.0))
	var dx:float=(x1-x0)/float(nx);var dz:float=(z1-z0)/float(nz)
	for i in nx:
		for j in nz:
			var x:=x0+float(i)*dx;var z:=z0+float(j)*dz
			for uv in [Vector2(x,z),Vector2(x+dx,z),Vector2(x,z+dz),Vector2(x+dx,z),Vector2(x+dx,z+dz),Vector2(x,z+dz)]:
				var pz:float=uv.y+(_course_center(uv.x) if narrow else 0.0)
				st.set_uv(Vector2(uv.x,pz)/3.2)
				st.set_normal(Vector3(_height(uv.x-0.1,pz)-_height(uv.x+0.1,pz),0.2,_height(uv.x,pz-0.1)-_height(uv.x,pz+0.1)).normalized())
				st.add_vertex(Vector3(uv.x,_height(uv.x,pz),pz))
	st.generate_tangents()
	var mesh:=st.commit();var mi:=MeshInstance3D.new();mi.mesh=mesh
	mi.material_override=ground_mat if mode in [Mode.GOLF,Mode.SPEED,Mode.DERBY] else track_mat
	world_node.add_child(mi)
	var body:=StaticBody3D.new();body.name="PhysicalCourse";body.collision_layer=1;body.collision_mask=6
	var pm:=PhysicsMaterial.new();pm.friction=0.73 if mode!=Mode.RING else 0.92;pm.bounce=0.04;body.physics_material_override=pm
	var sh:=CollisionShape3D.new();sh.shape=mesh.create_trimesh_shape();body.add_child(sh);world_node.add_child(body)

# Independent Trials terrain. Indexed metres-scale tiles share exact seam
# vertices and a single static collider body; not career regional streaming.
# The same mesh triangles are used by rendering and actual Jolt collision.
func _build_long_ground(x0:float,x1:float,z0:float,z1:float)->void:
	var body:=StaticBody3D.new();body.name="PhysicalCourse";body.collision_layer=1;body.collision_mask=6
	var pm:=PhysicsMaterial.new();pm.friction=.73;pm.bounce=.04;body.physics_material_override=pm
	world_node.add_child(body)
	var spacing:=1.0 if _derby_varied() else COURSE_SPACING_M
	var nz:=ceili((z1-z0)/spacing)
	var dz:float=(z1-z0)/float(nz)
	var start:=x0
	while start<x1-.01:
		var end:=minf(start+COURSE_TILE_M,x1)
		var nx:=ceili((end-start)/spacing)
		var dx:float=(end-start)/float(nx)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in nx+1:
			var x:float=start+i*dx
			for j in nz+1:
				var z:float=z0+j*dz+_course_center(x)
				st.set_uv(Vector2(x,z)/3.2)
				st.set_normal(Vector3(_height(x-.1,z)-_height(x+.1,z),.2,_height(x,z-.1)-_height(x,z+.1)).normalized())
				st.add_vertex(Vector3(x-start,_height(x,z),z))
		for i in nx:
			for j in nz:
				var a:=i*(nz+1)+j
				var b:=a+nz+1
				for v in [a,b,a+1,b,b+1,a+1]:st.add_index(v)
		if DisplayServer.get_name()!="headless":st.generate_tangents()
		var mesh:=st.commit()
		var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=ground_mat
		mi.position.x=start;world_node.add_child(mi)
		var sh:=CollisionShape3D.new();sh.shape=mesh.create_trimesh_shape();sh.position.x=start;body.add_child(sh)
		physical_course_tiles+=1;physical_course_triangles+=nx*nz*2
		start=end


func _precision_hall(x0:float,x1:float,half_width:float,title:String)->void:
	# Architectural sports hall with exact existing playing surfaces.
	# Everything beyond the legal course is visual; no rebound walls.
	var span:=x1-x0
	var center:=(x0+x1)*.5
	var dark:=_mat(Color("#172333"),.35,.58)
	var beam:=_mat(Color("#334f67"),.60,.37)
	var trim:=_mat(Color("#b66e39") if mode==Mode.ARTIST else Color("#528ea7"),.25,.42)
	var lamp:=_mat(Color("#ebe2c8"),.0,.38)
	lamp.emission_enabled=true;lamp.emission=lamp.albedo_color;lamp.emission_energy_multiplier=1.5
	_box(world_node,Vector3(span+8,.22,half_width*2+8),Vector3(center,-.23,0),dark,false)
	for side in [-1,1]:
		var z:=float(side)*(half_width+2.6)
		_box(world_node,Vector3(span+5,4.0,.25),Vector3(center,2,z),dark,false)
		_box(world_node,Vector3(span+5,.10,.08),Vector3(center,2.7,z-float(side)*.16),trim,false)
		for i in ceili(span/4.0)+1:
			var x:=x0+float(i)*4.0
			_box(world_node,Vector3(.20,4.8,.22),Vector3(x,2.4,z),beam,false)
			_box(world_node,Vector3(1.7,.08,.14),Vector3(x,3.8,z-float(side)*.25),lamp,false)
	_box(world_node,Vector3(.36,5.5,half_width*2+5.0),Vector3(x1+2.0,2.75,0),dark,false)
	var sign:=Label3D.new();sign.text=title;sign.font=font;sign.font_size=92;sign.pixel_size=.027;sign.modulate=Color("#eaf3f8")
	world_node.add_child(sign);sign.position=Vector3(x1+1.79,4.0,0);sign.rotation.y=-PI/2
func _shoulder_y(x:float,side:float,far:float)->float:
	var base:=_height(x,_course_center(x)+side*course_width*.5)
	var near:=base-far*.18+sin(x*.041+side)*sin(far*.10)*far*.24
	if far<=60.0:return near
	var boundary:=base-60.0*.18+sin(x*.041+side)*sin(6.0)*60.0*.24
	var f:=smoothstep(60.0,230.0,far)
	var ridge:=sin(x*.016+side*1.9)*.49+cos(x*.007+far*.012)*.36+sin(x*.061+far*.047)*.09+sin(x*.143+side*far*.083)*.06
	return lerpf(boundary,base-25.0+ridge*(90.0 if mode==Mode.SPEED else 27.0),f)
func _build_course_dressing()->void:
	if DisplayServer.get_name()=="headless":return # strictly render-only; identical physical course
	# Bounded roadside visual markers and genuine track-side geometric features.
	# Offline scanned materials used exclusively from the existing repository.
	# The physical course has open edges and a real out-of-route failure.
	# Surrounding slopes are continuous visual geometry, not floating strips.
	var rocky:=mode==Mode.SPEED
	var terrain_mat:=_outdoor_material("rock_ground_02" if rocky else "grass_path_2",Color("#7f8a96") if rocky else Color("#718c61"),Color("#45515b") if rocky else Color("#526f45"),4.2)
	for side in [-1,1]:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count_x:=ceili((course_len+18.0)/(12.0 if WebProfile.compatibility() else 9.0))
		var count_z:=24
		for i in count_x:
			for j in count_z:
				var corners:=[Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
				if side<0:corners.reverse()
				for corner in corners:
					var x:float=-9.0+(i+corner.x)*(course_len+18.0)/count_x
					var fi:float=j+corner.y
					var far:float=fi*7.5 if fi<=8.0 else 60.0+(fi-8.0)*15.0
					var z:float=_course_center(x)+float(side)*(course_width*.5+far)
					var y:float=_shoulder_y(x,float(side),far)
					st.set_uv(Vector2(x,z)/4.5)
					st.add_vertex(Vector3(x,y-.04,z))
		st.generate_normals()
		st.generate_tangents()
		var broad:=MeshInstance3D.new();broad.mesh=st.commit();broad.material_override=terrain_mat

		broad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_node.add_child(broad)
	var edge:=_mat(Color("#cf8534") if rocky else Color("#517f42"),0,.72)
	var rock:=_scenic_mesh("boulder")
	if rock==null:
		var fallback:=SphereMesh.new();fallback.radial_segments=7;fallback.rings=4
		rock=fallback
	rock=WebProfile.visual_mesh(rock,350)
	var boulders:=MultiMeshInstance3D.new();boulders.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boulders.multimesh=MultiMesh.new();boulders.multimesh.transform_format=MultiMesh.TRANSFORM_3D;boulders.multimesh.mesh=rock
	var count:=mini(240,ceili(course_len/13.0)*2)
	boulders.multimesh.instance_count=count
	var random:=RandomNumberGenerator.new();random.seed=2641+stage*113+mode*19
	for i in count:
		var x:=clampf(float(i/2)*course_len/float(maxi(1,count/2))+random.randf_range(-7.0,7.0),0.0,course_len)
		var sign_z:=-1.0 if i%2==0 else 1.0
		var far:=random.randf_range(1.4,6.0)
		var z:=_course_center(x)+sign_z*(course_width*.5+far)
		var size:=random.randf_range(1.0,3.8 if rocky else 2.2)
		var bounds:=rock.get_aabb()
		var sc:=size/maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
		var basis:=Basis(Vector3.UP,random.randf_range(0,TAU)).scaled(Vector3(sc,sc*.77,sc))
		var origin:=Vector3(x,_shoulder_y(x,sign_z,far)-bounds.position.y*sc*.77-.16,z)
		boulders.multimesh.set_instance_transform(i,Transform3D(basis,origin))
	world_node.add_child(boulders)
	if not rocky:
		var tree:=_scenic_mesh("alpine_fir")
		if tree!=null:
			tree=WebProfile.visual_mesh(tree,500)
			var grove:=MultiMeshInstance3D.new();grove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grove.multimesh=MultiMesh.new();grove.multimesh.transform_format=MultiMesh.TRANSFORM_3D;grove.multimesh.mesh=tree
			var trees:=mini(110,ceili(course_len/20.0)*2)
			grove.multimesh.instance_count=trees
			var size_y:=maxf(tree.get_aabb().size.y,.001)
			for i in trees:
				var x:=clampf(float(i/2)*course_len/float(maxi(1,trees/2))+random.randf_range(-10,10),0.0,course_len)
				var side:=1.0 if i%2==0 else -1.0
				var far:=random.randf_range(7.5,17.0)
				var z:=_course_center(x)+side*(course_width*.5+far)
				var y:=_shoulder_y(x,side,far)
				var scale:=random.randf_range(3.0,6.0)/size_y
				grove.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,random.randf_range(0,TAU)).scaled(Vector3.ONE*scale),Vector3(x,y-tree.get_aabb().position.y*scale,z)))
			world_node.add_child(grove)
	var interval:=60.0 if rocky else 48.0
	for i in ceili(course_len/interval):
		var x:=i*interval
		for side in [-1,1]:
			var z:float=_course_center(x)+float(side)*course_width*.47
			_box(world_node,Vector3(.14,.80,.14),Vector3(x,_height(x,z)+.4,z),edge,false)

func _scenic_mesh(id:String)->Mesh:
	var scene:=load("res://assets/models/"+id+".glb") as PackedScene
	if scene==null:return null
	var instance:=scene.instantiate()
	var found:=instance.find_children("*","MeshInstance3D",true,false)
	var m:Mesh=found[0].mesh if not found.is_empty() else null
	instance.free()
	return m

func _new_tire(r:float,w:float,open:bool,horizontal:bool) -> RigidBody3D:
	var b:=RigidBody3D.new();b.name="TrialTire"
	var actual:=not choice.selected_id.is_empty();var spec:=choice.spec()
	b.mass=float(spec.mass) if actual else (30.0 if mode==Mode.DERBY else (8.0 if mode==Mode.RING else 20.0))
	if actual:b.inertia=choice.inertia(horizontal)
	b.continuous_cd=true;b.contact_monitor=true;b.max_contacts_reported=24;b.collision_layer=4;b.collision_mask=3
	b.linear_damp=.015 if mode==Mode.SPEED else (.04 if mode==Mode.DERBY else (.045 if mode==Mode.GOLF else .08))
	b.angular_damp=.035 if mode==Mode.SPEED else (.045 if mode==Mode.DERBY else (.15 if mode!=Mode.RING else 1.2))
	if mode in [Mode.SPEED,Mode.DERBY]:
		b.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		b.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		# Escalating downhill speed through less aerodynamic/rolling drag, not
		# velocity injection. The first course remains accessible.
		b.linear_damp=([.085,.055,.038][stage] if mode==Mode.SPEED else .055)
		b.angular_damp=([.09,.065,.045][stage] if mode==Mode.SPEED else .045)
	var pm:=PhysicsMaterial.new();pm.friction=1.0 if mode==Mode.RING else 0.74;pm.bounce=0.18 if mode!=Mode.RING else 0.02;b.physics_material_override=pm
	var wheel_transform:=Basis(Vector3.RIGHT,PI/2) if horizontal else Basis.IDENTITY
	if open:
		# Compound convex tyre wall leaves the central bore physically open.
		# Pole and dummy cannot pass through rubber, only the actual aperture.
		var count:=24
		var cord:=r-float(spec.bead_radius) if actual else r*0.43
		var radial:=r-cord*0.5
		for i in count:
			var theta:=TAU*float(i)/float(count)
			var sh:=CollisionShape3D.new();var box:=BoxShape3D.new()
			box.size=Vector3(cord,TAU*radial/float(count)*1.15,w)
			sh.shape=box
			sh.transform=Transform3D(wheel_transform*Basis(Vector3.BACK,theta),wheel_transform*Vector3(cos(theta)*radial,sin(theta)*radial,0))
			b.add_child(sh)
	else:
		var shape:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=r;cyl.height=w;shape.shape=cyl;shape.rotation.x=PI/2;b.add_child(shape)
	var mi:=MeshInstance3D.new();mi.mesh=choice.mesh() if actual else TireMesh.build_carcass(r,w,1.0,128);mi.material_override=choice.material() if actual and mode!=Mode.DERBY else _tire_material(r,w,mode==Mode.DERBY)
	if horizontal: mi.rotation.x=PI/2
	b.add_child(mi)
	if mode==Mode.RING:
		# Plane stays horizontal by gyroscopic toss stabilization, with no
		# steering, homing, or scripted landing. The bore is still collidable.
		b.axis_lock_angular_x=true;b.axis_lock_angular_z=true
	return b

func _build_dummy(center:Vector3) -> void:
	# A stylized foam crash dummy, never medical injury simulation. Seven pin
	# joints and seven distinct rigid bodies articulate inside a transparent
	# tire. Harness attaches the dummy torso to axle; wheel contact via a
	# separate collision layer is intentionally disabled for passenger safety.
	var torso:=_dummy_piece("Torso",Vector3(0.23,0.40,0.18),center+Vector3(0,0.04,0),3.0,ORANGE)
	var head:=_dummy_piece("Head",Vector3(0.23,0.23,0.23),center+Vector3(0,0.34,0),1.1,Color("#f3cf86"),true)
	_joint(tire,torso,center)
	_joint(torso,head,center+Vector3(0,0.23,0))
	for side in [-1,1]:
		var arm:=_dummy_piece("Arm"+str(side),Vector3(0.12,0.28,0.12),center+Vector3(side*0.19,0.04,0),0.7,CYAN)
		var leg:=_dummy_piece("Leg"+str(side),Vector3(0.15,0.31,0.16),center+Vector3(side*0.095,-0.30,0),0.85,Color("#28638d"))
		_joint(torso,arm,center+Vector3(side*0.12,0.18,0))
		_joint(torso,leg,center+Vector3(side*0.09,-0.15,0))
	var belt:=_dummy_piece("Harness",Vector3(0.25,0.08,0.22),center+Vector3(0,-0.08,0),0.35,Color("#f0f3f5"))
	_joint(torso,belt,center+Vector3(0,-0.08,0))
	event("derby_dummy",{"bodies":passenger.size(),"joints":joints.size()})

func _dummy_piece(n:String,size:Vector3,pos:Vector3,mass:float,col:Color,round_shape:=false) -> RigidBody3D:
	var b:=RigidBody3D.new();b.name=n;b.mass=mass;b.collision_layer=8;b.collision_mask=1;b.linear_damp=0.25;b.angular_damp=0.55
	b.continuous_cd=true
	b.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	b.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	b.linear_damp=.14
	b.angular_damp=.30
	var c:=CollisionShape3D.new();var mi:=MeshInstance3D.new()
	if round_shape:
		var sphere:=SphereShape3D.new();sphere.radius=size.x*0.5;c.shape=sphere
		var m:=SphereMesh.new();m.radius=sphere.radius;m.height=sphere.radius*2.0;mi.mesh=m
	else:
		var cap:=CapsuleShape3D.new();cap.radius=minf(size.x,size.z)*0.5;cap.height=maxf(size.y,cap.radius*2.0);c.shape=cap
		var m:=CapsuleMesh.new();m.radius=cap.radius;m.height=cap.height;mi.mesh=m
	mi.material_override=_mat(col,0.08,0.62)
	b.add_child(c);b.add_child(mi);active.add_child(b);b.position=pos
	passenger.append(b)
	return b

func _joint(a:RigidBody3D,b:RigidBody3D,pos:Vector3) -> void:
	var j:=PinJoint3D.new();active.add_child(j);j.position=pos
	j.node_a=j.get_path_to(a);j.node_b=j.get_path_to(b)
	j.exclude_nodes_from_collision=true
	joints.append(j)

func _in_hazard(p:Vector3) -> bool:
	for h in hazards:
		if Vector2(p.x-h.x,p.z-h.z).length()<1.25 and p.y<_height(p.x,p.z)+0.9: return true
	return false

func _mat(c:Color,metal:float=0.0,rough:float=0.66) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=rough
	return m

func _outdoor_material(scan:String,tint:Color,far_color:Color,tile:float)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/trials_outdoor.gdshader")
	mat.set_shader_parameter("scan_color",load("res://assets/terrain/"+scan+"_albedo.jpg"))
	mat.set_shader_parameter("scan_normal",load("res://assets/terrain/"+scan+"_normal.jpg"))
	mat.set_shader_parameter("scan_rough",load("res://assets/terrain/"+scan+"_roughness.jpg"))
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("far_color",far_color)
	mat.set_shader_parameter("tile_m",tile)
	return mat
func _ground_material() -> Material:
	if mode==Mode.SPEED:
		var scans:=["rock_ground_02","rocks_ground_01","rock_ground"]
		var tints:=[Color("#929aa4"),Color("#a8b7c8"),Color("#837f79")]
		var far:=[Color("#38424b"),Color("#647c90"),Color("#443c38")]
		return _outdoor_material(scans[stage],tints[stage],far[stage],[2.5,2.0,1.5][stage])
	if mode==Mode.DERBY:
		return _outdoor_material(["leafy_grass","grass_path_2","damp_field"][stage],[Color("#78936a"),Color("#a5aa77"),Color("#789a74")][stage],[Color("#516744"),Color("#756d4d"),Color("#466849")][stage],2.0)
	if mode==Mode.GOLF:return _outdoor_material("leafy_grass",Color("#78966b"),Color("#4b6742"),2.8)
	var m:=_mat(Color.WHITE,0,0.86)
	var name:="rock_ground_02" if mode==Mode.SPEED else "leafy_grass"
	m.albedo_texture=load("res://assets/terrain/"+name+"_albedo.jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/terrain/"+name+"_normal.jpg")
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if mode in [Mode.SPEED,Mode.DERBY]:
		m.albedo_color=Color(.40,.56,.35) if mode==Mode.DERBY else Color(.50,.54,.60)
		m.roughness_texture=load("res://assets/terrain/"+name+"_roughness.jpg")
	return m

func _tire_material(r:float,w:float,translucent:bool) -> Material:
	if translucent:
		var m:=_mat(Color(0.35,0.69,0.79,0.32),0.18,0.28)
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		return m
	var mat:ShaderMaterial=rubber_mat.duplicate()
	mat.set_shader_parameter("radius",r);mat.set_shader_parameter("width",w);mat.set_shader_parameter("tread",1.0)
	return mat

func _box(parent:Node3D,size:Vector3,pos:Vector3,mat:Material,solid:bool) -> Node3D:
	var obj:Node3D=StaticBody3D.new() if solid else Node3D.new()
	parent.add_child(obj);obj.position=pos
	var mi:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;mi.mesh=mesh;mi.material_override=mat;obj.add_child(mi)
	if solid:
		var shape:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;shape.shape=sh;obj.add_child(shape)
	return obj

func _disc(parent:Node3D,pos:Vector3,r:float,color:Color) -> void:
	var mi:=MeshInstance3D.new();var c:=CylinderMesh.new();c.top_radius=r;c.bottom_radius=r;c.height=0.009;c.radial_segments=72;mi.mesh=c;mi.material_override=_mat(color,0.02,0.7)
	parent.add_child(mi);mi.position=pos

# Match the exact triangles used by the Golf collision terrain rather than
# floating a flat disk at the center height on a sloped green.
func _golf_mesh_height(x:float,z:float) -> float:
	var x0:=-7.0;var x1:=course_len+3.0
	var z0:=-course_width;var z1:=course_width
	var dx:=(x1-x0)/float(ceili(x1-x0))
	var dz:=(z1-z0)/float(ceili(z1-z0))
	var gx:=clampf((x-x0)/dx,0.0,float(ceili(x1-x0))-0.0001)
	var gz:=clampf((z-z0)/dz,0.0,float(ceili(z1-z0))-0.0001)
	var bx:=x0+floorf(gx)*dx;var bz:=z0+floorf(gz)*dz
	var u:=fposmod(gx,1.0);var v:=fposmod(gz,1.0)
	var a:=_height(bx,bz);var b:=_height(bx+dx,bz);var c:=_height(bx,bz+dz)
	if u+v<=1.0: return a*(1.0-u-v)+b*u+c*v
	var d:=_height(bx+dx,bz+dz)
	return b*(1.0-v)+c*(1.0-u)+d*(u+v-1.0)

func _terrain_disc(center:Vector3,radius:float,color:Color,lift:float,textured:bool) -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 8:
		var r0:=radius*float(row)/8.0;var r1:=radius*float(row+1)/8.0
		for col in 64:
			var a:=TAU*float(col)/64.0;var b:=TAU*float(col+1)/64.0
			var pa:=Vector2(cos(a),sin(a));var pb:=Vector2(cos(b),sin(b))
			for p in [pa*r0,pa*r1,pb*r1,pa*r0,pb*r1,pb*r0]:
				var x:float=center.x+p.x;var z:float=center.z+p.y
				st.set_uv(Vector2(x,z)/3.2)
				st.set_normal(Vector3(_height(x-0.1,z)-_height(x+0.1,z),0.2,_height(x,z-0.1)-_height(x,z+0.1)).normalized())
				st.add_vertex(Vector3(x,_golf_mesh_height(x,z)+lift,z))
	st.generate_tangents()
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=_mat(color,0,0.88)
	if textured:
		mat.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
		mat.normal_enabled=true
		mat.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg")
	mi.material_override=mat
	world_node.add_child(mi)

func _gate(x:float,z:float,width:float,text:String) -> void:
	var y:=_height(x,z)
	for side in [-1,1]:
		_box(world_node,Vector3(0.10,2.4,0.10),Vector3(x,y+1.2,z+side*width),warning_mat,false)
	_box(world_node,Vector3(0.12,0.15,width*2.0),Vector3(x,y+2.35,z),warning_mat,false)
	var l:=Label3D.new();l.text=text;l.font=font;l.font_size=64;l.pixel_size=0.012;l.outline_size=3;l.modulate=WHITE
	world_node.add_child(l);l.position=Vector3(x-0.09,y+2.62,z);l.rotation.y=-PI/2
	# Gate labels are visible reference marks, not colliders.
	for j in 9:
		var zz:=z-width+float(j)*width/4.0
		_box(world_node,Vector3(0.12,0.014,width*0.15),Vector3(x,_height(x,zz)+0.045,zz),warning_mat,false)

func _setup_lights() -> void:
	var w:=WorldEnvironment.new();var e:=Environment.new();w.environment=e
	var sky:=Sky.new();var panorama:=PanoramaSkyMaterial.new()
	panorama.panorama=load("res://assets/skies/table_mountain_1_puresky.hdr")
	sky.sky_material=panorama;e.sky=sky;e.background_mode=Environment.BG_SKY;e.background_energy_multiplier=0.58
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_sky_contribution=0.80;e.ambient_light_energy=0.57;e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility();e.ssil_enabled=DesktopVisualQuality.active() and not WebProfile.compatibility()
	var attr:=CameraAttributesPhysical.new();attr.exposure_aperture=8.0;attr.exposure_shutter_speed=400;attr.exposure_sensitivity=100.0;w.camera_attributes=attr
	add_child(w)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,-130,0);sun.light_intensity_lux=70000;sun.light_temperature=5500;sun.shadow_enabled=true;sun.directional_shadow_max_distance=110
	add_child(sun)
	if mode in [Mode.SPEED,Mode.DERBY,Mode.GOLF]:
		sun.light_intensity_lux=45000.0
		WebProfile.apply_environment(w,Color("#dce4ef"),.34)
		WebProfile.apply_sun(sun,Color("#fff6e2"),.82)
		if WebProfile.compatibility():e.tonemap_exposure=.92
		if mode in [Mode.SPEED,Mode.DERBY,Mode.GOLF]:
			var outdoor:=ShaderMaterial.new();outdoor.shader=preload("res://shaders/trials_sky.gdshader")
			outdoor.set_shader_parameter("panorama",load("res://assets/skies/table_mountain_1_puresky.hdr"))
			outdoor.set_shader_parameter("horizon",Color("#9daeb4"))
			sky.sky_material=outdoor
			e.fog_enabled=true
			e.fog_light_color=Color("#8297a4")
			e.fog_density=.0010
			e.fog_sky_affect=.07
			e.fog_aerial_perspective=0.0
		# Do not request unsupported screen-space lighting on Compatibility.
		if WebProfile.compatibility():e.ssil_enabled=false
	else:
		WebProfile.apply_environment(w,Color("#dce4ef"),.34)
		WebProfile.apply_sun(sun,Color("#fff6e2"),.82)
	StandaloneLighting.install(self,w,sun,str(Mode.keys()[mode]).to_lower())

func _process(delta:float) -> void:
	if not drone_enabled and camera_choice==0 and state==State.RUNNING and is_instance_valid(tire):
		var p:Vector3=tire.global_position
		var v:Vector3=tire.linear_velocity
		if not skate.active:skate.resume(camera)
		camera.fov=SkateCameraRig.VERTICAL_FOV
		skate.step(camera,p,v,delta/maxf(Engine.time_scale,.01),null,_height,SkateCameraRig.comfort(camera),_trial_radius())
		camera_pos=camera.position;camera_focus=skate.focal
		foley.update_roll(v.length(),true,0,"DIRT",p,false,false)
		_update_trial_optics(delta)
		return
	if skate.active:skate.reset()
	camera.fov=60.0
	if drone_enabled:
		if state==State.AIM:_update_preview()
		var p:Vector3=tire.global_position if is_instance_valid(tire) else (ghost.global_position if is_instance_valid(ghost) else lie)
		var v:Vector3=tire.linear_velocity if is_instance_valid(tire) else Vector3.ZERO
		formation.step(camera,p,v,_trial_radius(),delta/maxf(Engine.time_scale,.01))
		camera_pos=camera.position
		camera_focus=p
		foley.update_roll(v.length(),state==State.RUNNING,0,"DIRT",p,false,false)
		_update_trial_optics(delta)
		return
	formation.stop()
	if state==State.AIM:
		camera_pos=camera_pos.lerp(lie+Vector3(-6,5.6,6.0),minf(delta*3.0,1.0))
		camera_focus=camera_focus.lerp(_aim_focus(),minf(delta*3.0,1.0))
		_update_preview()
	elif is_instance_valid(tire):
		var focus:=tire.position
		var chase:=Vector3(-5,3.7,4.2)
		if state==State.RESULT or state==State.COMPLETE:
			focus=goal if mode in [Mode.RING,Mode.GOLF] and last_result.get("success",false) else tire.position
			chase=Vector3(-4,5.5,6.0)
		camera_pos=camera_pos.lerp(focus+chase,minf(delta*3.0,1.0));camera_focus=camera_focus.lerp(focus,minf(delta*4.5,1.0))
	camera.position=camera_pos
	if camera.position.distance_to(camera_focus)>0.1: camera.look_at(camera_focus)
	if is_instance_valid(tire): foley.update_roll(tire.linear_velocity.length(),state==State.RUNNING,0,"DIRT",tire.position,false,false)
	_update_trial_optics(delta)

func _update_trial_optics(dt:float)->void:
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(dt/maxf(Engine.time_scale,.01),("TRIAL_SKATE_CAM" if skate.active else "TRIAL_WIDE") if state==State.RUNNING else "LAUNCH_WIDE",camera,optics_light_root)

func _aim_focus()->Vector3:
	if mode in [Mode.SPEED,Mode.DERBY]:
		var x:=lie.x+15.0
		var z:=_course_center(x)
		return Vector3(x,_height(x,z)+1.2,z)
	return Vector3(lerpf(lie.x,goal.x,.35),lie.y*.4,lerpf(lie.z,goal.z,.35))

func _update_preview() -> void:
	if not is_instance_valid(ghost) or not is_instance_valid(guide): return
	var cache:=Vector3(power,aim,offset+pitch*0.001)
	if cache.is_equal_approx(ghost_cache): return
	ghost_cache=cache
	var start:=lie+Vector3(0,0,offset if mode!=Mode.GOLF else 0)
	start.y=_height(start.x,start.z)+(0.95 if mode==Mode.RING else _trial_radius()+.03)
	ghost.position=start
	ghost.rotation=Vector3(PI/2 if mode==Mode.RING else 0,-deg_to_rad(aim),0)
	var dir:=Vector3(cos(deg_to_rad(aim)),0,sin(deg_to_rad(aim)))
	var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	if mode==Mode.RING:
		var velocity:=dir*power*cos(deg_to_rad(pitch))+Vector3.UP*power*sin(deg_to_rad(pitch))
		for i in 12:
			var a:=float(i)*0.09;var b:=a+0.048
			mesh.surface_add_vertex(start+velocity*a+Vector3.DOWN*4.91*a*a);mesh.surface_add_vertex(start+velocity*b+Vector3.DOWN*4.91*b*b)
	else:
		for i in 16:
			var a:=start+dir*float(i)*0.65;var b:=a+dir*0.33
			a.y=_height(a.x,a.z)+0.075;b.y=_height(b.x,b.z)+0.075
			mesh.surface_add_vertex(a);mesh.surface_add_vertex(b)
	mesh.surface_end();guide.mesh=mesh

func _record_section()->String:
	var section:String=TITLES[mode]+" / EXPEDITION" if mode in [Mode.SPEED,Mode.DERBY] else (TITLES[mode]+" / EXTENDED" if mode in [Mode.RING,Mode.ARTIST] else TITLES[mode])
	if mode in [Mode.GOLF,Mode.ARTIST]:section+=" / AIM REVISION 2"
	return section if choice.selected_id.is_empty() else section+" / TIRE "+choice.selected_id
func _load_record() -> void:
	best_score=0;best_time=0.
	if choice.recordless():return
	var cfg:=ConfigFile.new()
	if cfg.load(RECORD_PATH)==OK:
		best_score=int(cfg.get_value(_record_section(),"score",0))
		best_time=float(cfg.get_value(_record_section(),"time",0.0))
func _save_record() -> void:
	if DeveloperSandboxSession.enabled or choice.recordless():return
	var cfg:=ConfigFile.new();cfg.load(RECORD_PATH)
	best_score=maxi(best_score,score);cfg.set_value(_record_section(),"score",best_score)
	if mode==Mode.SPEED and state==State.RESULT and last_result.get("finished",false):
		var t:float=last_result.time
		var stage_key:="time_%d"%(stage+1)
		var prev:=float(cfg.get_value(_record_section(),stage_key,0.0))
		if prev<=0 or t<prev: cfg.set_value(_record_section(),stage_key,t)
		best_time=t if best_time<=0 else minf(t,best_time)
		cfg.set_value(_record_section(),"time",best_time)
	if mode==Mode.GOLF and state==State.COMPLETE:
		var previous:int=cfg.get_value(_record_section(),"best_strokes",99999)
		cfg.set_value(_record_section(),"best_strokes",mini(previous,total_strokes))
	cfg.save(RECORD_PATH)

func _unhandled_key_input(ev:InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	match ev.keycode:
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
			event("camera_manual",{"formation":drone_enabled})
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
			if state==State.AIM: offset_slider.value-=0.15
		KEY_E:
			if state==State.AIM: offset_slider.value+=0.15

func _label(t:String,size:int,color:Color=WHITE,display:=true) -> Label:
	var l:=Label.new();l.text=t;l.add_theme_color_override("font_color",color);l.add_theme_font_size_override("font_size",size)
	if display:l.add_theme_font_override("font",font)
	return l
func _style(bg:Color,accent:Color) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=accent;s.border_width_top=3;s.set_corner_radius_all(7)
	s.content_margin_left=15;s.content_margin_right=15;s.content_margin_top=8;s.content_margin_bottom=8
	return s
func _slider(parent:Container,title:String,min_v:float,max_v:float,value:float,step_v:float,cb:Callable) -> HSlider:
	var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(box);box.add_child(_label(title,20,CYAN))
	var s:=HSlider.new();s.min_value=min_v;s.max_value=max_v;s.step=step_v;s.value=value;s.custom_minimum_size.y=30;s.value_changed.connect(cb);s.value_changed.connect(func(_v):_update_ui());box.add_child(s)
	return s

func _build_ui() -> void:
	var canvas:=CanvasLayer.new();add_child(canvas)
	var root:=Control.new();root.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar:=HBoxContainer.new();root.add_child(bar);bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);bar.offset_left=24;bar.offset_right=-24;bar.offset_top=19
	var left:=PanelContainer.new();left.add_theme_stylebox_override("panel",_style(Color("#102030d9"),ORANGE));left.custom_minimum_size.x=350;bar.add_child(left)
	var a:=VBoxContainer.new();left.add_child(a)
	a.add_child(_label(TITLES[mode],35));top_label=_label("",23,CYAN);a.add_child(top_label)
	a.add_child(_label("A/D aim · W/S power · Q/E line · ESC pause",14,ORANGE))
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(spacer)
	var right:=PanelContainer.new();right.custom_minimum_size.x=315;right.add_theme_stylebox_override("panel",_style(Color("#102030d9"),CYAN));bar.add_child(right)
	var b:=VBoxContainer.new();right.add_child(b);score_label=_label("",38);b.add_child(score_label);record_label=_label("",17,CYAN);b.add_child(record_label)
	var info:=PanelContainer.new();trial_status=info;info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var c:=VBoxContainer.new();info.add_child(c);status_label=_label("",28);c.add_child(status_label);info_label=_label("",17,CYAN);c.add_child(info_label)
	var bottom:=PanelContainer.new();trial_controls=bottom;root.add_child(bottom);bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM);bottom.grow_vertical=Control.GROW_DIRECTION_BEGIN;bottom.offset_left=-540;bottom.offset_right=540;bottom.offset_top=-224;bottom.offset_bottom=-18;bottom.add_theme_stylebox_override("panel",_style(Color("#102030e8"),ORANGE))
	var column:=VBoxContainer.new();bottom.add_child(column)
	var tire_row:=HBoxContainer.new();dock_tire_row=tire_row;column.add_child(tire_row);tire_row.add_child(_label("TIRE",20,CYAN))
	choice.build_picker(tire_row,choose_tire,_fit_tire,"Calibrated dummy tire" if mode==Mode.DERBY else ("Calibrated open ring" if mode==Mode.RING else "Calibrated challenge tire"))
	tire_choice_label=_label("",16,WHITE,false);tire_choice_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;tire_choice_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tire_row.add_child(tire_choice_label)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",18);column.add_child(row)
	power_slider=_slider(row,"LAUNCH POWER [W/S]",2,14,9,0.25,func(v:float):power=v)
	# Golf continues from the physical lie: a missed shot can be beside
	# or beyond the green. Keep all other precision modes' forward aim,
	# but permit actual 360-degree recovery shots in golf.
	var aim_limit:=180.0 if mode==Mode.GOLF else 35.0
	angle_slider=_slider(row,"AIM [A/D]",-aim_limit,aim_limit,0,0.25,func(v:float):aim=v)
	extra_slider=_slider(row,"ELEVATION",20,64,45,1,func(v:float):pitch=v)
	offset_slider=_slider(row,"START OFFSET [Q/E]",-1.6,1.6,0,0.05,func(v:float):offset=v)
	extra_slider.get_parent().visible=mode==Mode.RING
	offset_slider.get_parent().visible=mode!=Mode.GOLF
	launch_button=Button.new();launch_button.custom_minimum_size=Vector2(180,48);launch_button.add_theme_font_override("font",font);launch_button.add_theme_font_size_override("font_size",28);launch_button.add_theme_stylebox_override("normal",_style(ORANGE,ORANGE));launch_button.add_theme_color_override("font_color",Color("#152333"));launch_button.pressed.connect(advance);row.add_child(info);row.add_child(launch_button)
	_install_timing_hud(row)
	get_viewport().size_changed.connect(_update_ui)
	trial_progress=ProgressBar.new();root.add_child(trial_progress)
	trial_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	trial_progress.offset_left=24;trial_progress.offset_right=-24;trial_progress.offset_top=-19;trial_progress.offset_bottom=-10
	trial_progress.show_percentage=false;trial_progress.max_value=1.0
	trial_progress.add_theme_stylebox_override("background",_style(Color("#172333"),Color("#425662")))
	trial_progress.add_theme_stylebox_override("fill",_style(ORANGE,ORANGE))
	trial_progress.hide()

func _install_timing_hud(row:HBoxContainer)->void:
	var path:="res://scripts/golf_timing_hud.gd"
	if not ResourceLoader.exists(path):return
	var script:=load(path) as Script
	if script==null:return
	timing_hud=script.new();row.add_child(timing_hud);row.move_child(timing_hud,0)
	timing_hud.call("configure",angle_slider.min_value,angle_slider.max_value,power_slider.min_value,power_slider.max_value,offset_slider.min_value,offset_slider.max_value,mode!=Mode.GOLF)
	timing_hud.connect("angle_changed",func(v:float):angle_slider.value=v)
	timing_hud.connect("power_changed",func(v:float):power_slider.value=v)
	timing_hud.connect("offset_changed",func(v:float):offset_slider.value=v)
	timing_hud.connect("launch_requested",func():if state==State.AIM:launch())
	for slider in [power_slider,angle_slider,extra_slider,offset_slider]:
		slider.focus_mode=Control.FOCUS_NONE;slider.mouse_filter=Control.MOUSE_FILTER_IGNORE;slider.get_parent().hide()
	if mode==Mode.RING:
		loft_input=timing_hud.call("configure_loft",extra_slider.min_value,extra_slider.max_value,extra_slider.step)
		loft_input.value_changed.connect(func(v):extra_slider.value=v)
func _sync_timing_hud(available:bool)->void:
	if not is_instance_valid(timing_hud):return
	var ready:=state==State.AIM
	timing_hud.call("set_launch_enabled",available);timing_hud.call("sync_values",aim,power,offset)
	timing_hud.visible=ready;launch_button.visible=state in [State.RESULT,State.COMPLETE]
	dock_tire_row.visible=ready;trial_status.visible=not ready
	if is_instance_valid(loft_input):loft_input.set_value_no_signal(pitch)
	var width:float=(1100. if mode==Mode.RING else 1030.) if ready else ((720. if mode in [Mode.DERBY,Mode.SPEED] else 570.) if state==State.RUNNING else 760.)
	width=minf(width,get_viewport().get_visible_rect().size.x-32.)
	var height:=224. if ready else (82. if state==State.RUNNING else 92.)
	trial_controls.offset_left=-width*.5;trial_controls.offset_right=width*.5;trial_controls.offset_top=-height;trial_controls.offset_bottom=-18.
func _update_ui() -> void:
	if not is_instance_valid(launch_button): return
	var playable:=state==State.AIM
	choice.set_editable(playable);tire_choice_label.text=choice.description()
	var fit_ok:=choice.valid(choice.selected_id)
	if not fit_ok:tire_choice_label.text=choice.reason(choice.selected_id)+" — SELECT A COMPATIBLE TIRE"
	tire_choice_label.tooltip_text=tire_choice_label.text
	_sync_timing_hud(playable and fit_ok)
	trial_controls.visible=true
	trial_progress.visible=state==State.RUNNING and mode in [Mode.DERBY,Mode.SPEED]
	if trial_progress.visible:
		trial_progress.value=clampf((tire.position.x-lie.x)/maxf(goal.x-lie.x,1.0),0.0,1.0)
	for s in [power_slider,angle_slider,extra_slider,offset_slider]: s.editable=playable
	launch_button.disabled=state==State.RUNNING or (playable and not fit_ok)
	top_label.text="STAGE %02d / %02d"%[mini(stage+1,STAGES[mode]),STAGES[mode]]
	score_label.text="%05d POINTS"%score
	record_label.text=("NO LOCAL RECORD" if choice.recordless() else "LOCAL BEST %05d"%best_score)+"   ·   MAX %02d KM/H"%roundi(top_speed*3.6)
	if mode==Mode.DERBY:
		top_label.text+="  ·  "+DERBY_COURSES[mini(stage,2)]
		if derby_risk_review and derby_time_review:top_label.text+=" / RISK + TIME REVIEW"
		elif derby_risk_review:top_label.text+=" / REVIEW"
		elif derby_time_review:top_label.text+=" / TIME REVIEW"
		if derby_time_review:record_label.text="NO LOCAL RECORD  ·  SAFE TIME ≤ %.0f s"%DerbySafeTime.target(stage)
	if mode==Mode.SPEED:
		top_label.text+="  ·  "+SPEED_COURSES[mini(stage,2)]
		if speed_intent_review:top_label.text+=" / REVIEW"
	if artist_goals_review:top_label.text+=" / REVIEW"
	if mode==Mode.GOLF:
		top_label.text="HOLE %02d / 18  ·  PAR %d  ·  STROKES %d"%[mini(stage+1,18),par,hole_strokes]
		score_label.text="%d TOTAL STROKES"%total_strokes
		record_label.text="POINTS %04d   ·   "%score+("NO LOCAL RECORD" if choice.recordless() else "LOCAL BEST %04d"%best_score)
	if mode==Mode.SPEED:
		record_label.text="GATES %d/%d  ·  %.2f SEC  ·  %.0f M"%[next_checkpoint,checkpoints.size(),elapsed,course_distance]
		if speed_intent_review:
			record_label.text="GATE 1 · AIM %s · NO RECORD"%SpeedIntent.side(stage) if state==State.AIM else "GATES %d/%d  ·  %.1f S  ·  NO RECORD"%[next_checkpoint,checkpoints.size(),elapsed]
	# The running/result dock is hidden while aiming. Keep the actual goal
	# in the always-visible header too, only for the optional challenge.
	if artist_goals_review and state==State.AIM:record_label.text="GOAL %d OBJ · CHAIN %d+ · NO RECORD"%[ArtistGoals.objects(stage),ArtistGoals.depth(stage)]
	if ring_goal_review:
		top_label.text+=" / LANDING REVIEW"
		record_label.text="NO LOCAL RECORD  ·  LAND TO ADVANCE"
	match state:
		State.AIM:
			status_label.text="LINE UP YOUR SHOT"
			if speed_intent_review:status_label.text="FIRST GATE / AIM "+SpeedIntent.side(stage)
			if artist_goals_review:status_label.text="TARGET %d OBJECTS / CHAIN %d+"%[ArtistGoals.objects(stage),ArtistGoals.depth(stage)]
			info_label.text="%.2f m/s  ·  %+.1f°   ·   OFFSET %+.2f m"%[power,aim,offset] if mode!=Mode.RING else "%.2f m/s   ·   AIM %+.1f°   ·   LOFT %.0f°"%[power,aim,pitch]
			if mode in [Mode.SPEED,Mode.DERBY]:info_label.text+="  ·  %.2f KM COURSE"%((goal.x-lie.x)/1000.0)
			launch_button.text="LAUNCH ▶"
		State.RUNNING:
			status_label.text=["%d SPINS  ·  DIZZY %.0f%%"%[int(spin_angle/TAU),dizzy],"RING IN FLIGHT","TIRE IN PLAY","%d OBJECTS  ·  CHAIN ×%d"%[chain_count,chain_depth],"TIME %.2f SEC"%elapsed][mode]+"  /  "+("FORMATION" if drone_enabled else ("SKATE CAM" if camera_choice==0 else "CHASE"))
			info_label.text="%.1f km/h  ·  %.1f s"%[tire.linear_velocity.length()*3.6,elapsed]
			if mode in [Mode.SPEED,Mode.DERBY]:info_label.text+="  ·  %.2f/%.2f KM  ·  %s"%[course_distance/1000.0,(goal.x-lie.x)/1000.0,course_sections[course_section]]
			if artist_goals_review:info_label.text+="  ·  GOAL %d / %d"%[ArtistGoals.objects(stage),ArtistGoals.depth(stage)]
			launch_button.text="IN PLAY"
		State.RESULT:
			status_label.text=last_result.reason
			info_label.text=["%d spins  ·  +%d points","Combo ×%d  ·  +%d points","%d strokes  ·  par %d","%d objects  ·  depth %d","%d gates  ·  %.2f sec"][mode] % [[last_result.get("spins",0),last_result.points],[combo,last_result.points],[hole_strokes,par],[chain_count,chain_depth],[next_checkpoint,elapsed]][mode]
			launch_button.text="NEXT SHOT" if mode==Mode.GOLF and not reached else ("RETRY COURSE" if mode==Mode.SPEED and not last_result.get("finished",false) else "CONTINUE ▶")
			if derby_time_review:
				status_label.text=last_result.qualification_status
				info_label.text+="  ·  %.1f / %.0f s"%[elapsed,DerbySafeTime.target(stage)]
				launch_button.text="CONTINUE ▶" if last_result.qualified else "RETRY COURSE"
			if artist_goals_review:
				info_label.text+="  ·  GOAL %d / %d"%[ArtistGoals.objects(stage),ArtistGoals.depth(stage)]
				if not last_result.get("success",false):launch_button.text="RETRY LEVEL"
			if ring_goal_review:launch_button.text="CONTINUE ▶" if last_result.landed else "RETRY TOSS"
		State.COMPLETE:
			status_label.text="TRIAL COMPLETE"
			info_label.text="FINAL SCORE %d"%score
			launch_button.text="PLAY AGAIN"
