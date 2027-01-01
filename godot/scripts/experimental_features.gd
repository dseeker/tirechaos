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
			Definition.new(&"first_career_close_pair_review","First career impact • close pair and operator handoff","Optional camera-only actual target and tire framing, visible close pair followed by explicit same low handheld operator handoff. Original impact duration, physical bodies, scoring and clock stay unchanged; restart to change.",false,Support.ANY,["--first-career-close-pair-review"],["--no-first-career-close-pair-review"]),
			Definition.new(&"first_career_impact_feedback","First career impact • cinematic feedback","Optional short auto-director close orbit and existing material cue on the first meaningful newly scored direct solver prop hit for the child tire in Irish clean career. Manual camera, comfort, physics and normal scoring unchanged.",false,Support.ANY,["--first-career-impact-feedback"],["--no-first-career-impact-feedback"],[],[]),
			Definition.new(&"impact_physics_clock_review","Cinematics • physics-tick slow-motion clock","Optional clean-career automatic impact and wildlife slow-motion envelopes owned by the unscaled actual physics tick, with independent interpolated render camera. Original stock clock remains default; restart to change.",false,Support.ANY,["--impact-physics-clock-review"],["--no-impact-physics-clock-review"]),
			Definition.new(&"irish_deterministic_tire_deformation_review","Ireland • stable visual tire contact patches","Optional exact deterministic order of finite actual visual manifold inputs before deformation clustering. Original Jolt contact arrival and physical response retained. Restart to change.",false,Support.DESKTOP,["--irish-deterministic-tire-deformation-review"],["--no-irish-deterministic-tire-deformation-review"]),
			Definition.new(&"impact_fixed_space_gate_review","Cinematics • fixed-step Jolt space playback","Optional desktop clean-Ireland fixed-step Jolt slow motion: actual solver and gameplay steps are withheld together under a deterministic cinematic envelope. No global time-scale change or trajectory correction. Restart to change.",false,Support.DESKTOP,["--impact-fixed-space-gate-review"],["--no-impact-fixed-space-gate-review"]),
			Definition.new(&"irish_fixed_camera_presentation_review","Cinematics • fixed rig and interpolated view","Optional actual unscaled 120Hz Ireland camera rig with independent interpolated render-only Camera3D and physical lens. Requires fixed-space pacing; no simulation or score change. Restart to change.",false,Support.DESKTOP,["--irish-fixed-camera-presentation-review"],["--no-irish-fixed-camera-presentation-review"]),
			Definition.new(&"irish_living_meadow","Ireland • living meadow habitat","Optional close source grass, natural flower patches, tiny articulated butterflies and high scenic corvids. Existing physical wildlife and scoring stay unchanged.",false,Support.ANY,["--irish-living-meadow"],["--no-irish-living-meadow"],[],["res://assets/irish_surface/grass_medium_01.glb","res://assets/irish_surface/dandelion_01.glb","res://assets/irish_surface/shrub_03.glb","res://assets/models/upland_ground/grass_medium_02-near.glb","res://assets/models/upland_ground/grass_medium_01_padded_color.png","res://assets/models/upland_ground/grass_medium_02_padded_color.png","res://assets/models/hooded-crow.glb"]),
			Definition.new(&"irish_opening_fauna_habitat_review","Ireland • first meadow pollinator windows","Optional fixed-world actual source flowering patches and tiny butterflies around the ordinary launch geography plus a separate uncollidable source corvid pair. Requires living fauna; existing physical birds, animals, camera, launches and scoring unchanged.",false,Support.ANY,["--irish-opening-fauna-habitat-review"],["--no-irish-opening-fauna-habitat-review"]),
			Definition.new(&"irish_meadow_living_fauna_review","Ireland • living pollinator and corvid habitats","Optional actual flower-anchored individual butterflies and fixed-world scenic corvid flocks, original collidable wildlife unchanged.",false,Support.ANY,["--irish-meadow-living-fauna-review"],["--no-irish-meadow-living-fauna-review"]),
			Definition.new(&"irish_opengrass_art_calibration","Ireland • soft meadow leaf calibration","Optional broad naturally arched true-size turf blades, quieter seed heads, source-green tonal variation and world-root dither matched to actual OpenGrass density. Requires OpenGrass and Living Meadow; same fixed geometry count, original physics unchanged.",false,Support.ANY,["--irish-opengrass-art-calibration"],["--no-irish-opengrass-art-calibration"]),
			Definition.new(&"irish_opengrass_photoleaf_review","Ireland • phototextured leaf canopy light","Optional actual CC0 leaf atlas detail and corrected up-hemisphere foliage light, preserving source grass geometry and real solver tread. Requires calibrated OpenGrass art.",false,Support.ANY,["--irish-opengrass-photoleaf-review"],["--no-irish-opengrass-photoleaf-review"],[],["res://assets/irish_surface/grass_medium_01_color.png"]),
			Definition.new(&"irish_opengrass_actual_leaf_geometry_review","Ireland • actual source botanical leaf geometry","Optional intact original CC0 curved meadow leaf islands and full PBR atlas UV, replacing only rich-near supplemental blades; identical ground roots, density and scoring.",false,Support.ANY,["--irish-opengrass-actual-leaf-geometry-review"],["--no-irish-opengrass-actual-leaf-geometry-review"],[],["res://assets/irish_surface/actual_leaf_variants/actual_source_leaf_variants.glb","res://assets/irish_surface/grass_medium_01_color.png","res://assets/irish_surface/grass_medium_01_normal.jpg","res://assets/irish_surface/grass_medium_01_orm.jpg"]),
			Definition.new(&"irish_opengrass_original_base_turf_review","Ireland • actual original base pasture leaf geometry","Optional intact paired CC0 source grass forms replace only existing nearby generated base blade LOD0/1. Original exact root count, rank, ground and solver tread; no additional submitted root overlay. Distant generated LOD unchanged.",false,Support.ANY,["--irish-opengrass-original-base-turf-review"],["--no-irish-opengrass-original-base-turf-review"],[],["res://assets/irish_surface/understorey_leaf_pairs/actual_understorey_leaf_pairs.glb","res://assets/irish_surface/short_pasture_species/actual_short_pasture_species.glb"]),
			Definition.new(&"irish_opengrass_short_pasture_species_review","Ireland • mixed actual short pasture species","Optional intact narrow original CC0 leaf sources plus bounded actual photographed short tuft understorey. Original base and supplemental root ranks, terrain mask and solver tread unchanged.",false,Support.ANY,["--irish-opengrass-short-pasture-species-review"],["--no-irish-opengrass-short-pasture-species-review"],[],["res://assets/irish_surface/short_pasture_species/actual_short_pasture_species.glb","res://assets/irish_surface/grass_medium_02_color.png","res://assets/irish_surface/grass_medium_02_normal.jpg","res://assets/irish_surface/grass_medium_02_orm.jpg"]),
			Definition.new(&"irish_opengrass_rich_near_canopy_review","Ireland • rich near botanical leaf geometry","Optional additional real near stratified flexible curved leaf ribbons, original far root density unchanged. Requires actual source photoleaf and calibrated OpenGrass art.",false,Support.ANY,["--irish-opengrass-rich-near-canopy-review"],["--no-irish-opengrass-rich-near-canopy-review"]),
			Definition.new(&"irish_opengrass_contact_calibration","Ireland • calibrated turf load response","Optional visual grass compression distinguishes ordinary support, hard landings and large tire footprint pressure using the same real solver contact. Requires OpenGrass and Living Meadow; original physics unchanged.",false,Support.ANY,["--irish-opengrass-contact-calibration"],["--no-irish-opengrass-contact-calibration"]),
			Definition.new(&"irish_opengrass_renderer","Ireland • OpenGrass continuous turf","Optional fixed-quality MIT OpenGrass near turf with exact physical terrain support and solver-contact tread; replaces only qualifying visual turf. Requires Living Meadow; original physics and scores unchanged.",false,Support.ANY,["--irish-opengrass-renderer"],["--no-irish-opengrass-renderer"],[],["res://addons/open_grass/grass.gdshader","res://addons/open_grass/open_grass_3d.gd","res://scripts/irish_open_grass_adapter.gd"]),
			Definition.new(&"irish_lush_pasture","Ireland • true-scale dense pasture","Optional contiguous CC0 source lawn/flowers and real measured visual tread compression. Requires Living Meadow; original physics and scoring unchanged.",false,Support.ANY,["--irish-lush-pasture"],["--no-irish-lush-pasture"],[],["res://assets/models/irish_mosaic/lawn-tufts/lawn-tufts_lod1.glb","res://assets/models/irish_mosaic/lawn-tufts/lawn-tufts_lod2.glb","res://assets/models/irish_mosaic/wildflower-patch/wildflower-patch_lod2.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb"]),
			Definition.new(&"irish_pasture_render_detail","Ireland • calibrated close pasture","Optional source-to-ground calibrated leaf shading, actual high-detail source grass nearest camera and natural sparse dry-soil transition. Requires source pasture and Living Meadow; original physics and scores unchanged.",false,Support.ANY,["--irish-pasture-render-detail"],["--no-irish-pasture-render-detail"],[],["res://assets/models/irish_mosaic/lawn-tufts/lawn-tufts_lod0.glb","res://assets/terrain/short_grass_albedo.jpg","res://assets/irish_meadow_material/grass001_albedo.jpg"]),
			Definition.new(&"irish_habitat_mosaic","Ireland • contour habitat mosaic","Optional whole-route low flexible source coppice, meadow grasses and actual dry riparian banks. Requires Living Meadow; original physics and scoring unchanged.",false,Support.ANY,["--irish-habitat-mosaic"],["--no-irish-habitat-mosaic"],[],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb","res://assets/models/irish_mosaic/common-reed/common-reed_lod2.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb"]),
			Definition.new(&"irish_broad_field_habitat","Ireland • whole-map field silhouettes","Optional globally rooted connected source hedgerows, actual field-scale distant geometry and detailed dry-bank reeds. Requires contour habitat mosaic and Living Meadow; original physical bodies and scoring unchanged.",false,Support.ANY,["--irish-broad-field-habitat"],["--no-irish-broad-field-habitat"],[],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/irish_mosaic/common-reed/common-reed_lod1.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb"]),
			Definition.new(&"irish_field_patchwork_review","Ireland • connected working meadow field patchwork","Optional actual dry terrain-driven shared irregular field polygons and source low hedge junctions/openings, field-interior low meadow patches and greener dry banks. Requires dense habitat, broad mosaic and Living Meadow; original physics unchanged.",false,Support.ANY,["--irish-field-patchwork-review"],["--no-irish-field-patchwork-review"],[],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb"]),
			Definition.new(&"irish_mapped_hedge_canopy_review","Ireland • actual mapped full-width hedge canopy","Optional complementary low flexible source hazel crowns rooted in actual mapped class5 footprint; retains original mapped centerline and dry clearance. Requires actual mapped working fields.",false,Support.ANY,["--irish-mapped-hedge-canopy-review"],["--no-irish-mapped-hedge-canopy-review"]),
			Definition.new(&"irish_mapped_hedge_bridge_review","Ireland • actual low connected hedge foliage","Optional low flexible source branches between actual retained adjacent mapped class5 roots, verified dry footprint only. Original roots, open gates and physical bodies unchanged; explicit bounded geometry.",false,Support.ANY,["--irish-mapped-hedge-bridge-review"],["--no-irish-mapped-hedge-bridge-review"]),
			Definition.new(&"irish_mapped_hedge_source_detail_review","Ireland • actual source hedgerow foliage detail","Optional existing CC0 Hazel LOD1 true source geometry/atlas near and full original LOD2 leaf surface far on exact original mapped roots. Reports extra render geometry without losing any physical or habitat roots.",false,Support.ANY,["--irish-mapped-hedge-source-detail-review"],["--no-irish-mapped-hedge-source-detail-review"],[],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod1.glb","res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb"]),
			Definition.new(&"irish_mapped_field_pattern_review","Ireland • actual mapped working meadow fields","Optional real classified Wicklow field/hedge pattern translated 1:1, actual dry rooted source foliage, independent of physical map. Requires dense habitat, broad mosaic and Living Meadow; original physics unchanged.",false,Support.ANY,["--irish-mapped-field-pattern-review"],["--no-irish-mapped-field-pattern-review"],["res://assets/irish_field_patchwork/classes.bin","res://assets/irish_field_patchwork/hedge_roots.bin"],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb"]),
			Definition.new(&"irish_actual_riparian_margin_review","Ireland • actual irregular dry riparian meadow margin","Optional low flexible source sedges, grasses and sparse short reeds at all real current pond/brook/tributary banks, requires mapped field habitat. Original physics and vegetation retained.",false,Support.ANY,["--irish-actual-riparian-margin-review"],["--no-irish-actual-riparian-margin-review"]),
			Definition.new(&"irish_riparian_dense_margin_review","Ireland • dense source wetland foliage","Optional extra true dry shore sedges and flexible grasses with separate finite geometry capacity; exact old field roots, physical water and scoring unchanged.",false,Support.ANY,["--irish-riparian-dense-margin-review"],["--no-irish-riparian-dense-margin-review"]),
			Definition.new(&"irish_riparian_near_pond_review","Ireland • actual near pond floral shore","Optional actual genuine pond0 dry margin coverage outside the protected launch, retains real old field/shore rules and physical clearance. Requires actual riparian margin.",false,Support.ANY,["--irish-riparian-near-pond-review"],["--no-irish-riparian-near-pond-review"]),
			Definition.new(&"irish_satellite_field_macro_review","Ireland • aligned real satellite field colour","Optional cloud-screened, source-aligned relative field colour from Copernicus Sentinel-2 over actual safe grass. Preserves PBR geometry, physical surfaces, wet ground and sampler count. Requires mapped working fields and field material.",false,Support.ANY,["--irish-satellite-field-macro-review"],["--no-irish-satellite-field-macro-review"],["res://assets/irish_field_satellite/macro_rgba.bin"]),
			Definition.new(&"irish_satellite_probe_cache_review","Ireland • exact source-mask probe reuse","Optional invocation-local byte cache for identical actual 2.5m satellite dry-ground classification probes. Preserves source mask bytes, physical terrain, water, texture quality, scoring and original settings.",false,Support.ANY,["--irish-satellite-probe-cache-review"],["--no-irish-satellite-probe-cache-review"]),
			Definition.new(&"irish_field_material_review","Ireland • source field-scale turf materials","Optional actual mapped or authored meadow type blend with real metric turf normal and roughness. Requires whole-map meadow habitat and at least one active field pattern; leaves terrain and physical surfaces unchanged.",false,Support.ANY,["--irish-field-material-review"],["--no-irish-field-material-review"],[],["res://assets/irish_meadow_material/grass001_albedo.jpg","res://assets/irish_meadow_material/grass001_normal.jpg","res://assets/irish_meadow_material/grass001_orm.jpg"]),
			Definition.new(&"irish_field_height_probe_cache_review","Ireland • exact source field height reuse","Optional one-band Float64 cache for identical actual source height samples on the existing broad and near field-material atlas grids. Preserves every pixel, physical surfaces, settings and shader quality.",false,Support.ANY,["--irish-field-height-probe-cache-review"],["--no-irish-field-height-probe-cache-review"]),
			Definition.new(&"irish_field_material_distance_review","Ireland • stable field-scale distance detail","Optional distance-aware field PBR detail; retains existing distant source mip stability and smoothly fades nearby field type contrast beyond the useful physical turf scale. Requires actual source field materials.",false,Support.ANY,["--irish-field-material-distance-review"],["--no-irish-field-material-distance-review"]),
			Definition.new(&"irish_dense_habitat_corridors","Ireland • continuous hedge and riparian banks","Optional denser naturally connected short flexible source hazel and actual sedge/reed margins, preserving real dry roots and open gaps. Requires whole-map field silhouettes, mosaic and Living Meadow.",false,Support.ANY,["--irish-dense-habitat-corridors"],["--no-irish-dense-habitat-corridors"],[],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb","res://assets/models/irish_mosaic/common-reed/common-reed_lod1.glb"]),
			Definition.new(&"irish_physical_woodland_corridors","Ireland • physical mature woodland","Optional real source mature woodland groups with actual wood colliders registered at READY; source terrain, targets and scoring retained. Restart to change.",false,Support.ANY,["--irish-physical-woodland-corridors"],["--no-irish-physical-woodland-corridors"],[],["res://assets/models/upland_mature/silver-birch/silver-birch_lod1.glb","res://assets/models/upland_mature/silver-birch/silver-birch_lod2.glb"]),
			Definition.new(&"stable_regional_ground_stream","Stable regional vegetation stream","Prefetches nearby ground ecology and avoids visible grass-root replacement around the tire on supported regional terrain.",false,Support.ANY,["--stable-regional-ground-stream"],["--legacy-ground-stream","--no-stable-regional-ground-stream"]),
			Definition.new(&"hud_motion_review","Cinematic HUD refinement","Optional compact and higher-contrast HUD, accurate speed readout and restrained motion. Comfort settings still apply.",false,Support.ANY,["--hud-motion-review"],["--no-hud-motion-review"]),
			Definition.new(&"irish_starter_carton_art_review","Ireland • weathered folded produce carton art","Optional real photo PBR on existing metric cardboard panels, muted original produce ink, thin fluted edges and visual-only released nicks. Exact rigid shapes, masses, motion and score remain unchanged. Restart to change.",false,Support.DESKTOP,["--irish-starter-carton-art-review"],["--no-irish-starter-carton-art-review"],[],["res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg","res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg","res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg","res://assets/carton_source/irish_folded_produce_ink.svg","res://assets/carton_source/original_produce_ink.svg"]),
			Definition.new(&"real_carton_material","Source-textured cardboard","Real sourced cardboard albedo, normal and roughness on existing lightweight carton panels; original physics remains unchanged.",false,Support.ANY,["--real-carton-material"],["--no-real-carton-material"],[],["res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg","res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg","res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg","res://assets/carton_source/original_produce_ink.svg"]),
			Definition.new(&"career_mission_readout_review","Career • explicit stage and bonus objectives","Optional actual score and verified hit condition readout, distinguishes bonus objective and explains terminal shortfall. No scoring, progression, attempt, or physics changes.",false,Support.ANY,["--career-mission-readout-review"],["--no-career-mission-readout-review"]),
			Definition.new(&"career_impact_readout_review","Career • meaningful impact units","Adaptive J/kJ tire kinetic energy and N/kN average impact load readouts. Presentation only; existing solver, score, estimates and controls unchanged.",false,Support.ANY,["--career-impact-readout-review"],["--no-career-impact-readout-review"]),
			Definition.new(&"career_desktop_navigation_clarity_review","Career / Exploration • clear menu and navigation hints","Optional native desktop actual Modes button opens the persistent Main Menu, accurate G Garage/Map and F8 Menu shortcuts, concise launch hints and F7 reserved for existing local GPU capture. No gameplay or camera changes.",false,Support.DESKTOP,["--career-desktop-navigation-clarity-review"],["--no-career-desktop-navigation-clarity-review"]),
			Definition.new(&"career_desktop_compact_dock_review","Career • compact wide desktop launch dock","Optional native wide READY layout uses the same original aim, power and action controls in two interactive rows; retains at least 44 physical-pixel targets and restores stock/short/touch layout. No gameplay or camera changes.",false,Support.DESKTOP,["--career-desktop-compact-dock-review"],["--no-career-desktop-compact-dock-review"]),
			Definition.new(&"career_launch_instrument","Career / Exploration • interactive launch instrument","Replace duplicate READY gauges and sliders with one true aim/power panel in career and Free Exploration. Original launch, placement, timing and tire physics remain unchanged.",false,Support.ANY,["--career-launch-instrument"],["--no-career-launch-instrument"]),
			Definition.new(&"career_stock_compact_ready","Career • compact original launch controls","Reflow original stock aim/power sliders at narrow widths. Interactive instrument takes priority if both are requested.",false,Support.ANY,["--career-stock-compact-ready"],["--no-career-stock-compact-ready"]),
			Definition.new(&"skate_handheld_review","Skate camera • grounded handheld","Optional collision-safe crouching operator with real lag, ground-biased framing and restrained handheld motion. Comfort and saved OFF respected.",false,Support.ANY,["--skate-handheld-review"],["--no-skate-handheld-review"]),
			Definition.new(&"skate_standoff_review","Skate camera • common operator standoff","Optional 2.35m ordinary-tire physical standoff, only with grounded handheld enabled. Same fixed eye, lens, operator lag and large-carcass safety; no tire/terrain-specific scale.",false,Support.ANY,["--skate-standoff-review"],["--no-skate-standoff-review"]),
			Definition.new(&"skate_minimum_oversize_fit_review","Skate camera • minimum physical intermediate fit","Optional conservative enclosing-volume fit for intermediate oversized tires. Uses actual low eye, scene clearance and bounded lens envelope; original largest-tire safety unchanged. Requires close action operator; restart to change.",false,Support.ANY,["--skate-minimum-oversize-fit-review"],["--no-skate-minimum-oversize-fit-review"]),
			Definition.new(&"skate_intimate_mount_review","Skate camera • close action operator","Optional common 1.85m physical standoff for ordinary tires, same .68m eye, 18mm optics, lag and sweeps. Oversized physical clearance unchanged. Requires common standoff; restart to change.",false,Support.ANY,["--skate-intimate-mount-review"],["--no-skate-intimate-mount-review"]),
			Definition.new(&"skate_ready_operator_review","Skate camera • ready operator","Optional same grounded handheld operator before ordinary career launch, with actual aim heading and continuous rig handoff. Constant physical eye, original tire physics/score and manual camera controls retained. Requires handheld Skate; restart to change.",false,Support.ANY,["--skate-ready-operator-review"],["--no-skate-ready-operator-review"]),
			Definition.new(&"skate_ready_hud_clearance_review","Skate camera • clear navigation controls","Optional projected actual tire clearance for Main Menu and Explore Map buttons. Preserves fixed physical camera, same touch/focus targets, and all launch physics. Requires READY operator; restart to change.",false,Support.ANY,["--skate-ready-hud-clearance-review"],["--no-skate-ready-hud-clearance-review"]),
			Definition.new(&"skate_short_hero_return_review","Skate camera • short detail shot grounded return","Optional late automatic short HERO water/detail camera pre-ease using the same physical grounded operator. Original shot timer, event and physics unchanged; manual and full impact cinematic cameras unchanged.",false,Support.ANY,["--skate-short-hero-return-review"],["--no-skate-short-hero-return-review"]),
			Definition.new(&"skate_all_impact_return_review","Skate camera • every automatic impact returns to operator","Optional same safe grounded handheld mount after subsequent automatic career impact orbits, with actual lower-view terrain rays guiding alternate safe mount. Preserves first paired cue and impact timing/physics.",false,Support.ANY,["--skate-all-impact-return-review"],["--no-skate-all-impact-return-review"]),
			Definition.new(&"skate_airborne_frame_review","Skate camera • actual airborne framing safety","Optional physical vertical envelope clearance at fixed low eye and wide lens. Temporarily retreats only when airborne/descending ordinary tire cannot fit bounded pitch; gentle bounded edge pan, no tier normalization.",false,Support.ANY,["--skate-airborne-frame-review"],["--no-skate-airborne-frame-review"]),
			Definition.new(&"skate_reachable_return_review","Skate camera • reachable low return","Optional real polar arc and running sphere preflight for low legacy impact return; retains actual operator azimuth while original mount obstructed. No camera height normalization or gameplay changes.",false,Support.ANY,["--skate-reachable-return-review"],["--no-skate-reachable-return-review"]),
			Definition.new(&"skate_swept_sidestep_review","Skate camera • swept obstacle sidestep","Optional bounded physical tangent when the ordinary running operator sphere cannot advance around a ramp or bank. Preserves camera eye spring and every collision/ground check; no tire/score changes.",false,Support.ANY,["--skate-swept-sidestep-review"],["--no-skate-swept-sidestep-review"]),
			Definition.new(&"trial_run_hud_review","Trials • clear-view live telemetry","Optional compact lower-side live speed, peak, objective and camera telemetry; existing aim, result, score and navigation remain.",false,Support.ANY,["--trial-run-hud-review"],["--no-trial-run-hud-review"]),
			Definition.new(&"ring_compact_loft_hud","Ring Toss • compact loft controls","Reflow existing manual Ring Toss loft controls below the power meter at narrow logical widths; stock controls and score retained.",false,Support.ANY,["--ring-compact-loft-hud"],["--no-ring-compact-loft-hud"]),
			Definition.new(&"irish_opening_habitat_review","Ireland • whole-map meadow habitat","Source-green metric PBR ground, terrain-responsive moisture and actual exposed soil. Existing geometry, surface physics and scoring unchanged; restart to change.",false,Support.ANY,["--irish-opening-habitat-review","--irish-meadow-habitat-art"],["--no-irish-opening-habitat-review","--no-irish-meadow-habitat-art"],[],["res://assets/irish_meadow_material/grass001_albedo.jpg","res://assets/irish_meadow_material/grass001_normal.jpg","res://assets/irish_meadow_material/grass001_orm.jpg"]),
			Definition.new(&"irish_meadow_distance_habitat_review","Ireland • natural distant pasture","Continuously reduce far periodic exposed-earth contrast using the shared natural habitat field. Exact close physical dirt and actual wet beds/banks retained. Requires whole-map meadow habitat; restart to change.",false,Support.ANY,["--irish-meadow-distance-habitat-review"],["--no-irish-meadow-distance-habitat-review"]),
			Definition.new(&"irish_meadow_wetbed_review","Ireland • physical wetbed sediment","Real metric mud and stone PBR on actual submerged terrain only. Requires rolling meadow, whole-map habitat and exact wetland visual LOD; dry ground and physics unchanged. Restart to change.",false,Support.ANY,["--irish-meadow-wetbed-review"],["--no-irish-meadow-wetbed-review"],[],["res://assets/terrain/highland_survey/wet_mud_albedo.jpg","res://assets/terrain/highland_survey/wet_mud_normal.jpg","res://assets/terrain/highland_survey/wet_mud_orm.jpg"]),
			Definition.new(&"irish_meadow_bank_surface_review","Ireland • natural damp bank material","Optional narrow actual shoreline damp turf and limited exposed sediment transition; real water geometry, wetbed, collisions and scoring unchanged.",false,Support.ANY,["--irish-meadow-bank-surface-review"],["--no-irish-meadow-bank-surface-review"]),
			Definition.new(&"irish_meadow_bank_eligibility_review","Ireland • physical wet-neighbour bank mask","Optional conservative local dry bank material eligibility from live physical water geometry. No new asset, sampler or collision changes.",false,Support.ANY,["--irish-meadow-bank-eligibility-review"],["--no-irish-meadow-bank-eligibility-review"]),
			Definition.new(&"irish_meadow_daylight_review","Ireland • meadow daylight","Separate neutral daylight and lighter natural aerial haze, retaining actual HDR panorama and solar direction. Restart to change.",false,Support.ANY,["--irish-meadow-daylight-review"],["--no-irish-meadow-daylight-review"]),
			Definition.new(&"irish_natural_film_lighting_review","Ireland • natural cinematic daylight","Optional native Forward+ actual HDR sky/direct balance and AgX pre-tone film contrast. Preserves source panorama, camera, geometry and quality. Restart to change.",false,Support.FORWARD_PLUS,["--irish-natural-film-lighting-review"],["--no-irish-natural-film-lighting-review"]),
			Definition.new(&"irish_neutral_film_lighting_review","Ireland • neutral film daylight","Optional native neutral daylight and restrained HDR tone curve, preserving real photographed sky, source solar angle, quality and gameplay.",false,Support.FORWARD_PLUS,["--irish-neutral-film-lighting-review"],["--no-irish-neutral-film-lighting-review"]),
			Definition.new(&"irish_natural_turf_color_review","Ireland • natural source turf reflectance","Optional restrained actual mapped dry grass reflectance calibration. Protects exposed soil, wet beds, damp banks, distant apron and all physics.",false,Support.FORWARD_PLUS,["--irish-natural-turf-color-review"],["--no-irish-natural-turf-color-review"]),
			Definition.new(&"irish_turf_relief_review","Ireland • close native source height relief","Optional native view-dependent dry-grass micro relief from exact Grass001/005 CC0 source displacement maps. Existing geometry, wet substrate, scores, camera and Web remain unchanged.",false,Support.FORWARD_PLUS,["--irish-turf-relief-review"],["--no-irish-turf-relief-review"],[],["res://assets/irish_turf_relief/grass001_height.jpg","res://assets/irish_turf_relief/grass005_height.jpg"]),
			Definition.new(&"irish_natural_leaf_color_review","Ireland • natural pasture leaf colour","Optional measured source pasture leaf colour and thin leaf transmission; no geometry, contact or density changes.",false,Support.FORWARD_PLUS,["--irish-natural-leaf-color-review"],["--no-irish-natural-leaf-color-review"]),
			Definition.new(&"irish_ticknock_daylight_review","Ireland • photographed cool Irish daylight","Optional native actual Ticknock cloud opening and source sky radiance. Preserves true terrain, current camera and quality; clear afternoon overrides this optional weather source.",false,Support.FORWARD_PLUS,["--irish-ticknock-daylight-review"],["--no-irish-ticknock-daylight-review"],[],["res://assets/skies/ticknock_04_directional_sky_v3.hdr"]),
			Definition.new(&"irish_clear_distance_fog_review","Ireland • clear distant field visibility","Optional native Forward+ lighter distance haze in ordinary regional Irish meadow daylight only. Retains physical terrain, light, exposure, fog colour and all gameplay. Requires meadow daylight; restart to change.",false,Support.FORWARD_PLUS,["--irish-clear-distance-fog-review"],["--no-irish-clear-distance-fog-review"]),
			Definition.new(&"irish_meadow_afternoon_review","Ireland • clear afternoon sunlight","Optional real low-sun clear sky, matched direct source and reflections, stronger ridge contrast. Native-only review; original cloud-rich sky remains default. Restart to change.",false,Support.DESKTOP,["--irish-meadow-afternoon-review"],["--no-irish-meadow-afternoon-review"],[],["res://assets/skies/rustig_koppie_puresky.hdr"]),
			Definition.new(&"irish_actual_dingle_c_review","Ireland • coherent actual west Dingle bare-earth terrain","Optional actual official OPW 2m native bare-earth geometry and mapped classes at unchanged source elevations. Old unrelated scenery is not transplanted; restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-review"],["--no-irish-actual-dingle-c-review"],["res://assets/elevation/irish_dingle_c/manifest.json"]),
			Definition.new(&"irish_dingle_c_fixed_camera_review","Ireland • coherent Dingle fixed camera","Optional fixed-step physical cinematic playback and independently interpolated camera for active, verified Dingle C terrain only. Existing staged Ireland and all other modes unchanged. Restart to change.",false,Support.DESKTOP,["--irish-dingle-c-fixed-camera-review"],["--no-irish-dingle-c-fixed-camera-review"]),
			Definition.new(&"irish_actual_dingle_c_visual_normals","Ireland • coherent actual source visual normals","Optional true native2m source gradient shared by actual C physical visual mesh, LOD connectors and same geographic apron. Existing physical normal, collider and all gameplay unchanged.",false,Support.DESKTOP,["--irish-actual-dingle-c-visual-normals"],["--no-irish-actual-dingle-c-visual-normals"],["res://assets/elevation/irish_dingle_c_visual_normals/manifest.json"]),
			Definition.new(&"irish_actual_dingle_c_wide_vista","Ireland • actual wider west Dingle skyline","Optional real geographic GLO30 exterior visual-only terrain and matching WBM categories. Existing physical source/terrain unchanged; restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-wide-vista"],["--no-irish-actual-dingle-c-wide-vista"],["res://assets/elevation/irish_dingle_c_wide_vista/manifest.json"]),
			Definition.new(&"irish_actual_dingle_c_exterior_hedges_review","Ireland • actual C geographic exterior hedgerows","Optional real land-cover source far-only hedgerow and treeline canopy, actual source footprint and ground, no new physical bodies. Requires actual C source and installed geographic wide vista; restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-exterior-hedges-review"],["--no-irish-actual-dingle-c-exterior-hedges-review"],["res://assets/elevation/irish_dingle_c_exterior_hedge_source/SOURCE-PLAN.json","res://assets/elevation/irish_dingle_c_exterior_hedge_source/hedge-segments.00.bin","res://assets/elevation/irish_dingle_c_exterior_hedge_source/hedge-segments.01.bin","res://assets/elevation/irish_dingle_c_exterior_hedge_source/hedge-segments.02.bin","res://assets/elevation/irish_dingle_c_exterior_hedge_source/hedge-segments.03.bin","res://assets/elevation/irish_dingle_c_exterior_hedge_source/hedge-segments.04.bin"],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb"]),
			Definition.new(&"irish_actual_dingle_c_apron_art_review","Ireland • actual C geographic exterior material","Optional Forward+ existing geographic NLC and relative Sentinel source on the visual-only actual C apron, shared official WBM and original farther fallback. Requires actual C source material and wide vista; terrain, water and collisions unchanged. Restart to change.",false,Support.FORWARD_PLUS,["--irish-actual-dingle-c-apron-art-review"],["--no-irish-actual-dingle-c-apron-art-review"],["res://assets/elevation/irish_dingle_c_apron_art/apron_class_oid.bin","res://assets/elevation/irish_dingle_c_apron_art/apron_macro_rgba.bin","res://assets/elevation/irish_dingle_c_apron_art/SOURCE-MANIFEST.json"],["res://shaders/irish_dingle_c_apron_art.gdshader"]),
			Definition.new(&"irish_actual_dingle_c_daylight_review","Ireland • coherent C clear-air source daylight","Optional native clear-air fog-only visibility design for coherent actual Dingle C only. Preserves existing photographed sky, sun direction/diameter/lux, exposure and quality. Restart to change.",false,Support.FORWARD_PLUS,["--irish-actual-dingle-c-daylight-review"],["--no-irish-actual-dingle-c-daylight-review"],[],["res://assets/skies/sunflowers_puresky.hdr","res://shaders/outdoor_sky.gdshader","res://shaders/irish_regional_sky.gdshader"]),
			Definition.new(&"irish_dingle_c_impact_dust_gust_review","Ireland • grounded impact dust gust","Replace the visible perfect white impact ring with the existing tinted, broken dust gust only on active coherent Dingle C terrain. Particle counts, chip/streak mesh, physical fragments and camera unchanged. Restart to change.",false,Support.DESKTOP,["--irish-dingle-c-impact-dust-gust-review"],["--no-irish-dingle-c-impact-dust-gust-review"]),
			Definition.new(&"irish_actual_dingle_c_authored_ponds","Ireland • authored seasonal Dingle depression pools","Optional authored water levels in two actual closed source depressions; not mapped or measured ponds. Requires coherent source terrain; restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-authored-ponds"],["--no-irish-actual-dingle-c-authored-ponds"]),
			Definition.new(&"irish_actual_dingle_c_habitat_review","Ireland • actual C geographic habitat source","Optional exact actual C mapped polygon IDs and aligned grass spectral source. No foreign map or physical terrain edits. Restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-habitat-review"],["--no-irish-actual-dingle-c-habitat-review"],["res://assets/elevation/irish_dingle_c_habitat/source_polygon_ids.bin","res://assets/elevation/irish_dingle_c_habitat/source_macro_rgba.bin","res://assets/elevation/irish_dingle_c_habitat/SOURCE-MANIFEST.json"]),
			Definition.new(&"irish_actual_dingle_c_material_review","Ireland • coherent Dingle source surface","Optional Forward+ metric photographic PBR and aligned actual Dingle field reflectance. Requires actual source habitat; real tire and water geometry unchanged. No foreign atlas. Restart to change.",false,Support.FORWARD_PLUS,["--irish-actual-dingle-c-material-review"],["--no-irish-actual-dingle-c-material-review"],[],["res://shaders/irish_dingle_c_surface_material.gdshader","res://assets/terrain/short_grass_albedo.jpg","res://assets/terrain/short_grass_normal.jpg","res://assets/terrain/short_grass_roughness.jpg","res://assets/irish_meadow_material/grass001_albedo.jpg","res://assets/irish_meadow_material/grass001_normal.jpg","res://assets/irish_meadow_material/grass001_orm.jpg","res://assets/irish_surface/sparse_grass_albedo.jpg","res://assets/irish_surface/sparse_grass_normal.jpg","res://assets/irish_surface/sparse_grass_orm.jpg","res://assets/irish_surface/grass_path_3_albedo.jpg","res://assets/irish_surface/grass_path_3_normal.jpg","res://assets/irish_surface/grass_path_3_orm.jpg","res://assets/terrain/rock_ground_albedo.jpg","res://assets/terrain/rock_ground_normal.jpg","res://assets/terrain/rock_ground_roughness.jpg","res://assets/terrain/highland_survey/wet_mud_albedo.jpg","res://assets/terrain/highland_survey/wet_mud_normal.jpg","res://assets/terrain/highland_survey/wet_mud_orm.jpg"]),
			Definition.new(&"irish_actual_dingle_c_low_flora_review","Ireland • actual C flexible low flora","Optional real source landscape grass, flower and sedge geometry on exact mapped native grass ownership. Fixed geographic roots and real supported tread observer; no collisionless mature trees. Restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-low-flora-review"],["--no-irish-actual-dingle-c-low-flora-review"],[],["res://assets/models/irish_mosaic/lawn-tufts/lawn-tufts_lod1.glb","res://assets/models/irish_mosaic/meadow-grass-patch/meadow-grass-patch_lod2.glb","res://assets/models/irish_mosaic/wildflower-patch/wildflower-patch_lod2.glb","res://assets/models/irish_mosaic/sedge-tuft/sedge-tuft_lod2.glb","res://shaders/irish_lush_pasture.gdshader"]),
			Definition.new(&"irish_actual_dingle_c_photo_sward_review","Ireland • individual photographic source grass","Optional actual photo-source small leaf geometry and global continuous geographic meadow coverage. Actual physical ground/tread retained. Restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-photo-sward-review"],["--no-irish-actual-dingle-c-photo-sward-review"],["res://assets/elevation/irish_dingle_c_photo_sward/SOURCE-MANIFEST.json"],["res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-rgba.png","res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-normal-512.png","res://shaders/irish_dingle_c_photo_sward.gdshader"]),
			Definition.new(&"irish_actual_dingle_c_living_fauna_review","Ireland • actual C scenic living meadow","Optional source-geographic animated corvid and pollinator territories tied to actual C grass and flower source. Scenic only; real physical aerial hits remain separate. Restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-living-fauna-review"],["--no-irish-actual-dingle-c-living-fauna-review"],["res://assets/elevation/irish_dingle_c_habitat/LIVING-FAUNA-SOURCE.json"],["res://assets/models/hooded-crow.glb"]),
			Definition.new(&"irish_starter_terrain_review","Ireland • rolling starter terrain","Optional desktop physical opening relief: gentle branching grass swales, asymmetric banks and natural knolls. Existing tire physics and score rules retained; restart to change.",false,Support.DESKTOP,["--irish-starter-terrain-review"],["--no-irish-starter-terrain-review"]),
			Definition.new(&"irish_yielding_props_review","Irish Meadows • yielding starter props","Use distinct low finite wood, pail, fruit and stone recipes in approved starter sites. Existing tire physics and score rules retained; restart to change.",false,Support.DESKTOP,["--irish-yielding-props-review"],["--no-irish-yielding-props-review"],[],["res://assets/models/photogrammetry_detail/rock_09.glb"]),
			Definition.new(&"irish_carton_solver_queue_review","Ireland • authoritative carton solver evidence","Optional ordinary Ireland fixed-step direct carton source witnesses from both real rigid bodies, deduplicated at actual active tick. Existing seam yield and physical fragment rules retained; restart to change.",false,Support.DESKTOP,["--irish-carton-solver-queue-review"],["--no-irish-carton-solver-queue-review"]),
			Definition.new(&"irish_starter_source_props","Ireland • varied scanned yard objects","Optional actual CC0 source empty enamel cups and side-resting watering cans in peripheral starter pockets; requires yielding props review. Restart to change.",false,Support.DESKTOP,["--irish-starter-source-props"],["--no-irish-starter-source-props"],[],["res://assets/models/irish_starter_source_props/football/football_lod1.glb","res://assets/models/irish_starter_source_props/enamel-tin-cup/enamel-tin-cup_lod1.glb","res://assets/models/irish_starter_source_props/takeaway-coffee-cup/takeaway-coffee-cup_lod1.glb","res://assets/models/irish_starter_source_props/green-plastic-watering-can/green-plastic-watering-can_lod1.glb"]),
			Definition.new(&"irish_galvanized_bucket_review","Ireland • real metric galvanized bucket recipe","Optional actual unscaled CC0 weathered steel bucket source recipe at physically referenced .95kg. No live placement until independently qualified; restart to change.",false,Support.DESKTOP,["--irish-galvanized-bucket-review"],["--no-irish-galvanized-bucket-review"],[],["res://assets/models/irish_authentic_farm_props/metal-bucket/metal-bucket_lod1.glb"]),
			Definition.new(&"irish_authentic_farm_props_art_review","Ireland • authentic orchard/plastic prop art","Cosmetic unscaled actual CC0 red apple and muted weathered small plastic pail appearance; exact existing collision, material role, mass and scoring retained. Restart to change.",false,Support.DESKTOP,["--irish-authentic-farm-props-art-review"],["--no-irish-authentic-farm-props-art-review"],[],["res://assets/models/irish_authentic_farm_props/red-apple/red-apple_lod1.glb"]),
			Definition.new(&"irish_rolling_meadows","Ireland • rolling meadow landscape","Optional whole-map physical hills, asymmetric contours and shallow streams/ponds through the regional Irish descent. Existing starter terrain and score rules retained; restart to change.",false,Support.ANY,["--irish-rolling-meadows"],["--no-irish-rolling-meadows"]),
			Definition.new(&"irish_meadow_natural_banks","Ireland • natural irregular banks","Optional physically aligned pond bays, asymmetric brook pools and shallow irregular wetland edges. Requires rolling meadow landscape; restart to change.",false,Support.ANY,["--irish-meadow-natural-banks"],["--no-irish-meadow-natural-banks"]),
			Definition.new(&"irish_lower_brook_meander","Ireland • natural lower brook meander","Optional real-field-following lower reach and shallow terminal marsh; canonical terrain and water, requires natural pools and riffles and verified OPW field relief. Restart to change.",false,Support.ANY,["--irish-lower-brook-meander"],["--no-irish-lower-brook-meander"]),
			Definition.new(&"irish_meadow_bank_landforms","Ireland • natural cut banks and exposed bars","Optional source-informed dry sculpted river shoulders across all unguarded reaches. Actual terrain only, preserves wet core and exact established fords. Restart to change.",false,Support.ANY,["--irish-meadow-bank-landforms"],["--no-irish-meadow-bank-landforms"]),
			Definition.new(&"irish_meadow_tributary","Ireland • flowing lower meadow tributary","Optional source-informed shallow fordable rill joining the lower brook. Actual terrain, water routing and mesh; requires lower brook. Restart to change.",false,Support.ANY,["--irish-meadow-tributary"],["--no-irish-meadow-tributary"]),
			Definition.new(&"irish_meadow_pool_riffle","Ireland • natural brook pools and riffles","Optional varying asymmetric channel widths and shallow inside-bank shelves from actual authored stream bend and grade. Requires natural banks; restart to change.",false,Support.ANY,["--irish-meadow-pool-riffle"],["--no-irish-meadow-pool-riffle"]),
			Definition.new(&"irish_opw_field_relief","Ireland • real Irish field elevation","Optional 1:1 horizontal OPW bare-earth LiDAR field composite in the central grass landscape, with exact protected opening and water; requires rolling meadows. Restart to change.",false,Support.ANY,["--irish-opw-field-relief"],["--no-irish-opw-field-relief"],[],["res://assets/elevation/irish_opw_fields/suir_a.tres","res://assets/elevation/irish_opw_fields/suir_b.tres","res://assets/elevation/irish_opw_fields/suir_c.tres","res://assets/elevation/irish_opw_fields/west_e.tres","res://assets/elevation/irish_opw_fields/donegal_f.tres"]),
			Definition.new(&"irish_near_meadow_landforms","Ireland • near source meadow shoulders","Optional actual native-source-derived asymmetric first-view hills, meadow folds and central rolling saddle. Exact launch crown, water; requires source OPW and starter terrain. Restart to change.",false,Support.ANY,["--irish-near-meadow-landforms"],["--no-irish-near-meadow-landforms"]),
			Definition.new(&"irish_early_meadow_district","Ireland • real-source early meadow district","Optional distinct actual OPW 2m crest, hollow and pasture shapes that replace local repetitive relief. Existing launch crown, x160 seam and water unchanged. Requires starter and OPW relief; restart to change.",false,Support.ANY,["--irish-early-meadow-district"],["--no-irish-early-meadow-district"],[],["res://assets/elevation/irish_opw_fields/suir_a.tres","res://assets/elevation/irish_opw_fields/suir_b.tres","res://assets/elevation/irish_opw_fields/west_e.tres","res://assets/elevation/irish_opw_fields/donegal_f.tres"]),
			Definition.new(&"irish_early_meadow_energy_review","Ireland • gentle early pasture source envelope","Optional whole inner pasture vertical source adaptation for gentler physical climbs. Retains actual high flank terrain and all existing launch/water. Requires early real-source district; restart to change.",false,Support.ANY,["--irish-early-meadow-energy-review"],["--no-irish-early-meadow-energy-review"],[],["res://assets/elevation/irish_opw_fields/suir_a.tres","res://assets/elevation/irish_opw_fields/suir_b.tres","res://assets/elevation/irish_opw_fields/west_e.tres","res://assets/elevation/irish_opw_fields/donegal_f.tres"]),
			Definition.new(&"irish_broad_meadow_landforms","Ireland • broad real-source rolling landscape","Optional coherent Dingle source crests and field hollows with exact protected opening collision tiles and water. Existing OPW detail remains; requires Irish starter and real field relief. Restart to change.",false,Support.ANY,["--irish-broad-meadow-landforms"],["--no-irish-broad-meadow-landforms"],[],["res://assets/elevation/irish_dingle_apron/dingle_apron.tres"]),
			Definition.new(&"irish_broad_meadow_saddles","Ireland • gentle broad pasture saddles","Optional geographically bounded actual Dingle source crests and broad natural saddles with moderated first-field grade. Preserves native OPW relief, launch, water and saved choices. Requires broad meadow; restart to change.",false,Support.ANY,["--irish-broad-meadow-saddles"],["--no-irish-broad-meadow-saddles"],[],["res://assets/elevation/irish_dingle_apron/dingle_apron.tres"]),
			Definition.new(&"irish_glacial_meadow_relief","Ireland • rolling glacial-style meadow knolls","Optional three varied native-source-derived knolls and saddles in independent playable dry fields. Shared physical/rendered terrain; requires real OPW fields. Restart to change.",false,Support.ANY,["--irish-glacial-meadow-relief"],["--no-irish-glacial-meadow-relief"]),
			Definition.new(&"irish_far_geomorphology","Ireland • distinct far and flank landscapes","Optional real-source-derived nonperiodic terrain relief and natural authored ridge/hollow regions beyond the starter and hydrography. Requires rolling meadow landscape; restart to change.",false,Support.ANY,["--irish-far-geomorphology"],["--no-irish-far-geomorphology"]),
			Definition.new(&"irish_dingle_skyline","Ireland • real Dingle horizon","Optional complete 30m source-derived visual skyline. Exact playable boundary and collision; requires rolling meadows. Restart to change.",false,Support.ANY,["--irish-dingle-skyline"],["--no-irish-dingle-skyline"],[],["res://assets/elevation/irish_dingle_apron/dingle_apron.tres"]),
			Definition.new(&"irish_dingle_layered_uplands","Ireland • real layered Dingle uplands","Optional wider actual native all-land Dingle backdrop with distinct source ridges and open valleys; visual only, exact playable seam. Requires real Dingle skyline; restart to change.",false,Support.ANY,["--irish-dingle-layered-uplands"],["--no-irish-dingle-layered-uplands"],[],["res://assets/elevation/irish_dingle_layered_uplands/dingle_layered_uplands.tres"]),
			Definition.new(&"irish_dingle_exterior_habitat_review","Ireland • actual mapped Dingle exterior hedges and woodland","Optional real 2018 classified exterior hedge, scrub, treeline and woodland footprints placed on actual layered visual terrain triangles. Native source only, physical inner+160m seam and water/no-data excluded. No physics or terrain changes.",false,Support.FORWARD_PLUS,["--irish-dingle-exterior-habitat-review"],["--no-irish-dingle-exterior-habitat-review"],["res://assets/irish_dingle_satellite/exterior_habitat_class.bin","res://assets/irish_dingle_satellite/exterior_habitat_roots.bin","res://assets/elevation/irish_mapped/hedge_clusters.bin","res://assets/models/upland_mature/silver-birch/IMPOSTOR.json"],["res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb","res://assets/models/upland_mature/silver-birch/actual_impostor.png"]),
			Definition.new(&"irish_dingle_layered_macro_review","Ireland • aligned real Dingle exterior colour","Optional native actual cloud-screened source reflectance, restricted to the real layered Dingle exterior. Existing playable terrain, source wet beds, lighting and quality unchanged.",false,Support.FORWARD_PLUS,["--irish-dingle-layered-macro-review"],["--no-irish-dingle-layered-macro-review"],["res://assets/irish_dingle_satellite/macro_rgba.bin"]),
			Definition.new(&"irish_meadow_render_lod_review","Ireland • whole-map visual terrain detail","4m playable visual terrain and exact 2m wetland tiles; preserves physical terrain, collision, original apron and visual seams. Restart to change.",false,Support.ANY,["--irish-meadow-render-lod-review"],["--no-irish-meadow-render-lod-review"]),
			Definition.new(&"irish_meadow_water_art","Ireland • natural shallow water","Opt-in subdued freshwater reflections, shallow bed transmission and actual impact rings; no constant white foam on still pond banks. Water geometry, contacts and spray remain unchanged.",false,Support.ANY,["--irish-meadow-water-art"],["--no-irish-meadow-water-art"]),
			Definition.new(&"irish_meadow_water_optics_review","Ireland • actual submerged water optics","Use the rendered real sediment bed, shallow optical absorption and reflected HDR source, with existing water contact ripples. Requires natural shallow water and physical wetbed sediment; restart to change.",false,Support.ANY,["--irish-meadow-water-optics-review"],["--no-irish-meadow-water-optics-review"]),
			Definition.new(&"irish_meadow_water_turbidity_review","Ireland • inland water turbidity and surface detail","Optional shallow-water volume extinction, coherent reflected source sky and nonperiodic metric ripple normals over the real textured bed. Requires actual water optics; unchanged physics.",false,Support.ANY,["--irish-meadow-water-turbidity-review"],["--no-irish-meadow-water-turbidity-review"]),
			Definition.new(&"irish_starter_hard_clearance","Ireland • approachable opening obstacles","Keep initial starter routes open by moving hard barriers and heavy wildlife onto adjacent flanks. Requires the starter playfield; normal collision and scoring stay unchanged.",false,Support.DESKTOP,["--irish-starter-hard-clearance"],["--no-irish-starter-hard-clearance"]),
			Definition.new(&"irish_wildlife_pockets","Ireland • natural physical grazing herds","Optional diverse existing licensed animals in separate broad dry grazing pockets across the full ordinary Irish field. Actual physical bodies, skeletal gait and unchanged score/hit rules; requires rolling meadows. Restart to change.",false,Support.DESKTOP,["--irish-wildlife-pockets"],["--no-irish-wildlife-pockets"],[],["res://assets/models/dairy-cow.glb","res://assets/models/mountain-hare.glb","res://assets/models/pig.glb","res://assets/models/sheep.glb","res://assets/models/roe-deer.glb","res://assets/models/red-fox.glb"]),
			Definition.new(&"irish_starter_flat_cartons","Ireland • low folded starter packs","Optional lower and lighter physical cardboard packs in the early Irish field. Real solver contacts and fragment mass remain authoritative; later cartons are unchanged.",false,Support.ANY,["--irish-starter-flat-cartons"],["--no-irish-starter-flat-cartons"]),
			Definition.new(&"irish_starter_ramp_shoulders","Ireland • seated skill-ramp shoulders","Optional genuine terrain-seated physical and visible front/side approaches for the first Irish ramp. Keeps central ramp and ring geometry unchanged.",false,Support.ANY,["--irish-starter-ramp-shoulders"],["--no-irish-starter-ramp-shoulders"]),
			Definition.new(&"irish_ramp_earth_skin_review","Ireland • natural earthen skill jump","Cosmetic only: existing Irish jump and shoulder faces share surrounding world PBR, with source exposed soil banks, no decorative painted metal bars. Every physical collider and scoring ring remains identical. Restart to change.",false,Support.DESKTOP,["--irish-ramp-earth-skin-review"],["--no-irish-ramp-earth-skin-review"],[],["res://assets/terrain/grass_path_2_albedo.jpg","res://assets/terrain/grass_path_2_normal.jpg","res://assets/terrain/grass_path_2_roughness.jpg"]),
			Definition.new(&"irish_actual_dingle_targets_review","Ireland • coherent Dingle field gameplay","Optional real low yielding target and licensed animal pockets on exact Dingle C source, independent of tire trajectory. Source-only ground skill rings; no inherited old layout, ramp, scoring or physics changes.",false,Support.DESKTOP,["--irish-actual-dingle-targets-review"],["--no-irish-actual-dingle-targets-review"]),
			Definition.new(&"irish_actual_dingle_c_launch_crest","Ireland • surveyed coastal meadow crest","Optional exact Dingle C natural crest entry with relative aim ±70°, source-compatible independent starter field actors and ground rings. No terrain alteration or steering. Desktop restart to change.",false,Support.DESKTOP,["--irish-actual-dingle-c-launch-crest"],["--no-irish-actual-dingle-c-launch-crest"]),
			Definition.new(&"irish_actual_dingle_tire_damping_review","Ireland • authored tire damping","Optional C ordinary career body-local damping REPLACE, retaining each actual tire authored coefficients rather than adding project defaults. No change to global damping, launch speed, forces, terrain or scoring.",false,Support.DESKTOP,["--irish-actual-dingle-tire-damping-review"],["--no-irish-actual-dingle-tire-damping-review"]),
			Definition.new(&"irish_starter_playfield","Irish Meadows • approachable starter field","Adds separate authored reachable light-prop pockets near the first ordinary career descent. Existing route, tire physics, terrain and scoring stay authoritative.",false,Support.ANY,["--irish-starter-playfield"],["--no-irish-starter-playfield"])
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

