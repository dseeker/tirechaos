class_name HighlandSurveyExterior
extends Node3D
## Visual ring outside the original measured rectangle. No new collider,
## no original apron resampling, no arbitrary height adaptation/bias.
const Field=preload("res://scripts/highland_survey_exterior_field.gd")
const Halo=preload("res://scripts/highland_survey_halo_field.gd")
var field:=Field.new()
var halo:HighlandSurveyHaloField
var halo_valid_vertices:=0
var halo_fallback_vertices:=0
var profile:RegionalTerrainScale
var material:ShaderMaterial
var triangles:=0
var seam_triangles:=0
var source_bounds:=Rect2()
var exact_edge_vertices:=0
var exterior_nodes:=0
var observed_forest:HighlandObservedForest
static func active(p:Variant)->bool:
	return not OS.has_feature("web") and p!=null and p.has_method("highland_survey_snapshot") and "--highland-survey-exterior" in OS.get_cmdline_user_args()
func setup(p:RegionalTerrainScale,art:Variant,use_halo:=false)->bool:
	profile=p
	if not field.initialize(str(p.get("field").manifest.original_float32_le_sha256)):return false
	source_bounds=p.call("surveyed_apron_bounds")
	if use_halo:
		var actual_halo:=Halo.new()
		if actual_halo.initialize(str(p.get("field").manifest.original_float32_le_sha256)):halo=actual_halo
		else:push_warning("Retain verified OS50-only exterior: "+actual_halo.status)
	if art==null:
		art=HighlandSurveyArt.new()
		if not art.configure(p):return false
	material=art.regional_scan.material(true) if art.regional_scan!=null else art.material(true)
	if material==null:return false
	if art.regional_scan==null:material.shader=preload("res://shaders/highland_observed_exterior.gdshader") if art.observed else preload("res://shaders/highland_survey_exterior.gdshader")
	if art.observed:
		material.set_shader_parameter("exterior_habitat_weights",art.observed_textures["exterior_habitat_weights"])
		material.set_shader_parameter("exterior_validity",art.observed_textures["exterior_validity"])
		material.set_shader_parameter("exterior_min",Vector2(200000.-art.bng_launch.x-12.,art.bng_launch.y-770000.))
	material.set_shader_parameter("exterior_source_bound_art",art.observed or "--highland-survey-exterior-edge-art" in OS.get_cmdline_user_args())
	for k in art.textures:material.set_shader_parameter(k,art.textures[k])
	material.set_shader_parameter("source_min",art.lower);material.set_shader_parameter("source_span",art.span);material.set_shader_parameter("source_size",Vector2(art.size))
	if art.source_ecotones!=null:art.source_ecotones.apply(material,true)
	# Keep all original scan bindings after shader replacement.
	if art.regional_scan==null:
		var src:ShaderMaterial=art.material(true)
		for k in ["grass","heath","sparse","wet","mossy","dark_rock","scree"]:material.set_shader_parameter(k+"_color",src.get_shader_parameter(k+"_color"))
	var coarse_join:=source_bounds
	if halo!=null:coarse_join=Rect2(halo.point(0,0),halo.point(3980,3980)-halo.point(0,0))
	var lo:=Vector2i(((coarse_join.position-field.origin)/50.).floor())-Vector2i.ONE
	var hi:=Vector2i(((coarse_join.end-field.origin)/50.).ceil())+Vector2i.ONE
	var inner:=Rect2i(lo,hi-lo)
	var high_lo:=Vector2i(((Vector2(-4800,-4800)-field.origin)/100.).floor())*2
	var high_hi:=Vector2i(((Vector2(4800,4800)-field.origin)/100.).ceil())*2
	var high:=Rect2i(high_lo,high_hi-high_lo)
	var wide_lo:=high.position-Vector2i(2,2);var wide_hi:=high.end+Vector2i(2,2)
	var wide:=Rect2i(wide_lo,wide_hi-wide_lo)
	var end:=Rect2i(Vector2i.ZERO,Vector2i(599,599))
	if halo!=null:
		var halo_inner:=Rect2i(490,490,3000,3000)
		var halo_outer:=Rect2i(0,0,3980,3980)
		_seam(_source_edges(),_halo_edges(halo_inner),"OriginalSourceJoin")
		_ring(halo_inner,halo_outer,10,"OriginalMeasuredHalo",true)
		_seam(_halo_edges(halo_outer),_os_edges(inner,1),"MeasuredHaloTo50Join")
	else:_seam(_source_edges(),_os_edges(inner,1),"OriginalSourceJoin")
	_ring(inner,high,1,"OS50Near")
	_seam(_os_edges(high,1),_os_edges(wide,2),"Measured50To100Join")
	_ring(wide,end,2,"OS50Far")
	if HighlandObservedForest.allowed(p,art):
		var forest:=HighlandObservedForest.new()
		forest.name="HistoricalObservedExteriorCanopy"
		if forest.setup(p,art):
			observed_forest=forest
			add_child(forest)
		else:
			push_warning("Observed exterior forest not activated: "+forest.status)
			forest.free()
	print("HIGHLAND SURVEY EXTERIOR ",JSON.stringify(snapshot()))
	return exterior_nodes==(24 if halo!=null else 16)
