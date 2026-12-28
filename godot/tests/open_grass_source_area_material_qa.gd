extends SceneTree
## Actual headless source material binding/negative checks, no game/renderer.
func _initialize()->void:call_deferred("run")
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var leaf_expected:bool="--open-grass-leaf-albedo" in args and not "--no-open-grass-leaf-albedo" in args
 var natural_expected:bool=leaf_expected and "--open-grass-natural-form" in args and not "--no-open-grass-natural-form" in args
 var expected:bool=leaf_expected and not natural_expected and "--open-grass-source-area-transition" in args and not "--no-open-grass-source-area-transition" in args and not "--no-open-grass-tread" in args and not "--legacy-ground-stream" in args
 var ok:=true;var rows:Array[Dictionary]=[]
 for low:bool in [false,true]:
  var world:=MountainWorld.new();var profile:=RegionalTerrainScale.new();profile.configure(1);world.regional_profile=profile
  var geo:=RegionalUplandLandscape.new();geo.world=world;geo.profile=profile;geo.stage=1
  var eco:=RegionalGroundEcology.new();eco.world=world;eco.profile=profile;eco.geo=geo;eco.stage=1;eco.low=low;eco.open_grass_enabled=true;eco.stable_stream=true
  var grass:=RegionalOpenGrass.new();grass.configure(eco)
  var active:=grass.source_area_transition_active and bool(grass.material.get_shader_parameter("source_area_transition_enabled"))
  var leaf:=is_instance_valid(grass.leaf_albedo) and bool(grass.material.get_shader_parameter("leaf_albedo_enabled"))
  var phash:=HashingContext.new();phash.start(HashingContext.HASH_SHA256);phash.update(grass.trails.image.get_data());var atlas_sha:=phash.finish().hex_encode()
  var ihash:=HashingContext.new();ihash.start(HashingContext.HASH_SHA256);ihash.update(grass.trails.page_index.get_data());var index_sha:=ihash.finish().hex_encode()
  var meshes:Array[Dictionary]=[];grass.append_models(meshes);var triangles:Array[int]=[];var geometry:Array[String]=[]
  for d in meshes:
   var mesh:Mesh=d.near;triangles.append(mesh.get_faces().size()/3);var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(mesh.surface_get_arrays(0)));geometry.append(h.finish().hex_encode())
  var row:={"low":low,"expected":expected,"active":active,"actual_leaf":leaf,"natural_active":grass.natural_form_active,"profile_uniform":bool(grass.material.get_shader_parameter("source_area_low_profile")),"triangles":triangles,"geometry_sha":geometry,"empty_atlas_sha":atlas_sha,"empty_index_sha":index_sha}
  ok=ok and active==expected and leaf==leaf_expected and grass.natural_form_active==natural_expected and row.profile_uniform==low and triangles==([3,3,3] if low else [3,5,5])
  rows.append(row);grass.eco=null;grass.world=null;grass.geo=null;eco.world=null;eco.geo=null;geo.world=null;eco.free();geo.free();world.targets.free();world.debris.free();world.free()
 print("SOURCE AREA MATERIAL QA "+JSON.stringify({"pass":ok,"args":Array(args),"rows":rows}))
 quit(0 if ok else 1)
