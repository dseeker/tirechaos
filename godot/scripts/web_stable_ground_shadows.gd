class_name WebStableGroundShadows
extends Node3D
## Bounded Compatibility shadow-map alternative. Geometry is visual only;
## every receiver vertex uses a real layer-1 physics ray, never alters bodies.
const CAPACITY:=14
const SEARCH_M:=38.0
const RIM:=8
const MAX_HOVER_M:=10.0
const MAX_REGISTRY:=4096
const MAX_QUERIES_PER_TICK:=60
const GROUND_MASK:=1
const SHADER=preload("res://shaders/web_projected_ground_shadow.gdshader")
var sun:DirectionalLight3D
var oriented_shape_bounds:=false
var scope:Node
var registry:Dictionary={}
var shape_bounds:Dictionary={}
var slots:Array[Dictionary]=[]
var active:Dictionary={}
var elapsed:=0.0
var select_clock:=0.0
var queries:=0
var peak_queries:=0
var peak_active:=0
var total_projected:=0
static func enabled()->bool:
	return (OS.has_feature("web") or "--web-stable-shadows" in OS.get_cmdline_user_args()) and not "--web-shadowmaps" in OS.get_cmdline_user_args()
# Independent optional improvement to the existing Web/Compatibility
# projector. Do not select or disable a shadow backend with this flag.
static func oriented_bounds_requested(args:PackedStringArray,compatibility:bool)->bool:
	return compatibility and "--web-stable-shape-bounds" in args and not "--no-web-stable-shape-bounds" in args
static func install(light:DirectionalLight3D)->void:
	if not enabled():return
	light.shadow_enabled=false
	light.shadow_contact_shadows_allow=false
	if light.get_node_or_null("WebStableGroundShadows")!=null:return
	var system:=WebStableGroundShadows.new();system.name="WebStableGroundShadows";system.sun=light
	light.add_child(system)
func _ready()->void:
	add_to_group("web_projected_ground_shadows")
	oriented_shape_bounds=oriented_bounds_requested(OS.get_cmdline_user_args(),OS.has_feature("web") or RenderingServer.get_current_rendering_method()=="gl_compatibility" or DisplayServer.get_name()=="headless")
	top_level=true;global_transform=Transform3D.IDENTITY
	scope=sun
	while scope.get_parent()!=null and not scope.get_parent() is Viewport:scope=scope.get_parent()
	for i in CAPACITY:
		var visual:=MeshInstance3D.new();visual.name="ProjectedGroundShadow_%02d"%i
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;visual.visible=false
		var mesh:=ImmediateMesh.new();visual.mesh=mesh
		var mat:=ShaderMaterial.new();mat.shader=SHADER;visual.material_override=mat
		add_child(visual);slots.append({"mesh":mesh,"visual":visual,"mat":mat,"id":0,"updated":-100.0})
	get_tree().node_added.connect(_added);get_tree().node_removed.connect(_removed)
	_scan(scope)
func _exit_tree()->void:
	if get_tree()!=null:
		if get_tree().node_added.is_connected(_added):get_tree().node_added.disconnect(_added)
		if get_tree().node_removed.is_connected(_removed):get_tree().node_removed.disconnect(_removed)
func _static_candidate(n:Node)->bool:
	return n.is_in_group("terrain_obstacle") or n.is_in_group("scenery_obstacle") or n.is_in_group("field_wall") or n.is_in_group("swiss_tree")
func _added(n:Node)->void:
	if not is_instance_valid(scope) or not scope.is_ancestor_of(n):return
	if not (n is RigidBody3D or n is AnimatableBody3D or (n is StaticBody3D and _static_candidate(n))):return
	# Reserve space for the actual tire even in dense/streamed scenery.
	if registry.size()>=MAX_REGISTRY:
		if not _priority(n):return
		for id in registry.keys():
			if not is_instance_valid(registry[id]) or not _priority(registry[id]):registry.erase(id);break
		if registry.size()>=MAX_REGISTRY:return
	registry[n.get_instance_id()]=n
func _removed(n:Node)->void:
	registry.erase(n.get_instance_id())
func _scan(n:Node)->void:
	_added(n)
	for c in n.get_children():_scan(c)
func _shape_aabb(shape:Shape3D)->AABB:
	var id:=shape.get_instance_id()
	if shape_bounds.has(id):return shape_bounds[id]
	var dims:=Vector3.ZERO
	if shape is BoxShape3D:dims=shape.size
	elif shape is SphereShape3D:dims=Vector3.ONE*shape.radius*2.0
	elif shape is CylinderShape3D or shape is CapsuleShape3D:dims=Vector3(shape.radius*2.0,shape.height,shape.radius*2.0)
	var a:=AABB(-dims*.5,dims)
	if dims==Vector3.ZERO and shape is ConvexPolygonShape3D and not shape.points.is_empty():
		a=AABB(shape.points[0],Vector3.ZERO)
		for p in shape.points:a=a.expand(p)
	if shape_bounds.size()>=512:shape_bounds.clear()
	shape_bounds[id]=a;return a
