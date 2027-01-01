class_name MountainWorld
extends Node3D
const START := -12.0
const FINISH := 116.0
const MAP_MIN_X := -58.0
const MAP_MAX_X := 302.0
const MAP_HALF_WIDTH := 120.0
const HighlandSurveyProfile=preload("res://scripts/highland_survey_terrain.gd")
const HighlandHabitat=preload("res://scripts/highland_survey_art.gd")
const HighlandSurveyTargets=preload("res://scripts/highland_survey_target_layout.gd")
const WICKLOW_ELEVATION = preload("res://assets/elevation/wicklow_reference.tres")
const ALPINE_ELEVATION = preload("res://assets/elevation/alpine_reference.tres")
const HIMALAYA_ELEVATION = preload("res://assets/elevation/himalaya_reference.tres")
var hazard_count:=0
var voxel_outcrop:VoxelSnowOutcrop
var voxel_outcrops:Array[VoxelSnowOutcrop]=[]
var voxel_family_setup_usec:=0
var farm_props: IrishFarmProps
const BIOMES := [
	{"name":"IRISH MEADOWS","subtitle":"Rolling green hills • farmyard and playful wildlife","sky":"#315b84","horizon":"#e6d3ac","fog":"#a4bbc8","sun":48000.0,"temperature":5300.0,"angle":-32.0,"sky_id":"sunflowers_puresky","cover":"short_grass","rock":"rock_ground","path":"grass_path_2","target":1100,"theme":0,"drop":17.0,"finish":110.0,"side":0.16,"chaos":0.10},
	{"name":"HIGHLAND RUN","subtitle":"Open moors • stone walls and woodland wildlife","sky":"#496a85","horizon":"#c3d6e0","fog":"#b5c5ce","sun":36000.0,"temperature":5800.0,"angle":-37.0,"sky_id":"snow_field_2_puresky","cover":"damp_field","rock":"rock_ground","path":"grass_path_2","target":1750,"theme":0,"drop":29.0,"finish":116.0,"side":0.38,"chaos":0.23},
	{"name":"DOLOMITE DESCENT","subtitle":"Rugged alpine ridges • timber outposts","sky":"#315b84","horizon":"#e6d3ac","fog":"#b1c8d6","sun":48000.0,"temperature":5300.0,"angle":-32.0,"sky_id":"kloppenheim_03_puresky","cover":"rock_ground_02","rock":"marble_cliff_03","path":"grass_path_2","target":2500,"theme":0,"drop":47.0,"finish":132.0,"side":1.0,"chaos":0.42},
	{"name":"CALDERA RUN","subtitle":"Black basalt • lava channels","sky":"#292a36","horizon":"#cc7850","fog":"#9c7461","sun":16000.0,"temperature":3500.0,"angle":-16.0,"sky_id":"table_mountain_1_puresky","cover":"volcanic_smooth","rock":"volcanic_cliff","path":"rocks_ground_01","target":3000,"theme":2,"drop":62.0,"finish":150.0,"side":1.0,"chaos":0.60},
	{"name":"SWISS ALPS","subtitle":"Snowy summit • ice sheets • meltwater tarns","sky":"#526f91","horizon":"#c3d6e0","fog":"#d3e2ec","sun":32000.0,"temperature":6700.0,"angle":-38.0,"sky_id":"kloofendal_48d_partly_cloudy_puresky","cover":"snow_02","rock":"marble_cliff_03","path":"snow_03","target":3400,"theme":3,"drop":78.0,"finish":168.0,"side":1.10,"chaos":0.78},
	{"name":"EVEREST","subtitle":"Extreme altitude • cliffs • uncontrolled velocity","sky":"#526f91","horizon":"#c3d6e0","fog":"#b7d2ef","sun":50000.0,"temperature":6300.0,"angle":-38.0,"sky_id":"kloofendal_43d_clear_puresky","cover":"snow_02","rock":"marble_cliff_03","path":"snow_02","target":4000,"theme":1,"drop":145.0,"finish":207.0,"side":1.32,"chaos":1.0}
]
var biome := 0
var rng := RandomNumberGenerator.new()
var env: Environment
var exposure: CameraAttributesPhysical
var assets := {}
var targets := Node3D.new()
var debris := Node3D.new()
var surface: StaticBody3D
var trail: TireTrail
var target_count := 0
var birds: Array[LivingBird]=[]
var wildlife: Array[DescentTarget]=[]
var life_clock:=0.0
var irish_meadow: IrishMeadowArt
var regional_upland_landscape:RegionalUplandLandscape
var defer_meadow_art:=false
var irish_rock_field: Node3D
var scenery: SceneryPhysics
var meadow_material: ShaderMaterial
var meadow_cells: Array[MultiMeshInstance3D]=[]
var meadow_shadow_clock:=0.0
var regional_drift: MultiMeshInstance3D
var regional_drift_material: ShaderMaterial
# Source placement origins for deterministic art validation (headless dummy
# renderer does not guarantee GPU MultiMesh transform readback).
var regional_art_origins: Dictionary={}
var ground_material: ShaderMaterial
var finish_x:=116.0
var caldera_vfx:CalderaVFX
var caldera_lava_geometry:CalderaLavaGeometry
var caldera_atmosphere:CalderaAtmosphere
var caldera_biome_scatter:CalderaBiomeScatter
var regional_profile:RegionalTerrainScale
var dingle_c_surface_habitat:IrishDingleCSurfaceHabitat
var dingle_c_surface_material:IrishDingleCSurfaceMaterial
var dingle_c_low_habitat:IrishDingleCLowHabitat
var dingle_c_tread_observer:IrishLushPasture
var dingle_c_living_fauna:IrishDingleCLivingFauna
var dolomite_survey_fallback_status:=""
var highland_survey_art:RefCounted
var highland_survey_ecology:Node3D
var highland_survey_exterior:Node3D
var regional_landcover_art:RegionalLandcoverArt
var caldera_rock_landscape:CalderaRockLandscape
var regional_stream:RegionalTerrainStream
var caldera_clipmap:CalderaTerrain3DBridge
var enable_regional_caldera:=false
var regional_cartons:Array[DescentTarget]=[]
var caldera_expedition_sites:Array[Dictionary]=[]
var regional_prop_cursor:=0
var theme:=0
# Alpine meltwater tarns on separate shelves, no terminal lake wall.
# Surface heights in metres; each small shallow pond is traversable.
const TARN_SITES := [
	{"name":"Upper snowmelt","center":Vector2(39.0,-0.5),"radii":Vector2(8.4,6.6),"level":63.3,"depth":0.67},
	{"name":"Mid-slope tarn","center":Vector2(82.0,2.0),"radii":Vector2(9.2,8.2),"level":40.1,"depth":0.75},
	{"name":"East tarn","center":Vector2(109.0,19.5),"radii":Vector2(7.5,6.2),"level":23.7,"depth":0.74},
	{"name":"Lower glacial pool","center":Vector2(139.0,-0.6),"radii":Vector2(10.0,8.5),"level":7.6,"depth":0.88},
]
var sky_sun_direction:=Vector3(0,1,0)
# Independent optional Irish source-light profile; the default panorama stays untouched.
const IRISH_AFTERNOON_SKY:="res://assets/skies/rustig_koppie_puresky.hdr"
var irish_meadow_afternoon_active:=false
var irish_ticknock_daylight_active:=false
var irish_natural_film_active:=false
var irish_neutral_film_active:=false
var irish_dingle_c_daylight_active:=false
var lake_y:=-999.0 # Compatibility alias: lower pool only; gameplay queries water_surface_at.
var lake_materials: Array[ShaderMaterial]=[]
var lake_impacts: Array[Vector4]=[]
var lake_fx: Array[LakeSplash]=[]
var lake_records: Array[Dictionary]=[]
var lake_render_clock:=0.0
const MAX_LAKE_IMPACTS:=8

func _tarn_distance(p: Vector2, site: Dictionary) -> float:
	var rel: Vector2=(p-Vector2(site.center))/Vector2(site.radii)
	var angle:=atan2(rel.y,rel.x)
	# Small, non-circular variation in the natural shoreline.
	return rel.length()/(1.0+0.07*sin(angle*3.0+float(site.level)*0.041)+0.04*cos(angle*5.0-0.8))

func has_actual_dingle_c()->bool:
	return regional_profile is IrishDingleCoherentTerrain and (regional_profile as IrishDingleCoherentTerrain).actual_dingle_c_active

func has_actual_dingle_pond_water()->bool:
	return has_actual_dingle_c() and (regional_profile as IrishDingleCoherentTerrain).authored_pond_active

func has_irish_meadow_water()->bool:
	return biome==0 and regional_profile is IrishRegionalTerrain and (regional_profile as IrishRegionalTerrain).rolling_meadows_active

func lake_distance(x: float,z: float) -> float:
	if has_actual_dingle_c():return (regional_profile as IrishDingleCoherentTerrain).water_distance(x,z)
	if has_irish_meadow_water():return (regional_profile as IrishRegionalTerrain).meadow_water_distance(x,z)
	if biome!=4: return 999.0
	var d:=999.0
	for site in TARN_SITES: d=minf(d,_tarn_distance(Vector2(x,z),site))
	return d

func water_site_at(x: float,z: float) -> int:
	if has_actual_dingle_c():return (regional_profile as IrishDingleCoherentTerrain).water_site_at(x,z)
	if has_irish_meadow_water():return (regional_profile as IrishRegionalTerrain).meadow_water_site_at(x,z)
	if biome!=4: return -1
	for i in TARN_SITES.size():
		var site: Dictionary=TARN_SITES[i]
		if _tarn_distance(Vector2(x,z),site)<1.02 and _lake_ground_height(x,z)<float(site.level)-0.025:
			return i
	return -1

func water_surface_at(x: float,z: float) -> float:
	if has_actual_dingle_c():return (regional_profile as IrishDingleCoherentTerrain).water_level(x,z)
	if has_irish_meadow_water():return (regional_profile as IrishRegionalTerrain).meadow_water_level(x,z)
	var site:=water_site_at(x,z)
	return float(TARN_SITES[site].level) if site>=0 else -999.0

func in_lake(x: float,z: float) -> bool:
	return water_site_at(x,z)>=0


# Real-source satellite relief is an adapted game reference, not a 1:1
# geographical reconstruction. The source field is shared by scenery and
# physical Irish flanks. Other stages use only scenic relief this pass.
# Authored launch/impact/cinematic drop axes remain exact.
func _elevation_reference() -> Resource:
	match biome:
		0,1: return WICKLOW_ELEVATION
		2,4: return ALPINE_ELEVATION
		5: return HIMALAYA_ELEVATION
		_: return null

func _reference_cross_relief(x:float,z:float) -> float:
	var field:=_elevation_reference()
	if field==null: return 0.0
	var scale:=0.060
	var limit:=7.2
	var delta:float=field.sample(x,z)-field.sample(x,0.0)
	return limit*tanh(delta*scale/limit)

func height(x: float,z: float) -> float:
	if regional_profile:return regional_profile.height(x,z)
	var profile: Dictionary=BIOMES[biome]
	var drop: float=profile.drop
	var length: float=float(profile.finish)-START
	var t:=x-START
	var side:=absf(z)
	var f:=t/length
	var start_height:=drop+8.0
	var slope: float=-drop*f
	if biome==0:
		slope+=0.85*sin(t*0.075)-0.25*sin(t*0.22)
	elif biome==1:
		slope+=1.25*sin(t*0.074)-0.55*sin(t*0.19)
	elif biome<=3:
		slope-=1.4*sin(t*0.095)-0.6*sin(t*0.23)
	elif biome==4:
		# Steep upper face to a nearly flat, glacial lake basin.
		slope=-drop*minf(f/0.80,1.0)-1.0*sin(t*0.08)*(1.0-smoothstep(0.65,0.82,f))
		if f>0.82: slope+=1.5*(f-0.82)
	elif biome==5:
		# Sharp, continuous drops launch the tire into the air; collision mesh
		# matches the terrain, not a series of invisible ramps.
		slope=-drop*(0.62*f+0.13*smoothstep(0.09,0.14,f)+0.13*smoothstep(0.38,0.43,f)+0.12*smoothstep(0.70,0.76,f))
		slope+=1.3*sin(t*0.15)
	var open_factor:=smoothstep(3.0,30.0,side)
	var flank: float=(2.7*sin(x*0.058+z*0.14)+2.0*cos(x*0.095-z*0.11))*open_factor*float(profile.side)
	# Later stages develop alternating ridges and gullies, free on both sides.
	var cross_slope: float=(1.8*sin(x*0.12+z*0.18)+1.2*sin(x*0.23-z*0.08))*smoothstep(5.0,17.0,side)*float(profile.side)
	flank+=cross_slope
	# Broad outer mountain shoulders, not a retaining wall or forced corridor.
	flank+=4.5*smoothstep(45.0,90.0,side)*float(profile.side)
	var rough: float=(0.45*sin(x*0.24+z*0.19)+0.27*cos(x*0.43-z*0.31))*smoothstep(2.0,14.0,side)*float(profile.side)
	var ridge: float=smoothstep(16.0,65.0,side)*(12.0+15.0*sin(x*0.045+z*0.05)+10.0*cos(x*0.071-z*0.083)+5.0*sin(z*0.29+x*0.11))*float(profile.side)
	var horizon:=0.0
	if x>float(profile.finish):
		var q: float=x-float(profile.finish)
		horizon=0.020*q*q/(1.0+q*0.018)*(0.70+0.30*cos(z*0.082))*float(profile.side)
	var erosion: float=smoothstep(8.0,45.0,side)*(1.8*sin(x*0.29+z*0.38)+1.4*cos(x*0.47-z*0.33)+0.6*sin(x*0.83+z*0.73))*float(profile.side)
	var geological:=0.0
	if biome>=4:
		geological=smoothstep(18.0,45.0,side)*(7.0*sin(x*0.12+z*0.1)+4.0)
	elif biome==3:
		var crater_r:=Vector2(x-55.0,z-48.0).length()
		geological=smoothstep(18.0,28.0,side)*maxf(0.0,24.0-0.8*absf(crater_r-13.0))
	var interior:=smoothstep(5.0,14.0,side)
	var terraces: float=(2.7*sin(x*0.19+z*0.21)+1.55*sin(x*0.34-z*0.27))*interior*float(profile.side)
	if biome<2: terraces*=0.30
	# Geological folds fan out from a broad launch shoulder. The gentle first
	# hill has shallow, flowing depressions and two offset knolls; alpine
	# regions have deeper rills and oblique rocky shelves. There is no spline
	# which keeps the tire in a central lane.
	var strength: float=[0.78,1.15,1.65,1.7,1.3,1.6][biome]
	var channel_a:=z-(0.30*t+7.0*sin(t*0.061))
	var channel_b:=z-(-0.43*t+5.0*sin(t*0.084+1.6))
	var wash:=smoothstep(-2.0,12.0,t)
	var folds:=(-1.65*exp(-pow(channel_a/9.5,2.0))-1.35*exp(-pow(channel_b/10.8,2.0)))*wash
	var knoll_a:=1.75*exp(-pow((x-25.0)/13.0,2.0)-pow((z+8.0)/10.0,2.0))
	var knoll_b:=1.48*exp(-pow((x-55.0)/16.0,2.0)-pow((z-13.0)/12.0,2.0))
	var shelves: float=(0.43*sin(x*0.105+z*0.12)+0.32*cos(x*0.17-z*0.18))*(0.46+0.54*wash)
	var relief: float=(folds+knoll_a+knoll_b+shelves)*strength
	# Maintain a gentle launch shoulder and an accessible valley, while the
	# lateral fan contains noticeably different grades and branching gullies.
	if biome<=1: relief*=0.40+0.60*smoothstep(1.0,13.0,absf(z))
	if biome>=4: relief*=smoothstep(5.0,17.0,absf(z))
	if biome==4: relief*=1.0-smoothstep(103.0,130.0,x)
	# Avoid amplifying the caldera's authored riverbed or the Everest step faces.
	if biome==3: relief*=0.80*smoothstep(4.0,15.0,absf(z))
	if biome==5: relief*=0.70
	var value:=start_height+slope+flank+rough+ridge+horizon+erosion+geological+terraces+relief
	if biome==0:
		var lateral:=flank+rough+ridge+erosion+geological+terraces+relief
		# Replace periodic lateral fins with naturally eroded cross-sections.
		# Preserve central launch/drop interactions; other stages, including
		# every tarn and extreme cliff, retain their prior physical heightfield.
		# angled throws still enter genuine continuous, asymmetric relief.
		var reference_weight:float=smoothstep(5.0,32.0,side)*0.90
		lateral=lerpf(lateral,_reference_cross_relief(x,z),reference_weight)
		# Avoid the artificial uphill bowl beyond the finish, never moving the
		# finish or hard-failure boundary; the original goal apron is retained.
		horizon*=1.0-smoothstep(float(profile.finish)+15.0,float(profile.finish)+66.0,x)
		value=start_height+slope+horizon+lateral
	if biome==4:
		for site in TARN_SITES:
			var d:=_tarn_distance(Vector2(x,z),site)
			var apron:=1.95 if x>float(site.center.x) else 1.65
			if d<apron:
				# Carved glacial bed, shallow submerged bowl, smoothly sculpted
				# rim. The downstream apron blends back into the real slope,
				# allowing natural release onto the next part of the mountain.
				var depth: float=float(site.depth)
				var level: float=float(site.level)
				var bed:=level-depth*maxf(0.0,1.0-d*d)
				var rim:=0.07*smoothstep(0.89,1.17,d) if x<=float(site.center.x) else 0.0
				var blend:=1.0-smoothstep(1.0,apron,d)
				value=lerpf(value,bed+rim,blend)

	return value

