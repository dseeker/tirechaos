class_name RegionalLandcoverArt
extends RefCounted
## Continuous land-cover field for the full physically authored map and far apron.
## Cosmetic only: no terrain/collider/route mutation. GPU samples this exact image.
const GRID_M:=32.0
var profile:RegionalTerrainScale
var lower:Vector2
var span:Vector2
var image:Image
var light_normal_image:Image
var weather:=FastNoiseLite.new()
var patch:=FastNoiseLite.new()
const OPENING_MIN:=Vector2(-20.0,-140.0)
const OPENING_SPAN:=Vector2(220.0,280.0)
const OPENING_STEP:=2.0
const OPENING_SIZE:=Vector2i(111,141)
var opening_atlas:Image
var opening_origin:=Vector2i.ZERO
const MEADOW_STEP:=8.0
var meadow_origin:=Vector2i.ZERO
var meadow_size:=Vector2i.ZERO
var meadow_min:=Vector2.ZERO
var meadow_span:=Vector2.ZERO
var meadow_source_stats:Dictionary={}
# Optional shared, deterministic landscape habitat field. Ecology can use
# the same instance, or instantiate the same source when art is disabled.
var mosaic_field:IrishHabitatMosaicField
var distance_damping_active:=false
var mosaic_meadow_origin:=Vector2i.ZERO
var mosaic_opening_origin:=Vector2i.ZERO
var mosaic_aux_stats:Dictionary={}
# Separate source-backed material field adapter. Existing habitat and
# wetland weights/sampler remain unchanged. Two padded auxiliary atlas
# bands carry actual shared field types and physical moisture.
var field_material_active:=false
var turf_relief_active:=false
var field_distance_active:=false
var field_material_plan:RefCounted
var field_material_source:=""
var field_material_meadow_origin:=Vector2i.ZERO
var field_material_opening_origin:=Vector2i.ZERO
var field_material_stats:Dictionary={}
var satellite_macro_active:=false
var satellite_macro_origin:=Vector2i.ZERO
var satellite_macro_stats:Dictionary={}
var dingle_macro_active:=false
var dingle_macro_split:=false
var dingle_macro_origin0:=Vector2i.ZERO
var dingle_macro_origin1:=Vector2i.ZERO
var dingle_macro_stats:Dictionary={}

# Invocation-local exact Float64 height reuse for the two existing meter-aligned
# source bands only. Coordinates that do not exactly match fall back to the
# original physical query. No normal, traction, texture or source mask changes.
const FIELD_HEIGHT_CACHE_ID:=&"irish_field_height_probe_cache_review"
var field_height_probe_stats:Dictionary={}
class ExactFieldHeightCache extends RefCounted:
	var terrain:RegionalTerrainScale
	var grid_origin:Vector2
	var grid_size:Vector2i
	var spacing:float
	var factor:int
	var border:int
	var values:=PackedFloat64Array()
	var known:=PackedByteArray()
	var attempts:=0
	var queries:=0
	var hits:=0
	var fallbacks:=0
	func setup(p:RegionalTerrainScale,origin:Vector2,step:Vector2,size:Vector2i,grid_step:float)->void:
		terrain=p;grid_origin=origin-Vector2(4.,4.);spacing=grid_step
		factor=roundi(step.x/spacing);border=roundi(4./spacing)
		grid_size=(size-Vector2i.ONE)*factor+Vector2i.ONE*(2*border+1)
		values.resize(grid_size.x*grid_size.y);known.resize(values.size());known.fill(0)
	func sample(x:float,z:float,key:Vector2i)->float:
		attempts+=1
		var exact:=grid_origin+Vector2(key)*spacing
		if key.x<0 or key.y<0 or key.x>=grid_size.x or key.y>=grid_size.y or x!=exact.x or z!=exact.y:
			fallbacks+=1;queries+=1;return terrain.height(x,z)
		var index:=key.y*grid_size.x+key.x
		if known[index]!=0:
			hits+=1;return values[index]
		queries+=1
		var h:float=terrain.height(x,z)
		values[index]=h;known[index]=1
		return h

func field_type_atlas(source:Node3D,actual_field:IrishHabitatMosaicField,origin:Vector2,extent:Vector2,size:Vector2i)->Image:
	if ExperimentalFeatures.runtime_requested(FIELD_HEIGHT_CACHE_ID) and ExperimentalFeatures.unavailable_reason(FIELD_HEIGHT_CACHE_ID).is_empty() and profile is IrishRegionalTerrain and not profile is IrishMappedTerrain and source.get_script()!=null and source.get_script().resource_path=="res://scripts/mountain_world.gd":
		var step:=extent/Vector2(size-Vector2i.ONE)
		if origin==profile.minimum and extent==profile.maximum-profile.minimum and size==Vector2i(181,121) and step==Vector2(8.,8.):
			return _field_type_atlas_cached(source,actual_field,origin,extent,size,4.)
		if origin==OPENING_MIN and extent==OPENING_SPAN and size==OPENING_SIZE and step==Vector2(2.,2.):
			return _field_type_atlas_cached(source,actual_field,origin,extent,size,2.)
	return _field_type_atlas_legacy(source,actual_field,origin,extent,size)

# The default production source path retains the exact former algorithm.
func _field_type_atlas_legacy(source:Node3D,actual_field:IrishHabitatMosaicField,origin:Vector2,extent:Vector2,size:Vector2i)->Image:
	var out:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var step:=extent/Vector2(size-Vector2i.ONE)
	var type_counts:=Vector3i.ZERO
	var grass_count:=0;var dirt_protected:=0;var wet_protected:=0;var no_field:=0
	var moisture_min:=1.;var moisture_max:=0.
	for j in size.y:
		for i in size.x:
			var p:=origin+Vector2(i,j)*step
			if source.in_lake(p.x,p.y):wet_protected+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			if source.surface_kind(p.x,p.y)!="GRASS":dirt_protected+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			var types:Vector3=field_material_plan.call("sample_field_type",p)
			var sum:float=types.x+types.y+types.z
			if not is_finite(sum) or sum<.01:no_field+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			types/=sum
			# Actual terrain concavity and slope, dry bank distance, and
			# the same shared broad turf vigor. Not colour-painted roads.
			var h:float=profile.height(p.x,p.y)
			var around:float=(profile.height(p.x-4.,p.y)+profile.height(p.x+4.,p.y)+profile.height(p.x,p.y-4.)+profile.height(p.x,p.y+4.))*.25
			var trough:=smoothstep(.025,.27,around-h)
			var grade:float=1.-source.normal_at(p.x,p.y).y
			var wet_bank:=1.-smoothstep(1.,1.8,source.lake_distance(p.x,p.y))
			var shared:Color=actual_field.sample(p,false)
			var moisture:=clampf(.20+.43*shared.r+.25*trough+.20*wet_bank-.30*smoothstep(.018,.19,grade),0.,1.)
			moisture_min=minf(moisture_min,moisture);moisture_max=maxf(moisture_max,moisture)
			var winner:=0 if types.x>=types.y and types.x>=types.z else (1 if types.y>=types.z else 2)
			type_counts[winner]+=1;grass_count+=1
			out.set_pixel(i,j,Color(types.x,types.y,types.z,moisture))
	field_material_stats[str(size)]={"grass":grass_count,"dirt_protected":dirt_protected,"wet_protected":wet_protected,"no_field":no_field,"grazed":type_counts.x,"rough":type_counts.y,"lush":type_counts.z,"moisture_min":moisture_min,"moisture_max":moisture_max}
	return out

