extends SceneTree
## Small resource-construction fixture, not a gameplay claim. The five-section
## actual ordinary tutorial test separately exercises real physical routes.
func _initialize()->void:call_deferred("run")
func run()->void:
	var yard:=IndustrialCourse.new();root.add_child(yard)
	yard.steel=IndustrialArt.scan("oxidized_iron",Color.WHITE,1.4955)
	yard.dark=LabArena.material(Color("#42484b"),.5,.75)
	yard.yellow=IndustrialArt.scan("painted_steel",Color.WHITE,1.35)
	yard.rust=IndustrialArt.scan("oxidized_iron",Color("#a17a68"),1.4955)
	yard.art.setup(yard,yard.steel)
	var art:=IndustrialReferenceArt.new();art.configure(yard)
	art.gantry(6.,23.,yard.surface_height(6,0)+8.8);art.flush()
	var panel:=StaticBody3D.new();yard.add_child(panel);art.container(panel,Vector3(12,2.65,2.45),yard.steel)
	var shed:=StaticBody3D.new();yard.add_child(shed);art.warehouse(shed,24.,8.)
	var ext:=MeshInstance3D.new();ext.position.z=-54;yard.add_child(ext);art.exterior_shed(ext,22.,10.,7.8)
	var pallet:=IndustrialTarget.new();art.target(pallet,3,Vector3(.95,.18,.72))
	var ok:bool=art.counts.gantry==1 and art.counts.container==1 and art.counts.warehouse==1 and art.counts.exterior_shed==1 and art.counts.batched_boxes>50 and art.counts.corrugated_triangles>1000
	var boards:=pallet.find_children("ReferencePalletTopBoard*","MeshInstance3D",true,false);var nails:=pallet.find_children("ReferencePalletNail*","MeshInstance3D",true,false)
	ok=ok and boards.size()==1 and boards[0].mesh.get_faces().size()==5*36 and nails.size()==1 and nails[0].get_meta("source_nails")==15 and nails[0].mesh.get_faces().size()==nails[0].get_meta("source_triangles")*3
	ok=ok and art.counts.merged_box_pieces>100 and art.counts.merged_box_meshes<16
	var depth_ok:=true;var corrugates:=0
	for n in get_nodes_in_group(IndustrialReferenceArt.GROUP):
		if n is MeshInstance3D and ("Corrugation" in str(n.name) or "Clerestory" in str(n.name) or "PierCladding" in str(n.name)):
			corrugates+=1;depth_ok=depth_ok and n.mesh.get_aabb().size.z>.040
	ok=ok and corrugates>=8 and depth_ok
	var material_ok:=art.siding.albedo_texture.resource_path.ends_with("reference_weathered_sheet_albedo.jpg") and art.galvanized.albedo_texture.resource_path.ends_with("reference_galvanized_albedo.jpg") and art.wood.albedo_texture.resource_path.ends_with("reference_raw_pine_albedo.jpg")
	material_ok=material_ok and absf(art.siding.uv1_scale.x-.5)<.00001 and absf(art.galvanized.uv1_scale.x-1./.870457)<.00001 and absf(art.wood.uv1_scale.x-1./1.87)<.00001
	for id in ["reference_galvanized","reference_weathered_sheet","reference_raw_pine"]:
		for k in ["albedo","normal","roughness" if id=="reference_raw_pine" else "arm"]:
			var tex:Texture2D=load("res://assets/industrial/%s_%s.jpg"%[id,k]);material_ok=material_ok and tex!=null and tex.get_width()==1024 and tex.get_image().has_mipmaps()
	ok=ok and material_ok
	print(("PASS " if material_ok else "FAIL ")+"actual neutral steel and raw pine scans imported with 1K mipmaps, physical scale and correct bindings")
	print(("PASS " if ok else "FAIL ")+"INDUSTRIAL KIT UNIT ",JSON.stringify(art.counts)," corrugates=",corrugates," boards=",boards.size())
	pallet.free();yard.queue_free();await process_frame;quit(0 if ok else 1)
