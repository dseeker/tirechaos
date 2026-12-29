extends SceneTree
## Actual named Irish raster/code/resource test. No live world or rendered frame.
## All seven appearance arms keep the same existing mapped source policy.
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func _initialize()->void:call_deferred("run")
func sha_bytes(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func digest(rows:Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for d in rows:h.update(str(d).to_utf8_buffer())
	return h.finish().hex_encode()
func run()->void:
	var argv:=OS.get_cmdline_user_args()
	var expected_leaf:bool="--expect-leaf-current" in argv
	var expected_form:bool="--expect-natural-form-current" in argv
	var expected_pasture:bool="--expect-pasture-current" in argv
	var terrain:=IrishMappedTerrain.new();terrain.configure();check(terrain.loaded,"actual verified national source loaded")
	var world:=MountainWorld.new();world.regional_profile=terrain;world.biome=0
	var geo:=IrishMappedHabitat.new();geo.world=world;geo.profile=terrain;geo.stage=0;geo.low_budget=false
	var source:=IrishMappedLandcoverArt.new();source.configure(terrain);geo.landcover=source
	var ecology:=RegionalGroundEcology.new();check(ecology.configure(geo),"actual source mesh materials, policy configure")
	check(ecology.stable_stream and ecology.open_grass_enabled,"actual opt-in named backend active")
	if not ecology.open_grass_enabled:
		ecology.free();geo.free();world.targets.free();world.debris.free();world.free();quit(2);return
	var blade:Variant=ecology.get("open_grass")
	var snap:Dictionary=blade.snapshot()
	check(snap.mapped_population_active and snap.corner_cache_active,"actual named population + exact cache active")
	check(ecology._stable_global_limit()==Vector2i(210000,1450000),"original global native budget")
	check(ecology.models.size()==13,"same exact model role count")
	var leaf_active:bool=blade.material.get_shader_parameter("leaf_albedo_enabled")==true
	var form_active:bool=blade.material.get_shader_parameter("natural_form_enabled")==true
	check(leaf_active==expected_leaf and form_active==expected_form,"actual source material independent flags and dependency")
	var expected_shader: String="res://shaders/regional_open_grass_leaf_form.gdshader" if expected_leaf else "res://shaders/regional_open_grass.gdshader"
	check(blade.material.shader.resource_path==expected_shader,"actual separately bound source shader")
	check(ResourceLoader.has_cached("res://shaders/regional_open_grass_leaf_form.gdshader")==expected_leaf,"optional shader loaded only for a valid positive leaf request")
	check(blade.pasture_active==expected_pasture and is_instance_valid(blade.pasture_material)==expected_pasture,"pasture close-only material actual independent flag, dependency and negative")
	check(ResourceLoader.has_cached("res://shaders/regional_open_grass_pasture.gdshader")==expected_pasture,"optional pasture close shader loaded only for valid positive request")
	var pasture_witness:Dictionary={}
	if expected_pasture:
		var pasture_mat:ShaderMaterial=blade.pasture_material
		check(pasture_mat.shader.resource_path=="res://shaders/regional_open_grass_pasture.gdshader" and pasture_mat.get_shader_parameter("tread_atlas")==blade.material.get_shader_parameter("tread_atlas") and pasture_mat.get_shader_parameter("page_index")==blade.material.get_shader_parameter("page_index"),"actual separate close shader shares authoritative original atlas/index")
		var alpha:Texture2D=pasture_mat.get_shader_parameter("pasture_alpha_source");var ground:Texture2D=pasture_mat.get_shader_parameter("pasture_ground_source")
		check(alpha is CompressedTexture2D and alpha.get_size()==Vector2(64,256) and ground.resource_path=="res://assets/terrain/short_grass_albedo.jpg","actual alpha texture and original source turf palette bound")
		var ai:=alpha.get_image();check(ai.has_mipmaps() and ai.get_mipmap_count()==8,"actual imported exact eight alpha mipmaps");var base_alpha:=ai.get_region(Rect2i(0,0,ai.get_width(),ai.get_height()));base_alpha.clear_mipmaps();base_alpha.convert(Image.FORMAT_L8)
		check(base_alpha.get_data().size()==16384 and sha_bytes(base_alpha.get_data())=="5ee298e36ccf43cea91ccc15a7d3d370b6d0bb46807a0c5f24da0189a2d4afa4","actual imported exact photographed alpha base bytes")
		check(FileAccess.get_sha256("res://assets/irish_surface/open_grass_pasture_leaf_alpha.png")=="de34c97f7ca1da0c0880aaffc82610d464eb85e4936e48c0fdc1e90eac58f4b6" and FileAccess.get_sha256(ground.resource_path)=="5fd8edc1a04e2b9b093229dd0ec41f29668dda9fc698f6610b12cdd83b7690cb","exact source alpha derivative and turf palette file SHA")
		pasture_witness={"actual_alpha_base_sha":sha_bytes(base_alpha.get_data()),"actual_alpha_mipmaps":ai.get_mipmap_count(),"actual_pasture_shader":pasture_mat.shader.resource_path,"actual_ground_source":ground.resource_path}
	var mesh_rows:Array=[]
	for i in 3:
		var mesh:Mesh=ecology.models[10+i].near
		var arr:=mesh.surface_get_arrays(0);var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var expected: int=7 if expected_pasture and i==2 else [3,5,5][i]
		var bound:=mesh.surface_get_material(0) as ShaderMaterial
		check(bound== (blade.pasture_material if expected_pasture and i==2 else blade.material),"actual close-only binding, far/detail exact role "+str(i))
		check(mesh.get_faces().size()/3==expected and ecology.models[10+i].far==mesh,"same triangle budget/roles "+str(i))
		var knots:Array=[]
		for j in range(0,uv.size()-1,2):knots.append(uv[j].y)
		knots.append(uv[-1].y)
		if expected_pasture and i==2:
			check(uv.size()==9 and is_equal_approx(uv[2].y,.16) and is_equal_approx(uv[4].y,.39) and is_equal_approx(uv[6].y,.69) and is_equal_approx(uv[-1].y,1.),"actual seven-triangle close pasture curvature knots")
		elif expected_form and i==2:
			check(uv.size()==7 and is_equal_approx(uv[2].y,.19) and is_equal_approx(uv[4].y,.63) and is_equal_approx(uv[-1].y,1.),"actual measured close-form knots; unchanged vertices")
		mesh_rows.append({"role":10+i,"triangles":expected,"vertices":uv.size(),"uv_knots":knots,"geometry_sha256":sha_bytes(var_to_bytes(arr))})
	var roots:Array=[]
	var max_seat:=0.
	for key in [Vector2i(-4,-1),Vector2i(-3,-1),Vector2i(-3,0)]:
		var rows:Array=blade.records(key,2,4.0)
		blade.corner_cache_active=false;var uncached:Array=blade.records(key,2,4.0);blade.corner_cache_active=true
		check(rows==uncached,"exact actual source CPU row cache parity "+str(key))
		check(rows.size()>1000,"actual dense source-root same cell "+str(key))
		for d in rows:
			var p:Vector2=d.p;max_seat=maxf(max_seat,absf(d.pose.origin.y+.008-world.surface_fx_height(p.x,p.y)))
		roots.append({"cell":str(key),"count":rows.size(),"sha256":digest(rows)})
	check(max_seat<.00002,"actual roots seated on exact source support")
	check(blade.contact_habitat(Vector2(-11.8441524505615,-1.27356135845184)),"actual source hit remains accepted")
	var atlas_hash:String=sha_bytes(blade.trails.image.get_data())
	var index_hash:String=sha_bytes(blade.trails.page_index.get_data())
	check(blade.trails.stats.contacts==0 and blade.trails.stats.stamps==0 and blade.trails.stats.airborne_writes==0,"no simulated contact: empty source atlas")
	var tex_rows:Dictionary={}
	if expected_leaf:
		var texture:Texture2D=blade.material.get_shader_parameter("leaf_albedo_texture")
		check(texture is CompressedTexture2D and texture.get_size()==Vector2(32,256),"actual imported leaf asset bound, not mock")
		var im:=texture.get_image()
		check(im.has_mipmaps() and im.get_mipmap_count()==8,"actual imported eight mipmaps")
		var base:=im.get_region(Rect2i(0,0,im.get_width(),im.get_height()))
		base.clear_mipmaps();base.convert(Image.FORMAT_RGB8)
		check(base.get_data().size()==24576 and sha_bytes(base.get_data())=="dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e","all actual imported base RGB bytes exact")
		check(FileAccess.get_sha256("res://assets/irish_surface/open_grass_leaf_albedo.png")=="3c1bae324c8523f893a614e8cacdf6130d84190a0f046da8f773323dbde58c5c","actual source derivative file identity")
		check(FileAccess.get_sha256("res://assets/irish_surface/grass_medium_02_color.png")=="8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2","actual original source derivative identity")
		tex_rows={"imported_base_rgb_sha256":sha_bytes(base.get_data()),"mipmaps":im.get_mipmap_count(),"source_path":texture.resource_path}
	if expected_form:
		check(FileAccess.get_sha256("res://shaders/open_grass_source_leaf_form.gdshaderinc")=="ea2274dd9355ab6e5bcf331b4892ec0e4d6500fbc84d8b34668022ce28fd0996","exact measured source silhouette include")
		var values:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/irish_surface/open_grass_leaf_form.source.json"))
		check(values.component_texels==10150 and values.projected_length_px==504 and values.measured_max_width_px==28 and values.normalized_widths.size()==16,"actual prior observed source silhouette manifest")
	print("LEAF CURRENT SOURCE RESULT ",JSON.stringify({"leaf_active":leaf_active,"form_active":form_active,"roots":roots,"geometry":mesh_rows,"atlas_sha256":atlas_hash,"index_sha256":index_hash,"initial_snapshot":snap,"max_seat_m":max_seat,"texture_witness":tex_rows,"actual_pasture_witness":pasture_witness,"checks":checks,"fails":fails}))
	ecology.free();geo.free();world.targets.free();world.debris.free();world.free();quit(0 if fails==0 else 1)
