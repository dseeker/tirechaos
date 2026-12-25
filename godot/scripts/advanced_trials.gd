class_name AdvancedTireTrials
extends Node3D
## Five physics-driven standalone Trials. All launch mechanics use physical
## bodies and actual contact/placement events. No score injection or mid-flight
## steering. The Dizzy Derby passenger is a cartoon articulated crash dummy.
enum Mode { DERBY, RING, GOLF, ARTIST, SPEED }
enum State { AIM, RUNNING, RESULT, COMPLETE }
@export var mode:Mode=Mode.RING
const TITLES=["DIZZY DERBY","RING TOSS EXTREME","TIRE GOLF","AVALANCHE ARTIST","SPEED DEMON"]
const ORANGE=Color("#ff9152")
const CYAN=Color("#7fe2f3")
const WHITE=Color("#f0f3f5")
const STAGES=[3,5,18,3,3]
const RADIUS=0.4
const WIDTH=0.25
const RING_RADIUS=0.75
const RING_WIDTH=0.24
const RECORD_PATH="user://tire_trials_records.cfg"
var state:State=State.AIM
var stage:=0
var shot:=0
var score:=0
var combo:=0
var best_score:=0
var best_time:=0.0
var power:=9.0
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
var formation:=preload("res://scripts/formation_drone.gd").new()
var drone_enabled:=false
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
var checkpoints:Array[Vector3]=[]
var next_checkpoint:=0
var last_position:=Vector3.ZERO
var course_len:=37.0
var course_width:=4.4
var speed_total_time:=0.0
var passenger:Array[RigidBody3D]=[]
var joints:Array[PinJoint3D]=[]
var spin_angle:=0.0
var dizzy:=0.0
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

func _ready() -> void:
	trace.start()
	_load_record()
	_setup_lights()
	world_node=Node3D.new();world_node.name="TrialWorld";add_child(world_node)
	props=Node3D.new();props.name="TrialProps";add_child(props)
	active=Node3D.new();active.name="TrialBodies";add_child(active)
	camera=Camera3D.new();camera.current=true;camera.fov=60;add_child(camera)
	foley=DescentAudio.new();add_child(foley)
	ground_mat=_ground_material()
	track_mat=_mat(Color("#314854"),0.23,0.68)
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
	_build_stage()
	event("advanced_trial",{"mode":TITLES[mode],"stages":STAGES[mode]})

func _build_stage() -> void:
	_clear(active);_clear(props);_clear(world_node)
	tire=null;ghost=null;guide=null;pole=null
	passenger.clear();joints.clear();chain_bodies.clear();chain_origins.clear();chain_levels.clear();chain_contacts.clear();chain_labels.clear();hazards.clear();checkpoints.clear()
	next_checkpoint=0;chain_count=0;chain_depth=0;direct_hits=0;chain_points=0;spin_angle=0.0;dizzy=0.0;safe_stop=false;hole_strokes=0
	match mode:
		Mode.DERBY: _build_derby()
		Mode.RING: _build_ring()
		Mode.GOLF: _build_golf()
		Mode.ARTIST: _build_artist()
		Mode.SPEED: _build_speed()
	_aim_ready()
	event("stage_ready",{"stage":stage+1,"lie":LabTrace.vec(lie),"goal":LabTrace.vec(goal),"par":par,"checkpoints":checkpoints.map(func(p):return LabTrace.vec(p)),"course_width":course_width,"goal_radius":goal_radius,"target_radius":pole_target_radius})

