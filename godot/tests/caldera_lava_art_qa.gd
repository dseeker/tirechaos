extends SceneTree
## Survey every physical lava pool, feeder and ring/fissure, including every
## compass bearing. CPU mirror of the exact visual shader, not GPU pixels.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func sample(profile:CalderaErodedRegion,pts:Array[Vector2],p:Vector2)->void:
	if profile.lava_signed_distance(p.x,p.y)<0.:pts.append(p)
func run()->void:
	var profile:=CalderaErodedRegion.new();profile.configure()
	var refined:=CalderaLavaArt.refined(profile)
	var sites:Array[Vector2]=[];var families:Dictionary={}
	for j in CalderaRadialRegion.RADIAL_POOLS.size():
		var pool:Vector4=CalderaRadialRegion.RADIAL_POOLS[j];var start:=sites.size()
		for ring in 10:
			for i in 36:
				var p:=Vector2(pool.x,pool.y)+Vector2.from_angle(TAU*i/36.)*Vector2(pool.z,pool.w)*(ring+.4)/10.
				sample(profile,sites,p)
		families["pool_%d"%j]=sites.size()-start
	for j in 3:
		var start:=sites.size()
		for i in 60:
			var r:=lerpf(75.,1580.,i/59.)
			var a:float=CalderaRadialRegion.FEEDERS[j]+.13*sin(r*.006+j*1.7)
			for offset in [-1.4,-.5,.4,1.3]:sample(profile,sites,CalderaRadialRegion.CRATER+Vector2.from_angle(a)*r+Vector2.from_angle(a+PI/2.)*offset)
		families["feeder_%d"%j]=sites.size()-start
	for j in 3:
		var start:=sites.size()
		for i in 360:
			var a:=TAU*i/360.;var radius:float=CalderaRadialRegion.FISSURE_R[j]+27.*sin(a*3.+j*1.2)+12.*sin(a*7.+j*.4)
			for offset in [-1.2,0.,1.2]:sample(profile,sites,CalderaRadialRegion.CRATER+Vector2.from_angle(a)*(radius+offset))
		families["fissure_%d"%j]=sites.size()-start
	var valid:=true;var sector_count:Dictionary={};var hot:=0.;var far_hot:=0.;var moving:=0;var max_hot:=0.;var bubbles:=0;var strong:=0;var cooled:=0;var changes:=0.
	for p in sites:
		var d:=profile.lava_signed_distance(p.x,p.y)
		var a:=CalderaLavaArt.field(p,d,4.0,.028,refined);var b:=CalderaLavaArt.field(p,d,7.0,.028,refined);var far:=CalderaLavaArt.field(p,d,4.0,.9,refined)
		valid=valid and a.is_finite() and b.is_finite() and far.is_finite()
		for k in 4:valid=valid and a[k]>=0. and a[k]<=1.00001 and far[k]>=0. and far[k]<=1.00001
		hot+=a.x;far_hot+=far.x;max_hot=maxf(max_hot,a.x);bubbles+=int(a.w>.03);strong+=int(a.x>.45);cooled+=int(a.x<.05);changes+=absf(a.x-b.x);moving+=int((a-b).length()>.04)
		var sector:=int(floorf(fposmod((p-CalderaRadialRegion.CRATER).angle()+TAU/16.,TAU)/(TAU/8.)))
		sector_count[sector]=sector_count.get(sector,0)+1
	check(valid and sites.size()>2500,"real all-family hazard sample is finite/bounded")
	check(families.size()==11 and families.values().all(func(n):return n>100),"all 5 pools, 3 feeders and 3 fissure groups surveyed")
	check(sector_count.size()==8 and sector_count.values().all(func(n):return n>100),"actual lava sampled in every compass bearing")
	check(hot/sites.size()<.22 and cooled>sites.size()*.55 and max_hot>.5 and strong>sites.size()*.01,"dark insulating crust predominates, restrained local incandescent fissures remain")
	check(far_hot/sites.size()<hot/sites.size()*1.50 and far_hot/sites.size()<.18,"subpixel fissures conserve apparent glowing area rather than filling distant lava")
	check(moving>sites.size()*.55 and changes/sites.size()>.018,"actual visual field evolves under coherent flow, without geometry movement")
	check(bubbles>0 and bubbles<sites.size()*.08,"bubble pulses are rare local events")
	for file in ["mountain.gdshader","mountain_web.gdshader"]:
		var s:Shader=load("res://shaders/"+file);check(s!=null and s.code.contains("caldera_lava_art.gdshaderinc") and s.code.contains("lava_field(p,radial_caldera_distance(p)"),file+" actual common field and unchanged SDF binding")
	check(load("res://assets/terrain/caldera_dark_rock_albedo.jpg") is Texture2D and load("res://assets/terrain/caldera_dark_rock_normal.jpg") is Texture2D and load("res://assets/terrain/caldera_dark_rock_roughness.jpg") is Texture2D,"actual licensed scan PBR inputs reused")
	if refined:
		var all_bank:=true;var varied_bank:=0;var bank_min:=1.;var bank_max:=0.;var old_hot:=0.;var dry_samples:=0;var outside_samples:=0
		for p in sites:
			var sdf:=profile.lava_signed_distance(p.x,p.y);old_hot+=CalderaLavaArt.field(p,sdf,4.,.028).x
			all_bank=all_bank and CalderaLavaArt.bank_weight(p,sdf)==0.
			for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				for offset in [1.0,2.4,4.0,6.0]:
					var q:Vector2=p+dir*offset;var d:=profile.lava_signed_distance(q.x,q.y)
					if d<0.:continue
					var weight:=CalderaLavaArt.bank_weight(q,d)
					if d>=2.4:all_bank=all_bank and weight==0.;outside_samples+=1;continue
					dry_samples+=1;bank_min=minf(bank_min,weight);bank_max=maxf(bank_max,weight);varied_bank+=int(weight>.05 and weight<.95)
		check(all_bank and dry_samples>1000 and outside_samples>1000 and bank_max-bank_min>.8 and varied_bank>dry_samples*.20,"irregular nonemissive cooled bank has bounded actual dry-only extent")
		check(hot<old_hot*.86,"sealing reduces continuous incandescent fracture area without changing SDF")
		print("REFINED_BANK ",JSON.stringify({"min":bank_min,"max":bank_max,"varied":varied_bank,"actual_dry_samples":dry_samples,"outside_extent_samples":outside_samples,"prior_hot":old_hot/sites.size(),"refined_hot":hot/sites.size()}))
	print("LAVA_ART_SURVEY ",JSON.stringify({"sites":sites.size(),"families":families,"sectors":sector_count,"mean_hot":hot/sites.size(),"mean_far_hot":far_hot/sites.size(),"peak_hot":max_hot,"cooled_fraction":float(cooled)/sites.size(),"strong_fraction":float(strong)/sites.size(),"moving_fraction":float(moving)/sites.size(),"mean_hot_change":changes/sites.size(),"bubble_fraction":float(bubbles)/sites.size()}))
	print("CALDERA LAVA ART QA ",tests," checks, ",failures," failures")
	quit(int(failures>0))
