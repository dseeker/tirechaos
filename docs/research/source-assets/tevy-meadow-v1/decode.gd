extends SceneTree
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:quit(2);return
	var source:=args[0];var out:=args[1]
	var failed:=false
	for role in ["color","normal","orm"]:
		var path:=source.path_join(role+"-1k.ktx2")
		var bytes:=FileAccess.get_file_as_bytes(path)
		var img:=Image.new();var err:=img.load_ktx_from_buffer(bytes)
		print("KTX2 ",role," LOAD ",err," format ",img.get_format()," size ",img.get_size()," mipmaps ",img.get_mipmap_count()," compressed ",img.is_compressed())
		if err!=OK or img.get_size()!=Vector2i(1024,1024):failed=true;continue
		if img.is_compressed():
			err=img.decompress();print("KTX2 ",role," DECOMPRESS ",err," format ",img.get_format())
			if err!=OK:failed=true;continue
		img.clear_mipmaps();img.convert(Image.FORMAT_RGB8)
		if img.save_png(out.path_join(role+"-1k.png"))!=OK:failed=true
	quit(1 if failed else 0)