func _aim_ready() -> void:
	_clear(active)
	tire=null;passenger.clear();joints.clear()
	state=State.AIM
	elapsed=0.0;calm=0.0;top_speed=0.0;ticks=0;reached=false;ring_hold=0.0
	ghost_cache=Vector3(INF,INF,INF)
	if is_instance_valid(ghost): ghost.queue_free()
	ghost=MeshInstance3D.new()
	var r:=RING_RADIUS if mode==Mode.RING else (1.05 if mode==Mode.DERBY else RADIUS)
	var w:=RING_WIDTH if mode==Mode.RING else (0.72 if mode==Mode.DERBY else WIDTH)
	ghost.mesh=TireMesh.build_carcass(r,w,1.0,96)
	ghost.material_override=_tire_material(r,w,mode==Mode.DERBY)
	world_node.add_child(ghost)
	ghost.position=lie+Vector3.UP*(r+0.03 if mode!=Mode.RING else 0.95)
	if is_instance_valid(guide): guide.queue_free()
	guide=MeshInstance3D.new()
	world_node.add_child(guide)
	var guide_mat:=StandardMaterial3D.new();guide_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;guide_mat.albedo_color=ORANGE
	guide.material_override=guide_mat
	power=9.0 if mode!=Mode.RING else 10.75+0.25*stage
	if mode==Mode.DERBY: power=8.0
	if mode==Mode.SPEED: power=9.0 if stage==0 else 10.0
	if mode==Mode.GOLF: power=8.0
	pitch=55.0 if mode==Mode.RING else 45.0;aim=0.0;offset=0.0
	power_slider.value=power;angle_slider.value=aim;extra_slider.value=pitch;offset_slider.value=offset
	camera_pos=lie+Vector3(-6,5.6,6.0)
	camera_focus=Vector3(lerpf(lie.x,goal.x,0.35),lie.y*0.4,lerpf(lie.z,goal.z,0.35))
	_update_preview();_update_ui()

func launch() -> bool:
	if state!=State.AIM: return false
	shot+=1;elapsed=0.0;calm=0.0;top_speed=0.0;reached=false;ring_hold=0.0;run_time=0.0
	previous_lie=lie
	state=State.RUNNING
	ghost.hide();guide.hide()
	var dir:=Vector3(cos(deg_to_rad(aim)),0,sin(deg_to_rad(aim)))
	var r:=RING_RADIUS if mode==Mode.RING else (1.05 if mode==Mode.DERBY else RADIUS)
	var w:=RING_WIDTH if mode==Mode.RING else (0.72 if mode==Mode.DERBY else WIDTH)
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
		spin_angle=0.0;dizzy=0.0;safe_stop=false
		_build_dummy(pos)
		for p in passenger:
			p.linear_velocity=tire.linear_velocity
	if mode==Mode.ARTIST:
		for b in chain_bodies:
			b.freeze=false
	if mode==Mode.GOLF:
		hole_strokes+=1;total_strokes+=1
	last_position=pos
	event("advanced_launch",{"mode":TITLES[mode],"stage":stage+1,"power":power,"aim":aim,"pitch":pitch,"offset":offset,"position":LabTrace.vec(pos),"velocity":LabTrace.vec(tire.linear_velocity)})
	_update_ui()
	return true

