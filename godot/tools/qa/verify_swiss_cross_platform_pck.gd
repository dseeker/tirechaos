extends SceneTree
## Read-only cross-platform packaged-data check using the actual Godot 4.8
## pack reader. This runs the Linux verifier, never the Windows/Mac game.
const PREFIX="res://assets/elevation/swiss/"
const FULL="detail_full/"
const PILOT="detail/"
const MANIFEST_SHA="2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3"
const NOTICE_SHA="e6a7dac2b1ebe568e1b450d19372787b82e08c80cfe852ea0ec50bff4bb1f716"
const SOURCE_SHA="047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8"
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("verify")
func require(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func sha(data:PackedByteArray)->String:
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(data);return context.finish().hex_encode()
func settings_from_pack()->Dictionary:
	# Godot 4.8 ProjectSettings::_load_settings_binary, ECFG structure.
	# Decode values without object instantiation and never run package scripts.
	var f:=FileAccess.open("res://project.binary",FileAccess.READ)
	if f==null or f.get_buffer(4).get_string_from_ascii()!="ECFG":return {}
	var count:=f.get_32();var settings:Dictionary={}
	if count>10000:return {}
	for i in count:
		var length:=f.get_32()
		if length>4096 or f.get_position()+length>f.get_length():return {}
		var key:=f.get_buffer(length).get_string_from_utf8();var value_len:=f.get_32()
		if value_len>1048576 or f.get_position()+value_len>f.get_length():return {}
		settings[key]=bytes_to_var(f.get_buffer(value_len))
	return settings
func verify()->void:
	var pack:="";var platform:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pack="):pack=arg.trim_prefix("--pack=")
		if arg.begins_with("--platform="):platform=arg.trim_prefix("--platform=")
	require(platform=="windows-x86_64" or platform=="macos-arm64","explicit foreign native target")
	require(pack.is_absolute_path() and ProjectSettings.load_resource_pack(pack,true),"actual Godot engine opened exported foreign-native PCK")
	if failures>0:quit(failures);return
	var settings:=settings_from_pack()
	require(not settings.is_empty(),"actual packed project.binary decoded")
	var feature_data:Variant=settings.get("custom_features",settings.get("_custom_features",""))
	var feature_tokens:PackedStringArray=[]
	if feature_data is String:
		for token:String in feature_data.split(",",false):feature_tokens.append(token.strip_edges())
	elif feature_data is PackedStringArray or feature_data is Array:
		for token in feature_data:feature_tokens.append(str(token))
	require("tc_v04_world_preview" in feature_tokens,"actual packed world-preview custom feature retained")
	require("tc_swiss_full_2m_archive" not in feature_tokens and "swiss-survey-detail-full" not in feature_tokens,"no custom feature silently activates full survey source")
	var path:=PREFIX+FULL+"manifest.json"
	require(FileAccess.get_sha256(path)==MANIFEST_SHA,"actual PCK full manifest equals canonical pinned SHA256")
	require(FileAccess.get_sha256(PREFIX+FULL+"NOTICE.md")==NOTICE_SHA,"actual PCK source attribution is exact")
	if failures>0:print("Packed custom features ",feature_data);quit(failures);return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:quit(2);return
	var manifest:Dictionary=parsed
	require(manifest.complete==true and manifest.chunk_count==256 and manifest.source_manifest_sha256==SOURCE_SHA,"full pinned source provenance and map coverage")
	var counts:Dictionary={"pilot":0,"full":0};var sizes:Dictionary={"pilot":0,"full":0};var bad:Array[String]=[]
	for row:Dictionary in manifest.chunks:
		var location:String=row.location;var file_path:=PREFIX+(PILOT if location=="pilot" else FULL)+str(row.file)
		var packed:=FileAccess.get_file_as_bytes(file_path)
		if packed.size()!=int(row.packed_bytes) or sha(packed)!=str(row.packed_sha256):bad.append(file_path+" packed");continue
		var raw:=packed.decompress(321*321*2,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=321*321*2 or sha(raw)!=str(row.raw_sha256):bad.append(file_path+" raw");continue
		counts[location]+=1;sizes[location]+=packed.size()
	require(bad.is_empty() and counts=={"pilot":42,"full":214},"all 256 actual PCK residual files match exact individual packed/raw source SHA256")
	require(sizes.pilot==5153681 and sizes.full==25993943,"actual PCK source byte counts unchanged")
	require(FileAccess.get_sha256(PREFIX+PILOT+"manifest.json")==manifest.pilot_manifest_sha256,"actual PCK original pilot manifest remains byte-identical")
	require(not FileAccess.file_exists("res://tools/prepare_swiss_full_2m_detail.py") and not FileAccess.file_exists("res://tools/stage_swiss_native_archive.py"),"build-time acquisition tools not shipped in the PCK")
	if not bad.is_empty():print("BAD PACK PATHS ",bad)
	print("CROSS_NATIVE_PCK_WITNESS ",JSON.stringify({"platform":platform,"pck_path":pack,"engine":Engine.get_version_info().string,"feature_tokens":feature_tokens,"project_features":settings.get("application/config/features",[]),"source_manifest_sha256":MANIFEST_SHA,"counts":counts,"packed_bytes":sizes,"assertions":checks,"failures":failures,"foreign_game_launched":false,"runtime_download":false}))
	quit(failures)
