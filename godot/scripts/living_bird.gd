class_name LivingBird
extends Node3D
# A lightweight articulated flock actor. Flight is deterministic and independent
# of rendering. A swept moving envelope is tested by Descent each physics tick.
const POINTS:=300
var bird_id: String
var anchor:=Vector3.ZERO
var phase:=0.0
var orbit:=Vector2(12,9)
var angular_speed:=0.33
var altitude:=3.0
var terrain: Node3D
var wing_span:=0.69
var bird_mass:=0.62
var velocity:=Vector3.ZERO
var previous_position:=Vector3.ZERO
var struck:=false
var evade:=0.0
var escaped:=false
var flee_velocity:=Vector3.ZERO
var wings: Array[Node3D]=[]
var tips: Array[Node3D]=[]
var tail: Node3D
var pose_time:=0.0
var palette:=0
var bird_model: Node3D
var bird_skeleton: Skeleton3D
var bird_animation: AnimationPlayer
var bird_clip_time:=0.0
var bird_glide_weight:=0.0
var glide_positions: Array[Vector3]=[]
var glide_rotations: Array[Quaternion]=[]
var glide_scales: Array[Vector3]=[]
var web_visual_tick:=-1

# Pure visual controls; collision envelope, heading/flight path and scoring
# remain driven by the existing authored trajectory and measured velocity.
const GRAVITY:=9.81
const MAX_BANK:=0.46
const GLIDE_POSE_TIME:=0.12

func configure(id: String, origin: Vector3, offset: float, radii: Vector2, height: float, model: int, parent_world: Node3D) -> void:
	bird_id=id
	name=id
	anchor=origin
	phase=offset
	orbit=radii
	altitude=height
	palette=model
	terrain=parent_world
	angular_speed=0.25+0.025*float(model)
	bird_mass=1.08 if model==2 else 0.62
	wing_span=0.84 if model==2 else 0.69
	if not _build_imported_bird(): _build_model()
	position=_flight(0.0)
	previous_position=position
	velocity=(_flight(0.01)-position)/0.01
	_animate(0.0,0.0)

func _flight(t: float) -> Vector3:
	var a:=phase+t*angular_speed
	var x:=anchor.x+orbit.x*cos(a)
	var z:=anchor.z+orbit.y*sin(a)
	var y: float=terrain.height(x,z)+altitude+0.65*sin(a*2.0+phase)
	return Vector3(x,y,z)

func step(t: float,delta: float) -> void:
	previous_position=position
	if evade>0.0 or escaped:
		evade=maxf(0.0,evade-delta)
		position+=flee_velocity*delta
		var floor_y: float=terrain.height(position.x,position.z)+2.0
		position.y=maxf(position.y,floor_y)
		flee_velocity.y=lerpf(flee_velocity.y,0.7,delta)
		if position.distance_to(anchor)>90.0: visible=false
	else:
		position=_flight(t)
	velocity=(position-previous_position)/maxf(delta,0.0001)
	_animate(t,0.0)

func recover(away: Vector3,impulse: Vector3) -> void:
	struck=true
	evade=2.0
	escaped=true
	flee_velocity=velocity*0.35+away.normalized()*2.2+Vector3.UP*2.3+impulse/bird_mass*0.3
	flee_velocity=flee_velocity.limit_length(12.0)

func _animate(t: float, extra_roll: float) -> void:
	pose_time=t
	var flat:=Vector2(velocity.x,velocity.z)
	if flat.length()>0.05:
		rotation.y=-atan2(velocity.z,velocity.x)
	rotation.z=clampf(atan2(velocity.y,maxf(flat.length(),0.05)),-0.5,0.6)*0.7
	var gliding:=_glide_weight(t)
	var flap:=sin(t*TAU*(3.25 if palette==2 else 4.2)+phase*1.2)*(1.0-0.94*gliding)
	rotation.x=_flight_bank(t)+extra_roll
	for i in 2:
		var s:=1.0 if i==0 else -1.0
		wings[i].rotation.x=-s*(flap*0.68+0.16)
		tips[i].rotation.x=-s*(flap*0.35-0.16+sin(t*TAU*4.2+phase-0.5)*0.13*(1.0-gliding*0.90))
		tips[i].rotation.y=s*0.12*(flap+1.0)
	tail.rotation.z=0.07*sin(t*4.1+phase)
	if is_instance_valid(bird_animation):
		# The original CC0 articulated fly clip controls feather surfaces,
		# using a steady wing beat and short glides, not oval meshes.
		var duration:=bird_animation.get_animation("fly").length
		var cycle:=fposmod(t*2.7+phase*0.18,1.0)
		# Keep phase monotonic across clip wrap. Blending sampled bone
		# poses, not compressed cyclic time, avoids a discontinuity in
		# partially gliding wing motion whenever the phase wraps.
		if not WebProfile.compatibility() or int(t*15.0)!=web_visual_tick:
			web_visual_tick=int(t*15.0)
			_seek_bird(cycle*duration,gliding)

