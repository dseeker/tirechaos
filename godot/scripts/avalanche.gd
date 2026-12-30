class_name AvalancheGame
extends Node3D
## Standalone Tire Storm planning/release/results loop. Collisions and scores
## are never culled by the active camera. All objects are real Jolt bodies.
const Selection=preload("res://scripts/mode_tire_selection.gd")
const LaunchGrid=preload("res://scripts/storm_launch_grid.gd")
const SupportedRest=preload("res://scripts/storm_supported_rest.gd")
const BUDGET:=100
const FIELD_X:=87.0
const FIELD_Z:=33.0
const GRID:=1.5
const RAMP_START:=-122.0
const RAMP_END:=-2.0
const ANGLE:=0.22
const TIRE_LAYER:=4
const OBJ_LAYER:=2
const WORLD_LAYER:=1
const COUNTS:=[100,300,500]
const PATTERNS:=["WAVE", "DUMP", "V-FORMATION", "SPIRAL"]
const OPTIONS:=[
	{"name":"DOMINO","cost":2,"points":20,"size":Vector3(0.25,1.72,0.82),"mass":3.0,"color":Color("#d79c48")},
	{"name":"CRATE","cost":6,"points":60,"size":Vector3(0.95,0.95,0.95),"mass":6.0,"color":Color("#926040")},
	{"name":"BARREL","cost":10,"points":100,"size":Vector3(0.8,1.15,0.8),"mass":8.0,"color":Color("#c86839")}
]
var phase:="PLANNING"
var map_id:=0
var arena_root:Node3D
var region_node:StormRegion
var physical_region_bounds:Rect2=StormRegion.bounds(0)
var map_menu:OptionButton
var region_contacts:Dictionary={}
var drag_contacts:Dictionary={}
var barrels_burst:=0
var burst_queue:Array[RigidBody3D]=[]
var burst_ids:Dictionary={}
const BARREL_BURST_SPEED:=3.0
# A body_entered callback is delivered after Jolt resolves the contact.
# Keep the last actual pre-solve body position/velocity so a transferred
# impulse is not mistaken for an insufficient incoming strike.
var contact_positions:Dictionary={}
var contact_velocities:Dictionary={}
var unburst_barrels:=0
var local_best:=0
var last_record_saved:=false
var tire_count:=100
var pattern:=0
var brush:=0
var brush_yaw:=0.0
var budget_used:=0
var layout: Array[Dictionary]=[]
var targets: Array[RigidBody3D]=[]
var target_meta: Dictionary={}
var fragment_sources: Dictionary={}
var fragments: Array[RigidBody3D]=[]
var ghost: MeshInstance3D
var ghost_material: StandardMaterial3D
var pool: Array[RigidBody3D]=[]
var active: Array[RigidBody3D]=[]
var released:=0
var peak_active:=0
var recycled:=0
var reached_field:=0
var section_reached:Array[Dictionary]=[{}, {}, {}]
var furthest_x:=-54.0
var first_hit_time:=-1.0
var last_score_time:=-1.0
var landed:={}
var hits:=0
var chains:=0
var max_chain:=0
var score_base:=0
var score_final:=0
var preview_score:=0
var preview_mode:=false
var countdown:=0.0
var elapsed:=0.0
var idle_time:=0.0
# Real supported-pose settlement is the default across storm regions.
var supported_rest_enabled:bool=SupportedRest.enabled_for_args(OS.get_cmdline_user_args())
var rest_witnesses:Dictionary={}
var supported_quiet_bodies:=0
var tick:=0
var old_cap_logged:=false
var stopped_by_player:=false
var stopped_at_motion:=0
var non_tire_motion:=0
var finish_reason:="SETTLED"
var attempts:=0
var result: Dictionary={}
var recent: Array[Dictionary]=[]
var best_clip: Array[Dictionary]=[]
var best_clip_score:=0
var clip_tail:=0
var replay_time:=0.0
var replay_end: Dictionary={}
var replay_index:=0
var replaying:=false
var camera: Camera3D
var lens_fx:CinematicLensFX
var storm_lens_enabled:=true
var foley:DescentAudio
var orbit_yaw:=0.65
var orbit_zoom:=0.83
var planning_center:=Vector2(42,0)
const STORM_VIEWS:=["SKATE CAM","FORMATION DRONE","FIELD OVERVIEW","TOP DOWN","FIELD SIDE","STORM CHASE"]
var camera_view:=0
var skate:=SkateCameraRig.new()
var formation:=preload("res://scripts/formation_drone.gd").new()
var formation_subject:RigidBody3D
var storm_progress:=-54.0
var replay_progress:=-54.0
var storm_lateral:=0.0
var tracked_front_x:=-54.0
var tracked_front_y:=0.0
var summit_speed_peaks:=[0.0,0.0,0.0]
var summit_peak_clearance:=0.0
var summit_longest_flight_s:=0.0
var summit_airborne:Dictionary={}
var summit_flight:Dictionary={}
var summit_tumbled:Dictionary={}
var replay_lateral:=0.0
var camera_focus:=Vector3(8,0,0)
var camera_mode:="PLANNING ORBIT"
var trace:=LabTrace.new()
var rng:=RandomNumberGenerator.new()
var tire_meshes: Array[ArrayMesh]=[]
var tire_materials: Array[ShaderMaterial]=[]
var tire_shapes: Array[CylinderShape3D]=[]
var tire_selection:=Selection.new()
var selected_storm_spec:Dictionary={}
var selected_grid:Dictionary={}
var tire_picker:OptionButton
var tire_selection_label:Label
var layout_save_button:Button
var grid_node: Node3D
var status_label: Label
var score_label: Label
var count_label: Label
var budget_ui: ProgressBar
var help_label: Label
var results_label: Label
var count_menu: OptionButton
var pattern_menu: OptionButton
var brush_menu: OptionButton
var action_bar: HBoxContainer
var stop_button:Button
var planning_bar: HBoxContainer
var replay_button: Button
var controls: VBoxContainer
var planning_group:VBoxContainer
var planning_actions:HBoxContainer
var budget_label:Label
var title_card:PanelContainer
var score_card:PanelContainer
var control_dock:PanelContainer
var title_label:Label
var camera_button:Button
var release_button:Button
var new_plan_button:Button
var hud_layout_phase:=""
var hud_motion_phase:=""
var hud_motion_tween:Tween
var hud_layout_size:=Vector2.ZERO
var hud_viewport:Viewport
var headless:=false
var replay_record:=true
var return_scene:="res://scenes/descent.tscn"
var step_usec_total:=0
var step_usec_max:=0
var measured_ticks:=0
var last_wall_usec:=0
var wall_run_usec:=0
var contact_events: Array[Array]=[]
var pending_seen: Dictionary={}
var camera_clock:=0.0
var style_points:=0
var achievements: Array[String]=[]

func _ready() -> void:
	headless=DisplayServer.get_name()=="headless"
	var selection_args:=OS.get_cmdline_user_args()
	if DeveloperSandboxSession.enabled and "--dev-all-tires" not in selection_args:selection_args.append("--dev-all-tires")
	tire_selection.configure(selection_args)
	trace.start()
	_build_arena()
	_build_camera()
	storm_lens_enabled=not WebProfile.compatibility()
	if "--lens-effects" in selection_args:storm_lens_enabled=true
	if "--no-lens-effects" in selection_args:storm_lens_enabled=false
	lens_fx=CinematicLensFX.new()
	lens_fx.allowed=storm_lens_enabled
	add_child(lens_fx)
	foley=DescentAudio.new()
	add_child(foley)
	_build_hud()
	_build_tire_assets()
	load_example()
	_refresh_best()
	event("mode_ready",{"mode":"tire_storm","budget":BUDGET,"counts":COUNTS,"maps":StormRegion.NAMES})
	_update_hud()

func _exit_tree() -> void:
	if is_instance_valid(hud_viewport) and hud_viewport.size_changed.is_connected(_layout_hud):
		hud_viewport.size_changed.disconnect(_layout_hud)
	hud_viewport=null
	trace.close()

func event(kind: String,data: Dictionary={}) -> void:
	trace.write(kind,attempts,data)

func ground_height(x:float,z:=0.0)->float:
	if map_id==2 and is_instance_valid(region_node) and region_node.region==map_id:return region_node.runtime_height(x,z)
	return StormRegion.height_for(map_id,x,z)

func summit_active()->bool:return map_id==2 and StormRegion.Summit.enabled()
func budget_limit()->int:return StormRegion.Summit.BUDGET if summit_active() else BUDGET
func field_x()->float:return (StormRegion.Summit.FIELD_X if summit_active() else 450.0) if map_id==2 else FIELD_X
func field_z()->float:return (StormRegion.Summit.FIELD_Z if summit_active() else 125.0) if map_id==2 else FIELD_Z
func launch_x()->float:return (StormRegion.Summit.LAUNCH_X if summit_active() else -425.0) if map_id==2 else -54.0
func zone_step()->float:return (StormRegion.Summit.ZONE_STEP if summit_active() else 145.0) if map_id==2 else 27.0
func _field_middle()->Vector2:return Vector2(field_x()*.48,0)
func _out_of_region(p:Vector3)->bool:
	var b:=physical_region_bounds
	return p.x<b.position.x-8 or p.x>b.end.x+8 or p.z<b.position.y-8 or p.z>b.end.y+8 or p.y<ground_height(p.x,p.z)-18.0

func _profile()->Dictionary:
	return StormRegion.PROFILES[map_id]

func _course_name()->String:return "SUMMIT AVALANCHE" if summit_active() else StormRegion.NAMES[map_id]

func select_map(index:int,example:=true)->bool:
	if phase!="PLANNING" or index<0 or index>=StormRegion.NAMES.size():return false
	if index!=map_id:
		clear_plan()
		map_id=index
		planning_center=_field_middle()
		orbit_zoom=.83
		preview_score=0
		_build_arena()
		_snap_planning_camera()
	if map_menu!=null:map_menu.select(map_id)
	_refresh_launch_grid()
	tire_selection.refresh_picker()
	_refresh_best()
	if example:load_example()
	event("region_selected",{"map":map_id,"name":StormRegion.NAMES[map_id],"gravity":_profile().gravity,"hazards":0 if region_node==null else region_node.hazards.size()})
	_update_hud()
	return true

func _build_arena() -> void:
	physical_region_bounds=StormRegion.bounds(map_id)
	if is_instance_valid(arena_root):
		remove_child(arena_root)
		arena_root.queue_free()
	arena_root=Node3D.new()
	arena_root.name="StormArena"
	add_child(arena_root)
	region_node=null
	region_node=StormRegion.new()
	arena_root.add_child(region_node)
	region_node.build(map_id,headless)
	grid_node=Node3D.new()
	arena_root.add_child(grid_node)
	var gridmat:=StandardMaterial3D.new()
	gridmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gridmat.albedo_color=Color("#78b9c9")
	gridmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	gridmat.albedo_color.a=0.44
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,gridmat)
	var gridsize:=6.0 if map_id==2 else GRID
	var nx:=floori(field_x()/gridsize)
	var nz:=floori(field_z()/gridsize)
	for xi in range(nx+1):
		var x:=float(xi)*gridsize
		for zi in range(-nz,nz):
			var z:=float(zi)*gridsize
			mesh.surface_add_vertex(Vector3(x,ground_height(x,z)+.04,z))
			mesh.surface_add_vertex(Vector3(x,ground_height(x,z+gridsize)+.04,z+gridsize))
	for zi in range(-nz,nz+1):
		var z:=float(zi)*gridsize
		for xi in range(nx):
			var x:=float(xi)*gridsize
			mesh.surface_add_vertex(Vector3(x,ground_height(x,z)+.04,z))
			mesh.surface_add_vertex(Vector3(x+gridsize,ground_height(x+gridsize,z)+.04,z))
	mesh.surface_end()
	var mi:=MeshInstance3D.new()
	mi.mesh=mesh
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid_node.add_child(mi)
	ghost=MeshInstance3D.new()
	ghost.mesh=BoxMesh.new()
	ghost_material=StandardMaterial3D.new()
	ghost_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.albedo_color=Color(0.25,0.8,0.8,0.45)
	ghost.material_override=ghost_material
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid_node.add_child(ghost)
	ghost.hide()

