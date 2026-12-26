extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	await process_frame
	var fonts:=root.get_node_or_null("UIFonts")
	if fonts==null:print("FAIL UI font fallback autoload");quit(1);return
	var status:Dictionary=fonts.coverage()
	var ok:bool=status.complete and status.shaped==33 and status.expected==33 and status.bundled==11
	print("PASS " if ok else "FAIL ","UI SYMBOL FALLBACK ",JSON.stringify(status))
	quit(0 if ok else 1)