func advance() -> void:
	if state==State.AIM: launch()
	elif state==State.RESULT:
		if mode==Mode.GOLF and not reached:
			_aim_ready()
			return
		if mode==Mode.SPEED and not last_result.get("finished",false):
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
	calm=calm+delta if tire.linear_velocity.length()<0.18 and tire.angular_velocity.length()<0.7 else 0.0
	match mode:
		Mode.DERBY:
			# Actual axle angular displacement, not speedometer-based fiction.
			var rate:=absf(tire.angular_velocity.dot(tire.global_basis.z))
			spin_angle+=rate*delta
			derby_distance=maxf(0.0,p.x-lie.x)
			dizzy=clampf(dizzy+rate*rate*delta*0.085+maxf(0.0,v.length()-10.0)*delta*1.6,0,100)
			if dizzy>=75.0:
				safe_stop=true;_finish(false,"SAFETY STOP")
			elif p.x>=goal.x or calm>1.0 or elapsed>25.0 or p.y<-4 or absf(p.z)>5.0:
				_finish(p.x>=goal.x and absf(p.z)<=5.0,"DERBY FINISHED" if p.x>=goal.x and absf(p.z)<=5.0 else "SAFE END")
		Mode.RING:
			var distance:=Vector2(p.x-pole.position.x,p.z-pole.position.z).length()
			var flat:=absf(tire.global_basis.y.dot(Vector3.UP))
			var below_top:=p.y<_height(p.x,p.z)+0.45
			var centered:=distance<=pole_target_radius and flat>0.88 and below_top
			ring_hold=ring_hold+delta if centered and v.length()<0.65 else 0.0
			if ring_hold>0.28:
				_finish(true,"RING LANDED")
			elif calm>1.0 or elapsed>12.0 or p.y< -4.0 or absf(p.z)>7.0 or p.x>18.0:
				_finish(false,"MISSED THE POLE")
		Mode.GOLF:
			var dist:=Vector2(p.x-goal.x,p.z-goal.z).length()
			if dist<=goal_radius and p.y<_height(p.x,p.z)+1.2:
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
				_finish(chain_count>0,"CHAIN COMPLETE")
			elif elapsed>18.0 or p.y<-4.0:
				_finish(chain_count>0,"CHAIN COMPLETE")
		Mode.SPEED:
			# Swept X-crossing to prevent skipped gates at high speed, with
			# actual interpolated lateral position inside physical checkpoint.
			while next_checkpoint<checkpoints.size():
				var cp:=checkpoints[next_checkpoint]
				if p.x<cp.x or last_position.x>cp.x: break
				var t:=clampf((cp.x-last_position.x)/maxf(p.x-last_position.x,0.00001),0.0,1.0)
				var pass_point:=last_position.lerp(p,t)
				if absf(pass_point.z-cp.z)<=course_width*0.44 and absf(pass_point.y-_height(cp.x,cp.z))<2.1:
					next_checkpoint+=1
					event("speed_checkpoint",{"checkpoint":next_checkpoint,"position":LabTrace.vec(pass_point),"time":elapsed})
					_update_ui()
				else:
					_finish(false,"MISSED CHECKPOINT")
					break
			if state==State.RUNNING:
				if next_checkpoint==checkpoints.size() and p.x>=goal.x:
					_finish(true,"FINISH")
				elif p.y<-4 or absf(p.z-_course_center(p.x))>course_width*0.7+1.0 or calm>1.0 or elapsed>25.0:
					_finish(false,"COURSE FAILED")
	last_position=p
	if ticks%60==0 and state==State.RUNNING:
		var sample:Dictionary={"position":LabTrace.vec(p),"velocity":LabTrace.vec(v),"time":elapsed}
		if mode==Mode.DERBY:
			sample["axle_rate"]=absf(tire.angular_velocity.dot(tire.global_basis.z))
			sample["radians"]=spin_angle
			sample["dummy_offset"]=passenger[0].position.distance_to(p)
		event("advanced_sample",sample)
		_update_ui()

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
		Mode.SPEED:
			if success:
				speed_total_time+=elapsed
				points=next_checkpoint*100+maxi(0,200-int(elapsed*10))
			last_result={"checkpoints":next_checkpoint,"required":checkpoints.size(),"time":elapsed,"finished":success,"points":points,"total_time":speed_total_time}
	score+=points
	last_result["success"]=success;last_result["reason"]=reason;last_result["score"]=score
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
	if mode==Mode.DERBY and body is StaticBody3D and tire.linear_velocity.length()>4.5:
		dizzy=clampf(dizzy+minf(7.0,tire.linear_velocity.length()*0.32),0,100)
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
	course_len=29.0+stage*5.0;course_width=7.0
	lie=Vector3(-5,_height(-5,0),0);goal=Vector3(course_len,0,0)
	_ground(-8,course_len+4,-4.8,4.8)
	for i in stage+2:
		var x:=4.5+float(i)*6.0
		_box(world_node,Vector3(1.15,0.17+stage*0.07,6.0),Vector3(x,_height(x,0)+0.05,0),warning_mat,true)
	_gate(goal.x,0,4.5,"SAFE FINISH")

