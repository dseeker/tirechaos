extends RefCounted
## Existing photographed live-blade meshes only. Bounded temporary bend
## footprints derive from actual positive world-ground solver manifolds.
## No new seats, no foliage colliders, no tire or terrain writes.
const MAX_MARKS:=8
const RECOVERY_SECONDS:=.55
const FLAG="--swiss-last-light-contact-bend"
var turf:Node3D
var material:ShaderMaterial
var marks:Array[Dictionary]=[]
var contacts:=0
var no_contact_ticks:=0
var stamps:=0
var no_contact_stamps:=0
var max_marks:=0
var last_new:=false
var last_positive_impulse:=0.0
var last_role:=""
var half_width:=.20
var half_length:=.24

static func requested()->bool:
	return FLAG in OS.get_cmdline_user_args() and "--swiss-last-light-contact-fx" in OS.get_cmdline_user_args() and "--swiss-last-light-live-blades" in OS.get_cmdline_user_args() and not WebProfile.compatibility()

func configure(source_turf:Node3D)->bool:
	if not requested() or not is_instance_valid(source_turf) or source_turf.blade_source==null:return false
	turf=source_turf
	material=turf.blade_source.source_material
	if material==null or material.shader.resource_path!="res://shaders/swiss_last_light_road_live_blades.gdshader":return false
	reset_run();return true

func reset_run()->void:
	marks.clear();contacts=0;no_contact_ticks=0;stamps=0;no_contact_stamps=0;max_marks=0;last_new=false;last_positive_impulse=0.;last_role=""
	_upload()

func stop()->void:
	marks.clear();last_new=false;_upload()

func step(fx:Dictionary,velocity:Vector3,radius:float,width:float,delta:float)->void:
	var dt:=clampf(delta,.0001,.05)
	for i in range(marks.size()-1,-1,-1):
		marks[i].age=float(marks[i].age)+dt
		if float(marks[i].age)>=RECOVERY_SECONDS:marks.remove_at(i)
	last_new=false;last_positive_impulse=0.
	var contact:bool=bool(fx.get("last_actual_contact",false)) and float(fx.get("last_positive_impulse_ns",0.))>0.
	last_role=str(fx.get("last_role",""))
	var is_verge:bool=contact and last_role in ["GRASS_VERGE","WOODLAND_VERGE"]
	var planar:=Vector2(velocity.x,velocity.z)
	if is_verge and planar.length()>.45:
		var row:Array=fx.get("last_contact_point",[])
		if row.size()==3:
			var p:=Vector2(float(row[0]),float(row[2]))
			var dir:=planar.normalized()
			if p.is_finite() and dir.is_finite():
				contacts+=1;last_positive_impulse=float(fx.last_positive_impulse_ns)
				half_width=clampf(width*.5+.085,.10,.95)
				half_length=clampf(radius*.38+.08,.14,.72)
				var strength:=clampf(.20+.18*sqrt(maxf(0.,float(fx.last_load_ratio)))+.026*float(fx.last_slip_mps),.22,.92)
				if not marks.is_empty() and Vector2(marks.back().point).distance_to(p)<.12:
					marks.back().point=p;marks.back().age=0.;marks.back().strength=maxf(float(marks.back().strength),strength);marks.back().dir=dir
				else:
					if marks.size()>=MAX_MARKS:marks.pop_front()
					marks.append({"point":p,"dir":dir,"age":0.0,"strength":strength});stamps+=1;last_new=true
				max_marks=maxi(max_marks,marks.size())
	else:
		no_contact_ticks+=1
		if last_new:no_contact_stamps+=1
	_upload()

func _upload()->void:
	if material==null:return
	var data:=PackedVector4Array();data.resize(MAX_MARKS)
	var directions:=PackedVector2Array();directions.resize(MAX_MARKS)
	for i in marks.size():
		var m:=marks[i];var p:Vector2=m.point
		var fade:=1.0-smoothstep(.15,RECOVERY_SECONDS,float(m.age))
		data[i]=Vector4(p.x,p.y,float(m.strength)*fade,1.)
		directions[i]=m.dir
	var materials:Array[ShaderMaterial]=[material]
	var profile:=turf.get_parent()
	if is_instance_valid(profile) and "low_source_materials" in profile:materials.append_array(profile.low_source_materials)
	for m in materials:
		m.set_shader_parameter("contact_press_count",marks.size())
		m.set_shader_parameter("contact_press_centers",data)
		m.set_shader_parameter("contact_press_directions",directions)
		m.set_shader_parameter("contact_press_half_size",Vector2(half_length,half_width))

## Review/QA only: inspect actual existing live source root positions under
## the identical GPU footprint. Never scan all plants in gameplay step.
func snapshot(include_actual_seats:bool=false)->Dictionary:
	var affected:=0;var sample_roots:Array=[];var low_affected:=0;var low_root_samples:Array=[]
	if include_actual_seats and is_instance_valid(turf) and not marks.is_empty():
		turf.snapshot() # authoritative actual resident root cache
		for point:Vector3 in turf.positions:
			for m in marks:
				var p:=Vector2(point.x,point.z)-Vector2(m.point);var dir:Vector2=m.dir
				var side:=Vector2(-dir.y,dir.x)
				var uv:=Vector2(p.dot(dir)/half_length,p.dot(side)/half_width)
				if uv.length()<1.0:
					affected+=1
					if sample_roots.size()<64:sample_roots.append(LabTrace.vec(point))
					break
	if include_actual_seats and is_instance_valid(turf) and not marks.is_empty():
		var profile:=turf.get_parent()
		if is_instance_valid(profile) and "low_source_seats" in profile:
			for row in profile.low_source_seats:
				var p0:Array=row.root;var p:=Vector2(float(p0[0]),float(p0[2]))
				for m in marks:
					var v:=p-Vector2(m.point);var dir:Vector2=m.dir
					var side:=Vector2(-dir.y,dir.x);var uv:=Vector2(v.dot(dir)/half_length,v.dot(side)/half_width)
					if uv.length()<1.0:
						low_affected+=1;low_root_samples.append(row.root);break
	var newest:Array=[];var oldest_age:=0.;var recovering:=0
	for m in marks:
		oldest_age=maxf(oldest_age,float(m.age))
		if float(m.age)>.15:recovering+=1
	if not marks.is_empty():
		var p:Vector2=marks.back().point;newest=[p.x,p.y]
	return {"visual_only":true,"physical_colliders":0,"max_marks":MAX_MARKS,"recovery_seconds":RECOVERY_SECONDS,"contacts":contacts,"no_contact_ticks":no_contact_ticks,"stamps":stamps,"no_contact_stamps":no_contact_stamps,"live_marks":marks.size(),"peak_live_marks":max_marks,"last_new_stamp":last_new,"last_positive_impulse_ns":last_positive_impulse,"last_source_role":last_role,"actual_affected_source_seats":affected,"actual_affected_low_source_roots":low_affected,"actual_low_source_root_samples":low_root_samples,"actual_source_root_samples":sample_roots,"last_center_xz":newest,"oldest_mark_age_s":oldest_age,"recovering_marks":recovering,"actual_shader_count":int(material.get_shader_parameter("contact_press_count")) if material!=null else -1}