func _box(size:Vector3,pos:Vector3,mat:Material,solid:=true) -> Node3D:
	var n:Node3D
	if solid:
		var body:=StaticBody3D.new()
		body.collision_layer=WORLD_LAYER
		body.collision_mask=0
		var shape:=CollisionShape3D.new()
		var boxshape:=BoxShape3D.new()
		boxshape.size=size
		shape.shape=boxshape
		body.add_child(shape)
		n=body
	else:
		n=Node3D.new()
	n.position=pos
	n.add_child(LabArena.decoration(size,Vector3.ZERO,mat))
	arena_root.add_child(n)
	return n

func _variant(id:int)->int:return id%3 if selected_storm_spec.is_empty() else 0

func _grid_for(spec:Dictionary)->Dictionary:
	return LaunchGrid.layout(spec,StormRegion.bounds(map_id),launch_x(),map_id==2)

func _fitting_reason(spec:Dictionary)->String:
	var grid:=_grid_for(spec)
	if int(grid.get("capacity",0))<COUNTS[0]:return "This actual carcass cannot fit the minimum 100-tire launch in this region."
	return ""

func storm_capacity()->int:return 500 if selected_storm_spec.is_empty() else int(selected_grid.get("capacity",0))

func _storm_recordless()->bool:
	# Legacy calibrated storm capture QA historically uses its own isolated
	# save directory and verifies records. Preserve that exact stock
	# behavior; custom capture, DEV and hidden sandbox always read-only.
	var id:String=tire_selection.run_tire_id if tire_selection.run_started and phase!="PLANNING" else tire_selection.selected_id
	return DeveloperSandboxSession.enabled or tire_selection.developer or tire_selection.mixed_run or (tire_selection.capture and not id.is_empty())


func _refresh_launch_grid()->void:
	selected_grid=_grid_for(selected_storm_spec) if not selected_storm_spec.is_empty() else {}
	if not is_instance_valid(count_menu):return
	for i in COUNTS.size():
		var fits:bool=COUNTS[i]<=storm_capacity()
		count_menu.set_item_disabled(i,not fits)
		count_menu.set_item_tooltip(i,"" if fits else "Actual tire dimensions: this region's safe launch grid fits %d tires."%storm_capacity())
	count_menu.select(COUNTS.find(tire_count))
	count_menu.tooltip_text="How many tires to release" if selected_storm_spec.is_empty() else "Safe grid capacity: %d real tires; unavailable counts cannot fit."%storm_capacity()

func select_storm_tire(id:String)->bool:
	if phase!="PLANNING" or not tire_selection.choose(id):return false
	# Pool objects own actual colliders/mass; never silently resize an
	# existing active tire. Remove inactive prior-class pool before rebuild.
	for tire in pool:
		if is_instance_valid(tire):remove_child(tire);tire.queue_free()
	pool.clear();active.clear()
	tire_shapes.clear();tire_meshes.clear();tire_materials.clear()
	_build_tire_assets()
	_refresh_launch_grid()
	_refresh_best()
	_update_hud()
	event("storm_tire_selected",{"tire_id":id,"recordless":_storm_recordless(),"capacity":storm_capacity(),"radius_m":selected_storm_spec.get("radius",0.),"width_m":selected_storm_spec.get("width",0.),"mass_kg":selected_storm_spec.get("mass",0.)})
	return true

func _build_tire_assets() -> void:
	selected_storm_spec=tire_selection.spec()
	if not selected_storm_spec.is_empty():
		var shape:=CylinderShape3D.new()
		shape.radius=selected_storm_spec.radius;shape.height=selected_storm_spec.width
		tire_shapes.append(shape)
		# One real carcass/material shared by all pool instances, not
		# per-tire imported asset duplication. Actual dimensions retained.
		tire_meshes.append(tire_selection.mesh(96 if not WebProfile.compatibility() else 64))
		tire_materials.append(tire_selection.material())
		return
	for radius in [0.32,0.4,0.48]:
		var width:float=radius*0.65
		tire_meshes.append(TireMesh.build_carcass(radius,width,1.0,32))
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/rubber.gdshader")
		mat.set_shader_parameter("radius",radius)
		mat.set_shader_parameter("width",width)
		mat.set_shader_parameter("carcass",true)
		mat.set_shader_parameter("hybrid",false)
		tire_materials.append(mat)
		var shape:=CylinderShape3D.new()
		shape.radius=radius
		shape.height=width
		tire_shapes.append(shape)

func _ensure_pool(count:int) -> void:
	while pool.size()<count:
		var id:=pool.size()
		var variant:=_variant(id)
		var tire:=RigidBody3D.new()
		tire.name="StormTire_%03d"%id
		tire.mass=20.0*pow(tire_shapes[variant].radius/0.4,2.0) if selected_storm_spec.is_empty() else float(selected_storm_spec.mass)
		if not selected_storm_spec.is_empty():tire.inertia=tire_selection.inertia()
		tire.continuous_cd=id<100
		tire.can_sleep=true
		tire.freeze=true
		tire.collision_layer=0
		tire.collision_mask=0
		var pm:=PhysicsMaterial.new()
		pm.friction=0.72 if selected_storm_spec.is_empty() else float(selected_storm_spec.friction)
		pm.bounce=0.32 if selected_storm_spec.is_empty() else float(selected_storm_spec.bounce)
		tire.physics_material_override=pm
		tire.linear_damp=0.05
		tire.angular_damp=0.10 if selected_storm_spec.is_empty() else float(selected_storm_spec.angular_damp)
		var shape:=CollisionShape3D.new()
		shape.shape=tire_shapes[variant]
		shape.rotation.x=PI/2
		tire.add_child(shape)
		if not headless:
			var visual:=MeshInstance3D.new()
			visual.mesh=tire_meshes[variant]
			visual.material_override=tire_materials[variant]
			tire.add_child(visual)
		add_child(tire)
		tire.hide()
		pool.append(tire)
	event("pool_ready",{"capacity":pool.size()})

func _return_tire(tire:RigidBody3D) -> void:
	rest_witnesses.erase(tire)
	contact_positions.erase(tire)
	contact_velocities.erase(tire)
	tire.freeze=true
	tire.collision_layer=0
	tire.collision_mask=0
	tire.linear_velocity=Vector3.ZERO
	tire.angular_velocity=Vector3.ZERO
	tire.hide()
	tire.position=Vector3(0,-100,0)

func _release_tire(id:int, total:int) -> void:
	var tire:=pool[id]
	var lane:=id%24
	var row:=float(id/24)
	var radius:=tire_shapes[_variant(id)].radius
	var x:float=launch_x()-row*1.65
	var z:float=(float(lane)-11.5)*(4.2 if map_id==2 else 1.62)
	if preview_mode:
		z=(float(id)-2.0)*(22.0 if map_id==2 else 7.0)
		x=launch_x()
	elif pattern==0: x=launch_x()
	elif pattern==2:
		x-=absf(z)*0.34
	elif pattern==3:
		# A rotating stagger through the full lane array, never overlapping
		# at the launch: tires are still spawned by the same real pool.
		z=(float((id*5)%24)-11.5)*(4.2 if map_id==2 else 1.62)
		x=launch_x()-float(id%3)*1.25
	if selected_storm_spec.is_empty():z+=rng.randf_range(-0.15,0.15)
	else:
		var site:=LaunchGrid.position(selected_grid,id,launch_x(),pattern,preview_mode)
		x=site.x;z=site.y+rng.randf_range(-.05,.05)
	var angle:float=_profile().angle
	if map_id==2:angle=atan2(ground_height(x-1,z)-ground_height(x+1,z),2.0)
	var yaw:=Basis(Vector3.UP,rng.randf_range(-0.055,0.055))
	var center_y:=ground_height(x,z)+radius/cos(angle)+(0.12 if map_id==0 else 0.19)
	if not selected_storm_spec.is_empty():
		# Support of the real cylinder along measured slope normal, not
		# a scaled stock radius. Conservative release clearance.
		var n:=Vector3((ground_height(x-1,z)-ground_height(x+1,z))*.5,1.0,(ground_height(x,z-1)-ground_height(x,z+1))*.5).normalized()
		var axial:=absf(n.dot(yaw.z))
		var support:=radius*sqrt(maxf(0.,1.-axial*axial))+float(selected_storm_spec.width)*.5*axial
		center_y=ground_height(x,z)+support/maxf(.25,n.y)+.22
	tire.transform=Transform3D(yaw,Vector3(x,center_y,z))
	tire.gravity_scale=_profile().gravity
	tire.linear_damp=_profile().drag
	tire.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE if summit_active() else RigidBody3D.DAMP_MODE_COMBINE
	tire.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE if summit_active() else RigidBody3D.DAMP_MODE_COMBINE
	tire.physics_material_override.friction=(0.72 if map_id==0 else _profile().friction) if selected_storm_spec.is_empty() else float(selected_storm_spec.friction)
	tire.contact_monitor=id<100
	tire.max_contacts_reported=6 if tire.contact_monitor else 0
	tire.collision_layer=TIRE_LAYER
	tire.collision_mask=WORLD_LAYER|OBJ_LAYER|TIRE_LAYER
	tire.freeze=false
	tire.sleeping=false
	tire.show()
	var speed:=rng.randf_range(3.0,5.6 if selected_storm_spec.is_empty() else minf(5.6,float(selected_storm_spec.max_launch_speed)))
	var forward:=Vector3(cos(angle),-sin(angle),rng.randf_range(-0.08,0.08)).normalized()
	tire.linear_velocity=forward*speed
	tire.angular_velocity=Vector3(0,0,-speed/radius*rng.randf_range(0.87,1.15))
	active.append(tire)
	if unburst_barrels>0:_remember_contact_body(tire)
	released+=1
	peak_active=maxi(peak_active,active.size())
	if id==0 or id+1==total or id%50==49:
		event("tire_release",{"released":released,"planned":total,"active":active.size(),"position":LabTrace.vec(tire.position),"velocity":LabTrace.vec(tire.linear_velocity)})

