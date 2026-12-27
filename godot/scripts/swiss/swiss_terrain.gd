class_name SwissTerrain
extends Node3D
## Actual Swiss 2023 national DTM, sampled at 10m, true metre scale. +X east, +Z south.
## Height queries are sampled from the same exact triangles as near collision.
const DEM=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
const CHUNK_CELLS:=64
const CHUNK_M:=640.0
const CHUNKS:=16
const COARSE_STRIDE:=8
const DESKTOP_COARSE_STRIDE:=4
func visual_coarse_stride()->int:
	return COARSE_STRIDE if OS.has_feature("web") or "--baseline-swiss-mature" in OS.get_cmdline_user_args() else DESKTOP_COARSE_STRIDE
const CRAG_LOD=preload("res://scripts/swiss/swiss_crag_lod_policy.gd")
var crag_lod_enabled:=false
func visual_coarse_stride_for_chunk(k:Vector2i)->int:
	return CRAG_LOD.stride(k,visual_coarse_stride(),crag_lod_enabled)
const COLLISION_GROUP:="swiss_snow_surface"
const TRUE_SUMMIT_M:=Vector2(-1280,900)
const SOUTHWEST_RIDGE_M:=Vector2(-400,460)
var radial_launch:=true
var survey_detail_enabled:=false
var survey_detail:SwissSurveyDetail
const LAST_LIGHT=preload("res://scripts/swiss/swiss_last_light_survey_slice.gd")
var last_light_surface:Variant
const SOURCE_STREAM=preload("res://scripts/swiss/swiss_stage_source_neighborhood_streamer.gd")
const REGIONAL_STREAM=preload("res://scripts/swiss/swiss_regional_source_streamer.gd")
var regional_source:=false
var regional_photo:Variant
var regional_road:SwissRegionalRoadMask
var regional_legacy_hold:Dictionary={}
var regional_restore_bypass:=false
var regional_last_commit_tick:=-100000
var source_stream:Variant
var source_stream_owner:=false
var source_stream_tick:=-1
var source_ownership_events:Array[Dictionary]=[]

var detail_patch_nodes:Dictionary={}
var detail_height_grids:Dictionary={}
const DETAIL_GRID_WIDTH:=83 # 81 source posts + one neighbor border each side
var detail_patch_builds:=0
var detail_patch_max_ms:=0.0
var detail_patch_total_ms:=0.0
var detail_thread:=Thread.new()
var detail_worker:SwissSurveyPatchBuilder
var detail_thread_supported:=true
var detail_thread_key:=Vector2i(-999,-999)
var detail_prepared:Dictionary={}
var detail_rejected:Dictionary={}
var detail_ready_hits:=0
var detail_sync_builds:=0
var detail_join_waits:=0
var detail_max_join_ms:=0.0
var detail_max_ready_upload_ms:=0.0
var detail_prefetch_tick:=0
var peak_detail_prepared:=0
# Artist-authored gameplay settlements on selected genuine valley benches,
# not surveyed buildings/roads. The E valley site is actually visible.
const VALLEYS:=[{"id":"east","name":"Steinbach","lv95":Vector2(2785520,1190390)},
{"id":"north","name":"Schneedorf","lv95":Vector2(2780720,1195430)},
{"id":"west","name":"Alpenfeld","lv95":Vector2(2778160,1191830)},
{"id":"south","name":"Talwiese","lv95":Vector2(2783056,1186224)},
{"id":"east_summit_view","name":"Bergwinkel","lv95":Vector2(2784880,1189640)},
{"id":"southwest_meadow","name":"Alpenwiese","lv95":Vector2(2777360,1187360)}]
const POND_LOCS:=[Vector2(1750,-660),Vector2(-1130,-710),Vector2(4400,470),Vector2(2230,4540)]
var ponds:Array[Dictionary]=[]
var release_m:=Vector2(-10,10)
var visual_material:ShaderMaterial
var scenic_ring:SwissScenic
var surveyed_skyline:SwissSurveyedSkyline
var coarse:Dictionary={}
var fine:Dictionary={}
var current_key:=Vector2i(-999,-999)
var predicted_key:=Vector2i(-999,-999)
var snow_front_keys:Array[Vector2i]=[]
var total_builds:=0
var max_resident:=0