func surface_kind(x: float,z: float) -> String:
	if has_actual_dingle_c():return (regional_profile as IrishDingleCoherentTerrain).surface_kind(x,z)
	if has_irish_meadow_water() and in_lake(x,z):return "WATER"
	if regional_profile is IrishMappedTerrain:return regional_profile.surface_kind(x,z)
	if regional_profile is CalderaRegion:return "LAVA" if regional_profile.is_lava(x,z) else "BASALT"
	if biome==3 and absf(z-8.0-2.0*sin(x*0.14))<1.6:
		return "LAVA"
	if biome>=4:
		if biome==4 and in_lake(x,z): return "WATER"
		if biome==4 and x>104.0: return "GRASS"
		return "ICE" if absf(z-0.65*sin(x*0.13))<2.2 else "POWDER"
	if biome==3: return "BASALT"
	# Patchy bare soil, not a road painted down the center.
	return "DIRT" if earth_exposure(x,z)>0.57 else "GRASS"

func earth_exposure(x: float,z: float) -> float:
	if has_actual_dingle_c():return 0.0 if (regional_profile as IrishDingleCoherentTerrain).source_grass_at(Vector2(x,z)) else 1.0
	return 0.5+0.21*sin(x*0.19+z*0.28)+0.15*sin(x*0.43-z*0.17)+0.14*cos(x*0.08+z*0.14)

func traction(x: float,z: float) -> float:
	match surface_kind(x,z):
		"ICE": return 0.30
		"POWDER": return 0.68
		"LAVA": return 0.24
		"WATER": return 0.22
		"BASALT": return 0.87
		"DIRT": return 0.72
		_: return 0.92

func normal_at(x: float,z: float) -> Vector3:
	if regional_profile:return regional_profile.normal_at(x,z)
	var h := 0.15
	return Vector3(height(x-h,z)-height(x+h,z),2*h,height(x,z-h)-height(x,z+h)).normalized()

func build(index: int, detailed: bool = true) -> void:
	biome=index
	finish_x=float(BIOMES[biome].finish)
	if biome==0 and IrishDingleCoherentTerrain.allowed():
		var actual:=IrishDingleCoherentTerrain.new();actual.configure(0)
		if actual.loaded:
			regional_profile=actual;finish_x=actual.finish_x
		else:push_warning("Actual Dingle source unavailable; retaining previous Irish selection")
	if regional_profile==null and biome==0 and "--irish-mapped-foothills" in OS.get_cmdline_user_args() and not OS.has_feature("web"):
		var mapped:=IrishMappedTerrain.new();mapped.configure(0)
		if mapped.loaded:regional_profile=mapped
		else:
			push_warning("Mapped Irish source missing or invalid; using authored Irish regional terrain")
			regional_profile=IrishRegionalTerrain.new();regional_profile.configure(0)
		finish_x=regional_profile.finish_x
	elif regional_profile==null and biome==0 and WorldPreviewProfile.enabled("--irish-scale"):
		regional_profile=IrishRegionalTerrain.new()
		regional_profile.configure(0)
		finish_x=regional_profile.finish_x
	if biome==1 and (WorldPreviewProfile.enabled("--highland-scale") or OS.get_cmdline_user_args().has("--regional-scale") or "--highland-survey" in OS.get_cmdline_user_args()):
		if "--highland-survey" in OS.get_cmdline_user_args():
			var survey:=HighlandSurveyProfile.new();survey.configure(1)
			if survey.loaded:regional_profile=survey
			else:push_warning("Highland survey unavailable, retain original authored Highland: "+survey.field.status)
		if regional_profile==null:
			regional_profile=RegionalTerrainScale.new();regional_profile.configure(1)
		finish_x=regional_profile.finish_x
	if biome==2 and ("--dolomite-radial" in OS.get_cmdline_user_args() or WorldPreviewProfile.enabled("--dolomite-strata") or WorldPreviewProfile.enabled("--dolomite-survey")):
		if WorldPreviewProfile.enabled("--dolomite-survey"):
			var survey:=DolomiteSurveyTerrain.new();survey.configure(2)
			if survey.loaded:regional_profile=survey
			else:
				dolomite_survey_fallback_status=survey.field.status
				push_warning("Dolomite survey fallback: "+dolomite_survey_fallback_status)
				# Named native selection restores its underlying authored default.
				# Historical explicit individual survey keeps its radial fallback.
				regional_profile=DolomiteStrataTerrain.new() if WorldPreviewProfile.dolomite_geographic_active() and WorldPreviewProfile.dolomite_authored_fallback() else DolomiteRadialTerrain.new()
				regional_profile.configure(2)
		else:
			regional_profile=DolomiteStrataTerrain.new() if WorldPreviewProfile.enabled("--dolomite-strata") else DolomiteRadialTerrain.new()
			regional_profile.configure(2)
		finish_x=regional_profile.finish_x
	if biome==3 and not OS.has_feature("web") and WorldPreviewProfile.enabled(KilaueaSurveyRegion.FLAG):
		var surveyed:=KilaueaSurveyRegion.new();surveyed.configure(3)
		if surveyed.loaded:regional_profile=surveyed
		else:push_warning("Kilauea survey unavailable: "+surveyed.field.status)
		if surveyed.loaded:finish_x=surveyed.finish_x
	if biome==3 and not regional_profile and (enable_regional_caldera or "--regional-caldera" in OS.get_cmdline_user_args() or "--caldera-radial" in OS.get_cmdline_user_args() or WorldPreviewProfile.enabled("--caldera-eroded")):
		regional_profile=CalderaErodedRegion.new() if WorldPreviewProfile.enabled("--caldera-eroded") else (CalderaRadialRegion.new() if "--caldera-radial" in OS.get_cmdline_user_args() else CalderaRegion.new())
		regional_profile.configure(biome)
		finish_x=regional_profile.finish_x
	if regional_profile and OS.get_cmdline_user_args().has("--regional-dense-terrain"):
		regional_profile.enable_dense_geometry()
	theme=int(BIOMES[biome].theme)
	lake_y=7.6 if biome==4 else -999.0
	rng.seed=1234+index*71
	add_child(targets)
	add_child(debris)
	# One exact shared C source authority before material/terrain selection.
	# Independent source/low/scenic flags preserve stock and saved OFF.
	if has_actual_dingle_c() and IrishDingleCSurfaceHabitat.allowed(regional_profile):
		var c_source:=IrishDingleCSurfaceHabitat.new()
		if c_source.configure(regional_profile as IrishDingleCoherentTerrain):dingle_c_surface_habitat=c_source
		else:push_warning("Actual C habitat source unavailable: "+c_source.source_failure)
	_lighting(detailed)
	_terrain()
	if not regional_profile and (detailed or WebProfile.compatibility()):
		_distant_landscape()
		if detailed and not WebProfile.compatibility():
			_regional_cliff_outcrops()
			_regional_weather()
	trail=TireTrail.new()
	add_child(trail)
	if biome==4 or has_irish_meadow_water(): _lake()
	if has_actual_dingle_pond_water():_dingle_c_ponds()
	if biome==3:
		caldera_vfx=CalderaVFX.new()
		add_child(caldera_vfx)
		caldera_vfx.setup(self,WebProfile.compatibility(),detailed)
		if CalderaLavaGeometry.active(regional_profile):
			caldera_lava_geometry=CalderaLavaGeometry.new();add_child(caldera_lava_geometry);caldera_lava_geometry.setup(self)
	scenery=SceneryPhysics.new()
	add_child(scenery)
	scenery.setup(self)
	if has_actual_dingle_c() or regional_profile is IrishMappedTerrain:pass
	elif regional_profile and biome==0:_irish_regional_scatter(detailed)
	elif regional_profile is CalderaRegion and not regional_profile is KilaueaSurveyRegion:_landmarks()
	elif regional_profile and biome==1 and not regional_profile.has_method("highland_survey_snapshot"):
		_landmarks()
		_field_walls()
	elif not regional_profile:_scatter(detailed)
	if biome!=0 and not regional_profile is KilaueaSurveyRegion:_fixed_obstacles()
	spawn_targets()
	if highland_survey_art!=null:
		var habitat_plants:Node3D=load("res://scripts/highland_survey_ecology.gd").new()
		if habitat_plants.setup(self,highland_survey_art,WebProfile.compatibility()):
			highland_survey_ecology=habitat_plants;add_child(habitat_plants)
			habitat_plants.sync(Vector3(-12,height(-12,0),0),true)
		else:habitat_plants.free()
	if is_instance_valid(voxel_outcrop):voxel_outcrops.append(voxel_outcrop)
	if regional_profile is CalderaRadialRegion and not "--caldera-single-arch" in OS.get_cmdline_user_args():
		var family_start:=Time.get_ticks_usec()
		_add_caldera_arch_family()
		voxel_family_setup_usec=Time.get_ticks_usec()-family_start
	if regional_profile is CalderaRadialRegion and not "--caldera-no-geology" in OS.get_cmdline_user_args():
		caldera_rock_landscape=CalderaRockLandscape.new()
		add_child(caldera_rock_landscape)
		caldera_rock_landscape.setup(self,detailed)

	if CalderaExpeditionTargets.enabled(self):
		caldera_expedition_sites=CalderaExpeditionTargets.build(self)

	# Irish-only geology is seated once actual target sites exist, avoiding
	# overlap with props. Other regions retain their original placements.
	if biome==0 and not has_actual_dingle_c() and not regional_profile is IrishMappedTerrain:
		irish_rock_field=IrishRegionalRockField.new() if regional_profile else load("res://scripts/irish_rock_field.gd").new()
		add_child(irish_rock_field)
		irish_rock_field.configure(self)
		irish_rock_field.build()
	if has_actual_dingle_c():_build_actual_dingle_c_habitat()
	if not has_actual_dingle_c():
		preload("res://scripts/whimsical_target_sites.gd").augment(self)
		_spawn_birds()

func _build_actual_dingle_c_habitat()->void:
	# The actual world surface, source ponds and target inventory already
	# exist. Low flexible source flora and scenic actors share the exact
	# C polygon owner; no legacy Irish scenery or physical actors added.
	if not IrishDingleCLowHabitat.allowed(dingle_c_surface_habitat):return
	var low:=IrishDingleCLowHabitat.new();low.name="ActualDingleCLowHabitat";add_child(low)
	# Only the optional photo source preloads the authoritative selected
	# real career launch geography; stock/negative low flora starts unchanged.
	var initial_center:=Vector2(-12.,0.)
	if ExperimentalFeatures.runtime_requested(IrishDingleCPhotoSward.ID) and IrishDingleTargetLayout.crest_active(self):
		initial_center=IrishDingleLaunchCrest.origin(true,initial_center)
	if not low.configure(self,dingle_c_surface_habitat,initial_center):
		remove_child(low);low.queue_free();return
	# Explicitly bind the genuine audited solver-manifold observer. The
	# low source mesh is a standalone art dependency; production must
	# have actual supported-tread data, never a fixture/heuristic fallback.
	var tread:=IrishLushPasture.new();tread.world=self;tread.material_rows=low.materials
	if not low.bind_actual_tread_observer(Callable(tread,"step"),Callable(tread,"solver_tread_snapshot")):
		remove_child(low);low.queue_free();return
	dingle_c_tread_observer=tread
	dingle_c_low_habitat=low
	if not IrishDingleCLivingFauna.allowed(dingle_c_surface_habitat,dingle_c_low_habitat):return
	var life:=IrishDingleCLivingFauna.new();life.name="ActualDingleCLivingFauna";add_child(life)
	if not life.configure(self,dingle_c_surface_habitat,dingle_c_low_habitat):
		remove_child(life);life.queue_free();return
	dingle_c_living_fauna=life
	# Existing world life clock owns animation; no independent render-frame
	# airborne trajectory or camera target placement.
	life.set_process(false)

func actual_dingle_c_habitat_snapshot()->Dictionary:
	return {"source":dingle_c_surface_habitat.macro_receipt() if dingle_c_surface_habitat!=null else {},"low_flora":dingle_c_low_habitat.snapshot() if is_instance_valid(dingle_c_low_habitat) else {},"scenic_fauna":dingle_c_living_fauna.snapshot() if is_instance_valid(dingle_c_living_fauna) else {}} if has_actual_dingle_c() else {}

