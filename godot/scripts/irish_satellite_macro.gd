class_name IrishSatelliteMacro
extends RefCounted
## Source-derived relative field color. No geometry, traction or score writes.
const ID:=&"irish_satellite_field_macro_review"
const PROBE_CACHE_ID:=&"irish_satellite_probe_cache_review"
const PATH:="res://assets/irish_field_satellite/macro_rgba.bin"
const SIZE:=Vector2i(144,96)
const MASK_SIZE:=Vector2i(288,192)
# One exact 2.5m probe lattice, local to this synchronous source mask build.
const PROBE_GRID:=Vector2i(MASK_SIZE.x*2+1,MASK_SIZE.y*2+1)
const MASK_STEP:=5.0
const MINIMUM:=Vector2(-160.,-480.)
const SPAN:=Vector2(1440.,960.)
const RAW_SHA:="d8587819f1c47a9d2d5d1034fc57e9ebc3ac9916ff1b1a1db6a39340d9538840"
const PACKED_SHA:="b20456c47b17cbbc0978800ba532df2790478da8dcd7e9ed2561cac3768d1025"
static func digest(data:PackedByteArray)->String:
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(data);return context.finish().hex_encode()
static func decode()->Image:
	var packed:=FileAccess.get_file_as_bytes(PATH)
	if packed.size()!=32886 or digest(packed)!=PACKED_SHA:return null
	var bytes:=packed.decompress(SIZE.x*SIZE.y*4,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=SIZE.x*SIZE.y*4 or digest(bytes)!=RAW_SHA:return null
	return Image.create_from_data(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8,bytes)
static func prepare(source:Node3D,probe_diagnostics:Variant=null)->Dictionary:
	# Only the concrete actual ordinary Irish world has the pure static
	# surface predicates whose invocation-local identical queries are reused.
	var cached:bool=ExperimentalFeatures.runtime_requested(PROBE_CACHE_ID) and ExperimentalFeatures.unavailable_reason(PROBE_CACHE_ID).is_empty() and source.get_script()!=null and source.get_script().resource_path=="res://scripts/mountain_world.gd" and source.has_method("has_irish_meadow_water") and bool(source.call("has_irish_meadow_water"))
	if not cached and probe_diagnostics==null:return _prepare_legacy(source)
	var start_usec:=Time.get_ticks_usec()
	var raw:=decode()
	if raw==null:return {}
	var image:=Image.create(MASK_SIZE.x,MASK_SIZE.y,false,Image.FORMAT_RGBA8)
	image.fill(Color(.5,.5,.5,0.))
	var source_count:=0;var safe_count:=0;var terrain_rejected:=0;var wet_rejected:=0
	var probes:=PackedByteArray()
	if cached:probes.resize(PROBE_GRID.x*PROBE_GRID.y);probes.fill(0)
	var attempts:=0;var surface_queries:=0;var water_queries:=0;var cache_hits:=0
	var offsets:=[-2.5,0.,2.5]
	for z in SIZE.y:
		for x in SIZE.x:
			var c:=raw.get_pixel(x,z)
			if c.a<=0.:continue
			source_count+=1
			# Source is still exactly 10m. Each 5m child retains the same
			# source signal, but independently passes actual dry grass coverage.
			for cz in 2:
				for cx in 2:
					var sub:=Vector2i(x*2+cx,z*2+cz)
					var p:=MINIMUM+(Vector2(sub)+Vector2(.5,.5))*MASK_STEP
					var all_grass:=true;var all_dry:=true
					for ix in 3:
						for iz in 3:
							var q:=p+Vector2(float(offsets[ix]),float(offsets[iz]))
							# Adjacent 5m children share exact float-compatible 2.5m
							# boundary probes. Integer grid identity is not spatial
							# approximation and the original source query uses q.
							var key:=(sub.y*2+iz)*PROBE_GRID.x+sub.x*2+ix
							var classification:int=probes[key] if cached else 0
							attempts+=1
							if classification==0:
								surface_queries+=1
								if source.surface_kind(q.x,q.y)!="GRASS":classification=2
								else:
									water_queries+=1
									classification=3 if source.lake_distance(q.x,q.y)<=1.30 else 1
								if cached:probes[key]=classification
							else:cache_hits+=1
							# Keep exact original branch precedence and early break.
							# A wet surface classified WATER remains terrain-rejected.
							if classification==2:all_grass=false;break
							if classification==3:all_dry=false;break
						if not all_grass or not all_dry:break
					if not all_dry:wet_rejected+=1
					if not all_grass:terrain_rejected+=1
					if not all_dry or not all_grass:continue
					image.set_pixelv(sub,c);safe_count+=1
	if probe_diagnostics is Dictionary:probe_diagnostics.merge({"cached":cached,"attempted_probes":attempts,"surface_queries":surface_queries,"water_queries":water_queries,"cache_hits":cache_hits,"cache_bytes":probes.size(),"elapsed_usec":Time.get_ticks_usec()-start_usec},true)
	print("IRISH SATELLITE candidate subcells source=",source_count," safe=",safe_count," terrain_rejected=",terrain_rejected," water_rejected=",wet_rejected)
	if source_count!=10107 or safe_count<1000:return {}
	return {"image":image,"source_count":source_count,"safe_count":safe_count,"terrain_rejected":terrain_rejected,"wet_rejected":wet_rejected,"raw_sha":RAW_SHA,"actual_mask_sha":digest(image.get_data()),"physics_writes":0,"mask_step":MASK_STEP}

# Exact original stock production algorithm; no cache, allocation or extra probe counters.
static func _prepare_legacy(source:Node3D)->Dictionary:
	var raw:=decode()
	if raw==null:return {}
	var image:=Image.create(MASK_SIZE.x,MASK_SIZE.y,false,Image.FORMAT_RGBA8)
	image.fill(Color(.5,.5,.5,0.))
	var source_count:=0;var safe_count:=0;var terrain_rejected:=0;var wet_rejected:=0
	for z in SIZE.y:
		for x in SIZE.x:
			var c:=raw.get_pixel(x,z)
			if c.a<=0.:continue
			source_count+=1
			# Source is still exactly 10m. Each 5m child retains the same
			# source signal, but independently passes actual dry grass coverage.
			for cz in 2:
				for cx in 2:
					var sub:=Vector2i(x*2+cx,z*2+cz)
					var p:=MINIMUM+(Vector2(sub)+Vector2(.5,.5))*MASK_STEP
					var all_grass:=true;var all_dry:=true
					for dx in [-2.5,0.,2.5]:
						for dz in [-2.5,0.,2.5]:
							var q:=p+Vector2(dx,dz)
							if source.surface_kind(q.x,q.y)!="GRASS":all_grass=false;break
							if source.lake_distance(q.x,q.y)<=1.30:all_dry=false;break
						if not all_grass or not all_dry:break
					if not all_dry:wet_rejected+=1
					if not all_grass:terrain_rejected+=1
					if not all_dry or not all_grass:continue
					image.set_pixelv(sub,c);safe_count+=1
	print("IRISH SATELLITE candidate subcells source=",source_count," safe=",safe_count," terrain_rejected=",terrain_rejected," water_rejected=",wet_rejected)
	if source_count!=10107 or safe_count<1000:return {}
	return {"image":image,"source_count":source_count,"safe_count":safe_count,"terrain_rejected":terrain_rejected,"wet_rejected":wet_rejected,"raw_sha":RAW_SHA,"actual_mask_sha":digest(image.get_data()),"physics_writes":0,"mask_step":MASK_STEP}
