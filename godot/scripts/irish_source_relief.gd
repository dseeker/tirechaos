extends RefCounted
## Opt-in native Forward+ look development only. No texture is loaded on
## Web/Compatibility or the default desktop path.
const FLAG:="--irish-source-relief"
const ASSETS:="res://assets/irish_surface_relief/"
const MAPS:={"relief_leaf":"leafy_grass_height.png","relief_sparse":"sparse_grass_height.png","relief_gravel":"grass_path_3_height.png"}
static func allowed(web:bool,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	if web or OS.has_feature("web") or FLAG not in args or "--no-irish-source-relief" in args:return false
	for path in MAPS.values():
		if not ResourceLoader.exists(ASSETS+path):return false
	return true
static func bind(mat:ShaderMaterial)->void:
	for slot in MAPS:
		var texture:=load(ASSETS+MAPS[slot]) as Texture2D
		assert(texture!=null,"Missing verified Irish source relief texture")
		mat.set_shader_parameter(slot,texture)