func build()->void:
	# Bounded real-source render LOD only; contact chunks still use the
	# original authoritative exact height mesh and Jolt collision.
	crag_lod_enabled=WorldPreviewProfile.enabled("--swiss-survey-crags")
	for i in POND_LOCS.size():
		var p:Vector2=POND_LOCS[i]
		ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":DEM.height(p.x,p.y)-.30})
	if LAST_LIGHT.requested():
		var slice:=LAST_LIGHT.new()
		if slice.configure(self):last_light_surface=slice;survey_detail_enabled=true
	var regional_requested:=not WebProfile.compatibility() and "--swiss-source-region-stream" in OS.get_cmdline_user_args() and "--swiss-survey-detail-full" in OS.get_cmdline_user_args() and last_light_surface==null
	var source_requested:=regional_requested or (not WebProfile.compatibility() and "--swiss-source-neighborhood-stream" in OS.get_cmdline_user_args() and "--swiss-survey-detail-full" in OS.get_cmdline_user_args())
	if source_requested:survey_detail_enabled=true
	if survey_detail_enabled:
		survey_detail=SwissSurveyDetail.new()
		survey_detail.configure_full_coverage(not WebProfile.compatibility() and ("--swiss-survey-detail-full" in OS.get_cmdline_user_args() or LAST_LIGHT.requested()))
	visual_material=ShaderMaterial.new()
	visual_material.shader=preload("res://shaders/swiss_geospatial_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/swiss_geospatial.gdshader")
	preload("res://scripts/swiss/swiss_surface_detail.gd").select_shader(visual_material,WorldPreviewProfile.enabled("--swiss-surface-detail"),WebProfile.compatibility())
	visual_material.set_shader_parameter("leafy_meadow",preload("res://assets/terrain/leafy_grass_albedo.jpg"))
	visual_material.set_shader_parameter("swiss_village_realist",WorldPreviewProfile.enabled("--swiss-village-realist"))
	visual_material.set_shader_parameter("swiss_visual_grade","--baseline-swiss-visual" not in OS.get_cmdline_user_args())
	# Opt-in pending native stage look acceptance. Aerial photograph contributes
	# macro albedo only; tested DEM/Jolt mesh and surface kinds remain untouched.
	preload("res://scripts/swiss/swiss_photo_macro.gd").configure(visual_material,WorldPreviewProfile.enabled("--swiss-photo-macro"),WebProfile.compatibility())
	for role in ["snow","rock","grass"]:
		var id:String={"snow":"snow_02","rock":"marble_cliff_03","grass":"short_grass"}[role]
		var channels:=["albedo","normal","roughness"] if not WebProfile.compatibility() else ["albedo","normal"]
		for channel in channels:visual_material.set_shader_parameter(role+"_"+channel,load("res://assets/terrain/%s_%s.jpg"%[id,channel]))
	preload("res://scripts/swiss/swiss_surface_detail.gd").configure(visual_material,WorldPreviewProfile.enabled("--swiss-surface-detail"),WebProfile.compatibility())
	if last_light_surface!=null and last_light_surface.road_mode and preload("res://scripts/swiss/swiss_last_light_road_layout.gd").art():
		var fresh_road:=preload("res://scripts/swiss/swiss_last_light_road_material.gd").create(last_light_surface.road_layout)
		if fresh_road!=null:visual_material=fresh_road
		else:push_warning("Verified road art assets unavailable; original material retained")
	elif last_light_surface!=null and "--swiss-last-light-slice" in OS.get_cmdline_user_args():
		var replacement:=preload("res://scripts/swiss/swiss_last_light_material.gd").create()
		if replacement!=null:visual_material=replacement
		else:push_warning("Last Light Swiss native art unavailable; retain original material")
	if regional_requested and survey_detail!=null and survey_detail.full_coverage_enabled:
		var dir:="res://assets/elevation/swiss/source_coverage/region"
		var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("regional_source_manifest.json"))) if FileAccess.file_exists(dir.path_join("regional_source_manifest.json")) else null
		if manifest is Dictionary:
			var candidate:=REGIONAL_STREAM.new()
			if candidate.configure(DEM,dir,manifest,visual_material):
				source_stream=candidate;regional_source=true;candidate.region_world=self;add_child(candidate)
			else:candidate.free()
		if source_stream==null:push_warning("Swiss region stream disabled: exact staged data unavailable")
	elif source_requested and not regional_requested:
		var dir:="res://assets/elevation/swiss/source_coverage/extension"
		var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("neighborhood_manifest.json")))
		if manifest is Dictionary:
			var candidate:=SOURCE_STREAM.new()
			if candidate.configure(DEM,dir,manifest,visual_material):
				source_stream=candidate;add_child(candidate)
			else:candidate.free()
		if source_stream==null:push_warning("Swiss source stream disabled: exact staged data unavailable")
	if regional_source and "--swiss-regional-photo-chroma" in OS.get_cmdline_user_args() and not WebProfile.compatibility():
		var photo:=preload("res://scripts/swiss/swiss_regional_photo_streamer.gd").new()
		if photo.configure(visual_material,"res://assets/elevation/swiss/source_coverage/photo_macro"):regional_photo=photo
		else:push_warning("Swiss regional photo source unavailable; original material retained")
	if regional_source and regional_photo!=null and "--swiss-regional-road-source" in OS.get_cmdline_user_args() and not WebProfile.compatibility():
		var road:=SwissRegionalRoadMask.new()
		if road.configure(visual_material):
			regional_road=road
			source_stream.mapped_road_roles=road.roles
		else:push_warning("Verified official regional road source or actual PBR assets unavailable; original material retained")

	for z in CHUNKS:
		for x in CHUNKS:
			var key:=Vector2i(x,z)
			var m:=MeshInstance3D.new()
			m.name="Scenic_%d_%d"%[x,z]
			m.mesh=_coarse_mesh(key)
			m.material_override=visual_material
			m.position=_chunk_origin(key)
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			coarse[key]=m
	request_chunks(summit_position())
	if DisplayServer.get_name()!="headless":
		scenic_ring=SwissScenic.new();add_child(scenic_ring)
		var exterior:bool=WorldPreviewProfile.enabled("--swiss-exterior-dtm")
		scenic_ring.configure(self,true,exterior)
		if WorldPreviewProfile.enabled("--swiss-surveyed-skyline") or (exterior and "--no-swiss-surveyed-skyline" not in OS.get_cmdline_user_args()):
			surveyed_skyline=SwissSurveyedSkyline.new();add_child(surveyed_skyline);surveyed_skyline.configure(scenic_ring,true)

func is_true_scale_swiss()->bool:return true
func altitude_m(world_y:float)->float:return world_y+DEM.absolute_datum_m
func progress_distance(p:Vector3)->float:return Vector2(p.x,p.z).distance_to(release_m)
func destination_bearing_index(p:Vector3)->int:
	var d:=Vector2(p.x,p.z)-release_m
	if d.length_squared()<1.0:return -1
	return posmod(roundi(rad_to_deg(atan2(d.x,-d.y))/45.0),8)
func actual_bearing(p:Vector3)->float:
	var d:=Vector2(p.x,p.z)-release_m
	return fposmod(rad_to_deg(atan2(d.x,-d.y)),360.0) if d.length_squared()>=1.0 else 0.0
func _sample_vertex(ix:int,iz:int)->float:
	var h:float=DEM.sample_vertex(ix,iz)
	var p:Vector2=DEM.origin_m+Vector2(ix,iz)*DEM.spacing_m
	for pond in ponds:
		var d:float=p.distance_to(pond.center)/float(pond.radius)
		if d<1.0:
			var desired:float=float(pond.level)+lerpf(-float(pond.depth),.20,smoothstep(.12,.78,d))
			h=lerpf(desired,h,smoothstep(.80,1.0,d))
	return h
func _base_height(x:float,z:float)->float:
	var c:Vector4=DEM.cell_at(x,z);var ix:=int(c.x);var iz:=int(c.y)
	var h00:=_sample_vertex(ix,iz);var h10:=_sample_vertex(ix+1,iz);var h01:=_sample_vertex(ix,iz+1)
	if c.z+c.w<=1.0:return h00+(h10-h00)*c.z+(h01-h00)*c.w
	var h11:=_sample_vertex(ix+1,iz+1)
	return h11+(h01-h11)*(1-c.z)+(h10-h11)*(1-c.w)
func _detail_weight(p:Vector2,micro:Vector2i)->float:
	var weight:=survey_detail.weight(p,micro)
	# Author-designed shallow bathymetry is the exact current physical bed;
	# source microdetail must not reintroduce submerged survey slopes.
	for pond in ponds:
		var d:float=p.distance_to(pond.center);var radius:float=pond.radius
		weight*=smoothstep(radius*1.05,radius+18.0,d)
	return weight
func _detail_post_uncached(p:Vector2,micro:Vector2i)->float:
	var base:float=DEM.height(p.x,p.y)
	for pond in ponds:
		if p.distance_to(pond.center)<float(pond.radius)+15.0:
			base=_base_height(p.x,p.y);break
	var edge:=survey_detail.weight(p,micro)
	if edge<=0:return base
	return base+survey_detail.residual(p,micro)*(_detail_weight(p,micro)/edge)