func _axis(lo:int,hi:int,stride:int)->PackedInt32Array:
	var out:=PackedInt32Array()
	for i in range(lo,hi,stride):out.append(i)
	out.append(hi);return out
# Same packed Float32 axes as RegionalTerrainStream's original source apron.
func _source_edges()->Array:
	var ax:PackedFloat32Array=ScenicTerrainApron.axis(profile.minimum.x,profile.maximum.x,float(profile.coarse_spacing_m),float(profile.call("surveyed_apron_spacing")),source_bounds.position.x,source_bounds.end.x).full
	var az:PackedFloat32Array=ScenicTerrainApron.axis(profile.minimum.y,profile.maximum.y,float(profile.coarse_spacing_m),float(profile.call("surveyed_apron_spacing")),source_bounds.position.y,source_bounds.end.y).full
	var lines:=[[],[],[],[]]
	for x in ax:
		lines[0].append(Vector2(x,az[0]));lines[2].append(Vector2(x,az[-1]))
	for z in az:
		lines[1].append(Vector2(ax[-1],z));lines[3].append(Vector2(ax[0],z))
	exact_edge_vertices=0
	for line in lines:exact_edge_vertices+=line.size()
	return lines
func _os_edges(rect:Rect2i,stride:int)->Array:
	var xs:=_axis(rect.position.x,rect.end.x,stride);var zs:=_axis(rect.position.y,rect.end.y,stride)
	var lines:=[[],[],[],[]]
	for x in xs:
		lines[0].append(field.point(x,zs[0]));lines[2].append(field.point(x,zs[-1]))
	for z in zs:
		lines[1].append(field.point(xs[-1],z));lines[3].append(field.point(xs[0],z))
	return lines
func _halo_edges(rect:Rect2i)->Array:
	var xs:=_axis(rect.position.x,rect.end.x,10);var zs:=_axis(rect.position.y,rect.end.y,10)
	var lines:=[[],[],[],[]]
	for x in xs:
		lines[0].append(halo.point(x,zs[0]));lines[2].append(halo.point(x,zs[-1]))
	for z in zs:
		lines[1].append(halo.point(xs[-1],z));lines[3].append(halo.point(xs[0],z))
	return lines
func _halo_grid_point(p:Vector2)->bool:
	if halo==null:return false
	var f:Vector2=(p-halo.origin)/halo.spacing
	return f.x>=-.003 and f.y>=-.003 and f.x<=3980.003 and f.y<=3980.003
func _original_halo_height(p:Vector2)->float:
	var f:Vector2=(p-halo.origin)/halo.spacing
	var q:=Vector2i(roundi(f.x),roundi(f.y))
	if q.x>=500 and q.x<=3480 and q.y>=500 and q.y<=3480:
		return profile.height(p.x,p.y)+field.datum
	var h:=halo.post(q.x,q.y)
	return h if is_finite(h) else field.absolute_height(p)
func _vertex(p:Vector2,exact:bool)->Vector3:
	var h:=profile.height(p.x,p.y) if exact else field.absolute_height(p)-field.datum
	if not exact and _halo_grid_point(p):
		var actual:=halo.exact_value(p)
		if is_finite(actual):h=actual-field.datum
	return Vector3(p.x,h,p.y)
