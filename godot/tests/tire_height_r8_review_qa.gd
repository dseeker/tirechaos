extends SceneTree
# Actual source CPU representation and all15 full 640-ring meshes.
# No user device GPU/FPS, heap peak or browser performance claim.
const Art=preload("res://scripts/career_tire_art.gd")
const RED_SHA:="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
const RINGS:=640
func raw_sha(data:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func digest(v:Variant)->String:return raw_sha(var_to_bytes(v))
func red_sha(im:Image)->String:
 assert(im!=null and not im.is_empty() and not im.is_compressed() and not im.has_mipmaps())
 var fmt:=im.get_format();var count:=im.get_width()*im.get_height();var bytes:=im.get_data()
 if fmt==Image.FORMAT_R8:assert(bytes.size()==count);return raw_sha(bytes)
 assert(fmt in [Image.FORMAT_RGB8,Image.FORMAT_RGBA8]);var stride:=3 if fmt==Image.FORMAT_RGB8 else 4
 assert(bytes.size()==count*stride)
 var red:=PackedByteArray();red.resize(count)
 for i in count:red[i]=bytes[i*stride]
 return raw_sha(red)
func _initialize()->void:call_deferred("run")
func run()->void:
 var args:=OS.get_cmdline_user_args();var positive:bool="--tire-height-r8-review" in args and "--no-tire-height-r8-review" not in args
 assert(not Art._height_r8_review_for(PackedStringArray()) and Art._height_r8_review_for(PackedStringArray(["--tire-height-r8-review"])) and not Art._height_r8_review_for(PackedStringArray(["--tire-height-r8-review","--no-tire-height-r8-review"])) and Art._height_r8_review_requested()==positive)
 var rgb:=Image.create_from_data(2,2,false,Image.FORMAT_RGB8,PackedByteArray([0,5,255,1,7,128,127,33,12,255,0,9]))
 assert(Art._height_r8_eligible(rgb));var rgb_red:=red_sha(rgb);rgb.convert(Image.FORMAT_R8);assert(rgb.get_format()==Image.FORMAT_R8 and red_sha(rgb)==rgb_red and not Art._height_r8_eligible(rgb))
 var mips:=Image.create(4,4,true,Image.FORMAT_RGBA8);var float_img:=Image.create(2,2,false,Image.FORMAT_RGBAF)
 assert(not Art._height_r8_eligible(mips) and not Art._height_r8_eligible(float_img) and not Art._height_r8_eligible(null))
 var tex:=load(Art.TREAD_PATH) as Texture2D;assert(tex!=null and tex.get_size()==Vector2(1536,3840))
 var original:=tex.get_image();assert(original!=null and original.get_size()==Vector2i(1536,3840) and original.get_format()==Image.FORMAT_RGBA8 and not original.has_mipmaps() and Art._height_r8_eligible(original))
 var source_bytes:=original.get_data().size();var source_sha:=raw_sha(original.get_data());var source_red:=red_sha(original)
 assert(source_bytes==23592960 and source_red==RED_SHA);original=null
 assert(Art._height==null);Art.ensure_height()
 var held:Image=Art._height;assert(held!=null and held.get_size()==Vector2i(1536,3840) and not held.has_mipmaps())
 assert(held.get_format()==(Image.FORMAT_R8 if positive else Image.FORMAT_RGBA8))
 var held_bytes:=held.get_data().size();assert(held_bytes==(5898240 if positive else 23592960) and red_sha(held)==source_red)
 var rows:Array=[];var specs:=Art.references();assert(specs.size()==15)
 for spec in specs:
  var id:String=spec.id;var mesh:=Art.build(spec,RINGS);assert(mesh!=null and mesh.get_surface_count()==1)
  var a:Array=mesh.surface_get_arrays(0);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var c:PackedColorArray=a[Mesh.ARRAY_COLOR];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  assert(v.size()>0 and v.size()==n.size() and v.size()==c.size() and ix.size()==v.size()*6)
  var row:={"id":id,"rings":RINGS,"vertices":v.size(),"indices":ix.size(),"vertex_array_sha":digest(v),"normal_array_sha":digest(n),"color_array_sha":digest(c),"index_array_sha":digest(ix),"all_surface_arrays_sha":digest(a)}
  rows.append(row);print("ACTUAL TIRE HEIGHT MESH ",JSON.stringify(row))
  # QA-only release between actual cases; runtime cache policy untouched.
  Art._cache.clear();mesh=null
 var mat:=Art.material(specs[0]);assert(mat.get_shader_parameter("tread_atlas")==tex)
 assert((load(Art.TREAD_PATH) as Texture2D)==tex and tex.get_size()==Vector2(1536,3840))
 var original_after:=tex.get_image();assert(original_after.get_format()==Image.FORMAT_RGBA8 and original_after.get_data().size()==source_bytes and raw_sha(original_after.get_data())==source_sha and red_sha(original_after)==source_red)
 var report:={"requested":positive,"actual_original_format":int(original_after.get_format()),"actual_cpu_height_format":int(held.get_format()),"actual_original_dimensions":[1536,3840],"actual_no_mips":true,"actual_original_payload_bytes":source_bytes,"actual_cpu_height_payload_bytes":held_bytes,"actual_original_rgba_sha":source_sha,"actual_source_red_sha":source_red,"actual_cpu_height_red_sha":red_sha(held),"actual_original_texture_same_instance_material_and_reload":true,"actual_original_texture_bytes_unchanged":true,"actual_full_mesh_count":rows.size(),"actual_full_mesh_rows":rows,"actual_full_mesh_rows_sha":digest(rows),"hardware_fps_or_gpu_memory_claim":false}
 print("TIRE HEIGHT R8 SOURCE QA ",JSON.stringify(report));quit(0)
