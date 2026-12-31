class_name IrishDingleSatelliteMacro
extends RefCounted
## Exact real source relative macro colour for the fictional game's exterior
## where the actual Dingle layered source geometry dominates. Art only.
const ID=&"irish_dingle_layered_macro_review"
const DATA:="res://assets/irish_dingle_satellite/macro_rgba.bin"
const RAW_SHA:="6bc32410fbf26456c18fb8fd36430d94be54d38577b990571580b9cc8a3d4eeb"
const PACK_SHA:="3b82204819e208d70a1413e7500476755c9e069aa7b49b7fe0dbb4161f2d2881"
const MASK_SIZE:=Vector2i(233,227)
const EXPECTED_VALID:=51639
const EXPECTED_TERRAIN:="0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64"
static func digest(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
static func prepare(profile:RegionalTerrainScale)->Dictionary:
	# Positive only when the exact actual source geometry is latched.
	if not ScenicTerrainApron.dingle_layered_active(profile):return {}
	var field:IrishDingleLayeredUplands=profile.dingle_layered_apron_field
	if field==null or field.source_sha!=EXPECTED_TERRAIN or field.values.size()!=MASK_SIZE.x*MASK_SIZE.y:return {}
	if not FileAccess.file_exists(DATA):return {}
	var packed:=FileAccess.get_file_as_bytes(DATA)
	if digest(packed)!=PACK_SHA:return {}
	var raw:=packed.decompress(MASK_SIZE.x*MASK_SIZE.y*4,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=MASK_SIZE.x*MASK_SIZE.y*4 or digest(raw)!=RAW_SHA:return {}
	var valid:=0;var alpha_sum:=0
	for i in range(0,raw.size(),4):
		var a:=int(raw[i+3]);alpha_sum+=a
		if a==0:
			if raw[i]!=128 or raw[i+1]!=128 or raw[i+2]!=128:return {}
		else:
			if a<141:return {}
			valid+=1
	if valid!=EXPECTED_VALID:return {}
	var img:=Image.create_from_data(MASK_SIZE.x,MASK_SIZE.y,false,Image.FORMAT_RGBA8,raw)
	# Geographic transform must be shared with active exact terrain source,
	# not an independent arbitrary texture scale/orientation.
	return {"image":img,"actual_terrain_sha":field.source_sha,"raw_sha":RAW_SHA,"packed_sha":PACK_SHA,"eligible_posts":valid,"masked_posts":MASK_SIZE.x*MASK_SIZE.y-valid,"mean_source_coverage":float(alpha_sum)/(255.*MASK_SIZE.x*MASK_SIZE.y),"center_uv":IrishDingleLayeredUplands.SOURCE_CENTER_UV,"world_center":IrishDingleLayeredUplands.WORLD_CENTER,"native_spacing":Vector2(IrishDingleLayeredUplands.NATIVE_X_M,IrishDingleLayeredUplands.NATIVE_Z_M),"transition_m":IrishDingleLayeredUplands.TRANSITION_M,"extra_sampler_count":0}
