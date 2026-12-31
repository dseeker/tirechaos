extends SceneTree
# Actual dependency and negative receipt, no source preparation sidesteps.
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var requested:=ExperimentalFeatures.requested(&"irish_meadow_tributary")
	var effective:=ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary")
	var receipt:=ExperimentalFeatures.status(&"irish_meadow_tributary",{})
	var reason:=str(receipt.get("reason",""))
	var ok:=requested and not effective and not p.lower_brook_active and not p.tributary_active and bool(receipt.get("dependency_blocked",false)) and not reason.is_empty()
	print("IRISH_TRIBUTARY_DEPENDENCY ",JSON.stringify({"requested":requested,"effective":effective,"dependency_blocked":receipt.get("dependency_blocked",false),"lower_active":p.lower_brook_active,"actual":p.tributary_active,"reason":reason,"ok":ok}))
	quit(0 if ok else 1)
