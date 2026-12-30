class_name DryTreadImpression
extends Node3D
## Optional dry dirt impression presentation only. Read actual same-terrain
## solver manifold/phase; no terrain displacement, collider, force or score.
const BATCH:=48
const LIMIT:=1536
const CROSS:=7
const SHADER=preload("res://shaders/dry_tread_impression.gdshader")
const COLOR_MAP=preload("res://assets/terrain/grass_path_2_albedo.jpg")
const NORMAL_MAP=preload("res://assets/terrain/grass_path_2_normal.jpg")
const ROUGH_MAP=preload("res://assets/terrain/grass_path_2_roughness.jpg")
var material:ShaderMaterial
var visuals:=false
var marks:Array[MeshInstance3D]=[]
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var tangents:=PackedFloat32Array()
var uv:=PackedVector2Array()
var uv2:=PackedVector2Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var anchor:Dictionary={}
var previous:Dictionary={}
var distance_m:=0.
var total_stamps:=0
var run_stamps:=0
var source_ticks:=0
var high_ticks:=0
var unsupported_ticks:=0
var episode_count:=0
var peak_support_ratio:=0.
var peak_pressure:=0.
var min_width_m:=INF
var max_width_m:=0.
var last_stamp:Dictionary={}
var last_sample:Dictionary={}

static func active()->bool:
	return ExperimentalFeatures.runtime_requested(&"dry_tread_impression")

static func eligible_world(world:MountainWorld)->bool:
	return world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain

static func eligible_tire(spec:Dictionary)->bool:
	return CareerTireArt.LOOK_IDS.has(str(spec.get("id",""))) and float(spec.get("width",0.))>0. and float(spec.get("radius",0.))>0.

func configure(render_visuals:bool)->void:
	visuals=render_visuals
	if not visuals:return
	material=ShaderMaterial.new()
	material.shader=SHADER
	material.set_shader_parameter("tread_atlas",load(CareerTireArt.TREAD_PATH))
	material.set_shader_parameter("soil_color",COLOR_MAP)
	material.set_shader_parameter("soil_normal",NORMAL_MAP)
	material.set_shader_parameter("soil_roughness",ROUGH_MAP)

func reset_run()->void:
	anchor={};previous={};last_stamp={};last_sample={}
	run_stamps=0;source_ticks=0;high_ticks=0;unsupported_ticks=0;episode_count=0;peak_support_ratio=0.;peak_pressure=0.;min_width_m=INF;max_width_m=0.

static func pressure_fraction(load_ratio:float)->float:
	# Bounded material appearance curve, not measured soil pressure in Pa.
	# Normal rolling retains a fine mark; harder landings saturate at the
	# actual tread width rather than growing oversized dark rectangles.
	return clampf(.12+.88*(1.-exp(-maxf(0.,load_ratio-.5)*.32)),.12,1.)

func observe_source(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary)->Dictionary:
	if not eligible_world(world) or not eligible_tire(spec) or world.outside_map(tire.global_position):return {}
	var center:=tire.global_position
	var weighted:=Vector3.ZERO
	var sum_j:=0.;var dt:=0.;var count:=0
	var strongest:Dictionary={}
	for m:Dictionary in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=world.surface or not m.point.is_finite() or not m.velocity.is_finite():continue
		var point:Vector3=m.point
		var j:=float(m.impulse);var actual_dt:=float(m.get("dt",0.))
		if j<=0. or actual_dt<=0. or not is_finite(j) or not is_finite(actual_dt) or world.surface_kind(point.x,point.z)!="DIRT" or world.in_lake(point.x,point.z):continue
		var normal:=world.normal_at(point.x,point.z)
		if not normal.is_finite() or normal.length_squared()<.9 or (point-center).dot(normal)>=0.:continue
		if dt>0. and not is_equal_approx(dt,actual_dt):return {}
		dt=actual_dt;sum_j+=j;weighted+=point*j;count+=1
		if strongest.is_empty() or j>float(strongest.impulse):strongest=m
	if count==0 or sum_j<=0. or dt<=0.:return {}
	var contact:=weighted/sum_j
	var local:=tire.to_local(contact)
	var radius:=float(spec.radius);var width:=float(spec.width)
	var radial:=Vector2(local.x,local.y).length()
	# Reject sidewall or invalid solver positions; allow the existing
	# cylindrical proxy contact envelope, without claiming physical crown.
	if not local.is_finite() or radial<radius*.70 or radial>radius*1.50 or absf(local.z)>width*.65:return {}
	var n:=world.normal_at(contact.x,contact.z)
	var velocity:Vector3=strongest.velocity
	var speed:=velocity.slide(n).length()
	if speed<.6:return {}
	var axis:=tire.global_basis.z.normalized()
	var middle:=contact-axis*local.z
	if world.surface_kind(middle.x,middle.z)!="DIRT" or world.in_lake(middle.x,middle.z):return {}
	middle.y=world.surface_fx_height(middle.x,middle.z)
	var ratio:=sum_j/maxf(.0001,tire.mass*9.82*dt)
	var pressure:=pressure_fraction(ratio)
	var phase:=fposmod(atan2(local.y,local.x)/TAU,1.)
	return {"generation":tire.fitting_contact_tick,"terrain_id":str(world.surface.get_instance_id()),"tire_id":str(tire.get_instance_id()),"look_index":CareerTireArt.LOOK_IDS.find(str(spec.id)),"source_tire_id":str(spec.id),"source_contact":contact,"local_contact":local,"point":middle,"axis":axis,"speed":speed,"actual_dt":dt,"actual_impulse_ns":sum_j,"actual_contact_count":count,"actual_load_ratio":ratio,"pressure":pressure,"actual_tire_width_m":width,"visual_width_m":width*(.66+.34*pressure),"alpha":.16+.55*pressure,"phase_wrapped":phase,"phase":phase}

