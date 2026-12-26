extends RefCounted
## Reproducible source-error budget derived from authoritative 10m Swiss DEM.
## No meshes or simulation queries are modified here; the existing coarse
## triangle geometry uses genuine measured vertex posts and exact tile seams.
const NATIVE_STRIDE2:PackedInt32Array=[15, 39, 44, 59, 66, 73, 74, 80, 87, 88, 89, 90, 104, 118, 119, 121, 134, 135, 139, 145, 146, 148, 149, 154, 160, 161, 166, 168, 181, 183, 196, 197, 198, 199, 200, 206, 211, 212, 213, 216, 226, 227, 228, 232, 233, 242, 243, 247]
const WEB_STRIDE2:PackedInt32Array=[89, 145, 146, 149, 160, 181, 198, 199, 206, 212, 213, 216, 226, 227, 228, 243]
const WEB_STRIDE4:PackedInt32Array=[0, 13, 15, 44, 59, 66, 73, 74, 76, 80, 86, 87, 88, 90, 101, 104, 118, 119, 121, 123, 134, 135, 139, 143, 148, 154, 161, 166, 167, 168, 170, 182, 183, 195, 196, 197, 200, 205, 207, 208, 211, 215, 232, 233, 241, 242, 246, 247]

static func stride(key:Vector2i,baseline:int,enabled:bool)->int:
	if not enabled:return baseline
	if key.x<0 or key.x>=16 or key.y<0 or key.y>=16:return baseline
	var tile_id:=key.y*16+key.x
	if baseline==4:return 2 if tile_id in NATIVE_STRIDE2 else 4
	if baseline==8:
		if tile_id in WEB_STRIDE2:return 2
		if tile_id in WEB_STRIDE4:return 4
	return baseline

static func triangle_count(step:int)->int:
	return 4*(64/step)*(64/step)+4*(64/step)*(step-1)
