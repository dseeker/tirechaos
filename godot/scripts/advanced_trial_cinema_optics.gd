extends "res://scripts/standalone_physical_lens.gd"
## Ring Toss and Speed Demon source subjects only; the shared helper owns
## the single physical lens/EV/framing path. Existing AdvancedTrials camera
## and gameplay controllers remain authoritative.
const RING_FEATURE:=&"ring_cinema_optics"
const SPEED_FEATURE:=&"speed_cinema_optics"
const RING_MM:Array[float]=[18.0,28.0,50.0]
const SPEED_MM:Array[float]=[18.0,28.0,32.0]
const RING_LABELS:Array[String]=["RING_SKATE_CAM","RING_FORMATION_WIDE","RING_CHASE_WIDE","RING_CINEMATIC_CHASE"]
const SPEED_LABELS:Array[String]=["SPEED_SKATE_CAM","SPEED_FORMATION_WIDE","SPEED_CHASE_WIDE","SPEED_CINEMATIC_CHASE"]
const GATE_FONT:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var mode_kind:StringName=&""
static func feature_for_mode(kind:StringName)->StringName:
	return RING_FEATURE if kind==&"ring" else (SPEED_FEATURE if kind==&"speed" else &"")
func configure_mode(cam:Camera3D,calibration:CameraAttributesPhysical,kind:StringName)->void:
	mode_kind=kind
	var key:=feature_for_mode(kind)
	configure(cam,calibration,key!=&"" and ExperimentalFeatures.runtime_requested(key))
static func _world_scale(node:Node3D)->float:
	var sz:=node.global_basis.get_scale().abs()
	return maxf(sz.x,maxf(sz.y,sz.z))
func _ring_bounds(pole:AnimatableBody3D,subjects:Array[Dictionary],roles:Array[String])->int:
	if not is_instance_valid(pole) or not pole.is_visible_in_tree():return 0
	var count:=0
	# Source moved pole collider, cap and actual painted acceptance disks.
	# Read live child geometry and transforms, never invent a target pose.
	for child in pole.get_children():
		var extent:=0.0
		var role:=""
		if child is CollisionShape3D and child.shape is CylinderShape3D and not child.disabled:
			var cylinder:=child.shape as CylinderShape3D
			extent=sqrt(cylinder.radius*cylinder.radius+cylinder.height*cylinder.height*.25)*_world_scale(child)
			role="actual moving pole collider"
		elif child is MeshInstance3D and child.is_visible_in_tree():
			if child.mesh is CylinderMesh:
				var disk:=child.mesh as CylinderMesh
				var r:=maxf(disk.top_radius,disk.bottom_radius)
				extent=sqrt(r*r+disk.height*disk.height*.25)*_world_scale(child)
				role="actual pole or painted acceptance disk"
			elif child.mesh is SphereMesh:
				var cap:=child.mesh as SphereMesh
				extent=maxf(cap.radius,cap.height*.5)*_world_scale(child)
				role="actual pole cap"
		if extent>0.:
			var subject:=child as Node3D
			subjects.append({"point":subject.global_position,"radius":extent});roles.append(role);count+=1
	return count
func plan(cam:Camera3D,view:int,tire:RigidBody3D,radius:float,width:float,pole:AnimatableBody3D,checkpoints:Array[Vector3],half_widths:Array[float],next_checkpoint:int,goal:Vector3,finish_half_width:float,strength:float)->Dictionary:
	if mode_kind not in [&"ring",&"speed"] or not is_instance_valid(cam) or not is_instance_valid(tire) or not tire.visible:
		return {"safe":false,"reason":"missing real trial subject or unsupported mode"}
	var focus:=tire.global_position
	var extent:=sqrt(radius*radius+width*width*.25)
	var subjects:Array[Dictionary]=[{"point":focus,"radius":extent}]
	var roles:Array[String]=["actual launched tire"]
	var paired:=false
	var gate_index:=-1
	var pole_pos:Variant=null
	if mode_kind==&"ring" and is_instance_valid(pole):
		var p:=pole.global_position
		pole_pos=[p.x,p.y,p.z]
		var planar:=Vector2(focus.x-p.x,focus.z-p.z).length()
		# Approach telephoto is allowed only before the real pole becomes
		# the relevant second subject; landing reads both with deep focus.
		if planar<=maxf(8.5,radius*6.):
			paired=_ring_bounds(pole,subjects,roles)>0
			if paired:focus=focus.lerp(p+Vector3.UP*.2,.35)
	elif mode_kind==&"speed":
		var cp:=goal
		var hw:=finish_half_width
		gate_index=next_checkpoint
		if next_checkpoint>=0 and next_checkpoint<checkpoints.size() and next_checkpoint<half_widths.size():
			cp=checkpoints[next_checkpoint];hw=half_widths[next_checkpoint]
		elif next_checkpoint!=checkpoints.size():
			gate_index=-1
		var along:=cp.x-tire.global_position.x
		if gate_index>=0 and is_finite(hw) and hw>0. and along>=-2. and along<=maxf(32.,hw*2.):
			# Source AdvancedTrials._gate uses registered actual scoring
			# checkpoint center/width, two 2.4m posts and 2.35m crossbar,
			# plus 2.62m marker. End bounds cover whole convex gate span.
			for side in [-1.0,1.0]:
				subjects.append({"point":cp+Vector3(0,1.2,side*hw),"radius":1.21})
				roles.append("actual registered checkpoint post")
			var words:="FINISH" if gate_index==checkpoints.size() else "GATE %02d"%(gate_index+1)
			var marker_size:=GATE_FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_CENTER,-1,64)*.012
			var marker_extent:=maxf(.65,marker_size.length()*.5+.10)
			subjects.append({"point":cp+Vector3(-.09,2.62,0),"radius":marker_extent})
			roles.append("actual registered checkpoint marker")
			paired=true
	var candidate:=plan_subjects(cam,view,subjects,focus,strength,RING_MM if mode_kind==&"ring" else SPEED_MM,RING_LABELS if mode_kind==&"ring" else SPEED_LABELS,mode_kind==&"ring" and not paired)
	candidate["mode"]=String(mode_kind)
	candidate["subject_roles"]=roles
	candidate["paired_required"]=paired
	candidate["registered_gate_index"]=gate_index
	candidate["actual_pole_position"]=pole_pos
	return candidate
func step(cam:Camera3D,dt:float,view:int,rolling:bool,enabled:bool,strength:float,stock_fov:float,tire:RigidBody3D,radius:float,width:float,pole:AnimatableBody3D,checkpoints:Array[Vector3],half_widths:Array[float],next_checkpoint:int,goal:Vector3,finish_half_width:float)->String:
	if not eligible(cam,rolling,enabled,strength,stock_fov):return ""
	return apply_candidate(cam,dt,view,stock_fov,plan(cam,view,tire,radius,width,pole,checkpoints,half_widths,next_checkpoint,goal,finish_half_width,strength))