func _make_target(entry:Dictionary,id:int) -> RigidBody3D:
	var kind:int=entry.kind
	var spec:Dictionary=OPTIONS[kind]
	var body:=RigidBody3D.new()
	body.name="StormTarget_%03d"%id
	body.mass=spec.mass
	body.gravity_scale=_profile().gravity
	body.freeze=true
	body.collision_layer=OBJ_LAYER
	body.collision_mask=WORLD_LAYER|OBJ_LAYER|TIRE_LAYER
	body.contact_monitor=true
	body.max_contacts_reported=12
	var pm:=PhysicsMaterial.new()
	pm.friction=0.52
	pm.bounce=0.09
	body.physics_material_override=pm
	body.linear_damp=0.18
	var s:=CollisionShape3D.new()
	if kind==2:
		var cylinder:=CylinderShape3D.new()
		cylinder.radius=spec.size.x*0.5
		cylinder.height=spec.size.y
		s.shape=cylinder
	else:
		var box:=BoxShape3D.new()
		box.size=spec.size
		s.shape=box
	body.add_child(s)
	var mat:=LabArena.material(spec.color,0.4 if kind==2 else 0.02,0.74)
	if kind==1:
		var prop:Node3D=load("res://assets/models/crate.glb").instantiate()
		body.add_child(prop)
		prop.scale=Vector3(1.81,2.13,0.82)
		prop.position.y=-0.48
	elif kind==2:
		var prop:Node3D=load("res://assets/models/barrel.glb").instantiate()
		body.add_child(prop)
		prop.scale=Vector3(1.10,1.25,1.10)
		prop.position.y=-0.575
		var hazard_mat:=LabArena.material(Color("#f1a239"),0.35,0.38)
		var band:=MeshInstance3D.new()
		var band_mesh:=CylinderMesh.new()
		band_mesh.top_radius=0.43
		band_mesh.bottom_radius=0.43
		band_mesh.height=0.13
		band.mesh=band_mesh
		band.material_override=hazard_mat
		body.add_child(band)
		band.position.y=0.20
	else:
		body.add_child(LabArena.decoration(spec.size,Vector3.ZERO,mat))
		var stripe:=LabArena.material(Color("#202c34"),0.1,0.58)
		for side in [-1,1]:
			body.add_child(LabArena.decoration(Vector3(0.015,0.11,0.74),Vector3(side*0.132,0.36,0),stripe))
	body.position=Vector3(entry.x,ground_height(entry.x,entry.z)+spec.size.y*0.5+0.02,entry.z)
	body.rotation.y=entry.yaw
	if map_id==2:
		# Seat the authored base on the actual local terrain plane.
		var x:float=entry.x;var z:float=entry.z
		var n:=Vector3((ground_height(x-1,z)-ground_height(x+1,z))*.5,1.0,(ground_height(x,z-1)-ground_height(x,z+1))*.5).normalized()
		var zaxis:=Vector3(sin(entry.yaw),0,cos(entry.yaw)).slide(n).normalized()
		body.basis=Basis(n.cross(zaxis).normalized(),n,zaxis)
		body.position=Vector3(x,ground_height(x,z),z)+n*(spec.size.y*.5+.03)
	add_child(body)
	body.body_entered.connect(_contact.bind(body))
	target_meta[body]={"id":id,"kind":kind,"hit":false,"depth":0,"entry":entry.duplicate(),"source":-1}
	if kind==2:unburst_barrels+=1
	return body

func _rebuild_targets() -> void:
	for fragment in fragments:
		remove_child(fragment)
		fragment.queue_free()
	fragments.clear()
	fragment_sources.clear()
	for target in targets:
		remove_child(target)
		target.queue_free()
	targets.clear()
	target_meta.clear()
	contact_events.clear()
	pending_seen.clear()
	burst_queue.clear()
	burst_ids.clear()
	contact_positions.clear()
	contact_velocities.clear()
	unburst_barrels=0
	for i in layout.size(): targets.append(_make_target(layout[i],i))

func _valid_site(p:Vector2,kind:int) -> bool:
	if kind<0 or kind>=OPTIONS.size() or absf(p.y)>field_z()-0.8 or p.x<0.6 or p.x>field_x()-0.6: return false
	for entry in layout:
		if p.distance_to(Vector2(entry.x,entry.z))<GRID*0.77: return false
	return budget_used+int(OPTIONS[kind].cost)<=budget_limit()

func place(kind:int,x:float,z:float,yaw:=0.0) -> bool:
	if phase!="PLANNING" or not _valid_site(Vector2(x,z),kind): return false
	layout.append({"kind":kind,"x":x,"z":z,"yaw":fposmod(yaw,TAU)})
	budget_used+=int(OPTIONS[kind].cost)
	targets.append(_make_target(layout.back(),layout.size()-1))
	event("plan_place",{"kind":kind,"x":x,"z":z,"yaw":yaw,"spent":budget_used})
	_update_hud()
	return true

func remove_near(p:Vector2) -> bool:
	if phase!="PLANNING": return false
	for i in layout.size():
		if p.distance_to(Vector2(layout[i].x,layout[i].z))<GRID*0.75:
			budget_used-=int(OPTIONS[layout[i].kind].cost)
			layout.remove_at(i)
			_rebuild_targets()
			event("plan_remove",{"spent":budget_used})
			_update_hud()
			return true
	return false

func clear_plan() -> void:
	if phase!="PLANNING": return
	layout.clear()
	budget_used=0
	_rebuild_targets()
	event("plan_clear")
	_update_hud()

func load_example() -> void:
	if phase!="PLANNING": return
	clear_plan()
	# Deliberately different strategic layouts for each map. Each costs
	# <=100 and consists of real, separately placed objects.
	match map_id:
		0:
			for z in [-15.0,-9.0,-3.0,3.0,9.0,15.0]:
				for x in [3.0,4.5,6.0,7.5]:place(0,x,z)
			for z in [-12.0,-6.0,0.0,6.0,12.0]:place(1,10.5,z)
			for z in [-6.0,6.0]:place(2,3.0,z)
		1:
			# Urban medians lie exactly in the -12/0/+12 lanes. Putting
			# all demonstration barrels behind those raised curbs robbed
			# the incoming tires of impact speed and made the intended
			# example burst chain dependent on crowd contact order. Place
			# the same three barrels in adjacent open lanes instead.
			# Same objects, cost, physical threshold and domino rows.
			for z in [-12.0,0.0,12.0]:
				place(2,1.5,z+3.0 if z<0.0 else z-3.0)
				for x in [3.0,4.5,6.0,7.5,9.0,10.5]:place(0,x,z)
				place(1,12.0,z)
			for z in [-6.0,6.0]:place(1,3.0,z)
		2:
			if summit_active():
				# Three separated real impact terraces. Same placement/editor
				# economy, larger summit-only budget, broad lateral choices.
				for section in 3:
					var x:float=12.+float(section)*zone_step()
					for z in [-72.,-48.,-24.,0.,24.,48.]:
						for dx in [0.,1.5,3.]:place(0,x+dx,z)
					for z in [-54.,-18.,18.,54.]:place(1,x+7.5,z)
					for z in [-45.,0.,45.]:place(2,x+10.5,z)
			else:
				# Three broad natural catchments, each has three staggered
				# physical demolition opportunities. Same 100-point budget.
				for section in 3:
					var x:float=15.0+float(section)*145.0
					var neg:float=[-69.0,-57.0,-63.0][section]
					var pos:float=[69.0,42.0,60.0][section]
					for z in [neg-1.5,neg+1.5,pos-1.5,pos+1.5]:
						place(0,x,z)
						place(0,x+1.5,z)
					place(2,x+4.5,neg)
					place(1,x+6.0,pos)
		3:
			for z in [-16.5,-13.5,-7.5,0.0,7.5,13.5,16.5]:
				for x in [1.5,3.0,4.5]:place(0,x,z)
			for z in [-7.5,0.0,7.5]:place(2,6.0,z)
			for z in [-7.5,0.0,7.5]:place(1,9.0,z)
		4:
			for i in 12:
				var z:float=-16.5+float(i)*3.0
				place(0,3.0+absf(z)*0.3,z,-0.3 if z>0 else 0.3)
				place(0,4.5+absf(z)*0.3,z)
			for z in [-7.5,0.0,7.5]:place(2,1.5,z)
			for z in [-3.0,3.0,9.0]:place(1,12.5,z)
	# Keep launch-proximate domino clusters, but relocate a subset of
	# original purchased targets into two physically reachable terraces.
	# Same objects/cost, no free points, no respawning.
	if map_id!=2:
		for i in layout.size():
			if i%4==2:layout[i].x+=27.0
			elif i%4==3:layout[i].x+=54.0
	_rebuild_targets()
	event("example_loaded",{"map":map_id,"objects":layout.size(),"budget":budget_used})

func _layout_path(index:int)->String:
	return ("user://tire-storm-layout-2-summit.json" if StormRegion.Summit.enabled() else "user://tire-storm-layout-2-kilometer.json") if index==2 else "user://tire-storm-layout-%d.json"%index

func _record_path(index:int,count:int)->String:
	var path:=("user://tire-storm-result-2-summit-%d.json"%count if StormRegion.Summit.enabled() else "user://tire-storm-result-2-kilometer-%d.json"%count) if index==2 else "user://tire-storm-result-%d-%d.json"%[index,count]
	var id:String=tire_selection.run_tire_id if tire_selection.run_started and phase!="PLANNING" else tire_selection.selected_id
	return path if id.is_empty() else path.get_basename()+"-tire-"+id+".json"

func _write_save(path:String,data:Dictionary)->bool:
	if DeveloperSandboxSession.enabled:return false
	var tmp:=path+".tmp"
	var file:=FileAccess.open(tmp,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(data,"",true,true))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok:return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))==OK

func _read_save(path:String)->Dictionary:
	if not FileAccess.file_exists(path):return {}
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func _refresh_best()->void:
	if _storm_recordless():local_best=0;return
	var record:=_read_save(_record_path(map_id,tire_count))
	local_best=maxi(0,int(record.get("best_score",0))) if record.get("version")==2 else 0

func save_layout()->bool:
	if _storm_recordless():return false
	if layout.is_empty():return false
	var ok:=_write_save(_layout_path(map_id),{"version":2,"map":map_id,"layout":layout,"count":tire_count,"pattern":pattern})
	event("layout_saved",{"map":map_id,"ok":ok,"objects":layout.size()})
	return ok

func load_layout()->bool:
	if phase!="PLANNING":return false
	var parsed:=_read_save(_layout_path(map_id))
	# Migrate the original factory-only v1 save on read; never overwrite it.
	if parsed.is_empty() and map_id==0:parsed=_read_save("user://tire-storm-layout.json")
	if parsed.is_empty() and map_id==2 and not summit_active():parsed=_read_save("user://tire-storm-layout-2.json")
	if int(parsed.get("version",0)) not in [1,2] or int(parsed.get("map",0))!=map_id or not parsed.get("layout") is Array:return false
	var incoming:Array=parsed.layout
	if incoming.size()>budget_limit()/2:return false
	var spent:=0
	var validated:Array[Dictionary]=[]
	for e in incoming:
		if not e is Dictionary:return false
		for key in ["kind","x","z","yaw"]:
			if not e.has(key) or not (e[key] is int or e[key] is float) or not is_finite(float(e[key])):return false
		var kind:=int(e.kind)
		if kind<0 or kind>=OPTIONS.size() or kind!=float(e.kind) or absf(e.z)>field_z()-0.8 or e.x<0.6 or e.x>field_x()-0.6:return false
		var p:=Vector2(e.x,e.z)
		for o in validated:
			if p.distance_to(Vector2(o.x,o.z))<GRID*0.77:return false
		spent+=int(OPTIONS[kind].cost)
		if spent>budget_limit():return false
		validated.append({"kind":kind,"x":float(e.x),"z":float(e.z),"yaw":fposmod(float(e.yaw),TAU)})
	layout=validated
	budget_used=spent
	if int(parsed.get("count",100)) in COUNTS:tire_count=int(parsed.count)
	pattern=clampi(int(parsed.get("pattern",0)),0,PATTERNS.size()-1)
	_rebuild_targets()
	_refresh_launch_grid()
	pattern_menu.select(pattern)
	_refresh_best()
	_update_hud()
	event("layout_loaded",{"map":map_id,"objects":layout.size(),"budget":budget_used})
	return true

func _save_result()->bool:
	if _storm_recordless():return false
	var path:=_record_path(map_id,tire_count)
	var previous:=_read_save(path)
	var old_best:=maxi(0,int(previous.get("best_score",0))) if previous.get("version")==2 else 0
	local_best=maxi(score_final,old_best)
	var best_layout:Variant=layout if score_final>=old_best else previous.get("best_layout",[])
	var best_result:Variant=result if score_final>=old_best else previous.get("best_result",{})
	var wins:Array=previous.get("achievements",[]) if previous.get("achievements",[]) is Array else []
	for achievement in achievements:
		if achievement not in wins:wins.append(achievement)
	var runs:=maxi(0,int(previous.get("runs",0)))+1
	var payload:Dictionary={"version":2,"map":map_id,"count":tire_count,"best_score":local_best,"runs":runs,"best_layout":best_layout,"best_result":best_result,"last_layout":layout,"last_result":result,"achievements":wins}
	if not tire_selection.run_tire_id.is_empty():payload["tire_id"]=tire_selection.run_tire_id
	return _write_save(path,payload)