# Immutable float grid reused for mesh, exact physical query and smooth
# render normal calculation. A measured2m post is decoded once, not five
# times for center+neighbors on every emitted render vertex.
func _detail_grid(micro:Vector2i)->PackedFloat32Array:
	if detail_height_grids.has(micro):return detail_height_grids[micro]
	var a:=PackedFloat32Array();a.resize(DETAIL_GRID_WIDTH*DETAIL_GRID_WIDTH)
	var origin:=survey_detail.micro_origin(micro)
	for z in DETAIL_GRID_WIDTH:
		for x in DETAIL_GRID_WIDTH:a[z*DETAIL_GRID_WIDTH+x]=_detail_post_uncached(origin+Vector2(x-1,z-1)*2.0,micro)
	detail_height_grids[micro]=a;return a
func _detail_post(p:Vector2,micro:Vector2i)->float:
	if detail_height_grids.has(micro):
		var q:Vector2=(p-survey_detail.micro_origin(micro))/2.0
		var x:=roundi(q.x)+1;var z:=roundi(q.y)+1
		if x>=0 and x<DETAIL_GRID_WIDTH and z>=0 and z<DETAIL_GRID_WIDTH:
			var grid:PackedFloat32Array=detail_height_grids[micro]
			return grid[z*DETAIL_GRID_WIDTH+x]
	return _detail_post_uncached(p,micro)
func _detail_cell(p:Vector2,micro:Vector2i)->Vector4:
	var uv:Vector2=(p-survey_detail.micro_origin(micro))/2.0
	var ix:=clampi(floori(uv.x),0,79);var iz:=clampi(floori(uv.y),0,79)
	return Vector4(ix,iz,uv.x-float(ix),uv.y-float(iz))
func height(x:float,z:float)->float:
	if source_stream!=null and source_stream.owns(Vector2(x,z)):return source_stream.height(Vector2(x,z))
	if last_light_surface!=null and fine.has(last_light_surface.chunk) and last_light_surface.contains(Vector2(x,z)):return last_light_surface.height(Vector2(x,z))
	if survey_detail==null:return _base_height(x,z)
	var p:=Vector2(x,z);var micro:=survey_detail.micro_at(p)
	if not survey_detail.active.has(micro):return _base_height(x,z)
	var c:=_detail_cell(p,micro);var a:=survey_detail.micro_origin(micro)+Vector2(c.x,c.y)*2.0
	var h00:=_detail_post(a,micro);var h10:=_detail_post(a+Vector2(2,0),micro);var h01:=_detail_post(a+Vector2(0,2),micro)
	if c.z+c.w<=1:return h00+(h10-h00)*c.z+(h01-h00)*c.w
	var h11:=_detail_post(a+Vector2(2,2),micro)
	return h11+(h01-h11)*(1-c.z)+(h10-h11)*(1-c.w)
# Stable eventual surveyed microdetail for fixed architecture foundations.
# This does not claim that a distant patch currently has 2m Jolt collision:
# physical queries still use `height`, and this independent lookup never
# activates/deactivates any terrain or changes the tire's path.
func _survey_probe_post(p:Vector2,micro:Vector2i)->float:
	var base:=_base_height(p.x,p.y);var edge:=survey_detail.weight(p,micro)
	if edge<=0:return base
	return base+survey_detail.probe_residual(p,micro)*(_detail_weight(p,micro)/edge)
func survey_height_at(x:float,z:float)->float:
	if source_stream!=null and source_stream.owns(Vector2(x,z)):return source_stream.height(Vector2(x,z))
	if last_light_surface!=null and last_light_surface.contains(Vector2(x,z)):return last_light_surface.height(Vector2(x,z))
	if survey_detail==null:return _base_height(x,z)
	var p:=Vector2(x,z);var micro:=survey_detail.micro_at(p)
	if not survey_detail._has_source(micro):return _base_height(x,z)
	if survey_detail.active.has(micro):return height(x,z)
	var c:=_detail_cell(p,micro);var a:=survey_detail.micro_origin(micro)+Vector2(c.x,c.y)*2.0
	var h00:=_survey_probe_post(a,micro);var h10:=_survey_probe_post(a+Vector2(2,0),micro);var h01:=_survey_probe_post(a+Vector2(0,2),micro)
	if c.z+c.w<=1:return h00+(h10-h00)*c.z+(h01-h00)*c.w
	var h11:=_survey_probe_post(a+Vector2(2,2),micro)
	return h11+(h01-h11)*(1-c.z)+(h10-h11)*(1-c.w)
func absolute_elevation(x:float,z:float)->float: return height(x,z)+DEM.absolute_datum_m
func _base_normal(x:float,z:float)->Vector3:
	var c:Vector4=DEM.cell_at(x,z);var ix:=int(c.x);var iz:=int(c.y)
	var h00:=_sample_vertex(ix,iz);var h10:=_sample_vertex(ix+1,iz);var h01:=_sample_vertex(ix,iz+1)
	if c.z+c.w<=1.0:return Vector3(h00-h10,DEM.spacing_m,h00-h01).normalized()
	var h11:=_sample_vertex(ix+1,iz+1)
	return Vector3(h01-h11,DEM.spacing_m,h10-h11).normalized()
func normal_at(x:float,z:float)->Vector3:
	if source_stream!=null and source_stream.owns(Vector2(x,z)):return source_stream.normal(Vector2(x,z))
	if last_light_surface!=null and fine.has(last_light_surface.chunk) and last_light_surface.contains(Vector2(x,z)):return last_light_surface.normal(Vector2(x,z))
	if survey_detail==null:return _base_normal(x,z)
	var p:=Vector2(x,z);var micro:=survey_detail.micro_at(p)
	if not survey_detail.active.has(micro):return _base_normal(x,z)
	var c:=_detail_cell(p,micro);var a:=survey_detail.micro_origin(micro)+Vector2(c.x,c.y)*2.0
	var h00:=_detail_post(a,micro);var h10:=_detail_post(a+Vector2(2,0),micro);var h01:=_detail_post(a+Vector2(0,2),micro)
	if c.z+c.w<=1:return Vector3(h00-h10,2.,h00-h01).normalized()
	var h11:=_detail_post(a+Vector2(2,2),micro)
	return Vector3(h01-h11,2.,h10-h11).normalized()