static func _dependency(id:StringName)->StringName:
	if id==&"irish_actual_dingle_c_daylight_review":return &"irish_actual_dingle_c_review"
	if id==&"irish_actual_dingle_tire_damping_review":return &"irish_actual_dingle_c_review"
	if id==&"irish_actual_dingle_c_launch_crest":return &"irish_actual_dingle_targets_review"
	if id==&"irish_actual_dingle_c_habitat_review":return &"irish_actual_dingle_c_review"
	if id==&"irish_actual_dingle_c_material_review":return &"irish_actual_dingle_c_habitat_review"
	if id==&"irish_actual_dingle_c_low_flora_review":return &"irish_actual_dingle_c_habitat_review"
	if id==&"irish_actual_dingle_c_photo_sward_review":return &"irish_actual_dingle_c_low_flora_review"
	if id==&"irish_actual_dingle_c_living_fauna_review":return &"irish_actual_dingle_c_low_flora_review"
	if id==&"irish_dingle_c_impact_dust_gust_review":return &"irish_actual_dingle_c_review"
	if id in [&"irish_actual_dingle_c_authored_ponds",&"irish_actual_dingle_c_visual_normals",&"irish_actual_dingle_c_wide_vista"]:return &"irish_actual_dingle_c_review"
	if id==&"career_desktop_compact_dock_review":return &"career_launch_instrument"
	if id==&"irish_carton_solver_queue_review":return &"impact_fixed_space_gate_review"
	if id==&"irish_field_height_probe_cache_review":return &"irish_field_material_review"
	if id==&"irish_satellite_probe_cache_review":return &"irish_satellite_field_macro_review"
	if id==&"irish_broad_meadow_saddles":return &"irish_broad_meadow_landforms"
	if id==&"irish_early_meadow_energy_review":return &"irish_early_meadow_district"
	if id==&"irish_opengrass_actual_leaf_geometry_review":return &"irish_opengrass_rich_near_canopy_review"
	if id==&"irish_opengrass_original_base_turf_review":return &"irish_opengrass_actual_leaf_geometry_review"
	if id==&"irish_opengrass_short_pasture_species_review":return &"irish_opengrass_actual_leaf_geometry_review"
	if id==&"skate_ready_hud_clearance_review":return &"skate_ready_operator_review"
	if id==&"skate_short_hero_return_review":return &"skate_all_impact_return_review"
	if id==&"skate_all_impact_return_review":return &"skate_handheld_review"
	if id==&"skate_airborne_frame_review":return &"skate_all_impact_return_review"
	if id==&"skate_minimum_oversize_fit_review":return &"skate_intimate_mount_review"
	if id==&"skate_intimate_mount_review":return &"skate_standoff_review"
	if id==&"skate_reachable_return_review":return &"skate_airborne_frame_review"
	if id==&"skate_swept_sidestep_review":return &"skate_handheld_review"
	if id==&"irish_actual_riparian_margin_review":return &"irish_mapped_field_pattern_review"
	if id==&"irish_riparian_dense_margin_review":return &"irish_actual_riparian_margin_review"
	if id==&"irish_riparian_near_pond_review":return &"irish_actual_riparian_margin_review"
	if id==&"irish_opengrass_rich_near_canopy_review":return &"irish_opengrass_photoleaf_review"
	if id in [&"irish_meadow_tributary",&"irish_meadow_bank_landforms"]:return &"irish_lower_brook_meander"
	if id==&"irish_field_material_distance_review":return &"irish_field_material_review"
	if id==&"irish_mapped_hedge_canopy_review":return &"irish_mapped_field_pattern_review"
	if id==&"irish_mapped_hedge_bridge_review":return &"irish_mapped_hedge_canopy_review"
	if id==&"irish_mapped_hedge_source_detail_review":return &"irish_mapped_field_pattern_review"
	if id==&"irish_opening_fauna_habitat_review":return &"irish_meadow_living_fauna_review"
	if id==&"irish_meadow_living_fauna_review":return &"irish_living_meadow"
	if id==&"irish_opengrass_photoleaf_review":return &"irish_opengrass_art_calibration"
	if id==&"irish_meadow_water_turbidity_review":return &"irish_meadow_water_optics_review"
	if id==&"irish_glacial_meadow_relief":return &"irish_opw_field_relief"
	if id==&"material_shard_tier":return &"surface_fx_textured"
	if id==&"irish_lush_pasture" or id==&"irish_habitat_mosaic":return &"irish_living_meadow"
	if id==&"irish_pasture_render_detail":return &"irish_lush_pasture"
	if id==&"irish_broad_field_habitat":return &"irish_habitat_mosaic"
	if id in [&"irish_field_patchwork_review",&"irish_mapped_field_pattern_review"]:return &"irish_dense_habitat_corridors"
	if id==&"irish_dense_habitat_corridors":return &"irish_broad_field_habitat"
	if id==&"irish_opw_field_relief" or id==&"irish_far_geomorphology" or id==&"irish_dingle_skyline":return &"irish_rolling_meadows"
	if id in [&"irish_meadow_distance_habitat_review",&"irish_field_material_review"]:return &"irish_opening_habitat_review"
	if id==&"irish_starter_carton_art_review":return &"irish_starter_playfield"
	if id==&"irish_starter_source_props":return &"irish_yielding_props_review"
	if id==&"irish_galvanized_bucket_review":return &"irish_starter_source_props"
	if id==&"irish_authentic_farm_props_art_review":return &"irish_yielding_props_review"
	if id==&"irish_wildlife_pockets":return &"irish_rolling_meadows"
	if id==&"irish_meadow_pool_riffle":return &"irish_meadow_natural_banks"
	if id in [&"irish_opengrass_contact_calibration",&"irish_opengrass_art_calibration"]:return &"irish_opengrass_renderer"
	if id==&"irish_opengrass_renderer":return &"irish_living_meadow"
	if id==&"irish_clear_distance_fog_review":return &"irish_meadow_daylight_review"
	if id==&"skate_standoff_review" or id==&"skate_ready_operator_review":return &"skate_handheld_review"
	if id==&"irish_deterministic_tire_deformation_review":return &"impact_fixed_space_gate_review"
	if id==&"irish_fixed_camera_presentation_review":return &"impact_fixed_space_gate_review"
	return &""

