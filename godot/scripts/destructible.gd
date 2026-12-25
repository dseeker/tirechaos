class_name LabTarget
extends RigidBody3D

signal toppled(points: int)
var start_position: Vector3
var counted := false
var initialized := false

func _ready() -> void:
	start_position = global_position
	initialized = true

func _physics_process(_delta: float) -> void:
	if not initialized or counted:
		return
	# Score once when knocked significantly away or tipped beyond 35 degrees.
	if global_position.distance_to(start_position) > 0.55 or global_basis.y.dot(Vector3.UP) < 0.82:
		counted = true
		toppled.emit(100)
