extends RefCounted
## Original brand-free rental/maintenance silhouettes dimensioned using
## manufacturer reference sizes, not replicas/downloaded product meshes.
## Existing documented CC0 PBR maps. All actual physical pieces have a
## matching bounded primitive/hull, approximate assembly mass and COM.
const IDS:PackedStringArray=["ski_boots","trail_poles","snow_shovel_rack","ski_tuning_bench"]
const KG:Dictionary={"ski_boots":4.0,"trail_poles":4.3,"snow_shovel_rack":7.7,"ski_tuning_bench":18.0}
static var materials:Dictionary={}
static var cache:Dictionary={}

static func _mat(role:String)->StandardMaterial3D:
	if materials.has(role):return materials[role]
	var m:StandardMaterial3D
	match role:
		"wood":m=RegionalTargetCatalog.material("wood").duplicate()
		"metal":
			m=RegionalTargetCatalog.material("metal").duplicate()
			m.albedo_color=Color(.73,.76,.80);m.roughness=.72;m.metallic=.55;m.normal_scale=.45
		"rubber":
			m=StandardMaterial3D.new();m.albedo_color=Color(.38,.38,.37);m.roughness=.90
			m.albedo_texture=load("res://assets/tires/tire_scan_color.jpg")
			m.normal_texture=load("res://assets/tires/tire_scan_normal.png");m.normal_enabled=true;m.normal_scale=.32
			m.roughness_texture=load("res://assets/tires/tire_scan_arm.jpg");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			# Crown-only tiny crop avoids sidewall decoration.
			m.uv1_scale=Vector3(.065,.065,1);m.uv1_offset=Vector3(.42,.46,0)
		_:
			# Brand-free molded polyurethane / coated tool color. Existing
			# licensed fine normal map at low amplitude, never metallic shell.
			m=StandardMaterial3D.new();m.albedo_color=Color("#415d72") if role=="shell" else (Color("#35434a") if role=="cuff" else Color("#365c68"))
			m.normal_enabled=true;m.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg");m.normal_scale=.14
			m.roughness=.63;m.metallic=0.
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials[role]=m
	return m

static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2,center:Vector3)->void:
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.dot((a+b+c)/3.-center)<0.:
		var v:=b;b=c;c=v;var u:=ub;ub=uc;uc=u;n=-n
	for row in [[a,ua],[b,ub],[c,uc]]:
		st.set_normal(n);st.set_uv(row[1]);st.add_vertex(row[0])

# Ring loft from measured component dimensions, flattened sole/toe when
# requested. Convex pieces avoid filling the space between both boots.
static func _loft(rings:Array[Dictionary],vertical:bool,flatten:bool)->ArrayMesh:
	const SIDES:=20
	var vertices:Array[PackedVector3Array]=[];var center:=Vector3.ZERO
	for ring in rings:
		var p:Vector3=ring.center;var r:Vector2=ring.r
		var arr:=PackedVector3Array()
		for i in SIDES:
			var a:=TAU*float(i)/SIDES
			var q:=p+Vector3(cos(a)*r.x,0,sin(a)*r.y) if vertical else p+Vector3(cos(a)*r.x,sin(a)*r.y,0)
			if flatten and not vertical:q.y=maxf(q.y,.012)
			arr.append(q)
		center+=p;vertices.append(arr)
	center/=float(rings.size())
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(vertices.size()-1):
		for i in SIDES:
			var j: int=(i+1)%SIDES
			var u:=float(i)/SIDES;var v:=float(j)/SIDES if j>0 else 1.
			var y:=float(row)/float(vertices.size()-1);var y2:=float(row+1)/float(vertices.size()-1)
			_triangle(st,vertices[row][i],vertices[row][j],vertices[row+1][j],Vector2(u,y),Vector2(v,y),Vector2(v,y2),center)
			_triangle(st,vertices[row][i],vertices[row+1][j],vertices[row+1][i],Vector2(u,y),Vector2(v,y2),Vector2(u,y2),center)
	for face in [0,vertices.size()-1]:
		var p:Vector3=rings[face].center
		for i in SIDES:
			var j: int=(i+1)%SIDES
			var ai:=TAU*float(i)/SIDES;var aj:=TAU*float(j)/SIDES
			_triangle(st,p,vertices[face][i],vertices[face][j],Vector2(.5,.5),Vector2(.5,.5)+Vector2(cos(ai),sin(ai))*.5,Vector2(.5,.5)+Vector2(cos(aj),sin(aj))*.5,center)
	st.generate_normals();st.generate_tangents()
	return st.commit()

