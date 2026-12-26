extends SceneTree
# Both actual projection systems share precisely the same Jolt receiver,
# camera, light angle and caster bodies. Compare every selected footprint
# and actual ray count across stationary, moved, camera and airborne phases.
const SHADOW=preload("res://scripts/web_stable_ground_shadows.gd")
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:int)->void:
	for i in n:await physics_frame;await process_frame
func prop(stage:Node3D,p:Vector3,id:String,layer:int)->RigidBody3D:
	var b:=RigidBody3D.new();b.name=id;b.position=p;b.freeze=true;b.collision_layer=layer;b.collision_mask=1
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.8,1.,1.);c.shape=sh;b.add_child(c);stage.add_child(b);return b
func system(stage:Node3D,id:String,reuse:bool)->WebStableGroundShadows:
	var sun:=DirectionalLight3D.new();sun.name=id;sun.rotation_degrees=Vector3(-52,25,0);stage.add_child(sun)
	SHADOW.install(sun)
	var s:WebStableGroundShadows=sun.get_node("WebStableGroundShadows")
	s.reuse_resources=reuse
	if reuse and s.reusable_ray==null:s.reusable_ray=PhysicsRayQueryParameters3D.new();s.ray_parameter_allocations=1
	if not reuse:s.ray_parameter_allocations=0
	return s
func compare(a:WebStableGroundShadows,b:WebStableGroundShadows,label:String)->void:
	var same:=a.active.keys()==b.active.keys()
	for id in a.active:
		if not b.active.has(id):same=false;continue
		var x:Dictionary=a.slots[a.active[id]];var y:Dictionary=b.slots[b.active[id]]
		same=same and x.visual.visible==y.visual.visible
		if x.visual.visible:
			same=same and x.visual.global_position==y.visual.global_position and x.relative==y.relative and x.strength==y.strength
			same=same and x.mesh.get_surface_count()==y.mesh.get_surface_count()
	check(same,"exact visible footprint geometry and strength: "+label)
	check(a.total_ray_queries==b.total_ray_queries and a.total_projected==b.total_projected and a.peak_queries==b.peak_queries and a.peak_queries<=60,"all original receiver rays and budget retained: "+label)
	print("SHADOW RESOURCE COMPARE ",label," baseline=",JSON.stringify(a.snapshot())," candidate=",JSON.stringify(b.snapshot()))
func run()->void:
	var stage:=Node3D.new();root.add_child(stage)
	var camera:=Camera3D.new();camera.position=Vector3(0,5,8);stage.add_child(camera);camera.look_at(Vector3.ZERO);camera.make_current()
	var baseline:=system(stage,"BaselineSun",false)
	var candidate:=system(stage,"CandidateSun",true)
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.25;floor_body.rotation_degrees.z=7;floor_body.collision_layer=1
	var fc:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(28,.5,28);fc.shape=floor_shape;floor_body.add_child(fc);stage.add_child(floor_body)
	var tire:=prop(stage,Vector3(0,.62,0),"ActualTire",4)
	for i in 28:prop(stage,Vector3(float(i%7)-3.,.62,float(i/7)*1.25-2.),"Prop_%d"%i,2)
	await frames(40);compare(baseline,candidate,"stationary")
	check(baseline.ray_parameter_allocations==baseline.total_ray_queries and candidate.ray_parameter_allocations==1,"one reusable synchronous query instead of one allocation per receiver ray")
	check(candidate.mesh_reuses>0 and candidate.mesh_uploads<candidate.mesh_reuses and baseline.mesh_reuses==0 and baseline.mesh_uploads==candidate.mesh_uploads+candidate.mesh_reuses,"unchanged receiver footprints avoid redundant mesh uploads")
	var old:Array=candidate.snapshot().hero_shadow_center
	tire.position.x=2.2;tire.position.y=.95;await frames(20);compare(baseline,candidate,"moving body")
	check(candidate.snapshot().hero_shadow_center!=old,"real moved tire projection updated")
	camera.position+=Vector3(.45,0,.2);await frames(20);compare(baseline,candidate,"moving camera")
	tire.position.y=20.;await frames(20);compare(baseline,candidate,"airborne")
	check(not candidate.snapshot().hero_visible,"airborne fade preserved")
	tire.position=Vector3(20,.6,0);camera.position=Vector3(20,5,8);await frames(25);compare(baseline,candidate,"outside receiver")
	check(not candidate.snapshot().hero_visible,"no false floating shadow outside receiver")
	quit(bad)