func _field_type_atlas_cached(source:Node3D,actual_field:IrishHabitatMosaicField,origin:Vector2,extent:Vector2,size:Vector2i,spacing:float)->Image:
	var started:=Time.get_ticks_usec()
	var cache:=ExactFieldHeightCache.new()
	cache.setup(profile,origin,extent/Vector2(size-Vector2i.ONE),size,spacing)
	var out:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var step:=extent/Vector2(size-Vector2i.ONE)
	var type_counts:=Vector3i.ZERO
	var grass_count:=0;var dirt_protected:=0;var wet_protected:=0;var no_field:=0
	var moisture_min:=1.;var moisture_max:=0.
	for j in size.y:
		for i in size.x:
			var p:=origin+Vector2(i,j)*step
			if source.in_lake(p.x,p.y):wet_protected+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			if source.surface_kind(p.x,p.y)!="GRASS":dirt_protected+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			var types:Vector3=field_material_plan.call("sample_field_type",p)
			var sum:float=types.x+types.y+types.z
			if not is_finite(sum) or sum<.01:no_field+=1;out.set_pixel(i,j,Color(0,0,0,0));continue
			types/=sum
			# Actual terrain concavity and slope, dry bank distance, and
			# the same shared broad turf vigor. Not colour-painted roads.
			var key:=Vector2i(i*cache.factor+cache.border,j*cache.factor+cache.border)
			var h:float=cache.sample(p.x,p.y,key)
			var around:float=(cache.sample(p.x-4.,p.y,key-Vector2i(cache.border,0))+cache.sample(p.x+4.,p.y,key+Vector2i(cache.border,0))+cache.sample(p.x,p.y-4.,key-Vector2i(0,cache.border))+cache.sample(p.x,p.y+4.,key+Vector2i(0,cache.border)))*.25
			var trough:=smoothstep(.025,.27,around-h)
			var grade:float=1.-source.normal_at(p.x,p.y).y
			var wet_bank:=1.-smoothstep(1.,1.8,source.lake_distance(p.x,p.y))
			var shared:Color=actual_field.sample(p,false)
			var moisture:=clampf(.20+.43*shared.r+.25*trough+.20*wet_bank-.30*smoothstep(.018,.19,grade),0.,1.)
			moisture_min=minf(moisture_min,moisture);moisture_max=maxf(moisture_max,moisture)
			var winner:=0 if types.x>=types.y and types.x>=types.z else (1 if types.y>=types.z else 2)
			type_counts[winner]+=1;grass_count+=1
			out.set_pixel(i,j,Color(types.x,types.y,types.z,moisture))
	field_material_stats[str(size)]={"grass":grass_count,"dirt_protected":dirt_protected,"wet_protected":wet_protected,"no_field":no_field,"grazed":type_counts.x,"rough":type_counts.y,"lush":type_counts.z,"moisture_min":moisture_min,"moisture_max":moisture_max}
	field_height_probe_stats[str(size)]={"attempts":cache.attempts,"actual_height_queries":cache.queries,"cache_hits":cache.hits,"fallback_queries":cache.fallbacks,"cache_bytes":cache.values.size()*8+cache.known.size(),"elapsed_usec":Time.get_ticks_usec()-started}
	return out

