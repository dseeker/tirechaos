extends SceneTree
# Actual named source resources/root geometry planning only. No native render.
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func _initialize()->void:call_deferred("run")
func sha_bytes(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func run()->void:
	var argv:=OS.get_cmdline_user_args()
	var expected_tiller:=argv.has("--expect-tiller-current")
	var expected_floor:=argv.has("--expect-floor-current")
	var terrain:=IrishMappedTerrain.new();terrain.configure();check(terrain.loaded,"actual verified named source loaded")
	var world:=MountainWorld.new();world.regional_profile=terrain;world.biome=0
	var geo:=IrishMappedHabitat.new();geo.world=world;geo.profile=terrain;geo.stage=0;geo.low_budget=false
	var source:=IrishMappedLandcoverArt.new();source.configure(terrain);geo.landcover=source
	var floor_material:=source.material(false)
	var floor_path:="res://shaders/irish_mapped_landcover_sward_floor.gdshader" if expected_floor else "res://shaders/irish_mapped_landcover.gdshader"
	check(floor_material.shader.resource_path==floor_path,"actual separately reversible photo ground material")
	check((floor_material.get_shader_parameter("color_1") as Texture2D).resource_path=="res://assets/terrain/leafy_grass_albedo.jpg","actual licensed unchanged 2m photoscan color")
	check((floor_material.get_shader_parameter("normal_1") as Texture2D).resource_path=="res://assets/terrain/leafy_grass_normal.jpg" and (floor_material.get_shader_parameter("orm_1") as Texture2D).resource_path=="res://assets/irish_surface/leafy_grass_orm.jpg","actual photoscan normal and rough/AO channel source")
	var ecology:=RegionalGroundEcology.new();check(ecology.configure(geo) and ecology.open_grass_enabled and ecology.stable_stream,"actual named source ecology")
	var blade:Variant=ecology.get("open_grass")
	check(blade.pasture_active and blade.tillers_active==expected_tiller,"tiller dependency and negative actual")
	check(ecology._stable_global_limit()==Vector2i(210000,1450000),"original actual instance and triangle cap")
	check(ecology.models.size()==(14 if expected_tiller else 13),"only optional visual high representation; no new root role")
	var mesh0:Mesh=ecology.models[12].near
	check(mesh0.get_faces().size()/3==(6 if expected_tiller else 7),"actual lower twin leaflet mesh triangle count")
	if expected_tiller:
		var mesh1:Mesh=ecology.models[13].near
		check(mesh1.get_faces().size()/3==8 and mesh1.surface_get_material(0)==blade.tiller_material and mesh0.surface_get_material(0)==blade.tiller_material,"actual higher twin leaflet source resource")
		for pair in [mesh0,mesh1]:
			var arr:Array=(pair as Mesh).surface_get_arrays(0);var leaves:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2];var ids:Dictionary={}
			for x in leaves:ids[x.x]=true
			check(ids.size()==2 and ids.has(0.) and ids.has(1.),"actual two geometric leaflet identities per root")
		var mat:ShaderMaterial=blade.tiller_material
		check(mat.get_shader_parameter("tread_atlas")==blade.material.get_shader_parameter("tread_atlas") and mat.get_shader_parameter("page_index")==blade.material.get_shader_parameter("page_index"),"actual same authoritative tread atlas/index")
		check(mat.get_shader_parameter("photographic_floor")==expected_floor,"actual independent floor palette source selection")
		var tex:Texture2D=mat.get_shader_parameter("pasture_ground_source")
		check(tex.resource_path==("res://assets/terrain/leafy_grass_albedo.jpg" if expected_floor else "res://assets/terrain/short_grass_albedo.jpg"),"actual selected licensed root palette")
	var cells:Array=[]
	for key in [Vector2i(-4,-1),Vector2i(-3,-1),Vector2i(-3,0)]:
		var plan:Dictionary=ecology._stable_plan(key,2)
		var total:=0;var real_tris:=0;var roots:=PackedByteArray()
		for role in plan.groups:
			var group:Array=plan.groups[role]
			var model:Mesh=ecology.models[role].near
			total+=group.size();real_tris+=group.size()*int(model.get_faces().size()/3)
		for d in plan.records:
			roots.append_array(str(d).to_utf8_buffer())
		check(plan.records.all(func(d):return d.role==12),"actual source root roles remain unchanged")
		check(total==plan.count and plan.tris==plan.count*7 and real_tris<=plan.tris,"actual per-cell no extra roots and exact prior conservative budget")
		if expected_tiller:
			check(plan.groups.get(13,[]).size()==floori(float(total)*.5),"actual fixed half high allocation, no camera-dependent root identity")
		cells.append({"cell":str(key),"actual_original_root_records":plan.count,"actual_root_hash":sha_bytes(roots),"actual_render_mesh_triangles":real_tris,"charged_triangles":plan.tris,"actual_groups":plan.groups.keys()})
	print("SWARD CURRENT SOURCE ",JSON.stringify({"checks":checks,"fails":fails,"tillers_active":blade.tillers_active,"floor_shader":floor_material.shader.resource_path,"cells":cells,"native_rendered":false}))
	ecology.free();geo.free();world.targets.free();world.debris.free();world.free();quit(0 if fails==0 else 1)
