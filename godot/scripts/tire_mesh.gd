class_name TireMesh
extends RefCounted

# Watertight indexed elliptical torus. Axis is Z, with no duplicated seam
# vertices. UVs are deliberately omitted: the rubber shader is procedural.
static func build(radius: float, width: float, rings: int = 72, sides: int = 20) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var radial_depth := radius * 0.27
	var center_radius := radius - radial_depth
	var half_width := width * 0.5
	for i in rings:
		var theta := TAU * float(i) / float(rings)
		var radial := Vector3(cos(theta), sin(theta), 0.0)
		for j in sides:
			var phi := TAU * float(j) / float(sides)
			vertices.append(radial * (center_radius + radial_depth * cos(phi)) + Vector3.BACK * half_width * sin(phi))
			normals.append((radial * (cos(phi) / radial_depth) + Vector3.BACK * (sin(phi) / half_width)).normalized())
	for i in rings:
		for j in sides:
			var a := i * sides + j
			var b := ((i + 1) % rings) * sides + j
			var c := ((i + 1) % rings) * sides + (j + 1) % sides
			var d := i * sides + (j + 1) % sides
			# Godot uses clockwise winding from outside.
			indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# A solid rubber carcass, not a tube: each revolution follows the OUTSIDE
# sidewall/crown and returns along the hollow inner liner. The two bead lips
# bound a large open bore, and the crown has a finite wall thickness.
static func build_carcass(radius: float, width: float, tread: float, rings: int=192) -> ArrayMesh:
	# Cross-section in normalized radius and axial width, CCW from the crown.
	var profile: Array[Vector2]=[
		Vector2(1.0,0.0),Vector2(1.0,0.13),Vector2(0.995,0.26),
		Vector2(0.981,0.35),Vector2(0.948,0.43),Vector2(0.89,0.49),
		Vector2(0.81,0.51),Vector2(0.73,0.49),Vector2(0.64,0.43),
		Vector2(0.585,0.385),Vector2(0.568,0.35),Vector2(0.574,0.315),
		Vector2(0.605,0.30),Vector2(0.654,0.355),Vector2(0.74,0.408),
		Vector2(0.81,0.424),Vector2(0.87,0.407),Vector2(0.914,0.35),
		Vector2(0.937,0.25),Vector2(0.945,0.13),Vector2(0.946,0.0)]
	for j in range(profile.size()-2,0,-1):
		profile.append(Vector2(profile[j].x,-profile[j].y))
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var sides:=profile.size()
	for i in rings:
		var theta:=TAU*float(i)/float(rings)
		var radial:=Vector3(cos(theta),sin(theta),0)
		for j in sides:
			var p:=profile[j]
			var prev:=profile[posmod(j-1,sides)]
			var next:=profile[(j+1)%sides]
			var tangent:=Vector2((next.x-prev.x)*radius,(next.y-prev.y)*width)
			var n:=Vector2(tangent.y,-tangent.x).normalized()
			var exterior:=j<=11 or j>=sides-11
			var crown:=smoothstep(0.91,0.99,p.x) if exterior else 0.0
			var relief:=0.005*clampf(tread,0,1)*crown*smoothstep(0.70,0.98,absf(sin(theta*26.0+absf(p.y)*12.0)))
			vertices.append(radial*(p.x*radius-relief)+Vector3.BACK*p.y*width)
			normals.append((radial*n.x+Vector3.BACK*n.y).normalized())
			colors.append(Color(crown,1.0-crown if exterior else 0.0,0.0 if exterior else 1.0,1.0))
	for i in rings:
		for j in sides:
			var a:=i*sides+j
			var b:=((i+1)%rings)*sides+j
			var c:=((i+1)%rings)*sides+(j+1)%sides
			var d:=i*sides+(j+1)%sides
			indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# Hero-only higher density shell. Angle / cross-section sample the continuous
# reprojected scan's height map. No UV seam vertex duplication; low-poly crowd
# meshes and the experimental soft torus still use their original builders.
static var _hero_cache: Dictionary={}
static var _tread_height: Image