# Physical wet substrate only, optional shader variant (stock samplers unchanged).
var wetbed_active:=false
var wetbank_surface_active:=false
var bank_eligibility:IrishBankEligibilityAtlas
var bank_eligibility_requested:=false
var wetbed_sites:Array[Dictionary]=[]
var wetbed_lower_recipe:Dictionary={}
var wetbed_tributary_recipe:Dictionary={}
# Actual active physical plan owns all coefficients and width recipe.
static func lower_wetbed_recipe(active_profile:RegionalTerrainScale)->Dictionary:
	if not "lower_brook_active" in active_profile or not bool(active_profile.get("lower_brook_active")):return {}
	const PLAN_PATH:="res://scripts/irish_lower_brook_plan.gd"
	if not ResourceLoader.exists(PLAN_PATH):return {"invalid":true}
	var plan:=load(PLAN_PATH) as Script
	if plan==null:return {"invalid":true}
	var c:=plan.get_script_constant_map()
	for key in ["REACHES","START","WIDTH_BLEND_END","WATER_END_START","WATER_END_FINISH","POOL_REACHES","RIFFLE_REACHES","POCKET_REACHES","WIDTH_BOUNDS","BEND_CURVATURE_RANGE","ARC_FALL_RANGE","BASE_WIDTH","BEND_WIDTH","SLOW_WIDTH","FAST_WIDTH","OUTER_WIDTH","CURVATURE_SIDE_SCALE"]:
		if not c.has(key):return {"invalid":true}
	for key in ["REACHES","POOL_REACHES","RIFFLE_REACHES","POCKET_REACHES","WIDTH_BOUNDS","BEND_CURVATURE_RANGE","ARC_FALL_RANGE"]:
		if not c[key] is Array:return {"invalid":true}
	if c.REACHES.size()!=9 or c.POOL_REACHES.size()!=4 or c.RIFFLE_REACHES.size()!=3 or c.POCKET_REACHES.size()!=2 or c.WIDTH_BOUNDS.size()!=2 or c.BEND_CURVATURE_RANGE.size()!=2 or c.ARC_FALL_RANGE.size()!=2:return {"invalid":true}
	for key in ["REACHES","POOL_REACHES","RIFFLE_REACHES","POCKET_REACHES"]:
		var size:=8 if key=="REACHES" else 3
		for row in c[key]:
			if not row is Array or row.size()!=size:return {"invalid":true}
			for value in row:
				if not (value is float or value is int) or not is_finite(float(value)):return {"invalid":true}
	for key in ["WIDTH_BOUNDS","BEND_CURVATURE_RANGE","ARC_FALL_RANGE"]:
		for value in c[key]:
			if not (value is float or value is int) or not is_finite(float(value)):return {"invalid":true}
	for key in ["START","WIDTH_BLEND_END","WATER_END_START","WATER_END_FINISH","BASE_WIDTH","BEND_WIDTH","SLOW_WIDTH","FAST_WIDTH","OUTER_WIDTH","CURVATURE_SIDE_SCALE"]:
		var value:Variant=c[key]
		if not (value is float or value is int) or not is_finite(float(value)):return {"invalid":true}
	if c.CURVATURE_SIDE_SCALE<=0. or c.WIDTH_BLEND_END<=c.START or c.WATER_END_FINISH<=c.WATER_END_START:return {"invalid":true}
	var reach_a:=PackedVector4Array();var reach_b:=PackedVector4Array()
	for row in c.REACHES:
		if row.size()!=8:return {"invalid":true}
		reach_a.append(Vector4(row[0],row[1],row[2],row[3]))
		reach_b.append(Vector4(row[4],row[5],row[6],row[7]))
	var pools:=PackedVector3Array();var riffles:=PackedVector3Array();var pockets:=PackedVector3Array()
	for row in c.POOL_REACHES:pools.append(Vector3(row[0],row[1],row[2]))
	for row in c.RIFFLE_REACHES:riffles.append(Vector3(row[0],row[1],row[2]))
	for row in c.POCKET_REACHES:pockets.append(Vector3(row[0],row[1],row[2]))
	return {"wetbed_lower_reach_a":reach_a,"wetbed_lower_reach_b":reach_b,"wetbed_lower_pools":pools,"wetbed_lower_riffles":riffles,"wetbed_lower_pockets":pockets,"wetbed_lower_limits":Vector4(c.START,c.WIDTH_BLEND_END,c.WATER_END_START,c.WATER_END_FINISH),"wetbed_lower_bend_fall":Vector4(c.BEND_CURVATURE_RANGE[0],c.BEND_CURVATURE_RANGE[1],c.ARC_FALL_RANGE[0],c.ARC_FALL_RANGE[1]),"wetbed_lower_width":Vector4(c.BASE_WIDTH,c.BEND_WIDTH,c.SLOW_WIDTH,c.FAST_WIDTH),"wetbed_lower_side":Vector4(c.OUTER_WIDTH,c.CURVATURE_SIDE_SCALE,c.WIDTH_BOUNDS[0],c.WIDTH_BOUNDS[1])}

# Independent actual active tributary recipe. All geometry coefficients
# are supplied by the canonical physical profile class, never painted.
static func tributary_wetbed_recipe(active_profile:RegionalTerrainScale)->Dictionary:
	if not "tributary_active" in active_profile or not bool(active_profile.get("tributary_active")):return {}
	if not "lower_brook_active" in active_profile or not bool(active_profile.get("lower_brook_active")):return {"invalid":true}
	const PLAN_PATH:="res://scripts/irish_meadow_tributary.gd"
	if not ResourceLoader.exists(PLAN_PATH):return {"invalid":true}
	var plan:=load(PLAN_PATH) as Script
	if plan==null:return {"invalid":true}
	var c:=plan.get_script_constant_map()
	for key in ["REACHES","BANKS","START","END","WIDTH_BLEND_END","JOIN_LEVEL_BLEND_START","MIN_WATER_WIDTH"]:
		if not c.has(key):return {"invalid":true}
	for key in ["REACHES","BANKS"]:
		if not c[key] is Array:return {"invalid":true}
	if c.REACHES.size()!=8 or c.BANKS.size()!=9:return {"invalid":true}
	for key in ["REACHES","BANKS"]:
		var last:=-INF
		for row in c[key]:
			if not row is Array or row.size()!=5:return {"invalid":true}
			for value in row:
				if not (value is float or value is int) or not is_finite(float(value)):return {"invalid":true}
			if float(row[0])<=last:return {"invalid":true}
			last=float(row[0])
	for key in ["START","END","WIDTH_BLEND_END","JOIN_LEVEL_BLEND_START","MIN_WATER_WIDTH"]:
		var value:Variant=c[key]
		if not (value is float or value is int) or not is_finite(float(value)):return {"invalid":true}
	if not (c.START<c.WIDTH_BLEND_END and c.WIDTH_BLEND_END<c.JOIN_LEVEL_BLEND_START and c.JOIN_LEVEL_BLEND_START<c.END and c.MIN_WATER_WIDTH>0.):return {"invalid":true}
	for key in ["REACHES","BANKS"]:
		if c[key][0][0]!=c.START or c[key].back()[0]!=c.END:return {"invalid":true}
	var reaches:=PackedVector4Array();var heights:=PackedFloat32Array();var banks:=PackedVector3Array()
	for row in c.REACHES:
		reaches.append(Vector4(row[0],row[1],row[2],row[3]));heights.append(float(row[4]))
	for row in c.BANKS:
		if row[1]<=0. or row[2]<=0.:return {"invalid":true}
		banks.append(Vector3(row[0],row[1],row[2]))
	return {"wetbed_tributary_reach":reaches,"wetbed_tributary_level_tangent":heights,"wetbed_tributary_bank":banks,"wetbed_tributary_limits":Vector4(c.START,c.END,c.WIDTH_BLEND_END,c.JOIN_LEVEL_BLEND_START),"wetbed_tributary_min_width":float(c.MIN_WATER_WIDTH)}

