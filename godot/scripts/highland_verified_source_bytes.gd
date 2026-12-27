class_name HighlandVerifiedSourceBytes
extends RefCounted
## Exact original provider bytes in development, or explicit unimported
## .source.bin aliases in optional native export. No runtime network.
static func read_exact(path:String,sha:String)->PackedByteArray:
 for candidate in [path+".source.bin",path]:
  if not FileAccess.file_exists(candidate):continue
  var data:=FileAccess.get_file_as_bytes(candidate)
  if data.is_empty():continue
  var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data)
  if h.finish().hex_encode()==sha:return data
 return PackedByteArray()
static func verified(path:String,sha:String)->bool:return not read_exact(path,sha).is_empty()
static func jpeg(path:String,sha:String)->Image:
 var raw:=read_exact(path,sha)
 if raw.is_empty():return null
 var img:=Image.new()
 if img.load_jpg_from_buffer(raw)!=OK:return null
 return img
static func hdr(path:String,sha:String)->Image:
 var raw:=read_exact(path,sha)
 if raw.is_empty():return null
 # Godot4.8 has no Radiance HDR buffer loader. Decode exact checked bytes
 # with the same native .hdr decoder via a temporary user-data file, then
 # remove it. Development path can be decoded directly after hash check.
 if FileAccess.file_exists(path) and FileAccess.get_sha256(path)==sha:
  return Image.load_from_file(path)
 if OS.has_feature("web"):return null
 var temp:="user://highland_source_%s_%s.hdr"%[OS.get_process_id(),Time.get_ticks_usec()]
 var f:=FileAccess.open(temp,FileAccess.WRITE)
 if f==null:return null
 f.store_buffer(raw);f.close()
 var img:Image
 if FileAccess.get_sha256(temp)==sha:img=Image.load_from_file(temp)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
 return img