func local_record()->Dictionary:
	if _storm_recordless():return {}
	var record:=_read_save(_record_path(map_id,tire_count))
	return record if record.get("version")==2 else {}

func begin(preview:=false) -> bool:
	if phase!="PLANNING" or layout.is_empty() or tire_count not in COUNTS or not tire_selection.valid(tire_selection.selected_id): return false
	_refresh_launch_grid()
	if (5 if preview else tire_count)>storm_capacity():return false
	tire_selection.reset_run()
	preview_mode=preview
	if not preview: attempts+=1
	for tire in active: _return_tire(tire)
	active.clear()
	_rebuild_targets()
	released=0
	peak_active=0
	recycled=0
	landed.clear()
	reached_field=0
	for section in section_reached:section.clear()
	furthest_x=launch_x()
	summit_speed_peaks=[0.0,0.0,0.0];summit_peak_clearance=0.;summit_longest_flight_s=0.
	summit_airborne.clear();summit_flight.clear();summit_tumbled.clear()
	first_hit_time=-1.0
	last_score_time=-1.0
	hits=0
	chains=0
	max_chain=0
	score_base=0
	score_final=0
	barrels_burst=0
	region_contacts.clear()
	drag_contacts.clear()
	burst_queue.clear()
	burst_ids.clear()
	last_record_saved=false
	style_points=0
	achievements.clear()
	result.clear()
	elapsed=0.0
	tick=0
	idle_time=0.0
	rest_witnesses.clear()
	supported_quiet_bodies=0
	old_cap_logged=false
	stopped_by_player=false
	stopped_at_motion=0
	non_tire_motion=0
	finish_reason="SETTLED"
	formation.stop()
	formation_subject=null
	storm_progress=launch_x()
	replay_progress=launch_x()
	storm_lateral=0.0
	tracked_front_x=launch_x()
	tracked_front_y=ground_height(launch_x(),0)+.5
	replay_lateral=0.0
	recent.clear()
	best_clip.clear()
	best_clip_score=0
	clip_tail=0
	contact_events.clear()
	pending_seen.clear()
	step_usec_total=0
	step_usec_max=0
	measured_ticks=0
	rng.seed=37419
	_ensure_pool(5 if preview else tire_count)
	phase="COUNTDOWN"
	countdown=1.0 if preview else 3.0
	event("plan_confirm",{"preview":preview,"objects":layout.size(),"budget":budget_used,"tires":5 if preview else tire_count,"pattern":PATTERNS[pattern],"map":map_id,"gravity":_profile().gravity,"barrel_contact_model":2,"rest_policy":"supported" if supported_rest_enabled else "legacy","tire_id":tire_selection.selected_id,"capacity":storm_capacity(),"recordless":_storm_recordless()})
	_update_hud()
	return true

func _launch_run() -> void:
	tire_selection.mark_launch()
	phase="PREVIEW" if preview_mode else "RELEASE"
	camera_mode=STORM_VIEWS[camera_view]
	grid_node.hide()
	for body in targets:
		body.freeze=false
		body.sleeping=true
	_remember_contact_state()
	last_wall_usec=Time.get_ticks_usec()
	event("release_start",{"preview":preview_mode,"tires":5 if preview_mode else tire_count,"pattern":PATTERNS[pattern]})
	_update_hud()

func _remember_contact_body(body:RigidBody3D)->void:
	contact_positions[body]=body.position
	contact_velocities[body]=body.linear_velocity

func _remember_contact_state()->void:
	if unburst_barrels<=0:return
	for body in active:_remember_contact_body(body)
	for body in targets:_remember_contact_body(body)
	for body in fragments:_remember_contact_body(body)

func _barrel_contact_measurement(other:RigidBody3D,body:RigidBody3D,post_speed:float)->Dictionary:
	# Positive closing component of actual relative velocity along the
	# pre-contact centre axis. It is an incoming approach estimate, not
	# an invented impulse, and is only evaluated on actual solver contacts.
	var axis:=Vector3.ZERO
	var relative:=Vector3.ZERO
	if contact_positions.has(body) and contact_positions.has(other):
		var separation:Vector3=contact_positions[body]-contact_positions[other]
		if separation.length_squared()>.000001:
			axis=separation.normalized()
			relative=contact_velocities[other]-contact_velocities[body]
	var approach:=maxf(0.0,relative.dot(axis))
	return {"post":post_speed,"approach":approach,"axis":LabTrace.vec(axis),"relative":LabTrace.vec(relative)}

func _contact(other:Node,body:RigidBody3D) -> void:
	if phase not in ["RELEASE","PREVIEW"] or not target_meta.has(body):return
	var m:Dictionary=target_meta[body]
	# One hit scores once; an intact already-scored barrel may still burst
	# if a later real collision meets the original physical speed threshold.
	if m.hit and (m.kind!=2 or burst_ids.has(body)):return
	if other is not RigidBody3D:return
	var is_tire:bool=other.name.begins_with("StormTire_") and other in active
	var is_obj:bool=target_meta.has(other) or fragment_sources.has(other)
	if not is_tire and not is_obj:return
	var speed:float=maxf(other.linear_velocity.length(),body.linear_velocity.length())
	var proof:Dictionary={}
	if m.kind==2:
		proof=_barrel_contact_measurement(other,body,speed)
		speed=maxf(speed,float(proof.approach))
	if speed<0.8:return
	contact_events.append([body,fragment_sources.get(other,other),is_tire,speed,proof])

func _queue_barrel_impact(body:RigidBody3D,source:RigidBody3D,direct:bool,speed:float,method:String,proof:Dictionary)->void:
	if speed<BARREL_BURST_SPEED or burst_ids.has(body) or not target_meta.has(body):return
	var m:Dictionary=target_meta[body]
	if m.kind!=2 or not m.hit:return
	if not direct and (not target_meta.has(source) or not target_meta[source].hit):return
	burst_ids[body]=true
	burst_queue.append(body)
	unburst_barrels=maxi(0,unburst_barrels-1)
	# Keep the measured incoming/post-solve data so CI can prove the fixed
	# threshold and the existing actual contact/burst causality.
	event("barrel_impact_verified",{"target":m.id,"source":-1 if direct else int(target_meta[source].id),"direct":direct,"method":method,"speed":speed,"threshold":BARREL_BURST_SPEED,"post_speed":float(proof.get("post",speed)),"approach_speed":float(proof.get("approach",0.0)),"pre_axis":proof.get("axis",[0.0,0.0,0.0]),"pre_relative_velocity":proof.get("relative",[0.0,0.0,0.0])})

func _score_contact(body:RigidBody3D,source:RigidBody3D,direct:bool,speed:float,method:="contact",proof:Dictionary={}) -> bool:
	if not target_meta.has(body) or target_meta[body].hit or not is_instance_valid(source): return false
	if not direct and (not target_meta.has(source) or not target_meta[source].hit):return false
	var depth:int=0 if direct else int(target_meta[source].depth)+1
	var mult:=1 if depth==0 else (2 if depth<=2 else (5 if depth<=5 else 10))
	var m:Dictionary=target_meta[body]
	m.hit=true
	m.depth=depth
	m.source=-1 if direct else int(target_meta[source].id)
	hits+=1
	if first_hit_time<0.0:first_hit_time=elapsed
	last_score_time=elapsed
	if depth>0: chains+=1
	max_chain=maxi(max_chain,depth)
	var points:int=int(OPTIONS[m.kind].points)*mult
	score_base+=points
	# Only actual first target contacts trigger foley, not every tire/tire pair.
	foley.impact(body.position,2 if m.kind==0 else (0 if m.kind==1 else 1),speed)
	event("target_hit",{"target":m.id,"kind":m.kind,"source":m.source,"direct":direct,"method":method,"depth":depth,"speed":speed,"multiplier":mult,"points":points,"subtotal":score_base,"position":LabTrace.vec(body.position)})
	# Material distinguishes a scored/fallen domino; rigid body continues
	# reacting to real collisions and cannot score twice.
	if m.kind==1 and speed>=4.0:
		_fracture_crate(body,speed)
	if m.kind==2:_queue_barrel_impact(body,source,direct,speed,method,proof)
	if not headless and m.kind==0:
		var visual:=body.get_child(1) as MeshInstance3D
		if visual!=null: visual.material_override=LabArena.material(Color("#677c87"),0.2,0.78)
	return true

func _fracture_crate(body:RigidBody3D,speed:float) -> void:
	# Two actual colliding halves replace the intact scored crate. Fragments
	# inherit the parent's causal ID so secondary contacts count as chains.
	var parent_velocity:=body.linear_velocity
	var parent_angular:=body.angular_velocity
	var base_transform:=body.transform
	body.freeze=true
	body.collision_layer=0
	body.collision_mask=0
	body.hide()
	for sign in [-1,1]:
		var f:=RigidBody3D.new()
		f.name="CrateFragment_%02d"%fragments.size()
		f.mass=body.mass*0.5
		f.gravity_scale=_profile().gravity
		f.collision_layer=OBJ_LAYER
		f.collision_mask=WORLD_LAYER|OBJ_LAYER|TIRE_LAYER
		var sz:=Vector3(0.45,0.92,0.92)
		var shape:=CollisionShape3D.new()
		var boxshape:=BoxShape3D.new()
		boxshape.size=sz
		shape.shape=boxshape
		f.add_child(shape)
		if not headless:
			var wood:=LabArena.material(Color("#8c6847"),0.02,0.8)
			f.add_child(LabArena.decoration(sz,Vector3.ZERO,wood))
			var band:=LabArena.material(Color("#674327"),0.0,0.8)
			for z in [-0.46,0.46]:
				f.add_child(LabArena.decoration(Vector3(0.45,0.12,0.025),Vector3(0,0.29,z),band))
		add_child(f)
		f.transform=base_transform
		f.position+=base_transform.basis.x*sign*0.24
		f.linear_velocity=parent_velocity+base_transform.basis.x*sign*minf(1.7,speed*0.10)
		f.angular_velocity=parent_angular
		fragments.append(f)
		fragment_sources[f]=body
	event("crate_fractured",{"target":target_meta[body].id,"fragments":2,"speed":speed})

func _burst_barrel(body:RigidBody3D)->void:
	# Stylized arcade energy pulse, not a physical explosive model. Nearby
	# rigid bodies receive bounded game impulses and causal chain credit.
	var hit_pos:=body.position
	var src_id:int=target_meta[body].id
	var parent_velocity:=body.linear_velocity
	body.freeze=true
	body.collision_layer=0
	body.collision_mask=0
	body.hide()
	barrels_burst+=1
	var affected:Array[Array]=[]
	for prop in targets:
		if prop==body or not prop.visible:continue
		var offset:=prop.position-hit_pos
		var distance:=offset.length()
		if distance>4.5:continue
		var push:=clampf(1.0-distance/4.5,0.0,1.0)*9.0
		if push<0.8:continue
		var direction:Vector3=(offset.normalized()+Vector3.UP*0.36).normalized() if distance>0.01 else Vector3.UP
		prop.sleeping=false
		prop.apply_central_impulse(direction*prop.mass*push)
		if not target_meta[prop].hit:affected.append([prop,push])
	var tire_pushes:=0
	for tire in active:
		var offset:=tire.position-hit_pos
		var distance:=offset.length()
		if distance<3.8:
			tire.sleeping=false
			tire.apply_central_impulse((offset.normalized()+Vector3.UP*0.4).normalized()*tire.mass*clampf(1.0-distance/3.8,0.0,1.0)*3.5)
			tire_pushes+=1
	for i in 3:
		var fragment:=RigidBody3D.new()
		fragment.name="BarrelFragment_%03d"%fragments.size()
		fragment.mass=body.mass/3.0
		fragment.gravity_scale=_profile().gravity
		fragment.collision_layer=OBJ_LAYER
		fragment.collision_mask=WORLD_LAYER|OBJ_LAYER|TIRE_LAYER
		var size:=Vector3(0.35,0.50,0.27)
		var shape:=CollisionShape3D.new()
		var boxshape:=BoxShape3D.new()
		boxshape.size=size
		shape.shape=boxshape
		fragment.add_child(shape)
		if not headless:
			fragment.add_child(LabArena.decoration(size,Vector3.ZERO,LabArena.material(Color("#755841"),0.65,0.54)))
		var angle:=float(i)*TAU/3.0
		var outward:=Vector3(cos(angle),0,sin(angle))
		fragment.position=hit_pos+outward*0.30+Vector3.UP*0.22
		add_child(fragment)
		fragment.linear_velocity=parent_velocity*0.5+(outward+Vector3.UP*0.6)*3.0
		fragment.angular_velocity=Vector3(1.8,2.4,-1.1)*(i+1)
		fragments.append(fragment)
		fragment_sources[fragment]=body
	event("barrel_burst",{"target":src_id,"fragments":3,"prop_impulses":affected.size(),"tire_impulses":tire_pushes,"position":LabTrace.vec(hit_pos)})
	# Credit only actual applied game impulses; another already-hit prop
	# never gets credited again. A burst can start another barrel's pulse.
	for row in affected:
		_score_contact(row[0],body,false,row[1],"burst")
	if not headless:_burst_visual(hit_pos)
	foley.impact(hit_pos,1,16.0)

