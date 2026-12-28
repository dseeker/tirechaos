extends SceneTree
# Independently measure actual visible instanced primitive vertices, not
# Studio's reported bounds or a renderer estimate. No screenshot claim.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var bad:=0
var audit_old:=false
var detail:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=4)->void:
	for i in n:await process_frame
func verts(mesh:Mesh)->PackedVector3Array:
	var out:=PackedVector3Array()
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		if a.size()>Mesh.ARRAY_VERTEX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array:out.append_array(a[Mesh.ARRAY_VERTEX])
	return out
func exact_fitting_points(fitting:Node3D)->PackedVector3Array:
	var out:=PackedVector3Array()
	if not is_instance_valid(fitting):return out
	# All current five mechanical families use a real MultiMesh with
	# one instance per transformed primitive, not a MeshInstance.
	for node in fitting.find_children("*","MultiMeshInstance3D",true,false):
		var mm:MultiMesh=(node as MultiMeshInstance3D).multimesh
		var m:=verts(mm.mesh)
		var parent_transform:=fitting.transform*(node as Node3D).transform
		var limit:=mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
		var poses:Array=node.get_meta("preview_instance_transforms",[])
		assert(poses.size()==mm.instance_count and poses[0].origin.length()>0.0)
		# On actual native rendering compare authored transforms to real GPU
		# readback; on Dummy no buffer exists, so never use identity fallback.
		if not mm.buffer.is_empty():
			for i in limit:assert(poses[i].is_equal_approx(mm.get_instance_transform(i)))
		for i in limit:
			var t:Transform3D=parent_transform*poses[i]
			for v in m:out.append(t*v)
	return out
func exact_support(studio:SubViewportContainer,points:PackedVector3Array)->AABB:
	var b:AABB=studio.model.mesh.get_aabb()
	for v in points:b=b.expand(v)
	return b
func projection(studio:SubViewportContainer,support:AABB)->Rect2:
	var c:Camera3D=studio.camera;var result:=Rect2()
	for i in 8:
		var p:=c.unproject_position(studio.model.to_global(support.get_endpoint(i)))
		result=Rect2(p,Vector2.ZERO) if i==0 else result.expand(p)
	return result
func vertex_projection(studio:SubViewportContainer,points:PackedVector3Array)->Rect2:
	var vertices:=verts(studio.model.mesh);vertices.append_array(points)
	var result:=Rect2();var first:=true
	for yaw in [-PI/2.,0.,PI/2.]:
		studio.angle=yaw;studio._pose()
		for vertex in vertices:
			var p:Vector2=studio.camera.unproject_position(studio.model.to_global(vertex))
			result=Rect2(p,Vector2.ZERO) if first else result.expand(p);first=false
	return result
func run()->void:
	audit_old="--audit-original-support" in OS.get_cmdline_user_args()
	detail="--garage-detail-view-review" in OS.get_cmdline_user_args()
	var studio:=Studio.new();root.add_child(studio);studio.auto_orbit=false;await frames(5)
	var dims:Array[Vector2i]=[Vector2i(566,330)]
	if detail:dims=[Vector2i(461,330),Vector2i(566,330),Vector2i(484,330),Vector2i(481,150)]
	var protruding:=0
	for dim in dims:
		studio.custom_minimum_size.y=float(dim.y);studio.size=Vector2(dim);await frames(5)
		for id in Art.LOOK_IDS:
			studio.display_tire(id,0,0);await frames(1)
			check(studio.camera.position==Studio.HUMAN_EYE and studio.camera.fov==Studio.HUMAN_FOV and studio.model.scale==Vector3.ONE,"stock exact fixed eye and unscaled true size "+id)
			if detail:check(studio.set_detail_view(true),"explicit Detail View accepted "+id)
			for level in [1,2]:
				studio.display_tire(id,2 if level==2 else 1,level);await frames(1)
				var points:=exact_fitting_points(studio.fitting_visual)
				check(points.size()>0,"actual transformed visible fitting vertex array "+id+" "+str(level))
				var exact:=exact_support(studio,points)
				var base:AABB=studio.model.mesh.get_aabb()
				var protrusion:=base.position.y-exact.position.y
				var floor_penetration:float=Studio.FLOOR_Y-(studio.model.position.y+exact.position.y)
				if protrusion>.00001:protruding+=1
				if audit_old:check(absf(floor_penetration-protrusion)<.00001,"original omitted fitting support means exact penetration "+id)
				else:check(absf(floor_penetration)<.00001 and studio.local_support.is_equal_approx(exact),"actual fitted vertices seated on floor and true support matches "+id+" "+str(level))
				var union:=Rect2()
				for yaw in [-PI/2.,0.,PI/2.]:
					studio.angle=yaw;studio._pose();var p:=projection(studio,exact);union=p if yaw==-PI/2. else union.merge(p)
				var evaluated_vertices:=union.position.x<0. or union.position.y<0. or union.end.x>dim.x or union.end.y>dim.y
				var actual_projection:=vertex_projection(studio,points) if evaluated_vertices else union
				if detail:check(actual_projection.position.x>=0. and actual_projection.position.y>=0. and actual_projection.end.x<=dim.x and actual_projection.end.y<=dim.y,"actual full fitting envelope within optional Detail camera "+id+" "+str(level))
				check(studio.model.scale==Vector3.ONE and studio.camera.fov==Studio.HUMAN_FOV,"fitting preview preserves unscaled physical mesh and exact lens")
				print("ACTUAL_FITTING_SUPPORT ",JSON.stringify({"id":id,"level":level,"fitting":Runtime.Fittings.id_for_level(id,level),"viewport":[dim.x,dim.y],"vertices":points.size(),"protrusion_below_stock_m":protrusion,"actual_floor_penetration_m":floor_penetration,"base_min_y":base.position.y,"actual_min_y":exact.position.y,"reported_min_y":studio.local_support.position.y,"projection_bounds":[union.position.x,union.position.y,union.end.x,union.end.y],"evaluated_actual_vertices":evaluated_vertices,"actual_projection_bounds":[actual_projection.position.x,actual_projection.position.y,actual_projection.end.x,actual_projection.end.y],"fixed_eye":studio.camera.position==Studio.HUMAN_EYE,"lens":studio.camera.fov,"detail":detail}))
			if detail:studio.set_detail_view(false)
	check(protruding>0,"real authored fitting geometry protrudes below base rubber in actual variants")
	print("GARAGE FITTING ACTUAL SUPPORT QA %d assertions, %d failures"%[checks,bad]);quit(1 if bad>0 else 0)