static func _dependencies(id:StringName)->Array[StringName]:
	if id==&"irish_actual_dingle_c_exterior_hedges_review":return [&"irish_actual_dingle_c_review",&"irish_actual_dingle_c_wide_vista"]
	if id==&"irish_actual_dingle_c_apron_art_review":return [&"irish_actual_dingle_c_material_review",&"irish_actual_dingle_c_wide_vista"]
	if id==&"irish_dingle_c_fixed_camera_review":return [&"irish_actual_dingle_c_review",&"impact_fixed_space_gate_review",&"irish_fixed_camera_presentation_review"]
	if id==&"irish_actual_dingle_targets_review":return [&"irish_actual_dingle_c_review",&"irish_yielding_props_review",&"irish_starter_source_props",&"irish_starter_flat_cartons",&"irish_starter_playfield"]
	if id==&"irish_turf_relief_review":return [&"irish_field_material_review",&"irish_meadow_wetbed_review"]
	if id==&"irish_neutral_film_lighting_review":return [&"irish_natural_film_lighting_review"]
	if id==&"irish_natural_turf_color_review":return [&"irish_field_material_review",&"irish_meadow_wetbed_review"]
	if id==&"irish_natural_leaf_color_review":return [&"irish_opengrass_photoleaf_review",&"irish_opengrass_art_calibration"]
	if id==&"irish_ticknock_daylight_review":return [&"irish_meadow_daylight_review"]
	if id==&"irish_dingle_layered_uplands":return [&"irish_dingle_skyline"]
	if id==&"irish_dingle_exterior_habitat_review":return [&"irish_dingle_layered_macro_review"]
	if id==&"irish_dingle_layered_macro_review":return [&"irish_dingle_layered_uplands",&"irish_opening_habitat_review"]
	if id==&"irish_near_meadow_landforms":return [&"irish_starter_terrain_review",&"irish_opw_field_relief"]
	if id==&"irish_early_meadow_district":return [&"irish_starter_terrain_review",&"irish_opw_field_relief"]
	if id==&"irish_broad_meadow_landforms":return [&"irish_starter_terrain_review",&"irish_opw_field_relief"]
	if id==&"irish_meadow_bank_surface_review":return [&"irish_meadow_wetbed_review",&"irish_meadow_natural_banks"]
	if id==&"irish_meadow_bank_eligibility_review":return [&"irish_meadow_bank_surface_review"]
	if id==&"irish_satellite_field_macro_review":return [&"irish_mapped_field_pattern_review",&"irish_field_material_review"]
	if id==&"first_career_close_pair_review":return [&"first_career_impact_feedback",&"skate_handheld_review"]
	if id==&"irish_lower_brook_meander":return [&"irish_meadow_pool_riffle",&"irish_opw_field_relief"]
	if id==&"irish_meadow_water_optics_review":return [&"irish_meadow_water_art",&"irish_meadow_wetbed_review"]
	if id==&"irish_meadow_wetbed_review":return [&"irish_opening_habitat_review",&"irish_rolling_meadows",&"irish_meadow_render_lod_review"]
	var dep:=_dependency(id)
	if dep==&"":return []
	return [dep]