func _glide_weight(t:float) -> float:
	# Longer extended glides for the high-altitude raptor silhouette.
	# Corvids return frequently to their measured wing-beat cycle.
	if struck: return 0.0
	var wave:=sin(t*(0.62 if palette==2 else 0.75)+phase*1.8)
	return smoothstep(-0.35 if palette==2 else -0.15,0.35 if palette==2 else 0.45,wave)

func _flight_bank(t:float) -> float:
	if struck or escaped: return 0.0
	# X/Z ellipse tangent and acceleration. v × a / |v| gives
	# signed lateral acceleration, so the turn leans into the
	# actual flight path rather than rolling about with a sine.
	var a:=phase+t*angular_speed
	var v:=Vector2(-orbit.x*sin(a),orbit.y*cos(a))*angular_speed
	var accel:=Vector2(-orbit.x*cos(a),-orbit.y*sin(a))*angular_speed*angular_speed
	var lateral:=v.cross(accel)/maxf(v.length(),0.05)
	return clampf(atan2(lateral,GRAVITY),-MAX_BANK,MAX_BANK)

func snapshot() -> Dictionary:
	return {"transform":transform,"pose":pose_time,"velocity":velocity,"visible":visible,
		"wings":[wings[0].rotation,wings[1].rotation,tips[0].rotation,tips[1].rotation],"tail":tail.rotation,"bird_clip":bird_clip_time,"bird_glide":bird_glide_weight}
func apply_snapshot(s: Dictionary) -> void:
	transform=s.transform
	pose_time=s.pose
	velocity=s.velocity
	visible=s.visible
	wings[0].rotation=s.wings[0]
	wings[1].rotation=s.wings[1]
	tips[0].rotation=s.wings[2]
	tips[1].rotation=s.wings[3]
	tail.rotation=s.tail
	if is_instance_valid(bird_animation): _seek_bird(float(s.get("bird_clip",0.0)),float(s.get("bird_glide",0.0)))
	# A replay snapshot may apply a pose within the same nominal web tick.
	web_visual_tick=-1

func _build_imported_bird() -> bool:
	# Irish / Highland corvids have a real skinned, textured wing rig.
	# Other palette (high-altitude raptors) retains a visibly distinct fallback.
	if palette==2 or not ResourceLoader.exists("res://assets/models/hooded-crow.glb"): return false
	var source:=load("res://assets/models/hooded-crow.glb") as PackedScene
	if source==null: return false
	bird_model=source.instantiate()
	add_child(bird_model)
	WebProfile.optimize_visual_tree(bird_model,650,false)
	bird_model.rotation.y=PI/2.0
	bird_model.position.y=-0.14
	var rigs:=bird_model.find_children("*","Skeleton3D",true,false)
	bird_animation=bird_model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if rigs.is_empty() or bird_animation==null or not bird_animation.has_animation("fly"):
		bird_model.queue_free()
		bird_model=null
		bird_animation=null
		return false
	bird_skeleton=rigs[0] as Skeleton3D
	bird_animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bird_animation.play("fly")
	# Keep snapshot-compatible flight controls as lightweight transforms;
	# the rendered model is driven by the imported Skeleton3D.
	for i in 2:
		var pivot:=Node3D.new()
		add_child(pivot)
		wings.append(pivot)
		var tip:=Node3D.new()
		pivot.add_child(tip)
		tips.append(tip)
	tail=Node3D.new()
	add_child(tail)
	_cache_glide_pose()
	_seek_bird(0.0)
	return true

func _cache_glide_pose() -> void:
	glide_positions.clear()
	glide_rotations.clear()
	glide_scales.clear()
	bird_skeleton.reset_bone_poses()
	bird_animation.seek(minf(GLIDE_POSE_TIME,bird_animation.get_animation("fly").length),true)
	for i in bird_skeleton.get_bone_count():
		glide_positions.append(bird_skeleton.get_bone_pose_position(i))
		glide_rotations.append(bird_skeleton.get_bone_pose_rotation(i))
		glide_scales.append(bird_skeleton.get_bone_pose_scale(i))

func _seek_bird(t:float,glide:float=0.0) -> void:
	bird_clip_time=t
	bird_glide_weight=clampf(glide,0.0,1.0)
	bird_skeleton.reset_bone_poses()
	bird_animation.seek(t,true)
	if bird_glide_weight>0.0 and glide_rotations.size()==bird_skeleton.get_bone_count():
		for i in bird_skeleton.get_bone_count():
			bird_skeleton.set_bone_pose_position(i,bird_skeleton.get_bone_pose_position(i).lerp(glide_positions[i],bird_glide_weight))
			bird_skeleton.set_bone_pose_rotation(i,bird_skeleton.get_bone_pose_rotation(i).slerp(glide_rotations[i],bird_glide_weight))
			bird_skeleton.set_bone_pose_scale(i,bird_skeleton.get_bone_pose_scale(i).lerp(glide_scales[i],bird_glide_weight))
	bird_skeleton.force_update_all_bone_transforms()