# Whole playable field: actual sampled geometry, physical surface and real
# water distance when the separately authored meadow hydrology is active.
# Two different metric green PBR source materials cover grass. The older
# brown leafy scan was not a neutral wet-grass layer (measured sRGB).
func habitat_weights(source:Node3D,pos:Vector2,slope:float,trough:float)->Color:
	var x:=pos.x
	var z:=pos.y
	var broad:=weather.get_noise_2dv(pos)*.5+.5
	var local:=patch.get_noise_2dv(pos)*.5+.5
	var water_distance:float=source.lake_distance(x,z)
	var wet_bank:=1.0-smoothstep(1.0,1.8,water_distance)
	var moisture:=clampf(.20+.35*broad+.20*local+.23*trough+.20*wet_bank-.30*smoothstep(.018,.19,slope),0.0,1.0)
	var kind:String=source.surface_kind(x,z)
	var soil:=smoothstep(.57,.84,source.earth_exposure(x,z)) if kind=="DIRT" else 0.0
	# Only actual submerged beds and physical exposed earth receive the
	# compact/sparse earth layers; wet grass itself remains real grass.
	if source.in_lake(x,z):soil=maxf(soil,.48)
	var gravel:=.42*soil*soil
	var sparse:=soil*.48*(1.0-.25*moisture)
	var dense:=(1.0-gravel-sparse)*clampf(.10+.58*moisture+.12*local,.10,.78)
	var short_grass:=1.0-gravel-sparse-dense
	return Color(short_grass,dense,sparse,gravel)

func habitat_field(source:Node3D,origin:Vector2,extent:Vector2,size:Vector2i)->Image:
	# Read each height once, derive a terrain-scale centred grade and
	# curvature from neighbouring true height posts rather than nine
	# independent procedural elevations per texel. At map edges the
	# one-sided derivative remains finite and uses actual sample spacing.
	var heights:=PackedFloat32Array();heights.resize(size.x*size.y)
	var step:=extent/Vector2(size-Vector2i.ONE)
	for j in size.y:
		for i in size.x:
			var p:=origin+Vector2(i,j)*step
			heights[j*size.x+i]=profile.height(p.x,p.y)
	var out:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var grass_count:=0;var dirt_count:=0;var invalid_count:=0
	var dirt_weight_sum:=0.0;var grass_weight_max:=0.0
	for j in size.y:
		for i in size.x:
			var p:=origin+Vector2(i,j)*step
			var h:=heights[j*size.x+i]
			var im:=maxi(0,i-1);var ip:=mini(size.x-1,i+1)
			var jm:=maxi(0,j-1);var jp:=mini(size.y-1,j+1)
			var left:=heights[j*size.x+im];var right:=heights[j*size.x+ip]
			var down:=heights[jm*size.x+i];var up:=heights[jp*size.x+i]
			var dx:=(right-left)/maxf(.01,float(ip-im)*step.x)
			var dz:=(up-down)/maxf(.01,float(jp-jm)*step.y)
			var slope:=1.0-Vector3(-dx,1.0,-dz).normalized().y
			var around:=(left+right+down+up)*.25
			var curvature:=(around-h)*16.0/maxf(1.0,step.x*step.y)
			var trough:=smoothstep(.012,.19,curvature)
			var w:=habitat_weights(source,p,slope,trough)
			if not is_finite(w.r+w.g+w.b+w.a) or absf(w.r+w.g+w.b+w.a-1.0)>.001:invalid_count+=1
			var kind:String=source.surface_kind(p.x,p.y)
			if kind=="GRASS" and not source.in_lake(p.x,p.y):
				grass_count+=1;grass_weight_max=maxf(grass_weight_max,w.b+w.a)
			elif kind=="DIRT":
				dirt_count+=1;dirt_weight_sum+=w.b+w.a
			out.set_pixel(i,j,w)
	meadow_source_stats[str(size)]={"grass":grass_count,"dirt":dirt_count,"invalid":invalid_count,"grass_max_earth":grass_weight_max,"dirt_mean_earth":dirt_weight_sum/maxi(1,dirt_count)}
	return out

# Actual auxiliary art mask in the existing weight atlas, no extra sampler.
# R is the identical shared turf-vigor channel; G is deliberately zero
# (never paint a proposed hedge). B protects the actual wet bank and bed,
# extending ecology's dry-bank B with an actual distance-derived halo.
func mosaic_aux_field(source:Node3D,origin:Vector2,extent:Vector2,size:Vector2i)->Image:
	var out:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var step:=extent/Vector2(size-Vector2i.ONE)
	var pad:=maxf(step.x,step.y)+2.0
	var probe_step:=2.0 if maxf(step.x,step.y)>=4.0 else 1.0
	var radius:=ceili(pad/probe_step)
	var model=IrishRegionalTerrain.MEADOWS
	var lower:bool=source.regional_profile is IrishRegionalTerrain and (source.regional_profile as IrishRegionalTerrain).lower_brook_active
	var wet_count:=0;var submerged_count:=0;var invalid:=0
	for j in size.y:
		for i in size.x:
			var p:=origin+Vector2(i,j)*step
			var shared:=mosaic_field.sample(p,false)
			var d:float=source.lake_distance(p.x,p.y)
			# Conservatively max-protect a full source visual cell around
			# actual wet locations, including all four corners of a sampled
			# brook texel. Only potential real shoreline posts need the
			# extra source read; never extrapolate a fictional wet ribbon.
			var rx:float=clampf(p.x,model.RIVER_START,model.RIVER_END)
			var river_end_margin:bool=source.has_irish_meadow_water() and d>=999.0 and p.x>=model.RIVER_START-pad and p.x<=model.RIVER_END+pad and absf(p.y-model.river_center(rx,lower))<=model.river_bank_extent(rx,lower)+pad
			if d<6.0 or river_end_margin:
				for ix in range(-radius,radius+1):
					for iz in range(-radius,radius+1):
						d=minf(d,source.lake_distance(p.x+ix*probe_step,p.y+iz*probe_step))
			var wet:=maxf(shared.b,1.0-smoothstep(1.35,2.1,d))
			if source.in_lake(p.x,p.y):
				wet=1.0;submerged_count+=1
			if wet>.001:wet_count+=1
			if not is_finite(shared.r+shared.a+wet):invalid+=1
			out.set_pixel(i,j,Color(shared.r,0.0,wet,shared.a))
	mosaic_aux_stats[str(size)]={"wet_protected_posts":wet_count,"submerged_posts":submerged_count,"invalid":invalid}
	return out

func _copy_padded(dest:Image,src:Image,origin:Vector2i)->void:
	var size:=src.get_size()
	dest.blit_rect(src,Rect2i(Vector2i.ZERO,size),origin)
	# Replicate the texel border explicitly; no linear bleed between fields.
	for x in range(-1,size.x+1):
		dest.set_pixelv(origin+Vector2i(x,-1),src.get_pixel(clampi(x,0,size.x-1),0))
		dest.set_pixelv(origin+Vector2i(x,size.y),src.get_pixel(clampi(x,0,size.x-1),size.y-1))
	for y in range(size.y):
		dest.set_pixelv(origin+Vector2i(-1,y),src.get_pixel(0,y))
		dest.set_pixelv(origin+Vector2i(size.x,y),src.get_pixel(size.x-1,y))

