extends SceneTree
# Same source LODs and actual terrain geometry; old vs corrected canopy
# material toggles only. Native visual proof remains separate.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	var geo:RegionalUplandLandscape=g.world.regional_upland_landscape
	if geo==null:quit(1);return
	var legacy:bool="--legacy-upland-foliage-material" in OS.get_cmdline_user_args()
	var corrected:=0;var masks:=0
	var raw:Dictionary={}
	for id in ["windswept_tree","alpine_fir"]:
		var originals:=geo._mesh_asset(id)
		for j in originals[0].get_surface_count():
			var source:=originals[0].surface_get_material(j) as StandardMaterial3D
			if source!=null:raw[source.resource_name]=source
	for model in geo.models:
		for mesh:Mesh in [model.near,model.far]:
			for i in mesh.get_surface_count():
				var mat:=mesh.surface_get_material(i) as StandardMaterial3D
				if mat==null:continue
				if mat.resource_name=="island_tree_02_leaves" or mat.resource_name=="fir_sapling_medium_twigs":
					# Godot's GLTF importer may use alpha-depth-prepass for
					# source BLEND, not plain ALPHA. Compare actual imported
					# raw material and source atlas rather than assume enum.
					var source:StandardMaterial3D=raw[mat.resource_name]
					var valid:=mat.transparency==source.transparency and mat.albedo_texture==source.albedo_texture if legacy else (mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and mat.cull_mode==BaseMaterial3D.CULL_DISABLED and mat.normal_enabled and mat.backlight_enabled)
					print("UPLAND MATERIAL BINDING ",mat.resource_name," actual_mode=",mat.transparency," source_mode=",source.transparency," albedo=",mat.albedo_texture.resource_path)
					if not legacy and mat.resource_name=="island_tree_02_leaves":
						valid=valid and mat.albedo_texture.resource_path.ends_with("windswept_leaf_padded_color.png") and mat.normal_texture.resource_path.ends_with("windswept_leaf_padded_normal.png") and mat.roughness_texture.resource_path.ends_with("windswept_leaf_padded_orm.png") and mat.ao_enabled
					check(valid,"actual source canopy material "+mat.resource_name+" legacy="+str(legacy))
					corrected+=1
				elif mat.resource_name=="pine_sapling_small_twig":
					check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"actual pine texture-defined cutout retained")
					masks+=1
	check(corrected==4 and masks==2,"all near/far broadleaf, fir and pine materials tested")
	print("UPLAND MATERIAL digest=",geo.layout_digest()," macro=",geo.plans.size()," geometry=",geo.far_triangles," legacy=",legacy)
	print("UPLAND MATERIAL QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
