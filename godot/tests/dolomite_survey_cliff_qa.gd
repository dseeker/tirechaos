extends SceneTree
## Actual game stage with adaptive visual source map; physical solver and
## original measured geometry preserved. Visual mesh sampled in headless.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world;var p:=w.regional_profile as DolomiteSurveyTerrain;var stream:RegionalTerrainStream=w.regional_stream
	check(p!=null and p.loaded and stream.survey_cliff_spacings.size()==1024 and w.ground_material.get_shader_parameter("survey_cliffs")==true,"actual game loaded complete measured adaptive visual tile source and normal texture")
	if p==null:quit(3);return
	var counts:Dictionary={};var triangles:=0
	for k in stream.survey_cliff_spacings:
		var step:int=stream.survey_cliff_spacings[k];counts[step]=int(counts.get(step,0))+1;triangles+=2*(160/step)*(160/step)
	check(counts.get(2)==57 and counts.get(4)==496 and counts.get(8)==375 and counts.get(16)==96 and triangles==2636000,"all1024 actual measured slope/error selected tiles, 2.636M source visual triangles")
	check(p.fine_spacing_m==1 and p.coarse_spacing_m==16 and absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001,"physical 1m terrain and exact survey summit unchanged")
	check(((DolomiteVisuals.physical() and w.env.sky.sky_material is PhysicalSkyMaterial) or (not DolomiteVisuals.physical() and w.env.sky.sky_material is ProceduralSkyMaterial)) and w.env.fog_density<.00008,"actual clear-air physical sky and sharper regional haze")
	var source:=load(DolomiteSurveyCliffDetail.PATH+"schlern_source_normals.png") as Texture2D;var im:=source.get_image();if im.is_compressed():im.decompress()
	check(im.get_width()==3361 and im.get_height()==3361,"actual native 2.5m source normal texture full registered footprint")
	# Test actual source directions at independent exact native posts.
	var err_normal:=0.0
	for x in [220,800,1020,1500,1680,1900,2400,2900]:
		for z in [410,890,1360,1700,2050,2500,3100]:
			var pos:=p.field.origin+Vector2(x,z)*2.5;var c:=im.get_pixel(x,z)
			var no:=Vector3(c.r*2.0-1.0,c.g*2.0-1.0,c.b*2.0-1.0).normalized()
			var expect:=Vector3(p.height(pos.x-2.5,pos.y)-p.height(pos.x+2.5,pos.y),5.0,p.height(pos.x,pos.y-2.5)-p.height(pos.x,pos.y+2.5)).normalized()
			err_normal=maxf(err_normal,rad_to_deg(acos(clampf(no.dot(expect),-1,1))))
	check(err_normal<.6,"actual original measured directional normal decoding error <0.6deg: "+str(err_normal))
	# Build actual optimized emitted meshes, sample every vertex against
	# measured profile. Native GL calls exactly this same array path.
	var sampled:Dictionary={};var max_error:=0.0
	for k in stream.survey_cliff_spacings:
		var step:int=stream.survey_cliff_spacings[k]
		if sampled.has(step):continue
		var mesh:=stream._survey_visual_mesh(k,step);var a:Array=mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var oo:=stream._origin(k)
		for vertex in vv:max_error=maxf(max_error,absf(vertex.y-p.height(oo.x+vertex.x,oo.z+vertex.z)))
		check(vv.size()==(160/step+1)*(160/step+1) and a[Mesh.ARRAY_INDEX].size()==6*(160/step)*(160/step),"actual emitted adaptive "+str(step)+"m mesh vertex/index size")
		sampled[step]=true
	check(max_error<.001,"actual emitted world positions match original bilinear source <1mm: "+str(max_error))
	# Independent seam pair connectors for all nested grid spacings. Exact
	# polyline heights preserved, no arbitrary below-ground wall.
	var seam_ok:=true;var seam_pairs:=0
	for zz in 32:
		for xx in range(31):
			var key:=Vector2i(xx,zz);var next:=key+Vector2i.RIGHT;var sa:int=stream.survey_cliff_spacings[key];var sb:int=stream.survey_cliff_spacings[next]
			if sa==sb:continue
			if seam_pairs>=120:break
			var o:=p.minimum+Vector2(next)*160;var geom:=RegionalLodSeam.edge_geometry(p,o,Vector2.DOWN,sa,sb)
			for vertex:Vector3 in geom.vertices:
				var t:=vertex.z-o.y;var h0:=RegionalLodSeam.edge_height(p,o,Vector2.DOWN,t,sa);var h1:=RegionalLodSeam.edge_height(p,o,Vector2.DOWN,t,sb)
				seam_ok=seam_ok and vertex.y>=minf(h0,h1)-.0003 and vertex.y<=maxf(h0,h1)+.0003
			seam_pairs+=1
	check(seam_ok and seam_pairs>=100,"actual measured mixed-LOD connector lies strictly between real source edge curves at "+str(seam_pairs)+" independent steep seams")
	# Actual Jolt physical ground independent spatial rays after stream.
	var max_jolt:=0.0
	for q in [Vector2(-12,0),Vector2(-340,-1460),Vector2(-300,-700),Vector2(1000,-1400),Vector2(-1800,-900),Vector2(800,1200),Vector2(-1900,1000),Vector2(1800,1200)]:
		var height:=p.collision_height(q.x,q.y);w.sync_region(Vector3(q.x,height,q.y));await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,height+20,q.y),Vector3(q.x,height-20,q.y),1)
		var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider")!=w.surface:max_jolt=INF
		else:max_jolt=maxf(max_jolt,absf(float(hit.position.y)-height))
	check(max_jolt<.025,"actual Jolt physical ground matches unchanged measured mesh at independent landmarks: "+str(max_jolt))
	print("SCHLERN CLIFF QA ",checks-bad,"/",checks," stream ",JSON.stringify(stream.snapshot()));quit(bad)
