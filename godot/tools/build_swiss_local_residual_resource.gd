extends SceneTree
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 assert(args.size()==2)
 var raw:=FileAccess.get_file_as_bytes(args[0]);assert(raw.size()==400*400*8)
 var im:=Image.create_from_data(400,400,false,Image.FORMAT_RGBAH,raw)
 assert(im.get_data()==raw and im.generate_mipmaps(false)==OK)
 var b:=im.get_data();assert(b.slice(0,raw.size())==raw and im.has_mipmaps())
 assert(ResourceSaver.save(im,args[1],ResourceSaver.FLAG_COMPRESS)==OK)
 var other:=ResourceLoader.load(args[1],"Image",ResourceLoader.CACHE_MODE_IGNORE) as Image
 assert(other!=null and other.get_data()==b and other.get_size()==Vector2i(400,400) and other.get_format()==Image.FORMAT_RGBAH and other.has_mipmaps())
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b)
 print(JSON.stringify({"mip_bytes":b.size(),"mip_sha256":h.finish().hex_encode(),"resource_sha256":FileAccess.get_sha256(args[1]),"levels":other.get_mipmap_count(),"actual_cpu_roundtrip":true,"native_renderer_claim":false,"device_texture_limit_enum":RenderingDevice.LIMIT_MAX_TEXTURES_PER_SHADER_STAGE}))
 quit(0)