static func _dependency_reason(id:StringName)->String:
	if id==&"irish_actual_dingle_c_exterior_hedges_review":return "Enable actual C source and geographic wide vista first • saved exterior hedge choice retained"
	if id==&"irish_actual_dingle_c_daylight_review":return "Enable coherent actual Dingle C terrain first • saved clear-air choice retained"
	if id==&"irish_actual_dingle_c_apron_art_review":return "Enable actual C Forward+ material and geographic wide vista first • saved exterior art choice retained"
	if id==&"irish_dingle_c_impact_dust_gust_review":return "Enable coherent Dingle C source first • saved impact gust choice retained"
	if id==&"irish_actual_dingle_tire_damping_review":return "Enable coherent Dingle C source first • authored damping choice retained"
	if id==&"irish_actual_dingle_c_launch_crest":return "Enable coherent Dingle source gameplay first • source crest choice retained"
	if id==&"irish_dingle_c_fixed_camera_review":return "Enable genuine Dingle C source, fixed-step Jolt playback and fixed rig first • saved camera choice retained"
	if id==&"irish_actual_dingle_c_habitat_review":return "Enable coherent actual Dingle C terrain first • saved source habitat choice retained"
	if id==&"irish_actual_dingle_c_material_review":return "Enable actual C geographic habitat source first • saved source material choice retained"
	if id==&"irish_actual_dingle_c_low_flora_review":return "Enable actual C geographic habitat source first • saved low flora choice retained"
	if id==&"irish_actual_dingle_c_photo_sward_review":return "Enable actual C low flora and source habitat first • saved photo meadow choice retained"
	if id==&"irish_actual_dingle_c_living_fauna_review":return "Enable actual C low flora and source habitat first • saved scenic fauna choice retained"
	if id==&"irish_actual_dingle_targets_review":return "Enable coherent Dingle C source and qualified yielding/low carton recipes first • source gameplay choice retained"
	if id==&"career_desktop_compact_dock_review":return "Enable the actual interactive launch instrument first • compact desktop choice retained"
	if id==&"irish_carton_solver_queue_review":return "Enable fixed-space impact physics first • saved carton evidence choice retained"
	if id==&"irish_turf_relief_review":return "Enable actual field material and wet substrate protection first • saved close relief choice retained"
	if id==&"irish_field_height_probe_cache_review":return "Enable Ireland actual source field materials first • saved exact height-cache choice retained"
	if id==&"irish_satellite_probe_cache_review":return "Enable Ireland aligned real satellite field colour first • saved probe-cache choice retained"
	if id==&"irish_broad_meadow_saddles":return "Enable Ireland broad meadow source first • saved saddle choice retained"
	if id==&"irish_neutral_film_lighting_review":return "Enable natural film daylight first • saved neutral light choice retained"
	if id==&"irish_natural_turf_color_review":return "Enable actual field material and wetbed first • saved turf choice retained"
	if id==&"irish_natural_leaf_color_review":return "Enable actual photographed leaf and calibrated grass first • saved leaf colour choice retained"
	if id==&"irish_early_meadow_energy_review":return "Enable Ireland real-source early meadow district first • saved gentle pasture choice retained"
	if id==&"irish_ticknock_daylight_review":return "Enable Ireland meadow daylight first • saved photographed weather choice retained"
	if id==&"irish_dingle_layered_uplands":return "Enable Ireland real Dingle skyline first • saved layered uplands choice is retained"
	if id==&"irish_dingle_exterior_habitat_review":return "Enable actual aligned Dingle exterior colour first • saved mapped exterior habitat choice retained"
	if id==&"irish_dingle_layered_macro_review":return "Enable real layered Dingle uplands and Ireland whole-map meadow habitat first • saved exterior colour choice retained"
	if id==&"irish_opengrass_actual_leaf_geometry_review":return "Enable Ireland rich near botanical leaf geometry first • saved actual leaf choice is retained"
	if id==&"irish_opengrass_original_base_turf_review":return "Enable Ireland actual original botanical source leaves first • saved base pasture choice retained"
	if id==&"irish_opengrass_short_pasture_species_review":return "Enable Ireland actual original botanical source leaves first • saved mixed short pasture choice retained"
	if id==&"irish_near_meadow_landforms":return "Enable Ireland starter terrain and actual OPW fields first • saved near-meadow choice is retained"
	if id==&"irish_early_meadow_district":return "Enable Ireland starter terrain and actual OPW fields first • saved early-district choice is retained"
	if id==&"irish_broad_meadow_landforms":return "Enable Ireland starter terrain and actual OPW fields first • saved broad meadow choice is retained"
	if id==&"skate_ready_hud_clearance_review":return "Enable the READY Skate operator first • saved navigation clearance choice retained"
	if id==&"skate_short_hero_return_review":return "Enable automatic grounded impact return first • saved short detail return choice retained"
	if id==&"skate_all_impact_return_review":return "Enable grounded handheld Skate camera first • saved automatic impact return choice retained"
	if id==&"skate_airborne_frame_review":return "Enable automatic grounded impact return first • saved airborne framing choice retained"
	if id==&"skate_minimum_oversize_fit_review":return "Enable close action operator first • saved minimum fit choice retained"
	if id==&"skate_intimate_mount_review":return "Enable common Skate standoff first • saved close action operator choice retained"
	if id==&"skate_reachable_return_review":return "Enable actual airborne frame safety first • saved reachable return choice retained"
	if id==&"irish_deterministic_tire_deformation_review":return "Enable fixed-step cinematic space first • saved visual contact ordering retained"
	if id==&"skate_swept_sidestep_review":return "Enable grounded handheld Skate camera first • saved swept sidestep choice retained"
	if id==&"irish_actual_riparian_margin_review":return "Enable Ireland actual mapped working fields first • saved dry riparian choice is retained"
	if id==&"irish_riparian_dense_margin_review":return "Enable Ireland actual dry riparian meadow margin first • saved dense source choice retained"
	if id==&"irish_riparian_near_pond_review":return "Enable Ireland actual dry riparian meadow margin first • saved near pond choice retained"
	if id==&"irish_opengrass_rich_near_canopy_review":return "Enable Ireland actual photoleaf and calibrated OpenGrass art first • saved rich canopy choice is retained"
	if id==&"irish_meadow_bank_surface_review":return "Enable Ireland actual wetbed sediment and natural banks first • saved bank choice retained"
	if id==&"irish_meadow_bank_eligibility_review":return "Enable Ireland natural damp bank material first • saved eligibility choice retained"
	if id==&"irish_meadow_tributary":return "Enable Ireland lower brook first • saved tributary choice is retained"
	if id==&"irish_meadow_bank_landforms":return "Enable Ireland lower brook first • saved bank terrain choice is retained"
	if id==&"irish_field_material_distance_review":return "Enable Ireland actual source field materials first • saved distance detail retained"
	if id==&"irish_satellite_field_macro_review":return "Enable actual mapped working fields and source field material first • saved satellite choice retained"
	if id==&"irish_mapped_hedge_canopy_review":return "Enable Ireland actual mapped working fields first • saved full-width hedge choice is retained"
	if id==&"irish_mapped_hedge_bridge_review":return "Enable Ireland actual mapped hedge canopy first • saved low connecting foliage retained"
	if id==&"irish_mapped_hedge_source_detail_review":return "Enable Ireland actual mapped working fields first • saved source foliage detail retained"
	if id==&"first_career_close_pair_review":return "Enable first career impact feedback and grounded handheld Skate first • saved close-pair choice retained"
	if id==&"irish_opening_fauna_habitat_review":return "Enable Ireland living pollinator and corvid habitats first • saved opening fauna choice retained"
	if id==&"irish_meadow_living_fauna_review":return "Enable Ireland Living Meadow first • saved fauna choice is retained"
	if id==&"irish_opengrass_photoleaf_review":return "Enable Ireland calibrated OpenGrass art first • saved photoleaf choice is retained"
	if id==&"irish_meadow_water_turbidity_review":return "Enable Ireland actual submerged water optics first • saved turbidity choice retained"
	if id==&"irish_glacial_meadow_relief":return "Enable Ireland actual OPW fields first • saved knoll choice is retained"
	if id==&"irish_lower_brook_meander":return "Enable Ireland natural pools and verified real field elevation first • saved lower creek choice is retained"
	if id==&"irish_meadow_water_optics_review":return "Enable Ireland natural shallow water and physical wetbed sediment first • saved optics choice retained"
	if id==&"material_shard_tier":return "Enable Textured surface and contact effects first • saved fragment choice is retained"
	if _dependency(id)==&"irish_living_meadow":return "Enable Ireland Living Meadow first • saved habitat choice is retained"
	if id==&"irish_opengrass_art_calibration":return "Enable Ireland OpenGrass and Living Meadow first • saved meadow art choice is retained"
	if id==&"irish_opengrass_contact_calibration":return "Enable Ireland OpenGrass and Living Meadow first • saved contact choice is retained"
	if id==&"irish_wildlife_pockets":return "Enable Ireland rolling meadow landscape first • saved wildlife choice is retained"
	if id==&"irish_meadow_pool_riffle":return "Enable Ireland natural banks first • saved brook choice is retained"
	if id==&"irish_meadow_wetbed_review":return "Enable Irish rolling meadow, whole-map habitat and visual terrain LOD first • saved wetbed choice retained"
	if id==&"skate_standoff_review":return "Enable grounded handheld Skate camera first • saved standoff choice retained"
	if id==&"skate_ready_operator_review":return "Enable grounded handheld Skate camera first • saved ready-operator choice retained"
	if id==&"irish_fixed_camera_presentation_review":return "Enable fixed-step Jolt space playback first • saved camera choice retained"
	if id==&"irish_clear_distance_fog_review":return "Enable Ireland meadow daylight first • saved distance haze choice is retained"
	if id==&"irish_pasture_render_detail":return "Enable Ireland true-scale dense pasture and Living Meadow first • saved detail choice is retained"
	if id==&"irish_broad_field_habitat":return "Enable Ireland contour habitat mosaic and Living Meadow first • saved field choice is retained"
	if id in [&"irish_field_patchwork_review",&"irish_mapped_field_pattern_review"]:return "Enable Ireland dense habitat corridors, whole-map field mosaic and Living Meadow first • saved field pattern choice is retained"
	if id==&"irish_field_material_review":return "Enable Ireland whole-map meadow habitat and either mapped or authored field pattern • saved material choice retained"
	if id==&"irish_dense_habitat_corridors":return "Enable Ireland whole-map field silhouettes, contour habitat mosaic and Living Meadow first • saved corridor choice is retained"
	if id==&"irish_opw_field_relief":return "Enable Ireland rolling meadow first • saved real field elevation choice is retained"
	if id==&"irish_far_geomorphology":return "Enable Ireland rolling meadow first • saved far terrain choice is retained"
	if id==&"irish_dingle_skyline":return "Enable Ireland rolling meadow first • saved Dingle skyline choice is retained"
	if _dependency(id)==&"irish_opening_habitat_review":return "Enable Ireland whole-map meadow habitat first • saved distance art choice is retained"
	if _dependency(id)==&"irish_yielding_props_review":return "Enable Irish yielding starter props first • saved source-object choice is retained"
	return ""

