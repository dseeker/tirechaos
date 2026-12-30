extends SceneTree
# Source/geometry contract only, not actual world placement or rendered art.
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var feature:=ExperimentalFeatures.find(&"irish_sward_interstitial_density")
	var full:=PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--irish-plush-lush-sward","--irish-sward-complementary-lod","--irish-sward-interstitial-density"])
	check(feature!=null and not feature.default_on,"independent default OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_interstitial_density",PackedStringArray(["--irish-sward-interstitial-density"]),false),"all upstream feature parents required")
	check(ExperimentalFeatures.effective_requested(&"irish_sward_interstitial_density",full,false),"all explicit feature parents")
	var negative:=full.duplicate();negative.append("--no-irish-sward-interstitial-density")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_interstitial_density",negative,false),"explicit negative wins")
	var parent_negative:=full.duplicate();parent_negative.append("--no-irish-sward-complementary-lod")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_interstitial_density",parent_negative,false),"explicit complementary parent negative wins")
	check(IrishSwardInterstitialLayer.eligible(false,"forward_plus",false,0,true,true,true),"native Irish actual complementary/lush")
	check(not IrishSwardInterstitialLayer.eligible(true,"forward_plus",false,0,true,true,true),"Web blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"gl_compatibility",false,0,true,true,true),"Compatibility blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"forward_plus",true,0,true,true,true),"low quality blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"forward_plus",false,1,true,true,true),"other stage blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"forward_plus",false,0,true,false,true),"actual complementary unavailable blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"forward_plus",false,0,true,true,false),"actual lush unavailable blocked")
	check(not IrishSwardInterstitialLayer.eligible(false,"forward_plus",false,0,false,true,true),"explicit OFF blocked")
	var key:=Vector2i(-3,4)
	var origin:=Vector2(key)*2.
	var base_roots:=PackedVector3Array()
	var parent_slots:Dictionary={}
	for y in [0,2,23]:
		for x in [0,1,7,23]:
			var slot:=Vector2i(x,y)
			var p:=origin+(Vector2(slot)+Vector2(.23,.71))*IrishSwardInterstitialLayer.BASE_STEP
			base_roots.append(Vector3(p.x,17.,p.y));parent_slots[slot]=p
	var planned:=IrishSwardInterstitialLayer.nested_candidates(key,base_roots)
	var repeat:=IrishSwardInterstitialLayer.nested_candidates(key,base_roots)
	check(planned==repeat,"world seed gives same nested positions and custom values")
	check(planned.size()>0 and planned.size()<=base_roots.size()*3,"bounded actual parent slot supplement")
	var occupied:Dictionary={}
	var valid:bool=true
	for d in planned:
		var p:Vector2=d.point
		var parent:Vector2=d.parent
		var slot:Vector2i=d.slot
		var local_origin:Vector2=origin+Vector2(slot)*IrishSwardInterstitialLayer.BASE_STEP
		var old_quadrant:=Vector2i(((parent-local_origin)/IrishSwardInterstitialLayer.HALF_STEP).floor())
		var new_quadrant:=Vector2i(((p-local_origin)/IrishSwardInterstitialLayer.HALF_STEP).floor())
		var index:=Vector4i(slot.x,slot.y,new_quadrant.x,new_quadrant.y)
		valid=valid and parent_slots.has(slot) and parent_slots[slot]==parent and new_quadrant==d.quadrant and new_quadrant!=old_quadrant and not occupied.has(index) and p.distance_to(parent)>=IrishSwardInterstitialLayer.MIN_PARENT_SEPARATION and Rect2(local_origin,Vector2.ONE*IrishSwardInterstitialLayer.BASE_STEP).has_point(p)
		occupied[index]=true
	check(valid and occupied.size()==planned.size(),"supplements occupy only actual parent's other nested quadrants, never replace parent")
	var reversed_roots:=base_roots.duplicate();reversed_roots.reverse()
	var reversed_plan:=IrishSwardInterstitialLayer.nested_candidates(key,reversed_roots)
	var by_slot:Dictionary={}
	for d in planned:by_slot[Vector4i(d.slot.x,d.slot.y,d.quadrant.x,d.quadrant.y)]=d
	var order_valid:bool=reversed_plan.size()==planned.size()
	for d in reversed_plan:
		var index:=Vector4i(d.slot.x,d.slot.y,d.quadrant.x,d.quadrant.y)
		order_valid=order_valid and by_slot.has(index) and by_slot[index]==d
	check(order_valid,"world seed independent of resident iteration order")
	check(IrishSwardInterstitialLayer.nested_candidates(key,PackedVector3Array()).is_empty(),"no accepted parent means no synthetic roots")
	var duplicated:=base_roots.duplicate();duplicated.append(base_roots[0]);duplicated.append(Vector3(origin.x+2.01,17.,origin.y))
	check(IrishSwardInterstitialLayer.nested_candidates(key,duplicated)==planned,"duplicate parent slot and outside world cell cannot create roots")
	check(IrishSwardInterstitialLayer.FADE_START_M<IrishSwardInterstitialLayer.FADE_END_M and IrishSwardInterstitialLayer.FADE_END_M<IrishSwardInterstitialLayer.LOAD_M and IrishSwardInterstitialLayer.LOAD_M<IrishSwardInterstitialLayer.RETIRE_M,"continuous fade before load and retirement bounds")
	check(IrishSwardInterstitialLayer.MAX_ROOTS_PER_CELL==1728 and IrishSwardInterstitialLayer.MAX_ROOTS==89856 and IrishSwardInterstitialLayer.MAX_TRIANGLES==1886976,"explicit worst-case supplemental triangle charge")
	var mesh:=IrishPlushSward.lush_blade_mesh()
	var arrays:Array=mesh.surface_get_arrays(0)
	check(arrays[Mesh.ARRAY_VERTEX].size()==27 and mesh.get_faces().size()/3==21 and arrays[Mesh.ARRAY_TANGENT].size()==108,"same actual original foliage mesh geometry with tangents")
	var shader:=load("res://shaders/irish_plush_lush_interstitial_sward.gdshader") as Shader
	check(shader!=null and "open_grass_contact_lookup.gdshaderinc" in shader.code and "trodden(root.xz)" in shader.code and "smoothstep(1.6,4.8,d)" in shader.code,"actual shared pressure shader and independent close fade")
	for p in IrishLushSource.paths():
		var texture:=IrishLushSource.texture(p)
		check(texture!=null and texture.resource_path==p and texture.get_width()==1024 and texture.get_height()==1024,"exact original licensed asset "+p.get_file())
	print("INTERSTITIAL SOURCE QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
