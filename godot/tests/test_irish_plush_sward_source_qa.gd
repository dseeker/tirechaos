extends SceneTree
## Source-only contract; no native pixels, no approval. Actual original
## source photo bytes and authored geometry, plus explicit capability policy.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var spec:=ExperimentalFeatures.find(&"irish_plush_sward")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual registered native default OFF review flag")
	check(IrishPlushSward.eligible(false,"forward_plus",false,0,true),"native High Irish candidate allowed")
	for sample in [[true,"forward_plus",false,0,true],[false,"gl_compatibility",false,0,true],[false,"forward_plus",true,0,true],[false,"forward_plus",false,1,true],[false,"forward_plus",false,0,false]]:
		check(not IrishPlushSward.eligible(bool(sample[0]),str(sample[1]),bool(sample[2]),int(sample[3]),bool(sample[4])),"negative profile remains original")
	check(FileAccess.get_sha256(IrishPlushSward.SOURCE_COLOR)=="0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5","exact existing original source photo")
	var im:=Image.load_from_file(IrishPlushSward.SOURCE_COLOR)
	check(im!=null and im.get_size()==Vector2i(1024,1024),"actual original decoded atlas")
	if im==null or im.get_size()!=Vector2i(1024,1024):quit(1);return
	for rect:Rect2i in [Rect2i(873,322,5,112),Rect2i(771,393,5,62)]:
		var min_a:=1.0;var min_gr:=INF;var min_gb:=INF
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				var c:=im.get_pixel(x,y)
				min_a=minf(min_a,c.a);min_gr=minf(min_gr,c.g/maxf(c.r,.0001));min_gb=minf(min_gb,c.g/maxf(c.b,.0001))
		check(min_a>250.0/255.0 and min_gr>1.05 and min_gb>1.3,"actual isolated photo strip green and opaque every texel")
	var mesh:=IrishPlushSward.blade_mesh()
	var arr:Array=mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
	check(vertices.size()==7 and mesh.get_faces().size()==15 and uv.size()==7,"actual independent blade 7 vertices 5 triangles")
	check(vertices[0].y==0.0 and vertices[1].y==0.0 and vertices[6]==Vector3(0,1,0) and uv[6]==Vector2(.5,1.0),"actual rooted taper blade geometry")
	check(IrishPlushSward.LOAD_M>=IrishPlushSward.FADE_OUT_M+IrishPlushSward.CELL*.707107 and IrishPlushSward.EXIT_M>IrishPlushSward.LOAD_M,"strict world cells resident before fade and retire only outside")
	check(IrishPlushSward.MAX_CELLS*IrishPlushSward.GRID*IrishPlushSward.GRID==103680,"explicit upper blade allocation bound")
	print("IRISH PLUSH SOURCE ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
