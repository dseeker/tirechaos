extends RefCounted
## Actual classified vegetation canopy evidence; representative game trees,
## not an exact trunk survey or a species claim. Separate optional native art.
const SHA:="3ea07da2c762555a6bda9b91f50b9dcaa5631817c6e04fb50e2738fc520a4e23"
const REGION_SHA:="329d4c2fa14aa0b7a3aa603e4ad47f3d047795ae5560c67be0d44608cbee9f6a"
const MANIFEST:="res://assets/elevation/swiss/source_coverage/canopy/swiss_regional_canopy_manifest.json"
const ORIGIN:=Vector2(3360,320)
const SIZE:=1120.
const PROTECTED:=[Vector2i(58,35),Vector2i(58,36)]
static func load_seats()->Array:
 if OS.has_feature("web") or not FileAccess.file_exists(MANIFEST) or FileAccess.get_sha256(MANIFEST)!=SHA:return []
 var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
 if not m is Dictionary or str(m.source_region_manifest_sha256)!=REGION_SHA or m.region_world_bounds!=[3360.,320.,4480.,1440.] or float(m.representative_spacing_m)!=7.:return []
 if int(m.representative_peak_count)!=m.seats.size() or m.seats.size()>15000:return []
 var seen:Dictionary={}
 for row in m.seats:
  var cell:=Vector2i(int(row.cell[0]),int(row.cell[1]))
  var p:=ORIGIN+Vector2(cell)+Vector2.ONE*.5
  if seen.has(cell) or cell.x<0 or cell.y<0 or cell.x>=int(SIZE) or cell.y>=int(SIZE):return []
  if p!=Vector2(float(row.world_x),float(row.world_z)):return []
  var micro:=Vector2i(52+cell.x/160,35+cell.y/160)
  if micro in PROTECTED:return []
  var height:=float(row.measured_height_above_dtm_m)
  if height<4. or height>42. or int(row.classified_high_returns_in_3m)<6 or absf(height-float(row.dsm_neighborhood_height_m))>8.:return []
  seen[cell]=true
 return m.seats
