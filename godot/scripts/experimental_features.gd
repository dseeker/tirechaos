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
			Definition.new(&"irish_tevy_meadow_floor","Irish meadow ground source","Optional CC0 short-turf color from a 2 m meadow material; desktop also uses its native normal and occlusion/roughness maps. No change to ground classification, collision or vegetation.",false,Support.ANY,["--irish-tevy-meadow-floor"],["--no-irish-tevy-meadow-floor"],[],["res://assets/tevy_meadow_ground_v1/color_srgb.png"]),
			Definition.new(&"irish_meadow_phase_blend","Irish meadow • natural material variation","Native Forward+ only. Breaks visible repetitions of the existing CC0 2 m meadow PBR source using coherent world-space texture phases. Requires Irish meadow ground source; physical terrain and vegetation remain unchanged.",false,Support.FORWARD_PLUS,["--irish-meadow-phase-blend"],["--no-irish-meadow-phase-blend"],[],["res://assets/tevy_meadow_ground_v1/color_srgb.png","res://assets/tevy_meadow_ground_v1/normal_gl.png","res://assets/tevy_meadow_ground_v1/orm.png"]),
			Definition.new(&"irish_plush_sward","Irish meadow • plush near-camera grass","Native Forward+ only. Adds individually distributed short source-textured blades, with genuine measured tire contact flattening and recovery; existing terrain and vegetation remain intact.",false,Support.FORWARD_PLUS,["--irish-plush-sward"],["--no-irish-plush-sward"],[],["res://assets/irish_surface/grass_medium_01_color.png"]),
			Definition.new(&"irish_plush_fine_sward","Irish meadow • fine layered sward","Native optional finer short overlapping photographed source leaves and broad distance transition, requires the plush near grass source option. Physical contact and existing world unchanged.",false,Support.FORWARD_PLUS,["--irish-plush-fine-sward"],["--no-irish-plush-fine-sward"],[],["res://assets/irish_surface/grass_medium_02_color.png"]),
			Definition.new(&"irish_plush_lush_sward","Irish meadow • fresh photometric grass","Native dark dense grass floor and real photometric green blades with existing contact flattening. Requires both plush and fine vegetation options; explicit negative restores prior fine art.",false,Support.FORWARD_PLUS,["--irish-plush-lush-sward"],["--no-irish-plush-lush-sward"],[],["res://assets/irish_lush_ambientcg/grass001_color.jpg","res://assets/irish_lush_ambientcg/grass001_normal_gl.jpg","res://assets/irish_lush_ambientcg/grass001_orm.png","res://assets/irish_lush_ambientcg/foliage008_color.png","res://assets/irish_lush_ambientcg/foliage008_opacity.png","res://assets/irish_lush_ambientcg/foliage008_normal_gl.png","res://assets/irish_lush_ambientcg/foliage008_roughness.png","res://assets/irish_lush_ambientcg/foliage008_scattering.png"]),
			Definition.new(&"irish_sward_complementary_lod","Irish meadow • complementary grass layers","Native optional near-grass handoff: only dense actual class-0 lush root coverage fades overlapping legacy grass and turf. Other botanicals, bare patches, far vegetation and physics remain intact.",false,Support.FORWARD_PLUS,["--irish-sward-complementary-lod"],["--no-irish-sward-complementary-lod"],[],[]),
			Definition.new(&"irish_sward_interstitial_density","Irish meadow • dense near-field microblades","Native optional near-only nested world-root blade density using existing licensed photometric leaves and actual shared tread atlas. Requires complementary/lush/fine/plush; original roots and far vegetation remain unchanged.",false,Support.FORWARD_PLUS,["--irish-sward-interstitial-density"],["--no-irish-sward-interstitial-density"],[],[]),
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
		_effective[spec.id]=bool(_active[spec.id]) and (spec.id!=&"material_shard_tier" or bool(_active[&"surface_fx_textured"])) and (spec.id!=&"irish_meadow_phase_blend" or bool(_active[&"irish_tevy_meadow_floor"])) and (spec.id!=&"irish_plush_fine_sward" or bool(_active[&"irish_plush_sward"])) and (spec.id!=&"irish_plush_lush_sward" or (bool(_active[&"irish_plush_sward"]) and bool(_active[&"irish_plush_fine_sward"]))) and (spec.id!=&"irish_sward_complementary_lod" or (bool(_active[&"irish_plush_sward"]) and bool(_active[&"irish_plush_fine_sward"]) and bool(_active[&"irish_plush_lush_sward"]))) and (spec.id!=&"irish_sward_interstitial_density" or (bool(_active[&"irish_plush_sward"]) and bool(_active[&"irish_plush_fine_sward"]) and bool(_active[&"irish_plush_lush_sward"]) and bool(_active[&"irish_sward_complementary_lod"])))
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

