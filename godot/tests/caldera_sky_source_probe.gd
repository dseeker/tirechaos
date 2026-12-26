extends SceneTree
func _initialize()->void:
	var image:=Image.load_from_file("res://assets/skies/kloofendal_48d_partly_cloudy_puresky.hdr")
	if image==null or image.is_empty():quit(1);return
	print("HDR_FORMAT ",image.get_size()," ",image.get_format())
	for frac in [.30,.42,.46,.48,.49,.5,.51,.52,.55,.60,.65,.7,.8,.9,.95]:
		var y:=int(frac*(image.get_height()-1));var mirror:=int((1-frac)*(image.get_height()-1))
		var r:=Vector3.ZERO;var err:=0.0;var variance:=0.0;var count:=0
		for x in range(0,image.get_width(),4):
			var c:=image.get_pixel(x,y);var m:=image.get_pixel(x,mirror)
			var v:=Vector3(c.r,c.g,c.b);r+=v;err+=v.distance_to(Vector3(m.r,m.g,m.b));variance+=v.length_squared();count+=1
		print("HDR_ROW ",frac," mean=",r/count," mean_mirror_difference=",err/count," variance=",variance/count-(r/count).length_squared())
	quit()
