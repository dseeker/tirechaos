extends SceneTree
# Complete native 2m playable lattice. Independent latched source toggles
# only for pure geometry diagnosis, no game/physics state.
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const FAR=preload("res://scripts/irish_far_geomorphology.gd")
const GLACIAL=preload("res://scripts/irish_glacial_meadow_relief.gd")
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	if not p.opw_field_relief_active or not p.lower_brook_active or not p.far_geomorph_active:quit(2);return
	var glacial:=p.glacial_meadow_active
	p.glacial_meadow_active=false
	var counts:={"opw_nonzero":0,"opw_gt_point1":0,"opw_gt_point5":0,"opw_gt_1":0,"far_nonzero":0,"far_gt_point1":0,"far_gt_1":0,"protected_neither":0,"neither_nonzero":0,"overlap_errors":0,"wet":0,"wet_changed":0,"all_posts":0,"glacial_gt_point1":0}
	var region:={"early_x116":0,"central_playable_x116_840":0,"far_flanks_x116_840":0,"lower_x840":0}
	var influenced:={"early_x116":0,"central_playable_x116_840":0,"far_flanks_x116_840":0,"lower_x840":0}
	var max_opw:=0.;var max_far:=0.
	for x in range(-160,1281,2):
		for z in range(-480,481,2):
			counts.all_posts+=1
			var key:="early_x116" if x<=116 else ("lower_x840" if x>=840 else ("central_playable_x116_840" if absf(z)<=220. else "far_flanks_x116_840"))
			region[key]+=1
			var w:=FAR.weight(float(x),float(z))
			var m:=OPW.protection(float(x),float(z),true)
			var wet:bool=p.meadow_water_site_at(float(x),float(z))>=0
			if wet:counts.wet+=1
			if w>0. and m>0.:counts.overlap_errors+=1
			var delta:=0.
			if w>0.:
				var h1:=p.height(float(x),float(z))
				p.far_geomorph_active=false;var h0:=p.height(float(x),float(z));p.far_geomorph_active=true
				delta=absf(h1-h0);max_far=maxf(max_far,delta)
				if delta>.0001:counts.far_nonzero+=1
				if delta>.1:counts.far_gt_point1+=1
				if delta>1.:counts.far_gt_1+=1
			elif m>0.:
				var h1:=p.height(float(x),float(z))
				p.opw_field_relief_active=false;var h0:=p.height(float(x),float(z));p.opw_field_relief_active=true
				delta=absf(h1-h0);max_opw=maxf(max_opw,delta)
				if delta>.0001:counts.opw_nonzero+=1
				if delta>.1:counts.opw_gt_point1+=1
				if delta>.5:counts.opw_gt_point5+=1
				if delta>1.:counts.opw_gt_1+=1
			else:counts.protected_neither+=1
			if delta>.0001:influenced[key]+=1
			else:counts.neither_nonzero+=1
			if wet and delta!=0.:counts.wet_changed+=1
			if glacial and m>0. and absf(GLACIAL.correction(float(x),float(z),p.opw_field_relief,true))>.1:counts.glacial_gt_point1+=1
	p.glacial_meadow_active=glacial
	print("IRISH_WHOLE_REAL_SOURCE_COVERAGE ",JSON.stringify({"counts":counts,"region_posts":region,"region_influenced":influenced,"max_opw":max_opw,"max_far":max_far,"physical_native_spacing_m":2,"note":"OPW true 2m bare earth source; FAR adapted 8m sampled Wicklow GLO30 + authored forms, not true 2m source. Other original physical height contains existing low amplitude Wicklow adaptation and authored base."}))
	quit(0 if counts.overlap_errors==0 and counts.wet_changed==0 and counts.all_posts==346801 else 1)