func configure_opening_fan(source:Node3D)->void:
	turf_relief_active=false;wetbed_active=false;wetbank_surface_active=false;bank_eligibility=null;bank_eligibility_requested=false;wetbed_sites.clear();wetbed_lower_recipe.clear();wetbed_tributary_recipe.clear();field_material_active=false;field_distance_active=false;field_material_plan=null;field_material_source="";field_material_stats.clear();field_height_probe_stats.clear();satellite_macro_active=false;satellite_macro_stats.clear();dingle_macro_active=false;dingle_macro_split=false;dingle_macro_stats.clear()
	if not profile is IrishRegionalTerrain or profile is IrishMappedTerrain or not ExperimentalFeatures.runtime_requested(&"irish_opening_habitat_review"):return
	# One atlas, same linear non-mipped original weight sampler. Original
	# apron bytes and both duplicated borders are left intact; new broad
	# whole-playable and familiar near fields have independent coordinates.
	meadow_min=profile.minimum;meadow_span=profile.maximum-profile.minimum
	meadow_size=Vector2i(ceili(meadow_span.x/MEADOW_STEP)+1,ceili(meadow_span.y/MEADOW_STEP)+1)
	var whole_field:=habitat_field(source,meadow_min,meadow_span,meadow_size)
	var near_field:=habitat_field(source,OPENING_MIN,OPENING_SPAN,OPENING_SIZE)
	var base:=image.get_size()
	meadow_origin=Vector2i(1,base.y+3)
	opening_origin=Vector2i(1,base.y+meadow_size.y+5)
	var base_height:=base.y+meadow_size.y+OPENING_SIZE.y+6
	var atlas_height:=base_height
	var broad_aux:Image
	var near_aux:Image
	if ExperimentalFeatures.runtime_requested(&"irish_meadow_distance_habitat_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_distance_habitat_review").is_empty():
		var candidate:=IrishHabitatMosaicField.new()
		if candidate.configure(source):
			mosaic_field=candidate
			broad_aux=mosaic_aux_field(source,meadow_min,meadow_span,meadow_size)
			near_aux=mosaic_aux_field(source,OPENING_MIN,OPENING_SPAN,OPENING_SIZE)
			mosaic_meadow_origin=Vector2i(1,base_height+1)
			mosaic_opening_origin=Vector2i(1,base_height+meadow_size.y+3)
			atlas_height+=meadow_size.y+OPENING_SIZE.y+4
			distance_damping_active=true
	var field_broad:Image
	var field_near:Image
	if ExperimentalFeatures.runtime_requested(&"irish_field_material_review") and ExperimentalFeatures.unavailable_reason(&"irish_field_material_review").is_empty():
		var actual_field:IrishHabitatMosaicField=mosaic_field
		if actual_field==null:
			actual_field=IrishHabitatMosaicField.new()
			if not actual_field.configure(source):actual_field=null
		if actual_field!=null:
			# Same source precedence as ecology. A mapped source only
			# replaces procedural fields when actually available and valid;
			# independently effective authored patchwork remains separate A/B.
			var candidate:RefCounted
			if ExperimentalFeatures.runtime_requested(&"irish_mapped_field_pattern_review") and ExperimentalFeatures.unavailable_reason(&"irish_mapped_field_pattern_review").is_empty() and ResourceLoader.exists("res://scripts/irish_mapped_field_pattern.gd"):
				var mapped_script:=load("res://scripts/irish_mapped_field_pattern.gd") as Script
				if mapped_script!=null:
					var mapped:RefCounted=mapped_script.new()
					if bool(mapped.call("configure",source,actual_field,false)):
						candidate=mapped;field_material_source="mapped_wicklow_actual"
			if candidate==null and ExperimentalFeatures.runtime_requested(&"irish_field_patchwork_review") and ExperimentalFeatures.unavailable_reason(&"irish_field_patchwork_review").is_empty():
				var authored:=IrishFieldPatchwork.new()
				if authored.configure(source,actual_field,false):
					candidate=authored;field_material_source="authored_shared_patchwork"
			if candidate!=null:
				field_material_plan=candidate
				field_broad=field_type_atlas(source,actual_field,meadow_min,meadow_span,meadow_size)
				field_near=field_type_atlas(source,actual_field,OPENING_MIN,OPENING_SPAN,OPENING_SIZE)
				field_material_meadow_origin=Vector2i(1,atlas_height+1)
				field_material_opening_origin=Vector2i(1,atlas_height+meadow_size.y+3)
				atlas_height+=meadow_size.y+OPENING_SIZE.y+4
				field_material_active=true
				field_distance_active=ExperimentalFeatures.runtime_requested(&"irish_field_material_distance_review") and ExperimentalFeatures.unavailable_reason(&"irish_field_material_distance_review").is_empty()
	var satellite_image:Image
	if field_material_active and field_material_source=="mapped_wicklow_actual" and ExperimentalFeatures.runtime_requested(IrishSatelliteMacro.ID) and ExperimentalFeatures.unavailable_reason(IrishSatelliteMacro.ID).is_empty():
		var prepared:=IrishSatelliteMacro.prepare(source)
		if not prepared.is_empty():
			satellite_image=prepared.image
			satellite_macro_stats=prepared.duplicate();satellite_macro_stats.erase("image")
			satellite_macro_active=true;satellite_macro_origin=Vector2i(1,atlas_height+1);atlas_height+=IrishSatelliteMacro.MASK_SIZE.y+2
	var atlas_width:=maxi(maxi(base.x,OPENING_SIZE.x),meadow_size.x)
	if satellite_macro_active:atlas_width=maxi(atlas_width,IrishSatelliteMacro.MASK_SIZE.x)
	bank_eligibility_requested=ExperimentalFeatures.runtime_requested(IrishBankEligibilityAtlas.ID)
	if bank_eligibility_requested and ExperimentalFeatures.unavailable_reason(IrishBankEligibilityAtlas.ID).is_empty():
		var bank:=IrishBankEligibilityAtlas.new()
		if bank.configure(source):
			var extended:=bank.layout(atlas_height,atlas_width)
			if extended>atlas_height:
				bank_eligibility=bank;atlas_height=extended
	# Append exterior actual source after all previous bands, including
	# physical bank eligibility. Never widen the atlas or shift old origins.
	var dingle_image:Image
	if ExperimentalFeatures.runtime_requested(IrishDingleSatelliteMacro.ID) and ExperimentalFeatures.unavailable_reason(IrishDingleSatelliteMacro.ID).is_empty():
		var prepared:=IrishDingleSatelliteMacro.prepare(profile)
		if not prepared.is_empty():
			var split:=atlas_width<IrishDingleSatelliteMacro.MASK_SIZE.x
			var width:=117 if split else IrishDingleSatelliteMacro.MASK_SIZE.x
			var rows:=(IrishDingleSatelliteMacro.MASK_SIZE.y+2)*(2 if split else 1)
			if atlas_width>=width and atlas_height+rows<=4096:
				dingle_image=prepared.image;dingle_macro_stats=prepared.duplicate();dingle_macro_stats.erase("image")
				dingle_macro_split=split;dingle_macro_origin0=Vector2i(1,atlas_height+1)
				if split:dingle_macro_origin1=Vector2i(1,atlas_height+IrishDingleSatelliteMacro.MASK_SIZE.y+3)
				dingle_macro_stats["added_rows"]=rows
				dingle_macro_active=true;atlas_height+=rows
	opening_atlas=Image.create(atlas_width+2,atlas_height,false,Image.FORMAT_RGBA8)
	_copy_padded(opening_atlas,image,Vector2i.ONE)
	_copy_padded(opening_atlas,whole_field,meadow_origin)
	_copy_padded(opening_atlas,near_field,opening_origin)
	if distance_damping_active:
		_copy_padded(opening_atlas,broad_aux,mosaic_meadow_origin)
		_copy_padded(opening_atlas,near_aux,mosaic_opening_origin)
		print("IRISH MEADOW DISTANCE HABITAT auxiliary source ",mosaic_aux_stats)
	if field_material_active:
		_copy_padded(opening_atlas,field_broad,field_material_meadow_origin)
		_copy_padded(opening_atlas,field_near,field_material_opening_origin)
		print("IRISH FIELD MATERIAL actual source ",field_material_source," atlas ",field_material_stats)
	if satellite_macro_active:
		_copy_padded(opening_atlas,satellite_image,satellite_macro_origin)
		print("IRISH SATELLITE actual source ",satellite_macro_stats)
	if bank_eligibility!=null:
		for tile in bank_eligibility.tiles:_copy_padded(opening_atlas,tile.image,tile.origin)
		print("IRISH BANK ELIGIBILITY actual source ",bank_eligibility.stats)
	if dingle_macro_active:
		if dingle_macro_split:
			# Shared source column116, duplicate one exact native post to
			# preserve continuous bilinear interpolation across the seam.
			_copy_padded(opening_atlas,dingle_image.get_region(Rect2i(0,0,117,227)),dingle_macro_origin0)
			_copy_padded(opening_atlas,dingle_image.get_region(Rect2i(116,0,117,227)),dingle_macro_origin1)
		else:_copy_padded(opening_atlas,dingle_image,dingle_macro_origin0)
		print("IRISH DINGLE exterior actual spectral source ",dingle_macro_stats)
	if source.has_irish_meadow_water() and ExperimentalFeatures.runtime_requested(&"irish_meadow_wetbed_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_wetbed_review").is_empty():
		var pond_rows:Array=source.regional_profile.meadow_pond_sites
		# Three current authored pond sites; use the actual computed levels.
		# If layout gains a new site, hold original until shader parity updated.
		if pond_rows.size()==3:
			for row in pond_rows:wetbed_sites.append(row.duplicate(true))
			wetbed_lower_recipe=lower_wetbed_recipe(profile)
			wetbed_tributary_recipe=tributary_wetbed_recipe(profile)
			# Never render a legacy mask on an active but unknown source plan.
			wetbed_active=not wetbed_lower_recipe.has("invalid") and not wetbed_tributary_recipe.has("invalid")
			wetbank_surface_active=wetbed_active and ExperimentalFeatures.runtime_requested(&"irish_meadow_bank_surface_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_bank_surface_review").is_empty() and (not bank_eligibility_requested or bank_eligibility!=null)
	turf_relief_active=field_material_active and wetbed_active and IrishTurfRelief.enabled()
	print("IRISH MEADOW HABITAT source ",meadow_source_stats," atlas ",opening_atlas.get_size())

