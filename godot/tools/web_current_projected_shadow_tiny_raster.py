"""Actual decoded toy projected shadow support, no game/temporal gate."""
import hashlib,struct,base64
from io import BytesIO
from PIL import Image,ImageDraw,ImageFilter
def require(ok,label):
    if not ok:raise ValueError(label)
# Predeclared spatial support only: 3 output px includes the .8-render-scale
# bilinear footprint (1.25 output px/source pixel) plus triangle edge
# raster rounding. No retrospective color threshold or background exclusion.
GUARD_PIXELS=3

def image(row,field):
    with Image.open(BytesIO(base64.b64decode(row[field],validate=True))) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual shadow diagnostic raster dimensions")
        return im.convert("RGB")

def support_mask(row,size):
    mask=Image.new("L",size,0)
    draw=ImageDraw.Draw(mask)
    for slot in row["shadow_contribution"]["slots"]:
        points=slot["viewport_vertices"]
        if not slot["visible"]:continue
        # A visible triangle behind camera is not a valid projected support
        # polygon. Do not silently clip/inflate/ignore it for acceptance.
        require(not any(p["behind"] for p in points),"actual visible projected triangle behind diagnostic camera")
        for i in range(0,len(points),3):
            triangle=[tuple(p["pixel"]) for p in points[i:i+3]]
            draw.polygon(triangle,fill=255)
    return mask.filter(ImageFilter.MaxFilter(2*GUARD_PIXELS+1))

def contribution(with_shadow,without,mask):
    require(with_shadow.size==without.size==mask.size,"same actual raster dimensions")
    a,b,m=with_shadow.tobytes(),without.tobytes(),mask.tobytes()
    digest=hashlib.sha256()
    changed=outside=darkened=brightened=abs_sum=0
    # Signed delta, not thresholded absolute mask: retain all real RGB bytes
    # and no invented interpolation or normalized false equality.
    packed=bytearray()
    for i,inside in enumerate(m):
        delta=[a[3*i+k]-b[3*i+k] for k in range(3)]
        packed.extend(struct.pack("<hhh",*delta))
        if not any(delta):continue
        changed+=1;outside+=int(not inside)
        darkened+=int(sum(delta)<0);brightened+=int(sum(delta)>0)
        abs_sum+=sum(abs(x) for x in delta)
    digest.update(packed)
    return {"signed_rgb_delta_sha256":digest.hexdigest(),"changed_pixels":changed,"changed_outside_projected_source_guard":outside,"darkened_pixels":darkened,"brightened_pixels":brightened,"absolute_rgb_delta_sum":abs_sum}