func _material(c: Color,tip: Color) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/plumage.gdshader")
	m.set_shader_parameter("plumage",c)
	m.set_shader_parameter("trim_color",tip)
	return m
func _sphere(parent: Node3D, size: Vector3,pos: Vector3,m: Material) -> MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radius=0.5
	mesh.height=1.0
	mesh.radial_segments=24
	mesh.rings=12
	var obj:=MeshInstance3D.new()
	obj.mesh=mesh
	obj.position=pos
	obj.scale=size
	obj.material_override=m
	parent.add_child(obj)
	return obj
func _wing_segment(parent: Node3D,s: float,outer: bool,m: Material) -> void:
	# Two jointed feather surfaces. Individually shaped primaries overlap the
	# tapered wing silhouette, rather than a pair of flapping triangles.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length:=wing_span*(0.54 if outer else 0.46)
	var chord:=0.14 if outer else 0.25
	var count:=8 if outer else 6
	for i in count:
		var u:=float(i)/count
		var z:=length*u
		var feather_len:=chord*(1.0-0.55*u if outer else 1.0-0.20*u)
		var x:=(-0.07 if outer else 0.06)-0.12*u
		var a:=Vector3(x+0.04,0.014,s*z)
		var b:=Vector3(x+0.03,0.012,s*(z+length/count*1.40))
		var c:=Vector3(x-feather_len, -0.024,s*(z+length/count*0.57+0.015))
		var d:=Vector3(x-feather_len*0.75,0.00,s*z)
		var shade:=Color(0.62,0.66,0.70) if outer and i>count-4 else Color(0.93,0.94,1.0)
		var vs: Array=[a,b,c,a,c,d]
		var uv: Array=[Vector2(u,0),Vector2(u+0.12,0),Vector2(u+0.08,1),Vector2(u,0),Vector2(u+0.08,1),Vector2(u,0.8)]
		for j in vs.size():
			st.set_color(shade)
			st.set_uv(uv[j])
			st.add_vertex(vs[j])
	# Rounded shoulder coverts hide feather roots.
	var e:=Vector3(-0.02,0.025,s*length)
	var root:=Vector3(0.08,0.035,0)
	var back:=Vector3(-0.11,0,0)
	for v in [root,e,back]:
		st.set_color(Color(0.82,0.85,0.90))
		st.set_uv(Vector2(absf(v.z)/length,absf(v.x)*3.0))
		st.add_vertex(v)
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.material_override=m
	parent.add_child(mi)
func _build_model() -> void:
	var main: Color=[Color("#5a626b"),Color("#3b3d43"),Color("#725343")][palette]
	var upper:=_material(main,main.darkened(0.65))
	var belly:=_material(main.lightened(0.40),main)
	var black:=LabArena.material(Color("#171a20"),0.0,0.62)
	var beak:=LabArena.material(Color("#9b8161") if palette==2 else Color("#35363b"),0.0,0.62)
	_sphere(self,Vector3(0.41,0.20,0.20),Vector3.ZERO,upper)
	_sphere(self,Vector3(0.30,0.14,0.17),Vector3(0.02,-0.055,0),belly)
	_sphere(self,Vector3(0.19,0.16,0.15),Vector3(0.21,0.045,0),upper)
	var bill:=CylinderMesh.new()
	bill.top_radius=0.004
	bill.bottom_radius=0.033
	bill.height=0.10
	bill.radial_segments=9
	var b:=MeshInstance3D.new()
	b.mesh=bill
	b.position=Vector3(0.33,0.028,0)
	b.rotation.z=-PI/2
	b.material_override=beak
	add_child(b)
	for s in [-1.0,1.0]:
		_sphere(self,Vector3(0.029,0.030,0.016),Vector3(0.24,0.072,s*0.070),black)
		var pivot:=Node3D.new()
		add_child(pivot)
		pivot.position=Vector3(0.04,0.04,s*0.076)
		wings.append(pivot)
		_wing_segment(pivot,s,false,upper)
		var tip:=Node3D.new()
		pivot.add_child(tip)
		tip.position=Vector3(-0.025,0,s*wing_span*0.45)
		tips.append(tip)
		_wing_segment(tip,s,true,upper)
	tail=Node3D.new()
	add_child(tail)
	tail.position=Vector3(-0.16,0,0)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var z: float=(i-3)*0.027
		for v in [Vector3(0,0,z*0.35),Vector3(-0.22+absf(z)*0.35,-0.016,z-0.02),Vector3(-0.22+absf(z)*0.35,-0.016,z+0.02)]:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(v.z*3.0+0.5,-v.x*4.0))
			st.add_vertex(v)
	st.generate_normals()
	var tm:=MeshInstance3D.new()
	tm.mesh=st.commit()
	tm.material_override=upper
	tail.add_child(tm)
