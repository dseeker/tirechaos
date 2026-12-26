extends SceneTree
# Geography-wide sample of actual surveyed source and CPU mirror of visual
# coverage weights; map is not a render and does not change terrain physics.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func fractf(x:float)->float:return x-floorf(x)
func hsh(p:Vector2)->float:
	var q:=Vector3(fractf(p.x*.1031),fractf(p.y*.1031),fractf(p.x*.1031))
	q+=Vector3.ONE*q.dot(Vector3(q.y,q.z,q.x)+Vector3.ONE*33.33)
	return fractf((q.x+q.y)*q.z)
func ns(p:Vector2)->float:
	var i:=p.floor();var f:=p-i;f=f*f*(Vector2(3,3)-f*2.0)
	return lerpf(lerpf(hsh(i),hsh(i+Vector2(1,0)),f.x),lerpf(hsh(i+Vector2(0,1)),hsh(i+Vector2.ONE),f.x),f.y)
func cover(x:float,z:float,alt:float,n:Vector3)->Vector3:
	var snowline:=2100.+90.*sin(x*.004+z*.003)+70.*cos(z*.006-x*.003)
	var snow:=smoothstep(snowline-120.,snowline+160.,alt)
	var macro:=ns(Vector2(x,z)*.011)*.55+ns(Vector2(x,z)*.003)*.45
	var rocky:=smoothstep(.17,.37,1.-clampf(n.y,0.,1.))
	var scoured:=clampf(Vector2(n.x,n.z).length()*(.42+.35*macro),0.,.38)
	var edge:=clampf(snow*(1.-rocky)*(1.-.45*scoured)+.08*(macro-.5)*snow,0.,1.)
	var stone:=clampf(rocky+.14*smoothstep(.58,.88,macro)*(1.-edge)+scoured*snow*.20,0.,1.-edge)
	return Vector3(edge,stone,1.-edge-stone)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	check(w.visual_material.get_shader_parameter("swiss_visual_grade")==true,"actual shared surveyed material enables deterministic calibrated surface grade")
	var out:=FileAccess.open(OS.get_user_data_dir()+"/swiss-visual-coverage.csv",FileAccess.WRITE)
	out.store_line("x,z,altitude,ny,snow,rock,grass,physical,bearing_sector,altitude_band")
	var origin:Vector2=SwissTerrain.DEM.origin_m
	var samples:=0;var good:=0;var bands:Dictionary={};var bearings:Dictionary={}
	for iz in 129:
		for ix in 129:
			var p:=origin+Vector2(ix,iz)*80.
			var alt:=w.absolute_elevation(p.x,p.y);var normal:=w.normal_at(p.x,p.y);var c:=cover(p.x,p.y,alt,normal)
			var sector:=posmod(roundi(rad_to_deg(atan2(p.x-SwissTerrain.TRUE_SUMMIT_M.x,-(p.y-SwissTerrain.TRUE_SUMMIT_M.y)))/45.),8)
			var band:=0 if alt<1500. else (1 if alt<2000. else (2 if alt<2400. else 3))
			if not bands.has(band):bands[band]={"n":0,"cover":Vector3.ZERO}
			if not bearings.has(sector):bearings[sector]={"n":0,"cover":Vector3.ZERO}
			bands[band].n+=1;bands[band].cover+=c;bearings[sector].n+=1;bearings[sector].cover+=c
			samples+=1;good+=int(c.is_finite() and minf(c.x,minf(c.y,c.z))>=-.00001 and absf(c.x+c.y+c.z-1.)<.00001)
			out.store_line("%d,%d,%.3f,%.4f,%.5f,%.5f,%.5f,%s,%d,%d"%[p.x,p.y,alt,normal.y,c.x,c.y,c.z,w.surface_kind(p.x,p.y),sector,band])
	out.close()
	check(samples==16641 and good==samples,"all 129x129 sampled points cover entire actual 10.24km square, finite normalized material weights")
	check(bearings.size()==8 and bands.size()==4,"all eight real geographic bearings and four altitude bands sampled")
	for i in 4:
		var b:Dictionary=bands[i];var mean:Vector3=b.cover/float(b.n)
		print("BAND ",i," count=",b.n," snow/rock/grass=",mean)
	check((bands[3].cover as Vector3).x/float(bands[3].n)>.35 and (bands[0].cover as Vector3).z/float(bands[0].n)>.45,"actual highest band remains snow-dominated; low valleys remain vegetation-dominated")
	for i in 8:
		var b:Dictionary=bearings[i];print("BEARING ",i*45," count=",b.n," cover=",b.cover/float(b.n))
	var en:=WorldEnvironment.new();en.environment=Environment.new();en.environment.sky=Sky.new();var sun:=DirectionalLight3D.new();var cam:=CameraAttributesPhysical.new()
	SwissVisualCalibration.apply(en,sun,cam,true,true)
	check(en.camera_attributes==cam and sun.light_intensity_lux>80000. and en.environment.background_intensity>10000.,"native GL with physical units retains actual calibrated camera exposure")
	SwissVisualCalibration.apply(en,sun,cam,true,false)
	check(en.camera_attributes==null and sun.light_intensity_lux==1. and en.environment.fog_light_energy<.6 and sun.light_energy<1.2,"Web/normalized light path bounded and physically independent")
	en.free();sun.free()
	print("SWISS VISUAL COVERAGE QA ",checks," checks, ",failures," failures. CSV ",OS.get_user_data_dir()+"/swiss-visual-coverage.csv");quit(failures)