func _burst_visual(p:Vector3)->void:
	var ring:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=0.8
	torus.outer_radius=1.0
	torus.rings=32
	torus.ring_segments=12
	ring.mesh=torus
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(1.0,0.46,0.12,0.8)
	mat.emission_enabled=true
	mat.emission=Color("#ffb13a")
	mat.emission_energy_multiplier=1.4
	ring.material_override=mat
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(ring)
	ring.global_position=p
	var tw:=ring.create_tween()
	tw.tween_property(ring,"scale",Vector3(4.5,0.18,4.5),0.50)
	tw.parallel().tween_property(mat,"albedo_color",Color(1.0,0.46,0.12,0.0),0.50)
	tw.tween_callback(ring.queue_free)


func _resolve_contact_row(row:Array)->bool:
	var scored:=_score_contact(row[0],row[1],row[2],row[3],"contact",row[4])
	if not scored and is_instance_valid(row[0]) and is_instance_valid(row[1]):
		_queue_barrel_impact(row[0],row[1],row[2],row[3],"contact",row[4])
	return scored

func _resolve_contacts() -> void:
	if contact_events.is_empty() and burst_queue.is_empty():return
	# Direct tire contacts first, then propagate eligible causal object links.
	for row in contact_events:
		if row[2]:_resolve_contact_row(row)
	for pass_no in 4:
		var progress:=false
		for row in contact_events:
			if not row[2] and _resolve_contact_row(row):progress=true
		if not progress:break
	contact_events.clear()
	# The queue is bounded by the layout (at most ten barrels in budget).
	while not burst_queue.is_empty():
		var barrel:RigidBody3D=burst_queue.pop_front()
		if is_instance_valid(barrel):_burst_barrel(barrel)

func _body_still_moving(body:RigidBody3D,delta:float)->bool:
	if not supported_rest_enabled:return not body.sleeping and (body.linear_velocity.length()>.25 or body.angular_velocity.length()>1.0)
	if body.sleeping:
		rest_witnesses.erase(body)
		return false
	var collider:=body.get_child(0) as CollisionShape3D
	if collider==null or collider.shape==null:return true
	var radius:=SupportedRest.rim_radius(collider.shape)
	if radius<=0. or not SupportedRest.slow_enough(body.linear_velocity,body.angular_velocity,radius):
		rest_witnesses.erase(body)
		return true
	var witness:StormSupportedRest=rest_witnesses.get(body)
	if witness==null:
		witness=SupportedRest.new()
		rest_witnesses[body]=witness
	if not witness.observe(body,collider,WORLD_LAYER|OBJ_LAYER|TIRE_LAYER,delta):return true
	supported_quiet_bodies+=1
	return false

func _physics_process(delta:float) -> void:
	if phase=="COUNTDOWN":
		countdown-=delta
		if countdown<=0:_launch_run()
		return
	if phase not in ["RELEASE","PREVIEW"]:return
	var begin_usec:=Time.get_ticks_usec()
	tick+=1
	elapsed+=delta
	var total:=5 if preview_mode else tire_count
	var desired:=total if preview_mode or pattern==1 else mini(total,1+int(elapsed*10.0))
	# V-formation uses a deliberate 48/s stagger, wave is 10/s,
	# dump activates all in one tick at nonoverlapping positions.
	if pattern==2 and not preview_mode:desired=mini(total,1+int(elapsed*48.0))
	if pattern==3 and not preview_mode:desired=mini(total,1+int(elapsed*22.0))
	while released<desired:_release_tire(released,total)
	_resolve_contacts()
	var moving:=0
	supported_quiet_bodies=0
	var is_summit:=summit_active()
	for i in range(active.size()-1,-1,-1):
		var tire:=active[i]
		var p:=tire.position
		if not p.is_finite() or not tire.linear_velocity.is_finite():
			event("invalid_body",{"tire":str(tire.name)})
			_return_tire(tire)
			active.remove_at(i)
			recycled+=1
			continue
		if is_instance_valid(region_node) and tick%6==0:
			var drag:=region_node.surface_drag(p)
			if not is_equal_approx(tire.linear_damp,drag):tire.linear_damp=drag
			if drag>float(_profile().drag)+0.01 and not drag_contacts.has(tire):
				drag_contacts[tire]=true
				event("region_drag",{"map":map_id,"tire":str(tire.name),"drag":drag,"position":LabTrace.vec(p)})
			if tire.contact_monitor and not region_contacts.has(tire):
				for collision in tire.get_colliding_bodies():
					if collision is StaticBody3D and collision in region_node.hazards:
						region_contacts[tire]=true
						event("region_hazard",{"map":map_id,"tire":str(tire.name),"position":LabTrace.vec(p)})
						break
		if is_summit:
			var section:=0 if p.x<-520. else (1 if p.x<0. else 2)
			summit_speed_peaks[section]=maxf(summit_speed_peaks[section],tire.linear_velocity.length())
			# 20 Hz conservative clearance sampling, limited to already
			# contact-monitored bodies. Not scripted motion or scoring.
			if tick%6==0 and tire.contact_monitor and p.x>=-520. and p.x<0.:
				var id:=int(str(tire.name).get_slice("_",1))
				var axis_y:=absf(tire.global_basis.z.normalized().y)
				var extent:float=tire_shapes[_variant(id)].radius*sqrt(maxf(0.,1.-axis_y*axis_y))+tire_shapes[_variant(id)].height*.5*axis_y
				var clearance:float=p.y-ground_height(p.x,p.z)-extent
				summit_peak_clearance=maxf(summit_peak_clearance,clearance)
				if axis_y>.65:summit_tumbled[id]=true
				if clearance>.80 and not region_node.terrain in tire.get_colliding_bodies():
					summit_airborne[id]=true
					summit_flight[id]=float(summit_flight.get(id,0.))+delta*6.
					summit_longest_flight_s=maxf(summit_longest_flight_s,summit_flight[id])
				else:summit_flight[id]=0.
		furthest_x=maxf(furthest_x,p.x)
		for section_index in 3:
			if p.x>=float(section_index)*zone_step() and not section_reached[section_index].has(tire):
				section_reached[section_index][tire]=true
				if section_reached[section_index].size()==1:
					event("storm_section_first_arrival",{"section":section_index+1,"seconds":elapsed,"tire":str(tire.name),"position":LabTrace.vec(p)})
		if p.x>=0 and not landed.has(tire):
			landed[tire]=true
			reached_field+=1
		if _out_of_region(p):
			_return_tire(tire)
			active.remove_at(i)
			recycled+=1
		elif _body_still_moving(tire,delta):moving+=1
	# End only after the actual released storm, including potential chain
	# debris, is physically quiet or has left the reachable arena.
	non_tire_motion=0
	for b in targets+fragments:
		if not b.visible or b.freeze:
			rest_witnesses.erase(b)
			continue
		if not b.position.is_finite() or not b.linear_velocity.is_finite():
			event("invalid_prop_body",{"body":str(b.name)})
			b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide()
			continue
		if _out_of_region(b.position):
			b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide()
			continue
		if _body_still_moving(b,delta):non_tire_motion+=1
	if released==total and moving==0 and non_tire_motion==0:idle_time+=delta
	else:idle_time=0.0
	stopped_at_motion=moving+non_tire_motion
	if elapsed>=95.0 and not old_cap_logged:
		old_cap_logged=true
		event("storm_continues_past_old_cap",{"seconds":elapsed,"moving_tires":moving,"moving_props":non_tire_motion,"hits":hits,"score":score_base})
	# Only actual advancing tires move the view. Never use impact positions
	# or jump backward when the front tire recycles.
	var leading:RigidBody3D
	for tire in active:
		if not is_instance_valid(leading) or tire.position.x>leading.position.x:leading=tire
	if is_instance_valid(leading):
		var cap:=StormRegion.bounds(map_id).end.x-2.0 if map_id==2 else field_x()-4.0
		storm_progress=maxf(storm_progress,minf(leading.position.x,cap))
		if map_id==2:
			var focus_ease:=1.0-exp(-delta*1.6)
			tracked_front_x=lerpf(tracked_front_x,leading.position.x,focus_ease)
			tracked_front_y=lerpf(tracked_front_y,leading.position.y,focus_ease)
			storm_lateral=lerpf(storm_lateral,leading.position.z,focus_ease)
	if not headless and replay_record and not preview_mode and tick%12==0:_record_clip()
	if tick%120==0:
		event("storm_sample",{"released":released,"active":active.size(),"moving":moving,"hits":hits,"chains":chains,"seconds":elapsed,"recycled":recycled,"reached_field":reached_field,"section_arrivals":[section_reached[0].size(),section_reached[1].size(),section_reached[2].size()],"score":score_base})
	_remember_contact_state()
	var cost:=Time.get_ticks_usec()-begin_usec
	step_usec_total+=cost
	step_usec_max=maxi(step_usec_max,cost)
	measured_ticks+=1
	# No elapsed-time cutoff. Counts and fragments are bounded by the
	# existing pool and placement budget. The player can explicitly stop.
	if released==total and idle_time>5.0:
		if supported_rest_enabled:
			event("storm_supported_rest",{"supported_quiet_bodies":supported_quiet_bodies,"global_quiet_s":idle_time,"pose_hold_s":SupportedRest.HOLD_SECONDS,"active_tires":active.size(),"active_witnesses":rest_witnesses.size()})
		finish_reason="OUT OF MAP" if active.is_empty() else "SETTLED"
		_finish()

func stop_storm()->void:
	if phase not in ["RELEASE","PREVIEW"]:return
	stopped_by_player=true
	finish_reason="PLAYER STOP"
	_finish()