func detail_snapshot()->Dictionary:
	var result:Dictionary=survey_detail.snapshot() if survey_detail!=null else {"active_microtiles":0,"base_post_spacing_m":10}
	result["last_light_source_slice"]=last_light_surface!=null
	result["last_light_road_mode"]=last_light_surface!=null and last_light_surface.road_mode
	result["last_light_slice_source_sha"]=last_light_surface.data_sha if last_light_surface!=null else ""
	result["last_light_source_slice_resident"]=last_light_surface!=null and fine.has(last_light_surface.chunk)
	result["last_light_source_slice_spacing_m"]=.5 if last_light_surface!=null else 0.
	result["last_light_source_slice_triangles"]=204800 if last_light_surface!=null and fine.has(last_light_surface.chunk) else 0
	result["source_stream_owner"]=source_stream_owner
	result["regional_source_stream"]=regional_source
	result["detail_rejected"]=detail_rejected.duplicate()
	if source_stream!=null:
		result["source_stream"]=source_stream.snapshot()
		result["source_stream_ownership_events"]=source_ownership_events.duplicate(true)
	result["patch_builds"]=detail_patch_builds;result["max_patch_build_ms"]=detail_patch_max_ms;result["total_patch_build_ms"]=detail_patch_total_ms;result["resident_patches"]=detail_patch_nodes.size();result["cached_height_grids"]=detail_height_grids.size();result["prepared_payloads"]=detail_prepared.size();result["peak_prepared"]=peak_detail_prepared;result["ready_cache_hits"]=detail_ready_hits;result["sync_builds"]=detail_sync_builds;result["join_waits"]=detail_join_waits;result["max_join_ms"]=detail_max_join_ms;result["max_ready_upload_ms"]=detail_max_ready_upload_ms;result["thread_supported"]=detail_thread_supported;return result
func summit_position()->Vector3:
	# Measured crest 14m from source survey anchor, with real alternate
	# north/east/south fall-lines rather than an initially east-sloping seat.
	var p:Vector2=release_m
	return Vector3(p.x,height(p.x,p.y),p.y)
func outside_map(p:Vector3)->bool:
	var o:Vector2=DEM.origin_m
	var e:=o+Vector2(DEM.dimensions-Vector2i.ONE)*DEM.spacing_m
	return p.x<o.x or p.x>e.x or p.z<o.y or p.z>e.y or p.y<height(p.x,p.z)-18.0
# Valley visitation is only descriptive telemetry, never an automatic
# run endpoint or forced route. Normal rest/off-map end the prototype.
func valley_tag(p:Vector3)->String:
	var best:=INF
	var label:=""
	var base_alt:=INF
	for site in VALLEYS:
		var q:Vector2=local_from_lv95(site.lv95)
		var d:=Vector2(p.x,p.z).distance_to(q)
		if d<best:best=d;label=site.id;base_alt=absolute_elevation(q.x,q.y)
	return label if best<1200.0 and altitude_m(p.y)<=base_alt+180.0 else ""
func local_from_lv95(p:Vector2)->Vector2:
	return Vector2(p.x-DEM.lv95_anchor.x,DEM.lv95_anchor.y-p.y)
func surface_fx_height(x:float,z:float)->float:return height(x,z)
func surface_kind(x:float,z:float)->String:
	if in_lake(x,z):return "WATER"
	return _surface_material(x,z,absolute_elevation(x,z),normal_at(x,z).y)
# Preserve original authored placement registries: surface_kind is baseline
# geography for scenery/targets. Actual contact role is the verified map
# partition used by terrain face materials and rolling/fitting/foley.
func contact_surface_kind(x:float,z:float)->String:
	var prior:=surface_kind(x,z)
	if prior=="WATER" or regional_road==null:return prior
	var kind:=SwissRegionalRoadMask.kind_at(regional_road.roles,Vector2(x,z))
	return prior if kind.is_empty() else kind
func _surface_material(x:float,z:float,altitude:float,ny:float)->String:
	var snowline:=2100.0+90.0*sin(x*.004+z*.003)+70.0*cos(z*.006-x*.003)
	if altitude>snowline-45.0 and ny>.74 and (sin(x*.013+z*.011)*cos(z*.018-x*.007)>.46 or ny>.96):return "ICE"
	if altitude>snowline and ny>.66:return "POWDER"
	return "ROCK" if ny<.76 else "GRASS"
func water_surface_at(x:float,z:float)->float:
	var i:=water_site_at(x,z);return float(ponds[i].level) if i>=0 else -99999.0
func water_site_at(x:float,z:float)->int:
	var p:=Vector2(x,z)
	for i in ponds.size():
		var site:Dictionary=ponds[i]
		if p.distance_to(site.center)<float(site.radius)*1.02 and height(x,z)<float(site.level):return i
	return -1
func in_lake(x:float,z:float)->bool:return water_site_at(x,z)>=0
func traction(x:float,z:float)->float:
	match contact_surface_kind(x,z):
		"ROAD_HARD":return .82
		"ROAD_NATURAL":return .60
		"POWDER":return .28
		"ICE":return .09
		"ROCK":return .68
	return .72

func _chunk_key(p:Vector3)->Vector2i:
	var u:Vector2=(Vector2(p.x,p.z)-DEM.origin_m)/CHUNK_M
	return Vector2i(clampi(floori(u.x),0,CHUNKS-1),clampi(floori(u.y),0,CHUNKS-1))
func _chunk_origin(k:Vector2i)->Vector3:
	var p:Vector2=DEM.origin_m+Vector2(k)*CHUNK_M
	return Vector3(p.x,0,p.y)
func _valid(k:Vector2i)->bool:
	return k.x>=0 and k.x<CHUNKS and k.y>=0 and k.y<CHUNKS

# Synchronous near ring only when the tile or predictive position changes.
# Full exact collision follows the tire; distant meshes are visual only.
# Typical Alpine tire speeds cover only one 640m tile in 3s. Existing ring is retained
# until new bodies have been added, then stale collision is removed safely.
func request_chunks(position_m:Vector3,velocity_mps:=Vector3.ZERO,flow_fronts:Array[Vector3]=[])->void:
	if regional_photo!=null:regional_photo.service(Vector2(position_m.x,position_m.z))
	var center:=_chunk_key(position_m)
	var ahead:=_chunk_key(position_m+velocity_mps*3.0)
	var front_keys:Array[Vector2i]=[]
	for p in flow_fronts.slice(0,4):
		var k:=_chunk_key(p)
		if not outside_map(p) and k not in front_keys:front_keys.append(k)
	var detail_changed:Array[Vector2i]=[]
	if survey_detail!=null:
		detail_changed=survey_detail.update(position_m,velocity_mps)
		_schedule_detail_prefetch(position_m,velocity_mps)
	if center==current_key and ahead==predicted_key and front_keys==snow_front_keys and detail_changed.is_empty():
		_service_source_stream(position_m,velocity_mps);return
	snow_front_keys=front_keys
	current_key=center
	predicted_key=ahead
	var wanted:Dictionary={}
	for z in range(-1,2):
		for x in range(-1,2):
			var k:=center+Vector2i(x,z)
			if _valid(k):wanted[k]=true
	# Add leading tile even at unusually high post-cliff velocity. No route
	# is preferred; this direction comes exclusively from actual tire motion.
	if _valid(ahead):wanted[ahead]=true
	# Retain a physical tile underneath each of up to four live snow fronts;
	# total residency stays <=14. No forced movement or snow score.
	for k in front_keys:wanted[k]=true
	var newly:Dictionary={}
	for k in wanted:
		if not fine.has(k):_activate(k);newly[k]=true
	if survey_detail!=null:
		for micro in detail_changed:
			var k:Vector2i=survey_detail.chunk_at(micro)
			if wanted.has(k) and not newly.has(k) and detail_patch_nodes.has(micro):_replace_patch(k,micro)
	for k in fine.keys():
		if not wanted.has(k):
			var body:StaticBody3D=fine[k]
			_disable_tree(body)
			if survey_detail!=null:
				for z in 4:
					for x in 4:detail_patch_nodes.erase(k*4+Vector2i(x,z))
			body.queue_free()
			fine.erase(k)
			coarse[k].visible=true
	if survey_detail!=null:
		for micro in detail_height_grids.keys():
			if not survey_detail.active.has(micro):detail_height_grids.erase(micro)
	max_resident=maxi(max_resident,fine.size())
	_service_source_stream(position_m,velocity_mps)

