extends SceneTree
## Actual loaded source C material selection and actual optical source texture
## ownership. Headless checks do not assert native shader compilation/raster.
var checks:=0
var errors:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var h:=IrishDingleCSurfaceHabitat.new()
	if not p.actual_dingle_c_active or not h.configure(p):print("FAIL actual coherent C source");quit(2);return
	var m:=IrishDingleCSurfaceMaterial.new()
	if not m.configure(p,h):print("FAIL actual C atlas");quit(3);return
	var atlas_sha:String=String(m.receipt.atlas_sha)
	var mat:=m.material()
	if mat==null:print("FAIL actual C material");quit(4);return
	var palette:=ExperimentalFeatures.runtime_requested(m.PALETTE_ID)
	var sward:=ExperimentalFeatures.runtime_requested(m.SWARD_ID)
	check(mat.shader.resource_path==(m.REVIEW_SHADER if palette or sward else m.SHADER),"actual selected native C shader resource")
	check(m.receipt.atlas_sha==atlas_sha and m.receipt.native_posts==346801 and m.receipt.physical_grass_support_cells==249082 and m.receipt.actual_new_colliders==0 and m.receipt.physics_or_score_writes==0,"unchanged actual physical source atlas and class counts")
	check(m.habitat==h and m.profile==p,"shared exact actual C geographic authority")
	if palette or sward:
		check(bool(mat.get_shader_parameter("c_palette_review"))==palette and bool(mat.get_shader_parameter("c_sward_review"))==sward,"independent actual optional material parameters")
		check(bool(m.receipt.source_palette_active)==palette and bool(m.receipt.photometric_sward_active)==sward,"actual new material receipt")
		if sward:
			var color:=mat.get_shader_parameter("c_sward_color") as Texture2D;var data:=mat.get_shader_parameter("c_sward_data") as Texture2D
			check(color!=null and data!=null and color.resource_path==m.SWARD_COLOR and data.resource_path==m.SWARD_DATA and color.get_size()==Vector2(2048,2048) and data.get_size()==Vector2(2048,2048),"actual exact existing Foliage008 optical source textures")
		else:check(not m.receipt.has("photometric_sward_paths"),"palette-only source has no sward allocation")
	else:check(not m.receipt.has("source_palette_active") and not m.receipt.has("photometric_sward_active"),"stock/explicit negative original receipt and no variant allocation")
	print("IRISH_DINGLE_C_PALETTE_MATERIAL_SOURCE ",JSON.stringify({"checks":checks,"errors":errors,"palette":palette,"sward":sward,"shader":mat.shader.resource_path,"source_atlas_sha":atlas_sha,"source_receipt":m.receipt,"native_raster":false}));quit(0 if errors.is_empty() else 1)
