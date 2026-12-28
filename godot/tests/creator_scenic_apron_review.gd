extends SceneTree
## Actual scene, public Space and mouse input, real Jolt contacts and
## outside ray rejection. Compare the exact printed physical JSON across
## independent fresh off/on/conflicting-negative processes.
const Apron=preload("res://scripts/creator_scenic_apron.gd")
var game:ChaosCreator
var checks:=0
var failures:=0
var witness:=Dictionary()
var expected:=false

func _initialize()->void:call_deferred("_run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func rotation(q:Quaternion)->Array:return [q.x,q.y,q.z,q.w]
func ray_height(x:float,z:float)->Variant:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(x,90.0,z),Vector3(x,-15.0,z),1)
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else float(hit.position.y)
func physical_mesh()->Dictionary:
	var mi:MeshInstance3D=game.terrain.get_child(0)
	var col:StaticBody3D=game.terrain.get_child(1)
	var shape:CollisionShape3D=col.get_child(0)
	var resource:ConcavePolygonShape3D=shape.shape
	return {"render_faces":digest(var_to_bytes(mi.mesh.get_faces())),"collision_faces":digest(var_to_bytes(resource.get_faces())),"friction":col.physics_material_override.friction,"bounce":col.physics_material_override.bounce,"layer":col.collision_layer,"mask":col.collision_mask}
func actual_triangle_height(p:Vector2,points:PackedVector3Array,indices:PackedInt32Array)->float:
	# Independent interpolator reads the actual ArrayMesh vertices/indices;
	# a source height function alone would not prove roots touch the mesh.
	for i in range(0,indices.size(),3):
		var a:=points[indices[i]];var b:=points[indices[i+1]];var c:=points[indices[i+2]]
		if p.x<minf(a.x,minf(b.x,c.x)) or p.x>maxf(a.x,maxf(b.x,c.x)) or p.y<minf(a.z,minf(b.z,c.z)) or p.y>maxf(a.z,maxf(b.z,c.z)):continue
		var q:=Vector2(a.x,a.z);var ab:=Vector2(b.x,b.z)-q;var ac:=Vector2(c.x,c.z)-q;var det:=ab.cross(ac)
		if absf(det)<0.000001:continue
		var u:float=(p-q).cross(ac)/det;var v:float=ab.cross(p-q)/det
		if u>=-0.00001 and v>=-0.00001 and u+v<=1.00001:return a.y+(b.y-a.y)*u+(c.y-a.y)*v
	return NAN
