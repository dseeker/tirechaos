class_name DolomiteGeographicHorizon
extends RefCounted
## Real geographic exterior beyond original measured apron. Render-only;
## original regional field, collider, gameplay and score remain untouched.
const PATH:="res://assets/elevation/dolomite_geographic_horizon/"
const MANIFEST:=PATH+"schlern_far_80m.json"
const INNER:=4160.0
const OUTER:=40000.0
const SEAM_FADE:=480.0
const FAR_PLANE:=65000.0
const MATERIAL=preload("res://shaders/dolomite_geographic_horizon.gdshader")
static var cached_far:=PackedFloat32Array()
static var cached_near:=PackedFloat32Array()
static var cached_manifest:Dictionary={}
var profile:DolomiteSurveyTerrain
var loaded:=false
var metrics:Dictionary={}
static func allowed()->bool:return not OS.has_feature("web") and WorldPreviewProfile.enabled("--dolomite-survey-geographic-horizon")
static func active(p:RegionalTerrainScale)->bool:return p is DolomiteSurveyTerrain and (p as DolomiteSurveyTerrain).loaded and allowed() and ensure()
# Explicit desktop-native geometric review only. The existing named geographic
# route and all original source/physical terrain still own the playable area.
const NEAR_POSTS_FLAG:="--dolomite-horizon-source-posts-review"
const NEAR_POSTS_NEGATIVE:="--no-dolomite-horizon-source-posts-review"
static func exterior_near_spacing(args:PackedStringArray,geographic_named:bool,web:bool,mobile:bool,renderer:String,actual_device:bool)->float:
	if NEAR_POSTS_NEGATIVE in args or NEAR_POSTS_FLAG not in args or not geographic_named or web or mobile or renderer!="forward_plus" or not actual_device:return 40.0
	return 20.0
static func native_near_spacing()->float:
	return exterior_near_spacing(OS.get_cmdline_user_args(),WorldPreviewProfile.dolomite_geographic_active(),OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_current_rendering_method(),RenderingServer.get_rendering_device()!=null)

