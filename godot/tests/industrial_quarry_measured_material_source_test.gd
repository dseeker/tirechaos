extends SceneTree
const M=preload("res://scripts/industrial_quarry_measured_material_preview.gd")
const Source=preload("res://scripts/industrial_quarry_source_preview.gd")
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _initialize()->void:
	var base:=ShaderMaterial.new();base.shader=load(M.BASE);assert(base.shader!=null)
	for name in M.BASE_PARAMETERS:
		if name=="reference_weathering":base.set_shader_parameter(name,true)
		elif name=="concrete_scale_m":base.set_shader_parameter(name,4.5)
		elif name=="gravel_scale_m":base.set_shader_parameter(name,1.5)
		else:base.set_shader_parameter(name,load("res://assets/terrain/rock_ground_albedo.jpg"))
	var args:=OS.get_cmdline_user_args();var expect:=M.FEATURE in args and M.NEGATIVE not in args and "--expect-invalid-material" not in args
	var chosen:=M.select(base);assert((chosen!=base)==expect);assert(base.shader.resource_path==M.BASE)
	var report:Dictionary={"active":expect,"old_unchanged":base.shader.resource_path==M.BASE,"native_shader_compilation_claim":false,"headless_resource_only":true}
	if expect:
		assert(chosen is ShaderMaterial and chosen.shader.resource_path==M.CANDIDATE)
		for name in M.BASE_PARAMETERS:assert(chosen.get_shader_parameter(name)==base.get_shader_parameter(name))
		var rules:Texture2D=chosen.get_shader_parameter("measured_rules");var chroma:Texture2D=chosen.get_shader_parameter("measured_chroma");assert(rules!=null and chroma!=null and rules.get_size()==Vector2(400,400) and chroma.get_size()==Vector2(400,400))
		for name in M.MAPS:assert(chosen.get_shader_parameter(name)!=null)
		report.bound_source_maps=2;report.bound_existing_pbr_maps=8
	if Source.START in args and Source.Compact.FEATURE in args:
		var scene:=Node3D.new();root.add_child(scene);var support:=StaticBody3D.new();var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();support.add_child(shape);scene.add_child(support)
		var c:=IndustrialCourse.new();var result:=Source.build(scene,c.surface_height,c.surface_gradient,base,base,base,base);c.free();assert(result!=null)
		var exterior:MeshInstance3D=result.get_node("ExteriorSourceOnlyVisual");assert(exterior.get_meta("measured_exterior_material_active")==expect)
		assert((exterior.material_override!=base)==expect and exterior.mesh.surface_get_array_index_len(0)==504216*3)
		var ring:MeshInstance3D=result.get_node_or_null("MeasuredOuterSourceRingVisual")
		if ring!=null:assert(ring.material_override==base and ring.mesh.surface_get_array_index_len(0)==80600*3)
		assert(scene.find_children("*","CollisionObject3D",true,false).size()==1)
		report.external_old_geometry_sha=sha(exterior.mesh.surface_get_arrays(0));report.external_old_faces=504216;report.ring_old_material_unchanged=ring==null or ring.material_override==base;report.collision_objects=1
	print("QUARRY_MEASURED_MATERIAL_SOURCE ",JSON.stringify(report));quit(0)
