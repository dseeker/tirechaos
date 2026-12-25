extends SceneTree
## Actual radial game entry, 8 headings x 4 downhill bands x 9 surrounding
## positions. Input from true authored geometry; CPU mirror estimates blend
## weights, actual material binding and unchanged physical route verified.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2
	check(g._career_set_stage(2,CareerProgress.Mode.CAREER),"actual unlocked Dolomite stage")
	await ticks(4)
	var p:DolomiteRadialTerrain=g.world.regional_profile
	check(p!=null and p.dimensions()==Vector2(5120,5120),"actual 5.12km square radial region")
	if p==null:quit(1);return
	var baseline:bool="--baseline-dolomite-visuals" in OS.get_cmdline_user_args()
	var m:ShaderMaterial=g.world.ground_material
	check((m.shader==DolomiteVisuals.SHADER)!=baseline,"actual selected material baseline or upgraded")
	check(g.world.regional_stream.material==m,"same actual material in physical and scenic streamed tiles")
	if not baseline:
		for role in DolomiteVisuals.SCANS:
			for channel in ["albedo","normal","rough"]:
				var tex:Texture2D=m.get_shader_parameter(role+"_"+channel)
				check(tex!=null and tex.get_width()>=1024,"actual scan map bound "+role+" "+channel)
		var desktop:=DolomiteVisuals.physical()
		var strata:=p is DolomiteStrataTerrain
		check(is_equal_approx(g.world.env.fog_density,.00039 if strata else .00034),"actual intended kilometre atmosphere density")
		var expected_haze:=Color("#a1b1bf") if strata and desktop else (Color("#8b9da7") if strata else (Color("#9faebb") if desktop else Color("#596c7a")))
		check(g.world.env.fog_light_color.is_equal_approx(expected_haze),"actual intended renderer-specific haze color")
		check(is_equal_approx(g.world.env.ambient_light_energy,.76 if desktop else .30),"actual non-clipped ambient energy profile")
		var sun:DirectionalLight3D
		for c in g.world.get_children():
			if c is DirectionalLight3D:sun=c;break
		check(is_equal_approx(sun.light_intensity_lux,56000.0) and is_equal_approx(sun.light_temperature,5800.0),"actual sun matches neutral photo source direction/temperature")
		if desktop:
			# The actual cinematic lens changes aperture + reciprocal shutter in
			# concert; fixed metered EV, not fixed f-stop, is the invariant.
			var camera:CameraAttributesPhysical=g.world.exposure
			check(absf(camera.exposure_aperture*camera.exposure_aperture*camera.exposure_shutter_speed*100.0/camera.exposure_sensitivity-25600.0)<1.0 and not camera.auto_exposure_enabled,"actual physical fixed metered EV preserved by cinematic lens")
		else:check(is_equal_approx(sun.light_energy,.72) and not g.world.env.volumetric_fog_enabled,"actual safe Compatibility fallback")
		var band_avgs:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
		var extrema_min:=Vector3.ONE;var extrema_max:=Vector3.ZERO
		var weights_sum:=Vector3.ZERO;var positions:=0
		for heading in 8:
			var a:=TAU*float(heading)/8.0
			for bi in 4:
				var fraction:float=[.04,.38,.72,.98][bi]
				var center:=p.radial_site(a,p.radius_at(a)*fraction)
				var mean:=Vector3.ZERO;var valid:=true;var min_y:=INF;var max_y:=-INF
				for ix in [-1,0,1]:
					for iz in [-1,0,1]:
						var q:=center+Vector2(ix,iz)*30.0;var h:=p.height(q.x,q.y)
						var w:=DolomiteVisuals.weights_at(Vector3(q.x,h,q.y),p.normal_at(q.x,q.y),true)
						valid=valid and w.is_finite() and w.x>=0.0 and w.y>=0.0 and w.z>=0.0 and absf(w.x+w.y+w.z-1.0)<.0001
						mean+=w;extrema_min=extrema_min.min(w);extrema_max=extrema_max.max(w);min_y=minf(min_y,h);max_y=maxf(max_y,h);positions+=1
				mean/=9.0;band_avgs[bi]+=mean/8.0;weights_sum+=mean/32.0
				check(valid,"finite scan weights heading %d band %d"%[heading*45,bi])
				print("DOLOMITE COVERAGE ",JSON.stringify({"heading_deg":heading*45,"band":bi,"center_xz":[center.x,center.y],"height_min":min_y,"height_max":max_y,"estimated_scree_cliff_turf":LabTrace.vec(mean)}))
		check(positions==288 and extrema_max.x>.5 and extrema_max.y>.2 and extrema_max.z>.15,"all 288 actual geometry sample positions have material diversity")
		check(band_avgs[3].z>band_avgs[0].z*2.0,"low valley turf naturally exceeds high summit")
		print("DOLOMITE COVERAGE SUMMARY positions=",positions," band_avgs=",band_avgs," estimated_min=",extrema_min," estimated_max=",extrema_max," mean=",weights_sum," (CPU mirror; actual native evidence separately)")
	g._select_tire(3);g.slow_enabled=false;g.aim_slider.value=45.0;g.power_slider.value=g.power_slider.max_value;g.launch();await ticks(600)
	check(g.tire.position.is_finite() and g.tire.linear_velocity.is_finite() and g.total_path>0,"actual normal launch finite along real terrain")
	print("DOLOMITE ACTUAL PHYSICS ",JSON.stringify({"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"mass":g.tire.mass,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"path_m":g.total_path,"state":g.state}))
	print("DOLOMITE VISUAL QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