static func _decode(entry:Dictionary,width:int)->PackedFloat32Array:
	var p:=PATH+str(entry.encoded_file)
	if not FileAccess.file_exists(p) or FileAccess.get_sha256(p)!=str(entry.encoded_sha256):return PackedFloat32Array()
	var raw:=FileAccess.get_file_as_bytes(p).decompress(width*width*2,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=width*width*2:return PackedFloat32Array()
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	if h.finish().hex_encode()!=str(entry.uncompressed_sha256):return PackedFloat32Array()
	var out:=PackedFloat32Array();out.resize(width*width)
	for i in out.size():out[i]=float(raw.decode_u16(i*2))*.1
	return out
static func ensure()->bool:
	if not cached_far.is_empty() and not cached_near.is_empty():return true
	if not FileAccess.file_exists(MANIFEST):return false
	var m=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not m is Dictionary or not m.has("far_grid") or not m.has("near_grid"):return false
	if int(m.grid_geometry.width)!=1001 or float(m.grid_geometry.sample_spacing_m)!=80.0 or int(m.near_grid.width)!=641 or float(m.near_grid.sample_spacing_m)!=20.0:return false
	var f:=_decode(m.far_grid,1001);var n:=_decode(m.near_grid,641)
	if f.size()!=1002001 or n.size()!=410881:return false
	cached_far=f;cached_near=n;cached_manifest=m
	return true
func configure(p:DolomiteSurveyTerrain)->bool:
	profile=p;loaded=p.loaded and ensure()
	metrics={"source_loaded":loaded,"mesh_count":0,"triangles":0,"vertices":0,"bridge_triangles":0,"source_coverage_m":[80000,80000],"camera_far_m":FAR_PLANE,"inner_exact_m":INNER,"seam_fade_m":SEAM_FADE}
	return loaded
static func _sample(v:PackedFloat32Array,w:int,origin:float,step:float,p:Vector2)->float:
	var u:=clampf((p.x-origin)/step,0.0,float(w-1));var t:=clampf((p.y-origin)/step,0.0,float(w-1))
	var ix:=mini(floori(u),w-2);var iz:=mini(floori(t),w-2);var fx:=u-float(ix);var fz:=t-float(iz);var j:=iz*w+ix
	return lerpf(lerpf(v[j],v[j+1],fx),lerpf(v[j+w],v[j+w+1],fx),fz)
func source_absolute(p:Vector2)->float:
	var radius:=maxf(absf(p.x),absf(p.y));var far:=_sample(cached_far,1001,-OUTER,80.0,p)
	if radius>=6400.0:return far
	var near:=_sample(cached_near,641,-6400.0,20.0,p)
	return lerpf(near,far,smoothstep(5760.0,6400.0,radius))
func height(p:Vector2)->float:
	var r:=maxf(absf(p.x),absf(p.y));var q:=p.clamp(Vector2.ONE*-INNER,Vector2.ONE*INNER)
	if r<=INNER:return profile.surveyed_apron_height(p)
	var actual:=source_absolute(p)-profile.datum_m
	# Only narrow exterior seam residual. Same orthometric metre datum
	# convention, not a claim EGM2008 and South Tyrol regional geoid equal.
	# Exact regional edge, independent national/EGM2008 elevations by480m.
	if r<INNER+SEAM_FADE:
		var difference:=profile.surveyed_apron_height(q)-(source_absolute(q)-profile.datum_m)
		actual+=difference*(1.0-smoothstep(INNER,INNER+SEAM_FADE,r))
	return actual
func normal(p:Vector2)->Vector3:
	var r:=maxf(absf(p.x),absf(p.y))
	if r<=INNER:return profile.surveyed_apron_normal(p)
	var q:=p.clamp(Vector2.ONE*-INNER,Vector2.ONE*INNER)
	var d:=20.0 if r<6400.0 else 80.0
	var n:=Vector3(height(p-Vector2(d,0))-height(p+Vector2(d,0)),2.0*d,height(p-Vector2(0,d))-height(p+Vector2(0,d))).normalized()
	if r<INNER+160.0:n=profile.surveyed_apron_normal(q).lerp(n,smoothstep(INNER,INNER+160.0,r)).normalized()
	return n
static func axis(lo:float,hi:float,step:float)->PackedFloat32Array:
	var out:=PackedFloat32Array();var n:=roundi((hi-lo)/step);out.resize(n+1)
	for i in n+1:out[i]=lerpf(lo,hi,float(i)/float(n))
	return out
# Exact same original apron outer axis, including its 16m interior/20 or
# 40m exterior sections, given from existing native apron builder.
static func side_pos(r:float,a:PackedFloat32Array,side:int)->Array[Vector2]:
	var p:Array[Vector2]=[]
	for i in a.size():
		var t:=a[i]
		p.append(Vector2(t,-r) if side==0 else (Vector2(r,t) if side==1 else (Vector2(-t,r) if side==2 else Vector2(-r,-t))))
	return p
func _add_vertex(v:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,p:Vector2)->void:
	v.append(Vector3(p.x,height(p),p.y));n.append(normal(p));uv.append(p/3.2)
func _mesh(v:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,ix:PackedInt32Array)->ArrayMesh:
	var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=ix
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	metrics.mesh_count+=1;metrics.triangles+=ix.size()/3;metrics.vertices+=v.size();return m
func build_bridge(r0:float,r1:float,a0:PackedFloat32Array,a1:PackedFloat32Array,side:int)->ArrayMesh:
	var inner:=side_pos(r0,a0,side);var outer:=side_pos(r1,a1,side)
	var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var ii:=PackedInt32Array()
	for p in inner:_add_vertex(v,n,uv,p)
	for p in outer:_add_vertex(v,n,uv,p)
	var offset:=inner.size();var i:=0;var j:=0
	# Along-edge progress by geographic position, not vertex count. All
	# exact original perimeter endpoints retained; no skirts/overlap.
	while i<inner.size()-1 or j<outer.size()-1:
		var u:float=(float(a0[i+1])+r0)/(2*r0) if i<inner.size()-1 else INF
		var w:float=(float(a1[j+1])+r1)/(2*r1) if j<outer.size()-1 else INF
		if u<=w:
			ii.append_array(PackedInt32Array([i,offset+j,i+1]));i+=1
		else:
			ii.append_array(PackedInt32Array([i,offset+j,offset+j+1]));j+=1
	metrics.bridge_triangles+=ii.size()/3
	return _mesh(v,n,uv,ii)
func build_rectangle(xs:PackedFloat32Array,zs:PackedFloat32Array)->ArrayMesh:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var ii:=PackedInt32Array()
	var nx:=xs.size();var nz:=zs.size()
	for x in xs:
		for z in zs:_add_vertex(v,n,uv,Vector2(x,z))
	ii.resize((nx-1)*(nz-1)*6);var w:=0
	for ix in nx-1:
		for iz in nz-1:
			var a:=ix*nz+iz;var b:=a+nz
			for j in [a,b,a+1,b,b+1,a+1]:ii[w]=j;w+=1
	return _mesh(v,n,uv,ii)
func build_ring(r0:float,r1:float,spacing:float)->Array[ArrayMesh]:
	var a:=axis(-r1,r1,spacing);var inside:=axis(-r0,r0,spacing);var lo:=axis(-r1,-r0,spacing);var hi:=axis(r0,r1,spacing)
	return [build_rectangle(lo,a),build_rectangle(hi,a),build_rectangle(inside,lo),build_rectangle(inside,hi)]
func _attach(parent:Node3D,m:ArrayMesh,mat:Material,label:String)->void:
	var node:=MeshInstance3D.new();node.name=label;node.mesh=m;node.material_override=mat
	# Far horizon receives physically lit diffuse and atmosphere, does not
	# add to near tire directional shadow caster budget or physics.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(node)
func install(parent:Node3D,original_axis:PackedFloat32Array,original_mat:Material,source_macro:Texture2D)->void:
	if not loaded:return
	var far_mat:=ShaderMaterial.new();far_mat.shader=MATERIAL
	if source_macro!=null:far_mat.set_shader_parameter("regional_macro",source_macro);far_mat.set_shader_parameter("has_regional_macro",true)
	var masks:=DolomiteGeographicLandcover.images()
	metrics["landcover_source"]= "ESA WorldCover 2021 v200, 80m sampled class fractions" if masks.size()==2 else "inferred altitude/slope palette"
	if masks.size()==2:
		far_mat.set_shader_parameter("landcover_a",masks[0]);far_mat.set_shader_parameter("landcover_b",masks[1]);far_mat.set_shader_parameter("has_landcover",true)
	var near_spacing:=native_near_spacing()
	var a1:=axis(-4200,4200,near_spacing)
	if near_spacing==20.0:metrics["actual_render_only_near_source_post_spacing_m"]=near_spacing
	# First tiny bridge shares original regional material AND its old exact
	# detailed boundary. Remaining far rings use separate palette, never
	# clamp the local surveyed normal/albedo atlas over 80km.
	for s in 4:_attach(parent,build_bridge(INNER,4200.0,original_axis,a1,s),original_mat,"GeographicHorizonSurveySeam_%d"%s)
	var phases:=[[4200.0,6400.0,near_spacing],[6480.0,12800.0,80.0],[12960.0,25600.0,160.0],[25920.0,40000.0,320.0]]
	for j in phases.size():
		var phase:Array=phases[j];var ms:=build_ring(phase[0],phase[1],phase[2])
		for s in ms.size():_attach(parent,ms[s],far_mat,"GeographicHorizonLOD_%d_%d"%[j,s])
		if j<phases.size()-1:
			var next:Array=phases[j+1];var inner_axis:=axis(-float(phase[1]),float(phase[1]),float(phase[2]));var outer_axis:=axis(-float(next[0]),float(next[0]),float(next[2]))
			for s in 4:_attach(parent,build_bridge(phase[1],next[0],inner_axis,outer_axis,s),far_mat,"GeographicHorizonLODSeam_%d_%d"%[j,s])
	print("DOLOMITE GEOGRAPHIC HORIZON ",JSON.stringify(metrics))
