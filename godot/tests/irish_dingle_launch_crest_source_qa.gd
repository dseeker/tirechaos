extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	if not ok:failures.append(label)
func _initialize()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--irish-actual-dingle-c-review" in args and not "--no-irish-actual-dingle-c-review" in args and "--irish-actual-dingle-c-launch-crest" in args and not "--no-irish-actual-dingle-c-launch-crest" in args
	var selected:=IrishDingleLaunchCrest.active(p,true)
	check(selected==expected,"actual source selection and negative wins")
	check(not IrishDingleLaunchCrest.active(p,false),"free exploration/practice scope remains unset")
	var fallback:=Vector2(-12,0)
	var launch:=IrishDingleLaunchCrest.origin(selected,fallback)
	check(launch==(Vector2(-10,-210) if selected else fallback),"actual native launch origin and fallback exact")
	var test_angles:=[-70.,-45.,-25.,0.,25.,45.,70.]
	for a:float in test_angles:
		var rel:=deg_to_rad(a);var abs_yaw:=IrishDingleLaunchCrest.world_yaw(rel,selected)
		check(absf(rad_to_deg(abs_yaw)-(a-15. if selected else a))<.000001,"actual base+relative yaw")
		check(absf(IrishDingleLaunchCrest.relative_yaw(abs_yaw,selected)-rel)<.000001,"relative control roundtrip")
		check(IrishDingleLaunchCrest.direction(rel,selected).distance_to(Vector3(cos(abs_yaw),0,sin(abs_yaw)))==0.,"same preview/camera/release direction")
		if not selected:check(abs_yaw==rel,"exact old/off yaw")
	check(IrishDingleLaunchCrest.slider_min(selected,-180.)==(-70. if selected else -180.),"relative slider minimum")
	check(IrishDingleLaunchCrest.slider_max(selected,180.)==(70. if selected else 180.),"relative slider maximum")
	if selected:
		check(absf(rad_to_deg(IrishDingleLaunchCrest.world_yaw(deg_to_rad(-100.),true))+85.)<.000001,"left absolute clamp")
		check(absf(rad_to_deg(IrishDingleLaunchCrest.world_yaw(deg_to_rad(100.),true))-55.)<.000001,"right absolute clamp")
		check(p.open_site(launch),"native four grass corner source and normal")
		var h:=p.collision_height(launch.x,launch.y);check(absf(h-50.36565399169922)<.000001,"native actual source seating elevation")
		var forward:=IrishDingleLaunchCrest.direction(0.,true);var transect:Array[float]=[]
		for d in range(0,121,2):
			var q:=launch+Vector2(forward.x,forward.z)*d;transect.append(p.height(q.x,q.y))
		var drop20:=h-transect[10];var rise:=transect[33]-transect[29];var renewed:=transect[33]-transect[37]
		check(drop20>=1.0 and drop20<=5.0 and rise>=.25 and renewed>=.5,"actual geographic default down/up/down; no solver claim")
		print("DINGLE_CREST_SOURCE ",JSON.stringify({"snapshot":IrishDingleLaunchCrest.snapshot(p,true,0.),"drop20":drop20,"rise58_66":rise,"renewed_drop66_74":renewed}))
	else:check(IrishDingleLaunchCrest.snapshot(p,false,0.)=={"active":false},"off snapshot remains inactive")
	print("DINGLE_CREST_GATE ",JSON.stringify({"selected":selected,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
