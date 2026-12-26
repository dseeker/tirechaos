extends SceneTree
# Derived from actual fictional Caldera profile at 8m. No DEM/survey claim.
const SIZE:=512
const ORIGIN:=-2048
const STEP:=8
const FOLDER:="res://assets/elevation/caldera/terrain3d/"
func _initialize()->void:
	var eroded:="--caldera-eroded" in OS.get_cmdline_user_args()
	var profile:CalderaRadialRegion=CalderaErodedRegion.new() if eroded else CalderaRadialRegion.new()
	var folder:=CalderaTerrain3DBridge.ERODED_FOLDER if eroded else FOLDER
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	profile.configure(3)
	profile.enable_rugged_geology()
	var heights:=PackedFloat32Array();heights.resize(SIZE*SIZE)
	var controls:=PackedByteArray();controls.resize(SIZE*SIZE*4)
	for z in SIZE:
		for x in SIZE:
			heights[z*SIZE+x]=profile.height(ORIGIN+x*STEP,ORIGIN+z*STEP)
	for z in SIZE:
		for x in SIZE:
			var i:=z*SIZE+x
			var dx:=(heights[z*SIZE+maxi(0,x-1)]-heights[z*SIZE+mini(SIZE-1,x+1)])/(STEP*2.)
			var dz:=(heights[maxi(0,z-1)*SIZE+x]-heights[mini(SIZE-1,z+1)*SIZE+x])/(STEP*2.)
			var slope:=1.0-Vector3(dx,1,dz).normalized().y
			var rock:=smoothstep(.13,.42,slope)
			var scoria:=profile.coarse_noise.get_noise_2d(ORIGIN+x*STEP,ORIGIN+z*STEP)*.5+.5
			var base:=0
			var overlay:=1 if rock>.12 else 2
			var weight:=rock if overlay==1 else smoothstep(.40,.73,scoria)*.73
			controls.encode_u32(i*4,(base<<27)|(overlay<<22)|(roundi(weight*255.)<<14))
	var h:=FileAccess.open(folder+"height.bin",FileAccess.WRITE);h.store_buffer(heights.to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE));h.close()
	var c:=FileAccess.open(folder+"control.bin",FileAccess.WRITE);c.store_buffer(controls.compress(FileAccess.COMPRESSION_DEFLATE));c.close()
	var source:=FileAccess.get_sha256("res://scripts/caldera_radial_region.gd")
	var manifest:={"origin_m":ORIGIN,"spacing_m":STEP,"size":SIZE,"profile_checksum":source,"rugged":true,"description":"Fictional authored CalderaRadialRegion, exact sampled posts, visual only; no surveyed terrain claim."}
	if eroded:
		manifest.eroded=true;manifest.erosion_checksum=FileAccess.get_sha256("res://scripts/caldera_eroded_region.gd")
	var m:=FileAccess.open(folder+"manifest.json",FileAccess.WRITE);m.store_string(JSON.stringify(manifest,"\t")+"\n")
	print("CALDERA BAKE ",SIZE*SIZE," exact authored posts, source sha256 ",source);quit()
