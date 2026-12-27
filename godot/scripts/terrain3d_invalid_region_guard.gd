class_name Terrain3DInvalidRegionGuard
extends RefCounted
## Narrow verified safety guard for the pinned official generated shader.
## The region map lookup used to run before bounds rejection; the height
## and control samplers could read absent layer -1 before NONE clipping.
## Preserve all valid source reads. Only reject absent/out-of-range regions.
## Independent actual native PBR diagnostic: bounded alone crashed on
## software Vulkan; bounded + exact guards completed both lifecycles.
static func apply_generated(code0:String)->String:
 var code:=code0
 var raw_map:="int map_val = _region_map[pos.y * _region_map_size + pos.x];"
 var index_header:="ivec3 get_index_coord(const vec2 uv) {"
 # Fail closed if official pinned shader signature changes. A version
 # update must be independently reviewed rather than silently rewriting.
 if code.count(raw_map)!=2 or code.count(index_header)!=1:return ""
 code=code.replace(raw_map,"int map_val = 0; if (bounds > 0) { map_val = _region_map[pos.y * _region_map_size + pos.x]; }")
 var regex:=RegEx.new()
 if regex.compile("texelFetch\\(_height_maps, ([^,]+), 0\\)")!=OK or regex.search_all(code).is_empty():return ""
 code=regex.sub(code,"tc_terrain_safe_height($1)",true)
 if regex.compile("texelFetch\\(_control_maps, ([^,]+), 0\\)")!=OK or regex.search_all(code).is_empty():return ""
 code=regex.sub(code,"tc_terrain_safe_control($1)",true)
 var helper:="""vec4 tc_terrain_safe_height(ivec3 coord){
  if(coord.z<0||coord.z>=MAX_REGIONS)return vec4(0.0);
  return texelFetch(_height_maps,coord,0);
 }
 vec4 tc_terrain_safe_control(ivec3 coord){
  if(coord.z<0||coord.z>=MAX_REGIONS)return vec4(uintBitsToFloat(4u),0.,0.,0.);
  return texelFetch(_control_maps,coord,0);
 }
 ivec3 get_index_coord(const vec2 uv) {"""
 return code.replace(index_header,helper)
