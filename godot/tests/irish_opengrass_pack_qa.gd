extends SceneTree
## Read only the actual exported PCK in a neutral project, not the Web stage.
## Mount is used to prove compiled vendor dependencies and exact MIT license
## bytes really exist in the package, even when feature defaults are OFF.
func _initialize()->void:call_deferred("run")
func run()->void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pack="):path=arg.trim_prefix("--pack=")
	if path.is_empty() or not FileAccess.file_exists(path):quit(2);return
	var loaded:=ProjectSettings.load_resource_pack(path,true)
	if not loaded:print("FAIL actual PCK mount");quit(3);return
	var names:={"adapter":"res://scripts/irish_open_grass_adapter.gd","node":"res://addons/open_grass/open_grass_3d.gd","trails":"res://addons/open_grass/open_grass_trails.gd","horizon":"res://addons/open_grass/open_grass_horizon.gd","presets":"res://addons/open_grass/open_grass_presets.gd","shader":"res://addons/open_grass/grass.gdshader"}
	var flags:Dictionary={};var errors:=0
	for key in names:
		var file:String=names[key]
		var compiled:=file.get_basename()+".gdc"
		var remap:=file+".remap"
		var ok:=FileAccess.file_exists(file) or FileAccess.file_exists(compiled) or FileAccess.file_exists(remap)
		flags[key]={"source":FileAccess.file_exists(file),"compiled":FileAccess.file_exists(compiled),"remap":FileAccess.file_exists(remap),"actual_pack_member":ok}
		if not ok:errors+=1
	var license:="res://addons/open_grass/LICENSE"
	var exact:=FileAccess.file_exists(license) and FileAccess.get_sha256(license)=="fdb9a3a9b95eda0c9c358406ddf4ec20af5e0b9b59f46013529e954e034dec01"
	if not exact:errors+=1
	var addon_dir:=DirAccess.open("res://addons")
	var actual_addons:=addon_dir.get_directories() if addon_dir!=null else PackedStringArray()
	var native_voxel:=actual_addons!=PackedStringArray(["open_grass"])
	if native_voxel:errors+=1
	var pack_file:=FileAccess.open(path,FileAccess.READ)
	var pack_bytes:=pack_file.get_length() if pack_file!=null else 0
	print("IRISH_OPENGRASS_ACTUAL_PCK "+JSON.stringify({"actual_mounted":loaded,"members":flags,"exact_mit_license":exact,"native_addon_present":native_voxel,"actual_addons":Array(actual_addons),"errors":errors,"actual_pck_bytes":pack_bytes}))
	quit(1 if errors>0 else 0)

