class_name DolomiteMappedArchitecture
extends RefCounted
## Exact source footprint walls and real scanned materials; roof/facade
## elevations are authored visual interpretation, not surveyed buildings.
var mats:Dictionary={}
var builders:Dictionary={}
var solids:=PackedVector3Array()
var cube:=BoxMesh.new()
# Optional authored facade/roof art; measured ground/outline and existing
# exterior collision geometry remain authoritative.
var craft:bool=WorldPreviewProfile.enabled("--dolomite-hut-craft")
var craft_web_budget:bool=WebProfile.compatibility()
var craft_materials_ready:=false
func configure()->void:
	if not mats.is_empty():return
	var art:=SwissArchitecture.new();art.configure()
	mats.stone=art.materials.stone.duplicate();mats.stone.albedo_color=Color("#c7bfb0");mats.stone.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats.plaster=art.materials.plaster.duplicate();mats.plaster.albedo_color=Color("#d0cbbb");mats.plaster.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats.roof=art.materials.slate.duplicate();mats.roof.albedo_color=Color("#c4cbd0");mats.roof.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats.timber=art.materials.timber.duplicate();mats.timber.albedo_color=Color("#827160");mats.timber.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats.landmark_stone=ShaderMaterial.new();mats.landmark_stone.shader=preload("res://shaders/schlern_weathered_rubble.gdshader")
	mats.landmark_stone.set_shader_parameter("stone_color",mats.stone.albedo_texture);mats.landmark_stone.set_shader_parameter("stone_normal",mats.stone.normal_texture);mats.landmark_stone.set_shader_parameter("stone_rough",mats.stone.roughness_texture)
	mats.metal_roof=ShaderMaterial.new();mats.metal_roof.shader=preload("res://shaders/schlern_standing_seam.gdshader");mats.metal_roof.set_shader_parameter("roof_metalness",.35);mats.metal_roof.set_shader_parameter("roof_roughness",.82);mats.metal_roof.set_shader_parameter("roof_base",Vector3(.12,.145,.16))
	mats.frame=art.flat(Color("#564e42"));mats.window=art.flat(Color("#263a43"),.25);mats.window.metallic=.06
	mats.reveal=art.flat(Color("#343a36"),.93)
	mats.trim_stone=art.flat(Color("#9a968c"),.91)
	mats.window_blue=art.flat(Color("#465766"),.54)
	mats.window_gray=art.flat(Color("#5e676a"),.65)
	mats.window_warm=art.flat(Color("#4b5048"),.67)
	mats.shutter_worn=art.flat(Color("#596451"),.89)
	mats.shutter_dark=art.flat(Color("#414a40"),.88)
	mats.iron=art.flat(Color("#60686a"),.67);mats.shutter=art.flat(Color("#49534b"));mats.alloy=art.flat(Color("#7f8e98"),.46)
func _craft_materials()->void:
	if craft_materials_ready:return
	craft_materials_ready=true
	# Existing licensed Poly Haven photo maps; no procedural fake scan.
	var folder:="res://assets/terrain/swiss_village_realist/"
	var wood:=mats.timber.duplicate() as StandardMaterial3D
	wood.albedo_texture=load(folder+"weathered_plank_siding_albedo.jpg")
	wood.normal_texture=load(folder+"weathered_plank_siding_normal.jpg")
	wood.roughness_texture=load(folder+"weathered_plank_siding_roughness.jpg")
	wood.normal_enabled=true;wood.normal_scale=.78
	wood.uv1_triplanar=false;wood.uv1_scale=Vector3.ONE
	wood.albedo_color=Color("#b8aa9b");wood.roughness=.91
	mats.hut_wood=wood
	var pale:=mats.plaster.duplicate() as StandardMaterial3D;pale.albedo_color=Color("#e4d9c7");mats.hut_plaster=pale
	var masonry:=mats.stone.duplicate() as StandardMaterial3D;masonry.albedo_color=Color("#bdb9ac");mats.hut_masonry=masonry
	var roof_gray:=mats.roof.duplicate() as StandardMaterial3D;roof_gray.albedo_color=Color("#d0d1cb");mats.hut_slate_gray=roof_gray
	var roof_warm:=mats.roof.duplicate() as StandardMaterial3D;roof_warm.albedo_color=Color("#c5b7a5");mats.hut_slate_warm=roof_warm

