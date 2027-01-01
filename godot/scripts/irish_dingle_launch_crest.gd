class_name IrishDingleLaunchCrest
extends RefCounted
## Independent real source launch selection. No terrain, physics, progress
## or score modification. The player's aim is always RELATIVE to base yaw.
const FLAG:=&"irish_actual_dingle_c_launch_crest"
const ORIGIN:=Vector2(-10,-210)
const WORLD_ORIGIN_ITM:=Vector2(443610,602710)
const GROUND_Y:=50.36565399169922
const BASE_YAW_DEG:=-15.0
const LIMIT_DEG:=70.0
static func active(profile:RegionalTerrainScale,career_scope:bool)->bool:
	if not career_scope or not ExperimentalFeatures.runtime_requested(FLAG) or not profile is IrishDingleCoherentTerrain:return false
	var source:=profile as IrishDingleCoherentTerrain
	return source.loaded and source.actual_dingle_c_active and source.source_height_sha==IrishDingleCoherentTerrain.HEIGHT_SHA and source.source_class_sha==IrishDingleCoherentTerrain.CLASS_SHA and source.open_site(ORIGIN) and absf(source.collision_height(ORIGIN.x,ORIGIN.y)-GROUND_Y)<.000001
static func origin(selected:bool,fallback:Vector2)->Vector2:
	return ORIGIN if selected else fallback
static func world_yaw(relative:float,selected:bool)->float:
	return deg_to_rad(BASE_YAW_DEG)+clampf(relative,-deg_to_rad(LIMIT_DEG),deg_to_rad(LIMIT_DEG)) if selected else relative
static func relative_yaw(absolute:float,selected:bool)->float:
	return wrapf(absolute-deg_to_rad(BASE_YAW_DEG),-PI,PI) if selected else absolute
static func direction(relative:float,selected:bool)->Vector3:
	var yaw:=world_yaw(relative,selected)
	return Vector3(cos(yaw),0,sin(yaw))
static func slider_min(selected:bool,fallback:float)->float:
	return -LIMIT_DEG if selected else fallback
static func slider_max(selected:bool,fallback:float)->float:
	return LIMIT_DEG if selected else fallback
static func snapshot(profile:RegionalTerrainScale,selected:bool,relative:float)->Dictionary:
	if not selected or not profile is IrishDingleCoherentTerrain:return {"active":false}
	var source:=profile as IrishDingleCoherentTerrain
	return {"active":true,"source_height_sha":source.source_height_sha,"source_class_sha":source.source_class_sha,"origin_world_m":[ORIGIN.x,ORIGIN.y],"origin_itm_m":[WORLD_ORIGIN_ITM.x,WORLD_ORIGIN_ITM.y],"ground_y_m":source.collision_height(ORIGIN.x,ORIGIN.y),"source_class":source.class_at(ORIGIN),"source_normal_y":source.normal_at(ORIGIN.x,ORIGIN.y).y,"base_yaw_deg":BASE_YAW_DEG,"relative_yaw_deg":rad_to_deg(relative),"absolute_yaw_deg":rad_to_deg(world_yaw(relative,selected)),"relative_limit_deg":LIMIT_DEG,"geographic_source_only":true}
