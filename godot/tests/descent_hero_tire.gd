extends SceneTree
# Hero carcass tests inspect actual dense geometry, physical descent contacts,
# material-local transfer and replay state, not synthetic UI/texture values.
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func run() -> void:
	for k in TireSpec.SPECS.size():
		var spec:Dictionary=TireSpec.SPECS[k]
		var tire:=TireMesh.build_hero_carcass(spec.radius,spec.width,spec.tread)
		var data:=tire.surface_get_arrays(0)
		var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var norms:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
		var edges:Dictionary={}
		var finite:=true
		var inward:=true
		var min_bore:=1e6
		var deepest:=0.0
		var min_area:=1e6
		var normals_good:=true
		var r:float=spec.radius
		var w:float=spec.width
		var d:=TireContactDeformer.new()
		d.configure(spec,k)
		var pose:Dictionary={"a":Vector4(0,-1,0,0.34),"b":Vector4(0,0,1,0),"point_a":Vector3(0,-r,w*0.15),"point_b":Vector3.ZERO}
		var warped:=PackedVector3Array()
		warped.resize(verts.size())
		for i in verts.size():
			var v:=verts[i]
			var radial:=Vector2(v.x,v.y).length()
			var q:=d.deform_vertex(v,pose)
			warped[i]=q
			finite=finite and v.is_finite() and q.is_finite() and norms[i].is_finite()
			normals_good=normals_good and absf(norms[i].length()-1.0)<0.002
			min_bore=minf(min_bore,Vector2(q.x,q.y).length())
			if colors[i].b>0.9 and absf(v.z)<w*0.06: inward=inward and norms[i].dot(Vector3(v.x,v.y,0))<0.0
			if colors[i].r>0.99 and absf(v.z)<w*0.015: deepest=maxf(deepest,r-radial)
		for j in range(0,ids.size(),3):
			var a:=ids[j]
			var b:=ids[j+1]
			var c:=ids[j+2]
			min_area=minf(min_area,(warped[b]-warped[a]).cross(warped[c]-warped[a]).length())
			for pair in [Vector2i(mini(a,b),maxi(a,b)),Vector2i(mini(b,c),maxi(b,c)),Vector2i(mini(c,a),maxi(c,a))]:
				edges[pair]=edges.get(pair,0)+1
		check(verts.size()>40000 and edges.values().all(func(n):return n==2),"high density indexed watertight hero "+spec.name)
		check(finite and min_bore>r*0.49 and min_area>1e-12 and inward and normals_good,"bounded deformation, visible hollow bore and finite true normals "+spec.name)
		check((deepest<0.0001 if spec.tread<=0.01 else deepest>r*0.005 and deepest<r*0.05),"real molded groove depth / slick crown "+spec.name)
		print("HERO ",spec.name," vertices ",verts.size()," triangles ",ids.size()/3," crown relief mm ",deepest*1000)
	var game:Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	check(game.rubber.get_shader_parameter("tire_scan_enabled")==true and game.tire_finish.texture!=null,"real campaign enables scanned PBR and transfer texture")
	check(game.tire_visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()>40000,"actual campaign player uses dense hero geometry")
	check(game.tire_finish.contacts_applied==0 and game.tire_finish.peak_soil==0.0,"new tire has no transferred soil")
	game.power_slider.value=8.0
	game.launch()
	await ticks(300)
	check(game.tire_finish.contacts_applied>0 and game.tire_finish.peak_soil>0.0,"actual rolling Irish terrain picks up soil")
	var surface:PackedByteArray=game.tire_finish.snapshot()
	var soil_bytes:=0
	for i in TireFinish.SECTORS: soil_bytes+=int(surface[i*4])
	check(surface.size()==TireFinish.SECTORS*4 and soil_bytes>0,"bounded material-local sector texture")
	var past_count:int=game.tire_finish.contacts_applied
	await ticks(5)
	var p:Vector3=game.tire.position
	p.y=game.world.height(p.x,p.z)+7
	game.tire.position=p
	game.tire.linear_velocity=Vector3(2,0,0)
	# Allow the physics contact list to clear before comparing.
	await ticks(4)
	past_count=game.tire_finish.contacts_applied
	var peak:float=game.tire_finish.peak_soil
	await ticks(20)
	check(game.tire_finish.contacts_applied==past_count and game.tire_finish.peak_soil==peak,"airborne tire cannot pick up new ground mud")
	check(game.tire_finish.peak_soil>0.0,"soil stays on rubber through free flight")
	check(game.replay_samples.size()>5 and game.replay_samples.back().has("surface_transfer"),"replay captures angular transfer texture")
	game._apply_frame(game.replay_samples.back())
	print("MATERIAL QA contacts=",game.tire_finish.contacts_applied," peak_soil=",game.tire_finish.peak_soil)
	print("HERO TIRE QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
