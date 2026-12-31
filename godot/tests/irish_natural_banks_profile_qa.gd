extends SceneTree
## Actual profile/collision and visual tile selection only. No gameplay or GPU claim.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const LOD=preload("res://scripts/irish_meadow_render_lod.gd")
var failures:Array[String]=[]
var checks:=0
func check(ok:bool,name:String)->void:
	checks+=1
	if not ok:failures.append(name)
func _initialize()->void:
	var requested:bool=ExperimentalFeatures.runtime_requested(&"irish_meadow_natural_banks")
	var p:=IrishRegionalTerrain.new();p.configure(0)
	check(p.rolling_meadows_active,"rolling parent required for profile fixture")
	check(p.natural_banks_active==requested,"actual startup flag")
	var original:bool=p.natural_banks_active
	var ponds:Array=[]
	var river:Array=[]
	var untouched:Array=[]
	for active in [false,true]:
		p.natural_banks_active=active
		var plan:=LOD.spacings(p)
		var lod:=LOD.workload(plan,16)
		var pair:Array=[]
		for i in p.meadow_pond_sites.size():
			var site:Dictionary=p.meadow_pond_sites[i]
			var c:Vector2=site.center;var r:Vector2=site.radii
			var widths:Array=[];var shoulders:Array=[]
			var wet:=0;var sampled:=0;var mask_matches:=0;var tile_matches:=0
			for dx in range(-ceili(r.x*1.36),ceili(r.x*1.36)+1):
				for dz in range(-ceili(r.y*1.36),ceili(r.y*1.36)+1):
					var q:=c+Vector2(dx,dz)
					var is_wet:=p.meadow_water_site_at(q.x,q.y)==i
					var mask:=p.meadow_pond_canonical_depth(q.x,q.y,site)>.025
					sampled+=1
					if mask==is_wet:mask_matches+=1
					if is_wet:
						wet+=1
						var key:=Vector2i((q-p.minimum)/float(LOD.TILE))
						if int(plan.get(key,0))==LOD.WATER_SPACING:tile_matches+=1
			for a in 72:
				var ang:=TAU*float(a)/72.
				var direction:=Vector2(cos(ang),sin(ang))*r
				var max_wet:=0.
				var prev:=p.collision_height(c.x,c.y)
				var max_grade:=0.
				for step in range(1,65):
					var d:=float(step)*.05
					var q:=c+direction*d
					var h:=p.collision_height(q.x,q.y)
					if p.meadow_water_site_at(q.x,q.y)==i:max_wet=d
					max_grade=maxf(max_grade,absf(h-prev)/(direction.length()*.05))
					prev=h
				widths.append(max_wet);shoulders.append(max_grade)
			var depth:=float(site.level)-p.collision_height(c.x,c.y)
			check(p.meadow_water_site_at(c.x,c.y)==i,"pond center stays physical water")
			check(depth>.18 and depth<.30,"pond center shallow")
			check(tile_matches==wet,"all pond wet samples have exact 2m LOD")
			check(not active or mask_matches==sampled,"canonical render depth mask exactly matches physical pond query")
			check(shoulders.max()<.85,"pond shoulder physical slope <.85")
			pair.append({"site":i,"center":[c.x,c.y],"depth":depth,"wet":wet,"sampled":sampled,"mask_matches":mask_matches,"tile_matches":tile_matches,"radial_wet":widths,"shoulder_max":shoulders.max(),"shoulder_grades":shoulders})
		ponds.append({"active":active,"ponds":pair})
		var rows:Array=[];var centers_wet:=0;var wet_tiles:=0;var wet_posts:=0;var max_grade:=0.;var prev_level:=INF
		for x in range(116,793,2):
			var xf:=float(x);var center:=M.river_center(xf);var level:=M.river_level(xf)
			var left:=M.river_water_width(xf,-1.,active);var right:=M.river_water_width(xf,1.,active)
			var actual_center:=p.meadow_water_site_at(xf,center)==3
			if actual_center:centers_wet+=1
			check(level<prev_level,"brook longitudinal level strictly descending")
			prev_level=level
			var last_h:=p.collision_height(xf,center-25.)
			var actual_left:=0.;var actual_right:=0.
			for j in range(1,101):
				var z:=center-25.+float(j)*.5
				var h:=p.collision_height(xf,z)
				max_grade=maxf(max_grade,absf(h-last_h)/.5)
				last_h=h
				if p.meadow_water_site_at(xf,z)==3:
					wet_posts+=1
					if int(plan.get(Vector2i((Vector2(xf,z)-p.minimum)/float(LOD.TILE)),0))==LOD.WATER_SPACING:wet_tiles+=1
					if z<center:actual_left=maxf(actual_left,center-z)
					else:actual_right=maxf(actual_right,z-center)
			rows.append([xf,center,left,right,actual_left,actual_right,level-p.collision_height(xf,center)])
		check(centers_wet==rows.size(),"brook continuously wet at all center posts")
		check(wet_tiles==wet_posts,"all brook wet samples have 2m LOD")
		check(max_grade<.85,"brook physical shoulder slope <.85")
		river.append({"active":active,"rows":rows,"centers_wet":centers_wet,"wet_posts":wet_posts,"wet_tiles":wet_tiles,"max_grade":max_grade,"tile_workload":lod})
		var marks:Array=[]
		for x in range(-160,35,2):
			for z in range(-480,481,16):
				marks.append(p.height(float(x),float(z)))
		untouched.append(marks)
	check(untouched[0]==untouched[1],"all opening source posts exact")
	p.natural_banks_active=original
	print("NATURAL_BANKS_PROFILE "+JSON.stringify({"source_active":original,"requested":requested,"checks":checks,"failures":failures,"ponds":ponds,"brook":river,"opening_exact":untouched[0]==untouched[1],"opening_posts":untouched[0].size()}))
	quit(0 if failures.is_empty() else 1)