func _build_ring() -> void:
	course_len=14.0;course_width=6.0
	lie=Vector3(-5,0,0);pole_base=Vector3(4.5+float(stage)*0.3,0,0)
	goal=pole_base;pole_target_radius=0.33-float(stage)*0.025
	_ground(-10,16,-7,7)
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
	for i in 8:
		_box(world_node,Vector3(0.035,0.018,0.30),Vector3(lie.x+float(i),0.012,0),metal_mat,false)

func _build_golf() -> void:
	course_len=22.0+float(stage%6)*3.2+float(stage/6)*3.0
	course_width=7.0-float(stage%6)*0.25
	par=2+stage/6
	lie=Vector3(-4,_height(-4,0),0)
	var goal_z:=sin(float(stage)*1.1)*minf(2.5,float(stage)*0.21)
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
		var x:=5.0+float(i)*course_len/4.0
		var h:=Vector3(x,_height(x,z),z)
		hazards.append(h)
		_terrain_disc(h,1.25,Color("#c5a678"),0.027,false)
		_box(world_node,Vector3(1.0,0.9,1.0),Vector3(x+2,_height(x+2,-z)+0.45,-z),metal_mat,true)
		if stage>=6:
			var ramp:=_box(world_node,Vector3(2.0,0.18,1.4),Vector3(x+1.8,_height(x+1.8,z*0.60)+0.42,z*0.60),warning_mat,true)
			ramp.rotation.z=0.21

func _build_artist() -> void:
	course_len=18;course_width=7
	lie=Vector3(-4,0,0);goal=Vector3(14,0,0)
	_ground(-7,18,-7,7)
	# A physical domino line with a small bend, a heavy final barrel and
	# crate cluster. All items are live Jolt rigid bodies on launch.
	var x:=1.0
	for i in 12+stage*3:
		var z:=sin(float(i)*0.17)*float(stage)*0.20
		_artist_prop(Vector3(0.18,1.10,0.58),Vector3(x,0.56,z),1.2,0,ORANGE)
		x+=0.49
	var tail_z:=sin(float(11+stage*3)*0.17)*float(stage)*0.20
	_artist_prop(Vector3(0.72,0.72,0.72),Vector3(x+0.04,0.38,tail_z),2.1,1,CYAN)
	for i in 3:
		_artist_prop(Vector3(0.60,0.65,0.60),Vector3(x+0.85,0.34,tail_z+(i-1)*0.64),1.7,0,Color("#a36f47"))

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
	m.material_override=_mat(color,0.15,0.58)
	b.add_child(c);b.add_child(m);props.add_child(b);b.position=pos
	chain_bodies.append(b);chain_origins[b.get_instance_id()]=pos
	b.body_entered.connect(_chain_contact.bind(b))

func _build_speed() -> void:
	course_len=34.0+float(stage)*8.0;course_width=4.8-float(stage)*0.7
	lie=Vector3(-4,_height(-4,0),0);goal=Vector3(course_len-1,0,_course_center(course_len-1))
	_ground(-7,course_len+2,-course_width*0.5,course_width*0.5,true)
	for j in 3+stage:
		var x:float=4.0+(course_len-7.0)*float(j+1)/float(3+stage)
		var z:=_course_center(x)
		checkpoints.append(Vector3(x,_height(x,z),z))
		_gate(x,z,course_width*0.5,"CHECKPOINT %d"%(j+1))
	_gate(goal.x,goal.z,course_width*0.5,"FINISH")

func _course_center(x:float) -> float:
	if mode!=Mode.SPEED: return 0.0
	return sin((x+4.0)*0.15)*float(stage)*0.28

func _height(x:float,z:float) -> float:
	if mode==Mode.DERBY:
		return maxf(0.0,6.0+stage*2.0-(x+5.0)*(6.0+stage*2.0)/(course_len+5.0))+sin(x*0.26)*0.12
	if mode==Mode.GOLF:
		var f:=clampf((x+4)/maxf(course_len+4,1.0),0.0,1.0)
		return maxf(0.0,2.0-f*2.0)+sin(x*0.21+z*0.13)*float(stage%3)*0.10*sin(f*PI)
	if mode==Mode.SPEED:
		var f:=clampf((x+4.0)/(course_len+4),0.0,1.0)
		return (14.0+float(stage)*4.0)*(1.0-f)+sin(x*0.28)*0.22*sin(f*PI)+float(stage)*0.025*sin(z*1.3+x*0.37)
	return 0.0