# Independent visual-only daylight candidate. Preserve the existing
# source panorama and authored solar direction. A cooler neutral daytime
# direct light and lower near-field atmospheric extinction are intentional
# art parameters in physically sensible units, not new measured HDR data.
static func meadow_daylight(env:Environment,sun:DirectionalLight3D,web:bool,clear_distance_fog:bool=false)->void:
	# Only the optical distance haze changes. Near terrain, light/exposure,
	# volumetric fog and the authored HDR sky remain exactly the same.
	env.fog_density=.00030 if web else (.00020 if clear_distance_fog else .00027)
	env.fog_light_color=Color("#a8b8c2")
	env.fog_sky_affect=.025
	env.fog_sun_scatter=0.0 if web else .035
	env.fog_light_energy=.54 if web else .74
	if not web:
		env.volumetric_fog_density=.000055
		sun.light_temperature=5900.0
		sun.light_intensity_lux=64000.0
	else:
		sun.light_color=Color("#f4f7f8")
		env.ambient_light_color=Color("#c1cdd4")
func configure(p:RegionalTerrainScale)->void:
	profile=p
	var footprint:=ScenicTerrainApron.bounds(p)
	lower=footprint.position;span=footprint.size
	weather.seed=101389+p.stage*101;weather.frequency=.0048;weather.fractal_octaves=3
	patch.seed=73411+p.stage*71;patch.frequency=.023;patch.fractal_octaves=2
	var size:=Vector2i(ceili(span.x/GRID_M)+1,ceili(span.y/GRID_M)+1)
	image=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var use_light_field:=p.stage==1 and WorldPreviewProfile.enabled("--highland-light-normal-field")
	var height_posts:=PackedFloat32Array()
	if use_light_field:height_posts.resize(size.x*size.y)
	for z in size.y:
		for x in size.x:
			var loc:=lower+span*Vector2(float(x)/(size.x-1),float(z)/(size.y-1))
			# Widening only the visual Dingle apron changes normalized float32
			# arithmetic, even at shared integer 32m posts. Reproduce the exact
			# old coordinate expression for every playable source post. This
			# protects the original atlas bytes, not a resampled approximation.
			if ScenicTerrainApron.dingle_layered_active(p):
				var canonical:=lower+Vector2(x,z)*GRID_M
				if canonical==canonical.clamp(p.minimum,p.maximum):
					var old_lower:=p.minimum-Vector2.ONE*ScenicTerrainApron.EXTRA_M
					var old_span:=p.dimensions()+Vector2.ONE*ScenicTerrainApron.EXTRA_M*2.0
					var old_size:=Vector2i(ceili(old_span.x/GRID_M)+1,ceili(old_span.y/GRID_M)+1)
					var old_index:=Vector2i(((canonical-old_lower)/GRID_M).round())
					loc=old_lower+old_span*Vector2(float(old_index.x)/(old_size.x-1),float(old_index.y)/(old_size.y-1))
			var q:=loc.clamp(p.minimum,p.maximum)
			var inside:=loc.is_equal_approx(q)
			var h:=p.height(loc.x,loc.y) if inside else ScenicTerrainApron.height(loc,p)
			var n:=p.normal_at(loc.x,loc.y) if inside else ScenicTerrainApron.normal(loc,p)
			image.set_pixel(x,z,weights(loc,h,n))
			if use_light_field:height_posts[z*size.x+x]=h
	if use_light_field:_build_light_normal_field(height_posts,size)