func _st(role:String)->SurfaceTool:
	if not builders.has(role):
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mats[role]);builders[role]=st
	return builders[role]
func _tri(role:String,a:Vector3,b:Vector3,c:Vector3,n:Vector3,uv_a:Vector2,uv_b:Vector2,uv_c:Vector2,solid:=false)->void:
	if (b-a).cross(c-a).length_squared()<.00000001:return
	var st:=_st(role)
	for pair in [[a,uv_a],[b,uv_b],[c,uv_c]]:
		st.set_normal(n);st.set_uv(pair[1]);st.add_vertex(pair[0])
	if solid:solids.append(a);solids.append(b);solids.append(c)
func _quad(role:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,w:float,h:float,solid:=false)->void:
	_tri(role,a,b,c,n,Vector2.ZERO,Vector2(w,0),Vector2(w,h),solid)
	_tri(role,a,c,d,n,Vector2.ZERO,Vector2(w,h),Vector2(0,h),solid)
func _append_solid_triangle(a:Vector3,b:Vector3,c:Vector3)->void:
	# Identical degeneracy test and face order to the original _tri.
	if (b-a).cross(c-a).length_squared()<.00000001:return
	solids.append(a);solids.append(b);solids.append(c)

func _craft_wall(a:Vector2,b:Vector2,ground_a:float,ground_b:float,eave:float,outward:Vector3,upper_role:String)->void:
	var low_a:=_p3(a,ground_a-.24);var low_b:=_p3(b,ground_b-.24)
	var top_a:=_p3(a,eave);var top_b:=_p3(b,eave)
	# Preserve exact original collision face sequence. Only split the
	# visual material bands, avoiding the old coincident plinth overlay.
	_append_solid_triangle(low_a,low_b,top_b)
	_append_solid_triangle(low_a,top_b,top_a)
	var base_height:=.86 if upper_role=="hut_wood" else .62
	var join_a:=_p3(a,clampf(ground_a+base_height,ground_a-.11,eave-.25))
	var join_b:=_p3(b,clampf(ground_b+base_height,ground_b-.11,eave-.25))
	var length:=a.distance_to(b)
	# Exact partition, no coplanar overlays, retaining actual terrain-relative
	# seating even when the footprint spans steeply different heights.
	_quad("hut_masonry",low_a,low_b,join_b,join_a,outward,length,base_height+.24)
	var upper_uv_scale:=1.6 if upper_role=="hut_wood" else 1.0
	# Absolute local height keeps plank courses horizontal even when the
	# terrain-relative foundation join slopes along the facade.
	_tri(upper_role,join_a,join_b,top_b,outward,Vector2(0.,-join_a.y)/upper_uv_scale,Vector2(length,-join_b.y)/upper_uv_scale,Vector2(length,-top_b.y)/upper_uv_scale)
	_tri(upper_role,join_a,top_b,top_a,outward,Vector2(0.,-join_a.y)/upper_uv_scale,Vector2(length,-top_b.y)/upper_uv_scale,Vector2(0.,-top_a.y)/upper_uv_scale)
func _box(role:String,p:Vector3,s:Vector3,right:Vector3=Vector3.RIGHT,normal:Vector3=Vector3.BACK,solid:=false)->void:
	var a:Array=cube.get_mesh_arrays();var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX];var aligned_right:=right if right.cross(Vector3.UP).dot(normal)>0.0 else -right;var basis:=Basis(aligned_right,Vector3.UP,normal)
	for i in range(0,idx.size(),3):
		var j:int=idx[i];var k:int=idx[i+1];var l:int=idx[i+2]
		_tri(role,p+basis*(vs[j]*s),p+basis*(vs[k]*s),p+basis*(vs[l]*s),basis*ns[j],uv[j],uv[k],uv[l],solid)
