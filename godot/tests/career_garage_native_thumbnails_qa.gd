extends SceneTree
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
const ROOT="res://assets/career_tires/garage/"
const SOURCE="2602c54b080077952d591376d1966f46db0e0761"
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL "+msg)
	else:print("PASS "+msg)
func _initialize()->void:
	var seen:Dictionary={}
	for pair in [["native-stock-provenance.json",15], ["livery/native-livery-provenance.json",30]]:
		var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+str(pair[0])))
		if not m is Dictionary:check(false,"valid source manifest "+str(pair[0]));continue
		check(m.source_sha==SOURCE and m.captured==pair[1] and m.expected==pair[1] and m.missing.is_empty(),"exact complete native source manifest "+str(pair[0]))
		for item in m.images:
			var id:String=item.id;var design:int=item.design
			var key:="%s:%d"%[id,design]
			check(not seen.has(key),key+" unique actual captured class/design")
			seen[key]=true
			var path:String=Catalog.thumbnail_path(id,design)
			check(not path.is_empty() and FileAccess.get_sha256(path)==item.sha256,key+" exact source PNG file hash")
			var tex:Texture2D=load(path) if not path.is_empty() else null
			check(tex!=null and tex.get_width()==294 and tex.get_height()==294 and item.renderer=="forward_plus",key+" actual imported native 294px view")
	for id in Catalog.IDS:
		for design in 3:check(seen.has("%s:%d"%[id,design]),id+" actual design "+str(design)+" exists")
	check(seen.size()==45,"all 45 stock and original custom/elite cards")
	print("CAREER NATIVE THUMBNAIL QA checks=",checks," failures=",failures)
	quit(int(failures>0))
