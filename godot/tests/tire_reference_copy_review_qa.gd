extends SceneTree
# Actual source API only; no hardware timing/render claim.
const Art=preload("res://scripts/career_tire_art.gd")
func digest(v:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var positive:bool="--tire-reference-copy-review" in args and "--no-tire-reference-copy-review" not in args
 assert(not Art._copy_review_for(PackedStringArray()) and Art._copy_review_for(PackedStringArray(["--tire-reference-copy-review"])) and not Art._copy_review_for(PackedStringArray(["--tire-reference-copy-review","--no-tire-reference-copy-review"])) and Art._copy_review_requested()==positive)
 var src:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Art.REFERENCE_PATH))
 var original:Array=src.tires;assert(original.size()==15 and Art.references()==original)
 var canonical:Array=[];var lookups:=0
 for repeat in 5:
  for row in original:
   var id:String=row.id;var a:=Art.lookup(id);var b:=Art.lookup(id);lookups+=2
   assert(a==row and b==row and a.tint is Array and a.tint.size()==3)
   canonical.append([id,digest(a)])
   a.tint[0]=999.;a["qa_mutation"]=true
   assert(b==row and Art.lookup(id)==row and not Art.lookup(id).has("qa_mutation"));lookups+=2
   var public_copy:=Art.references();public_copy[0].tint[0]=333.;public_copy[0]["qa_mutation"]=true;public_copy.clear()
   assert(Art.references()==original and Art.lookup(id)==row);lookups+=1
 var missing:=Art.lookup("__QA_UNKNOWN_TIRE__");lookups+=1;assert(missing.is_empty());missing["qa"]=true
 assert(Art.lookup("__QA_UNKNOWN_TIRE__").is_empty());lookups+=1
 assert(Art.references()==original)
 var matched_calls:=lookups-2
 # Exact source-implied dictionary clone operations, not measured bytes/FPS.
 var expected_deep_record_copies:int=matched_calls if positive else lookups*original.size()
 var report:={"requested":positive,"actual_source_count":original.size(),"actual_reference_source_sha256":FileAccess.get_sha256(Art.REFERENCE_PATH),"actual_lookup_calls":lookups,"actual_matched_lookup_calls":matched_calls,"actual_unknown_lookup_calls":2,"actual_output_sha":digest(canonical),"actual_canonical_reference_sha":digest(original),"mutation_isolation":true,"source_implied_lookup_record_deep_copies":expected_deep_record_copies,"public_reference_copy_unchanged":true,"hardware_allocation_bytes_or_fps_claim":false}
 print("TIRE REFERENCE COPY SOURCE QA ",JSON.stringify(report));quit(0)