func _finish(body:Node3D,label:String,limit:float)->int:
	var mesh:=ArrayMesh.new();var tris:=0
	for role in builders:
		var st:SurfaceTool=builders[role];st.generate_tangents();st.commit(mesh)
		var a:=mesh.surface_get_arrays(mesh.get_surface_count()-1);tris+=a[Mesh.ARRAY_VERTEX].size()/3
	builders.clear()
	if tris==0:return 0
	var mi:=MeshInstance3D.new();mi.name=label;mi.mesh=mesh;mi.visibility_range_end=limit;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON;body.add_child(mi)
	return tris
func _axis_frame(u:Vector2)->Vector2:return Vector2(-u.y,u.x)
func _p3(p:Vector2,y:float)->Vector3:return Vector3(p.x,y,p.y)
func _roof_y(p:Vector2,across:Vector2,middle:float,half:float,eave:float,rise:float)->float:
	return eave+rise*clampf(1.0-absf(p.dot(across)-middle)/maxf(.1,half),0.,1.)
## Clip a source footprint into each half of a gable along its authored
## ridge; exact original outline retained. No convex hull replacement.
func _half_clip(poly:PackedVector2Array,axis:Vector2,mid:float,positive:bool)->Array[PackedVector2Array]:
	var v:=_axis_frame(axis);var sign_v:=1.0 if positive else -1.0
	var clip:=PackedVector2Array([axis*mid-v*120.0,axis*mid+v*120.0,axis*(mid+sign_v*120.0)+v*120.0,axis*(mid+sign_v*120.0)-v*120.0])
	return Geometry2D.intersect_polygons(poly,clip)
func _gable(poly:PackedVector2Array,ridge:Vector2,eave:float,rise:float,wall_role:String,roof_role:String="roof",craft_uv:bool=false)->void:
	if poly.size()<3:return
	var across:=_axis_frame(ridge);var lo:=INF;var hi:=-INF
	for p in poly:lo=minf(lo,p.dot(across));hi=maxf(hi,p.dot(across))
	var mid:=(lo+hi)*.5;var half:=(hi-lo)*.5
	for positive in [false,true]:
		for piece in _half_clip(poly,across,mid,positive):
			var tri:=Geometry2D.triangulate_polygon(piece)
			for i in range(0,tri.size(),3):
				var a:Vector2=piece[tri[i]];var b:Vector2=piece[tri[i+1]];var c:Vector2=piece[tri[i+2]]
				var av:=_p3(a,_roof_y(a,across,mid,half,eave,rise));var bv:=_p3(b,_roof_y(b,across,mid,half,eave,rise));var cv:=_p3(c,_roof_y(c,across,mid,half,eave,rise));var n:Vector3=(bv-av).cross(cv-av).normalized()
				if n.y<0:n=-n
				var slope_scale:=sqrt(1.+pow(rise/maxf(.1,half),2.)) if craft_uv else 1.0
				var uv_width:=1.0 if roof_role=="metal_roof" else 1.8
				_tri(roof_role,av,bv,cv,n,Vector2(a.dot(ridge),a.dot(across)*slope_scale)/uv_width,Vector2(b.dot(ridge),b.dot(across)*slope_scale)/uv_width,Vector2(c.dot(ridge),c.dot(across)*slope_scale)/uv_width,true)
			# Gable infill on sloped roof edges. Shared ridge is internal and
			# omitted; other boundaries close both peak and wing seams.
			for i in piece.size():
				var a:Vector2=piece[i];var b:Vector2=piece[(i+1)%piece.size()]
				if absf(a.dot(across)-mid)<.012 and absf(b.dot(across)-mid)<.012:continue
				var ah:=_roof_y(a,across,mid,half,eave,rise);var bh:=_roof_y(b,across,mid,half,eave,rise)
				if maxf(ah,bh)<eave+.01:continue
				var normal:=Vector3(b.y-a.y,0,a.x-b.x).normalized()
				if craft_uv and wall_role=="hut_wood":
					var length:=a.distance_to(b)
					var a0:=_p3(a,eave);var b0:=_p3(b,eave);var a1:=_p3(a,ah);var b1:=_p3(b,bh)
					_tri(wall_role,a0,b0,b1,normal,Vector2(0.,-eave)/1.6,Vector2(length,-eave)/1.6,Vector2(length,-bh)/1.6,true)
					_tri(wall_role,a0,b1,a1,normal,Vector2(0.,-eave)/1.6,Vector2(length,-bh)/1.6,Vector2(0.,-ah)/1.6,true)
				else:_quad(wall_role,_p3(a,eave),_p3(b,eave),_p3(b,bh),_p3(a,ah),normal,a.distance_to(b),maxf(ah,bh)-eave,true)
