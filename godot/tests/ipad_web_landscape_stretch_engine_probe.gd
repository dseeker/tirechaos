extends SceneTree
## Actual isolated headless engine transform/Camera3D geometry only.
## Synthetic CSS sample is used solely to exercise the exact pure policy
## against actual test Window dimensions; never a browser/device or GPU claim.
const Portrait=preload("res://scripts/ipad_web_portrait_layout_policy.gd")
const Policy=preload("res://scripts/ipad_web_responsive_layout_policy.gd")
const RESTORE_KEYS=["window","logical","screen_transform","final_transform","stretch_transform","mapped","render_texture_size","backdrop","quality_scale","content_scale_mode","content_scale_aspect","content_scale_size","camera_keep_aspect","camera_transform","camera_fov","center_ray","right_ray"]
var checks:=0
var failures:=0
var camera:Camera3D
var backdrop:ColorRect

func _initialize()->void:_run.call_deferred()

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
	print("ACTUAL LANDSCAPE STRETCH ",row)
	return row

func _settle()->void:
	await process_frame
	await process_frame

func _sample()->Dictionary:
	# Synthetic CSS/DPR=2 from actual test Window only. No DOM or device.
	var actual:=root.size
	return Portrait.validate_sample({"css_rect":[0,0,float(actual.x)/2.0,float(actual.y)/2.0],"backing":[actual.x,actual.y],"dpr":2.0,"automatic_downscale":false},actual)

func _apply_fixture_plan(plan:Dictionary)->void:
	# Only this isolated test applies the pure decision. No runtime owner,
	# callback, game input or production code is executed here.
	if plan.change:
		root.content_scale_aspect=plan.aspect
		root.content_scale_size=plan.size

func _check_case(label:String,window_size:Vector2i)->void:
	root.size=window_size
	await _settle()
	var legacy:=_snapshot(label+" legacy KEEP")
	var legacy_height:=float(window_size.x)*9.0/16.0
	_expect(legacy.window==window_size,label+" actual requested Window size")
	_expect(legacy.logical.size.is_equal_approx(Vector2(1600,900)),label+" exact legacy logical size")
	_expect(absf(legacy.mapped.size.x-float(window_size.x))<=2.0 and absf(legacy.mapped.size.y-legacy_height)<=2.0,label+" actual legacy aspect fit")
	_expect(absf(legacy.mapped.position.y-(float(window_size.y)-legacy_height)*.5)<=2.0,label+" actual legacy centered bars")
	var plan:=Policy.next_layout(_sample(),Policy.LEGACY,false,true)
	_expect(plan.change and plan.layout==Policy.LANDSCAPE and plan.size==Vector2i(1600,900) and plan.aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,label+" exact independent landscape decision")
	_apply_fixture_plan(plan)
	await _settle()
	var expanded:=_snapshot(label+" expanded")
	var expected_height:=float(window_size.y)*1600.0/float(window_size.x)
	_expect(expanded.window==legacy.window,label+" same actual Window/backing")
	_expect(absf(expanded.logical.size.x-1600.0)<=2.0 and absf(expanded.logical.size.y-expected_height)<=2.0,label+" actual enlarged logical extent")
	_expect(expanded.mapped.position.length()<=2.0,label+" no actual mapped black-bar offset")
	_expect(expanded.mapped.size.distance_to(Vector2(window_size))<=2.0,label+" actual mapped root fills physical window")
	_expect(expanded.backdrop.size.is_equal_approx(expanded.logical.size),label+" actual anchored Control covers expanded logical area")
	_expect(expanded.quality_scale==1.0 and expanded.content_scale_mode==legacy.content_scale_mode,label+" 3D scale property and canvas-items unchanged; not GPU proof")
	_expect(expanded.content_scale_size==Vector2i(1600,900) and expanded.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,label+" actual width-preserving base+EXPAND")
	_expect(expanded.camera_keep_aspect==legacy.camera_keep_aspect and expanded.camera_transform==legacy.camera_transform and expanded.camera_fov==legacy.camera_fov,label+" actual camera source pose and FOV unchanged")
	_expect(expanded.center_ray.is_equal_approx(legacy.center_ray),label+" actual center ray unchanged")
	var legacy_half:=rad_to_deg(legacy.center_ray.angle_to(legacy.right_ray))
	var expanded_half:=rad_to_deg(expanded.center_ray.angle_to(expanded.right_ray))
	var expected_half:=rad_to_deg(atan(tan(deg_to_rad(75.0*.5))*float(window_size.x)/float(window_size.y)))
	_expect(absf(legacy_half-53.75619)<.1,label+" legacy actual camera half field")
	_expect(absf(expanded_half-expected_half)<.1 and expanded_half<legacy_half,label+" actual narrower horizontal half field matches aspect")
	print("ACTUAL LANDSCAPE CAMERA HALF FIELD ",label," ",legacy_half," -> ",expanded_half)
	var restore:=Policy.next_layout(_sample(),Policy.LANDSCAPE,false,false)
	_expect(restore.change and restore.layout==Policy.LEGACY and restore.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,label+" explicit off restore plan")
	_apply_fixture_plan(restore)
	await _settle()
	var restored:=_snapshot(label+" restored")
	for key in RESTORE_KEYS:
		_expect(restored[key]==legacy[key],label+" exact restored "+key)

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
	await _check_case("1.44 tablet",Vector2i(2360,1640))
	await _check_case("4:3 tablet",Vector2i(2048,1536))
	root.size=Vector2i(1920,1080)
	await _settle()
	var before:=_snapshot("true 16:9 baseline")
	_expect(before.window==Vector2i(1920,1080),"16:9 actual requested size")
	_expect(before.logical.size==Vector2(1600,900),"16:9 exact legacy logical size")
	_expect(before.mapped.position.length()<=1.0 and before.mapped.size.distance_to(Vector2(1920,1080))<=1.0,"16:9 baseline already fills window")
	var plan:=Policy.next_layout(_sample(),Policy.LEGACY,true,true)
	_expect(not plan.change and plan.layout==Policy.LEGACY and plan.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"16:9 does not apply any review setter")
	_apply_fixture_plan(plan)
	await _settle()
	var after:=_snapshot("true 16:9 remains legacy")
	for key in RESTORE_KEYS:
		_expect(after[key]==before[key],"16:9 exact parity "+key)
	print("LANDSCAPE STRETCH ENGINE CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