func _source_probe()->RigidBody3D:
	var stage:=get_parent()
	if stage!=null:
		var item:Variant=stage.get("tire")
		if is_instance_valid(item) and item is RigidBody3D and item.is_inside_tree():return item
	return null

func _source_distance(p:Vector2)->float:
	return p.distance_to(p.clamp(Vector2(3840,800),Vector2(4320,960)))

func _advance_source_stream()->void:
	if source_stream==null:return
	var tick:=Engine.get_physics_frames()
	if tick==source_stream_tick:return
	source_stream_tick=tick
	source_stream.advance_prewarm(1)
	if source_stream.is_prepared():
		var probe:=_source_probe()
		var result:Dictionary=source_stream.commit(probe)
		if regional_source:
			source_stream_owner=not source_stream.current_keys().is_empty()
			if result.ok:regional_last_commit_tick=Engine.get_physics_frames()
			# A human may relocate before an optional source tile finishes.
			# Never replace the supporting legacy tile; discard only the
			# fully prepared, disabled proposal and seek another ahead tile.
			if not result.ok and probe!=null:
				var p:=Vector2(probe.position.x,probe.position.z)
				var key:Vector2i=source_stream.key_at(p)
				if key in source_stream.pending_keys and not source_stream.owns_key(key) and source_stream.distance_to_tile(p,key)<REGIONAL_STREAM.SAFE_CLEARANCE:
					source_stream.discard_prepared()

func _service_source_stream(p:Vector3,v:Vector3)->void:
	if source_stream==null:return
	if regional_source:
		_service_regional_source(p,v);return
	var q:=Vector2(p.x,p.z);var probe:=_source_probe()
	var actual_clear:=INF if probe==null else _source_distance(Vector2(probe.position.x,probe.position.z))
	var near:=_source_distance(q)
	if source_stream_owner and near>400. and actual_clear>SOURCE_STREAM.SAFE_CLEARANCE:
		source_stream.set_stream_owner(false);source_stream_owner=false
		for k in SOURCE_STREAM.KEYS:
			var chunk:=survey_detail.chunk_at(k)
			if fine.has(chunk):_add_patch(fine[chunk],chunk,k)
		source_ownership_events.append({"enabled":false,"actual_clearance_m":actual_clear})
	if not source_stream_owner and near<=110. and actual_clear>SOURCE_STREAM.SAFE_CLEARANCE:
		var all_ready:=true;var previous_high:=0
		for k in SOURCE_STREAM.KEYS:
			if survey_detail.active.has(k):previous_high+=1
			if not detail_patch_nodes.has(k):all_ready=false
		if all_ready:
			for k in SOURCE_STREAM.KEYS:
				var previous:Node3D=detail_patch_nodes[k]
				_disable_tree(previous);previous.visible=false;previous.queue_free();detail_patch_nodes.erase(k)
			source_stream.set_stream_owner(true);source_stream_owner=true
			source_ownership_events.append({"enabled":true,"actual_clearance_m":actual_clear,"legacy_active_2m_count":previous_high})
	if source_stream_owner and near<240.:
		var k:Vector2i=source_stream.key_at(q)
		k=Vector2i(clampi(k.x,55,57),38)
		var heading:=signf(v.x)
		if absf(v.x)<.5:heading=-1. if q.x<4080. else 1.
		var neighbor:=Vector2i(clampi(k.x+int(heading),55,57),38)
		if neighbor==k:neighbor=Vector2i(k.x-int(heading),38)
		var want:Array[Vector2i]=[k,neighbor];want.sort()
		var current:Array[Vector2i]=[]
		if source_stream.active!=null:
			for active_key in source_stream.active.source:current.append(active_key)
			current.sort()
		if current!=want:source_stream.prewarm(want)
	_advance_source_stream()

func _set_legacy_surface_enabled(node:Node,on:bool)->void:
	if node is CollisionObject3D and node.is_in_group(COLLISION_GROUP):node.collision_layer=1 if on else 0
	for child in node.get_children():_set_legacy_surface_enabled(child,on)

func _regional_legacy_ready(incoming:Array)->bool:
	for k in incoming:
		if not detail_patch_nodes.has(k) or not fine.has(survey_detail.chunk_at(k)):return false
	return true

func _regional_prepare_legacy_transfer(incoming:Array,outgoing:Array)->float:
	var start:=Time.get_ticks_usec()
	for k in outgoing:
		var chunk:=survey_detail.chunk_at(k)
		var saved:Dictionary=regional_legacy_hold.get(k,{})
		var old:Variant=saved.get("node")
		if fine.has(chunk):
			var high:=survey_detail.active.has(k)
			if is_instance_valid(old) and old.get_parent()==fine[chunk] and bool(saved.get("high",false))==high:
				_set_legacy_surface_enabled(old,true);old.visible=true;detail_patch_nodes[k]=old
			else:
				if is_instance_valid(old):old.queue_free()
				regional_restore_bypass=true;_add_patch(fine[chunk],chunk,k);regional_restore_bypass=false
		elif is_instance_valid(old):old.queue_free()
		regional_legacy_hold.erase(k)
	for k in incoming:
		var legacy:Node3D=detail_patch_nodes[k]
		_disable_tree(legacy);legacy.visible=false
		regional_legacy_hold[k]={"node":legacy,"high":survey_detail.active.has(k)}
		detail_patch_nodes.erase(k)
	source_ownership_events.append({"regional":true,"incoming":incoming.duplicate(),"outgoing":outgoing.duplicate()})
	return float(Time.get_ticks_usec()-start)/1000.