# An authored architectural interpretation of the photographed hut, not a 3D survey.
# Each station uses actual clipped footprint edges; all structural mesh faces
# are also submitted to the exact visible-shell collider.
func _section(poly:PackedVector2Array,axis:Vector2,t:float)->Vector2:
	var v:=_axis_frame(axis);var lo:=INF;var hi:=-INF
	for i in poly.size():
		var a:=poly[i];var b:=poly[(i+1)%poly.size()];var aa:=a.dot(axis);var bb:=b.dot(axis)
		if t<minf(aa,bb)-.001 or t>maxf(aa,bb)+.001:continue
		if absf(bb-aa)<.001:
			lo=minf(lo,minf(a.dot(v),b.dot(v)));hi=maxf(hi,maxf(a.dot(v),b.dot(v)))
		else:
			var q:=a.lerp(b,clampf((t-aa)/(bb-aa),0.,1.));lo=minf(lo,q.dot(v));hi=maxf(hi,q.dot(v))
	return Vector2(lo,hi)
func _metal_face(a:Vector3,b:Vector3,c:Vector3,axis:Vector2)->void:
	var n:=(b-a).cross(c-a).normalized()
	if n.y<0:n=-n
	var v:=_axis_frame(axis)
	_tri("metal_roof",a,b,c,n,Vector2(Vector2(a.x,a.z).dot(axis),Vector2(a.x,a.z).dot(v)),Vector2(Vector2(b.x,b.z).dot(axis),Vector2(b.x,b.z).dot(v)),Vector2(Vector2(c.x,c.z).dot(axis),Vector2(c.x,c.z).dot(v)),true)
func _station_gable(poly:PackedVector2Array,axis:Vector2,eave:float,rise:float)->void:
	if poly.size()<3:return
	var v:=_axis_frame(axis);var levels:Array[float]=[]
	for p in poly:
		var t:=p.dot(axis)
		if not levels.any(func(x):return absf(x-t)<.002):levels.append(t)
	levels.sort()
	for i in levels.size()-1:
		var t0:=levels[i];var t1:=levels[i+1];var s0:=_section(poly,axis,t0);var s1:=_section(poly,axis,t1)
		if not is_finite(s0.x) or not is_finite(s1.x):continue
		var m0:=(s0.x+s0.y)*.5;var m1:=(s1.x+s1.y)*.5
		var r0:=_p3(axis*t0+v*m0,eave+rise*smoothstep(0.,2.,s0.y-s0.x))
		var r1:=_p3(axis*t1+v*m1,eave+rise*smoothstep(0.,2.,s1.y-s1.x))
		for side in [0,1]:
			var a:=_p3(axis*t0+v*s0[side],eave);var b:=_p3(axis*t1+v*s1[side],eave)
			_metal_face(a,b,r1,axis);_metal_face(a,r1,r0,axis)
		if i==0 or i==levels.size()-2:
			var t:=t0 if i==0 else t1;var sec:=s0 if i==0 else s1;var peak:=r0 if i==0 else r1
			var a:=_p3(axis*t+v*sec.x,eave);var b:=_p3(axis*t+v*sec.y,eave);var n:=Vector3(axis.x,0,axis.y)*(-1. if i==0 else 1.)
			_tri("landmark_stone",a,b,peak,n,Vector2.ZERO,Vector2(a.distance_to(b),0),Vector2(a.distance_to(b)*.5,rise),true)