func _lighting(detailed: bool) -> void:
	var profile: Dictionary = BIOMES[biome]
	var world := WorldEnvironment.new()
	env=Environment.new()
	var sky := Sky.new()
	var atm := ProceduralSkyMaterial.new()
	atm.sky_top_color=Color(profile.sky)
	atm.sky_horizon_color=Color(profile.horizon)
	atm.ground_horizon_color=Color(profile.horizon).darkened(0.35)
	atm.ground_bottom_color=Color("#394051")
	atm.sun_angle_max=8.0
	atm.sun_curve=0.16
	sky.sky_material=atm
	var sky_path: String="res://assets/skies/"+str(profile.sky_id)+".hdr"
	irish_meadow_afternoon_active=regional_profile is IrishRegionalTerrain and not regional_profile is IrishMappedTerrain and not OutdoorAtmospherePilot.active(self) and ExperimentalFeatures.runtime_requested(&"irish_meadow_afternoon_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_afternoon_review").is_empty() and ResourceLoader.exists(IRISH_AFTERNOON_SKY)
	irish_ticknock_daylight_active=regional_profile is IrishRegionalTerrain and not regional_profile is IrishMappedTerrain and not irish_meadow_afternoon_active and not OutdoorAtmospherePilot.active(self) and IrishTicknockDaylight.enabled()
	if irish_meadow_afternoon_active:sky_path=IRISH_AFTERNOON_SKY
	elif irish_ticknock_daylight_active:sky_path=IrishTicknockDaylight.PANORAMA
	if ResourceLoader.exists(sky_path) and (regional_profile is DolomiteStrataTerrain or regional_profile is DolomiteSurveyTerrain):
		sky.sky_material=DolomiteVisuals.horizon_material(load(sky_path))
	elif irish_ticknock_daylight_active:
		sky.sky_material=IrishTicknockDaylight.material(load(sky_path) as Texture2D)
	elif ResourceLoader.exists(sky_path) and (IrishRegionalHorizon.active(regional_profile) or irish_meadow_afternoon_active):
		if irish_meadow_afternoon_active:
			# Preserve actual near-horizon azimuth variation, not the rejected
			# constant blue swatch from the higher 7–10 degree source rows.
			var clear_horizon:=ShaderMaterial.new()
			clear_horizon.shader=preload("res://shaders/irish_afternoon_horizon.gdshader")
			clear_horizon.set_shader_parameter("panorama",load(sky_path))
			sky.sky_material=clear_horizon
		else:
			sky.sky_material=IrishRegionalHorizon.material(load(sky_path))
	elif ResourceLoader.exists(sky_path) and WebProfile.compatibility():
		var web_sky:=PanoramaSkyMaterial.new()
		web_sky.panorama=load(sky_path)
		sky.sky_material=web_sky
	elif ResourceLoader.exists(sky_path):
		var panorama:=ShaderMaterial.new()
		panorama.shader=preload("res://shaders/outdoor_sky.gdshader")
		panorama.set_shader_parameter("panorama",load(sky_path))
		sky.sky_material=panorama
	sky.radiance_size=Sky.RADIANCE_SIZE_256 if detailed else Sky.RADIANCE_SIZE_128
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	# Photometric sun + independently calibrated hemispherical HDR sky.
	# Avoid the unbounded solar disk contributing a second diffuse sun.
	env.background_intensity=[14500.0,7200.0,12500.0,8500.0,13500.0,17000.0][biome]
	env.background_energy_multiplier=1.0
	env.ambient_light_sky_contribution=1.0
	env.ambient_light_energy=[0.94,1.08,0.88,0.82,0.90,0.94][biome]
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.05
	# Air perspective makes the scale legible without washing the near field.
	env.fog_enabled=true
	env.fog_light_color=Color(profile.fog)
	env.fog_density=.00022 if regional_profile and regional_profile.radial_launch else [0.0008,0.0019,0.00125,0.0025,0.00075,0.0007][biome]
	if regional_profile is CalderaRegion:env.fog_density=.00020
	if regional_profile and biome==1:env.fog_density=.00018
	env.fog_sky_affect=[0.08,0.15,0.07,0.17,0.035,0.025][biome]
	env.fog_sun_scatter=0.12
	env.ssao_enabled=detailed
	env.ssao_radius=1.15
	env.ssao_intensity=1.65 if WebProfile.compatibility() else 1.12
	env.ssao_sharpness=0.92 if WebProfile.compatibility() else 0.62
	env.ssil_enabled=detailed
	env.ssil_radius=2.2
	env.ssil_intensity=0.65 if WebProfile.compatibility() else 0.48
	env.glow_enabled=detailed
	env.glow_intensity=0.34 if biome==3 else 0.20
	env.glow_bloom=0.055 if biome==3 else 0.02
	env.volumetric_fog_enabled=detailed
	env.volumetric_fog_density=[0.00015,0.00090,0.00040,0.00210,0.00048,0.00025][biome]
	env.volumetric_fog_albedo=Color(profile.fog)
	env.volumetric_fog_length=110.0
	if regional_profile and biome==1:
		env.volumetric_fog_density*=.22
		env.volumetric_fog_length=280.0
	world.environment=env
	exposure = CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0 if theme!=2 else 5.6
	exposure.exposure_shutter_speed=[250.0,250.0,320.0,400.0,400.0,500.0][biome]
	exposure.exposure_sensitivity=[125.0,125.0,125.0,160.0,100.0,125.0][biome]
	world.camera_attributes=exposure
	add_child(world)
	var sun := DirectionalLight3D.new()
	# Source luminance peak measured from the original RGBE panoramas.
	# Godot's spherical mapping uses atan(x,-z), acos(y).
	# Highland's overcast source has no direct solar disk: aim the broad
	# fill at its brightest opening rather than inventing a hard sun.
	var sunlight_azimuth:=deg_to_rad([216.0,221.8,216.0,229.2,214.1,216.0][biome])
	var sunlight_elevation:=deg_to_rad([43.1,7.6,58.7,13.0,48.0,43.1][biome])
	if irish_meadow_afternoon_active:
		# Original 2048×1024 HDR source brightest solar pixel at 214.8926° / 28.3887°.
		sunlight_azimuth=deg_to_rad(214.892578125)
		sunlight_elevation=deg_to_rad(28.388671875)
	if irish_ticknock_daylight_active:
		sunlight_azimuth=deg_to_rad(IrishTicknockDaylight.AZIMUTH_DEG)
		sunlight_elevation=deg_to_rad(IrishTicknockDaylight.ELEVATION_DEG)
	var to_sun:=Vector3(sin(sunlight_azimuth)*cos(sunlight_elevation),sin(sunlight_elevation),-cos(sunlight_azimuth)*cos(sunlight_elevation))
	sky_sun_direction=to_sun
	sun.basis=Basis.looking_at(-to_sun,Vector3.UP)
	sun.light_intensity_lux=[72000.0,31000.0,81000.0,19000.0,82500.0,95000.0][biome]
	sun.light_temperature=[5550.0,6800.0,5650.0,3500.0,6600.0,6500.0][biome]
	sun.light_angular_distance=[0.86,5.3,0.60,1.35,0.64,0.53][biome]
	sun.shadow_enabled=true
	sun.shadow_bias=0.043
	sun.shadow_normal_bias=0.42
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1=0.043
	sun.directional_shadow_split_2=0.15
	sun.directional_shadow_split_3=0.39
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_max_distance=145.0
	sun.shadow_contact_shadows_allow=true
	sun.shadow_contact_shadows_blur=0.8
	add_child(sun)
	if DesktopVisualQuality.active():
		sun.add_to_group(DesktopVisualQuality.SUN_GROUP)
		var player_settings:=get_node_or_null("/root/PlayerSettings")
		var visual_profile:int=player_settings.values.get("quality",2) if is_instance_valid(player_settings) else 2
		var contact:bool=player_settings.values.get("contact_shadows",false) if is_instance_valid(player_settings) else false
		DesktopVisualQuality.apply_sun(sun,visual_profile,contact)
	WebProfile.apply_environment(world,Color("#b5c5d5") if biome<=1 else Color(profile.horizon).lerp(Color.WHITE,0.45),0.43 if biome<=1 else 0.53)
	WebProfile.apply_sun(sun,Color("#f4f4ef") if biome<=2 else (Color("#ffd2ad") if biome==3 else Color("#dce8f8")),1.02 if biome<=1 else 1.45)
	# Renderer-specific outdoor color calibration. Compatibility uses
	# dimensionless light rather than lux/physical exposure. Keep neutral
	# sky fill and reduce artificial low-angle scatter/bright pale horizon.
	if regional_profile and biome in [0,1,2]:
		env.fog_density=[.00062,.00045,.00038][biome]
		env.fog_light_color=[Color("#99a9b0"),Color("#a1aeb5"),Color("#a6afb8")][biome]
		env.fog_sky_affect=.035
		env.fog_sun_scatter=.07 if not WebProfile.compatibility() else 0.0
		env.fog_light_energy=.81 if not WebProfile.compatibility() else .58
		env.fog_aerial_perspective=.32 if not WebProfile.compatibility() else 0.0
		if WebProfile.compatibility():
			env.ambient_light_color=[Color("#b7c5c7"),Color("#b5c3cc"),Color("#b8c2ce")][biome]
			env.ambient_light_energy=[.38,.36,.33][biome]
			sun.light_color=[Color("#f4f4ef"),Color("#f1f1ee"),Color("#f0efea")][biome]
			sun.light_energy=[.88,.84,.83][biome]
			env.tonemap_exposure=1.0
			# The new mostly matte scans do not use the legacy specular uplift.
			# Retain a physically plausible, neutral sky fill in shadowed valleys,
			# scoped to the explicit candidate until the combined visual gate.
			if biome in [0,1] and WorldPreviewProfile.enabled("--regional-landcover-art") and not "--regional-legacy-material" in OS.get_cmdline_user_args():
				env.ambient_light_energy=.48 if biome==0 else .52
				env.ambient_light_color=Color("#c0cbcc") if biome==0 else Color("#c0cbd2")
	# Dolomite-specific physical exposure and restrained photographed daylight.
	if biome==2 and DolomiteVisuals.allowed():
		DolomiteVisuals.daylight(env,sun,exposure,regional_profile!=null,detailed,regional_profile is DolomiteSurveyTerrain,regional_profile is DolomiteStrataTerrain)
		if regional_profile is DolomiteSurveyTerrain and DolomiteSurveyCliffDetail.allowed():sky_sun_direction=sun.basis.z
	# Actual Caldera daylight, haze and plume composition on both renderer
	# profiles. Explicit baseline flag used only by matched visual/physics QA.
	if biome==3 and CalderaAtmosphere.allowed():
		caldera_atmosphere=CalderaAtmosphere.new()
		caldera_atmosphere.name="CalderaAtmosphere"
		add_child(caldera_atmosphere)
		caldera_atmosphere.configure(self,env,sun,exposure,detailed)
		# Native GL can still have physical light units enabled. The Web
		# fallback clears camera attributes, which exposes a 58,000-lux sun
		# without a physical camera and clips the complete landscape white.
		if WebProfile.compatibility() and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
			world.camera_attributes=exposure
	# v0.5 opt-in flagship experiment only. Existing water material still
	# samples the authored panorama and sun, so other biomes retain baseline.
	if biome==0 and OutdoorAtmospherePilot.active(self) and ResourceLoader.exists(sky_path):
		var atmosphere:=OutdoorAtmospherePilot.new()
		atmosphere.name="OutdoorAtmospherePilot"
		add_child(atmosphere)
		atmosphere.configure(env,sun,load(sky_path),300.0,0.0,false)
	if biome==0 and WebProfile.compatibility():
		# Keep the real sky panorama; lower pale direct-sun fog overscatter so
		# the distant adapted Wicklow relief retains its land-cover colour.
		env.fog_density=.00062 if regional_profile else .00054
		env.fog_sun_scatter=0.0
		env.fog_light_color=Color("#99a9b0") if regional_profile else Color("#92a5b0")
		if IrishRegionalHorizon.active(regional_profile):
			# With unclipped apron, shape aerial perspective rather than a white wall.
			env.fog_density=.00044
			env.fog_light_energy=.53
			env.fog_light_color=Color("#8b9b9e")
	# Explicit native-only source candidate. The atmospheric pilot owns its
	# separate calibration, and Compatibility always keeps its original path.
	if not OutdoorAtmospherePilot.active(self):
		DesktopVisualQuality.try_outdoor_contact_look(env,biome,detailed)
	if regional_profile is IrishRegionalTerrain and not regional_profile is IrishMappedTerrain and not OutdoorAtmospherePilot.active(self) and ExperimentalFeatures.runtime_requested(&"irish_meadow_daylight_review"):
		var clear_distance_fog:bool=not irish_meadow_afternoon_active and not WebProfile.compatibility() and ExperimentalFeatures.runtime_requested(&"irish_clear_distance_fog_review") and ExperimentalFeatures.unavailable_reason(&"irish_clear_distance_fog_review").is_empty()
		RegionalLandcoverArt.meadow_daylight(env,sun,WebProfile.compatibility(),clear_distance_fog)
	if irish_meadow_afternoon_active:
		# Clear direct sunlight, measured source sky retains its lower natural
		# radiance. These lux/temperature values are calibrated artistic
		# daylight, not measured by the camera. No exposure/quality changes.
		if WebProfile.compatibility():
			sun.light_color=Color("#fff4e7")
			sun.light_energy=.98
			env.ambient_light_color=Color("#aebfd8")
			env.ambient_light_energy=.42
		else:
			sun.light_temperature=5500.0
			sun.light_intensity_lux=76000.0
	# Native-only photographic daylight review. Retain the exact source
	# solar azimuth/elevation, panorama, real material maps, fog, shadows,
	# camera/physics and all quality settings. It is not a baked ground tint.
	if irish_ticknock_daylight_active:IrishTicknockDaylight.apply_light(env,sun)
	irish_natural_film_active=false
	irish_neutral_film_active=false
	if regional_profile is IrishRegionalTerrain and not regional_profile is IrishMappedTerrain and not irish_meadow_afternoon_active and not irish_ticknock_daylight_active and not OutdoorAtmospherePilot.active(self) and ExperimentalFeatures.runtime_requested(&"irish_natural_film_lighting_review") and ExperimentalFeatures.unavailable_reason(&"irish_natural_film_lighting_review").is_empty():
		var neutral:=ExperimentalFeatures.runtime_requested(&"irish_neutral_film_lighting_review") and ExperimentalFeatures.unavailable_reason(&"irish_neutral_film_lighting_review").is_empty()
		irish_natural_film_active=IrishNaturalFilmLighting.apply(env,sun,neutral)
		irish_neutral_film_active=irish_natural_film_active and neutral
	irish_dingle_c_daylight_active=false
	if has_actual_dingle_c() and not WebProfile.compatibility() and not OutdoorAtmospherePilot.active(self):
		irish_dingle_c_daylight_active=IrishDingleCDaylight.apply(regional_profile,env,sun,exposure)
	# All per-biome overrides are now authored. Capture their actual values
	# before applying the live native quality budget; never change WebGL.
	DesktopVisualQuality.install_outdoor_budget(self,world,biome)

# The exact same source panorama is used by actual pond and brook reflections.
func _irish_water_sky_path()->String:
	if irish_meadow_afternoon_active:return IRISH_AFTERNOON_SKY
	if irish_ticknock_daylight_active:return IrishTicknockDaylight.PANORAMA
	return "res://assets/skies/%s.hdr"%BIOMES[biome].sky_id

