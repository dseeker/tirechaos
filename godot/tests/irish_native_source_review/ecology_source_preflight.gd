extends "res://irish_native_pilot.gd"
func run()->void:
	arm="ecology";info=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"manifest.json"));near_data=FileAccess.get_file_as_bytes(SOURCE+"near.bin").to_float32_array();far_data=FileAccess.get_file_as_bytes(SOURCE+"far.bin").to_float32_array();area_mask=Image.load_from_file(SOURCE+"roles.png");collar_data=FileAccess.get_file_as_bytes(SOURCE+"visual_collar.bin").to_float32_array();collar_info=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"collar-manifest.json"));palette_info=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"art-palette-manifest.json"))
	scene=Node3D.new();root.add_child(scene);build_terrain();var ok:=actual_collar() and plants_ecology();var colliders:=0
	for c in ground.get_children():
		if c is CollisionShape3D:colliders+=1
	var report:={"headless_resource_and_mesh_only":true,"near_unchanged_source_triangles":near_triangles,"far_context_triangles":far_triangles,"actual_visual_collar_triangles":collar_triangles,"actual_unchanged_source_collider_children":colliders,"actual_dense_count":dense_count,"actual_medium_count":medium_count,"dense_authored_area_m2":36.*14.1,"dense_nominal_aabb_m2":dense_nominal_aabb_m2,"source_variant_dimensions":ecology_mesh_witness,"collar_actual":collar_info,"actual_medium_source_cells":palette_info.medium_cells_over95percent_source_valid}
	print("IRISH_ECOLOGY_SOURCE_PREFLIGHT ",JSON.stringify(report));quit(0 if ok and colliders==4 and near_triangles==819200 and collar_triangles==460800 else 2)