func _regional_exit_step(q:Vector2,direction:Vector2,k:Vector2i)->Vector2i:
	var o:=Vector2(-4960,-5280)+Vector2(k)*160.0
	# Ray/slab exit times from the finite measured geographic cell.
	# For an ahead tile the first exit is computed at the projected ray
	# intersection, not by an arbitrary diagonal neighbor or camera axis.
	var tx:=INF;var tz:=INF
	if absf(direction.x)>.0001:tx=((o.x+160. if direction.x>0. else o.x)-q.x)/direction.x
	if absf(direction.y)>.0001:tz=((o.y+160. if direction.y>0. else o.y)-q.y)/direction.y
	if tx<0.:tx=INF
	if tz<0.:tz=INF
	if tx==INF and tz==INF:
		return Vector2i(int(signf(direction.x)),0) if absf(direction.x)>=absf(direction.y) else Vector2i(0,int(signf(direction.y)))
	if tx<=tz:return Vector2i(int(signf(direction.x)),0)
	return Vector2i(0,int(signf(direction.y)))

func _service_regional_source(p:Vector3,v:Vector3)->void:
	var q:=Vector2(p.x,p.z);var probe:=_source_probe()
	var actual:=q if probe==null else Vector2(probe.position.x,probe.position.z)
	var near:=q.distance_to(q.clamp(REGIONAL_STREAM.REGION_MIN,REGIONAL_STREAM.REGION_MAX))
	if near>350.:
		if source_stream_owner and source_stream.retire_all(probe):source_stream_owner=false
		return
	if near<=130.:
		var current:Array[Vector2i]=source_stream.current_keys()
		var want:Array[Vector2i]=[]
		var key:Vector2i=source_stream.key_at(q.clamp(REGIONAL_STREAM.REGION_MIN+Vector2.ONE*.1,REGIONAL_STREAM.REGION_MAX-Vector2.ONE*.1))
		var direction:=Vector2(v.x,v.z)
		var speed:=direction.length()
		# When the exact current/nearest source tile is safe and very slow,
		# retain its existing neighbor instead of chasing noisy spin/heading.
		if not current.is_empty() and speed<2.0:
			_advance_source_stream();return
		if speed<.5:direction=Vector2(-1,0)
		direction=direction.normalized()
		# Predict the actual first crossed edge of each tile. Adjacent
		# source pair must share a full cardinal edge, never a diagonal
		# pair whose intervening physical path would remain fallback.
		var first_step:=_regional_exit_step(q,direction,key)
		var primary:=key
		var forward:Vector2i=key+first_step
		var cardinal:Array[Vector2i]=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
		cardinal.sort_custom(func(a,b):return Vector2(a).dot(direction)>Vector2(b).dot(direction))
		if not source_stream.eligible(primary) or (primary not in current and source_stream.distance_to_tile(actual,primary)<=REGIONAL_STREAM.SAFE_CLEARANCE):
			var options:Array[Vector2i]=[forward]
			for step in cardinal:
				if key+step not in options:options.append(key+step)
			var selected:=false
			for candidate in options:
				if source_stream.eligible(candidate) and (candidate in current or source_stream.distance_to_tile(actual,candidate)>REGIONAL_STREAM.SAFE_CLEARANCE):
					primary=candidate;selected=true;break
			if not selected:
				_advance_source_stream();return
		# Do not evict the already prepared second neighbor before the real
		# tire reaches its first native source tile. A late heading change on
		# legacy ground can otherwise destroy the only safe contiguous
		# source pair immediately before the approaching seam.
		if current.size()==2 and primary in current and key not in current:
			_advance_source_stream();return
		want.append(primary)
		var exit:=_regional_exit_step(q,direction,primary)
		var next:=primary+exit
		var next_candidates:Array[Vector2i]=[next]
		# The native neighbor that will be entered next is preferred.
		# Existing pair may remain when the next edge is still well beyond
		# actual velocity lookahead and both old tiles remain contiguous.
		var ahead:Vector2i=source_stream.key_at(q+direction*clampf(speed*6.,45.,150.))
		if primary==key and ahead==key:
			for k in current:
				if k!=primary and absi(k.x-primary.x)+absi(k.y-primary.y)==1 and k not in next_candidates:
					next_candidates.push_front(k)
		for step in cardinal:
			if primary+step not in next_candidates:next_candidates.append(primary+step)
		for k in next_candidates:
			if not source_stream.eligible(k):continue
			if k in current or source_stream.distance_to_tile(actual,k)>REGIONAL_STREAM.SAFE_CLEARANCE:
				want.append(k);break
		want.sort()
		if want!=current and Engine.get_physics_frames()-regional_last_commit_tick>=120:source_stream.prewarm(want)
	_advance_source_stream()

func prepare_regional_exploration_destination(q:Vector2,heading_deg:float)->Dictionary:
	# User's actual public destination selection; keep the old tire frozen
	# while optional high-resolution source is safely prepared. No source
	# readiness wait on Web, regular scenes, protected tarns or outside pack.
	var started:=Time.get_ticks_msec()
	if not regional_source or source_stream==null:return {"ready":false,"status":"disabled","wait_ms":0}
	var key:Vector2i=source_stream.key_at(q)
	if not source_stream.eligible(key):return {"ready":false,"status":"not_in_optional_region","wait_ms":0}
	if source_stream.owns(q):return {"ready":true,"status":"resident","wait_ms":0}
	var probe:=_source_probe()
	if probe==null or not probe.freeze or source_stream.distance_to_tile(Vector2(probe.position.x,probe.position.z),key)<=REGIONAL_STREAM.SAFE_CLEARANCE:
		return {"ready":false,"status":"safe_legacy_fallback","wait_ms":0}
	var direction:=Vector3(sin(deg_to_rad(heading_deg)),0,-cos(deg_to_rad(heading_deg)))
	# Heading only prioritizes optional geographic data, never moves body.
	var focus:=Vector3(q.x,world_height_for_placement(q),q.y)
	var stage:=get_parent()
	for tick in range(Engine.physics_ticks_per_second*4):
		if not is_instance_valid(probe) or not probe.freeze or stage.get("state")!="READY":break
		if Time.get_ticks_msec()-started>=4000:break
		if source_stream.is_prepared() and key not in source_stream.pending_keys:source_stream.discard_prepared()
		request_chunks(focus,direction*14.)
		if source_stream.owns(q):return {"ready":true,"status":"prepared","wait_ms":Time.get_ticks_msec()-started}
		await get_tree().physics_frame
	return {"ready":source_stream.owns(q),"status":"bounded_legacy_fallback","wait_ms":Time.get_ticks_msec()-started}

func world_height_for_placement(q:Vector2)->float:return height(q.x,q.y)

func _finish_detail_prefetch(block:=false)->void:
	if not detail_thread.is_started() or (detail_thread.is_alive() and not block):return
	var start:=Time.get_ticks_usec();var joining:=detail_thread.is_alive()
	var returned:Variant=detail_thread.wait_to_finish()
	detail_worker=null
	if joining:
		detail_join_waits+=1;detail_max_join_ms=maxf(detail_max_join_ms,(Time.get_ticks_usec()-start)/1000.)
	if returned is Dictionary:
		if bool(returned.get("valid",false)):detail_prepared[returned.key]=returned
		else:_record_detail_rejection(returned)
	while detail_prepared.size()>12:detail_prepared.erase(detail_prepared.keys()[0])
	peak_detail_prepared=maxi(peak_detail_prepared,detail_prepared.size())
