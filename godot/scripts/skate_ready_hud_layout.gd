extends RefCounted
## Keep the actual READY navigation buttons outside the projected physical
## tire, without altering camera framing, game state, focus or activation.
const FLAG:=&"skate_ready_hud_clearance_review"
const CACHE:=&"_skate_ready_hud_layout"
const BUTTON_SIZE:=Vector2(210.,42.)
const GAP:=6.
const EDGE:=24.
const MARGIN:=12.

static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(FLAG) and SkateCameraRig.ready_enabled()

static func screen_rect(control:Control)->Rect2:
	var xf:=control.get_global_transform_with_canvas()
	var a:=xf*Vector2.ZERO
	var b:=xf*control.size
	return Rect2(a.min(b),a.max(b)-a.min(b))

static func projected_tire(cam:Camera3D,tire:Node3D)->Rect2:
	for child in tire.get_children():
		if not child is CollisionShape3D or not child.shape is CylinderShape3D:continue
		var shape:=child.shape as CylinderShape3D
		var lower:=Vector2(INF,INF);var upper:=Vector2(-INF,-INF)
		for edge:float in [-.5,.5]:
			for i in 32:
				var a:=TAU*float(i)/32.
				var p:Vector3=child.global_transform*Vector3(shape.radius*cos(a),shape.height*edge,shape.radius*sin(a))
				if cam.is_position_behind(p):return cam.get_viewport().get_visible_rect()
				var q:=cam.unproject_position(p)
				lower=lower.min(q);upper=upper.max(q)
		if lower.is_finite() and upper.is_finite():return Rect2(lower,upper-lower)
	return Rect2()

static func pair_rect(x:float,y:float,has_map:bool)->Rect2:
	return Rect2(Vector2(x,y),Vector2(BUTTON_SIZE.x,BUTTON_SIZE.y*(2. if has_map else 1.)+(GAP if has_map else 0.)))

static func layout(game:Node)->Dictionary:
	if not enabled() or not is_instance_valid(game) or not "tire" in game or not "camera" in game or not "launch_controls" in game:return {}
	if game.get("state")!="READY" and game.get("state")!="RUNNING":return {}
	var owner:=game.get("camera") as DescentCamera
	if not is_instance_valid(owner) or (game.get("state")=="READY" and not owner.skate.ready_primed):return {}
	var tire:=game.get("tire") as Node3D
	var view:=game.get_viewport()
	var cam:=view.get_camera_3d()
	if not is_instance_valid(tire) or not is_instance_valid(cam):return {}
	var size:=view.get_visible_rect().size
	var process_id:=Engine.get_process_frames()
	var prior:Dictionary=game.get_meta(CACHE,{})
	if prior.get("process_id",-1)==process_id and prior.get("viewport",Vector2.ZERO)==size:return prior
	var has_map:bool=bool(game.get("exploration_mode")) and game.get("state")=="READY"
	var physical:=projected_tire(cam,tire)
	var exclusion:=physical.grow(MARGIN) if physical.has_area() else Rect2()
	var stock:=pair_rect(size.x*.5-BUTTON_SIZE.x*.5,118.,has_map)
	var fit:=minf(size.x/1280.,size.y/720.)
	var side_y:=maxf(166.,154.*fit+MARGIN)
	var inset:=maxf(EDGE,24.*fit)
	var area:=Rect2(Vector2.ZERO,size)
	var max_y:=size.y*.46
	var launch:=game.get("launch_controls") as Control
	if is_instance_valid(launch) and launch.is_visible_in_tree():max_y=minf(max_y,screen_rect(launch).position.y-MARGIN)
	var safe:=Rect2(Vector2.ZERO,Vector2(size.x,max_y))
	var options:Dictionary={"center":stock,"right":pair_rect(size.x-inset-BUTTON_SIZE.x,side_y,has_map),"left":pair_rect(inset,side_y,has_map)}
	var chosen:Rect2=stock
	var placement:="unresolved"
	# Once moved, keep the same side while it remains clear, rather than
	# jumping between sides as an aimed tire rocks in the view.
	var order:Array[String]=["center","right","left"]
	var previous:=str(prior.get("placement","")) if is_equal_approx(float(prior.get("radius",-1.)),owner.subject_radius) else ""
	if previous in ["right","left"]:
		order.erase(previous);order.push_front(previous)
	for key:String in order:
		var candidate:Rect2=options[key]
		if not area.encloses(candidate) or (key!="center" and not safe.encloses(candidate)):continue
		if exclusion.has_area() and candidate.intersects(exclusion):continue
		placement=key;chosen=candidate;break
	var main_rect:=Rect2(chosen.position,BUTTON_SIZE)
	var map_rect:=Rect2(chosen.position+Vector2(0.,BUTTON_SIZE.y+GAP),BUTTON_SIZE)
	var result:Dictionary={"process_id":process_id,"viewport":size,"tire_rect":physical,"main_rect":main_rect,"map_rect":map_rect,"placement":placement,"has_map":has_map,"radius":owner.subject_radius,"resolved":placement!="unresolved"}
	game.set_meta(CACHE,result)
	return result

static func apply(button:Button,rect:Rect2)->void:
	# Same node, size, signal, focus and touch target as before.
	button.set_anchors_preset(Control.PRESET_TOP_LEFT,true)
	button.offset_left=rect.position.x;button.offset_top=rect.position.y
	button.offset_right=rect.end.x;button.offset_bottom=rect.end.y
