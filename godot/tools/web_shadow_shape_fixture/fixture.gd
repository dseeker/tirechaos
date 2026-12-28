extends Node3D
## Actual real WebGL projected-shadow microfixture, no game-world or protected content.
const Shadow=preload("res://scripts/web_stable_ground_shadows.gd")
var camera:Camera3D
var tire:RigidBody3D
var projector:WebStableGroundShadows
var report:Dictionary={}
var phase:=-1
var ticks:=0
var current_request:=-1
var spin_angles:=[0.0,22.5,45.0,67.5,90.0,135.0,180.0,0.0,45.0,0.0]
func material(color:Color)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color;return mat
func _ready()->void:
	var w:=WorldEnvironment.new();w.environment=Environment.new();w.environment.background_mode=Environment.BG_COLOR;w.environment.background_color=Color("#d9d9d9");add_child(w)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=3.0;camera.position=Vector3(0,4.8,2.7);add_child(camera);camera.look_at(Vector3.ZERO);camera.make_current()
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-52,75,0);sun.shadow_enabled=true;add_child(sun);Shadow.install(sun);projector=sun.get_node("WebStableGroundShadows")
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.25;floor_body.collision_layer=1
	var fc:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(20,.5,20);fc.shape=floor_shape;floor_body.add_child(fc)
	var ground:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=floor_shape.size;ground.mesh=box;ground.material_override=material(Color("#d9d9d9"));floor_body.add_child(ground);add_child(floor_body)
	tire=RigidBody3D.new();tire.name="ActualTire";tire.position=Vector3(0,.35,0);tire.freeze=true;tire.collision_layer=4;tire.collision_mask=1
	var collision:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=.35;cylinder.height=.225;collision.shape=cylinder;collision.rotation.x=PI*.5;tire.add_child(collision)
	# Visible real symmetric cylinder is deliberately cyan diagnostic material,
	# not an artistic tire. This permits independent exclusion from shadow pixels.
	var visual:=MeshInstance3D.new();var cylinder_mesh:=CylinderMesh.new();cylinder_mesh.top_radius=.35;cylinder_mesh.bottom_radius=.35;cylinder_mesh.height=.225;cylinder_mesh.radial_segments=128;cylinder_mesh.rings=1;visual.mesh=cylinder_mesh;visual.rotation.x=PI*.5;visual.material_override=material(Color("#12a8d1"));tire.add_child(visual);add_child(tire)
	if OS.has_feature("web"):JavaScriptBridge.eval("window.__shadowFixtureRequest=0; window.__shadowFixtureStatus={ready:false}",true)
func _physics_process(_dt:float)->void:
	if not OS.has_feature("web"):return
	var requested:=int(JavaScriptBridge.eval("window.__shadowFixtureRequest ?? 0",true))
	if requested<0 or requested>=spin_angles.size():return
	if requested!=current_request:
		current_request=requested;ticks=0
		tire.rotation.z=deg_to_rad(float(spin_angles[requested]))
		# indices 7/8 are a genuine translated camera pair,9 returns to
		# exactly original pose, same geometry and caster rotation.
		camera.position=Vector3(.32,4.8,2.9) if requested in [7,8] else Vector3(0,4.8,2.7)
		camera.look_at(Vector3.ZERO)
		JavaScriptBridge.eval("window.__shadowFixtureStatus={ready:false}",true)
	ticks+=1
	if ticks!=36:return
	var id:=tire.get_instance_id();var index:int=projector.active.get(id,-1)
	if index<0:return
	var slot:Dictionary=projector.slots[index];var b:=projector._body_aabb(tire);var mesh_bounds:AABB=slot.mesh.get_aabb()
	var state:Dictionary={"ready":true,"phase":current_request,"spin":spin_angles[current_request],"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info().string,"feature_web":OS.has_feature("web"),"active_bounds":projector.oriented_shape_bounds,"snapshot":projector.snapshot(),"body_extent":[b.size.x,b.size.y,b.size.z],"mesh_extent":[mesh_bounds.size.x,mesh_bounds.size.y,mesh_bounds.size.z],"body":[tire.global_position.x,tire.global_position.y,tire.global_position.z],"camera":[camera.global_position.x,camera.global_position.y,camera.global_position.z]}
	JavaScriptBridge.eval("window.__shadowFixtureStatus="+JSON.stringify(state),true)