func _terrain() -> void:
	var mesh:ArrayMesh
	if not regional_profile:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const NX:=180
		const NZ:=120
		for i in NX+1:
			for j in NZ+1:
				var x: float = -58.0+i*2.0
				var z: float = -120.0+j*2.0
				st.set_uv(Vector2(x,z)/3.2)
				st.set_normal(Vector3(height(x-1,z)-height(x+1,z),2.0,height(x,z-1)-height(x,z+1)).normalized() if biome==0 else normal_at(x,z))
				st.add_vertex(Vector3(x,height(x,z),z))
		for i in NX:
			for j in NZ:
				var a:=i*(NZ+1)+j
				var b:=a+NZ+1
				for k in [a,b,a+1,b,b+1,a+1]:
					st.add_index(k)
		st.generate_tangents()
		mesh=st.commit()
	var mat:ShaderMaterial
	if has_actual_dingle_c() and not WebProfile.compatibility() and dingle_c_surface_habitat!=null and IrishDingleCSurfaceMaterial.allowed(regional_profile as IrishDingleCoherentTerrain,dingle_c_surface_habitat):
		var c_material:=IrishDingleCSurfaceMaterial.new()
		if c_material.configure(regional_profile as IrishDingleCoherentTerrain,dingle_c_surface_habitat):
			mat=c_material.material()
			if mat!=null:dingle_c_surface_material=c_material
	if regional_profile and biome in [0,1] and not has_actual_dingle_c():
		regional_landcover_art=IrishMappedLandcoverArt.new() if regional_profile is IrishMappedTerrain else RegionalLandcoverArt.new()
		regional_landcover_art.configure(regional_profile)
		if regional_profile is IrishRegionalTerrain and WorldPreviewProfile.enabled("--regional-landcover-art") and not "--regional-legacy-material" in OS.get_cmdline_user_args():
			regional_landcover_art.configure_opening_fan(self)
	if HighlandHabitat.active(regional_profile):
		var candidate:=HighlandHabitat.new()
		if candidate.configure(regional_profile):
			mat=candidate.material(WebProfile.compatibility())
			if mat!=null:highland_survey_art=candidate
		print("HIGHLAND SURVEY HABITAT ",candidate.status)
	if dingle_c_surface_material!=null:
		ground_material=mat
	elif highland_survey_art!=null:
		ground_material=mat
	elif regional_landcover_art and (regional_profile is IrishMappedTerrain or WorldPreviewProfile.enabled("--regional-landcover-art") or regional_profile.has_method("highland_survey_snapshot")) and not "--regional-legacy-material" in OS.get_cmdline_user_args():
		mat=regional_landcover_art.material(WebProfile.compatibility())
		ground_material=mat
	elif biome==0:
		mat=IrishMeadowArt.turf_material(WebProfile.compatibility())
		ground_material=mat
	elif biome==2 and DolomiteVisuals.allowed():
		mat=DolomiteVisuals.material(regional_profile!=null,regional_profile is DolomiteSurveyTerrain,regional_profile is DolomiteStrataTerrain)
		ground_material=mat
	else:
		mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/mountain_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/mountain.gdshader")
		mat.set_shader_parameter("biome",theme)
		mat.set_shader_parameter("stage_index",biome)
		if biome==3:
			mat.set_shader_parameter("caldera_regional",regional_profile is CalderaRegion)
			mat.set_shader_parameter("caldera_radial",regional_profile is CalderaRadialRegion)
			mat.set_shader_parameter("kilauea_survey",regional_profile is KilaueaSurveyRegion)
			mat.set_shader_parameter("kilauea_basalt",regional_profile is KilaueaSurveyRegion and WorldPreviewProfile.enabled("--kilauea-basalt"))
			if regional_profile is KilaueaSurveyRegion:
				mat.set_shader_parameter("kilauea_authored_hazards",PackedVector4Array(KilaueaSurveyRegion.AUTHORED_HAZARDS))
				var survey:=regional_profile as KilaueaSurveyRegion
				if survey.basin_heat!=null:survey.basin_heat.bind(mat)
			mat.set_shader_parameter("caldera_lithofacies",CalderaLithofacies.active(regional_profile))
			mat.set_shader_parameter("caldera_lava_art",CalderaLavaArt.active(regional_profile))
			mat.set_shader_parameter("caldera_lava_refined",CalderaLavaArt.refined(regional_profile))
			mat.set_shader_parameter("caldera_lava_ropy",CalderaLavaArt.ropy(regional_profile))
			mat.set_shader_parameter("caldera_lava_radiance",CalderaLavaArt.radiance(regional_profile))
		ground_material=mat
		mat.set_shader_parameter("snow_line",104.0)
		if ResourceLoader.exists("res://assets/terrain/leafy_grass_albedo.jpg"):
			mat.set_shader_parameter("grass_albedo",load("res://assets/terrain/leafy_grass_albedo.jpg"))
		if not WebProfile.compatibility():
			for map in ["albedo","normal","roughness","ao"]:
				var path: String="res://assets/terrain/damp_field_%s.jpg"%map
				mat.set_shader_parameter("damp_"+ ("rough" if map=="roughness" else map),load(path))
			mat.set_shader_parameter("short_grass_ao",load("res://assets/terrain/short_grass_ao.jpg"))
			# Region-specific scans share the same coherent linear PBR channels.
			for role in ["ice","scree","meadow"]:
				var id: String={"ice":"glacial_ice","scree":"rock_ground_02","meadow":"damp_field"}[role]
				for map in ["albedo","normal","roughness"]:
					mat.set_shader_parameter(role+"_"+("rough" if map=="roughness" else map),load("res://assets/terrain/%s_%s.jpg"%[id,map]))
			mat.set_shader_parameter("basalt_ao",load("res://assets/terrain/volcanic_smooth_ao.jpg"))
			mat.set_shader_parameter("cliff_ao",load("res://assets/terrain/caldera_dark_rock_ao.jpg" if regional_profile is CalderaRadialRegion or (regional_profile is KilaueaSurveyRegion and WorldPreviewProfile.enabled("--kilauea-basalt")) else "res://assets/terrain/volcanic_cliff_ao.jpg"))
		else:
			mat.set_shader_parameter("ice_albedo",load("res://assets/terrain/glacial_ice_albedo.jpg"))
		var tarn_params:=PackedVector4Array()
		var tarn_levels: Array[float]=[]
		for site in TARN_SITES:
			tarn_params.append(Vector4(site.center.x,site.center.y,site.radii.x,site.radii.y))
			tarn_levels.append(float(site.level))
		mat.set_shader_parameter("tarn_sites",tarn_params)
		mat.set_shader_parameter("tarn_levels",Vector4(tarn_levels[0],tarn_levels[1],tarn_levels[2],tarn_levels[3]))
		var p: Dictionary=BIOMES[biome]
		if regional_profile is KilaueaSurveyRegion and WorldPreviewProfile.enabled("--kilauea-basalt"):
			# Actual licensed PBR scans, source world-scale texture mapping.
			# No modification of the historical height field or collision.
			p=p.duplicate()
			p["cover"]="caldera_dark_rock"
			p["rock"]="caldera_dark_rock"
			p["path"]="rock_ground"
		if regional_profile is CalderaRadialRegion:
			# Individually licensed, measured natural scans. Keep legacy axial
			# materials unchanged; no runtime network dependency.
			p=p.duplicate()
			p["cover"]="rock_ground"
			p["rock"]="caldera_dark_rock"
			p["path"]="rocks_ground_01"
			if WebProfile.compatibility():
				for channel in ["albedo","normal","roughness"]:
					mat.set_shader_parameter("caldera_ash_"+("rough" if channel=="roughness" else channel),load("res://assets/terrain/rock_ground_02_%s.jpg"%channel))
		for role in ["cover","rock","path"]:
			for map in ["albedo","normal","roughness"]:
				var texture_path: String="res://assets/terrain/%s_%s.jpg" % [p[role],map]
				var tex: Texture2D
				if ResourceLoader.exists(texture_path):
					tex=load(texture_path)
				else:
					var img:=Image.create(2,2,false,Image.FORMAT_RGB8)
					img.fill(Color("#8080ff") if map=="normal" else Color("#76804c") if role=="cover" else Color("#66625b"))
					tex=ImageTexture.create_from_image(img)
				mat.set_shader_parameter(role+"_"+("rough" if map=="roughness" else map),tex)
	if not regional_profile:
		var mi:=MeshInstance3D.new()
		mi.mesh=mesh
		mi.material_override=mat
		# On the shallow Irish heightfield the single-map Compatibility shadow
		# projection creates contour-shaped self-shadow acne. Let it receive
		# actual tree, wall, tire and prop shadows, but skip this terrain caster.
		# Native Forward+ and steeper biomes retain terrain self-shadowing.
		if biome==0 and WebProfile.compatibility():mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	surface=StaticBody3D.new()
	surface.collision_layer=1
	surface.collision_mask=6
	var pm:=PhysicsMaterial.new()
	pm.friction=0.82
	pm.bounce=0.07
	surface.physics_material_override=pm
	add_child(surface)
	if regional_profile:
		regional_stream=RegionalTerrainStream.new()
		add_child(regional_stream)
		regional_stream.configure(self,regional_profile,surface,mat)
		if HighlandSurveyExterior.active(regional_profile):
			var exterior:=HighlandSurveyExterior.new()
			if exterior.setup(regional_profile,highland_survey_art,"--highland-survey-halo" in OS.get_cmdline_user_args()):
				highland_survey_exterior=exterior;add_child(exterior)
			else:exterior.free()
		if regional_profile is CalderaRadialRegion and ExperimentalFeatures.runtime_requested(&"terrain3d_caldera"):
			caldera_clipmap=CalderaTerrain3DBridge.new()
			add_child(caldera_clipmap)
			caldera_clipmap.configure(regional_profile,mat)
	else:
		var shape:=CollisionShape3D.new()
		shape.shape=mesh.create_trimesh_shape()
		surface.add_child(shape)

func sync_region(p:Vector3,v:Vector3=Vector3.ZERO)->void:
	if is_instance_valid(caldera_lava_geometry):caldera_lava_geometry.sync_focus(p)
	if is_instance_valid(regional_stream):regional_stream.sync(p,v)
	if is_instance_valid(regional_upland_landscape):regional_upland_landscape.sync(p,v)
	if is_instance_valid(caldera_rock_landscape) and is_instance_valid(caldera_rock_landscape.distributed):caldera_rock_landscape.distributed.sync(p,v)
	if is_instance_valid(caldera_clipmap):
		caldera_clipmap.set_camera(get_viewport().get_camera_3d())
		caldera_clipmap.sync(p)

func surface_fx_height(x:float,z:float)->float:
	return regional_profile.collision_height(x,z) if regional_profile else _lake_ground_height(x,z)

func physical_bounds()->Array:
	if regional_profile:return [regional_profile.minimum.x,regional_profile.maximum.x,regional_profile.minimum.y,regional_profile.maximum.y]
	return [MAP_MIN_X,MAP_MAX_X,-MAP_HALF_WIDTH,MAP_HALF_WIDTH]

# Read-only QA metadata for the exact existing outside_map predicates.
# Caldera overrides RegionalTerrainScale.outside with its local-floor rule;
# the horizontal extent remains strict regional in both cases.
func map_boundary_policy()->String:
	if not regional_profile:return "legacy_local_floor"
	return "regional_local_floor" if regional_profile is CalderaRegion else "regional_absolute_floor"

func caldera_near_lava(p:Vector3,radius:float=24.0)->Vector3:
	if regional_profile is CalderaRegion:return regional_profile.nearest_lava(p,radius)
	var x:=clampf(p.x,-6.0,finish_x)
	var z:=8.0+2.0*sin(x*.14)
	return Vector3(x,height(x,z),z) if absf(p.z-z)<radius else Vector3.INF


# Match the visible terrain's 2 m triangulation, rather than inventing a
# circular foam mask unrelated to the actual solid ground.
func _lake_ground_height(x: float,z: float) -> float:
	var gx:=floorf((x+58.0)/2.0)*2.0-58.0
	var gz:=floorf((z+120.0)/2.0)*2.0-120.0
	var u:=(x-gx)/2.0
	var v:=(z-gz)/2.0
	var h00:=height(gx,gz)
	var h10:=height(gx+2.0,gz)
	var h01:=height(gx,gz+2.0)
	if u+v<=1.0: return h00+(h10-h00)*u+(h01-h00)*v
	var h11:=height(gx+2.0,gz+2.0)
	return h11+(h01-h11)*(1.0-u)+(h10-h11)*(1.0-v)

# Distant topography has no physics body or scoring, never changes map bounds.
# Conform to the collision terrain boundary at 0 m then blend into broad
# field/ridge silhouettes to remove the implausibly tiny horizon.
func _distant_height(x: float,z: float) -> float:
	var cx:=clampf(x,MAP_MIN_X,MAP_MAX_X)
	var cz:=clampf(z,-MAP_HALF_WIDTH,MAP_HALF_WIDTH)
	var dist:=Vector2(x-cx,z-cz).length()
	var edge:=height(cx,cz)
	var field:=_elevation_reference()
	if field!=null:
		# Broad satellite-derived ridgelines beyond the playfield, with the
		# same orientation as physical relief. Seam follows exact edge height;
		# a soft near-horizon scale constraint protects the launch view.
		var profile:Dictionary=BIOMES[biome]
		var datum:float=field.sample(float(profile.finish),0.0)
		var scale:float=[0.092,0.13,0.095,0.0,0.135,0.16][biome]
		var real_height:=8.0+(float(field.sample(x,z))-datum)*scale
		var crest:=float(profile.drop)+8.0
		var above:=real_height-(crest-12.0)
		if above>0.0:
			var limited:=crest-12.0+25.0*tanh(above/25.0)
			real_height=lerpf(limited,real_height,smoothstep(155.0,500.0,dist))
		return lerpf(edge,real_height,smoothstep(0.0,145.0,dist))
	var upland: float=[24.0,45.0,92.0,110.0,170.0,220.0][biome]
	var ridge:=0.55*sin(x*0.0061+z*0.009)+0.34*sin(x*0.015-z*0.0105)+0.11*cos(x*0.032+z*0.028)
	var shape:=12.0+upland*(0.6+ridge*0.65)
	if biome==2:
		# The Dolomites have recognizable limestone towers and steep ridges.
		var rib:=pow(absf(sin(x*0.014+z*0.009)),5.0)*pow(absf(cos(z*0.016-x*0.006)),2.0)
		var far:=smoothstep(180.0,460.0,dist)
		shape=22.0+upland*(0.36+0.20*ridge)+far*(91.0*rib+18.0*absf(sin(x*0.025-z*0.016)))
	elif biome==3:
		# Volcanic radial shoulders around a broad, distant caldera silhouette.
		var crater:=Vector2(x-410.0,z-240.0).length()
		var far:=smoothstep(180.0,480.0,dist)
		shape=15.0+upland*(0.23+0.17*(ridge+1.0))
		shape+=far*(65.0*exp(-pow((crater-170.0)/95.0,2.0))-14.0*exp(-pow(crater/100.0,2.0)))
	elif biome>=4:
		# Layered angular glaciated ridges; Everest is deliberately more severe.
		var jagged:=pow(absf(sin(x*0.007+z*0.011)),3.2)*pow(absf(cos(z*0.008-x*0.005)),2.0)
		# Near shoulders remain below the launch viewpoint; tall peak shapes
		# occur farther away so the summit has an actual open skyline.
		var far:=smoothstep(220.0,530.0,dist)
		shape=17.0+upland*(0.23+0.21*(ridge+1.0))
		shape+=far*((100.0 if biome==4 else 164.0)*jagged+(17.0 if biome==4 else 28.0)*absf(sin(x*0.023-z*0.017)))
	return lerpf(edge,shape,smoothstep(0.0,260.0,dist))

func _distant_landscape() -> void:
	# Eight strips around the 360 x 240 m physical mountain. The collision
	# terrain remains identical and the true off-map failure still occurs.
	var section:=0
	var backdrop:=ground_material.duplicate() as ShaderMaterial
	backdrop.set_shader_parameter("distant_backdrop",true)
	for bounds in [Vector4(-930,-700,MAP_MIN_X,700),Vector4(MAP_MAX_X,-700,980,700),Vector4(MAP_MIN_X,-700,MAP_MAX_X,-MAP_HALF_WIDTH),Vector4(MAP_MIN_X,MAP_HALF_WIDTH,MAP_MAX_X,700)]:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var spacing:=36.0 if WebProfile.compatibility() else 8.0
		var nx:=ceili((bounds.z-bounds.x)/spacing)
		var nz:=ceili((bounds.w-bounds.y)/spacing)
		for i in nx+1:
			for j in nz+1:
				var x:=lerpf(bounds.x,bounds.z,float(i)/nx)
				var z:=lerpf(bounds.y,bounds.w,float(j)/nz)
				var n:=Vector3(_distant_height(x-1,z)-_distant_height(x+1,z),2,_distant_height(x,z-1)-_distant_height(x,z+1)).normalized()
				st.set_normal(n)
				st.set_uv(Vector2(x,z)/3.2)
				st.add_vertex(Vector3(x,_distant_height(x,z)-0.02,z))
		for i in nx:
			for j in nz:
				var a:=i*(nz+1)+j
				var b:=a+nz+1
				for k in [a,b,a+1,b,b+1,a+1]: st.add_index(k)
		st.generate_tangents()
		var mi:=MeshInstance3D.new()
		mi.name="DistantLandscape_%d"%section
		section+=1
		mi.mesh=st.commit()
		mi.material_override=backdrop
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# Real outdoor scanned cliff meshes are render-only beyond map bounds.
# Nothing inside the rolling map is added to collision or scoring.
func _regional_cliff_outcrops() -> void:
	if biome<2: return
	var cliff:=_import_mesh("alpine_cliff")
	if cliff==null: return
	var mat:=cliff.surface_get_material(0) as StandardMaterial3D
	if mat!=null:
		var shaded:=mat.duplicate() as StandardMaterial3D
		shaded.albedo_color=Color("#aaa59a") if biome==2 else (Color("#4d4240") if biome==3 else Color("#bac3cf"))
		cliff.surface_set_material(0,shaded)
	var placements: Array[Transform3D]=[]
	var r:=RandomNumberGenerator.new()
	r.seed=60192+biome*21
	for i in 12:
		var side: float=-1.0 if i%2==0 else 1.0
		var x:=r.randf_range(42.0,410.0)
		var z:=side*r.randf_range(250.0,430.0)
		var scale:=r.randf_range(2.4,4.8) if biome<=3 else r.randf_range(2.6,4.6)
		var direction:=Vector2(70.0-x,-z).normalized()
		var yaw:=atan2(direction.x,direction.y)
		placements.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(scale*1.25,scale,scale)),Vector3(x,_distant_height(x,z)-scale*3.1,z)))
	_instances(cliff,placements,"DistantCliffScans")

