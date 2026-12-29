class_name SwissArchitecture
extends RefCounted
## Original fictional alpine architecture: measured stage footprints/hulls
## remain authoritative, authentic licensed exterior PBR scan materials.
const BASE:="res://assets/terrain/alpine_architecture/"
var materials:Dictionary={}
# Separate opt-in lookdev; do not make a visual change the default.
var craft:bool=WorldPreviewProfile.enabled("--swiss-village-craft")
var craft_web_budget:bool=WebProfile.compatibility()
var realist:bool=WorldPreviewProfile.enabled("--swiss-village-realist") or craft
var facade_profiles:Dictionary={}
var profile_counts:Dictionary={}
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
func _realist_profiles()->void:
	if not facade_profiles.is_empty():return
	var folder:="res://assets/terrain/swiss_village_realist/"
	var siding:=flat(Color.WHITE);siding.albedo_texture=load(folder+"weathered_plank_siding_albedo.jpg")
	siding.normal_enabled=true;siding.normal_texture=load(folder+"weathered_plank_siding_normal.jpg");siding.normal_scale=.82
	siding.roughness_texture=load(folder+"weathered_plank_siding_roughness.jpg");siding.roughness=.88
	siding.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;siding.cull_mode=BaseMaterial3D.CULL_DISABLED
	var plaster_tints:=[Color("#d4cfc1"),Color("#e5e0d4"),Color("#c5b99c"),Color("#d6c6b8")]
	var timber_tints:=[Color("#ad9074"),Color("#695443"),Color("#8c7869"),Color("#baa48c")]
	var slate_tints:=[Color("#aeb6bf"),Color("#727779"),Color("#8a8480"),Color("#a6aaa2")]
	var red_tints:=[Color("#a89077"),Color("#a0694e"),Color("#82736a"),Color("#c09972")]
	var shutters:=[Color("#586447"),Color("#3d4c4a"),Color("#5c3c2b"),Color("#3d545e")]
	for i in 4:
		var variant:Dictionary={}
		for role in ["plaster","stone","slate","terracotta","trim","window","frame","shutter","iron","clock"]:variant[role]=materials[role].duplicate()
		variant.timber=siding.duplicate()
		variant.plaster.albedo_color=plaster_tints[i]
		variant.timber.albedo_color=timber_tints[i]
		variant.slate.albedo_color=slate_tints[i]
		variant.terracotta.albedo_color=red_tints[i]
		variant.shutter.albedo_color=shutters[i]
		variant.frame.albedo_color=Color("#b09b7e") if i%2==0 else Color("#675343")
		variant.window.albedo_color=Color("#1a262b");variant.window.roughness=.32
		variant.trim.albedo_color=Color("#574638") if i%2==0 else Color("#7d6a53")
		variant.stone.albedo_color=Color("#aeb0a4")
		if craft:
			# Retain the genuine scanned maps, but keep the photo-derived
			# color readable instead of multiplying almost-black roof tint.
			variant.slate.albedo_color=[Color("#d7d4ca"),Color("#a2a3a3"),Color("#b7b0a7"),Color("#c6cbc8")][i]
			variant.terracotta.albedo_color=[Color("#c6aa91"),Color("#bc8d78"),Color("#ccb39d"),Color("#d0b38b")][i]
			variant.plaster.albedo_color=[Color("#ede9de"),Color("#ddd9cf"),Color("#e4d8c6"),Color("#e8ded3")][i]
			variant.stone.albedo_color=Color("#b8b6a9")
			variant.timber.albedo_color=[Color("#b99d83"),Color("#817267"),Color("#a49183"),Color("#c6b5a3")][i]
			variant.reveal=flat(Color("#35332e"),.92)
			variant.glass_cool=flat(Color("#465766"),.46);variant.glass_cool.metallic=0.0
			variant.glass_gray=flat(Color("#5e676a"),.55);variant.glass_gray.metallic=0.0
			variant.glass_warm=flat(Color("#56564b"),.60);variant.glass_warm.metallic=0.0
			variant.soffit=variant.trim.duplicate();variant.soffit.albedo_color=Color("#786653");variant.soffit.cull_mode=BaseMaterial3D.CULL_DISABLED
		preload("res://scripts/swiss/swiss_roof_source_albedo.gd").install(variant.slate,variant.terracotta,i,realist,craft_web_budget)
		facade_profiles[i]=variant
func _use_profile(label:String,church:bool)->int:
	_realist_profiles()
	var chosen:=1 if church else posmod(label.hash(),4)
	materials=facade_profiles[chosen]
	profile_counts[chosen]=int(profile_counts.get(chosen,0))+1
	return chosen