static func _active_with_dependencies(id:StringName,depth:int=0)->bool:
	if depth>=8 or not bool(_active.get(id,false)):return false
	for dep in _dependencies(id):
		if not _active_with_dependencies(dep,depth+1):return false
	if id==&"irish_near_meadow_landforms" and _active_with_dependencies(&"irish_early_meadow_district",depth+1) and unavailable_reason(&"irish_early_meadow_district").is_empty():return false
	if id==&"irish_field_material_review":
		return _active_with_dependencies(&"irish_mapped_field_pattern_review",depth+1) or _active_with_dependencies(&"irish_field_patchwork_review",depth+1)
	return true

static func begin_session(values:Dictionary)->void:
	# Called only by PlayerSettings startup. Reloading settings within a live
	# scene cannot silently swap the active backend or invalidate records.
	if _latched:return
	_session=validate(values)
	for spec in definitions():_active[spec.id]=requested(spec.id)
	for spec in definitions():
		_effective[spec.id]=_active_with_dependencies(spec.id)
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
	if id==&"irish_actual_dingle_c_exterior_hedges_review" and OS.has_feature("mobile"):return "Desktop only • mobile keeps existing exterior vegetation"
	if id==&"irish_dingle_c_impact_dust_gust_review" and OS.has_feature("mobile"):return "Desktop only • mobile keeps existing impact effects"
	if id==&"irish_dingle_c_fixed_camera_review" and OS.has_feature("mobile"):return "Desktop only • mobile keeps existing Irish camera"
	if id in [&"irish_actual_dingle_targets_review",&"irish_actual_dingle_c_launch_crest",&"irish_actual_dingle_tire_damping_review"] and OS.has_feature("mobile"):return "Desktop only • mobile keeps existing Irish gameplay"
	if id==&"career_desktop_navigation_clarity_review" and OS.has_feature("mobile"):return "Desktop only • mobile keeps existing navigation"
	if id in [&"irish_starter_terrain_review",&"irish_yielding_props_review",&"irish_starter_source_props",&"irish_starter_hard_clearance",&"irish_wildlife_pockets"] and OS.has_feature("mobile"):return "Desktop-only terrain review • mobile keeps the existing world"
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

