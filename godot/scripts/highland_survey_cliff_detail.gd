class_name HighlandSurveyCliffDetail
extends RefCounted
## Verified all-playable-source visual LOD selection only. No added heights,
## no collider or terrain gameplay change, no compatibility/Web changes.
const PATH:="res://assets/elevation/highland_observed_cliff_lod.json"
const HASH:="465dbfd93b877e24ce5181926db397958e715b799f5b5f81c3e103854a9a2daa"
const MAX_SHADOW_TILES:=12
const SHADOW_HYSTERESIS_M:=20.
static func allowed()->bool:
	return DesktopVisualQuality.active() and RegionalLodSeam.allowed() and "--highland-observed-cliff-lod" in OS.get_cmdline_user_args() and FileAccess.file_exists(PATH) and FileAccess.get_sha256(PATH)==HASH
static func plan(profile:Variant)->Dictionary:
	if not allowed() or profile==null or not profile.has_method("highland_survey_snapshot"):return {}
	var field:Variant=profile.get("field")
	if field==null:return {}
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not m is Dictionary or m.schema!=1 or m.original_float32_source_sha256!=field.manifest.original_float32_le_sha256 or m.original_compressed_sha256!=field.manifest.compressed_sha256:return {}
	if m.rows.size()!=196 or profile.dimensions()!=Vector2(2240,2240) or profile.minimum!=Vector2(-1280,-1600):return {}
	var spacings:Dictionary={};var rows:Dictionary={};var counts:={2:0,4:0,8:0};var tris:=0
	for row in m.rows:
		var k:=Vector2i(row.tile[0],row.tile[1]);var spacing:=int(row.spacing_m)
		if not Rect2i(0,0,14,14).has_point(k) or spacings.has(k) or not counts.has(spacing):return {}
		var old_error:=float(row.p95_height_error_m["8"]);var cliff:=float(row.source_cliff_fraction)
		var expected:=2 if cliff>=.25 and old_error>=1.8 else (4 if cliff>=.10 and old_error>=.75 else 8)
		if spacing!=expected:return {}
		spacings[k]=spacing;rows[k]=row;counts[spacing]+=1;tris+=2*int(pow(160/spacing,2))
	if counts!={2:58,4:55,8:83} or tris!=984800:return {}
	return {"spacings":spacings,"rows":rows,"manifest_sha256":HASH,"source_hash":m.original_float32_source_sha256,"tier_counts":counts,"planned_triangles":tris,"baseline_triangles":156800,"baseline_worst_tile_p95_m":m.baseline_worst_tile_p95_m,"selected_worst_tile_p95_m":m.selected_worst_tile_p95_m}