func _beam(role:String,a:Vector3,b:Vector3,width:float,depth:float)->void:
	var direction:=b-a;var up:=direction.normalized();var normal:=Vector3.FORWARD
	if absf(up.dot(normal))>.95:normal=Vector3.RIGHT
	var right:=normal.cross(up).normalized();normal=up.cross(right).normalized()
	var basis:=Basis(right,up,normal)
	var st:=_st(role);var ar:Array=cube.get_mesh_arrays()
	var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=ar[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
	var center:=(a+b)*.5
	for j in ar[Mesh.ARRAY_INDEX]:_vertex(st,center+basis*(vs[j]*Vector3(width,direction.length(),depth)),basis*ns[j],uv[j])
func _st(role:String)->SurfaceTool:
	if not builders.has(role):
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(materials[role]);builders[role]=st
	return builders[role]
func _vertex(st:SurfaceTool,v:Vector3,n:Vector3,uv:Vector2)->void:
	st.set_normal(n);st.set_uv(uv);st.add_vertex(v)
func _box(role:String,p:Vector3,size:Vector3)->void:
	var st:=_st(role);var a:Array=cube.get_mesh_arrays();var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in idx:
		var pos:=p+v[i]*size;var tex:=uv[i]
		if realist and role=="timber":
			tex=Vector2(pos.z,-pos.y)/1.6 if absf(n[i].x)>.5 else Vector2(pos.x,-pos.y)/1.6
		_vertex(st,pos,n[i],tex)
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
	_tri(gable,Vector3(-a,h,-b),Vector3(0,h+rise,-b),Vector3(a,h,-b),Vector3.FORWARD,Vector2(-a,-h)/1.6 if realist else Vector2.ZERO,Vector2(0,-h-rise)/1.6 if realist else Vector2.RIGHT,Vector2(a,-h)/1.6 if realist else Vector2.DOWN)
	_tri(gable,Vector3(a,h,b),Vector3(0,h+rise,b),Vector3(-a,h,b),Vector3.BACK,Vector2(a,-h)/1.6 if realist else Vector2.ZERO,Vector2(0,-h-rise)/1.6 if realist else Vector2.RIGHT,Vector2(-a,-h)/1.6 if realist else Vector2.DOWN)
	_box("trim",Vector3(0,h-.05,0),Vector3(w,.11,l))
# Local facade coordinates are measured in metres; the perimeter frame,
# pane and sill are separate surfaces, with the glass physically behind
# the outer sash face. No new collision or fake interior mesh.
func _facade_box(role:String,p:Vector3,n:Vector3,r:Vector3,x:float,y:float,z:float,size:Vector3)->void:
	var dims:=size if absf(n.z)>.5 else Vector3(size.z,size.y,size.x)
	_box(role,p+r*x+Vector3.UP*y+n*z,dims)
func _craft_window(p:Vector3,w:float,h:float,n:Vector3,shutters:bool)->void:
	var right:=Vector3.RIGHT if absf(n.z)>.5 else Vector3.BACK
	var variant:=posmod(int(round(absf(p.x)*31.+absf(p.z)*23.+p.y*17.)),3)
	var glass: String=["glass_cool","glass_gray","glass_warm"][variant]
	var bar:=.065;var outer:=.080
	_facade_box("reveal",p,n,right,0,0,.005,Vector3(w+.18,h+.18,.045))
	_facade_box(glass,p,n,right,0,0,.039,Vector3(w,h,.026))
	for sign_side in [-1,1]:
		_facade_box("frame",p,n,right,sign_side*(w*.5+bar*.5),0,outer,Vector3(bar,h+2.*bar,.09))
		_facade_box("frame",p,n,right,0,sign_side*(h*.5+bar*.5),outer,Vector3(w,bar,.09))
	_facade_box("frame",p,n,right,0,0,outer-.012,Vector3(.038,h,.06))
	_facade_box("frame",p,n,right,0,0,outer-.012,Vector3(w,.042,.06))
	_facade_box("stone",p,n,right,0,-h*.5-.09,.055,Vector3(w+.26,.12,.19))
	if shutters:
		for side in [-1,1]:
			var sx:float=side*(w*.76+.08)
			_facade_box("shutter",p,n,right,sx,0,.027,Vector3(w*.42,h+.05,.065))
			for slat in [-.31,-.10,.10,.31]:
				_facade_box("trim",p,n,right,sx,h*slat,.061,Vector3(w*.37,.032,.024))
func _craft_eaves(w:float,l:float,h:float,rise:float)->void:
	# Thin soffits only occupy the actual authored overhang, not the
	# wall/roof collision volume. Exposed ends remain under roof plane.
	var a:float=(w+1.1)*.5;var b:float=(l+.85)*.5
	for side in [-1.,1.]:
		var outside:float=side*(a-.07);var inside:float=side*w*.5
		_quad("soffit",Vector3(inside,h-.075,-b+.025),Vector3(outside,h-.075,-b+.025),Vector3(outside,h-.075,b-.025),Vector3(inside,h-.075,b-.025),Vector3.DOWN,.55,l/1.2)
		_box("soffit",Vector3(outside,h-.045,0),Vector3(.13,.15,l+.80))
	for e in [-1.,1.]:
		var z:float=e*(b-.065)
		var ridge:=Vector3(0,h+rise-.09,z)
		_beam("soffit",Vector3(-a+.065,h-.018,z),ridge,.16,.12)
		_beam("soffit",Vector3(a-.065,h-.018,z),ridge,.16,.12)
func _craft_rafters(w:float,l:float,h:float)->void:
	# Only the desktop close-detail batch. Web keeps original geometry.
	for side in [-1.,1.]:
		for i in range(-3,4):
			_box("soffit",Vector3(side*(w*.5+.20),h-.15,float(i)*l*.13),Vector3(.48,.16,.12))
func _front_window(p:Vector3,w:float,h:float,sign_z:float,shutters:=true)->void:
	if craft and not craft_web_budget:
		_craft_window(p,w,h,Vector3(0,0,sign_z),shutters)
		return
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
	if craft and not craft_web_budget:
		_craft_window(p,w,h,Vector3(sign_x,0,0),false)
		return
	_box("frame",p,Vector3(.10,h+.12,w+.12))
	var f:=p+Vector3(sign_x*.056,0,0)
	_box("window",f,Vector3(.028,h,w))
	_box("frame",f+Vector3(sign_x*.018,0,0),Vector3(.025,h,.055))
	_box("frame",f+Vector3(sign_x*.018,0,0),Vector3(.025,.055,w))
	_box("stone",p+Vector3(sign_x*.04,-h*.5-.07,0),Vector3(.18,.10,w+.2))
func build(body:StaticBody3D,w:float,l:float,h:float,scale:float,church:bool,wood_upper:bool,red_roof:bool)->void:
	configure();builders.clear()
	var profile:=-1
	if realist:profile=_use_profile(str(body.name),church)
	var lower:=h*.43 if not church else h
	if realist and not church:lower=h*[.44,.55,.37,.49][profile]
	var roof:="terracotta" if red_roof else "slate"
	if realist and not church:roof="terracotta" if profile==2 else ("slate" if profile in [0,1] else roof)
	var lower_role:="plaster" if church or not wood_upper else "stone"
	if craft and lower_role=="plaster":
		# Real masonry rain-splash plinth within the unchanged wall hull.
		var plinth:=minf(lower*.35,.46*scale)
		_box("stone",Vector3(0,plinth*.5,0),Vector3(w,plinth,l))
		_box(lower_role,Vector3(0,(lower+plinth)*.5,0),Vector3(w,lower-plinth,l))
	else:
		_box(lower_role,Vector3(0,lower*.5,0),Vector3(w,lower,l))
	if lower<h:_box("timber" if wood_upper else "plaster",Vector3(0,lower+(h-lower)*.5,0),Vector3(w,h-lower,l))
	_roof(w+1.1,l+.85,h,2.7*scale,roof,"plaster" if church else "timber")
	if craft:_craft_eaves(w,l,h,2.7*scale)
	if realist:
		# Eave fascia/rake and ridge capping sit inside the existing roof hull;
		# the actual roof profile and collision remain untouched.
		var a:=(w+1.1)*.5-.07;var b:=(l+.85)*.5-.045;var top:=h+2.7*scale-.035
		for z in [-b,b]:
			_beam("trim",Vector3(-a,h+.055,z),Vector3(0,top,z),.12,.10)
			_beam("trim",Vector3(a,h+.055,z),Vector3(0,top,z),.12,.10)
		_box("trim",Vector3(0,top,-.01),Vector3(.11,.065,l+.72))
		for sign_x in [-1,1]:
			_box("trim",Vector3(sign_x*a,h+.035,0),Vector3(.11,.095,l+.76))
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
	if craft and not craft_web_budget:_craft_rafters(w,l,h)
	for side in [-1,1]:
		_box("trim",Vector3(0,lower,side*(l*.5+.035)),Vector3(w,.12,.08))
		_box("trim",Vector3(side*(w*.5+.035),lower,0),Vector3(.08,.12,l))
		for x in [-1,1]:
			_box("trim",Vector3(x*(w*.5-.13),h*.51,side*(l*.5+.03)),Vector3(.15,h-.12,.09))
		for f in [h*.27,h*.72]:
			for i in [-1,1]:
				var window_width:=.92*scale;var window_height:=1.08*scale;var spacing:=.27
				if realist and not church:
					window_width*= [1.12,.83,1.25,1.0][profile]
					window_height*= [1.06,1.17,.92,1.0][profile]
					spacing=[.31,.24,.29,.26][profile]
				var side_width:=window_width;var side_height:=window_height
				if craft and not church:
					# Gables remain the formal faces; side elevations have
					# smaller utility/storage openings instead of clone panes.
					if f<h*.5 and profile in [0,2]:
						side_width*=.64;side_height*=.82
					elif profile==3:
						side_width*=.83
				_front_window(Vector3(i*w*spacing,f,side*(l*.5+.035)),window_width,window_height,float(side),not church and (not realist or profile!=1))
				_side_window(Vector3(side*(w*.5+.035),f,i*l*.29),side_width,side_height,float(side))
		if realist and not church:
			# Building-scale shadow articulation, inset color, and small visible
			# weathered wood lintels. These are attached to pre-existing wall.
			for i in [-1,1]:
				_box("trim",Vector3(i*w*.29,h*.87,side*(l*.5+.07)),Vector3(1.45*scale,.11,.13))
			if profile in [0,3]:
				for i in range(-2,3):
					_box("trim",Vector3(float(i)*w*.17,h*.98,side*(l*.5+.13)),Vector3(.09,.24,.32))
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