# Direct actual vertices, not create_convex_shape(simplify=true): the
# latter visibly moves tiny shaft hull bounds by several millimetres.
# Jolt computes the convex hull of these exact finite rendered points.
static func _hull(mesh:Mesh,scale:Vector3)->ConvexPolygonShape3D:
	var points:=PackedVector3Array();var seen:Dictionary={}
	for i in mesh.get_surface_count():
		var vertices:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			var p:=v*scale
			if not p.is_finite() or seen.has(p):continue
			seen[p]=true;points.append(p)
	var shape:=ConvexPolygonShape3D.new();shape.points=points;shape.margin=.001
	return shape

static func _part(b:RegionalTargetCatalog.Builder,mesh:Mesh,at:Vector3,role:String,mass:float,basis:=Basis.IDENTITY)->void:
	var shape:=_hull(mesh,Vector3.ONE)
	b.parts.append({"mesh":mesh,"shape":shape,"scale":Vector3.ONE,"transform":Transform3D(basis,at),"material":_mat(role),"role":role,"mass":mass})

static func _r(c:Vector3,r:Vector2)->Dictionary:return {"center":c,"r":r}

static func _boots(b:RegionalTargetCatalog.Builder)->void:
	# Adult 26/26.5-class sole ~0.31m, cuff shell ~0.33m tall.
	var sole:=_loft([_r(Vector3(0,.026,-.151),Vector2(.037,.013)),_r(Vector3(0,.026,-.10),Vector2(.049,.016)),_r(Vector3(0,.026,.083),Vector2(.054,.016)),_r(Vector3(0,.026,.154),Vector2(.036,.012))],false,true)
	var shell:=_loft([_r(Vector3(0,.071,-.145),Vector2(.035,.045)),_r(Vector3(0,.085,-.10),Vector2(.052,.073)),_r(Vector3(0,.076,-.02),Vector2(.057,.061)),_r(Vector3(0,.059,.11),Vector2(.056,.040)),_r(Vector3(0,.050,.15),Vector2(.032,.025))],false,true)
	var cuff:=_loft([_r(Vector3(0,.105,-.095),Vector2(.042,.047)),_r(Vector3(0,.18,-.087),Vector2(.055,.058)),_r(Vector3(0,.265,-.067),Vector2(.061,.069)),_r(Vector3(0,.328,-.050),Vector2(.063,.064))],true,false)
	for x:float in [-.083,.083]:
		var at:=Vector3(x,0,0)
		_part(b,sole,at,"rubber",.27)
		_part(b,shell,at,"shell",.65)
		_part(b,cuff,at,"cuff",.80)
		# Visible forward buckle/strap bars sized within individual cuff.
		for y:float in [.105,.188,.268]:
			var z:float=.045 if y<.15 else (-.014 if y<.22 else .005)
			b.box(Vector3(x,y,z),Vector3(.056,.014,.026),"metal")
		b.box(Vector3(x,.306,-.002),Vector3(.112,.022,.035),"rubber")

static func _poles(b:RegionalTargetCatalog.Builder)->void:
	# Five ~1.2m aluminum shafts 18mm diameter on a genuinely weighted
	# small stand; base/stand makes up most of the assembly mass.
	b.box(Vector3(0,.055,0),Vector3(.43,.11,.34),"wood")
	b.box(Vector3(0,.125,0),Vector3(.38,.045,.30),"metal")
	for i in 5:
		var x:float=(float(i)-2.)*.072
		var offset:=float(i-2)*.012
		var start:=Vector3(x,.13,-.04);var end:=Vector3(x+offset,1.30,.025)
		b.rod(start,end,.009,"metal",.22)
		b.rod(end-Vector3(0,.15,0),end,.018,"rubber",.5)
		b.cyl(start+Vector3(0,.055,0),Vector3(.060,.010,.060),"rubber")
		b.rod(start+Vector3(0,-.025,0),start+Vector3(0,.04,0),.005,"metal")
	b.rod(Vector3(-.2,.69,0),Vector3(.2,.69,0),.016,"wood")

