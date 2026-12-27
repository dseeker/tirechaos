extends Node3D
## Bounded optional native source-surface contact marks, not terrain
## deformation. Exactly the selected tire's published tread width; actual
## consecutive positive Jolt contact points only, never connect airborne gaps.
const FLAG="--swiss-last-light-contact-tracks"
const BATCH:=32
const MAX_BATCHES:=8
const CROSS:=5
var world:SwissTerrain
var contact_fx:Node3D
var material:ShaderMaterial
var rendered:=false
var batches:Array[MeshInstance3D]=[]
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var uvs:=PackedVector2Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var in_batch:=0
var previous:=Vector3.INF
var previous_role:=""
var stroke_start:=Vector3.INF
var positive_contact_ticks:=0
var no_contact_ticks:=0
var stamps:=0
var continuous_stamps:=0
var single_stamps:=0
var bridged_airborne_gaps:=0
var skipped_role_edges:=0
var last_new:=false
var peak_strength:=0.0
var min_width:=INF
var max_width:=0.0
var max_seat_error:=0.0
var last_impulse:=0.0

static func requested()->bool:
	return FLAG in OS.get_cmdline_user_args() and "--swiss-last-light-contact-fx" in OS.get_cmdline_user_args() and not WebProfile.compatibility()

func configure(terrain:SwissTerrain,fx:Node3D,visual:bool)->bool:
	world=terrain;contact_fx=fx
	if not requested() or not is_instance_valid(contact_fx) or not contact_fx.source_ready:return false
	rendered=visual and DisplayServer.get_name()!="headless"
	if rendered:
		var source:=world.visual_material as ShaderMaterial
		if source==null:return false
		material=ShaderMaterial.new();material.shader=preload("res://shaders/swiss_source_contact_track.gdshader")
		for role in ["gravel","forest","grass"]:
			for channel in ["color","roughness"]:
				var tex:=source.get_shader_parameter("full_"+role+"_"+channel) as Texture2D
				if tex==null:return false
				material.set_shader_parameter("source_"+role+"_"+channel,tex)
	reset_run();return true

func reset_run()->void:
	for batch in batches:
		if is_instance_valid(batch):batch.queue_free()
	batches.clear();verts.clear();normals.clear();uvs.clear();colors.clear();indices.clear();in_batch=0
	previous=Vector3.INF;stroke_start=Vector3.INF;previous_role=""
	positive_contact_ticks=0;no_contact_ticks=0;stamps=0;continuous_stamps=0;single_stamps=0;bridged_airborne_gaps=0;skipped_role_edges=0
	last_new=false;peak_strength=0.;min_width=INF;max_width=0.;max_seat_error=0.;last_impulse=0.

func stop_contact()->void:
	previous=Vector3.INF;stroke_start=Vector3.INF;previous_role="";last_new=false

func step(fx:Dictionary,velocity:Vector3,radius:float,width:float,delta:float)->void:
	last_new=false;last_impulse=0.
	if not bool(fx.get("last_actual_contact",false)) or float(fx.get("last_positive_impulse_ns",0.))<=0.:
		no_contact_ticks+=1;stop_contact();return
	var row:Array=fx.get("last_contact_point",[])
	var role:String=str(fx.get("last_role",""))
	if row.size()!=3 or not role in ["GRAVEL","GRASS_VERGE","WOODLAND_VERGE"]:stop_contact();return
	var p:=Vector3(float(row[0]),float(row[1]),float(row[2]))
	var planar:=Vector3(velocity.x,0.,velocity.z)
	if not p.is_finite() or not planar.is_finite() or planar.length()<.55:stop_contact();return
	positive_contact_ticks+=1;last_impulse=float(fx.last_positive_impulse_ns)
	var heading:=planar.normalized()
	var strength:=clampf(.065+.055*sqrt(maxf(0.,float(fx.last_load_ratio)))+.019*float(fx.last_slip_mps),.065,.28)
	var max_step:=clampf(planar.length()*delta*3.0+width*.55,.08,.42)
	var contiguous:=previous.is_finite() and previous_role==role and Vector2(p.x-previous.x,p.z-previous.z).length()<=max_step
	if not contiguous:
		# Discrete real contact patch approximation, not a path segment
		# through an earlier airborne position. Authored patch length only.
		var half_len:=clampf(radius*(.045+.018*sqrt(maxf(0.,float(fx.last_load_ratio)))),.012,.12)
		_stamp(p-heading*half_len,p+heading*half_len,width,strength,role,true)
		stroke_start=p
	elif stroke_start.is_finite() and Vector2(p.x-stroke_start.x,p.z-stroke_start.z).length()>=.045:
		var stroke:=Vector3(p.x-stroke_start.x,0,p.z-stroke_start.z)
		if stroke.length()<=max_step*.95 and stroke.normalized().dot(heading)>.25:
			_stamp(stroke_start,p,width,strength,role,false)
		else:
			var half_len:=clampf(radius*.05,.012,.09)
			_stamp(p-heading*half_len,p+heading*half_len,width,strength,role,true)
		stroke_start=p
	previous=p;previous_role=role

