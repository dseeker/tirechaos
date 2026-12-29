extends RefCounted
## QA-only conversion from a real camera's logical Viewport coordinates
## to its actual decoded readback image. Window/X size is not the logical
## viewport; never assume either equals the image size, never clamp outside.
static func pixel_from_logical(p:Vector2,visible:Rect2,extent:Vector2i)->Variant:
 if not p.is_finite() or not visible.position.is_finite() or not visible.size.is_finite() or visible.size.x<=0.0 or visible.size.y<=0.0 or extent.x<=0 or extent.y<=0:return null
 var uv:=(p-visible.position)/visible.size
 if uv.x<0.0 or uv.y<0.0 or uv.x>=1.0 or uv.y>=1.0:return null
 var mapped:=uv*Vector2(extent)
 var pixel:=Vector2i(roundi(mapped.x),roundi(mapped.y))
 if pixel.x<0 or pixel.y<0 or pixel.x>=extent.x or pixel.y>=extent.y:return null
 return {"logical_xy":[p.x,p.y],"logical_viewport_origin":[visible.position.x,visible.position.y],"logical_viewport_extent":[visible.size.x,visible.size.y],"normalized_xy":[uv.x,uv.y],"unrounded_framebuffer_xy":[mapped.x,mapped.y],"actual_framebuffer_extent":[extent.x,extent.y],"pixel_xy":[pixel.x,pixel.y]}
static func camera_pixel(cam:Camera3D,world:Vector3,image:Image)->Variant:
 if cam==null or image==null or image.is_empty() or not world.is_finite() or cam.get_viewport()==null or cam.is_position_behind(world):return null
 return pixel_from_logical(cam.unproject_position(world),cam.get_viewport().get_visible_rect(),image.get_size())
