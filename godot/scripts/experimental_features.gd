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
static var _latched:=false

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
			Definition.new(&"outdoor_contact_grade","Irish / Highland contact-grade lighting","Native SSAO and relative indirect-fill experiment; distinct from immediate contact shadows.",false,Support.FORWARD_PLUS,["--desktop-outdoor-contact-look"],["--no-desktop-outdoor-contact-look"])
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

static func requested(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args(),preferences:=true)->bool:
	var spec:=find(id)
	if spec==null:return false
	var explicit:Variant=cli_decision(id,args)
	# Existing CLI invocation semantics remain authoritative, including
	# explicit unsupported requests whose backend intentionally proves fallback.
	if explicit is bool:return explicit
	if not preferences or _qa_baseline(args):return spec.default_on
	if not unavailable_reason(id).is_empty():return false
	return bool(_session.get(String(id),spec.default_on))

# Constant-time read during a hot terrain or particle path. The current
# launch's CLI and saved choices are resolved once, before the game loads.
static func runtime_requested(id:StringName)->bool:
	return bool(_active.get(id,false)) if _latched else requested(id)

static func status(id:StringName,saved:Dictionary)->Dictionary:
	var spec:=find(id)
	if spec==null:return {}
	var reason:=unavailable_reason(id)
	var persistent:=not OS.has_feature("web") or OS.is_userfs_persistent()
	if not persistent and reason.is_empty():reason="Browser storage unavailable • restart-persistent choice disabled"
	var override:Variant=cli_decision(id)
	var stored:=bool(saved.get(String(id),spec.default_on))
	var active:=runtime_requested(id)
	var locked:bool=override is bool or _qa_baseline(OS.get_cmdline_user_args())
	return {"id":String(id),"available":reason.is_empty(),"reason":reason,"default_on":spec.default_on,"persistent":persistent,"saved":stored,"session_requested":active,"cli_locked":locked,"pending_restart":reason.is_empty() and not locked and stored!=active,"apply":"next application startup"}

static func snapshot(saved:Dictionary)->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=status(spec.id,saved)
	return result