func _stamp(a:Vector3,b:Vector3,width:float,strength:float,role:String,single:bool)->void:
	var direction:=Vector3(b.x-a.x,0.,b.z-a.z).normalized()
	if direction.length_squared()<.1:return
	var side:=Vector3(-direction.z,0.,direction.x)
	var positions:=PackedVector3Array();var ns:=PackedVector3Array()
	# Exact original source terrain height and mapped role at every
	# cross-section. Reject a mixed-role stamp rather than paint across it.
	for j in 3:
		var center:=a.lerp(b,float(j)/2.)
		for i in CROSS:
			var q:=center+side*(float(i)/float(CROSS-1)-.5)*width
			var h:=world.surface_fx_height(q.x,q.z)
			if not is_finite(h):return
			q.y=h
			if contact_fx.visual_role(q)!=role:
				skipped_role_edges+=1;return
			var n:=world.normal_at(q.x,q.z)
			if not n.is_finite():return
			positions.append(q+Vector3.UP*.010)
			ns.append(n)
			max_seat_error=maxf(max_seat_error,absf((q.y+.010)-world.surface_fx_height(q.x,q.z)))
	stamps+=1;last_new=true
	if single:single_stamps+=1
	else:continuous_stamps+=1
	min_width=minf(min_width,width);max_width=maxf(max_width,width);peak_strength=maxf(peak_strength,strength)
	if not rendered:return
	if in_batch==0:
		var node:=MeshInstance3D.new();node.name="ActualSourceTreadBatch";node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.material_override=material
		add_child(node);batches.append(node)
		if batches.size()>MAX_BATCHES:batches.pop_front().queue_free()
	var start:=verts.size()
	var gravel_flag:=1.0 if role=="GRAVEL" else 0.0
	var grass_flag:=1.0 if role=="GRASS_VERGE" else 0.0
	for j in 3:
		for i in CROSS:
			var k:=j*CROSS+i
			verts.append(positions[k]);normals.append(ns[k]);uvs.append(Vector2(float(i)/float(CROSS-1),float(j)/2.))
			colors.append(Color(gravel_flag,grass_flag,strength,1.0 if single else 0.0))
	for j in 2:
		for i in CROSS-1:
			var k:=start+j*CROSS+i
			indices.append_array(PackedInt32Array([k,k+CROSS,k+1,k+1,k+CROSS,k+CROSS+1]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);batches.back().mesh=mesh
	in_batch+=1
	if in_batch>=BATCH:in_batch=0;verts.clear();normals.clear();uvs.clear();colors.clear();indices.clear()

func snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"positive_source_contact_ticks":positive_contact_ticks,"no_contact_ticks":no_contact_ticks,"stamps":stamps,"continuous_stamps":continuous_stamps,"single_contact_stamps":single_stamps,"bridged_airborne_gaps":bridged_airborne_gaps,"skipped_role_edges":skipped_role_edges,"last_new":last_new,"last_positive_impulse_ns":last_impulse,"tread_width_min_m":min_width if is_finite(min_width) else 0.,"tread_width_max_m":max_width,"peak_strength":peak_strength,"max_visual_seat_offset_m":max_seat_error,"rendered":rendered,"actual_track_shader":material.shader.resource_path if material!=null else "","source_gravel_binding":str((material.get_shader_parameter("source_gravel_color") as Texture2D).resource_path) if material!=null else "","source_forest_binding":str((material.get_shader_parameter("source_forest_color") as Texture2D).resource_path) if material!=null else "","source_grass_binding":str((material.get_shader_parameter("source_grass_color") as Texture2D).resource_path) if material!=null else "","batches":batches.size(),"max_visual_batches":MAX_BATCHES,"max_visual_stamps":BATCH*MAX_BATCHES}