func inspect_apron(label:String)->void:
	check(game.terrain.get_child_count()==2,label+" exact original two terrain children")
	witness[label+"_physical_mesh"]=physical_mesh()
	var hits:Array=[]
	for p in [Vector2(-12,0),Vector2(-8,0),Vector2(7.5,2),Vector2(50,-6),Vector2(60,0),Vector2(2,30),Vector2(-24,-30)]:hits.append(ray_height(p.x,p.y))
	check(hits[1]!=null and hits[2]!=null and hits[3]!=null,label+" actual ground rays hit inside")
	check(hits[4]==null and hits[5]==null and hits[6]==null,label+" real rays remain empty outside visible field")
	witness[label+"_rays"]=hits
	var context:=game.get_node_or_null(Apron.NODE_NAME)
	check(is_instance_valid(context)==expected,label+" actual optional sibling matches flag")
	if not expected:return
	check(context.get_parent()==game and context not in game.terrain.get_children(),label+" no physical terrain ownership takeover")
	check(context.find_children("*","CollisionObject3D",true,false).is_empty() and context.find_children("*","CollisionShape3D",true,false).is_empty() and context.find_children("*","Area3D",true,false).is_empty(),label+" no scenic collision shapes or triggers")
	var shoulder:MeshInstance3D=context.get_node("ParklandShoulder")
	var mat:ShaderMaterial=shoulder.material_override
	var original:Material=game.terrain.get_child(0).material_override
	check(mat==original and mat.shader.resource_path=="res://shaders/creator_scenic_field.gdshader" and mat.get_shader_parameter("scan_color").resource_path=="res://assets/terrain/leafy_grass_albedo.jpg" and mat.get_shader_parameter("scan_normal").resource_path=="res://assets/terrain/leafy_grass_normal.jpg" and mat.get_shader_parameter("scan_rough").resource_path=="res://assets/terrain/leafy_grass_roughness.jpg",label+" same actual licensed texture resources and one shared field/shoulder material")
	check(mat.get_shader_parameter("editor_guide")==true,label+" mown placement margin visible only in editing")
	check(shoulder.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and shoulder.gi_mode==GeometryInstance3D.GI_MODE_DISABLED,label+" no apron shadow/GI changes to playable ground")
	var data:=shoulder.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var apron_rect:=Rect2(game.X_MIN,game.Z_MIN,game.X_MAX-game.X_MIN,game.Z_MAX-game.Z_MIN)
	var inside:=0;var seam:=0;var max_seam_error:=0.0;var max_normal_error:=0.0;var max_uv_error:=0.0;var seam_color_error:=0.0
	for i in points.size():
		var p:=points[i];var q:=Vector2(p.x,p.z);var d:=q.distance_to(Apron.edge_point(q,apron_rect))
		if d<0.00005:
			if q.x>game.X_MIN+0.001 and q.x<game.X_MAX-0.001 and q.y>game.Z_MIN+0.001 and q.y<game.Z_MAX-0.001:inside+=1
			seam+=1
			max_seam_error=maxf(max_seam_error,absf(game.height_at(p.x,p.z)-p.y))
			var n:=Vector3(game.height_at(p.x-0.1,p.z)-game.height_at(p.x+0.1,p.z),0.2,game.height_at(p.x,p.z-0.1)-game.height_at(p.x,p.z+0.1)).normalized()
			max_normal_error=maxf(max_normal_error,n.distance_to(normals[i]))
			max_uv_error=maxf(max_uv_error,(q/3.2).distance_to(uv[i]))
			seam_color_error=maxf(seam_color_error,maxf(absf(colors[i].r-1.0),maxf(absf(colors[i].g-1.0),absf(colors[i].b-1.0))))
	var tris_inside:=0
	for i in range(0,indices.size(),3):
		var center:Vector3=(points[indices[i]]+points[indices[i+1]]+points[indices[i+2]])/3.0
		if center.x>game.X_MIN and center.x<game.X_MAX and center.z>game.Z_MIN and center.z<game.Z_MAX:tris_inside+=1
	check(inside==0 and tris_inside==0 and seam>=156,label+" hollow mesh ring with complete shared boundary, no interior faces")
	check(max_seam_error<0.00002 and max_normal_error<0.0002 and max_uv_error<0.00002 and seam_color_error<0.00002,label+" shared edge heights/normals/UVs/tint match the old field")
	check(shoulder.mesh.get_aabb().size.x>1300 and shoulder.mesh.get_aabb().size.z>1300 and indices.size()/3<10000,label+" bounded 1.3km context mesh with <10k triangles")
	var count:=0;var bad:=0;var max_seating_error:=0.0
	for tree in context.get_children():
		if not tree is MultiMeshInstance3D:continue
		var poses:Array=tree.get_meta("authored_poses",[])
		if tree.multimesh.mesh.get_surface_count()==0 or tree.multimesh.instance_count!=poses.size() or tree.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or tree.gi_mode!=GeometryInstance3D.GI_MODE_DISABLED:bad+=1
		for pose:Transform3D in poses:
			var p:=Vector2(pose.origin.x,pose.origin.z)
			var radius:float=maxf(tree.multimesh.mesh.get_aabb().size.x,tree.multimesh.mesh.get_aabb().size.z)*pose.basis.get_scale().x*0.75
			if p.distance_to(Apron.edge_point(p,apron_rect))<13.0 or p.distance_to(Apron.edge_point(p,apron_rect))-radius<4.0:bad+=1
			var exact_surface:=actual_triangle_height(p,points,indices)
			if not is_finite(exact_surface):bad+=1
			var tree_bottom:float=pose.origin.y+tree.multimesh.mesh.get_aabb().position.y*pose.basis.get_scale().y
			if is_finite(exact_surface):max_seating_error=maxf(max_seating_error,absf(tree_bottom-exact_surface+0.045))
		count+=poses.size()
	check(count==32 and bad==0,label+" 32 authored outside-only trees with actual source LOD2 meshes")
	check(max_seating_error<0.00005,label+" actual source tree roots seated on rendered triangle height")
	print("APRON_VISUAL ",JSON.stringify({"label":label,"vertices":points.size(),"triangles":indices.size()/3,"seam":seam,"height_error":max_seam_error,"normal_error":max_normal_error,"uv_error":max_uv_error,"trees":count,"max_root_seating_error":max_seating_error,"bounds":v3(shoulder.mesh.get_aabb().size)}))