func _ground(x0:float,x1:float,z0:float,z1:float,narrow:=false) -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx:=ceili(x1-x0);var nz:=ceili(z1-z0)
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

func _new_tire(r:float,w:float,open:bool,horizontal:bool) -> RigidBody3D:
	var b:=RigidBody3D.new();b.name="TrialTire";b.mass=30.0 if mode==Mode.DERBY else (8.0 if mode==Mode.RING else 20.0)
	b.continuous_cd=true;b.contact_monitor=true;b.max_contacts_reported=24;b.collision_layer=4;b.collision_mask=3
	b.linear_damp=0.045 if mode in [Mode.GOLF,Mode.SPEED] else 0.08;b.angular_damp=0.15 if mode!=Mode.RING else 1.2
	var pm:=PhysicsMaterial.new();pm.friction=1.0 if mode==Mode.RING else 0.74;pm.bounce=0.18 if mode!=Mode.RING else 0.02;b.physics_material_override=pm
	var wheel_transform:=Basis(Vector3.RIGHT,PI/2) if horizontal else Basis.IDENTITY
	if open:
		# Compound convex tyre wall leaves the central bore physically open.
		# Pole and dummy cannot pass through rubber, only the actual aperture.
		var count:=24
		var cord:=r*0.43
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
	var mi:=MeshInstance3D.new();mi.mesh=TireMesh.build_carcass(r,w,1.0,128);mi.material_override=_tire_material(r,w,mode==Mode.DERBY)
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

func _ground_material() -> StandardMaterial3D:
	var m:=_mat(Color.WHITE,0,0.86)
	m.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg")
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
	e.ssao_enabled=DisplayServer.get_name()!="headless";e.ssil_enabled=DisplayServer.get_name()!="headless"
	var attr:=CameraAttributesPhysical.new();attr.exposure_aperture=8.0;attr.exposure_shutter_speed=400;attr.exposure_sensitivity=100.0;w.camera_attributes=attr
	add_child(w)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,-130,0);sun.light_intensity_lux=70000;sun.light_temperature=5500;sun.shadow_enabled=true;sun.directional_shadow_max_distance=110
	add_child(sun)
	WebProfile.apply_environment(w)
	WebProfile.apply_sun(sun)

func _process(delta:float) -> void:
	if drone_enabled:
		if state==State.AIM:_update_preview()
		var p:Vector3=tire.global_position if is_instance_valid(tire) else (ghost.global_position if is_instance_valid(ghost) else lie)
		var v:Vector3=tire.linear_velocity if is_instance_valid(tire) else Vector3.ZERO
		formation.step(camera,p,v,RING_RADIUS if mode==Mode.RING else (1.05 if mode==Mode.DERBY else RADIUS),delta/maxf(Engine.time_scale,.01))
		camera_pos=camera.position
		camera_focus=p
		foley.update_roll(v.length(),state==State.RUNNING,0,"DIRT",p,false,false)
		return
	formation.stop()
	if state==State.AIM:
		camera_pos=camera_pos.lerp(lie+Vector3(-6,5.6,6.0),minf(delta*3.0,1.0))
		camera_focus=camera_focus.lerp(Vector3(lerpf(lie.x,goal.x,.35),lie.y*.4,lerpf(lie.z,goal.z,.35)),minf(delta*3.0,1.0))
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

func _update_preview() -> void:
	if not is_instance_valid(ghost) or not is_instance_valid(guide): return
	var cache:=Vector3(power,aim,offset+pitch*0.001)
	if cache.is_equal_approx(ghost_cache): return
	ghost_cache=cache
	var start:=lie+Vector3(0,0,offset if mode!=Mode.GOLF else 0)
	start.y=_height(start.x,start.z)+(0.95 if mode==Mode.RING else (1.08 if mode==Mode.DERBY else RADIUS+0.02))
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

