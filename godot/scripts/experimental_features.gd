class_name ExperimentalFeatures
extends RefCounted
## One typed, startup-latched registry for optional runtime backends. The
## persisted preference is deliberately distinct from request and capability:
## never change world geometry, a live tire, or scoring mid-run. Actual
## backend verification/fallback remains in each original adapter.
enum Support { ANY, DESKTOP, FORWARD_PLUS, TERRAIN3D, VOXEL, MEADOW_BAKE }
class Definition:
	var id:StringName
	var title:String
	var detail:String
	var default_on:bool
	var support:int
	var positive:PackedStringArray
	var negative:PackedStringArray
	var required_files:PackedStringArray
	var required_resources:PackedStringArray
	func _init(key:StringName,label:String,description:String,enabled:bool,kind:int,yes:Array,no:Array,files:Array=[],resources:Array=[])->void:
		id=key;title=label;detail=description;default_on=enabled;support=kind;positive=PackedStringArray(yes);negative=PackedStringArray(no);required_files=PackedStringArray(files);required_resources=PackedStringArray(resources)
static var _items:Array[Definition]=[]
static var _session:Dictionary={}
static var _active:Dictionary={}
static var _effective:Dictionary={}
static var _latched:=false
static var _web_hud_opt_in:=-1

static func definitions()->Array[Definition]:
	if _items.is_empty():
		_items=[
			Definition.new(&"proton_scatter_bake","Baked meadow scatter","Irish grass: reuse the existing Proton Scatter-derived bake; off uses live placement.",true,Support.MEADOW_BAKE,["--scatter-baked="],["--scatter-live"]),
			Definition.new(&"avalanche_summit","Summit Avalanche terrain","A longer, steeper physical Mountain Storm course. Separate existing layout records.",false,Support.ANY,["--avalanche-summit-run"],["--no-avalanche-summit-run"]),
			Definition.new(&"terrain3d_swiss","Terrain3D • Swiss Alps","Native distant GPU clipmap; exact tire-local surveyed mesh and colliders stay authoritative.",false,Support.TERRAIN3D,["--swiss-terrain3d"],["--no-swiss-terrain3d"],["res://assets/elevation/swiss/terrain3d/height.bin","res://assets/elevation/swiss/terrain3d/control.bin"],["res://assets/elevation/swiss/terrain3d/snow_albedo_height.png"]),
			Definition.new(&"terrain3d_caldera","Terrain3D • Caldera","Native distant GPU clipmap for the authored radial/eroded volcano; safe mesh fallback.",false,Support.TERRAIN3D,["--caldera-terrain3d"],["--no-caldera-terrain3d"],["res://assets/elevation/caldera/terrain3d/height.bin","res://assets/elevation/caldera/terrain3d_eroded/height.bin"],["res://assets/elevation/caldera/terrain3d/cover_albedo_height.png"]),
			Definition.new(&"voxel_native","Voxel Tools • editable rock & snow","Use installed native Transvoxel for actual impact edits; off retains the exact baked mesh states.",true,Support.VOXEL,["--voxel-native","--voxel-runtime-qa"],["--voxel-fallback","--no-voxel-native"]),
			Definition.new(&"photogrammetry_detail","Photogrammetry • scan details","Representative real source rock and deadwood models, with measured convex hulls where supported.",false,Support.DESKTOP,["--photogrammetry-detail"],["--no-photogrammetry-detail"],["res://assets/models/photogrammetry_detail/SOURCE-MANIFEST.json"]),
			Definition.new(&"everest_survey_relief","Everest • distant survey relief","Every actual 30m DEM post in native distant terrain; existing physical source unchanged.",false,Support.DESKTOP,["--everest-survey-relief"],["--no-everest-survey-relief"],[],["res://assets/elevation/everest/everest_survey_relief.png"]),
			Definition.new(&"surveyed_cinema_lighting","Surveyed cinema lighting","Swiss Alps and Everest: physically calibrated native outdoor lighting experiment.",false,Support.FORWARD_PLUS,["--surveyed-cinema-lighting"],["--no-surveyed-cinema-lighting"]),
			Definition.new(&"standalone_daylight","Standalone daylight alignment","Trials and Creator: align existing photographed HDR sky sun and shadow treatment.",false,Support.FORWARD_PLUS,["--standalone-daylight-lighting"],["--no-standalone-daylight-lighting"]),
			Definition.new(&"outdoor_contact_grade","Irish / Highland contact-grade lighting","Native SSAO and relative indirect-fill experiment; distinct from immediate contact shadows.",false,Support.FORWARD_PLUS,["--desktop-outdoor-contact-look"],["--no-desktop-outdoor-contact-look"]),
			Definition.new(&"surface_fx_textured","Textured surface and contact effects","Real alpha-silhouette grass, dust, water, snow and impact particles instead of legacy decorative meshes.",false,Support.ANY,["--surface-fx-textured"],["--no-surface-fx-textured"],[],["res://assets/surface_fx/contact_atlas.png","res://assets/impact_fx/contact_chips.png"]),
			Definition.new(&"material_shard_tier","Material-specific impact fragments","Irregular textured solid fragments tumble among fine contact particles. Requires textured surface effects.",false,Support.ANY,["--material-shard-tier"],["--legacy-decorative-contact-mesh","--no-material-shard-tier"],[],["res://assets/impact_fx/contact_chips.png"]),
			Definition.new(&"impact_material_only","Desktop • textured hard impacts","Native Forward+ irregular textured splinters and contact chips on hard impacts; normal rolling dust, ground vegetation and powers retain their selected backends.",false,Support.FORWARD_PLUS,["--impact-material-only"],["--no-impact-material-only","--legacy-decorative-contact-mesh"],[],["res://assets/impact_fx/contact_chips.png","res://assets/terrain/farm_wood_albedo.jpg","res://assets/models/barrel_barrel_03_diff_1k.jpg","res://assets/terrain/rock_ground_02_albedo.jpg","res://assets/tires/tire_scan_color.jpg"]),
			Definition.new(&"impact_textured_dust","Desktop • textured hard-impact dust","Native Forward+ source-shaped dust and directional ground gust; requires Desktop textured hard impacts. Existing splinters and physical impacts are unchanged.",false,Support.FORWARD_PLUS,["--impact-textured-dust"],["--no-impact-textured-dust"],[],["res://assets/surface_fx/contact_atlas.png","res://shaders/impact_textured_dust.gdshader"]),
			Definition.new(&"dry_soil_grit","Desktop • dry soil contact grit","Native Forward+ small source-textured soil clods and mineral grains from genuine dry dirt contacts. Original fine rolling dust is retained; not wet mud, and no collision or score changes.",false,Support.FORWARD_PLUS,["--dry-soil-grit"],["--no-dry-soil-grit"],[],["res://assets/terrain/grass_path_2_albedo.jpg","res://assets/terrain/rock_ground_02_albedo.jpg"]),
			Definition.new(&"dry_tread_impression","Desktop • Irish dry tread impression","Native Forward+ real solver pressure treads from the selected tire source atlas on authored Irish dirt. Visual only, no terrain displacement, score or collision changes.",false,Support.FORWARD_PLUS,["--dry-tread-impression"],["--no-dry-tread-impression"],[],["res://assets/career_tires/career_tread.png","res://assets/terrain/grass_path_2_albedo.jpg","res://assets/terrain/grass_path_2_normal.jpg","res://assets/terrain/grass_path_2_roughness.jpg","res://shaders/dry_tread_impression.gdshader"]),
			Definition.new(&"stable_regional_ground_stream","Stable regional vegetation stream","Prefetches nearby ground ecology and avoids visible grass-root replacement around the tire on supported regional terrain.",false,Support.ANY,["--stable-regional-ground-stream"],["--legacy-ground-stream","--no-stable-regional-ground-stream"]),
			Definition.new(&"hud_motion_review","Cinematic HUD refinement","Optional compact and higher-contrast HUD, accurate speed readout and restrained motion. Comfort settings still apply.",false,Support.ANY,["--hud-motion-review"],["--no-hud-motion-review"]),
			Definition.new(&"real_carton_material","Source-textured cardboard","Real sourced cardboard albedo, normal and roughness on existing lightweight carton panels; original physics remains unchanged.",false,Support.ANY,["--real-carton-material"],["--no-real-carton-material"],[],["res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg","res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg","res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg","res://assets/carton_source/original_produce_ink.svg"])
		]
	return _items