static func unavailable_reason(id:StringName)->String:
	var spec:=find(id)
	if spec==null:return "Unknown feature"
	var web:=OS.has_feature("web")
	var renderer:=RenderingServer.get_current_rendering_method()
	var forward:=renderer=="forward_plus" or DisplayServer.get_name()=="headless"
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
	return requested(id,args,preferences) and (id!=&"material_shard_tier" or requested(&"surface_fx_textured",args,preferences)) and (id!=&"irish_meadow_phase_blend" or requested(&"irish_tevy_meadow_floor",args,preferences)) and (id!=&"irish_plush_fine_sward" or requested(&"irish_plush_sward",args,preferences)) and (id!=&"irish_plush_lush_sward" or (requested(&"irish_plush_sward",args,preferences) and requested(&"irish_plush_fine_sward",args,preferences))) and (id!=&"irish_sward_complementary_lod" or (requested(&"irish_plush_sward",args,preferences) and requested(&"irish_plush_fine_sward",args,preferences) and requested(&"irish_plush_lush_sward",args,preferences))) and (id!=&"irish_sward_interstitial_density" or (requested(&"irish_plush_sward",args,preferences) and requested(&"irish_plush_fine_sward",args,preferences) and requested(&"irish_plush_lush_sward",args,preferences) and requested(&"irish_sward_complementary_lod",args,preferences)))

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
	var dependency_blocked:bool=(id==&"material_shard_tier" and not _requested_from(&"surface_fx_textured",args,true,saved)) or (id==&"irish_meadow_phase_blend" and not _requested_from(&"irish_tevy_meadow_floor",args,true,saved)) or (id==&"irish_plush_fine_sward" and not _requested_from(&"irish_plush_sward",args,true,saved)) or (id==&"irish_plush_lush_sward" and (not _requested_from(&"irish_plush_sward",args,true,saved) or not _requested_from(&"irish_plush_fine_sward",args,true,saved))) or (id==&"irish_sward_complementary_lod" and (not _requested_from(&"irish_plush_sward",args,true,saved) or not _requested_from(&"irish_plush_fine_sward",args,true,saved) or not _requested_from(&"irish_plush_lush_sward",args,true,saved))) or (id==&"irish_sward_interstitial_density" and (not _requested_from(&"irish_plush_sward",args,true,saved) or not _requested_from(&"irish_plush_fine_sward",args,true,saved) or not _requested_from(&"irish_plush_lush_sward",args,true,saved) or not _requested_from(&"irish_sward_complementary_lod",args,true,saved)))
	var next_effective:bool=next_requested and not dependency_blocked
	var locked:bool=override is bool or _qa_baseline(args)
	var base_available:=reason.is_empty()
	if dependency_blocked and base_available and id==&"irish_sward_interstitial_density":reason="Enable Irish plush, fine, lush and complementary grass first • saved density choice retained"
	elif dependency_blocked and base_available and id==&"irish_sward_complementary_lod":reason="Enable Irish plush, fine and lush grass first • saved complementary choice retained"
	elif dependency_blocked and base_available:reason="Enable Irish plush and fine grass first • saved lush choice retained" if id==&"irish_plush_lush_sward" else ("Enable Irish plush near grass first • saved fine choice retained" if id==&"irish_plush_fine_sward" else ("Enable Irish meadow ground source first • saved variation choice is retained" if id==&"irish_meadow_phase_blend" else "Enable Textured surface and contact effects first • saved fragment choice is retained"))
	return {"id":String(id),"available":reason.is_empty(),"reason":reason,"default_on":spec.default_on,"persistent":persistent,"saved":stored,"session_requested":active,"runtime_effective":effective,"next_effective":next_effective,"dependency_blocked":dependency_blocked,"cli_locked":locked,"pending_restart":base_available and not locked and (stored!=active or effective!=next_effective),"apply":"next application startup"}

static func snapshot(saved:Dictionary)->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=status(spec.id,saved)
	return result