# Timed decorative spindrift and ash only. Analytic GPU positions are driven
# by the existing life clock; no new wind forces, particles or collisions.
func _regional_weather() -> void:
	if biome<3: return
	var r:=RandomNumberGenerator.new()
	r.seed=41008+biome*37
	regional_drift_material=ShaderMaterial.new()
	regional_drift_material.shader=preload("res://shaders/regional_drift.gdshader")
	regional_drift_material.set_shader_parameter("ash",biome==3)
	regional_drift_material.set_shader_parameter("gust_speed",4.0 if biome==4 else (7.5 if biome==5 else 2.0))
	regional_drift_material.set_shader_parameter("drift_alpha",0.24 if biome==3 else (0.16 if biome==4 else 0.27))
	var quad:=QuadMesh.new()
	quad.size=Vector2(1,1)
	quad.material=regional_drift_material
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=quad
	batch.instance_count=280 if biome==5 else (165 if biome==4 else 190)
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(r.randf(),r.randf(),r.randf(),r.randf()))
	batch.custom_aabb=AABB(Vector3(-12,-2,-12),Vector3(24,7,24))
	regional_drift=MultiMeshInstance3D.new()
	regional_drift.name="RegionalWeatherDrift"
	regional_drift.multimesh=batch
	regional_drift.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(regional_drift)
	regional_drift.position=Vector3(START,height(START,0)+0.4,0)

func _irish_water_art_active()->bool:
	return has_irish_meadow_water() and ExperimentalFeatures.runtime_requested(&"irish_meadow_water_art")

func _irish_water_optics_active()->bool:
	# Positive-only shader variants; original water resources remain exact
	# for stock, explicit negative, unsupported/no actual wetbed or other maps.
	return _irish_water_art_active() and regional_landcover_art!=null and regional_landcover_art.wetbed_active and ExperimentalFeatures.runtime_requested(&"irish_meadow_water_optics_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_water_optics_review").is_empty()
func _irish_water_turbidity_active()->bool:
	return _irish_water_optics_active() and ExperimentalFeatures.runtime_requested(&"irish_meadow_water_turbidity_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_water_turbidity_review").is_empty()
func _dingle_c_ponds()->void:
	# Explicit authored seasonal pools in actual closed source depressions.
	# Native terrain is unchanged; clipped triangles are the same wet mask.
	var actual:=regional_profile as IrishDingleCoherentTerrain
	for site in actual.ponds.size():
		var instance:=MeshInstance3D.new()
		instance.name="DingleAuthoredSeasonalPond_%d"%site
		instance.mesh=actual.pond_mesh(site)
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/irish_dingle_authored_pond.gdshader")
		lake_materials.append(mat)
		instance.material_override=mat;instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)

func _lake() -> void:
	var irish_water:=has_irish_meadow_water()
	var natural_banks:=irish_water and (regional_profile as IrishRegionalTerrain).natural_banks_active
	var sites:Array=(regional_profile as IrishRegionalTerrain).meadow_pond_sites if irish_water else TARN_SITES
	for site_index in sites.size():
		var site: Dictionary=sites[site_index]
		var center: Vector2=site.center
		var extent: Vector2=Vector2(site.radii)*(1.36 if natural_banks else 1.12)
		var water_level: float=site.level
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Tessellated two-dimensional surface for very small wind-driven
		# displacement. Keep collisions on the terrain, not the water mesh.
		const GRID:=40
		for i in GRID+1:
			for j in GRID+1:
				var uv:=Vector2(i,j)/float(GRID)
				var p:=center+(uv*2.0-Vector2.ONE)*extent
				st.set_normal(Vector3.UP)
				st.set_uv(uv)
				st.add_vertex(Vector3(p.x,water_level,p.y))
		for i in GRID:
			for j in GRID:
				var a:=i*(GRID+1)+j
				var b:=a+GRID+1
				for q in [a,b,a+1,b,b+1,a+1]: st.add_index(q)
		st.generate_tangents()
		var mat:=ShaderMaterial.new()
		if _irish_water_optics_active():
			mat.shader=preload("res://shaders/irish_meadow_pond_optical_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/irish_meadow_pond_optical.gdshader")
		else:
			mat.shader=preload("res://shaders/lake_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/lake.gdshader")
		if _irish_water_optics_active():mat.set_shader_parameter("meadow_turbidity_review",_irish_water_turbidity_active())
		mat.render_priority=-2
		mat.set_shader_parameter("meadow_water_art",_irish_water_art_active())
		mat.set_shader_parameter("meadow_natural_banks",natural_banks)
		mat.set_shader_parameter("lake_clock",life_clock)
		mat.set_shader_parameter("water_level",water_level)
		mat.set_shader_parameter("tarn_center",center)
		mat.set_shader_parameter("tarn_radii",site.radii)
		# Use the same photometric outdoor ShaderMaterial panorama as the sky.
		mat.set_shader_parameter("sky_panorama",load(_irish_water_sky_path()))
		mat.set_shader_parameter("sky_energy",env.background_energy_multiplier if is_instance_valid(env) else 0.65)
		mat.set_shader_parameter("sun_direction",sky_sun_direction)
		var resolution:=24 if DisplayServer.get_name()=="headless" else (48 if WebProfile.compatibility() else 96)
		var depth_map:=Image.create(resolution,resolution,false,Image.FORMAT_R8 if WebProfile.compatibility() else Image.FORMAT_RF)
		for y in resolution:
			for x in resolution:
				var uv: Vector2=Vector2(x,y)/float(resolution-1)
				var p: Vector2=center+(uv*2.0-Vector2.ONE)*extent
				var depth:=water_level-(surface_fx_height(p.x,p.y) if irish_water else _lake_ground_height(p.x,p.y))
				if natural_banks:depth=(regional_profile as IrishRegionalTerrain).meadow_pond_canonical_depth(p.x,p.y,site)
				depth_map.set_pixel(x,y,Color(clampf(depth/2.0,0.0,1.0) if WebProfile.compatibility() else depth,0.0,0.0))
		mat.set_shader_parameter("bed_depth",ImageTexture.create_from_image(depth_map))
		lake_materials.append(mat)
		var instance:=MeshInstance3D.new()
		instance.name=("IrishMeadowPond_%d" if irish_water else "AlpineTarn_%d")%site_index
		instance.mesh=st.commit()
		instance.material_override=mat
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	if irish_water: _irish_meadow_brook()
	elif is_instance_valid(env) and not WebProfile.compatibility(): env.ssr_enabled=true

func _irish_meadow_brook()->void:
	var model=IrishRegionalTerrain.MEADOWS
	var natural_banks:bool=(regional_profile as IrishRegionalTerrain).natural_banks_active
	var pool_riffle:bool=(regional_profile as IrishRegionalTerrain).pool_riffle_active
	var lower_brook:bool=(regional_profile as IrishRegionalTerrain).lower_brook_active
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CROSS_SEGMENTS:=8
	var sections:Array[float]=model.river_render_sections(lower_brook)
	var length_steps:=sections.size()-1
	for i in length_steps+1:
		var x:float=sections[i]
		var width:float=maxf(.01,model.river_water_width(x))
		var left_width:float=maxf(.01,model.river_water_width(x,-1.,natural_banks,pool_riffle,lower_brook))
		var right_width:float=maxf(.01,model.river_water_width(x,1.,natural_banks,pool_riffle,lower_brook))
		var level:float=model.river_level(x)
		for j in CROSS_SEGMENTS+1:
			var u:=float(j)/float(CROSS_SEGMENTS)
			var offset:=u*2.-1.
			var z:float=model.river_center(x,lower_brook)+offset*(left_width if offset<0. else right_width) if natural_banks else model.river_center(x)+offset*width
			var depth:=clampf(level-surface_fx_height(x,z),0.,1.)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x*.1,u))
			st.set_color(Color(depth,0,0,1))
			st.add_vertex(Vector3(x,level,z))
	for i in length_steps:
		for j in CROSS_SEGMENTS:
			var a:=i*(CROSS_SEGMENTS+1)+j
			var b:=a+CROSS_SEGMENTS+1
			for q in [a,b,a+1,b,b+1,a+1]:st.add_index(q)
	var water:=MeshInstance3D.new();water.name="IrishMeadowBrook";water.mesh=st.commit()
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/irish_meadow_brook_optical.gdshader") if _irish_water_optics_active() else preload("res://shaders/irish_meadow_brook.gdshader")
	if _irish_water_optics_active():mat.set_shader_parameter("meadow_turbidity_review",_irish_water_turbidity_active())
	mat.render_priority=-2
	mat.set_shader_parameter("meadow_water_art",_irish_water_art_active())
	mat.set_shader_parameter("sky_panorama",load(_irish_water_sky_path()))
	mat.set_shader_parameter("sky_energy",env.background_energy_multiplier if is_instance_valid(env) else 0.65)
	mat.set_shader_parameter("sun_direction",sky_sun_direction)
	water.material_override=mat;lake_materials.append(mat);add_child(water)
	if (regional_profile as IrishRegionalTerrain).tributary_active:_irish_meadow_tributary(mat)

func _irish_meadow_tributary(brook_material:ShaderMaterial)->void:
	var profile:=regional_profile as IrishRegionalTerrain
	if profile==null or not profile.tributary_active:return
	var water:=MeshInstance3D.new();water.name="IrishMeadowTributary"
	water.mesh=profile.TRIBUTARY.build_water_mesh(profile)
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Clone the ACTUAL chosen main material and its live optical/art
	# uniforms, not a second hardcoded shader or texture path.
	var mat:=brook_material.duplicate() as ShaderMaterial
	water.material_override=mat;lake_materials.append(mat);add_child(water)

func add_lake_impulse(p: Vector3,velocity: Vector3,radius: float,skip: bool) -> void:
	if biome!=4 and not has_irish_meadow_water() and not has_actual_dingle_pond_water(): return
	var strength:=clampf(0.40+velocity.length()*0.035,0.45,1.15)*(1.0 if skip else 0.75)
	lake_impacts.append(Vector4(p.x,p.z,life_clock,strength))
	lake_records.append({"position":p,"velocity":velocity,"radius":radius,"skip":skip,"born":life_clock})
	if lake_impacts.size()>MAX_LAKE_IMPACTS:
		lake_impacts.pop_front()
		lake_records.pop_front()
	_update_lake_material()

func lake_snapshot() -> Dictionary:
	return {"clock":lake_render_clock,"impacts":lake_impacts.duplicate(),"records":lake_records.duplicate(true)}

func apply_lake_snapshot(frame: Dictionary) -> void:
	if biome!=4 and not has_irish_meadow_water() and not has_actual_dingle_pond_water(): return
	lake_impacts.assign(frame.impacts)
	lake_records.assign(frame.records)
	_update_lake_material_at(float(frame.clock))

func _update_lake_material() -> void:
	_update_lake_material_at(life_clock)

func _update_lake_material_at(clock: float) -> void:
	if lake_materials.is_empty(): return
	lake_render_clock=clock
	while not lake_impacts.is_empty() and clock-lake_impacts[0].z>4.0:
		lake_impacts.pop_front()
		lake_records.pop_front()
	for i in range(lake_fx.size()-1,-1,-1):
		var fx:=lake_fx[i]
		var has_record:=false
		for record in lake_records:
			if is_equal_approx(float(record.born),fx.born): has_record=true;break
		if not has_record or clock<fx.born or not fx.step(clock):
			fx.queue_free()
			lake_fx.remove_at(i)
	if DisplayServer.get_name()!="headless":
		# Replay re-creates the same bounded spray deterministically from the
		# contact record, never calls gameplay contact/scoring code again.
		for record in lake_records:
			var age:=clock-float(record.born)
			if age<0.0 or age>=1.55: continue
			var exists:=false
			for fx in lake_fx:
				if is_equal_approx(fx.born,float(record.born)): exists=true;break
			if not exists:
				var fx:=LakeSplash.new()
				add_child(fx)
				fx.configure(record.position,record.velocity,record.radius,record.skip,record.born,_irish_water_art_active())
				fx.step(clock)
				lake_fx.append(fx)
	var ripples:=PackedVector4Array()
	for impact in lake_impacts: ripples.append(impact)
	while ripples.size()<MAX_LAKE_IMPACTS: ripples.append(Vector4(0,0,-100,0))
	for mat in lake_materials:
		mat.set_shader_parameter("lake_clock",clock)
		mat.set_shader_parameter("impact_count",lake_impacts.size())
		mat.set_shader_parameter("impacts",ripples)

func _irish_regional_scatter(detailed:bool)->void:
	_landmarks()
	# Keep existing farm shelters, but no transverse stone wall across the
	# launch fan. Buried scanned geology is installed after targets.
	if not defer_meadow_art:
		irish_meadow=IrishMeadowArt.new()
		add_child(irish_meadow)
		irish_meadow.build(self,detailed,WebProfile.compatibility(),Rect2(Vector2(-26,-52),Vector2(185,104)))
	var pine:=_import_mesh("windswept_tree")
	if pine==null:return
	var r:=RandomNumberGenerator.new()
	r.seed=55401
	var trees:Array[Transform3D]=[]
	for i in 18:
		var x:=34.0+float(i)*49.0+r.randf_range(-12.0,12.0)
		var z:=regional_profile.catchment(x,i%3)+(-1.0 if i%2==0 else 1.0)*r.randf_range(42.0,88.0)
		if normal_at(x,z).y<.82 or (has_irish_meadow_water() and lake_distance(x,z)<1.3):continue
		var sz:=r.randf_range(1.0,1.8)
		trees.append(Transform3D(Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*sz),Vector3(x,surface_fx_height(x,z)-.05,z)))
	_instances(pine,trees,"TreeCopses")
	scenery.trees(pine,trees,"windswept_tree")