static func find(id:StringName)->Definition:
	for spec in definitions():
		if spec.id==id:return spec
	return null

static func defaults()->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=spec.default_on
	return result

static func validate(values:Dictionary)->Dictionary:
	var result:=defaults()
	for key in result:
		var value:Variant=values.get(key,result[key])
		if value is bool:result[key]=value
	return result

static func begin_session(values:Dictionary)->void:
	# Called only by PlayerSettings startup. Reloading settings within a live
	# scene cannot silently swap the active backend or invalidate records.
	if _latched:return
	_session=validate(values)
	for spec in definitions():_active[spec.id]=requested(spec.id)
	for spec in definitions():
		_effective[spec.id]=bool(_active[spec.id]) and (spec.id!=&"material_shard_tier" or bool(_active[&"surface_fx_textured"])) and _desktop_impact_available(spec.id) and (spec.id!=&"dry_soil_grit" or not bool(_active[&"surface_fx_textured"])) and (spec.id!=&"impact_textured_dust" or (bool(_active[&"impact_material_only"]) and _desktop_impact_available(&"impact_material_only")))
	_latched=true

static func _flag_matches(flag:String,args:PackedStringArray)->bool:
	if not flag.ends_with("="):return flag in args
	for arg in args:
		if arg.begins_with(flag):return true
	return false