func _finish() -> void:
	wall_run_usec=Time.get_ticks_usec()-last_wall_usec
	_resolve_contacts()
	for tire in active:tire.freeze=true
	for body in targets:body.freeze=true
	for f in fragments:f.freeze=true
	if preview_mode:
		preview_score=score_base
		event("preview_results",{"hits":hits,"points":score_base,"released":released,"objects":layout.size()})
		phase="PREVIEW_COMPLETE"
		reset_planning()
		return
	var coverage:=float(hits)/maxi(1,layout.size())
	var coverage_mult:=3.0 if coverage>=0.9 else (1.5 if coverage>=0.75 else 1.0)
	var efficiency:=1.0+0.5*(1.0-float(budget_used)/budget_limit())
	if max_chain>=10:achievements.append("DOMINO MASTER");style_points+=500
	if hits==layout.size():achievements.append("PERFECT STORM");style_points+=350
	if layout.size()==3 and hits==3:achievements.append("SURGICAL STRIKE");style_points+=300
	if layout.size()>=50 and elapsed>=30.0 and hits>0:achievements.append("CHAOS ARCHITECT");style_points+=500
	score_final=roundi(score_base*coverage_mult*efficiency)+style_points
	if tire_count==500 and score_final>=10000:achievements.append("TIRE TSUNAMI")
	if attempts==1 and score_final>=5000:achievements.append("ONE-TAKE WONDER")
	phase="RESULTS"
	result={"score":score_final,"base":score_base,"hits":hits,"objects":layout.size(),"coverage":coverage,"coverage_multiplier":coverage_mult,"efficiency":efficiency,"style":style_points,"chains":chains,"max_chain":max_chain,"released":released,"peak_active":peak_active,"recycled":recycled,"reached_field":reached_field,"budget":budget_used,"seconds":elapsed,"finish_reason":finish_reason,"motion_at_finish":stopped_at_motion,"continued_past_old_cap":old_cap_logged,"first_hit_s":first_hit_time,"last_hit_s":last_score_time,"furthest_x":furthest_x,"section_arrivals":[section_reached[0].size(),section_reached[1].size(),section_reached[2].size()],"map":map_id,"pattern":pattern,"gravity":_profile().gravity,"region_contacts":region_contacts.size(),"drag_contacts":drag_contacts.size(),"barrels_burst":barrels_burst,"fragments":fragments.size(),"achievements":achievements.duplicate(),"script_avg_usec":float(step_usec_total)/maxi(1,measured_ticks),"script_max_usec":step_usec_max,"wall_seconds":wall_run_usec/1e6}
	if summit_active():
		result["summit_run"]={"section_peak_speed_mps":summit_speed_peaks.duplicate(),"monitored_airborne_tires":summit_airborne.size(),"monitored_tumbled_tires":summit_tumbled.size(),"peak_clearance_m":summit_peak_clearance,"longest_sampled_flight_s":summit_longest_flight_s,"sample_hz":20,"launch_elevation_m":ground_height(launch_x(),0),"horizontal_course_m":field_x()-launch_x()}

	if not tire_selection.run_tire_id.is_empty() or _storm_recordless():
		result["tire_id"]=tire_selection.run_tire_id
		result["recordless"]=_storm_recordless()
	last_record_saved=false if stopped_by_player or _storm_recordless() else _save_result()
	result["best_score"]=local_best
	result["record_saved"]=last_record_saved
	event("storm_results",result)
	_update_hud()

func reset_planning() -> void:
	if phase=="RELEASE" or phase=="PREVIEW" or phase=="COUNTDOWN":
		event("run_cancelled",{"released":released,"phase":phase})
	for tire in active:_return_tire(tire)
	active.clear()
	phase="PLANNING"
	rest_witnesses.clear()
	tire_selection.reset_run()
	replaying=false
	grid_node.show()
	_rebuild_targets()
	_update_hud()

func _record_clip() -> void:
	var frame:Dictionary={"tires":{},"targets":[],"fragments":[],"front":storm_progress,"tracked_front":tracked_front_x,"lateral":storm_lateral}
	for tire in active:frame.tires[int(str(tire.name).get_slice("_",1))]=tire.transform
	for t in targets:frame.targets.append({"transform":t.transform,"visible":t.visible})
	for f in fragments:frame.fragments.append(f.transform)
	recent.append(frame)
	if recent.size()>25:recent.pop_front()
	if score_base>best_clip_score:
		best_clip_score=score_base
		best_clip=recent.duplicate()
		clip_tail=25
	elif clip_tail>0:
		best_clip.append(frame)
		clip_tail-=1

func play_highlight() -> void:
	if phase!="RESULTS" or best_clip.is_empty() or replaying:return
	replay_end={"tires":{},"targets":[],"fragments":[]}
	for i in pool.size():replay_end.tires[i]={"transform":pool[i].transform,"visible":pool[i].visible}
	for body in targets:replay_end.targets.append({"transform":body.transform,"visible":body.visible})
	for f in fragments:replay_end.fragments.append(f.transform)
	replay_time=0
	replay_progress=float(best_clip[0].get("tracked_front",storm_progress) if map_id==2 else best_clip[0].get("front",storm_progress))
	replay_lateral=float(best_clip[0].get("lateral",storm_lateral))
	replay_index=0
	replaying=true
	event("highlight_play",{"frames":best_clip.size()})

func _play_frame(frame:Dictionary) -> void:
	for i in pool.size():
		pool[i].visible=frame.tires.has(i)
		if frame.tires.has(i):pool[i].transform=frame.tires[i]
	for i in targets.size():
		targets[i].transform=frame.targets[i].transform
		targets[i].visible=frame.targets[i].visible
	for i in fragments.size():
		fragments[i].visible=i<frame.fragments.size()
		if fragments[i].visible:fragments[i].transform=frame.fragments[i]
	replay_progress=float(frame.get("tracked_front",storm_progress) if map_id==2 else frame.get("front",storm_progress))
	replay_lateral=float(frame.get("lateral",storm_lateral))

func _end_highlight() -> void:
	for i in pool.size():
		pool[i].transform=replay_end.tires[i].transform
		pool[i].visible=replay_end.tires[i].visible
	for i in targets.size():
		targets[i].transform=replay_end.targets[i].transform
		targets[i].visible=replay_end.targets[i].visible
	for i in fragments.size():
		fragments[i].transform=replay_end.fragments[i]
		fragments[i].show()
	replaying=false
	event("highlight_end")

func _build_camera() -> void:
	camera=Camera3D.new()
	camera.current=true
	camera.fov=65
	camera.near=0.15
	camera.far=2500
	add_child(camera)
	_snap_planning_camera()

func _snap_planning_camera()->void:
	# A map selection is a deliberate navigation change, not a live cut.
	# Settle immediately before accepting pointer input on the new terrain.
	if not is_instance_valid(camera):return
	camera_focus=Vector3(planning_center.x,ground_height(planning_center.x,planning_center.y),planning_center.y)
	camera.position=camera_focus+Vector3(cos(orbit_yaw)*83,78,sin(orbit_yaw)*90)*orbit_zoom*(4.8 if map_id==2 else 1.0)
	camera.position.y=maxf(camera.position.y,ground_height(camera.position.x,camera.position.z)+2.0)
	camera.look_at(camera_focus)

func cycle_camera() -> void:
	skate.reset();formation.stop()
	formation_subject=null
	camera_view=(camera_view+1)%STORM_VIEWS.size()
	if phase!="PLANNING":camera_mode=STORM_VIEWS[camera_view]
	event("camera_manual",{"view":camera_view,"name":STORM_VIEWS[camera_view],"phase":phase})
	_update_hud()

func _storm_camera_target() -> Vector3:
	var progress:=replay_progress if replaying else (tracked_front_x if map_id==2 else storm_progress)
	var z:=replay_lateral if replaying else storm_lateral
	var y:=ground_height(progress,z)+.5
	if summit_active() and not replaying:y=maxf(y,tracked_front_y)
	return Vector3(progress+4.0,y,z)

func _formation_target(storm_target:Vector3) -> RigidBody3D:
	var candidates:=pool if replaying else active
	if is_instance_valid(formation_subject) and formation_subject.visible and formation_subject in candidates:return formation_subject
	var closest:RigidBody3D
	var distance:=INF
	var focus:=storm_target if not formation.active else formation.last_subject
	for actor in candidates:
		if not actor.visible:continue
		var d:=actor.global_position.distance_squared_to(focus)
		if d<distance:
			distance=d
			closest=actor
	formation_subject=closest
	return closest

func _process(delta:float) -> void:
	camera_clock+=delta
	if replaying:
		# Explicit replay remains a replay, but it does not auto slow down
		# or select a different camera for each scored hit.
		replay_time+=delta
		replay_index=int(replay_time*10.0)
		if replay_index>=best_clip.size():_end_highlight()
		else:_play_frame(best_clip[replay_index])
	var desired:=Vector3.ZERO
	var focus:=Vector3.ZERO
	var up:=Vector3.UP
	var storm_target:=_storm_camera_target()
	var flying:=false
	if camera_view!=0 or phase in ["PLANNING","COUNTDOWN"] or replaying:
		skate.reset();camera.fov=65.0
	if phase in ["PLANNING","COUNTDOWN"]:
		focus=Vector3(planning_center.x,ground_height(planning_center.x,planning_center.y),planning_center.y)
		desired=focus+Vector3(cos(orbit_yaw)*83,78,sin(orbit_yaw)*90)*orbit_zoom*(4.8 if map_id==2 else 1.0)
		camera_mode="PLANNING ORBIT"
	else:
		# Live preview, full storm, results and explicit replay all retain
		# the chosen composition; only C changes the live camera mode.
		camera_mode=STORM_VIEWS[camera_view]
		match camera_view:
			0:
				var body:=_formation_target(storm_target)
				if is_instance_valid(body) and not replaying:
					var p:=body.global_position
					var v:=body.linear_velocity
					var id:=int(str(body.name).get_slice("_",1))
					var radius:float=tire_shapes[_variant(id)].radius
					camera.fov=SkateCameraRig.VERTICAL_FOV
					if not skate.active:skate.resume(camera)
					skate.step(camera,p,v,delta,null,ground_height,SkateCameraRig.comfort(camera),radius)
					camera_focus=skate.focal;flying=true
				else:
					focus=storm_target
					desired=focus+Vector3(-28,19,30)
			5:
				focus=storm_target
				desired=focus+Vector3(-28,19,30)
			1:
				var body:=_formation_target(storm_target)
				var p:=body.global_position if is_instance_valid(body) else storm_target
				var v:=body.linear_velocity if is_instance_valid(body) and not replaying else Vector3.ZERO
				var radius:=.4
				if is_instance_valid(body):
					var id:=int(str(body.name).get_slice("_",1))
					radius=tire_shapes[_variant(id)].radius
				formation.step(camera,p,v,radius,delta,ground_height,2.1)
				camera_focus=p
				flying=true
			2:
				focus=Vector3(field_x()*.34,ground_height(field_x()*.34,0),0)
				desired=focus+Vector3(-65,76,80)*(4.0 if map_id==2 else 1.0)
			3:
				focus=Vector3(field_x()*.32,ground_height(field_x()*.32,0),0)
				desired=focus+Vector3(-.2,125,0)*(4.0 if map_id==2 else 1.0)
				up=Vector3.FORWARD
			4:
				focus=Vector3(field_x()*.34,ground_height(field_x()*.34,0)+.5,0)
				desired=focus+Vector3(-12,29,100)*(4.0 if map_id==2 else 1.0)
	var ease:=1.0-exp(-maxf(delta,0.0)*2.8)
	if not flying:
		desired.y=maxf(desired.y,ground_height(desired.x,desired.z)+2.0)
		formation.stop()
		camera.position=camera.position.lerp(desired,ease)
		camera_focus=camera_focus.lerp(focus,ease)
	_update_ghost()
	# One rolling source represents the moving storm rather than 500
	# audio voices. Its position follows the real storm, not camera cuts.
	var moving:bool=phase in ["RELEASE","PREVIEW"] and not active.is_empty()
	var rolling_speed:=0.0
	if moving:
		for i in mini(active.size(),12):rolling_speed+=active[i].linear_velocity.length()
		rolling_speed/=mini(active.size(),12)
	foley.update_roll(rolling_speed,moving,3,"BASALT",storm_target,false,false)
	if not flying and camera.position.distance_to(camera_focus)>.1:
		var direction:Vector3=(camera_focus-camera.position).normalized()
		if absf(direction.dot(up))>.995:up=Vector3.FORWARD
		camera.look_at(camera_focus,up)
	_update_storm_lens(delta)
	if int(camera_clock*8.0)!=int((camera_clock-delta)*8.0):_update_hud()

