extends RefCounted
## Only explicit authored structural material on the exact contacting shape.
## No inference from visual palette, body name, score, or nearby geometry.
const FLAG:="--geographic-material-cue-review"
const META:="geographic_contact_material"
const ROLES:=["wood","metal","stone"]
static func allowed()->bool:
	var args:=OS.get_cmdline_user_args()
	return FLAG in args and "--no-geographic-material-cue-review" not in args
static func tag(shape:CollisionShape3D,role:String)->void:
	if allowed() and role in ROLES:shape.set_meta(META,role)
static func resolve(body:Node,shape_index:int)->String:
	if not allowed() or not is_instance_valid(body) or not body is CollisionObject3D or shape_index<0:return ""
	var collider:=body as CollisionObject3D
	var owner_id:=collider.shape_find_owner(shape_index) if _valid_index(collider,shape_index) else -1
	if owner_id<0:return ""
	var owner:=collider.shape_owner_get_owner(owner_id)
	if not owner is CollisionShape3D:return ""
	var role:=str(owner.get_meta(META,""))
	return role if role in ROLES else ""
static func _valid_index(body:CollisionObject3D,index:int)->bool:
	for owner_id in body.get_shape_owners():
		for i in body.shape_owner_get_shape_count(owner_id):
			if body.shape_owner_get_shape_index(owner_id,i)==index:return true
	return false