static func _effective_requested_from(id:StringName,args:PackedStringArray,preferences:bool,values:Dictionary,depth:int=0)->bool:
	if depth>=8 or not _requested_from(id,args,preferences,values):return false
	for dep in _dependencies(id):
		if not _effective_requested_from(dep,args,preferences,values,depth+1):return false
	if id==&"irish_near_meadow_landforms" and _effective_requested_from(&"irish_early_meadow_district",args,preferences,values,depth+1) and unavailable_reason(&"irish_early_meadow_district").is_empty():return false
	if id==&"irish_field_material_review":
		return _effective_requested_from(&"irish_mapped_field_pattern_review",args,preferences,values,depth+1) or _effective_requested_from(&"irish_field_patchwork_review",args,preferences,values,depth+1)
	return true

static func effective_requested(id:StringName,args:PackedStringArray=OS.get_cmdline_user_args(),preferences:=true)->bool:
	return _effective_requested_from(id,args,preferences,_session)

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
	var dependency_blocked:=false
	for dep in _dependencies(id):
		if not _effective_requested_from(dep,args,true,saved):dependency_blocked=true;break
	if id==&"irish_field_material_review" and not (_effective_requested_from(&"irish_mapped_field_pattern_review",args,true,saved) or _effective_requested_from(&"irish_field_patchwork_review",args,true,saved)):
		dependency_blocked=true
	var conflict_blocked:bool=id==&"irish_near_meadow_landforms" and _effective_requested_from(&"irish_early_meadow_district",args,true,saved) and unavailable_reason(&"irish_early_meadow_district").is_empty()
	var next_effective:bool=next_requested and not dependency_blocked and not conflict_blocked
	var locked:bool=override is bool or _qa_baseline(args)
	var base_available:=reason.is_empty()
	if dependency_blocked and base_available:reason=_dependency_reason(id)
	if conflict_blocked and base_available:reason="Early real-source district takes precedence • saved near-meadow choice is retained"
	return {"id":String(id),"available":reason.is_empty(),"reason":reason,"default_on":spec.default_on,"persistent":persistent,"saved":stored,"session_requested":active,"runtime_effective":effective,"next_effective":next_effective,"dependency_blocked":dependency_blocked,"conflict_blocked":conflict_blocked,"cli_locked":locked,"pending_restart":base_available and not locked and (stored!=active or effective!=next_effective),"apply":"next application startup"}

static func snapshot(saved:Dictionary)->Dictionary:
	var result:Dictionary={}
	for spec in definitions():result[String(spec.id)]=status(spec.id,saved)
	return result