func _record_detail_rejection(result:Dictionary)->void:
	var key:Vector2i=result.key
	var status:String=result.get("status","corrupt_unknown")
	if detail_rejected.has(key):return
	detail_rejected[key]=status
	if status.begins_with("corrupt"):push_warning("Swiss survey patch rejected "+str(key)+": "+status)

func _detail_job(micro:Vector2i)->Dictionary:
	var k:=survey_detail.chunk_at(micro)
	return {"key":micro,"base":DEM.elevation_m,"ponds":ponds.duplicate(true),"residual":survey_detail.cache.get(k,PackedByteArray()),"source_path":survey_detail._path(k),"mapped_road_roles":regional_road.roles if regional_road!=null else PackedByteArray()}
func prefetch_near(p:Vector3,v:=Vector3.ZERO)->void:
	if survey_detail!=null:_schedule_detail_prefetch(p,v)
	_advance_source_stream()
func _schedule_detail_prefetch(p:Vector3,v:Vector3)->void:
	_finish_detail_prefetch()
	detail_prefetch_tick+=1
	if not detail_thread_supported or detail_thread.is_started() or detail_prefetch_tick%6!=0:return
	var future:Vector3=p+Vector3(v.x,0,v.z)*8.0
	var center:=survey_detail.micro_at(Vector2(future.x,future.z))
	var candidates:Array[Vector2i]=[]
	# While the user aims in READY, prewarm neighboring geographic data in
	# all bearings. During running, actual velocity prioritizes future tiles.
	var ring:=2 if v.length_squared()<1.0 else 1
	for dz in range(-ring,ring+1):
		for dx in range(-ring,ring+1):
			var k:=center+Vector2i(dx,dz)
			if not survey_detail.active.has(k) and not detail_prepared.has(k) and not detail_rejected.has(k) and survey_detail._has_source(k):candidates.append(k)
	if candidates.is_empty():return
	var predicted:=Vector2(future.x,future.z)
	candidates.sort_custom(func(a,b):return survey_detail.micro_origin(a).distance_squared_to(predicted)<survey_detail.micro_origin(b).distance_squared_to(predicted))
	detail_thread_key=candidates[0]
	detail_worker=SwissSurveyPatchBuilder.new()
	if detail_thread.start(detail_worker.build.bind(_detail_job(detail_thread_key)))!=OK:
		detail_worker=null;detail_thread_supported=false
func _take_detail_payload(micro:Vector2i)->Dictionary:
	_finish_detail_prefetch()
	if detail_thread.is_started() and detail_thread_key==micro:_finish_detail_prefetch(true)
	if detail_prepared.has(micro):
		var result:Dictionary=detail_prepared[micro];detail_prepared.erase(micro);detail_ready_hits+=1;return result
	detail_sync_builds+=1
	var result:Dictionary=SwissSurveyPatchBuilder.new().build(_detail_job(micro))
	if not bool(result.get("valid",false)):_record_detail_rejection(result)
	return result
func _exit_tree()->void:
	if regional_road!=null:regional_road.shutdown();regional_road=null
	if regional_photo!=null:regional_photo.shutdown();regional_photo=null
	if detail_thread.is_started():detail_thread.wait_to_finish()
	detail_worker=null
func _disable_tree(node:Node)->void:
	if node is CollisionObject3D:node.collision_layer=0
	for child in node.get_children():_disable_tree(child)
func _activate(k:Vector2i)->void:
	var body:=StaticBody3D.new();body.name="Physical_%d_%d"%[k.x,k.y];body.position=_chunk_origin(k);body.collision_layer=0;body.collision_mask=0
	if survey_detail!=null:
		for z in 4:
			for x in 4:_add_patch(body,k,k*4+Vector2i(x,z))
	else:_build_surface(body,_fine_mesh(k),body.position)
	add_child(body);fine[k]=body;coarse[k].visible=false;total_builds+=1
func _add_patch(parent:Node3D,k:Vector2i,micro:Vector2i)->void:
	if not regional_restore_bypass and source_stream_owner:
		if regional_source and source_stream.owns_key(micro):return
		if not regional_source and micro in SOURCE_STREAM.KEYS:return
	var begin:=Time.get_ticks_usec()
	var patch:=StaticBody3D.new();patch.name="Patch_%d_%d"%[micro.x,micro.y];patch.collision_layer=0;patch.collision_mask=0
	var o:=survey_detail.micro_origin(micro);var chunk:=_chunk_origin(k)
	patch.position=Vector3(o.x-chunk.x,0,o.y-chunk.z)
	var high:=survey_detail.active.has(micro)
	if last_light_surface!=null and micro==last_light_surface.micro:
		_build_surface(patch,last_light_surface.build_mesh(self),Vector3(o.x,0,o.y))
	elif high:
		var before_hits:=detail_ready_hits
		var payload:=_take_detail_payload(micro)
		var ready:=detail_ready_hits>before_hits
		if bool(payload.get("valid",false)):
			detail_height_grids[micro]=payload.heights
			var mesh:=_arrays(payload.vertices,payload.normals,payload.indices)
			_install_groups(patch,mesh,payload.faces)
			if ready:detail_max_ready_upload_ms=maxf(detail_max_ready_upload_ms,(Time.get_ticks_usec()-begin)/1000.)
		else:_build_surface(patch,_patch_mesh(micro,true),Vector3(o.x,0,o.y))
	else:_build_surface(patch,_patch_mesh(micro,false),Vector3(o.x,0,o.y))
	parent.add_child(patch);detail_patch_nodes[micro]=patch
	var ms:=(Time.get_ticks_usec()-begin)/1000.0
	detail_patch_builds+=1;detail_patch_max_ms=maxf(detail_patch_max_ms,ms);detail_patch_total_ms+=ms
func _replace_patch(k:Vector2i,micro:Vector2i)->void:
	var old:Node3D=detail_patch_nodes[micro]
	_add_patch(fine[k],k,micro);_disable_tree(old);old.queue_free()
