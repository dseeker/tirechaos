extends SceneTree
## Actual loaded Schlern original 2.5m DTM and mapped RGB/CIR habitat;
## actual Swiss national 10m DTM and existing authored pond geometry.
## Source fixture only: no complete stage, live target/forest/house occupancy,
## physical gameplay, actual Web renderer or native framebuffer.
func _initialize()->void:call_deferred("run")
func all_scrub(h:DolomiteSurveyHabitat)->Array[Dictionary]:
 var out:Array[Dictionary]=[]
 for key in h.scrub_cells:
  for d in h.scrub_cells[key]:out.append(d)
 return out
func dolomite()->Dictionary:
 var profile:=DolomiteSurveyTerrain.new();profile.configure(2)
 if not profile.loaded or not DolomiteSurveyArt.initialize():return {"pass":false,"reason":"actual source unavailable"}
 var metadata:Variant=JSON.parse_string(FileAccess.get_file_as_string(DolomiteSurveyDenseForest.PATH+"schlern_dense_forest_manifest.json"))
 var atlas:=DolomiteSurveyArt.atlas.duplicate() as Image
 if atlas.has_mipmaps():atlas.clear_mipmaps()
 atlas.convert(Image.FORMAT_RGBA8)
 var hasher:=HashingContext.new();hasher.start(HashingContext.HASH_SHA256);hasher.update(atlas.get_data());var atlas_sha:=hasher.finish().hex_encode()
 var mask_verified:bool=metadata is Dictionary and atlas_sha==str(metadata.habitat_rgba_sha256)
 var world:=MountainWorld.new();world.regional_profile=profile;world.biome=2
 var old:=DolomiteSurveyHabitat.new();old.world=world;old.profile=profile;old.radial=profile
 old.scrub_sources=old._mesh_asset("upland_scrub_near")
 if old.scrub_sources.size()!=2:return {"pass":false,"reason":"actual shrub meshes unavailable"}
 var candidate:=DolomiteSurveyHabitat.new();candidate.world=world;candidate.profile=profile;candidate.radial=profile;candidate.scrub_sources=old.scrub_sources
 # Identical explicit fixture reservations, not a loaded scene occupancy.
 var reserve:Array[Vector3]=[Vector3(-930.,1050.,12.),Vector3(1750.,-380.,9.)]
 old.occupancy.assign(reserve);candidate.occupancy.assign(reserve)
 candidate.scrub_root_mask_requested=true;candidate.scrub_root_mask_active=true
 var args:=PackedStringArray(["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-scrub-root-mask"])
 var allowed:=DolomiteSurveyHabitat.scrub_root_mask_effective(world,args,false)
 var blocked:=not DolomiteSurveyHabitat.scrub_root_mask_effective(world,args+PackedStringArray(["--no-dolomite-survey-scrub-root-mask"]),false) and not DolomiteSurveyHabitat.scrub_root_mask_effective(world,args+PackedStringArray(["--no-dolomite-survey-art"]),false) and not DolomiteSurveyHabitat.scrub_root_mask_effective(world,args,true)
 old._author_alpine_scrub();candidate._author_alpine_scrub()
 var baseline:=all_scrub(old);var retained:=all_scrub(candidate)
 var expected_by_cell:Dictionary={};var violations:Dictionary={"low_green":0,"canopy_over":0,"over_2400":0,"any":0};var examples:Array[Dictionary]=[];var sectors:Dictionary={}
 for key in old.scrub_cells:
  var valid:Array[Dictionary]=[]
  for d in old.scrub_cells[key]:
   var q:Vector2=d.ground;var c:=DolomiteSurveyArt.sample(q);var alt:=profile.absolute_elevation(q.x,q.y)
   var a:=c.g<.52;var b:=c.r>.65;var e:=alt>2400.
   if a:violations.low_green+=1
   if b:violations.canopy_over+=1
   if e:violations.over_2400+=1
   if a or b or e:
    violations.any+=1
    if examples.size()<8:examples.append({"root":[q.x,q.y],"source_green":c.g,"source_canopy":c.r,"actual_alt_m":alt})
   else:
    valid.append(d)
    var sector:=posmod(roundi(atan2(q.x+12.,-q.y)/TAU*8.),8);sectors[sector]=int(sectors.get(sector,0))+1
  if not valid.is_empty():expected_by_cell[key]=valid
 var passed:bool=mask_verified and allowed and blocked and int(violations.any)>0 and retained.size()==baseline.size()-int(violations.any) and expected_by_cell==candidate.scrub_cells and old.occupancy==candidate.occupancy and candidate.scrub_root_mask_evaluated==baseline.size() and candidate.scrub_root_mask_rejected==int(violations.any) and old.plans==candidate.plans
 var out:={"pass":passed,"source_post_count":profile.field.values.size(),"source_dtm_sha":profile.field.manifest.original_float32_le_sha256,"actual_habitat_rgba_sha":atlas_sha,"actual_habitat_hash_verified":mask_verified,"actual_baseline_scrub":baseline.size(),"actual_retained_scrub":retained.size(),"actual_original_occupancy_same":old.occupancy==candidate.occupancy,"old_occupancy_count":old.occupancy.size(),"source_mask_violations":violations,"actual_original_packet_subset_exact":expected_by_cell==candidate.scrub_cells,"all_retained_sectors":sectors,"examples":examples,"option_positive_and_negatives":allowed and blocked}
 old.free();candidate.free();world.targets.free();world.debris.free();world.free();return out