func observe(world:MountainWorld,tire:RigidBody3D,spec:Dictionary)->void:
	var deformable:=tire as TireDeformableBody
	if not is_instance_valid(deformable):
		end_episode();return
	var sample:=observe_source(world,deformable,spec)
	if sample.is_empty():
		unsupported_ticks+=1;end_episode();return
	if not previous.is_empty() and int(sample.generation)==int(previous.generation):return
	source_ticks+=1
	high_ticks+=int(float(sample.actual_load_ratio)>=1.8)
	peak_support_ratio=maxf(peak_support_ratio,float(sample.actual_load_ratio))
	peak_pressure=maxf(peak_pressure,float(sample.pressure))
	if previous.is_empty() or int(sample.generation)!=int(previous.generation)+1 or sample.terrain_id!=previous.terrain_id or sample.tire_id!=previous.tire_id or sample.look_index!=previous.look_index:
		episode_count+=1
		anchor=sample.duplicate();previous=sample;last_sample=sample.duplicate();return
	# A real continuous per-contact angular phase, not distance-based
	# sinusoid. Crossing phase1 preserves actual rotating tread direction.
	sample.phase=float(previous.phase)+wrapf(float(sample.phase_wrapped)-float(previous.phase_wrapped),-.5,.5)
	previous=sample;last_sample=sample.duplicate()
	var a:Vector3=anchor.point;var b:Vector3=sample.point
	var span:=Vector2(a.x-b.x,a.z-b.z).length()
	var width:=float(sample.actual_tire_width_m)
	var min_span:=clampf(width*.25,.010,.12)
	var max_span:=clampf(float(sample.speed)*float(sample.actual_dt)*4.+width*.5,.17,2.)
	if span>max_span:
		# Never connect a remote contact or interrupted source episode.
		anchor=sample.duplicate();episode_count+=1;return
	if span<min_span:return
	_stamp(world,anchor,sample,span)
	anchor=sample.duplicate()

func end_episode()->void:
	anchor={};previous={}

func _stamp(world:MountainWorld,a:Dictionary,b:Dictionary,span:float)->void:
	total_stamps+=1;run_stamps+=1
	min_width_m=minf(min_width_m,minf(float(a.visual_width_m),float(b.visual_width_m)))
	max_width_m=maxf(max_width_m,maxf(float(a.visual_width_m),float(b.visual_width_m)))
	last_stamp={"begin":a.duplicate(),"end":b.duplicate(),"span_m":span}
	if not visuals:return
	var start:=verts.size()
	for row in 2:
		var s:Dictionary=a if row==0 else b
		var center:Vector3=s.point
		var axle:Vector3=s.axis
		var horizontal:=Vector3(axle.x,0.,axle.z).normalized()
		if horizontal.length_squared()<.1:
			var dir:Vector3=Vector3(b.point)-Vector3(a.point)
			horizontal=Vector3(-dir.z,0.,dir.x).normalized()
		for j in CROSS:
			var u:=float(j)/float(CROSS-1)
			var q:Vector3=center+horizontal*(u-.5)*float(s.visual_width_m)
			var n:=world.normal_at(q.x,q.z)
			q.y=world.surface_fx_height(q.x,q.z)+clampf(float(s.actual_tire_width_m)*.025,.003,.012)
			var tangent:=horizontal.slide(n).normalized()
			if tangent.length_squared()<.1:tangent=Vector3.RIGHT.slide(n).normalized()
			verts.append(q);normals.append(n)
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
			uv.append(Vector2(u,float(s.phase)))
			uv2.append(Vector2(distance_m+span*float(row),float(s.actual_tire_width_m)))
			colors.append(Color(float(s.look_index)/14.,float(s.pressure),float(s.visual_width_m)/float(s.actual_tire_width_m),float(s.alpha)))
	for j in CROSS-1:
		indices.append_array(PackedInt32Array([start+j,start+j+CROSS,start+j+1,start+j+1,start+j+CROSS,start+j+CROSS+1]))
	distance_m+=span
	if total_stamps%BATCH==1 or marks.is_empty():
		var node:=MeshInstance3D.new()
		node.name="DryTreadImpressionBatch"
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override=material
		add_child(node);marks.append(node)
		if marks.size()>LIMIT/BATCH:marks.pop_front().queue_free()
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);marks.back().mesh=mesh
	if total_stamps%BATCH==0:
		verts.clear();normals.clear();tangents.clear();uv.clear();uv2.clear();colors.clear();indices.clear()

func snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"terrain_displaced":false,"actual_source_ticks":source_ticks,"actual_high_ticks":high_ticks,"actual_unsupported_ticks":unsupported_ticks,"actual_episodes":episode_count,"actual_run_stamps":run_stamps,"actual_total_stamps":total_stamps,"actual_peak_load_ratio":peak_support_ratio,"actual_peak_pressure_fraction":peak_pressure,"actual_min_width_m":min_width_m if run_stamps>0 else 0.,"actual_max_width_m":max_width_m,"actual_last_source":last_sample.duplicate(true),"actual_last_stamp":last_stamp.duplicate(true),"native_visual_resources":visuals,"native_batch_count":marks.size(),"native_stamp_cap":LIMIT,"actual_tread_path":CareerTireArt.TREAD_PATH,"actual_terrain_color_path":COLOR_MAP.resource_path,"actual_normal_path":NORMAL_MAP.resource_path,"actual_roughness_path":ROUGH_MAP.resource_path}