func _load_record() -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(RECORD_PATH)==OK:
		best_score=int(cfg.get_value(TITLES[mode],"score",0))
		best_time=float(cfg.get_value(TITLES[mode],"time",0.0))
func _save_record() -> void:
	var cfg:=ConfigFile.new();cfg.load(RECORD_PATH)
	best_score=maxi(best_score,score);cfg.set_value(TITLES[mode],"score",best_score)
	if mode==Mode.SPEED and state==State.RESULT and last_result.get("finished",false):
		var t:float=last_result.time
		var stage_key:="time_%d"%(stage+1)
		var prev:=float(cfg.get_value(TITLES[mode],stage_key,0.0))
		if prev<=0 or t<prev: cfg.set_value(TITLES[mode],stage_key,t)
		best_time=t if best_time<=0 else minf(t,best_time)
		cfg.set_value(TITLES[mode],"time",best_time)
	if mode==Mode.GOLF and state==State.COMPLETE:
		var previous:int=cfg.get_value(TITLES[mode],"best_strokes",99999)
		cfg.set_value(TITLES[mode],"best_strokes",mini(previous,total_strokes))
	cfg.save(RECORD_PATH)

func _unhandled_key_input(ev:InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	match ev.keycode:
		KEY_SPACE,KEY_ENTER: advance()
		KEY_R: _reset()
		KEY_M: foley.muted=not foley.muted
		KEY_C:
			drone_enabled=not drone_enabled
			formation.stop()
			event("camera_manual",{"formation":drone_enabled})
		KEY_ESCAPE: get_tree().change_scene_to_file("res://scenes/descent.tscn")
		KEY_A,KEY_LEFT: angle_slider.value-=0.5
		KEY_D,KEY_RIGHT: angle_slider.value+=0.5
		KEY_W,KEY_UP: power_slider.value+=0.25
		KEY_S,KEY_DOWN: power_slider.value-=0.25
		KEY_Q: offset_slider.value-=0.15
		KEY_E: offset_slider.value+=0.15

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
	var left:=PanelContainer.new();left.add_theme_stylebox_override("panel",_style(Color("#102030d9"),ORANGE));left.custom_minimum_size.x=530;bar.add_child(left)
	var a:=VBoxContainer.new();left.add_child(a)
	a.add_child(_label("TIRE TRIALS  /  "+TITLES[mode],42));top_label=_label("",23,CYAN);a.add_child(top_label)
	a.add_child(_label("PHYSICAL CHALLENGE  /  NO MID-FLIGHT STEER",16,ORANGE))
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(spacer)
	var right:=PanelContainer.new();right.custom_minimum_size.x=430;right.add_theme_stylebox_override("panel",_style(Color("#102030d9"),CYAN));bar.add_child(right)
	var b:=VBoxContainer.new();right.add_child(b);score_label=_label("",43);b.add_child(score_label);record_label=_label("",20,CYAN);b.add_child(record_label)
	var info:=PanelContainer.new();root.add_child(info);info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP);info.offset_left=-325;info.offset_right=325;info.offset_top=153;info.add_theme_stylebox_override("panel",_style(Color("#102030c9"),ORANGE))
	var c:=VBoxContainer.new();info.add_child(c);status_label=_label("",34);status_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;c.add_child(status_label);info_label=_label("",20,CYAN);info_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;c.add_child(info_label)
	var bottom:=PanelContainer.new();root.add_child(bottom);bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);bottom.offset_left=22;bottom.offset_right=-22;bottom.offset_top=-128;bottom.offset_bottom=-18;bottom.add_theme_stylebox_override("panel",_style(Color("#102030e8"),ORANGE))
	var column:=VBoxContainer.new();bottom.add_child(column)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",18);column.add_child(row)
	power_slider=_slider(row,"LAUNCH POWER [W/S]",2,14,9,0.25,func(v:float):power=v)
	angle_slider=_slider(row,"AIM [A/D]",-35,35,0,0.25,func(v:float):aim=v)
	extra_slider=_slider(row,"ELEVATION",20,64,45,1,func(v:float):pitch=v)
	offset_slider=_slider(row,"START OFFSET [Q/E]",-1.6,1.6,0,0.05,func(v:float):offset=v)
	extra_slider.get_parent().visible=mode==Mode.RING
	offset_slider.get_parent().visible=mode!=Mode.GOLF
	launch_button=Button.new();launch_button.custom_minimum_size=Vector2(190,55);launch_button.add_theme_font_override("font",font);launch_button.add_theme_font_size_override("font_size",28);launch_button.add_theme_stylebox_override("normal",_style(ORANGE,ORANGE));launch_button.add_theme_color_override("font_color",Color("#152333"));launch_button.pressed.connect(advance);row.add_child(launch_button)
	column.add_child(_label("SPACE launch / next  ·  R restart  ·  C drone  ·  M mute  ·  ESC campaign",16,WHITE,false))