func _scatter(detailed: bool) -> void:
	# Several forms of angular rocks, trees, and tufts, instanced in batches.
	var rock: Mesh=_import_mesh("boulder")
	var rtrans: Array[Transform3D]=[]
	for i in (38 if biome==0 else 65):
		var x:=rng.randf_range(-32.0,finish_x+42.0)
		var z:=rng.randf_range(-62.0,62.0)
		if absf(z)<4.0 or (biome==4 and in_lake(x,z)): continue
		var sz:=rng.randf_range(0.35,2.4)
		var b:=Basis.from_euler(Vector3(rng.randf()*0.16,rng.randf()*TAU,rng.randf()*0.24)).scaled(Vector3(sz*1.35,sz,sz))
		rtrans.append(Transform3D(b,Vector3(x,height(x,z)-sz*0.10,z)))
	if rock!=null and biome!=0:
		# Scattered cobbles separate from anchored formations; actual small
		# loose masses in accessible fields, not dense artificial barriers.
		var pebbles:=RandomNumberGenerator.new()
		pebbles.seed=11781+biome*13
		for i in 12:
			var x:=pebbles.randf_range(-15.0,finish_x-8.0)
			var z:=pebbles.randf_range(6.0,42.0)*(-1 if i%2==0 else 1)
			if biome==4 and in_lake(x,z):continue
			if surface_kind(x,z)=="LAVA" or normal_at(x,z).y<0.72:continue
			var sz:=pebbles.randf_range(0.13,0.26)
			rtrans.append(Transform3D(Basis(Vector3.UP,pebbles.randf()*TAU).scaled(Vector3.ONE*sz),Vector3(x,height(x,z),z)))
		_instances(rock,scenery.rocks(rock,rtrans),"Scree")
	if biome<=2 or biome==4:
		var vegetation_rng:=RandomNumberGenerator.new()
		vegetation_rng.seed=53339+biome*157
		var tree_id:="windswept_tree" if biome<=1 else "alpine_fir"
		var pine: Mesh=_import_mesh(tree_id)
		if pine!=null:
			# Full scanned broadleaf canopy in Ireland/Highlands; retain conifers
			# for alpine treelines. A cutout is not a translucent gray surface.
			for i in pine.get_surface_count():
				var original:=pine.surface_get_material(i) as StandardMaterial3D
				if original!=null and ("leaves" in original.resource_name or "twig" in original.resource_name):
					var leaf:=original.duplicate() as StandardMaterial3D
					leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
					leaf.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
					leaf.backlight_enabled=true
					leaf.backlight=Color(0.42,0.53,0.25) if WebProfile.compatibility() else Color(0.23,0.32,0.16)
					leaf.albedo_color=Color(1.12,1.15,0.96) if WebProfile.compatibility() else Color(1.01,1.02,0.98)
					leaf.roughness=0.88
					if tree_id=="windswept_tree":
						# Source atlas has black outside the leaf UV islands. Since
						# actual geometry defines their silhouette, dilate real
						# PBR values into the padding to avoid black distant mips.
						leaf.albedo_texture=load("res://assets/models/windswept_leaf_padded_color.png")
						leaf.normal_enabled=true
						leaf.normal_texture=load("res://assets/models/windswept_leaf_padded_normal.png")
						leaf.roughness_texture=load("res://assets/models/windswept_leaf_padded_orm.png")
						leaf.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
						leaf.ao_enabled=true
						leaf.ao_texture=leaf.roughness_texture
						leaf.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
					pine.surface_set_material(i,leaf)
			var trees: Array[Transform3D]=[]
			# Natural copses concentrated away from the rolling field. No added
			# collision obstacles; these are cosmetic and cannot alter scoring.
			for cluster in (7 if biome<=1 else 10):
				var center:=Vector2(vegetation_rng.randf_range(-32.0,finish_x+36.0),vegetation_rng.randf_range(19.0,75.0)*(-1 if cluster%2==0 else 1))
				for n in (6 if biome<=1 else 7):
					var p:=center+Vector2(vegetation_rng.randf_range(-12.0,12.0),vegetation_rng.randf_range(-10.0,10.0))
					if absf(p.y)<8.0 or normal_at(p.x,p.y).y<0.74: continue
					if biome==4:
						# Below the snowline only: no forest on the upper summit,
						# and a clear visual/physical shore at all four tarns.
						if p.x<98.0 or lake_distance(p.x,p.y)<1.32: continue
					elif biome==2 and (p.x<14.0 or normal_at(p.x,p.y).y<0.80): continue
					var scale:=vegetation_rng.randf_range(1.1,2.1) if biome<=1 else vegetation_rng.randf_range(0.68,1.32)
					trees.append(Transform3D(Basis(Vector3.UP,vegetation_rng.randf()*TAU).scaled(Vector3.ONE*scale),Vector3(p.x,height(p.x,p.y)-0.05,p.y)))
			# A few solitary field trees compose the foreground in natural scale.
			for pos in [Vector2(-13,-12),Vector2(19,15),Vector2(65,-20)] if biome<=1 else [Vector2(19,-17),Vector2(56,22),Vector2(116,-26),Vector2(154,22)]:
				if biome==4 and (pos.x<98.0 or lake_distance(pos.x,pos.y)<1.32): continue
				var scale:=1.9 if biome<=1 else 1.05
				trees.append(Transform3D(Basis(Vector3.UP,vegetation_rng.randf()*TAU).scaled(Vector3.ONE*scale),Vector3(pos.x,height(pos.x,pos.y)-0.05,pos.y)))
			_instances(pine,trees,"TreeCopses")
			scenery.trees(pine,trees,tree_id)
	if biome==0 and not defer_meadow_art:
		irish_meadow=IrishMeadowArt.new()
		add_child(irish_meadow)
		irish_meadow.build(self,detailed,WebProfile.compatibility())
	elif (biome>0 and biome<=2) or biome==4:
		var tuft:=_grass_mesh()
		var ts: Array[Transform3D]=[]
		var vr:=RandomNumberGenerator.new()
		vr.seed=9915+biome*17
		# Spatially jittered dense ground layer, plus a few taller seed heads.
		# Fewer triangles per blade than the old sparse transparent cards.
		var spacing:=3.0 if WebProfile.compatibility() else ((0.46 if biome<=1 else (0.70 if biome==2 else 0.62)) if detailed else 2.5)
		var grass_start:=-26.0 if biome<=2 else 104.0
		var nx:=ceili((finish_x+6.0-grass_start)/spacing)
		var nz:=ceili(78.0/spacing)
		for i in nx:
			for j in nz:
				var x:=grass_start+(i+vr.randf())*spacing
				var z:=-39.0+(j+vr.randf())*spacing
				var cover:=1.0-smoothstep(0.55,0.93,earth_exposure(x,z))
				if biome==2: cover*=0.56*smoothstep(0.75,0.97,normal_at(x,z).y)*smoothstep(8.0,58.0,x)
				if biome==4:
					if lake_distance(x,z)<1.18: continue
					cover*=smoothstep(104.0,123.0,x)*0.82
				var patch:=0.78+0.22*sin(x*0.38+z*0.12)*cos(z*0.26-x*0.04)
				if vr.randf()>cover*patch or normal_at(x,z).y<0.68: continue
				var sz:=vr.randf_range(0.7,1.42)*(0.68 if biome>=2 else 1.0)
				if vr.randf()<0.09: sz*=1.8
				ts.append(Transform3D(Basis(Vector3.UP,vr.randf()*TAU).scaled(Vector3(sz,sz,sz)),Vector3(x,height(x,z)-0.018,z)))
		_instances(tuft,ts,"Meadow")
	_landmarks()
	if biome<=1: _field_walls()

func outside_map(p: Vector3) -> bool:
	if regional_profile:return regional_profile.outside(p)
	# World Y is not an absolute failure plane: legitimate lower terrain can
	# be below -35 m. Fail only past the physical extent or well below its floor.
	return p.x<MAP_MIN_X-1.0 or p.x>MAP_MAX_X+1.0 or absf(p.z)>MAP_HALF_WIDTH+1.0 or p.y<height(p.x,p.z)-10.0

func reached_valley(p: Vector3) -> bool:
	if regional_profile:return regional_profile.destination(p)>=0
	# Optional broad valley milestone, not a finish, guard rail or one lane.
	return p.x>=finish_x and absf(p.z)<(48.0+biome*3.0) and p.y<height(p.x,p.z)+3.0

func _fixed_obstacles() -> void:
	var local_rng:=RandomNumberGenerator.new()
	local_rng.seed=8720+biome*167
	var source: Mesh=_import_mesh("boulder")
	var shape: Shape3D
	var measured_highland:=regional_profile!=null and regional_profile.has_method("highland_survey_snapshot")
	var actual_highland_fixed:Dictionary=HighlandSurveyTargets.fixed_sites(regional_profile) if measured_highland else {}
	hazard_count=80 if regional_profile is CalderaRadialRegion else (54 if regional_profile is CalderaRegion else (64 if regional_profile is DolomiteRadialTerrain else (48 if regional_profile and biome==1 else 3+biome*7)))
	for i in hazard_count:
		var x: float=12.0+float(i)/hazard_count*(finish_x-25.0)+local_rng.randf_range(-4.0,4.0)
		var sign_z:=1.0 if i%2==0 else -1.0
		var z: float=sign_z*local_rng.randf_range(3.5,15.0+biome*6.0)
		if measured_highland:
			if not actual_highland_fixed.has(i):continue
			var q:Vector2=actual_highland_fixed[i].p;x=q.x;z=q.y
		elif regional_profile is DolomiteRadialTerrain:
			var radial:=regional_profile as DolomiteRadialTerrain
			var a:=TAU*float(i%8)/8.0+local_rng.randf_range(.15,.32)
			var q:=radial.radial_site(a,75.0+float(i/8)*230.0+local_rng.randf_range(-25.0,25.0))
			x=q.x;z=q.y
		elif regional_profile is CalderaRadialRegion:
			var site:Vector2=regional_profile.route_point(lerpf(220.0,finish_x+120.0,float(i)/float(hazard_count)),i%8,sign_z*local_rng.randf_range(24.0,70.0))
			x=site.x;z=site.y
			if surface_kind(x,z)=="LAVA":continue
		elif regional_profile is CalderaRegion:
			x=lerpf(75.0,finish_x+60.0,float(i)/float(hazard_count))+local_rng.randf_range(-10,10)
			z=regional_profile.catchment(x,i%3)+sign_z*local_rng.randf_range(18.0,65.0)
			if surface_kind(x,z)=="LAVA":z+=12.0
		# Keep the lake clear; natural shore stones sit outside the water.
		if biome==4 and lake_distance(x,z)<1.07: z=sign_z*19.0
		var radius: float=float(actual_highland_fixed[i].radius) if measured_highland else local_rng.randf_range(0.65,1.05+biome*0.34)
		var pos:=Vector3(x,(surface_fx_height(x,z) if measured_highland else height(x,z))+radius*0.36,z)
		# Replace one existing dry, traversable rock site with a recognizable
		# eroded lava-tube arch. No ground regrading, new invisible barrier or
		# extra target ID. Radial chooses a measured dry site on the
		# default west natural descent; compact/linear retain early sites.
		var arch_candidate:=i in [22,30,38] if regional_profile is CalderaRadialRegion else i>=7 and i<=15
		if biome==3 and arch_candidate and not is_instance_valid(voxel_outcrop):
			# For compact legacy terrain use conservative distance to the
			# actual sinusoidal lava strip (gradient bound .28).
			var clear:float=regional_profile.lava_signed_distance(x,z) if regional_profile is CalderaRegion else (absf(z-8.0-2.0*sin(x*.14))-1.6)/sqrt(1.0+.28*.28)
			var n:=Vector3((surface_fx_height(x-2,z)-surface_fx_height(x+2,z))*.25,1.0,(surface_fx_height(x,z-2)-surface_fx_height(x,z+2))*.25).normalized()
			if clear>=18.0 and n.y>=.80:
				var arch:=VoxelSnowOutcrop.new();arch.name="FixedBoulder_%02d"%i
				var arch_radius:=5.2
				if arch.configure(arch_radius,not ExperimentalFeatures.runtime_requested(&"voxel_native"),true):
					add_child(arch)
					var outward:=Vector3(x-50.0,0,z).normalized() if regional_profile is CalderaRadialRegion else Vector3.RIGHT
					var forward:=outward.slide(n).normalized()
					arch.basis=Basis(n.cross(forward).normalized(),n,forward)
					arch.position=Vector3(x,surface_fx_height(x,z),z)+n*arch_radius*.74
					arch.set_meta("lava_clearance_m",clear)
					arch.set_meta("seat_normal_y",n.y)
					voxel_outcrop=arch
					continue
				arch.free()
		# One snow-covered boulder slot becomes a localized true volume.
		# Keep the existing position, stable ID, count and score eligibility.
		if biome==4 and i==16:
			var outcrop:=VoxelSnowOutcrop.new()
			outcrop.name="FixedBoulder_%02d"%i
			if outcrop.configure(radius,not ExperimentalFeatures.runtime_requested(&"voxel_native")):
				add_child(outcrop);outcrop.position=pos;voxel_outcrop=outcrop
				continue
			outcrop.free()
		var body:=StaticBody3D.new()
		body.name="FixedBoulder_%02d"%i
		if measured_highland:body.set_meta("highland_survey_radius",radius)
		body.add_to_group("terrain_obstacle")
		body.collision_layer=1
		body.collision_mask=4|8
		var pm:=PhysicsMaterial.new()
		pm.friction=0.76
		pm.bounce=0.20
		body.physics_material_override=pm
		add_child(body)
		body.position=pos
		var collider:=CollisionShape3D.new()
		var visual:=MeshInstance3D.new()
		if source!=null:
			visual.mesh=WebProfile.visual_mesh(source,650)
			var box:=source.get_aabb()
			var dimension:=maxf(box.size.x,maxf(box.size.y,box.size.z))
			var factor:=2.0*radius/maxf(dimension,0.01)
			visual.scale=Vector3.ONE*factor
			visual.position=-box.get_center()*factor
			shape=scenery.hull(source,Basis.from_scale(Vector3.ONE*factor),box.get_center())
		else:
			var sphere:=SphereShape3D.new()
			sphere.radius=radius
			shape=sphere
			var ball:=SphereMesh.new()
			ball.radius=radius
			ball.height=radius*2.0
			visual.mesh=ball
		body.add_child(visual)
		collider.shape=shape
		body.add_child(collider)

func _add_caldera_arch_family()->void:
	# One independently seated member per geomorphic radial catchment, at
	# pre-authored elevation bands across the mountain. Do not select by
	# a test drive, live tire path or score. Replace existing physical slots.
	# The original featured west arch retains exact identity and geometry.
	var start_band:=[2,3,5,7,2,4,2,7] if regional_profile is CalderaErodedRegion else [1,3,5,7,2,4,2,6]
	var radii:=[3.1,3.8,4.2,2.7,3.6,4.4,5.2,3.2]
	var variants:=[1,2,1,2,2,1,0,2]
	if is_instance_valid(voxel_outcrop) and voxel_outcrop.volcanic:
		voxel_outcrop.set_meta("radial_catchment",6)
		voxel_outcrop.set_meta("elevation_band",floori(float(str(voxel_outcrop.name).get_slice("_",1).to_int())/8.0))
	for branch in 8:
		if branch==6 and is_instance_valid(voxel_outcrop):continue
		for band in range(start_band[branch],10):
			var id:=branch+band*8
			if id>=hazard_count:break
			var old:=get_node_or_null("FixedBoulder_%02d"%id) as StaticBody3D
			if not is_instance_valid(old) or old is VoxelSnowOutcrop:continue
			var x:=old.position.x;var z:=old.position.z
			var p:=Vector2(x,z);var radius:float=radii[branch]
			var clear:float=regional_profile.lava_signed_distance(x,z)
			var n:=Vector3((surface_fx_height(x-2,z)-surface_fx_height(x+2,z))*.25,1.0,(surface_fx_height(x,z-2)-surface_fx_height(x,z+2))*.25).normalized()
			if clear<radius+19.0 or n.y<.82:continue
			# The actual target layout is already built. Do not cover a target
			# site or intersect a neighboring existing rigid prop.
			var blocked:=false
			for t in targets.get_children():
				if t is Node3D and p.distance_to(Vector2(t.position.x,t.position.z))<radius+1.5:blocked=true;break
			if blocked:continue
			for other in get_children():
				if other==old or not other is StaticBody3D or not other.is_in_group("terrain_obstacle"):continue
				var other_r:float=other.radius_m if other is VoxelSnowOutcrop else 2.5
				if p.distance_to(Vector2(other.position.x,other.position.z))<radius+other_r+1.0:blocked=true;break
			if blocked:continue
			var outward:=Vector3(x-50.0,0,z).normalized();var forward:=outward.slide(n).normalized()
			var basis:=Basis(n.cross(forward).normalized(),n,forward)
			var seat:=Vector3(x,surface_fx_height(x,z),z)+n*radius*.74
			# Two independently supported arch feet sampled on actual regional
			# collision height; no floating or materially buried footings.
			var min_gap:=INF;var max_gap:=-INF
			for side in [-.72,.72]:
				for depth in [-.23,.23]:
					var q:=seat+basis*Vector3(side*radius,-.77*radius,depth*radius)
					var gap:=q.y-surface_fx_height(q.x,q.z)
					min_gap=minf(min_gap,gap);max_gap=maxf(max_gap,gap)
			if max_gap>maxf(.40,radius*.18) or min_gap<-maxf(.88,radius*.30):continue
			var arch:=VoxelSnowOutcrop.new();arch.name=old.name
			if not arch.configure(radius,not ExperimentalFeatures.runtime_requested(&"voxel_native"),true,variants[branch]):arch.free();continue
			remove_child(old);old.queue_free()
			add_child(arch);arch.basis=basis;arch.position=seat
			arch.set_meta("lava_clearance_m",clear);arch.set_meta("seat_normal_y",n.y)
			arch.set_meta("radial_catchment",branch);arch.set_meta("elevation_band",band)
			arch.set_meta("foot_gap_min_m",min_gap);arch.set_meta("foot_gap_max_m",max_gap)
			voxel_outcrops.append(arch)
			if not is_instance_valid(voxel_outcrop) and branch==6:voxel_outcrop=arch
			break
	if not is_instance_valid(voxel_outcrop) and not voxel_outcrops.is_empty():voxel_outcrop=voxel_outcrops[0]

