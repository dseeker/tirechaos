extends SceneTree
# Actual generated mesh, material binding, selected tread data, and native
# card path/file/decoded dimensions. No fabricated images or game launches.
const Art=preload("res://scripts/career_tire_art.gd")
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
var images:Dictionary={}
var hashes:Dictionary={}
func image_for(tex:Texture2D)->Image:
	if tex==null:return null
	var path:=tex.resource_path
	if not images.has(path):
		var image:=tex.get_image()
		if image.is_compressed():image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		images[path]=image
	return images[path]
func data_hash(tex:Texture2D)->String:
	if tex==null:return ""
	var path:=tex.resource_path
	if not hashes.has(path):
		var image:=image_for(tex)
		hashes[path]=image.get_data().hex_encode().sha256_text()
	return str(hashes[path])
func _initialize()->void:
	var released:bool="--legacy-released-reference" in OS.get_cmdline_user_args()
	var rows:Array=[]
	for spec in Art.references():
		var id:String=spec.id
		var idx:=Art.LOOK_IDS.find(id)
		var mesh:=Art.build(spec,128)
		var a:=mesh.surface_get_arrays(0)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var mat:=Art.material(spec,0)
		var tread:Texture2D=mat.get_shader_parameter("tread_atlas")
		var im:=image_for(tread)
		var pair_row:=-1 if released else int(mat.get_shader_parameter("pair_tread_row"))
		var row:=pair_row if pair_row>=0 else idx
		assert(im.get_width()==1536 and im.get_height()>=(row+1)*256)
		var row_hash:=im.get_region(Rect2i(0,row*256,1536,256)).get_data().hex_encode().sha256_text()
		var observed:=false if released else bool(mat.get_shader_parameter("pair_observed_enabled"))
		var road_row:=-1 if released else int(mat.get_shader_parameter("road_photo_row"))
		var truck:=false if released else bool(mat.get_shader_parameter("truck_sidewall_photo_enabled"))
		var observed_hash:=""
		var observed_settings:=Vector3.ZERO
		var gain:=Vector3.ZERO
		var road_hash:=""
		var truck_hash:=""
		if observed:
			observed_hash=data_hash(mat.get_shader_parameter("pair_observed_rubber"))
			observed_settings=mat.get_shader_parameter("pair_observed_settings")
			gain=mat.get_shader_parameter("pair_mold_gains")
		if road_row>=0:road_hash=data_hash(mat.get_shader_parameter("road_tread_photo"))
		if truck:truck_hash=data_hash(mat.get_shader_parameter("truck_sidewall_photo"))
		var card_paths:Array=[]
		var card_hashes:Array=[]
		var card_sizes:Array=[]
		for design in 3:
			var custom:=Art.material(spec,design)
			assert(custom.get_shader_parameter("tread_atlas")==tread and custom.get_shader_parameter("source_art_profile")==mat.get_shader_parameter("source_art_profile"))
			if not released:
				assert(int(custom.get_shader_parameter("pair_tread_row"))==pair_row and bool(custom.get_shader_parameter("pair_observed_enabled"))==observed)
				assert(int(custom.get_shader_parameter("road_photo_row"))==road_row and bool(custom.get_shader_parameter("truck_sidewall_photo_enabled"))==truck)
			var p:=Catalog.thumbnail_path(id,design)
			assert(not p.is_empty())
			var tex:Texture2D=load(p)
			assert(tex!=null)
			card_paths.append(p)
			card_hashes.append(FileAccess.get_sha256(p))
			card_sizes.append([tex.get_width(),tex.get_height()])
		rows.append({"id":id,"physical_spec":spec,"vertex":v.to_byte_array().hex_encode().sha256_text(),"normal":n.to_byte_array().hex_encode().sha256_text(),"tread_path":tread.resource_path,"tread_full_hash":data_hash(tread),"selected_row_hash":row_hash,"tread_row":pair_row,"source_profile":str(mat.get_shader_parameter("source_art_profile")),"source_v1":mat.get_shader_parameter("source_art_v1"),"source_v2":mat.get_shader_parameter("source_art_v2"),"retained_photo_hash":data_hash(mat.get_shader_parameter("class_photo_residual")),"scan_color":data_hash(mat.get_shader_parameter("scan_color")),"scan_normal":data_hash(mat.get_shader_parameter("scan_normal")),"scan_arm":data_hash(mat.get_shader_parameter("scan_arm")),"observed":observed,"observed_hash":observed_hash,"observed_settings":str(observed_settings),"gain":str(gain),"road_row":road_row,"road_hash":road_hash,"truck":truck,"truck_hash":truck_hash,"card_paths":card_paths,"card_hashes":card_hashes,"card_sizes":card_sizes})
	print("LEGACY SOURCE PROOF ",JSON.stringify(rows))
	quit()