func _update_ui() -> void:
	if not is_instance_valid(launch_button): return
	var playable:=state==State.AIM
	for s in [power_slider,angle_slider,extra_slider,offset_slider]: s.editable=playable
	launch_button.disabled=state==State.RUNNING
	top_label.text="STAGE %02d / %02d"%[mini(stage+1,STAGES[mode]),STAGES[mode]]
	score_label.text="%05d POINTS"%score
	record_label.text="LOCAL BEST %05d   ·   MAX %02d KM/H"%[best_score,roundi(top_speed*3.6)]
	if mode==Mode.DERBY: top_label.text+="  ·  FOAM CRASH DUMMY"
	if mode==Mode.GOLF:
		top_label.text="HOLE %02d / 18  ·  PAR %d  ·  STROKES %d"%[mini(stage+1,18),par,hole_strokes]
		score_label.text="%d TOTAL STROKES"%total_strokes
		record_label.text="POINTS %04d   ·   LOCAL BEST %04d"%[score,best_score]
	if mode==Mode.SPEED: record_label.text="GATES %d / %d  ·  %.2f SEC"%[next_checkpoint,checkpoints.size(),elapsed]
	match state:
		State.AIM:
			status_label.text="LINE UP YOUR SHOT"
			info_label.text="%.2f m/s  ·  %+.1f°   ·   OFFSET %+.2f m"%[power,aim,offset] if mode!=Mode.RING else "%.2f m/s   ·   AIM %+.1f°   ·   LOFT %.0f°"%[power,aim,pitch]
			launch_button.text="LAUNCH ▶"
		State.RUNNING:
			status_label.text=["%d SPINS  ·  DIZZY %.0f%%"%[int(spin_angle/TAU),dizzy],"RING IN FLIGHT","TIRE IN PLAY","%d OBJECTS  ·  CHAIN ×%d"%[chain_count,chain_depth],"TIME %.2f SEC"%elapsed][mode]
			info_label.text="%.1f km/h  ·  %.1f s"%[tire.linear_velocity.length()*3.6,elapsed]
			launch_button.text="IN PLAY"
		State.RESULT:
			status_label.text=last_result.reason
			info_label.text=["%d spins  ·  +%d points","Combo ×%d  ·  +%d points","%d strokes  ·  par %d","%d objects  ·  depth %d","%d gates  ·  %.2f sec"][mode] % [[last_result.get("spins",0),last_result.points],[combo,last_result.points],[hole_strokes,par],[chain_count,chain_depth],[next_checkpoint,elapsed]][mode]
			launch_button.text="NEXT SHOT" if mode==Mode.GOLF and not reached else ("RETRY COURSE" if mode==Mode.SPEED and not last_result.get("finished",false) else "CONTINUE ▶")
		State.COMPLETE:
			status_label.text="TRIAL COMPLETE"
			info_label.text="FINAL SCORE %d"%score
			launch_button.text="PLAY AGAIN"
