extends SceneTree
## Verify actual normal game scene, actual material binding, and absence of
## new decorative collision. No screenshots or GPU claims in headless QA.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var lab=load("res://scenes/tire_lab.tscn").instantiate()
	root.add_child(lab)
	for i in 12:await physics_frame
	var yard:IndustrialCourse=lab.arena
	check(is_instance_valid(yard) and lab.full_course and yard.targets.size()==89,"ordinary tutorial uses actual expanded yard and 89 physical targets")
	var grounded:=yard.road.get_child(1) as MeshInstance3D
	var collider:=yard.road.get_child(0) as CollisionShape3D
	check(grounded.material_override==yard.ground_shader and collider.shape is ConcavePolygonShape3D,"same actual ground visual and triangle collider")
	var faces:PackedVector3Array=grounded.mesh.get_faces()
	var physical:PackedVector3Array=collider.shape.get_faces()
	check(faces==physical and faces.size()==int((IndustrialCourse.MAX_X-IndustrialCourse.MIN_X)/IndustrialCourse.GRID)*int(2*IndustrialCourse.HALF_WIDTH/IndustrialCourse.GRID)*6,"render-only tangents preserve exact original ground triangles")
	var arrays:=grounded.mesh.surface_get_arrays(0)
	check(arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array and arrays[Mesh.ARRAY_TANGENT].size()>0,"ground normal maps have real tangent basis")
	var shader:=yard.ground_shader
	var cp:Texture2D=shader.get_shader_parameter("concrete_color")
	var cn:Texture2D=shader.get_shader_parameter("concrete_normal")
	var ca:Texture2D=shader.get_shader_parameter("concrete_arm")
	check(cp!=null and cn!=null and ca!=null and cp.get_width()==2048 and is_equal_approx(float(shader.get_shader_parameter("concrete_scale_m")),4.5),"actual 2K photographic concrete/normal/ARM bound at measured 4.5m scale")
	var mipmaps:=true
	for id in ["concrete","painted_steel","oxidized_iron"]:
		for k in ["albedo","normal","arm"]:
			var tex:Texture2D=load("res://assets/industrial/%s_%s.jpg"%[id,k])
			mipmaps=mipmaps and tex.get_image().has_mipmaps()
	check(mipmaps,"all nine photographic PBR texture maps actually have mipmaps")
	check(yard.yellow.albedo_texture!=null and yard.yellow.normal_enabled and yard.yellow.ao_enabled and yard.yellow.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and yard.yellow.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE and yard.yellow.ao_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED,"actual yellow painted metal uses correct linear ARM channels")
	check(yard.yellow.uv1_world_triplanar and absf(yard.yellow.uv1_scale.x-1.0/1.35)<.0001 and yard.steel.uv1_world_triplanar and absf(yard.steel.uv1_scale.x-1.0/1.4955)<.0001,"physical steel scan scales and world triplanar mapping")
	var bolts:=yard.get_node("AuthoredHexFasteners") as MultiMeshInstance3D
	check(bolts.multimesh.instance_count==yard.art.bolt_count and yard.art.bolt_count>=120 and bolts.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"bounded one-MultiMesh authored hex fastener geometry")
	var backdrops:=get_nodes_in_group("industrial_exterior_render_only")
	var only_visual:=true
	for m in backdrops:only_visual=only_visual and m is MeshInstance3D and m.get_children().all(func(n):return not n is CollisionObject3D)
	check(backdrops.size()>=50 and only_visual,"industrial exterior shoulder and varied skyline are render-only beyond physical boundary")
	var edge_q:=PhysicsRayQueryParameters3D.create(Vector3(15,100,45),Vector3(15,-40,45),1)
	check(yard.get_world_3d().direct_space_state.intersect_ray(edge_q).is_empty() and yard.outside(Vector3(15,70,45)),"outside scenery has no invisible collision; legal map failure unchanged")
	check(yard.key_light.light_intensity_lux==65000 and yard.environment.sky.sky_material is ShaderMaterial and yard.environment.fog_density<=.0011,"matched measured HDR sky and native photometric direction")
	print("INDUSTRIAL ART static_bodies=",yard.find_children("*","StaticBody3D",true,false).size()," fasteners=",yard.art.bolt_count," exterior_meshes=",backdrops.size()," road_faces=",faces.size()/3," art_qa=",checks-bad,"/",checks)
	lab.queue_free();await process_frame;quit(0 if bad==0 else 1)
