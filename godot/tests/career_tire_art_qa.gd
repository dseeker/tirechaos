extends SceneTree
const Art=preload("res://scripts/career_tire_art.gd")
var failures:Array[String]=[]
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	if not ok:
		failures.append(label)
		printerr("FAIL: ",label)
func _initialize()->void:
	var refs:=Art.references()
	check(refs.size()==15,"all 15 reference types")
	var tex:Texture2D=load(Art.TREAD_PATH)
	var side:Texture2D=load(Art.SIDE_PATH)
	var image:=tex.get_image()
	var side_image:=side.get_image()
	if image.is_compressed(): image.decompress()
	if side_image.is_compressed(): side_image.decompress()
	check(image.get_height()==3840 and side_image.get_height()==3840,"15 packed bands")
	var tread_hashes:Dictionary={}
	var side_hashes:Dictionary={}
	for i in refs.size():
		var s:Dictionary=refs[i]
		var id:String=s.id
		check(id==Art.LOOK_IDS[i],id+" canonical index")
		var hash:=image.get_region(Rect2i(0,256*i,1536,256)).get_data().hex_encode().sha256_text()
		var shash:=side_image.get_region(Rect2i(0,256*i,1536,256)).get_data().hex_encode().sha256_text()
		check(not tread_hashes.has(hash) and not side_hashes.has(shash),id+" distinct authored tread and sidewall")
		tread_hashes[hash]=true
		side_hashes[shash]=true
		var p:=Art.profile(s)
		var count:int=p.points.size()
		var m:=Art.build(s,128)
		check(m!=null,id+" mesh")
		if m==null: continue
		var a:=m.surface_get_arrays(0)
		var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var cs:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		check(ix.size()==128*count*6 and vs.size()==128*count,id+" closed periodic shell topology")
		var max_r:=0.0
		var min_r:=INF
		var max_w:=0.0
		var outer_count:=0
		var inner_count:=0
		var valid:=true
		for j in vs.size():
			var v:=vs[j]
			var rr:=Vector2(v.x,v.y).length()
			max_r=maxf(max_r,rr)
			min_r=minf(min_r,rr)
			max_w=maxf(max_w,absf(v.z)*2.0)
			valid=valid and v.is_finite() and ns[j].is_finite() and ns[j].length_squared()>.95
			if cs[j].b>.9: inner_count+=1
			else: outer_count+=1
		check(valid,id+" finite geometry normals")
		check(absf(max_r-float(s.radius))<.002,id+" real outer radius")
		check(absf(min_r-float(s.bead_radius))<.0005,id+" real hollow bead opening")
		check(absf(max_w-float(s.width))<.001,id+" real section width")
		check(inner_count>0 and outer_count>0,id+" physical inner liner")
		var min_area:=INF
		for j in range(0,ix.size(),3):
			var e1:=vs[ix[j+1]]-vs[ix[j]]
			var e2:=vs[ix[j+2]]-vs[ix[j]]
			min_area=minf(min_area,e1.cross(e2).length())
		check(min_area>1e-12,id+" nondegenerate indexed triangles")
		var mat:=Art.material(s)
		check(mat.get_shader_parameter("look_index")==i,id+" material linked to class")
		print(id,": vertices=",vs.size()," tri=",ix.size()/3," min_area=",min_area," bore=",min_r*2," OD=",max_r*2," width=",max_w)
	print("CAREER_TIRE_ART ", checks," assertions, ",failures.size()," failures; ",refs.size()," classes")
	quit(0 if failures.is_empty() else 1)
