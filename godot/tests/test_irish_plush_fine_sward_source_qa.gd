extends SceneTree
## Actual decoded source strips and authored three-leaf mesh, not native art acceptance.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var spec:=ExperimentalFeatures.find(&"irish_plush_fine_sward")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.FORWARD_PLUS,"new fine layer native default OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_fine_sward",PackedStringArray(["--irish-plush-fine-sward" ]),false),"fine positive cannot activate without plush source")
	check(ExperimentalFeatures.effective_requested(&"irish_plush_fine_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward" ]),false),"explicit source and fine positive allowed")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_fine_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--no-irish-plush-fine-sward" ]),false),"explicit negative restores first appearance")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_fine_sward",PackedStringArray(["--irish-plush-sward","--no-irish-plush-sward","--irish-plush-fine-sward" ]),false),"explicit parent negative wins")
	check(FileAccess.get_sha256(IrishPlushSward.FINE_SOURCE_COLOR)=="8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2","exact existing CC0 source photo second atlas")
	var im:=Image.load_from_file(IrishPlushSward.FINE_SOURCE_COLOR)
	check(im!=null and im.get_size()==Vector2i(1024,1024),"actual original isolated blade photo decoded")
	if im==null or im.get_size()!=Vector2i(1024,1024):quit(1);return
	for rect:Rect2i in [Rect2i(938,346,5,506),Rect2i(391,451,5,242),Rect2i(159,481,5,279)]:
		var min_a:=1.0;var min_gr:=INF;var min_gb:=INF
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				var c:=im.get_pixel(x,y)
				min_a=minf(min_a,c.a);min_gr=minf(min_gr,c.g/maxf(c.r,.0001));min_gb=minf(min_gb,c.g/maxf(c.b,.0001))
		check(min_a>250.0/255.0 and min_gr>.97 and min_gb>1.20,"all actual narrow source leaf reflectance texels opaque and green")
	var mesh:=IrishPlushSward.fine_blade_mesh();var arr:Array=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var uv2:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
	check(pts.size()==21 and mesh.get_faces().size()==45 and uv2.size()==21,"actual 3 individual ribbons, 21 vertices, 15 triangles")
	var old:=IrishPlushSward.blade_mesh()
	check(old.get_faces().size()==15,"original pilot geometry preserved exactly")
	for leaf in 3:
		var offset:=leaf*7
		check(pts[offset].y==0.0 and pts[offset+1].y==0.0 and pts[offset+6]==Vector3(0,1,0) and uv2[offset].x==float(leaf) and uv2[offset+6].x==float(leaf),"actual rooted distinct leaf ID and taper")
	check(IrishPlushSward.FINE_FADE_START<IrishPlushSward.FADE_IN_M and IrishPlushSward.FINE_FADE_END>IrishPlushSward.FADE_OUT_M and IrishPlushSward.FINE_LOAD_M>IrishPlushSward.FINE_FADE_END+IrishPlushSward.CELL*.707107 and IrishPlushSward.FINE_EXIT_M>IrishPlushSward.FINE_LOAD_M,"broader continuous fade and complete world-cell guard")
	check(IrishPlushSward.FINE_MAX_CELLS*IrishPlushSward.GRID*IrishPlushSward.GRID*IrishPlushSward.FINE_LEAVES==414720,"explicit bounded maximum fine leaves")
	print("IRISH FINE SWARD SOURCE ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