func _hip(poly:PackedVector2Array,eave:float,rise:float,axis:Vector2)->void:
	if poly.size()<3:return
	var center:=Vector2.ZERO
	for q in poly:center+=q
	center/=float(poly.size())
	for i in poly.size():
		_metal_face(_p3(poly[i],eave),_p3(poly[(i+1)%poly.size()],eave),_p3(center,eave+rise),axis)
func _landmark_eave(q:Vector2,axis:Vector2,high:float)->float:
	var x:=q.dot(_axis_frame(axis))
	return high-2.95 if x>=7.8 else (high-1.6 if x>=2.0 else high)
func _landmark_roofs(poly:PackedVector2Array,axis:Vector2,eave:float)->void:
	var across:=_axis_frame(axis)
	for core in _half_clip(poly,across,2.0,false):_station_gable(core,axis,eave,3.55)
	for wing in _half_clip(poly,across,-.8,true):
		for cross in _half_clip(wing,across,8.0,false):_station_gable(cross,across,eave-1.6,3.15)
	for bay in _half_clip(poly,across,7.8,true):_hip(bay,eave-2.95,2.40,across)
	# Slender photographed belfry and spire, seated on authored ridge.
	var p:=axis*3.0+across*(-6.4);var y:=eave+3.45
	_box("timber",_p3(p,y+.18),Vector3(1.15,.42,1.15),Vector3.RIGHT,Vector3.BACK,true)
	for x in [-1,1]:
		for z in [-1,1]:_box("timber",_p3(p+Vector2(x,z)*.39,y+.95),Vector3(.14,1.55,.14),Vector3.RIGHT,Vector3.BACK,true)
	_box("timber",_p3(p,y+1.67),Vector3(1.05,.18,1.05),Vector3.RIGHT,Vector3.BACK,true)
	var oct:=PackedVector2Array()
	for i in 8:oct.append(p+Vector2(cos(float(i)*TAU/8.),sin(float(i)*TAU/8.))*.76)
	_hip(oct,y+1.72,1.95,axis)
	_box("iron",_p3(p,y+3.82),Vector3(.035,.38,.035),Vector3.RIGHT,Vector3.BACK,true)
	_box("iron",_p3(p,y+3.96),Vector3(.39,.035,.035),Vector3.RIGHT,Vector3.BACK)
func _window(p:Vector3,right:Vector3,normal:Vector3,w:float,h:float,shutters:bool)->void:
	_box("frame",p+normal*.045,Vector3(w+.14,h+.14,.12),right,normal)
	_box("window",p+normal*.116,Vector3(w,h,.035),right,normal)
	_box("frame",p+normal*.145,Vector3(.048,h,.035),right,normal)
	_box("frame",p+normal*.145,Vector3(w,.048,.035),right,normal)
	_box("stone",p-Vector3.UP*(h*.5+.09)+normal*.12,Vector3(w+.29,.11,.29),right,normal)
	if shutters:
		for sign_v in [-1,1]:_box("shutter",p+right*float(sign_v)*(w*.77+.09)+normal*.065,Vector3(w*.42,h+.09,.10),right,normal)
