class_name IndustrialTarget
extends LabTarget
## Extended course only. A score needs actual contact from the live tire or a
## previously contacted target AND physical displacement/tip; slope settling
## alone never earns points. Original compact lab target behavior is unchanged.
signal course_contact(target:IndustrialTarget,actor:Node,direct:bool)
var touched:=false
var target_kind:="crate"
var points:=100
var displacement_threshold:=.32
var start_up:=Vector3.UP

func _ready()->void:
	super._ready()
	start_up=global_basis.y.normalized()
	contact_monitor=true
	max_contacts_reported=16
	body_entered.connect(_contact)

func _contact(body:Node)->void:
	if touched or not is_instance_valid(body):return
	var direct:=body.is_in_group("industrial_lab_tire")
	if not direct and not (body is IndustrialTarget and body.touched):return
	var source_speed:float=body.linear_velocity.length() if body is RigidBody3D else 2.0
	if source_speed<.45 and linear_velocity.length()<.45:return
	touched=true
	course_contact.emit(self,body,direct)

func _physics_process(_dt:float)->void:
	if not initialized or counted or not touched:return
	if global_position.distance_to(start_position)>displacement_threshold or global_basis.y.normalized().dot(start_up)<.82:
		counted=true
		toppled.emit(points)
