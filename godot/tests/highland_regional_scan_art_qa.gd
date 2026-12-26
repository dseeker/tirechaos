extends SceneTree
const Source=preload("res://scripts/highland_regional_scan_art.gd")
func _initialize()->void:
	var a:=Source.new()
	if not a.configure():print("FAIL ",a.status);quit(1);return
	print(a.status)
	for ex in [false,true]:
		var m:=a.material(ex)
		if m==null:push_error("missing native material");quit(1);return
		for key in ["scan_diff","scan_normal","scan_arm"]:
			if m.get_shader_parameter(key)==null or m.get_shader_parameter(key).get_layers()!=8:push_error("source array missing "+key);quit(1);return
	print("PASS real eight-layer texture array/material resources")
	quit()