func _import_mesh(id: String) -> Mesh:
	var path:="res://assets/models/"+id+".glb"
	if not ResourceLoader.exists(path): return null
	var object: Node=load(path).instantiate()
	var found:=object.find_children("*","MeshInstance3D",true,false)
	var mesh: Mesh=found[0].mesh if not found.is_empty() else null
	object.free()
	return mesh

func _grass_mesh() -> Mesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sample the actual blade photographs inside their opaque leaf island,
	# but model the silhouette as a tapering ribbon. This keeps fine grass
	# opaque/depth-tested instead of a pile of alpha-scissor black cards.
	var v:=RandomNumberGenerator.new()
	v.seed=4439
	for blade in 9:
		var angle:=v.randf()*TAU
		var direction:=Vector3(cos(angle),0,sin(angle))
		var p:=direction*v.randf_range(0.0,0.14)
		var h:=v.randf_range(0.075,0.23)
		var width:=v.randf_range(0.011,0.023)
		var side:=direction.cross(Vector3.UP)*width
		var shade:=v.randf_range(0.84,1.13)
		var c:=Color(shade,shade,shade,1.0)
		var verts: Array[Vector3]=[]
		var uvs: Array[Vector2]=[]
		var weights:Array[float]=[]
		# 2 segments + tip, store blade height in UV2 for wind deformation.
		for k in 3:
			var f:=float(k)/2.0
			var center:=p+Vector3.UP*h*f+direction*h*f*f*0.56
			var tapered:=maxf(0.04,1.0-f)*1.0
			for sign_v in [-1,1]:
				verts.append(center+side*sign_v*tapered)
				uvs.append(Vector2(0.54+f*0.20,0.943+f*0.008+float(sign_v)*0.002))
				weights.append(f)
		for k in [0,1,2,1,3,2,2,3,4,3,5,4]:
			s.set_color(c)
			s.set_uv(uvs[k])
			s.set_uv2(Vector2(0,weights[k]))
			s.add_vertex(verts[k])
	s.generate_normals()
	s.generate_tangents()
	var mesh:=s.commit()
	meadow_material=ShaderMaterial.new()
	if DesktopVisualQuality.active():
		meadow_material.shader=preload("res://shaders/meadow_desktop.gdshader")
		meadow_material.set_shader_parameter("blade_albedo",load("res://assets/terrain/grass_desktop_albedo.png"))
		meadow_material.set_shader_parameter("blade_normal",load("res://assets/terrain/grass_desktop_normal.png"))
	else:
		meadow_material.shader=preload("res://shaders/meadow_wind.gdshader")
		meadow_material.set_shader_parameter("blade_albedo",preload("res://assets/terrain/grass_atlas_albedo.jpg"))
		meadow_material.set_shader_parameter("blade_normal",preload("res://assets/terrain/grass_atlas_normal.jpg"))
		meadow_material.set_shader_parameter("blade_alpha",preload("res://assets/terrain/grass_atlas_alpha.png"))
	meadow_material.set_shader_parameter("wind_strength",1.0+biome*0.24)
	mesh.surface_set_material(0,meadow_material)
	return mesh

func _field_walls() -> void:
	if biome==0 and is_instance_valid(farm_props):
		farm_props.build_walls()
		return
	# Three disconnected, cross-field stone walls. They are genuine collisions,
	# not scene-long side barriers. Large gaps and exterior land are traversable.
	var stone:=SphereMesh.new()
	stone.radial_segments=7
	stone.rings=4
	stone.radius=0.5
	stone.height=1.0
	var mat:=_mat(Color("#7d8170"),0.97)
	mat.albedo_texture=load("res://assets/terrain/rock_ground_albedo.jpg")
	stone.material=mat
	var transforms: Array[Transform3D]=[]
	var local_rng:=RandomNumberGenerator.new()
	local_rng.seed=9090+biome
	var sections: Array[Vector3]=[Vector3(32,-30,-12),Vector3(61,14,32),Vector3(88,-32,-15)]
	for section in sections:
		var length: float=section.z-section.y
		var stones:=ceili(length/0.75)
		for i in stones:
			var z: float=section.y+i*0.75
			var x: float=section.x+0.18*(z-section.y)+0.4*sin(z*0.22)
			for row in 2:
				var pos:=Vector3(x,height(x,z)+0.26+row*0.28,z+row*0.25)
				var sc:=Vector3(local_rng.randf_range(0.7,0.92),local_rng.randf_range(0.39,0.52),local_rng.randf_range(0.75,1.03))
				transforms.append(Transform3D(Basis(Vector3.UP,local_rng.randf_range(-0.4,0.4)).scaled(sc),pos))
		# Short segments conform to the sloping terrain instead of an invisible wall across the world.
		for i in ceili(length/3.0):
			var z: float=section.y+minf(length-1.0,i*3.0+1.5)
			var x: float=section.x+0.18*(z-section.y)+0.4*sin(z*0.22)
			var body:=StaticBody3D.new()
			body.name="FieldWall_%02d_%02d"%[int(section.x),i]
			body.add_to_group("field_wall")
			body.collision_layer=1
			body.collision_mask=4|8
			add_child(body)
			body.position=Vector3(x,height(x,z)+0.38,z)
			body.rotation.y=atan(0.18)
			var collider:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(0.9,0.75,2.95)
			collider.shape=shape
			body.add_child(collider)
	_instances(stone,transforms,"DryStoneWalls")

func _landmarks() -> void:
	if biome==0:
		farm_props=IrishFarmProps.new()
		farm_props.name="IrishFarmProps"
		add_child(farm_props)
		farm_props.configure(self)
		farm_props.build_shelters()
		return
	# Hand-built course markers and little outpost structures; no invisible collision.
	if biome==5:
		var pole:=_mat(Color("#827d72"),0.85)
		var flag:=_mat(Color("#d84e2a"),0.8)
		for i in 8:
			var x: float=5.0+i*26.0
			var z: float=5.2*(-1.0 if i%2==0 else 1.0)
			var foot:=TerrainSupport.range_at(Vector2(x,z),Vector2(.065,.065),0.0,Callable(self,"height"))
			var y:float=foot.high
			var post:=TerrainSupport.post(Vector2(x,z),.065,.065,y+1.6,Callable(self,"height"))
			_prop(post.size,post.position,pole,Basis.IDENTITY,"flag_post")
			_prop(Vector3(0.60,0.31,0.05),Vector3(x+0.28,y+1.43,z),flag)
		return
	var wood:=_mat(Color("#584633"),0.92)
	var roof:=_mat(Color("#485358") if biome!=3 else Color("#743a28"),0.67,0.35)
	for station in (8 if regional_profile is CalderaRadialRegion else 3):
		var x:=5.0+station*(finish_x-18.0)/3.0
		var z:float=[-14.0,19.0,-29.0][station%3]
		if regional_profile is CalderaRadialRegion:
			var site:Vector2=regional_profile.route_point(360.0+station*180.0,station,36.0 if station%2 else -36.0)
			x=site.x;z=site.y
		elif regional_profile is CalderaRegion:
			x=[285.0,980.0,1695.0][station]
			z=regional_profile.catchment(x,station)+[-42.0,32.0,48.0][station]
		elif regional_profile and biome==1:
			x=finish_x+float(station-1)*35.0
			z=regional_profile.catchment(x,station)+[18.0,-25.0,23.0][station]
		# Preserve original XZ sites/roof dimensions and body creation order.
		# One common roof datum, each real support extended down its own soil;
		# no terrain flattening and no posts suspended over the downhill side.
		var span:=TerrainSupport.range_at(Vector2(x,z),Vector2(4.2,3.2),0.0,Callable(self,"height"))
		var y:float=span.high
		var roof_top:=y+2.7
		for sx in [-1,1]:
			for sz in [-1,1]:
				var post:=TerrainSupport.post(Vector2(x+sx*1.8,z+sz*1.2),.16,.16,roof_top,Callable(self,"height"))
				_prop(post.size,post.position,wood,Basis.IDENTITY,"shelter_post")
		_prop(Vector3(4.2,0.15,3.2),Vector3(x,roof_top,z),roof,Basis.IDENTITY,"shelter_roof")
		_prop(Vector3(3.6,1.6,0.13),Vector3(x,y+1.1,z-1.2),wood,Basis.IDENTITY,"shelter_cladding")
		var fence_bases:Array[float]=[]
		for j in 4:
			var foot:=TerrainSupport.range_at(Vector2(x+j*1.3,z+4.0),Vector2(.11,.11),0.0,Callable(self,"height"))
			fence_bases.append(float(foot.high))
		for j in 4:
			var post:=TerrainSupport.post(Vector2(x+j*1.3,z+4.0),.11,.11,fence_bases[j]+1.1,Callable(self,"height"))
			_prop(post.size,post.position,wood,Basis.IDENTITY,"fence_post")
			if j<3:
				var a:=Vector3(x+j*1.3,fence_bases[j]+.82,z+4.0)
				var b:=Vector3(x+(j+1)*1.3,fence_bases[j+1]+.82,z+4.0)
				var rail:=b-a
				_prop(Vector3(rail.length(),.11,.11),(a+b)*.5,wood,Basis(Vector3.BACK,atan2(rail.y,rail.x)),"fence_rail")
		var signpost:=Label3D.new()
		signpost.text=["NORTH ASH","NE VENT","EAST RIFT","SE CRATER FAN","SOUTH BASALT","SW SHELF","WEST RIDGE","NW REFUGE"][station] if regional_profile is CalderaRadialRegion else (["ASH BASIN","CALDERA RIDGE","BASALT REFUGE"][station] if regional_profile is CalderaRegion else (["WEST MOOR","GLEN LODGE","EAST LOCH"][station] if regional_profile and biome==1 else "SECTOR %02d"%[station+1]))
		signpost.font_size=42
		signpost.pixel_size=0.008
		signpost.modulate=Color("#f8c56d")
		signpost.outline_size=8
		signpost.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		add_child(signpost)
		signpost.position=Vector3(x,y+3.0,z)

func _prop(size: Vector3,pos: Vector3,mat: Material,basis:=Basis.IDENTITY,role:="") -> void:
	var mi:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=size
	mi.mesh=box
	mi.material_override=mat
	add_child(mi)
	mi.transform=Transform3D(basis,pos)
	if not role.is_empty():mi.set_meta("structure_role",role)
	if is_instance_valid(scenery):
		var body:=scenery.box(size,pos,"timber",basis)
		if body!=null and not role.is_empty():
			body.set_meta("structure_role",role)
			mi.set_meta("structure_body",str(body.name))

func _instances(mesh: Mesh, transforms: Array[Transform3D], label: String) -> void:
	if biome>=2 and label in ["TreeCopses","Meadow","DistantCliffScans"]:
		var origins:=PackedVector3Array()
		for tr in transforms: origins.append(tr.origin)
		regional_art_origins[label]=origins
	var cells: Dictionary={}
	var tile:=12.0 if label=="Meadow" else 24.0
	for tr in transforms:
		var k:=Vector2i(floori(tr.origin.x/tile),floori(tr.origin.z/tile))
		if not cells.has(k): cells[k]=[]
		cells[k].append(tr)
	for k in cells:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=WebProfile.visual_mesh(mesh,1800 if label=="TreeCopses" else 420)
		mm.instance_count=cells[k].size()
		var origin:=Vector3(k.x*tile,0,k.y*tile)
		for i in mm.instance_count:
			var tr: Transform3D=cells[k][i]
			tr.origin-=origin
			mm.set_instance_transform(i,tr)
		var inst:=MultiMeshInstance3D.new()
		inst.name=label+"_%d_%d"%[k.x,k.y]
		inst.multimesh=mm
		if label=="Meadow":
			inst.visibility_range_end=52.0 if DesktopVisualQuality.active() else 30.0
			inst.visibility_range_end_margin=0.0 if DesktopVisualQuality.active() else 8.0
			inst.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meadow_cells.append(inst)
		if WebProfile.compatibility():
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label=="TreeCopses":
			inst.lod_bias=.40 if WebProfile.compatibility() else 1.15
			inst.visibility_range_end=82.0 if WebProfile.compatibility() else 200.0
		add_child(inst)
		inst.position=origin

func _mat(c: Color, rough: float, metallic: float=0.0) -> StandardMaterial3D:
	return LabArena.material(c,metallic,rough)

