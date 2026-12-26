extends SceneTree
const Shadow=preload("res://scripts/web_stable_ground_shadows.gd")
var count:=0;var bad:=0
func check(ok:bool,msg:String)->void:
	count+=1;bad+=int(not ok);print("PASS " if ok else "FAIL ",msg)
func frames(n:int)->void:
	for i in n:await physics_frame;await process_frame
func body(root_node:Node3D,p:Vector3,name_text:String,layer:int=2)->RigidBody3D:
	var b:=RigidBody3D.new();b.name=name_text;b.position=p;b.freeze=true;b.collision_layer=layer;b.collision_mask=1
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.8,1.0,1.0);c.shape=sh;b.add_child(c);root_node.add_child(b);return b
func _initialize()->void:call_deferred("run")
func run()->void:
	var stage:=Node3D.new();root.add_child(stage)
	var camera:=Camera3D.new();camera.position=Vector3(0,5,8);stage.add_child(camera);camera.look_at(Vector3.ZERO);camera.make_current()
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-52,25,0);sun.shadow_enabled=true;stage.add_child(sun)
	Shadow.install(sun)
	if not Shadow.enabled():
		check(sun.shadow_enabled and sun.get_node_or_null("WebStableGroundShadows")==null,"default desktop or explicit legacy map override untouched");stage.queue_free();await process_frame;print("WEB SHADOW QA ",count-bad,"/",count);quit(bad);return
	var system:=sun.get_node("WebStableGroundShadows") as WebStableGroundShadows
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.25;floor_body.rotation_degrees.z=7;floor_body.collision_layer=1
	var fc:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(28,.5,28);fc.shape=floor_shape;floor_body.add_child(fc);stage.add_child(floor_body)
	var tire:=body(stage,Vector3(0,.62,0),"ActualTire",4)
	for i in 28:body(stage,Vector3(float(i%7)-3.0,.62,float(i/7)*1.25-2.0),"Prop_%d"%i)
	await frames(40)
	var first:=system.snapshot();print("WEB SHADOW SOURCE ",JSON.stringify(first))
	check(not sun.shadow_enabled and first.backend=="world_ground_projected_mesh","actual directional shadow map disabled and projected backend in use")
	check(first.visible>0 and first.active<=Shadow.CAPACITY and first.peak_queries_per_tick<=Shadow.MAX_QUERIES_PER_TICK,"bounded actual receiver queries and visible shadows")
	check(system.active.has(tire.get_instance_id()),"player tire prioritized over 28 props")
	var index:int=system.active.get(tire.get_instance_id(),-1)
	if index<0:stage.queue_free();await process_frame;quit(1);return
	var slot:Dictionary=system.slots[index];var a:Vector3=slot.visual.global_position
	check(slot.mesh.get_surface_count()==1 and absf(a.y)<.8,"actual collision-ground projection at sloping receiver")
	var shape_before:Shape3D=tire.get_child(0).shape;var layer_before:=tire.collision_layer;var mass_before:=tire.mass
	tire.position.x=2.2;tire.position.y=.95;await frames(20)
	var b:Vector3=slot.visual.global_position
	check(b.x>a.x+1.5 and slot.visual.visible,"shadow follows moved real body in world space")
	var fixed:=b;camera.position+=Vector3(.45,0,.2);await frames(20)
	check(slot.visual.global_position.is_equal_approx(fixed),"camera movement does not shift projected footprint")
	check(shape_before==tire.get_child(0).shape and tire.collision_layer==layer_before and tire.mass==mass_before,"collision shape, mass and layer unchanged")
	sun.shadow_enabled=true;await frames(3);check(not sun.shadow_enabled,"late biome shadow-map re-enable suppressed")
	tire.position.y=20.0;await frames(20);check(not slot.visual.visible,"high airborne tire projection fades away")
	tire.position=Vector3(20,.6,0);camera.position=Vector3(20,5,8);await frames(25);check(not slot.visual.visible,"no shadow floats beyond physical receiver")
	check(system.peak_active<=Shadow.CAPACITY,"global projection capacity invariant")
	print("WEB SHADOW FINAL ",JSON.stringify(system.snapshot()));stage.queue_free();await process_frame;print("WEB SHADOW QA ",count-bad,"/",count);quit(bad)