# Support bounds of rotationally symmetric primitives. Transforming the
# corners of their *box* AABB instead makes a rolling round wheel appear
# to grow/shrink by sqrt(2). This is only the visual projector estimate;
# never change the actual physics shape, transform, mass, or collision.
func _oriented_primitive_aabb(shape:Shape3D,pose:Transform3D)->AABB:
	if not (shape is CylinderShape3D or shape is SphereShape3D or shape is CapsuleShape3D):return AABB()
	var extent:=Vector3.ZERO
	for axis in 3:
		var x:float=pose.basis.x[axis];var y:float=pose.basis.y[axis];var z:float=pose.basis.z[axis]
		if shape is CylinderShape3D:
			extent[axis]=shape.radius*sqrt(x*x+z*z)+shape.height*.5*absf(y)
		elif shape is SphereShape3D:
			extent[axis]=shape.radius*sqrt(x*x+y*y+z*z)
		elif shape is CapsuleShape3D:
			extent[axis]=shape.radius*sqrt(x*x+y*y+z*z)+maxf(0.0,shape.height*.5-shape.radius)*absf(y)
	if not extent.is_finite() or not pose.origin.is_finite():return AABB()
	return AABB(pose.origin-extent,extent*2.0)

func _body_aabb(body:PhysicsBody3D)->AABB:
	var first:=true;var result:=AABB()
	for n in body.get_children():
		if not n is CollisionShape3D or n.disabled or n.shape==null:continue
		if oriented_shape_bounds:
			var oriented:=_oriented_primitive_aabb(n.shape,n.global_transform)
			if oriented.size.length_squared()>=.0001:
				result=oriented if first else result.merge(oriented);first=false
				continue
		var a:=_shape_aabb(n.shape)
		if a.size.length_squared()<.0001:continue
		for i in 8:
			var p:Vector3=n.global_transform*a.get_endpoint(i)
			if first:result=AABB(p,Vector3.ZERO);first=false
			else:result=result.expand(p)
	return result
func _priority(body:PhysicsBody3D)->bool:
	return (body.collision_layer & 4)!=0 or "Tire" in str(body.name)
func _hide_slot(slot:Dictionary)->void:
	slot.visual.hide();slot.id=0;slot.updated=-100.0
func _select(camera:Camera3D)->void:
	var hits:Array[Dictionary]=[]
	for id in registry.keys():
		var body=registry[id]
		if not is_instance_valid(body) or not body.is_inside_tree() or not body.is_visible_in_tree() or body.collision_layer==0:continue
		var distance:float=body.global_position.distance_to(camera.global_position)
		if distance>SEARCH_M:continue
		var bounds:=_body_aabb(body)
		if bounds.size.length_squared()<.0025 or maxf(bounds.size.x,bounds.size.z)>14.0:continue
		var rank:float=distance-100.0 if _priority(body) else distance
		# Retain a selected caster in the nearby band; no rapid rank churn.
		if active.has(id):rank-=2.0
		hits.append({"id":id,"rank":rank})
	hits.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.rank<b.rank if not is_equal_approx(a.rank,b.rank) else a.id<b.id)
	var chosen:Dictionary={}
	for i in mini(hits.size(),CAPACITY):chosen[hits[i].id]=true
	for id in active.keys():
		if not chosen.has(id):_hide_slot(slots[active[id]]);active.erase(id)
	for id in chosen:
		if active.has(id):continue
		for i in slots.size():
			if slots[i].id==0:slots[i].id=id;active[id]=i;break
	peak_active=maxi(peak_active,active.size())
func _ray(space:PhysicsDirectSpaceState3D,p:Vector2,top:float,bottom:float,exclude:Array[RID])->Dictionary:
	queries+=1
	var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,top,p.y),Vector3(p.x,bottom,p.y),GROUND_MASK,exclude)
	q.collide_with_bodies=true;q.collide_with_areas=false
	return space.intersect_ray(q)
func footprint(center:Vector3,extent:Vector3,ground_y:float,to_sun:Vector3)->Dictionary:
	var hover:=maxf(0.0,center.y-ground_y-extent.y*.5)
	if hover>MAX_HOVER_M:return {}
	var offset:Vector2=-Vector2(to_sun.x,to_sun.z)/maxf(to_sun.y,.25)*minf(maxf(center.y-ground_y,0.0),2.6)
	if offset.length()>4.5:offset=offset.normalized()*4.5
	var radii:=Vector2(maxf(extent.x*.52,.14),maxf(extent.z*.52,.14))*(1.0+hover*.12)
	# Keep broad, soft contact on tall trunks without pretending to resolve canopies.
	var extra:=minf(extent.y*.10,.6);radii+=Vector2.ONE*extra
	return {"center":Vector2(center.x,center.z)+offset*.65,"radii":radii,"strength":.39*(1.0-smoothstep(1.0,MAX_HOVER_M,hover)),"hover":hover}
