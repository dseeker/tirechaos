extends SwissTargetField
## TEST-ONLY adapter; production field unchanged and no runtime import.
## Negative/default use inherited stock code exactly; positive reconstructs
## only the same field body's ordinary initialization before source attachment.
const LogArt=preload("res://tests/swiss_fallen_log_feasibility.gd")
func configure(terrain:SwissTerrain,show_visuals:bool)->void:
	super.configure(terrain,show_visuals)
	LogArt.assign(placements,world)
func _spawn(spec:Dictionary)->RigidBody3D:
	if not LogArt.allowed() or not spec.get("fallen_log_review",false) or spec.get("whimsical",false):return super._spawn(spec)
	var body:=RigidBody3D.new()
	body.name=spec.id
	body.set_meta("target_id",spec.id)
	body.set_meta("target_category",spec.category)
	body.set_meta("base_points",420 if spec.category=="rock" else 440)
	body.add_to_group("everest_nextgen_target")
	body.mass=spec.mass
	body.freeze=true
	body.collision_layer=2
	body.collision_mask=1|4
	body.continuous_cd=true
	var pm:=PhysicsMaterial.new();pm.friction=0.92;pm.bounce=0.08
	body.physics_material_override=pm
	if LogArt.attach(body,spec,world,visual):
		add_child(body);return body
	body.free()
	return super._spawn(spec)
