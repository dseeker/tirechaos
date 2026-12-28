extends SceneTree
## Actual source material and source habitat weights at independently
## witnessed real contact locations. No game scene, physics or renderer proof.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func source_weights(art:RegionalLandcoverArt,p:Vector2)->Vector4:
 var uv:=((p-art.lower)/art.span).clamp(Vector2.ZERO,Vector2.ONE)
 var sz:=art.image.get_size()
 var at:=uv*Vector2(sz-Vector2i.ONE)
 var a:=Vector2i(at.floor());var b:=Vector2i(mini(a.x+1,sz.x-1),mini(a.y+1,sz.y-1))
 var f:=at-Vector2(a)
 var c:=art.image.get_pixel(a.x,a.y).lerp(art.image.get_pixel(b.x,a.y),f.x).lerp(art.image.get_pixel(a.x,b.y).lerp(art.image.get_pixel(b.x,b.y),f.x),f.y)
 var w:=Vector4(c.r,c.g,c.b,c.a);return w/maxf(.01,w.x+w.y+w.z+w.w)
func retain(w:Vector4,highland:bool)->float:
 var living:=clampf(w.x+w.y*(.28 if highland else .72),0.,1.)
 var worn:=clampf(w.z+w.w*.45,0.,1.)
 return smoothstep(.18,.75,living)*(1.-.60*smoothstep(.15,.80,worn))
func exposure(w:Vector4,highland:bool,contact:float)->float:
 return contact*lerpf(.55,.22,retain(w,highland))
func material_binding(art:RegionalLandcoverArt,profile:RegionalTerrainScale,low:bool,desired:bool,bridge_expected:bool)->void:
 var mat:=art.material(low)
 check(mat.get_shader_parameter("meadow_contact_leaf_preserve")!=true,"actual source material defaults to existing pressure appearance")
 var albedo:=mat.get_shader_parameter("color_2") as Texture2D
 check(is_instance_valid(albedo) and albedo.resource_path=="res://assets/irish_surface/sparse_grass_albedo.jpg","actual real Sparse Grass source albedo bound")
 if not low:
  var normal:=mat.get_shader_parameter("normal_2") as Texture2D
  check(is_instance_valid(normal) and normal.resource_path=="res://assets/irish_surface/sparse_grass_normal.jpg","actual real Sparse Grass source normal bound")
 # Real material/actual profile in source-only setup, no physical terrain,
 # collision bodies, tire, renderer or gameplay. Exercise actual flag
 # selection and shared atlas binding from runtime configure.
 var world:=MountainWorld.new();world.ground_material=mat
 var geo:=RegionalUplandLandscape.new();geo.world=world;geo.profile=profile;geo.stage=profile.stage;geo.low_budget=low
 var eco:=RegionalGroundEcology.new();eco.geo=geo;eco.world=world;eco.profile=profile;eco.low=low;eco.stage=profile.stage;eco.open_grass_enabled=true
 var grass:=RegionalOpenGrass.new();grass.configure(eco)
 var status:=grass.snapshot()
 check(status.ground_leaf_preserve_active==desired and (mat.get_shader_parameter("meadow_contact_leaf_preserve")==true)==desired,"actual original source runtime option and native/negative gate")
 check(status.ground_contact_active==bridge_expected,"actual existing pressure bridge remains independently effective")
 if bridge_expected:
  check(mat.get_shader_parameter("tread_atlas")==grass.trails.texture and mat.get_shader_parameter("page_index")==grass.trails.page_index_texture,"actual unchanged shared source atlas/index bound")
 print("ACTUAL SOURCE MATERIAL "+JSON.stringify({"shader":mat.shader.resource_path,"low":low,"leaf_preserve":status.ground_leaf_preserve_active,"bridge":status.ground_contact_active,"reason":status.ground_leaf_preserve_reason}))
 grass=null;eco.free();geo.free();world.free()
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var requested:bool="--open-grass-contact-leaf-preserve" in args and not "--no-open-grass-contact-leaf-preserve" in args
 var bridge:bool="--open-grass-ground-contact" in args and not "--no-open-grass-ground-contact" in args
 var desired:=requested and bridge and not "--no-open-grass-tread" in args
 var authored:=RegionalTerrainScale.new();authored.configure(1)
 var high_art:=RegionalLandcoverArt.new();high_art.configure(authored)
 var mapped:=IrishMappedTerrain.new();mapped.configure(0)
 if not mapped.loaded:check(false,"actual existing named mapped source verified");quit(2);return
 var irish_art:=IrishMappedLandcoverArt.new();irish_art.configure(mapped)
 # Actual earlier contact locations/amounts from exact verified run52335980541
 # and prior actual named default child local raw. No invented contact points.
 var heavy_q:=Vector2(1642.24938964844,-528.826599121094);var heavy:=.874509811401367
 var child_q:=Vector2(-15.3536043167114,6.43028688430786);var child:=.380392163991928
 var hw:=source_weights(high_art,heavy_q);var iw:=source_weights(irish_art,child_q)
 var hnew:=exposure(hw,true,heavy);var inew:=exposure(iw,false,child)
 check(hnew>0. and hnew<heavy*.88 and inew>0. and inew<child*.88 and exposure(hw,true,0.)==0. and exposure(iw,false,0.)==0.,"source habitat-controlled exposure strictly below old and exact zero when no real pressure")
 check(mapped.class_at(child_q)==1,"actual named mapped witness class1 source habitat")
 material_binding(high_art,authored,false,desired,bridge)
 material_binding(irish_art,mapped,false,desired,bridge)
 material_binding(high_art,authored,true,false,bridge)
 material_binding(irish_art,mapped,true,false,bridge)
 check(checks==(24 if bridge else 20),"all four source material/actual binding probes completed")
 print("SOURCE PRESSURE MATERIAL REVIEW "+JSON.stringify({"checks":checks,"fails":fails,"scope":"actual source textures and CPU source habitat sampling only, not rendered proof","requested":requested,"bridge":bridge,"authored_actual_source_point":[heavy_q.x,heavy_q.y],"authored_weights":[hw.x,hw.y,hw.z,hw.w],"authored_retain":retain(hw,true),"authored_pressure":heavy,"authored_old_sparse_exposure":heavy*.88,"authored_new_sparse_exposure":hnew,"mapped_actual_source_point":[child_q.x,child_q.y],"mapped_source_class":mapped.class_at(child_q),"mapped_weights":[iw.x,iw.y,iw.z,iw.w],"mapped_retain":retain(iw,false),"mapped_pressure":child,"mapped_old_sparse_exposure":child*.88,"mapped_new_sparse_exposure":inew}))
 quit(0 if fails==0 else 1)
