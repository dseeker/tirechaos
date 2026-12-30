extends SceneTree
## Actual imported source resource dimensions and raw original provenance.
## QA-only Image decoder; runtime uses imported Texture2D resources exclusively.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var spec:=ExperimentalFeatures.find(&"irish_plush_lush_sward")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.FORWARD_PLUS,"new separate native review default OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_lush_sward",PackedStringArray(["--irish-plush-lush-sward"]),false),"lush cannot activate without plush and fine")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_lush_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-lush-sward"]),false),"lush requires fine")
	check(ExperimentalFeatures.effective_requested(&"irish_plush_lush_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--irish-plush-lush-sward"]),false),"all explicit parent and lush options")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_lush_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--irish-plush-lush-sward","--no-irish-plush-lush-sward"]),false),"explicit lush negative restores exact fine")
	check(not ExperimentalFeatures.effective_requested(&"irish_plush_lush_sward",PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--no-irish-plush-fine-sward","--irish-plush-lush-sward"]),false),"parent fine negative wins")
	check(IrishLushSource.eligible(false,"forward_plus",0,true) and not IrishLushSource.eligible(true,"forward_plus",0,true) and not IrishLushSource.eligible(false,"gl_compatibility",0,true) and not IrishLushSource.eligible(false,"forward_plus",1,true),"native Irish only")
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(IrishLushSource.ROOT+"SOURCE-MANIFEST.json"))
	check(parsed is Dictionary,"exact retained provenance manifest exists")
	if not parsed is Dictionary:quit(1);return
	var m:Dictionary=parsed
	check(m.license=="CC0-1.0" and m.source_assets.size()==2 and m.runtime_files.size()==8 and is_equal_approx(IrishLushSource.METRIC_M,1.4),"exact source license/count/provider floor metric")
	for item:Dictionary in m.runtime_files:
		var path:String=IrishLushSource.ROOT+str(item.path)
		check(FileAccess.get_sha256(path)==str(item.sha256),"actual exact source map bytes "+str(item.path))
		var tex:=IrishLushSource.texture(path)
		check(tex!=null and tex.resource_path==path,"actual imported godot Texture2D identity "+str(item.path))
	var opacity:=Image.load_from_file(IrishLushSource.LEAF_OPACITY)
	check(opacity!=null and opacity.get_size()==Vector2i(1024,1024),"actual original opacity loaded for QA source profile")
	if opacity==null:quit(1);return
	for profile:Array in m.leaf_profiles.profiles:
		check(profile.size()==17,"actual retained 17 source-opacity knots")
		for p:Array in profile:
			var x:int=int(p[0]);var mid:int=roundi(float(p[1]))
			var lo:int=roundi(float(p[1])-float(p[2])+.5);var hi:int=roundi(float(p[1])+float(p[2])-.5)
			check(opacity.get_pixel(x,lo).r>=128./255. and opacity.get_pixel(x,hi).r>=128./255. and opacity.get_pixel(x,mid).r>=128./255.,"actual source opacity at both measured silhouette edges and centre")
	var mesh:=IrishPlushSward.lush_blade_mesh();var arr:Array=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2];var tangents:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
	check(pts.size()==27 and mesh.get_faces().size()==63 and uv.size()==27 and uv2.size()==27 and tangents.size()==108,"actual three source profile blades, 27 vertices and 21 triangles, tangents")
	for leaf in 3:
		var i:=leaf*9
		check(pts[i].y==0. and uv[i]==Vector2(0,0) and uv[i+8]==Vector2(1,.5) and uv2[i].x==float(leaf),"actual longitudinal/transverse source UV and fixed rooted crown")
	check(IrishPlushSward.fine_blade_mesh().get_faces().size()==45 and IrishPlushSward.blade_mesh().get_faces().size()==15,"both previous appearance meshes unchanged")
	print("IRISH LUSH SOURCE ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
