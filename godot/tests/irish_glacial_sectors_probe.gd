extends SceneTree
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const SITES:=[Vector2(248.,-166.),Vector2(430.,142.),Vector2(690.,-140.)]
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var rows:Array=[]
	for q:Vector2 in SITES:
		var local:Array=[]
		for x in range(-80,81,20):
			var row:Array=[]
			for z in range(-60,61,20):
				var t:=q+Vector2(x,z)
				row.append([snappedf(p.height(t.x,t.y),.01),snappedf(OPW.protection(t.x,t.y,true),.001),p.meadow_water_site_at(t.x,t.y)])
			local.append(row)
		rows.append({"center":[q.x,q.y],"rows":local})
	print("MEADOW_GEOGRAPHIC_SECTORS ",JSON.stringify(rows));quit(0)
