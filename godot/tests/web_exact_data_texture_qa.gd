extends SceneTree
# Uses the real staged Web project and Godot's decoded imported texture,
# not a shader or Python approximation of how the importer should behave.
const PREFIX:="--exact-data-texture="
func _initialize()->void:call_deferred("run")
func run()->void:
	var paths:Array[String]=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(PREFIX):paths.append(arg.trim_prefix(PREFIX))
	var failures:=0
	var seen:Dictionary={}
	if paths.is_empty():
		push_error("No exact data texture supplied")
		quit(1);return
	for path in paths:
		if seen.has(path):
			print("FAIL duplicate exact data path ",path);failures+=1;continue
		seen[path]=true
		var expected:=Image.new()
		var loaded:=expected.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK
		var texture:Texture2D=load(path) as Texture2D if ResourceLoader.exists(path) else null
		if not loaded or texture==null:
			print("FAIL missing staged raw PNG or imported data texture ",path);failures+=1;continue
		var actual:=texture.get_image()
		if actual==null or actual.is_empty():
			print("FAIL imported data texture cannot be decoded ",path);failures+=1;continue
		var same_size:=expected.get_size()==actual.get_size()
		var no_mips:=not actual.has_mipmaps()
		var cpu_uncompressed:=not actual.is_compressed()
		if actual.is_compressed():actual.decompress()
		expected.convert(Image.FORMAT_RGBA8)
		actual.convert(Image.FORMAT_RGBA8)
		var exact:=same_size and no_mips and cpu_uncompressed and expected.get_data()==actual.get_data()
		print(("PASS " if exact else "FAIL ")+"actual staged raw and imported shader data bytes "+path+" source="+str(expected.get_size())+" imported="+str(actual.get_size())+" no_mips="+str(no_mips)+" cpu_uncompressed="+str(cpu_uncompressed))
		if not exact:failures+=1
	print("WEB EXACT DATA QA ",paths.size()-failures,"/",paths.size())
	quit(failures)