func _build_light_normal_field(posts:PackedFloat32Array,size:Vector2i)->void:
	# One continuous actual geometric altitude field for the whole region,
	# including the apron. The 32m grid and centered weighted footprint
	# give coherent diffuse normals independent of visible tile LOD.
	light_normal_image=Image.create(size.x,size.y,false,Image.FORMAT_RGB8)
	var step:=span/Vector2(size-Vector2i.ONE)
	for z in size.y:
		for x in size.x:
			var xm:=maxi(0,x-1);var xp:=mini(size.x-1,x+1)
			var zm:=maxi(0,z-1);var zp:=mini(size.y-1,z+1)
			var dx:=0.0;var dz:=0.0
			for k in [-1,0,1]:
				var weight:=.5 if k==0 else .25
				var row:=clampi(z+k,0,size.y-1);var col:=clampi(x+k,0,size.x-1)
				dx+=weight*(posts[row*size.x+xm]-posts[row*size.x+xp])/maxf(.01,float(xp-xm)*step.x)
				dz+=weight*(posts[zm*size.x+col]-posts[zp*size.x+col])/maxf(.01,float(zp-zm)*step.y)
			var normal:=Vector3(dx,1.0,dz).normalized()
			light_normal_image.set_pixel(x,z,Color(normal.x*.5+.5,normal.y*.5+.5,normal.z*.5+.5))
func weights(loc:Vector2,h:float,n:Vector3)->Color:
	var a:=clampf((h-profile.valley_y)/profile.drop,0.0,1.3)
	var slope:=acos(clampf(n.y,0.0,1.0))*180.0/PI
	var exposure:=clampf(Vector2(n.x,n.z).dot(Vector2(.78,-.63))*2.0+.5,0.0,1.0)
	var big:=weather.get_noise_2dv(loc)*.5+.5
	var small:=patch.get_noise_2dv(loc)*.5+.5
	var dry:=clampf(.42*a+.22*exposure+.64*big+.34*small-.18,0.0,1.0)
	var erosion:=smoothstep(8.0,34.0,slope)*(.64+.36*big)
	var w:Vector4
	if profile.stage==0:
		w=Vector4(.31+1.30*(1.0-absf(dry-.42)*2.0),.23+1.65*pow(1.0-dry,1.55),.10+.94*pow(dry,2.0),.015+.90*erosion+.24*smoothstep(.64,.89,dry))
	else:
		w=Vector4(.30+1.46*pow(1.0-dry,1.48),.17+1.05*pow(dry,.95),.12+.94*(1.0-absf(dry-.47)*2.0),.06+1.55*erosion+.78*smoothstep(.54,.91,a)*(.45+.55*big))
	w=Vector4(pow(maxf(.01,w.x),1.85),pow(maxf(.01,w.y),1.85),pow(maxf(.01,w.z),1.85),pow(maxf(.01,w.w),1.85))
	w/=w.x+w.y+w.z+w.w
	return Color(w.x,w.y,w.z,w.w)
func _shader(web:bool)->Shader:
	if field_material_active:
		if wetbed_active:
			if turf_relief_active and not web:return load(IrishTurfRelief.SHADER) as Shader
			return preload("res://shaders/irish_field_wetbed_web.gdshader") if web else preload("res://shaders/irish_field_wetbed.gdshader")
		return preload("res://shaders/irish_field_landcover_web.gdshader") if web else preload("res://shaders/irish_field_landcover.gdshader")
	if wetbed_active:return preload("res://shaders/irish_meadow_wetbed_web.gdshader") if web else preload("res://shaders/irish_meadow_wetbed.gdshader")
	return preload("res://shaders/regional_landcover_web.gdshader") if web else preload("res://shaders/regional_landcover.gdshader")
