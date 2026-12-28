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
const MINI_REVIEW_QUERY:Dictionary={
	&"bowling_rack_coherence_review":"bowling-rack-coherence-review",
	&"speed_intentional_launch_review":"speed-intentional-launch-review",
	&"derby_varied_terrain_review":"derby-varied-terrain-review",
	&"derby_safe_time_review":"derby-safe-time-review",
	&"ring_landing_goal_review":"ring-landing-goal-review",
	&"artist_chain_goals_review":"artist-chain-goals-review",
}
static var _mini_web_decisions:Dictionary={}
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
			Definition.new(&"stable_regional_ground_stream","Stable regional vegetation stream","Prefetches nearby ground ecology and avoids visible grass-root replacement around the tire on supported regional terrain.",false,Support.ANY,["--stable-regional-ground-stream"],["--legacy-ground-stream","--no-stable-regional-ground-stream"]),
			Definition.new(&"hud_motion_review","Cinematic HUD refinement","Optional compact and higher-contrast HUD, accurate speed readout and restrained motion. Comfort settings still apply.",false,Support.ANY,["--hud-motion-review"],["--no-hud-motion-review"]),
			Definition.new(&"real_carton_material","Source-textured cardboard","Real sourced cardboard albedo, normal and roughness on existing lightweight carton panels; original physics remains unchanged.",false,Support.ANY,["--real-carton-material"],["--no-real-carton-material"],[],["res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg","res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg","res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg","res://assets/carton_source/original_produce_ink.svg"]),
			Definition.new(&"bowling_rack_coherence_review","Bowling • coherent moving racks","Practice only, no local records. Keeps late moving pin racks physically separated until actual tire contact.",false,Support.ANY,["--bowling-rack-coherence-review"],["--no-bowling-rack-coherence-review"]),
			Definition.new(&"speed_intentional_launch_review","Speed Demon • intentional launch","Practice only, no local records. Aim at the alternating opening gate; the remaining physical course is unchanged.",false,Support.ANY,["--speed-intentional-launch-review"],["--no-speed-intentional-launch-review"]),
			Definition.new(&"derby_varied_terrain_review","Dizzy Derby • varied terrain","Practice only, no local records. Stage one has wider real rolling geometry and risk; independent of safe time.",false,Support.ANY,["--derby-varied-terrain-review"],["--no-derby-varied-terrain-review"]),
			Definition.new(&"derby_safe_time_review","Dizzy Derby • safe time goal","Practice only, no local records. Finish before the displayed time while staying safe; independent of terrain.",false,Support.ANY,["--derby-safe-time-review"],["--no-derby-safe-time-review"]),
			Definition.new(&"ring_landing_goal_review","Ring • land to advance","Practice only, no local records. A genuine pole landing advances; a miss retries the same stage.",false,Support.ANY,["--ring-landing-goal-review"],["--no-ring-landing-goal-review"]),
			Definition.new(&"artist_chain_goals_review","Chaos Artist • cascade goals","Practice only, no local records. Meet the displayed actual contact-chain count and depth to advance.",false,Support.ANY,["--artist-chain-goals-review"],["--no-artist-chain-goals-review"])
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
		_effective[spec.id]=bool(_active[spec.id]) and (spec.id!=&"material_shard_tier" or bool(_active[&"surface_fx_textured"]))
	_latched=true

static func _flag_matches(flag:String,args:PackedStringArray)->bool:
	if not flag.ends_with("="):return flag in args
	for arg in args:
		if arg.begins_with(flag):return true
	return false

# Mini-game helpers historically let either the explicit CLI or URL negative
# veto all positive requests. No preference write or scene reload here.
static func mini_review_override(id:StringName,args:PackedStringArray,web_positive:=false,web_negative:=false)->Variant:
	if not MINI_REVIEW_QUERY.has(id):return null
	var stem:String=MINI_REVIEW_QUERY[id]
	if "--no-"+stem in args or web_negative:return false
	if "--"+stem in args or web_positive:return true
	return null

static func _current_mini_web_decision(id:StringName)->Vector2i:
	if not OS.has_feature("web"):return Vector2i.ZERO
	if not _mini_web_decisions.has(id):
		var stem:String=MINI_REVIEW_QUERY[id]
		var positive:bool=JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s') === '1'"%stem)==true
		var negative:bool=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-%s') === '1'"%stem)==true
		_mini_web_decisions[id]=Vector2i(int(positive),int(negative))
	return _mini_web_decisions[id]

static func cli_decision(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args())->Variant:
	var spec:=find(id)
	if spec==null:return null
	if MINI_REVIEW_QUERY.has(id):
		var web:=_current_mini_web_decision(id) if args==OS.get_cmdline_user_args() else Vector2i.ZERO
		return mini_review_override(id,args,web.x==1,web.y==1)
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
	return requested(id,args,preferences) and (id!=&"material_shard_tier" or requested(&"surface_fx_textured",args,preferences))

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
	var dependency_blocked:bool=id==&"material_shard_tier" and not _requested_from(&"surface_fx_textured",args,true,saved)
	var next_effective:bool=next_requested and not dependency_blocked
	var locked:bool=override is bool or _qa_baseline(args)
	var base_available:=reason.is_empty()
	if dependency_blocked and base_available:reason="Enable Textured surface and contact effects first • saved fragment choice is retained"
	return {"id":String(id),"available":reason.is_empty(),"reason":reason,"default_on":spec.default_on,"persistent":persistent,"saved":stored,"session_requested":active,"runtime_effective":effective,"next_effective":next_effective,"dependency_blocked":dependency_blocked,"cli_locked":locked,"pending_restart":base_available and not locked and (stored!=active or effective!=next_effective),"apply":"next application startup"}

static func snapshot(saved:Dictionary)->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=status(spec.id,saved)
	return result
