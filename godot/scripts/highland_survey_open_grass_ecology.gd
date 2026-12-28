class_name HighlandSurveyOpenGrassEcology
extends HighlandSurveyEcology
## Optional blades-only adapter for the actual verified observed Highland
## source. No source shader, terrain/collision/owner map mutation or acquisition.
const FLAG:="--highland-survey-open-grass"
const NEGATIVE:="--no-highland-survey-open-grass"
const LEGACY_ROLE_COUNT:=7
# Visual population budget, separate from actual source likelihood/habitat
# and true contact eligibility. Dense observed meadows need prewarmed rings.
const POPULATION_SCALE:=.60
const EXCLUDED_SOURCE_CLASSES=[-1,0,1,21,22,25,26,27,28,29]
static func selection(owner:MountainWorld,habitat:HighlandSurveyArt,args:PackedStringArray=OS.get_cmdline_user_args())->Dictionary:
 var requested:=FLAG in args and NEGATIVE not in args
 var out:Dictionary={"requested":requested,"active":false,"reason":"off"}
 if not requested:return out
 if "--open-grass-tread" not in args or "--no-open-grass-tread" in args or "--legacy-ground-stream" in args:
  out.reason="OpenGrass parent disabled";return out
 if OS.has_feature("web") or WebProfile.compatibility():out.reason="native observed source only";return out
 if not owner.regional_profile is HighlandSurveyTerrain or habitat==null or not habitat.observed or habitat.status!="verified NatureScot observed-classification habitat":
  out.reason="verified observed Highland source required";return out
 if is_instance_valid(owner.highland_clipmap) and owner.highland_clipmap.enabled:
  out.reason="held with effective Terrain3D visual ownership";return out
 for key in ["plant_likelihood","habitat_weights","geom_exposure","survey_light_normals"]:
  if not habitat.images.has(key) or not habitat.images[key] is Image or habitat.images[key].is_empty():
   out.reason="verified source image unavailable: "+key;return out
 if not habitat.observed_images.has("eunis_classes") or habitat.observed_images["eunis_classes"].is_empty():
  out.reason="verified observed classes unavailable";return out
 out.active=true;out.reason="verified observed original native blades only"
 return out
func setup(owner:MountainWorld,habitat:HighlandSurveyArt,low_budget:bool)->bool:
 if not selection(owner,habitat).active:return false
 # The original inherited setup registers actual source botanical/LOD
 # material variants. Preserve their identity; stream only on this opt-in.
 stable_stream=true;open_grass_enabled=true
 if not super.setup(owner,habitat,low_budget):return false
 if models.size()!=LEGACY_ROLE_COUNT:return false
 open_grass=RegionalOpenGrass.new()
 open_grass.configure(self,Callable(self,"source_blade_site"),models.size(),false,POPULATION_SCALE)
 open_grass.append_models(models)
 return models.size()==LEGACY_ROLE_COUNT+3
func source_blade_site(p:Vector2)->Color:
 if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or art.class_at(p) in EXCLUDED_SOURCE_CLASSES:
  return Color(0.,0.,1.,1.)
 var n:=profile.normal_at(p.x,p.y)
 var plant:=art.sample("plant_likelihood",p)
 var cover:=art.sample("habitat_weights",p)
 var exposure:=art.sample("geom_exposure",p)
 # Preserve original measured-source ecology grass likelihood and slope
 # gate; conservatively intersect actual habitat and exposed rock/cliff
 # signals. These are source-informed likelihoods, not observed species.
 var grass_likelihood:=plant.g*.95*smoothstep(.61,.92,n.y)
 var vegetated:=clampf(cover.r+.35*cover.b,0.,1.)
 var exposed:=maxf(exposure.r,exposure.g*cover.a)
 var density:=clampf(grass_likelihood*smoothstep(.05,.45,vegetated)*(1.-smoothstep(.40,.85,exposed)),0.,.98)
 return Color(density,plant.a,exposed,n.y)
func _stable_records(key:Vector2i,layer:int)->Array[Dictionary]:
 if not is_instance_valid(open_grass):return super._stable_records(key,layer)
 var data:=open_grass.records(key,layer,_stable_size(layer))
 if layer>=2:return data
 # Retain exact original survey heather/microclast roots and original
 # role IDs. Stable sparse core and disjoint additional detail, no new
 # source variants or duplicate grouped grass roots when opted in.
 var core:=_stable_core_records(key)
 if layer==0:
  for d in core:
   if d.role in [5,6]:data.append(d)
  return data
 var occupied:Dictionary={}
 for d in core:occupied[d.p]=true
 for d in records(key,2):
  if d.role in [5,6] and not occupied.has(d.p):data.append(d)
 return data
func snapshot()->Dictionary:
 var out:=super.snapshot()
 out["surveyed_observed_open_grass"]={"active":is_instance_valid(open_grass),"legacy_role_count":LEGACY_ROLE_COUNT,"native_full_grass_count":native_full_grass_count,"observed":art.observed,"source_status":art.status,"source_images":art.images.keys(),"ground_material_bridge_active":false}
 return out