# Window reveals are visible facade trim only, never additional invisible
# physics. Glass lies behind the projecting stone rim and timber sash.
func _landmark_window(p:Vector3,right:Vector3,normal:Vector3,w:float,h:float,shutters:bool,bay:bool,style:int)->void:
	var glass:String=["window_blue","window_gray","window_warm"][style%3]
	var shutter: String="shutter_worn" if style%3==0 else "shutter_dark"
	var rim:=.105 if bay else .075
	_box("reveal",p+normal*.019,Vector3(w+rim*2.,h+rim*2.,.035),right,normal)
	_box(glass,p+normal*.044,Vector3(w-.11,h-.11,.024),right,normal)
	for side in [-1,1]:
		_box("frame",p+right*float(side)*(w*.5-.026)+normal*.078,Vector3(.058,h,.067),right,normal)
		_box("frame",p+Vector3.UP*float(side)*(h*.5-.026)+normal*.078,Vector3(w,.058,.067),right,normal)
		_box("trim_stone",p+right*float(side)*(w*.5+rim*.45)+normal*.082,Vector3(rim,h+rim*2.,.09),right,normal)
	_box("frame",p+normal*.087,Vector3(.044,h-.11,.045),right,normal)
	_box("frame",p+Vector3.UP*(.12 if bay else -.03)+normal*.087,Vector3(w-.12,.044,.045),right,normal)
	_box("trim_stone",p+Vector3.UP*(h*.5+.095)+normal*.09,Vector3(w+.20,.115,.14),right,normal)
	_box("trim_stone",p-Vector3.UP*(h*.5+.082)+normal*.10,Vector3(w+.27,.12,.20),right,normal)
	if shutters:
		for side in [-1,1]:
			var width:=w*(.36+float((style+side+2)%3)*.035)
			var pos:=p+right*float(side)*(w*.5+width*.5+.12)+normal*.074
			_box(shutter,pos,Vector3(width,h+.06,.06),right,normal)
			for k in [0,1]:_box("frame",pos+Vector3.UP*(-h*.32+float(k)*h*.64)+normal*.035,Vector3(width,.042,.024),right,normal)
func _hut_window(p:Vector3,right:Vector3,normal:Vector3,w:float,h:float,style:int,rich:bool)->void:
	var glass:String=["window_blue","window_gray","window_warm"][posmod(style,3)]
	if not rich:
		# Same five boxes as the prior ordinary window. Far/Web detail
		# keeps its original triangle budget and muted glazing variation.
		_box("frame",p+normal*.045,Vector3(w+.14,h+.14,.12),right,normal)
		_box(glass,p+normal*.116,Vector3(w,h,.035),right,normal)
		_box("frame",p+normal*.145,Vector3(.048,h,.035),right,normal)
		_box("frame",p+normal*.145,Vector3(w,.048,.035),right,normal)
		_box("stone",p-Vector3.UP*(h*.5+.09)+normal*.12,Vector3(w+.29,.11,.29),right,normal)
		return
	# Separate narrow reveal, sash and real 7cm-deep visual pane. The
	# surrounding original wall remains the actual collision surface.
	_box("reveal",p+normal*.015,Vector3(w+.11,h+.11,.030),right,normal)
	_box(glass,p+normal*.038,Vector3(w-.09,h-.09,.021),right,normal)
	for side in [-1,1]:
		_box("frame",p+right*float(side)*(w*.5-.024)+normal*.082,Vector3(.060,h+.02,.076),right,normal)
		_box("frame",p+Vector3.UP*float(side)*(h*.5-.024)+normal*.082,Vector3(w-.08,.060,.076),right,normal)
	_box("frame",p+normal*.077,Vector3(.040,h-.08,.045),right,normal)
	_box("frame",p+normal*.077,Vector3(w-.08,.040,.045),right,normal)
	_box("stone",p-Vector3.UP*(h*.5+.09)+normal*.10,Vector3(w+.25,.11,.23),right,normal)