func _update_storm_lens(dt:float)->void:
	if headless or not is_instance_valid(lens_fx):return
	var settings:=get_node_or_null("/root/PlayerSettings")
	var values:Dictionary=settings.values if is_instance_valid(settings) else {}
	var tier:=int(values.get("quality",2))
	if "--low-quality" in OS.get_cmdline_user_args():tier=0
	var intensity:=clampf(float(values.get("lens_strength",1.0)),0.0,1.0)
	var enabled:=storm_lens_enabled and not bool(values.get("reduce_motion",false))
	# Planning pointer remains geometrically exact. No per-impact camera
	# changes, no physics writes, and every live view retains its normal C.
	var profile:="LAUNCH_WIDE" if phase in ["PLANNING","COUNTDOWN"] else ("STORM_SKATE_CAM" if skate.active else "STORM_WIDE")
	lens_fx.refresh(dt,profile,enabled,intensity,camera,region_node,tier,WebProfile.compatibility())

func _pointer_site(screen:Vector2) -> Vector2:
	var p:=camera.project_ray_origin(screen)
	var dir:=camera.project_ray_normal(screen)
	var query:=PhysicsRayQueryParameters3D.create(p,p+dir*2500.0,WORLD_LAYER)
	var result:=get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():return Vector2.INF
	var hit:Vector3=result.position
	return Vector2(snappedf(hit.x,GRID),snappedf(hit.z,GRID))

func _remove_pointer(screen:Vector2)->bool:
	# Prefer the visible authored object, accounting for height and slope;
	# ground ray remains the fallback when selecting around its base.
	var p:=camera.project_ray_origin(screen)
	var dir:=camera.project_ray_normal(screen)
	var query:=PhysicsRayQueryParameters3D.create(p,p+dir*2500.0,WORLD_LAYER|OBJ_LAYER)
	var result:=get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty() and target_meta.has(result.collider):
		var entry:Dictionary=target_meta[result.collider].entry
		return remove_near(Vector2(entry.x,entry.z))
	var site:=_pointer_site(screen)
	return site.is_finite() and remove_near(site)

func _update_ghost() -> void:
	if headless or phase!="PLANNING":
		ghost.hide()
		return
	var pointer:=get_viewport().get_mouse_position()
	if _hud_covers(pointer):
		ghost.hide()
		return
	var site:=_pointer_site(pointer)
	if not site.is_finite() or site.x<0 or site.x>field_x() or absf(site.y)>field_z():
		ghost.hide()
		return
	var size:Vector3=OPTIONS[brush].size
	(ghost.mesh as BoxMesh).size=size
	ghost.basis=Basis.IDENTITY
	ghost.position=Vector3(site.x,ground_height(site.x,site.y)+size.y*0.5,site.y)
	ghost.rotation.y=brush_yaw
	if map_id==2:
		var x:=site.x;var z:=site.y
		var n:=Vector3((ground_height(x-1,z)-ground_height(x+1,z))*.5,1.0,(ground_height(x,z-1)-ground_height(x,z+1))*.5).normalized()
		var zaxis:=Vector3(sin(brush_yaw),0,cos(brush_yaw)).slide(n).normalized()
		ghost.basis=Basis(n.cross(zaxis).normalized(),n,zaxis)
		ghost.position=Vector3(x,ground_height(x,z),z)+n*(size.y*.5+.03)
	ghost_material.albedo_color=Color(0.25,0.85,0.8,0.40) if _valid_site(site,brush) else Color(0.9,0.2,0.15,0.48)
	ghost.show()

func _label(parent:Node,text:String,size:int,color:Color=Color.WHITE) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",size)
	if size>=30:label.add_theme_font_override("font",load("res://assets/fonts/BebasNeue-Regular.ttf"))
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func _button(parent:Node,text:String,call:Callable) -> Button:
	var btn:=Button.new()
	btn.text=text
	btn.add_theme_font_size_override("font_size",17)
	btn.custom_minimum_size=Vector2(100,38)
	parent.add_child(btn)
	btn.pressed.connect(call)
	return btn

func _menu(parent:Node,items:Array) -> OptionButton:
	var option:=OptionButton.new()
	for item in items:option.add_item(str(item))
	option.add_theme_font_size_override("font_size",17)
	option.custom_minimum_size=Vector2(140,38)
	parent.add_child(option)
	return option

func _hud_card(canvas:CanvasLayer,id:String)->PanelContainer:
	var card:=PanelContainer.new()
	card.name=id
	card.mouse_filter=Control.MOUSE_FILTER_STOP
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#152329d9")
	style.border_color=Color("#c89a5c")
	style.set_border_width_all(1)
	style.border_width_top=2
	style.set_corner_radius_all(7)
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=7
	style.content_margin_bottom=7
	if HUDMotionReview.active():
		style=HUDMotionReview.panel_style(HUDMotionReview.CYAN if id=="StormScoreCard" else HUDMotionReview.ACCENT,.72)
		if id!="StormControlDock":
			# The real Web Settings button begins at y=82. Let the
			# measured minimum corner-card height remain below that edge.
			style.content_margin_top=3;style.content_margin_bottom=3
		card.theme=HUDMotionReview.control_theme()
	card.add_theme_stylebox_override("panel",style)
	canvas.add_child(card)
	return card

func _fit_label(label:Label)->void:
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _build_hud() -> void:
	var canvas:=CanvasLayer.new()
	canvas.name="AvalancheHUD"
	add_child(canvas)
	# The old 157px full-width header covered the upper map and competed
	# with the universal Main Menu. Leave the top-center entirely open.
	title_card=_hud_card(canvas,"StormTitleCard")
	var title_col:=VBoxContainer.new()
	title_col.add_theme_constant_override("separation",0)
	title_card.add_child(title_col)
	title_label=_label(title_col,"AVALANCHE CHAOS",30,Color("#ffb85b"))
	_fit_label(title_label)
	status_label=_label(title_col,"PLAN YOUR STORM",17,Color("#a8e7e8"))
	_fit_label(status_label)
	score_card=_hud_card(canvas,"StormScoreCard")
	var score_col:=VBoxContainer.new()
	score_col.add_theme_constant_override("separation",0)
	score_card.add_child(score_col)
	var score_row:=HBoxContainer.new()
	score_col.add_child(score_row)
	_label(score_row,"SCORE",16,Color("#a8e7e8"))
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	score_row.add_child(spacer)
	score_label=_label(score_row,"000000",30)
	score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	count_label=_label(score_col,"",16,Color("#d8e6e5"))
	_fit_label(count_label)
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

	# Context dock: only planning shows tools. While running, collapse to
	# a small corner strip so the central map is not framed by giant bars.
	control_dock=_hud_card(canvas,"StormControlDock")
	controls=VBoxContainer.new()
	controls.add_theme_constant_override("separation",4)
	control_dock.add_child(controls)
	planning_group=VBoxContainer.new()
	planning_group.add_theme_constant_override("separation",5)
	controls.add_child(planning_group)
	planning_bar=HBoxContainer.new()
	planning_bar.add_theme_constant_override("separation",7)
	planning_group.add_child(planning_bar)
	map_menu=_menu(planning_bar,StormRegion.NAMES)
	map_menu.custom_minimum_size=Vector2(205,38)
	map_menu.tooltip_text="Select a storm region"
	map_menu.item_selected.connect(func(i):select_map(i))
	count_menu=_menu(planning_bar,["100 TIRES","300 TIRES","500 TIRES"])
	count_menu.tooltip_text="How many tires to release"
	count_menu.item_selected.connect(func(i):
		if COUNTS[i]<=storm_capacity():tire_count=COUNTS[i];_refresh_best();_update_hud())
	pattern_menu=_menu(planning_bar,PATTERNS)
	pattern_menu.tooltip_text="Choose the release pattern"
	pattern_menu.item_selected.connect(func(i):pattern=i)
	brush_menu=_menu(planning_bar,["DOMINO / $2","CRATE / $6","BURST BARREL / $10"])
	brush_menu.tooltip_text="Choose an obstacle, then place it on the map"
	brush_menu.item_selected.connect(func(i):brush=i)
	var budget_box:=VBoxContainer.new()
	budget_box.custom_minimum_size.x=150
	budget_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	budget_box.add_theme_constant_override("separation",2)
	planning_bar.add_child(budget_box)
	budget_label=_label(budget_box,"BUDGET $0 / $100",16,Color("#a8e7e8"))
	_fit_label(budget_label)
	budget_ui=ProgressBar.new()
	budget_ui.max_value=budget_limit()
	budget_ui.custom_minimum_size=Vector2(0,8)
	budget_ui.show_percentage=false
	budget_box.add_child(budget_ui)

	var tire_row:=HBoxContainer.new()
	tire_row.add_theme_constant_override("separation",7)
	planning_group.add_child(tire_row)
	tire_picker=tire_selection.build_picker(tire_row,select_storm_tire,_fitting_reason,"Mixed calibrated storm")
	tire_picker.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	tire_selection_label=_label(tire_row,"",16,Color("#a8e7e8"))
	tire_selection_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_fit_label(tire_selection_label)
	_refresh_launch_grid()
	planning_actions=HBoxContainer.new()
	planning_actions.add_theme_constant_override("separation",7)
	planning_group.add_child(planning_actions)
	_button(planning_actions,"CLEAR",clear_plan)
	_button(planning_actions,"EXAMPLE",load_example)
	layout_save_button=_button(planning_actions,"SAVE",func():save_layout())
	_button(planning_actions,"LOAD",func():load_layout())
	var planning_gap:=Control.new()
	planning_gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	planning_actions.add_child(planning_gap)
	_button(planning_actions,"PREVIEW 5",func():begin(true)).custom_minimum_size.x=128
	release_button=_button(planning_actions,"RELEASE  ▶",func():begin(false))
	release_button.custom_minimum_size.x=155
	var release_style:=StyleBoxFlat.new()
	release_style.bg_color=Color("#e8903e")
	release_style.set_corner_radius_all(5)
	release_button.add_theme_stylebox_override("normal",release_style)
	release_button.add_theme_color_override("font_color",Color("#152329"))

	action_bar=HBoxContainer.new()
	action_bar.add_theme_constant_override("separation",7)
	controls.add_child(action_bar)
	new_plan_button=_button(action_bar,"NEW PLAN",reset_planning)
	stop_button=_button(action_bar,"STOP RUN",stop_storm)
	camera_button=_button(action_bar,TouchCopyReview.label("CAMERA  [C]","CAMERA"),cycle_camera)
	camera_button.custom_minimum_size.x=132
	replay_button=_button(action_bar,"HIGHLIGHT",play_highlight)
	_button(action_bar,"CAMPAIGN",func():get_node("/root/ModeNavigation").select_mode(return_scene))
	help_label=_label(controls,"",16,Color("#a8e7e8"))
	_fit_label(help_label)
	results_label=_label(controls,"",16)
	_fit_label(results_label)
	hud_viewport=get_viewport()
	if is_instance_valid(hud_viewport):hud_viewport.size_changed.connect(_layout_hud)
	_update_hud()

func _layout_hud() -> void:
	if not is_inside_tree() or not is_instance_valid(hud_viewport) or not is_instance_valid(title_card):return
	var size:=hud_viewport.get_visible_rect().size
	if size.x<=0 or size.y<=0:return
	hud_layout_phase=phase
	hud_layout_size=size
	var pad:=14.0
	var left_w:=minf(405.0,size.x*.31)
	var right_w:=minf(302.0,size.x*.29)
	if HUDMotionReview.active():
		left_w=minf(360.0,size.x*.28)
		right_w=minf(270.0,size.x*.24)
	title_card.position=Vector2(pad,8)
	title_card.size=Vector2(left_w,65)
	score_card.position=Vector2(size.x-pad-right_w,8)
	score_card.size=Vector2(right_w,65)
	var planning:=phase=="PLANNING"
	var results:=phase=="RESULTS"
	var dock_width:=minf(size.x-pad*2.0,1180.0 if planning else (1120.0 if results else 510.0))
	var dock_height:=maxf(control_dock.get_combined_minimum_size().y, (128.0 if preview_score>0 else 109.0) if planning else (105.0 if results else 70.0))
	control_dock.size=Vector2(dock_width,dock_height)
	control_dock.position=Vector2((size.x-dock_width)*.5 if planning or results else size.x-dock_width-pad,size.y-dock_height-pad)