func _project(body:PhysicsBody3D,slot:Dictionary,space:PhysicsDirectSpaceState3D,camera:Camera3D)->void:
	var bounds:=_body_aabb(body)
	var center:=bounds.get_center();var ext:=bounds.size
	if ext.length_squared()<.0025:slot.visual.hide();return
	var exclude:Array[RID]=[body.get_rid()]
	var ground:=_ray(space,Vector2(center.x,center.z),center.y+maxf(ext.y*.5,1.0)+.5,center.y-45.0,exclude)
	if ground.is_empty() or ground.normal.y<.22:slot.visual.hide();return
	var footprint_data:=footprint(center,ext,ground.position.y,sun.global_basis.z.normalized())
	if footprint_data.is_empty():slot.visual.hide();return
	var p:Vector2=footprint_data.center;var r:Vector2=footprint_data.radii
	var hit:=_ray(space,p,center.y+maxf(ext.y*.5,1.0)+4.0,center.y-45.0,exclude)
	if hit.is_empty() or hit.normal.y<.22:slot.visual.hide();return
	var anchor:Vector3=hit.position;var points:=PackedVector3Array([anchor+hit.normal*.035])
	var coords:=PackedVector2Array([Vector2(.5,.5)])
	for i in RIM:
		var theta:=TAU*float(i)/RIM;var uv:=Vector2(cos(theta),sin(theta));var q:=p+uv*r
		var h:=_ray(space,q,center.y+maxf(ext.y*.5,1.0)+4.0,center.y-45.0,exclude)
		if h.is_empty() or h.normal.y<.18 or absf(h.position.y-anchor.y)>maxf(r.length()*1.7,.45):slot.visual.hide();return
		points.append(h.position+h.normal*.035);coords.append(uv*.5+Vector2(.5,.5))
	var visual:MeshInstance3D=slot.visual;visual.global_position=anchor
	var mesh:ImmediateMesh=slot.mesh;mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RIM:
		for k in [0,i+1,(i+1)%RIM+1]:mesh.surface_set_uv(coords[k]);mesh.surface_add_vertex(points[k]-anchor)
	mesh.surface_end()
	var fade:=1.0-smoothstep(SEARCH_M-8.0,SEARCH_M,center.distance_to(camera.global_position))
	slot.mat.set_shader_parameter("strength",footprint_data.strength*fade)
	visual.visible=fade>.005;total_projected+=int(visual.visible)
func _physics_process(delta:float)->void:
	if not is_instance_valid(sun):return
	# Some biome-specific lighting calibrations follow WebProfile.apply_sun.
	# Never permit a late re-enable to restore unstable shadow-map sampling.
	sun.shadow_enabled=false
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	elapsed+=delta;select_clock+=delta;queries=0
	if select_clock>=.12:select_clock=0.0;_select(camera)
	var space:=get_world_3d().direct_space_state
	var due:Array[Dictionary]=[]
	for id in active.keys():
		var slot:Dictionary=slots[active[id]];var body=registry.get(id)
		if not is_instance_valid(body) or not body.is_visible_in_tree() or body.collision_layer==0:slot.visual.hide();continue
		var interval:=.016 if _priority(body) else (.15 if body is StaticBody3D else .065)
		if elapsed-slot.updated>=interval:due.append({"id":id,"last":slot.updated})
	# Oldest pending first; casts stay ordered and no one is starved by a
	# crowded avalanche. Hard per-physics-tick query budget for mobile CPUs.
	due.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.last<b.last if not is_equal_approx(a.last,b.last) else a.id<b.id)
	for item in due:
		if queries+RIM+2>MAX_QUERIES_PER_TICK:break
		var slot:Dictionary=slots[active[item.id]];slot.updated=elapsed;_project(registry[item.id],slot,space,camera)
	peak_queries=maxi(peak_queries,queries)
func snapshot()->Dictionary:
	var hero_visible:=false;var hero_center:=Vector3.ZERO;var body_center:=Vector3.ZERO
	for id in active:
		var body=registry.get(id)
		if is_instance_valid(body) and _priority(body):
			var visual:MeshInstance3D=slots[active[id]].visual
			if visual.visible:
				hero_visible=true;hero_center=visual.global_position;body_center=body.global_position;break
	return {"hero_visible":hero_visible,"hero_shadow_center":[hero_center.x,hero_center.y,hero_center.z],"hero_body_position":[body_center.x,body_center.y,body_center.z],"backend":"world_ground_projected_mesh","shadow_map_enabled":sun.shadow_enabled if is_instance_valid(sun) else false,"capacity":CAPACITY,"query_budget_per_tick":MAX_QUERIES_PER_TICK,"registered":registry.size(),"active":active.size(),"peak_active":peak_active,"peak_queries_per_tick":peak_queries,"total_projected":total_projected,"visible":slots.filter(func(s:Dictionary)->bool:return s.visual.visible).size()}