func build(body:StaticBody3D,poly:PackedVector2Array,base_heights:PackedFloat32Array,ridge:Vector2,id:int,use:String,area:float)->Dictionary:
	configure();builders.clear();solids.clear()
	var main:=id==1015228;var companion:=id==1014958;var tiny:=area<45.0;var eave:=8.8 if main else (5.8 if companion else (2.9 if tiny else clampf(3.2+sqrt(area)*.13,3.8,6.6)))
	var highest:=-INF
	for y in base_heights:highest=maxf(highest,y)
	eave=maxf(eave,highest+2.4)
	var rise:=4.25 if main else (3.15 if companion else clampf(sqrt(area)*.12,.85,3.5));var role:="stone" if main or companion or use!="residential" else "plaster"
	var hut_craft:=craft and not main and not companion
	var roof_role:="roof"
	var rich_windows:=hut_craft and not craft_web_budget and area<=240.
	if hut_craft:
		_craft_materials()
		# Authored typologies, not recorded source facade types. Use and
		# footprint area are geographic inputs; coloring is deterministic.
		role="hut_wood" if use=="agriculture" or (use=="commerceAndServices" and area<95. and posmod(id,3)==0) else ("hut_plaster" if use=="residential" else "hut_masonry")
		roof_role="metal_roof" if area<95. and posmod(id,4)==0 else ("hut_slate_gray" if posmod(id,2)==0 else "hut_slate_warm")
	var clockwise:=Geometry2D.is_polygon_clockwise(poly)
	var landmark_axis:=Vector2(.52,-.854).normalized()
	if main:role="landmark_stone"
	for i in poly.size():
		var j:=(i+1)%poly.size();var a:Vector2=poly[i];var b:Vector2=poly[j];var d:=b-a;var length:=d.length()
		if length<.05:continue
		var right:=Vector3(d.x,0,d.y).normalized();var outward:=Vector3(d.y,0,-d.x).normalized()*(1.0 if not clockwise else -1.0)
		var cuts:Array[float]=[0.,1.]
		if main:
			var ax:=_axis_frame(landmark_axis);var aa:=a.dot(ax);var bb:=b.dot(ax)
			if absf(bb-aa)>.001:
				for level in [2.,7.8]:
					var t:float=(level-aa)/(bb-aa)
					if t>.002 and t<.998:cuts.append(t)
			cuts.sort()
		for k in cuts.size()-1:
			var t0:=cuts[k];var t1:=cuts[k+1];var q0:=a.lerp(b,t0);var q1:=a.lerp(b,t1)
			var top:=_landmark_eave((q0+q1)*.5,landmark_axis,eave) if main else eave
			if hut_craft:
				_craft_wall(q0,q1,lerpf(base_heights[i],base_heights[j],t0),lerpf(base_heights[i],base_heights[j],t1),top,outward,role)
			else:
				_quad(role,_p3(q0,lerpf(base_heights[i],base_heights[j],t0)-.24),_p3(q1,lerpf(base_heights[i],base_heights[j],t1)-.24),_p3(q1,top),_p3(q0,top),outward,q0.distance_to(q1),top-minf(base_heights[i],base_heights[j]),true)
		if not hut_craft and not main and not companion and length>4.0:
			var plinth:=minf(.75,eave*.22);_quad("stone",_p3(a,base_heights[i]-.21),_p3(b,base_heights[j]-.21),_p3(b,plinth),_p3(a,plinth),outward,length,plinth-minf(base_heights[i],base_heights[j]))
	if main:_landmark_roofs(poly,landmark_axis,eave)
	else:_gable(poly,ridge,eave,rise,role,roof_role,hut_craft)
	# Structural chimneys on actual main roof; no building-related scoring.
	if main:
		_box("landmark_stone",Vector3(-3.1,eave+rise*.65,5.1),Vector3(.85,2.4,.78),Vector3.RIGHT,Vector3.BACK,true)
		_box("iron",Vector3(-3.1,eave+rise*.65+1.23,5.1),Vector3(1.04,.18,1.0),Vector3.RIGHT,Vector3.BACK,true)
		_box("landmark_stone",Vector3(4.0,eave+rise*.64,-8.0),Vector3(.75,2.2,.72),Vector3.RIGHT,Vector3.BACK,true)
	var shell:=_finish(body,"MappedFootprintExterior",3500.0)
	var collision:=ConcavePolygonShape3D.new();collision.set_faces(solids);collision.backface_collision=true
	var cs:=CollisionShape3D.new();cs.name="ExactAuthoredExteriorCollider";cs.shape=collision;body.add_child(cs)
	var window_count:=0;var floors:=3 if main else (2 if eave>4.4 else 1)
	for i in poly.size():
		var j:=(i+1)%poly.size();var a:Vector2=poly[i];var b:Vector2=poly[j];var d:=b-a;var length:=d.length()
		if length<2.1:continue
		var right:=Vector3(d.x,0,d.y).normalized();var outward:=Vector3(d.y,0,-d.x).normalized()*(1.0 if not clockwise else -1.0)
		var cnt:=maxi(1,floori(length/(3.0 if main else 3.5)))
		for k in cnt:
			var t:=(float(k)+.5)/float(cnt);var q:=a.lerp(b,t);var ground:=lerpf(base_heights[i],base_heights[j],t)
			for floor_id in floors:
				var y:=1.65+float(floor_id)*(2.55 if main else 2.45)
				var top:=_landmark_eave(q,landmark_axis,eave) if main else eave
				if y-.65<ground+.16 or y+.65>top-.35:continue
				var bay:=main and q.dot(_axis_frame(landmark_axis))>=7.8
				if main and floor_id==0 and (i+k)%3==1 and not bay:continue
				var ww:=1.25 if bay else (.73+float((i*3+k+floor_id)%4)*.085 if main else .92)
				var hh:=1.46 if bay else (1.11 if floor_id>0 else .92)
				if main:_landmark_window(_p3(q,y),right,outward,ww,hh,not bay and floor_id>0 and (i+k)%4!=0,bay,(i*17+k*5+floor_id*3)%11)
				elif hut_craft:
					if use=="agriculture":
						ww*=.67;hh*=.76
					elif use=="residential":
						ww*=1.08
					elif floor_id==0 and area<45.0:
						ww*=.85;hh*=.85
					_hut_window(_p3(q,y),right,outward,ww,hh,id+i*17+k*5+floor_id*3,rich_windows)
				else:_window(_p3(q,y),right,outward,ww,hh,companion)
				window_count+=1
		if length>4.0 and i%3==0:
			var q:=a.lerp(b,.30);var gy:=lerpf(base_heights[i],base_heights[j],.30)
			if gy+2.35<eave:
				_box("timber",_p3(q,gy+1.05)+outward*.12,Vector3(1.31,2.1,.14),right,outward)
				if rich_windows:
					for side in [-1,1]:_box("frame",_p3(q,gy+1.05)+right*float(side)*.70+outward*.105,Vector3(.105,2.16,.11),right,outward)
					_box("trim_stone",_p3(q,gy+2.18)+outward*.09,Vector3(1.52,.14,.15),right,outward)
		# Weathered eave fascia runs just below actual roof envelope.
		if not main:
			_box("timber" if hut_craft and role=="hut_wood" else "iron",_p3(a.lerp(b,.5),eave-.06)+outward*.045,Vector3(length,.13,.11),right,outward)
			if rich_windows and role=="hut_wood":
				var brackets:=mini(6,maxi(0,floori(length/1.6)-1))
				for br in brackets:
					var q:=a.lerp(b,float(br+1)/float(brackets+1))
					_box("timber",_p3(q,eave-.21)+outward*.04,Vector3(.105,.26,.12),right,outward)
		else:
			var top:=_landmark_eave(a.lerp(b,.5),landmark_axis,eave)
			_box("timber",_p3(a.lerp(b,.5),top-.10)+outward*.065,Vector3(length,.24,.14),right,outward)
			if length>5.0:
				# Actual wall break rhythm: slender rain pipe and dark base
				# coping seated on architecturally meaningful source corners.
				var q:=a.lerp(b,.065);var low:=lerpf(base_heights[i],base_heights[j],.065)+.2
				_box("iron",_p3(q,(top+low)*.5)+outward*.10,Vector3(.08,maxf(.15,top-low-.22),.09),right,outward)
				for k in 3:_box("frame",_p3(q,lerpf(low,top,float(k+1)/4.))+outward*.10,Vector3(.16,.045,.12),right,outward)
	var detail:=_finish(body,"AuthoredFacadeWindowsTrim",330.0)
	return {"shell_triangles":shell,"collider_triangles":solids.size()/3,"detail_triangles":detail,"windows":window_count,"authored_eave_m":eave,"authored_rise_m":rise,"landmark_joined_gables":main,"landmark_oriel":main,"landmark_belfry":main}