func _hud_covers(point:Vector2)->bool:
	for card in [title_card,score_card,control_dock]:
		if is_instance_valid(card) and card.visible and card.get_global_rect().has_point(point):return true
	var nav:=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(nav) and is_instance_valid(nav.main_menu_button) and nav.main_menu_button.visible and nav.main_menu_button.get_global_rect().has_point(point):return true
	var web:=get_node_or_null("/root/WebStatus")
	if is_instance_valid(web) and is_instance_valid(web.bar) and web.bar.visible and web.bar.get_global_rect().has_point(point):return true
	return false

func _update_hud() -> void:
	if status_label==null:return
	var planning:=phase=="PLANNING"
	var results:=phase=="RESULTS"
	budget_ui.max_value=budget_limit()
	budget_ui.value=budget_used
	budget_label.text="BUDGET $%d/$%d  ·  %d OBJECTS"%[budget_used,budget_limit(),layout.size()]
	planning_group.visible=planning
	planning_bar.visible=planning
	tire_selection.set_editable(planning)
	if is_instance_valid(tire_selection_label):
		var capacity_note:=" · %d CAPACITY"%storm_capacity() if not selected_storm_spec.is_empty() else ""
		if tire_count>storm_capacity():capacity_note+=" · CHOOSE A FITTING COUNT"
		tire_selection_label.text=tire_selection.description()+capacity_note
	if is_instance_valid(release_button):release_button.disabled=planning and tire_count>storm_capacity()
	if is_instance_valid(layout_save_button):
		layout_save_button.disabled=_storm_recordless()
		layout_save_button.tooltip_text="Recordless testing does not write layouts." if layout_save_button.disabled else "Save region layout."
	action_bar.visible=not planning
	stop_button.visible=phase in ["RELEASE","PREVIEW"]
	replay_button.visible=results
	replay_button.disabled=not results or best_clip.is_empty() or replaying
	score_label.text="%06d"%(score_final if results else score_base)
	results_label.text=""
	results_label.visible=false
	if planning:
		status_label.text="PLAN  /  "+_course_name()
		count_label.text="BEST %d  ·  %d TIRES"%[local_best,tire_count]
		help_label.text=TouchCopyReview.label("Click place  ·  Right remove  ·  1/2/3 sections  ·  WASD pan  ·  Q/E rotate  ·  ←/→ orbit  ·  Wheel zoom","TAP SITE  ·  TOUCH ACTIONS: PLACE / ERASE, ROTATE, VIEW")
		map_menu.tooltip_text="Summit storm · 434m release above three physical impact terraces" if summit_active() else _profile().description
		if preview_score>0:
			results_label.text="Preview: %d points. Adjust your plan, then release the full storm."%preview_score
			results_label.visible=true
	elif phase=="COUNTDOWN":
		status_label.text="RELEASE IN   %d  /  %s"%[ceili(countdown),_course_name()]
		count_label.text="%d TIRES READY"%(5 if preview_mode else tire_count)
		help_label.text=TouchCopyReview.label("Storm ready  ·  C camera  ·  F8 menu","STORM READY  ·  TOUCH ACTIONS: CAMERA  ·  MAIN MENU")
	elif results:
		status_label.text=finish_reason+"  /  "+_course_name()
		count_label.text="%d HITS  ·  %d CHAIN"%[hits,chains]
		help_label.text="%d%% COVERAGE  ·  ×%.2f COVERAGE  ·  ×%.2f EFFICIENCY  ·  +%d STYLE"%[roundi(result.coverage*100),result.coverage_multiplier,result.efficiency,result.style]
		results_label.text="BEST %d  ·  %d BURSTS  ·  %d HAZARD HITS  ·  %s"%[local_best,barrels_burst,region_contacts.size(),"  |  ".join(achievements)]
		results_label.visible=true
	else:
		status_label.text=("PREVIEW  /  " if preview_mode else "STORM  /  ")+_course_name()
		count_label.text="%d/%d TIRES  ·  %d HITS  ·  %d CHAIN"%[released,5 if preview_mode else tire_count,hits,chains]
		help_label.text="%.1fs  ·  %d ACTIVE  ·  ZONES %d/%d/%d  ·  %s"%[elapsed,active.size(),section_reached[0].size(),section_reached[1].size(),section_reached[2].size(),camera_mode]
		if summit_active():
			var leg:="ACCELERATION" if furthest_x<-520. else ("ROUGH DESCENT" if furthest_x<0. else "IMPACT FIELD")
			var speed_kmh:=roundi(float(summit_speed_peaks.max())*3.6)
			help_label.text="%.1fs  ·  %s  ·  %d KM/H PEAK  ·  %d ACTIVE  ·  %s"%[elapsed,leg,speed_kmh,active.size(),camera_mode]
	status_label.tooltip_text=status_label.text
	count_label.tooltip_text=count_label.text
	results_label.tooltip_text=results_label.text
	if HUDMotionReview.active():
		if hud_motion_phase!=phase:
			hud_motion_phase=phase
			hud_motion_tween=HUDMotionReview.phase_fade(self,control_dock,hud_motion_tween)
		elif HUDMotionReview.reduced(self) and hud_motion_tween:
			hud_motion_tween.kill();hud_motion_tween=null;control_dock.modulate.a=1.0
	if is_inside_tree() and is_instance_valid(hud_viewport) and (hud_layout_phase!=phase or hud_layout_size!=hud_viewport.get_visible_rect().size):
		_layout_hud()
		_layout_hud.call_deferred()

var touch_site_index:=-1
var touch_site_start:=Vector2.ZERO
var touch_site_dragged:=false
var touch_erase:=false

func _notification(what:int)->void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_PAUSED]:_cancel_touch_site(touch_site_index)

func _input(e:InputEvent)->void:
	if touch_site_index>=0 and e is InputEventScreenTouch and e.index==touch_site_index and not e.pressed:
		_cancel_touch_site.call_deferred(e.index)

func _cancel_touch_site(index:int)->void:
	if index>=0 and index==touch_site_index:
		touch_site_index=-1
		TouchFirstProfile.release_world(self,index)

func touch_review_cancel_world()->void:
	_cancel_touch_site(touch_site_index)

func touch_review_actions()->Dictionary:
	if phase!="PLANNING":return {"camera":"CHANGE CAMERA","retry":"RETURN TO PLANNING"}
	return {"erase":"PLACEMENT TOOL: "+("ERASE" if touch_erase else "PLACE"),"rotate_left":"ROTATE OBJECT LEFT","rotate_right":"ROTATE OBJECT RIGHT","orbit_left":"ORBIT LEFT","orbit_right":"ORBIT RIGHT","zoom_in":"ZOOM IN","zoom_out":"ZOOM OUT","pan_up":"PAN DOWN COURSE","pan_down":"PAN UP COURSE","pan_left":"PAN LEFT","pan_right":"PAN RIGHT","launch":"START AVALANCHE"}

func touch_review_action(action:String)->void:
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not touch_review_actions().has(action):return
	_cancel_touch_site(touch_site_index)
	match action:
		"camera":cycle_camera()
		"retry":reset_planning()
		"erase":touch_erase=not touch_erase
		"rotate_left":brush_yaw-=PI/12
		"rotate_right":brush_yaw+=PI/12
		"orbit_left":orbit_yaw-=0.20
		"orbit_right":orbit_yaw+=0.20
		"zoom_in":orbit_zoom=maxf(0.065 if map_id==2 else .26,orbit_zoom-(.035 if map_id==2 else .08))
		"zoom_out":orbit_zoom=minf(1.8,orbit_zoom+0.08)
		"pan_up":planning_center.x=clampf(planning_center.x+8,0,field_x())
		"pan_down":planning_center.x=clampf(planning_center.x-8,0,field_x())
		"pan_left":planning_center.y=clampf(planning_center.y-6,-field_z(),field_z())
		"pan_right":planning_center.y=clampf(planning_center.y+6,-field_z(),field_z())
		"launch":begin(false)

func _unhandled_input(e:InputEvent) -> void:
	if ExperimentalFeatures.runtime_requested(&"touch_first_controls") and phase=="PLANNING" and not TouchFirstProfile.world_blocked(self):
		if e is InputEventScreenTouch and not _hud_covers(e.position):
			if e.pressed and touch_site_index<0 and not e.canceled and TouchFirstProfile.claim_world(self,e.index):
				touch_site_index=e.index
				touch_site_start=e.position
				touch_site_dragged=false
				get_viewport().set_input_as_handled()
			elif not e.pressed and e.index==touch_site_index:
				_cancel_touch_site(e.index)
				if not e.canceled and not touch_site_dragged and e.position.distance_to(touch_site_start)<=12.0:
					if touch_erase:_remove_pointer(e.position)
					else:
						var site:=_pointer_site(e.position)
						if site.is_finite():place(brush,site.x,site.y,brush_yaw)
				get_viewport().set_input_as_handled()
		elif e is InputEventScreenDrag and e.index==touch_site_index:
			touch_site_dragged=touch_site_dragged or e.position.distance_to(touch_site_start)>12.0
			get_viewport().set_input_as_handled()

	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_F9:get_node("/root/ModeNavigation").select_mode(return_scene);return
		if e.keycode==KEY_M:foley.muted=not foley.muted;return
		if e.keycode==KEY_L:
			storm_lens_enabled=not storm_lens_enabled
			if is_instance_valid(lens_fx):
				lens_fx.allowed=storm_lens_enabled
				if not storm_lens_enabled:lens_fx.clear()
			get_viewport().set_input_as_handled()
			return
		if e.keycode==KEY_C and phase!="PLANNING":
			cycle_camera()
			get_viewport().set_input_as_handled()
			return
		if phase=="PLANNING":
			match e.keycode:
				KEY_Q:brush_yaw-=PI/12
				KEY_E:brush_yaw+=PI/12
				KEY_LEFT:orbit_yaw-=0.20
				KEY_RIGHT:orbit_yaw+=0.20
				KEY_1:planning_center=Vector2(20 if map_id==2 else 10,0);orbit_zoom=.23 if map_id==2 else .38
				KEY_2:planning_center=Vector2(zone_step()+20 if map_id==2 else 38,0);orbit_zoom=.23 if map_id==2 else .38
				KEY_3:planning_center=Vector2(zone_step()*2+20 if map_id==2 else 64,0);orbit_zoom=.23 if map_id==2 else .38
				KEY_W:planning_center.x=clampf(planning_center.x+8,0,field_x())
				KEY_S:planning_center.x=clampf(planning_center.x-8,0,field_x())
				KEY_A:planning_center.y=clampf(planning_center.y-6,-field_z(),field_z())
				KEY_D:planning_center.y=clampf(planning_center.y+6,-field_z(),field_z())
				KEY_SPACE:begin(false)
		elif e.keycode==KEY_ESCAPE:reset_planning()
	if e is InputEventMouseButton and e.pressed and phase=="PLANNING":
		if _hud_covers(e.position):return
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:orbit_zoom=maxf(0.065 if map_id==2 else .26,orbit_zoom-(.035 if map_id==2 else .08))
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:orbit_zoom=minf(1.8,orbit_zoom+0.08)
		elif e.button_index==MOUSE_BUTTON_RIGHT:_remove_pointer(e.position)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			var site:=_pointer_site(e.position)
			if site.is_finite():place(brush,site.x,site.y,brush_yaw)