static func build_hero_carcass(radius:float,width:float,tread:float,rings:int=640) -> ArrayMesh:
	var cache_key: String="%.5f/%.5f/%.4f/%d"%[radius,width,tread,rings]
	if _hero_cache.has(cache_key): return _hero_cache[cache_key]
	if _tread_height==null:
		var texture:Texture2D=load("res://assets/tires/tire_tread_height.png")
		_tread_height=texture.get_image()
		if _tread_height.is_compressed(): _tread_height.decompress()
	var base: Array[Vector2]=[
		Vector2(1.0,0.0),Vector2(1.0,0.13),Vector2(0.995,0.26),
		Vector2(0.981,0.35),Vector2(0.948,0.43),Vector2(0.89,0.49),
		Vector2(0.81,0.51),Vector2(0.73,0.49),Vector2(0.64,0.43),
		Vector2(0.585,0.385),Vector2(0.568,0.35),Vector2(0.574,0.315),
		Vector2(0.605,0.30),Vector2(0.654,0.355),Vector2(0.74,0.408),
		Vector2(0.81,0.424),Vector2(0.87,0.407),Vector2(0.914,0.35),
		Vector2(0.937,0.25),Vector2(0.945,0.13),Vector2(0.946,0.0)]
	var profile: Array[Vector2]=[]
	var is_outer: Array[bool]=[]
	for j in base.size()-1:
		var n:=ceili(absf(base[j+1].y-base[j].y)/0.014) if j<5 else (2 if j<10 else 1)
		n=maxi(n,1)
		for k in n:
			profile.append(base[j].lerp(base[j+1],float(k)/n))
			is_outer.append(j<=11)
	profile.append(base.back())
	is_outer.append(false)
	for j in range(profile.size()-2,0,-1):
		profile.append(Vector2(profile[j].x,-profile[j].y))
		is_outer.append(is_outer[j])
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var sides:=profile.size()
	vertices.resize(rings*sides)
	normals.resize(rings*sides)
	colors.resize(rings*sides)
	for i in rings:
		var u:=float(i)/rings
		var theta:=TAU*u
		var radial:=Vector3(cos(theta),sin(theta),0)
		for j in sides:
			var p:=profile[j]
			var exterior:=is_outer[j]
			var crown:=smoothstep(0.86,0.99,p.x) if exterior else 0.0
			var relief:=0.0
			if tread>0 and crown>0.0:
				if tread<=1.35:
					var ax:=clampf(p.y+0.5,0.0,1.0)
					var height:=_sample_scan_height(u,ax)
					# Worn actual tread recess, bounded well below crown rubber
					# wall thickness. 6 mm nominal depth for the standard.
					relief=0.006*(radius/0.4)*minf(tread,1.15)*crown*(1.0-height)
				else:
					# Chunkier bespoke off-road lugs on tractor / monster...
					var block:=smoothstep(0.64,0.92,absf(sin(theta*19.0+absf(p.y)*10.0)))
					var channels:=smoothstep(0.80,0.96,absf(sin(p.y*18.0)))
					relief=0.010*(radius/0.4)*minf(tread,1.8)*crown*maxf(block,channels*0.9)
			var k:=i*sides+j
			vertices[k]=radial*(p.x*radius-relief)+Vector3.BACK*p.y*width
			colors[k]=Color(crown,1.0-crown if exterior else 0.0,0.0 if exterior else 1.0,1.0)
	for i in rings:
		for j in sides:
			var a:=i*sides+j
			var b:=((i+1)%rings)*sides+j
			var c:=((i+1)%rings)*sides+(j+1)%sides
			var d:=i*sides+(j+1)%sides
			indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
			# Geometric derivatives include the scanned groove relief, not
			# just a normal map painted on a smooth meridian.
			var along:=vertices[b]-vertices[posmod(i-1,rings)*sides+j]
			var across:=vertices[d]-vertices[i*sides+posmod(j-1,sides)]
			normals[a]=along.cross(across).normalized()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Keep bounded cache. Size powerups use a new key and do not accumulate
	# meshes indefinitely; no high-detail geometry is created per physics tick.
	if _hero_cache.size()>=26: _hero_cache.erase(_hero_cache.keys()[0])
	_hero_cache[cache_key]=mesh
	return mesh

static func _sample_scan_height(u:float,v:float) -> float:
	var w:=_tread_height.get_width()
	var h:=_tread_height.get_height()
	var px:=fposmod(u,1.0)*w-0.5
	var py:=clampf(v,0.0,1.0)*h-0.5
	var x0:=floori(px)
	var y0:=clampi(floori(py),0,h-1)
	var x1:=posmod(x0+1,w)
	var y1:=mini(y0+1,h-1)
	var a:=lerpf(_tread_height.get_pixel(posmod(x0,w),y0).r,_tread_height.get_pixel(x1,y0).r,fposmod(px,1.0))
	var b:=lerpf(_tread_height.get_pixel(posmod(x0,w),y1).r,_tread_height.get_pixel(x1,y1).r,fposmod(px,1.0))
	return lerpf(a,b,clampf(py-y0,0.0,1.0))