func _build_surface(body:StaticBody3D,mesh:ArrayMesh,origin:Vector3)->void:
	# Collision uses exactly the rendered triangles partitioned by terrain
	# surface type. Actual Jolt materials, no forward force or steering.
	var arrays:=mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var groups:Dictionary={}
	for i in range(0,indices.size(),3):
		var a:=verts[indices[i]];var b:=verts[indices[i+1]];var c:=verts[indices[i+2]]
		var mid:Vector3=origin+(a+b+c)/3.0
		var kind:String
		if survey_detail!=null:
			var water:=false
			for pond in ponds:
				if Vector2(mid.x,mid.z).distance_to(pond.center)<float(pond.radius)*1.02 and mid.y<float(pond.level):water=true;break
			kind="WATER" if water else _surface_material(mid.x,mid.z,altitude_m(mid.y),(c-a).cross(b-a).normalized().y)
		else:kind=surface_kind(mid.x,mid.z)
		if kind!="WATER" and regional_road!=null:
			var road_kind:=SwissRegionalRoadMask.kind_at(regional_road.roles,Vector2(mid.x,mid.z))
			if not road_kind.is_empty():kind=road_kind
		if not groups.has(kind):groups[kind]=[]
		var faces:Array=groups[kind]
		faces.append(a);faces.append(b);faces.append(c)
		groups[kind]=faces
	_install_groups(body,mesh,groups)
func _install_groups(body:StaticBody3D,mesh:ArrayMesh,groups:Dictionary)->void:
	body.collision_layer=0
	for kind in groups:
		var surface:=StaticBody3D.new()
		surface.name="Surface_"+kind
		surface.collision_layer=1;surface.collision_mask=0
		surface.add_to_group(COLLISION_GROUP);surface.add_to_group("terrain_surface")
		surface.set_meta("surface_kind",kind)
		var pm:=PhysicsMaterial.new()
		pm.friction={"ICE":.09,"POWDER":.28,"ROCK":.68,"GRASS":.72,"WATER":.40,"ROAD_HARD":.82,"ROAD_NATURAL":.60}[kind]
		pm.bounce=.025 if kind in ["ICE","POWDER"] else .04
		surface.physics_material_override=pm
		var c:=CollisionShape3D.new();var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(PackedVector3Array(groups[kind]));c.shape=shape;surface.add_child(c);body.add_child(surface)
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=visual_material
	if WebProfile.compatibility():m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(m)

# Use smooth, global source-neighbor normals on render vertices. Physical
# normal query reports the actual triangle facet, independent of LOD.
func _vnormal(ix:int,iz:int)->Vector3:
	return Vector3(_sample_vertex(ix-1,iz)-_sample_vertex(ix+1,iz),DEM.spacing_m*2.0,_sample_vertex(ix,iz-1)-_sample_vertex(ix,iz+1)).normalized()
func _vertex(k:Vector2i,ix:int,iz:int)->Vector3:
	return Vector3(ix*DEM.spacing_m,_sample_vertex(k.x*CHUNK_CELLS+ix,k.y*CHUNK_CELLS+iz),iz*DEM.spacing_m)
func _base_visual_normal(p:Vector2)->Vector3:
	var c:Vector4=DEM.cell_at(p.x,p.y);var ix:=int(c.x);var iz:=int(c.y)
	return _vnormal(ix,iz).lerp(_vnormal(ix+1,iz),c.z).lerp(_vnormal(ix,iz+1).lerp(_vnormal(ix+1,iz+1),c.z),c.w).normalized()
func _patch_mesh(micro:Vector2i,high:bool)->ArrayMesh:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var idx:=PackedInt32Array()
	var step:=2.0 if high else 10.0;var cells:=roundi(160.0/step);var stride:=cells+1;var origin:=survey_detail.micro_origin(micro)
	var grid:=_detail_grid(micro) if high else PackedFloat32Array()
	for z in stride:
		for x in stride:
			var p:=origin+Vector2(x,z)*step
			var index:= (z+1)*DETAIL_GRID_WIDTH+x+1
			var y:=float(grid[index]) if high else _base_height(p.x,p.y)
			var norm:Vector3
			if high:
				var edge:=_detail_weight(p,micro)
				if edge>0:
					var fine_n:=Vector3(grid[index-1]-grid[index+1],4.0,grid[index-DETAIL_GRID_WIDTH]-grid[index+DETAIL_GRID_WIDTH]).normalized()
					norm=fine_n if edge>=.999 else _base_visual_normal(p).lerp(fine_n,edge).normalized()
				else:norm=_base_visual_normal(p)
			else:
				var base_grid:Vector2=(p-DEM.origin_m)/10.0;norm=_vnormal(roundi(base_grid.x),roundi(base_grid.y))
			v.append(Vector3(x*step,y,z*step));n.append(norm)
	for z in cells:
		for x in cells:
			var i:=z*stride+x
			for j in [i,i+1,i+stride,i+1,i+stride+1,i+stride]:idx.append(j)
	return _arrays(v,n,idx)
func _arrays(v:PackedVector3Array,n:PackedVector3Array,idx:PackedInt32Array)->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_INDEX]=idx
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result
func _fine_mesh(k:Vector2i)->ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var idx:=PackedInt32Array()
	var stride:=CHUNK_CELLS+1
	for z in stride:
		for x in stride:
			v.append(_vertex(k,x,z))
			n.append(_vnormal(k.x*CHUNK_CELLS+x,k.y*CHUNK_CELLS+z))
	for z in CHUNK_CELLS:
		for x in CHUNK_CELLS:
			var i:=z*stride+x
			for j in [i,i+1,i+stride,i+1,i+stride+1,i+stride]:idx.append(j)
	return _arrays(v,n,idx)

# Coarse grid cells fan around their real sampled center. A cell touching
# a tile edge has *all* full-resolution edge vertices, making neighboring
# near/far tile perimeters geometrically identical (no skirts or holes).
func _coarse_mesh(k:Vector2i)->ArrayMesh:
	return _coarse_mesh_at_stride(k,visual_coarse_stride_for_chunk(k))
func _coarse_mesh_at_stride(k:Vector2i,step:int)->ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var idx:=PackedInt32Array()
	for z in range(0,CHUNK_CELLS,step):
		for x in range(0,CHUNK_CELLS,step):
			var perimeter:Array[Vector2i]=[]
			var top:=1 if z==0 else step
			var right:=1 if x+step==CHUNK_CELLS else step
			var bottom:=1 if z+step==CHUNK_CELLS else step
			var left:=1 if x==0 else step
			for d in range(0,step,top):perimeter.append(Vector2i(x+d,z))
			for d in range(0,step,right):perimeter.append(Vector2i(x+step,z+d))
			for d in range(0,step,bottom):perimeter.append(Vector2i(x+step-d,z+step))
			for d in range(0,step,left):perimeter.append(Vector2i(x,z+step-d))
			var center:=Vector2i(x+step/2,z+step/2)
			var base:=v.size()
			v.append(_vertex(k,center.x,center.y))
			n.append(_vnormal(k.x*CHUNK_CELLS+center.x,k.y*CHUNK_CELLS+center.y))
			for p in perimeter:
				v.append(_vertex(k,p.x,p.y))
				n.append(_vnormal(k.x*CHUNK_CELLS+p.x,k.y*CHUNK_CELLS+p.y))
			for i in perimeter.size():
				idx.append(base);idx.append(base+1+i);idx.append(base+1+(i+1)%perimeter.size())
	return _arrays(v,n,idx)