func swiss()->Dictionary:
 var world:=SwissTerrain.new()
 # Exactly the existing build's original authored shallow bed definitions;
 # intentionally skip complete chunk/physics/world build.
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 var landmarks:=SwissLandmarks.new();landmarks.world=world;landmarks._configure_grass()
 if landmarks.grass_mesh==null:return {"pass":false,"reason":"actual grass mesh unavailable"}
 var witnesses:Array[Dictionary]=[];var dry:=true;var native_cap:=SwissLandmarks.GRASS_LIMIT
 var points:Array[Dictionary]=[]
 for site in SwissTerrain.VALLEYS:points.append({"label":site.id,"p":world.local_from_lv95(site.lv95),"pond":-1})
 for i in SwissTerrain.POND_LOCS.size():points.append({"label":"pond_%d"%i,"p":SwissTerrain.POND_LOCS[i],"pond":i})
 points.append({"label":"true_summit","p":SwissTerrain.TRUE_SUMMIT_M,"pond":-1})
 for row in points:
  var p:Vector2=row.p
  landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
  for key in landmarks.grass_pending_cells:
   landmarks._grass_cell(key,native_cap)
   if landmarks.grass_pending_transforms.size()>=native_cap:break
  var bank_count:=0;var wet:=0;var ineligible:=0
  for t in landmarks.grass_pending_transforms:
   var root:Vector3=t.origin+t.basis*landmarks.grass_anchor;var q:=Vector2(root.x,root.z)
   if world.in_lake(q.x,q.y):wet+=1
   if world.surface_kind(q.x,q.y)!="GRASS":ineligible+=1
   if int(row.pond)>=0:
    var radius:float=world.ponds[int(row.pond)].radius
    if absf(q.distance_to(p)-radius)<6.:bank_count+=1
  dry=dry and wet==0 and ineligible==0
  witnesses.append({"site":row.label,"center":[p.x,p.y],"source_alt_m":world.absolute_elevation(p.x,p.y),"source_kind":world.surface_kind(p.x,p.y),"native_planned_roots":landmarks.grass_pending_transforms.size(),"wet_roots":wet,"ineligible_roots":ineligible,"shore_band_roots":bank_count})
 landmarks.free();world.free();return {"pass":dry,"native_cap":native_cap,"published_web_cap":SwissLandmarks.GRASS_WEB_LIMIT,"witnesses":witnesses}
func run()->void:
 var a:=dolomite();var b:=swiss();var ok:bool=a.pass and b.pass
 print("REGIONAL VEGETATION SOURCE COVERAGE "+JSON.stringify({"scope":"actual source masks/terrain and original plan code, no loaded scene/render/physics; explicit fixture clearance only","pass":ok,"dolomite":a,"swiss":b}))
 quit(0 if ok else 1)