func material(web:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=_shader(web)
	mat.set_shader_parameter("landcover_weights",ImageTexture.create_from_image(opening_atlas if opening_atlas!=null else image))
	if opening_atlas!=null:
		mat.set_shader_parameter("irish_opening_atlas",true)
		mat.set_shader_parameter("irish_atlas_size",Vector2(opening_atlas.get_size()))
		mat.set_shader_parameter("irish_opening_origin",Vector2(opening_origin))
		mat.set_shader_parameter("irish_opening_size",Vector2(OPENING_SIZE))
		mat.set_shader_parameter("irish_opening_min",OPENING_MIN)
		mat.set_shader_parameter("irish_opening_span",OPENING_SPAN)
		mat.set_shader_parameter("irish_meadow_origin",Vector2(meadow_origin))
		mat.set_shader_parameter("irish_meadow_size",Vector2(meadow_size))
		mat.set_shader_parameter("irish_meadow_min",meadow_min)
		mat.set_shader_parameter("irish_meadow_span",meadow_span)
		if dingle_macro_active:
			mat.set_shader_parameter("irish_dingle_macro_active",true)
			mat.set_shader_parameter("irish_dingle_macro_split",dingle_macro_split)
			mat.set_shader_parameter("irish_dingle_macro_origin0",Vector2(dingle_macro_origin0))
			mat.set_shader_parameter("irish_dingle_macro_origin1",Vector2(dingle_macro_origin1))
			mat.set_shader_parameter("irish_dingle_macro_source_center",dingle_macro_stats.center_uv)
			mat.set_shader_parameter("irish_dingle_macro_world_center",dingle_macro_stats.world_center)
			mat.set_shader_parameter("irish_dingle_macro_native_spacing",dingle_macro_stats.native_spacing)
			mat.set_shader_parameter("irish_dingle_macro_transition",float(dingle_macro_stats.transition_m))
		if distance_damping_active:
			mat.set_shader_parameter("irish_distance_earth_damping",true)
			mat.set_shader_parameter("irish_mosaic_meadow_origin",Vector2(mosaic_meadow_origin))
			mat.set_shader_parameter("irish_mosaic_opening_origin",Vector2(mosaic_opening_origin))
	mat.set_shader_parameter("landcover_min",lower)
	mat.set_shader_parameter("landcover_span",span)
	mat.set_shader_parameter("landcover_size",Vector2(image.get_size()))
	mat.set_shader_parameter("highland",profile.stage==1)
	mat.set_shader_parameter("use_highland_light_field",light_normal_image!=null)
	if light_normal_image:mat.set_shader_parameter("landcover_light_normals",ImageTexture.create_from_image(light_normal_image))
	var t:="res://assets/terrain/"
	var i:="res://assets/irish_surface/"
	var bases:Array=[t+"short_grass",t+"leafy_grass",i+"sparse_grass",i+"grass_path_3"] if profile.stage==0 else [t+"leafy_grass",t+"regional_withered",i+"sparse_grass",t+"rock_ground"]
	var orm:Array=[t+"short_grass_roughness.jpg",i+"leafy_grass_orm.jpg",i+"sparse_grass_orm.jpg",i+"grass_path_3_orm.jpg"] if profile.stage==0 else [i+"leafy_grass_orm.jpg",t+"regional_withered_orm.jpg",i+"sparse_grass_orm.jpg",t+"rock_ground_roughness.jpg"]
	var scale:=Vector4(1.35,2.0,2.0,1.0) if profile.stage==0 else Vector4(2.0,2.0,2.0,1.5)
	if opening_atlas!=null:
		# Official ambientCG Grass001 dimensions are 1.4m × 1.4m.
		# Keep original source albedo/GL normal/AO&roughness semantics.
		bases[1]="res://assets/irish_meadow_material/grass001"
		orm[1]="res://assets/irish_meadow_material/grass001_orm.jpg"
		scale.y=1.4
	mat.set_shader_parameter("metric_scale",scale)
	for k in 4:
		mat.set_shader_parameter("color_"+str(k),load(bases[k]+"_albedo.jpg"))
		if not web:
			mat.set_shader_parameter("normal_"+str(k),load(bases[k]+"_normal.jpg"))
			mat.set_shader_parameter("orm_"+str(k),load(orm[k]))
	if field_material_active:
		mat.set_shader_parameter("irish_field_distance_review",field_distance_active)
		if wetbed_active and not web:
			mat.set_shader_parameter("irish_natural_turf_color_review",ExperimentalFeatures.runtime_requested(&"irish_natural_turf_color_review") and ExperimentalFeatures.unavailable_reason(&"irish_natural_turf_color_review").is_empty())
			if turf_relief_active:IrishTurfRelief.bind(mat)
		mat.set_shader_parameter("irish_field_meadow_origin",Vector2(field_material_meadow_origin))
		mat.set_shader_parameter("irish_field_opening_origin",Vector2(field_material_opening_origin))
		if satellite_macro_active:
			mat.set_shader_parameter("irish_satellite_macro_active",true)
			mat.set_shader_parameter("irish_satellite_macro_origin",Vector2(satellite_macro_origin))
		if web:
			# Existing actual PBR source maps already present in Web pack.
			# Two true dry turf normals + roughness/AO, no new assets.
			mat.set_shader_parameter("field_normal_0",load(bases[0]+"_normal.jpg"))
			mat.set_shader_parameter("field_normal_1",load(bases[1]+"_normal.jpg"))
			mat.set_shader_parameter("field_orm_0",load(orm[0]))
			mat.set_shader_parameter("field_orm_1",load(orm[1]))
	mat.set_shader_parameter("macro_15",load(t+"regional_aerial_15m_albedo.jpg"))
	mat.set_shader_parameter("macro_90",load(t+"regional_aerial_90m_albedo.jpg"))
	if wetbed_active:
		var levels:=Vector3.ZERO
		for k in 3:
			var row:Dictionary=wetbed_sites[k]
			var c:Vector2=row.center;var r:Vector2=row.radii
			mat.set_shader_parameter("wetbed_pond"+str(k),Vector4(c.x,c.y,r.x,r.y))
			levels[k]=float(row.level)
		mat.set_shader_parameter("wetbed_levels",levels)
		# Read the actual latched physical profile, not separate UI settings.
		# Pool/riffle cannot be active without natural banks, and an older
		# rolling profile lacking these optional tiers remains the legacy bed.
		var natural_banks:bool="natural_banks_active" in profile and bool(profile.get("natural_banks_active"))
		var pool_riffle:bool=natural_banks and "pool_riffle_active" in profile and bool(profile.get("pool_riffle_active"))
		mat.set_shader_parameter("wetbed_natural_banks",natural_banks)
		mat.set_shader_parameter("wetbed_pool_riffle",pool_riffle)
		mat.set_shader_parameter("wetbank_surface_review",wetbank_surface_active)
		if wetbank_surface_active and bank_eligibility!=null:
			mat.set_shader_parameter("wetbank_eligibility_review",true)
			mat.set_shader_parameter("wetbank_eligibility_origins",bank_eligibility.origins)
			mat.set_shader_parameter("wetbank_eligibility_sizes",bank_eligibility.sizes)
		mat.set_shader_parameter("wetbed_tributary_active",not wetbed_tributary_recipe.is_empty())
		for key in wetbed_tributary_recipe:mat.set_shader_parameter(key,wetbed_tributary_recipe[key])
		mat.set_shader_parameter("wetbed_lower_active",not wetbed_lower_recipe.is_empty())
		for key in wetbed_lower_recipe:mat.set_shader_parameter(key,wetbed_lower_recipe[key])
		var mud:="res://assets/terrain/highland_survey/wet_mud"
		mat.set_shader_parameter("wetbed_color",load(mud+"_albedo.jpg"))
		mat.set_shader_parameter("wetbed_normal",load(mud+"_normal.jpg"))
		mat.set_shader_parameter("wetbed_orm",load(mud+"_orm.jpg"))
	return mat
