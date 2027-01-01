extends SceneTree
# Independent offline replay of measured actual solver positions/velocities.
# No live gameplay changes, no force injection, no terrain parameter edits.
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func grade(p:IrishRegionalTerrain,q:Vector2,v:Vector2)->float:
	var spacing:=float(p.fine_spacing_m)
	var gx:=floorf(q.x/spacing)*spacing;var gz:=floorf(q.y/spacing)*spacing
	var u:float=(q.x-gx)/spacing;var w:float=(q.y-gz)/spacing
	var a:=p.height(gx,gz);var b:=p.height(gx+spacing,gz);var c:=p.height(gx,gz+spacing);var d:=p.height(gx+spacing,gz+spacing)
	var grad:=Vector2((b-a)/spacing,(c-a)/spacing) if u+w<=1. else Vector2((d-c)/spacing,(d-b)/spacing)
	return grad.dot(v.normalized())
func _initialize()->void:
	var path:=arg("--route-json")
	if path.is_empty() or not FileAccess.file_exists(path):quit(2);return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:quit(3);return
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var active:bool=bool(parsed.saddles_active)
	if not p.broad_landforms_active or p.broad_saddles_active!=active or p.near_landforms_active or p.early_district_active:quit(4);return
	if not active and not p.broad_landforms_field.prepare(true):quit(5);return
	var trace:Array=parsed.observations
	var rows:Array=[]
	var max_grade_error:=0.;var supported:=0;var source_changed:=0;var heading_change:=0.;var lateral:=0.;var grade_switches:=0;var last_sign:=0
	var up:=0;var down:=0;var new_up:=0;var new_down:=0;var genuine_added_up:=0;var genuine_added_down:=0
	for r:Dictionary in trace:
		var pos:Array=r.position;var vel:Array=r.velocity
		var q:=Vector2(float(pos[0]),float(pos[2]));var v:=Vector2(float(vel[0]),float(vel[2]))
		var good:bool=bool(r.supported) and r.physical_grade_along_travel!=null and r.physical_ground_y!=null and absf(float(r.physical_ground_y)-float(r.profile_ground_y))<.03 and v.length()>.3
		heading_change=maxf(heading_change,absf(rad_to_deg(v.angle()))) if v.length()>.3 else heading_change
		lateral=maxf(lateral,absf(q.y-float(parsed.start_position[2])))
		p.broad_landforms_active=false;p.broad_saddles_active=false;var h0:=p.collision_height(q.x,q.y);var g0:=grade(p,q,v)
		p.broad_landforms_active=true;var hv1:=p.collision_height(q.x,q.y);var gv1:=grade(p,q,v)
		p.broad_saddles_active=true;var h1:=p.collision_height(q.x,q.y);var g1:=grade(p,q,v)
		p.broad_saddles_active=active
		var measured:float=float(r.physical_grade_along_travel) if good else 0.
		var grade_error:float=absf(measured-(g1 if active else gv1))
		if good:max_grade_error=maxf(max_grade_error,grade_error);supported+=1
		var matched:bool=good and grade_error<.025
		var changed:bool=matched and absf(h1-h0)>.1
		if changed:source_changed+=1
		var sign_now:=1 if matched and measured>.035 else (-1 if matched and measured<-.035 else 0)
		if not matched:last_sign=0
		elif sign_now!=0:
			if last_sign!=0 and sign_now!=last_sign:grade_switches+=1
			last_sign=sign_now
		var rr:Dictionary={"step":r.step,"q":[q.x,q.y],"supported":good,"matched_grade":matched,"measured_grade":measured,"old_grade":g0,"new_grade":g1,"source_height_delta":h1-h0,"source_v1_height":hv1,"source_v1_grade":gv1,"saddle_height_delta":h1-hv1,"source_changed":changed,"speed":v.length()}
		if not rows.is_empty():
			var prev:Dictionary=rows[-1]
			if matched and prev.matched_grade and int(rr.step)-int(prev.step)<=12:
				var dv:float=rr.speed-prev.speed
				if rr.measured_grade>.035 and prev.measured_grade>.035 and dv<-.035:
					up+=1
					if active and changed and prev.source_changed and g1-g0>.035 and float(prev.new_grade)-float(prev.old_grade)>.035:
						new_up+=1
						if g0<=.015:genuine_added_up+=1
				if rr.measured_grade<-.035 and prev.measured_grade<-.035 and dv>.035:
					down+=1
					if active and changed and prev.source_changed and g1-g0<-.035 and float(prev.new_grade)-float(prev.old_grade)<-.035:
						new_down+=1
						if g0>=-.015:genuine_added_down+=1
		rows.append(rr)
	var result={"source_sha":parsed.source_sha,"arm":parsed.arm,"site":parsed.site,"site_name":parsed.site_name,"route_checks":parsed.checks,"route_failures":parsed.failures,"actual_path_m":parsed.path_m,"actual_duration_s":parsed.duration_s,"actual_max_excursion":parsed.max_excursion_m,"supported":supported,"maximum_grade_error":max_grade_error,"source_changed_supported":source_changed,"heading_change_deg":heading_change,"lateral_excursion_m":lateral,"grade_switches":grade_switches,"actual_uphill_decel":up,"actual_downhill_accel":down,"stronger_source_uphill_decel":new_up,"stronger_source_downhill_accel":new_down,"source_creates_uphill_decel":genuine_added_up,"source_creates_downhill_accel":genuine_added_down,"observations":rows}
	print("IRISH_BROAD_ACTUAL_ROUTE_REPLAY ",JSON.stringify(result));quit(0)

