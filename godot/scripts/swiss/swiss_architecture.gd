class_name SwissArchitecture
extends RefCounted
## Original fictional alpine architecture: measured stage footprints/hulls
## remain authoritative, authentic licensed exterior PBR scan materials.
const BASE:="res://assets/terrain/alpine_architecture/"
var materials:Dictionary={}
var builders:Dictionary={}
var cube:=BoxMesh.new()
var detail_triangles:=0
var base_triangles:=0
func texture_material(role:String,tint:Color,width:float,triplanar:=true)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=tint;m.roughness=.87;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture=load(BASE+role+"_albedo.jpg");m.normal_enabled=true;m.normal_texture=load(BASE+role+"_normal.jpg");m.normal_scale=.36 if role=="plaster" else (.58 if role in ["slate","terracotta"] else .70)
	m.roughness_texture=load(BASE+role+"_roughness.jpg")
	m.uv1_scale=Vector3.ONE/maxf(.25,width);m.uv1_triplanar=triplanar;m.uv1_triplanar_sharpness=4.
	if not triplanar:m.uv1_scale=Vector3.ONE
	return m
func flat(c:Color,rough:=.83)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;return m
func configure()->void:
	if not materials.is_empty():return
	materials.plaster=texture_material("plaster",Color("#e2e0d5"),1.0)
	materials.stone=texture_material("stone",Color("#c1bdb1"),2.)
	materials.slate=texture_material("slate",Color("#c4c6c3"),1.,false)
	materials.terracotta=texture_material("terracotta",Color("#c59b80"),1.,false)
	var timber:=flat(Color("#a48a6f"));timber.albedo_texture=preload("res://assets/terrain/farm_wood_albedo.jpg");timber.normal_enabled=true;timber.normal_texture=preload("res://assets/terrain/farm_wood_normal.jpg");timber.normal_scale=.85;timber.uv1_triplanar=true;timber.uv1_scale=Vector3.ONE*.65
	materials.timber=timber
	var trim:=timber.duplicate() as StandardMaterial3D;trim.albedo_color=Color("#735b43");materials.trim=trim
	materials.window=flat(Color("#26333a"),.24);materials.window.metallic=.06
	materials.frame=flat(Color("#d4c7a8"));materials.shutter=flat(Color("#53654f"));materials.iron=flat(Color("#333a39"),.6);materials.clock=flat(Color("#c6ae76"),.63)
	for role in ["slate","terracotta","timber","plaster"]:(materials[role] as StandardMaterial3D).cull_mode=BaseMaterial3D.CULL_DISABLED
func _st(role:String)->SurfaceTool:
	if not builders.has(role):
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(materials[role]);builders[role]=st
	return builders[role]
func _vertex(st:SurfaceTool,v:Vector3,n:Vector3,uv:Vector2)->void:
	st.set_normal(n);st.set_uv(uv);st.add_vertex(v)
func _box(role:String,p:Vector3,size:Vector3)->void:
	var st:=_st(role);var a:Array=cube.get_mesh_arrays();var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in idx:_vertex(st,p+v[i]*size,n[i],uv[i])
func _tri(role:String,a:Vector3,b:Vector3,c:Vector3,n:Vector3,u:Vector2=Vector2.ZERO,v:Vector2=Vector2.RIGHT,w:Vector2=Vector2.DOWN)->void:
	var st:=_st(role);_vertex(st,a,n,u);_vertex(st,b,n,v);_vertex(st,c,n,w)
func _quad(role:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,width:float,height:float)->void:
	_tri(role,a,b,c,n,Vector2.ZERO,Vector2(width,0),Vector2(width,height))
	_tri(role,a,c,d,n,Vector2.ZERO,Vector2(width,height),Vector2(0,height))
func _finish(body:StaticBody3D,label:String,limit:=0.0)->int:
	var m:=ArrayMesh.new();var tris:=0
	for role in builders:
		var st:SurfaceTool=builders[role]
		st.generate_tangents();st.commit(m)
		var a:=m.surface_get_arrays(m.get_surface_count()-1)
		tris+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	var node:=MeshInstance3D.new();node.name=label;node.mesh=m;node.visibility_range_end=limit;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.set_meta("triangle_count",tris);body.add_child(node);builders.clear();return tris
func _roof(w:float,l:float,h:float,rise:float,roof:String,gable:String)->void:
	var a:=w*.5;var b:=l*.5;var slope:=Vector2(a,rise).length()
	_quad(roof,Vector3(-a,h,-b),Vector3(-a,h,b),Vector3(0,h+rise,b),Vector3(0,h+rise,-b),Vector3(-rise,a,0).normalized(),l/1.2,slope/1.2)
	_quad(roof,Vector3(a,h,b),Vector3(a,h,-b),Vector3(0,h+rise,-b),Vector3(0,h+rise,b),Vector3(rise,a,0).normalized(),l/1.2,slope/1.2)
	_tri(gable,Vector3(-a,h,-b),Vector3(0,h+rise,-b),Vector3(a,h,-b),Vector3.FORWARD)
	_tri(gable,Vector3(a,h,b),Vector3(0,h+rise,b),Vector3(-a,h,b),Vector3.BACK)
	_box("trim",Vector3(0,h-.05,0),Vector3(w,.11,l))