func _add(st:SurfaceTool,p:Vector2,exact:bool)->void:
	var v:=_vertex(p,exact)
	var n:=profile.normal_at(p.x,p.y) if exact else field.normal(p)
	if not exact and _halo_grid_point(p):
		var actual:=halo.exact_value(p)
		if is_finite(actual):
			halo_valid_vertices+=1
			var step:=halo.spacing*10.
			n=Vector3(_original_halo_height(p-Vector2(step,0))-_original_halo_height(p+Vector2(step,0)),2.*step,_original_halo_height(p-Vector2(0,step))-_original_halo_height(p+Vector2(0,step))).normalized()
		else:halo_fallback_vertices+=1
	st.set_normal(n);st.set_uv(p/3.2);st.add_vertex(v)
func _face(st:SurfaceTool,a:Vector2,b:Vector2,c:Vector2,ae:bool,be:bool,ce:bool)->void:
	_add(st,a,ae)
	# Godot's ground front faces are clockwise from above.
	if (b-a).cross(c-a)>0.:_add(st,b,be);_add(st,c,ce)
	else:_add(st,c,ce);_add(st,b,be)
func _finish(st:SurfaceTool,label:String,faces:int)->void:
	var node:=MeshInstance3D.new();node.name=label;node.mesh=st.commit();node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);triangles+=faces;exterior_nodes+=1
func _seam(inner:Array,outer:Array,label:String)->void:
	for side in 4:
		var a:Array=inner[side];var b:Array=outer[side]
		var i:=0;var j:=0;var count:=0;var exact:=label=="OriginalSourceJoin"
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		while i<a.size()-1 or j<b.size()-1:
			var t1:float=Vector2(a[i+1]).distance_to(a[0])/maxf(.001,Vector2(a[-1]).distance_to(a[0])) if i<a.size()-1 else INF
			var t2:float=Vector2(b[j+1]).distance_to(b[0])/maxf(.001,Vector2(b[-1]).distance_to(b[0])) if j<b.size()-1 else INF
			if t1<t2:
				_face(st,a[i],a[i+1],b[j],exact,exact,false);i+=1
			else:
				_face(st,a[i],b[j+1],b[j],exact,false,false);j+=1
			count+=1
		seam_triangles+=count;_finish(st,label+"_"+str(side),count)
func _ring(inner:Rect2i,outer:Rect2i,stride:int,label:String,halo_grid:=false)->void:
	var areas:=[Rect2i(outer.position,Vector2i(inner.position.x-outer.position.x,outer.size.y)),Rect2i(Vector2i(inner.end.x,outer.position.y),Vector2i(outer.end.x-inner.end.x,outer.size.y)),Rect2i(Vector2i(inner.position.x,outer.position.y),Vector2i(inner.size.x,inner.position.y-outer.position.y)),Rect2i(Vector2i(inner.position.x,inner.end.y),Vector2i(inner.size.x,outer.end.y-inner.end.y))]
	for side in areas.size():
		var a:Rect2i=areas[side]
		var xs:=_axis(a.position.x,a.end.x,stride);var zs:=_axis(a.position.y,a.end.y,stride)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for x in xs:
			for z in zs:_add(st,halo.point(x,z) if halo_grid else field.point(x,z),false)
		for x in xs.size()-1:
			for z in zs.size()-1:
				var k:=x*zs.size()+z;var q:=k+zs.size()
				for index in [k,q,k+1,q,q+1,k+1]:st.add_index(index)
		_finish(st,label+"_"+str(side),(xs.size()-1)*(zs.size()-1)*2)
func snapshot()->Dictionary:
	return {"status":field.status,"halo_enabled":halo!=null,"halo_valid_mesh_vertex_samples":halo_valid_vertices,"halo_nodata_os_fallback_mesh_vertex_samples":halo_fallback_vertices,"original_os_posts":field.values.size(),"original_lidar_edge_vertices":exact_edge_vertices,"visual_triangles":triangles,"transition_triangles":seam_triangles,"visual_nodes":exterior_nodes,"collision_nodes":0,"original_lidar_bounds":str(source_bounds),"source_hash":field.manifest.get("exact_float32_le_sha256","")}

