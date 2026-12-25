class_name VoxelBasaltMesher
extends RefCounted
## Stylized eroded basalt/ash tube remnant, a true volumetric arch. The
## same pinned Transvoxel implementation bakes browser mesh variants.
const GRID:=32
const C:=Vector3(16,16,16)
const CUT_RADIUS:=3.2
const CUT_CENTERS:=[Vector3(-8.1,-3.0,0),Vector3(8.1,-3.0,0),Vector3(-6.0,-2.5,-4.8),Vector3(6.0,-2.5,4.8)]
const FAMILY_VARIANTS:=3

static func create_buffer(variant:=0)->Object:
	if not VoxelOutcropMesher.native_available():return null
	var b:Object=ClassDB.instantiate("VoxelBuffer")
	b.call("create",GRID,GRID,GRID)
	for z in GRID:
		for y in GRID:
			for x in GRID:
				var p:=Vector3(x,y,z)-C
				# Uneven blocky tube wall, flat lower seats and tapered crown.
				var px:=p.x+.35*sin(p.y*.59)+.22*sin(p.z*1.1)
				var depth:=5.8+.55*sin(p.x*.62)-.30*absf(p.x)/10.0
				var section:=pow(pow(absf(px)/10.1,3.8)+pow(absf(p.z)/depth,3.8),1.0/3.8)
				var crown:=7.5-.24*absf(px)-.12*absf(p.z)+.68*sin(px*.56+p.z*.4)
				var d:=maxf((section-1.0)*5.5,maxf(-p.y-7.9,p.y-crown))
				# Small asymmetric fractures and worn horizontal flow layers.
				d+=.37*sin(p.x*1.35+p.z*.69)+.23*sin(p.y*1.7+p.x*.18)+.21*absf(sin(p.z*1.51-p.y*.27))
				if variant==1:
					# Thick low lava-tube wall, deeper layered flow and broad foot.
					var xx:=p.x+.48*sin(p.y*.54)+.22*sin(p.z*.86)
					var dep:=7.2+.65*sin(p.x*.44)-.30*absf(p.x)/10.0
					var shape1:=pow(pow(absf(xx)/10.6,4.2)+pow(absf(p.z)/dep,4.2),1.0/4.2)
					var cap1:=6.4-.18*absf(xx)-.12*absf(p.z)+.68*sin(xx*.47+p.z*.51)
					d=maxf((shape1-1.0)*5.5,maxf(-p.y-7.9,p.y-cap1))
					d+=.32*sin(p.x*1.58+p.z*.72)+.30*sin(p.y*1.62-p.x*.28)+.15*absf(sin(p.z*1.4+p.y*.34))
				elif variant==2:
					# Narrow eroded fin with a taller asymmetric window opening.
					var xx:=p.x+.10*p.y+.52*sin(p.z*.68)
					var dep:=4.6+.65*sin(p.x*.72)-.22*absf(p.x)/9.0
					var shape2:=pow(pow(absf(xx)/8.8,3.2)+pow(absf(p.z)/dep,3.2),1.0/3.2)
					var cap2:=8.4-.24*absf(xx)-.15*absf(p.z)+.62*sin(xx*.66-p.z*.40)
					d=maxf((shape2-1.0)*4.9,maxf(-p.y-7.9,p.y-cap2))
					d+=.32*sin(p.x*1.13-p.z*.66)+.24*sin(p.y*1.93+p.x*.25)+.35*absf(sin(p.z*1.5-p.y*.21))
				b.call("set_voxel_f",clampf(d,-1.0,1.0),x,y,z,1)
	var tool:Object=b.call("get_voxel_tool")
	tool.set("channel",1);tool.set("mode",1)
	# Real carved passage exits through both ends and opens to bottom.
	# The resulting roof and two independent footing silhouettes remain.
	if variant==1:tool.call("do_path",PackedVector3Array([C+Vector3(-.35,-4.4,-13),C+Vector3(.25,-4.3,13)]),PackedFloat32Array([4.7,4.5]))
	elif variant==2:tool.call("do_path",PackedVector3Array([C+Vector3(.5,-3.9,-13),C+Vector3(-.4,-4.0,13)]),PackedFloat32Array([4.35,4.1]))
	else:tool.call("do_path",PackedVector3Array([C+Vector3(.1,-3.8,-13),C+Vector3(-.25,-3.7,13)]),PackedFloat32Array([5.4,5.1]))
	return b
static func cut_centers(variant:int)->Array:
	if variant==1:return [Vector3(-8.8,-3.0,0),Vector3(8.8,-3.0,0),Vector3(-6.5,-2.8,-6.1),Vector3(6.5,-2.8,6.1)]
	if variant==2:return [Vector3(-6.9,-3.2,0),Vector3(6.9,-3.2,0),Vector3(-5.0,-2.5,-3.7),Vector3(5.0,-2.5,3.7)]
	return CUT_CENTERS
static func carve(buffer:Object,sector:int,variant:=0)->void:
	assert(sector>=1 and sector<=4)
	var tool:Object=buffer.call("get_voxel_tool")
	tool.set("channel",1);tool.set("mode",1)
	tool.call("do_sphere",C+cut_centers(variant)[sector-1],[CUT_RADIUS,2.9,2.7][clampi(variant,0,2)])
static func baked_unit(state:int,variant:=0)->ArrayMesh:
	var path:="res://assets/voxel/basalt_state_%d.res"%state if variant==0 else "res://assets/voxel/basalt_variant_%d_state_%d.res"%[variant,state]
	return load(path) as ArrayMesh if ResourceLoader.exists(path) else null
static func sector(local:Vector3,radius:float,variant:=0)->int:
	var p:=local/radius*10.0
	var best:=INF
	var which:=1
	var centers:=cut_centers(variant)
	for i in centers.size():
		var d:=p.distance_squared_to(centers[i])
		if d<best:best=d;which=i+1
	return which
