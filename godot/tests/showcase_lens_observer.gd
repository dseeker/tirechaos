extends RefCounted
## QA-only readback. Never writes shader parameters, camera attrs, light or
## exposure. Active uniform/physical optics are not proof of visible raster
## strength: editorial review still checks the decoded image.
const SHADER:="res://shaders/lens_fringe.gdshader"
const EFFECTS:PackedStringArray=["sun_flare","distortion","chromatic_aberration","depth_of_field","film_noise","lens_dirt"]
static func item(implemented:bool,active:bool,source:String,value:Variant)->Dictionary:
	return {"implemented":implemented,"active":active,"source":source,"value":value}
static func read(cam:Camera3D,fx:CinematicLensFX,optic:Dictionary)->Dictionary:
	# Released headless scenes intentionally disable the optical overlay. A
	# dummy renderer can return null for all ShaderMaterial uniform reads;
	# do not attempt native optics casts or claim actual lens implementation.
	if DisplayServer.get_name()=="headless":
		var unavailable:Dictionary={"shader_resource":"","actual_overlay_visible":false,"actual_reduced_backend":true,"camera_optics_snapshot":optic,"actual_fx_snapshot":{}}
		for key in EFFECTS:unavailable[key]=item(false,false,"Headless route proof only; released native optical overlay unavailable",null)
		return unavailable
	var shader_path:=""
	var shader_bound:=false
	var visible:=false
	var reduced:=true
	var sun_uv:=Vector2(-2.,-2.)
	var flare:=0.;var distortion:=0.;var fringe:=0.;var grade:=0.;var dirt:=0.
	var sun_clear:=0.;var sun_probes:=0;var actual_lux:=0.
	var snapshot:Dictionary={}
	var uniform_valid:Dictionary={"sun_strength":false,"distortion":false,"strength":false,"film_grade_strength":false,"dirt_strength":false,"reduced_backend":false,"sun_uv":false}
	if is_instance_valid(fx) and is_instance_valid(fx.rect) and is_instance_valid(fx.material) and is_instance_valid(fx.material.shader):
		shader_path=fx.material.shader.resource_path
		shader_bound=shader_path==SHADER and fx.rect.material==fx.material
		visible=fx.visible and fx.rect.is_visible_in_tree() and fx.allowed
		snapshot=fx.snapshot()
		if shader_bound:
			var params:Dictionary={}
			for key in uniform_valid:params[key]=fx.material.get_shader_parameter(key)
			for key in ["sun_strength","distortion","strength","film_grade_strength","dirt_strength"]:
				uniform_valid[key]=params[key] is float or params[key] is int
			uniform_valid["reduced_backend"]=params.reduced_backend is bool
			uniform_valid["sun_uv"]=params.sun_uv is Vector2
			# Native READY or a disabled overlay may not have initialized all
			# actual uniforms. Do not coerce null or infer claimed activation.
			if uniform_valid.sun_strength:flare=float(params.sun_strength)
			if uniform_valid.distortion:distortion=float(params.distortion)
			if uniform_valid.strength:fringe=float(params.strength)
			if uniform_valid.film_grade_strength:grade=float(params.film_grade_strength)
			if uniform_valid.dirt_strength:dirt=float(params.dirt_strength)
			if uniform_valid.reduced_backend:reduced=bool(params.reduced_backend)
			if uniform_valid.sun_uv:sun_uv=params.sun_uv
			sun_clear=fx.sun_clear_fraction;sun_probes=fx.sun_probe_count
			if is_instance_valid(fx.sun_light):actual_lux=fx.sun_light.light_intensity_lux
	var actual_sun_sensor:=sun_uv.x>=0. and sun_uv.x<=1. and sun_uv.y>=0. and sun_uv.y<=1.
	var solar_active:bool=shader_bound and visible and uniform_valid.sun_strength and uniform_valid.sun_uv and flare>.0002 and actual_sun_sensor and sun_clear>0. and sun_probes>0
	var phys:=cam.attributes as CameraAttributesPhysical
	var binding:="Camera3D.attributes"
	if not is_instance_valid(phys) and is_instance_valid(cam.get_world_3d()):
		phys=cam.get_world_3d().camera_attributes as CameraAttributesPhysical;binding="actual World3D.camera_attributes fallback"
	var physical_native:=is_instance_valid(phys) and RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless"
	var focal:=phys.frustum_focal_length if is_instance_valid(phys) else 0.
	var aperture:=phys.exposure_aperture if is_instance_valid(phys) else 0.
	var focus:=phys.frustum_focus_distance if is_instance_valid(phys) else 0.
	# Deep-focus optics remain physically bound, but not a claimed selective
	# background/foreground blur. Read actual physical lens, not desired target.
	var selective:=physical_native and not bool(optic.get("deep",true)) and focal>=45. and aperture<=4.2 and focus>.01
	var result:Dictionary={
		"shader_resource":shader_path,"actual_overlay_visible":visible,"actual_reduced_backend":reduced,"camera_optics_snapshot":optic,"actual_fx_snapshot":snapshot,"actual_uniform_initialized":uniform_valid,
		"sun_flare":item(shader_bound,solar_active,"CinematicLensFX.material sun_strength/sun_uv and actual geometric sun probes",{"uniform":flare,"uv":[sun_uv.x,sun_uv.y],"clear_fraction":sun_clear,"actual_probe_count":sun_probes,"sun_lux":actual_lux}),
		"distortion":item(shader_bound,shader_bound and visible and uniform_valid.distortion and absf(distortion)>.00008,"lens_fringe.gdshader actual distortion uniform",distortion),
		"chromatic_aberration":item(shader_bound,shader_bound and visible and uniform_valid.strength and absf(fringe)>.00008,"lens_fringe.gdshader actual strength uniform",fringe),
		"depth_of_field":item(physical_native,selective,binding+" actual CameraAttributesPhysical frustum focal/focus and exposure aperture; current lens deep state",{"focal_mm":focal,"aperture_f":aperture,"focus_distance_m":focus,"deep":bool(optic.get("deep",true)),"estimated_near_m":optic.get("estimated_dof_near_m",-1.),"estimated_far_m":optic.get("estimated_dof_far_m",-1.)}),
		"film_noise":item(shader_bound and not reduced,shader_bound and visible and uniform_valid.film_grade_strength and uniform_valid.reduced_backend and not reduced and grade>.0001,"lens_fringe.gdshader actual film_grade_strength; native shader stable sensor-grain branch",{"grade_uniform":grade,"nominal_max_amplitude":grade*.007,"temporal":false}),
		"lens_dirt":item(shader_bound and not reduced,solar_active and uniform_valid.dirt_strength and uniform_valid.reduced_backend and not reduced and dirt>.00001,"lens_fringe.gdshader actual dirt_strength gated by native actual solar visibility",{"uniform":dirt,"solar_uniform":flare})
	}
	return result
static func aggregate(frames:Array[Dictionary])->Dictionary:
	var result:Dictionary={}
	for k in EFFECTS:
		var count:=0;var implemented:=false;var witness:Dictionary={};var first:=-1;var sample_indices:Array[int]=[]
		for row in frames:
			var observed:Dictionary=row.get("lens_effects",{}).get(k,{})
			if observed.is_empty():continue
			if witness.is_empty():witness=observed.duplicate(true)
			implemented=implemented or bool(observed.get("implemented",false))
			if bool(observed.get("active",false)):
				count+=1;sample_indices.append(int(row.index))
				if first<0:first=int(row.index);witness=observed.duplicate(true)
		result[k]={"implemented":implemented,"active":count>0,"source":witness.get("source","actual runtime effect unavailable"),"value":witness.get("value",null),"active_frames":count,"first_active_frame":first,"actual_active_frame_indices":sample_indices,"raster_visibility_review_required":true}
	return result

