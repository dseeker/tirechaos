extends RefCounted
## Texture-measured relative leaf reflectance, not physical laboratory data,
## and not a lighting or whole-scene color grade. Exact source photo
## albedo statistics are retained in IRISH-SWARD-UNIFIED-SOURCE.json.
const FLAG:="--irish-source-sward-unified"
const GROUND_LUMA:=Vector4(.1992759519,.2473590491,.0537519316,.1493246517)
const CARD_LUMA:=[.0771416777,.0801029937,.0874178006]
const MAX_GAIN:=2.5
const MIN_GAIN:=.90
static func allowed(web:bool,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	if web or OS.has_feature("web") or FLAG not in args or "--no-irish-source-sward-unified" in args:return false
	for required in ["--irish-source-relief","--irish-source-sward","--irish-source-sward-cards"]:
		if required not in args or ("--no-"+required.trim_prefix("--")) in args:return false
	return ResourceLoader.exists("res://assets/irish_sward_cards/grass_clump_color.png") and ResourceLoader.exists("res://assets/irish_surface_relief/leafy_grass_height.png")
static func leaf_gain(w:Color,role:int)->float:
	var weights:=Vector4(w.r,w.g,w.b,w.a)
	var local_source:=weights.dot(GROUND_LUMA)/maxf(.001,weights.dot(Vector4.ONE))
	# Aim for <=90% of local scanned ground reflectance before leaf canopy
	# shading, preserving actual source RGB hue and per-pixel source detail.
	return clampf(.90*local_source/float(CARD_LUMA[role]),MIN_GAIN,MAX_GAIN)