static func _shovels(b:RegionalTargetCatalog.Builder)->void:
	b.box(Vector3(0,.065,0),Vector3(.83,.13,.34),"wood")
	b.rail(Vector3(-.37,.13,.14),Vector3(-.37,.88,.14),.036,"wood")
	b.rail(Vector3(.37,.13,.14),Vector3(.37,.88,.14),.036,"wood")
	b.rail(Vector3(-.37,.72,.14),Vector3(.37,.72,.14),.037,"wood")
	for x:float in [-.26,0.,.26]:
		# Curved scoop approximated by a tapered center plate and actual
		# narrow angled side lips; 24cm broad, 30cm tall, not a solid block.
		# Use a thin, bevelled real plate; the center supports only its own
		# physical mesh. The side lips are separate matching convex boxes.
		var plate:=_loft([_r(Vector3(0,-.135,0),Vector2(.065,.006)),_r(Vector3(0,-.11,0),Vector2(.092,.008)),_r(Vector3(0,.067,.004),Vector2(.091,.010)),_r(Vector3(0,.135,.009),Vector2(.072,.008))],true,false)
		_part(b,plate,Vector3(x,.29,-.035),"coated",.19,Basis(Vector3.RIGHT,-.12))
		for side:float in [-1.,1.]:
			b.box(Vector3(x+side*.099,.286,-.027),Vector3(.038,.25,.016),"metal",Vector3(-.12,side*.44,0),.35)
		b.rod(Vector3(x,.39,-.035),Vector3(x,.99,-.13),.013,"metal",.28)
		b.rod(Vector3(x-.045,.99,-.13),Vector3(x+.045,.99,-.13),.016,"rubber",.5)
		b.rod(Vector3(x,.99,-.13),Vector3(x,1.055,-.13),.011,"metal",.4)

static func _bench(b:RegionalTargetCatalog.Builder)->void:
	# Narrow waist-high actual work surface, open below. Slender braced
	# frame, two clamps; not a wide wall or solid collider slab.
	b.box(Vector3(0,.815,0),Vector3(1.20,.045,.41),"wood")
	for x:float in [-.50,.50]:
		for z:float in [-.165,.165]:
			var foot:=Vector3(x*1.03,.04,z*1.08);var head:=Vector3(x*.92,.792,z)
			b.rod(foot,head,.021,"metal",.25)
			b.box(foot,Vector3(.066,.035,.065),"rubber")
		b.rod(Vector3(x,.25,-.16),Vector3(x,.74,.15),.015,"metal",.3)
		b.rod(Vector3(x,.25,.16),Vector3(x,.74,-.15),.015,"metal",.3)
	b.rod(Vector3(-.50,.34,.15),Vector3(.50,.34,.15),.017,"metal",.3)
	for x:float in [-.35,.35]:
		b.box(Vector3(x,.864,0),Vector3(.15,.06,.105),"metal")
		b.box(Vector3(x,.912,-.045),Vector3(.14,.047,.045),"rubber")
		b.box(Vector3(x,.912,.045),Vector3(.14,.047,.045),"rubber")
		b.rod(Vector3(x,.87,-.08),Vector3(x,.87,-.15),.013,"metal")
	b.box(Vector3(0,.865,.12),Vector3(.28,.034,.14),"wood")

static func build(id:String)->Array[Dictionary]:
	if cache.has(id):return cache[id]
	if id not in IDS:return []
	var b:=RegionalTargetCatalog.Builder.new()
	match id:
		"ski_boots":_boots(b)
		"trail_poles":_poles(b)
		"snow_shovel_rack":_shovels(b)
		"ski_tuning_bench":_bench(b)
	var out:=b.finish()
	var sum:=0.
	for p in out:
		# Material overrides affect only this optional brand-free family.
		p.material=_mat(p.role)
		if p.shape is ConvexPolygonShape3D:p.shape=_hull(p.mesh,p.scale)
		elif p.shape is BoxShape3D:
			# Never mutate globally cached legacy collision resources.
			var box:=BoxShape3D.new();box.size=p.shape.size;box.margin=.001;p.shape=box
		# Approximate component centroid from its actual bounded geometry;
		# a custom off-center boot shell must not use a zero origin COM.
		var bounds:AABB=p.mesh.get_aabb()
		p.component_center=p.transform*(bounds.get_center()*Vector3(p.scale))
		sum+=float(p.mass)
	for p in out:p.mass=float(p.mass)*float(KG[id])/sum
	cache[id]=out
	return out
