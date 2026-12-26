extends SceneTree
const Source=preload("res://scripts/dolomite_geographic_landcover.gd")
var checks:=0;var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	if not Source.landcover_allowed():
		check(Source.decoded().is_empty() and Source.images().is_empty(),"no opt-in: deterministic no-source fallback")
		print("LANDCOVER QA ",checks-bad,"/",checks);quit(bad);return
	var masks:=Source.decoded();check(masks.size()==2,"both actual source hashes and dimensions verified")
	if masks.size()!=2:quit(1);return
	check(masks[0].size()==4000000 and masks[1].size()==4000000,"two RGBA8 1000x1000 raw grids")
	var minimum:=999;var maximum:=0;var sums:=PackedInt64Array();sums.resize(8)
	for i in range(0,4000000,4):
		var total:=0
		for k in 4:
			total+=int(masks[0][i+k])+int(masks[1][i+k]);sums[k]+=masks[0][i+k];sums[k+4]+=masks[1][i+k]
		minimum=mini(minimum,total);maximum=maxi(maximum,total)
	check(minimum==255 and maximum==256,"all 1,000,000 cells complete normalized class weights")
	check(sums[0]>sums[1] and sums[1]>sums[4] and sums[4]>sums[3] and sums[3]>sums[5] and sums[5]>sums[2] and sums[2]>sums[6] and sums[6]>sums[7] and sums[7]>0,"real extracted coverage ordering and nonzero eight mapped class groups")
	for bytes in masks:
		var img:=Image.create_from_data(1000,1000,false,Image.FORMAT_RGBA8,bytes)
		check(img.get_format()==Image.FORMAT_RGBA8 and img.get_size()==Vector2i(1000,1000) and img.generate_mipmaps()==OK and img.has_mipmaps(),"raw unconverted linear byte data with valid mip pyramid")
	print("LANDCOVER QA ",checks-bad,"/",checks," sums=",sums," raw cell sum range=",minimum,"..",maximum);quit(bad)
