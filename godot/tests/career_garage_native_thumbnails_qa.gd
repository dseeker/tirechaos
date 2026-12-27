extends SceneTree
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
const ROOT="res://assets/career_tires/garage/"
const PRIOR_SOURCE="2602c54b080077952d591376d1966f46db0e0761"
const SOURCE="c594929bd814cd960112b9b9d1af5214c0c268d9"
const PRIOR_CARD="3fb9413b5a1f5df90c1442fc4acd5ecd51c31748"
const CHANGED=["tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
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
	var proof:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"combined-card-provenance.json"))
	if not proof is Dictionary:check(false,"valid exact combined native source proof");quit(1);return
	check(proof.prior_card_commit==PRIOR_CARD and proof.prior_source_sha==PRIOR_SOURCE and proof.changed_source_sha==SOURCE and proof.changed_classes==CHANGED and proof.retained.size()==30 and proof.rebaked.size()==15,"exact mixed source branch proof and counts")
	var proof_by_key:Dictionary={}
	for row in proof.retained+proof.rebaked:proof_by_key["%s:%d"%[row.id,row.design]]=row.sha256
	for pair in [["native-stock-provenance.json",15], ["livery/native-livery-provenance.json",30]]:
		var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+str(pair[0])))
		if not m is Dictionary:check(false,"valid source manifest "+str(pair[0]));continue
		check(m.source_sha==SOURCE and m.prior_source_sha==PRIOR_SOURCE and m.prior_card_commit==PRIOR_CARD and m.source_mode=="mixed_verified_actual_native" and m.captured==pair[1] and m.expected==pair[1] and m.missing.is_empty(),"exact complete mixed native source manifest "+str(pair[0]))
		for item in m.images:
			var id:String=item.id;var design:int=item.design
			var key:="%s:%d"%[id,design]
			check(not seen.has(key),key+" unique actual captured class/design")
			seen[key]=true
			var expected:String=SOURCE if id in CHANGED else PRIOR_SOURCE
			check(item.source_sha==expected and proof_by_key.get(key,"")==item.sha256,key+" exact appropriate prior or changed source capture")
			if id in CHANGED:changed+=1
			else:retained+=1
			var path:String=Catalog.thumbnail_path(id,design)
			check(not path.is_empty() and FileAccess.get_sha256(path)==item.sha256,key+" exact source PNG file hash")
			var tex:Texture2D=load(path) if not path.is_empty() else null
			check(tex!=null and tex.get_width()==294 and tex.get_height()==294 and item.renderer=="forward_plus",key+" actual imported native 294px view")
	for id in Catalog.IDS:
		for design in 3:check(seen.has("%s:%d"%[id,design]),id+" actual design "+str(design)+" exists")
	check(seen.size()==45 and retained==30 and changed==15,"all45 real stock/custom/elite cards, exactly30 retained and15 rebaked")
	print("CAREER NATIVE COMBINED THUMBNAIL QA checks=",checks," failures=",failures)
	quit(int(failures>0))