static func cli_decision(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args())->Variant:
	var spec:=find(id)
	if spec==null:return null
	for flag in spec.negative:
		if _flag_matches(flag,args):return false
	for flag in spec.positive:
		if _flag_matches(flag,args):return true
	# Preserve the existing read-only explicit Web review URL. It never writes
	# preferences; a negative launch argument still wins.
	if id==&"hud_motion_review" and OS.has_feature("web") and args==OS.get_cmdline_user_args():
		if _web_hud_opt_in<0:_web_hud_opt_in=int(bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('hud-motion-review') === '1'")))
		if _web_hud_opt_in==1:return true
	return null

static func _qa_baseline(args:PackedStringArray)->bool:
	# Preserve all established capture/regression invocations. Explicit
	# feature flags still win. An ordinary game has no global QA override.
	return "--capture-mode" in args or "--baseline-world-preview" in args

# Explicit CLI normally requests unsupported old backends for fallback QA.
# These optional desktop material effects must never switch on under Web/mobile/GL.
# Headless is source-material qualification only, never a renderer claim.
static func desktop_impact_backend_supported(web:bool,mobile:bool,renderer:String,headless:bool,physical:bool)->bool:
	return not web and not mobile and (renderer=="forward_plus" or headless) and physical

static func _desktop_impact_available(id:StringName)->bool:
	if id not in [&"impact_material_only",&"impact_textured_dust",&"dry_soil_grit",&"dry_tread_impression"]:return true
	return desktop_impact_backend_supported(OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_current_rendering_method(),DisplayServer.get_name()=="headless",bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))) and unavailable_reason(id).is_empty()

static func unavailable_reason(id:StringName)->String:
	var spec:=find(id)
	if spec==null:return "Unknown feature"
	var web:=OS.has_feature("web")
	var renderer:=RenderingServer.get_current_rendering_method()
	var forward:=renderer=="forward_plus" or DisplayServer.get_name()=="headless"
	if id in [&"impact_material_only",&"impact_textured_dust",&"dry_soil_grit",&"dry_tread_impression"] and not desktop_impact_backend_supported(web,OS.has_feature("mobile"),renderer,DisplayServer.get_name()=="headless",bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))):
		return "Desktop Forward+ only • original contact effects retained"
	if spec.support in [Support.DESKTOP,Support.FORWARD_PLUS,Support.TERRAIN3D,Support.VOXEL] and web:
		return "Desktop only • browser keeps its existing fallback"
	if spec.support in [Support.FORWARD_PLUS,Support.TERRAIN3D] and not forward:
		return "Requires desktop Forward+ renderer"
	if spec.support==Support.FORWARD_PLUS and not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		return "Requires physical light units"
	if spec.support==Support.TERRAIN3D and (not ClassDB.class_exists("Terrain3D") or not ClassDB.class_exists("Terrain3DTextureAsset")):
		return "Terrain3D extension not installed • original mesh retained"
	# Installed class/data and headless mesh parity are not a rendered
	# stability test. Native software Vulkan first draw currently crashes
	# even in the independent official addon fixture. Keep visual paths
	# held until real native draw/physics proof; explicit CLI stays valid.
	if spec.support==Support.TERRAIN3D:
		return "Preview paused • native rendered stability not verified; original mesh retained"
	if spec.support==Support.VOXEL and (not ClassDB.class_exists("VoxelBuffer") or not ClassDB.class_exists("VoxelMesherTransvoxel")):
		return "Voxel Tools extension not installed • baked edits retained"
	if spec.support==Support.MEADOW_BAKE:
		var profiles:PackedStringArray=["web"] if web or renderer=="gl_compatibility" else ["low","high"]
		var present:=false
		for tier in profiles:
			for region in ["","regional_"]:
				if ResourceLoader.exists("res://assets/irish_surface/meadow_bake_"+region+tier+".res"):present=true
		if not present:return "Baked meadow assets unavailable • live placement retained"
	for path in spec.required_files:
		if not FileAccess.file_exists(path):return "Required source data missing • original backend retained"
	for path in spec.required_resources:
		if not ResourceLoader.exists(path):return "Required imported asset missing • original backend retained"
	return ""

