extends SceneTree
## Actual engine stretch geometry experiment only. No Web or game assets,
## source flags, physical input or 3D rendering/pixel claim.
var failures:=0
var checks:=0
var camera:Camera3D
var backdrop:ColorRect

func _initialize()->void:
	_run.call_deferred()

func _expect(condition:bool,description:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(description)

func _snapshot(label:String)->Dictionary:
	var rect:=root.get_visible_rect()
	var transform:=root.get_screen_transform()
	var mapped:=transform*rect
	var right:=rect.position+Vector2(rect.size.x,rect.size.y*.5)
	var center:=rect.get_center()
	var view_texture:Variant=root.get_texture()
	var row:Dictionary={"label":label,"window":root.size,"logical":rect,"screen_transform":transform,"final_transform":root.get_final_transform(),"stretch_transform":root.get_stretch_transform(),"mapped":mapped,"render_texture_size":view_texture.get_size() if is_instance_valid(view_texture) else null,"backdrop":backdrop.get_global_rect(),"quality_scale":root.scaling_3d_scale,"content_scale_mode":root.content_scale_mode,"content_scale_aspect":root.content_scale_aspect,"content_scale_size":root.content_scale_size,"camera_keep_aspect":camera.keep_aspect,"camera_transform":camera.global_transform,"camera_fov":camera.fov,"center_ray":camera.project_ray_normal(center),"right_ray":camera.project_ray_normal(right)}
	print("ACTUAL PORTRAIT STRETCH ",row)
	return row

func _settle()->void:
	await process_frame
	await process_frame

func _run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size=Vector2i(1600,900)
	root.scaling_3d_scale=1.0
	backdrop=ColorRect.new()
	backdrop.color=Color(0.1,0.2,0.3)
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera=Camera3D.new()
	root.add_child(camera)
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=75.0
	camera.current=true
	root.size=Vector2i(2360,1640)
	await _settle()
	var landscape:=_snapshot("legacy landscape")
	_expect(landscape.window==Vector2i(2360,1640),"actual requested landscape root size")
	_expect(landscape.logical.size.is_equal_approx(Vector2(1600,900)),"legacy 16:9 logical dimensions")
	root.size=Vector2i(1640,2360)
	await _settle()
	var portrait_keep:=_snapshot("legacy portrait KEEP")
	_expect(portrait_keep.window==Vector2i(1640,2360),"actual requested portrait root size")
	_expect(portrait_keep.logical.size.is_equal_approx(Vector2(1600,900)),"legacy logical dimensions unchanged")
	_expect(absf(portrait_keep.mapped.size.x-1640.0)<=2.0 and absf(portrait_keep.mapped.size.y-922.5)<=2.0,"legacy portrait mapped content height ~923")
	_expect(absf(portrait_keep.mapped.position.y-(2360.0-922.5)*.5)<=2.0,"actual letterbox center offset")
	root.content_scale_size=Vector2i(960,1280)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	await _settle()
	var portrait:=_snapshot("portrait review EXPAND")
	_expect(portrait.window==portrait_keep.window,"actual unchanged physical window")
	_expect(absf(portrait.logical.size.x-960.0)<=2.0 and absf(portrait.logical.size.y-(2360.0/1640.0*960.0))<=2.0,"expanded logical aspect")
	_expect(portrait.mapped.position.length()<=2.0,"no expanded black-bar offset")
	_expect(absf(portrait.mapped.size.x-1640.0)<=2.0 and absf(portrait.mapped.size.y-2360.0)<=2.0,"expanded mapped content fills actual window")
	_expect(portrait.backdrop.size.is_equal_approx(portrait.logical.size),"real anchored Control covers expanded logical area")
	_expect(portrait.quality_scale==1.0 and portrait.content_scale_mode==landscape.content_scale_mode,"unchanged 3D scale property and canvas-items mode; not GPU proof")
	var css_per_logical:=minf(820.0/portrait.logical.size.x,1180.0/portrait.logical.size.y)
	var previous_css:=minf(820.0/portrait_keep.logical.size.x,1180.0/portrait_keep.logical.size.y)
	_expect(ceilf(44.0/css_per_logical)==52.0 and ceilf(44.0/previous_css)==86.0,"synthetic 820 CSS width min target arithmetic")
	_expect(portrait.camera_keep_aspect==landscape.camera_keep_aspect and portrait.camera_fov==landscape.camera_fov and portrait.camera_transform==landscape.camera_transform,"unchanged camera source properties")
	_expect(portrait.center_ray.is_equal_approx(portrait_keep.center_ray),"center ray same")
	var keep_half:=rad_to_deg(portrait_keep.center_ray.angle_to(portrait_keep.right_ray))
	var expand_half:=rad_to_deg(portrait.center_ray.angle_to(portrait.right_ray))
	_expect(keep_half>50.0 and expand_half<32.0 and expand_half>20.0,"actual narrower horizontal ray field in portrait")
	print("ACTUAL CAMERA HALF FIELD ",keep_half," -> ",expand_half)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size=Vector2i(1600,900)
	root.size=Vector2i(2360,1640)
	await _settle()
	var restored:=_snapshot("restore landscape")
	for key in ["window","logical","screen_transform","final_transform","stretch_transform","mapped","backdrop","quality_scale","content_scale_mode","content_scale_aspect","content_scale_size","camera_keep_aspect","camera_transform","camera_fov","center_ray","right_ray"]:
		_expect(restored[key]==landscape[key],"exact restoration "+key)
	print("PORTRAIT STRETCH ENGINE CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
