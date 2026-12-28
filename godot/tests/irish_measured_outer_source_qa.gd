extends SceneTree
## Source gate only; full native A/B visual and ordinary legal launch separate.
func _initialize()->void:call_deferred("run")
func run()->void:
	var p:=IrishMappedTerrain.new();p.configure()
	assert(p.loaded and p.posts.size()==10000)
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--irish-measured-horizon" in args and not "--expect-invalid" in args
	assert((p.outer_preview!=null)==expected)
	var color_expected:bool=expected and "--irish-measured-horizon-color" in args and not "--expect-color-invalid" in args
	if expected:assert(p.outer_preview.color_ready==color_expected)
	var original_source_hash:=HashingContext.new();original_source_hash.start(HashingContext.HASH_SHA256);original_source_hash.update(p.posts.to_byte_array())
	assert(original_source_hash.finish().hex_encode()=="bcc0898bbfe5c1bc0b65e5fb70b89fceb54aa8b759ccd15387bd4db58664dffd")
	for z in 100:
		for x in 100:
			var q:Vector2=IrishMappedTerrain.SOURCE_MIN+Vector2(15.+30.*x,15.+30.*z)
			assert(p.absolute_elevation(q.x,q.y)==p.posts[z*100+x])
			assert(p.surveyed_apron_height(q)==p.height(q.x,q.y))
	assert(p.minimum==Vector2(-2642,-270) and p.maximum==Vector2(238,2610))
	var bounds:=ScenicTerrainApron.bounds(p)
	assert(bounds==Rect2(Vector2(-4667,-2295),Vector2(6930,6930)) if expected else bounds==Rect2(p.minimum-Vector2.ONE*1600.,p.dimensions()+Vector2.ONE*3200.))
	assert(p.surveyed_apron_spacing()==(30.0 if expected else 40.0))
	var art:=IrishMappedLandcoverArt.new();art.configure(p)
	var m:=art.material(false)
	var shader_path:=m.shader.resource_path
	assert(shader_path==("res://shaders/irish_mapped_measured_outer.gdshader" if color_expected else "res://shaders/irish_mapped_landcover.gdshader"))
	print("IRISH_MEASURED_SOURCE ",JSON.stringify({"geometry_active":expected,"color_active":color_expected,"exact_core_posts":10000,"source_bounds":str(bounds),"physical_bounds":str(Rect2(p.minimum,p.dimensions())),"shader":shader_path,"geometry_spacing":p.surveyed_apron_spacing(),"source_height_sample":p.surveyed_apron_height(Vector2(-4000.,3000.))}))
	quit(0)