static func _requested_from(id:StringName,args:PackedStringArray,preferences:bool,values:Dictionary)->bool:
	var spec:=find(id)
	if spec==null:return false
	var explicit:Variant=cli_decision(id,args)
	# Existing CLI invocation semantics remain authoritative, including
	# explicit unsupported requests whose backend intentionally proves fallback.
	if explicit is bool:return explicit
	if not preferences or _qa_baseline(args):return spec.default_on
	if not unavailable_reason(id).is_empty():return false
	return bool(values.get(String(id),spec.default_on))

static func requested(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args(),preferences:=true)->bool:
	return _requested_from(id,args,preferences,_session)

static func effective_requested(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args(),preferences:=true)->bool:
	return requested(id,args,preferences) and (id!=&"material_shard_tier" or requested(&"surface_fx_textured",args,preferences)) and _desktop_impact_available(id) and (id!=&"dry_soil_grit" or not requested(&"surface_fx_textured",args,preferences)) and (id!=&"impact_textured_dust" or (requested(&"impact_material_only",args,preferences) and _desktop_impact_available(&"impact_material_only")))

# Constant-time read during a hot terrain or particle path. The current
# launch's CLI and saved choices are resolved once, before the game loads.
static func runtime_requested(id:StringName)->bool:
	return bool(_effective.get(id,false)) if _latched else effective_requested(id)

static func status(id:StringName,saved:Dictionary)->Dictionary:
	var spec:=find(id)
	if spec==null:return {}
	var reason:=unavailable_reason(id)
	var persistent:=not OS.has_feature("web") or OS.is_userfs_persistent()
	if not persistent and reason.is_empty():reason="Browser storage unavailable • restart-persistent choice disabled"
	var override:Variant=cli_decision(id)
	var stored:=bool(saved.get(String(id),spec.default_on))
	var args:=OS.get_cmdline_user_args()
	var active:bool=bool(_active.get(id,false)) if _latched else requested(id)
	var effective:=runtime_requested(id)
	var next_requested:=_requested_from(id,args,true,saved)
	var dependency_blocked:bool=(id==&"material_shard_tier" and not _requested_from(&"surface_fx_textured",args,true,saved)) or (id==&"dry_soil_grit" and _requested_from(&"surface_fx_textured",args,true,saved)) or (id==&"impact_textured_dust" and (not _requested_from(&"impact_material_only",args,true,saved) or not _desktop_impact_available(&"impact_material_only")))
	var next_effective:bool=next_requested and not dependency_blocked and _desktop_impact_available(id) and (id!=&"impact_textured_dust" or _desktop_impact_available(&"impact_material_only"))
	var locked:bool=override is bool or _qa_baseline(args)
	var base_available:=reason.is_empty()
	if dependency_blocked and base_available:
		if id==&"dry_soil_grit":reason="Disable overlapping Textured surface and contact effects first • saved dry grit choice is retained"
		elif id==&"impact_textured_dust":reason="Enable Desktop textured hard impacts first • saved dust choice is retained"
		else:reason="Enable Textured surface and contact effects first • saved fragment choice is retained"
	return {"id":String(id),"available":reason.is_empty(),"reason":reason,"default_on":spec.default_on,"persistent":persistent,"saved":stored,"session_requested":active,"runtime_effective":effective,"next_effective":next_effective,"dependency_blocked":dependency_blocked,"cli_locked":locked,"pending_restart":base_available and not locked and (stored!=active or effective!=next_effective),"apply":"next application startup"}

static func snapshot(saved:Dictionary)->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=status(spec.id,saved)
	return result