func sample()->Dictionary:
	var props:Array=[]
	for prop:RigidBody3D in game.props.get_children():
		props.append({"position":v3(prop.position),"rotation":rotation(prop.quaternion),"linear":v3(prop.linear_velocity),"angular":v3(prop.angular_velocity)})
	return {"tick":game.tick,"position":v3(game.tire.position),"rotation":rotation(game.tire.quaternion),"linear":v3(game.tire.linear_velocity),"angular":v3(game.tire.angular_velocity),"hits":game.hits,"last_hits":game.last_hits,"props":props,"running":game.running}
func _run()->void:
	expected="--qa-expect-apron" in OS.get_cmdline_user_args()
	check(Apron.requested(PackedStringArray([]))==false and Apron.requested(PackedStringArray([Apron.FLAG])) and not Apron.requested(PackedStringArray([Apron.FLAG,Apron.NEGATIVE])) and Apron.requested(PackedStringArray([]),true,false) and not Apron.requested(PackedStringArray([]),true,true),"independent flag default off / positive / negative precedence incl Web inputs")
	game=load("res://scenes/chaos_creator.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	inspect_apron("initial")
	witness["initial_camera"]={"position":v3(game.camera.position),"rotation":rotation(game.camera.quaternion),"fov":game.camera.fov}
	# Actual validated editor layout decode invokes physical rebuild and must
	# rebuild its visual context to match new boundary heights as well.
	var code:=Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":15.0,"roughness":0.0,"objects":[]}))
	check(game.decode_layout(code),"actual legal layout import rebuilds terrain")
	await ticks(5)
	inspect_apron("imported")
	witness["imported_camera"]={"position":v3(game.camera.position),"rotation":rotation(game.camera.quaternion),"fov":game.camera.fov}
	check(game.add_object(0,4,0),"legal natural-line crate placement")
	check(not game.add_object(0,59,0),"visual context never widens editor placement bounds")
	# Actual camera projection and the game's own mouse path place a barrel.
	game.current_kind=1
	var world:=Vector3(10,game.height_at(10,4),4)
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.position=game.camera.unproject_position(world)
	game._unhandled_input(click)
	check(game.layout.size()==2,"real camera projection + public editor mouse ray adds one physical prop")
	await ticks(5)
	witness["layout"]=game.encode_layout()
	game.heading=0;game.power=12
	var space:=InputEventKey.new();space.keycode=KEY_SPACE;space.pressed=true;game._unhandled_input(space)
	check(game.running and is_instance_valid(game.tire),"public Space creates real runtime tire")
	if expected:check(game.scenic_apron.get_node("ParklandShoulder").material_override.get_shader_parameter("editor_guide")==false,"visual placement margin removed during physical run")
	witness["launch"]={"mass":game.tire.mass,"position":v3(game.tire.position),"linear":v3(game.tire.linear_velocity),"angular":v3(game.tire.angular_velocity),"heading":game.heading,"power":game.power}
	var rows:Array=[];var last_tick:=-1
	for i in 4800:
		await physics_frame
		if game.tick!=last_tick and game.tick%60==0 and game.tick>0:
			rows.append(sample());last_tick=game.tick
		if not game.running:break
	check(not game.running and game.last_hits>0 and game.hits==game.last_hits,"actual Jolt run reaches real prop contact and terminal")
	if expected:check(game.scenic_apron.get_node("ParklandShoulder").material_override.get_shader_parameter("editor_guide")==true,"visual placement margin restored at actual terminal")
	check(rows.size()>=4,"captures actual solver-tick sampled movement")
	witness["rows"]=rows;witness["terminal"]=sample();witness["terminal_layout"]=game.encode_layout()
	check(witness["layout"]==witness["terminal_layout"],"real launch never changes persisted layout")
	print("CREATOR_APRON_PHYSICAL ",JSON.stringify(witness, "", true, true))
	print("CREATOR APRON REVIEW %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
