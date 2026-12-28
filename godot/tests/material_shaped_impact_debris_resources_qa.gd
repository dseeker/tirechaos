extends SceneTree
## Lightweight actual resource proof. No terrain, physics scene, or visual
## acceptance claim. Actual player collision matches must follow on GPU/Web.
const Chips=preload("res://scripts/material_impact_chips.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var active:=Chips.enabled()
	for role in Chips.ROLES:
		var signatures:Dictionary={}
		for i in Chips.VARIANTS:
			var mesh:=Chips.mesh(role,i)
			var points:=PackedStringArray();var edges:Dictionary={};var volume:=0.;var valid:=mesh.get_surface_count()==2
			var triangles:=0
			for surface in mesh.get_surface_count():
				var arrays:=mesh.surface_get_arrays(surface)
				var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
				var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
				triangles+=verts.size()/3
				valid=valid and verts.size()==normals.size() and uv.size()==verts.size() and tangents.size()==verts.size()*4
				for v in verts:valid=valid and v.is_finite();points.append(str(v.snapped(Vector3.ONE*.0001)))
				for tri in range(0,verts.size(),3):
					var va:=verts[tri];var vb:=verts[tri+1];var vc:=verts[tri+2]
					volume+=va.dot(vb.cross(vc))/6.
					valid=valid and (vb-va).cross(vc-va).length()>.00000001
					for j in 3:
						var edge:PackedStringArray=[str(verts[tri+j].snapped(Vector3.ONE*.000001)),str(verts[tri+(j+1)%3].snapped(Vector3.ONE*.000001))]
						edge.sort();var key:="|".join(edge);edges[key]=int(edges.get(key,0))+1
				for n in normals:valid=valid and n.is_finite() and n.length()>.95
				for t in tangents:valid=valid and is_finite(t)
				var m:=mesh.surface_get_material(surface) as StandardMaterial3D
				valid=valid and is_instance_valid(m) and m.albedo_texture!=null and m.normal_enabled and m.normal_texture!=null and m.roughness_texture!=null and not m.emission_enabled
			var aabb:=mesh.get_aabb()
			valid=valid and edges.values().all(func(n):return n==2) and absf(volume)>.0000001 and triangles==20 and aabb.size.x>.03 and aabb.size.y>.001 and aabb.size.z>.01 and aabb.size.x<.16 and aabb.size.y<.09 and aabb.size.z<.09
			check(valid and mesh==Chips.mesh(role,i),"actual small non-emissive closed textured ArrayMesh and cached resource %s/%d"%[role,i])
			points.sort();signatures["|".join(points).sha256_text()]=true
		check(signatures.size()==3,"three actually different irregular silhouettes, not palette swaps: "+role)
	check(ImpactSpectacle.LIVE_CAP==4 and TireTerrainFX.ROCK_CAP==3,"existing event caps unchanged")
	for low in [false,true]:
		for count in [1,2,3,28,30,32,72,90]:
			var split:=Chips.split(count,low);var sum:=0
			for c in split:sum+=c
			check(sum==count and split.size()<= (2 if low else 3),"exact total visual count through material variant split")
	for low in [false,true]:
		for kind in 3:
			var settings:=ImpactSpectacle.profile(90.,33.,low,.4)
			var fx:=ImpactSpectacle.new();root.add_child(fx);fx.configure(Vector3(7,0,1),kind,settings)
			var chip_count:=0;var groups:=0;var dust_count:=0;var streak_count:=0
			var texture_valid:=true
			for c in fx.get_children():
				if not c is CPUParticles3D:continue
				if c.mesh is QuadMesh:
					if c.lifetime>1.:dust_count+=c.amount
					else:streak_count+=c.amount
				else:
					chip_count+=c.amount;groups+=1
					texture_valid=texture_valid and (c.mesh is ArrayMesh if active else c.mesh is BoxMesh)
					check(is_equal_approx(c.lifetime,.83) and c.gravity==Vector3(0,-9.82,0) and c.one_shot and c.local_coords==false,"existing ballistic burst motion retained")
			check(chip_count==settings.chips and groups==((2 if low else 3) if active else 1),"original chip count budget; shape-specific emitter split only active")
			check(texture_valid and dust_count==settings.dust and streak_count==settings.streaks,"existing complete dust/streak counts; chip resource backend matches exact flag")
			check(settings.get("chip_backend","legacy") == ("material_shaped_pbr" if active else "legacy"),"flag reports actual selected material visual backend")
			fx.queue_free()
		var t:=TireTerrainFX.new();root.add_child(t);t.initialize(low);t.build_rolling_dust()
		var original:=t.dust
		check(t.get_child_count()==1 and original.mesh is QuadMesh and t.rolling_dust_snapshot().solid_clumps==0,"continuous rolling retains single fine dust billboard")
		var report:=t.rock_hit(Vector3.ZERO,Vector3(8,0,0),5.,2.,.3,1.)
		check(report.particles>0 and report.get("chip_backend","legacy")==("material_shaped_pbr" if active else "legacy"),"actual rock-hit profile continues to request visible hard-contact flecks")
		if active:
			var burst:=t.build_material_rock_burst(report.particles,report.visual_strength,Vector3(8,0,0),.3)
			var count:=0;var good:=burst.get_child_count()==(2 if low else 3) and burst.is_in_group(TireTerrainFX.ROCK_GROUP)
			for p in burst.get_children():
				count+=p.amount;good=good and p.mesh is ArrayMesh and p.local_coords==false and p.one_shot and p.gravity==Vector3(0,-9.82,0)
			check(good and count==report.particles and t.dust==original,"one existing event-cap group with material rubber fleck meshes; no lost chips")
		t.queue_free();await process_frame
	print("MATERIAL_DEBRIS_RESOURCE_QA ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
