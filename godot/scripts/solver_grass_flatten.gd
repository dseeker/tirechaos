extends RefCounted
## Bridge existing regional grass card materials to the held MIT-derived
## directional contact atlas. No root, placement, collider or score edits.
const Atlas=preload("res://scripts/solver_grass_tread_atlas.gd")
const FLAG:="--solver-grass-flatten"
var world:MountainWorld
var eco:RegionalGroundEcology
var atlas:RefCounted
var low:=false
var actor_id:=0
var solver_tick:=-1
var duplicate_skips:=0
var active_mats:Array[ShaderMaterial]=[]
static func allowed(owner:RegionalUplandLandscape)->bool:
	if not WorldPreviewProfile.enabled(FLAG) or WebProfile.compatibility():return false
	if owner==null or owner.stage not in [0,1] or owner.profile==null:return false
	# Surveyed Highland/other alternate substrate owner must supply its own
	# verified source habitat before composition. Existing open grass branch
	# remains separate; explicit request for it wins even when unavailable.
	if owner.profile is HighlandSurveyTerrain or "--open-grass-tread" in OS.get_cmdline_user_args():return false
	return true
func configure(owner:RegionalGroundEcology)->void:
	eco=owner;world=owner.world;low=owner.low
	atlas=Atlas.new(low)
	atlas.configure_index(Rect2(owner.profile.minimum,owner.profile.dimensions()))
func habitat(p:Vector2)->bool:
	if not Rect2(eco.profile.minimum,eco.profile.dimensions()).has_point(p) or not eco._is_clear(p) or world.in_lake(p.x,p.y):return false
	if world.surface_kind(p.x,p.y)!="GRASS":return false
	if eco.profile is IrishMappedTerrain:return eco.profile.class_at(p) in [1,2,3,4]
	return true
func bind(material:ShaderMaterial)->void:
	active_mats.append(material)
	material.set_shader_parameter("tread_atlas",atlas.texture)
	material.set_shader_parameter("page_index",atlas.page_index_texture)
	material.set_shader_parameter("page_index_min",Vector2(atlas.page_index_min))
	material.set_shader_parameter("atlas_columns",atlas.columns)
	material.set_shader_parameter("trail_recovery",Atlas.RECOVERY)
	material.set_shader_parameter("trail_span",Atlas.SPAN)
	material.set_shader_parameter("trail_now",atlas.now)
	material.set_shader_parameter("tread_pages",atlas.uploaded_metadata)
func observe(tire:TireDeformableBody,spec:Dictionary)->void:
	if not is_instance_valid(tire):atlas.clear_contact();actor_id=0;solver_tick=-1;return
	var id:=tire.get_instance_id();var tick:=tire.fitting_contact_tick
	if id!=actor_id:atlas.clear_contact();actor_id=id;solver_tick=-1
	if tick==solver_tick:duplicate_skips+=1;return
	if solver_tick>=0 and tick!=solver_tick+1:atlas.clear_contact()
	solver_tick=tick
	atlas.observe(world,tire,spec,true,habitat)
func step(delta:float,eye:Vector3)->void:
	atlas.step(delta,eye,low)
	for m in active_mats:
		m.set_shader_parameter("trail_now",atlas.now)
		m.set_shader_parameter("tread_pages",atlas.uploaded_metadata)
func snapshot()->Dictionary:
	return {"enabled":true,"materials":active_mats.size(),"duplicate_solver_skips":duplicate_skips,"collision_displacement_m":0.0,"atlas":atlas.snapshot()}
