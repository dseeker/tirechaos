extends SceneTree
# Source-only geography qualification, before any actual tire route.
const G=preload("res://scripts/irish_glacial_meadow_relief.gd")
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const ORIGINAL_SHA:="21287ba16e1cbe0cc1387ba3d505a8bdb773e85834705e5309fdf221a82c66b5"
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func sample_pair(p:IrishRegionalTerrain,q:Vector2)->Vector2:
	p.glacial_meadow_active=false;var h0:=p.height(q.x,q.y)
	p.glacial_meadow_active=true;var h1:=p.height(q.x,q.y)
	return Vector2(h0,h1)
func _initialize()->void:
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_glacial_meadow_relief")
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var active:=p.glacial_meadow_active
	check(p.opw_field_relief_active and p.lower_brook_active and p.far_geomorph_active,"actual parent terrain and OPW")
	check(active==requested,"actual independent flag and explicit negative")
	var original:=PackedFloat64Array()
	var protected:=0;var protected_errors:=0;var wet_errors:=0;var changed:=0;var max_delta:=0.;var min_delta:=0.;var source_valid:=0;var source_invalid:=0
	for x in range(-160,1281,8):
		for z in range(-480,481,8):
			var q:=Vector2(x,z)
			p.glacial_meadow_active=false;var h0:=p.height(q.x,q.y)
			p.glacial_meadow_active=true;var h1:=p.height(q.x,q.y)
			original.append(h0);var delta:=h1-h0
			if OPW.protection(q.x,q.y,true)==0.:
				protected+=1
				if delta!=0.:protected_errors+=1
			if p.meadow_water_site_at(q.x,q.y)>=0 and delta!=0.:wet_errors+=1
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(original.to_byte_array())
	var digest:=h.finish().hex_encode()
	check(digest==ORIGINAL_SHA,"actual whole grid baseline exact")
	var sectors:Array=[]
	for s:Dictionary in G.SECTORS:
		var q:Vector2=s.world
		var sector_changed:=0;var sector_max:=0.;var sector_min:=0.;var sector_grade:=0.;var stock_grade:=0.;var source_slope:=0.
		var invalid:=0;var valid:=0;var ups:=0;var down:=0
		for x in range(int(q.x)-80,int(q.x)+81,2):
			for z in range(int(q.y)-80,int(q.y)+81,2):
				var t:=Vector2(x,z)
				var h0h1:=sample_pair(p,t);var delta:=h0h1.y-h0h1.x
				if absf(delta)>.1:
					sector_changed+=1;changed+=1
				sector_max=maxf(sector_max,delta);sector_min=minf(sector_min,delta)
				if G.local_weight(t,s)>0.:
					var v:float=p.opw_field_relief.local_source_contour(String(s.source),Vector2(s.source_center)+(t-q).rotated(-deg_to_rad(float(s.angle_deg))))
					if is_finite(v):valid+=1;source_valid+=1
					else:invalid+=1;source_invalid+=1
				if absf(delta)<=.00001:continue
				for e:Vector2 in [Vector2(2,0),Vector2(0,2)]:
					var other:=sample_pair(p,t+e)
					sector_grade=maxf(sector_grade,absf(other.y-h0h1.y)/2.)
					stock_grade=maxf(stock_grade,absf(other.x-h0h1.x)/2.)
					if e.x>0.:
						var grade:float=(other.y-h0h1.y)/2.;var base:float=(other.x-h0h1.x)/2.
						if grade>.04 and grade-base>.04:ups+=1
						if grade< -.04:down+=1
		var transects:Array=[]
		for lateral in [-24.,-12.,0.,12.,24.]:
			var values:Array=[]
			var rise:=0.;var fall:=0.;var actual_up:=0;var actual_down:=0;var changed_up:=0;var switch_count:=0;var sign_last:=0
			var prev:=Vector2.ZERO
			for i in range(-80,81,2):
				var t:=q+Vector2(float(i),float(lateral))
				var pair:=sample_pair(p,t)
				if i> -80:
					var grade:float=(pair.y-prev.y)/2.;var old:float=(pair.x-prev.x)/2.
					if grade>.04:
						actual_up+=1;rise+=pair.y-prev.y
						if grade-old>.04 and absf(pair.y-pair.x)>.1:changed_up+=1
					if grade< -.04:actual_down+=1;fall+=prev.y-pair.y
					var sign_now:=1 if grade>.04 else (-1 if grade< -.04 else 0)
					if sign_now!=0 and sign_last!=0 and sign_now!=sign_last:switch_count+=1
					if sign_now!=0:sign_last=sign_now
				values.append([pair.x,pair.y]);prev=pair
			transects.append({"lateral":lateral,"rise":rise,"fall":fall,"ups":actual_up,"downs":actual_down,"source_changed_ups":changed_up,"switches":switch_count,"samples":values})
		check(valid>1000 and invalid==0,"actual complete source sector "+String(s.id))
		check(sector_changed>500 and sector_max>1.5 and sector_grade<.75,"bounded real physical sector changes "+String(s.id))
		check(ups>10 and down>10,"actual source-caused new uphill grades plus downhill "+String(s.id))
		max_delta=maxf(max_delta,sector_max);min_delta=minf(min_delta,sector_min)
		sectors.append({"id":s.id,"world":[q.x,q.y],"changed":sector_changed,"min_delta":sector_min,"max_delta":sector_max,"max_grade":sector_grade,"stock_max_grade":stock_grade,"changed_ups":ups,"downs":down,"source_valid":valid,"source_invalid":invalid,"transects":transects})
	var water_checks:=0
	for site:Dictionary in p.meadow_pond_sites:
		var q:Vector2=site.center;var r:Vector2=site.radii
		for x in range(-ceili(4.6*r.x),ceili(4.6*r.x)+1,4):
			for z in range(-ceili(4.6*r.y),ceili(4.6*r.y)+1,4):
				var a:=q+Vector2(x,z)
				if ((a-q)/r).length()>4.6:continue
				var pair:=sample_pair(p,a);water_checks+=1
				if pair.x!=pair.y:wet_errors+=1
	for x in range(74,827,2):
		var c:=M.river_center(float(x),true)
		for dz in [-28.,-16.,-8.,0.,8.,16.,28.]:
			var a:=Vector2(x,c+dz);var pair:=sample_pair(p,a);water_checks+=1
			if pair.x!=pair.y:wet_errors+=1
	check(protected_errors==0 and wet_errors==0,"exact opening, protected field, pond and brook geometry")
	p.glacial_meadow_active=active
	print("IRISH_GLACIAL_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":active,"original_sha":digest,"protected":protected,"protected_errors":protected_errors,"water_checks":water_checks,"wet_errors":wet_errors,"changed":changed,"max_delta":max_delta,"min_delta":min_delta,"source_valid":source_valid,"source_invalid":source_invalid,"sectors":sectors}));quit(0 if failures.is_empty() else 1)