func _front_window(p:Vector3,w:float,h:float,sign_z:float,shutters:=true)->void:
	_box("frame",p,Vector3(w+.12,h+.12,.10))
	var f:=p+Vector3(0,0,sign_z*.056)
	_box("window",f,Vector3(w,h,.028))
	_box("frame",f+Vector3(0,0,sign_z*.018),Vector3(.055,h,.025))
	_box("frame",f+Vector3(0,0,sign_z*.018),Vector3(w,.055,.025))
	_box("stone",p+Vector3(0,-h*.5-.07,sign_z*.04),Vector3(w+.2,.10,.18))
	if shutters:
		for side in [-1,1]:
			_box("shutter",p+Vector3(side*(w*.76+.08),0,sign_z*.03),Vector3(w*.42,h+.05,.10))
func _side_window(p:Vector3,w:float,h:float,sign_x:float)->void:
	_box("frame",p,Vector3(.10,h+.12,w+.12))
	var f:=p+Vector3(sign_x*.056,0,0)
	_box("window",f,Vector3(.028,h,w))
	_box("frame",f+Vector3(sign_x*.018,0,0),Vector3(.025,h,.055))
	_box("frame",f+Vector3(sign_x*.018,0,0),Vector3(.025,.055,w))
	_box("stone",p+Vector3(sign_x*.04,-h*.5-.07,0),Vector3(.18,.10,w+.2))
func build(body:StaticBody3D,w:float,l:float,h:float,scale:float,church:bool,wood_upper:bool,red_roof:bool)->void:
	configure();builders.clear()
	var lower:=h*.43 if not church else h
	var roof:="terracotta" if red_roof else "slate"
	_box("plaster" if church or not wood_upper else "stone",Vector3(0,lower*.5,0),Vector3(w,lower,l))
	if lower<h:_box("timber" if wood_upper else "plaster",Vector3(0,lower+(h-lower)*.5,0),Vector3(w,h-lower,l))
	_roof(w+1.1,l+.85,h,2.7*scale,roof,"plaster" if church else "timber")
	if church:
		var th:=15.;var tz:=-l*.35
		_box("plaster",Vector3(0,th*.5,tz),Vector3(3.2,th,3.2))
		var apex:=Vector3(0,th+6.,tz)
		for i in 4:
			var a:=TAU*float(i)/4.;var b:=TAU*float(i+1)/4.
			var p:=Vector3(cos(a)*2.3,th,tz+sin(a)*2.3);var q:=Vector3(cos(b)*2.3,th,tz+sin(b)*2.3)
			var n:=Vector3(cos((a+b)*.5),.32,sin((a+b)*.5)).normalized()
			_tri("slate",p,q,apex,n,Vector2.ZERO,Vector2(p.distance_to(q),0),Vector2(p.distance_to(q)*.5,p.distance_to(apex)))
	base_triangles+=_finish(body,"AlpineStructureBase")
	for side in [-1,1]:
		_box("trim",Vector3(0,lower,side*(l*.5+.035)),Vector3(w,.12,.08))
		_box("trim",Vector3(side*(w*.5+.035),lower,0),Vector3(.08,.12,l))
		for x in [-1,1]:
			_box("trim",Vector3(x*(w*.5-.13),h*.51,side*(l*.5+.03)),Vector3(.15,h-.12,.09))
		for f in [h*.27,h*.72]:
			for i in [-1,1]:
				_front_window(Vector3(i*w*.27,f,side*(l*.5+.035)),.92*scale,1.08*scale,float(side),not church)
				_side_window(Vector3(side*(w*.5+.035),f,i*l*.29),.91*scale,1.08*scale,float(side))
		_box("trim",Vector3(side*(w+.8)*.5,h-.02,0),Vector3(.15,.16,l+.8))
		_front_window(Vector3(0,h+.64*scale,side*(l+.85)*.5+.03*side),.80*scale,.85*scale,float(side),false)
		_box("trim",Vector3(0,1.0*scale,side*(l*.5+.035)),Vector3(1.05*scale,2.0*scale,.12))
		_box("timber",Vector3(0,1.0*scale,side*(l*.5+.103)),Vector3(.82*scale,1.76*scale,.045))
		_box("iron",Vector3(.28*scale,1.0*scale,side*(l*.5+.142)),Vector3(.055,.15,.035))
		if wood_upper and not church:
			_box("trim",Vector3(0,h*.46,side*(l*.5+.11)),Vector3(w*.82,.12,.23))
			_box("trim",Vector3(0,h*.60,side*(l*.5+.13)),Vector3(w*.82,.10,.10))
			for j in 9:
				_box("trim",Vector3(lerpf(-w*.39,w*.39,float(j)/8.),h*.53,side*(l*.5+.12)),Vector3(.075,h*.14,.09))
	if church:
		var th:=15.;var tz:=-l*.35
		for side in [-1,1]:
			_front_window(Vector3(0,th-2.7,tz+side*1.63),.75,1.8,float(side),false)
			_side_window(Vector3(side*1.63,th-2.7,tz),.75,1.8,float(side))
			_box("stone",Vector3(0,th-1.6,tz+side*1.64),Vector3(3.18,.15,.11))
			_box("stone",Vector3(side*1.64,th-1.6,tz),Vector3(.11,.15,3.18))
			_box("clock",Vector3(0,th-5.0,tz+side*1.64),Vector3(.68,.68,.08))
			_box("iron",Vector3(0,th-5.0,tz+side*1.69),Vector3(.055,.44,.02))
	detail_triangles+=_finish(body,"AlpineFacadeDetail",240.)
