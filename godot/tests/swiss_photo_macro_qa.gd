extends SceneTree
# Light actual imported shader/texture wiring test, not a visual-stage pass.
const Photo=preload("res://scripts/swiss/swiss_photo_macro.gd")
var passed:=0
var failed:=0
func _check(ok:bool,label:String)->void:
	if ok:
		passed+=1;print("PASS ",label)
	else:
		failed+=1;printerr("FAIL ",label)
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	_check(Photo.uv_for_local(Vector2(-4960,-5280)).is_equal_approx(Vector2.ZERO),"NW exact source edge")
	_check(Photo.uv_for_local(Vector2(5280,4960)).is_equal_approx(Vector2.ONE),"SE exact source edge")
	_check(Photo.uv_for_local(Vector2.ZERO).is_equal_approx(Vector2(4960.0,5280.0)/10240.0),"existing LV95 anchor registration")
	_check(Photo.uv_for_local(Vector2(640,0)).x>Photo.uv_for_local(Vector2.ZERO).x,"east increases U")
	_check(Photo.uv_for_local(Vector2(0,640)).y>Photo.uv_for_local(Vector2.ZERO).y,"south increases V (no inversion)")
	for low in [false,true]:
		var shader:Shader=load("res://shaders/swiss_geospatial_web.gdshader" if low else "res://shaders/swiss_geospatial.gdshader")
		var m:=ShaderMaterial.new();m.shader=shader
		var label:="Compatibility" if low else "Forward+"
		_check(not Photo.configure(m,false,low),label+" baseline remains disabled")
		_check(m.get_shader_parameter("swiss_photo_macro_enabled")==false,label+" baseline bool false")
		var parameters:Dictionary={}
		for uniform in shader.get_shader_uniform_list():parameters[uniform.name]=true
		_check(parameters.has("swiss_photo_macro") and parameters.has("swiss_photo_bounds"),label+" actual shader uniforms reflected")
		_check(Photo.configure(m,true,low),label+" photo setup succeeds")
		_check(m.get_shader_parameter("swiss_photo_macro_enabled")==true,label+" explicit flag enabled")
		var tex:Texture2D=m.get_shader_parameter("swiss_photo_macro")
		var size:=1024 if low else 2048
		_check(tex!=null and tex.get_width()==size and tex.get_height()==size,label+" exact atlas dimensions")
		_check(m.get_shader_parameter("swiss_photo_bounds")==Vector4(-4960,-5280,10240,10240),label+" exact shader domain")
		if tex!=null:
			var image:=tex.get_image()
			_check(image!=null and image.has_mipmaps(),label+" actual imported atlas has mipmaps")
			if image!=null and image.is_compressed():image.decompress()
			if image!=null:
				var p0:=Photo.uv_for_local(Vector2.ZERO)*float(size)
				var p1:=Photo.uv_for_local(Vector2(4560,330))*float(size)
				var p2:=Photo.uv_for_local(Vector2(-2800,1100))*float(size)
				var a:=image.get_pixel(int(p0.x),int(p0.y))
				var b:=image.get_pixel(int(p1.x),int(p1.y))
				var c:=image.get_pixel(int(p2.x),int(p2.y))
				print(label," photo samples anchor/east valley/west slope ",a," ",b," ",c)
				_check(a!=b and a!=c and b!=c,label+" geographic samples distinguish real locations")
		_check(not Photo.configure(m,false,low) and m.get_shader_parameter("swiss_photo_macro_enabled")==false,label+" repeated opt-out restores baseline")
	print("SWISS PHOTO MACRO QA ",passed,"/",passed+failed)
	quit(1 if failed>0 else 0)