func spawn_targets() -> void:
	for child in targets.get_children():
		targets.remove_child(child)
		child.queue_free()
	for child in debris.get_children():
		debris.remove_child(child)
		child.queue_free()
	target_count=0
	regional_prop_cursor=0
	regional_cartons.clear()
	wildlife.clear()
	if has_actual_dingle_c():return
	if regional_profile is KilaueaSurveyRegion:
		caldera_expedition_sites=CalderaExpeditionTargets.build_survey(self,regional_profile)
		return
	if regional_profile is CalderaRadialRegion:
		_spawn_caldera_radial_targets()
		_ensure_regional_catalog_coverage()
		return
	if regional_profile is CalderaRegion:
		_spawn_caldera_region_targets()
		_ensure_regional_catalog_coverage()
		return
	if regional_profile:
		var layout:Array[Dictionary]=[]
		if regional_profile.has_method("highland_survey_snapshot"):
			var fixed:Array[Vector3]=[]
			for body in find_children("*","StaticBody3D",true,false):
				if body.has_meta("highland_survey_radius"):fixed.append(Vector3(body.position.x,body.position.z,float(body.get_meta("highland_survey_radius"))))
			layout=HighlandSurveyTargets.generate(regional_profile,fixed)
		elif regional_profile is DolomiteRadialTerrain:layout=DolomiteRadialTargetLayout.generate(regional_profile as DolomiteRadialTerrain)
		elif regional_profile is IrishMappedTerrain:layout=IrishMappedTargetLayout.generate(regional_profile)
		elif biome==1:layout=RegionalTargetLayout.generate(regional_profile)
		else:layout=IrishRegionalTargetLayout.generate(regional_profile)
		for spec in layout:
			var site:Vector2=spec.get("site",spec.get("position"))
			_add_site(site.x,site.y,spec.kind,spec.light_mass)
			var target:=targets.get_child(targets.get_child_count()-1)
			if regional_profile.has_method("highland_survey_snapshot"):target.set_meta("source_sector",spec.get("source_sector",-1))
			for visual in target.find_children("*","MeshInstance3D",true,false):
				visual.visibility_range_end=(260.0 if WebProfile.compatibility() else 420.0) if biome==1 else (240.0 if WebProfile.compatibility() else 380.0)
				visual.visibility_range_end_margin=30.0
		if not regional_profile.has_method("highland_survey_snapshot"):_ensure_regional_catalog_coverage()
		return
	# One deliberately accessible launch target; everything else occupies
	# individual sites, never the repeated crate/barrel/animal triplets.
	if biome<4: _add_site(2.0,0.0,1)
	var sampler:=RandomNumberGenerator.new()
	sampler.seed=852441+biome*19
	var placed: Array[Vector2]=[]
	if biome<4: placed.append(Vector2(2,0))
	var species: Array=[3,5,6,4,7,8] if biome==0 else [6,4,7,8]
	var x_max:=130.0 if biome==4 else finish_x-8.0
	var attempts:=0
	while target_count<51 and attempts<2000:
		attempts+=1
		var px:=sampler.randf_range(6.0 if biome<4 else 18.0,x_max)
		var pz:=sampler.randf_range(-48.0-biome*2,48.0+biome*2)
		if target_count<12:
			# Some isolated obstacles intersect natural downhill trajectories.
			pz=sampler.randf_range(-6.0,6.0) if biome<4 else sampler.randf_range(3.0,10.0)*(1.0 if target_count%2==0 else -1.0)
		var site:=Vector2(px,pz)
		if placed.any(func(other):return other.distance_to(site)<4.8): continue
		if in_lake(px,pz) or surface_kind(px,pz)=="LAVA": continue
		if normal_at(px,pz).y<0.7: continue
		var kind:=2
		if biome<=1 and absf(pz)>5.0 and sampler.randf()<0.72:
			# Farm livestock prefer broad gentle meadows; woodland species
			# use the flanks, away from the scattered equipment.
			var habitat: Array=species if biome==1 else ([3,5,6] if absf(pz)<29.0 else [4,7,8])
			kind=habitat[sampler.randi_range(0,habitat.size()-1)]
		elif sampler.randf()<0.46: kind=sampler.randi_range(0,1)
		_add_site(px,pz,kind)
		placed.append(site)
	_ensure_regional_catalog_coverage()

func _ensure_regional_catalog_coverage()->void:
	# All original target seats/IDs and genuine light cartons are retained.
	# If the original habitat contains too few equipment sites, add only
	# the missing unique types on safe, dispersed distant flanks.
	var ids:=RegionalTargetCatalog.ids(biome)
	if regional_prop_cursor>=ids.size():return
	var b:=physical_bounds()
	var r:=RandomNumberGenerator.new()
	r.seed=851046+biome*13
	var attempts:=0
	while regional_prop_cursor<ids.size() and attempts<1200:
		attempts+=1
		var point:=Vector2(r.randf_range(maxf(28.0,float(b[0])+12.),minf(finish_x-8.0,float(b[1])-12.)),r.randf_range(float(b[2])+10.0,float(b[3])-10.0))
		if regional_profile is IrishMappedTerrain and not regional_profile.open_site(point):continue
		if absf(point.y)<(75.0 if regional_profile else 20.0):continue
		if outside_map(Vector3(point.x,height(point.x,point.y),point.y)) or in_lake(point.x,point.y) or surface_kind(point.x,point.y) in ["LAVA","WATER","ICE"]:continue
		if normal_at(point.x,point.y).y<.76:continue
		var gap:=12.0 if regional_profile else 5.2
		if targets.get_children().any(func(t):return Vector2(t.position.x,t.position.z).distance_to(point)<gap):continue
		if is_instance_valid(scenery) and scenery.fixed.any(func(t):return Vector2(t.position.x,t.position.z).distance_to(point)<2.5):continue
		_add_site(point.x,point.y,2)

# Deterministic separate expedition sites. Small supply cartons reuse
# real 180g movable bodies; heavy targets further down each route.
func _spawn_caldera_region_targets()->void:
	var placed:Array[Vector2]=[]
	# Real early natural-trajectory measurements showed the tire's heading
	# curves toward the slope (roughly .76 of launch tangent). Deliberately
	# authored reachable expedition sites use this static level-design
	# calibration. They never track or move to the tire during a run.
	var stations:=[Vector2(3.0,-1.62),Vector2(7.21,2.70),Vector2(12.0,2.1),Vector2(24.0,-5.7),Vector2(38.0,6.8),Vector2(53.0,-12.0),Vector2(68.0,14.4),Vector2(91.0,-21.0),Vector2(118.0,23.0),Vector2(152.0,-40.0),Vector2(180.0,39.0)]
	for p in stations:
		if surface_kind(p.x,p.y)!="LAVA":
			_caldera_carton(p)
			placed.append(p)
	for launch_angle in [-44.0,-30.0,-18.0,-8.0,8.0,18.0,30.0,44.0]:
		for i in 6:
			var x:float=[9.0,17.0,31.0,44.0,63.0,82.0][i]+sin(launch_angle*.13+i)*.26
			var z:=tan(deg_to_rad(launch_angle))*(x+12.0)*.76
			var site:=Vector2(x,z)
			if surface_kind(x,z)=="LAVA" or placed.any(func(old):return old.distance_to(site)<2.4):continue
			_caldera_carton(site)
			placed.append(site)
	var r:=RandomNumberGenerator.new()
	r.seed=819243
	for branch in 3:
		for i in 59:
			var x:=lerpf(85.0,finish_x+65.0,float(i)/58.0)+r.randf_range(-12.0,12.0)
			var z:=regional_profile.catchment(x,branch)+r.randf_range(-46.0,46.0)
			if x<225.0 and absf(z)<4.0:z+=7.0 if z>=0 else -7.0
			var site:=Vector2(x,z)
			if surface_kind(x,z)=="LAVA" or normal_at(x,z).y<.72 or placed.any(func(old):return old.distance_to(site)<10.0):continue
			if i%3==0:_caldera_carton(site)
			else:_add_site(x,z,0 if i%3==0 else (1 if i%3==1 else 2))
			placed.append(site)
	for t in targets.get_children():
		for v in t.find_children("*","MeshInstance3D",true,false):
			v.visibility_range_end=260.0 if WebProfile.compatibility() else 420.0
			v.visibility_range_end_margin=30.0
func _spawn_caldera_radial_targets()->void:
	var profile:=regional_profile as CalderaRadialRegion
	var placed:Array[Vector2]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=82067
	# Separate rim expedition cartons in all bearings, physically parked
	# until local tiles are active. Never spawn targets on the live tire.
	for i in 12:
		var theta:=TAU*float(i)/12.0
		for j in 4:
			var dist:float=[19.0,33.0,54.0,83.0][j]
			var site:=Vector2(-12.0,0.0)+Vector2(cos(theta),sin(theta))*dist
			if surface_kind(site.x,site.y)=="LAVA" or normal_at(site.x,site.y).y<.65 or placed.any(func(old):return old.distance_to(site)<3.0):continue
			_caldera_carton(site);placed.append(site)
	for branch in 8:
		for i in 22:
			var radius:=lerpf(155.0,finish_x+100.0,float(i)/21.0)+rng.randf_range(-18.0,18.0)
			var site:Vector2=profile.route_point(radius,branch,rng.randf_range(-55.0,55.0))
			if surface_kind(site.x,site.y)=="LAVA" or normal_at(site.x,site.y).y<.72 or placed.any(func(old):return old.distance_to(site)<12.0):continue
			if i%3==0:_caldera_carton(site)
			else:_add_site(site.x,site.y,i%3)
			placed.append(site)
	for t in targets.get_children():
		for v in t.find_children("*","MeshInstance3D",true,false):
			v.visibility_range_end=260.0 if WebProfile.compatibility() else 420.0
			v.visibility_range_end_margin=30.0

func _caldera_carton(site:Vector2)->void:
	var t:=DescentTarget.new()
	t.kind=0
	t.career_light_mass=CareerLightCarton.MASS
	t.target_id="B3-SITE-%03d"%target_count
	t.name=t.target_id
	var normal:=normal_at(site.x,site.y)
	var tx:Vector3=(Vector3.RIGHT-normal*normal.x).normalized()
	var y:=surface_fx_height(site.x,site.y)+DescentTarget.LIGHT_SIZE.y*.5
	t.transform=Transform3D(Basis(tx,normal,tx.cross(normal)),Vector3(site.x,y,site.y))
	targets.add_child(t)
	regional_cartons.append(t)
	target_count+=1

func _irish_dry_target_site(p:Vector2)->Vector2:
	# Keep actual original target identity/count and only move an authored
	# site whose new physical water would otherwise submerge the prop.
	if not has_irish_meadow_water() or not in_lake(p.x,p.y):return p
	for radius in [4.,7.,10.,14.,20.,28.]:
		for i in 12:
			var q:Vector2=p+Vector2.from_angle(TAU*float(i)/12.)*radius
			if outside_map(Vector3(q.x,height(q.x,q.y),q.y)) or lake_distance(q.x,q.y)<1.15 or normal_at(q.x,q.y).y<.85:continue
			if targets.get_children().any(func(t):return Vector2(t.position.x,t.position.z).distance_to(q)<2.4):continue
			return q
	return p
func _add_site(px: float,pz: float,kind: int,light_mass:float=0.0) -> void:
	if has_irish_meadow_water():
		var resolved:=_irish_dry_target_site(Vector2(px,pz))
		px=resolved.x;pz=resolved.y
	var target:=DescentTarget.new()
	target.kind=kind
	target.career_light_mass=light_mass
	target.target_id="B%d-SITE-%02d"%[biome,target_count]
	target.name=target.target_id
	# Never replace a parked/light carton, animal, starter, or an early
	# compact crate that CareerStageTargets will convert to a light carton.
	if kind<3 and light_mass<=0.0 and target_count>=5 and not (regional_profile==null and biome<=1 and kind==0 and px<=25.0 and absf(pz)<=11.0):
		var ids:=RegionalTargetCatalog.ids(biome)
		if regional_prop_cursor<ids.size() or target_count%5!=0:
			target.prop_catalog_id=ids[regional_prop_cursor%ids.size()]
			regional_prop_cursor+=1
	target.position=Vector3(px,(surface_fx_height(px,pz) if regional_profile else height(px,pz))+(DescentTarget.LIGHT_SIZE.y*.5+.015 if light_mass>0.0 else .53),pz)
	target.rotation.z=atan2(-normal_at(px,pz).x,normal_at(px,pz).y)
	if not target.prop_catalog_id.is_empty() or (regional_profile!=null and regional_profile.has_method("highland_survey_snapshot") and kind<3):
		var n:=normal_at(px,pz)
		var axis:=Vector3.RIGHT.slide(n).normalized()
		target.basis=Basis(axis,n,axis.cross(n))
	if kind>=3: target.rotation.y=TAU*float(abs(target.target_id.hash())%1000)/1000.0
	targets.add_child(target)
	if regional_profile and (light_mass>0.0 or is_instance_valid(target.moving_body)):regional_cartons.append(target)
	if kind>=3: wildlife.append(target)
	target_count+=1

func _spawn_birds() -> void:
	# Separate flocks with altitude and species appropriate to the stage.
	# High alpine birds appear on accessible lower shoulders, not inside lava.
	var flock_count:=3 if biome<=2 else (2 if biome<=4 else 1)
	for flock in flock_count:
		var x: float=3.0+float(flock)*(finish_x-22.0)/maxf(float(flock_count),1.0)
		if biome==5: x=finish_x*0.6
		var z: float=([3.5,-21.0,22.0][flock] if biome!=3 else -22.0)
		if biome==0 and flock==0: z=-3.5
		if regional_profile is IrishMappedTerrain:
			var location:=IrishMappedTerrain.START+Vector2.from_angle(IrishMappedTerrain.LAUNCH_AIM)*float(35+flock*140)
			x=location.x;z=location.y
		if regional_profile is CalderaRadialRegion:
			var site:Vector2=regional_profile.route_point(570.0+flock*550.0,flock*4,62.0)
			x=site.x;z=site.y
		elif regional_profile!=null and regional_profile.has_method("highland_survey_snapshot"):
			var theta:=TAU*float(flock)/3.
			var site:Vector2=regional_profile.call("safe_radial_site",theta,130.+float(flock)*200.,.50,15.,20.)
			if not site.is_finite():continue
			x=site.x;z=site.y
		var y: float=height(x,z)
		for i in 4:
			var bird:=LivingBird.new()
			add_child(bird)
			bird.configure("B%d-BIRD-%d-%d"%[biome,flock,i],Vector3(x,y,z),float(i)*0.43+float(flock)*1.6,Vector2(7.5+flock*2.4+i*0.7,7.0+flock*2.1+i*0.7),2.6+biome*0.44+i*0.48,0 if biome==0 else (1 if biome==1 or biome==3 else 2),self)
			birds.append(bird)

func step_life(delta: float,tire_position: Vector3,tire_motion: float) -> void:
	life_clock+=delta
	if is_instance_valid(dingle_c_low_habitat):dingle_c_low_habitat.observe_actual_tread(delta,tire_position,tire_motion)
	if is_instance_valid(dingle_c_living_fauna):dingle_c_living_fauna.step(delta)
	if is_instance_valid(highland_survey_ecology):highland_survey_ecology.step(delta,tire_position,tire_motion)
	if is_instance_valid(regional_upland_landscape):regional_upland_landscape.step(delta,tire_position,tire_motion)
	if is_instance_valid(caldera_vfx):caldera_vfx.step(delta,tire_position)
	if is_instance_valid(caldera_lava_geometry):caldera_lava_geometry.step(delta)
	if is_instance_valid(caldera_biome_scatter):caldera_biome_scatter.step(delta,tire_position)
	_update_lake_material()
	if is_instance_valid(regional_drift):
		regional_drift.position=tire_position
		regional_drift_material.set_shader_parameter("weather_clock",life_clock)

	# Desktop blade meshes are permanently excluded from directional shadow
	# maps. Moving a tire across the 14m cutoff used to switch entire 12m
	# patches in and out every .4s: a visible shadow pop. Their stable AO,
	# photographed ground cover and tree/prop/tire shadows remain. Keep the
	# previously shipped browser's behavior separate from this native pass.
	if not WebProfile.compatibility() and not DesktopVisualQuality.active() and life_clock>=meadow_shadow_clock:
		meadow_shadow_clock=life_clock+0.4
		for cell in meadow_cells:
			var p:=cell.position+Vector3(6,0,6)
			var near:=Vector2(p.x-tire_position.x,p.z-tire_position.z).length()<14.0
			cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for bird in birds:
		bird.step(life_clock,delta)
	for target in wildlife:
		if not is_instance_valid(target): continue
		if target.knocked_down or (target.broken and not target.recovered):
			target.impact_step(delta)
			if is_instance_valid(regional_stream):target.sync_inert_stream(regional_stream,tire_position)
		else: target.graze(life_clock)
	if is_instance_valid(irish_meadow):irish_meadow.step(delta,tire_position,tire_motion)
	if is_instance_valid(meadow_material):
		meadow_material.set_shader_parameter("wind_clock",life_clock)
		meadow_material.set_shader_parameter("tire_position",tire_position)
		meadow_material.set_shader_parameter("tire_motion",tire_motion)
	if is_instance_valid(ground_material):
		ground_material.set_shader_parameter("wind_clock",life_clock)
		if regional_landcover_art!=null and regional_landcover_art.distance_damping_active:
			ground_material.set_shader_parameter("irish_mosaic_tire_anchor",Vector2(tire_position.x,tire_position.z))
			ground_material.set_shader_parameter("irish_mosaic_tire_anchor_valid",true)


func freeze_wildlife_impacts(enable: bool) -> void:
	for target in wildlife:
		if is_instance_valid(target): target.freeze_impact(enable)
