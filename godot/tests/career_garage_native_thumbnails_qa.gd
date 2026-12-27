extends SceneTree
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
const ROOT="res://assets/career_tires/garage/"
const PRIOR_SOURCE="2602c54b080077952d591376d1966f46db0e0761"
const SOURCE="c594929bd814cd960112b9b9d1af5214c0c268d9"
const PRIOR_CARD="3fb9413b5a1f5df90c1442fc4acd5ecd51c31748"
const CHANGED=["tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
const INDIVIDUAL_SOURCE="fb7abe3ba952cfa3c8c9e18bc17d131a3699850c"
const INDIVIDUAL=["motorcycle","mini_car","luxury_car","heavy_truck"]
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL "+msg)
	else:print("PASS "+msg)
func _initialize()->void:
	var seen:Dictionary={}
	var retained:=0
	var changed:=0
	var individual:=0
	var unchanged_overlay:=0
	var proof:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"combined-card-provenance.json"))
	if not proof is Dictionary:check(false,"valid exact combined native source proof");quit(1);return
	check(proof.prior_card_commit==PRIOR_CARD and proof.prior_source_sha==PRIOR_SOURCE and proof.changed_source_sha==SOURCE and proof.changed_classes==CHANGED and proof.retained.size()==30 and proof.rebaked.size()==15,"exact mixed source branch proof and counts")
	var proof_by_key:Dictionary={}
	for row in proof.retained+proof.rebaked:proof_by_key["%s:%d"%[row.id,row.design]]=row.sha256
	var overlay:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"individual-source-card-provenance.json"))
	if not overlay is Dictionary:check(false,"valid exact individual source card proof");quit(1);return
	check(overlay.prior_release_candidate=="868eb5d99525b1339ef821d95909e0e5bf84556c" and overlay.source_sha==INDIVIDUAL_SOURCE and overlay.changed_classes==INDIVIDUAL and overlay.retained.size()==33 and overlay.rebaked.size()==12,"exact additional source proof and counts")
	var overlay_by_key:Dictionary={}
	for row in overlay.retained+overlay.rebaked:
		var k:="%s:%d"%[row.id,row.design]
		check(not overlay_by_key.has(k) and proof_by_key.get(k,"")==row.prior_sha256,k+" preserved V7 historical hash")
		check((row.id in INDIVIDUAL) or row.sha256==row.prior_sha256,k+" non-source card unchanged")
		overlay_by_key[k]=row.sha256
	for pair in [["native-stock-provenance.json",15], ["livery/native-livery-provenance.json",30]]:
		var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+str(pair[0])))
		if not m is Dictionary:check(false,"valid source manifest "+str(pair[0]));continue
		check(m.source_sha==INDIVIDUAL_SOURCE and m.individual_source_sha==INDIVIDUAL_SOURCE and m.prior_source_sha==PRIOR_SOURCE and m.prior_card_commit==PRIOR_CARD and m.source_mode=="mixed_verified_actual_native_individual_overlay" and m.captured==pair[1] and m.expected==pair[1] and m.missing.is_empty(),"exact complete mixed native source manifest "+str(pair[0]))
		for item in m.images:
			var id:String=item.id;var design:int=item.design
			var key:="%s:%d"%[id,design]
			check(not seen.has(key),key+" unique actual captured class/design")
			seen[key]=true
			var expected:String=INDIVIDUAL_SOURCE if id in INDIVIDUAL else (SOURCE if id in CHANGED else PRIOR_SOURCE)
			check(item.source_sha==expected and overlay_by_key.get(key,"")==item.sha256,key+" exact appropriate prior or changed source capture")
			if id in CHANGED:changed+=1
			else:retained+=1
			if id in INDIVIDUAL:individual+=1
			else:unchanged_overlay+=1
			var path:String=Catalog.thumbnail_path(id,design)
			check(not path.is_empty() and FileAccess.get_sha256(path)==item.sha256,key+" exact source PNG file hash")
			var tex:Texture2D=load(path) if not path.is_empty() else null
			check(tex!=null and tex.get_width()==294 and tex.get_height()==294 and item.renderer=="forward_plus",key+" actual imported native 294px view")
	for id in Catalog.IDS:
		for design in 3:check(seen.has("%s:%d"%[id,design]),id+" actual design "+str(design)+" exists")
	check(seen.size()==45 and retained==30 and changed==15,"all45 real stock/custom/elite cards, exactly30 retained and15 rebaked")
	check(individual==12 and unchanged_overlay==33 and overlay_by_key.size()==45,"exact additional12 native rebakes; all33 other original card bytes retained")
	print("CAREER NATIVE COMBINED THUMBNAIL QA checks=",checks," failures=",failures)
	quit(int(failures>0))
